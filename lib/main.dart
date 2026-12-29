import 'dart:math';
import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:firebase_core/firebase_core.dart';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'art/art.dart';
import 'ui/bundle_ui.dart';
import 'ui/widgets/reward_popup.dart';
import 'ui/widgets/design_width.dart';
import 'ui/widgets/calm.dart';
import 'game/config.dart'
    show Starter, Offers, EnergyBundle, MilestoneBundle, Piggy, Friends, Gems;
import 'game/format.dart';
import 'game/game_state.dart';
import 'game/sky.dart';
import 'i18n/l10n.dart';
import 'i18n/names.dart';
import 'services/ads_service.dart';
import 'services/audio_service.dart';
import 'services/gift_watch.dart';
import 'services/notify_service.dart';
import 'services/auth_service.dart';
import 'services/billing_service.dart';
import 'services/invite_referrer.dart';
import 'services/purchase_guard.dart';
import 'services/save_service.dart';
import 'services/social_service.dart';
import 'ui/account_ui.dart';
import 'ui/home_screen.dart';
import 'ui/offline_ui.dart';
import 'ui/prompts_ui.dart';
import 'ui/sheets.dart';
import 'ui/social_ui.dart';
import 'ui/theme.dart';
import 'ui/widgets/icon_text.dart';
import 'ui/widgets/prose_text.dart';
import 'ui/widgets/frame_box.dart';
import 'services/analytics_service.dart';
import 'services/crash_service.dart';
import 'services/remote_tuning.dart';
import 'services/dev_log.dart';
import 'services/time_guard.dart';
import 'services/update_service.dart';
import 'ui/share_flow.dart';
import 'ui/update_ui.dart';
import 'ui/start_screens.dart';
import 'ui/widgets/top_toast.dart';
import 'ui/widgets/spend_float.dart';
import 'ui/welcome_back_ui.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  // 글자 · 그림 목록만 먼저 (스플래시를 그리는 데 필요): 나머지는 스플래시 뒤에서 진행도와 함께
  await Future.wait([L10n.instance.init(), Art.init()]);

  String version = '';
  try {
    final info = await PackageInfo.fromPlatform();
    version = info.version;
  } catch (_) {}

  runApp(StartApp(boot: _boot, version: version));
}

/// 스플래시 동안 하는 무거운 준비. 단계마다 진행도를 알리고, 끝나면 게임 화면을 돌려준다.
Future<Widget> _boot(void Function(double) report) async {
  report(0.1);
  final prefs = await SharedPreferences.getInstance();
  final auth = AuthService();
  await auth.init();
  report(0.35);
  // 서로 기다릴 필요 없는 준비는 한꺼번에 (D-108: 예전엔 하나씩 차례로 기다렸다).
  // 경제 변수 원격 조정은 오래 걸리면 기본값으로 시작
  var done = 0;
  void step() => report(0.35 + 0.4 * (++done) / 6);
  await Future.wait([
    // 서버 시각 (D-262: 시계 조작 막기). 인터넷이 없으면 기기 시계로 시작
    TimeGuard.sync()
        .timeout(const Duration(seconds: 3), onTimeout: () => false)
        .whenComplete(step),
    RemoteTuning.load()
        .timeout(const Duration(seconds: 3), onTimeout: () {})
        .whenComplete(step),
    AudioService.instance.init().whenComplete(step),
    NotifyService.instance.init().whenComplete(step),
    Analytics.instance.checkTestDevice().whenComplete(step),
    DevLog.instance.init().whenComplete(step),
  ]);

  final save = SaveService(prefs);
  GameState.beforeRenew = save.backupBeforeRenew;
  GameState.clockTrusted = () => TimeGuard.trusted;
  final game = GameState(clock: TimeGuard.now, monotonic: true);
  save.loadLocal(game);
  report(0.9);

  final billing = BillingService();
  // 구독 상태를 먼저 알아야 오프라인 동안 찬 에너지가 패스 상한(+50)까지 찬다 (D-262)
  billing.adFree = BillingService.cachedAdFree(prefs);
  game.adFree = billing.adFree;
  // 친구 · 선물 · 공지 (Firebase 가 없으면 꺼진다: 메뉴에서 친구가 숨는다)
  final social = SocialService(
    backend: FirestoreSocialBackend(),
    prefs: prefs,
    uid: () => auth.uid,
    accountName: () => auth.isGuest ? null : auth.user?.displayName,
    clock: TimeGuard.now,
  );
  // 광고 없이 보상: 구독(adFree) 또는 기간제 정원 패스 (새싹 정원 패키지)
  final ads = AdsService(
    isAdFree: () => billing.adFree || (GameState.active?.passActive ?? false),
  );

  String version = '';
  try {
    final info = await PackageInfo.fromPlatform();
    version = '${info.version} (${info.buildNumber})';
  } catch (_) {}
  // 비정상 종료 · 오류 수집 (Firebase 준비 뒤, 디버그 빌드는 끔)
  await CrashService.install(version: version);
  // Firebase 를 켜지 못했으면 기록 (다음에 연결될 때 함께 보낸다), 모아 둔 문제 보내기
  if (auth.initErrors.isNotEmpty) {
    unawaited(
      CrashService.issue('firebase_init', {
        'errors': auth.initErrors.join(' / '),
        'version': version,
      }),
    );
  }
  unawaited(CrashService.flushPending());
  // 화면 크기 어긋남 기록 (D-258): 시작 직후와 조금 뒤 (해상도가 늦게 바뀌는 기기)
  _checkScreen(version);
  Future.delayed(const Duration(seconds: 4), () => _checkScreen(version));

  unawaited(billing.init());
  unawaited(ads.init());
  // 진단 빌드: 공유를 단계별로 실행해 로그로 (share-probe.yml, 화면을 누르지 않아도 돈다)
  if (const bool.fromEnvironment('SHARE_PROBE')) {
    Future.delayed(const Duration(seconds: 6), () => runShareProbe(game));
  }
  // 진단 빌드: 알림 권한 · 즉시 알림 · 예약 알림을 단계별로 (notify-probe.yml)
  if (const bool.fromEnvironment('NOTIFY_PROBE')) {
    Future.delayed(const Duration(seconds: 6), () {
      debugPrint(
        'NOTIFYPROBE firebase apps=${Firebase.apps.length} authErrors=${auth.initErrors} '
        'google=${auth.googleEnabled} kakao=${auth.kakaoEnabled}',
      );
      NotifyService.instance.probe(game);
    });
  }
  // 초대 링크로 설치했으면 친구 코드를 받아 둔다 (첫 실행 한 번, D-045)
  unawaited(InviteReferrer.capture(prefs));
  report(1);
  return GameApp(
    game: game,
    ads: ads,
    billing: billing,
    auth: auth,
    save: save,
    social: social,
    version: version,
  );
}

class GameApp extends StatefulWidget {
  const GameApp({
    super.key,
    required this.game,
    required this.ads,
    required this.billing,
    required this.auth,
    required this.save,
    this.social,
    this.version = '',
  });
  final GameState game;
  final AdsService ads;
  final BillingService billing;
  final AuthService auth;
  final SaveService save;
  final SocialService? social;
  final String version;

  @override
  State<GameApp> createState() => _GameAppState();
}

class _GameAppState extends State<GameApp> with WidgetsBindingObserver {
  final _navKey = GlobalKey<NavigatorState>();
  late GameState game;
  Timer? _loop;
  Timer? _autosave;
  DateTime _lastTick = DateTime.now();
  String? _attachedUid;
  bool _attaching = false;
  StreamSubscription<GameEvent>? _gameSub;

  AuthService get auth => widget.auth;
  SaveService get save => widget.save;
  SocialService? get social => widget.social;
  late final Listenable _homeListen = Listenable.merge([save, ?widget.social]);

  @override
  void initState() {
    super.initState();
    game = widget.game;
    GameState.active = game;
    _bindGame();
    // 자랑 카드에 넣는 내 친구 코드 · 정원 이름 (친구 기능을 쓸 수 있을 때만)
    ShareInfo.code = () => social?.canUse == true ? social?.me?.code : null;
    ShareInfo.name = () => social?.canUse == true ? social?.me?.name : null;
    WidgetsBinding.instance.addObserver(this);
    // 구독 상태를 바로 넣는다 (D-262: 결제 서비스가 먼저 알려 리스너가 놓치면 패스 에너지 한도 150 대신 100)
    game.adFree = widget.billing.adFree;
    widget.billing.addListener(() => game.adFree = widget.billing.adFree);
    // 다이아 결제 → 지금 게임에 넣고 바로 저장 (계정 전환 뒤에도 현재 game 을 쓴다)
    widget.billing.onStarter = () {
      if (game.grantStarter()) {
        save.saveLocal(game);
        save.upload(game);
        unawaited(_starterThanks());
      } else {
        // 이미 받은 패키지가 또 결제됐다(기기 두 대 등): 돈만 나가지 않게 같은 값의 다이아로 (D-140)
        final n = game.grantGemsInstead(Starter.gems * 2);
        save.saveLocal(game);
        save.upload(game);
        _celebrateGoods(Reward(gems: n));
      }
    };
    // 반복 환불 계정은 결제를 막는다 (D-068)
    widget.billing.blocked = () => game.purchaseBlocked;
    widget.billing.onBlocked = () {
      final ctx = _navKey.currentContext;
      if (ctx == null) return;
      showDialog<void>(
        context: ctx,
        builder: (c) => GameDialog(
          title: IconText(tr('refund.blockTitle'), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArtImage(Art.mint('sorry'), size: 110),
              const SizedBox(height: 8),
              IconText(
                tr('refund.blockBody'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: IconText(tr('common.ok')),
            ),
          ],
        ),
      );
    };
    // 지급 전에 서버가 Play 영수증을 확인한다 (D-324)
    widget.billing.verify = PurchaseGuard.instance.verify;
    widget.billing.onInvalid = (product) {
      CrashService.issue('purchase_invalid', {'product': product});
      final ctx = _navKey.currentContext;
      if (ctx == null) return;
      showDialog<void>(
        context: ctx,
        builder: (c) => GameDialog(
          title: IconText(tr('buy.invalidTitle'), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArtImage(Art.mint('sorry'), size: 110),
              const SizedBox(height: 8),
              IconText(
                tr('buy.invalidBody'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: IconText(tr('common.ok')),
            ),
          ],
        ),
      );
    };
    // 환불 확인용 결제 기록 (D-066)
    widget.ads.onLateReward = () {
      final ctx = _navKey.currentContext;
      if (ctx != null && ctx.mounted) TopToast.show(ctx, tr('toast.adLate'));
    };
    widget.billing.onGranting = game.notePaid;
    widget.billing.onGranted = (id, product) =>
        save.recordPaid(game, id, product);
    widget.billing.onRecord = (order, product) {
      if (Offers.isEventPass(product)) game.notePassOrder(order);
      final uid = auth.uid;
      if (uid != null) {
        unawaited(
          PurchaseGuard.instance.record(
            uid,
            order,
            product,
            game.lastPurchaseGems,
          ),
        );
      }
    };
    widget.billing.onGems = (pack) {
      final n = game.grantGemPack(pack);
      save.saveLocal(game);
      save.upload(game);
      // 산 팩 그림 그대로 (상점 카드와 같은 그림) + 지금 가진 다이아 (D-231)
      final i = Gems.packs.indexOf(pack);
      _celebrateGoods(
        Reward(gems: n),
        gemArt: Art.icon(
          const ['dia_1', 'dia_basket', 'dia_2', 'dia_3', 'dia_4', 'dia_5'][max(
            0,
            i,
          )],
        ),
      );
    };
    // 결제 묶음 (D-110): 저금통 · 에너지 묶음 · 단계 묶음
    widget.billing.onOffer = (id) {
      final Reward r;
      if (id == Offers.piggy) {
        final n = game.grantPiggy();
        // 저금통이 비어 있었으면(다른 기기에서 이미 깸 등) 정해진 값의 다이아로 (D-140)
        r = Reward(gems: n > 0 ? n : game.grantGemsInstead(Piggy.minBreak));
      } else if (id == Offers.passMonth) {
        game.grantPassMonth();
        save.saveLocal(game);
        save.upload(game);
        _celebratePass(tr('passMonth.title'), tr('passMonth.bought'));
        return;
      } else if (Offers.isEventPass(id)) {
        game.grantEventPass(duo: id == Offers.eventPassDuo);
        final def = game.currentEvent;
        // 패스가 열렸으면 한정 의상을 크게 보여 준다 (D-229: 다이아 0 이라 창이 아예 안 떴다)
        final ctx = _navKey.currentContext;
        if (game.lastPurchaseGems == 0 && def != null && ctx != null) {
          save.saveLocal(game);
          save.upload(game);
          final art = Art.outfitArt(Friends.byId(def.friend), def.outfit);
          RewardPopup.showGoods(
            ctx,
            title: tr('reward.purchase'),
            goods: [
              Goods(
                art.available ? art : Art.icon('outfit'),
                tr('event.passTitle'),
              ),
            ],
            sub: tr('event.passBought'),
          ).then((_) => _offerOtherPass());
          return;
        }
        r = Reward(gems: game.lastPurchaseGems);
      } else if (id == Offers.energy) {
        game.grantEnergyBundle();
        r = const Reward(gems: EnergyBundle.gems, energy: EnergyBundle.energy);
      } else {
        final c = game.milestoneCoins;
        game.grantMilestone();
        r = Reward(
          gems: MilestoneBundle.gems,
          energy: MilestoneBundle.energy,
          coins: c.round(),
        );
      }
      save.saveLocal(game);
      save.upload(game);
      _celebrateGoods(r);
    };
    widget.billing.onAdFree = () =>
        _celebratePass(tr('menu.removeAds'), tr('reward.adFree'));
    auth.addListener(_onAuthChanged);
    save.onCloudLoaded = _onCloudLoaded;
    _start();
    DevLog.instance.record(game, 'start');
    // 새 버전으로 처음 열었으면 업데이트 안내 쪽지 (바뀐 점 + 작은 선물)
    final vName = widget.version.split(' ').first;
    if (game.addUpdateMail(_versionCode, vName)) save.saveLocal(game);
    // 새 버전 확인 (D-049): 게임 화면이 뜨고 조금 뒤, 다 받으면 '다시 열기' 창
    UpdateService.instance.addListener(_onUpdate);
    Future.delayed(const Duration(seconds: 4), _checkUpdate);
    // 알림 권한은 처음 한 번, 게임 화면이 뜬 뒤에 묻는다
    Future.delayed(const Duration(seconds: 6), NotifyService.instance.askOnce);
    NotifyService.instance.cancel();
    unawaited(GiftWatch.foreground());
    AudioService.instance.startMusic().then((_) {
      final a = AudioService.instance;
      DevLog.instance.note(
        'audio',
        '${a.status}${a.lastError == null ? '' : ' last=${a.lastError}'}',
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onAuthChanged();
      _offerOffline();
      unawaited(auth.upgradeLocalGuest());
    });
  }

  /// 중요한 순간(레벨업, 장식, 구역 완성)에는 바로 클라우드에 올린다.
  // 재화가 줄면 누른 자리에서 '-[[star]]5' 가 떠오른다 (D-080). 재단장으로 비는 것은 빼고.
  double _seenCoins = 0, _seenStars = 0, _seenGems = 0;
  int _seenRenew = 0, _seenLoads = 0;
  void _watchSpend() {
    final ov = _navKey.currentState?.overlay;
    // 다른 기기 저장으로 바꿔 불러온 것도 쓴 것이 아니다 (D-404)
    if (game.renewCount == _seenRenew &&
        game.loads == _seenLoads &&
        ov != null) {
      if (game.stars < _seenStars)
        SpendFloat.show(ov, 'star', _seenStars - game.stars);
      if (game.gems < _seenGems)
        SpendFloat.show(ov, 'diamond', _seenGems - game.gems);
      if (game.coins < _seenCoins - 0.5)
        SpendFloat.show(ov, 'coin', _seenCoins - game.coins);
    }
    _seenCoins = game.coins;
    _seenStars = game.stars.toDouble();
    _seenGems = game.gems.toDouble();
    _seenRenew = game.renewCount;
    _seenLoads = game.loads;
  }

  void _bindGame() {
    game.removeListener(_watchSpend);
    game.addListener(_watchSpend);
    _seenCoins = game.coins;
    _seenStars = game.stars.toDouble();
    _seenGems = game.gems.toDouble();
    _seenRenew = game.renewCount;
    _seenLoads = game.loads;
    Analytics.instance.attach(game);
    _gameSub?.cancel();
    _gameSub = game.events.listen((e) {
      if (e is LevelUpEvent) DevLog.instance.record(game, 'level');
      if (e is LevelUpEvent || e is AreaCompletedEvent) {
        CrashService.state(level: game.level, area: game.currentArea);
      }
      if (e is AreaCompletedEvent) DevLog.instance.record(game, 'area');
      // 재단장도 바로 (D-404): 5초 자동 저장 전에 앱이 꺼지면 광고까지 본 재단장이 없던 일이 됐다
      if (e is LevelUpEvent || e is AreaCompletedEvent || e is RenewEvent) {
        save.saveLocal(game);
        save.upload(game);
        social?.syncProfile(game);
      } else if (e is DecorPlacedEvent) {
        // 장식은 연달아 놓으니 30초 안에 또 올리지 않는다 (서버 비용, D-172)
        save.saveLocal(game);
        save.uploadSoon(game);
      }
    });
  }

  /// 이 앱의 버전 코드 (version 글자 '1.0.2 (1016)' 에서).
  int get _versionCode =>
      int.tryParse(
        RegExp(r'\((\d+)\)').firstMatch(widget.version)?.group(1) ?? '',
      ) ??
      0;

  Future<void> _checkUpdate() async {
    if (!mounted) return;
    final ask = await UpdateService.instance.check(myVersionCode: _versionCode);
    if (ask == UpdateAsk.none) return;
    await _afterFirstSteps();
    if (!mounted) return;
    Future<bool> show() async {
      final ctx = _navKey.currentContext;
      if (!mounted || ctx == null || !ctx.mounted) return false;
      await showUpdatePrompt(ctx, store: ask == UpdateAsk.store);
      return true;
    }

    // 다른 창 위에 겹치지 않게, 권하는 창 차례를 기다린다 (D-404)
    final turn = HomeScreen.ask;
    if (turn != null) return turn('update', show);
    await show();
  }

  /// 첫 이야기 · 튜토리얼 중에는 업데이트 창을 띄우지 않는다 (D-316): Lv2 가 될 때까지 기다린다.
  /// 필수 업데이트는 Play 가 바로 띄우므로 그대로다.
  Future<void> _afterFirstSteps() async {
    while (mounted && game.newcomer) {
      await Future<void>.delayed(const Duration(seconds: 5));
    }
  }

  bool _readyShown = false;
  Future<void> _onUpdate() async {
    if (UpdateService.instance.phase != UpdatePhase.downloaded || _readyShown) {
      return;
    }
    _readyShown = true;
    await _afterFirstSteps();
    if (!mounted) return;
    void show() {
      final ctx = _navKey.currentContext;
      if (mounted && ctx != null && ctx.mounted) showUpdateReady(ctx);
    }

    // 스스로 받기를 고른 업데이트라 차례는 기다리지 않고, 열린 창만 피한다 (D-404)
    final idle = HomeScreen.idle;
    if (idle != null) return idle(show);
    show();
  }

  /// 친구 선물함 · 공지 확인, 공개 프로필 갱신 (실패해도 조용히, 모두 시간 제한).
  /// 환불된 결제를 되돌린다 (접속 · 다시 열 때, D-066).
  DateTime? _refundsAt;

  Future<void> _checkRefunds() async {
    final uid = auth.uid;
    if (uid == null || !auth.signedIn) return;
    // 산 적이 있는 사람만, 6시간에 한 번 (서버 비용, D-172)
    if (game.purchaseCount == 0 && !game.adFree) return;
    final now = DateTime.now();
    final last = _refundsAt;
    if (last != null && now.difference(last) < const Duration(hours: 6)) return;
    _refundsAt = now;
    final list = await PurchaseGuard.instance.pending(uid);
    if (list.isEmpty) return;
    var any = false;
    for (final (id, product, gems) in list) {
      if (game.revokePurchase(id, product, gems)) any = true;
    }
    if (!any) return;
    // 운영자가 알 수 있게 (반복 환불 확인용)
    CrashService.issue('refund_revoked', {
      'orders': '${list.length}',
      'total': '${game.revokedOrders.length}',
      'gems': '${game.gems}',
    });
    save.saveLocal(game);
    unawaited(save.upload(game));
    final ctx = _navKey.currentContext;
    if (ctx != null && ctx.mounted) {
      await showDialog<void>(
        context: ctx,
        builder: (c) => GameDialog(
          title: IconText(tr('refund.title'), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArtImage(Art.mint('sorry'), size: 110),
              const SizedBox(height: 8),
              ProseText(
                tr(game.gems < 0 ? 'refund.bodyDebt' : 'refund.body', {
                  'n': -game.gems,
                }),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, height: 1.4),
              ),
            ],
          ),
          actionsAlignment: MainAxisAlignment.center,
          actions: [
            FilledButton(
              onPressed: () => Navigator.pop(c),
              child: IconText(tr('common.ok')),
            ),
          ],
        ),
      );
    }
  }

  void _refreshSocial({bool force = false}) {
    unawaited(_checkRefunds());
    final s = social;
    if (s == null || !auth.signedIn) return;
    unawaited(s.refresh(game, force: force).then((_) => _applyPendingInvite()));
  }

  /// 초대 링크로 설치한 새 계정: 받아 둔 친구 코드로 친구 맺기 + 환영 선물 (한 번).
  Future<void> _applyPendingInvite() async {
    final s = social;
    final prefs = widget.save.prefs;
    final code = InviteReferrer.pending(prefs);
    if (s == null || code == null || !s.canUse) return;
    if (!game.canBeInvited) {
      await InviteReferrer.clear(prefs);
      return;
    }
    try {
      if (await s.applyInvite(code, game)) {
        Analytics.instance.inviteApplied('referrer');
        widget.save.saveLocal(game);
        unawaited(widget.save.upload(game));
      }
      await InviteReferrer.clear(prefs);
    } on SocialException catch (e) {
      debugPrint('invite: ${e.code}'); // 다음 기회에 다시
    }
  }

  // ---------------------------------------------------------------- 로그인 ↔ 저장

  /// 직전에 게임 화면이었는지 (게스트 대기에서 돌아올 때 그동안의 방치 보상을 주려고).
  late bool _wasSignedIn = auth.signedIn;

  Future<void> _onAuthChanged() async {
    final uid = auth.uid;
    if (!mounted) return;
    final back = auth.signedIn && !_wasSignedIn;
    _wasSignedIn = auth.signedIn;
    // 첫 틱이 lastSeen 을 지금으로 당기기 전에 (동기 구간에서) 방치 보상을 계산한다
    if (back) _offerOffline();
    setState(() {});
    if (uid == null || uid == _attachedUid || _attaching) return;
    _attaching = true;
    var ok = false;
    try {
      ok = await save.attach(
        uid,
        game,
        askUser: (local, cloud) async {
          final ctx = _navKey.currentContext;
          if (ctx == null) return true;
          return askSaveConflict(ctx, local, cloud);
        },
      );
      if (ok) {
        _attachedUid = uid;
        _refreshSocial(force: true);
      }
    } finally {
      _attaching = false;
    }
    // 클라우드를 못 읽었으면 (연결 문제) 잠시 뒤 다시. 그동안은 기기에 저장된다.
    if (!ok) {
      Future.delayed(const Duration(seconds: 30), () {
        if (mounted && auth.uid == uid) _onAuthChanged();
      });
    }
  }

  void _resetGame() {
    _gameSub?.cancel();
    setState(() {
      game = GameState(clock: TimeGuard.now, monotonic: true)
        ..adFree = widget.billing.adFree;
      GameState.active = game;
      _bindGame();
    });
  }

  // ---------------------------------------------------------------- 게임 루프

  void _start() {
    save.resumeTimer();
    // 월간 이벤트 '하루 세 번 들르기' (D-116)
    if (auth.signedIn) {
      game.noteVisit();
      // 하루 한 번 상태 기록 · 사용자 속성 (D-118)
      unawaited(Analytics.instance.dailySnapshot(game));
    }
    _lastTick = DateTime.now();
    _loop?.cancel();
    _loop = Timer.periodic(const Duration(milliseconds: 100), (_) {
      final now = DateTime.now();
      final dt = now.difference(_lastTick).inMicroseconds / 1e6;
      _lastTick = now;
      if (auth.signedIn) game.tick(dt.clamp(0, 1)); // 긴 공백은 오프라인 보상으로 처리
    });
    _autosave?.cancel();
    _syncNight();
    _autosave = Timer.periodic(const Duration(seconds: 5), (_) {
      _syncNight();
      if (auth.signedIn) {
        save.saveLocal(game);
        DevLog.instance.maybeTick(game);
      }
    });
  }

  /// 정원 하늘이 밤이면 배경 음악도 밤 곡으로 (D-349).
  void _syncNight() =>
      AudioService.instance.night = SkyClock.partOf(game.now) == DayPart.night;

  void _stop() {
    _loop?.cancel();
    _autosave?.cancel();
    save.pauseTimer();
    if (auth.signedIn) {
      save.saveLocal(game);
      save.upload(game);
      social?.syncProfile(game);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _stop();
      // 앱이 쉬는 동안은 흐른 시간을 셀 수 없다: 돌아오면 서버 시각을 다시 받는다.
      // 광고를 보는 동안은 화면이 켜져 있어 그대로 센다 (D-386)
      _adPauseAt = AdsService.covering ? DateTime.now() : null;
      if (_adPauseAt == null) TimeGuard.forget();
      AudioService.instance.pauseMusic();
      DevLog.instance.record(game, 'pause');
      // 로그인 화면(게스트 대기 포함)에서는 게임 알림을 걸지 않는다
      if (auth.signedIn) NotifyService.instance.schedule(game);
      // 친구 선물: 앱이 꺼져 있는 동안 쪽지함을 살펴 알린다 (D-166)
      // 친구가 있고 알림을 켰을 때만 (서버 비용, D-172)
      if (auth.signedIn && social != null) {
        unawaited(
          GiftWatch.arm(
            hasFriends: social!.friends.isNotEmpty,
            notifyOn: NotifyService.instance.on,
          ),
        );
      }
    } else if (state == AppLifecycleState.resumed) {
      NotifyService.instance.cancel();
      unawaited(GiftWatch.foreground());
      // 광고만 보고 바로 돌아왔다 (D-386): 서버 시각 · 친구 · 새 버전 확인을 한꺼번에 다시 하지 않는다.
      // 전에는 보상 창이 뜨는 순간과 겹쳐 버벅이고, 시각을 받는 동안(최대 3초) 게임이 멈춰 있었다
      final adAt = _adPauseAt;
      _adPauseAt = null;
      if (adAt != null) {
        if (DateTime.now().difference(adAt) < const Duration(minutes: 3)) {
          _start();
          _offerOffline(); // 그동안의 에너지 · 바구니만 채운다 (짧아서 창은 없다)
          AudioService.instance.resumeMusic();
          return;
        }
        TimeGuard.forget();
      }
      // 서버 시각을 먼저 받고 (최대 3초) 게임 시계 · 방치 보상을 시작한다 (D-262)
      unawaited(
        TimeGuard.sync()
            .timeout(const Duration(seconds: 3), onTimeout: () => false)
            .whenComplete(() {
              if (!mounted ||
                  WidgetsBinding.instance.lifecycleState !=
                      AppLifecycleState.resumed) {
                return;
              }
              _start();
              _offerOffline();
            }),
      );
      // 알림 설정에서 돌아왔으면 (안내를 본 뒤 켰으면) 고마움 선물 (D-171)
      checkNotifyThanks(game).then((g) {
        if (g) save.saveLocal(game);
      });
      AudioService.instance.resumeMusic();
      DevLog.instance.record(game, 'start');
      _refreshSocial();
      unawaited(auth.upgradeLocalGuest());
      // 오래 켜 둔 앱도 새 버전을 알 수 있게 (30분에 한 번)
      // 원격 설정(최신 버전 코드 등)도 다시 받아 둔다 (Firebase 쪽에서 1시간에 한 번으로 제한)
      if (UpdateService.instance.checkDue) {
        RemoteTuning.load().whenComplete(
          () => Future.delayed(const Duration(seconds: 2), _checkUpdate),
        );
      }
    }
  }

  /// 저장을 통째로 바꿔 불러온 횟수 (열려 있던 방치 보상 창이 다른 저장에 보상을 더하지 않게).
  int _loadGen = 0;

  /// 광고가 덮어 앱이 뒤로 간 때 (다른 까닭이면 null).
  DateTime? _adPauseAt;

  /// 지금 떠 있는 (또는 곧 뜰) 방치 보상 창.
  _OfflineShow? _offline;

  /// 그 창만 닫는다. 위에 다른 창이 떠 있으면 맨 위 것이 대신 닫히고 이 창은 남던 것 (D-386).
  void _closeOffline(_OfflineShow o, [bool? result]) {
    final d = o.dialog;
    o.dialog = null;
    if (d == null || !d.mounted) return;
    final route = ModalRoute.of(d);
    if (route == null || !route.isActive) return;
    route.isCurrent
        ? Navigator.pop(d, result)
        : Navigator.of(d).removeRoute(route);
  }

  /// 다른 기기 · 클라우드 저장으로 바꿔 불러왔다: 그 저장 기준으로 방치 보상을 다시 (D-140).
  void _onCloudLoaded() {
    _loadGen++;
    final o = _offline;
    _offline = null;
    if (o != null) _closeOffline(o);
    _offerOffline();
  }

  /// 이보다 짧게 쉬고 왔으면 '쉬는 동안' 창 대신 알림 한 줄 (D-404).
  static const _offlineWindowFrom = Duration(minutes: 30);

  Future<void> _offerOffline() async {
    if (!auth.signedIn) return;
    final away = game.computeOffline();
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    // 사흘 넘게 쉬다 온 날의 환영 선물 (이미 넣었다, 한 번만). 보통 날은 null
    final back = game.takeBackGift();
    if (away == null && back == null) return;
    // 선물만 있고 모인 코인은 없는 날 (수입이 아직 없는 새 정원)
    var reward = away ?? const OfflineReward(Duration.zero, 0);
    // 기본 보상은 바로 넣고 저장한다 (창이 떠 있는 동안 앱이 꺼져도 잃지 않게, D-140).
    // 광고 두 배는 같은 만큼을 한 번 더.
    game.grantOffline(reward);
    save.saveLocal(game);
    // 창을 띄워 둔 채 나갔다 왔으면 창을 또 쌓지 않고 합쳐서 하나로 (D-386)
    final old = _offline;
    if (old != null) {
      if (old.adBusy) {
        old.extra += reward.coins;
        return;
      }
      final was = old.reward;
      reward = OfflineReward(
        was.away + reward.away,
        was.coins + reward.coins,
        full: was.full || reward.full,
        cap: reward.cap,
      );
      old.replaced = true;
      _closeOffline(old);
    }
    // 잠깐 쉬고 온 몇 분어치는 창 없이 (D-404): 코인이 날아 들어오고 알림 한 줄
    if (old == null && back == null && reward.away < _offlineWindowFrom) {
      await calmFrames(); // 앱을 막 켠 때는 첫 화면이 다 뜬 뒤에
      final at = _navKey.currentContext;
      if (!mounted || at == null || !at.mounted) return;
      TopToast.show(
        at,
        '[[coin]] +${fmt(reward.coins)}\n'
        '${tr('offline.time', {'time': fmtDuration(Duration(minutes: reward.away.inMinutes))})}',
      );
      game.showCoinsHome(reward.coins);
      return;
    }
    final gen = _loadGen;
    final o = _offline = _OfflineShow(reward);
    final adFree = widget.billing.adFree;
    Analytics.instance.log('offline_view', {
      'away': reward.away.inMinutes,
      'full': reward.full ? 1 : 0,
    });
    // 광고 두 배는 광고가 끝난 그 자리에서 바로 넣는다. 광고 보는 동안 앱이 뒤로 갔다 오며
    // 창이 닫히거나(다른 저장 불러오기 등) 하면 창이 닫힌 뒤 주던 두 배를 잃던 것 (D-243)
    Future<void> onAd(BuildContext ctx) async {
      // 광고가 없으면 다른 보상 버튼처럼 알리고 창을 그대로 둔다 (보상을 쓰지 않는다)
      if (o.adBusy) return;
      o.adBusy = true;
      // 아직 불러오는 중이면 기다린다고 먼저 알린다
      if (!widget.ads.rewardedReady) {
        TopToast.show(ctx, tr('toast.adLoading'));
      }
      final ok = await widget.ads.showRewarded(
        // 보상 알림이 몇 초 늦게 오는 광고가 있다: 창이 그대로 남은 듯 보이지 않게 알린다
        onClosed: () => Future.delayed(const Duration(milliseconds: 700), () {
          if (o.adBusy && ctx.mounted) {
            TopToast.show(ctx, tr('toast.adCheck'));
          }
        }),
      );
      o.adBusy = false;
      if (ok && !o.doubled) {
        o.doubled = true;
        game.grantOffline(reward);
        save.saveLocal(game);
        Analytics.instance.log('offline_x2', {'away': reward.away.inMinutes});
      }
      if (!ctx.mounted || o.dialog == null) {
        // 기다리는 동안 '받기' 로 닫았으면 그만큼은 이미 날아갔다
        if (ok) game.showCoinsHome(reward.coins * (o.done ? 1 : 2));
        return;
      }
      if (ok) {
        _closeOffline(o, true);
      } else {
        TopToast.show(ctx, tr('toast.adRetry'));
        Analytics.instance.adUnavailable();
        // 광고를 봤는데 보상이 안 온 경우 (D-243 · D-245)
        Analytics.instance.log('offline_x2_fail', {
          'ready': widget.ads.rewardedReady ? 1 : 0,
        });
      }
    }

    // 앱을 막 켠 때는 정원 · 그림을 불러오느라 바쁘다: 창 그림을 미리 풀고 화면이 잔잔해지면 띄운다 (D-386)
    // 홈 화면의 창(출석 선물 …)은 이 창 다음에 (D-404)
    HomeScreen.welcomePending = true;
    precacheDialog(ctx, const ['moon', 'coin', 'ad']);
    await calmFrames();
    // 기다리는 사이 새 창이 이어받았으면 그 창이 끈다
    if (mounted && _offline != null && _offline != o) return;
    HomeScreen.welcomePending = false;
    if (!mounted || _offline != o) return;
    if (!ctx.mounted) {
      _offline = null;
      return;
    }
    void onOpen(BuildContext d) => o.dialog = d;
    // 사흘 넘게 쉬다 온 날은 친구들이 반겨 주는 창 (D-360), 보통 날은 '쉬는 동안' 창
    final doubled = back != null
        ? await showWelcomeBack(
            ctx,
            game: game,
            friend: back.friend,
            coins: reward.coins,
            energy: back.energy,
            stars: back.stars,
            adFree: adFree,
            onOpen: onOpen,
            onAd: onAd,
          )
        : await showOfflineWelcome(
            ctx,
            reward: reward,
            adFree: adFree,
            offerAd: adFree || !game.onInstallDay,
            onOpen: onOpen,
            onAd: onAd,
          );
    o.dialog = null;
    if (_offline == o) _offline = null;
    // 새 창이 이어받았거나 그 사이 다른 저장을 불러왔다
    if (o.replaced || (gen != _loadGen && !o.doubled)) return;
    o.done = true;
    final x2 = o.doubled || doubled == true; // 두 배는 광고가 끝난 자리에서 이미 넣었다
    save.saveLocal(game);
    // 같은 금액을 창으로 또 보여 주지 않고, 코인이 위 코인 칸으로 날아간다
    final fly = reward.coins * (x2 ? 2 : 1) + o.extra;
    if (fly > 0) game.showCoinsHome(fly);
  }

  /// 결제 · 광고 보상 축하 창 (결제는 화면 밖에서 끝나므로 맨 위 내비게이터에 띄운다).
  /// 새싹 정원 패키지: 든 것을 모두 그림으로 보여 주고, 한정 의상은 바로 입힐지 묻는다 (D-229).
  Future<void> _starterThanks() async {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    final hours =
        Starter.boosts.values.fold(0, (a, b) => a + b.inMinutes) ~/ 60;
    final f = Friends.byId(Starter.outfitFriend);
    final look = Art.outfitArt(f, Starter.outfit);
    final canWear = game.friends.contains(f.id);
    final wear = await RewardPopup.showGoods(
      ctx,
      title: tr('reward.purchase'),
      goods: [
        Goods(
          Art.icon('garden_pass'),
          tr('starter.passShort', {'d': Starter.pass.inDays}),
        ),
        Goods(Art.icon('diamond'), '×${Starter.gems}'),
        Goods(Art.icon('energy_crate'), '×${Starter.energy}'),
        Goods(Art.icon('boost_bundle'), tr('starter.boostShort', {'h': hours})),
        Goods(Art.icon('season_fx'), tr('starter.effectShort')),
        Goods(
          look.available ? look : Art.icon('outfit'),
          tr('starter.outfitShort'),
        ),
      ],
      sub: canWear
          ? tr('starter.outfitAsk', {'name': friendName(f.id)})
          : tr('starter.thanks'),
      action: canWear ? tr('shop.wearOne') : null,
    );
    if (wear && game.wearOutfitAll(Starter.outfit, [f.id]) > 0) {
      sfx(Sfx.place);
      save.saveLocal(game);
    }
  }

  /// 정원 패스를 산 축하 (정기 결제 · 30일).
  void _celebratePass(String name, String sub) {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    RewardPopup.showGoods(
      ctx,
      title: tr('reward.purchase'),
      goods: [
        Goods(
          Art.frame('pass_join_hero').available
              ? Art.frame('pass_join_hero')
              : Art.icon('no_ads'),
          name,
        ),
      ],
      sub: sub,
    ).then((_) => _offerOtherPass());
  }

  /// 두 패스 가운데 하나를 샀으면 다른 하나의 할인을 한 번 보여 준다 (D-402).
  void _offerOtherPass() {
    final ctx = _navKey.currentContext;
    if (ctx == null || !ctx.mounted) return;
    showPassDeal(ctx, widget.billing, game);
  }

  /// 결제로 받은 재화: 그림 줄 + 지금 가진 다이아 (D-231, 저절로 닫히지 않는다).
  void _celebrateGoods(Reward r, {ArtRef? gemArt}) {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    RewardPopup.showGoods(
      ctx,
      title: tr('reward.purchase'),
      goods: goodsOf(r, gemArt: gemArt),
      sub: r.gems > 0 ? tr('goods.nowGems', {'n': fmtInt(game.gems)}) : null,
    );
  }

  // ---------------------------------------------------------------- 설정 / 계정

  void _snack(String code) {
    final ctx = _navKey.currentContext;
    if (ctx == null) return;
    TopToast.show(
      ctx,
      tr(code == 'already_linked' ? 'account.alreadyLinked' : 'account.error'),
    );
  }

  /// 로그인 · 계정 작업. 끝까지 됐으면 true (실패 · 취소면 false, 안내는 여기서).
  Future<bool> _guard(Future<void> Function() f) async {
    try {
      await f();
      return true;
    } on AuthException catch (e) {
      if (e.code == 'cancelled') return false;
      final ctx = _navKey.currentContext;
      if (e.code != 'already_linked' && ctx != null && ctx.mounted) {
        await showLoginFailed(ctx, auth, 'link', e);
      } else {
        _snack(e.code);
      }
      return false;
    }
  }

  Future<void> _signOut(BuildContext sheetCtx) async {
    Navigator.of(sheetCtx).pop();
    if (auth.isGuest) {
      // 게스트: 계정 · 진행은 이 기기에 그대로 두고 로그인 화면으로만 (다시 게스트로 시작하면 이어서)
      save.saveLocal(game);
      await save.upload(game);
      // 대기 중에는 클라우드 자동 업로드를 멈추고, 다시 들어오면 새로 붙인다 (같은 계정이라 묻지 않음)
      save.detach();
      _attachedUid = null;
      await auth.parkGuest();
      return;
    }
    // 마지막 업로드가 실제로 끝났을 때만 기기 데이터를 지운다
    if (!await save.upload(game)) {
      final ctx = _navKey.currentContext;
      if (ctx != null && ctx.mounted) {
        TopToast.show(ctx, tr('account.logoutFailed'));
      }
      return;
    }
    if (!await _guard(auth.signOut)) return;
    unawaited(GiftWatch.stop()); // 다른 계정 선물함을 계속 살피지 않게
    save.detach();
    await save.clearLocal();
    _attachedUid = null;
    _resetGame();
  }

  Future<void> _deleteAccount(BuildContext sheetCtx) async {
    final ok = await showDialog<bool>(
      context: sheetCtx,
      builder: (ctx) => GameDialog(
        content: IconText(tr('account.deleteConfirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: IconText(tr('common.cancel')),
          ),
          FilledButton(
            style: dangerButton(),
            onPressed: () => Navigator.pop(ctx, true),
            child: IconText(tr('account.deleteYes')),
          ),
        ],
      ),
    );
    if (ok != true || !sheetCtx.mounted) return;
    Navigator.of(sheetCtx).pop();
    // 지우는 동안 자동 업로드가 계정을 되살리지 않게 먼저 떼고, 실패하면 다시 붙인다 (D-140)
    save.detach();
    _attachedUid = null;
    if (!await _guard(auth.deleteAccount)) {
      _onAuthChanged();
      return;
    }
    await save.clearLocal();
    _attachedUid = null;
    _resetGame();
  }

  void _openSettings(BuildContext context) {
    showSettingsSheet(
      context,
      listen: Listenable.merge([auth, save]),
      version: widget.version,
      game: game,
      accountSection: () => Builder(
        builder: (sheetCtx) => AccountSection(
          auth: auth,
          save: save,
          onLinkGoogle: () => _guard(auth.signInGoogle),
          onLinkKakao: () => _guard(auth.signInKakao),
          onSignOut: () => _signOut(sheetCtx),
          onDelete: () => _deleteAccount(sheetCtx),
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    auth.removeListener(_onAuthChanged);
    _gameSub?.cancel();
    _stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([L10n.instance, auth]),
      builder: (context, _) => MaterialApp(
        navigatorKey: _navKey,
        onGenerateTitle: (_) => tr('app.title'),
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: L10n.instance.locale,
        supportedLocales: [for (final c in L10n.supported.keys) Locale(c)],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        // 업데이트 받는 중 · 다 받음 알약 (모든 화면 위)
        // 아무 곳이나 만지면 '손대는 중' (자동 정원 보너스는 1분 동안 안 만질 때만, D-059)
        // 좁은 폰은 360 폭 기준으로 그려 줄인다 (D-311)
        builder: (context, child) => DesignWidth(
          child: MediaQuery.withClampedTextScaling(
            // 휴대폰 글자 크기를 아주 크게 해도 게임 화면이 겹치지 않게 1.15배까지만 (D-077)
            maxScaleFactor: 1.15,
            // 일본어 글꼴(Mochiy Pop)은 글자 폭이 넓어 같은 칸에서 줄이 더 자주 바뀐다: 조금 작게 (D-105)
            child: _JaTextScale(
              child: Stack(
                children: [
                  if (child != null)
                    Listener(
                      behavior: HitTestBehavior.translucent,
                      onPointerDown: (d) {
                        game.noteInput();
                        SpendFloat.lastTap = d.localPosition;
                      },
                      child: child,
                    ),
                  UpdatePill(
                    onReadyTap: () {
                      final ctx = _navKey.currentContext;
                      if (ctx != null) showUpdateReady(ctx);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        home: !auth.ready
            ? const Scaffold(body: Center(child: CircularProgressIndicator()))
            : !auth.signedIn
            ? LoginScreen(auth: auth, onError: _snack)
            : HomeScreen(
                key: ObjectKey(game),
                game: game,
                ads: widget.ads,
                billing: widget.billing,
                openSettings: _openSettings,
                extraListenable: _homeListen,
                openFriends: social != null && social!.enabled
                    ? (ctx) => showFriendsSheet(
                        ctx,
                        social!,
                        game,
                        openSettings: _openSettings,
                      )
                    : null,
                socialBadge: () => social?.badge ?? false,
                myFace: () => social?.me?.avatar,
                onRing: () => social?.syncProfile(game, force: true),
              ),
      ),
    );
  }
}

/// 일본어일 때 글자 크기를 8% 줄인다 (D-105). 휴대폰 글자 크기 설정은 그대로 곱해진다.
class _JaTextScale extends StatelessWidget {
  const _JaTextScale({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (L10n.instance.lang != 'ja') return child;
    final base = MediaQuery.textScalerOf(context);
    return MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(base.scale(100) / 100 * 0.92)),
      child: child,
    );
  }
}

/// 그리는 화면 폭이 실제 화면 폭과 다르면 한 번 남긴다 (기종은 Crashlytics 가 함께 남긴다).
/// 분할 화면 · 접는 폰 바깥 화면은 정상인데도 다를 수 있어 기록만 하고 아무것도 바꾸지 않는다.
bool _screenReported = false;
void _checkScreen(String version) {
  if (_screenReported) return;
  final v = PlatformDispatcher.instance.implicitView;
  if (v == null) return;
  final p = v.physicalSize;
  final Size d;
  try {
    d = v.display.size;
  } catch (_) {
    return;
  }
  if (p.width <= 0 || d.width <= 0) return;
  final r = p.width / d.width;
  if ((r - 1).abs() < 0.05) return;
  _screenReported = true;
  unawaited(
    CrashService.issue('screen_mismatch', {
      'ratio': r.toStringAsFixed(2),
      'view': '${p.width.round()}x${p.height.round()}',
      'display': '${d.width.round()}x${d.height.round()}',
      'dpr': v.devicePixelRatio.toStringAsFixed(2),
      'version': version,
    }),
  );
}

/// 방치 보상 창 하나의 형편.
class _OfflineShow {
  _OfflineShow(this.reward);
  final OfflineReward reward;
  BuildContext? dialog;

  /// 광고를 부르거나 보거나 보상을 기다리는 중.
  bool adBusy = false;

  /// 두 배를 이미 넣었다.
  bool doubled = false;

  /// 창이 닫히고 코인이 날아갔다.
  bool done = false;

  /// 새 창이 이 창의 몫까지 이어받았다.
  bool replaced = false;

  /// 광고를 보는 동안 더 쌓인 코인 (이미 넣었다).
  double extra = 0;
}
