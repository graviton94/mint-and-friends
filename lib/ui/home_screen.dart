import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart'
    show SystemNavigator, SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import 'package:shared_preferences/shared_preferences.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/dress.dart';
import '../game/event_garden.dart';
import '../game/event_pass.dart';
import '../game/finale.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../game/reward_hold.dart';
import '../game/trips.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/ads_service.dart';
import '../services/audio_service.dart';
import '../services/billing_service.dart';
import 'board/board_view.dart';
import 'garden/field_gust.dart';
import 'garden/garden_scene.dart';
import 'garden/garden_screen.dart';
import 'meta_ui.dart';
import 'bundle_ui.dart';
import 'music_place.dart';
import 'offers_ui.dart';
import 'prompts_ui.dart';
import '../services/prompt_service.dart';
import 'cards_ui.dart';
import 'reveal_ui.dart';
import 'notice_ui.dart';
import 'trip_ui.dart';
import 'decor_ui.dart';
import 'dress_ui.dart';
import 'event_ui.dart';
import 'story_ui.dart';
import 'field_ui.dart';
import 'guest_offer.dart';
import 'finale_ui.dart';
import 'levelup_ui.dart';
import 'next_way_ui.dart';
import 'renew_ui.dart';
import 'share_card.dart';
import 'area_done_ui.dart';
import 'area_reveal_ui.dart';
import 'share_flow.dart';
import 'sheets.dart';
import 'theme.dart';
import 'tomorrow_ui.dart';
import 'tutorial.dart';
import '../game/tuning.dart';
import '../services/analytics_service.dart';
import 'widgets/deal_ui.dart';
import 'widgets/fit_line.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/frame_box.dart';
import 'widgets/offer_parts.dart';
import 'widgets/one_liner.dart';
import 'widgets/tap_guard.dart';
import 'widgets/top_toast.dart';
import 'widgets/confetti.dart';
import 'widgets/why_tap.dart';
import 'widgets/reward_fly.dart';
import 'widgets/reward_popup.dart';
import 'widgets/stage_band.dart';

/// 메인 화면. 배치(위→아래): HUD / 정원 창(남는 높이 전부) / 정원 도구줄 / 부탁 / 머지 보드 / 정보 줄 / 광고·바구니.
/// 배너 광고는 두지 않는다 (보상형 · 전면만).
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.game,
    required this.ads,
    required this.billing,
    required this.openSettings,
    this.extraListenable,
    this.openFriends,
    this.socialBadge = _noBadge,
    this.myFace,
    this.onRing,
  });

  /// 친구들에게 보이는 내 아이콘 · 테두리를 바꿨을 때 (소셜이 없으면 null, D-446).
  final String? Function()? myFace;
  final VoidCallback? onRing;

  static bool _noBadge() => false;

  /// 친구(소셜) 화면 열기. 소셜 기능이 없으면 null (메뉴에서 숨김).
  final void Function(BuildContext context)? openFriends;

  /// 친구 쪽에 확인할 것이 있는지 (받을 선물 등) → 메뉴 빨간 점.
  final bool Function() socialBadge;
  final GameState game;
  final AdsService ads;
  final BillingService billing;
  final void Function(BuildContext context) openSettings;
  final Listenable? extraListenable;

  /// 앱 쪽(main.dart)에서 띄우는 '쉬는 동안' 창이 곧 뜬다 (D-404): 홈 화면의 창은 그 뒤에.
  static bool welcomePending = false;

  /// 홈 화면이 한가할 때 권하는 창을 차례로 (D-404). 홈 화면이 없으면 null.
  static void Function(String id, Future<bool> Function() show)? ask;

  /// 홈 화면이 한가할 때 한 번 (D-404). 홈 화면이 없으면 null.
  static void Function(VoidCallback f)? idle;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// 점검용 (D-108): 홈 화면의 창을 이름으로 열어 본다 (줄바꿈 · 작은 화면 테스트).
abstract interface class HomeDebug {
  Map<String, VoidCallback> debugDialogs();
}

class _HomeScreenState extends State<HomeScreen> implements HomeDebug {
  StreamSubscription<GameEvent>? _sub;
  final List<_Toast> _toasts = [];

  // 부스트 (D-246): 에너지 절약 '무료!' 글자 · 끝 알림 카드
  final List<int> _freePops = [];
  int _freePopId = 0;
  DateTime _lastFreePop = DateTime(2000);
  ({BoostKind kind, double gain, int id})? _boostEnd;
  int _boostEndId = 0;

  int _toastId = 0;
  late int _viewArea;
  int? _selected;
  DateTime? _backAt;
  final List<LevelUpEvent> _levelUps = [];
  bool _levelDialogOpen = false;

  GameState get game => widget.game;

  @override
  Map<String, VoidCallback> debugDialogs() {
    final itemCell = game.board.indexWhere((it) => it != null && !it.isBubble);
    return {
      // 길 놓기 확인 창 (D-223)
      'path': _buildPath,
      // 첫날 부탁 별을 다 받았을 때 알림 (D-208)
      'firstDayStars': () => _toast(tr('toast.firstDayStars')),
      // 반짝 아이템 첫 설명 카드 (3줄, D-159)
      'specialGift': () =>
          _onEvent(SpecialFoundEvent(itemCell, 1, first: true)),
      'specialRainbow': () =>
          _onEvent(SpecialFoundEvent(itemCell, 2, first: true)),
      'levelUp': () {
        _levelUps.add(
          LevelUpEvent(game.level, [Feature.values.last], 123456, 12, 30, 15),
        );
        _showLevelUps();
      },
      // 레벨마다 하나씩 (D-327): 연못 소개 + 다음 레벨 한 줄
      'levelUpPond': () {
        _levelUps.add(LevelUpEvent(4, [Feature.coinBag], 1234, 12, 30, 15));
        _showLevelUps();
      },
      'firstPick': () => popDialog<void>(
        context: context,
        builder: (_) => Material(
          type: MaterialType.transparency,
          child: FirstDecorPick(
            decors: Garden.areaAt(0).decor.take(GameState.firstPicks).toList(),
            cost: 3,
            onPick: (_) {},
          ),
        ),
      ),
      'mintLines': () => popDialog<void>(
        context: context,
        builder: (_) => Material(
          type: MaterialType.transparency,
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final k in const [
                    'pick.0',
                    'pick.1',
                    'pick.2',
                    'guide.upItem',
                    'guide.upButton',
                    'guide.upBuy',
                    'guide.upDone',
                  ]) ...[
                    CoachSay(
                      text: tr(k, {
                        'name': itemName(Chains.item(Chain.flower, 1)),
                      }),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
      // 고른 아이템 창 (D-326): 강화할 코인이 있을 때 · 없을 때
      'itemBar': () => setState(() => _selected = itemCell),
      'itemBarPoor': () {
        game.coins = 0;
        setState(() => _selected = itemCell);
      },
      'energy': _energyDialog,
      'energyLow': () {
        game.energy = 0;
        _energyDialog();
      },
      'event': () {
        EventPass.debugEvent ??= EventPass.events.first;
        game.currentEvent;
        game.eventStep = 6;
        game.claimEventStep(0, premium: false);
        showEventSheet(context, widget.billing, game, watchAd: _rewardedCapped);
      },
      'diary': () => showDiaryPage(context, 5, found: true),
      'storyIntro': () => showStoryIntro(context, game),
      'episodeStart': () => showEpisodeScene(context, 'kwak'),
      'episodeDone': () => showEpisodeScene(context, 'pposong', done: true),
      'eventStory': () =>
          showEventStory(context, game, EventPass.events.first, '2'),
      'diarySheet': () {
        game.diaryFound.addAll([0, 1, 2]);
        showDiarySheet(context, game);
      },
      'msOffer': () {
        game.milestoneKey = 'lv:20';
        game.milestoneUntil = game.now.add(const Duration(hours: 5));
        showMilestoneOffer(context, widget.billing, game);
      },
      'gift': () => _giftDialog(itemCell),
      'xp': _xpInfo,
      'income': _incomeInfo,
      'seasonSet': () => _seasonSetDialog(2, 0),
      'quota': () => _quotaDialog(game.friends.first),
      'allDone': _allDoneDialog,
      'quotaTotal': _quotaTotalDialog,
      'vault': () => _vaultDialog(GameConfig.coinCells),
      'bubble': () => _bubbleFlow(itemCell),
      'restHint': _restHint,
      'eventEnter': () {
        final ev = EventPass.debugEvent ??= EventPass.events.first;
        game.markEventNotice(ev.id);
        if (game.eventGardenActive case final g?) _enterEvent(ev, g);
      },
      'visitor': _visitorFlow,
      'order': () => _orderInfo(0),
      'newArea': () => showNewAreaDialog(context, game, game.currentArea),
      'newBasket': () => showNewBasketDialog(context, [1]),
      'mergeBasket': () => showNewBasketDialog(context, [4]),
      'renewConfirm': _renew,
      'renewSure': () => showRenewSure(context, game, ad: true, adFree: false),
      'renewParty': () => showRenewParty(
        context,
        game,
        RenewGift(
          round: 1,
          seeds: 4,
          gems: Renewal.giftGems + Renewal.firstGiftGems,
          energy: Renewal.giftEnergy,
          boost: BoostKind.lucky,
          card: () {
            final c = PhotoCards.roll(
              Random(5),
              PhotoCards.looks(),
              PhotoCards.backgrounds(),
            );
            return PhotoCard(c.friend, c.look, c.bg, CardGrade.shiny, c.effect);
          }(),
          cardCount: 1,
          newBadge: 1,
          keepsake: Renewal.keepsakeAt(1),
        ),
      ),
      'seed': () => showSeedSheet(context, game),
      'gardenAlbum': () => showGardenAlbum(context, game),
      'fieldView': () => setState(() => _viewArea = FieldGarden.view),
      'share': () => showShareDialog(context, game, ShareKind.garden),
      for (final m in game.mail.take(3))
        'mail:${m.id}': () => showMailDetail(context, game, m),
    };
  }

  /// 광고 없이 보상: 구독 또는 기간제 정원 패스 (새싹 정원 패키지).
  bool get adFree => widget.billing.adFree || game.passActive;

  /// 작은 창들의 무대 배경: 지금 꾸미는 정원 (D-387). 앞줄 장식은 주인공 자리라 뺀다.
  Widget _yard(double w, double h) {
    final a = game.currentArea;
    return GardenShot(
      game: game,
      area: a,
      width: w,
      height: h,
      zoom: 1,
      hide: {
        for (final (i, d) in Garden.areaAt(a).decor.indexed)
          if (d.y > 0.6) i,
      },
    );
  }

  @override
  void initState() {
    unawaited(Analytics.instance.funnel('home_view'));
    super.initState();
    StageBand.yard = _yard;
    RewardFly.target = _flyTarget;
    RewardFly.hold = _flyHold;
    _armIdle();
    // 대표 정원이 있으면 그 구역부터 (D-224)
    _viewArea = game.homeArea;
    // 졸업 정원 모양은 이 게임 상태에서 (정원 창 이름표 · 크게 보기가 Garden.areaAt 으로 찾는다)
    FieldGarden.area = () => game.fieldArea;
    _sub = game.events.listen(_onEvent);
    game.addListener(_checkNewTips);
    _seenDay = game.dayKey;
    _resume = AppLifecycleListener(
      // 서버 시각을 다시 받은 뒤에 (main.dart, 최대 3초)
      onResume: () =>
          _whenIdle(_newDayCheck, delay: const Duration(milliseconds: 3600)),
    );
    HomeScreen.ask = _ask;
    HomeScreen.idle = _whenIdle;
    game.addListener(_syncTutorial);
    _goalAt = _goalNow;
    game.addListener(_checkGoal);
    _loadTutorial();
  }

  @override
  void dispose() {
    _firstStars?.cancel();
    if (RewardFly.hold == _flyHold) RewardFly.target = RewardFly.hold = null;
    if (HomeScreen.ask == _ask) {
      HomeScreen.ask = null;
      HomeScreen.idle = null;
    }
    _askT?.cancel();
    _askRest?.cancel();
    for (final t in _idles) {
      t.cancel();
    }
    _goalHold?.cancel();
    _guestRest?.cancel();
    _idleT?.cancel();
    _focusT?.cancel();
    if (StageBand.yard == _yard) StageBand.yard = null;
    game.removeListener(_checkNewTips);
    _resume.dispose();
    game.removeListener(_syncTutorial);
    game.removeListener(_checkGoal);
    _sub?.cancel();
    super.dispose();
  }

  // ---------------------------------------------------------------- 이벤트

  // 새 쪽지 알림: 잠깐 모아서 한 번에 ('~의 편지가 도착했어요' / '새 쪽지가 n통 왔어요')
  final List<Mail> _newMail = [];
  void _mailArrived(Mail m) {
    _newMail.add(m);
    if (_newMail.length > 1) return;
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!mounted) return;
      final list = [..._newMail];
      _newMail.clear();
      if (list.isEmpty) return;
      sfx(Sfx.unlock);
      // 누르면 쪽지로 (D-144): 한 통이면 그 쪽지, 여러 통이면 쪽지함
      if (list.length > 1) {
        _toast(
          tr('toast.mailMany', {'n': list.length}),
          onTap: () => showMailSheet(context, game),
        );
        return;
      }
      final m = list.single;
      _toast(
        onTap: () {
          // 이미 지워졌으면 쪽지함으로
          if (game.mail.any((x) => x.id == m.id)) {
            showMailDetail(context, game, m);
          } else {
            showMailSheet(context, game);
          }
        },
        isPassMail(m)
            ? tr('toast.mailPass')
            : m.id.startsWith('update-')
            ? tr('toast.mailUpdate')
            : m.kind == MailKind.notice && m.from == 'team'
            ? tr('toast.mailNotice')
            : tr('toast.mailFrom', {'name': mailFrom(m)}),
      );
    });
  }

  void _onEvent(GameEvent e) {
    switch (e) {
      case CoinsHomeEvent(:final coins):
        final r = Reward(coins: coins.round());
        setState(() => _held = _plus(_held, r));
        final box = _rectOf(_kGarden);
        _flyFrom(box?.center ?? Offset.zero, 74, r, n: 7, ms: 750);
      // 반짝 아이템 (D-150)
      case SpecialMergeEvent(:final cell, :final reward, :final rainbow):
        // 판 위 그 칸에서 터지는 연출은 BoardView 가 맡는다 (D-159). 여기서는 소리와 보상이 날아가는 것만
        sfx(rainbow ? Sfx.mergeBig : Sfx.open);
        if (reward != null) {
          // 보상은 이미 들어왔지만, 그림이 날아가 닿을 때 숫자가 오르게
          setState(() => _held = _plus(_held, reward));
          Future.delayed(const Duration(milliseconds: 450), () {
            if (mounted) _flyReward(cell, reward);
          });
          // 대박 (코인 + 에너지 함께, 선물 4%, D-189): 크게 알린다
          if (reward.coins > 0 && reward.energy > 0) {
            Future.delayed(const Duration(milliseconds: 700), () {
              if (!mounted) return;
              sfx(Sfx.levelup);
              haptic(Haptic.big);
              TopToast.celebrate(
                context,
                art: ArtImage(Art.icon('gift'), size: 58),
                title: tr('special.jackpotTitle'),
                sub:
                    '[[coin]]+${fmt(reward.coins.toDouble())}  [[energy]]+${reward.energy}',
              );
            });
          }
          // 다이아는 드물어서 크게 (선물 3%)
          if (reward.gems > 0) {
            Future.delayed(const Duration(milliseconds: 700), () {
              if (!mounted) return;
              sfx(Sfx.levelup);
              TopToast.celebrate(
                context,
                art: ArtImage(Art.icon('diamond'), size: 58),
                title: tr('special.gemTitle'),
                sub: '[[diamond]]+${reward.gems}',
              );
            });
          }
        }
      case SpecialFoundEvent(
        :final cell,
        :final kind,
        :final first,
        :final auto,
      ):
        sfx(Sfx.unlock, soft: auto);
        if (!auto) haptic(Haptic.tap);
        final it = game.board[cell];
        // 처음 나온 종류만 설명 카드 (그 뒤로는 판 위 연출만)
        if (it != null && first) {
          Future.delayed(const Duration(milliseconds: 500), () {
            if (!mounted) return;
            TopToast.celebrate(
              context,
              art: SpecialArt(
                kind: kind,
                art: Art.item(it.chain, it.level),
                size: 56,
              ),
              title: tr(
                kind == 1 ? 'special.foundGift' : 'special.foundRainbow',
              ),
              sub: tr(
                kind == 1
                    ? 'special.foundGift.sub'
                    : 'special.foundRainbow.sub',
              ),
              note: tr(
                kind == 1
                    ? 'special.foundGift.note'
                    : 'special.foundRainbow.note',
              ),
            );
          });
        }
      case DiscoveryEvent(:final chain, :final level, :final bonus):
        // 새 단계 발견은 판에서 가장 중요한 순간: 소리 · 쿵쿵 진동 (D-190)
        sfx(level >= Chains.maxLevel(chain) ? Sfx.levelup : Sfx.unlock);
        haptic(Haptic.double);
        final d = Chains.item(chain, level);
        // 첫 안내 중에는 카드를 띄우지 않는다 (D-323: 눌러야 할 말풍선을 가렸다)
        if (_tut == _tutDone)
          TopToast.celebrate(
            context,
            art: ArtImage(Art.item(d.chain, d.level), size: 58),
            title: tr('discover.title'),
            brief: true,
            sub: '${itemName(d)}  [[coin]]+${fmt(bonus)}',
          );
        // 체인의 마지막 단계(전설 아이템)를 처음 만들었다: 자랑 카드
        if (level >= Chains.maxLevel(chain)) {
          // 레벨업 등 다른 창과 겹치지 않게 (D-140)
          _whenIdle(
            () => showShareDialog(
              context,
              game,
              ShareKind.legendary,
              chain: chain,
            ),
            delay: const Duration(milliseconds: 1200),
          );
        }
      case MaxMergeEvent(:final payout):
        sfx(Sfx.mergeBig);
        // 코인으로 터지는 순간 (_TopMergeFx)
        Future.delayed(const Duration(milliseconds: 580), () {
          if (mounted) sfx(Sfx.coin);
        });
        _toast(tr('toast.maxMerge', {'coins': fmt(payout)}));
      case OrderDeliveredEvent(
        :final friendId,
        :final stars,
        :final coins,
        :final affectionUp,
        :final xp,
      ):
        sfx(Sfx.deliver);
        haptic(Haptic.tap);
        _tutorialEvent(e);
        final done = game.quotaActive && game.starOrdersLeft(friendId) == 0;
        final thanks = stars > 0
            // 받은 코인도 보여 준다 (D-146: 판에서 빠진 수입보다 많이 받았다는 게 보이게)
            ? tr('toast.thanks', {
                'emoji': friendToken(friendId),
                'coins': fmt(coins),
                'stars': stars,
              })
            : tr('toast.thanksCoins', {
                'emoji': friendToken(friendId),
                'coins': fmt(coins),
              });
        // 하트도 같은 한 줄에 (D-323: 하트가 자주 올라 알림 둘이 정원을 가렸다)
        final heart = affectionUp ? '  [[heart]]+1' : '';
        // 총량(D-230)이면 한 친구의 '오늘 끝' 알림은 없다 (모두 끝나면 창 하나)
        final quota = done && stars > 0 && !game.quotaTotal
            ? tr('toast.quotaDone', {'name': friendName(friendId)})
            // 첫날 부탁 별을 막 다 받았을 때 (D-208): 부탁은 계속 오지만 코인만
            : game.firstDayStarsDone && stars > 0
            ? tr('toast.firstDayStars')
            : '';
        // 한 줄 알림에 다 붙이면 글씨가 너무 작아지고, 줄바꿈한 '오늘 끝' 문구는 잘려 안 보였다 (D-146)
        // 전달 한 번에 알림은 최대 둘 (D-211: 고마워 · 호감도 · 오늘 끝 · 축하 카드가 한꺼번에 떠 지저분했다)
        _lastDeliverAt = DateTime.now();
        // 친구가 직접 고맙다고 하고 별은 별 칸으로 날아간다 (D-344). 친구가 안 보일 때만 한 줄 알림
        final at = _toLocal(_spots.at?.call(friendId));
        if (at == null) {
          _toast('$thanks  [[xp]]+$xp$heart');
        } else if (stars > 0) {
          final r = Reward(stars: stars);
          setState(() => _held = _plus(_held, r));
          Future.delayed(const Duration(milliseconds: 420), () {
            if (mounted) _flyFrom(at, 46, r, n: min(3, stars), ms: 520);
          });
        }
        if (!game.ordersDoneToday) _allDoneShown = false;
        final allDone = game.ordersDoneToday && !_allDoneShown;
        // 오늘 다 끝났으면 창 하나가 알려 주니 '오늘 끝' 한 줄은 뺀다
        if (!allDone && quota.isNotEmpty) _toast(quota.trim());
        // 오늘 부탁이 모두 끝나면 한 번만 알려 준다 (이후엔 정원의 작은 아이콘)
        if (allDone) {
          _allDoneShown = true;
          _whenIdle(_allDoneDialog, delay: const Duration(milliseconds: 900));
        }
      case EventDecorEvent(:final garden, :final slot, :final done):
        // 이벤트 정원 장식 (D-240): 일반 장식과 같은 축하. 다 꾸미면 카드 뒤 원래 구역으로
        sfx(Sfx.place);
        haptic(Haptic.big);
        _showPlaced(garden.view, [slot]);
        setState(() => _viewArea = garden.view);
        if (done) {
          _eventGardenDone(garden.view);
        } else {
          if (game.eventActDue != null) {
            _sceneAt = DateTime.now();
            _storyNext(_playEventActs);
          }
          _decorThanks(garden.view, [slot]);
        }
      case ViewAreaEvent(:final area):
        Navigator.of(context).popUntil((r) => r.isFirst);
        setState(() => _viewArea = area);
      case DecorPlacedEvent(:final area, :final slot):
        sfx(Sfx.place);
        haptic(Haptic.big);
        // 정원에 솟아오르는 모습을 먼저 보고 (D-323), 광고 · 이야기가 지나간 뒤 축하 창 (D-386)
        _showPlaced(area, [slot]);
        setState(() => _viewArea = area);
        // 튜토리얼을 건너뛰어 미뤄 둔 첫 만남 일기는 첫 장식 뒤에 (D-211)
        if (_tut == _tutDone && !game.storyIntroSeen) {
          _whenIdle(() {
            if (!game.storyIntroSeen) showStoryIntro(context, game);
          }, delay: const Duration(milliseconds: 2400));
        }
        // 첫 장식은 민트의 말로 축하한다 (튜토리얼)
        if (_quiet(area)) {
          _quietRest();
        } else if (_tut == _tutDone) {
          _decorThanks(area, [slot]);
        } else {
          _whenIdle(_restAd);
        }
      case DecorBulkEvent(
        :final area,
        :final slots,
        :final back,
        :final completed,
      ):
        // 꾸미기 한 번에 (D-287): 놓은 장식을 그림 줄로 한 번에 축하, 광고도 한 번
        sfx(Sfx.place);
        haptic(Haptic.big);
        setState(() => _viewArea = area);
        if (completed == null) {
          _showPlaced(area, slots);
          if (_quiet(area)) {
            _quietRest();
          } else {
            _decorThanks(area, slots, back: back);
          }
          break;
        }
        // 다 꾸몄으면 놓은 것을 먼저 보여 주고 완성 축하로 잇는다.
        // 축하 창이 닫힐 때까지 일기 · 새 친구 창은 기다린다 (_whenIdle)
        _areaFlow = true;
        // 정원에 한꺼번에 솟아오르는 모습을 먼저 보고 (D-323)
        Future.delayed(const Duration(milliseconds: 1500), () async {
          if (!mounted) return;
          if (!_quiet(area)) {
            await _showBought([for (final i in slots) (area, i)], back);
          }
          if (!mounted) return;
          _areaFlow = false;
          if (_tut == _tutDone && !game.storyIntroSeen) {
            showStoryIntro(context, game);
          }
          _onEvent(completed);
        });
      case FriendJoinedEvent(:final friendId):
        _sceneAt = DateTime.now();
        // 새 친구는 알림 한 줄로 지나가지 않게 환영 창으로 소개한다 (D-206)
        haptic(Haptic.big);
        // 세이지는 이야기 장면으로 만난다 (D-315)
        if (friendId == 'dubu' && !game.eventStorySeen.contains('meet:1')) {
          _storyNext(() => showSageScene(context, game));
        } else {
          _storyNext(() => showFriendJoined(context, friendId));
        }
        // 첫 회차는 바질을 만나고 연못을 조금 꾸며 본 뒤에: 그달 이벤트가 먼저, 파는 창은 쉬고 나서 (D-462)
        _eventSoon();
        if (game.starterDue) _starterSoon();
      case ScrapFoundEvent():
        _sceneAt = DateTime.now();
        _storyNext(() async {
          if (game.scrapDue) await showScrapScene(context, game);
        });
      case MidSceneEvent():
        _sceneAt = DateTime.now();
        _storyNext(_playMid);
      case FriendBackEvent(:final friendId):
        _toast(
          tr('toast.friendBack', {
            'emoji': friendToken(friendId),
            'name': friendName(friendId),
          }),
        );
      case MaxGiftEvent(:final friendId, :final coins, :final stars):
        sfx(Sfx.deliver);
        _toast(
          stars > 0
              ? tr('toast.giftMaxStars', {
                  'emoji': friendToken(friendId),
                  'stars': stars,
                  'coins': fmt(coins),
                })
              : tr('toast.gift2', {
                  'emoji': friendToken(friendId),
                  'coins': fmt(coins),
                }),
        );
      case StampEvent(:final n):
        // 출석 도장 (D-267): 알림 대신 출석판을 열고 그 칸에 도장을 찍는다
        _stampPending = true;
        // 민트가 알려 주는 동안에는 덮지 않는다 (D-404)
        void stamp() {
          if (_tut != _tutDone) return _whenIdle(stamp);
          _stampPending = false;
          sfx(Sfx.open);
          showCheckInSheet(context, game, stampAt: n - 1);
        }
        if (game.inFirstYard) {
          _ask(
            'stamp',
            () async {
              stamp();
              return true;
            },
            gap: 6,
            offer: false,
          );
          break;
        }
        _afterDeliver(
          () => _whenIdle(stamp, delay: const Duration(milliseconds: 500)),
        );
      // 재단장 카드는 졸업 파티가 직접 보여 준다 (D-252)
      case CardEvent(source: 'card.src.renew'):
        break;
      // 여행 카드는 여행 결과 창이 보여 준다 (D-449: 여행 창을 닫으면 또 뜨던 것)
      case CardEvent(source: 'card.src.trip'):
        break;
      // 손님 카드는 선물 받은 창이 함께 보여 준다 (D-455)
      case CardEvent(source: 'card.src.guest'):
        break;
      // 패스 카드는 패스를 산 직후 창이 보여 준다 (D-465)
      case CardEvent(source: 'card.src.eventPass'):
        break;
      // 엔딩 카드는 엔딩 마지막 창이 보여 준다 (D-437)
      case CardEvent(source: 'card.src.ending'):
        break;
      case CardEvent(:final card, :final count, :final source):
        // 사진 카드 (D-239): 도장 알림이 지나간 뒤, 다른 창이 다 닫히면 카드가 뒤집히며 나온다
        void reveal() {
          // 7번째 도장 카드는 출석판이 먼저 뜬 뒤에 (D-272, 다른 창이 길게 열려 있으면 순서가 뒤바뀌던 것)
          if (source == 'card.src.stamp' && _stampPending) {
            _whenIdle(reveal, delay: const Duration(milliseconds: 400));
            return;
          }
          showCardOpening(
            context,
            card,
            count: count,
            owned: game.cards,
            source: tr(source),
            onAlbum: () => showCardAlbum(context, game),
          );
        }

        _afterDeliver(
          () => _whenIdle(
            reveal,
            delay: Duration(
              milliseconds: source == 'card.src.stamp' ? 2600 : 900,
            ),
          ),
        );
      case DressEvent(:final got):
        _dressGot(got);
      case OrderMilestoneEvent(:final count, :final gems):
        sfx(Sfx.unlock);
        _afterDeliver(
          () => TopToast.celebrate(
            context,
            art: ArtImage(Art.icon('diamond'), size: 52),
            title: tr('milestone.title', {'n': count}),
            sub: '[[diamond]] +$gems',
          ),
        );
      case PiggyEvent(:final full):
        sfx(Sfx.unlock);
        _afterDeliver(
          () => TopToast.celebrate(
            context,
            art: ArtImage(
              Art.icon('piggy').available
                  ? Art.icon('piggy')
                  : Art.icon('dia_basket'),
              size: 52,
            ),
            title: tr(full ? 'piggy.fullToast' : 'piggy.readyToast'),
            sub: '[[diamond]] ${fmtInt(game.piggyGems)}',
          ),
        );
      case EventStepEvent(:final step):
        sfx(Sfx.unlock);
        final def = game.currentEvent;
        // 정원이 있는 달은 이야기가 정원 꾸미기를 따라간다 (D-354)
        if (def != null &&
            !game.eventStoryByGarden &&
            (step == 10 || step == 20)) {
          final act = step == 10 ? '1' : '2';
          if (!game.eventStorySeen.contains('${def.id}:$act')) {
            _whenIdle(() {
              if (!game.eventStorySeen.contains('${def.id}:$act')) {
                showEventStory(context, game, def, act);
              }
            });
          }
        }
        // 하루 한 칸: 도장을 찍고 그 자리에서 바로 받는다 (D-465)
        if (def != null) {
          _afterDeliver(
            () => _whenIdle(() {
              if (game.eventStep == step && game.eventClaimable > 0) {
                showEventDay(
                  context,
                  game,
                  def,
                  onPass: () => showEventSheet(
                    context,
                    widget.billing,
                    game,
                    watchAd: _rewardedCapped,
                    tab: 2,
                  ),
                );
              }
            }, delay: const Duration(milliseconds: 700)),
          );
        }
      case EpisodeEvent(
        :final friendId,
        :final step,
        :final done,
        :final second,
      ):
        // 다음 토막이 열리는 친구 레벨을 함께 알려 준다 (D-352)
        final at = game.nextEpisodeLevel(friendId);
        final next = at == null ? null : tr('ep.next', {'n': at});
        void part(String sub, [String? note]) => TopToast.celebrate(
          context,
          art: ArtImage(Art.friend(Friends.byId(friendId)), size: 52),
          // 두 번째 이야기는 저마다 제목이 있다 (D-365)
          title: second
              ? '${tr('ep2.$friendId.t')} ${step + 1}/4'
              : tr('ep.progress', {
                  'name': friendName(friendId),
                  'n': step + 1,
                }),
          sub: sub,
          note: note,
          slow: step > 0,
        );
        if (step == 0 || done) {
          _whenIdle(() async {
            await showEpisodeScene(
              context,
              friendId,
              done: done,
              second: second,
              next: at,
            );
            if (!done && next != null && mounted) part(next);
          });
        } else {
          sfx(Sfx.unlock);
          part(tr('${second ? 'ep2' : 'ep'}.$friendId.$step'), next);
        }
      case DiaryEvent(:final page):
        // 정원 완성 축하가 바로 이어서 보여 준다 (D-356). 축하가 없었으면 다른 창이 다 닫힌 뒤
        _diaryDue = page;
        _whenIdle(() async {
          final gift = await _playChapterEnd();
          if (mounted && !gift.isEmpty) {
            RewardPopup.show(context, gift, title: tr('diary.reward'));
          }
        });
      case MilestoneOfferEvent():
        // 레벨업 · 새 구역 창이 다 닫힌 뒤에 (창이 겹치지 않게)
        // 새 정원의 첫 만남 장면보다 먼저 떴다 (D-404): 한참 놀고 나서 (24시간 열려 있다)
        _ask('milestone', () async {
          // 바질을 만나기 전에는 다음에 켰을 때 (D-462)
          if (!game.milestoneNew || game.beforeBasil) return false;
          await _showMilestone();
          return true;
        }, gap: 40);
      case RenewEvent():
        sfx(Sfx.levelup);
      case SeasonSetEvent(:final area, :final style):
        sfx(Sfx.levelup);
        setState(() => _viewArea = area);
        _whenIdle(
          () => _seasonSetDialog(area, style),
          delay: const Duration(milliseconds: 600),
        );
      case LandmarkDueEvent(:final area):
        // 장식 8개 다음은 랜드마크 (D-394): 민트가 마지막 하나를 알려 준다
        _whenIdle(() {
          if (!game.landmarkDue || game.currentArea != area) return;
          final name = tr('landmark.${Landmarks.idOf(area)}');
          _mintSays(tr('landmark.last', {'name': name}));
        }, delay: const Duration(milliseconds: 1900));
      case AreaCompletedEvent(:final area, :final first):
        _areaFlow = true;
        haptic(Haptic.big);
        // 정원 완성 축하 → 원하면 자랑 카드 (D-344). 카드는 누르면 그린다
        // (축하하는 동안 큰 그림을 그려 두느라 애니메이션이 멈칫했다, D-393)
        Future.delayed(const Duration(milliseconds: 1700), () async {
          if (!mounted) return;
          // 다시 찾은 정원의 짧은 장면 (D-365). 이번에 일기를 찾았으면 마무리 이야기가 먼저
          final again = first || _diaryDue != null
              ? null
              : game.revisitDue(area);
          final ending = _diaryDue != null || again != null;
          final share = await showAreaDone(context, game, area, next: !ending);
          if (share && mounted) {
            await showShareDialog(context, game, ShareKind.area, area: area);
          }
          if (!mounted) return;
          // 마무리 이야기가 있는 구역은 꾸미기 창을 닫아 장면이 바로 이어지게 (D-317)
          if (ending) Navigator.of(context).popUntil((r) => r.isFirst);
          // 사진 속으로 들어가 바로 마무리 이야기 (D-356: 사이에 홈 화면이 1초 넘게 보였다)
          final gift = await _playChapterEnd();
          if (again != null && mounted) {
            await showMidScene(context, game, again);
          }
          if (!mounted) return;
          setState(() => _viewArea = game.currentArea);
          // 완성한 정원을 실컷 구경한다 (D-403): 다음 정원 창은 '길 놓기'를 누르거나 한참 뒤에
          // 다시 찾은 정원은 잠깐만 (D-404)
          _enjoyUntil = DateTime.now().add(
            _quiet(area) ? const Duration(seconds: 4) : _enjoy,
          );
          if (!gift.isEmpty) {
            RewardPopup.show(context, gift, title: tr('diary.reward'));
          }
          _areaFlow = false;
          // 마지막 이야기가 '씨앗을 보러 가자!' 로 끝난다: 바로 모두의 꽃으로 (D-436)
          if (ending && game.bloomHere && game.bloom == 0) {
            _whenIdle(_openBloom);
          } else if (game.areaFull && !_quiet(area)) {
            _whenIdle(
              () => _mintSays(tr(game.atRoadEnd ? 'way.mintEnd' : 'way.mint')),
            );
          }
          // 리뷰는 두 번째 구역부터 (D-221)
          if (area >= 1) _askReview();
        });
      case PathBuiltEvent(:final area, :final first):
        _areaFlow = true;
        sfx(Sfx.levelup);
        haptic(Haptic.big);
        // 다음 정원으로: 꽃잎 바람이 쓸고 지나가는 사이에 바뀌고, 이어서 공개 장면 (D-276).
        // n회차에 다시 찾은 정원도 생략하지 않는다 (D-277): '다시 찾아온 정원' 꼬리표로.
        final again = !first || Garden.areaAt(area).round > 1;
        Future(() async {
          if (!mounted) return;
          await playFieldGust(
            context,
            onSwap: () {
              if (mounted) setState(() => _viewArea = area);
            },
          );
          if (!mounted) return;
          // 이미 완성해 본 정원은 이름 한 줄로 (D-404), 새 정원 · 처음 온 정원은 공개 장면으로
          if (_quiet(area)) {
            _toast(areaName(Garden.areaAt(area)));
            final fresh = game.takeNewBaskets();
            if (fresh.isNotEmpty) await showNewBasketDialog(context, fresh);
          } else {
            await showNewAreaDialog(context, game, area, again: again);
          }
          if (!mounted) return;
          _catchUpReunion();
          _areaFlow = false;
          _eventSoon();
        });
      case LevelUpEvent():
        sfx(Sfx.levelup);
        haptic(Haptic.big);
        _levelUps.add(e);
        _showLevelUps();
      case LuckySpawnEvent(:final jump, :final auto):
        // 행운 바구니: 종소리 하나 (D-080), 대박은 더 크게 (D-189).
        // 자동 놓기는 가만히 둔 폰이 울리지 않게 작은 소리만 (D-342)
        sfx(jump >= 2 ? Sfx.mergeBig : Sfx.merge2, soft: auto);
        if (!auto) haptic(Haptic.big);
      case BubbleEvent():
        sfx(Sfx.bubble);
        _toast(tr('toast.bubble'));
      case EnergySavedEvent():
        _energySaved();
      case BoostEndEvent(:final kind, :final gain):
        _showBoostEnd(kind, gain);
      case SoldEvent(:final price):
        sfx(Sfx.sell);
        _toast(tr('toast.sold', {'coins': fmt(price)}));
      case MergedEvent(:final level, :final auto):
        sfx(mergeSfx(level), soft: auto);
        _tutorialEvent(e);
      case MailEvent(:final mail):
        _mailArrived(mail);
        // 친구 선물을 받은 순간: 알림이 꺼져 있으면 안내 (D-171)
        if (Prompts.supported &&
            mail.kind == MailKind.social &&
            mail.id.startsWith('gift-')) {
          _ask('notify', () => maybeAskNotify(context, game), gap: 4);
        }
      case LandmarkEvent(
        :final area,
        :final level,
        :final newStage,
        :final finishes,
      ):
        if (finishes) {
          // 정원에 솟는 모습을 보여 주고 완성 축하로 (D-394)
          sfx(Sfx.place);
          haptic(Haptic.big);
          setState(() => _viewArea = area);
        } else if (newStage) {
          sfx(Sfx.levelup);
          haptic(Haptic.big);
          // 새 모습 축하 창 (D-225): 토스트 대신 큰 그림 · 성장 단계 · 늘어난 수입
          showLandmarkGrowth(context, area, level);
        }
      case UpgradeMilestoneEvent(:final type, :final level):
        sfx(Sfx.levelup);
        // 앞 회차에 이미 올려 본 단계는 소리로만 (D-404: 재단장 뒤 다시 올릴 때마다 알림이 줄줄이 떴다)
        if (game.lv(type) < (game.upgradeBest[type] ?? 0)) break;
        // 보너스 (D-151): 바구니 등급업 칸은 level 이 음수(-칸)
        final (title, sub) = switch (type) {
          UpgradeType.basketTier when level < 0 => (
            tr('upgrade.basketStep', {'n': -level, 'm': Upgrades.tierSteps}),
            tr('upgrade.basketStepSub', {
              'p': (Upgrades.tierStepLucky * 100 * -level).round(),
            }),
          ),
          UpgradeType.offlineCap => (
            tr('upgrade.milestoneHit', {
              'name': upgradeTitle(type),
              'x': upgradeValue(type, level),
            }),
            tr('upgrade.milestoneSub', {'lv': level}),
          ),
          UpgradeType.flowerSpark ||
          UpgradeType.snackSpark ||
          UpgradeType.teaSpark ||
          UpgradeType.stardustSpark ||
          UpgradeType.fruitSpark ||
          UpgradeType.mochiSpark => (
            tr('upgrade.sparkHit', {'name': upgradeTitle(type)}),
            tr('upgrade.sparkStepSub', {'lv': level}),
          ),
          _ => (
            tr('upgrade.milestoneHit', {
              'name': upgradeTitle(type),
              'x': '×${Tuning.powerMilestone.toStringAsFixed(2)}',
            }),
            tr('upgrade.milestoneSub', {'lv': level}),
          ),
        };
        TopToast.celebrate(
          context,
          art: ArtImage(IconText.resolve(Upgrades.of(type).icon), size: 56),
          title: title.trim(),
          sub: sub,
          group: 'upgrade',
        );
      case EnergyEmptyEvent() ||
          AdRewardEvent() ||
          GemsSpentEvent() ||
          OrdersDoneEvent() ||
          TrackEvent() ||
          TutorialStepEvent():
        break; // 지표용 (Analytics)
    }
  }

  /// 다른 창(레벨업 · 새 구역 흐름 · 열린 시트)이 없을 때 한 번 실행.
  /// 창이 오래 열려 있어도 버리지 않고, 닫힌 뒤에 보여 준다 (이야기 장면이 사라지지 않게).
  /// 출석 도장 판이 아직 안 떴다 (도장 카드가 먼저 나오지 않게, D-272)
  bool _stampPending = false;

  /// 방금 놓은 장식을 정원에서 보여 주는 동안 (D-323): 이야기 · 안내 · 광고는 기다린다.
  DateTime _placingUntil = DateTime(2000);
  bool get _placing => DateTime.now().isBefore(_placingUntil);
  void _showPlaced(int area, List<int> slots) {
    // 직접 고른 첫 장식은 민트의 한마디까지 듣고 (D-327)
    final show = Duration(milliseconds: _say == null ? 1700 : 2900);
    _placingUntil = DateTime.now().add(show);
    _peekPlaced(area, slots, show);
    // 첫 장식이면 다 보고 나서 정원 안내로
    if (_tut == 4) {
      Future.delayed(show, () {
        if (mounted && _tut == 4) _setTutorial(5);
      });
    }
  }

  /// 낮은 화면(360×640)은 정원 창이 위로 잘려 뒤쪽에 놓은 장식이 안 보인다.
  /// 그럴 때만 솟아오르는 동안 그 장식이 보이게 정원을 내렸다가 되돌린다. 다 보이는 화면은 그대로.
  /// 새로 놓거나 정원 · 화면 크기가 바뀌면 이전 것은 바로 버린다.
  ({int area, Size screen, double focus})? _peek;
  Timer? _focusT;
  void _dropPeek() {
    _focusT?.cancel();
    _focusT = null;
    _peek = null;
  }

  void _peekPlaced(int area, List<int> slots, Duration show) {
    setState(_dropPeek);
    final size = _kGarden.currentContext?.size;
    if (size == null || slots.isEmpty) return;
    final w = size.width - 6, h = size.height - 6; // 테두리 3
    final canvas = w / GardenScene.aspect, cut = canvas - h;
    if (cut <= 1) return;
    final decor = Garden.areaAt(area).decor;
    // 여럿을 한 번에 놓았으면 가장 뒤쪽 장식에 맞춘다
    final back = slots.map((i) => decor[i].y).reduce(min) * canvas;
    // 이름표(아래 끝이 위에서 46)에 머리 끝만 스치면 이미 보이는 것이니 그대로 둔다
    if (back - w * GardenScene.decorK / 2 - cut >= 40) return;
    setState(
      () => _peek = (
        area: area,
        screen: MediaQuery.sizeOf(context),
        focus: ((back - h * 0.62) / cut).clamp(0.0, 1.0),
      ),
    );
    _focusT = Timer(show + const Duration(milliseconds: 600), () {
      if (mounted) setState(_dropPeek);
    });
  }

  /// 민트의 한마디 (D-327): 정원 창 아래에 잠깐. 놀이는 막지 않는다.
  ({String text, String pose, int id})? _say;
  int _sayId = 0;
  void _mintSays(String text, {String pose = 'happy'}) {
    final id = ++_sayId;
    setState(() => _say = (text: text, pose: pose, id: id));
    Future.delayed(const Duration(milliseconds: 2800), () {
      if (mounted && _say?.id == id) setState(() => _say = null);
    });
  }

  void _pickFirstDecor(int slot) {
    if (!game.firstDecor || !game.canPlace(slot)) return;
    Analytics.instance.log('first_decor', {
      'decor': Garden.areaAt(0).decor[slot].id,
    });
    _mintSays(tr('pick.$slot'));
    game.placeDecor(slot);
  }

  /// 다른 창 · 장면 · 안내가 없을 때 한 번. [calm] 번(0.4초씩) 이어서 한가해야 부른다.
  /// 화면 꾸미기 선물 (D-446): 테두리는 알림 한 장, 배경 세트와 옷은 한가할 때 창 하나씩.
  final List<DressDef> _dressGifts = [];
  void _dressGot(List<DressDef> got) {
    for (final d in got) {
      if (d == Dress.welcome) continue; // 소개 창이 따로 (_introDress)
      if (d.kind != DressKind.ring) {
        _dressGifts.add(d);
        continue;
      }
      _afterDeliver(
        () => _whenIdle(
          () => TopToast.celebrate(
            context,
            art: ArtImage(ringArt(d.id), size: 56),
            title: tr('dress.gotRing'),
            sub: tr(d.nameKey),
          ),
        ),
      );
    }
    if (_dressGifts.isNotEmpty) _askDress(5);
  }

  bool _dressIntro = false;

  /// 이번에 켠 동안 이달의 이벤트 알림을 봤다: 화면 꾸미기 소개는 다음에 켤 때로 (D-448).
  bool _eventNoticed = false;

  /// 둘째 날 (D-447): 첫 세트를 주면서 화면 꾸미기를 소개한다. 다른 안내와 겹치지 않게 잠잠할 때 한 번.
  void _introDress() {
    if (_dressIntro ||
        _eventNoticed ||
        _eventNoticeDue ||
        !game.hasDress(Dress.welcome) ||
        game.tipsSeen.contains('dress')) {
      return;
    }
    _dressIntro = true;
    _ask(
      'dressIntro',
      () async {
        if (_eventNoticed) return false;
        await _markTipSeen('dress');
        if (!mounted) return false;
        await showDressGift(context, game, Dress.welcome, intro: true);
        // 친구 소개 카드는 한참 놀고 나서
        final q = DateTime.now().add(const Duration(minutes: 3));
        _quietUntil = q;
        Future.delayed(const Duration(seconds: 181), () {
          if (mounted) setState(() {});
        });
        return true;
      },
      gap: 12,
      offer: false,
    );
  }

  void _askDress(int gap) => _ask(
    'dress',
    () async {
      if (_dressGifts.isEmpty) return false;
      await showDressGift(context, game, _dressGifts.removeAt(0));
      if (_dressGifts.isNotEmpty) _askDress(30);
      return true;
    },
    gap: gap,
    offer: false,
  );

  void _whenIdle(
    VoidCallback f, {
    Duration delay = const Duration(milliseconds: 1200),
  }) {
    late final Timer t;
    t = Timer(delay, () {
      _idles.remove(t);
      if (!mounted) return;
      if (_busy) return _whenIdle(f, delay: const Duration(milliseconds: 400));
      f();
    });
    _idles.add(t);
  }

  /// 차례를 기다리는 것들. 화면이 사라지면 함께 멈춘다.
  final Set<Timer> _idles = {};

  /// 다른 창 · 장면 · 연출이 화면을 차지하고 있다.
  bool get _busy =>
      _placing ||
      _areaFlow ||
      _thanking ||
      _levelDialogOpen ||
      _levelUps.isNotEmpty ||
      _guiding ||
      _guesting ||
      (_guestRest?.isActive ?? false) ||
      HomeScreen.welcomePending ||
      RewardPopup.showing ||
      (ModalRoute.of(context)?.isCurrent == false);

  // ---------------------------------------------------------------- 급하지 않은 창 차례 (D-404)

  /// 권하는 창(상품 · 부스트 맛보기 · 평가 · 알림 허락 · 업데이트)은 잇달아 뜨지 않는다:
  /// 하나를 보고 나면 이만큼은 다음 것이 기다린다.
  static const _askGap = Duration(minutes: 3);
  final Map<String, ({Future<bool> Function() show, int gap, bool offer})>
  _asks = {};
  Timer? _askT, _askRest;
  int _calmSec = 0;
  bool _asking = false;
  bool get _resting => _asking || (_askRest?.isActive ?? false);

  /// 이야기 장면과 축하가 모두 지나가고 [gap]초 동안 잠잠할 때 하나만 뜬다. 같은 [id] 는 하나만 기다린다.
  /// [show] 는 창을 정말 띄웠으면 true. [offer] 가 아니면(출석판) 권하는 창 사이의 쉬는 시간과 상관없다.
  void _ask(
    String id,
    Future<bool> Function() show, {
    int gap = 3,
    bool offer = true,
  }) {
    if (!mounted) return;
    _asks[id] = (show: show, gap: gap, offer: offer);
    _calmSec = 0;
    _askT ??= Timer.periodic(const Duration(seconds: 1), (_) => _askTick());
  }

  Future<void> _askTick() async {
    if (_asking) return;
    final busy =
        _busy ||
        _greeting ||
        !_greeted ||
        _tut != _tutDone ||
        _say != null ||
        _guideUp ||
        _goalQueued ||
        TopToast.celebrating.value;
    if (busy) {
      _calmSec = 0;
      return;
    }
    _calmSec++;
    // 손을 대고 있으면(끌어 옮기는 중) 다음 박자에
    if (_touching ||
        DateTime.now().difference(_touchedAt).inMilliseconds < 900) {
      return;
    }
    final rest = _askRest?.isActive ?? false;
    final id = _asks.entries
        .where(
          (e) =>
              _calmSec >= e.value.gap &&
              !((rest || game.bloomToday) && e.value.offer),
        )
        .firstOrNull
        ?.key;
    if (id == null) return;
    final next = _asks.remove(id)!;
    if (_asks.isEmpty) {
      _askT?.cancel();
      _askT = null;
    }
    _asking = true;
    var shown = false;
    try {
      shown = await next.show();
    } finally {
      _asking = false;
    }
    if (!shown) return;
    _calmSec = 0;
    if (next.offer) _rest();
  }

  /// 방금 권하는 창을 봤다.
  void _rest() {
    _askRest?.cancel();
    if (mounted) _askRest = Timer(_askGap, () {});
  }

  /// 아직 안 보여 준 정원 마무리 이야기 (일기 쪽 번호).
  int? _diaryDue;
  Future<Reward> _playChapterEnd() async {
    final page = _diaryDue;
    if (page == null || !mounted) return const Reward();
    _diaryDue = null;
    return showChapterEnd(context, game, page);
  }

  /// 이야기 장면 · 새 친구가 이어지는 장식을 놓은 때.
  DateTime _sceneAt = DateTime(2000);

  /// 장식을 놓은 뒤의 전면 광고 (D-339): 설치한 날과 첫 정원을 꾸미는 동안(D-389)에는 띄우지 않는다.
  /// 이야기 장면 도중 · 직후에는 끼어들지 않는다. [first] 는 장면보다 먼저 보이는 차례 (D-386).
  Future<void> _restAd({bool first = false}) async {
    if (game.onInstallDay || game.inFirstYard || game.inFreshYard) return;
    if (game.bloomToday) return;
    if (!first &&
        DateTime.now().difference(_sceneAt) < const Duration(seconds: 20)) {
      return;
    }
    await widget.ads.maybeShowInterstitial();
  }

  /// 방금 산 장식의 축하 (D-386): 정원에 솟아오름 → (광고) → 이야기 장면 → 축하 창.
  /// 창이 뜨기 전에 또 사면 한 창에 모은다.
  final List<(int, int)> _bought = [];
  final Set<String> _boughtBack = {};
  bool _thanking = false;

  /// 광고 차례: 장면 · 레벨업 창이 기다린다.
  bool _adFirst = false;

  Future<void> _decorThanks(
    int area,
    List<int> slots, {
    List<String> back = const [],
  }) async {
    _bought.addAll([for (final i in slots) (area, i)]);
    _boughtBack.addAll(back);
    if (_thanking) return;
    _thanking = true;
    _adFirst = true;
    try {
      do {
        await Future<void>.delayed(const Duration(milliseconds: 100));
        if (!mounted) return;
      } while (_placing);
      // 이 장식으로 정원이 완성됐으면 완성 축하가 대신한다. 축하 뒤에는 광고를 붙이지 않는다 (D-416)
      if (_areaFlow) {
        _bought.clear();
        _boughtBack.clear();
        return;
      }
      // 첫 정원에서는 솟아오르는 모습과 이름표로 충분하다 (D-404):
      // 별 모임 창 → 축하 창, 장면 → 축하 창으로 하나 놓을 때마다 창이 둘씩 떴다
      if (game.inFirstYard && !EventGardens.isView(area)) {
        _bought.clear();
        _boughtBack.clear();
        return;
      }
      if (!EventGardens.isView(area)) await _restAd(first: true);
      _adFirst = false;
      if (!mounted) return;
      // 이야기 장면 · 레벨업 · 열어 둔 창이 모두 끝날 때까지
      Future<void>? seen;
      while (!identical(seen, _storyQueue)) {
        seen = _storyQueue;
        await seen;
      }
      while (mounted &&
          (_placing ||
              _areaFlow ||
              _levelDialogOpen ||
              _levelUps.isNotEmpty ||
              RewardPopup.showing ||
              ModalRoute.of(context)?.isCurrent == false)) {
        await Future<void>.delayed(const Duration(milliseconds: 200));
      }
      if (!mounted) return;
      // 기다리는 사이 그 정원을 다 꾸몄으면 완성 축하를 이미 봤다
      final got = [
        for (final e in _bought)
          if (Garden.areaAt(e.$1).decor.indexed
              .any((d) => !game.isPlaced(e.$1, d.$1)))
            e,
      ];
      final again = [..._boughtBack];
      _bought.clear();
      _boughtBack.clear();
      if (got.isNotEmpty) await _showBought(got, again);
    } finally {
      _thanking = false;
      _adFirst = false;
    }
  }

  /// 다시 꾸미는 정원에서 장식을 놓은 뒤의 전면 광고 차례 (D-404).
  bool _quietAd = false;
  void _quietRest() {
    // 잇따라 놓아도 광고 차례는 하나. 완성 축하 · 다음 정원으로 가는 사이에는 끼지 않는다
    if (_quietAd || game.inFreshYard) return;
    _quietAd = true;
    _whenIdle(() {
      _quietAd = false;
      if (!game.areaFull && game.placed.isNotEmpty) _restAd();
    });
  }

  /// 앞 회차에 다 꾸며 본 정원 (D-404): 빨리 지나가게 장식마다 뜨는 창(별 모임 · 놓은 뒤 축하)을 쉬고,
  /// 정원에 솟아오르는 모습만 보여 준다. 정원 완성 축하 · 다시 만난 장면 · 갈 길은 그대로.
  bool _quiet(int area) =>
      !EventGardens.isView(area) &&
      area == game.currentArea &&
      game.revisitArea;

  /// 구매 축하 창 (D-387). 그 사이 두 정원에서 샀으면 마지막 정원을 보여 준다.
  Future<void> _showBought(List<(int, int)> got, List<String> back) {
    final area = got.last.$1;
    return showDecorThanks(
      context,
      game,
      area: area,
      slots: [
        for (final (a, i) in got)
          if (a == area) i,
      ],
      paid: got.where((e) => !EventGardens.isView(e.$1)).length,
      back: back,
    );
  }

  /// 졸업 정원의 꾸미기 버튼 (D-386): 다른 정원에 지금 살 수 있는 새 장식이 있으면 그리로 갈지 먼저 묻는다.
  Future<void> _decorateField(({int area, int slot})? ready) async {
    if (ready == null) return showFieldEditor(context, game);
    sfx(Sfx.open);
    final go = await askDecorReady(context, game, ready);
    if (go == null || !mounted) return;
    if (!go) return showFieldEditor(context, game);
    setState(() => _viewArea = ready.area);
    await showDecorSheet(
      context,
      game,
      view: ready.area,
      onView: (v) {
        if (mounted) setState(() => _viewArea = v);
      },
    );
  }

  /// 첫날 이야기 (D-315): 장식 축하가 끝나면 꾸미기 창을 닫고 바로 장면으로. 여러 장면은 차례로.
  Future<void> _storyQueue = Future.value();
  void _storyNext(Future<void> Function() scene) {
    _storyQueue = _storyQueue.then((_) async {
      do {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        if (!mounted) return;
      } while (RewardPopup.showing ||
          _placing ||
          _adFirst ||
          _areaFlow ||
          _levelDialogOpen ||
          _levelUps.isNotEmpty);
      if (!mounted) return;
      // 앞마당을 한 번에 다 꾸몄으면 완성 창들을 닫지 않고 기다린다
      if (game.areaFull) {
        _whenIdle(scene);
        return;
      }
      Navigator.of(context).popUntil((r) => r.isFirst);
      await Future<void>.delayed(const Duration(milliseconds: 350));
      if (mounted) await scene();
    });
  }

  /// 볼 차례인 중간 이야기를 차례로 (D-317). 그 구역의 첫 만남을 아직 못 봤으면 그것이 먼저.
  bool _midOpen = false;
  Future<void> _playMid() async {
    if (_midOpen || game.needsReunion) return;
    _midOpen = true;
    while (mounted) {
      final key = game.midDue;
      if (key == null) break;
      await showMidScene(context, game, key);
      if (game.midDue == key) break; // 끝까지 안 봤으면 다음에 다시
    }
    _midOpen = false;
  }

  /// 좋은 순간(구역 완성 · 10레벨마다) 직후, 다른 창이 다 닫히면 리뷰 요청 (D-171).
  /// 횟수 · 간격 · 결제 직후 · 오류 판 거르기는 [Prompts.maybeReview].
  void _askReview() {
    if (!Prompts.supported) return;
    _ask(
      'review',
      () => Prompts.maybeReview(daysPlayed: game.stat(Stat.daysPlayed)),
    );
  }

  /// 7장 과수원에 들어와 있고 재회 장면을 아직 안 봤으면 (구역을 넘긴 직후 · 앱을 켰을 때).
  void _catchUpReunion() {
    if (!game.needsReunion) return;
    _whenIdle(() {
      if (game.needsReunion) showReunionScene(context, game);
    });
  }

  /// 볼 차례인 이벤트 정원 장면을 차례로 (D-354).
  bool _eventActOpen = false;
  Future<void> _playEventActs() async {
    if (_eventActOpen) return;
    _eventActOpen = true;
    while (mounted) {
      final ev = game.currentEvent;
      final act = game.eventActDue;
      if (ev == null || act == null) break;
      await showEventStory(context, game, ev, act);
    }
    _eventActOpen = false;
  }

  /// 이벤트 정원을 다 꾸몄다 (D-354): 정규 정원처럼 완성 축하 → 마무리 장면 → 무지개 카드 → 본 정원.
  void _eventGardenDone(int view) {
    _areaFlow = true; // 카드는 장면이 끝날 때까지 기다린다
    Future.delayed(const Duration(milliseconds: 1700), () async {
      if (!mounted) return;
      // 마무리 장면이 이어지니 다음 정원 줄은 뺀다
      final share = await showAreaDone(context, game, view, next: false);
      if (share && mounted) {
        await showShareDialog(context, game, ShareKind.area, area: view);
      }
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      await _playEventActs();
      if (!mounted) return;
      setState(() => _viewArea = game.homeArea);
      _areaFlow = false;
    });
  }

  /// 이벤트 2 · 3막을 놓쳤으면(앱을 껐다 켬 등) 다시 보여 준다.
  Future<void> Function()? _missedEventStory() {
    final def = game.currentEvent;
    if (def == null) return null;
    if (game.eventStoryByGarden) {
      return game.eventActDue == null ? null : _playEventActs;
    }
    for (final (act, step) in [('1', 10), ('2', 20)]) {
      if (game.eventStep >= step &&
          !game.eventStorySeen.contains('${def.id}:$act')) {
        return () => showEventStory(context, game, def, act);
      }
    }
    return null;
  }

  /// 앱을 껐다 켜는 사이 놓친 이야기 가운데 먼저 볼 것 하나 (이달이 지나면 못 보는 이벤트 이야기부터).
  Future<void> Function()? _missedScene() {
    final event = _missedEventStory();
    if (event != null) return event;
    if (game.needsReunion) return () => showReunionScene(context, game);
    if (game.scrapDue) return () => showScrapScene(context, game);
    if (game.midDue != null) return _playMid;
    if (game.needsFieldIntro && !game.inFreshYard) return _fieldIntro;
    return null;
  }

  /// 방금 부탁을 전달했으면 축하 카드는 고마워 알림이 지나간 뒤에 (D-211).
  DateTime _lastDeliverAt = DateTime(2000);
  void _afterDeliver(VoidCallback show) {
    final since = DateTime.now().difference(_lastDeliverAt);
    const wait = Duration(milliseconds: 1800);
    if (since >= wait) return show();
    Future.delayed(wait - since, () {
      if (mounted) show();
    });
  }

  /// 앞마당을 다 꾸미기 전에는 해야 할 일만 보이게 빨간 점을 끈다.
  bool get _calm => game.inFirstYard;

  /// 손이 짚어 줄 두 칸 (칸이 가득할 때 · 만들러 가기). to 가 없으면 바구니를 짚는다.
  ({int? from, int? to, GlobalKey? on, String? say, int sig})? _hand;
  int _handSeq = 0;

  void _toast(String msg, {VoidCallback? onTap}) {
    if (!mounted) return; // 기다리는 동안 화면이 사라졌으면 (로그아웃 등)
    // 같은 글이 이미 떠 있으면 겹쳐 쌓지 않는다
    for (final t in _toasts) {
      if (t.text == msg && onTap == null) {
        t.again = true;
        return;
      }
    }
    final t = _Toast(_toastId++, msg, onTap: onTap);
    setState(() {
      _toasts.add(t);
      if (_toasts.length > 3) _toasts.removeAt(0);
    });
    // 누를 수 있는 알림은 조금 더 오래 둔다. 떠 있는 동안 같은 알림이 또 오면 한 번 더 둔다
    void hide() =>
        Future.delayed(Duration(milliseconds: onTap == null ? 2600 : 4500), () {
          if (!mounted) return;
          if (t.again) {
            t.again = false;
            return hide();
          }
          setState(() => _toasts.remove(t));
        });
    hide();
  }

  /// 에너지 절약이 터졌다: 바구니 위로 '무료!' (0.8초에 한 번).
  void _energySaved() {
    final t = DateTime.now();
    if (!mounted || t.difference(_lastFreePop).inMilliseconds < 800) return;
    _lastFreePop = t;
    final id = _freePopId++;
    setState(() => _freePops.add(id));
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _freePops.remove(id));
    });
  }

  /// 부스트가 끝났다: 아래쪽 카드 10초 (밀거나 다른 곳을 누르면 닫힘).
  void _showBoostEnd(BoostKind k, double gain) {
    if (!mounted) return;
    final id = _boostEndId++;
    setState(() => _boostEnd = (kind: k, gain: gain, id: id));
    Future.delayed(Boosts.endToast, () {
      if (mounted && _boostEnd?.id == id) setState(() => _boostEnd = null);
    });
  }

  void _closeBoostEnd() {
    if (_boostEnd != null) setState(() => _boostEnd = null);
  }

  Future<void> _boostEndAd(BoostKind k) async {
    _closeBoostEnd();
    if (await _rewardedCapped(AdKind.boost)) {
      game.grantBoostAd(k);
      Analytics.instance.log('boost_reup', {'kind': k.name});
      sfx(Sfx.coin);
    }
  }

  String _boostGainLine(BoostKind k, double g) {
    final n = g.round();
    if (n <= 0) return tr('boost.endAgain');
    return switch (k) {
      BoostKind.coins => tr('boost.endCoins', {'n': fmt(g)}),
      BoostKind.energy => tr('boost.endEnergy', {'n': n}),
      BoostKind.lucky => tr('boost.endLucky', {'n': n}),
    };
  }

  /// 부스트가 열린 뒤 한 번: 광고 보고 세 가지 모두 맛보기 (D-246).
  Future<bool> _boostTrialOffer() async {
    if (!game.boostTrialDue || !mounted) return false;
    // 설치한 날에는 광고 없이 선물로 (D-389)
    final gift = game.onInstallDay;
    final go = await popDialog<bool>(
      context: context,
      barrierColor: const Color(0xAA1E1A14),
      builder: (ctx) => RichDialog(
        band: RichBand.art(
          ArtImage(Art.mint('cheer', fallbackPose: 'happy'), size: 110),
          const [Color(0xFFEDE3FF), Color(0xFFFFF0C2)],
        ),
        tag: tr('boost.trialTitle'),
        tagColor: gift ? Palette.primary : Palette.ad,
        title: tr('boost.trialBig', {'n': Boosts.firstTrial.inMinutes}),
        body: [
          const SizedBox(height: 10),
          RichTiles([
            for (final k in BoostKind.values)
              RichTile(
                art: Art.icon(boostIcon(k)),
                // 이름보다 무엇이 좋아지는지 (D-323)
                label: k == BoostKind.energy
                    ? tr('boost.energy')
                    : tr('boost.${k.name}.short'),
              ),
          ]),
        ],
        cta: gift || adFree
            ? tr('boost.trialFree')
            : '[[ad]] ${tr('boost.trialGo')}',
        ctaFrame: gift ? 'button_gold' : 'button_purple',
        onCta: () => Navigator.pop(ctx, true),
        onClose: () => Navigator.pop(ctx, false),
        later: tr('notifyAsk.later'),
      ),
    );
    if (go != true) {
      game.skipBoostTrial();
      return true;
    }
    if (gift || await _rewarded()) {
      game.claimBoostTrial();
      sfx(Sfx.unlock);
      if (mounted) {
        RewardPopup.show(
          context,
          const Reward(),
          title: tr(gift ? 'boost.trialTitle' : 'reward.ad'),
          art: Art.icon('boost'),
          sub: tr('boost.trialAll', {'n': Boosts.firstTrial.inMinutes}),
        );
      }
    }
    // 광고가 없으면 다음에 다시 (보였다고 치지 않는다)
    return true;
  }

  /// 구역 완성 → 자랑 → 새 구역 창이 진행 중 (바구니 알림은 새 구역 창이 맡는다).
  bool _areaFlow = false;

  /// 레벨업 창이 차례를 기다리는 중.
  bool _levelWait = false;

  Future<void> _showLevelUps() async {
    if (_levelDialogOpen || _levelUps.isEmpty || !mounted) return;
    // 장식이 솟아오르는 모습 · 구역 완성 · 새 구역 창이 끝난 뒤에 (D-339: 창이 겹쳐 함께 닫혔다).
    // 같은 순간에 온 구역 완성 이벤트까지 받고 나서 본다
    if (!_levelWait) {
      _levelWait = true;
      do {
        await Future<void>.delayed(const Duration(milliseconds: 60));
        if (!mounted) return;
      } while (_placing || _areaFlow || _adFirst);
      _levelWait = false;
    } else {
      return;
    }
    if (_levelDialogOpen || _levelUps.isEmpty) return;
    _levelDialogOpen = true;
    TopToast.finishCard();
    final e = _levelUps.removeAt(0);
    // 창이 늦게 떠서 그 사이 이미 써 본 강화는 다시 데려가지 않는다
    final toUpgrade = e.unlocked
        .where((f) => _upgradeTips.contains(f.name) && !_featureUsed(f.name))
        .firstOrNull;
    await _seenTips();
    if (!mounted) return;
    final intro = _introAt(e.level, e.unlocked);
    final next = _nextIntro(e.level);
    await popDialog<void>(
      context: context,
      builder: (ctx) => GameDialog(
        banner: 'gold',
        bg: StageBand.here,
        front: LevelUpStage(game: game, level: e.level),
        emblem: 'levelup_burst',
        emblemText: '${e.level}',
        title: IconText(
          tr('levelUp.title', {'n': e.level}),
          textAlign: TextAlign.center,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                for (final (i, (art, v)) in [
                  (Art.coin, '+${fmt(e.coins)}'),
                  (Art.icon('energy'), '+${e.energy}'),
                  if (e.gems > 0) (Art.icon('diamond'), '+${e.gems}'),
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(
                    child: _XpReward(art: art, value: v),
                  ),
                ],
              ],
            ),
            // 무엇이 열렸는지 이름으로 (D-200: '새 기능이 열렸어요'만 있어 무엇인지 몰랐다)
            // 한 레벨에 하나만, 다음 레벨에 만날 것은 한 줄로 (D-327)
            if (intro != null) ...[
              const SizedBox(height: 10),
              _UnlockRow(id: intro),
            ],
            if (next != null) ...[
              const SizedBox(height: 10),
              IconText(
                tr('levelUp.next', {'n': next.$1, 'name': _introName(next.$2)}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF7A6650)),
              ),
            ],
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            // 강화로 쓰는 기능이 열렸으면 바로 강화 화면으로 (버튼 이름도 그대로)
            child: IconText(
              tr(
                toUpgrade == null || toUpgrade == Feature.upgrades
                    ? 'levelUp.ok'
                    : 'tip.go',
              ),
            ),
          ),
        ],
      ),
    );
    // 새 기능 소개는 레벨업 창 한 장으로 끝 (D-323: 레벨 하나에 창이 넷 · 다섯 이어졌다)
    // 간식 · 코인 주머니는 여기서 소개하지 않았으니 쓸모가 생길 때 따로 (D-327)
    for (final f in e.unlocked) {
      if (_cardTips.containsKey(f.name)) continue;
      if (mounted) await _markTipSeen(f.name);
    }
    if (intro == 'market') await _markTipSeen('market');
    // 첫 강화는 창만 열지 않고 손으로 따라 한다 (D-327, _upgradeGuide)
    if (mounted && toUpgrade != null && toUpgrade != Feature.upgrades) {
      game.markUpgradesSeen();
      await showUpgradesSheet(
        context,
        game,
        onRenew: _renew,
        focus: _upgradeFocus(toUpgrade.name),
      );
    }
    // 레벨로 바구니가 새로 열렸으면 (구역 완성 흐름 중이면 그쪽 새 구역 창이 보여 준다, D-085)
    if (mounted && !_areaFlow) {
      final fresh = game.takeNewBaskets();
      if (fresh.isNotEmpty) await showNewBasketDialog(context, fresh);
    }
    _levelDialogOpen = false;
    if (Prompts.reviewLevel(e.level)) _askReview();
    _showLevelUps();
    // 레벨업 창 바로 뒤에 또 뜨지 않게 (D-404)
    if (game.boostTrialDue) {
      _ask('boost', _boostTrialOffer, gap: 12);
    }
  }

  /// 새싹 정원 패키지: 연못에서 바질을 만나고 한숨 돌린 뒤에 (D-462).
  void _starterSoon() => _ask('starter', () async {
    if (!game.starterDue || !game.showStarterOffer()) return false;
    await showStarterOffer(context, widget.billing, game);
    return true;
  }, gap: 20);

  /// 레벨마다 새로운 것 하나 (D-327). 여기 없는 기능(간식 · 코인 주머니 · 광고)은
  /// 레벨과 상관없이 쓸모가 생기는 순간에 알려 준다.
  static const Map<int, String> _intros = {
    2: 'upgrades',
    3: 'boost',
    5: 'market',
    6: 'autoMerge',
    7: 'visitor',
    8: 'offlineCap',
    9: 'autoSpawn',
  };

  /// 그 레벨에 들어갈 수 있게 되는 정원 (D-342: 없어진 강화 대신 레벨 10 뒤에도 다음 목표가 보이게).
  /// 이미 가 본 정원 · 아직 열지 않은 정원은 소개하지 않는다.
  String? _gardenIntro(int level) {
    for (var a = max(1, game.areaTop + 1); a < Garden.areas.length; a++) {
      final need = Leveling.areaLevel(a);
      if (need > level) break;
      if (need == level && Garden.areaAt(a).round == 1) return 'area:$a';
    }
    return null;
  }

  static Feature? _introFeature(String id) =>
      Feature.values.where((f) => f.name == id).firstOrNull;

  String? _introAt(int level, List<Feature> unlocked) {
    final id = _intros[level] ?? _gardenIntro(level);
    if (id == null) return null;
    if (id.startsWith('area:')) return id;
    return switch (id) {
      'market' => (_tipsSeen ?? const {}).contains(id) ? null : id,
      _ => unlocked.contains(_introFeature(id)) ? id : null,
    };
  }

  /// 다음에 새로운 것을 만날 레벨 (없으면 null).
  (int, String)? _nextIntro(int level) {
    for (var l = level + 1; l <= level + 6; l++) {
      final id = _intros[l] ?? _gardenIntro(l);
      if (id == null) continue;
      final f = _introFeature(id);
      final fresh = id.startsWith('area:')
          ? true
          : id == 'market'
          ? !(_tipsSeen ?? const {}).contains('market')
          : f != null && !game.isUnlocked(f);
      if (fresh) return (l, id);
    }
    return null;
  }

  /// 그 기능을 이미 써 봤는지 (강화로 여는 기능은 1단계라도 올렸으면).
  bool _featureUsed(String id) => switch (id) {
    'autoMerge' => game.lv(UpgradeType.autoMerge) > 0,
    'autoSpawn' => game.lv(UpgradeType.autoSpawn) > 0,
    'offlineCap' => game.lv(UpgradeType.offlineCap) > 0,
    _ => false,
  };

  /// 강화 화면에서 쓰는 기능: 안내 뒤 강화 화면을 바로 연다.
  static const _upgradeTips = {
    'upgrades',
    'autoMerge',
    'autoSpawn',
    'offlineCap',
  };

  // ---------------------------------------------------------------- 새 기능 안내 (처음 한 번)
  // 레벨로 열리는 기능은 레벨업 창이 소개한다. 여기는 조건으로 열리는 것만 (D-323).
  // 손으로 해 봐야 아는 둘(출석 · 바구니 넘기기)만 화면을 덮고, 나머지는 놀이를 막지 않는 카드로.
  static const _cardTips = {
    'snack': 'shop',
    'coinBag': 'coinbag',
    'friends': 'friends',
    'design': 'decorate',
    'wardrobe': 'outfit',
    'beds': 'bed', // 화단이 처음 열리면 한 번 (D-427)
  };
  static const _tipsPref = 'feature_tips_seen';
  final List<String> _tips = [];
  Set<String>? _tipsSeen;

  /// 안내 순서 (게임 진행 순서): 줄은 늘 이 순서로 정렬한다.
  static const List<String> _tipOrder = [
    'snack',
    'coinBag',
    'checkIn',
    'friends',
    'design',
    'basket',
    'wardrobe',
    'beds',
  ];

  /// 본 안내는 계정 저장(game.tipsSeen)에 둔다. 예전 저장이면 기기 값을 옮겨 온다.
  Future<Set<String>> _seenTips() async {
    if (_tipsSeen != null) return _tipsSeen!;
    if (!game.tipsKnown) {
      game.tipsSeen.addAll(
        (await SharedPreferences.getInstance()).getStringList(_tipsPref) ??
            const [],
      );
      game.tipsKnown = true;
    }
    return _tipsSeen = game.tipsSeen;
  }

  Future<void> _queueTips(List<String> ids) async {
    final seen = await _seenTips();
    final add = [
      for (final id in ids)
        if (!seen.contains(id) && !_tips.contains(id)) id,
    ];
    if (add.isEmpty || !mounted) return;
    setState(() {
      _tips.addAll(add);
      int rank(String id) {
        final i = _tipOrder.indexOf(id);
        return i < 0 ? 999 : i;
      }

      _tips.sort((x, y) => rank(x).compareTo(rank(y)));
    });
  }

  /// 지금 조건이 맞는 안내들.
  List<String> get _tipsNow => [
    // 레벨이 아니라 쓸모가 생긴 순간에 (D-327): 간식이 처음 나왔을 때 ·
    // 코인 주머니가 처음 보일 때 · 다음 날 · 정원 하나를 다 꾸몄을 때 · 두 번째 정원부터
    if (game.board.any((it) => it?.chain == Chain.snack)) 'snack',
    if (game.level <= 12 &&
        game.isUnlocked(Feature.coinBag) &&
        game.coinBagAvailable)
      'coinBag',
    if (game.level >= 3 && _checkInTime) 'checkIn',
    if (game.openBaskets.length > 1) 'basket',
    if (_hasDesignChoice) 'design',
    if (_hasWardrobe) 'wardrobe',
    if (game.currentArea > 0 && game.bedsOpen(game.currentArea - 1)) 'beds',
    if (widget.openFriends != null &&
        !game.onInstallDay &&
        (game.areaTop > 0 || game.areaFull))
      'friends',
  ];

  /// 처음 한 번: 이미 쓸 수 있던 기능은 '본 것'으로 친다.
  /// 안내는 기능이 **새로 열리는 순간**에만 나온다 (껐다 켤 때마다 예전 기능을 하나씩 소개하지 않게).
  Future<void> _baselineTips() async {
    final p = await SharedPreferences.getInstance();
    if (p.getBool('feature_tips_base_v2') ?? false) return;
    final seen = await _seenTips();
    if (_tut == _tutDone) seen.addAll(_tipsNow);
    await p.setStringList(_tipsPref, seen.toList());
    await p.setBool('feature_tips_base_v2', true);
  }

  bool _tipsReady = false;

  /// 게임이 바뀔 때마다: 방금 조건이 맞은 새 기능 안내를 줄에 넣는다 (한 번 본 것은 다시 안 나온다).
  void _checkNewTips() {
    if (_tut != _tutDone || !_tipsReady) return;
    _introDress();
    final want = _tipsNow;
    final seen = _tipsSeen;
    if (seen != null &&
        want.every((w) => seen.contains(w) || _tips.contains(w))) {
      return;
    }
    _queueTips(want);
  }

  /// 출석은 설치한 날에는 먼저 띄우지 않는다 (D-327): 다음 날 처음 들어왔을 때부터. 선물함 점은 그대로.
  bool get _checkInTime => game.checkInReady && !game.onInstallDay;

  bool get _hasDesignChoice {
    if (game.areaTop < 1) return false;
    for (var a = 0; a <= game.currentArea; a++) {
      final area = Garden.areaAt(a);
      for (var i = 0; i < area.decor.length; i++) {
        // 살 수 있을 때 알려 준다 (D-323: 첫 장식을 놓자마자 못 사는 디자인을 설명했다)
        if (game.isPlaced(a, i) &&
            Art.decorStyles(area.decor[i]).length > 1 &&
            game.coins >= game.styleCost(a, i)) {
          return true;
        }
      }
    }
    return false;
  }

  bool get _hasWardrobe =>
      game.level >= 6 &&
      Outfits.all.any((o) => !o.limited && game.gems >= o.gems) &&
      [
        for (final f in Friends.all)
          if (game.friends.contains(f.id)) f,
      ].any((f) => Art.outfitsFor(f).isNotEmpty);

  /// 화면이 막 돌아온 직후(다른 화면 · 창을 닫은 뒤)에는 잠깐 기다렸다가 안내한다.
  DateTime _quietUntil = DateTime(2000);
  bool _wasCurrent = true;

  /// 안내 하나를 본 것으로 (줄에서도 뺀다).
  Future<void> _markTipSeen(String id) async {
    final seen = await _seenTips();
    seen.add(id);
    if (mounted) setState(() => _tips.remove(id));
    (await SharedPreferences.getInstance()).setStringList(
      _tipsPref,
      seen.toList(),
    );
  }

  static UpgradeType? _upgradeFocus(String id) => switch (id) {
    'autoMerge' => UpgradeType.autoMerge,
    'autoSpawn' => UpgradeType.autoSpawn,
    'offlineCap' => UpgradeType.offlineCap,
    _ => null,
  };

  Future<void> _doneTip() async {
    if (_tips.isEmpty) return;
    final id = _tips.removeAt(0);
    // 다음 안내는 한참 놀고 나서 (D-323: 연달아 뜨지 않게)
    _quietUntil = DateTime.now().add(const Duration(seconds: 40));
    Future.delayed(const Duration(seconds: 41), () {
      if (mounted) setState(() {});
    });
    setState(() {});
    final p = await SharedPreferences.getInstance();
    (await _seenTips()).add(id);
    p.setStringList(_tipsPref, _tipsSeen!.toList());
  }

  // ---------------------------------------------------------------- 첫 강화 따라 하기 (D-327)
  // Lv2 레벨업 창 뒤: 꽃 아이템 누르기 → 강화 버튼 → 꽃 수입 한 번. 코인이 모자라면 모일 때까지 기다린다.
  bool _guiding = false;
  final _kItemUp = GlobalKey(), _kItemSell = GlobalKey();

  /// 가리킬 꽃 (낮은 단계부터. 최고 단계는 강화 대신 선물 버튼이라 뺀다).
  int? get _guideCell {
    int? best;
    for (final (i, it) in game.board.indexed) {
      if (it == null ||
          it.isBubble ||
          it.special != 0 ||
          it.chain != Chain.flower ||
          game.isMaxItem(it)) {
        continue;
      }
      if (best == null || it.level < game.board[best]!.level) best = i;
    }
    return best;
  }

  bool get _guideDue =>
      _tut == _tutDone &&
      _tipsReady &&
      !_beforeFirstDecor &&
      game.renewCount <= 1 &&
      game.level >= 2 &&
      game.level <= 6 &&
      // 첫 앞마당을 꾸미는 동안은 화면을 덮지 않는다 (D-426)
      !game.inFirstYard &&
      !(_tipsSeen ?? const {}).contains('upGuide') &&
      Upgrades.all.every((u) => game.lv(u.type) == 0) &&
      game.canBuyUpgrade(UpgradeType.flowerPower) &&
      _guideCell != null;

  void _endGuide() {
    if (!_guiding) return;
    _guiding = false;
    _markTipSeen('upGuide');
  }

  Widget? get _upgradeGuide {
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return null;
    if (!_guideDue) {
      if (_guiding) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _endGuide();
        });
      }
      return null;
    }
    if (!_guiding) {
      if (_placing ||
          _areaFlow ||
          _levelDialogOpen ||
          _levelUps.isNotEmpty ||
          _say != null ||
          RewardPopup.showing ||
          TopToast.celebrating.value ||
          DateTime.now().isBefore(_quietUntil)) {
        return null;
      }
      _guiding = true;
      Analytics.instance.funnel('upguide_start');
    }
    void skip() {
      setState(() => _selected = null);
      _endGuide();
    }

    final sel = _selected == null ? null : game.board[_selected!];
    if (sel != null &&
        sel.chain == Chain.flower &&
        !sel.isBubble &&
        !game.isMaxItem(sel)) {
      final hole = _rectOf(_kItemUp);
      if (hole == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) setState(() {});
        });
        return const AbsorbPointer(child: SizedBox.expand());
      }
      return CoachOverlay(
        text: tr('guide.upButton'),
        hole: hole,
        pointAt: hole.center,
        action: true,
        onSkip: skip,
        skipLabel: tr('tut.skip'),
      );
    }
    final board = _rectOf(_kBoard);
    if (board == null) return null;
    const pad = 5.0;
    final size = (board.width - pad * 2) / GameConfig.cols;
    final c = _guideCell!;
    final hole = Rect.fromLTWH(
      board.left + pad + (c % GameConfig.cols) * size,
      board.top + pad + (c ~/ GameConfig.cols) * size,
      size,
      size,
    ).deflate(5);
    return CoachOverlay(
      pose: 'wave',
      text: tr('guide.upItem', {'name': itemName(game.board[c]!.def)}),
      hole: hole,
      pointAt: hole.center,
      action: true,
      onSkip: skip,
      skipLabel: tr('tut.skip'),
    );
  }

  /// 안내 중에 연 강화 창: 꽃 수입 버튼을 가리키고, 한 단계 올리면 닫고 돌아온다.
  Future<void> _guidedUpgrade() async {
    const t = UpgradeType.flowerPower;
    Analytics.instance.funnel('upguide_sheet');
    final buy = GlobalKey();
    final nav = Navigator.of(context);
    final overlay = nav.overlay;
    var open = true;
    final entry = OverlayEntry(
      builder: (_) => SheetCoach(
        target: buy,
        done: () => game.lv(t) > 0,
        onDone: _dropGuideEntry,
        onSkip: _dropGuideEntry,
      ),
    );
    final sheet = showUpgradesSheet(
      context,
      game,
      onRenew: _renew,
      focus: t,
      buyKey: buy,
    );
    // 창이 다 올라오고 줄이 자리를 잡은 뒤에 가리킨다
    Future.delayed(const Duration(milliseconds: 900), () {
      if (!open || !mounted || overlay == null) return;
      _guideEntry = entry;
      overlay.insert(entry);
    });
    // 한 단계 올린 모습을 잠깐 보여 주고 닫는다
    void watch() {
      if (!open || game.lv(t) == 0) return;
      game.removeListener(watch);
      Future.delayed(const Duration(milliseconds: 1300), () {
        if (open && mounted) nav.popUntil((r) => r.isFirst);
      });
    }

    game.addListener(watch);
    await sheet;
    open = false;
    game.removeListener(watch);
    _dropGuideEntry();
    if (!mounted) return;
    setState(() => _selected = null);
    _endGuide();
    if (game.lv(t) > 0) {
      Analytics.instance.funnel('upguide_done');
      _mintSays(tr('guide.upDone'));
    }
  }

  OverlayEntry? _guideEntry;
  void _dropGuideEntry() {
    _guideEntry?.remove();
    _guideEntry = null;
  }

  GlobalKey _tipTarget(String id) =>
      // 출석은 선물함 안에 있다 (D-185)
      id == 'checkIn' ? _kGifts : _kSpawner;

  Widget? get _featureTip {
    if (_tut != _tutDone || _tips.isEmpty || _levelDialogOpen) return null;
    // 새 정원의 첫 만남 장면이 먼저 (D-404)
    if (game.needsReunion) return null;
    // 첫 장식 전에는 다른 안내를 끼우지 않는다 (D-211)
    if (_beforeFirstDecor) return null;
    // 정원 완성 → 엔딩 → 새 정원 공개가 이어지는 동안에는 끼어들지 않는다 (D-358)
    if (_areaFlow) {
      _wasCurrent = false;
      return null;
    }
    // 홈 화면이 맨 앞일 때만 (정원 · 시트 · 창이 열려 있으면 기다린다)
    final current = ModalRoute.of(context)?.isCurrent ?? true;
    if (current && !_wasCurrent) {
      final q = DateTime.now().add(const Duration(milliseconds: 700));
      if (q.isAfter(_quietUntil)) _quietUntil = q;
      Future.delayed(const Duration(milliseconds: 800), () {
        if (mounted) setState(() {});
      });
    }
    _wasCurrent = current;
    if (!current || DateTime.now().isBefore(_quietUntil)) return null;
    // 카드로 알리는 것: 놀이를 막지 않고 위에서 잠깐
    if (_cardTips[_tips.first] case final icon?) {
      final id = _tips.first;
      Future.microtask(() {
        if (!mounted || _tips.isEmpty || _tips.first != id) return;
        TopToast.celebrate(
          context,
          art: ArtImage(
            id == 'snack' ? Art.item(Chain.snack, 1) : Art.icon(icon),
            size: 52,
          ),
          title: tr(
            const {'snack', 'coinBag'}.contains(id)
                ? 'feature.$id'
                : 'tipTitle.$id',
          ).replaceAll(RegExp(r'\[\[[^\]]*\]\]\s*'), ''),
          sub: tr('tip.$id'),
          tip: true,
        );
        _doneTip();
      });
      return null;
    }
    final id = _tips.first;
    final r = _rectOf(_tipTarget(id));
    // 바구니 넘기기는 손장갑이 옆으로 밀어 보인다
    final swipe = id == 'basket' && r != null;
    return CoachOverlay(
      title: tr('tipTitle.$id'),
      pose: 'wave',
      text: tr('tip.$id'),
      hole: r,
      pointAt: swipe ? r.center + const Offset(24, 0) : r?.center,
      dragTo: swipe ? r.center - const Offset(24, 0) : null,
      buttonLabel: tr(id == 'checkIn' ? 'checkIn.claim' : 'tip.ok'),
      // 가리킨 곳을 직접 눌러도 된다 (D-323: 손가락은 가리키는데 눌러도 반응이 없었다)
      onHole: _doneTip,
      onNext: () {
        sfx(Sfx.tap);
        _doneTip();
        // 출석 안내는 출석판을 바로 열어 첫날 도장을 받게 (D-185)
        if (id == 'checkIn') showCheckInSheet(context, game);
      },
    );
  }

  // ---------------------------------------------------------------- 행동

  Future<bool> _rewarded() async {
    if (!widget.ads.rewardedReady) _toast(tr('toast.adLoading'));
    final ok = await widget.ads.showRewarded();
    if (!ok) {
      _toast(tr('toast.adRetry'));
      Analytics.instance.adUnavailable();
    }
    return ok;
  }

  bool _gate(Feature f) {
    if (game.isUnlocked(f)) return true;
    _toast(tr('toast.featureLocked', {'n': Leveling.unlockLevel[f]}));
    return false;
  }

  /// 하루 상한이 있는 광고: 남은 횟수 확인 → 시청 → 기록.
  Future<bool> _rewardedCapped(AdKind kind) async {
    if (!game.canWatchAd(kind)) {
      _toast(tr('toast.adLimit'));
      return false;
    }
    if (!await _rewarded()) return false;
    game.recordAd(kind);
    return true;
  }

  Future<void> _onSpawnerTap() async {
    switch (game.tapSpawner()) {
      case TapResult.noEnergy:
        sfx(Sfx.error);
        // 첫날 에너지 선물 (D-314): 광고 · 상점보다 먼저
        if (game.freeRefillReady) {
          await _freeRefillDialog();
          return;
        }
        // 첫날 선물까지 다 쓰고 또 바닥났으면 상품보다 내일 선물 인사가 먼저 (D-396)
        if (game.takeGoodbye()) {
          if (await _goodbye('energy') || !mounted) return;
        }
        // 패키지를 한 번 본 뒤 타이머 안에 에너지가 떨어지면 한 번 더 (그 뒤로는 상점에만)
        // 설치한 날에는 한 번만, 두 번째는 다음 날로 (D-392)
        // 방금 다른 상품을 봤으면 에너지 창만 (D-404)
        if (!game.onInstallDay &&
            game.starterShows == 1 &&
            !_resting &&
            game.showStarterOffer()) {
          await showStarterOffer(context, widget.billing, game);
          return _rest();
        }
        if (await _energyDialog()) return _rest();
        // 에너지를 채우지 않고 닫은 순간: 알림이 꺼져 있으면 '가득 차면 알려 줄까요?' (D-171)
        // 채웠거나 방금 상품을 봤으면 묻지 않는다 (D-404)
        if (!mounted || _resting || game.energy >= GameConfig.energyPerTap) {
          return;
        }
        if (await maybeAskNotify(context, game)) return _rest();
        if (mounted) _restHint();
      case TapResult.boardFull:
        sfx(Sfx.error);
        final pair = _mergeCells();
        _toast(tr(pair == null ? 'toast.boardFull' : 'toast.fullMerge'));
        if (pair != null) _showHand(pair.$1, pair.$2);
      case TapResult.basketEmpty:
        sfx(Sfx.error);
        _toast(
          tr('toast.basketEmpty', {
            'time': fmtDuration(game.basketNextIn(game.basket)),
          }),
        );
      default:
        sfx(Sfx.spawn);
        haptic(Haptic.tick);
        if (game.energy >= GameConfig.energyPerTap * 3) _restHinted = false;
        unawaited(Analytics.instance.funnel('first_spawn'));
    }
  }

  /// 헤어지는 인사 (D-396). '내일 봐!'를 누르면 게임을 닫는다.
  Future<bool> _goodbye(String from) async {
    final bye = await showTomorrow(context, game, from);
    if (bye) unawaited(SystemNavigator.pop());
    return bye;
  }

  /// 정원 선물 상자: 아직이면 내일 받을 것을 보여 주고, 열렸으면 바로 받는다.
  void _onGiftBox() {
    final m = game.giftBoxMail;
    if (m == null) {
      sfx(Sfx.open);
      unawaited(showTomorrow(context, game, 'box'));
      return;
    }
    final r = game.claimMail(m.id);
    if (r == null) return;
    Analytics.instance.log('gift_box_open', {'id': m.id});
    RewardPopup.showBig(context, r, title: tr(m.titleKey));
  }

  /// 첫날 에너지 선물 (D-314): 민트가 에너지를 나눠 준다. 마지막 선물이면 내일 선물 안내.
  Future<void> _freeRefillDialog() async {
    final last = game.lastFreeRefill;
    final ok = await popDialog<bool>(
      context: context,
      builder: (ctx) => TapGuard(
        child: GameDialog(
          bg: 'renew_meadow',
          title: IconText(
            tr('beginner.refillTitle'),
            textAlign: TextAlign.center,
          ),
          content: PopupHero(
            art: ArtImage(
              Art.friend(Friends.byId('bori'), outfit: game.outfitOf('bori')),
              size: 110,
            ),
            big: tr('energy.watch', {'n': GameConfig.firstDayRefillEnergy}),
            note: tr(last ? 'beginner.refillLast' : 'beginner.refillBody'),
          ),
          actionsAlignment: MainAxisAlignment.center,
          onClose: () => Navigator.pop(ctx, false),
          actions: [
            FilledButton(
              style: framedButton(
                FilledButton.styleFrom(minimumSize: const Size(160, 50)),
                'button_green',
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(tr('mail.claim')),
            ),
          ],
        ),
      ),
    );
    if (ok == true && game.claimFreeRefill() && mounted) {
      sfx(Sfx.levelup);
      RewardPopup.show(
        context,
        const Reward(energy: GameConfig.firstDayRefillEnergy),
        title: tr('beginner.refillTitle'),
      );
    }
  }

  /// 묶음 상품을 함께 보여 줬으면 true.
  Future<bool> _energyDialog() async {
    final canAd = game.energyAdAvailable;
    // 묶음은 하루 두 번까지만 함께 (D-325: 에너지 창을 열 때마다 떠서 한 사람이 일주일에 48번 봤다). 상점에는 늘 있다
    final offer =
        game.energyBundleAvailable &&
        game.energy < GameConfig.energyPerTap * 10 &&
        await Prompts.takeEnergyOffer(game.dayKey);
    if (!mounted) return false;
    if (offer) {
      Analytics.instance.offerView(Offers.energy, 'energy_dialog');
    }
    final watch = await popDialog<Object>(
      context: context,
      builder: (ctx) => ListenableBuilder(
        listenable: game,
        builder: (ctx, _) {
          final full = game.energy >= game.energyCap;
          // 에너지가 거의 없을 때 하루 한 번 묶음 (D-110)
          final bundle =
              offer &&
              game.energyBundleAvailable &&
              game.energy < GameConfig.energyPerTap * 10;
          // 에너지가 바닥이면 낮잠 자는 민트 (D-232)
          final empty =
              game.energy < GameConfig.energyPerTap &&
              Art.frame('energy_empty_hero').available;
          // 상태 줄 · 아래 단추 줄을 뺀 높이. 묶음까지 함께 뜨면 카드와 그림 띠를 낮춰 한 화면에
          final tall =
              MediaQuery.sizeOf(context).height -
              MediaQuery.viewPaddingOf(context).vertical;
          final snug = bundle && tall < 880;
          // 바구니를 누르다 뜬 창: 잠깐 누름을 받지 않는다 (D-143)
          return TapGuard(
            // 상품 창과 같은 틀: 정원 그림 띠 → 이름 → 막대 (D-353)
            child: RichDialog(
              band: RichBand.scene(
                bg: 'renew_meadow',
                colors: const [Color(0xFFFFE3C2), Color(0xFFE6F2B8)],
                hero: BandProp(
                  empty
                      ? Art.frame('energy_empty_hero')
                      : Art.icon('energy_jar').available
                      ? Art.icon('energy_jar')
                      : Art.icon('energy'),
                  empty ? 0.98 : 0.8,
                  0.5,
                  0.5,
                ),
                props: [
                  BandProp(Art.frame('orn_pots'), 0.4, 0.13, 0.7),
                  BandProp(Art.frame('orn_bush'), 0.5, 0.92, 0.76),
                ],
              ),
              // (D-244 · D-405)
              bandRatio: snug ? (tall < 760 ? 4.4 : 2.9) : null,
              title: tr('energy.title'),
              body: [
                const SizedBox(height: 2),
                FillBar(
                  value: full
                      ? 1
                      : (game.energyProgress / game.energyRegenSeconds).clamp(
                          0.0,
                          1.0,
                        ),
                  note: full
                      ? tr('energy.fullNow')
                      : tr('energy.next', {
                          'time': fmtDuration(game.energyNextIn),
                        }),
                  label: '[[energy]] ${game.energy} / ${game.energyCap}',
                ),
                const SizedBox(height: 10),
                // 채우는 두 길을 같은 카드로 나란히, 상품은 그 아래 (D-405)
                if (canAd || !full)
                  Row(
                    children: [
                      if (canAd)
                        Expanded(
                          child: _EnergyWay(
                            n: Tuning.energyAdAmount,
                            snug: snug,
                            price: adFree
                                ? tr('shop.freeTag')
                                : '[[ad]] ${tr('shop.freeTag')}',
                            note: tr('energy.leftShort', {
                              'n': game.adsLeft(AdKind.energy),
                            }),
                            frame: 'button_purple',
                            onTap: () => Navigator.pop(ctx, true),
                          ),
                        ),
                      if (canAd && !full) const SizedBox(width: 8),
                      if (!full)
                        Expanded(
                          child: _EnergyWay(
                            n: Gems.refillEnergy,
                            snug: snug,
                            price: '[[diamond]] ${game.refillCost}',
                            note: tr('energy.now'),
                            frame: 'button_green',
                            onTap: () => Navigator.pop(ctx, 'gems'),
                          ),
                        ),
                    ],
                  ),
                if (bundle) const SizedBox(height: 10),
                if (bundle)
                  ListenableBuilder(
                    listenable: widget.billing,
                    builder: (_, _) => BundleCard(
                      energyBundle(widget.billing, game),
                      billing: widget.billing,
                      compact: true,
                    ),
                  ),
              ],
              onClose: () => Navigator.pop(ctx, false),
              actions: const [],
            ),
          );
        },
      ),
    );
    if (watch == 'gems') {
      if (!mounted) return offer;
      // 다이아를 쓰기 전에 한 번 확인 (D-143)
      if (game.gems >= game.refillCost &&
          !await confirmPurchase(
            context,
            art: Art.icon('energy'),
            title: tr('shop.refillShort', {'n': Gems.refillEnergy}),
            price: '[[diamond]] ${game.refillCost}',
          )) {
        return offer;
      }
      if (!mounted) return offer;
      if (game.buyEnergyRefill()) {
        RewardPopup.show(
          context,
          const Reward(energy: Gems.refillEnergy),
          title: tr('reward.bought'),
        );
      } else {
        _toast(tr('shop.notEnough'));
        _openShop(gems: true);
      }
      return offer;
    }
    if (watch == true && await _rewardedCapped(AdKind.energy)) {
      game.grantEnergyAd();
      if (mounted) {
        RewardPopup.show(
          context,
          Reward(energy: Tuning.energyAdAmount),
          title: tr('reward.ad'),
        );
      }
    }
    return offer;
  }

  /// [gems]: 다이아가 모자라거나 다이아 + 를 눌렀을 때. 다이아 칸이 보이게 연다 (D-404).
  void _openShop({bool gems = false}) {
    sfx(Sfx.open);
    game.markShopSeen(); // 코인 물건 점은 그날 한 번 보면 꺼진다
    showShopSheet(
      context,
      widget.billing,
      game,
      watchAd: _rewardedCapped,
      adFree: adFree,
      gems: gems,
    );
  }

  Future<void> _watchBoost() async {
    if (!_gate(Feature.boost)) return;
    sfx(Sfx.open);
    game.markBoostSeen();
    await showBoostSheet(
      context,
      game,
      watchAd: _rewardedCapped,
      adFree: adFree,
    );
  }

  /// 친구의 오늘 별 부탁이 끝났을 때: 광고로 +2.
  /// 오늘 부탁이 모두 끝났을 때: 가장 친한 친구가 광고를 보면 별 부탁 +2.
  Future<void> _allDoneDialog() {
    final pool = game.friends.toList()
      ..sort(
        (a, b) => (game.deliveries[b] ?? 0).compareTo(game.deliveries[a] ?? 0),
      );
    return _quotaDialog(pool.first, allDone: true);
  }

  bool _allDoneShown = false;

  /// 정원 왼쪽 아래 별 부탁 칩 글.
  /// 정원 재단장: 확인 → (광고) → 재단장 → 완료 창.
  Future<void> _renew() async {
    // 광고를 불러오는 몇 초 동안은 창이 없다: 그사이 또 눌러 두 번 묻지 않게
    if (_renewing) return;
    _renewing = true;
    try {
      await _renewSteps();
    } finally {
      _renewing = false;
    }
  }

  bool _renewing = false;
  Future<void> _renewSteps() async {
    // 창을 보는 사이에도 게임은 흐른다: 처음 보여 준 씨앗보다 적게 주지 않는다 (D-404)
    final loads = game.loads;
    final plain = game.renewSeedsWith(ad: false);
    final withAd = game.renewSeedsWith(ad: true);
    final pick = await showRenewConfirm(context, game, adFree: adFree);
    if (pick == null || !mounted) return;
    final seeds = max(pick ? withAd : plain, game.renewSeedsWith(ad: pick));
    // 되돌릴 수 없으니 광고를 보기 전에 한 번 더 (D-404)
    if (!await showRenewSure(
      context,
      game,
      ad: pick,
      adFree: adFree,
      seeds: seeds,
    )) {
      return;
    }
    if (!mounted) return;
    // 광고를 골랐는데 못 봤으면(로드 실패 · 취소) 재단장을 진행하지 않는다 (되돌릴 수 없는 동작)
    if (pick && !await _rewarded()) return;
    // 그사이 다른 기기 저장으로 바뀌었으면 앞 저장의 약속은 쓰지 않는다
    final got = game.renew(
      withAd: pick,
      atLeast: game.loads == loads ? seeds : 0,
    );
    if (got <= 0 || !mounted) return;
    // 지난 정원 장식의 축하가 새 정원에서 뜨지 않게
    _bought.clear();
    _boughtBack.clear();
    Navigator.of(context).popUntil((r) => r.isFirst);
    setState(() {
      _selected = null;
      _viewArea = game.currentArea;
    });
    final gift = game.lastRenewGift;
    if (gift != null) await showRenewParty(context, game, gift);
    // 첫 재단장: 파티 · 새 회차 창이 다 닫히면 졸업 정원 이야기 (D-267)
    _catchUpFieldIntro();
  }

  /// 졸업 정원이 열렸는데 소개를 아직 안 봤으면 (첫 재단장 직후 · 이미 재단장한 유저는 앱을 켰을 때).
  /// 다른 창이 다 닫힌 뒤에. '가 보기' 를 누르면 바로 졸업 정원 꾸미기로.
  void _catchUpFieldIntro() {
    // 재단장 직후에는 첫 정원부터, 소개는 그다음에 앱을 켰을 때 (D-404)
    if (!game.needsFieldIntro || game.inFreshYard) return;
    _whenIdle(_fieldIntro, delay: const Duration(milliseconds: 800));
  }

  Future<void> _fieldIntro() async {
    if (!game.needsFieldIntro) return;
    final go = await showFieldIntro(context, game);
    if (!go || !mounted) return;
    // 빈 땅만 보여 주지 않고 바로 꾸미기 화면으로. 닫으면 첫 화면에도 그 정원이 떠 있다
    setState(() => _viewArea = FieldGarden.view);
    await showFieldEditor(context, game);
  }

  /// 최고 단계 아이템 선물: 친구를 고른다 (하트가 덜 찬 친구가 앞).
  Future<void> _giftDialog(int cell) async {
    final it = game.board[cell];
    if (it == null) return;
    final list = game.friends.toList()
      ..sort((a, b) => game.affection(a).compareTo(game.affection(b)));
    final pick = await popDialog<String>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'candy_village',
        banner: 'gold',
        stage: ArtImage(Art.item(it.chain, it.level), size: 96),
        title: IconText(tr('gift.title'), textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FitLine.oneLine(
              tr('gift.note', {'coins': fmt(game.giftCoins(it))}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF6B5A44)),
            ),
            const SizedBox(height: 10),
            // 넷이면 두 줄로 고르게 (셋 + 외톨이 하나가 되지 않게)
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: list.length == 4 ? 180 : double.infinity,
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.center,
                children: [
                  for (final id in list)
                    GestureDetector(
                      onTap: () => Navigator.pop(ctx, id),
                      child: Container(
                        width: 82,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: const Color(0xFFE2D3B5),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          children: [
                            ArtImage(
                              Art.friend(
                                Friends.byId(id),
                                outfit: game.outfitOf(id),
                              ),
                              size: 44,
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 3,
                              ),
                              child: FitLine.oneLine(
                                friendName(id),
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            IconText(
                              '[[heart]]${game.affection(id)}/${Friends.maxAffection}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.black54,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (pick == null || !mounted) return;
    if (game.giftMaxItem(cell, pick)) setState(() => _selected = null);
  }

  /// 레벨 배지를 누르면: 경험치를 어떻게 얻는지.
  Future<void> _xpInfo() => popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: 'orchard',
      stage: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ArtImage(
            Art.friend(
              Friends.byId('bori'),
              happy: true,
              outfit: game.outfitOf('bori'),
            ),
            size: 96,
          ),
          _LevelBadge(
            level: game.level,
            progress: game.xp / game.xpToNext,
            dim: 66,
          ),
        ],
      ),
      title: IconText(tr('xp.title'), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(ctx),
      // 무대에 레벨 배지, 아래로 막대 → 받을 것 → 방법 (D-401)
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MeterCard(
            art: IconText.resolve('xp'),
            label: tr('xp.to', {'lv': game.level + 1}),
            n: game.xp,
            max: game.xpToNext,
          ),
          const SizedBox(height: 10),
          // 다음 레벨에 받는 것 · 열리는 것 (D-080)
          Container(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF1CF),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE2C48E), width: 1.5),
            ),
            child: Column(
              children: [
                IconText(
                  tr('xp.next', {'lv': game.level + 1}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF8A5A1E),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    for (final (i, (art, v)) in [
                      (Art.coin, fmt(game.levelUpCoinsAt(game.level + 1))),
                      (
                        Art.icon('energy'),
                        '+${Leveling.levelUpEnergy(game.level + 1, 0)}',
                      ),
                      (
                        Art.icon('diamond'),
                        '+${game.levelUpGemsAt(game.level + 1)}',
                      ),
                    ].indexed) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _XpReward(art: art, value: v),
                      ),
                    ],
                  ],
                ),
                for (final f in Feature.values)
                  if (Leveling.unlockLevel[f] == game.level + 1)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: IconText(
                        tr('xp.unlock', {'name': featureName(f)}),
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          color: Palette.primary,
                        ),
                      ),
                    ),
                if (Leveling.areaLevel(game.currentArea + 1) == game.level + 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: IconText(
                      tr('xp.area'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Palette.primary,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          // 레벨업 방법 (D-082): 수치 없이 세 줄만
          IconText(
            tr('xp.how'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
          const SizedBox(height: 6),
          OfferFacts([
            (Art.icon('friends'), tr('xp.order')),
            (Art.icon('decorate'), tr('xp.decor')),
            (Art.icon('book'), tr('xp.discover')),
          ]),
        ],
      ),
    ),
  );

  /// 코인 캡슐을 누르면: 수입이 어떻게 정해지는지 (수입 요약, D-080).
  final _kHudRow = GlobalKey();
  double _hudScale = 1;

  /// 좁은 폰 (D-246): 재화 줄이 절반 크기로 줄어 읽기 어려웠다 → 레벨 · 버튼을 줄이고
  /// 코인 아랫줄(시간당) · 다이아 + 를 빼서 숫자를 크게. 시간당은 코인을 누르면 계산서로 본다.
  bool get _narrowHud => MediaQuery.sizeOf(context).width < 380;

  /// 위쪽 재화 줄 (코인 · 별 · 다이아). 폭이 모자라면 통째로 줄어든다.
  Widget _hudPills() => FittedBox(
    fit: BoxFit.scaleDown,
    alignment: Alignment.centerLeft,
    child: Row(
      key: _kHudRow,
      children: [
        // 코인 숫자만 0.1초 박자로 오른다 (D-403: 전에는 숫자 하나 때문에 첫 화면을 통째로 다시 만들었다)
        ListenableBuilder(
          key: _kCoinPill,
          listenable: game.beat,
          builder: (_, _) => _Pill(
            onTap: _incomeInfo,
            icon: Art.coin,
            text: fmt(max(0, game.coins - _held.coins)),
            compact: _narrowHud,
            sub: _narrowHud
                ? null
                : game.autoIdle
                ? tr('hud.perHourAuto', {
                    'v': fmt(game.incomePerHour * game.idleMult),
                    'p': (game.autoIdleBonus * 100).round(),
                  })
                : tr('hud.perHour', {'v': fmt(game.incomePerHour)}),
          ),
        ),
        SizedBox(width: _narrowHud ? 4 : 6),
        _Pill(
          key: _kStarPill,
          icon: Art.star,
          text: fmt(max(0, game.stars - _held.stars).toDouble()),
          compact: _narrowHud,
          // 코인 · 다이아는 눌리는데 별만 아무 일이 없었다 (D-322)
          onTap: () => _toast(tr('hud.starInfo')),
        ),
        SizedBox(width: _narrowHud ? 4 : 6),
        Stack(
          clipBehavior: Clip.none,
          children: [
            _Pill(
              key: _kGems,
              icon: Art.icon('diamond'),
              text: fmt(max(0, game.gems - _held.gems).toDouble()),
              plus: !_narrowHud,
              compact: _narrowHud,
              onTap: () => _openShop(gems: true),
            ),
            // 다이아 칸에는 점을 두지 않는다 (D-201: 숫자를 가렸고, 상점 버튼 점과 같은 뜻)
          ],
        ),
      ],
    ),
  );

  Future<void> _incomeInfo() {
    // 계산서처럼 (D-082): 아이템별 기본 수입 → 소계 → 곱해지는 효과 → 곱 합계 → 총합
    final byChain = <Chain, double>{};
    for (final it in game.board) {
      if (it == null || it.isBubble) continue;
      byChain[it.chain] =
          (byChain[it.chain] ?? 0) +
          game.incomeOf(it.chain, it.level) *
              Upgrades.chainPower(game.lv(Upgrades.powerOf(it.chain))) *
              3600;
    }
    // 줄마다 반올림한 값으로 더해야 계산서가 딱 맞는다
    if (byChain.values.every((v) => v < 1000)) {
      byChain.updateAll((_, v) => v.roundToDouble());
    }
    final items = byChain.values.fold<double>(0, (a, b) => a + b);
    final mults = <(String, double)>[
      (
        tr('income.upgrade'),
        Upgrades.incomeMultiplier(game.lv(UpgradeType.income)),
      ),
      (tr('income.friends'), 1 + game.buff(FriendBuff.income)),
      (tr('income.seeds'), game.seedMultiplier),
      if (game.boostActive) (tr('income.boost'), 2.0),
      if (game.autoIdle) (tr('income.auto'), game.idleMult),
    ].where((e) => e.$2 > 1.0005).toList();
    final mult = mults.fold<double>(1, (a, e) => a * e.$2);
    String times(double m) => m < 10
        ? m.toStringAsFixed(2)
        : m < 1000
        ? m.toStringAsFixed(1)
        : fmt(m);
    const ink = Color(0xFF5E4B36);
    Widget line(String a, String b, {bool sub = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: IconText(
              a,
              style: TextStyle(
                fontSize: 15,
                color: sub ? Palette.primary : ink,
              ),
            ),
          ),
          IconText(
            b,
            style: TextStyle(fontSize: 15, color: sub ? Palette.primary : ink),
          ),
        ],
      ),
    );
    const rule = Divider(height: 10, thickness: 1.2, color: Color(0xFFE2D3B5));
    return popDialog<void>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'greenhouse',
        stage: ArtImage(Art.icon('coins_l'), size: 110),
        title: IconText(tr('income.title'), textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 총액을 먼저 크게, 어디서 왔는지는 그 아래 그림 칸으로 (D-399)
            OfferPlate(
              big: '[[coin]] ${fmt(items * mult)}',
              note: tr('income.total'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final (i, c) in [
                  for (final c in Chain.values)
                    if ((byChain[c] ?? 0) > 0) c,
                ].indexed) ...[
                  if (i > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(4, 7, 4, 7),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFE2D3B5),
                          width: 1.5,
                        ),
                      ),
                      child: Column(
                        children: [
                          ArtImage(Art.item(c, 3), size: 34),
                          const SizedBox(height: 2),
                          FitLine.oneLine(
                            fmt(byChain[c]!),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 15, color: ink),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            line(tr('income.items'), '[[coin]]${fmt(items)}', sub: true),
            if (mults.isNotEmpty) ...[
              // 배율끼리는 곱한다 (D-262: '+%' 로 보여 더하는 줄 알았다). 줄마다 ×, 합계도 ×
              for (final (a, m) in mults) line(a, '×${times(m)}'),
              rule,
              line(tr('income.multTotal'), '×${times(mult)}', sub: true),
            ],
            rule,
            line(
              tr('income.offline'),
              tr('unit.hour', {'n': game.offlineCap.inHours}),
            ),
            // 코인 보상은 여기 수입과 다른 배율: 헷갈리던 두 말을 한자리에서 (D-325)
            if (game.coinRewardMult > 1.0005)
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: HintLabel(
                        hint: tr('hint.reward'),
                        child: IconText(
                          tr('income.reward'),
                          style: const TextStyle(fontSize: 15, color: ink),
                        ),
                      ),
                    ),
                  ),
                  IconText(
                    '×${times(game.coinRewardMult)}',
                    style: const TextStyle(fontSize: 15, color: ink),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  /// 계절 세트 완성: 레벨 업처럼 화면 가운데 축하 창.
  /// 계절 세트 완성 (D-231): 그 구역 장식 8개를 계절 디자인 그대로 한 줄씩 + 금색 '구경하기'.
  Future<void> _seasonSetDialog(int area, int style) {
    final def = Garden.areaAt(area);
    return RewardPopup.showGoods(
      context,
      title: tr('season.title'),
      goods: [
        for (final d in def.decor)
          Goods(Art.decorStyle(d, style), decorName(d)),
      ],
      sub: tr('season.note', {
        'area': areaName(def),
        'n': (Garden.seasonSetBonus * 100).round(),
      }),
      ok: tr('season.ok'),
      gold: true,
      box: false,
    );
  }

  Future<void> _quotaDialog(String friendId, {bool allDone = false}) async {
    if (game.quotaTotal) return _quotaTotalDialog();
    final f = Friends.byId(friendId);
    final watch = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'greenhouse',
        banner: 'gold',
        title: IconText(
          allDone ? tr('quota.allTitle') : tr('quota.title'),
          textAlign: TextAlign.center,
        ),
        stage: ArtImage(
          Art.friendPose(f, 'cheer', outfit: game.outfitOf(friendId)) ??
              Art.friend(f, happy: true, outfit: game.outfitOf(friendId)),
          size: 120,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeterCard(
              art: Art.icon('star'),
              label: tr('quota.of', {'name': friendName(friendId)}),
              n: game.starOrderLimit(friendId),
              max: game.starOrderLimit(friendId),
            ),
            const SizedBox(height: 10),
            _quotaGift(),
            if (game.friendLevel(friendId) < Friends.starMilestone) ...[
              const SizedBox(height: 8),
              OfferNote(tr('quota.lvHint', {'m': Friends.starMilestone})),
            ],
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx, false),
        actions: [
          DialogAdButton(
            label: tr('offer.watch'),
            sub: tr('energy.left', {'n': game.adsLeft(AdKind.quota)}),
            adFree: adFree,
            onTap: () => Navigator.pop(ctx, true),
          ),
        ],
      ),
    );
    if (watch == true && await _rewardedCapped(AdKind.quota)) {
      game.grantQuotaAd(friendId);
      if (mounted) {
        RewardPopup.show(
          context,
          const Reward(),
          title: tr('reward.ad'),
          art: Art.friend(Friends.byId(friendId), happy: true),
          sub: tr('reward.quotaAd', {
            'name': friendName(friendId),
            'n': OrderQuota.perAd,
          }),
        );
      }
    }
  }

  /// 광고를 보면 받는 것: 별 부탁 몇 번 + 에너지.
  Widget _quotaGift() => RewardTiles([
    RewardTile(
      art: ArtImage(Art.icon('star_jar'), size: 58),
      value: '+${OrderQuota.perAd}',
      label: tr('quota.unit'),
    ),
    if (Tuning.quotaAdEnergy > 0)
      RewardTile(
        art: ArtImage(Art.icon('energy_jar'), size: 58),
        value: '+${Tuning.quotaAdEnergy}',
        label: tr('energy.title'),
      ),
  ]);

  /// 오늘 별 부탁 총량을 다 썼을 때 (D-230): 큰 숫자 한 줄 + 짧은 인사 + 광고 (별 부탁 · 에너지).
  Future<void> _quotaTotalDialog() async {
    final fs = game.friends.toList()
      ..sort(
        (a, b) => (game.deliveries[b] ?? 0).compareTo(game.deliveries[a] ?? 0),
      );
    final cap = game.starOrdersCapToday;
    final energy = Tuning.quotaAdEnergy;
    // 아직 남았으면 '끝' 대신 남은 수 (D-262: 남았는데 '오늘 별 부탁 끝!' 이 떴다)
    final left = game.starOrdersLeftToday;
    final canAd = left <= 0 && game.adsLeft(AdKind.quota) > 0;
    final watch = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'renew_meadow',
        // 꽃가루는 다 했을 때만 (남은 수를 보러 열어도 터졌다)
        banner: left > 0 ? 'green' : 'gold',
        title: IconText(
          tr(left > 0 ? 'quota.todayTitle' : 'quota.totalTitle'),
          textAlign: TextAlign.center,
        ),
        stage: Art.frame('quota_done_hero').available
            ? ArtImage(Art.frame('quota_done_hero'), size: 150)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final f in fs.take(3))
                    ArtImage(
                      Art.friend(Friends.byId(f), happy: true),
                      size: 60,
                    ),
                ],
              ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeterCard(
              art: Art.icon('star'),
              label: left > 0
                  ? tr('quota.leftShort', {'n': left})
                  : tr('quota.allShort'),
              n: game.starOrdersUsedToday,
              max: cap,
            ),
            const SizedBox(height: 10),
            if (canAd)
              _quotaGift()
            else
              OfferNote(left > 0 ? tr('quota.howStar') : tr('quota.tomorrow')),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx, false),
        actions: [
          if (canAd)
            DialogAdButton(
              label: tr('offer.watch'),
              sub: tr('energy.left', {'n': game.adsLeft(AdKind.quota)}),
              adFree: adFree,
              onTap: () => Navigator.pop(ctx, true),
            ),
        ],
      ),
    );
    if (watch == true && await _rewardedCapped(AdKind.quota)) {
      game.grantQuotaAd();
      if (mounted) {
        RewardPopup.showGoods(
          context,
          title: tr('reward.ad'),
          goods: [
            Goods(
              Art.icon('star_jar'),
              tr('quota.moreOrders', {'n': OrderQuota.perAd}),
            ),
            if (energy > 0)
              Goods(
                Art.icon('energy_jar'),
                tr('quota.moreEnergy', {'n': energy}),
              ),
          ],
          sub: tr('quota.adSub'),
        );
      }
    }
  }

  /// 맨 아랫줄 보관 칸: 다이아로 영구 해금 (정원 패스는 2칸 바로).
  Future<void> _vaultDialog(int cell) async {
    final cost = game.vaultCostNext;
    final enough = game.gems >= cost;
    final ok = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'seaside',
        title: IconText(tr('vault.title'), textAlign: TextAlign.center),
        stage: ArtImage(
          Art.hero('vault_open_hero') ?? Art.icon('storage'),
          size: 130,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 이 칸이 무엇을 해 주는지 (D-399: 맡겨 두는 칸이라는 말이 없었다)
            OfferFacts([
              (Art.icon('storage'), tr('vault.f1')),
              (Art.icon('auto'), tr('vault.f2')),
              (Art.icon('order_book'), tr('vault.f3')),
              (Art.icon('coins_s'), tr('vault.f4')),
            ]),
            const SizedBox(height: 8),
            OfferNote(tr('vault.keep')),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx, false),
        actions: [
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size(120, 48)),
              'button_green',
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: IconText(
              enough
                  ? '${tr('cell.open')}  [[diamond]] $cost'
                  : tr('vault.needGems'),
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    if (game.buyVault(cell)) {
      sfx(Sfx.unlock);
    } else {
      _openShop(gems: true);
    }
  }

  Future<void> _watchCoinBag() async {
    if (!_gate(Feature.coinBag)) return;
    if (await _rewardedCapped(AdKind.coinBag)) {
      final c = game.grantCoinBag();
      if (mounted) {
        RewardPopup.show(
          context,
          Reward(coins: c.round()),
          title: tr('reward.ad'),
        );
      }
    }
  }

  /// 부탁 바꾸기: 하루 3번 무료, 그다음은 광고.
  Future<void> _refreshOrder(int i) async {
    if (game.freeRerollsLeft > 0) {
      final o = game.refreshOrder(i);
      sfx(Sfx.open);
      _toast(
        o != null && game.orderGivesStars(o)
            ? tr('toast.rerollStar')
            : tr('toast.rerollFree', {'n': game.freeRerollsLeft}),
      );
    } else if (await _rewardedCapped(AdKind.refresh)) {
      final o = game.refreshOrder(i);
      sfx(Sfx.open);
      _toast(
        tr(
          o != null && game.orderGivesStars(o)
              ? 'toast.rerollStar'
              : 'toast.rerollAd',
        ),
      );
    }
  }

  void _onSlotTap(int slot) {
    // 졸업 정원 (D-265): 누르면 꾸미기
    if (_viewArea == FieldGarden.view) {
      showFieldEditor(context, game);
      return;
    }
    // 이벤트 정원 (D-240): 놓은 순서대로 값이 오른다
    final ev = EventGardens.byView(_viewArea);
    if (ev != null) {
      if (game.isPlaced(_viewArea, slot)) return;
      if (game.placeAt(_viewArea, slot)) return;
      final d = ev.area.decor[slot];
      _toast(
        tr('toast.needStars', {
          'emoji': decorToken(d),
          'name': decorName(d),
          'cost': game.slotCost(_viewArea, slot),
        }),
      );
      return;
    }
    // 놓은 장식: 디자인 화면으로 (D-063)
    if (game.isPlaced(game.currentArea, slot)) {
      final d = Garden.areaAt(game.currentArea).decor[slot];
      if (Art.decorStyles(d).length > 1) {
        sfx(Sfx.open);
        showStyleSheet(context, game, game.currentArea, slot);
      }
      return;
    }
    if (game.areaLocked) {
      _toast(tr('toast.areaLocked', {'n': game.areaRequiredLevel}));
    } else if (game.canPlace(slot)) {
      game.placeDecor(slot);
    } else {
      final d = Garden.areaAt(game.currentArea).decor[slot];
      _toast(
        tr('toast.needStars', {
          'emoji': decorToken(d),
          'name': decorName(d),
          'cost': game.decorCost(slot),
        }),
      );
    }
  }

  Future<void> _onLockedCell(int cell) async {
    // 첫 정원에서는 다이아 이야기를 꺼내지 않는다 (보통 자물쇠로 보인다)
    if (game.inFirstYard && GameConfig.isVault(cell)) {
      return _toast(tr('cell.later'));
    }
    if (GameConfig.isVault(cell)) return _vaultDialog(cell);
    if (game.level < game.nextCellLevel) {
      _toast(tr('cell.needLevel', {'n': game.nextCellLevel}));
      return;
    }
    final cost = game.nextCellCost;
    final enough = game.coins >= cost;
    final ok = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'yard',
        title: IconText(tr('cell.title'), textAlign: TextAlign.center),
        stage: ArtImage(
          Art.hero('vault_open_hero') ?? Art.icon('storage'),
          size: 130,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            RewardTiles([
              RewardTile(
                art: ArtImage(Art.icon('expand'), size: 58),
                value: '+1',
                label: tr('cell.unit'),
              ),
            ]),
            const SizedBox(height: 8),
            OfferNote(tr('cell.more')),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx, false),
        actions: [
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size(120, 48)),
              'button_green',
            ),
            onPressed: enough ? () => Navigator.pop(ctx, true) : null,
            child: IconText(
              enough
                  ? '${tr('cell.open')}  [[coin]] ${fmt(cost)}'
                  : tr('trip.noCoins', {'n': fmt(cost - game.coins)}),
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
    if (ok == true && game.buyCell(cell)) sfx(Sfx.unlock);
  }

  Future<void> _onBubble(int cell) async {
    // 창 · 광고가 떠 있는 동안 비눗방울이 터지지 않게 (터지면 아무것도 못 받는다)
    final release = RewardHold.bubble(game, cell);
    try {
      await _bubbleFlow(cell);
    } finally {
      release();
    }
  }

  Future<void> _bubbleFlow(int cell) async {
    final bk = game.board[cell]?.boost;
    final pick = await popDialog<String>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'cloud_garden',
        title: IconText(tr('bubble.title'), textAlign: TextAlign.center),
        content: PopupHero(
          // 비눗방울 안의 아이템이 보이게: 아이템 위에 반투명 방울 (D-132)
          art: game.board[cell] == null
              ? ArtImage(Art.bubble, size: 84)
              : bk != null
              // 부스트 방울 (D-246): 안에 든 부스트 그림
              ? SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      ArtImage(Art.icon(boostIcon(bk)), size: 62),
                      Opacity(
                        opacity: 0.55,
                        child: ArtImage(Art.bubble, size: 96),
                      ),
                    ],
                  ),
                )
              : SizedBox(
                  width: 96,
                  height: 96,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      // 꺼내면 황금 반짝 (D-460)
                      SpecialArt(
                        kind: 1,
                        art: Art.item(
                          game.board[cell]!.chain,
                          game.board[cell]!.level,
                        ),
                        size: 62,
                      ),
                      Opacity(
                        opacity: 0.35,
                        child: ArtImage(Art.bubble, size: 96),
                      ),
                      Positioned(
                        right: 2,
                        top: 2,
                        child: ArtImage(Art.icon('free_gift'), size: 30),
                      ),
                    ],
                  ),
                ),
          big: game.board[cell] == null
              ? ''
              : bk != null
              ? tr('boost.trialLine', {
                  'name': tr('boost.${bk.name}'),
                  'n': Boosts.trial.inMinutes,
                })
              : tr('special.foundGift'),
          note: tr(bk != null ? 'bubble.boostNote' : 'special.foundGift.sub'),
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx),
        actions: [
          DialogAdButton(
            label: tr('bubble.ad'),
            adFree: adFree,
            onTap: () => Navigator.pop(ctx, 'ad'),
          ),
          // 광고로만 꺼낸다 (D-246 · D-460): 무엇이 나올지 모르는 선물을 다이아로 팔지 않는다
        ],
      ),
    );
    if (pick == 'ad') {
      // 붙잡은 채로 꺼낸다 (원래 시간이 지났어도 받는다)
      if (await _rewarded() && game.popBubble(cell)) {
        sfx(Sfx.unlock);
        if (bk != null) {
          _showBoostTrial(bk, Boosts.trial);
        } else {
          _showFreed(cell);
        }
      }
    }
  }

  /// 체험 부스트가 켜졌다고 알려 준다 (D-246).
  void _showBoostTrial(BoostKind k, Duration d) {
    if (!mounted) return;
    RewardPopup.show(
      context,
      const Reward(),
      title: tr('reward.ad'),
      art: Art.icon(boostIcon(k)),
      sub: tr('boost.trialOn', {
        'name': tr('boost.${k.name}'),
        'n': d.inMinutes,
      }),
    );
  }

  /// 비눗방울에서 꺼낸 아이템을 그림 · 이름으로 알려 준다.
  void _showFreed(int cell) {
    final it = game.board[cell];
    if (it == null || !mounted) return;
    final name = itemName(Chains.item(it.chain, it.level));
    RewardPopup.show(
      context,
      const Reward(),
      title: tr('reward.ad'),
      art: Art.item(it.chain, it.level),
      sub:
          '${tr('reward.bubble', {'name': name})}\n${tr('special.foundGift.sub')}',
    );
  }

  /// 손님과 있는 동안과 그 뒤 잠깐: 장식 권유 같은 다른 창이 바로 이어 뜨지 않게 (D-455).
  bool _guesting = false;
  Timer? _guestRest;

  Future<void> _onVisitorTap() async {
    if (_guesting) return;
    _guestRest?.cancel();
    _guesting = true;
    // 창 · 광고가 떠 있는 동안 손님이 떠나지 않게 (떠나면 아무것도 못 받는다)
    final release = RewardHold.visitor(game);
    try {
      // 이야기가 있으면 이야기 먼저, 마지막 버튼이 그대로 선물 창으로 이어진다
      final tale = game.guestTale != null;
      if (tale && !await showGuestTale(context, game)) return;
      if (mounted) await _visitorFlow(tale: tale);
    } finally {
      release();
      _guesting = false;
      _calmSec = 0;
      if (mounted) _guestRest = Timer(const Duration(seconds: 8), () {});
    }
  }

  Future<void> _visitorFlow({bool tale = false}) async {
    final id = game.guestId;
    final hello = tale
        ? tr('guest.open.$id.${(game.guestPartsOf(id) - 1).clamp(0, 2)}')
        : OneLiner.guestSay[id]!.say();
    final withAd = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: StageBand.here,
        banner: 'gold',
        title: IconText(
          tr('guest.gift', {'name': friendName(id)}),
          textAlign: TextAlign.center,
        ),
        onClose: () => Navigator.pop(ctx),
        stage: ArtImage(Art.guest(id, 'gift'), size: 124),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            GardenBubble(text: hello, size: 15, down: true),
            const SizedBox(height: 10),
            GuestOffer(
              guest: id,
              plain: game.guestGift(withAd: false),
              big: game.guestGift(withAd: true),
              ad: !adFree,
              onPick: (big) => Navigator.pop(ctx, big),
            ),
          ],
        ),
      ),
    );
    if (withAd == null) return;
    if (withAd && !widget.ads.rewardedReady) _toast(tr('toast.adLoading'));
    final ok = withAd ? await widget.ads.showRewarded() : false;
    if (withAd && !ok) {
      // 광고가 없으면 손님을 그대로 두고 알린다 (기본 보상으로 몰래 넘기지 않는다)
      _toast(tr('toast.adRetry'));
      Analytics.instance.adUnavailable();
      return;
    }
    final r = game.claimVisitor(withAd: ok); // 붙잡은 채로 받는다
    if (r != null && mounted) {
      await RewardPopup.showGuest(
        context,
        Reward(
          coins: r.coins.round(),
          stars: r.stars,
          energy: r.energy,
          gems: r.gems,
        ),
        guest: id,
        card: r.card,
        say: OneLiner.guestBye[id]!.say(),
        sub: r.boost == null
            ? null
            : tr('boost.trialOn', {
                'name': tr('boost.${r.boost!.name}'),
                'n': GameState.guestBoost.inMinutes,
              }),
      );
    }
  }

  // ---------------------------------------------------------------- 화면

  // 튜토리얼이 가리키는 위치
  final _kSpawner = GlobalKey();
  final _kBoard = GlobalKey();
  final _kOrders = GlobalKey();
  final _kDecor = GlobalKey();
  final _kStuckPick = GlobalKey();
  final _kGarden = GlobalKey();
  final _kShop = GlobalKey();
  final _kCoinBag = GlobalKey();
  final _kStack = GlobalKey();
  final _kGems = GlobalKey();
  final _kCoinPill = GlobalKey();
  final _kStarPill = GlobalKey();
  final _kMenu = GlobalKey();
  final _kGifts = GlobalKey();

  // ---------------------------------------------------------------- 튜토리얼
  // 0 인사 → 1 바구니 3번 → 2 합치기 → 3 부탁 → 4 꾸미기 → 5 정원 · 방치 수익 → 끝(99)
  static const _tutPref = 'tutorial_v1';
  static const _tutDone = 99;
  int _tut = _tutDone;

  Future<void> _loadTutorial() async {
    final p = await SharedPreferences.getInstance();
    // 진행은 계정 저장에 둔다 (새 계정은 같은 기기에서도 처음부터). 예전 저장만 기기 값
    var step = game.tutorial >= 0 ? game.tutorial : (p.getInt(_tutPref) ?? 0);
    // 이미 한참 진행한 플레이어에게는 다시 보여 주지 않는다
    if (step == 0 && (game.level >= 3 || game.totalMerges > 20))
      step = _tutDone;
    game.tutorial = step; // 판단한 단계를 저장에도 (리스너가 되돌리지 않게)
    if (mounted) setState(() => _tut = step);
    _tutLoaded = true;
    await _baselineTips();
    _tipsReady = true;
    _quietUntil = DateTime.now().add(const Duration(milliseconds: 1500));
    _checkNewTips();
    _greet();
    // 레이아웃이 끝난 뒤 위치를 다시 잰다
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  late final AppLifecycleListener _resume;
  String _seenDay = '';

  /// 앱을 끄지 않고 다음 날 돌아왔을 때 (D-339): 새로 켰을 때와 똑같이.
  void _newDayCheck() {
    if (!_tipsReady || _tut != _tutDone || _seenDay == game.dayKey) return;
    _greet();
  }

  /// 앱을 열었을 때 뜨는 창 (D-404). 저마다 따로 뜨던 것을 한 줄로 세운다:
  /// '쉬는 동안' 창(main.dart) → 출석 선물 → 그 밖에 하나만. 나머지는 다음에 열 때 (선물 · 이야기는 그대로 남아 있다).
  bool _greeting = false;

  /// 앱을 연 뒤 여는 창 차례가 한 번 지나갔다.
  bool _greeted = false;

  /// 여는 창을 보고 난 직후에는 '별이 모였어요' 도 잠깐 기다린다 (정원을 먼저 보게).
  Timer? _goalHold;

  void _greet() {
    if (_greeting) return;
    _greeting = true;
    _seenDay = game.dayKey;
    // '쉬는 동안' 창도 여는 창으로 센다
    var shown =
        HomeScreen.welcomePending || ModalRoute.of(context)?.isCurrent == false;
    _whenIdle(() async {
      try {
        final gift =
            _tut == _tutDone &&
            game.level >= 2 &&
            _checkInTime &&
            !_beforeFirstDecor;
        if (gift) {
          shown = true;
          await showCheckInSheet(context, game);
          if (!mounted) return;
        }
        final next = _greetNext(gift: gift);
        if (next != null) {
          shown = true;
          await _homeFree();
          if (mounted) await next();
        }
      } finally {
        _greeting = false;
        _greeted = true;
      }
      if (!mounted) return;
      if (shown && !(_goalHold?.isActive ?? false)) {
        _goalHold = Timer(const Duration(seconds: 20), _checkGoal);
      }
      if (_tut != _tutDone || _beforeFirstDecor) return;
      // 부스트 맛보기 (D-246): 이미 Lv3 을 넘긴 기존 유저도 한 번. 켜자마자는 아니다 (D-404)
      if (game.boostTrialDue) _ask('boost', _boostTrialOffer, gap: 12);
      // 바질을 만나자마자 껐으면 새싹 패키지를 아직 못 봤다 (D-404)
      if (game.starterDue) _starterSoon();
    }, delay: const Duration(milliseconds: 600));
  }

  Future<void> _homeFree() {
    final c = Completer<void>();
    _whenIdle(c.complete);
    return c.future;
  }

  /// 이번에 하나만 보여 줄 것. 끝나면 사라지는 것이 앞, 파는 것은 출석 선물이 없는 때에만.
  /// 소식은 출석 선물 뒤에도 (하루 한 번 오는 유저는 늘 출석 선물이 있어 영영 못 봤다).
  Future<void> Function()? _greetNext({required bool gift}) {
    if (_tut != _tutDone) return _missedScene();
    // 꽃이 다 폈는데 엔딩을 미뤄 두었다 (D-437). 엔딩을 본 날은 다른 창을 권하지 않는다
    if (game.endingDue) return _openEnding;
    if (game.bloomToday) return null;
    // 이야기가 생기기 전부터 하던 플레이어도 첫 만남 장면을 한 번
    if (!game.storyIntroSeen && !_beforeFirstDecor) {
      return () => showStoryIntro(context, game);
    }
    // 패키지로 받은 기간제 패스: 사흘 전 · 하루 전 · 끝난 날 한 번씩
    final offer = !gift && !_beforeFirstDecor;
    if (game.passNoticeDue != null) return _offered(_passNotice);
    // 새 달 이벤트 첫 접속 (D-237 · D-240): 그달 한 번. 첫 회차 유저는 연못에서 바질을 만난 뒤 (D-462)
    if (_eventNoticeDue) return _offered(_eventNotice);
    // 기간 한정 묶음 마감 알림은 하루 한 번 규칙과 따로 (D-244)
    if (offer && game.offerEndingDue != null) return _offered(_offerEnding);
    final scene = _missedScene();
    if (scene != null) return scene;
    // 새로 열린 단계 묶음을 보기 전에 앱을 껐다
    if (offer && game.milestoneNew && !game.beforeBasil) {
      return _offered(_showMilestone);
    }
    // 그 밖의 큰 알림 (D-243): 하루에 하나만
    if (!_beforeFirstDecor && game.bigNoticeFree) {
      final big = _news() ?? (offer ? _sale() : null);
      if (big != null) return _offered(big);
    }
    return null;
  }

  /// 권하는 창으로 센다: 보고 나면 다음 권하는 창이 쉰다.
  Future<void> Function() _offered(Future<void> Function() show) => () async {
    await show();
    _rest();
  };

  bool get _eventNoticeDue {
    final ev = game.currentEvent;
    return game.level >= 3 &&
        !_beforeFirstDecor &&
        !game.beforeBasil &&
        ev != null &&
        !game.eventStorySeen.contains('${ev.id}:notice');
  }

  /// 그달 이벤트를 아직 모르는 유저: 장면이 다 지나가고 한숨 돌린 뒤에 알린다 (D-244 · D-404).
  void _eventSoon() {
    if (_tut != _tutDone || !_eventNoticeDue) return;
    _ask('event', () async {
      if (!_eventNoticeDue) return false;
      await _eventNotice();
      return true;
    }, gap: 20);
  }

  /// 그달 이벤트 큰 알림 → '참여하기' 로 이벤트 정원 · 1막 이야기 (D-240).
  Future<void> _eventNotice() async {
    final ev = game.currentEvent;
    if (ev == null || game.eventStorySeen.contains('${ev.id}:notice')) return;
    game.markEventNotice(ev.id);
    _eventNoticed = true;
    // 이벤트를 막 시작해 둘러보는 동안 '길 놓기' 같은 권하는 창이 덮지 않게 (D-448)
    _holdGoal();
    await showEventNotice(
      context,
      ev,
      onGo: () {
        final g = game.eventGardenActive;
        if (g == null) {
          showEventSheet(
            context,
            widget.billing,
            game,
            watchAd: _rewardedCapped,
          );
          return;
        }
        _enterEvent(ev, g);
      },
    );
  }

  Future<void> _showMilestone() {
    game.markMilestoneOpened();
    return showMilestoneOffer(context, widget.billing, game);
  }

  /// 기간 한정 묶음이 곧 끝난다 (하루 한 번 규칙 밖, D-244).
  Future<void> _offerEnding() async {
    final ending = game.offerEndingDue;
    if (ending == null) return;
    game.markBigNotice(ending);
    // 곧 끝나는 묶음은 상품 창을 바로 연다 (D-350: 알림 → 상품 창 두 번 누르던 것)
    if (ending.startsWith('starter')) {
      await showStarterOffer(context, widget.billing, game, ending: true);
    } else {
      await showMilestoneOffer(context, widget.billing, game, ending: true);
    }
  }

  /// 이벤트 정원에 처음 들어간다 (D-464): 이야기 → 정원 공개 → 이벤트 칸을 손으로 짚기.
  Future<void> _enterEvent(EventDef ev, EventGardenDef g) async {
    if (!game.eventStorySeen.contains('${ev.id}:0')) {
      await showEventStory(context, game, ev, '0');
      if (!mounted) return;
    }
    setState(() {
      _viewArea = g.view;
      _eventGuide = !game.eventSheetSeen(ev.id);
    });
    await showEventReveal(context, game, ev, g);
    if (!mounted) return;
    _holdGoal();
    if (_eventGuide) {
      _whenIdle(() {
        if (mounted && _eventGuide) {
          _showHand(null, null, on: _kEventSlot, say: 'idle.event');
        }
      }, delay: const Duration(milliseconds: 700));
    }
  }

  /// 이벤트 칸을 짚어 주는 동안은 왼쪽 아래 칸이 다른 것으로 넘어가지 않는다.
  bool _eventGuide = false;
  final _kEventSlot = GlobalKey();

  void _holdGoal() {
    if (!mounted) return;
    _goalHold?.cancel();
    _goalHold = Timer(_enjoy, _checkGoal);
  }

  void _openEvent() =>
      showEventSheet(context, widget.billing, game, watchAd: _rewardedCapped);

  /// 큰 소식 (D-243): 여행 소개 → 이벤트 끝 하루 전. 없으면 null.
  Future<void> Function()? _news() {
    // 새해 인사 선물 (D-466)
    if (game.newYearDue) return () => showNewYear(context, game);
    // 1.2.0 새 기능 (D-298): 친구 여행 소개 한 번
    if (game.tripNoticeDue) {
      return () {
        game.markTripNotice();
        return showTripNotice(
          context,
          game,
          onGo: () => showTripSheet(context, game),
        );
      };
    }
    final ev = game.currentEvent;
    if (ev != null && game.eventLastDayDue) {
      return () {
        game.markBigNotice('${ev.id}:last');
        return showEventLastDay(
          context,
          game,
          ev,
          // 마저 하기: 덜 꾸민 이벤트 정원이 있으면 정원 창을 그리로, 아니면 이벤트 창
          onGo: () {
            final g = EventGardens.of(ev.id);
            if (g != null && game.editable(g.view)) {
              setState(() => _viewArea = g.view);
            } else {
              _openEvent();
            }
          },
        );
      };
    }
    return null;
  }

  /// 파는 큰 알림 (D-243): 이달 패스 → 정원 패스. 없으면 null.
  Future<void> Function()? _sale() {
    final ev = game.currentEvent;
    if (ev != null &&
        game.passMonthEndingDue &&
        widget.billing.offerProducts.containsKey(Offers.passMonth)) {
      // 이벤트 패스로 받은 정원 패스 할인이 사흘 안에 끝난다 (D-402)
      return () {
        game.markBigNotice('${ev.id}:gpassLast');
        return showPassDeal(context, widget.billing, game, from: 'ending');
      };
    }
    // 패스를 산 날은 받은 것만 보여 주고, 다른 패스 할인은 다음 날부터 한 번 (D-465)
    if (ev != null &&
        (game.passMonthOffer &&
                widget.billing.offerProducts.containsKey(Offers.passMonth) ||
            game.eventPassDuoOffer &&
                widget.billing.offerProducts.containsKey(
                  Offers.eventPassDuo,
                )) &&
        game.eventStorySeen.contains('${ev.id}:passBuy') &&
        !game.eventStorySeen.contains('${ev.id}:combo')) {
      return () {
        game.markBigNotice('${ev.id}:combo');
        return showPassDeal(context, widget.billing, game, from: 'next_day');
      };
    }
    if (ev != null && game.eventPassPromoDue) {
      return () {
        game.markEventPassPromo();
        // 정원 패스를 쓰는 중이면 할인 상품 창을 바로 연다 (D-402)
        if (game.passActive &&
            widget.billing.offerProducts.containsKey(Offers.eventPassDuo)) {
          return showPassDeal(context, widget.billing, game, from: 'promo');
        }
        return showEventPassPromo(context, game, ev, onGo: _openEvent);
      };
    }
    if (game.gardenPassPromoDue &&
        gardenPassBannerReady &&
        !game.passMonthOffer) {
      return () {
        game.markGardenPassPromo();
        return showGardenPassPromo(context, widget.billing, game);
      };
    }
    return null;
  }

  /// 정원 패스 끝 알림: 구독으로 이어 가게.
  Future<void> _passNotice() async {
    final stage = game.passNoticeDue;
    if (stage == null) return;
    game.markPassNotice(stage);
    final days = (game.passLeft.inHours + 23) ~/ 24;
    final b = widget.billing;
    await showPassEndNotice(
      context,
      game,
      stage: stage,
      days: days,
      price: b.product?.price ?? '',
      onKeep: b.buyRemoveAds,
    );
  }

  bool _tutLoaded = false;

  /// 로그인 뒤 클라우드 저장을 불러오면 튜토리얼 단계도 그 계정 것으로 (재설치한 기존 유저에게 다시 보이지 않게).
  void _syncTutorial() {
    if (!_tutLoaded || !mounted) return;
    final t = game.tutorial;
    if (t >= 0 && t != _tut) {
      setState(() => _tut = t);
    } else if (_tut != _tutDone &&
        _tut <= 1 &&
        (game.level >= 3 || game.totalMerges > 20)) {
      _setTutorial(_tutDone);
    }
  }

  Future<void> _setTutorial(int step) async {
    // 튜토리얼 단계별 도달 (기기마다 한 번, 이벤트 이름으로: 맞춤 측정기준 없이도 보이게, D-192)
    unawaited(Analytics.instance.funnel('tut_$step'));
    if (step == 1) Analytics.instance.tutorialBegin();
    if (step == _tutDone && _tut != _tutDone) {
      Analytics.instance.tutorialComplete();
      // 민트가 간식 만드는 법까지 알려 줬다: 간식 소개 카드는 빼고 (D-404)
      if (_tut == 5) {
        _tipsSeen?.add('snack');
        unawaited(_markTipSeen('snack'));
      }
      // 첫 만남: 찢어진 일기 조각 (D-122). 첫 장식 전이면 장식을 놓은 뒤에 (D-211)
      if (!game.storyIntroSeen && !_beforeFirstDecor) {
        _whenIdle(() => showStoryIntro(context, game));
      }
    }
    setState(() => _tut = step);
    game.setTutorial(step);
    (await SharedPreferences.getInstance()).setInt(_tutPref, step);
  }

  /// 첫 부탁의 별이 날아오는 동안 (이때는 첫 장식 창을 미룬다, D-469).
  Timer? _firstStars;

  void _tutorialEvent(GameEvent e) {
    if (_tut == 2 && e is MergedEvent) _setTutorial(3);
    // 첫 부탁 → (장식을 살 수 있으면) 바로 꾸미기 → 첫 장식을 놓으면 정원 안내 (D-211)
    if (_tut == 3 && e is OrderDeliveredEvent) {
      if (_canDecorNow && game.firstDecor) {
        // 처음 받는 별이 날아와 쌓이는 것을 다 본 뒤에 첫 장식 창을 연다 (D-469)
        _firstStars = Timer(const Duration(milliseconds: 1700), () {
          if (mounted) setState(() => _firstStars = null);
        });
      }
      _setTutorial(_canDecorNow ? 4 : 5);
    } else if (_tut == 5 && e is OrderDeliveredEvent) {
      // 부탁한 것을 건넸으면 다 배운 것 (D-404: 글이 바뀌며 계속 남아 있었다)
      _setTutorial(_tutDone);
    }
  }

  /// 지금 별로 장식을 하나 놓을 수 있는지 (꾸미기 강조는 이때만, D-211).
  bool get _canDecorNow {
    final c = game.nextDecorCost;
    return c != null && game.stars >= c;
  }

  /// 아직 첫 장식 전인 새 플레이어 (일기 · 옷장 같은 다른 안내가 끼어들지 않게, D-211).
  bool get _beforeFirstDecor =>
      game.renewCount <= 1 &&
      game.currentArea == 0 &&
      game.placed.isEmpty &&
      game.level < 3;

  /// 전달하는 아이템이 판 칸에서 정원(친구) 쪽으로 날아간다 (D-152: 어느 아이템이 나가는지 보이게).
  final List<_Flight> _flights = [];
  int _flightId = 0;
  final _spots = FriendSpots();
  void _flyToGarden(int cell, [String? friend]) {
    final it = cell >= 0 ? game.board[cell] : null;
    final board = _rectOf(_kBoard);
    final garden = _rectOf(_kGarden);
    if (it == null || board == null || garden == null) return;
    const pad = 5.0;
    final size = (board.width - pad * 2) / GameConfig.cols;
    final from =
        board.topLeft +
        Offset(
          pad + (cell % GameConfig.cols + 0.5) * size,
          pad + (cell ~/ GameConfig.cols + 0.5) * size,
        );
    final spot = friend == null ? null : _spots.at?.call(friend);
    final to =
        _toLocal(spot) ??
        Offset(garden.center.dx, garden.top + garden.height * 0.45);
    final f = _Flight(
      _flightId++,
      Art.item(it.chain, it.level),
      from,
      to,
      size * 0.7,
    );
    setState(() => _flights.add(f));
    Future.delayed(const Duration(milliseconds: 800), () {
      if (mounted) setState(() => _flights.remove(f));
    });
  }

  /// 날아가는 중인 보상: 도착할 때까지 위 숫자에서 빼고 보여 준다 (D-159).
  Reward _held = const Reward();
  Reward _plus(Reward a, Reward b, [int s = 1]) => Reward(
    coins: a.coins + s * b.coins,
    energy: a.energy + s * b.energy,
    stars: a.stars + s * b.stars,
    gems: a.gems + s * b.gems,
  );

  /// 반짝 선물 보상이 판 칸에서 위쪽 재화 칸으로 날아간다 (D-159).
  void _flyReward(int cell, Reward r) {
    void release() => setState(() => _held = _plus(_held, r, -1));
    final board = _rectOf(_kBoard);
    if (board == null || cell < 0) return release();
    const pad = 5.0;
    final size = (board.width - pad * 2) / GameConfig.cols;
    final from =
        board.topLeft +
        Offset(
          pad + (cell % GameConfig.cols + 0.5) * size,
          pad + (cell ~/ GameConfig.cols + 0.3) * size,
        );
    _flyFrom(from, size, r);
  }

  /// 화면 좌표 → 홈 화면 안 좌표 ([_rectOf] 와 같은 기준).
  Offset? _toLocal(Offset? global) {
    if (global == null) return null;
    final g = _rectOf(_kGarden);
    final box = _kGarden.currentContext?.findRenderObject() as RenderBox?;
    if (g == null || box == null) return null;
    return g.topLeft + box.globalToLocal(global);
  }

  /// 보상 창에서 날아올 재화의 칸 (화면 좌표, D-467).
  Rect? _flyTarget(ArtRef art) {
    final key = art.path == Art.icon('diamond').path
        ? _kGems
        : art.path == Art.star.path
        ? _kStarPill
        : art.path == Art.icon('energy').path
        ? _kSpawner
        : _kCoinPill;
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return null;
    return MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
  }

  void _flyHold(Reward r, int sign) {
    if (mounted) setState(() => _held = _plus(_held, r, sign));
  }

  /// 보상 그림 [n]개가 [from] 에서 그 재화 칸으로 (D-159 · D-344).
  void _flyFrom(Offset from, double size, Reward r, {int n = 4, int ms = 750}) {
    void release() => setState(() => _held = _plus(_held, r, -1));
    final (art, key) = r.gems > 0
        ? (Art.icon('diamond'), _kGems)
        : r.stars > 0
        ? (Art.star, _kStarPill)
        : r.energy > 0
        ? (Art.icon('energy'), _kSpawner)
        : (Art.coin, _kCoinPill);
    final to = _rectOf(key)?.center;
    if (to == null) return release();
    // 몇 개가 조금씩 어긋나 날아간다
    for (var i = 0; i < n; i++) {
      Future.delayed(Duration(milliseconds: 70 * i), () {
        if (!mounted) return;
        final f = _Flight(
          _flightId++,
          art,
          from + Offset((i - (n - 1) / 2) * size * 0.18, 0),
          to,
          size * 0.42,
        );
        setState(() => _flights.add(f));
        Future.delayed(const Duration(milliseconds: 800), () {
          if (mounted) setState(() => _flights.remove(f));
        });
      });
    }
    Future.delayed(Duration(milliseconds: ms - 60 + 70 * (n - 1)), () {
      if (!mounted) return;
      sfx(Sfx.coin);
      release();
    });
  }

  /// 합칠 수 있는 같은 아이템 두 칸. [want] 가 있으면 그 부탁을 만드는 데 드는 것만.
  /// 부탁으로 줄 수 있는 아이템은 되도록 짚지 않는다.
  (int, int)? _mergeCells([Order? want]) {
    (int, int)? asked;
    for (var i = 0; i < game.board.length; i++) {
      final it = game.board[i];
      final j = game.pairOf(i);
      if (it == null || j == null) continue;
      if (want != null && (it.chain != want.chain || it.level >= want.level)) {
        continue;
      }
      if (game.orders.any((o) => o.chain == it.chain && o.level == it.level)) {
        asked ??= (i, j);
        continue;
      }
      return (i, j);
    }
    return asked;
  }

  /// 칸 가운데의 화면 위치 (튜토리얼 손장갑이 짚는 곳).
  Offset? _cellCenter(int i) {
    final board = _rectOf(_kBoard);
    if (board == null) return null;
    const pad = 5.0;
    final cell = (board.width - pad * 2) / GameConfig.cols;
    return board.topLeft +
        Offset(
          pad + (i % GameConfig.cols + 0.5) * cell,
          pad + (i ~/ GameConfig.cols + 0.5) * cell,
        );
  }

  (Offset, Offset)? _mergePair([Order? want]) {
    final p = _mergeCells(want);
    if (p == null) return null;
    final a = _cellCenter(p.$1), b = _cellCenter(p.$2);
    return a == null || b == null ? null : (a, b);
  }

  Rect? _rectOf(GlobalKey k) {
    final box = k.currentContext?.findRenderObject() as RenderBox?;
    final stack = _kStack.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || stack == null || !box.hasSize) return null;
    // 줄여 그린 것(HUD 의 FittedBox)도 실제로 그려진 크기로 (D-246)
    return MatrixUtils.transformRect(
      box.getTransformTo(stack),
      Offset.zero & box.size,
    );
  }

  bool _opening = false;
  void _openStory() {
    if (_opening) return;
    _opening = true;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (mounted && _tut == 0 && !CoachOverlay.promo) {
        await showStoryIntro(context, game);
      }
      _opening = false;
      if (mounted && _tut == 0) _setTutorial(1);
    });
  }

  Widget? get _tutorial {
    if (_tut == _tutDone) return null;
    // 1단계: 판에 아이템이 3개 이상이고 합칠 짝이 있으면 다음으로
    // 2단계인데 합칠 짝이 없으면 (팔았거나 예전 저장) 바구니 단계로 돌아가 하나 더 꺼내게 (D-101)
    final hasPair = _mergePair() != null;
    if (_tut == 1 && game.board.whereType<Item>().length >= 3 && hasPair) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tut == 1) _setTutorial(2);
      });
    }
    if (_tut == 2 && !hasPair) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _tut == 2 && _mergePair() == null) _setTutorial(1);
      });
    }
    void next() {
      sfx(Sfx.tap);
      _setTutorial(_tut >= 5 ? _tutDone : _tut + 1);
    }

    // 건너뛰기는 첫 합치기를 해 본 뒤부터 (첫 화면에서 건너뛰고 바로 나가는 사람이 많았다, 1.0.9)
    final skip = _tut >= 3 ? () => _setTutorial(_tutDone) : null;
    return switch (_tut) {
      // 여는 이야기를 다 보면 바구니 단계로 (D-315). 그동안 뒤 화면은 눌리지 않게
      0 => () {
        _openStory();
        return const AbsorbPointer(child: SizedBox.expand());
      }(),
      1 => CoachOverlay(
        pose: 'wave',
        text: tr('tut.spawner', {'n': GameConfig.energyPerTap}),
        hole: _rectOf(_kSpawner),
        // 나온 씨앗이 어두운 판에 묻혀 안 보였다 (D-389)
        lit: _rectOf(_kBoard),
        pointAt: _rectOf(_kSpawner)?.center,
        action: true,
      ),
      2 => () {
        final pair = _mergePair();
        return CoachOverlay(
          text: tr('tut.merge'),
          hole: _rectOf(_kBoard),
          pointAt: pair?.$1,
          dragTo: pair?.$2,
          action: true,
        );
      }(),
      // 전달할 수 있으면 말풍선을 눌러 전달하게 (다음 버튼 없이). 예전 저장처럼 못 하면 다음 버튼
      3 => () {
        final ready = game.orders.any(game.canDeliverOrder);
        // "내가 찾던 거야" 는 민트의 부탁일 때만 (예전 저장이면 다른 친구일 수 있다)
        final mine = game.orders.any(
          (o) => o.friendId == Friends.starter && game.canDeliverOrder(o),
        );
        return CoachOverlay(
          pose: ready ? 'happy' : null,
          text: tr(mine ? 'tut.ordersReady' : 'tut.orders'),
          hole: _rectOf(_kOrders),
          action: true,
          buttonLabel: ready ? null : tr('tut.next'),
          onNext: ready ? null : next,
          onSkip: skip,
          skipLabel: tr('tut.skip'),
        );
      }(),
      // 꾸미기: 살 수 있을 때만 강조하고, 강조한 버튼을 바로 누를 수 있게 (D-211)
      4 when _placing || _firstStars != null => const AbsorbPointer(
        child: SizedBox.expand(),
      ),
      4 when !_canDecorNow => () {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _tut == 4 && !_canDecorNow) _setTutorial(5);
        });
        return null;
      }(),
      // 맨 처음 장식은 셋 중에 직접 고른다 (D-327)
      4 when game.firstDecor => FirstDecorPick(
        decors: Garden.areaAt(0).decor.take(GameState.firstPicks).toList(),
        cost: game.decorCost(0),
        onPick: _pickFirstDecor,
      ),
      4 => CoachOverlay(
        pose: 'happy',
        text: tr('tut.decorNow'),
        hole: _rectOf(_kDecor),
        pointAt: _rectOf(_kDecor)?.centerRight.translate(-22, 4),
        action: true,
        onSkip: skip,
        skipLabel: tr('tut.skip'),
      ),
      // 다음 부탁이 있으면 만드는 순서를 아이템 칸에서 짚어 준다
      // (첫 장식 뒤 부탁은 늘 민트의 간식: _earlyOrder. 다르면 예전 말로)
      _
          when game.orders.isNotEmpty &&
              game.orders.first.friendId == 'bori' &&
              game.orders.first.chain == Chain.snack =>
        CoachOverlay(
          pose: 'happy',
          text: tr('tut.want', {
            'it': _itemTok(game.orders.first.chain, game.orders.first.level),
            'way': [
              for (
                var l = max(1, game.orders.first.level - 3);
                l <= game.orders.first.level;
                l++
              )
                _itemTok(game.orders.first.chain, l),
            ].join('[[arrow_right]]'),
          }),
          hole: _rectOf(_kBoard),
          pointAt: _mergePair(game.orders.first)?.$1,
          dragTo: _mergePair(game.orders.first)?.$2,
          buttonLabel: tr('tut.done'),
          onNext: next,
        ),
      _ => CoachOverlay(
        pose: 'wave',
        text: tr('tut.garden'),
        hole: _rectOf(_kGarden),
        buttonLabel: tr('tut.done'),
        onNext: next,
      ),
    };
  }

  // 고정 높이 (dp). 남는 높이는 모두 정원 창이 가진다.
  static const double _hudH = 56;
  static const double _controlsH = 76;

  @override
  Widget build(BuildContext context) {
    final extra = widget.extraListenable;
    // 뒤로 가기 (D-140): 고른 아이템이 있으면 먼저 내려놓고, 아니면 한 번 더 눌러야 나간다
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (_selected != null) {
          setState(() => _selected = null);
          return;
        }
        // 1 · 2일째에는 하루 한 번, 내일 받을 선물을 보여 주며 인사한다 (D-396)
        if (game.takeGoodbye()) {
          _goodbye('back');
          return;
        }
        final now = DateTime.now();
        final last = _backAt;
        if (last != null && now.difference(last) < const Duration(seconds: 2)) {
          SystemNavigator.pop();
          return;
        }
        _backAt = now;
        TopToast.show(context, tr('toast.backExit'));
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark,
        child: Scaffold(
          body: MusicPlace(
            id: game.areaIdOf(_viewArea),
            child: Listener(
              onPointerDown: _onTouch,
              onPointerUp: _onTouch,
              onPointerCancel: _onTouch,
              child: SkinHost(
                game: game,
                child: SafeArea(
                  child: _RestWhenCovered(
                    game: game,
                    listenable: Listenable.merge([
                      game,
                      widget.ads,
                      widget.billing,
                      L10n.instance,
                      ?extra,
                    ]),
                    builder: (context, _) {
                      final sel = _selected;
                      if (sel != null &&
                          (game.board[sel] == null ||
                              game.board[sel]!.isBubble))
                        _selected = null;
                      if (_viewArea > game.currentArea &&
                          !_eventViews.contains(_viewArea) &&
                          !(_viewArea == FieldGarden.view && game.fieldOpen))
                        _viewArea = game.currentArea;
                      return LayoutBuilder(
                        builder: (context, c) {
                          // 정원 창은 배경 비율(1.5:1) 그대로가 목표, 판은 폭에 맞춘다 (칸 최대 58dp).
                          // 높이가 모자라면 정원 → 판 순서로 줄인다.
                          final w = c.maxWidth;
                          final h = c.maxHeight;
                          const gap = 8.0;
                          const fixed = _hudH + _controlsH + gap * 3;
                          // 긴 화면 (D-234): 칸을 70dp 까지 키워 남는 높이를 판이 받는다. 정원 창은 배경 비율 그대로
                          // (늘리면 그림을 확대해 잘라야 해서 양옆 친구 · 말풍선이 가려졌다). 보통 화면은 그대로.
                          final boardIdeal = min(
                            w - 20,
                            70.0 * GameConfig.cols + 10,
                          );
                          final natural = (w - 20) / GardenScene.aspect;
                          // 낮은 폰: 칸을 48dp 까지만 줄여 정원에 높이를 나눠 준다 (정원이 다 보이면 그대로)
                          final boardLow = w < 430
                              ? min(boardIdeal, 48.0 * GameConfig.cols + 10)
                              : boardIdeal;
                          final gardenH = (h - fixed - boardLow)
                              .clamp(min(120.0, natural), natural)
                              .toDouble();
                          final boardW = min(
                            boardIdeal,
                            (h - fixed - gardenH) *
                                GameConfig.cols /
                                GameConfig.rows,
                          );
                          return Stack(
                            key: _kStack,
                            children: [
                              Column(
                                children: [
                                  SizedBox(height: _hudH, child: _topBar()),
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                    ),
                                    child: SizedBox(
                                      key: _kOrders,
                                      height: gardenH,
                                      child: _gardenWindow(),
                                    ),
                                  ),
                                  Expanded(
                                    child: Center(
                                      child: SizedBox(
                                        key: _kBoard,
                                        width: boardW,
                                        // 판 밖(정원 · 위아래 버튼 등)을 누르면 판매 창을 닫는다 (D-141)
                                        child: TapRegion(
                                          onTapOutside: (_) {
                                            if (_selected != null) {
                                              setState(() => _selected = null);
                                            }
                                          },
                                          child: BoardView(
                                            game: game,
                                            selected: _selected,
                                            onSelect: (c) =>
                                                setState(() => _selected = c),
                                            onLockedTap: _onLockedCell,
                                            onBubbleTap: _onBubble,
                                            floating: _floatingInfo(),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(
                                    height: _controlsH,
                                    child: _controls(),
                                  ),
                                  const SizedBox(height: gap),
                                ],
                              ),
                              // 왼쪽 아래 한 칸 (D-201): 이달의 이벤트 (남은 날 · 받을 보상 점).
                              // 오른쪽 저금통 칸과 짝. 선물함 안에 있어 두 번 눌러야 들어가던 것
                              Positioned(
                                key: _kEventSlot,
                                left: 4,
                                top: _hudH + gardenH - 36,
                                child: _OfferSlotHost(
                                  game: game,
                                  build: _leftSlot,
                                ),
                              ),
                              // 오른쪽 아래 한 칸 (D-164): 정원 액자 모서리 테두리에 걸쳐 놓는다.
                              // 한정 패키지는 고정, 없으면 저금통 · 광고 코인 주머니 교대
                              Positioned(
                                right: 4,
                                top: _hudH + gardenH - 36,
                                // 게임 틱(1초)에 얹어, 보이는 게 바뀔 때만 다시 그린다
                                child: _OfferSlotHost(
                                  game: game,
                                  build: (beat) => _offerSlot(
                                    game.isUnlocked(Feature.coinBag),
                                    beat,
                                  ),
                                ),
                              ),
                              // 알림: 모든 것 위 (HUD 바로 아래). 터치는 통과.
                              Positioned(
                                left: 16,
                                right: 16,
                                top: _hudH + 6,
                                // 누를 수 있는 알림(쪽지 도착 등)만 누름을 받는다 (D-144)
                                // 축하 카드가 떠 있으면 그 아래로 비켜선다 (겹쳐 보이지 않게)
                                child: ValueListenableBuilder<bool>(
                                  valueListenable: TopToast.celebrating,
                                  builder: (_, card, child) => AnimatedPadding(
                                    duration: const Duration(milliseconds: 200),
                                    curve: Curves.easeOut,
                                    padding: EdgeInsets.only(
                                      top: card ? 96 : 0,
                                    ),
                                    child: child,
                                  ),
                                  child: Column(
                                    children: [
                                      for (final t in _toasts)
                                        if (t.onTap == null)
                                          IgnorePointer(
                                            key: ValueKey(t.id),
                                            child: _ToastView(text: t.text),
                                          )
                                        else
                                          GestureDetector(
                                            key: ValueKey(t.id),
                                            behavior: HitTestBehavior.opaque,
                                            onTap: () {
                                              setState(() => _toasts.remove(t));
                                              sfx(Sfx.tap);
                                              t.onTap!();
                                            },
                                            child: _ToastView(
                                              text: t.text,
                                              tappable: true,
                                            ),
                                          ),
                                    ],
                                  ),
                                ),
                              ),
                              for (final f in _flights)
                                TweenAnimationBuilder<double>(
                                  key: ValueKey('fly${f.id}'),
                                  tween: Tween(begin: 0, end: 1),
                                  duration: const Duration(milliseconds: 750),
                                  curve: Curves.easeInOutCubic,
                                  builder: (_, t, child) {
                                    final p = Offset.lerp(f.from, f.to, t)!;
                                    // 위로 살짝 포물선
                                    final lift =
                                        -60 * (1 - (2 * t - 1) * (2 * t - 1));
                                    final s = f.size * (1 - 0.35 * t);
                                    return Positioned(
                                      left: p.dx - s / 2,
                                      top: p.dy - s / 2 + lift,
                                      width: s,
                                      height: s,
                                      child: IgnorePointer(
                                        child: Opacity(
                                          opacity: t < 0.8 ? 1 : (1 - t) * 5,
                                          child: child,
                                        ),
                                      ),
                                    );
                                  },
                                  child: ArtImage(f.art, size: f.size),
                                ),
                              // 코인 2배 중 (D-246): 코인 칸 x2 딱지 (HUD 는 FittedBox 로 줄어서 밖에 그린다)
                              if (game.boostActive)
                                if (_rectOf(_kCoinPill) case final r?)
                                  // 코인 그림 왼쪽 위에 (숫자를 가리지 않게, 320dp 에서도)
                                  Positioned(
                                    left: max(0.0, r.left - 6),
                                    top: max(0.0, r.top - 8),
                                    child: const IgnorePointer(child: _X2Tag()),
                                  ),
                              // 에너지 절약 '무료!' (D-246): 바구니 위로 떠오른다
                              if (_rectOf(_kSpawner) case final r?)
                                for (final id in _freePops)
                                  Positioned(
                                    key: ValueKey('free$id'),
                                    left: r.center.dx - 60,
                                    width: 120,
                                    top: r.top - 34,
                                    child: IgnorePointer(
                                      child: TweenAnimationBuilder<double>(
                                        tween: Tween(begin: 0, end: 1),
                                        duration: const Duration(
                                          milliseconds: 850,
                                        ),
                                        builder: (_, v, child) =>
                                            Transform.translate(
                                              offset: Offset(0, -22 * v),
                                              child: Opacity(
                                                opacity: v < 0.6
                                                    ? 1
                                                    : (1 - v) / 0.4,
                                                child: child,
                                              ),
                                            ),
                                        child: const _FreePop(),
                                      ),
                                    ),
                                  ),
                              // 카드 밖을 누르면 닫는다. 누름은 그대로 아래로 지나간다 (translucent · 자식 없음)
                              if (_boostEnd != null)
                                Positioned.fill(
                                  child: Listener(
                                    behavior: HitTestBehavior.translucent,
                                    onPointerDown: (_) => _closeBoostEnd(),
                                  ),
                                ),
                              // 부스트 끝 카드 (D-246): 아래 버튼 바로 위, 10초. 옆으로 밀면 닫힘
                              if (_boostEnd case final b?)
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  bottom: _controlsH + gap + 8,
                                  child: Dismissible(
                                    key: ValueKey('bend${b.id}'),
                                    onDismissed: (_) =>
                                        setState(() => _boostEnd = null),
                                    child: _BoostEndCard(
                                      kind: b.kind,
                                      line: _boostGainLine(b.kind, b.gain),
                                      adLabel: tr('boost.endMore', {
                                        'n': Boosts.perAd[b.kind]!.inMinutes,
                                      }),
                                      adFree: adFree,
                                      onAd:
                                          !game.onInstallDay &&
                                              game.canWatchAd(AdKind.boost) &&
                                              game.canAddBoostOf(b.kind)
                                          ? () => _boostEndAd(b.kind)
                                          : null,
                                    ),
                                  ),
                                ),
                              ?_tutorial,
                              ?_handOverlay,
                              ?_guideLayer,
                              if (_say case final say?)
                                Positioned(
                                  left: 12,
                                  right: 12,
                                  top: (_rectOf(_kGarden)?.bottom ?? 300) + 16,
                                  child: CoachSay(
                                    key: ValueKey('say${say.id}'),
                                    text: say.text,
                                    pose: say.pose,
                                  ),
                                ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 상단 HUD: 레벨 · 코인 · 별 · 에너지 (각각 캡슐) + 광고 제거 · 설정.
  Widget _topBar() {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        _narrowHud ? 8 : 10,
        6,
        _narrowHud ? 8 : 10,
        4,
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: _xpInfo,
            child: _LevelBadge(
              level: game.level,
              progress: game.xp / game.xpToNext,
              dim: _narrowHud ? 40 : _LevelBadge.size,
            ),
          ),
          SizedBox(width: _narrowHud ? 4 : 6),
          Expanded(
            child: LayoutBuilder(
              builder: (_, box) {
                // 재화 줄은 폭에 맞춰 줄어든다: 그 안의 빨간 점만 원래 크기로 되돌린다 (D-086)
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  final w = _kHudRow.currentContext?.size?.width;
                  if (w == null || w <= 0) return;
                  final s = min(1.0, box.maxWidth / w);
                  if (mounted && (s - _hudScale).abs() > 0.01) {
                    setState(() => _hudScale = s);
                  }
                });
                return _hudPills();
              },
            ),
          ),
          SizedBox(width: _narrowHud ? 4 : 6),
          // 선물함 (쪽지 · 출석 · 업적: 받을 것 수) · 메뉴 (강화 · 도감 · 친구 · 상점 · 설정)
          _IconButton(
            key: _kGifts,
            icon: 'gift',
            // 첫 안내 중에는 눌러야 할 곳만 보이게 점을 끈다 (D-323)
            badge: _tut == _tutDone && !_calm ? _giftCount : 0,
            onTap: _openGifts,
            dim: _narrowHud ? 38 : 42,
          ),
          SizedBox(width: _narrowHud ? 4 : 6),
          _IconButton(
            key: _kMenu,
            dim: _narrowHud ? 38 : 42,
            icon: 'menu',
            fallback: Icons.menu_rounded,
            badge:
                _tut == _tutDone &&
                    !_calm &&
                    (game.upgradeDot ||
                        game.bookDot ||
                        game.tripDot ||
                        game.dressDot() ||
                        game.friendsOpen && widget.socialBadge())
                ? -1
                : 0,
            // 에너지가 없을 때 여행 가자고 짚었으면 메뉴를 거치지 않고 바로 (D-461)
            onTap: () => _tripTap ? showTripSheet(context, game) : _openMenu(),
          ),
        ],
      ),
    );
  }

  /// 정원 창: 씬만 담는다 (메뉴 버튼은 아래 도구줄로 옮겨 장식 · 친구를 가리지 않는다).
  /// 정원 창: 배경 비율 그대로, 친구 머리 위에 부탁 말풍선. 구역 이름 · 크게 보기 · 코인 주머니가 겹쳐 있다.
  Widget _gardenWindow() {
    // 보던 정원이나 화면 크기가 바뀌었으면 움직임 없이 제자리에서 시작한다
    final peek = _peek;
    if (peek != null &&
        (peek.area != _viewArea || peek.screen != MediaQuery.sizeOf(context))) {
      _dropPeek();
    }
    return Container(
      key: _kGarden,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF7A5230), width: 3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: _GardenFocus(
        focus: _peek?.focus ?? 1,
        scope: (_viewArea, MediaQuery.sizeOf(context)),
        builder: (focus) => GardenScene(
          game: game,
          onLandmarkTap: (a) => a == FieldGarden.view
              ? showFieldEditor(context, game)
              : showLandmarkSheet(context, game, a),
          area: _viewArea,
          radius: 19,
          focusY: focus,
          markerScale: 1.1,
          // 아래 두 모서리에 걸친 둥근 칸(46): 값 표가 그 밑에 깔려 안 보이던 것
          corners: const Size(52, 38),
          onSlotTap: _onSlotTap,
          onVisitorTap: _onVisitorTap,
          // 부탁 · 친구는 어느 구역을 띄워도 그대로 (D-224)
          onOrderTap: _onOrderTap,
          orderTopInset: 50,
          coachOrder:
              _tut == 3 || (_hand?.on == _kOrders && _hand?.sig == _boardSig),
          spots: _spots,
          onGiftBox: _onGiftBox,
          // 다녀온 친구 선물 (D-309)
          onTripClaim: (slot) {
            sfx(Sfx.tap);
            final r = game.claimTrip(slot);
            if (r != null) showTripResult(context, game, r);
          },
          overlay: [
            // 오른쪽 크게 보기 버튼과 겹치지 않게 폭을 묶는다 (긴 구역 이름은 줄여서 한 줄)
            Positioned(
              left: 8,
              top: 8,
              right: 52,
              child: Align(alignment: Alignment.topLeft, child: _areaPill()),
            ),
            Positioned(
              right: 3,
              top: 3,
              child: _RoundButton(
                label: 'expand',
                icon: Icons.open_in_full_rounded,
                onTap: _openGarden,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 정원 오른쪽 아래 칸: 기간 한정 패키지가 있으면 그것(남은 시간), 없으면 다이아 저금통(쌓인 양),
  /// 그것도 아직이면 광고 코인 주머니. 누르면 그 창을 연다. 보여 줄 게 없으면 null (D-164).
  /// 정원 오른쪽 아래 칸 (D-164): 한정 패키지가 있으면 그것만 고정(단계 → 새싹),
  /// 없으면 다이아 저금통과 광고 코인 주머니를 16초(흔들림 두 번)마다 번갈아. [beat] 는 8초 박자.
  /// 돌려주는 sig 가 같으면 다시 그리지 않는다 (분 단위 시계).
  (Widget?, String) _offerSlot(bool bagOpen, int beat) {
    // 보여 줄 수 있는 것들을 16초씩 돌아가며 (한정 패키지 · 광고 코인 주머니 · 저금통). 패키지만 고정되면
    // 광고 코인 주머니가 안 보여 광고 수익이 거의 안 나던 것 (D-241)
    final kinds = [
      if (game.milestoneActive || game.starterOfferActive) 'offer',
      if (bagOpen && game.coinBagAvailable) 'bag',
      if (game.piggyOpen) 'piggy',
    ];
    if (kinds.isEmpty) return (null, '');
    final kind = kinds[(beat ~/ 2) % kinds.length];
    if (kind == 'offer') return _limitedSlot(beat);
    return _bagOrPiggy(kind == 'bag', beat);
  }

  (Widget?, String) _limitedSlot(int beat) {
    if (game.milestoneActive) {
      final c = _clock(game.milestoneLeft);
      return (
        _OfferSlot(
          track: 'milestone',
          beat: beat,
          art: offerArt('milestone_hero', 'milestone_gift', 'welcome_gift'),
          caption: c,
          hot: true,
          onTap: () => showMilestoneOffer(context, widget.billing, game),
        ),
        'ms$c',
      );
    }
    if (game.starterOfferActive) {
      final c = _clock(game.starterOfferLeft);
      return (
        _OfferSlot(
          track: 'starter',
          beat: beat,
          art: Art.frame('promo_hero').available
              ? Art.frame('promo_hero')
              : Art.icon('welcome_gift'),
          caption: c,
          hot: true,
          onTap: () => showStarterOffer(context, widget.billing, game),
        ),
        'st$c',
      );
    }
    return (null, '');
  }

  (Widget?, String) _bagOrPiggy(bool showBag, int beat) {
    if (showBag) {
      final c = '[[coin]]${fmt(game.coinBagAmount)}';
      return (
        _OfferSlot(
          track: 'coinbag',
          key: _kCoinBag,
          beat: beat,
          art: Art.icon('coinbag'),
          ad: !adFree,
          caption: c,
          onTap: _watchCoinBag,
        ),
        'bag$c',
      );
    }
    final c = '${fmtInt(game.piggyGems)}/${fmtInt(Piggy.cap)}';
    return (
      _OfferSlot(
        track: 'piggy',
        beat: beat,
        art: offerArt('piggy_hero', 'piggy', 'dia_basket'),
        caption: c,
        fill: game.piggyGems / Piggy.cap,
        mark: Piggy.minBreak / Piggy.cap,
        dot: game.piggyBreakable,
        onTap: () => showPiggyOffer(context, widget.billing, game),
      ),
      'pg$c${game.piggyBreakable}',
    );
  }

  /// 정원 왼쪽 아래 칸: 이달 이벤트 칸과 오늘 별 부탁 총량을 16초씩 번갈아 (서로 가리던 것, D-241).
  (Widget?, String) _leftSlot(int beat) {
    final ev = _eventSlot(beat);
    // 설치한 날도 첫날 별 상한을 보여 준다 (D-262: 첫날엔 칸이 없어 7레벨엔 안 보이고 둘째 날 9레벨에 보였다)
    final firstDay = game.quotaTotal && game.firstPlayDay && game.quotaReached;
    final showQuota =
        game.quotaTotal && game.quotaActive || game.ordersDoneToday || firstDay;
    // 여행 (D-309): 다녀온 친구가 있으면 그 칸에 고정 + 빨간 점, 여행 중이면 함께 돌아가며
    final trip = _tripSlot(beat);
    if (ev.$1 != null && _eventGuide) return ev;
    if (trip.$1 != null && game.tripsReady > 0) return trip;
    // 아직 안 열어 본 이벤트는 열어 볼 때까지 그 칸에 (D-464). 오늘 별을 다 받았으면 함께 돌아가며
    if (ev.$1 != null && _eventFresh && !game.ordersDoneToday && !firstDay) {
      return ev;
    }
    final all = [
      if (ev.$1 != null) ev,
      if (showQuota) firstDay ? _firstDaySlot() : _quotaSlot(beat),
      if (trip.$1 != null) trip,
    ];
    if (all.isEmpty) return ev;
    return all[(beat ~/ 2) % all.length];
  }

  /// 여행 칸 (D-309): 가장 먼저 돌아올 친구 얼굴 + 남은 시간. 돌아왔으면 '도착!' + 빨간 점. 누르면 여행 창.
  (Widget?, String) _tripSlot(int beat) {
    if (!game.tripsOpen) return (null, '');
    Trip? ready;
    for (final t in game.tripSlotsList) {
      if (t != null && t.done(game.now)) ready = t;
    }
    final out = game.tripsOut;
    final t = ready ?? (out.isEmpty ? null : out.first);
    if (t == null) return (null, '');
    final c = ready != null
        ? tr('trip.slotBack')
        : '[[trip]]${_clock(t.end.difference(game.now))}';
    return (
      _OfferSlot(
        track: 'trip',
        beat: ready != null ? beat : 0,
        art: Art.friend(
          Friends.byId(t.friend),
          outfit: t.look.isEmpty ? null : t.look,
        ),
        caption: c,
        hot: ready != null,
        dot: ready != null,
        onTap: () => showTripSheet(context, game),
      ),
      'tr${t.friend}$c',
    );
  }

  /// 설치한 날의 별 칸: '오늘 별 n/40'. 누르면 첫날 상한 안내.
  (Widget?, String) _firstDaySlot() {
    final got = game.firstDayStarsGot;
    final c = tr('quota.slot', {'n': got, 'max': OrderQuota.firstDayStars});
    return (
      _OfferSlot(
        track: 'quota',
        beat: 0,
        art: Art.icon('star_jar'),
        caption: c,
        onTap: () => _toast(
          tr(game.firstDayStarsDone ? 'quota.firstDayDone' : 'quota.firstDay', {
            'max': OrderQuota.firstDayStars,
          }),
        ),
      ),
      'f$c',
    );
  }

  /// 오늘 별 부탁 총량 칸 (D-230): '오늘 x/총량', 다 쓰면 광고로 더 받기.
  (Widget?, String) _quotaSlot(int beat) {
    final cap = game.starOrdersCapToday;
    final used = min(game.starOrdersUsedToday, cap);
    final left = game.starOrdersLeftToday > 0;
    // 광고 더 받기도 오늘 다 봤으면 '광고 +2' 대신 '오늘 n/n' (D-246, 끝났는데 광고 표시가 남아 있었다)
    final adMore = !left && game.adsLeft(AdKind.quota) > 0;
    final c = !adMore
        ? tr('quota.slot', {'n': used, 'max': cap})
        : '${adFree ? '' : '[[ad]]'}[[star]]+${OrderQuota.perAd}';
    return (
      _OfferSlot(
        track: 'quota',
        beat: adMore ? beat : 0,
        art: Art.icon('star_jar'),
        caption: c,
        ad: adMore && !adFree,
        onTap: _allDoneDialog,
      ),
      'q$c',
    );
  }

  bool get _eventFresh {
    final def = game.currentEvent;
    return def != null && !game.eventSheetSeen(def.id);
  }

  /// 정원 왼쪽 아래 이벤트 칸 (D-201). 이벤트가 없는 달은 null.
  (Widget?, String) _eventSlot(int beat) {
    final def = game.currentEvent;
    if (def == null) return (null, '');
    final days = game.eventEnds.difference(game.now).inHours ~/ 24 + 1;
    final claim = game.eventClaimable;
    // D-237: 아직 안 열어 본 이벤트는 '시작!' + 빨간 점, 열어 본 뒤엔 오늘 퀘스트 진행 (한 칸 오르면 남은 날)
    // 이야기만 보고 정원으로 간 사람에게는 아직 새것 (D-464)
    final fresh = _eventFresh;
    final today =
        !fresh && !game.eventSteppedToday && game.eventStep < EventPass.steps;
    final c = fresh
        ? tr('event.slotNew')
        : today
        ? tr('event.slotToday', {
            'n': min(game.questsDone, EventPass.questsNeeded),
            'max': EventPass.questsNeeded,
          })
        : tr('event.slotLeft', {'n': days});
    return (
      _OfferSlot(
        track: 'event',
        beat: claim > 0 || fresh ? beat : 0,
        art: Art.icon('event_calendar').available
            ? Art.icon('event_calendar')
            : Art.icon('party'),
        caption: c,
        hot: true,
        dot: claim > 0 || fresh,
        onTap: () => showEventSheet(
          context,
          widget.billing,
          game,
          watchAd: _rewardedCapped,
        ),
      ),
      'ev$c$claim$fresh',
    );
  }

  String _itemTok(Chain c, int l) => '[[item:${c.name}:$l]]';

  /// 만드는 순서: 1단계부터 부탁한 아이템까지. 지금 가진 것은 초록 테두리.
  Widget _recipe(Order o) {
    final from = max(1, o.level - 3);
    final have = {
      for (final it in game.board.whereType<Item>())
        if (!it.isBubble && it.chain == o.chain) it.level,
    };
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF6EBD0),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var l = from; l <= o.level; l++) ...[
                  if (l > from)
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 2),
                      child: Icon(
                        Icons.arrow_forward_rounded,
                        size: 18,
                        color: Color(0xFFB08A55),
                      ),
                    ),
                  Container(
                    width: l == o.level ? 66 : 50,
                    height: l == o.level ? 66 : 50,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        width: 2.5,
                        color: have.contains(l)
                            ? Palette.primary
                            : l == o.level
                            ? const Color(0xFFF0B93A)
                            : const Color(0xFFE6D8B8),
                      ),
                    ),
                    child: ArtImage(
                      Art.item(o.chain, l),
                      size: l == o.level ? 50 : 36,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 7),
          FitLine.oneLine(
            tr('order.recipe'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF7A5230)),
          ),
        ],
      ),
    );
  }

  /// 아직 준비 안 된 부탁: 무엇이 필요한지 + 다른 부탁으로 바꾸기 (하루 3번 무료, 그다음 광고).
  Future<void> _orderInfo(int i) async {
    final o = game.orders[i];
    // 아직 한 번도 못 만들어 본 것이면 만드는 순서를 보여 준다. 만들어 본 것은 지금처럼 도감 한 줄
    final learn = o.level > (game.highest[o.chain] ?? 1);
    final stars = game.orderGivesStars(o);
    final change = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: StageBand.here,
        title: IconText(
          tr('order.wants', {'name': friendName(o.friendId)}),
          textAlign: TextAlign.center,
        ),
        // 부탁한 친구가 무대에. 처음 만드는 것이면 만드는 순서는 아래에 (D-387)
        stage: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ArtImage(
              Art.friend(
                Friends.byId(o.friendId),
                outfit: game.outfitOf(o.friendId),
              ),
              size: 100,
            ),
            const SizedBox(width: 8),
            ArtImage(Art.item(o.chain, o.level), size: 76),
          ],
        ),
        content: PopupHero(
          art: const SizedBox(),
          big: '${itemName(Chains.item(o.chain, o.level))} Lv${o.level}',
          // 안내 문구 대신 그 아이템의 도감 한 줄 (도감 팝업과 같은 모양, 한 줄로, D-087)
          extra: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!learn)
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    '“${tr('lore.${o.chain.name}.${o.level}')}”',
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: Color(0xFF8A6E4E),
                    ),
                  ),
                ),
              if (learn) _recipe(o),
              const SizedBox(height: 10),
              IconText(
                tr('order.reward', {
                  'coins': fmt(game.orderCoins(o)),
                  'stars': game.orderGivesStars(o)
                      ? game.orderShownStars(o)
                      : 0,
                  'xp': Leveling.xpForOrder(game.relLevel(o.chain, o.level)),
                }),
                style: const TextStyle(fontSize: 16, color: Color(0xFF7A5230)),
              ),
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        onClose: () => Navigator.pop(ctx, false),
        stackActions: learn,
        actions: [
          // 처음 만드는 것이면 만들러 가기가 먼저, 다른 부탁은 흰 버튼으로
          if (learn)
            FilledButton(
              onPressed: () {
                Navigator.pop(ctx, false);
                // 합칠 짝이 있으면 그 두 칸을, 없으면 재료가 나오는 바구니를 짚는다
                final p = _mergeCells(o);
                if (p == null) game.selectBasket(game.basketOf(o.chain));
                _showHand(p?.$1, p?.$2);
              },
              child: IconText(
                tr('order.make'),
                style: const TextStyle(fontSize: 19),
              ),
            ),
          // 다른 부탁: 새로고침 그림 + 다른 버튼과 같은 초록 버튼 · 글자 (D-087)
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
                foregroundColor: learn ? const Color(0xFF5A4630) : null,
              ),
              learn ? 'button_white' : 'button_green',
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: FitLine.oneLine(
              // 바꾸면 별이 더 많은 부탁이 온다 (D-409). 오늘 별을 다 받아 코인만 줄 때는 말하지 않는다
              game.freeRerollsLeft > 0
                  ? '[[refresh]] ${tr(stars ? 'order.changeStarFree' : 'order.changeFree', {'n': game.freeRerollsLeft})}'
                  : '${adFree ? '' : '[[ad]] '}[[refresh]] ${tr(stars ? 'order.changeStar' : 'order.change')}',
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
    if (change == true) await _refreshOrder(i);
  }

  /// 정원의 부탁 말풍선을 눌렀을 때: 전달 · 별 부탁 더 받기 · 무엇이 필요한지 안내.
  void _onOrderTap(int i) {
    if (i >= game.orders.length) return;
    final o = game.orders[i];
    if (game.canDeliver(i)) {
      _flyToGarden(game.deliverCellOf(i), o.friendId);
      game.deliver(i);
    } else if (!game.orderGivesStars(o) && !game.firstDayStarsDone) {
      _quotaDialog(o.friendId);
    } else {
      sfx(Sfx.tap);
      _orderInfo(i);
    }
  }

  /// 다 꾸민 구역: 꾸미기 자리에 '다음 구역' 칸. 별이 차오르고, 다 모이면 길을 놓는다 (D-223).
  Widget _pathTile() {
    if (game.atRoadEnd) return _roadEndTile();
    final cost = game.pathStars;
    final next = Garden.areaAt(game.nextArea!);
    final ready = game.canBuildPath || game.canRenew;
    return _BarTile(
      key: _kDecor,
      icon: 'area_${next.id}',
      label: tr('path.tile'),
      sub: game.canBuildPath
          ? '[[star]] ${fmt(cost.toDouble())}'
          : '[[star]] ${fmt(game.stars.toDouble())}/${fmt(cost.toDouble())}',
      badge: ready,
      fill: (game.stars / cost).clamp(0.0, 1.0).toDouble(),
      onTap: () => _buildPath(now: true),
    );
  }

  /// 열린 정원을 모두 가꿨다 (D-430): 길 대신 재단장 칸.
  Widget _roadEndTile() {
    // 마지막 정원이면 모두의 꽃 (D-436)
    if (game.bloomHere || game.endingDue) {
      final cost = Bloom.price;
      return _BarTile(
        key: _kDecor,
        icon: 'event_sprout',
        label: tr('bloom.tile'),
        sub: game.endingDue
            ? tr('bloom.tileReady')
            : game.canWater
            ? '[[star]] ${fmt(cost.toDouble())}'
            : '[[star]] ${fmt(game.stars.toDouble())}/${fmt(cost.toDouble())}',
        badge: game.endingDue || game.canWater,
        fill: game.endingDue
            ? 1
            : (game.stars / cost).clamp(0.0, 1.0).toDouble(),
        onTap: _openBloom,
      );
    }
    final conds = renewConds(game);
    return _BarTile(
      key: _kDecor,
      icon: 'renew',
      label: tr('way.renewGo'),
      sub: game.canRenew
          ? '[[golden_seed]] +${game.renewSeedsPreview + game.renewSavingsSeeds}'
          : tr('renew.condCount', {
              'k': conds.where((c) => c.value >= 1).length,
              'n': conds.length,
            }),
      badge: game.canRenew,
      fill:
          conds.fold(0.0, (a, c) => a + c.value.clamp(0.0, 1.0)) / conds.length,
      onTap: _buildPath,
    );
  }

  /// 다음에 갈 길 (D-403): 재단장할 수 있으면 둘 중 고르고, 아니면 길 놓기 창.
  Future<void> _buildPath({bool now = false}) async {
    if (game.atRoadEnd) {
      final wait = game.waitingArea != null;
      final pick = wait ? await showWaiting(context, game) : null;
      if (!mounted) return;
      if (pick == WaitPick.event) {
        final ev = game.eventGardenActive;
        if (ev != null) setState(() => _viewArea = ev.view);
        return;
      }
      if (wait
          ? pick == WaitPick.renew
          : await showRoadEnd(context, game) && mounted) {
        if (game.canRenew) {
          await _renew();
        } else {
          await showRenewGuide(context, game, onRenew: _renew);
        }
      }
      return;
    }
    if (!game.canBuildPath && !game.canRenew) {
      sfx(Sfx.open);
      final need = game.pathStars - game.stars;
      _toast(tr('path.need', {'n': fmt(need.toDouble())}));
      return;
    }
    if (game.canRenew) {
      final way = await showNextWay(context, game);
      if (!mounted) return;
      if (way == NextWay.renew) await _renew();
      if (way == NextWay.path) game.buildPath();
      return;
    }
    // 다시 찾은 정원은 누르면 바로 (D-404): 값은 칸에 적혀 있다
    if (now && _quiet(game.currentArea)) {
      game.buildPath();
      return;
    }
    if (await showNextGarden(context, game, const Reward()) && mounted) {
      game.buildPath();
    }
  }

  /// 모두의 꽃 (D-436): 물을 주면 친구가 찾아오고, 열두 번째에는 엔딩으로 이어진다.
  Future<void> _openBloom() async {
    if (!game.endingDue) {
      if (!await showBloom(context, game) || !mounted) return;
      if (!game.waterBloom()) return;
      _sceneAt = DateTime.now();
      await showPour(context, game.bloom);
      if (!mounted) return;
    }
    if (game.endingDue) await _openEnding();
  }

  Future<void> _openEnding() async {
    if (!await showBloomReady(context) || !mounted) return;
    await showEnding(context, game);
    _sceneAt = DateTime.now();
  }

  // ---------------------------------------------------------------- 별이 모였다 (D-403)

  /// 완성한 정원을 구경하는 동안은 다음 일을 권하지 않는다.
  static const _enjoy = Duration(minutes: 2);
  DateTime _enjoyUntil = DateTime(2000);
  DateTime _touchedAt = DateTime(2000);
  bool _touching = false;

  /// 별이 모자랐다가 채워진 때에만 띄운다: 별이 넉넉해 잇따라 놓을 때마다 뜨지 않게.
  bool _goalArmed = true;
  bool _goalQueued = false;
  late (int, int, int, bool) _goalAt = _goalNow;
  (int, int, int, bool) get _goalNow =>
      (game.renewCount, game.currentArea, game.placed.length, game.areaFull);

  void _checkGoal() {
    // 방금 하나 놓았다: 별이 다시 모자랐다가 채워질 때까지 권하지 않는다
    final at = _goalNow;
    if (_goalAt != at) {
      _goalArmed = false;
      if (at.$4) _enjoyUntil = DateTime.now().add(_enjoy);
    }
    _goalAt = at;
    if (_goalQueued || _tut != _tutDone || game.firstDecor) return;
    // 앱을 열며 뜬 창들이 끝나고 정원을 한번 본 뒤에 (D-404)
    if (_greeting || !_greeted || (_goalHold?.isActive ?? false)) return;
    final goal = game.starGoal;
    if (goal == null) _goalArmed = true;
    // 민트와 함께 하는 첫 강화가 먼저, 민트가 말하는 동안에도 덮지 않는다 (D-404)
    if (_guiding || _guideDue || _say != null) return;
    final way = goal?.kind == GoalKind.way;
    final star =
        goal != null &&
        goal.key != game.goalNoted &&
        (way
            ? DateTime.now().isAfter(_enjoyUntil)
            : _goalArmed && !game.revisitArea);
    if (goal != null && !way && !star) _goalArmed = false;
    // 정원을 꾸미는 도중에 재단장 조건이 다 찼다
    final renew =
        !game.areaFull && game.renewNoted != game.renewCount && game.canRenew;
    if (!star && !renew) return;
    _goalQueued = true;
    _whenIdle(() async {
      try {
        await _showGoal(goal?.key);
      } finally {
        _goalQueued = false;
      }
    });
  }

  Future<void> _showGoal(String? was) async {
    // 손을 대고 있으면(끌어 옮기는 중) 다음 박자에 다시
    if (_touching ||
        DateTime.now().difference(_touchedAt).inMilliseconds < 900) {
      return;
    }
    // 기다리는 사이 레벨업으로 첫 강화를 배울 차례가 됐거나 민트가 말을 꺼냈다 (D-404)
    if (_guiding || _guideDue || _say != null) return;
    final goal = game.starGoal;
    // 기다리는 사이 스스로 놓았다: 이어서 또 권하지 않는다
    if (goal != null && goal.key != was && goal.kind != GoalKind.way) {
      _goalArmed = false;
      return;
    }
    if (goal == null || goal.key == game.goalNoted) {
      if (!game.areaFull &&
          game.canRenew &&
          game.renewNoted != game.renewCount) {
        game.renewNoted = game.renewCount;
        await showRenewGuide(context, game, onRenew: _renew);
      }
      return;
    }
    if (goal.kind == GoalKind.way && DateTime.now().isBefore(_enjoyUntil)) {
      return;
    }
    game.goalNoted = goal.key;
    _goalArmed = false;
    final area = game.currentArea;
    if (goal.kind == GoalKind.way) {
      if (game.canRenew) game.renewNoted = game.renewCount;
      return _buildPath();
    }
    if (goal.kind == GoalKind.landmark) {
      final go = await askBuildLandmark(context, game, area);
      if (!go || !mounted) return;
      setState(() => _viewArea = area);
      game.buildLandmark(area);
      return;
    }
    final ready = game.decorReady;
    if (ready == null || ready.area != area) return;
    sfx(Sfx.open);
    final now = await askPlaceDecor(context, game, ready);
    if (now == null || !mounted) return;
    setState(() => _viewArea = area);
    if (now) {
      game.placeAt(area, ready.slot);
      return;
    }
    await showDecorSheet(
      context,
      game,
      view: area,
      onView: (v) {
        if (mounted) setState(() => _viewArea = v);
      },
    );
  }

  /// 정원 창 왼쪽 위: 구역 이름 · 장식 수 · 진행 막대.
  /// 정원 창에서 넘겨 볼 수 있는 이벤트 정원 번호 (지금 구역 오른쪽에 E-01 …).
  List<int> get _eventViews => [
    for (final g in game.eventGardensVisible) g.view,
  ];

  /// 정원 창 순서: 지난 구역 … 지금 구역, 이벤트 정원들, 졸업 정원.
  List<int> get _viewOrder => game.gardenViews;

  void _stepView(int d) {
    final order = _viewOrder;
    final i = order.indexOf(_viewArea);
    final j = (i < 0 ? order.indexOf(game.currentArea) : i) + d;
    if (j < 0 || j >= order.length) return;
    setState(() => _viewArea = order[j]);
    // 빨간 점을 따라 온 사람에게 무엇이 새로 왔는지 한 줄
    if (order[j] == FieldGarden.view && game.fieldThemeNew) {
      _toast('${tr('fieldTheme.tag')}: ${tr(game.fieldTheme!.nameKey)}');
      game.seeFieldTheme();
    }
  }

  Widget _areaPill() {
    final a = Garden.areaAt(_viewArea);
    final ev = EventGardens.byView(_viewArea);
    final field = _viewArea == FieldGarden.view;
    final total = field
        ? FieldGarden.maxPieces
        : ev != null
        ? Garden.slotsPerArea
        : game.areaTotal(_viewArea);
    final done = field
        ? game.field.length
        : ev != null
        ? game.eventPlaced(ev.event).length
        : game.areaBuilt(_viewArea);
    final locked = game.areaLocked && _viewArea == game.currentArea;
    final order = _viewOrder;
    final at = order.indexOf(_viewArea);
    final arrows = order.length > 1;
    return GestureDetector(
      onTap: _openGarden,
      child: Container(
        // 화살표가 있으면 둘레 여백도 화살표가 누르는 자리로 쓴다 (D-404: 그림 22px 만 눌렸다)
        padding: EdgeInsets.only(left: arrows ? 0 : 8, right: arrows ? 0 : 14),
        decoration: BoxDecoration(
          color: const Color(0xEEFFF8E8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF7A5230), width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 지난 구역 보기 (말풍선을 가리지 않게 이름표 안에)
            if (arrows) ...[
              _PillArrow(
                left: true,
                enabled: at > 0,
                onTap: () => _stepView(-1),
              ),
            ],
            // 좁은 폰(320)에서는 구역 그림을 빼고 이름 자리를 넓힌다 (긴 이름이 너무 작아지지 않게)
            if (MediaQuery.sizeOf(context).width >= 360) ...[
              ArtImage(field ? Art.icon('party') : Art.areaIcon(a), size: 24),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(top: 6, bottom: 7),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 한 줄 고정: 좁으면 글자를 줄인다 (낱말이 잘려 숫자가 사라지지 않게)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: IconText(
                        locked
                            ? '${areaName(a)}  ${tr('common.lockedLevel', {'n': game.areaRequiredLevel})}'
                            : '${field ? tr('field.title') : areaName(a)}  $done/$total',
                        maxLines: 1,
                        style: const TextStyle(fontSize: 13),
                      ),
                    ),
                    const SizedBox(height: 2),
                    SizedBox(
                      width: 90,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: done / total,
                          minHeight: 4,
                          backgroundColor: const Color(0xFFE8E0CC),
                          color: Palette.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (arrows) ...[
              _PillArrow(
                left: false,
                enabled: at >= 0 && at < order.length - 1,
                // 졸업 정원에 이번 주 주제가 새로 왔을 때
                dot: !field && game.fieldThemeNew,
                onTap: () => _stepView(1),
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 고른 아이템 종류의 수입 강화. 강화가 열리기 전 · 튜토리얼 중에는 없음.
  UpgradeType? _itemUpgrade(Item it) {
    final t = Upgrades.powerOf(it.chain);
    return _tut == _tutDone &&
            game.isUnlocked(Feature.upgrades) &&
            !game.upgradeHidden(t) &&
            // 아직 레벨이 모자라 잠긴 줄로는 데려가지 않는다 (Lv2 의 간식)
            (game.lv(t) > 0 || !game.upgradeFeatureLocked(t))
        ? t
        : null;
  }

  /// 아이템 칸 모습 (손이 짚는 동안 바뀌면 손을 치운다).
  int get _boardSig => Object.hashAll([
    for (final it in game.board) it == null ? 0 : it.id * 100 + it.level,
  ]);

  /// [say] 가 있으면 민트가 옆에서 말해 주고, 만질 때까지 오래 떠 있다 (D-389).
  void _showHand(
    int? from,
    int? to, {
    GlobalKey? on,
    String? say,
    int stay = 3600,
  }) {
    final n = ++_handSeq;
    _restUp = false;
    setState(
      () => _hand = (from: from, to: to, on: on, say: say, sig: _boardSig),
    );
    Future.delayed(Duration(milliseconds: say == null ? stay : 10000), () {
      if (mounted && n == _handSeq) {
        setState(() {
          _hand = null;
          _eventGuide = false;
        });
      }
    });
  }

  Widget? get _handOverlay {
    final h = _hand;
    if (h == null) return null;
    // 이벤트 칸은 판과 상관없다 (자동으로 합쳐지는 사람은 판이 늘 바뀐다)
    if (h.sig != _boardSig && h.on != _kEventSlot) return null;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return null;
    // 부탁 말풍선은 정원 창이 스스로 짚는다 (coachOrder)
    if (h.on == _kOrders) return _handSay(h.say);
    final a = h.on == _kDecor
        ? _rectOf(_kDecor)?.topCenter.translate(0, 14)
        : h.from == null
        ? _rectOf(h.on ?? _kSpawner)?.center
        : _cellCenter(h.from!);
    if (a == null) return null;
    final hand = CoachHand(
      from: a,
      to: h.to == null ? null : _cellCenter(h.to!),
    );
    return Positioned.fill(
      child: h.say == null
          ? hand
          : Stack(
              children: [
                ?_handSay(
                  h.say,
                  garden: h.on != _kEventSlot,
                  // 이벤트 칸을 짚는 손 아래로 (달력과 새 정원을 가리지 않게)
                  gap: h.on == _kEventSlot ? 62 : 16,
                ),
                hand,
              ],
            ),
    );
  }

  /// 손 옆의 한마디: 판이나 버튼을 짚으면 정원 위에, 정원(부탁)을 짚으면 판 위에.
  Widget? _handSay(String? say, {bool garden = false, double gap = 16}) {
    final g = _rectOf(_kGarden);
    if (say == null || g == null) return null;
    return Positioned(
      left: 12,
      right: 12,
      // 정원 아래쪽에 붙여 부탁 말풍선을 가리지 않는다
      top: garden ? g.bottom - 96 : g.bottom + gap,
      child: CoachSay(text: tr(say)),
    );
  }

  // ------------------------------------------------ 초보가 멈춰 있을 때 (D-389)
  /// 아무것도 만지지 않으면 지금 할 일 하나를 손으로 짚는다. 첫 정원 뒤에는 더 오래 기다리고,
  /// 힌트를 따라 누르는 사람에게만 이어 간다 (GameState.hintsOn, D-392).
  /// 만지면 바로 사라지고 처음부터 다시 센다. '합칠 짝 표시'를 끄면 나오지 않는다.
  Timer? _idleT;

  /// 강화 · 새 기능 안내가 떠 있는지 (그동안은 짚지 않는다).
  bool _guideUp = false;
  Widget? get _guideLayer {
    final g = _upgradeGuide ?? _featureTip;
    _guideUp = g != null;
    return g;
  }

  int _idleSec = 0;
  bool _idleOnce = false;
  static const int _idleTick = 3;

  /// 판이 꽉 차면 3초, 처음 두 레벨과 설치한 날은 6초, 그 뒤로는 12초. 첫 정원 뒤에는 21초(꽉 차면 9초).
  int get _idleNeed => !game.inFirstYard
      ? (game.boardFull ? 9 : 21)
      : game.boardFull
      ? 3
      : game.level <= 2 || game.onInstallDay
      ? 6
      : 12;

  void _armIdle() {
    _idleT?.cancel();
    _idleSec = 0;
    _idleOnce = false;
    _idleT = Timer.periodic(const Duration(seconds: _idleTick), (_) {
      if (!mounted) return;
      if (_tut == _tutDone && !game.hintsOn) {
        _idleT?.cancel();
        return;
      }
      if (_idleOnce) return;
      if (_idleBusy) {
        _idleSec = 0;
        return;
      }
      _idleSec += _idleTick;
      if (_idleSec < _idleNeed) return;
      // 손이 떠 있는 동안은 세지 않는다. 첫 정원 뒤에는 만질 때까지 한 번만 (폰을 놓아둔 것일 수 있다)
      _idleSec = -_idleTick;
      _idleOnce = !game.inFirstYard;
      _idleHint();
    });
  }

  bool get _idleBusy =>
      _tut != _tutDone ||
      CoachOverlay.promo ||
      !AudioService.instance.mergeHintOn ||
      _placing ||
      _areaFlow ||
      _thanking ||
      _levelDialogOpen ||
      _levelUps.isNotEmpty ||
      _say != null ||
      _hand != null ||
      _guideUp ||
      _goalQueued ||
      ModalRoute.of(context)?.isCurrent == false;

  /// 강화 손 힌트를 보여 준 단계와 횟수 (D-404).
  (int, int) _upHinted = (-1, 0);

  /// 지금 할 수 있는 일 하나:
  /// 전달 → 장식 → 강화 (새로 살 수 있을 때) → 합치기 (부탁 재료 먼저) → 팔 것 고르기 → 바구니.
  void _idleHint() {
    void show(String say, {int? from, int? to, GlobalKey? on}) {
      unawaited(Analytics.instance.funnel('idle_hint'));
      _showHand(from, to, on: on, say: say);
    }

    if (game.orders.any(game.canDeliverOrder)) {
      return show('idle.deliver', on: _kOrders);
    }
    if (_canDecorNow) return show('idle.decor', on: _kDecor);
    // 강화: 꽃을 누르고 → 강화 버튼. 첫 강화는 따라 하기(_upgradeGuide)가 맡는다.
    // 같은 단계에서는 두 번까지만: 안 하기로 한 사람에게 되풀이하며 합치기 힌트를 막지 않게 (D-404)
    final up = game.lv(UpgradeType.flowerPower);
    if (_upHinted.$1 != up) _upHinted = (up, 0);
    if (!game.boardFull &&
        _upHinted.$2 < 2 &&
        game.level >= 2 &&
        up > 0 &&
        game.upgradeDot &&
        game.canBuyUpgrade(UpgradeType.flowerPower)) {
      final sel = _selected == null ? null : game.board[_selected!];
      if (sel?.chain == Chain.flower && _kItemUp.currentContext != null) {
        return show('guide.upButton', on: _kItemUp);
      }
      final c = _guideCell;
      if (c != null) {
        _upHinted = (up, _upHinted.$2 + 1);
        return show('idle.upItem', from: c);
      }
    }
    // 저절로 합치고 저절로 누르는 중이면 그 둘은 짚지 않는다
    for (final o in [
      if (game.autoMergeInterval == null) ...[...game.orders, null],
    ]) {
      final p = _mergeCells(o);
      if (p != null) return show('idle.merge', from: p.$1, to: p.$2);
    }
    if (game.boardFull) {
      // 고르기를 누른 뒤에는 그 아이템의 판매 버튼
      for (final k in [_kStuckPick, _kItemSell]) {
        if (k.currentContext != null) return show('idle.sell', on: k);
      }
      return;
    }
    if (game.energy >= GameConfig.energyPerTap &&
        game.basketReady(game.basket) &&
        (game.autoSpawnInterval == null || !game.autoSpawnOn)) {
      show('idle.basket');
    }
  }

  /// 에너지를 채우지 않고 창을 닫았다 (D-461): 에너지 없이 할 수 있는 일 하나를 짚는다. 창은 띄우지 않는다.
  /// 한 번 바닥날 때마다 한 번만. 첫 정원 뒤에는 말 없이 손만 (여행만 한마디).
  bool _restHinted = false;

  /// 지금 떠 있는 손이 이 안내인지 · 그 손이 여행을 짚을 때 메뉴를 눌렀는지.
  bool _restUp = false, _tripTap = false;
  void _restHint() {
    if (_restHinted || _idleBusy) return;
    _restHinted = true;
    final talk = game.inFirstYard;
    void show(String say, {int? from, int? to, GlobalKey? on}) {
      Analytics.instance.log('rest_hint', {'to': say.split('.').last});
      _showHand(
        from,
        to,
        on: on,
        say: talk || say == 'idle.trip' ? say : null,
        stay: 6000,
      );
      _restUp = true;
    }

    if (game.orders.any(game.canDeliverOrder)) {
      return show('idle.deliver', on: _kOrders);
    }
    if (_canDecorNow) return show('idle.decor', on: _kDecor);
    for (final o in [...game.orders, null]) {
      final p = _mergeCells(o);
      if (p != null) return show('idle.merge', from: p.$1, to: p.$2);
    }
    if (game.tripMoreSlot != null) {
      return show('idle.trip', on: _kMenu);
    }
  }

  void _onTouch(PointerEvent e) {
    _touchedAt = DateTime.now();
    _touching = e is PointerDownEvent;
    if (_idleT?.isActive ?? false) _armIdle();
    if (_touching) _tripTap = false;
    final h = _hand;
    if (h == null) return;
    if (_restUp) {
      _restUp = false;
      _tripTap = h.on == _kMenu;
      setState(() => _hand = null);
      return;
    }
    if (h.on == _kEventSlot) {
      setState(() {
        _hand = null;
        _eventGuide = false;
      });
      return;
    }
    if (h.say == null) return;
    // 짚은 곳을 눌렀는지 (합치기는 두 칸 가운데 하나)
    final cells = [?h.from, ?h.to];
    final near = cells.isEmpty
        ? _rectOf(h.on ?? _kSpawner)?.inflate(12).contains(e.position) ?? false
        : cells.any(
            (c) =>
                ((_cellCenter(c) ?? Offset.infinite) - e.position).distance <
                40,
          );
    if (h.sig == _boardSig) game.noteHint(near);
    setState(() => _hand = null);
  }

  /// 판 위에 뜨는 정보: 선택한 아이템(팔기 · 보관), 판매 되돌리기, 판이 막혔을 때 안내. 없으면 null.
  Widget? _floatingInfo() {
    final idx = _selected;
    final sel = idx == null ? null : game.board[idx];
    Widget card(Widget child) => Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF7A5230), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: child,
    );
    if (idx != null && sel != null) {
      final name = tr('board.itemName', {
        'lv': sel.level,
        'name': itemName(sel.def),
      });
      final income = tr('board.itemIncome', {
        'v': fmt(game.itemIncomePerHour(sel)),
      });
      const nameStyle = TextStyle(fontSize: 15);
      const incomeStyle = TextStyle(fontSize: 13, color: Colors.black54);
      final pair = game.pairOf(idx);
      // 버튼이 셋이면 안쪽 여백을 줄여 긴 글자(독일어)가 너무 작아지지 않게
      final side = EdgeInsets.symmetric(horizontal: pair == null ? 10 : 6);
      final buttons = <Widget>[
        // 짝이 있으면 합치기가 먼저 (판매는 옆에 옅게)
        if (pair != null)
          FilledButton(
            style: plainButton(
              FilledButton.styleFrom(
                backgroundColor: Palette.primary,
                minimumSize: const Size(40, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: const EdgeInsets.symmetric(horizontal: 14),
              ),
            ),
            onPressed: () {
              final r = game.move(idx, pair);
              if (r == MoveResult.merged) {
                hapticMerge(sel.level + 1, Chains.maxLevel(sel.chain));
              }
              setState(() => _selected = null);
            },
            child: FitLine.oneLine(
              tr('board.mergeBtn'),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        if (game.isMaxItem(sel) && game.friends.isNotEmpty) ...[
          FilledButton(
            style: plainButton(
              FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE8739A),
                minimumSize: const Size(40, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: side,
              ),
            ),
            onPressed: () => _giftDialog(idx),
            child: FitLine.oneLine(
              tr('board.gift'),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
        FilledButton(
          key: _kItemSell,
          style: plainButton(
            FilledButton.styleFrom(
              backgroundColor: pair != null
                  ? const Color(0xFFEFE4CB)
                  : const Color(0xFFE07A5F),
              foregroundColor: pair != null ? Palette.text : Colors.white,
              minimumSize: const Size(40, 40),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              padding: side,
            ),
          ),
          onPressed: () {
            game.sell(idx);
            setState(() => _selected = null);
          },
          child: FitLine.oneLine(
            tr('board.sell', {'price': fmt(game.sellPrice(sel))}),
            style: const TextStyle(fontSize: 14),
          ),
        ),
        // 이 종류의 강화로 바로 (D-326, 사용자 결정: 시안 3번). 최고 단계는 선물 버튼이 있어 뺀다
        if (_itemUpgrade(sel) case final t?
            when !(game.isMaxItem(sel) && game.friends.isNotEmpty)) ...[
          FilledButton(
            key: _kItemUp,
            style: plainButton(
              FilledButton.styleFrom(
                // 지금 올릴 수 있으면 초록, 코인이 모자라면 옅게 (그래도 열린다)
                backgroundColor: game.canBuyUpgrade(t)
                    ? Palette.primary
                    : const Color(0xFFEFE4CB),
                foregroundColor: game.canBuyUpgrade(t)
                    ? Colors.white
                    : Palette.text,
                minimumSize: const Size(40, 40),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                padding: side,
              ),
            ),
            onPressed: () {
              sfx(Sfx.open);
              Analytics.instance.menuTap('item_upgrade');
              game.markUpgradesSeen();
              if (_guiding) {
                _guidedUpgrade();
                return;
              }
              showUpgradesSheet(context, game, onRenew: _renew, focus: t);
            },
            child: FitLine.oneLine(
              tr('board.upgrade'),
              style: const TextStyle(fontSize: 14),
            ),
          ),
        ],
      ];
      final art = ArtImage(Art.item(sel.chain, sel.level), size: 26);
      // 한국어 · 일본어는 글이 짧아 한 줄에, 나머지 언어는 이름 아래에 버튼 (이름이 깨알같이 줄지 않게, D-326)
      // 버튼이 셋이면 어느 언어든 두 줄 (D-340)
      if (buttons.length <= 2 &&
          const {'ko', 'ja'}.contains(L10n.instance.lang)) {
        return card(
          Row(
            children: [
              art,
              const SizedBox(width: 6),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine.oneLine(name, style: nameStyle),
                    FitLine.oneLine(income, style: incomeStyle),
                  ],
                ),
              ),
              for (final b in buttons) ...[const SizedBox(width: 6), b],
            ],
          ),
        );
      }
      return card(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                art,
                const SizedBox(width: 6),
                Expanded(child: FitLine.oneLine(name, style: nameStyle)),
                const SizedBox(width: 8),
                IconText(income, style: incomeStyle),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                for (final (i, b) in buttons.indexed) ...[
                  if (i > 0) const SizedBox(width: 8),
                  Expanded(child: b),
                ],
              ],
            ),
          ],
        ),
      );
    }
    if (game.canUndoSell) {
      return card(
        GestureDetector(
          onTap: game.undoSell,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.undo_rounded, size: 19, color: Palette.text),
              const SizedBox(width: 4),
              Flexible(
                child: IconText(
                  tr('board.undo'),
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final cheap = game.cheapestSellCell;
    if (cheap != null) {
      // 꽉 막혔을 때만: 가장 덜 아까운 아이템 하나를 골라 준다 (누르면 그 아이템이 선택되고, 팔지는 직접)
      // D-202: '여기를 눌러요' 대신 눌러야 할 곳을 버튼으로 보여 준다
      return card(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ProseText(
              tr('board.stuckPick'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Color(0xFFB0640A)),
            ),
            const SizedBox(height: 6),
            FilledButton(
              key: _kStuckPick,
              style: plainButton(
                FilledButton.styleFrom(
                  backgroundColor: Palette.primary,
                  minimumSize: const Size(120, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
              ),
              onPressed: () => setState(() => _selected = cheap),
              child: FitLine.oneLine(
                tr('board.stuckPickBtn'),
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ),
      );
    }
    if (game.boardStuck) {
      return card(
        IconText(
          tr('board.stuck'),
          style: const TextStyle(fontSize: 14, color: Color(0xFFB0640A)),
        ),
      );
    }
    return null;
  }

  void _openGarden() {
    sfx(Sfx.open);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GardenScreen(
          game: game,
          area: _viewArea,
          onVisitorTap: _onVisitorTap,
        ),
      ),
    );
  }

  int get _giftCount =>
      game.unreadMail +
      game.claimableAchievements +
      game.eventClaimable +
      (game.checkInReady ? 1 : 0);

  /// 소식함: 매일 받는 보상 (쪽지 · 출석 · 이벤트 보상 · 업적).
  void _openGifts() {
    sfx(Sfx.open);
    showMenuSheet(
      context,
      game,
      title: tr('menu.gifts'),
      icon: 'letter',
      () => [
        MenuEntry(
          'letter',
          tr('menu.mail'),
          () => showMailSheet(context, game),
          badge: game.unreadMail,
        ),
        MenuEntry(
          'calendar',
          tr('menu.checkIn'),
          () => showCheckInSheet(context, game),
          badge: game.checkInReady ? -1 : 0,
          fallback: Icons.event_available_rounded,
        ),
        // 이벤트 하루 한 칸 보상도 매일 받는 것이라 여기서도 연다 (D-470).
        // 정원 왼쪽 아래 이벤트 칸은 그대로 두고, 이벤트가 없는 달에는 나오지 않는다
        if (game.currentEvent != null)
          MenuEntry(
            'event_calendar',
            tr('menu.eventGift'),
            () => showEventSheet(
              context,
              widget.billing,
              game,
              watchAd: _rewardedCapped,
              tab: 1,
            ),
            badge: game.eventClaimable,
          ),
        MenuEntry(
          'trophy',
          tr('menu.achievements'),
          () => showAchievementsSheet(context, game),
          badge: game.claimableAchievements,
        ),
      ],
    );
  }

  void _openMenu() {
    sfx(Sfx.open);
    showMenuSheet(
      context,
      Listenable.merge([game, widget.billing, ?widget.extraListenable]),
      () => [
        MenuEntry(
          game.isUnlocked(Feature.upgrades) ? 'upgrade' : 'lock',
          tr('menu.upgrade'),
          () {
            if (_gate(Feature.upgrades)) {
              game.markUpgradesSeen();
              showUpgradesSheet(context, game, onRenew: _renew);
            }
          },
          badge: game.upgradeDot ? -1 : 0,
        ),
        if (game.friends.any(
          (id) => Art.outfitsFor(Friends.byId(id)).isNotEmpty,
        ))
          MenuEntry(
            'outfit',
            tr('menu.wardrobe'),
            () => showWardrobePicker(context, game),
            badge: game.wardrobeDot ? -1 : 0,
          ),
        // 화면 꾸미기 (D-446): 첫 선물을 받은 뒤(둘째 날)부터
        if (game.dress.isNotEmpty)
          MenuEntry(
            // 메뉴 그림이 들어오기 전에는 연필 그림으로
            Art.icon('dress').available ? 'dress' : 'edit',
            tr('dress.title'),
            () => showDressSheet(
              context,
              game,
              face: widget.myFace?.call(),
              onRing: widget.onRing,
            ),
            badge: game.dressDot() ? -1 : 0,
          ),
        if (game.diaryFound.isNotEmpty || game.storyIntroSeen)
          MenuEntry(
            Art.icon('diary').available ? 'diary' : 'letter',
            tr('menu.diary'),
            () => showDiarySheet(context, game),
          ),
        // 졸업 정원 (D-371): 어느 정원을 보고 있든 메뉴에서 바로 꾸미기로
        if (game.fieldOpen)
          MenuEntry(
            'party',
            tr('field.short'),
            () => showFieldEditor(context, game),
            badge: game.fieldThemeReady || game.fieldThemeNew ? -1 : 0,
          ),
        // 친구 여행 (D-298): 첫 재단장 뒤
        if (game.tripsOpen)
          MenuEntry(
            tripIcon,
            tr('menu.trip'),
            () => showTripSheet(context, game),
            badge: game.tripDot ? -1 : 0,
          ),
        MenuEntry('book', tr('menu.book'), () {
          // 열기 전에 본 단계를 기억해 두고 '새로 발견'을 보여 준다 (D-095)
          final before = Map<Chain, int>.of(game.seenHighest);
          game.markBookSeen();
          showCollectionSheet(context, game, seenBefore: before);
        }, badge: game.bookDot ? -1 : 0),
        if (widget.openFriends != null && game.friendsOpen)
          MenuEntry(
            'friends',
            tr('menu.friends'),
            () => widget.openFriends!(context),
            badge: widget.socialBadge() ? -1 : 0,
            fallback: Icons.people_alt_rounded,
          ),
        // 정원 패스 이용 중: 혜택 보기 (D-074)
        if (game.passActive)
          MenuEntry(
            'garden_pass',
            tr('menu.removeAds'),
            () =>
                showPassSheet(context, game, subscribed: widget.billing.adFree),
          ),
        // 부스트: 가진 것 쓰기 · 광고 · 다이아로 바로 켜기 (상점은 오른쪽 아래로, D-075)
        MenuEntry(
          game.isUnlocked(Feature.boost) ? 'boost' : 'lock',
          tr('ctrl.boost'),
          _watchBoost,
          badge: game.boostDot ? -1 : 0,
        ),
        MenuEntry(
          'settings',
          tr('menu.settings'),
          () => widget.openSettings(context),
        ),
      ],
    );
  }

  /// 아래 줄: 꾸미기 · [바구니] · 부스트 (엄지로 누르는 세 가지).
  Widget _controls() {
    final boostOpen = game.isUnlocked(Feature.boost);
    final canDecorate =
        List.generate(Garden.slotsPerArea, game.canPlace).any((x) => x) ||
        game.landmarkDue && game.canBuildLandmark(game.currentArea);
    // 이벤트 정원을 보고 있으면 버튼도 그 정원 것. 별이 모자라도 본 정원 장식으로 바꾸지 않는다 (D-472: 더 싼 본 정원 장식에
    // 별을 다 쓰게 되던 것). 길 놓기 · 재단장을 할 수 있을 때만 그쪽
    final ev = game.editable(_viewArea) ? EventGardens.byView(_viewArea) : null;
    final pathReady = game.areaFull && (game.canBuildPath || game.canRenew);
    final evReady = ev != null && game.stars >= game.eventDecorCost(ev.event);
    final evTile = ev != null && (evReady || !pathReady);
    final nextCost = evTile
        ? game.eventDecorCost(ev.event)
        : game.nextDecorCost;
    final ready = _viewArea == FieldGarden.view ? game.decorReady : null;
    final activeBoosts = BoostKind.values.where(game.boosted).toList();
    String boostLine() {
      if (!boostOpen)
        return tr('common.lockedLevel', {
          'n': Leveling.unlockLevel[Feature.boost],
        });
      if (activeBoosts.isEmpty) return tr('ctrl.boost.idle');
      final k = activeBoosts.reduce(
        (a, b) => game.boostLeft(a) >= game.boostLeft(b) ? a : b,
      );
      // 켜진 부스트 그림들 + 가장 긴 남은 시간 (D-246, 전에는 시계 + '+1' 이라 무엇이 켜졌는지 몰랐다)
      final icons = [for (final b in activeBoosts) '[[${boostIcon(b)}]]']
          .join();
      return '$icons ${_shortLeft(game.boostLeft(k))}';
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          Expanded(
            // 졸업 정원을 보고 있으면 버튼도 졸업 정원 것 (D-371): 놓은 수를 보여 주고, 누르면 바로 꾸미기 화면
            child: _viewArea == FieldGarden.view
                ? _BarTile(
                    key: _kDecor,
                    icon: 'decorate',
                    label: tr('menu.decorate'),
                    // 다른 정원에 살 수 있는 새 장식이 있으면 그 값으로 바뀐다 (D-386)
                    sub: ready != null
                        ? '[[star]] ${fmt(game.slotCost(ready.area, ready.slot).toDouble())}'
                        : '[[party]] ${game.field.length}/${FieldGarden.maxPieces}',
                    badge:
                        ready != null ||
                        game.fieldThemeReady ||
                        game.fieldThemeNew,
                    fill: ready != null ? 1 : null,
                    onTap: () => _decorateField(ready),
                  )
                : game.areaFull && !evTile
                ? _pathTile()
                : _BarTile(
                    key: _kDecor,
                    icon: 'decorate',
                    label: tr('menu.decorate'),
                    // 다음 장식까지 (D-189): 모자라면 '가진 별/값', 모이면 값만 (칸이 금빛으로)
                    sub: nextCost == null
                        ? '[[check]]'
                        : game.stars >= nextCost
                        ? '[[star]] ${fmt(nextCost.toDouble())}'
                        : '[[star]] ${fmt(game.stars.toDouble())}/${fmt(nextCost.toDouble())}',
                    // 빨간 점은 지금 할 수 있는 것만 (D-201): 장식을 놓을 수 있을 때. 디자인 점은 꾸미기 창 안에서
                    // 산 뒤 아직 안 쓴 디자인도 (D-231)
                    badge: (evTile ? evReady : canDecorate) || game.styleNewAny,
                    fill: nextCost == null || nextCost <= 0
                        ? null
                        : (game.stars / nextCost).clamp(0.0, 1.0).toDouble(),
                    onTap: () {
                      sfx(Sfx.open);
                      // 정원 창이 보고 있는 구역의 꾸미기 (D-245): 지난 구역은 디자인 바꾸기 · 이벤트 정원은 그 장식.
                      final v = _viewArea;
                      final view =
                          v <= game.currentArea || game.editable(v) && evTile
                          ? v
                          : game.currentArea;
                      setState(() => _viewArea = view);
                      game.markDesignSeen();
                      showDecorSheet(
                        context,
                        game,
                        view: view,
                        onView: (v) {
                          if (mounted) setState(() => _viewArea = v);
                        },
                      );
                    },
                  ),
          ),
          SizedBox(width: game.openBaskets.length > 1 ? 4 : 10),
          _Spawner(
            key: _kSpawner,
            game: game,
            heldEnergy: _held.energy,
            onTap: _onSpawnerTap,
            onLongPress: _energyDialog,
          ),
          SizedBox(width: game.openBaskets.length > 1 ? 4 : 10),
          // 오른쪽 아래 = 상점 (D-075). 켜진 부스트가 있으면 남은 시간을 작게 보여 준다
          Expanded(
            child: _BarTile(
              key: _kShop,
              icon: 'shop',
              label: tr('menu.shop'),
              sub: activeBoosts.isNotEmpty ? boostLine() : tr('ctrl.shop.sub'),
              // 상점 점은 무료로 받을 것이 있을 때만 (D-201)
              badge: _tut == _tutDone && !_calm && game.shopFreeDot,
              onTap: _openShop,
            ),
          ),
        ],
      ),
    );
  }
}

/// 첫 화면 다시 그리기 (D-403). 위에 창이 떠 있으면 시간만 흐른 알림은 넘기고, 첫 화면의 움직임(정원 ·
/// 판 · 빛)도 함께 쉰다: 창의 움직임과 스크롤에 힘을 몰아준다. 창이 닫히면 밀린 것을 한 번에 그린다.
class _RestWhenCovered extends StatefulWidget {
  const _RestWhenCovered({
    required this.game,
    required this.listenable,
    required this.builder,
  });
  final GameState game;
  final Listenable listenable;
  final TransitionBuilder builder;

  @override
  State<_RestWhenCovered> createState() => _RestWhenCoveredState();
}

class _RestWhenCoveredState extends State<_RestWhenCovered> {
  bool _covered = false;
  late Listenable _on = widget.listenable;

  @override
  void initState() {
    super.initState();
    _on.addListener(_changed);
    ConfettiBurst.falling.addListener(_calm);
  }

  @override
  void didUpdateWidget(_RestWhenCovered old) {
    super.didUpdateWidget(old);
    _on.removeListener(_changed);
    _on = widget.listenable..addListener(_changed);
  }

  @override
  void dispose() {
    _on.removeListener(_changed);
    ConfettiBurst.falling.removeListener(_calm);
    super.dispose();
  }

  void _changed() {
    if (!mounted || (_covered && widget.game.tickNotifying)) return;
    // 꽃가루가 흩날리는 동안에는 뒤에서 다시 만들지 않는다 (D-453)
    if (_covered && ConfettiBurst.falling.value > 0) {
      _due = true;
      return;
    }
    setState(() {});
  }

  bool _due = false;
  void _calm() {
    if (_due && ConfettiBurst.falling.value == 0) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    _due = false;
    _covered = !(ModalRoute.isCurrentOf(context) ?? true);
    return TickerMode(enabled: !_covered, child: widget.builder(context, null));
  }
}

// ---------------------------------------------------------------- 작은 위젯들

/// 경험치 창의 보상 칸: 그림 위, 값 아래.
class _XpReward extends StatelessWidget {
  const _XpReward({required this.art, required this.value});
  final ArtRef art;
  final String value;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFEAD9B5), width: 1.5),
    ),
    child: Column(
      children: [
        ArtImage(art, size: 34),
        const SizedBox(height: 2),
        FitLine(
          value,
          maxLines: 1,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 18, color: Color(0xFFB0640A)),
        ),
      ],
    ),
  );
}

class _LevelBadge extends StatelessWidget {
  const _LevelBadge({
    required this.level,
    required this.progress,
    this.dim = size,
  });
  final int level;
  final double progress;
  final double dim;

  static const double size = 46;

  @override
  Widget build(BuildContext context) {
    // 정사각형 고정 (HUD 높이에 눌려 타원이 되지 않게)
    return SizedBox.square(
      dimension: dim,
      child: CustomPaint(
        painter: _XpRingPainter(progress.clamp(0.0, 1.0)),
        child: Center(
          child: Container(
            width: dim - dim * 0.3,
            height: dim - dim * 0.3,
            decoration: const BoxDecoration(
              color: Palette.primary,
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Padding(
              padding: const EdgeInsets.all(3),
              child: FittedBox(
                child: Text(
                  '$level',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    height: 1,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 경험치 고리: 크림색 바탕 + 갈색 테두리 + 금색 진행 (둥근 끝).
class _XpRingPainter extends CustomPainter {
  _XpRingPainter(this.v);
  final double v;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r - 1, Paint()..color = const Color(0xFF5A3A1E));
    canvas.drawCircle(c, r - 3, Paint()..color = const Color(0xFFFFF4DA));
    final rect = Rect.fromCircle(center: c, radius: r - 6.5);
    canvas.drawArc(
      rect,
      -pi / 2,
      2 * pi * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFFF2B33D),
    );
  }

  @override
  bool shouldRepaint(_XpRingPainter o) => o.v != v;
}

class _Spawner extends StatelessWidget {
  const _Spawner({
    super.key,
    required this.game,
    required this.onTap,
    this.onLongPress,
    this.heldEnergy = 0,
  });
  final GameState game;
  final VoidCallback onTap;

  /// 날아오는 중인 에너지 (닿을 때 숫자가 오른다, D-159)
  final int heldEnergy;

  /// 길게 누르면 에너지 창 (상단 에너지 칸을 없애고 바구니로 옮김).
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final full = game.boardFull;
    final open = game.openBaskets;
    // 바구니가 여러 개면 좌우로 넘겨 바꾼다 (찻잎 바구니 · 별가루 병)
    void swipe(int dir) {
      if (open.length < 2) return;
      final i = open.indexOf(game.basket);
      game.selectBasket(open[(i + dir + open.length) % open.length]);
      sfx(Sfx.tap);
    }

    final icon = game.basket == 0
        ? Art.basket
        : Art.icon(Chains.basketIcon[game.basket]);
    final multi = open.length > 1;
    // 지금 바구니로는 못 만드는 부탁이 다른 바구니에 있으면 그쪽 화살표를 반짝인다
    int? wantDir;
    if (multi) {
      final cur = open.indexOf(game.basket);
      for (var i = 0; i < game.orders.length; i++) {
        final o = game.orders[i];
        if (game.canDeliver(i) || !game.orderGivesStars(o)) continue;
        final b = open.indexWhere((b) => Chains.baskets[b].contains(o.chain));
        if (b < 0 || b == cur) continue;
        final fwd = (b - cur + open.length) % open.length;
        wantDir = fwd <= open.length - fwd ? 1 : -1;
        break;
      }
    }
    Widget arrow(int dir) {
      final target = multi
          ? open[(open.indexOf(game.basket) + dir + open.length) % open.length]
          : 0;
      return _BasketArrow(
        dir: dir,
        icon: target == 0 ? Art.basket : Art.icon(Chains.basketIcon[target]),
        hot: wantDir == dir,
        onTap: () => swipe(dir),
      );
    }

    final ring = GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      onHorizontalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v.abs() > 120) swipe(v < 0 ? 1 : -1);
      },
      child: SizedBox(
        width: 70,
        height: 70,
        child: Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            SizedBox(
              width: 70,
              height: 70,
              child: CircularProgressIndicator(
                // 에너지 회복 진행 (가득이면 꽉 찬 고리)
                value: full || game.energy >= game.energyCap
                    ? 1
                    : (game.energyProgress / game.energyRegenSeconds).clamp(
                        0,
                        1,
                      ),
                strokeWidth: 6,
                backgroundColor: Colors.white70,
                color: full ? Colors.redAccent : Palette.primary,
              ),
            ),
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              padding: const EdgeInsets.all(5),
              // 글꼴 · 숫자 길이와 상관없이 원 안에 들어가게 줄여 맞춤
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ArtImage(icon, size: 26),
                    IconText(
                      full
                          ? tr('spawner.full')
                          : '[[energy]]${max(0, game.energy - heldEnergy)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                  ],
                ),
              ),
            ),
            // 충전식 바구니: 남은 횟수 (0이면 다음 충전까지 시간)
            if (Chains.basketCharges[game.basket] > 0)
              Positioned(
                top: -6,
                right: -10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: game.basketReady(game.basket)
                        ? const Color(0xFF5FA05A)
                        : const Color(0xFFB0A48C),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Text(
                    game.basketReady(game.basket)
                        ? tr('spawner.charges', {
                            'n': game.basketChargesLeft(game.basket),
                          })
                        : _shortLeft(game.basketNextIn(game.basket)),
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      height: 1.2,
                    ),
                  ),
                ),
              ),
            if (open.length > 1)
              Positioned(
                bottom: -8,
                child: Row(
                  children: [
                    for (final b in open)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: b == game.basket
                              ? Palette.primary
                              : Colors.black26,
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
    if (!multi) return ring;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [arrow(-1), ring, arrow(1)],
    );
  }
}

/// 바구니 옆 작은 화살표: 누르면 옆 바구니로. 다음 바구니 그림이 살짝 보이고,
/// 그 바구니가 필요한 부탁이 있으면 노랗게 통통 튄다.
class _BasketArrow extends StatefulWidget {
  const _BasketArrow({
    required this.dir,
    required this.icon,
    required this.hot,
    required this.onTap,
  });
  final int dir;
  final ArtRef icon;
  final bool hot;
  final VoidCallback onTap;

  @override
  State<_BasketArrow> createState() => _BasketArrowState();
}

class _BasketArrowState extends State<_BasketArrow>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );

  @override
  void initState() {
    super.initState();
    if (widget.hot) _c.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_BasketArrow old) {
    super.didUpdateWidget(old);
    if (widget.hot && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.hot && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final hot = widget.hot;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, child) => Transform.translate(
          offset: Offset(
            widget.dir * 4 * Curves.easeOut.transform(_c.value),
            0,
          ),
          child: child,
        ),
        child: SizedBox(
          width: 24,
          height: 70,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(
                opacity: hot ? 1 : 0.75,
                child: ArtImage(widget.icon, size: 18),
              ),
              if (Art.icon('chevron').available)
                Transform.flip(
                  flipX: widget.dir < 0,
                  child: ArtImage(Art.icon('chevron'), size: 24),
                )
              else
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: hot ? const Color(0xFFFFD45C) : Colors.white,
                    border: Border.all(
                      color: hot
                          ? const Color(0xFFB57A12)
                          : const Color(0x55000000),
                      width: 1.5,
                    ),
                  ),
                  child: Icon(
                    widget.dir < 0
                        ? Icons.chevron_left_rounded
                        : Icons.chevron_right_rounded,
                    size: 20,
                    color: hot
                        ? const Color(0xFF6B4300)
                        : const Color(0xFF5E5242),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 위쪽 줄용 짧은 남은 시간: 1분 이상은 '12분', 그 밑은 '40초'.
String _shortLeft(Duration d) => d.inMinutes >= 1
    ? tr('boost.minutes', {'n': d.inMinutes + (d.inSeconds % 60 > 0 ? 1 : 0)})
    : tr('boost.seconds', {'n': d.inSeconds});

/// 아래 줄 넓은 버튼: 아이콘 + 이름 + 한 줄 정보 (광고 · 부스트는 보라, 도구는 크림색).
class _BarTile extends StatelessWidget {
  const _BarTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.sub,
    this.badge = false,
    this.fill,
  });
  final String icon;
  final String label;
  final String? sub;
  final VoidCallback? onTap;
  final bool badge;

  /// 배경이 왼쪽부터 차오르는 정도 (0~1, null 이면 없음). 꾸미기: 다음 장식까지 모은 별 (D-148).
  final double? fill;

  @override
  Widget build(BuildContext context) {
    // 꿀색 버튼: 크림색 판 · 연두 배경과 구분되게 (전에는 판과 같은 크림색이라 버튼 같지 않았다)
    const colors = [Color(0xFFFFF1CC), Color(0xFFFFD98A)];
    const ink = Color(0xFF4A3A22);
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              sfx(Sfx.tap);
              onTap!();
            },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            // 칸 폭을 꽉 채운다 (두 줄로 바꾼 뒤 글자 폭만큼 줄어 빨간 점이 떠 있던 것)
            width: double.infinity,
            height: 62,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: colors,
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFF5A3A1E), width: 2.5),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 4,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            // 좁은 폰에서는 그림을 줄여 글자 자리를 남긴다 (D-139)
            // 아주 좁은 폰(320dp)에서는 둘째 줄을 빼고 그림을 줄여 이름을 읽을 수 있게
            child: ClipRRect(
              borderRadius: BorderRadius.circular(15.5),
              child: Stack(
                children: [
                  // 차오름은 테두리 안쪽에만 (D-148). 다 차면 금빛 (D-189)
                  if (fill != null)
                    Positioned.fill(
                      child: FractionallySizedBox(
                        alignment: Alignment.centerLeft,
                        widthFactor: fill,
                        child: ColoredBox(
                          color: fill! >= 1
                              ? const Color(0x80FFC93C)
                              : const Color(0x4D80C95A),
                        ),
                      ),
                    ),
                  // 아래 얇은 막대: 다음 장식까지 얼마나 모였는지 한눈에 (D-189)
                  if (fill != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      height: 5,
                      child: ColoredBox(
                        color: const Color(0x22000000),
                        child: FractionallySizedBox(
                          alignment: Alignment.centerLeft,
                          widthFactor: fill,
                          child: const ColoredBox(color: Color(0xFFE0A21C)),
                        ),
                      ),
                    ),
                  // Stack 안에서 칸 전체를 차지해야 좌우 가운데가 맞는다 (전에는 왼쪽에 붙었다)
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      // 윗줄: 그림 + 이름, 아랫줄: 별 가격 · 상점 안내. 두 줄 묶음을 위아래 · 좌우 한가운데로 (D-161)
                      child: LayoutBuilder(
                        builder: (context, c) => Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  ArtImage(
                                    Art.icon(icon),
                                    size: c.maxWidth < 110 ? 22 : 28,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    label,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      height: 1.0,
                                      color: ink,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            // 둘째 줄은 아주 좁을 때만 뺀다 (D-147)
                            if (sub != null && c.maxWidth >= 76) ...[
                              const SizedBox(height: 3),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: IconText(
                                  sub!,
                                  iconScale: 1.0,
                                  style: TextStyle(
                                    fontSize: 13,
                                    height: 1.0,
                                    color: ink.withValues(alpha: 0.8),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (badge) const Positioned(right: -6, top: -6, child: RedDot()),
        ],
      ),
    );
  }
}

/// 정원 위 작은 둥근 버튼 (코인 주머니 등). [ad] 면 광고 표시.
/// 구역 이름표 안의 작은 화살표.
class _PillArrow extends StatelessWidget {
  const _PillArrow({
    required this.left,
    required this.enabled,
    required this.onTap,
    this.dot = false,
  });
  final bool left;
  final bool enabled;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: enabled
        ? () {
            sfx(Sfx.tap);
            onTap();
          }
        // 끝 정원의 흐린 화살표: 뒤의 이름표가 대신 눌려 크게 보기가 열리지 않게 받아 둔다
        : () {},
    child: Padding(
      padding: EdgeInsets.fromLTRB(left ? 10 : 12, 9, left ? 12 : 10, 9),
      child: Opacity(
        opacity: enabled ? 1 : 0.3,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            ArtImage(Art.icon(left ? 'arrow_left' : 'arrow_right'), size: 26),
            if (dot) const Positioned(right: -5, top: -6, child: RedDot()),
          ],
        ),
      ),
    ),
  );
}

/// 오른쪽 아래 칸을 담는 틀: 따로 시계를 두지 않고 게임 틱(1초 알림)에 얹는다.
/// 8초 박자 · 보이는 내용(sig)이 바뀔 때만 다시 그린다 (D-164).
class _OfferSlotHost extends StatefulWidget {
  const _OfferSlotHost({required this.game, required this.build});
  final GameState game;
  final (Widget?, String) Function(int beat) build;

  @override
  State<_OfferSlotHost> createState() => _OfferSlotHostState();
}

class _OfferSlotHostState extends State<_OfferSlotHost> {
  static int _beatNow() => DateTime.now().millisecondsSinceEpoch ~/ 8000;
  int _beat = _beatNow();
  String _sig = '';

  @override
  void initState() {
    super.initState();
    widget.game.addListener(_onGame);
  }

  @override
  void dispose() {
    widget.game.removeListener(_onGame);
    super.dispose();
  }

  int _sec = 0;

  void _onGame() {
    // 게임 틱은 0.1초마다 알린다: 1초에 한 번만 살핀다
    final sec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    if (sec == _sec) return;
    _sec = sec;
    final beat = _beatNow();
    final sig = widget.build(beat).$2;
    if (beat != _beat || sig != _sig) setState(() => _beat = beat);
  }

  @override
  Widget build(BuildContext context) {
    final (w, sig) = widget.build(_beat);
    _sig = sig;
    return w ?? const SizedBox.shrink();
  }
}

/// 남은 시간 '23:05' (시:분, 언어와 상관없는 숫자 시계).
/// 이틀 넘게 남으면 '6일' 로 (D-323: '168:00' 은 읽을 수 없었다).
String _clock(Duration d) {
  if (d.inHours >= 48) return tr('unit.day', {'n': d.inHours ~/ 24});
  // 분 단위 (남은 초는 올림): 1분에 한 번만 바뀐다
  final m = (d.inSeconds + 59) ~/ 60;
  return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}';
}

/// 정원 오른쪽 아래 작은 칸 (D-164): 둥근 그림 + 아래 작은 글(남은 시간 · 저금통 양 · 코인).
/// [fill] 이 있으면 글 뒤에 차오르는 막대, [mark] 는 깰 수 있는 선.
class _OfferSlot extends StatefulWidget {
  const _OfferSlot({
    super.key,
    required this.art,
    required this.caption,
    required this.onTap,
    required this.beat,
    this.fill,
    this.mark,
    this.hot = false,
    this.dot = false,
    this.ad = false,
    this.track = '',
  });
  final ArtRef art;
  final String caption;

  /// 측정 이름 (D-245): 정원 아래 순회 칸 중 무엇을 눌렀는지.
  final String track;

  /// 8초 박자: 바뀔 때마다 한 번 통통 흔들린다.
  final int beat;
  final VoidCallback onTap;
  final double? fill;
  final double? mark;
  final bool hot;
  final bool dot;
  final bool ad;

  @override
  State<_OfferSlot> createState() => _OfferSlotState();
}

/// 시선 끌기: 8초 박자마다 한 번(0.7초) 살짝 튀어 오르며 좌우로 흔들린다. 그 사이엔 멈춰 있다.
class _OfferSlotState extends State<_OfferSlot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  );

  @override
  void didUpdateWidget(_OfferSlot old) {
    super.didUpdateWidget(old);
    if (widget.beat != old.beat) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final art = widget.art;
    final caption = widget.caption;
    final onTap = widget.onTap;
    final fill = widget.fill;
    final mark = widget.mark;
    final hot = widget.hot;
    final dot = widget.dot;
    final ad = widget.ad;
    final edge = hot ? const Color(0xFFD9A21E) : const Color(0xFF7A5230);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.tap);
        if (widget.track.isNotEmpty) {
          Analytics.instance.log('slot_tap', {'kind': widget.track});
        }
        onTap();
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 빨간 점 · 광고 표시는 동그라미에 붙인다 (D-313: 아래 글 캡슐이 넓으면 칸 오른쪽 위에 떨어져 보였다)
              Stack(
                clipBehavior: Clip.none,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: hot
                          ? const Color(0xFFFFF3C4)
                          : Colors.white.withValues(alpha: 0.94),
                      shape: BoxShape.circle,
                      border: Border.all(color: edge, width: 2),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x33000000),
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: AnimatedBuilder(
                      animation: _c,
                      builder: (context, child) {
                        final t = _c.value;
                        final hop = sin(t * pi);
                        final wob = sin(t * pi * 4) * (1 - t);
                        return Transform.translate(
                          offset: Offset(0, -5 * hop),
                          child: Transform.rotate(
                            angle: 0.16 * wob,
                            child: Transform.scale(
                              scale: 1 + 0.08 * hop,
                              child: child,
                            ),
                          ),
                        );
                      },
                      child: ArtImage(art, size: 36),
                    ),
                  ),
                  if (ad)
                    Positioned(
                      right: -5,
                      top: -4,
                      child: ArtImage(Art.icon('ad'), size: 18),
                    ),
                  if (dot)
                    const Positioned(right: -5, top: -3, child: RedDot()),
                ],
              ),
              Transform.translate(
                offset: const Offset(0, -6),
                child: Container(
                  constraints: const BoxConstraints(minWidth: 54),
                  height: 18,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF0),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: edge, width: 1.5),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(7.5),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        if (fill != null)
                          Positioned.fill(
                            child: FractionallySizedBox(
                              alignment: Alignment.centerLeft,
                              widthFactor: fill.clamp(0.0, 1.0),
                              child: ColoredBox(
                                color: (mark != null && fill >= mark)
                                    ? const Color(0xFF7FD0F5)
                                    : const Color(0xFFBFE6F7),
                              ),
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: IconText(
                            caption,
                            iconScale: 1.0,
                            style: const TextStyle(
                              fontSize: 11.5,
                              height: 1,
                              color: Color(0xFF4A3A22),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({required this.label, required this.onTap, this.icon});
  final String label;
  final IconData? icon;
  final VoidCallback onTap;

  /// 보이는 동그라미 둘레의 누르는 자리.
  static const double pad = 5;

  @override
  Widget build(BuildContext context) {
    if (label == 'expand' && Art.icon('expand').available) {
      return GestureDetector(
        onTap: () {
          sfx(Sfx.tap);
          onTap();
        },
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.all(pad),
          child: ArtImage(Art.icon('expand'), size: 38),
        ),
      );
    }
    return _plain();
  }

  Widget _plain() => GestureDetector(
    onTap: () {
      sfx(Sfx.tap);
      onTap();
    },
    child: Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFF7A5230), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: icon != null
          ? Icon(icon, size: 20, color: const Color(0xFF7A5230))
          : ArtImage(Art.icon(label), size: 20),
    ),
  );
}

/// HUD 자원 캡슐: 아이콘 + 값 (+ 작은 보조 줄, + 버튼).
class _Pill extends StatelessWidget {
  const _Pill({
    super.key,
    required this.icon,
    required this.text,
    this.sub,
    this.plus = false,
    this.onTap,
    this.compact = false,
  });
  final ArtRef icon;
  final String text;
  final String? sub;
  final bool plus;
  final VoidCallback? onTap;

  /// 좁은 폰: 안쪽 여백 · 그림을 줄인다 (D-246).
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 40,
        padding: compact
            ? const EdgeInsets.fromLTRB(3, 3, 8, 3)
            : const EdgeInsets.fromLTRB(5, 3, 12, 3),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.95),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF7A5230), width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ArtImage(icon, size: compact ? 24 : 28),
            SizedBox(width: compact ? 2 : 3),
            Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: TextStyle(
                    fontSize: sub == null ? 19 : 17,
                    height: 1.05,
                    color: Palette.text,
                  ),
                ),
                if (sub != null)
                  IconText(
                    sub!,
                    style: const TextStyle(
                      fontSize: 10.5,
                      height: 1.0,
                      color: Colors.black54,
                    ),
                  ),
              ],
            ),
            if (plus) ...[
              const SizedBox(width: 4),
              if (Art.icon('plus').available)
                ArtImage(Art.icon('plus'), size: 22)
              else
                Container(
                  width: 20,
                  height: 20,
                  decoration: const BoxDecoration(
                    color: Palette.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: Colors.white,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}

/// HUD 오른쪽 둥근 아이콘 버튼.
class _IconButton extends StatelessWidget {
  const _IconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.badge = 0,
    this.fallback,
    this.dim = 42,
  });
  final String icon;
  final IconData? fallback;
  final VoidCallback onTap;
  final double dim;

  /// 0 = 없음, -1 = 점만, 양수 = 숫자.
  final int badge;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: dim,
          height: dim,
          alignment: Alignment.center,
          decoration: FrameBox.decorationFor(
            'tile',
            BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFF7A5230), width: 2),
            ),
            corner: 14,
          ),
          child: Art.icon(icon).available || fallback == null
              ? ArtImage(Art.icon(icon), size: dim * 0.62)
              : Icon(
                  fallback,
                  size: dim * 0.62,
                  color: const Color(0xFF7A5230),
                ),
        ),
        if (badge != 0)
          Positioned(
            right: -7,
            top: -7,
            child: RedDot(count: badge > 0 ? badge : null),
          ),
      ],
    ),
  );
}

class _Toast {
  final int id;
  final String text;
  bool again = false;

  /// 누르면 갈 곳 (쪽지 도착 → 그 쪽지). 없으면 누름이 통과한다.
  final VoidCallback? onTap;
  _Toast(this.id, this.text, {this.onTap});
}

class _ToastView extends StatelessWidget {
  const _ToastView({required this.text, this.tappable = false});
  final String text;
  final bool tappable;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 250),
      builder: (_, v, child) => Opacity(
        opacity: v,
        child: Transform.translate(
          offset: Offset(0, (1 - v) * -12),
          child: child,
        ),
      ),
      // 크림색 말풍선 카드 (게임 창과 같은 갈색 테두리), 한 줄로 줄여 맞춤
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
        constraints: const BoxConstraints(maxWidth: 340),
        decoration: BoxDecoration(
          color: const Color(0xF7FFF8EA),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF7A5230), width: 2.5),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 8,
              offset: Offset(0, 3),
            ),
          ],
        ),
        // 알림은 한 줄 (문구를 짧게 쓴다: 한국어 약 20자 안). 넘치면 조금만 줄인다
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconText(
                text,
                maxLines: 1,
                textAlign: TextAlign.center,
                iconScale: 1.15,
                style: const TextStyle(color: Color(0xFF3A2E22), fontSize: 16),
              ),
              // 누를 수 있는 알림은 화살표로 알린다
              if (tappable)
                const Padding(
                  padding: EdgeInsets.only(left: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF7A5230),
                    size: 22,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 새 정원이 열렸을 때 (D-085 → D-276 → D-359): 흐릿하던 그림이 또렷해지는 공개 창,
/// 새 바구니가 있으면 그 뒤에 바구니 장.
Future<void> showNewAreaDialog(
  BuildContext context,
  GameState game,
  int area, {
  bool again = false,
}) async {
  final def = Garden.areaAt(area);
  final fresh = [
    for (final d in def.decor)
      if (d.bringsFriend != null && !game.friends.contains(d.bringsFriend))
        d.bringsFriend!,
  ].take(2).toList();
  // 새 친구가 하나면 그 친구만 가운데에, 없으면 아끼는 친구 둘이 함께 본다
  final cast = fresh.isEmpty
      ? ([
              ...game.friends,
            ]..sort((a, b) => game.friendBond(b).compareTo(game.friendBond(a))))
            .take(2)
      : fresh;
  final baskets = game.takeNewBaskets();
  await popDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xAA1E1A14),
    builder: (_) => AreaReveal(
      def: def,
      cast: [for (final f in cast) (f, game.outfitOf(f))],
      more: baskets.isNotEmpty,
      again: again,
    ),
  );
  if (baskets.isNotEmpty && context.mounted) {
    await _showBaskets(context, baskets);
  }
}

/// 이벤트 정원 공개 (D-464): 다른 정원과 같은 장면. 그달의 친구가 맞이하고, 끝나는 날을 알려 준다.
Future<void> showEventReveal(
  BuildContext context,
  GameState game,
  EventDef ev,
  EventGardenDef g,
) => popDialog<void>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA1E1A14),
  builder: (_) => AreaReveal(
    def: g.area,
    cast: [(ev.friend, ev.outfit)],
    note: tr('notice.endsOn', {
      'm': ev.month,
      'd': DateTime(ev.year, ev.month + 1, 0).day,
    }),
    extra: EventPerks(ev),
  ),
);

/// 레벨이 올라 바구니만 새로 열렸을 때 (구역은 이미 열려 있던 경우).
Future<void> showNewBasketDialog(BuildContext context, List<int> baskets) {
  sfx(Sfx.levelup);
  return _showBaskets(context, baskets);
}

Future<void> _showBaskets(BuildContext context, List<int> baskets) =>
    popDialog<void>(
      context: context,
      builder: (ctx) => _PagedDialog(
        title: tr('basket.newTitle'),
        heroes: [
          for (final b in baskets)
            ArtImage(Art.icon(Chains.basketIcon[b]), size: 100),
        ],
        pages: [for (final b in baskets) _basketPage(b)],
      ),
    );

class _PagedDialog extends StatefulWidget {
  const _PagedDialog({
    required this.title,
    required this.heroes,
    required this.pages,
  });
  final String title;

  /// 무대에 서는 그림 (쪽마다 하나).
  final List<Widget> heroes;
  final List<Widget> pages;

  @override
  State<_PagedDialog> createState() => _PagedDialogState();
}

class _PagedDialogState extends State<_PagedDialog> {
  int _i = 0;

  @override
  Widget build(BuildContext context) {
    final last = _i == widget.pages.length - 1;
    return GameDialog(
      bg: 'orchard',
      banner: 'gold',
      stage: widget.heroes[_i],
      title: IconText(widget.title, textAlign: TextAlign.center),
      onClose: () => Navigator.pop(context),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 260),
            transitionBuilder: (child, a) => FadeTransition(
              opacity: a,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0.15, 0),
                  end: Offset.zero,
                ).animate(a),
                child: child,
              ),
            ),
            child: KeyedSubtree(key: ValueKey(_i), child: widget.pages[_i]),
          ),
          if (widget.pages.length > 1) ...[
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var k = 0; k < widget.pages.length; k++)
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 200),
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    width: k == _i ? 18 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: k == _i
                          ? Palette.primary
                          : const Color(0xFFD9CBB0),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
            ),
            last ? 'button_gold' : 'button_green',
          ),
          onPressed: () {
            sfx(Sfx.tap);
            if (last) {
              Navigator.pop(context);
            } else {
              setState(() => _i++);
            }
          },
          child: IconText(
            tr(last ? 'area.newGo' : 'area.next'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    );
  }
}

const _ink = Color(0xFF5E4B36);

Widget _pageTitle(String s) => Padding(
  padding: const EdgeInsets.only(bottom: 8),
  child: IconText(
    s,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 24, color: Color(0xFF5C402C)),
  ),
);

/// ③ 새 바구니: 바구니 그림 + 나오는 아이템 1~4단계.
Widget _basketPage(int b) {
  // 합친 바구니 (D-178): 앞의 두 바구니가 하나로 합쳐졌다고 알려 준다
  final merged = Chains.basketMerges[b]?.$1;
  final chains = Chains.baskets[b];
  final steps = chains.length > 1 ? 2 : 4;
  return Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      _pageTitle(
        tr(merged != null ? 'basket.mergedName' : 'basket.newName', {
          'name': tr('basket.$b'),
        }),
      ),
      if (merged != null)
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (i, p) in merged.indexed) ...[
              if (i > 0)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4),
                  child: Icon(Icons.add_rounded, size: 20, color: _ink),
                ),
              // 떡은 따로 담는 바구니가 없어 떡 그림으로 (D-440)
              ArtImage(
                p == 5
                    ? Art.item(Chain.mochi, 8)
                    : Art.icon(Chains.basketIcon[p]),
                size: 44,
              ),
            ],
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 20,
                color: Color(0xFFB89A6E),
              ),
            ),
            ArtImage(Art.icon(Chains.basketIcon[b]), size: 44),
          ],
        )
      else
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final (ci, c) in chains.indexed) ...[
              if (ci > 0) const SizedBox(width: 10),
              for (var lv = 1; lv <= steps; lv++) ...[
                ArtImage(Art.item(c, lv), size: 40),
                if (lv < steps)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 1),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: Color(0xFFB89A6E),
                    ),
                  ),
              ],
            ],
          ],
        ),
      const SizedBox(height: 8),
      IconText(
        merged != null
            ? tr('basket.mergedNote', {
                'a': tr('basket.${merged.first}'),
                'b': tr('basket.${merged.last}'),
                'chain': chains.map(chainName).join(' · '),
              })
            : tr('basket.newNote', {
                'chain': chains.map(chainName).join(' · '),
              }),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 15, color: _ink),
      ),
    ],
  );
}

class _Flight {
  _Flight(this.id, this.art, this.from, this.to, this.size);
  final int id;
  final ArtRef art;
  final Offset from, to;
  final double size;
}

/// 에너지 절약 부스트가 터질 때 바구니 위에 뜨는 '무료!' (D-246). 행운 글자와 같은 말씨.
class _FreePop extends StatelessWidget {
  const _FreePop();

  @override
  Widget build(BuildContext context) {
    const edge = Color(0xFF3D8B2F);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          tr('boost.freePop'),
          softWrap: false,
          style: const TextStyle(
            fontSize: 20,
            color: Colors.white,
            shadows: [
              Shadow(color: edge, offset: Offset(1.5, 0)),
              Shadow(color: edge, offset: Offset(-1.5, 0)),
              Shadow(color: edge, offset: Offset(0, 1.5)),
              Shadow(color: edge, offset: Offset(0, -1.5)),
            ],
          ),
        ),
        const SizedBox(width: 2),
        ArtImage(Art.icon('energy'), size: 24),
      ],
    );
  }
}

/// 부스트 끝 카드 (D-246): 그림 · '○○ 끝!' · 얻은 몫 · [광고 n분 더].
class _BoostEndCard extends StatelessWidget {
  const _BoostEndCard({
    required this.kind,
    required this.line,
    required this.adLabel,
    required this.adFree,
    required this.onAd,
  });
  final BoostKind kind;
  final String line;
  final String adLabel;
  final bool adFree;
  final VoidCallback? onAd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFAF0),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          ArtImage(Art.icon(boostIcon(kind)), size: 40),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FitLine(
                  tr('boost.end', {'name': tr('boost.${kind.name}')}),
                  style: const TextStyle(fontSize: 16, color: Palette.text),
                ),
                FitLine(
                  line,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF7A6A4A),
                  ),
                ),
              ],
            ),
          ),
          if (onAd != null) ...[
            const SizedBox(width: 6),
            FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                'button_purple',
              ),
              onPressed: onAd,
              child: IconText(
                adFree ? adLabel : '[[ad]] $adLabel',
                style: const TextStyle(fontSize: 15),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 코인 2배 딱지 (D-246).
class _X2Tag extends StatelessWidget {
  const _X2Tag();

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 5),
    decoration: BoxDecoration(
      color: const Color(0xFFFF8A3D),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.white, width: 1.5),
    ),
    child: const Text(
      'x2',
      style: TextStyle(
        fontSize: 13,
        height: 1.2,
        color: Colors.white,
        fontFamily: 'Jua',
      ),
    ),
  );
}

/// 레벨업 창의 새 기능 한 줄: 그림 + 이름 + 쉬운 설명 (D-323).
/// 레벨업 창에서 소개하는 것의 이름 (그림 표시 없이).
String _introName(String id) =>
    (id.startsWith('area:')
            ? areaName(_introArea(id))
            : tr(id == 'market' ? 'tipTitle.market' : 'feature.$id'))
        .replaceAll(RegExp(r'\[\[[^\]]*\]\]\s*'), '');

/// 'area:2' → 그 정원 (D-342).
AreaDef _introArea(String id) => Garden.areaAt(int.parse(id.substring(5)));

class _UnlockRow extends StatelessWidget {
  const _UnlockRow({required this.id});
  final String id;

  ArtRef get _art => switch (id) {
    _ when id.startsWith('area:') => Art.areaIcon(_introArea(id)),
    'upgrades' => Art.icon('upgrade'),
    'boost' => Art.icon('boost'),
    'market' => Art.icon('shop'),
    'autoMerge' => Art.icon('auto'),
    'visitor' => Art.visitor(),
    'offlineCap' => Art.icon('moon'),
    'autoSpawn' => Art.icon('basket'),
    _ => Art.icon('quality'),
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D6),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFF2B33D), width: 2),
    ),
    child: Row(
      children: [
        ArtImage(_art, size: 44),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconText(
                _introName(id),
                style: const TextStyle(fontSize: 16, color: Color(0xFF3A2E22)),
              ),
              const SizedBox(height: 2),
              IconText(
                id.startsWith('area:')
                    ? tr('feature.area.desc', {
                        'prev': areaName(
                          Garden.areaAt(int.parse(id.substring(5)) - 1),
                        ),
                      })
                    : tr(id == 'market' ? 'tip.market' : 'feature.$id.desc'),
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.3,
                  color: Color(0xFF5A4A36),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

/// 에너지를 채우는 길 하나 (D-405): 얼마나 차는지 → 값 버튼 → 한 줄. 카드 어디를 눌러도 된다.
class _EnergyWay extends StatelessWidget {
  const _EnergyWay({
    required this.n,
    required this.price,
    required this.note,
    required this.frame,
    required this.onTap,
    this.snug = false,
  });
  final int n;
  final String price, note, frame;

  /// 낮은 화면: 그림과 숫자를 한 줄로.
  final bool snug;

  Widget get _gain => SizedBox(
    height: 30,
    child: Text(
      '+$n',
      maxLines: 1,
      style: const TextStyle(
        fontSize: 23,
        height: 1.3,
        color: Color(0xFF3E8E4E),
      ),
    ),
  );
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => GestureDetector(
    excludeFromSemantics: true,
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0D9A0), width: 1.5),
      ),
      child: Column(
        children: [
          if (snug)
            // 큰 글씨 설정에서도 카드 밖으로 나가지 않게
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ArtImage(Art.icon('energy'), size: 34),
                  const SizedBox(width: 4),
                  _gain,
                ],
              ),
            )
          else ...[
            ArtImage(Art.icon('energy'), size: 46),
            _gain,
          ],
          const SizedBox(height: 6),
          SizedBox(
            width: double.infinity,
            height: 46,
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(60, 46),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                frame,
              ),
              onPressed: onTap,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: IconText(
                  price,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 17, color: Colors.white),
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 18,
            child: FitLine.oneLine(
              note,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A6A3A)),
            ),
          ),
        ],
      ),
    ),
  );
}

/// 정원 창이 보여 주는 높이 (1 = 맨 아래). [focus] 가 바뀌면 부드럽게 옮긴다.
/// [scope] (보는 정원 · 화면 크기)가 바뀌면 움직이던 것도 멈추고 첫 프레임부터 새 자리에 둔다.
class _GardenFocus extends StatefulWidget {
  const _GardenFocus({
    required this.focus,
    required this.scope,
    required this.builder,
  });
  final double focus;
  final Object scope;
  final Widget Function(double focus) builder;

  @override
  State<_GardenFocus> createState() => _GardenFocusState();
}

class _GardenFocusState extends State<_GardenFocus>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    value: widget.focus,
  );

  @override
  void didUpdateWidget(_GardenFocus old) {
    super.didUpdateWidget(old);
    if (old.scope != widget.scope) {
      _c.value = widget.focus;
    } else if (old.focus != widget.focus) {
      _c.animateTo(
        widget.focus,
        duration: const Duration(milliseconds: 360),
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => widget.builder(_c.value),
  );
}
