import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import 'widgets/top_toast.dart';
import 'widgets/why_tap.dart';
import 'field_ui.dart';

import '../art/art.dart';
import '../game/beds.dart';
import '../game/config.dart';
import '../game/dress.dart';
import 'dress_ui.dart' show dressNeedText;
import '../game/econ.dart';
import '../game/event_garden.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/pass_lamp.dart';
import '../game/photo_cards.dart';
import '../game/tuning.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import '../services/analytics_service.dart';
import '../services/billing_service.dart';
import '../services/feedback_service.dart';
import '../services/notify_service.dart';
import 'cards_ui.dart';
import 'event_garden_ui.dart';
import 'bundle_ui.dart';
import 'widgets/deal_ui.dart';
import '../game/deal.dart';
import 'outfit_shop_ui.dart';
import 'explain_ui.dart';
import 'renew_ui.dart';
import 'garden/bed_ring.dart';
import 'garden/garden_scene.dart';
import 'meta_ui.dart' show showCheckInSheet;
import 'theme.dart';
import 'widgets/offer_parts.dart';
import 'widgets/round_frame.dart';
import 'widgets/frame_box.dart';
import 'widgets/adaptive_row.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/reward_popup.dart';
import 'widgets/wear_pop.dart';
import 'widgets/sprout_scrollbar.dart';
import 'widgets/rest_behind.dart';
import '../services/prompt_service.dart';
import '../services/update_service.dart';
import 'widgets/settings_kit.dart';
import 'photo_studio.dart' show PhotoStudioBanner;
import 'tutorial.dart' show IdleHand;

/// 게임 공통 아래 시트 (패널 프레임, 언어 · 상태가 바뀌면 다시 그림).
Future<void> showGameSheet(
  BuildContext context,
  Listenable listen,
  Widget Function() build,
) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true, // 상태표시줄 · 아래 내비게이션 바를 피한다
    // 패널 프레임이 있으면 시트 배경을 투명하게 하고 SheetFrame 이 프레임을 그린다
    backgroundColor: Art.frame('panel').available
        ? Colors.transparent
        : Palette.board,
    // 창이 올라오는 동안에는 다 그려 둔 창을 옮기기만 (D-403)
    builder: (_) => RepaintBoundary(
      child: RestBehind(
        child: SheetRebuilder(listen: listen, build: build),
      ),
    ),
  );
}

/// 창 다시 그리기 (D-157): 게임 틱마다 창 전체를 다시 그리면 스크롤이 끊긴다.
/// 틱 알림(1초에 한 번)은 스크롤하는 동안 멈췄다가 끝나면 한 번. 구매 같은 다른 알림은 바로.
/// 스크롤하는 동안에는 저절로 일어난 합치기 같은 알림도 미룬다 (D-403: 상점처럼 여러 개를 묶어 듣는 창은
/// 틱인지 알 수 없어 1초에 열 번 다시 그렸다).
class SheetRebuilder extends StatefulWidget {
  const SheetRebuilder({super.key, required this.listen, required this.build});
  final Listenable listen;
  final Widget Function() build;

  @override
  State<SheetRebuilder> createState() => _SheetRebuilderState();
}

class _SheetRebuilderState extends State<SheetRebuilder> {
  late final Listenable _all = Listenable.merge([widget.listen, L10n.instance]);
  bool _dirty = false;
  int _scrolling = 0;

  /// 마지막으로 움직인 때: 끝 신호 없이 사라진 스크롤 때문에 창이 굳지 않게.
  final _moved = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _all.addListener(_changed);
    _rest = RestBehind.maybeOf(context)?..awake.addListener(_awake);
  }

  @override
  void dispose() {
    _all.removeListener(_changed);
    _rest?.awake.removeListener(_awake);
    _pulled.dispose();
    super.dispose();
  }

  /// 위에 다른 창이 떠 있는 동안 미룬 것 (D-453): 시간만 흐른 알림은 앞으로 나올 때, 꽃가루 때문에 미룬
  /// 진짜 변화는 꽃가루가 지면.
  RestBehindState? _rest;
  bool _due = false;

  void _awake() {
    if (_due || (_dirty && !_rest!.covered)) _rebuild();
  }

  void _changed() {
    if (_rest?.resting ?? false) {
      _dirty = true;
      if (!GameState.ticking) _due = true;
      return;
    }
    if (_scrolling > 0 && _moved.elapsedMilliseconds < 400) {
      _dirty = true;
      return;
    }
    _rebuild();
  }

  void _rebuild() {
    if (!mounted) return;
    _dirty = _due = false;
    setState(() {});
  }

  /// 맨 위에서 더 끌어내린 거리 (D-211). 알림창처럼 크게 끌어내리면 창을 닫는다.
  /// 보통 스크롤(맨 위가 아닐 때 · 작게 당김)은 그대로 스크롤만 한다.
  final _pulled = ValueNotifier<double>(0);
  double get _pull => _pulled.value;
  static const double closePull = 120;

  bool _onScroll(ScrollNotification n) {
    _moved.reset();
    if (n is ScrollStartNotification) {
      _scrolling++;
    } else if (n is ScrollEndNotification) {
      _scrolling = max(0, _scrolling - 1);
      if (_scrolling == 0 && _dirty) _rebuild();
      if (_pull > 0) {
        final close = _pull >= closePull;
        _pulled.value = 0;
        if (close && mounted) Navigator.of(context).maybePop();
      }
    } else if (n.metrics.axis == Axis.vertical) {
      // 손가락으로 맨 위에서 아래로 더 당길 때만 (튕김 · 관성은 빼고)
      if (n is OverscrollNotification &&
          n.dragDetails != null &&
          n.overscroll < 0) {
        _pulled.value += -n.overscroll;
      } else if (n is ScrollUpdateNotification &&
          n.dragDetails != null &&
          n.metrics.pixels < n.metrics.minScrollExtent) {
        // 튕기는 스크롤(iOS 식): 맨 위보다 내려간 만큼
        _pulled.value = n.metrics.minScrollExtent - n.metrics.pixels;
      } else if (n is ScrollUpdateNotification &&
          _pull > 0 &&
          (n.scrollDelta ?? 0) > 0) {
        _pulled.value = max(0, _pull - n.scrollDelta!);
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        // 당긴 만큼 창이 조금 따라 내려와 '닫힌다'는 느낌을 준다
        child: ValueListenableBuilder(
          valueListenable: _pulled,
          builder: (_, pull, child) => Transform.translate(
            offset: Offset(0, min(pull, closePull * 1.5) * 0.5),
            child: child,
          ),
          child: widget.build(),
        ),
      );
}

// ---------------------------------------------------------------- 강화

/// 이미 열렸거나 곧(두 레벨 안에) 열리는 강화만 보여 준다 (D-323: 레벨 2 에 잠긴 줄이 절반이었다).
bool _soon(GameState game, UpgradeType t) =>
    game.lv(t) > 0 || game.upgradeLevelNeeded(t) <= game.level + 2;

/// 아직 바구니가 없는 사슬은 바로 다음 것 하나만, 두 번째 구역쯤부터.
bool _chainShown(GameState game, Chain c) {
  final t = Upgrades.powerOf(c);
  if (game.upgradeHidden(t)) return false;
  if (!game.upgradeBasketLocked(t)) return _soon(game, t);
  if (game.currentArea < 1 && game.level < 5) return false;
  return c ==
      Chain.values.firstWhere(
        (x) =>
            !game.upgradeHidden(Upgrades.powerOf(x)) &&
            game.upgradeBasketLocked(Upgrades.powerOf(x)),
      );
}

Future<void> showUpgradesSheet(
  BuildContext context,
  GameState game, {
  VoidCallback? onRenew,
  UpgradeType? focus, // 새로 연 기능 안내: 그 줄까지 내려가 테두리로 강조 (D-060)
  GlobalKey? buyKey, // 첫 강화 안내가 가리킬 버튼 (D-327)
}) {
  final focusKey = GlobalKey();
  if (focus != null) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 350), () {
        final c = focusKey.currentContext;
        if (c != null && c.mounted) {
          Scrollable.ensureVisible(
            c,
            alignment: 0.35,
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }
  return _upgradesSheet(context, game, onRenew, focus, focusKey, buyKey);
}

Future<void> _upgradesSheet(
  BuildContext context,
  GameState game,
  VoidCallback? onRenew,
  UpgradeType? focus,
  GlobalKey focusKey,
  GlobalKey? guideKey,
) => showGameSheet(context, game, () {
  final buyKey = guideKey ?? _idleBuyKey;
  // 이 화면의 모든 비용은 같은 단위로 (가장 큰 값 기준)
  final unit = UnitFmt.of([
    for (final u in Upgrades.all)
      if (!game.upgradeMaxed(u.type) && !game.upgradeHidden(u.type))
        game.upgradeCost(u.type),
    for (final f in Friends.all)
      if (game.friends.contains(f.id) &&
          game.friendLevel(f.id) < Friends.maxAffection)
        game.friendLevelCost(f.id),
  ]);
  // 첫 정원에서 멈춰 있으면 꽃 강화 버튼을 짚는다 (따라 하기 중에는 그쪽 안내가 있다)
  return IdleHand(
    target: () =>
        guideKey == null &&
            focus == UpgradeType.flowerPower &&
            game.hintsOn &&
            game.canBuyUpgrade(UpgradeType.flowerPower)
        ? (buyKey, game.inFirstYard ? 4 : 10, 'guide.upBuy')
        : null,
    child: SheetFrame(
      title: tr('upgrade.title'),
      wallet: ['[[coin]]${fmt(game.coins)}'],
      eager: focus != null || guideKey != null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (onRenew != null && RenewCard.visible(game))
            RenewCard(game: game, onOpen: onRenew),
          if (game.perkLv(SeedPerk.autoBuy) > 0) _HelperCard(game: game),
          // 강화 카드 (D-182): 바구니 등급 · 사슬 카드 · 안 연 사슬 · 편의 타일
          _BasketTierCard(
            key: focus == UpgradeType.basketTier ? focusKey : null,
            game: game,
            unit: unit,
            focused: focus == UpgradeType.basketTier,
          ),
          for (final c in Chain.values)
            if (_chainShown(game, c))
              if (game.lv(Upgrades.powerOf(c)) == 0 &&
                  Upgrades.of(Upgrades.powerOf(c)).unlockCost > 0)
                _ClosedChainRow(
                  key: focus == Upgrades.powerOf(c) ? focusKey : null,
                  game: game,
                  chain: c,
                  unit: unit,
                  focused: focus == Upgrades.powerOf(c),
                )
              else
                _ChainCard(
                  key:
                      focus == Upgrades.powerOf(c) ||
                          focus == Upgrades.sparkOf(c)
                      ? focusKey
                      : null,
                  game: game,
                  chain: c,
                  unit: unit,
                  focus: focus,
                  buyKey: focus == Upgrades.powerOf(c) ? buyKey : null,
                ),
          const SizedBox(height: 8),
          IconText(
            tr('upgrade.utility'),
            style: const TextStyle(fontSize: 17, color: Color(0xFF6B5638)),
          ),
          const SizedBox(height: 2),
          _UtilityCard(
            game: game,
            unit: unit,
            focus: focus,
            focusKey: focusKey,
          ),
          // 정원 랜드마크 (D-048): 다 꾸민 구역마다, 그림이 들어온 것만
          if (landmarkAreas(game).isNotEmpty &&
              (game.currentArea > 0 ||
                  game.decorFull ||
                  game.landmarks.isNotEmpty)) ...[
            const SizedBox(height: 12),
            // 물음표는 줄마다가 아니라 제목에 하나 (이름이 긴 언어에서 줄이 꺾인다)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: HintLabel(
                hint: tr('hint.reward'),
                child: IconText(
                  tr('landmark.section'),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
            IconText(
              tr('landmark.sectionNote'),
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            for (final a in landmarkAreas(game))
              LandmarkRow(game: game, area: a),
          ],
          // 여행 강화 (D-431)
          if (game.tripsOpen) ...[
            const SizedBox(height: 12),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: HintLabel(
                hint: tr('trip.upHint', {
                  'g': pct1(Econ.tripGems(Econ.tripGiftMax)),
                }),
                child: IconText(
                  '[[trip]] ${tr('trip.title')}',
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
            IconText(
              tr('trip.upNote'),
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            _TripUpCard(game: game),
          ],
          if (game.friends.isNotEmpty &&
              (game.level >= 4 ||
                  game.friends.any((f) => game.friendLevel(f) > 0))) ...[
            const SizedBox(height: 12),
            // 이야기 · 편지가 언제 오는지는 물음표 하나로 (D-352)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: HintLabel(
                hint: tr('hint.friendStory', {
                  'a': GameState.episodeLevels.join(' · '),
                  'c': GameState.episodeLevels2.join(' · '),
                  'b': [for (final l in GameState.letters.values) l.$1]
                      .join(' · '),
                }),
                child: IconText(
                  tr('upgrade.friends'),
                  style: const TextStyle(fontSize: 18),
                ),
              ),
            ),
            IconText(
              tr('upgrade.friendsNote', {
                'd': Friends.deliveriesPerAffection,
                'm': Friends.starMilestone,
              }),
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
            const SizedBox(height: 4),
            for (final f in Friends.all)
              if (game.friends.contains(f.id))
                _FriendLevelRow(game: game, def: f, unit: unit),
          ],
        ],
      ),
    ),
  );
});

/// 강화 창에서 멈춘 초보에게 짚어 줄 버튼 (D-389).
final _idleBuyKey = GlobalKey();

/// 랜드마크를 세울 수 있고 그림이 있는 구역들.
List<int> landmarkAreas(GameState game) => [
  for (var a = 0; a <= game.areaTop; a++)
    if (game.landmarkOpen(a) && Art.landmark(a, 1).available) a,
];

/// 창을 닫고 정원에 랜드마크를 세운다: 솟는 모습이 창에 가리지 않게 (D-394).
void raiseLandmark(BuildContext context, GameState game, int area) {
  Navigator.of(context).pop();
  Future.delayed(
    const Duration(milliseconds: 280),
    () => game.buildLandmark(area),
  );
}

/// 랜드마크 한 줄: 그림 · 이름 Lv · 정원 매력 지금 → 다음 · 다음 모습까지 · 올리기 / 최대.
class LandmarkRow extends StatelessWidget {
  const LandmarkRow({super.key, required this.game, required this.area});
  final GameState game;
  final int area;

  @override
  Widget build(BuildContext context) {
    final lv = game.landmarkLevel(area);
    final maxed = lv >= Landmarks.maxLevel;
    final id =
        Landmarks.idOf(area) ?? Landmarks.ids[area % Landmarks.ids.length];
    final now = Landmarks.charm(lv), next = Landmarks.charm(lv + 1);
    final same = (now * 100).round() == (next * 100).round();
    final look = game.landmarkLook(area);
    final nextStage = Landmarks.stageAt.where((s) => s > look).firstOrNull;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: AdaptiveRow(
          leadingWidth: 56,
          fitText: lv == 0
              ? tr('landmark.$id')
              : '${tr('landmark.$id')}  ${lvText(lv)}',
          fitStyle: const TextStyle(fontSize: 17),
          leading: ArtImage(Art.landmark(area, look), size: 56),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitLine(
                lv == 0
                    ? tr('landmark.$id')
                    : '${tr('landmark.$id')}  ${lvText(lv)}',
                maxLines: 2,
                style: const TextStyle(fontSize: 17),
              ),
              IconText(
                maxed
                    ? tr('landmark.charmMax', {'pct': (now * 100).round()})
                    : lv == 0
                    ? tr('landmark.charmMax', {
                        'pct': (next * 100).toStringAsFixed(1),
                      })
                    // 반올림해 '+15% → +15%' 로 보이면 소수 한 자리까지 (D-322)
                    : tr('landmark.charm', {
                        'a': (now * 100).toStringAsFixed(same ? 1 : 0),
                        'b': (next * 100).toStringAsFixed(same ? 1 : 0),
                        // 이름과 값을 나눠 쓴다: 좁으면 화살표에서 꺾였다 (D-325)
                      }).replaceFirst(' +', '\n+'),
                style: const TextStyle(fontSize: 13, color: Color(0xFF5E6B5E)),
              ),
              if (nextStage != null && lv > 0)
                FitLine(
                  tr('landmark.nextLook', {'n': nextStage}),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFFB0640A),
                  ),
                ),
            ],
          ),
          // 꾹 누르면 계속 올린다 (D-182, 일괄 버튼 대신)
          trailing: HoldBuyButton(
            label: lv == 0
                ? '${tr('landmark.build')} [[star]]${game.landmarkBuildStars(area)}'
                : maxed
                ? tr('common.max')
                : game.landmarkCapped(area)
                ? tr('upgrade.needLevel', {'n': lv + 6})
                : '[[coin]] ${fmt(game.landmarkCost(area))}',
            why: lv == 0
                ? whyStars(game, game.landmarkBuildStars(area))
                : maxed
                ? tr('why.max')
                : game.landmarkCapped(area)
                ? whyLevel(game, lv + 6)
                : whyCoins(game, game.landmarkCost(area)),
            canBuy: lv == 0
                ? game.canBuildLandmark(area)
                : game.canUpgradeLandmark(area),
            buy: () {
              if (game.landmarkLevel(area) > 0) {
                return game.upgradeLandmark(area);
              }
              // 정원을 완성하는 랜드마크는 창을 닫고 솟는 모습을 보여 준다 (D-394)
              if (area == game.currentArea && game.landmarkDue) {
                raiseLandmark(context, game, area);
                return true;
              }
              return game.buildLandmark(area);
            },
            stopAfter: () => game.landmarkLookNew(area),
            onHoldDone: (n) => TopToast.celebrate(
              context,
              art: ArtImage(
                Art.landmark(area, game.landmarkLook(area)),
                size: 56,
              ),
              title: tr('upgrade.maxDone', {
                'name': tr('landmark.$id'),
                'from': game.landmarkLevel(area) - n,
                'to': game.landmarkLevel(area),
              }),
              sub: tr('landmark.charmMax', {
                'pct': (Landmarks.charm(game.landmarkLevel(area)) * 100)
                    .round(),
              }),
              group: 'landmark',
            ),
          ),
        ),
      ),
    );
  }
}

/// 대표 정원 고르기 (D-224): 메인 화면 정원 창에 띄울 구역. 이번 회차에 닿은 구역만.
Future<void> showShowcaseSheet(
  BuildContext context,
  GameState game, {
  required void Function(int area) onPick,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('showcase.title'),
    icon: 'visit',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('showcase.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Color(0xFF6B5A44)),
        ),
        const SizedBox(height: 4),
        // 졸업 정원 · 꾸민 이벤트 정원도 대표로 (D-266)
        for (final a in [
          if (game.fieldOpen) FieldGarden.view,
          for (final g in EventGardens.all)
            if (game.showcaseAllowed(g.view)) g.view,
          for (var a = game.currentArea; a >= 0; a--) a,
        ])
          _ShowcaseCard(
            game: game,
            area: a,
            picked: a == game.showcaseNow,
            onPick: () {
              sfx(Sfx.tap);
              game.setShowcase(a);
              onPick(a);
            },
          ),
      ],
    ),
  ),
);

class _ShowcaseCard extends StatelessWidget {
  const _ShowcaseCard({
    required this.game,
    required this.area,
    required this.picked,
    required this.onPick,
  });
  final GameState game;
  final int area;
  final bool picked;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final field = area == FieldGarden.view;
    final ev = EventGardens.isView(area) ? EventGardens.byView(area) : null;
    final a = Garden.areaAt(field || ev != null ? 0 : area);
    final cur = area == game.currentArea && !game.areaFull;
    final lv = field || ev != null ? 0 : game.landmarkLevel(area);
    final lm = field && game.fieldLandmark != null
        ? Art.fieldLandmark(
            game.fieldLandmark!,
            game.landmarkLook(game.fieldLandmark!),
          )
        : lv > 0
        ? Art.landmark(area, game.landmarkLook(area))
        : null;
    final bg = field
        ? 'assets/art/areas/${game.fieldBgNow}_bg.webp'
        : ev?.background ?? Art.areaBackground(a).path;
    final name = field
        ? tr('field.title')
        : ev != null
        ? tr('area.${ev.id}')
        : areaName(a);
    final status = field
        ? tr('showcase.pieces', {
            'n': game.field.length,
            'm': FieldGarden.maxPieces,
          })
        : ev != null
        ? (game.eventDone(ev.event)
              ? tr('showcase.done')
              : tr('showcase.now', {
                  'n': game.eventPlaced(ev.event).length,
                  'm': EventGardens.steps.length,
                }))
        : cur
        ? tr('showcase.now', {
            'n': game.areaBuilt(area),
            'm': game.areaTotal(area),
          })
        : lv > 0
        ? tr('showcase.doneLm', {'n': lv})
        : tr('showcase.done');
    return GestureDetector(
      onTap: picked ? null : onPick,
      behavior: HitTestBehavior.opaque,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: picked ? const Color(0xFFFFF3C4) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: picked ? Palette.accent : const Color(0xFFE5DCC8),
            width: picked ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(7),
              child: SizedBox(
                width: 88,
                height: 58,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Image.asset(bg, fit: BoxFit.cover),
                    if (lm != null)
                      Align(
                        alignment: const Alignment(0, 0.7),
                        child: Image.asset(lm.path, height: 42),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitLine(
                    name,
                    maxLines: 1,
                    minScale: 0.75,
                    style: const TextStyle(fontSize: 16),
                  ),
                  const SizedBox(height: 2),
                  FitLine(
                    status,
                    maxLines: 2,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7A6650),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            // 고른 정원 = 초록 체크, 나머지 = 빈 동그라미 (카드 어디를 눌러도 고른다)
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: picked ? const Color(0xFF7BC98F) : Colors.white,
                shape: BoxShape.circle,
                border: Border.all(
                  color: picked
                      ? const Color(0xFF5FAE74)
                      : const Color(0xFFCFC3A8),
                  width: 2,
                ),
              ),
              child: picked
                  ? const Icon(
                      Icons.check_rounded,
                      color: Colors.white,
                      size: 24,
                    )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

/// 랜드마크 새 모습 축하 창 (D-225): 큰 그림 · 4단계 성장 줄 · 늘어난 수입.
Future<void> showLandmarkGrowth(BuildContext context, int area, int level) {
  final id = Landmarks.idOf(area) ?? Landmarks.ids[area % Landmarks.ids.length];
  final name = tr('landmark.$id');
  final stage = Landmarks.stageOf(level);
  final next = stage < Landmarks.stageAt.length
      ? Landmarks.stageAt[stage]
      : null;
  // Lv.1 은 +0.4% 라 반올림하면 0 이 된다: 10% 아래는 소수 한 자리
  final p = Landmarks.charm(level) * 100;
  final pct = p < 10 && (p - p.round()).abs() > 0.05
      ? p.toStringAsFixed(1)
      : '${p.round()}';
  return popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: Garden.areaAt(area).id,
      banner: 'gold',
      stage: ArtImage(Art.landmark(area, level), size: 128),
      title: IconText(
        tr('landmark.lvTitle', {'name': name, 'n': level}),
        textAlign: TextAlign.center,
      ),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FitLine(
            tr(level == 1 ? 'landmark.built' : 'landmark.grew', {'name': name}),
            textAlign: TextAlign.center,
            maxLines: 2,
            style: const TextStyle(fontSize: 19),
          ),
          const SizedBox(height: 12),
          _LandmarkStages(area: area, stage: stage),
          const SizedBox(height: 12),
          // 늘어난 수입: 금빛 띠에 크게
          Container(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF4CF), Color(0xFFFFE08A)],
              ),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0A93A), width: 2),
            ),
            child: Column(
              children: [
                FitLine(
                  tr('landmark.charmUp'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF8A6420),
                  ),
                ),
                const SizedBox(height: 2),
                FitLine(
                  '[[coin]] ${tr('landmark.income', {'pct': pct})}',
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 22,
                    color: Color(0xFF5A3A08),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          FitLine(
            next == null
                ? tr('landmark.maxLook')
                : tr('landmark.nextLook', {'n': next}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF7A6650)),
          ),
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
            ),
            'button_gold',
          ),
          onPressed: () => Navigator.pop(ctx),
          child: IconText(
            tr('landmark.ok'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
}

/// 랜드마크 4단계 줄: 지난 단계 · 지금 단계(금테) · 아직 안 온 단계(흐리게).
class _LandmarkStages extends StatelessWidget {
  const _LandmarkStages({required this.area, required this.stage});
  final int area;
  final int stage;

  static const _grey = ColorFilter.matrix(<double>[
    0.33, 0.33, 0.33, 0, 0, //
    0.33, 0.33, 0.33, 0, 0, //
    0.33, 0.33, 0.33, 0, 0, //
    0, 0, 0, 0.45, 0,
  ]);

  @override
  Widget build(BuildContext context) {
    final n = Landmarks.stageAt.length;
    return Row(
      children: [
        for (var i = 0; i < n; i++) ...[
          if (i > 0)
            Icon(
              Icons.chevron_right_rounded,
              size: 18,
              color: i < stage
                  ? const Color(0xFFE0A93A)
                  : const Color(0xFFCFC3A8),
            ),
          Expanded(child: _tile(i + 1)),
        ],
      ],
    );
  }

  Widget _tile(int st) {
    final lv = Landmarks.stageAt[st - 1];
    final now = st == stage;
    final reached = st <= stage;
    final art = ArtImage(Art.landmark(area, lv), size: 44);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: now
                ? const Color(0xFFFFF1C2)
                : reached
                ? const Color(0xFFF7F1E2)
                : const Color(0xFFEDE7DA),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: now ? const Color(0xFFE0A93A) : const Color(0xFFE0D6C0),
              width: now ? 2.5 : 1.2,
            ),
          ),
          child: reached ? art : ColorFiltered(colorFilter: _grey, child: art),
        ),
        const SizedBox(height: 3),
        FitLine.oneLine(
          tr('landmark.lv', {'n': lv}),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            color: now ? const Color(0xFF8A5A10) : const Color(0xFF9A8A70),
            fontWeight: now ? FontWeight.w700 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}

/// 랜드마크 창 (정원에서 랜드마크를 누르면).
Future<void> showLandmarkSheet(
  BuildContext context,
  GameState game,
  int area,
) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr(
      'landmark.${Landmarks.idOf(area) ?? Landmarks.ids[area % Landmarks.ids.length]}',
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: ArtImage(
            Art.landmark(area, game.landmarkLook(area)),
            size: 160,
          ),
        ),
        LandmarkRow(game: game, area: area),
        Center(
          child: HintLabel(
            hint: tr('hint.reward'),
            child: IconText(
              tr('landmark.sectionNote'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ),
        ),
      ],
    ),
  ),
);

/// 여행 강화 두 줄 (D-431): 재단장해도 남고 끝이 있는 강화.
class _TripUpCard extends StatelessWidget {
  const _TripUpCard({required this.game});
  final GameState game;

  Widget _row({
    required String icon,
    required String name,
    required int lv,
    required int top,
    required String Function(int) value,
    required double cost,
    required bool can,
    required bool Function() buy,
  }) {
    final maxed = lv >= top;
    return Row(
      children: [
        ArtImage(IconText.resolve(icon), size: 36),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitLine(
                '$name  ${lvText(lv)}',
                maxLines: 1,
                style: const TextStyle(fontSize: 15),
              ),
              FitLine(
                maxed ? value(lv) : '${value(lv)} → ${value(lv + 1)}',
                style: _kEffect,
              ),
              const SizedBox(height: 4),
              _smoothBar(lv / top),
              const SizedBox(height: 3),
              FitLine(tr('trip.upMax', {'n': top}), style: _kSub),
            ],
          ),
        ),
        const SizedBox(width: 8),
        HoldBuyButton(
          label: maxed ? tr('common.max') : '[[coin]] ${fmt(cost)}',
          why: maxed ? tr('why.max') : whyCoins(game, cost),
          canBuy: can,
          buy: buy,
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => _upgradeCard(
    child: Column(
      children: [
        _row(
          icon: 'trip_sign',
          name: tr('trip.upFast'),
          lv: game.tripFastLv,
          top: Econ.tripFastMax,
          value: (l) => fmtDuration(game.tripLengthAt(l)),
          cost: game.tripFastCost,
          can: game.canTripFast,
          buy: game.levelTripFast,
        ),
        const Divider(height: 14, color: Color(0xFFEDE3CC)),
        _row(
          icon: 'free_gift',
          name: tr('trip.upGift'),
          lv: game.tripGiftLv,
          top: Econ.tripGiftMax,
          value: (l) => '+${pct1(Econ.tripGift(l) - 1)}%',
          cost: game.tripGiftCost,
          can: game.canTripGift,
          buy: game.levelTripGift,
        ),
      ],
    ),
  );
}

class _FriendLevelRow extends StatelessWidget {
  const _FriendLevelRow({
    required this.game,
    required this.def,
    required this.unit,
  });
  final GameState game;
  final FriendDef def;
  final UnitFmt unit;

  @override
  Widget build(BuildContext context) {
    final lv = game.friendLevel(def.id);
    final hearts = game.affection(def.id);
    final maxed = lv >= Friends.maxAffection;
    final button = maxed
        ? tr('common.max')
        : lv >= hearts
        ? tr('upgrade.needHeart')
        : '[[coin]] ${unit(game.friendLevelCost(def.id))}';
    final now = buffText(def, lv), next = buffText(def, lv + 1);
    final buffLine = lv == 0 ? next : '$now → $next';
    final hearts2 = lv < hearts || hearts >= Friends.maxAffection
        ? tr('upgrade.canLevel', {'n': hearts})
        : tr('upgrade.needMore', {
            'h': hearts,
            'k': game.deliveriesToNextHeart(def.id),
            'n': lv + 1,
          });
    final mile = lv < Friends.starMilestone
        ? tr('upgrade.milestone5', {'n': Friends.starMilestone})
        : lv < Friends.boostMilestone
        ? tr('upgrade.milestone10', {'n': Friends.boostMilestone})
        : lv < Friends.maxMilestone
        ? tr('upgrade.milestone30', {'n': Friends.maxMilestone})
        : tr('upgrade.milestoneDone');
    // 다음 단계까지의 막대 (D-431: 위의 강화 칸들과 같은 모양)
    final (from, to) = lv < Friends.starMilestone
        ? (0, Friends.starMilestone)
        : lv < Friends.boostMilestone
        ? (Friends.starMilestone, Friends.boostMilestone)
        : (Friends.boostMilestone, Friends.maxMilestone);
    final blocked = !maxed && lv >= hearts;
    // '코인 +3% → 코인 +4%' 대신 '코인 +3% → +4%'
    final at = now.lastIndexOf(' ') + 1;
    final effect = maxed
        ? now
        : lv > 0 && at > 0 && next.startsWith(now.substring(0, at))
        ? '$now → ${next.substring(at)}'
        : buffLine;
    return _upgradeCard(
      child: Row(
        children: [
          ArtImage(Art.friend(def, outfit: game.outfitOf(def.id)), size: 44),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine(
                  '${friendName(def.id)}  ${lvText(lv)}',
                  maxLines: 1,
                  style: const TextStyle(fontSize: 15),
                ),
                FitLine(effect, maxLines: 2, minScale: 0.85, style: _kEffect),
                if (!maxed) ...[
                  const SizedBox(height: 4),
                  _smoothBar((lv - from) / (to - from)),
                  const SizedBox(height: 3),
                ],
                FitLine(blocked ? hearts2 : mile, minScale: 0.85, style: _kSub),
              ],
            ),
          ),
          const SizedBox(width: 8),
          CostButton(
            label: button,
            why: maxed
                ? tr('why.max')
                : blocked
                ? tr('why.heart', {'k': game.deliveriesToNextHeart(def.id)})
                : whyCoins(game, game.friendLevelCost(def.id)),
            onPressed: game.canLevelFriend(def.id)
                ? () => game.levelFriend(def.id)
                : null,
          ),
        ],
      ),
    );
  }
}

/// 옷장 고르기: 데려온 친구 중 옷이 있는 친구를 골라 옷장을 연다.
Future<void> showWardrobePicker(BuildContext context, GameState game) =>
    showGameSheet(
      context,
      game,
      () => SheetFrame(
        title: tr('menu.wardrobe'),
        help: Explain.outfit,
        icon: 'outfit',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 친구 사진관 (1.3.0): 입힌 옷을 사진으로 남기는 곳
            PhotoStudioBanner(game: game),
            const SizedBox(height: 10),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 0.85,
              children: [
                for (final f in Friends.all)
                  if (game.friends.contains(f.id) &&
                      Art.outfitsFor(f).isNotEmpty)
                    GestureDetector(
                      onTap: () => showOutfitSheet(context, game, f),
                      child: dotted(
                        // 산 뒤 아직 안 입힌 옷 (D-231)
                        game.friendOutfitDot(f.id),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFE2D3B5),
                              width: 1.5,
                            ),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              ArtImage(
                                Art.friend(f, outfit: game.outfitOf(f.id)),
                                size: 64,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                friendName(f.id),
                                style: const TextStyle(fontSize: 14),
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
      ),
    );

/// 오른쪽 위 빨간 점 (크기를 바꾸지 않는다).
Widget dotted(bool on, Widget child) => Stack(
  clipBehavior: Clip.none,
  fit: StackFit.passthrough,
  children: [
    child,
    // 점이 사라져도 아래 카드가 새로 만들어지지 않게 늘 같은 모양으로 감싼다 (D-349)
    if (on) const Positioned(right: -3, top: -3, child: RedDot()),
  ],
);

// ---------------------------------------------------------------- 강화 카드 (D-182)
// 사슬마다 생산력 · 반짝을 한 카드에, 안 연 사슬은 얇은 한 줄, 편의 강화는 두 칸 타일.
// 버튼은 모두 같은 너비 [_kBuyW]. 한 번 누르면 1단계, 꾹 누르면 계속 (보너스 · 등급업에서 멈춤).

const double _kBuyW = 96;
const _kEffect = TextStyle(fontSize: 13, color: Color(0xFF2F6B45));
const _kSub = TextStyle(fontSize: 12, color: Color(0xFFB0640A));

/// 코인이 모자랄 때의 이유 (D-322). 넉넉하면 null.
String? whyCoins(GameState game, double cost) =>
    game.coins >= cost ? null : tr('why.coins', {'n': fmt(cost - game.coins)});
String? whyStars(GameState game, int cost) => game.stars >= cost
    ? null
    : tr('why.stars', {'n': fmt((cost - game.stars).toDouble())});
String? whyGems(GameState game, int cost) => game.gems >= cost
    ? null
    : tr('why.gems', {'n': fmt((cost - game.gems).toDouble())});
String whyLevel(GameState game, int need) =>
    tr('why.level', {'n': need, 'now': game.level});

/// 이 사슬의 바구니가 열리는 구역 이름.
String _basketAreaName(Chain c) {
  final b = max(0, Chains.baskets.indexWhere((l) => l.contains(c)));
  final id = Chains.basketAreaId[b];
  final at = id == null
      ? Chains.basketArea[b]
      : Garden.areas.indexWhere((a) => a.id == id);
  return areaName(Garden.areaAt(max(0, at)));
}

/// 강화를 지금 못 사는 이유 (D-322). 살 수 있으면 null.
String? whyUpgrade(GameState game, UpgradeType t) {
  if (game.upgradeBasketLocked(t)) {
    final c = Chain.values.firstWhere(
      (c) => Upgrades.powerOf(c) == t || Upgrades.sparkOf(c) == t,
    );
    return tr('why.basket', {'area': _basketAreaName(c)});
  }
  if (game.upgradeFeatureLocked(t)) {
    final f = Upgrades.of(t).feature ?? Feature.upgrades;
    return whyLevel(game, Leveling.unlockLevel[f]!);
  }
  if (game.upgradeMaxed(t)) return tr('why.max');
  if (game.upgradeRunCapped(t)) return tr('why.renew');
  if (game.upgradeCapped(t)) return whyLevel(game, game.upgradeLevelNeeded(t));
  return whyCoins(game, game.upgradeCost(t));
}

/// 강화가 무엇을 해 주는지 한 줄 (D-322).
String upgradeHelp(UpgradeType t) {
  for (final c in Chain.values) {
    if (Upgrades.powerOf(c) == t) {
      return tr('help.power', {'name': chainName(c)});
    }
    if (Upgrades.sparkOf(c) == t) {
      return tr('help.spark', {'name': chainName(c)});
    }
  }
  return tr('help.${t.name}');
}

/// 강화 버튼 글자: 못 사는 이유는 버튼 안에서 (레벨 · 재단장 · 최대 · 코인).
String _upgradeButtonLabel(GameState game, UpgradeType t, UnitFmt unit) {
  final def = Upgrades.of(t);
  if (game.upgradeBasketLocked(t) && !game.upgradeHidden(t)) {
    return tr('upgrade.needBasket');
  }
  if (game.upgradeFeatureLocked(t)) {
    final f = Leveling.unlockLevel[def.feature ?? Feature.upgrades]!;
    return tr('common.lockedLevel', {'n': f});
  }
  if (game.upgradeMaxed(t)) return tr('common.max');
  if (game.upgradeRunCapped(t)) return tr('upgrade.needRenew');
  if (game.upgradeCapped(t)) {
    return tr('upgrade.needLevel', {'n': game.upgradeLevelNeeded(t)});
  }
  return '[[coin]] ${unit(game.upgradeCost(t))}';
}

/// 꾹 누르면 계속 사는 버튼 (D-182). 0.4초 뒤부터, 점점 빨라진다.
class HoldBuyButton extends StatefulWidget {
  const HoldBuyButton({
    super.key,
    required this.label,
    required this.canBuy,
    required this.buy,
    this.stopAfter,
    this.burst,
    this.onHoldDone,
    this.frame = 'button_green',
    this.why,
  });
  final String label;

  /// 못 살 때 누르면 알려 줄 이유 (D-322).
  final String? why;
  final bool canBuy;

  /// 한 단계 사기. 못 샀으면 false.
  final bool Function() buy;

  /// 방금 산 단계에서 멈출지 (보너스 · 등급업).
  final bool Function()? stopAfter;

  /// 꾹 누르는 동안 여러 단계씩 사기: 지금까지 산 수를 받아 이번에 더 산 수를 돌려준다 (0 이면 한 단계씩).
  final int Function(int bought)? burst;

  /// 꾹 눌러 n 단계 산 뒤 (2단계 이상일 때만).
  final void Function(int n)? onHoldDone;
  final String frame;

  @override
  State<HoldBuyButton> createState() => _HoldBuyButtonState();
}

class _HoldBuyButtonState extends State<HoldBuyButton> {
  // D-188: 길게 누르기 인식기 대신 손가락을 직접 본다. 예전엔 강화 창 스크롤 · 버튼 자체의
  // 누르기와 다투어 꾹 눌러도 자주 한 번만 샀다.
  static const _holdAfter = Duration(milliseconds: 300);
  static const _slop = 14.0;
  Timer? _timer;
  int _bought = 0;
  bool _holding = false;
  bool _down = false;
  Offset _from = Offset.zero;

  void _pointerDown(PointerDownEvent e) {
    if (!widget.canBuy) return;
    _down = true;
    _from = e.position;
    _timer?.cancel();
    _timer = Timer(_holdAfter, () {
      if (!_down || !mounted) return;
      _holding = true;
      _bought = 0;
      _step();
    });
  }

  void _pointerMove(PointerMoveEvent e) {
    // 스크롤하려고 끈 것: 누르기 취소 (이미 사고 있으면 그대로 계속)
    if (_down && !_holding && (e.position - _from).distance > _slop) {
      _down = false;
      _timer?.cancel();
    }
  }

  void _pointerUp(PointerUpEvent e) {
    final tap = _down && !_holding;
    _down = false;
    _timer?.cancel();
    if (_holding) return _stop();
    if (tap && widget.canBuy && widget.buy()) {
      haptic(Haptic.tick);
      sfx(Sfx.upgrade);
    }
  }

  void _pointerCancel(PointerCancelEvent e) {
    _down = false;
    _timer?.cancel();
    _stop();
  }

  void _step() {
    if (!_holding || !mounted) return;
    final first = _bought == 0;
    final many = first ? 0 : widget.burst?.call(_bought) ?? 0;
    if (many == 0 && !widget.buy()) return _stop();
    _bought += max(1, many);
    haptic(Haptic.tick);
    if (first) sfx(Sfx.upgrade);
    if (widget.stopAfter?.call() ?? false) {
      sfx(Sfx.levelup);
      return _stop();
    }
    final ms = max(60, (260 * pow(0.85, _bought)).round());
    _timer = Timer(Duration(milliseconds: ms), _step);
  }

  void _stop() {
    _timer?.cancel();
    _timer = null;
    if (!_holding) return;
    _holding = false;
    _down = false; // 보너스에서 멈춘 뒤 손을 떼는 것이 한 번 더 누른 것으로 읽혀 한 단계를 더 사던 것
    if (_bought >= 2) widget.onHoldDone?.call(_bought);
    _bought = 0;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _pointerDown,
    onPointerMove: _pointerMove,
    onPointerUp: _pointerUp,
    onPointerCancel: _pointerCancel,
    // 버튼 모양(눌림 · 회색)만 쓰고, 사기는 위에서 직접 한다
    child: CostButton(
      width: _kBuyW,
      height: 40,
      frame: widget.frame,
      label: widget.label,
      why: widget.why,
      onPressed: widget.canBuy ? () {} : null,
    ),
  );
}

/// 강화 한 단계를 꾹 누르기로 사는 버튼 (강화 줄 공통).
class _UpgradeBuy extends StatelessWidget {
  const _UpgradeBuy({
    super.key,
    required this.game,
    required this.type,
    required this.unit,
  });
  final GameState game;
  final UpgradeType type;
  final UnitFmt unit;

  @override
  Widget build(BuildContext context) {
    final t = type;
    final every = Upgrades.milestoneEvery(t);
    // 처음 두 번 이상 살 수 있게 되면 한 번만 알려 준다 (D-182)
    final tip = _holdTipType(game) == t;
    final button = HoldBuyButton(
      label: _upgradeButtonLabel(game, t, unit),
      why: whyUpgrade(game, t),
      canBuy: game.canBuyUpgrade(t),
      buy: () => game.buyUpgrade(t),
      // 지난 회차에 올려 본 단계까지는 멈추지 않고, 열 단계마다 한 번에 사는 수를 하나씩 늘린다
      stopAfter: () =>
          game.reclimbLeft(t) == 0 &&
          (t == UpgradeType.basketTier
              ? game.basketStep == 0
              : every != null && game.lv(t) % every == 0),
      burst: (bought) {
        final n = min(game.reclimbLeft(t), 1 + bought ~/ 10);
        return n < 2 ? 0 : game.buyUpgradeN(t, n);
      },
      onHoldDone: (n) {
        game.markTip('holdBuy');
        TopToast.celebrate(
          context,
          art: ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 52),
          title: tr('upgrade.maxDone', {
            'name': upgradeTitle(t),
            'from': game.lv(t) - n,
            'to': game.lv(t),
          }),
          sub: upgradeLine(
            t,
            game.lv(t),
            maxed: game.upgradeMaxed(t),
            star: game.starKeep,
          ),
          group: 'upgrade',
        );
      },
    );
    if (!tip) return button;
    // 자리를 차지하지 않고 버튼에 붙어 떠 있다 (D-445). 줄 위쪽은 비어 있거나 다른 버튼의 아래 끝이고,
    // 맨 앞의 바구니 카드만 위가 창에 잘리므로 카드 안쪽인 아래로 띄운다.
    return Stack(
      clipBehavior: Clip.none,
      children: [
        button,
        _HoldTip(below: t == UpgradeType.basketTier),
      ],
    );
  }
}

/// 강화 줄 이름 + 작은 화살표 (누르면 수량 팝업, D-310).
class _NameChevron extends StatelessWidget {
  const _NameChevron(this.text, {required this.on});
  final String text;
  final bool on;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Flexible(
        child: FitLine.oneLine(text, style: const TextStyle(fontSize: 15)),
      ),
      if (on) ...[
        const SizedBox(width: 2),
        ArtImage(Art.icon('chevron'), size: 14),
      ],
    ],
  );
}

/// 강화 줄 왼쪽(이름 · 효과)을 누르면 수량 팝업 (D-310). 목록 화면은 그대로.
class _AmountTap extends StatelessWidget {
  const _AmountTap({
    required this.game,
    required this.type,
    required this.child,
  });
  final GameState game;
  final UpgradeType type;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final t = type;
    // 바구니 등급은 칸으로 오르고, 잠긴 줄 · 끝까지 올린 줄은 살 것이 없다: 설명만 (D-322)
    final can =
        t != UpgradeType.basketTier &&
        !game.upgradeFeatureLocked(t) &&
        !game.upgradeMaxed(t);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.tap);
        if (can) {
          showUpgradeAmount(context, game, t);
        } else {
          showUpgradeHelp(context, game, t);
        }
      },
      child: child,
    );
  }
}

/// 강화 설명 창 (D-322): 그림 · 쉬운 설명 · 지금 못 올리는 이유.
Future<void> showUpgradeHelp(
  BuildContext context,
  GameState game,
  UpgradeType t,
) {
  final why = whyUpgrade(game, t);
  return popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: 'candy_village',
      stage: ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 90),
      title: IconText(upgradeTitle(t), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ProseText(
            upgradeHelp(t),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, height: 1.35),
          ),
          if (why != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6DE),
                borderRadius: BorderRadius.circular(14),
              ),
              child: ProseText(
                why,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFFB0640A)),
              ),
            ),
          ],
        ],
      ),
    ),
  );
}

/// 강화 수량 팝업 (D-310): +1 · +10 · 최대 중 고르고, 오를 레벨 · 효과를 미리 본 뒤 한 번에 올린다.
Future<void> showUpgradeAmount(
  BuildContext context,
  GameState game,
  UpgradeType t,
) {
  var pick = -1; // -1: 처음 (살 수 있으면 최대, 아니면 +1)
  return popDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: game,
      builder: (ctx, _) => StatefulBuilder(
        builder: (ctx, setS) {
          final lv = game.lv(t);
          final maxed = game.upgradeMaxed(t);
          final p1 = game.upgradeBulkPlan(t, 1, exact: true);
          final p10 = game.upgradeBulkPlan(t, 10, exact: true);
          final pm = game.upgradeBulkPlan(t, 999);
          if (pick == -1) pick = pm.n >= 2 ? 0 : 1;
          final plan = pick == 1 ? p1 : (pick == 10 ? p10 : pm);
          final unit = UnitFmt.of([p1.cost, p10.cost, pm.cost]);
          final n = maxed ? 0 : plan.n;
          Widget opt(
            int v,
            String label,
            ({int n, double cost, bool afford}) p,
          ) {
            final on = pick == v;
            final ok = p.n > 0;
            return Expanded(
              child: GestureDetector(
                onTap: ok
                    ? () {
                        sfx(Sfx.tap);
                        setS(() => pick = v);
                      }
                    : () =>
                          WhyTap.say(ctx, whyUpgrade(game, t) ?? tr('why.max')),
                child: Container(
                  height: 54,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    color: on
                        ? const Color(0xFF6AB04C)
                        : ok
                        ? Colors.white
                        : const Color(0xFFEDE7DA),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: on
                          ? const Color(0xFF3E7A2A)
                          : const Color(0xFFD9C3A0),
                      width: 2,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FitLine.oneLine(
                        label,
                        style: TextStyle(
                          fontSize: 18,
                          height: 1.1,
                          color: on
                              ? Colors.white
                              : ok
                              ? Palette.text
                              : Colors.black38,
                        ),
                      ),
                      if (ok)
                        FitLine.oneLine(
                          lvText(lv + p.n),
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.1,
                            color: on
                                ? Colors.white
                                : p.afford
                                ? const Color(0xFF7A6A52)
                                : const Color(0xFFC0504D),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          }

          return GameDialog(
            bg: 'candy_village',
            stage: ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 100),
            title: IconText(upgradeTitle(t), textAlign: TextAlign.center),
            onClose: () => Navigator.pop(ctx),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 이 강화가 무엇인지 쉬운 말로 (D-322)
                ProseText(
                  upgradeHelp(t),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.3,
                    color: Color(0xFF5E4B36),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    opt(1, '+1', p1),
                    opt(10, '+10', p10),
                    opt(0, tr('common.max'), pm),
                  ],
                ),
                const SizedBox(height: 12),
                // 지금 → 올린 뒤
                if (n > 0)
                  NowThen(
                    now: (lvText(lv), upgradeValue(t, lv, star: game.starKeep)),
                    then: (
                      lvText(lv + n),
                      upgradeValue(t, lv + n, star: game.starKeep),
                    ),
                  )
                else
                  OfferPlate(
                    big: lvText(lv),
                    note: upgradeValue(t, lv, star: game.starKeep),
                  ),
                const SizedBox(height: 12),
                CostButton(
                  width: double.infinity,
                  height: 50,
                  label: n > 0
                      ? '[[coin]] ${unit(plan.cost)}'
                      : _upgradeButtonLabel(game, t, unit),
                  why: n > 0 && !plan.afford
                      ? whyCoins(game, plan.cost)
                      : whyUpgrade(game, t),
                  onPressed: n > 0 && plan.afford
                      ? () {
                          final from = game.lv(t);
                          final got = game.buyUpgradeN(t, n);
                          if (got <= 0) return;
                          sfx(got >= 2 ? Sfx.unlock : Sfx.upgrade);
                          haptic(Haptic.tick);
                          if (got >= 2) {
                            TopToast.celebrate(
                              context,
                              art: ArtImage(
                                IconText.resolve(Upgrades.of(t).icon),
                                size: 52,
                              ),
                              title: tr('upgrade.maxDone', {
                                'name': upgradeTitle(t),
                                'from': from,
                                'to': game.lv(t),
                              }),
                              sub: upgradeLine(
                                t,
                                game.lv(t),
                                maxed: game.upgradeMaxed(t),
                                star: game.starKeep,
                              ),
                              group: 'upgrade',
                            );
                          }
                          setS(() => pick = -1);
                        }
                      : null,
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}

/// 강화 창 차례(바구니 → 사슬 → 편의)로 처음 두 번 이상 살 수 있는 줄 하나에만 말풍선.
UpgradeType? _holdTipType(GameState game) {
  if (game.tipsSeen.contains('holdBuy')) return null;
  final order = [
    UpgradeType.basketTier,
    for (final c in Chain.values) ...[Upgrades.powerOf(c), Upgrades.sparkOf(c)],
    ..._UtilityCard.types,
  ];
  for (final t in order) {
    if (game.upgradeHidden(t) || game.upgradeFeatureLocked(t)) continue;
    if (game.affordableUpgrades(t) >= 2) return t;
  }
  return null;
}

class _HoldTip extends StatelessWidget {
  const _HoldTip({required this.below});
  final bool below;

  @override
  Widget build(BuildContext context) {
    final bubble = Container(
      constraints: const BoxConstraints(maxWidth: 220),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF7A5230), width: 2),
      ),
      child: Text(
        tr('upgrade.holdTip'),
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 13, height: 1.2, color: Palette.text),
      ),
    );
    // 꼬리는 테두리 위에 덮어 그려 이음새가 없게
    final tail = CustomPaint(size: const Size(14, 9), painter: _UpTail());
    return Positioned.fill(
      child: IgnorePointer(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              right: 0,
              top: below ? null : -5,
              bottom: below ? -5 : null,
              child: FractionalTranslation(
                translation: Offset(0, below ? 1 : -1),
                child: bubble,
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: below ? null : -7,
              bottom: below ? -7 : null,
              child: Center(
                child: below ? tail : Transform.flip(flipY: true, child: tail),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 말풍선 위쪽 꼬리 (테두리 색 삼각형 + 안쪽 크림).
class _UpTail extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    canvas.drawPath(
      Path()
        ..moveTo(0, h - 2)
        ..lineTo(w / 2, 0)
        ..lineTo(w, h - 2)
        ..close(),
      Paint()..color = const Color(0xFF7A5230),
    );
    canvas.drawPath(
      Path()
        ..moveTo(3, h)
        ..lineTo(w / 2, 3)
        ..lineTo(w - 3, h)
        ..close(),
      Paint()..color = const Color(0xFFFFFBF0),
    );
  }

  @override
  bool shouldRepaint(_UpTail old) => false;
}

/// 강화 카드 테두리 (새로 연 기능 안내 강조 포함, D-060).
Widget _upgradeCard({
  required Widget child,
  bool focused = false,
  EdgeInsets padding = const EdgeInsets.fromLTRB(10, 8, 10, 8),
}) => Card(
  color: focused ? const Color(0xFFFFF6D8) : Colors.white,
  margin: const EdgeInsets.symmetric(vertical: 4),
  shape: focused
      ? RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFFF2B53A), width: 3),
        )
      : null,
  child: Padding(padding: padding, child: child),
);

/// 다음 목표까지 이어지는 막대.
Widget _smoothBar(double v) => ClipRRect(
  borderRadius: BorderRadius.circular(3),
  child: LinearProgressIndicator(
    value: v.clamp(0.0, 1.0),
    minHeight: 5,
    color: const Color(0xFFF2B53A),
    backgroundColor: const Color(0xFFEDE3CC),
  ),
);

/// 계단 막대: n 칸 중 앞 on 칸이 찬다.
Widget _stepBar(int on, int n, {double height = 6}) => Row(
  children: [
    for (var i = 0; i < n; i++)
      Expanded(
        child: Container(
          height: height,
          margin: EdgeInsets.only(right: i < n - 1 ? 2 : 0),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
            color: i < on ? const Color(0xFFF2B53A) : const Color(0xFFEDE3CC),
          ),
        ),
      ),
  ],
);

/// 바구니 등급 카드: 다른 카드와 같은 높이, 계단은 얇은 10칸 막대 (D-182).
class _BasketTierCard extends StatelessWidget {
  const _BasketTierCard({
    super.key,
    required this.game,
    required this.unit,
    this.focused = false,
  });
  final GameState game;
  final UnitFmt unit;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    const t = UpgradeType.basketTier;
    final def = Upgrades.of(t);
    final lv = game.lv(t);
    final maxed = game.upgradeMaxed(t);
    return _LevelPulse(
      type: t,
      level: lv * 100 + game.basketStep,
      label: lvText(lv),
      child: _upgradeCard(
        focused: focused,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ArtImage(IconText.resolve(def.icon), size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: _AmountTap(
                    game: game,
                    type: t,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _NameChevron(
                          '${upgradeTitle(t)}  ${lvText(lv)}',
                          on: true,
                        ),
                        FitLine(
                          maxed
                              ? upgradeValue(t, lv, star: game.starKeep)
                              // 단계는 천천히 오르고, 안 오르는 등급에는 아이템 값이 오른다 (D-431)
                              : Chains.spawnAt(Chain.flower, lv + 1) >
                                    Chains.spawnAt(Chain.flower, lv)
                              ? tr('upgrade.tierNext', {
                                  'n': Chains.spawnAt(Chain.flower, lv + 1),
                                })
                              : tr('upgrade.tierValue', {
                                  'v': GameConfig.valueGrowth,
                                }),
                          style: _kEffect,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _UpgradeBuy(game: game, type: t, unit: unit),
              ],
            ),
            if (!maxed) ...[
              const SizedBox(height: 6),
              _stepBar(game.basketStep, Upgrades.tierSteps),
              const SizedBox(height: 3),
              Row(
                children: [
                  Expanded(
                    child: FitLine(
                      tr('upgrade.stepCount', {
                        'n': game.basketStep,
                        'm': Upgrades.tierSteps,
                      }),
                      style: _kSub,
                    ),
                  ),
                  // 아직 한 칸도 안 채웠으면 '+0%' 는 뜻이 없다 (D-322)
                  if (game.basketStep > 0)
                    FitLine(
                      tr('upgrade.stepLuck', {
                        'p': (Upgrades.tierStepLucky * 100 * game.basketStep)
                            .round(),
                      }),
                      style: _kSub,
                    ),
                ],
              ),
              // 한 번에 올리기 (D-259): 지금 코인 · 레벨로 오를 수 있는 계단을 모두 (등급을 넘어가며)
              if (game.affordableUpgrades(t) >= 2) ...[
                const SizedBox(height: 6),
                CostButton(
                  width: double.infinity,
                  height: 40,
                  frame: 'button_gold',
                  label: () {
                    // 도착점으로 보여 준다 (D-259: '계단' 대신 등급 · 막대)
                    final to = game.basketAllTarget();
                    return to.tier > lv
                        ? tr('upgrade.basketAllTier', {'to': to.tier})
                        : tr('upgrade.basketAllBar', {
                            'k': to.step,
                            'm': Upgrades.tierSteps,
                          });
                  }(),
                  onPressed: () {
                    final from = game.lv(t);
                    final n = game.buyUpgradeMax(t);
                    if (n <= 0) return;
                    sfx(Sfx.unlock);
                    TopToast.celebrate(
                      context,
                      art: ArtImage(IconText.resolve(def.icon), size: 52),
                      title: tr('upgrade.maxDone', {
                        'name': upgradeTitle(t),
                        'from': from,
                        'to': game.lv(t),
                      }),
                      sub: tr('upgrade.stepCount', {
                        'n': game.basketStep,
                        'm': Upgrades.tierSteps,
                      }),
                      group: 'upgrade',
                    );
                  },
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

/// 사슬 카드: 생산력 · 반짝 한 줄씩 (D-182).
class _ChainCard extends StatelessWidget {
  const _ChainCard({
    super.key,
    required this.game,
    required this.chain,
    required this.unit,
    this.focus,
    this.buyKey,
  });
  final GlobalKey? buyKey;
  final GameState game;
  final Chain chain;
  final UnitFmt unit;
  final UpgradeType? focus;

  Widget _line(UpgradeType t, String name) {
    final lv = game.lv(t);
    final maxed = game.upgradeMaxed(t);
    final every = Upgrades.milestoneEvery(t);
    final locked = game.upgradeFeatureLocked(t);
    final spark = Upgrades.sparkOf(chain) == t;
    final effect = spark || maxed
        ? upgradeValue(t, lv, star: game.starKeep)
        : '${upgradeValue(t, lv, star: game.starKeep)} → ${upgradeValue(t, lv + 1, star: game.starKeep)}';
    return _LevelPulse(
      type: t,
      level: lv,
      label: lvText(lv),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: _AmountTap(
                game: game,
                type: t,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _NameChevron('$name  ${lvText(lv)}', on: !locked && !maxed),
                    FitLine.oneLine(effect, style: _kEffect),
                    if (every != null && !locked && !maxed) ...[
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: (lv % every) / every,
                          minHeight: 4,
                          backgroundColor: const Color(0xFFEDE3CC),
                          color: const Color(0xFFF2B53A),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            _UpgradeBuy(
              key: spark ? null : buyKey,
              game: game,
              type: t,
              unit: unit,
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final power = Upgrades.powerOf(chain);
    final spark = Upgrades.sparkOf(chain);
    final def = Upgrades.of(power);
    final focused = focus == power || focus == spark;
    return _upgradeCard(
      focused: focused,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ArtImage(IconText.resolve(def.icon), size: 28),
              const SizedBox(width: 6),
              Expanded(
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: HintLabel(
                    hint: tr('hint.chain'),
                    child: FitLine(
                      chainName(chain),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ),
              ),
            ],
          ),
          _line(power, tr('upgrade.powerShort')),
          if (!game.upgradeHidden(spark) && _soon(game, spark)) ...[
            const Divider(height: 4, color: Color(0xFFF3EAD6)),
            _line(spark, tr('upgrade.sparkShort')),
          ],
        ],
      ),
    );
  }
}

/// 아직 안 연 사슬: 점선 한 줄 (그림 · 이름 · 여는 값).
class _ClosedChainRow extends StatelessWidget {
  const _ClosedChainRow({
    super.key,
    required this.game,
    required this.chain,
    required this.unit,
    this.focused = false,
  });
  final GameState game;
  final Chain chain;
  final UnitFmt unit;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final t = Upgrades.powerOf(chain);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      padding: const EdgeInsets.fromLTRB(10, 5, 10, 5),
      decoration: BoxDecoration(
        color: focused ? const Color(0xFFFFF6D8) : const Color(0xFFFFF8EA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: focused ? const Color(0xFFF2B53A) : const Color(0xFFE3CFA4),
          width: focused ? 3 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: 0.75,
            child: ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 28),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _AmountTap(
              game: game,
              type: t,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitLine.oneLine(
                    chainName(chain),
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF7C6A52),
                    ),
                  ),
                  // 어디서 열리는지 (D-322: '열면 수입 +' 와 '바구니' 자물쇠만 있어 뜻을 몰랐다)
                  FitLine.oneLine(
                    game.upgradeBasketLocked(t)
                        ? tr('upgrade.chainAt', {
                            'area': _basketAreaName(chain),
                          })
                        : tr('upgrade.chainClosed'),
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFFB0640A),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          _UpgradeBuy(game: game, type: t, unit: unit),
        ],
      ),
    );
  }
}

/// 편의 강화 (수익 · 에너지 · 오프라인 · 자동): 한 카드에 한 줄씩 (D-182).
class _UtilityCard extends StatelessWidget {
  const _UtilityCard({
    required this.game,
    required this.unit,
    this.focus,
    this.focusKey,
  });
  final GameState game;
  final UnitFmt unit;
  final UpgradeType? focus;
  final GlobalKey? focusKey;

  static const types = [
    UpgradeType.orderStars,
    UpgradeType.income,
    UpgradeType.energyRegen,
    UpgradeType.offlineCap,
    UpgradeType.autoMerge,
    UpgradeType.autoSpawn,
  ];

  Widget _row(UpgradeType t) {
    final lv = game.lv(t);
    final maxed = game.upgradeMaxed(t);
    final every = Upgrades.milestoneEvery(t);
    final title = '${upgradeTitle(t)}  ${lvText(lv)}';
    return _LevelPulse(
      key: t == focus ? focusKey : null,
      type: t,
      level: lv,
      label: lvText(lv),
      child: Container(
        decoration: t == focus
            ? BoxDecoration(
                color: const Color(0xFFFFF6D8),
                borderRadius: BorderRadius.circular(10),
              )
            : null,
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 30),
            const SizedBox(width: 8),
            Expanded(
              child: _AmountTap(
                game: game,
                type: t,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _NameChevron(title, on: !maxed),
                    FitLine.oneLine(
                      maxed
                          ? upgradeValue(t, lv, star: game.starKeep)
                          : '${upgradeValue(t, lv, star: game.starKeep)} → ${upgradeValue(t, lv + 1, star: game.starKeep)}',

                      style: _kEffect,
                    ),
                    if (every != null && !maxed) ...[
                      const SizedBox(height: 3),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: (lv % every) / every,
                          minHeight: 4,
                          backgroundColor: const Color(0xFFEDE3CC),
                          color: const Color(0xFFF2B53A),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // 자동 놓기 켜기/끄기 (에너지를 아끼고 싶을 때)
            if (t == UpgradeType.autoSpawn && lv > 0)
              GameToggle(
                value: game.autoSpawnOn,
                onChanged: game.setAutoSpawn,
                width: 46,
              ),
            const SizedBox(width: 8),
            _UpgradeBuy(game: game, type: t, unit: unit),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final shown = [
      for (final t in types.where((t) => _soon(game, t)))
        if (!game.upgradeHidden(t)) t,
    ];
    return _upgradeCard(
      child: Column(
        children: [
          for (var i = 0; i < shown.length; i++) ...[
            if (i > 0) const Divider(height: 4, color: Color(0xFFF3EAD6)),
            _row(shown[i]),
          ],
        ],
      ),
    );
  }
}

/// 강화를 사면 칸이 금빛으로 한 번 반짝 · 살짝 커지고, 새 단계가 위로 떠오른다 (D-163).
/// 칸을 처음 그릴 때(창을 열 때)는 움직이지 않는다: 단계가 오를 때만.
class _LevelPulse extends StatefulWidget {
  const _LevelPulse({
    super.key,
    required this.type,
    required this.level,
    required this.label,
    required this.child,
  });
  final UpgradeType type;
  final int level;
  final String label;
  final Widget child;

  @override
  State<_LevelPulse> createState() => _LevelPulseState();
}

class _LevelPulseState extends State<_LevelPulse>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void didUpdateWidget(_LevelPulse old) {
    super.didUpdateWidget(old);
    if (widget.type == old.type && widget.level > old.level) {
      _c.forward(from: 0);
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
    child: widget.child,
    builder: (context, child) {
      final v = _c.value;
      // 쉬는 때도 같은 모양(Stack · Transform · DecoratedBox)으로 둔다 (D-188): 예전엔 그냥 child 를
      // 돌려줘 단계가 오를 때마다 안쪽 버튼이 새로 만들어졌고, 꾹 누르기가 한 번 사고 끊겼다.
      final still = v == 0 || v == 1;
      // 0~0.25: 커지며 금빛, 0.25~1: 천천히 돌아온다
      final k = v < 0.25 ? v / 0.25 : 1 - (v - 0.25) / 0.75;
      final glow = Curves.easeOut.transform(k.clamp(0.0, 1.0));
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Transform.scale(
            scale: 1 + 0.035 * glow,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFFC93C)
                        .withValues(alpha: 0.75 * glow),
                    blurRadius: 18 * glow,
                    spreadRadius: 2 * glow,
                  ),
                ],
              ),
              child: child,
            ),
          ),
          // 새 단계가 칸 위로 떠오른다
          if (!still)
            Positioned(
              left: 0,
              right: 0,
              top: 6 - 34 * Curves.easeOut.transform(v),
              child: IgnorePointer(
                child: Opacity(
                  opacity: v < 0.7 ? 1 : (1 - (v - 0.7) / 0.3),
                  child: Center(
                    child: Stack(
                      children: [
                        Text(
                          '${widget.label}!',
                          style: TextStyle(
                            fontSize: 22,
                            height: 1,
                            foreground: Paint()
                              ..style = PaintingStyle.stroke
                              ..strokeWidth = 4
                              ..color = const Color(0xFFB8860B),
                          ),
                        ),
                        Text(
                          '${widget.label}!',
                          style: const TextStyle(
                            fontSize: 22,
                            height: 1,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );
}

// ---------------------------------------------------------------- 꾸미기

/// 꾸미기 창 (D-245): 정원 창이 보고 있는 구역 것 (지난 구역 · 이벤트 정원 포함). 기본은 지금 구역.
Future<void> showDecorSheet(
  BuildContext context,
  GameState game, {
  int? view,
  ValueChanged<int>? onView,
}) {
  // 창 안에서 다른 정원으로 바꿔 보기 (D-249): 지난 구역 · 지금 구역 · 꾸밀 수 있는 이벤트 정원
  final sel = ValueNotifier<int>(view ?? game.currentArea);
  List<int> order() => [
    for (var a = 0; a <= game.currentArea; a++) a,
    for (final g in game.eventGardensVisible)
      if (game.editable(g.view)) g.view,
    // 졸업 정원은 맨 끝 갈래 (D-271): 장식을 사는 곳이 아니라 놓는 곳이라 바로가기만
    if (game.fieldOpen) FieldGarden.view,
  ];
  final handKey = GlobalKey();
  return showGameSheet(context, Listenable.merge([game, sel]), () {
    final list = order();
    if (!list.contains(sel.value)) sel.value = game.currentArea;
    final at = sel.value;
    void step(int d) {
      final j = list.indexOf(at) + d;
      if (j < 0 || j >= list.length) return;
      sfx(Sfx.tap);
      sel.value = list[j];
      onView?.call(list[j]);
    }

    if (at == FieldGarden.view) {
      return SheetFrame(
        title: '[[decorate]] ${tr('menu.decorate')}',
        wallet: ['[[star]]${fmt(game.stars.toDouble())}'],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _GardenBanner(
              game: game,
              at: at,
              built: game.field.length,
              total: FieldGarden.maxPieces,
              onLeft: list.indexOf(at) > 0 ? () => step(-1) : null,
              onRight: list.indexOf(at) < list.length - 1
                  ? () => step(1)
                  : null,
            ),
            const SizedBox(height: 10),
            IconText(
              game.fieldTheme != null && !game.fieldThemeClaimed
                  ? '${tr('fieldTheme.tag')}\n${tr(game.fieldTheme!.nameKey)}'
                  : tr('field.empty'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
            const SizedBox(height: 14),
            FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(double.infinity, 56),
                ),
                'button_gold',
              ),
              onPressed: () => showFieldEditor(context, game),
              child: IconText(
                '[[party]] ${tr('field.open')}',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      );
    }
    final area = Garden.areaAt(at);
    final done = [
      for (var i = 0; i < area.decor.length; i++)
        if (game.isPlaced(at, i)) i,
    ].length;

    // 첫 정원에서 멈춰 있으면 놓을 수 있는 첫 장식을 손으로 짚는다 (D-389)
    final hand = at == game.currentArea && game.hintsOn
        ? [
            for (var i = 0; i < area.decor.length; i++)
              if (game.canPlaceAt(at, i)) i,
          ].firstOrNull
        : null;
    // 정원의 마지막 조각은 랜드마크 (D-394). 이벤트 정원 · 되풀이 구역에는 없다
    final reg = EventGardens.byView(at) == null;
    final built = reg ? game.areaBuilt(at) : done;
    final total = reg ? game.areaTotal(at) : area.decor.length;
    final due = at == game.currentArea && game.landmarkDue;
    final landmark = reg && Landmarks.idOf(at) != null
        ? _LandmarkDecorRow(
            game: game,
            at: at,
            buyKey: due && game.canBuildLandmark(at) && game.hintsOn
                ? handKey
                : null,
          )
        : null;

    // 바꾸기 줄이 있으면 이름은 그 줄에 (제목과 겹치지 않게)
    final frame = SheetFrame(
      title: '[[decorate]] ${tr('menu.decorate')}',
      // 몇 개 놓았는지는 아래 막대가 말해 준다 (D-323: 같은 숫자가 두 번이었다)
      wallet: ['[[star]]${fmt(game.stars.toDouble())}'],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (at == game.currentArea && game.areaLocked)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: IconText(
                tr('decor.areaLocked', {'n': game.areaRequiredLevel}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Color(0xFFB0640A)),
              ),
            ),
          _GardenBanner(
            game: game,
            at: at,
            built: built,
            total: total,
            low: hand != null || (due && game.hintsOn),
            onLeft: list.length > 1 && list.indexOf(at) > 0
                ? () => step(-1)
                : null,
            onRight: list.length > 1 && list.indexOf(at) < list.length - 1
                ? () => step(1)
                : null,
          ),
          const SizedBox(height: 10),
          if (at == game.currentArea) _DecorBulkButton(game: game),
          if (game.bedsOpen(at)) _BedBar(game: game, at: at),
          if (due) ?landmark,
          _DecorGrid(
            game: game,
            area: area,
            at: at,
            hand: hand,
            handKey: handKey,
          ),
          if (!due) ?landmark,
        ],
      ),
    );
    return IdleHand(
      target: () => hand == null && !(due && game.canBuildLandmark(at))
          ? null
          : (handKey, game.inFirstYard ? 4 : 10, 'idle.place'),
      child: frame,
    );
  }).whenComplete(sel.dispose);
}

/// 다 꾸민 정원의 꾸미기 창: 화단을 얼마나 가꿨는지 한 줄. 심는 버튼은 장식 카드마다 (D-427).
class _BedBar extends StatelessWidget {
  const _BedBar({required this.game, required this.at});
  final GameState game;
  final int at;

  @override
  Widget build(BuildContext context) {
    final steps = game.bedSteps(at);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, c) => Row(
              children: [
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: c.maxWidth * 0.55),
                  child: HintLabel(
                    hint: tr('hint.bed'),
                    child: FitLine.oneLine(
                      tr('bed.title'),
                      style: const TextStyle(
                        fontSize: 17,
                        color: Color(0xFF5A3A1E),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: LinearProgressIndicator(
                    value: steps / FlowerBeds.perArea,
                    minHeight: 10,
                    color: const Color(0xFFF2B93A),
                    backgroundColor: const Color(0xFFE6DCC4),
                    borderRadius: BorderRadius.circular(5),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$steps/${FlowerBeds.perArea}',
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF5A3A1E),
                  ),
                ),
              ],
            ),
          ),
          if (steps == 0)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: FitLine.oneLine(
                tr('bed.lead'),
                style: const TextStyle(fontSize: 14, color: Color(0xFF8A5A1E)),
              ),
            ),
        ],
      ),
    );
  }
}

/// 장식 카드의 심기 버튼. 창을 닫지 않고 그 자리에서 꽃이 핀다.
class _BedButton extends StatelessWidget {
  const _BedButton({required this.game, required this.at, required this.slot});
  final GameState game;
  final int at, slot;

  @override
  Widget build(BuildContext context) {
    final cost = game.bedCost(at, slot);
    if (cost == null) {
      return Container(
        height: 42,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFFFF0BE),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE0A93A), width: 1.5),
        ),
        child: FitLine.oneLine(
          tr('bed.gold'),
          style: const TextStyle(fontSize: 15, color: Color(0xFF8A5A10)),
        ),
      );
    }
    final can = game.stars >= cost;
    return CostButton(
      width: double.infinity,
      height: 42,
      frame: 'button_gold',
      label: '${tr('bed.plant')} [[star]]${fmt(cost.toDouble())}',
      why: whyStars(game, cost),
      onPressed: can
          ? () {
              if (!game.growBed(at, slot)) return;
              sfx(Sfx.place);
              haptic(game.bedCost(at, slot) == null ? Haptic.big : Haptic.tap);
              if (game.bedSteps(at) == FlowerBeds.perArea) sfx(Sfx.area);
            }
          : null,
    );
  }
}

/// 꾸미기 한 번에 (D-287): 싼 것부터 별이 되는 만큼. 놓을 수 있는 장식이 2개 이상일 때만.
class _DecorBulkButton extends StatelessWidget {
  const _DecorBulkButton({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final plan = game.bulkDecorPlan;
    if (plan.length < 2) return const SizedBox.shrink();
    final left = Garden.slotsPerArea - game.placed.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
              'button_gold',
            ),
            onPressed: () {
              sfx(Sfx.tap);
              Navigator.of(context).pop();
              game.placeAllDecor();
            },
            child: FitLine(
              '[[star]] ${fmt(game.bulkDecorCost.toDouble())} · '
              '${tr(plan.length == left ? 'decor.bulkAll' : 'decor.bulkSome', {'n': plan.length})}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
          ),
          const SizedBox(height: 4),
          IconText(
            tr('decor.bulkNote'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF6B5A44)),
          ),
        ],
      ),
    );
  }
}

/// 꾸미기 창의 랜드마크 줄 (D-394): 정원을 완성하는 마지막 조각이라 금빛으로.
class _LandmarkDecorRow extends StatelessWidget {
  const _LandmarkDecorRow({required this.game, required this.at, this.buyKey});
  final GameState game;
  final int at;
  final GlobalKey? buyKey;

  @override
  Widget build(BuildContext context) {
    final lv = game.landmarkLevel(at);
    final open = game.landmarkOpen(at);
    final cost = game.landmarkBuildStars(at);
    final name = tr('landmark.${Landmarks.idOf(at)}');
    final bg = Art.areaBackground(Garden.areaAt(at));
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: RoundFrame(
        radius: 16,
        width: 3,
        line: lv > 0 ? const Color(0xFFA9C99A) : const Color(0xFFE0A93A),
        color: lv > 0 ? const Color(0xFFEFF6E9) : const Color(0xFFFFF6D8),
        child: Column(
          children: [
            SizedBox(
              height: 148,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (bg.available)
                    Opacity(
                      opacity: lv > 0 ? 1 : .7,
                      child: Image.asset(
                        bg.path,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, .1),
                        cacheWidth: 900,
                      ),
                    ),
                  Center(
                    child: open && lv == 0
                        ? GlowHalo(
                            size: 150,
                            child: ArtImage(
                              Art.landmark(at, game.landmarkLook(at)),
                              size: 132,
                            ),
                          )
                        : ArtImage(
                            Art.landmark(at, game.landmarkLook(at)),
                            size: 132,
                          ),
                  ),
                  if (lv > 0)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: ArtImage(Art.icon('check'), size: 28),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 10, 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FitLine(
                          name,
                          maxLines: 2,
                          style: const TextStyle(fontSize: 18),
                        ),
                        FitLine(
                          lv > 0
                              ? tr('landmark.lv', {'n': lv})
                              : tr(open ? 'landmark.finish' : 'landmark.after'),
                          maxLines: 2,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF8A5A10),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (lv == 0) ...[
                    const SizedBox(width: 8),
                    CostButton(
                      key: buyKey,
                      height: 46,
                      width: 118,
                      label: '[[star]] ${fmt(cost.toDouble())}',
                      why: open ? whyStars(game, cost) : tr('landmark.after'),
                      onPressed: game.canBuildLandmark(at)
                          ? () {
                              sfx(Sfx.tap);
                              raiseLandmark(context, game, at);
                            }
                          : null,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 꾸미기 창 맨 위: 지금 이 정원의 모습. 이름 · 몇 개 놓았는지 · 다른 정원으로 가는 화살표.
class _GardenBanner extends StatelessWidget {
  const _GardenBanner({
    required this.game,
    required this.at,
    required this.built,
    required this.total,
    this.onLeft,
    this.onRight,
    this.low = false,
  });

  /// 손으로 짚어 주는 동안은 낮게 (장식 카드의 버튼이 첫 화면에 보이게).
  final bool low;
  final GameState game;
  final int at, built, total;
  final VoidCallback? onLeft, onRight;

  @override
  Widget build(BuildContext context) {
    Widget arrow(String icon, VoidCallback? tap) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: tap,
      child: SizedBox(
        width: 48,
        height: 52,
        child: tap == null
            ? null
            : Center(
                child: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: const Color(0xF2FFFBF0),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF7A5230),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: ArtImage(Art.icon(icon), size: 22),
                ),
              ),
      ),
    );
    return RoundFrame(
      radius: 18,
      width: 2.5,
      line: const Color(0xFF7A5230),
      color: Colors.white,
      child: Column(
        children: [
          AspectRatio(
            aspectRatio: low || MediaQuery.sizeOf(context).height < 700
                ? 2.3
                : GardenScene.aspect,
            child: Stack(
              fit: StackFit.expand,
              children: [
                IgnorePointer(
                  child: GardenScene(
                    key: ValueKey('decor-$at'),
                    game: game,
                    area: at,
                    radius: 0,
                    showEmptySlots: false,
                    onSlotTap: (_) {},
                    onVisitorTap: () {},
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: arrow('arrow_left', onLeft),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: arrow('arrow_right', onRight),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 9),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FitLine.oneLine(
                        areaName(Garden.areaAt(at)),
                        style: const TextStyle(
                          fontSize: 16,
                          color: Color(0xFF4E3B29),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      '$built/$total',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Color(0xFF4E7A2E),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                LinearProgressIndicator(
                  value: built / total,
                  minHeight: 8,
                  color: const Color(0xFF6DBB3A),
                  backgroundColor: const Color(0xFFE6DCC4),
                  borderRadius: BorderRadius.circular(4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 장식 카드 두 줄: 아직 못 놓은 것이 먼저, 놓은 것은 뒤로.
class _DecorGrid extends StatelessWidget {
  const _DecorGrid({
    required this.game,
    required this.area,
    required this.at,
    required this.hand,
    required this.handKey,
  });
  final GameState game;
  final AreaDef area;
  final int at;
  final int? hand;
  final GlobalKey handKey;

  @override
  Widget build(BuildContext context) {
    final slots = [
      for (final want in const [false, true])
        for (var i = 0; i < area.decor.length; i++)
          if (game.isPlaced(at, i) == want) i,
    ];
    return Column(
      children: [
        for (var r = 0; r < slots.length; r += 2)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                for (var k = r; k < r + 2; k++) ...[
                  if (k > r) const SizedBox(width: 8),
                  Expanded(
                    child: k < slots.length
                        ? _DecorCard(
                            game: game,
                            area: area,
                            at: at,
                            slot: slots[k],
                            buyKey: slots[k] == hand ? handKey : null,
                          )
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

/// 장식이 입은 디자인 표 (D-468): 기본은 연한 표, 고급 초록 · 특별 보라(세트 효과 칸과 같은 색) · 계절은 계절색.
class StyleTag extends StatelessWidget {
  const StyleTag(this.style, {super.key});
  final int style;

  static Color colorOf(int style) => switch (style) {
    1 => const Color(0xFF5E9E2C),
    2 => const Color(0xFF9A5FD0),
    3 => const Color(0xFF3F8FCB),
    4 => const Color(0xFFDB6A98),
    5 => const Color(0xFFDB8410),
    6 => const Color(0xFFBF5F26),
    _ => const Color(0xFFCDBB98),
  };

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
    decoration: BoxDecoration(
      color: style == 0 ? const Color(0xF2FFFBF0) : colorOf(style),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: style == 0 ? colorOf(0) : Colors.white,
        width: 1.5,
      ),
    ),
    child: Text(
      tr('style.$style'),
      style: TextStyle(
        fontSize: 13,
        height: 1.1,
        color: style == 0 ? const Color(0xFF6B5638) : Colors.white,
      ),
    ),
  );
}

class _DecorCard extends StatelessWidget {
  const _DecorCard({
    required this.game,
    required this.area,
    required this.at,
    required this.slot,
    this.buyKey,
  });
  final GameState game;
  final AreaDef area;
  final GlobalKey? buyKey;
  final int at;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final d = area.decor[slot];
    final placed = game.isPlaced(at, slot);
    // 지난 정원에서는 지금 정원의 자리로 재므로, 놓은 것은 먼저 뺀다
    final can = !placed && game.canPlaceAt(at, slot);
    final yardFirst =
        at != 0 ||
        !List.generate(slot, (i) => i).any((i) => !game.isPlaced(at, i));
    final fid = EventGardens.byView(at) != null || at != game.currentArea
        ? null
        : game.friendFor(at, slot);
    final newFriend = fid != null && !placed && yardFirst;
    final bg = Art.areaBackground(area);
    return RoundFrame(
      radius: 16,
      width: can ? 2.5 : 2,
      line: can
          ? const Color(0xFFE9A92B)
          : placed
          ? game.styleOf(at, slot) > 0
                ? StyleTag.colorOf(game.styleOf(at, slot))
                : const Color(0xFFA9C99A)
          : const Color(0xFFE2D3B5),
      color: placed ? const Color(0xFFEFF6E9) : Colors.white,
      child: Column(
        children: [
          SizedBox(
            height: 96,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (bg.available)
                  Opacity(
                    opacity: placed ? 1 : .55,
                    child: Image.asset(
                      bg.path,
                      fit: BoxFit.cover,
                      alignment: const Alignment(-.2, .35),
                      cacheWidth: 500,
                    ),
                  ),
                LayoutBuilder(
                  builder: (_, c) => BedRing(
                    stage: game.bedsOpen(at) ? game.bedOf(at, slot) : 0,
                    width: 104,
                    left: (c.maxWidth - 104) / 2,
                    top: 42,
                    child: Center(
                      child: ArtImage(
                        Art.decor(d, style: game.styleOf(at, slot)),
                        size: 82,
                      ),
                    ),
                  ),
                ),
                if (newFriend)
                  Positioned(
                    left: 5,
                    top: 5,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(3, 2, 8, 2),
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFBF0),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          ArtImage(Art.friend(Friends.byId(fid)), size: 24),
                          const SizedBox(width: 3),
                          Text(
                            friendName(fid),
                            style: const TextStyle(
                              fontSize: 13,
                              color: Color(0xFF4E3B29),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                // 지금 입은 디자인 (D-468)
                if (placed && Art.decorStyles(d).length > 1)
                  Positioned(
                    left: 6,
                    top: 6,
                    child: StyleTag(game.styleOf(at, slot)),
                  ),
                if (placed)
                  Positioned(
                    right: 6,
                    top: 6,
                    child: ArtImage(Art.icon('check'), size: 26),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              children: [
                FitLine.oneLine(
                  decorName(d),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF4E3B29),
                  ),
                ),
                const SizedBox(height: 5),
                if (game.bedsOpen(at)) ...[
                  _BedButton(game: game, at: at, slot: slot),
                  const SizedBox(height: 5),
                ],
                if (placed)
                  Art.decorStyles(d).length > 1
                      ? Stack(
                          clipBehavior: Clip.none,
                          children: [
                            CostButton(
                              label: tr('style.change'),
                              frame: 'button_white',
                              width: double.infinity,
                              height: 42,
                              onPressed: () =>
                                  showStyleSheet(context, game, at, slot),
                            ),
                            if (game.designDot(at, slot))
                              const Positioned(
                                right: -3,
                                top: -3,
                                child: RedDot(),
                              ),
                          ],
                        )
                      : const SizedBox(height: 42)
                else
                  CostButton(
                    key: buyKey,
                    width: double.infinity,
                    height: 42,
                    label: game.lockedAt(at)
                        ? tr('common.lockedLevel', {
                            'n': game.areaRequiredLevel,
                          })
                        : '[[star]] ${UnitFmt.of([for (var i = 0; i < area.decor.length; i++) game.slotCost(at, i).toDouble()])(game.slotCost(at, slot))}',
                    why: game.lockedAt(at)
                        ? whyLevel(game, game.areaRequiredLevel)
                        : whyStars(game, game.slotCost(at, slot)),
                    onPressed: can
                        ? () {
                            sfx(Sfx.tap);
                            Navigator.of(context).pop();
                            Future.delayed(
                              const Duration(milliseconds: 280),
                              () => game.placeAt(at, slot),
                            );
                          }
                        : null,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 장식 디자인

/// 장식 디자인 고르기: 기본 · 고급(코인) · 특별(다이아). 산 디자인은 언제든 무료로 바꿔 놓는다.
Future<void> showStyleSheet(
  BuildContext context,
  GameState game,
  int area,
  int slot,
) => _styleSheet(
  context,
  game,
  area,
  slot,
).then((_) => game.seeStyles(area, slot));

Future<void> _styleSheet(
  BuildContext context,
  GameState game,
  int area,
  int slot,
) => showGameSheet(context, game, () {
  final d = Garden.areaAt(area).decor[slot];
  final season = game.seasonStyleNow;
  // 시즌 디자인은 지금 시즌 것 + 이미 산 지난 시즌 것만
  final styles = [
    for (final s in Art.decorStyles(d))
      if (!Garden.isSeasonStyle(s) ||
          s == season ||
          game.ownsStyle(area, slot, s))
        s,
  ];
  // 이 구역에서 지금 시즌 그림이 있는 자리들 (세트 할인)
  final setSlots = [
    for (var i = 0; i < Garden.slotsPerArea; i++)
      if (Art.decorStyle(Garden.areaAt(area).decor[i], season).available) i,
  ];
  final cols = styles.length <= 3 ? styles.length : 2;
  final rows = <List<int>>[
    for (var i = 0; i < styles.length; i += cols)
      styles.sublist(i, min(i + cols, styles.length)),
  ];
  return SheetFrame(
    title: tr('style.title', {'name': decorName(d)}),
    icon: 'decorate',
    wallet: [
      '[[coin]]${fmt(game.coins)}',
      '[[diamond]]${fmt(game.gems.toDouble())}',
    ],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final r in rows) ...[
          Row(
            children: [
              for (final st in r)
                Expanded(
                  child: _StyleCard(
                    game: game,
                    area: area,
                    slot: slot,
                    style: st,
                  ),
                ),
              for (var k = r.length; k < cols; k++) const Spacer(),
            ],
          ),
          const SizedBox(height: 8),
        ],
        if (game.setEffectAt(area) != null)
          _SetEffectBox(game: game, area: area),
        // 계절 컬렉션: 지금 시즌 (그림이 있는 구역만)
        if (setSlots.length >= 2)
          _SeasonBox(game: game, area: area, style: season),
        if (setSlots.length >= 2 && !game.ownsSeasonSet(area, setSlots))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(minimumSize: const Size(0, 46)),
                'button_purple',
              ),
              onPressed: () async {
                final go = await confirmPurchase(
                  context,
                  art: Art.icon('season_fx'),
                  title: tr('style.$season'),
                  price: '[[diamond]] ${game.seasonSetPrice(area, setSlots)}',
                );
                if (!go || !context.mounted) return;
                if (game.buySeasonSet(area, setSlots) == StyleResult.ok) {
                  sfx(Sfx.unlock);
                } else {
                  sfx(Sfx.error);
                  TopToast.show(context, tr('style.noGems'));
                }
              },
              child: FitLine(
                tr('style.seasonSet', {
                  'season': tr('style.$season'),
                  'n': [
                    for (final i in setSlots)
                      if (!game.ownsStyle(area, i, season)) i,
                  ].length,
                  'cost': game.seasonSetPrice(area, setSlots),
                }),
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
        IconText(
          tr('style.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    ),
  );
});

/// 세트 효과 글자: 에너지 통 +5 · 에너지 회복 +5% · 오프라인 최대 +60분 …
String setEffectText(SetEffect e, double v) {
  String dec(double x) => x.toStringAsFixed(
    (x - x.roundToDouble()).abs() < 0.05 ? 0 : (x < 1 ? 2 : 1),
  );
  final n = switch (e) {
    SetEffect.energyCap || SetEffect.offline => dec(v),
    _ => dec(v * 100),
  };
  return tr('set.effect.${e.name}', {'v': n});
}

/// 효과 카드 공통 (D-249): 제목 + 오른쪽 큰 값 캡슐, 아래로 진행 줄들, 맨 아래 작은 설명.
class _EffectCard extends StatelessWidget {
  const _EffectCard({
    required this.title,
    required this.value,
    required this.tint,
    required this.ink,
    required this.children,
    this.footer,
    this.hint,
  });
  final String title;

  /// 제목 옆 물음표의 한 줄 설명 (D-325).
  final String? hint;
  final String value;
  final Color tint;
  final Color ink;
  final List<Widget> children;
  final String? footer;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: tint, width: 2),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 좁으면(320 폭) 값 캡슐을 제목 아래로 (글자가 줄어들지 않게)
        LayoutBuilder(
          builder: (context, c) {
            final name = FitLine(
              title,
              maxLines: 2,
              style: const TextStyle(fontSize: 16, color: Color(0xFF4A3A28)),
            );
            final head = hint == null
                ? name
                : Align(
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: HintLabel(hint: hint!, child: name),
                  );
            final pill = Container(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 5),
              decoration: BoxDecoration(
                color: ink,
                borderRadius: BorderRadius.circular(12),
              ),
              child: FitLine.oneLine(
                value,
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            );
            if (value.isEmpty) return head; // 아직 받는 효과가 없으면 +0 을 쓰지 않는다
            if (c.maxWidth < 300) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [head, const SizedBox(height: 6), pill],
              );
            }
            return Row(
              children: [
                Expanded(child: head),
                const SizedBox(width: 8),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: c.maxWidth * 0.55),
                  child: pill,
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 10),
        ...children,
        if (footer != null) ...[
          const SizedBox(height: 4),
          HintLabel(
            hint: tr('hint.decorScore'),
            child: IconText(
              footer!,
              style: const TextStyle(fontSize: 14, color: Color(0xFF8A7458)),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 진행 줄: 이름 · n/8, 칸 8개 막대, 한 줄 설명 (D-249).
class _EffectTrack extends StatelessWidget {
  const _EffectTrack({
    required this.label,
    required this.have,
    required this.color,
    required this.note,
    this.done = false,
  });
  final String label;
  final int have;
  final Color color;
  final String note;
  final bool done;

  @override
  Widget build(BuildContext context) {
    const n = Garden.slotsPerArea;
    const ink = Color(0xFF4A3A28);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FitLine.oneLine(
                  label,
                  style: const TextStyle(fontSize: 15, color: ink),
                ),
              ),
              Text(
                '${min(have, n)}/$n',
                style: TextStyle(
                  fontSize: 15,
                  color: done ? Palette.primary : ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              for (var i = 0; i < n; i++)
                Expanded(
                  child: Container(
                    height: 10,
                    margin: EdgeInsets.only(left: i == 0 ? 0 : 3),
                    decoration: BoxDecoration(
                      color: i < have ? color : const Color(0xFFECE3D2),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 5),
          IconText(
            note,
            style: TextStyle(
              fontSize: 13.5,
              color: done ? Palette.primary : const Color(0xFF6B5A44),
            ),
          ),
        ],
      ),
    );
  }
}

/// 구역 세트 효과 (D-046, 모양 D-249): 지금 받는 효과를 크게, 고급 · 특별 세트 진행을 칸 막대로.
class _SetEffectBox extends StatelessWidget {
  const _SetEffectBox({required this.game, required this.area});
  final GameState game;
  final int area;

  @override
  Widget build(BuildContext context) {
    final e = game.setEffectAt(area)!;
    final p = game.setProgress(area);
    final tier = game.setTier(area);
    String v(double x) => setEffectText(e, x).split('+').last;
    _EffectTrack track(String label, bool special, int have, bool done) =>
        _EffectTrack(
          label: label,
          have: have,
          done: done,
          color: special ? const Color(0xFFB07CE0) : const Color(0xFF8BC34A),
          note: done
              ? tr('set.trackDone', {
                  'b': v(DecorSets.setPart(e, special: special)),
                })
              // 다 모았을 때의 값만 (D-323: '하나마다 +0.13' 은 무슨 뜻인지 알 수 없었다)
              : tr('set.each', {
                  'v': setEffectText(
                    e,
                    DecorSets.piece(e, special: special) * Garden.slotsPerArea +
                        DecorSets.setPart(e, special: special),
                  ),
                }),
        );
    return _EffectCard(
      title: tr('set.title', {'area': areaName(Garden.areaAt(area))}),
      value: game.setBonus(e) > 0 ? setEffectText(e, game.setBonus(e)) : '',
      tint: const Color(0xFFCFE3B8),
      ink: Palette.primary,
      footer: game.decorScore <= 0
          ? null
          : tr('set.scoreShort', {
              'score': game.decorScore.toStringAsFixed(1),
              'pct': (game.decorScore * DecorSets.incomePerPoint * 100)
                  .toStringAsFixed(1),
            }),
      children: [
        track(tr('set.premium'), false, p.premium, tier >= 1),
        track(tr('set.special'), true, p.special, tier == 2),
      ],
    );
  }
}

/// 계절 컬렉션 (D-063, 모양 D-249): 이 구역의 시즌 장식 n/8, 하나마다 코인 보상 +0.1%, 다 모으면 더 + 계절 풍경.
class _SeasonBox extends StatelessWidget {
  const _SeasonBox({
    required this.game,
    required this.area,
    required this.style,
  });
  final GameState game;
  final int area;
  final int style;

  @override
  Widget build(BuildContext context) {
    final have = game.seasonSetOwned(area, style);
    final done = game.seasonSetComplete(area, style);
    final on = game.landscapeOf(area) == style;
    String pct(double v) => (v * 100).toStringAsFixed(1);
    final now =
        have * Garden.seasonPieceBonus +
        (done ? Garden.seasonCompleteBonus : 0);
    return _EffectCard(
      title: tr('season.box', {'season': tr('style.$style')}),
      hint: tr('hint.reward'),
      value: now > 0 ? tr('season.pill', {'v': pct(now)}) : '',
      tint: const Color(0xFFDCC8EE),
      ink: const Color(0xFF8A5CC0),
      children: [
        _EffectTrack(
          label: tr('season.track', {'season': tr('style.$style')}),
          have: have,
          done: done,
          color: const Color(0xFFB07CE0),
          note: done
              ? tr(on ? 'season.boxOn' : 'season.boxPlace')
              : tr('season.each', {
                  'v': pct(
                    Garden.seasonPieceBonus * Garden.slotsPerArea +
                        Garden.seasonCompleteBonus,
                  ),
                }),
        ),
      ],
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({
    required this.game,
    required this.area,
    required this.slot,
    required this.style,
  });
  final GameState game;
  final int area;
  final int slot;
  final int style;

  @override
  Widget build(BuildContext context) {
    final d = Garden.areaAt(area).decor[slot];
    final current = game.styleOf(area, slot) == style;
    final owned = game.ownsStyle(area, slot, style);
    final label = owned
        ? (current ? tr('style.using') : tr('style.use'))
        : style == 1
        ? '[[coin]] ${fmt(game.styleCost(area, slot))}'
        : Garden.isSeasonStyle(style)
        ? '[[diamond]] ${Garden.seasonGems}'
        : '[[diamond]] ${game.styleGemsAt(area)}';
    // 살 수 없으면(코인 · 다이아 부족) 흐린 버튼
    final affordable =
        owned ||
        (style == 1
            ? game.coins >= game.styleCost(area, slot)
            : game.gems >=
                  (Garden.isSeasonStyle(style)
                      ? Garden.seasonGems
                      : game.styleGemsAt(area)));
    // 이 디자인이 속한 세트를 몇 개 모았는지 (효과는 아래 세트 칸에서 한 번만, D-323)
    final have = Garden.isSeasonStyle(style)
        ? game.seasonSetOwned(area, style)
        : game.setEffectAt(area) == null
        ? 0
        : style == 1
        ? game.setProgress(area).premium
        : game.setProgress(area).special;
    final String? effect = Garden.isSeasonStyle(style)
        ? '${tr('season.track', {'season': tr('style.$style')})} $have/${Garden.slotsPerArea}'
        : (style == 1 || style == 2) && game.setEffectAt(area) != null
        ? '${tr(style == 1 ? 'set.premium' : 'set.special')} ${min(have, Garden.slotsPerArea)}/${Garden.slotsPerArea}'
        : null;
    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: current ? const Color(0xFFE6F2DC) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: current ? Palette.accent : const Color(0xFFE2D3B5),
          width: current ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        children: [
          StyleTag(style),
          const SizedBox(height: 4),
          ArtImage(
            style == 0 ? Art.decor(d) : Art.decorStyle(d, style),
            size: 72,
          ),
          // 효과 글은 두 줄까지 (D-200: 'Recarga de energía…' 가 한 줄 칸에서 잘렸다)
          SizedBox(
            height: 32,
            child: effect == null
                ? null
                : FitLine(
                    owned ? '[[check]] $effect' : effect,
                    maxLines: 2,
                    minScale: 0.85,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.1,
                      color: owned ? Palette.primary : const Color(0xFF8A7656),
                    ),
                  ),
          ),
          const SizedBox(height: 2),
          WhyTap(
            why: current
                ? tr('why.using')
                : affordable
                ? null
                : style == 1
                ? whyCoins(game, game.styleCost(area, slot))
                : whyGems(
                    game,
                    Garden.isSeasonStyle(style)
                        ? Garden.seasonGems
                        : game.styleGemsAt(area),
                  ),
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  // 글자가 짧아도('놓기') 알약 모양이 유지되게 최소 폭 (D-071)
                  minimumSize: const Size(104, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                current ? 'button_white' : 'button_green',
              ),
              onPressed: current || !affordable
                  ? null
                  : () async {
                      if (!owned) {
                        final go = await confirmPurchase(
                          context,
                          art: style == 0
                              ? Art.decor(d)
                              : Art.decorStyle(d, style),
                          title: tr('style.$style'),
                          price: label,
                        );
                        if (!go || !context.mounted) return;
                      }
                      switch (game.setStyle(area, slot, style)) {
                        case StyleResult.ok:
                          if (owned) {
                            sfx(Sfx.unlock);
                          } else {
                            // 새로 산 디자인은 크게 보여 준다 (D-229)
                            RewardPopup.showGoods(
                              context,
                              goods: [
                                Goods(
                                  Art.decorStyle(d, style),
                                  tr('style.$style'),
                                ),
                              ],
                              sub: tr('shop.styleNew', {'name': decorName(d)}),
                            );
                          }
                        case StyleResult.noCoins || StyleResult.noGems:
                          sfx(Sfx.error);
                          TopToast.show(
                            context,
                            tr(style == 1 ? 'style.noCoins' : 'style.noGems'),
                          );
                        case StyleResult.notPlaced:
                          break;
                      }
                    },
              child: FittedBox(
                child: IconText(label, style: const TextStyle(fontSize: 15)),
              ),
            ),
          ),
        ],
      ),
    );
    // 산 뒤 아직 안 쓴 디자인만 (D-231, D-322)
    final dot = game.styleNew(area, slot, style);
    if (!dot) return card;
    return Stack(
      clipBehavior: Clip.none,
      // 점이 카드 크기를 바꾸지 않게 (Stack 이 받은 폭을 카드에 그대로 넘긴다, D-077)
      fit: StackFit.passthrough,
      children: [
        card,
        const Positioned(right: 0, top: -4, child: RedDot()),
      ],
    );
  }
}

// ---------------------------------------------------------------- 친구 의상

Future<void> showOutfitSheet(
  BuildContext context,
  GameState game,
  FriendDef def,
) => _outfitSheet(context, game, def).then((_) => game.seeOutfits(def.id));

Future<void> _outfitSheet(
  BuildContext context,
  GameState game,
  FriendDef def,
) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('outfit.title', {'name': friendName(def.id)}),
    help: Explain.outfit,
    icon: 'outfit',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 옷이 늘어나면 3개씩(좁은 폰은 2개씩) 줄을 나눈다 (카드 · 이름이 작아지지 않게)
        LayoutBuilder(
          builder: (context, c) {
            final per = c.maxWidth < 330 ? 2 : 3;
            final all = <OutfitDef?>[null, ...Art.outfitsFor(def)];
            return Column(
              children: [
                for (var i = 0; i < all.length; i += per) ...[
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final o in all.skip(i).take(per))
                        Expanded(
                          child: _OutfitCard(game: game, def: def, outfit: o),
                        ),
                      for (var k = all.skip(i).take(per).length; k < per; k++)
                        const Spacer(),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            );
          },
        ),
        IconText(
          tr('outfit.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    ),
  ),
);

class _OutfitCard extends StatelessWidget {
  const _OutfitCard({
    required this.game,
    required this.def,
    required this.outfit,
  });
  final GameState game;
  final FriendDef def;
  final OutfitDef? outfit;

  @override
  Widget build(BuildContext context) {
    final id = outfit?.id;
    final current = game.outfitOf(def.id) == id;
    final owned = id == null || game.ownsOutfit(def.id, id);
    final gift = id == null ? null : Dress.outfit(def.id, id);
    final label = owned
        ? (current ? tr('outfit.using') : tr('outfit.wear'))
        : outfit!.limited
        // 회차 기념품 옷 (D-265): 몇 번째 재단장에 받는지 · 꾸미기 선물 옷 (D-446): 받는 조건
        ? gift != null
              ? dressNeedText(gift)
              : (Renewal.keepsakeOutfit(def.id, outfit!.id) != null
                    ? tr('outfit.keepsake', {
                        'n': Renewal.keepsakeOutfit(def.id, outfit!.id)!.done,
                      })
                    : tr('outfit.limited'))
        : !outfit!.onSaleIn(Season.month)
        ? tr('outfit.offSeason', {
            'from': outfit!.months!.first,
            'to': outfit!.months!.last,
          })
        : '[[diamond]] ${outfit!.gems}';
    // 지금 판매 중인 계절 옷: 왼쪽 위 판촉 딱지 (D-080)
    final onSale =
        !owned &&
        outfit != null &&
        !outfit!.limited &&
        outfit!.months != null &&
        outfit!.onSaleIn(Season.month);
    final card = Container(
      margin: const EdgeInsets.symmetric(horizontal: 4),
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: current ? const Color(0xFFE6F2DC) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: current ? Palette.accent : const Color(0xFFE2D3B5),
          width: current ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        children: [
          // 의상 이름은 두 줄까지 (길면 줄여서, 너무 작아지지 않게 D-139)
          FitLine(
            id == null ? tr('outfit.basic') : tr(outfit!.key),
            maxLines: 2,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              height: 1.15,
              color: Color(0xFF6B5638),
            ),
          ),
          const SizedBox(height: 4),
          WearPop(
            on: current,
            child: ArtImage(Art.friend(def, outfit: id), size: 84),
          ),
          const SizedBox(height: 6),
          WhyTap(
            why: current
                ? tr('why.wearing')
                : owned
                ? null
                : gift != null
                ? tr('why.dress', {'need': dressNeedText(gift)})
                : outfit!.limited
                ? (Renewal.keepsakeOutfit(def.id, outfit!.id) != null
                      ? tr('why.outfitRenew', {
                          'n': Renewal.keepsakeOutfit(def.id, outfit!.id)!.done,
                        })
                      : tr('why.outfitPack'))
                : !outfit!.onSaleIn(Season.month)
                ? tr('why.outfitSeason', {
                    'from': outfit!.months!.first,
                    'to': outfit!.months!.last,
                  })
                : whyGems(game, outfit!.gems),
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                current ? 'button_white' : 'button_green',
              ),
              // 다이아가 모자라면 살 수 있는 것처럼 보이지 않게 (흐린 버튼)
              onPressed:
                  current ||
                      (!owned &&
                          (outfit!.limited ||
                              !outfit!.onSaleIn(Season.month) ||
                              game.gems < outfit!.gems))
                  ? null
                  : () async {
                      if (!owned) {
                        final go = await confirmPurchase(
                          context,
                          art: Art.friend(def, outfit: id),
                          title: tr(outfit!.key),
                          price: label,
                        );
                        if (!go || !context.mounted) return;
                      }
                      final r = game.wearOutfit(def.id, id);
                      if (r == StyleResult.ok && !owned) {
                        // 새 옷은 입은 모습을 크게 보여 준다 (D-229)
                        RewardPopup.showGoods(
                          context,
                          goods: [
                            Goods(Art.friend(def, outfit: id), tr(outfit!.key)),
                          ],
                          sub: tr('shop.wornNew', {'name': friendName(def.id)}),
                        );
                      } else if (r == StyleResult.ok) {
                        sfx(Sfx.unlock);
                      } else if (r == StyleResult.noGems) {
                        sfx(Sfx.error);
                        TopToast.show(context, tr('style.noGems'));
                      }
                    },
              // 버튼 글자도 두 줄까지 ('Exclusivo del paquete' 가 너무 작아지던 것)
              child: FitLine(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, height: 1.1),
              ),
            ),
          ),
        ],
      ),
    );
    // 산 뒤 아직 안 입힌 옷 (D-231)
    if (!onSale) return dotted(id != null && game.outfitNew(def.id, id), card);
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        card,
        Positioned(
          left: -2,
          top: -10,
          child: Shine(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFFF08A24),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                tr('outfit.onSale'),
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- 도감

/// [seenBefore]: 도감을 열기 전에 본 최고 단계 (그보다 높은 단계 = 이번에 새로 발견, D-095).
Future<void> showCollectionSheet(
  BuildContext context,
  GameState game, {
  Map<Chain, int>? seenBefore,
}) => showGameSheet(context, game, () {
  bool isNew(Chain c, int lv) =>
      seenBefore != null &&
      lv > (seenBefore[c] ?? 1) &&
      lv <= (game.highest[c] ?? 1);
  final fresh = [
    for (final c in Chain.values.where(Chains.ready))
      for (var lv = 1; lv <= Chains.maxLevel(c); lv++)
        if (isNew(c, lv)) (c, lv),
  ];
  return SheetFrame(
    title: tr('book.title'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 새로 발견: 빨간 점이 무엇 때문이었는지 맨 위에 모아서
        if (fresh.isNotEmpty) ...[
          IconText(
            tr('book.new', {'n': fresh.length}),
            style: const TextStyle(fontSize: 18, color: Color(0xFFD8392A)),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (c, lv) in fresh)
                _ItemChip(
                  chain: c,
                  level: lv,
                  found: true,
                  isNew: true,
                  bonus: game.rankBonus(c),
                ),
            ],
          ),
          const SizedBox(height: 14),
        ],
        _BookFriendsCard(game: game),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(child: _BookCardsCard(game: game)),
            const SizedBox(width: 10),
            Expanded(child: _BookSeasonCard(game: game)),
          ],
        ),
        if (visibleEventGardens(game).isNotEmpty) ...[
          const SizedBox(height: 14),
          BookStrip(
            title: tr('book.eventGardens'),
            height: 104,
            children: [
              for (final g in visibleEventGardens(game))
                EventGardenTile(game: game, garden: g),
            ],
          ),
        ],
        const SizedBox(height: 16),
        // 아이템: 줄 보상 설명은 물음표로
        Row(
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 190),
              child: HintLabel(
                hint: tr('book.rowsNote', {
                  'per': BookRows.per,
                  'lv': (BookRows.sparkFrom + 1) * BookRows.per,
                }),
                child: FitLine.oneLine(
                  tr('book.items'),
                  style: const TextStyle(
                    fontSize: 18,
                    color: Color(0xFF4E3B29),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _BookBar(
                n: game.bookRowsDoneCount,
                max: game.bookRowsTotal,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (final (r, pair) in [
          for (var k = 0; k < Chain.values.where(Chains.ready).length; k += 2)
            Chain.values.where(Chains.ready).skip(k).take(2).toList(),
        ].indexed)
          Padding(
            padding: EdgeInsets.only(top: r == 0 ? 0 : 10),
            child: Row(
              children: [
                for (var k = 0; k < 2; k++) ...[
                  if (k > 0) const SizedBox(width: 10),
                  Expanded(
                    child: k < pair.length
                        ? _BookChainCard(
                            game: game,
                            chain: pair[k],
                            dot:
                                fresh.any((e) => e.$1 == pair[k]) ||
                                [
                                  for (var r = 0; r < BookRows.rows; r++)
                                    game.bookRowClaimable(pair[k], r),
                                ].any((b) => b),
                            onTap: () =>
                                _showBookChain(context, game, pair[k], isNew),
                          )
                        : const SizedBox(),
                  ),
                ],
              ],
            ),
          ),
      ],
    ),
  );
});

/// 도감 막대: 몇 개 모았는지.
class _BookBar extends StatelessWidget {
  const _BookBar({required this.n, required this.max});
  final int n, max;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: LinearProgressIndicator(
          value: max == 0 ? 0 : n / max,
          minHeight: 9,
          color: const Color(0xFFE9A92B),
          backgroundColor: const Color(0xFFEDE3CC),
          borderRadius: BorderRadius.circular(5),
        ),
      ),
      const SizedBox(width: 7),
      Text(
        '$n/$max',
        style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
      ),
    ],
  );
}

/// 도감의 큰 칸: 위는 그림, 아래는 이름과 막대.
class _BookPanel extends StatelessWidget {
  const _BookPanel({
    required this.title,
    required this.art,
    required this.onTap,
    required this.height,
    this.foot,
    this.dot = false,
    this.line = const Color(0xFFE2D3B5),
  });
  final String title;
  final Widget art;
  final Widget? foot;
  final VoidCallback? onTap;
  final double height;
  final bool dot;
  final Color line;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap == null
        ? null
        : () {
            sfx(Sfx.tap);
            onTap!();
          },
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        RoundFrame(
          radius: 16,
          width: 2,
          line: line,
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: height, child: art),
              Padding(
                padding: const EdgeInsets.fromLTRB(11, 6, 9, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: FitLine.oneLine(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              color: Color(0xFF4E3B29),
                            ),
                          ),
                        ),
                        if (onTap != null) ...[
                          const SizedBox(width: 4),
                          ArtImage(Art.icon('chevron'), size: 18),
                        ],
                      ],
                    ),
                    if (foot != null) ...[
                      const SizedBox(height: 4),
                      SizedBox(height: 20, child: Center(child: foot)),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
        if (dot) const Positioned(right: 7, top: 7, child: RedDot()),
      ],
    ),
  );
}

class _BookFriendsCard extends StatelessWidget {
  const _BookFriendsCard({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final all = _bookFriends(game);
    final met = [
      for (final f in all)
        if (game.friends.contains(f.id)) f,
    ];
    final next = [
      for (final f in all)
        if (!game.friends.contains(f.id)) f,
    ];
    final show = [...met.reversed.take(5).toList().reversed, ...next].take(5);
    return _BookPanel(
      title: tr('book.friends'),
      height: 112,
      onTap: () => _showBookFriends(context, game),
      foot: _BookBar(n: met.length, max: all.length),
      art: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            Art.areaBackground(Garden.areaAt(game.homeArea)).path,
            fit: BoxFit.cover,
            alignment: const Alignment(0, -.1),
            cacheWidth: 900,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final f in show)
                  Expanded(
                    child: game.friends.contains(f.id)
                        ? FittedBox(
                            alignment: Alignment.bottomCenter,
                            fit: BoxFit.scaleDown,
                            child: ArtImage(
                              Art.friend(
                                f,
                                happy: true,
                                outfit: game.outfitOf(f.id),
                              ),
                              size: 74,
                            ),
                          )
                        : Opacity(
                            opacity: .7,
                            child: FittedBox(
                              alignment: Alignment.bottomCenter,
                              fit: BoxFit.scaleDown,
                              child: ColorFiltered(
                                colorFilter: const ColorFilter.mode(
                                  Color(0xFF2F4A3A),
                                  BlendMode.srcIn,
                                ),
                                child: ArtImage(Art.friend(f), size: 66),
                              ),
                            ),
                          ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BookCardsCard extends StatelessWidget {
  const _BookCardsCard({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final list = [for (final k in game.cards.keys) ?PhotoCard.parse(k)]
      ..sort((a, b) => b.grade.index.compareTo(a.grade.index));
    return _BookPanel(
      title: tr('card.album'),
      height: 104,
      dot: game.newCards.isNotEmpty,
      // 아직 한 장도 없으면 출석 도장이 얼마나 모였는지 (누르면 출석 창)
      onTap: () => list.isEmpty
          ? showCheckInSheet(context, game)
          : showCardAlbum(context, game),
      foot: list.isEmpty
          ? Row(
              children: [
                ArtImage(Art.icon('stamp'), size: 20),
                const SizedBox(width: 5),
                Expanded(
                  child: _BookBar(n: game.stamps, max: CheckIn.stampAlbumAt),
                ),
              ],
            )
          : FitLine.oneLine(
              cardFxLong(CardEffect.coins, game.cardFx(CardEffect.coins)),
              style: const TextStyle(fontSize: 14, color: Color(0xFF8A7458)),
            ),
      art: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE9E2), Color(0xFFFFD6CB)],
          ),
        ),
        child: list.isEmpty
            ? Center(child: ArtImage(Art.icon('garden_album'), size: 76))
            : Stack(
                alignment: Alignment.center,
                children: [
                  for (final (i, c) in list.take(3).toList().reversed.indexed)
                    Transform.translate(
                      offset: Offset(
                        (i - (min(3, list.length) - 1) / 2) * 34,
                        4,
                      ),
                      child: Transform.rotate(
                        angle: (i - (min(3, list.length) - 1) / 2) * .16,
                        child: SizedBox(
                          height: 92,
                          child: FittedBox(
                            child: PhotoCardView(
                              card: c,
                              count: 1,
                              isNew: false,
                              onTap: null,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _BookSeasonCard extends StatelessWidget {
  const _BookSeasonCard({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) => _BookPanel(
    title: tr('book.seasons'),
    height: 104,
    onTap: () => _showBookSeasons(context, game),
    foot: _BookBar(
      n: game.completedSeasonSets,
      max: Garden.firstAreas(game.areaTop).length * Garden.seasonOrder.length,
    ),
    art: Row(
      children: [
        for (final (i, st) in Garden.seasonOrder.take(4).indexed)
          Expanded(
            child: ColoredBox(
              color: const [
                Color(0xFFFFE3EC),
                Color(0xFFDDF1FF),
                Color(0xFFFFE7C7),
                Color(0xFFE6ECFA),
              ][i],
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 1),
                  child: ArtImage(
                    Art.decorStyle(Garden.areaAt(0).decor[0], st),
                    size: 46,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _BookChainCard extends StatelessWidget {
  const _BookChainCard({
    required this.game,
    required this.chain,
    required this.dot,
    required this.onTap,
  });
  final GameState game;
  final Chain chain;
  final bool dot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final n = _found(game, chain), max = Chains.maxLevel(chain);
    // 가장 높은 것이 가운데 크게, 그 아래 단계가 양옆에
    final lv = n == 0 ? 1 : n;
    return _BookPanel(
      title: chainName(chain),
      height: 84,
      dot: dot,
      line: dot ? const Color(0xFFE9A92B) : const Color(0xFFE2D3B5),
      onTap: onTap,
      foot: _BookBar(n: n, max: max),
      art: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF9EA), Color(0xFFFFEFC9)],
          ),
        ),
        child: n == 0
            ? Center(
                child: Opacity(
                  opacity: .35,
                  child: ArtImage(Art.icon('unknown'), size: 46),
                ),
              )
            : Row(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 36,
                    child: lv > 2
                        ? ArtImage(Art.item(chain, lv - 2), size: 32)
                        : null,
                  ),
                  ArtImage(Art.item(chain, lv), size: 62),
                  SizedBox(
                    width: 36,
                    child: lv > 1
                        ? ArtImage(Art.item(chain, lv - 1), size: 36)
                        : null,
                  ),
                ],
              ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 도감 칸 '전체 보기' (D-239)

List<FriendDef> _bookFriends(GameState game) => [
  for (final (i, f) in Friends.all.indexed)
    if ((i < Friends.coreCount || Art.friend(f).available) &&
        (game.friends.contains(f.id) || !Garden.hiddenFriend(f.id)))
      f,
];

bool _isFound(GameState game, Chain chain, int lv) =>
    (game.isUnlocked(Feature.snack) || chain == Chain.flower) &&
    lv <= (game.highest[chain] ?? 0);

int _found(GameState game, Chain chain) => [
  for (var lv = 1; lv <= Chains.maxLevel(chain); lv++)
    if (_isFound(game, chain, lv)) lv,
].length;

Future<void> _showBookFriends(BuildContext context, GameState game) =>
    showGameSheet(
      context,
      game,
      () => SheetFrame(
        title: tr('book.friends'),
        icon: 'friends',
        child: GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          childAspectRatio: 1.7,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          children: [
            for (final f in _bookFriends(game)) _FriendCard(game: game, def: f),
          ],
        ),
      ),
    );

Future<void> _showBookSeasons(
  BuildContext context,
  GameState game,
) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('book.seasons'),
    icon: 'season_fx',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OfferNote(
          tr('book.seasonsNote', {'n': (Garden.seasonSetBonus * 100).round()}),
        ),
        const SizedBox(height: 10),
        for (final a in Garden.firstAreas(game.areaTop))
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              children: [
                ArtImage(Art.areaIcon(Garden.areaAt(a)), size: 26),
                const SizedBox(width: 6),
                for (final st in Garden.seasonOrder)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => showSeasonInfo(context, game, a, st),
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        decoration: BoxDecoration(
                          color: game.seasonSetComplete(a, st)
                              ? const Color(0xFFFFF0B8)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: game.seasonSetComplete(a, st)
                                ? const Color(0xFFE0A21B)
                                : const Color(0xFFE2D3B5),
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: const {'id', 'vi'}.contains(L10n.instance.lang)
                            ? Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  FitLine.oneLine(
                                    tr('style.$st'),
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  IconText(
                                    game.seasonSetComplete(a, st)
                                        ? '[[check]]'
                                        : '${game.seasonSetOwned(a, st)}/${Garden.slotsPerArea}',
                                    iconScale: 1.0,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ],
                              )
                            : FitLine(
                                game.seasonSetComplete(a, st)
                                    ? '[[check]]${tr('style.$st')}'
                                    : '${tr('style.$st')} ${game.seasonSetOwned(a, st)}/${Garden.slotsPerArea}',
                                iconScale: 1.0,
                                style: const TextStyle(fontSize: 13),
                              ),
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

Future<void> _showBookChain(
  BuildContext context,
  GameState game,
  Chain chain,
  bool Function(Chain c, int lv) isNew,
) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: chainName(chain),
    icon: 'book',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var r = 0; r * BookRows.per < Chains.maxLevel(chain); r++)
          _BookRow(
            game: game,
            chain: chain,
            row: r,
            found: (lv) => _isFound(game, chain, lv),
            isNew: (lv) => isNew(chain, lv),
          ),
      ],
    ),
  ),
);

/// 도감 한 줄: 5단계 + 보상 칸. 받은 줄은 금빛 띠.
class _BookRow extends StatelessWidget {
  const _BookRow({
    required this.game,
    required this.chain,
    required this.row,
    required this.found,
    required this.isNew,
  });
  final GameState game;
  final Chain chain;
  final int row;
  final bool Function(int lv) found;
  final bool Function(int lv) isNew;

  @override
  Widget build(BuildContext context) {
    final claimed = game.bookRowClaimed(chain, row);
    final ready = game.bookRowClaimable(chain, row);
    final first = row * BookRows.per + 1;
    final last = min(first + BookRows.per - 1, Chains.maxLevel(chain));
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: claimed ? const Color(0xFFFFF0B8) : Colors.transparent,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: claimed ? const Color(0xFFE0A21B) : Colors.transparent,
          width: 1.5,
        ),
      ),
      child: Row(
        children: [
          for (var lv = first; lv <= last; lv++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: FittedBox(
                  child: _ItemChip(
                    chain: chain,
                    level: lv,
                    found: found(lv),
                    isNew: isNew(lv),
                    bonus: game.rankBonus(chain),
                  ),
                ),
              ),
            ),
          for (var k = last - first + 1; k < BookRows.per; k++)
            const Expanded(child: SizedBox()),
          const SizedBox(width: 4),
          SizedBox(
            width: 62,
            child: _BookRowReward(
              game: game,
              chain: chain,
              row: row,
              claimed: claimed,
              ready: ready,
            ),
          ),
        ],
      ),
    );
  }
}

class _BookRowReward extends StatelessWidget {
  const _BookRowReward({
    required this.game,
    required this.chain,
    required this.row,
    required this.claimed,
    required this.ready,
  });
  final GameState game;
  final Chain chain;
  final int row;
  final bool claimed;
  final bool ready;

  @override
  Widget build(BuildContext context) {
    final spark = row >= BookRows.sparkFrom;
    final label = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FitLine.oneLine(
          claimed ? '[[check]]' : '[[diamond]]${BookRows.gems[row]}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15),
        ),
        if (spark)
          FitLine.oneLine(
            '[[sparkle]]+${(BookRows.spark * 100).toStringAsFixed(1)}%',
            textAlign: TextAlign.center,
            // 받기 버튼(초록) 위에서는 흰 글자 (D-271, 진한 금색이 초록에 묻혀 안 읽히던 것)
            style: TextStyle(
              fontSize: 12,
              color: ready ? Colors.white : const Color(0xFF8A6A2A),
            ),
          ),
      ],
    );
    if (!ready) {
      return Opacity(
        opacity: claimed ? 1 : 0.55,
        child: Container(
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: claimed ? Colors.transparent : const Color(0xFFF3EDE0),
            borderRadius: BorderRadius.circular(10),
          ),
          child: label,
        ),
      );
    }
    return Shine(
      child: FilledButton(
        style: framedButton(
          FilledButton.styleFrom(
            minimumSize: const Size(0, 46),
            padding: const EdgeInsets.symmetric(horizontal: 4),
          ),
          'button_green',
        ),
        onPressed: () {
          final g = game.claimBookRow(chain, row);
          if (g <= 0) return;
          sfx(Sfx.coin);
          TopToast.celebrate(
            context,
            art: ArtImage(Art.icon('diamond'), size: 52),
            title: tr('book.rowDone', {'chain': chainName(chain)}),
            sub: spark
                ? tr('book.rowSpark', {
                    'gems': g,
                    'p': (BookRows.spark * 100).toStringAsFixed(1),
                  })
                : '[[diamond]] +$g',
          );
        },
        child: label,
      ),
    );
  }
}

/// 친구 앨범 (D-158): 출석 도장 7개마다 한 장.

class _FriendCard extends StatelessWidget {
  const _FriendCard({required this.game, required this.def});
  final GameState game;
  final FriendDef def;

  @override
  Widget build(BuildContext context) {
    final has = game.friends.contains(def.id);
    final aff = game.affection(def.id);
    final flv = game.friendLevel(def.id);
    final dress = has && Art.outfitsFor(def).isNotEmpty;
    final body = GestureDetector(
      onTap: dress ? () => showOutfitSheet(context, game, def) : null,
      child: Container(
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: has ? Colors.white : const Color(0xFFEDE8DC),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(
          children: [
            Opacity(
              opacity: has ? 1 : 0.2,
              child: ArtImage(
                Art.friend(def, outfit: game.outfitOf(def.id)),
                size: 38,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  FittedBox(
                    child: Text(
                      has
                          ? '${friendName(def.id)}  ${lvText(flv)}'
                          : tr('book.unknown'),
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                  if (has) ...[
                    IconText(
                      '[[heart]] $aff/${Friends.maxAffection}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFB0506E),
                      ),
                    ),
                    FittedBox(
                      child: IconText(
                        flv == 0 ? tr('book.noEffect') : buffText(def, flv),
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF5E6B5E),
                        ),
                      ),
                    ),
                  ] else
                    // 카드 높이가 정해져 있어 두 줄까지 (넘치면 조금 줄인다)
                    FitLine(
                      tr('book.invite'),
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF8A8A7A),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    if (!dress) return body;
    // 옷장으로 가는 버튼 (카드를 눌러도 열린다)
    return Stack(
      clipBehavior: Clip.none,
      fit: StackFit.passthrough,
      children: [
        body,
        Positioned(
          right: -4,
          top: -6,
          child: GestureDetector(
            onTap: () => showOutfitSheet(context, game, def),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF6E0),
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFF7A5230), width: 1.5),
              ),
              child: ArtImage(Art.icon('outfit'), size: 20),
            ),
          ),
        ),
      ],
    );
  }
}

class _ItemChip extends StatelessWidget {
  const _ItemChip({
    required this.chain,
    required this.level,
    required this.found,
    this.isNew = false,
    this.bonus = 0,
  });
  final Chain chain;
  final int level;
  final bool found;
  final bool isNew;
  final int bonus;

  @override
  Widget build(BuildContext context) {
    final chip = GestureDetector(
      onTap: () => showItemInfo(context, chain, level, found, bonus: bonus),
      child: Container(
        width: 46,
        height: 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: found ? Colors.white : const Color(0xFFEDE8DC),
          borderRadius: BorderRadius.circular(10),
        ),
        child: found
            ? ArtImage(Art.item(chain, level), size: 30)
            : Opacity(
                opacity: 0.3,
                child: ArtImage(Art.icon('unknown'), size: 24),
              ),
      ),
    );
    if (!isNew) return chip;
    // 새로 발견: 빨간 'N' 딱지 (빨간 점과 같은 박자로 콩닥)
    return Stack(
      clipBehavior: Clip.none,
      children: [
        chip,
        Positioned(
          right: -4,
          top: -4,
          child: Shine(
            child: Container(
              height: 16,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xFFE84A3C),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: const Text(
                'NEW',
                style: TextStyle(fontSize: 10, height: 1, color: Colors.white),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 계절 컬렉션 한 칸을 누르면: 이 구역의 그 계절 장식 8종. 파는 달을 적고, 제철이면 여기서
/// 하나씩 또는 남은 것 모두 산다 (D-450). 제철이 아니면 흐린 그림만.
Future<void> showSeasonInfo(
  BuildContext context,
  GameState game,
  int area,
  int st,
) => popDialog<void>(
  context: context,
  builder: (ctx) => ListenableBuilder(
    listenable: game,
    builder: (ctx, _) {
      final def = Garden.areaAt(area);
      final slots = [
        for (var i = 0; i < Garden.slotsPerArea; i++)
          if (Art.decorStyle(def.decor[i], st).available) i,
      ];
      final sale = st == game.seasonStyleNow && slots.isNotEmpty;
      final left = [
        for (final i in slots)
          if (!game.ownsStyle(area, i, st)) i,
      ];
      final price = game.seasonSetPrice(area, slots);
      final full = left.length * Garden.seasonGems;
      final months = Garden.seasonMonths(st);
      final name = tr('book.seasonTitle', {
        'area': areaName(def),
        'season': tr('style.$st'),
      });
      Future<void> buy(int? slot) async {
        final gems = slot == null ? price : Garden.seasonGems;
        final go = await confirmPurchase(
          ctx,
          art: slot == null
              ? Art.icon('season_fx')
              : Art.decorStyle(def.decor[slot], st),
          title: slot == null
              ? name
              : '${tr('style.$st')} ${decorName(def.decor[slot])}',
          price: '[[diamond]] $gems',
        );
        if (!go || !ctx.mounted) return;
        final r = slot == null
            ? game.buySeasonSet(area, slots)
            : game.buySeasonPiece(area, slot);
        if (r == StyleResult.ok) {
          sfx(Sfx.unlock);
        } else {
          sfx(Sfx.error);
          TopToast.show(ctx, tr('style.noGems'));
        }
      }

      Widget cell(int i) {
        final own = game.ownsStyle(area, i, st);
        final can = sale && !own && slots.contains(i);
        return GestureDetector(
          onTap: can ? () => buy(i) : null,
          child: Container(
            width: 64,
            height: sale ? 84 : 64,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: own || can ? Colors.white : const Color(0xFFEDE8DC),
              borderRadius: BorderRadius.circular(12),
              border: sale
                  ? Border.all(
                      color: own
                          ? const Color(0xFFBFD9A6)
                          : const Color(0xFFE2C48A),
                      width: 1.5,
                    )
                  : null,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Opacity(
                  opacity: own || can ? 1 : 0.25,
                  child: ArtImage(Art.decorStyle(def.decor[i], st), size: 50),
                ),
                if (sale)
                  SizedBox(
                    height: 24,
                    child: Center(
                      child: own
                          ? ArtImage(Art.icon('check'), size: 20)
                          : can
                          ? IconText(
                              '[[diamond]]${Garden.seasonGems}',
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF4E3B29),
                              ),
                            )
                          : null,
                    ),
                  ),
              ],
            ),
          ),
        );
      }

      return GameDialog(
        bg: def.id,
        title: IconText(name, textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [for (var i = 0; i < Garden.slotsPerArea; i++) cell(i)],
            ),
            const SizedBox(height: 12),
            _BookBar(
              n: game.seasonSetOwned(area, st),
              max: Garden.slotsPerArea,
            ),
            if (left.isNotEmpty) ...[
              const SizedBox(height: 6),
              OfferNote(
                tr('book.seasonWhen', {'from': months.$1, 'to': months.$2}),
              ),
            ],
            if (sale && left.length > 1) ...[
              const SizedBox(height: 10),
              Stack(
                clipBehavior: Clip.none,
                children: [
                  FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                      ),
                      'button_green',
                    ),
                    onPressed: () => buy(null),
                    child: FitLine.oneLine(
                      tr('book.seasonAll', {
                        'n': left.length,
                        'cost': '[[diamond]]$price',
                      }),
                      style: const TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                  if (price < full)
                    PositionedDirectional(
                      end: -4,
                      top: -9,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE5483B),
                          borderRadius: BorderRadius.circular(11),
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                        child: Text(
                          '-${(100 * (full - price) / full).round()}%',
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.1,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      );
    },
  ),
);

/// 아이템 갈래마다 어울리는 곳.
String _chainBg(Chain c) => switch (c) {
  Chain.flower => 'greenhouse',
  Chain.snack => 'candy_village',
  Chain.tea => 'renew_meadow',
  Chain.stardust => 'starry_hill',
  Chain.fruit => 'yard',
  Chain.mochi => 'bamboo_garden',
};

/// 도감 아이템 한 칸을 누르면: 그림 · 이름 · 단계 · 시간당 수입 · 어디서 나오는지 (D-080).
Future<void> showItemInfo(
  BuildContext context,
  Chain chain,
  int level,
  bool found, {
  int bonus = 0,
}) => popDialog<void>(
  context: context,
  builder: (ctx) => GameDialog(
    bg: _chainBg(chain),
    stage: found
        ? ArtImage(Art.item(chain, level), size: 100)
        : Opacity(
            opacity: 0.45,
            child: ArtImage(Art.icon('unknown'), size: 90),
          ),
    title: IconText(
      found ? itemName(Chains.item(chain, level)) : tr('book.unknown'),
      textAlign: TextAlign.center,
    ),
    onClose: () => Navigator.pop(ctx),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        OfferPlate(
          big: '${chainName(chain)} · ${lvText(level)}',
          note: found
              ? tr('book.itemIncome', {
                  'v': fmt(GameConfig.incomeOf(chain, level, bonus) * 3600),
                })
              : tr('book.itemHint'),
        ),
        // 찾은 아이템: 정원 이야기 한 줄 (D-081)
        if (found) ...[
          const SizedBox(height: 10),
          IconText(
            '“${tr('lore.${chain.name}.$level')}”',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              fontStyle: FontStyle.italic,
              color: Color(0xFF8A6E4E),
            ),
          ),
        ],
      ],
    ),
  ),
);

// ---------------------------------------------------------------- 상점

/// 상점: 다이아 팩 · 다이아로 에너지 충전 · 광고 제거(월 구독).
Future<void> showShopSheet(
  BuildContext context,
  BillingService billing,
  GameState game, {
  Future<bool> Function(AdKind kind)? watchAd,
  bool adFree = false,
  bool gems = false,
}) {
  Analytics.instance.shopOpen(game, starter: game.starterVisible);
  // 상점에 보이는 결제 묶음 (노출 → 결제 전환, D-118)
  if (game.milestoneActive)
    Analytics.instance.offerView(Offers.milestone, 'shop');
  if (game.piggyOpen) Analytics.instance.offerView(Offers.piggy, 'shop');
  if (game.energyBundleAvailable &&
      game.energy < GameConfig.energyPerTap * 10) {
    Analytics.instance.offerView(Offers.energy, 'shop');
  }
  if (game.starterVisible) Analytics.instance.starterView(game, 'shop');
  return _shopSheet(
    context,
    billing,
    game,
    watchAd: watchAd,
    adFree: adFree,
    gems: gems,
  );
}

Future<void> _shopSheet(
  BuildContext context,
  BillingService billing,
  GameState game, {
  Future<bool> Function(AdKind kind)? watchAd,
  bool adFree = false,
  bool gems = false,
}) {
  // 바로가기 탭이 찾아갈 구역 (D-109): 상점이 화면 5장이라 원하는 곳으로 한 번에
  final keys = [
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
  ];
  if (gems) {
    // 창이 올라오는 동안 이미 다이아 칸이 보이게
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = keys[2].currentContext;
      if (c != null) Scrollable.ensureVisible(c);
    });
  }
  return showGameSheet(context, Listenable.merge([billing, game]), () {
    final ad = adFree ? '' : '[[ad]] ';
    // 추천 아이템: 화면에 그린 상품 그대로 산다 (그사이 날이 바뀌면 사지 않고 새 상품을 보여 준다)
    final feat = game.featuredItem;
    // 정원 패스 이용 중이면 한 줄로 접는다 (끝나기 사흘 전부터는 구독 권유가 보이게 크게)
    final passSlim =
        billing.adFree || (game.passActive && game.passLeft.inDays >= 3);
    return SheetFrame(
      title: tr('shop.title'),
      eager: gems,
      wallet: [
        '[[coin]]${fmt(game.coins)}',
        '[[diamond]]${fmt(game.gems.toDouble())}',
      ],
      pinned: _ShopTabs(
        tabs: [
          (tr('shop.tab.top'), 'sparkle', 'button_gold'),
          if (game.dailyShopOpen)
            (tr('shop.tab.market'), 'shop', 'button_green'),
          (tr('shop.tab.gems'), 'diamond', 'button_purple'),
          (tr('shop.tab.outfits'), 'outfit', 'button_red'),
          (tr('shop.tab.withGems'), 'coinbag', 'button_white'),
        ],
        keys: [
          keys[0],
          if (game.dailyShopOpen) keys[1],
          keys[2],
          keys[4],
          keys[3],
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(key: keys[0], height: 0),
          // 결제 묶음 (D-110): 한정 단계 묶음 · 저금통 · (에너지가 적을 때) 에너지 묶음
          if (game.milestoneActive) ...[
            BundleCard(milestoneBundle(billing, game), billing: billing),
            const SizedBox(height: 12),
          ],
          if (game.piggyOpen) ...[
            // 카드를 누르면 쌓이는 규칙 창 (D-164)
            Builder(
              builder: (ctx) => GestureDetector(
                onTap: () => showPiggyOffer(ctx, billing, game, rules: true),
                child: BundleCard(piggyBundle(billing, game), billing: billing),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (game.energyBundleAvailable &&
              game.energy < GameConfig.energyPerTap * 10) ...[
            BundleCard(energyBundle(billing, game), billing: billing),
            const SizedBox(height: 12),
          ],
          if (game.starterVisible) ...[
            BundleCard(starterBundle(billing, game), billing: billing),
            const SizedBox(height: 14),
          ],
          // 정원 패스: 첫 구매처럼 크게, 상시 (D-089) + 바로 아래 가치표
          if (passSlim || game.passActive) ...[
            _PassSlimRow(game: game, subscribed: billing.adFree),
            if (!passSlim) const SizedBox(height: 10),
          ],
          // 정원 패스를 쓰는 동안 이벤트 패스 할인 (D-402)
          if (passSlim &&
              game.eventPassDuoOffer &&
              billing.offerProducts.containsKey(Offers.eventPassDuo)) ...[
            const SizedBox(height: 12),
            BundleCard(
              eventDuoBundle(billing, game, game.currentEvent!),
              billing: billing,
            ),
          ],
          if (!passSlim)
            BundleCard(
              game.passMonthOffer
                  ? passMonthBundle(billing, game)
                  : passBundle(billing, game),
              billing: billing,
            ),
          if (!billing.adFree && !game.passActive) ...[
            const SizedBox(height: 10),
            const PassValueTable(),
          ],
          const SizedBox(height: 16),
          // 오늘의 시장: 코인 4칸 + 다이아 1칸 + 광고 1칸 (3열 카드)
          if (game.dailyShopOpen) ...[
            // 시장은 날짜가 바뀌는 0시에 새로 들어온다 (game.offers 의 날짜 키)
            _ShopHeader(
              tr('market.titleRefresh', {'h': 0}),
              icon: 'shop',
              key: keys[1],
            ),
            _CardGrid([
              for (var i = 0; i < game.offers.length; i++)
                _offerCard(context, game, i, watchAd, ad),
            ]),
            const SizedBox(height: 12),
          ],
          // 다이아 충전: 광고 1칸 + 팩 5칸
          _ShopHeader(tr('shop.gems'), icon: 'diamond', key: keys[2]),
          // 광고 다이아는 한 줄로 (팩 6종은 3×2 로 맞춘다)
          if (watchAd != null)
            _ShopRow(
              icon: Art.icon('free_gift'),
              title: tr('shop.adGemsShort', {'n': GameConfig.adGems}),
              note: tr('energy.left', {'n': game.adsLeft(AdKind.gems)}),
              tag: tr('shop.freeTag'),
              button: game.gemAdAvailable
                  ? '$ad+${GameConfig.adGems}'
                  : tr('shop.adGemsDone'),
              ad: true,
              enabled: game.gemAdAvailable,
              why: tr('toast.adLimit'),
              dot: game.gemAdAvailable,
              onTap: () async {
                if (await watchAd(AdKind.gems)) {
                  game.grantGemAd();
                  if (context.mounted) {
                    RewardPopup.show(
                      context,
                      const Reward(gems: GameConfig.adGems),
                      title: tr('reward.ad'),
                    );
                  }
                }
              },
            ),
          _CardGrid([
            // 첫 결제 전에는 작은 팩을 맨 앞에, 가장 큰 팩을 빼서 6칸 그대로 (D-220)
            if (game.firstPackBonus(Gems.mini) &&
                billing.gemProducts.containsKey(Gems.mini.id))
              for (var i = -1; i < Gems.packs.length - 1; i++)
                _gemPackCard(
                  billing,
                  game,
                  i < 0 ? Gems.mini : Gems.packs[i],
                  i,
                )
            else
              for (var i = 0; i < Gems.packs.length; i++)
                _gemPackCard(billing, game, Gems.packs[i], i),
          ]),
          if (!billing.available || billing.gemProducts.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: IconText(
                tr('shop.storeSoon'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Colors.black54),
              ),
            ),
          const SizedBox(height: 16),
          // 옷 가게 (D-273): 세트 카드를 옆으로 넘긴다 (계절 세트 + 상시 세트)
          _ShopHeader(tr('shop.outfitShop'), icon: 'outfit', key: keys[4]),
          OutfitShopRow(game: game),
          const SizedBox(height: 16),
          // 다이아로 사기 3×3: 코인 꾸러미 3 · 부스트 3 · 에너지 · 깜짝 상자 · 계절 효과
          _ShopHeader(tr('shop.withGems'), icon: 'coinbag', key: keys[3]),
          // 큰 세트 (D-111): 구역 특별 디자인 전부 · 계절 의상 전부, 25% 할인
          ..._bigSets(context, game),
          _CardGrid([
            for (var i = 0; i < Gems.coinPacks.length; i++)
              _ShopCard(
                icon: Art.icon(const ['coins_s', 'coins_m', 'coins_l'][i]),
                title: '[[coin]] ${fmt(game.coinPackAmount(i))}',
                note: tr('shop.coinPack.$i'),
                button: '[[diamond]] ${Gems.coinPacks[i].$1}',
                enabled: game.gems >= Gems.coinPacks[i].$1,
                why: whyGems(game, Gems.coinPacks[i].$1),
                confirm: true,
                onTap: () {
                  final c = game.coinPackAmount(i);
                  if (game.buyCoinPack(i)) {
                    RewardPopup.showGoods(
                      context,
                      goods: [
                        Goods(
                          Art.icon(const ['coins_s', 'coins_m', 'coins_l'][i]),
                          tr('goods.coins', {'n': fmt(c)}),
                        ),
                      ],
                    );
                  }
                },
              ),
            for (final k in BoostKind.values)
              _ShopCard(
                icon: Art.icon(boostIcon(k)),
                title: tr('boost.${k.name}'),
                // 무엇이 좋아지는지 한눈에 (시간만 있어 무슨 부스트인지 몰랐다)
                note: tr('shop.boostNote', {
                  'n': Boosts.perGems[k]!.inMinutes,
                  'what': tr('boost.${k.name}.short', {
                    'n': (Boosts.energySaveChance * 100).round(),
                  }),
                }),
                detail: tr('boost.${k.name}.note', {
                  'n': (Boosts.energySaveChance * 100).round(),
                }),
                button: '[[diamond]] ${Boosts.gemCost[k]}',
                enabled:
                    game.gems >= Boosts.gemCost[k]! && game.canBuyBoostOf(k),
                why: game.canBuyBoostOf(k)
                    ? whyGems(game, Boosts.gemCost[k]!)
                    : tr('why.boostFull', {'n': Boosts.max.inMinutes}),
                confirm: true,
                onTap: () {
                  if (game.buyBoost(k)) _boostBought(context, k, gems: true);
                },
              ),
            _ShopCard(
              icon: Art.icon('energy_crate'),
              title: tr('shop.refillShort', {'n': Gems.refillEnergy}),
              button: '[[diamond]] ${game.refillCost}',
              enabled: game.gems >= game.refillCost,
              why: whyGems(game, game.refillCost),
              confirm: true,
              onTap: () {
                if (game.buyEnergyRefill()) {
                  RewardPopup.showGoods(
                    context,
                    goods: goodsOf(const Reward(energy: Gems.refillEnergy)),
                    sub: tr('goods.nowEnergy', {'n': fmtInt(game.energy)}),
                  );
                }
              },
            ),
            // 추천 아이템: 무엇이 들었는지 그림 · 이름 · 단계를 그대로 보여 준다 (무작위 상품 아님)
            _ShopCard(
              icon: Art.item(feat.$1, feat.$2),
              title: itemName(Chains.item(feat.$1, feat.$2)),
              note: tr('shop.featuredNote', {'n': feat.$2}),
              tag: tr('shop.featuredTag'),
              button: game.boardFull
                  ? tr('market.boardFull')
                  : '[[diamond]] ${game.surpriseGems}',
              enabled: !game.boardFull && game.gems >= game.surpriseGems,
              why: game.boardFull
                  ? tr('toast.boardFull')
                  : whyGems(game, game.surpriseGems),
              confirm: true,
              onTap: () {
                if (!game.buySurprise(shown: feat)) return;
                // D-228: 다이아로 산 것은 모두 결과 창을 띄운다 (전에는 효과음만 났다)
                final name = itemName(Chains.item(feat.$1, feat.$2));
                RewardPopup.showGoods(
                  context,
                  goods: [Goods(Art.item(feat.$1, feat.$2), name)],
                  sub: tr('reward.toBoard', {'name': name}),
                );
              },
            ),
            // 계절 효과: 사고 나면 '보유 중' 으로 남겨 3×3 을 지킨다
            _ShopCard(
              icon: Art.icon('season_fx'),
              title: tr('shop.effect'),
              note: tr('shop.effectNote'),
              button: game.effects.contains(Starter.effect)
                  ? tr('shop.owned')
                  : '[[diamond]] ${Gems.effectGems}',
              enabled:
                  !game.effects.contains(Starter.effect) &&
                  game.gems >= Gems.effectGems,
              why: game.effects.contains(Starter.effect)
                  ? tr('why.owned')
                  : whyGems(game, Gems.effectGems),
              confirm: true,
              onTap: () {
                if (!game.buyEffect(Starter.effect)) return;
                RewardPopup.showGoods(
                  context,
                  goods: [Goods(Art.icon('season_fx'), tr('shop.effect'))],
                  sub: tr('shop.effectBought'),
                );
              },
            ),
          ]),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () async {
              final ok = await billing.restore();
              if (!ok && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: IconText(tr('shop.restoreFail'))),
                );
              }
            },
            child: IconText(tr('shop.restore')),
          ),
          // 청약철회 안내 (전자상거래법 제17조 제6항: 제한 사유를 미리 알린다, D-067). 맨 아래로 (D-109)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: ProseText(
              tr('shop.refundNote'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 11.5, color: Colors.black45),
            ),
          ),
        ],
      ),
    );
  });
}

/// 큰 세트 줄들: 특별 디자인 구역 세트(아직 다 안 산 가장 최근 구역) · 이번 계절 의상 세트.
List<Widget> _bigSets(BuildContext context, GameState game) {
  final out = <Widget>[];
  // 특별 디자인: 지금 구역부터 거꾸로, 아직 안 산 자리가 있는 첫 구역
  for (final a in Garden.firstAreas(game.areaTop).reversed) {
    final missing = game.specialSetMissing(a);
    if (missing.length < 2) continue;
    final cost = game.specialSetGems(a);
    final def = Garden.areaAt(a);
    out.add(
      _ShopRow(
        icon: Art.icon('decorate'),
        title: tr('shop.specialSet', {'area': areaName(def)}),
        note: tr('shop.setNote', {'n': missing.length}),
        sale: ((1 - Garden.setDiscount) * 100).round(),
        was: '[[diamond]] ${fmtInt(game.styleGemsAt(a) * missing.length)}',
        button: '[[diamond]] ${fmtInt(cost)}',
        enabled: game.gems >= cost,
        why: whyGems(game, cost),
        onTap: () async {
          if (!await confirmPurchase(
            context,
            art: Art.icon('decorate'),
            title: tr('shop.specialSet', {'area': areaName(def)}),
            price: '[[diamond]] ${fmtInt(cost)}',
          )) {
            return;
          }
          if (game.buySpecialSet(a) != StyleResult.ok) return;
          if (!context.mounted) return;
          // 산 디자인을 하나씩 보여 주고, 놓은 장식이 있으면 바로 입힐지 묻는다 (D-229)
          final placed = missing.where((i) => game.isPlaced(a, i)).toList();
          final use = await RewardPopup.showGoods(
            context,
            goods: [
              for (final i in missing)
                Goods(Art.decorStyle(def.decor[i], 2), decorName(def.decor[i])),
            ],
            sub: tr(placed.isEmpty ? 'shop.setBought' : 'shop.setAsk', {
              'n': missing.length,
            }),
            action: placed.isEmpty ? null : tr('shop.applyAll'),
          );
          if (use && game.useStyles(a, placed, 2) > 0) sfx(Sfx.place);
        },
      ),
    );
    out.add(const SizedBox(height: 8));
    break;
  }
  return out;
}

/// 오늘의 시장 카드 하나.
Widget _offerCard(
  BuildContext context,
  GameState game,
  int index,
  Future<bool> Function(AdKind kind)? watchAd,
  String ad,
) {
  final o = game.offers[index];
  final full = !o.sold && game.boardFull;
  final coinUnit = UnitFmt.of([
    for (final x in game.offers)
      if (x.kind <= 2) x.price.toDouble(),
  ]);
  final button = o.sold
      ? tr('market.sold')
      : full
      ? tr('market.boardFull')
      : switch (o.kind) {
          1 => tr('market.take'),
          3 => '[[diamond]] ${o.price}',
          4 => '$ad${tr('market.adTake')}',
          _ => '[[coin]] ${coinUnit(o.price)}',
        };
  final enabled =
      !o.sold &&
      !full &&
      switch (o.kind) {
        3 => game.gems >= o.price,
        4 => watchAd != null && game.canWatchAd(AdKind.market),
        _ => game.coins >= o.price,
      };
  return _ShopCard(
    icon: Art.item(o.chain, o.level),
    title: itemName(Chains.item(o.chain, o.level)),
    note: tr('market.level', {'n': o.level}),
    tag: switch (o.kind) {
      1 => tr('market.freeTag'),
      2 => tr('market.helperTag'),
      3 || 4 => tr('market.rareTag'),
      _ => null,
    },
    ad: o.kind == 4,
    button: button,
    enabled: enabled,
    why: o.sold
        ? tr('why.sold')
        : full
        ? tr('toast.boardFull')
        : switch (o.kind) {
            3 => whyGems(game, o.price),
            4 => tr('toast.adLimit'),
            _ => whyCoins(game, o.price.toDouble()),
          },
    // 빨간 점은 지금 공짜로 받을 수 있는 것(무료 · 광고)만 (D-109)
    dot: (o.kind == 1 || o.kind == 4) && game.offerDot(o),
    confirm: o.kind != 1 && o.kind != 4 && o.price > 0,
    onTap: () async {
      var watched = false;
      if (o.kind == 4) {
        // 광고를 보고 나서 판이 가득해 못 받는 일이 없게 먼저 확인 (D-140)
        if (!game.hasEmptyCell) {
          TopToast.show(context, tr('toast.boardFull'));
          return;
        }
        watched = await watchAd!(AdKind.market);
        if (!watched) return;
      }
      if (game.buyOffer(index, adWatched: watched, expect: o) == BuyResult.ok) {
        sfx(Sfx.coin);
        if (context.mounted && o.kind != 1 && o.kind != 4) {
          // 다이아 · 코인으로 산 것은 닫힐 때까지 그림으로 (D-231)
          RewardPopup.showGoods(
            context,
            goods: [
              Goods(
                Art.item(o.chain, o.level),
                itemName(Chains.item(o.chain, o.level)),
              ),
            ],
            sub: tr('reward.toBoardShort'),
          );
        } else if (context.mounted) {
          RewardPopup.show(
            context,
            const Reward(),
            title: tr(switch (o.kind) {
              4 => 'reward.ad',
              1 => 'reward.got',
              _ => 'reward.bought',
            }),
            art: Art.item(o.chain, o.level),
            sub: tr('reward.toBoard', {
              'name': itemName(Chains.item(o.chain, o.level)),
            }),
          );
        }
      }
    },
  );
}

/// 다이아 팩 카드.
Widget _gemPackCard(
  BillingService billing,
  GameState game,
  GemPack pack,
  int index,
) {
  final d = billing.gemProducts[pack.id];
  final first = game.firstPackBonus(pack);
  // 가장 작은 팩으로 같은 양을 살 때와 견준다 (D-350)
  final money = billing.money;
  final worth = (money?.gem ?? 0) * pack.gems;
  final off = Deal.pct(d?.rawPrice ?? pack.krw, worth);
  return _ShopCard(
    // 팩 그림: 100 한 줌 · 430 바구니 · 900 주머니 · 2,000 상자 · 6,000 보물 상자 · 14,000 보물단지
    icon: Art.icon(
      const ['dia_1', 'dia_basket', 'dia_2', 'dia_3', 'dia_4', 'dia_5'][max(
        0,
        index,
      )],
    ),
    title: '[[diamond]] ${fmtInt(pack.gems)}',
    // 첫 구매: 같은 만큼 더 (2배)
    // 첫 구매: '+100 보너스' 를 눈에 띄는 딱지로, 모서리 딱지는 '2배 · 첫 구매' 로 통일 (D-109)
    note: first
        ? tr('shop.bonusChip', {
            'n': fmtInt(pack.gems * (Gems.firstBuyMultiplier - 1)),
          })
        : null,
    noteChip: first,
    sticker: first
        ? (
            tr('shop.timesShort', {'n': Gems.firstBuyMultiplier}),
            tr('shop.firstShort'),
          )
        : off > 0
        ? ('$off%', tr('starter.off'))
        : null,
    strike: first || off <= 0 ? null : money!.label(worth),
    tag: first || off > 0
        ? null
        : pack.valueX >= 1.95
        ? tr('shop.bonusX', {
            'n': pack.valueX.toStringAsFixed(pack.valueX < 3.05 ? 0 : 1),
          })
        : pack.bonusPct > 0
        ? tr('shop.bonus', {'n': pack.bonusPct})
        : null,
    button: storePriceLabel(d?.price, '₩${fmtInt(pack.krw)}'),
    enabled: d != null && !billing.purchasing,
    why: tr('shop.storeSoon'),
    onTap: () => billing.buyGems(pack),
  );
}

/// 상점 카드 격자: 3열 (휴대폰 폭이 좁으면 2열).
class _CardGrid extends StatelessWidget {
  const _CardGrid(this.cards);
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final cols = c.maxWidth < 330 ? 2 : 3;
      const gap = 8.0;
      final w = (c.maxWidth - gap * (cols - 1)) / cols;
      return Wrap(
        spacing: gap,
        // 줄 사이를 넓혀 테두리에 걸친 판촉 딱지가 윗줄 카드에 닿지 않게
        runSpacing: 16,
        children: [for (final card in cards) SizedBox(width: w, child: card)],
      );
    },
  );
}

/// 상점 카드: 위 그림 · 이름 · 짧은 설명 · 아래 버튼 (가격).
/// 재화(다이아 · 코인)로 사기 전에 묻는다: '구매하시겠어요?' + 그림 · 이름 · 가격. 사면 true.
Future<bool> confirmPurchase(
  BuildContext context, {
  required ArtRef art,
  required String title,
  required String price,
  String? detail,
  String? heading,
  String? okLabel,
}) async {
  final ok = await popDialog<bool>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: 'candy_village',
      title: IconText(
        heading ?? tr('buy.confirmTitle'),
        textAlign: TextAlign.center,
      ),
      stage: ArtImage(art, size: 110),
      content: OfferPlate(big: title, note: detail),
      actionsAlignment: MainAxisAlignment.center,
      onClose: () => Navigator.pop(ctx, false),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: IconText(tr('common.cancel')),
        ),
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            'button_green',
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: FitLine.oneLine(
            '${okLabel ?? tr('buy.confirm')}  $price',
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
  return ok == true;
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({
    required this.icon,
    required this.title,
    required this.button,
    required this.enabled,
    required this.onTap,
    this.note,
    this.tag,
    this.sticker,
    this.strike,
    this.ad = false,
    this.confirm = false,
    this.dot = false,
    this.noteChip = false,
    this.detail,
    this.why,
  });

  /// 꺼진 버튼을 눌렀을 때의 이유 (D-322).
  final String? why;

  /// '구매하시겠어요?' 창에 덧붙이는 설명 (부스트 효과).
  final String? detail;

  /// 설명 줄을 색 딱지로 (다이아 팩 첫 구매 보너스).
  final bool noteChip;

  /// 재화로 사는 칸: 누르면 '구매하시겠어요?' 를 먼저 묻는다 (결제 · 광고 · 무료 칸은 묻지 않음).
  final bool confirm;

  /// 빨간 점: 무료 · 광고 남음 · 코인으로 살 수 있음 (다이아 · 결제는 없음, D-062).
  final bool dot;
  final ArtRef icon;
  final String title;
  final String? note;
  final String? tag;

  /// 모서리에 걸치는 빨간 톱니 딱지 (큰 글자 · 작은 글자), 예: ('+177%', '첫 구매').
  final (String, String)? sticker;

  /// 줄 그은 원래 값 (다이아 팩).
  final String? strike;
  final String button;
  final bool enabled;
  final bool ad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      // 폰 글자를 크게 해 두면 그만큼 높게 (글자 세 줄 높이쯤, D-392)
      height: 178 + MediaQuery.textScalerOf(context).scale(50) - 50,
      padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              SizedBox(
                height: 62,
                child: Center(child: ArtImage(icon, size: 58)),
              ),
              const SizedBox(height: 2),
              FitLine.oneLine(title, style: const TextStyle(fontSize: 15)),
              // 설명은 두 줄까지 (아래 빈 자리를 쓴다, 한 줄에 줄이면 너무 작아졌다 D-139)
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: noteChip ? 22 : 18),
                child: strike != null
                    ? Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: StrikePrice(strike!, size: 15, delay: 500),
                      )
                    : note == null
                    ? null
                    : noteChip
                    ? Container(
                        margin: const EdgeInsets.only(top: 2),
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0533D),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: FitLine.oneLine(
                          note!,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white,
                          ),
                        ),
                      )
                    // 줄을 정해 둔 설명(부스트: 효과 / 시간)은 줄마다 맞춰 그대로 두 줄
                    : note!.contains('\n')
                    ? Column(
                        children: [
                          for (final line in note!.split('\n'))
                            FitLine.oneLine(
                              line,
                              style: const TextStyle(
                                fontSize: 12,
                                height: 1.15,
                                color: Color(0xFF8A7660),
                              ),
                            ),
                        ],
                      )
                    : FitLine(
                        note!,
                        maxLines: 2,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.15,
                          color: Color(0xFF8A7660),
                        ),
                      ),
              ),
              const Spacer(),
              WhyTap(
                why: enabled ? null : why,
                child: SizedBox(
                  width: double.infinity,
                  height: 40,
                  child: FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        backgroundColor: ad ? Palette.ad : null,
                      ),
                      ad ? 'button_purple' : 'button_green',
                    ),
                    onPressed: !enabled
                        ? null
                        : confirm
                        ? () async {
                            if (await confirmPurchase(
                              context,
                              art: icon,
                              title: title,
                              price: button,
                              detail: detail,
                            )) {
                              onTap();
                            }
                          }
                        : onTap,
                    child: FitLine(
                      button,
                      style: const TextStyle(fontSize: 15),
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (sticker != null)
            Positioned(
              top: -16,
              left: -12,
              child: Transform.rotate(
                angle: -0.16,
                child: Container(
                  width: 62,
                  height: 62,
                  alignment: Alignment.center,
                  decoration: Art.frame('sale_badge').available
                      ? BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage(Art.frame('sale_badge').path),
                            fit: BoxFit.contain,
                          ),
                        )
                      : const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFE0533D),
                        ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FitLine(
                        sticker!.$1,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        sticker!.$2,
                        style: const TextStyle(
                          fontSize: 10,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          // 판촉 딱지는 카드 위 테두리에 걸쳐 가운데 (안쪽 왼쪽 위에 두면 다이아 그림을 가렸다)
          if (tag != null && sticker == null)
            Positioned(
              top: -19,
              left: 0,
              right: 0,
              child: Center(
                child: Shine(
                  child: TagRibbon(tag!, tone: tagTone(tag!), size: 11),
                ),
              ),
            ),
          // 살 수 있음 점은 다른 화면처럼 오른쪽 위 (판촉 딱지는 왼쪽 위)
          if (dot) const Positioned(right: 6, top: 6, child: RedDot()),
        ],
      ),
    );
  }
}

/// 시트 위쪽 보유 재화 캡슐.
class _WalletPill extends StatelessWidget {
  const _WalletPill(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(6, 3, 10, 3),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF7A5230), width: 2),
    ),
    child: IconText(text, style: const TextStyle(fontSize: 15)),
  );
}

/// 판촉 딱지 색: 성격마다 다르게 (무료 초록 · 부탁용 파랑 · 희귀 보라 · 추천 주황 · 그 밖 빨강).
TagTone tagTone(String tag) {
  if (tag == tr('market.freeTag') || tag == tr('shop.freeTag')) {
    return TagTone.green;
  }
  if (tag == tr('market.helperTag')) return TagTone.blue;
  if (tag == tr('market.rareTag')) return TagTone.purple;
  if (tag == tr('shop.featuredTag')) return TagTone.orange;
  return TagTone.gold;
}

/// 살짝 숨 쉬듯 커졌다 작아지는 강조 (구매 버튼).
class _Pulse extends StatefulWidget {
  const _Pulse({required this.child});
  final Widget child;

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: ScaleTransition(
      scale: Tween(
        begin: 0.97,
        end: 1.03,
      ).animate(CurvedAnimation(parent: _c, curve: Curves.easeInOut)),
      child: widget.child,
    ),
  );
}

/// 부스트 아이콘 (HUD · 창 공용).

/// 시간제 부스트 3종: 광고로 짧게, 다이아로 길게. 남은 시간은 쌓인다 (최대 60분).
Future<void> showBoostSheet(
  BuildContext context,
  GameState game, {
  required Future<bool> Function(AdKind kind) watchAd,
  required bool adFree,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('boost.title'),
    icon: 'boost',
    wallet: ['[[diamond]]${fmt(game.gems.toDouble())}'],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final k in BoostKind.values)
          _BoostRow(game: game, kind: k, watchAd: watchAd, adFree: adFree),
        IconText(
          tr('boost.note', {'n': Boosts.max.inMinutes}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    ),
  ),
);

class _BoostRow extends StatelessWidget {
  const _BoostRow({
    required this.game,
    required this.kind,
    required this.watchAd,
    required this.adFree,
  });
  final GameState game;
  final BoostKind kind;
  final Future<bool> Function(AdKind kind) watchAd;
  final bool adFree;

  @override
  Widget build(BuildContext context) {
    final on = game.boosted(kind);
    final room = game.canAddBoostOf(kind);
    final cost = Boosts.gemCost[kind]!;
    final tokens = game.boostTokenCount(kind);
    final pack = game.boostTokenPack(kind);

    // 두 줄 버튼: 위 아이콘 · 값, 아래 설명 (두 버튼 모두 같은 크기)
    Widget btn({
      required String frame,
      required String top,
      required String bottom,
      required bool light,
      required VoidCallback? onTap,
      String? why,
    }) => Expanded(
      child: WhyTap(
        why: onTap == null ? why : null,
        child: SizedBox(
          height: 60,
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12),
              ),
              frame,
            ),
            onPressed: onTap,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                FitLine.oneLine(
                  top,
                  iconScale: 1.1,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.1,
                    color: onTap == null
                        ? const Color(0xFF4F5E3C) // 비활성: 진한 회녹색
                        : light
                        ? Colors.white
                        : null,
                  ),
                ),
                FitLine.oneLine(
                  bottom,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.2,
                    color: onTap == null
                        ? const Color(0xFF4F5E3C)
                        : light
                        ? const Color(0xF2FFFFFF)
                        : const Color(0xFF4A3A22),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final full = tr('why.boostFull', {'n': Boosts.max.inMinutes});

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFFFF6D8) : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: on ? Palette.accent : const Color(0xFFE2D3B5),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              ArtImage(Art.icon(boostIcon(kind)), size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine(
                      tr('boost.${kind.name}'),
                      style: const TextStyle(fontSize: 17),
                    ),
                    IconText(
                      tr('boost.${kind.name}.note', {
                        'n': (Boosts.energySaveChance * 100).round(),
                      }),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.3,
                        color: Color(0xFF5E6B5E),
                      ),
                    ),
                  ],
                ),
              ),
              if (on)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Palette.accent,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconText(
                    '[[timer]]${fmtDuration(game.boostLeft(kind))}',
                    iconScale: 1.0,
                    style: const TextStyle(fontSize: 13, color: Colors.white),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              btn(
                frame: 'button_purple',
                top: adFree ? tr('boost.free') : '[[ad]] ${tr('boost.watch')}',
                why: room ? tr('toast.adLimit') : full,
                bottom: tr('boost.on', {'n': Boosts.perAd[kind]!.inMinutes}),
                light: true,
                onTap: room && game.canWatchAd(AdKind.boost)
                    ? () async {
                        if (await watchAd(AdKind.boost)) {
                          game.grantBoostAd(kind);
                          if (context.mounted) _boostBought(context, kind);
                        }
                      }
                    : null,
              ),
              const SizedBox(width: 10),
              tokens > 0
                  ? btn(
                      frame: 'button_green',
                      top:
                          '[[${boostIcon(kind)}]] ${tr('boost.count', {'n': tokens})}',
                      bottom: tr('boost.use', {'n': pack}),
                      light: true,
                      why: full,
                      onTap: room
                          ? () {
                              if (game.useBoostToken(kind)) sfx(Sfx.coin);
                            }
                          : null,
                    )
                  : btn(
                      frame: 'button_green',
                      top: '[[diamond]] $cost',
                      why: game.canBuyBoostOf(kind)
                          ? whyGems(game, cost)
                          : full,
                      bottom: tr('boost.on', {
                        'n': Boosts.perGems[kind]!.inMinutes,
                      }),
                      light: true,
                      onTap: game.canBuyBoostOf(kind) && game.gems >= cost
                          ? () async {
                              final go = await confirmPurchase(
                                context,
                                art: Art.icon(boostIcon(kind)),
                                title: tr('boost.${kind.name}'),
                                price: '[[diamond]] $cost',
                              );
                              if (go &&
                                  context.mounted &&
                                  game.buyBoost(kind)) {
                                _boostBought(context, kind, gems: true);
                              }
                            }
                          : null,
                    ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 상점 구역 제목: 아이콘 + 큰 글자 + 오른쪽으로 이어지는 선 (D-109, 구역이 또렷이 나뉘게).
class _ShopHeader extends StatelessWidget {
  const _ShopHeader(this.text, {this.icon, super.key});
  final String text;
  final String? icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8, left: 2, top: 4),
    child: Row(
      children: [
        if (icon != null) ...[
          ArtImage(Art.icon(icon!), size: 26),
          const SizedBox(width: 6),
        ],
        // 글자가 줄 몫의 5배까지 차지 (D-200: 반반이라 일본어 제목이 4줄로 쌓였다)
        Flexible(
          flex: 5,
          child: FitLine(
            text,
            style: const TextStyle(fontSize: 18, color: Color(0xFF5A3A22)),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 2,
            decoration: BoxDecoration(
              color: const Color(0xFFE2D3B5),
              borderRadius: BorderRadius.circular(1),
            ),
          ),
        ),
      ],
    ),
  );
}

/// 상점 바로가기 탭: 색 있는 버튼 + 아이콘 (D-113: 눈에 띄게). 누르면 그 구역으로 부드럽게 스크롤.
class _ShopTabs extends StatelessWidget {
  const _ShopTabs({required this.tabs, required this.keys});

  /// (글자, 아이콘, 버튼 그림)
  final List<(String, String, String)> tabs;
  final List<GlobalKey> keys;

  /// 탭 폭을 글자 폭에 맞춰 나눈다 (D-273: 옷 탭이 생겨 5개가 되자 같은 폭이면 긴 글자가 8px 까지 줄었다).
  static int _flex(String label) {
    final tp = TextPainter(
      text: TextSpan(text: label, style: const TextStyle(fontSize: 15)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    return (tp.width + 56).round();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8),
    child: Row(
      children: [
        for (var i = 0; i < tabs.length; i++) ...[
          if (i > 0) const SizedBox(width: 5),
          Expanded(
            flex: _flex(tabs[i].$1),
            child: SizedBox(
              height: 44,
              child: FilledButton(
                style: framedButton(
                  // 캡슐 테두리 안쪽까지 띄운다 (D-201: '다이아로 사기' 끝이 테두리에 가려졌다)
                  FilledButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    minimumSize: Size.zero,
                    foregroundColor: tabs[i].$3 == 'button_white'
                        ? Palette.text
                        : Colors.white,
                  ),
                  tabs[i].$3,
                ),
                onPressed: () {
                  final c = keys[i].currentContext;
                  if (c == null) return;
                  sfx(Sfx.tap);
                  Scrollable.ensureVisible(
                    c,
                    duration: const Duration(milliseconds: 380),
                    curve: Curves.easeOutCubic,
                  );
                },
                // 좁은 폰에서는 그림을 빼고 글자를 키운다 (D-200: 320 에서 글자가 8px 까지 줄었다)
                child: LayoutBuilder(
                  builder: (context, cs) => FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (cs.maxWidth >= 84) ...[
                          ArtImage(Art.icon(tabs[i].$2), size: 20),
                          const SizedBox(width: 3),
                        ],
                        Text(
                          tabs[i].$1,
                          maxLines: 1,
                          style: const TextStyle(fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

/// 정원 패스 이용 중: 큰 카드 대신 한 줄 (D-109). 남은 기간 + 혜택 보기.
class _PassSlimRow extends StatelessWidget {
  const _PassSlimRow({required this.game, required this.subscribed});
  final GameState game;
  final bool subscribed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFE6F7C8), Color(0xFFC9EBD9)],
      ),
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFF5FA83A), width: 2),
    ),
    child: Row(
      children: [
        ArtImage(Art.icon('garden_pass'), size: 40),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              FitLine(
                tr('shop.active'),
                style: const TextStyle(fontSize: 16, color: Palette.primary),
              ),
              IconText(
                subscribed
                    ? tr('pass.slimSub')
                    : tr('pass.slimLeft', {
                        'd': (game.passLeft.inHours + 23) ~/ 24,
                      }),
                maxLines: 1,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: Color(0xFF6B5638),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: Palette.text,
              minimumSize: const Size(0, 40),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            'button_white',
          ),
          onPressed: () => showPassSheet(context, game, subscribed: subscribed),
          child: IconText(
            tr('pass.open'),
            maxLines: 1,
            style: const TextStyle(fontSize: 15),
          ),
        ),
      ],
    ),
  );
}

class _ShopRow extends StatelessWidget {
  const _ShopRow({
    required this.icon,
    required this.title,
    required this.button,
    required this.enabled,
    required this.onTap,
    this.note,
    this.tag,
    this.sale,
    this.was,
    this.ad = false,
    this.dot = false,
    this.why,
  });

  /// 꺼진 버튼을 눌렀을 때의 이유 (D-322).
  final String? why;
  final bool dot;
  final ArtRef icon;
  final String title;
  final String? note;
  final String? tag;

  /// 할인 도장 (%) · 줄 그은 원래 값 (D-350).
  final int? sale;
  final String? was;
  final String button;
  final bool enabled;
  final bool ad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final row = _row(context);
    if (!dot && tag == null && sale == null) return row;
    return Stack(
      clipBehavior: Clip.none,
      // 점이 카드 크기를 바꾸지 않게 (Stack 이 받은 폭을 카드에 그대로 넘긴다, D-077)
      fit: StackFit.passthrough,
      children: [
        row,
        // 딱지는 카드 왼쪽 위 모서리에 걸쳐 (D-117, 상점 카드와 같은 자리)
        if (tag != null)
          Positioned(
            left: 8,
            top: -7,
            child: TagRibbon(tag!, tone: tagTone(tag!), size: 11),
          ),
        if (sale != null)
          Positioned(left: -8, top: -14, child: SaleStamp(sale!, size: 50)),
        if (dot) const Positioned(right: -4, top: -4, child: RedDot()),
      ],
    );
  }

  Widget _row(BuildContext context) {
    final texts = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        FitLine(
          title,
          maxLines: 2,
          minScale: 0.8,
          style: const TextStyle(fontSize: 17),
        ),
        if (note != null)
          FitLine(
            note!,
            style: const TextStyle(
              fontSize: 13.5,
              height: 1.4,
              color: Color(0xFF5E6B5E),
            ),
          ),
        if (was != null) StrikePrice(was!, size: 14, delay: 500),
      ],
    );
    final btn = CostButton(
      label: button,
      why: why,
      onPressed: enabled ? onTap : null,
      frame: ad ? 'button_purple' : 'button_green',
    );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: AdaptiveRow(
        leading: ArtImage(icon, size: 46),
        body: texts,
        trailing: btn,
        fitText: title,
        fitStyle: const TextStyle(fontSize: 17),
      ),
    );
  }
}

// ---------------------------------------------------------------- 설정

/// 설정: 언어 전환 + 계정 영역(로그인/연결/삭제는 accountSection 으로 주입).
Future<void> showSettingsSheet(
  BuildContext context, {
  required Listenable listen,
  required Widget Function() accountSection,
  String version = '',
  GameState? game,
}) => showGameSheet(
  context,
  listen,
  () => SheetFrame(
    title: tr('settings.title'),
    // 설정 화면은 영역 · 버튼을 모두 settings_kit 하나로 (D-175: 높이 · 모양이 제각각이었다)
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SetSection(
          title: tr('settings.general'),
          child: ListenableBuilder(
            listenable: Listenable.merge([
              AudioService.instance,
              NotifyService.instance,
            ]),
            builder: (context, _) {
              Widget sw(
                String title,
                bool value,
                ValueChanged<bool> onChanged, {
                String? note,
              }) => InkWell(
                // 줄 어디를 눌러도 켜고 끈다. 스위치는 게임 토글 그림 (D-201)
                onTap: () => onChanged(!value),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(title, style: const TextStyle(fontSize: 18)),
                            if (note != null)
                              Text(note, style: const TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      GameToggle(value: value, onChanged: onChanged),
                    ],
                  ),
                ),
              );
              // 소리 크기 막대 (D-374). 왼쪽 끝이 꺼짐
              Widget bar(
                String title,
                double value,
                Future<void> Function(double, {bool save}) set, [
                void Function(Sfx)? sample,
              ]) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: FitLine(
                        title,
                        maxLines: 2,
                        style: const TextStyle(fontSize: 18, height: 1.15),
                      ),
                    ),
                    Expanded(
                      flex: 6,
                      child: GameSlider(
                        label: title,
                        value: value,
                        onChanged: (v) => set(v, save: false),
                        onEnd: (v) {
                          set(v);
                          sample?.call(Sfx.merge);
                        },
                      ),
                    ),
                  ],
                ),
              );
              final a = AudioService.instance;
              return Column(
                children: [
                  sw(
                    tr('settings.notify'),
                    // 기기 알림이 꺼져 있으면 꺼짐으로 보인다 (D-211: 켜짐인데 허용 버튼이 또 있던 것)
                    NotifyService.instance.shownOn,
                    NotifyService.instance.setOn,
                    note: tr('settings.notifyNote', NotifyService.hoursArgs),
                  ),
                  bar(tr('settings.music'), a.musicLevel, a.setMusicLevel),
                  // 손을 떼면 그 크기로 한 번 들려준다
                  bar(tr('settings.sfx'), a.sfxLevel, a.setSfxLevel, sfx),
                  sw(tr('settings.haptic'), a.hapticOn, (v) {
                    a.setHaptic(v);
                    if (v) haptic(Haptic.tap);
                  }),
                  sw(
                    tr('settings.mergeHint'),
                    a.mergeHintOn,
                    a.setMergeHint,
                    note: tr('settings.mergeHintNote'),
                  ),
                  if (game != null &&
                      game.effects.length == 1 &&
                      game.effects.contains(Starter.effect))
                    sw(
                      tr('settings.effect'),
                      game.effectOn == Starter.effect,
                      (v) => game.setEffect(v ? Starter.effect : null),
                      note: tr('settings.effectNote'),
                    ),
                ],
              );
            },
          ),
        ),
        if (game != null && game.effects.any((e) => e != Starter.effect))
          SetSection(
            title: tr('settings.fx'),
            child: StatefulBuilder(
              builder: (context, set) => LayoutBuilder(
                builder: (context, c) {
                  final choices = [
                    (null, tr('settings.fx.off')),
                    if (game.effects.contains(Starter.effect))
                      (Starter.effect, tr('settings.fx.season')),
                    for (final e in game.effects)
                      if (e != Starter.effect) (e, tr('event.free.$e')),
                  ];
                  final size = setUniformSize(context, [
                    for (final (_, label) in choices) label,
                  ], (c.maxWidth - kSetGap) / 2 - 40);
                  Widget button((String?, String) x) => SetButton(
                    x.$2,
                    fontSize: size,
                    kind: game.effectOn == x.$1
                        ? SetKind.primary
                        : SetKind.secondary,
                    onPressed: () => set(() => game.setEffect(x.$1)),
                  );
                  // 홀수면 마지막 것은 한 줄 가득 (빈칸 없이)
                  final even = choices.length ~/ 2 * 2;
                  return SetColumn(
                    children: [
                      SetGrid(
                        children: [
                          for (final x in choices.take(even)) button(x),
                        ],
                      ),
                      for (final x in choices.skip(even)) button(x),
                    ],
                  );
                },
              ),
            ),
          ),
        SetSection(
          title: tr('settings.language'),
          child: LayoutBuilder(
            builder: (context, c) {
              final choices = L10n.supported.entries.toList();
              final hasOdd = choices.length.isOdd;
              final paired = choices.take(choices.length - (hasOdd ? 1 : 0));
              final size = setUniformSize(
                context,
                paired.map((e) => e.value).toList(),
                (c.maxWidth - kSetGap) / 2 - 40,
              );
              Widget button(MapEntry<String, String> e, double size) =>
                  SetButton(
                    e.value,
                    fontSize: size,
                    kind: L10n.instance.lang == e.key
                        ? SetKind.primary
                        : SetKind.secondary,
                    onPressed: () => L10n.instance.setLanguage(e.key),
                  );
              // Keep native language names legible on narrow screens or
              // with larger system text, rather than squeezing every chip.
              if (size < 11) {
                final wideSize = setUniformSize(
                  context,
                  choices.map((e) => e.value).toList(),
                  c.maxWidth - 40,
                );
                return SetColumn(
                  children: [for (final e in choices) button(e, wideSize)],
                );
              }
              return SetColumn(
                children: [
                  if (paired.isNotEmpty)
                    SetGrid(
                      children: [for (final e in paired) button(e, size)],
                    ),
                  if (hasOdd)
                    button(
                      choices.last,
                      setUniformSize(context, [
                        choices.last.value,
                      ], c.maxWidth - 40),
                    ),
                ],
              );
            },
          ),
        ),
        SetSection(title: tr('settings.account'), child: accountSection()),
        SetSection(
          title: tr('settings.help'),
          child: SetColumn(
            children: [
              // 새 버전이 있으면 업데이트 (알림 창을 닫았어도 여기서, D-173)
              ListenableBuilder(
                listenable: UpdateService.instance,
                builder: (context, _) {
                  final u = UpdateService.instance;
                  final (label, onTap) = switch (u.phase) {
                    UpdatePhase.available || UpdatePhase.failed => (
                      tr('update.settings'),
                      u.startFromSettings,
                    ),
                    UpdatePhase.downloading => (
                      tr('update.pill', {'pct': (u.progress * 100).round()}),
                      null,
                    ),
                    UpdatePhase.downloaded => (
                      tr('update.pillReady'),
                      u.complete,
                    ),
                    UpdatePhase.none => ('', null),
                  };
                  if (label.isEmpty) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(bottom: kSetGap),
                    child: SetButton(
                      label,
                      kind: SetKind.primary,
                      onPressed: onTap,
                    ),
                  );
                },
              ),
              ...[
                // 문제 알리기: 글 + 진단이 운영팀에 바로 간다
                Builder(
                  builder: (ctx) => SetButton(
                    '[[letter]] ${tr('report.button')}',
                    onPressed: () =>
                        showReportDialog(ctx, version: version, game: game),
                  ),
                ),
                // 플레이 스토어 페이지 (리뷰 쓰기, D-171): 사용자가 누를 때만, 보상 없음
                SetButton(
                  '[[heart]] ${tr('settings.review')}',
                  onPressed: Prompts.openStore,
                ),
              ],
              if (version.isNotEmpty)
                IconText(
                  tr('settings.version', {'v': version}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black45),
                ),
            ],
          ),
        ),
      ],
    ),
  ),
);

/// 부스트를 얻었을 때 (광고 · 다이아): 부스트 그림 + 몇 분.
void _boostBought(BuildContext context, BoostKind k, {bool gems = false}) =>
    gems
    // 다이아로 산 부스트는 닫힐 때까지 그림으로 (D-231)
    ? RewardPopup.showGoods(
        context,
        goods: [Goods(IconText.resolve(boostIcon(k)), tr('boost.${k.name}'))],
        sub: tr('goods.boostMin', {'n': Boosts.perGems[k]!.inMinutes}),
      )
    : RewardPopup.show(
        context,
        const Reward(),
        title: tr(gems ? 'reward.bought' : 'reward.ad'),
        art: IconText.resolve(boostIcon(k)),
        sub: tr('reward.boostAd', {
          'name': tr('boost.${k.name}'),
          'n': (gems ? Boosts.perGems[k]! : Boosts.perAd[k]!).inMinutes,
        }),
      );

/// 재화 캡슐 옆에 제목이 두 줄 안에 들어가지 않으면 true (그때는 캡슐을 아래 줄로).
bool _titleCrowded(BuildContext context, String title, int pills) {
  // 시트 안쪽 폭: 화면 - 프레임(12) - 제목 여백(20) - 캡슐(하나 96 + 사이 6)
  final room = MediaQuery.sizeOf(context).width - 32 - pills * 102;
  if (room < 120) return true;
  final tp = TextPainter(
    text: TextSpan(
      text: title.replaceAll(RegExp(r'\[\[[a-z_0-9:]+\]\]'), '■■'),
      style: DefaultTextStyle.of(context).style
          .merge(const TextStyle(fontSize: 21 * 0.85)),
    ),
    textDirection: TextDirection.ltr,
    textScaler: MediaQuery.textScalerOf(context),
    maxLines: 1,
  )..layout(maxWidth: room * 0.92);
  return tp.didExceedMaxLines;
}

/// 긴 창의 줄을 나눠 만든다 (D-403): 창이 올라오는 동안에는 보이는 만큼([first])만, 다 올라오면
/// 나머지를 몇 프레임에 나눠 붙인다. 상점처럼 줄이 많은 창이 열릴 때 멈칫하지 않게.
class StagedColumn extends StatefulWidget {
  const StagedColumn(this.column, {super.key});
  final Column column;
  static const int first = 10;

  @override
  State<StagedColumn> createState() => _StagedColumnState();
}

class _StagedColumnState extends State<StagedColumn> {
  int _n = StagedColumn.first;
  bool _all = false;
  Animation<double>? _in;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_all || _in != null) return;
    final a = ModalRoute.of(context)?.animation;
    if (a == null || a.isCompleted) {
      _all = true;
      return;
    }
    _in = a..addStatusListener(_opened);
    // 처음 줄들로 창이 다 차지 않으면 나누지 않는다 (올라오다가 창이 커져 보인다)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _all) return;
      final p = Scrollable.maybeOf(context)?.position;
      if (p == null || !p.hasContentDimensions || p.maxScrollExtent <= 0) {
        setState(() => _all = true);
      }
    });
  }

  void _opened(AnimationStatus s) {
    if (s == AnimationStatus.completed) _more();
  }

  void _more() {
    if (!mounted || _all) return;
    final total = widget.column.children.length;
    setState(() {
      _n += max(4, (total / 6).ceil());
      _all = _n >= total;
    });
    if (!_all) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _more());
    }
  }

  @override
  void dispose() {
    _in?.removeStatusListener(_opened);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.column;
    if (_all || c.children.length <= _n) return c;
    return Column(
      key: c.key,
      mainAxisSize: c.mainAxisSize,
      mainAxisAlignment: c.mainAxisAlignment,
      crossAxisAlignment: c.crossAxisAlignment,
      children: c.children.sublist(0, _n),
    );
  }
}

class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.title,
    required this.child,
    this.wallet = const [],
    this.pinned,
    this.bottom,
    this.icon,
    this.lead,
    this.help,
    this.eager = false,
    this.fill = false,
  });
  final String title;
  final Widget child;

  /// 내용이 짧아도 늘 같은 높이 (탭을 옮길 때 창이 줄었다 늘었다 하지 않게, D-408).
  final bool fill;

  /// 열자마자 아래쪽 줄로 데려가는 창: 줄을 나눠 만들지 않는다 ([StagedColumn]).
  final bool eager;

  /// 제목 옆 물음표: 누르면 그림 설명 창 (D-395).
  final Explain? help;

  /// 제목 왼쪽에 두는 작은 버튼 (강화 창 구매 수량, D-310). 재화 캡슐이 있는 창에서만.
  final Widget? lead;

  /// 제목 앞 그림 (제목 글에 그림이 없을 때). 모든 창 머리를 '그림 + 제목' 가운데로 맞춘다 (D-201).
  final String? icon;

  /// 제목 아래에 고정하는 줄 (상점의 바로가기 탭, D-109). 스크롤해도 보인다.
  final Widget? pinned;

  /// 맨 아래에 고정하는 줄 (패스 값 버튼, D-465). 스크롤해도 보인다.
  final Widget? bottom;

  /// 제목 오른쪽에 고정하는 보유 재화 캡슐 (이 화면에서 쓰는 재화, D-080). 예: '[[star]]1240'
  final List<String> wallet;

  /// 창 머리 (D-322): 왼쪽에 재화, 가운데 제목, 오른쪽 끝에 닫기 — 모든 창이 같은 자리.
  /// 제목이 길거나 재화가 둘이면 재화를 아래 줄로 내린다.
  Widget _header(BuildContext context, String title) {
    final close = CloseX(onTap: () => Navigator.of(context).maybePop());
    final heading = FitLine(
      title,
      maxLines: 2,
      minScale: 0.7,
      textAlign: TextAlign.center,
      style: const TextStyle(fontSize: 21),
    );
    final left = [?lead, for (final w in wallet) _WalletPill(w)];
    final below = left.length > 1 || _titleCrowded(context, title, left.length);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            // 닫기와 같은 폭을 왼쪽에도 두어 제목이 한가운데
            if (left.isEmpty || below)
              const SizedBox(width: 44)
            else
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 44),
                child: left.single,
              ),
            const SizedBox(width: 4),
            Expanded(
              child: help == null
                  ? heading
                  : GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        sfx(Sfx.tap);
                        showExplain(context, help!);
                      },
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(child: heading),
                          const SizedBox(width: 6),
                          const AskDot(size: 24),
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 4),
            close,
          ],
        ),
        if (below && left.isNotEmpty)
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 4,
            children: left,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final title = icon != null && !this.title.startsWith('[[')
        ? '[[$icon]] ${this.title}'
        : this.title;
    // 손잡이 · 제목은 고정, 내용만 프레임 안쪽에서 스크롤 (테두리 위로 넘쳐 그려지지 않게 잘라 낸다)
    return FrameBox(
      frame: 'panel',
      fallback: const BoxDecoration(),
      corner: 26,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
      child: SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          child: Column(
            mainAxisSize: fill ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 5,
                  decoration: BoxDecoration(
                    color: Colors.black26,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: _header(context, title),
              ),
              const SizedBox(height: 6),
              if (pinned != null) ...[pinned!, const SizedBox(height: 8)],
              Flexible(
                fit: fill && bottom != null ? FlexFit.tight : FlexFit.loose,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SproutScrollbar(
                    builder: (c) => SingleChildScrollView(
                      controller: c,
                      padding: const EdgeInsets.fromLTRB(10, 2, 14, 8),
                      // 스크롤은 다 그려 둔 내용을 옮기기만 (D-403: 전에는 매 프레임 내용을 다시 그렸다)
                      child: RepaintBoundary(
                        child: switch (child) {
                          final Column c
                              when !eager &&
                                  c.children.length > StagedColumn.first =>
                            StagedColumn(c),
                          _ => child,
                        },
                      ),
                    ),
                  ),
                ),
              ),
              ?bottom,
            ],
          ),
        ),
      ),
    );
  }
}

/// '문제 알리기' 창: 무슨 일이 있었는지 적으면 앱 버전 · 언어 · 레벨 · 구역이 함께 운영팀에 간다.
Future<void> showReportDialog(
  BuildContext context, {
  String version = '',
  GameState? game,
}) async {
  final c = TextEditingController();
  final text = await popDialog<String>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: 'renew_meadow',
      title: IconText(tr('report.title'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtImage(Art.mint('report', fallbackPose: 'wave'), size: 84),
          const SizedBox(height: 8),
          TextField(
            controller: c,
            maxLength: FeedbackService.maxText,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: tr('report.hint'),
              hintMaxLines: 3,
              // 적은 글과 헷갈리지 않게 옅은 색 (D-202)
              hintStyle: const TextStyle(color: Colors.black26),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          IconText(
            tr('report.note'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      onClose: () => Navigator.pop(ctx),
      actions: [
        // 빈 칸이면 보내기를 잠가 둔다
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: c,
          builder: (_, v, _) => FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size(140, 48)),
              'button_green',
            ),
            onPressed: v.text.trim().isEmpty
                ? null
                : () => Navigator.pop(ctx, c.text),
            child: IconText(
              tr('report.send'),
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
      ],
    ),
  );
  if (text == null || text.trim().isEmpty) return;
  final sent = await FeedbackService.send(text, {
    'version': version,
    'lang': L10n.instance.lang,
    if (game != null) 'level': '${game.level}',
    if (game != null) 'area': '${game.currentArea + 1}',
  });
  if (context.mounted) {
    TopToast.show(context, tr(sent ? 'report.sent' : 'report.saved'));
  }
}

// ---------------------------------------------------------------- 정원 패스 혜택 (D-074)

/// 정원 패스 이용 중: 무엇을 얼마나 쓰고 있는지 (오늘 남은 광고 없는 보상 · 다이아 · 칸 · 누적).
Future<void> showPassSheet(
  BuildContext context,
  GameState game, {
  bool subscribed = false,
}) => showGameSheet(context, game, () {
  // 첫 줄은 상태, 둘째 줄은 언제까지
  final u = game.passUntil;
  final state =
      (subscribed || u == null
              ? tr('pass.sub')
              : tr('pass.until', {
                  'date': fmtDateTime(u),
                  'd': (game.passLeft.inHours + 23) ~/ 24,
                }))
          .replaceAll('[[garden_pass]] ', '')
          .split('\n');
  String left(AdKind k) => tr('pass.left', {
    'n': game.adsLeft(k),
    'max': GameConfig.adDailyCap[k] ?? 0,
  });
  final ads = <(String, String, AdKind, bool)>[
    (
      'energy',
      tr('pass.ad.energy', {'n': Tuning.energyAdAmount}),
      AdKind.energy,
      game.isUnlocked(Feature.energyAd),
    ),
    ('boost', tr('boost.title'), AdKind.boost, game.isUnlocked(Feature.boost)),
    (
      'coinbag',
      tr('ctrl.coinBag'),
      AdKind.coinBag,
      game.isUnlocked(Feature.coinBag),
    ),
    (
      'diamond',
      tr('shop.adGemsShort', {'n': GameConfig.adGems}),
      AdKind.gems,
      true,
    ),
    ('heart', tr('order.quotaMore'), AdKind.quota, true),
    ('refresh', tr('pass.ad.refresh'), AdKind.refresh, true),
    ('shop', tr('pass.ad.market'), AdKind.market, game.dailyShopOpen),
  ];
  return SheetFrame(
    title: tr('menu.removeAds'),
    icon: 'garden_pass',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHero(
          bg: 'greenhouse',
          big: state.first,
          note: state.length > 1 ? state[1] : tr('pass.card.hook'),
          art: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ArtImage(Art.friend(Friends.byId('bori'), happy: true), size: 88),
              ArtImage(Art.icon('garden_pass'), size: 60),
            ],
          ),
        ),
        if (game.lampOn) ...[
          const SizedBox(height: 12),
          _LampRow(area: Garden.areaAt(game.homeArea).id),
        ],
        const SizedBox(height: 12),
        IconText(tr('pass.total'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        PassTotals(game: game),
        const SizedBox(height: 12),
        IconText(tr('pass.todayAds'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        FactCard([
          for (final (icon, label, k, open) in ads)
            if (open)
              Fact(
                IconText.resolve(icon),
                label,
                left(k),
                done: game.adsLeft(k) == 0,
              ),
        ]),
        const SizedBox(height: 12),
        IconText(tr('pass.daily'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        FactCard([
          Fact(
            Art.icon('diamond'),
            tr('pass.gems', {'n': OrderQuota.passDailyGems}),
            tr(game.passGemsClaimedToday ? 'pass.got' : 'pass.inMail'),
            done: game.passGemsClaimedToday,
          ),
          Fact(
            Art.icon('energy'),
            tr('pass.energy', {'n': OrderQuota.passEnergyCap}),
            tr('pass.on'),
            done: true,
          ),
          Fact(
            Art.icon('storage'),
            tr('pass.vault', {'n': GameConfig.passVault.length}),
            tr('pass.vaultUsed', {
              'n': game.passVaultUsed,
              'max': GameConfig.passVault.length,
            }),
            sub: tr('pass.vaultSub'),
          ),
          Fact(
            IconText.resolve('xp'),
            tr('pass.xp', {'p': OrderQuota.passXpPct}),
            tr('pass.on'),
            done: true,
          ),
          Fact(
            IconText.resolve('star'),
            tr('pass.quota', {'n': OrderQuota.passShown}),
            tr('pass.on'),
            done: true,
          ),
        ]),
      ],
    ),
  );
});

/// 정원 등불 (D-414): 패스를 쓰는 동안 정원마다 어울리는 등불. 지금 첫 화면 정원의 것을 보여 준다.
class _LampRow extends StatelessWidget {
  const _LampRow({required this.area});
  final String area;

  @override
  Widget build(BuildContext context) {
    final (n, _, _) = PassLamp.of(area);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 14, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3C4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE0A93A), width: 1.5),
      ),
      child: Row(
        children: [
          Image.asset(
            PassLamp.art(n),
            height: 54,
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine(
                  tr('lamp.$n'),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 17,
                    color: Color(0xFF5A3A1E),
                  ),
                ),
                const SizedBox(height: 2),
                FitLine(
                  tr('pass.lampOn'),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF8A5A1E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 정원 패스 가치표 (D-081): 광고처럼 한눈에. 큰 배율 + 작은 칸 4개 + 한 줄 각주.
class PassValueTable extends StatelessWidget {
  const PassValueTable({super.key});

  static String _comma(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  @override
  Widget build(BuildContext context) {
    final tiles = [
      for (final (k, n, g) in PassValue.perDay())
        (
          switch (k) {
            AdKind.energy => 'energy',
            AdKind.boost => 'boost',
            _ => 'diamond',
          },
          tr(
            switch (k) {
              AdKind.energy => 'pass.value.energy',
              AdKind.boost => 'pass.value.boost',
              _ => 'pass.value.gems',
            },
            {'n': n},
          ),
          g,
        ),
      ('diamond', tr('pass.value.daily'), PassValue.dailyGems),
    ];
    Widget tile((String, String, int) t) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
        ),
        child: Column(
          children: [
            ArtImage(IconText.resolve(t.$1), size: 30),
            const SizedBox(height: 2),
            // 줄 수 제한 없이 (스페인어는 세 줄이 되기도 한다, 자르지 않게)
            FitLine(
              t.$2,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11.5,
                height: 1.15,
                color: Color(0xFF6B5A44),
              ),
            ),
            const SizedBox(height: 2),
            IconText(
              '[[diamond]]${t.$3}',
              style: const TextStyle(fontSize: 15, color: Palette.primary),
            ),
          ],
        ),
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 좁은 폰(320dp)에서는 2 × 2 로 (한 줄 4칸이면 글씨가 너무 작아졌다, D-139)
        LayoutBuilder(
          builder: (context, c) => c.maxWidth < 330
              ? Column(
                  children: [
                    for (var r = 0; r < tiles.length; r += 2)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            for (final t in tiles.skip(r).take(2)) tile(t),
                          ],
                        ),
                      ),
                  ],
                )
              : Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [for (final t in tiles) tile(t)],
                ),
        ),
        const SizedBox(height: 4),
        IconText(
          tr('pass.value.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, color: Color(0xFF9A8A73)),
        ),
      ],
    );
  }
}

/// 정원 패스: 지금까지 받은 혜택 (D-081). 숫자 칸 3개.
class PassTotals extends StatelessWidget {
  const PassTotals({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    Widget tile(String icon, String label, String value) => Expanded(
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 3),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
        ),
        child: Column(
          children: [
            ArtImage(IconText.resolve(icon), size: 30),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(fontSize: 20, color: Palette.primary),
            ),
            // 말마다 줄 수가 달라도 세 칸 높이는 같게
            SizedBox(
              height: 30,
              child: Center(
                child: FitLine(
                  label,
                  maxLines: 2,
                  minScale: 0.85,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.15,
                    color: Color(0xFF6B5A44),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    final ads = game.passAdsSkipped;
    return Row(
      children: [
        tile('ad', tr('pass.total.ads'), tr('pass.total.n', {'n': ads})),
        tile(
          'diamond',
          tr('pass.total.gems'),
          PassValueTable._comma(game.passGemsGiven),
        ),
        tile(
          'timer',
          tr('pass.total.time'),
          tr('pass.total.min', {'n': (ads * 30 / 60).round()}),
        ),
      ],
    );
  }
}

/// 강화 도우미 칸 (D-434): 강화 창 맨 위에서 켜고 끄고, 지난 단계까지 얼마나 왔는지.
class _HelperCard extends StatelessWidget {
  const _HelperCard({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final (:now, :best) = game.helperProgress;
    final done = now >= best;
    final on = game.autoBuyOn;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(11, 9, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              ArtImage(Art.icon(Renewal.of(SeedPerk.autoBuy).icon), size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine.oneLine(
                      tr('seeds.autoBuy'),
                      style: const TextStyle(fontSize: 16, height: 1.2),
                    ),
                    FitLine(
                      !on
                          ? tr('helper.off')
                          : done
                          ? tr('helper.one')
                          : tr('helper.all'),
                      maxLines: 2,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.25,
                        color: Color(0xFF7A6650),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              CostButton(
                width: 84,
                frame: on ? 'button_gold' : 'button_white',
                label: tr(on ? 'seeds.on' : 'seeds.off'),
                onPressed: () => game.setAutoBuy(!on),
              ),
            ],
          ),
          if (on && !done) ...[
            const SizedBox(height: 7),
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: now / best,
                      minHeight: 9,
                      backgroundColor: const Color(0xFFEDE3CE),
                      color: Palette.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$now / $best',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6B5638),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
