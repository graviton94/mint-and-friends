import 'dart:async';
import 'dart:math' as math;

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding, AppLifecycleState;
import 'package:shared_preferences/shared_preferences.dart';

import '../game/config.dart';
import '../game/game_state.dart';
import '../game/tuning.dart';
import '../i18n/l10n.dart';
import 'ad_ids.dart' show kRemoveAdsProductId;

/// 출시 판단 지표(바이블 §10: D1 · D7 · 1구역 완료율 · 에너지 소진 · 광고)를 Firebase Analytics 로 보낸다.
/// D1 · D7 리텐션은 Firebase 가 자동으로 잰다(first_open · user_engagement).
/// Firebase 가 없거나(테스트 · 미설정) 실패해도 게임은 그대로 돈다.
class Analytics {
  Analytics._();
  static final Analytics instance = Analytics._();

  bool get _on => Firebase.apps.isNotEmpty && !_testDevice;

  /// Play 출시 전 보고서 · Test Lab 기기 (지표에서 뺀다, D-068).
  bool _testDevice = false;
  bool get isTestDevice => _testDevice;
  static const _device = MethodChannel('mint/device');

  /// 앱 시작 때 한 번: 테스트 기기면 수집을 끈다 (진짜 사람 숫자만 남게).
  Future<void> checkTestDevice() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      _testDevice = await _device.invokeMethod<bool>('testLab') ?? false;
    } catch (_) {}
    if (_testDevice && Firebase.apps.isNotEmpty) {
      unawaited(
        _fa.setAnalyticsCollectionEnabled(false).catchError((Object _) {}),
      );
    }
  }

  // ---------------------------------------------------------------- 첫 실행 깔때기 (D-068)
  // 기기마다 한 번씩: login_view → login_tap(방식) → login_ok(방식) → home_view → first_spawn →
  // first_merge → first_order. 어디서 멈추는지 본다.
  Set<String>? _funnelDone;
  Future<void> funnel(String step, [Map<String, Object>? params]) async {
    final p = await SharedPreferences.getInstance();
    final done = _funnelDone ??= (p.getStringList('funnel_done') ?? []).toSet();
    if (!done.add(step)) return;
    await p.setStringList('funnel_done', done.toList());
    log('funnel_$step', params);
  }

  // ---------------------------------------------------------------- 누적 플레이 시간 (D-192)
  // 화면을 켜 둔 시간만 15초씩 센다. 1 · 3 · 5 · 10 · 20 · 30 · 60분을 처음 넘을 때 funnel_play_Nm 한 번.
  // 첫 세션이 몇 분에서 끊기는지 본다 (GA 평균 세션 시간은 봇 · 백그라운드가 섞여 믿기 어려웠다).
  static const playMarks = [1, 3, 5, 10, 20, 30, 60];
  Timer? _playTimer;
  void _startPlayClock() {
    _playTimer ??= Timer.periodic(const Duration(seconds: 15), (_) async {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        return;
      }
      try {
        final p = await SharedPreferences.getInstance();
        final secs = (p.getInt('play_secs') ?? 0) + 15;
        await p.setInt('play_secs', secs);
        for (final m in playMarks) {
          if (secs >= m * 60) await funnel('play_${m}m');
        }
      } catch (_) {}
    });
  }

  FirebaseAnalytics get _fa => FirebaseAnalytics.instance;
  StreamSubscription<GameEvent>? _sub;

  void log(String name, [Map<String, Object>? params]) {
    if (!_on) return;
    unawaited(
      _fa.logEvent(name: name, parameters: params).catchError((Object _) {}),
    );
  }

  void _prop(String name, String value) {
    if (!_on) return;
    unawaited(
      _fa.setUserProperty(name: name, value: value).catchError((Object _) {}),
    );
  }

  /// 게임 이벤트를 지표로 옮긴다. 게임 상태가 바뀌면(계정 전환) 다시 붙인다.
  void attach(GameState game) {
    _sub?.cancel();
    _startPlayClock();
    _sub = game.events.listen((e) {
      switch (e) {
        case LevelUpEvent():
          if (_on) {
            unawaited(_fa.logLevelUp(level: e.level).catchError((Object _) {}));
          }
          _prop('player_level', '${e.level}');
        case TutorialStepEvent(:final step):
          log('tutorial_step', {'step': step, 'level': game.level});
          if (step >= 99 && _on) {
            unawaited(_fa.logTutorialComplete().catchError((Object _) {}));
          }
        case AreaCompletedEvent():
          log('area_complete', {'area': e.area, 'level': game.level});
          _prop('area', '${e.area + 1}');
        case PathBuiltEvent():
          log('path_built', {'area': e.area, 'level': game.level});
        case FriendJoinedEvent():
          log('friend_joined', {'friend': e.friendId});
        case MergedEvent():
          unawaited(funnel('first_merge'));
        case OrderDeliveredEvent():
          unawaited(funnel('first_order'));
        case MaxMergeEvent():
          log('max_merge');
        case EnergyEmptyEvent():
          log('energy_empty', {'level': game.level});
        case GemsSpentEvent():
          // 다이아 소비처: Firebase 표준 이벤트 + 우리 이름
          if (_on) {
            unawaited(
              _fa
                  .logSpendVirtualCurrency(
                    itemName: e.what,
                    virtualCurrencyName: 'diamond',
                    value: e.amount,
                  )
                  .catchError((Object _) {}),
            );
          }
          log('gems_spend', {
            'what': e.what,
            'amount': e.amount,
            'left': game.gems,
            'level': game.level,
          });
        case OrdersDoneEvent():
          // 하루 별 부탁 한도를 다 쓴 시각 · 그날 부탁 수 (한도가 빡빡한지)
          log('orders_done', {
            'orders': e.ordersToday,
            'hour': DateTime.now().hour,
            'level': game.level,
            'area': game.currentArea + 1,
          });
        case OrderMilestoneEvent():
          log('order_milestone', {'count': e.count, 'level': game.level});
        case RenewEvent():
          log('renew', {
            'round': e.round,
            'seeds': e.seeds,
            'level': game.level,
          });
        case LandmarkEvent():
          if (e.level == 1 || e.newStage) {
            log('landmark', {'area': e.area + 1, 'lv': e.level});
          }
        case TrackEvent(:final name, :final params):
          log(name, params);
        case EventStepEvent(:final step):
          log('event_step', {
            'step': step,
            'pass': game.hasEventPass ? 1 : 0,
            'event': game.eventId ?? '',
          });
        case PiggyEvent(:final full):
          log(full ? 'piggy_full' : 'piggy_ready', {'level': game.level});
        case MilestoneOfferEvent(:final key):
          log('milestone_open', {'key': key, 'level': game.level});
        case DecorPlacedEvent(:final area, :final slot):
          log('decor_place', {
            'area': area + 1,
            'slot': slot,
            'level': game.level,
          });
        case DiscoveryEvent(:final chain, :final level):
          log('discover', {'chain': chain.name, 'lv': level});
        case SeasonSetEvent(:final area):
          log('season_set_done', {'area': area + 1});
        // 이벤트 정원 장식 (D-245): 몇 번째 장식을 · 언제 다 채우는지
        case EventDecorEvent(:final garden, :final done):
          log('event_decor', {
            'event': garden.event,
            'n': game.eventPlaced(garden.event).length,
            'done': done ? 1 : 0,
            'level': game.level,
          });
        case StampEvent(:final n):
          log('checkin', {
            'n': n,
            'level': game.level,
            if (game.stampStars > 0) 'stars': game.stampStars,
          });
        case AdRewardEvent():
          log('ad_reward', {'kind': e.kind, 'level': game.level});
        default:
          break;
      }
    });
  }

  void tutorialBegin() {
    if (_on) unawaited(_fa.logTutorialBegin().catchError((Object _) {}));
  }

  void tutorialComplete() {
    if (_on) unawaited(_fa.logTutorialComplete().catchError((Object _) {}));
  }

  /// 결제 성공: 우리 이름 + Firebase 표준 purchase(원화 값) → 매출 · ARPU · LTV 를 GA 에서 바로 본다 (D-118).
  void purchase(String productId) {
    final krw = priceKrw(productId);
    log('iap_purchase', {'product': productId, 'krw': krw});
    _prop('payer', 'yes');
    if (_on && krw > 0) {
      unawaited(
        _fa
            .logPurchase(
              currency: 'KRW',
              value: krw.toDouble(),
              items: [AnalyticsEventItem(itemId: productId, price: krw)],
            )
            .catchError((Object _) {}),
      );
    }
  }

  /// 상품 정가 (원). 스토어 현지 가격이 아니라 우리 기준 값.
  static int priceKrw(String id) =>
      Gems.pack(id)?.krw ??
      (id == Starter.productId
          ? Starter.krw
          : Offers.krw[id] ?? (id == kRemoveAdsProductId ? 5900 : 0));

  /// 광고 수익 (AdMob onPaidEvent → Firebase 표준 ad_impression).
  void adRevenue(String format, double valueMicros, String currency) {
    if (!_on) return;
    unawaited(
      _fa
          .logAdImpression(
            adPlatform: 'admob',
            adFormat: format,
            currency: currency,
            value: valueMicros / 1000000,
          )
          .catchError((Object _) {}),
    );
  }

  /// 묶음 상품 · 패스를 보여 준 순간 (노출 → 결제 전환율).
  void offerView(String id, String from) =>
      log('offer_view', {'id': id, 'from': from});

  /// 메뉴 · 선물함에서 누른 것 (기능 사용 빈도).
  void menuTap(String id) => log('menu_tap', {'id': id});

  /// 하루 한 번 상태 기록 (D-118): 진행 · 재화 · 결제 여부. 이탈 지점 · 경제 흐름 · 고래 구분에 쓴다.
  Future<void> dailySnapshot(GameState g) async {
    final p = await SharedPreferences.getInstance();
    final now = DateTime.now();
    final day = '${now.year}-${now.month}-${now.day}';
    if (p.getString('snap_day') == day) return;
    await p.setString('snap_day', day);
    _prop('payer', g.isPayer ? 'yes' : 'no');
    _prop('pass', g.passActive ? (g.adFree ? 'sub' : 'timed') : 'none');
    _prop('lang', L10n.instance.lang);
    _prop('renew', '${g.renewCount}');
    _prop('area', '${g.currentArea + 1}');
    _prop('player_level', '${g.level}');
    _prop('event_pass', g.hasEventPass ? 'yes' : 'no');
    log('daily_snapshot', {
      'level': g.level,
      'area': g.currentArea + 1,
      'renew': g.renewCount,
      'gems': g.gems,
      'stars': g.stars,
      'energy': g.energy,
      'coins_e': g.coins <= 1 ? 0 : (math.log(g.coins) / math.ln10).floor(),
      'piggy': g.piggyGems,
      'event_step': g.eventStep,
      'orders': g.stat(Stat.orders),
      'merges': g.stat(Stat.merges),
      'spawns': g.stat(Stat.spawns),
      'payer': g.isPayer ? 1 : 0,
      'buys': g.purchaseCount,
      'pass': g.passActive ? 1 : 0,
      'decor': g.decorCount,
      'friends': g.friends.length,
    });
    log('econ_day', econDay(g, p));
  }

  /// 경제 모델과 견줄 하루 기록 (D-444). tool/bq_econ.py 가 읽는다. 큰 수는 자릿수(log10 × 100)로.
  static Map<String, Object> econDay(GameState g, SharedPreferences p) {
    int e(double v) => v < 1 ? 0 : (math.log(v) / math.ln10 * 100).round();
    final today = g.stat(Stat.daysPlayed), life = g.lifetimeCoins;
    final was = double.tryParse(p.getString('econ_life') ?? '');
    final wasDay = p.getInt('econ_day');
    unawaited(p.setString('econ_life', '$life'));
    unawaited(p.setInt('econ_day', today));
    return {
      'rev': Tuning.econRev,
      'day': today,
      'run_day': today - (g.runStartDay ?? 0),
      'renew': g.renewCount,
      'level': g.level,
      'area': g.currentArea + 1,
      'top': g.areaTop + 1,
      'bloom': g.bloom,
      'life_e': e(life),
      'coins_e': e(g.coins),
      // 지난 기록 뒤로 하루에 번 코인. 다른 계정으로 바꿨거나 날이 안 지났으면 뺀다
      if (was != null && wasDay != null && wasDay < today && life >= was)
        'inc_e': e((life - was) / (today - wasDay)),
      'up': UpgradeType.values.map(g.lv).join('.'),
      'st': g.upgradeStates,
    };
  }

  // ---- 상점 · 결제 퍼널 (D-044): 상점 열기 → 상품 누르기 → 결제 성공 · 취소 · 오류
  void shopOpen(GameState g, {required bool starter}) => log('shop_open', {
    'gems': g.gems,
    'level': g.level,
    'starter': starter ? 1 : 0,
  });
  void starterView(GameState g, String from) => log('starter_view', {
    'from': from,
    'level': g.level,
    'shows': g.starterShows,
  });
  void iapBegin(String productId) => log('iap_begin', {'product': productId});
  void iapCancel(String productId) => log('iap_cancel', {'product': productId});
  void iapError(String productId, String code) =>
      log('iap_error', {'product': productId, 'code': code});

  /// 보상형 광고를 보려 했지만 준비된 광고가 없었다 (광고 채움률 확인용).
  void adUnavailable() => log('ad_unavailable');

  // ---- 공유 · 초대 (D-045): 자랑하기 누름 → 공유창에서 보냄 · 초대 적용 · 초대 보상
  void shareOpen(String kind) => log('share_open', {'kind': kind});
  void shareDone(String kind, String to) =>
      log('share_done', {'kind': kind, 'to': to});
  void inviteApplied(String via) => log('invite_applied', {'via': via});
  void inviteReward(int n) => log('invite_reward', {'n': n});
}
