import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/top_toast.dart';
import 'widgets/why_tap.dart';
import 'field_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/format.dart';
import '../game/game_state.dart';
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
import 'offers_ui.dart';
import 'outfit_shop_ui.dart';
import 'renew_ui.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/adaptive_row.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/reward_popup.dart';
import 'widgets/wear_pop.dart';
import 'widgets/sprout_scrollbar.dart';
import '../services/prompt_service.dart';
import '../services/update_service.dart';
import 'widgets/settings_kit.dart';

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
    builder: (_) => SheetRebuilder(listen: listen, build: build),
  );
}

/// 창 다시 그리기 (D-157): 게임 틱(0.1초)마다 창 전체를 다시 그리면 스크롤이 끊긴다.
/// 틱 알림은 1초에 한 번, 스크롤하는 동안에는 멈췄다가 끝나면 한 번. 구매 같은 다른 알림은 바로.
class SheetRebuilder extends StatefulWidget {
  const SheetRebuilder({super.key, required this.listen, required this.build});
  final Listenable listen;
  final Widget Function() build;

  @override
  State<SheetRebuilder> createState() => _SheetRebuilderState();
}

class _SheetRebuilderState extends State<SheetRebuilder> {
  static const _tickGap = Duration(seconds: 1);
  final _since = Stopwatch()..start();
  late final Listenable _all = Listenable.merge([widget.listen, L10n.instance]);
  bool _dirty = false;
  int _scrolling = 0;

  @override
  void initState() {
    super.initState();
    _all.addListener(_changed);
  }

  @override
  void dispose() {
    _all.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    final l = widget.listen;
    final tick = l is GameState && l.tickNotifying;
    if (tick && (_scrolling > 0 || _since.elapsed < _tickGap)) {
      _dirty = true;
      return;
    }
    _rebuild();
  }

  void _rebuild() {
    if (!mounted) return;
    _dirty = false;
    _since.reset();
    setState(() {});
  }

  /// 맨 위에서 더 끌어내린 거리 (D-211). 알림창처럼 크게 끌어내리면 창을 닫는다.
  /// 보통 스크롤(맨 위가 아닐 때 · 작게 당김)은 그대로 스크롤만 한다.
  double _pull = 0;
  static const double closePull = 120;

  bool _onScroll(ScrollNotification n) {
    if (n is ScrollStartNotification) {
      _scrolling++;
    } else if (n is ScrollEndNotification) {
      _scrolling = max(0, _scrolling - 1);
      if (_scrolling == 0 && _dirty) _rebuild();
      if (_pull > 0) {
        final close = _pull >= closePull;
        setState(() => _pull = 0);
        if (close && mounted) Navigator.of(context).maybePop();
      }
    } else if (n.metrics.axis == Axis.vertical) {
      // 손가락으로 맨 위에서 아래로 더 당길 때만 (튕김 · 관성은 빼고)
      if (n is OverscrollNotification &&
          n.dragDetails != null &&
          n.overscroll < 0) {
        setState(() => _pull += -n.overscroll);
      } else if (n is ScrollUpdateNotification &&
          n.dragDetails != null &&
          n.metrics.pixels < n.metrics.minScrollExtent) {
        // 튕기는 스크롤(iOS 식): 맨 위보다 내려간 만큼
        setState(() => _pull = n.metrics.minScrollExtent - n.metrics.pixels);
      } else if (n is ScrollUpdateNotification &&
          _pull > 0 &&
          (n.scrollDelta ?? 0) > 0) {
        setState(() => _pull = max(0, _pull - n.scrollDelta!));
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        // 당긴 만큼 창이 조금 따라 내려와 '닫힌다'는 느낌을 준다
        child: Transform.translate(
          offset: Offset(0, min(_pull, closePull * 1.5) * 0.5),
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
  GlobalKey? buyKey,
) => showGameSheet(context, game, () {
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
  return SheetFrame(
    title: tr('upgrade.title'),
    wallet: ['[[coin]]${fmt(game.coins)}'],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (onRenew != null && RenewCard.visible(game))
          RenewCard(game: game, onOpen: onRenew),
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
                    focus == Upgrades.powerOf(c) || focus == Upgrades.sparkOf(c)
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
        _UtilityCard(game: game, unit: unit, focus: focus, focusKey: focusKey),
        // 정원 랜드마크 (D-048): 다 꾸민 구역마다, 그림이 들어온 것만
        if (landmarkAreas(game).isNotEmpty &&
            (game.currentArea > 0 ||
                game.areaFull ||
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
          for (final a in landmarkAreas(game)) LandmarkRow(game: game, area: a),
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
  );
});

/// 랜드마크를 세울 수 있고 그림이 있는 구역들.
List<int> landmarkAreas(GameState game) => [
  for (var a = 0; a <= game.areaTop; a++)
    if (game.landmarkOpen(a) && Art.landmark(a, 1).available) a,
];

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
            buy: () => game.landmarkLevel(area) == 0
                ? game.buildLandmark(area)
                : game.upgradeLandmark(area),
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
            picked: a == game.homeArea,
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
            'n': game.placed.length,
            'm': Garden.slotsPerArea,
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
              borderRadius: BorderRadius.circular(10),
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
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      title: IconText(
        tr('landmark.lvTitle', {'name': name, 'n': level}),
        textAlign: TextAlign.center,
      ),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: GlowHalo(
              size: 180,
              child: ArtImage(Art.landmark(area, level), size: 128),
            ),
          ),
          const SizedBox(height: 6),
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
    final buffLine = lv == 0
        ? buffText(def, 1)
        : '${buffText(def, lv)} → ${buffText(def, lv + 1)}';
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
    const info = TextStyle(fontSize: 13, color: Color(0xFF5E6B5E));
    const sub = TextStyle(fontSize: 13, color: Colors.black45);
    // D-217: 모든 줄이 같은 모양. 머리줄(그림 · 이름 · 버튼)은 늘 한 줄,
    // 설명은 그 아래 칸 전체 폭 (예전 AdaptiveRow 는 언어 · 폭마다 버튼 자리가 달랐다).
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 5),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ArtImage(
                  Art.friend(def, outfit: game.outfitOf(def.id)),
                  size: 38,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FitLine(
                    '${friendName(def.id)}  ${lvText(lv)}',
                    maxLines: 1,
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
                const SizedBox(width: 8),
                CostButton(
                  label: button,
                  why: maxed
                      ? tr('why.max')
                      : lv >= hearts
                      ? tr('why.heart', {
                          'k': game.deliveriesToNextHeart(def.id),
                        })
                      : whyCoins(game, game.friendLevelCost(def.id)),
                  onPressed: game.canLevelFriend(def.id)
                      ? () => game.levelFriend(def.id)
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 8),
            DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFF3F7EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 7, 10, 7),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine(
                      maxed ? buffText(def, lv) : buffLine,
                      maxLines: 2,
                      style: info,
                    ),
                    const SizedBox(height: 3),
                    // 13 × 0.78 ≥ 10px: 'Lv10:' 뒤에서 꺾이지 않게 한 줄로 (D-216)
                    FitLine(hearts2, minScale: 0.78, style: sub),
                    FitLine(mile, minScale: 0.78, style: sub),
                  ],
                ),
              ),
            ),
          ],
        ),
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
        icon: 'outfit',
        child: GridView.count(
          crossAxisCount: 3,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.85,
          children: [
            for (final f in Friends.all)
              if (game.friends.contains(f.id) && Art.outfitsFor(f).isNotEmpty)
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
    if (!widget.buy()) return _stop();
    _bought++;
    haptic(Haptic.tick);
    if (_bought == 1) sfx(Sfx.upgrade);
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
      stopAfter: () => t == UpgradeType.basketTier
          ? game.basketStep == 0
          : every != null && game.lv(t) % every == 0,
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
          sub: upgradeLine(t, game.lv(t), maxed: game.upgradeMaxed(t)),
          group: 'upgrade',
        );
      },
    );
    if (!tip) return button;
    // D-202: 위에 겹쳐 띄우지 않고 버튼 바로 아래에 자리를 차지해 둔다 (아무것도 가리지 않게)
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [button, const SizedBox(height: 2), const _HoldTip()],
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
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      title: IconText(upgradeTitle(t), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: ArtImage(IconText.resolve(Upgrades.of(t).icon), size: 72),
          ),
          const SizedBox(height: 10),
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
  return showDialog<void>(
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
                    : null,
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
            title: IconText(upgradeTitle(t), textAlign: TextAlign.center),
            onClose: () => Navigator.pop(ctx),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: ArtImage(
                    IconText.resolve(Upgrades.of(t).icon),
                    size: 64,
                  ),
                ),
                const SizedBox(height: 6),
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
                Container(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF6DE),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      FitLine.oneLine(
                        n > 0
                            ? '${lvText(lv)} → ${lvText(lv + n)}'
                            : lvText(lv),
                        style: const TextStyle(fontSize: 20),
                      ),
                      const SizedBox(height: 2),
                      // 지금 효과는 흐리게, 올린 뒤 효과는 아래 줄에 (한 줄에 다 넣으면 어색하게 꺾여서)
                      if (n > 0)
                        FitLine.oneLine(
                          upgradeValue(t, lv),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF8A7A62),
                          ),
                        ),
                      FitLine.oneLine(
                        n > 0
                            ? '→ ${upgradeValue(t, lv + n)}'
                            : upgradeValue(t, lv),
                        style: _kEffect.copyWith(fontSize: 15),
                      ),
                    ],
                  ),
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
  const _HoldTip();

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      width: 108,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          Container(
            width: double.infinity,
            margin: const EdgeInsets.only(top: 7),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBF0),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFF7A5230), width: 2),
            ),
            child: ProseText(
              tr('upgrade.holdTip'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                height: 1.2,
                color: Palette.text,
              ),
            ),
          ),
          // 꼬리는 테두리 위에 덮어 그려 이음새가 없게
          CustomPaint(size: const Size(14, 9), painter: _UpTail()),
        ],
      ),
    ),
  );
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
                              ? upgradeValue(t, lv)
                              : tr('upgrade.tierNext', {'n': 2 + lv}),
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
        ? upgradeValue(t, lv)
        : '${upgradeValue(t, lv)} → ${upgradeValue(t, lv + 1)}';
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
                          ? upgradeValue(t, lv)
                          : '${upgradeValue(t, lv)} → ${upgradeValue(t, lv + 1)}',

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
        wallet: [
          '[[decorate]]${game.field.length}/${FieldGarden.maxPieces}',
          '[[star]]${fmt(game.stars.toDouble())}',
        ],
        pinned: _GardenSwitch(
          game: game,
          at: at,
          index: list.indexOf(at),
          count: list.length,
          onStep: step,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(height: 8),
            IconText(
              tr('field.empty'),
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

    // 바꾸기 줄이 있으면 이름은 그 줄에 (제목과 겹치지 않게)
    return SheetFrame(
      title: list.length > 1
          ? '[[decorate]] ${tr('menu.decorate')}'
          : tr('decor.title', {'name': areaName(area)}),
      // 몇 개 놓았는지는 아래 막대가 말해 준다 (D-323: 같은 숫자가 두 번이었다)
      wallet: ['[[star]]${fmt(game.stars.toDouble())}'],
      pinned: list.length > 1
          ? _GardenSwitch(
              game: game,
              at: at,
              index: list.indexOf(at),
              count: list.length,
              onStep: step,
            )
          : null,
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
          LinearProgressIndicator(
            value: done / area.decor.length,
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
          ),
          const SizedBox(height: 6),
          IconText(
            tr('decor.progress', {
              'done': done,
              'total': area.decor.length,
              'stars': game.stars,
              'mult': game.gardenMultiplier.toStringAsFixed(1),
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (at == game.currentArea) _DecorBulkButton(game: game),
          for (var i = 0; i < area.decor.length; i++)
            _DecorRow(game: game, area: area, at: at, slot: i),
        ],
      ),
    );
  }).whenComplete(sel.dispose);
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

/// 꾸미기 창 위 정원 바꾸기 (D-249): < 그림 · 이름 · n/8 >
class _GardenSwitch extends StatelessWidget {
  const _GardenSwitch({
    required this.game,
    required this.at,
    required this.index,
    required this.count,
    required this.onStep,
  });
  final GameState game;
  final int at;
  final int index;
  final int count;
  final ValueChanged<int> onStep;

  @override
  Widget build(BuildContext context) {
    final field = at == FieldGarden.view;
    final a = Garden.areaAt(field ? 0 : at);
    Widget arrow(bool left) {
      final on = left ? index > 0 : index < count - 1;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: on ? () => onStep(left ? -1 : 1) : null,
        child: SizedBox(
          width: 48,
          height: 44,
          child: Center(
            child: Opacity(
              opacity: on ? 1 : 0.25,
              child: ArtImage(
                Art.icon(left ? 'arrow_left' : 'arrow_right'),
                size: 28,
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 2, 8, 6),
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFFFFF8E8),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFD9C29A), width: 1.5),
        ),
        child: Row(
          children: [
            arrow(true),
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ArtImage(
                    field ? Art.icon('party') : Art.areaIcon(a),
                    size: 26,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: FitLine.oneLine(
                      field ? tr('field.title') : areaName(a),
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                ],
              ),
            ),
            arrow(false),
          ],
        ),
      ),
    );
  }
}

class _DecorRow extends StatelessWidget {
  const _DecorRow({
    required this.game,
    required this.area,
    required this.at,
    required this.slot,
  });
  final GameState game;
  final AreaDef area;

  /// 구역 번호 (지난 구역 · 이벤트 정원 1001~ 도).
  final int at;
  final int slot;

  @override
  Widget build(BuildContext context) {
    final d = area.decor[slot];
    final placed = game.isPlaced(at, slot);
    // 앞마당은 두 번째 장식이면 어느 것이든 세이지가 온다 (D-315): 맨 위 빈 장식에만 적는다
    final yardFirst =
        at != 0 ||
        !List.generate(slot, (i) => i).any((i) => !game.isPlaced(at, i));
    final fid = EventGardens.byView(at) != null || at != game.currentArea
        ? null
        : game.friendFor(at, slot);
    final newFriend = fid != null && !placed && yardFirst;
    return Card(
      color: placed ? const Color(0xFFE3F1DD) : Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 10, 8),
        child: AdaptiveRow(
          leadingWidth: 40,
          fitText: decorName(d),
          fitStyle: const TextStyle(fontSize: 17),
          leading: ArtImage(
            Art.decor(d, style: game.styleOf(at, slot)),
            size: 40,
          ),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              FitLine(
                decorName(d),
                maxLines: 2,
                style: const TextStyle(fontSize: 17),
              ),
              if (newFriend)
                IconText(
                  tr('decor.bringsFriend', {
                    'emoji': friendToken(fid),
                    'name': friendName(fid),
                  }),
                  style: const TextStyle(fontSize: 14, color: Colors.black54),
                ),
            ],
          ),
          trailing: placed
              ? (Art.decorStyles(d).length > 1
                    ? Stack(
                        clipBehavior: Clip.none,
                        children: [
                          CostButton(
                            label: tr('style.change'),
                            frame: 'button_white',
                            onPressed: () =>
                                showStyleSheet(context, game, at, slot),
                          ),
                          // 사 두고 아직 안 써 본 디자인만 (D-322: 살 수 있는 줄마다 점이 떠 화면이 점투성이였다)
                          if (game.designDot(at, slot))
                            const Positioned(
                              right: -3,
                              top: -3,
                              child: RedDot(),
                            ),
                        ],
                      )
                    : SizedBox(
                        width: 108,
                        height: 44,
                        child: Center(
                          child: IconText(
                            tr('decor.done'),
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                      ))
              : CostButton(
                  label: game.lockedAt(at)
                      ? tr('common.lockedLevel', {'n': game.areaRequiredLevel})
                      : '[[star]] ${UnitFmt.of([for (var i = 0; i < area.decor.length; i++) game.slotCost(at, i).toDouble()])(game.slotCost(at, slot))}',
                  why: game.lockedAt(at)
                      ? whyLevel(game, game.areaRequiredLevel)
                      : whyStars(game, game.slotCost(at, slot)),
                  // 창을 닫고 정원에 솟아오르는 모습을 보여 준다 (D-323: 창 뒤에서 혼자 나타났다)
                  onPressed: game.canPlaceAt(at, slot)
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
        ),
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
                  price: '[[diamond]] ${Garden.seasonSetGems}',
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
                  'n': setSlots.length,
                  'cost': Garden.seasonSetGems,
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
          IconText(
            footer!,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8A7458)),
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
          Text(
            tr('style.$style'),
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
          ),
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
    final label = owned
        ? (current ? tr('outfit.using') : tr('outfit.wear'))
        : outfit!.limited
        // 회차 기념품 옷 (D-265): 몇 번째 재단장에 받는지
        ? (Renewal.keepsakeOutfit(def.id, outfit!.id) != null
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
        // 도감 배치 규칙 (D-239): 칸마다 머리 줄 + 가로 한 줄 + '전체 보기'. 도감이 끝없이 길어지지 않게.
        BookStrip(
          title: tr('book.friends'),
          count: '${game.friends.length}/${_bookFriends(game).length}',
          height: 124,
          onAll: () => _showBookFriends(context, game),
          children: [
            for (final f in _bookFriends(game))
              FriendTile(
                def: f,
                has: game.friends.contains(f.id),
                level: game.friendLevel(f.id),
                outfit: game.outfitOf(f.id),
                onTap:
                    game.friends.contains(f.id) && Art.outfitsFor(f).isNotEmpty
                    ? () => showOutfitSheet(context, game, f)
                    : null,
              ),
          ],
        ),
        const SizedBox(height: 16),
        _CardStrip(game: game),
        if (visibleEventGardens(game).isNotEmpty) ...[
          const SizedBox(height: 16),
          BookStrip(
            title: tr('book.eventGardens'),
            height: 104,
            children: [
              for (final g in visibleEventGardens(game))
                EventGardenTile(game: game, garden: g),
            ],
          ),
        ],
        // 계절 컬렉션: 구역 × 계절 시즌 장식 모은 수 (8종 완성 = 계절 풍경 + 정원 매력)
        if (Garden.seasonStyles.keys.any(
          (st) => Art.decorStyle(Garden.areaAt(0).decor[0], st).available,
        )) ...[
          const SizedBox(height: 16),
          BookStrip(
            title: tr('book.seasons'),
            count:
                '${game.completedSeasonSets}/${Garden.firstAreas(game.areaTop).length * Garden.seasonOrder.length}',
            note: tr('book.seasonsNote', {
              'n': (Garden.seasonSetBonus * 100).round(),
            }),
            height: 104,
            onAll: () => _showBookSeasons(context, game),
            children: [
              for (final a in Garden.firstAreas(game.areaTop))
                _SeasonTile(game: game, area: a),
            ],
          ),
        ],
        const SizedBox(height: 16),
        // 도감 줄 보상 (D-158): 5단계씩 한 줄, 줄을 다 찾으면 다이아
        _BookProgress(game: game),
        for (final chain in Chain.values.where(Chains.ready)) ...[
          const SizedBox(height: 14),
          BookStrip(
            title: chainName(chain),
            count: '${_found(game, chain)}/${Chains.maxLevel(chain)}',
            height: 54,
            onAll: () => _showBookChain(context, game, chain, isNew),
            // 새로 찾은 단계 · 받을 줄 보상이 있으면 '전체 보기'에 점, 새 단계가 보이게 밀어 둔다 (D-257)
            dot:
                fresh.any((e) => e.$1 == chain) ||
                [
                  for (var r = 0; r < BookRows.rows; r++)
                    game.bookRowClaimable(chain, r),
                ].any((b) => b),
            startAt:
                [
                  for (final (c, lv) in fresh)
                    if (c == chain) lv - 1,
                ].firstOrNull ??
                0,
            itemExtent: 54,
            children: [
              for (var lv = 1; lv <= Chains.maxLevel(chain); lv++)
                _ItemChip(
                  chain: chain,
                  level: lv,
                  found: _isFound(game, chain, lv),
                  isNew: isNew(chain, lv),
                  bonus: game.rankBonus(chain),
                ),
            ],
          ),
        ],
      ],
    ),
  );
});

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

/// 계절 칸 (가로 줄): 구역 아이콘 · 이름 · 완성한 계절 수.
class _SeasonTile extends StatelessWidget {
  const _SeasonTile({required this.game, required this.area});
  final GameState game;
  final int area;
  @override
  Widget build(BuildContext context) {
    final a = Garden.areaAt(area);
    final done = [
      for (final st in Garden.seasonOrder)
        if (game.seasonSetComplete(area, st)) st,
    ].length;
    return GestureDetector(
      onTap: () => _showBookSeasons(context, game),
      child: Container(
        width: 120,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: done == Garden.seasonOrder.length
              ? const Color(0xFFFFF0B8)
              : Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            ArtImage(Art.areaIcon(a), size: 34),
            const SizedBox(height: 4),
            FitLine.oneLine(
              areaName(a),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              '$done/${Garden.seasonOrder.length}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF5E6B5E)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 사진 카드 줄: 새 카드 · 높은 등급부터 12장, 효과 합계 한 줄, 전체 보기 = 사진첩.
class _CardStrip extends StatelessWidget {
  const _CardStrip({required this.game});
  final GameState game;
  @override
  Widget build(BuildContext context) {
    final list =
        [
          for (final e in game.cards.entries)
            if (PhotoCard.parse(e.key) case final c?) (c, e.value),
        ]..sort((a, b) {
          final fa = game.newCards.contains(a.$1.key) ? 1 : 0;
          final fb = game.newCards.contains(b.$1.key) ? 1 : 0;
          if (fa != fb) return fb - fa;
          return b.$1.grade.index.compareTo(a.$1.grade.index);
        });
    final coins = game.cardFx(CardEffect.coins);
    return BookStrip(
      title: tr('card.album'),
      // 전체 장면이 17,600개라 분수는 뜻이 없다: 모은 수만 (D-322)
      count: '${game.cardScenes}',
      note: list.isEmpty
          ? tr('card.empty', {'n': CheckIn.stampAlbumAt})
          : '${cardFxLong(CardEffect.coins, coins)} · ${tr('card.more')}',
      height: list.isEmpty ? 0 : 128,
      onAll: list.isEmpty ? null : () => showCardAlbum(context, game),
      dot: game.newCards.isNotEmpty,
      children: [
        for (final (c, n) in list.take(12))
          PhotoCardView(
            card: c,
            count: n,
            isNew: game.newCards.contains(c.key),
            onTap: () => showCardAlbum(context, game),
          ),
      ],
    );
  }
}

/// 도감 줄 진행 (D-158)
class _BookProgress extends StatelessWidget {
  const _BookProgress({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final done = game.bookRowsDoneCount, total = game.bookRowsTotal;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('book.rows', {'n': done, 'max': total}),
          style: const TextStyle(fontSize: 18),
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: total == 0 ? 0 : done / total,
            minHeight: 10,
            backgroundColor: const Color(0xFFEDE3CC),
            color: const Color(0xFFE0A21B),
          ),
        ),
        const SizedBox(height: 4),
        IconText(
          tr('book.rowsNote', {
            'per': BookRows.per,
            'lv': (BookRows.sparkFrom + 1) * BookRows.per,
          }),
          style: const TextStyle(fontSize: 13, color: Colors.black54),
        ),
      ],
    );
  }
}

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

/// 계절 컬렉션 한 칸을 누르면: 이 구역의 그 계절 장식 8종 (가진 것만 보이고 나머지는 실루엣).
Future<void> showSeasonInfo(
  BuildContext context,
  GameState game,
  int area,
  int st,
) => showDialog<void>(
  context: context,
  builder: (ctx) {
    final def = Garden.areaAt(area);
    return GameDialog(
      title: IconText(
        tr('book.seasonTitle', {
          'area': areaName(def),
          'season': tr('style.$st'),
        }),
        textAlign: TextAlign.center,
      ),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (var i = 0; i < Garden.slotsPerArea; i++)
                Container(
                  width: 64,
                  height: 64,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: game.ownsStyle(area, i, st)
                        ? Colors.white
                        : const Color(0xFFEDE8DC),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Opacity(
                    opacity: game.ownsStyle(area, i, st) ? 1 : 0.25,
                    child: ArtImage(Art.decorStyle(def.decor[i], st), size: 52),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          IconText(
            tr('book.seasonInfo', {
              'n': game.seasonSetOwned(area, st),
              'total': Garden.slotsPerArea,
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF5E4B36)),
          ),
        ],
      ),
    );
  },
);

/// 도감 아이템 한 칸을 누르면: 그림 · 이름 · 단계 · 시간당 수입 · 어디서 나오는지 (D-080).
Future<void> showItemInfo(
  BuildContext context,
  Chain chain,
  int level,
  bool found, {
  int bonus = 0,
}) => showDialog<void>(
  context: context,
  builder: (ctx) => GameDialog(
    title: IconText(
      found ? itemName(Chains.item(chain, level)) : tr('book.unknown'),
      textAlign: TextAlign.center,
    ),
    onClose: () => Navigator.pop(ctx),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GlowHalo(
          size: 150,
          child: found
              ? ArtImage(Art.item(chain, level), size: 100)
              : Opacity(
                  opacity: 0.3,
                  child: ArtImage(Art.icon('unknown'), size: 70),
                ),
        ),
        IconText(
          '${chainName(chain)} · ${lvText(level)}',
          style: const TextStyle(fontSize: 17),
        ),
        const SizedBox(height: 6),
        IconText(
          found
              ? tr('book.itemIncome', {
                  'v': fmt(GameConfig.incomeOf(chain, level, bonus) * 3600),
                })
              : tr('book.itemHint'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Color(0xFF5E4B36)),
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

// ---------------------------------------------------------------- 보관함

/// 보관함: 칸을 누르면 판의 빈 칸으로 꺼낸다. 마지막 칸 뒤에 다음 칸 구매 버튼.
Future<void> showStorageSheet(
  BuildContext context,
  GameState game, {
  required void Function(String message) onMessage,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('storage.title', {
      'used': game.storageUsed,
      'max': game.storage.length,
    }),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: ProseText(
            tr('storage.body'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Colors.black54),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < game.storage.length; i++)
              _StorageSlot(
                item: game.storage[i],
                onTap: () {
                  if (game.storage[i] == null) return;
                  if (game.retrieve(i) == null)
                    onMessage(tr('storage.boardFull'));
                },
              ),
            if (!game.storageMaxed) _StorageBuySlot(game: game),
          ],
        ),
      ],
    ),
  ),
);

class _StorageSlot extends StatelessWidget {
  const _StorageSlot({required this.item, required this.onTap});
  final Item? item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final it = item;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 58,
        height: 58,
        alignment: Alignment.center,
        decoration: FrameBox.decorationFor(
          'slot',
          BoxDecoration(
            color: it == null ? const Color(0xFFEDE8DC) : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          corner: 12,
        ),
        child: it == null
            ? null
            : Stack(
                alignment: Alignment.center,
                children: [
                  ArtImage(Art.item(it.chain, it.level), size: 40),
                  Positioned(
                    right: 2,
                    bottom: 0,
                    child: Text(
                      '${it.level}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Palette.primary,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _StorageBuySlot extends StatelessWidget {
  const _StorageBuySlot({required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final can = game.canBuyStorageSlot;
    return GestureDetector(
      onTap: can
          ? game.buyStorageSlot
          : () => WhyTap.say(
              context,
              whyCoins(game, game.nextStorageCost) ?? tr('why.max'),
            ),
      child: Opacity(
        opacity: can ? 1 : 0.55,
        child: Container(
          width: 58,
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: const Color(0xFFE4DCC8),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ArtImage(Art.lock, size: 22),
              FittedBox(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 3),
                  child: IconText(
                    '[[coin]]${fmt(game.nextStorageCost)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- 상점

/// 상점: 다이아 팩 · 다이아로 에너지 충전 · 광고 제거(월 구독).
Future<void> showShopSheet(
  BuildContext context,
  BillingService billing,
  GameState game, {
  Future<bool> Function(AdKind kind)? watchAd,
  bool adFree = false,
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
  return _shopSheet(context, billing, game, watchAd: watchAd, adFree: adFree);
}

Future<void> _shopSheet(
  BuildContext context,
  BillingService billing,
  GameState game, {
  Future<bool> Function(AdKind kind)? watchAd,
  bool adFree = false,
}) {
  // 바로가기 탭이 찾아갈 구역 (D-109): 상점이 화면 5장이라 원하는 곳으로 한 번에
  final keys = [
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
    GlobalKey(),
  ];
  return showGameSheet(context, Listenable.merge([billing, game]), () {
    final ad = adFree ? '' : '[[ad]] ';
    // 추천 아이템: 화면에 그린 상품 그대로 산다 (그사이 날이 바뀌면 사지 않고 새 상품을 보여 준다)
    final feat = game.featuredItem;
    // 정원 패스 이용 중이면 한 줄로 접는다 (끝나기 사흘 전부터는 구독 권유가 보이게 크게)
    final passSlim =
        billing.adFree || (game.passActive && game.passLeft.inDays >= 3);
    return SheetFrame(
      title: tr('shop.title'),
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
            milestoneCard(billing, game),
            const SizedBox(height: 12),
          ],
          if (game.piggyOpen) ...[
            // 카드를 누르면 쌓이는 규칙 창 (D-164)
            Builder(
              builder: (ctx) => GestureDetector(
                onTap: () => showPiggyOffer(ctx, billing, game, rules: true),
                child: piggyCard(billing, game),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (game.energyBundleAvailable &&
              game.energy < GameConfig.energyPerTap * 10) ...[
            energyBundleCard(billing, game),
            const SizedBox(height: 12),
          ],
          if (game.starterVisible) ...[
            StarterCard(billing: billing, game: game),
            const SizedBox(height: 14),
          ],
          // 정원 패스: 첫 구매처럼 크게, 상시 (D-089) + 바로 아래 가치표
          if (passSlim)
            _PassSlimRow(game: game, subscribed: billing.adFree)
          else
            PassCard(billing: billing, game: game),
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
        tag: tr('shop.setOff'),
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
        : null,
    tag: first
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
  final ok = await showDialog<bool>(
    context: context,
    builder: (ctx) => GameDialog(
      title: IconText(
        heading ?? tr('buy.confirmTitle'),
        textAlign: TextAlign.center,
      ),
      content: PopupHero(
        art: ArtImage(art, size: 76),
        big: price,
        note: title,
        // 무엇을 사는지 한 줄 더 (부스트: 어떤 효과인지)
        extra: detail == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(top: 6),
                child: IconText(
                  detail,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.3,
                    color: Color(0xFF7A6650),
                  ),
                ),
              ),
      ),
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
          child: IconText(
            okLabel ?? tr('buy.confirm'),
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
  final String button;
  final bool enabled;
  final bool ad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 178,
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
                child: note == null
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
  if (tag == tr('shop.setOff')) return TagTone.red;
  return TagTone.gold;
}

/// 새싹 정원 패키지 카드 (상점 맨 위 · 팝업 공용).
class StarterCard extends StatelessWidget {
  const StarterCard({super.key, required this.billing, required this.game});
  final BillingService billing;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final d = billing.starter;
    final price = storePriceLabel(d?.price, '₩${fmtInt(Starter.krw)}');
    // 줄 그은 원화 정가는 원화로 살 때만 (D-342: 현지 가격 옆에 원화가 나와 비교가 안 됐다)
    final showKrwComparison = price.contains('₩');
    final hours =
        Starter.boosts.values.fold(0, (a, b) => a + b.inMinutes) ~/ 60;
    final pct = (100 - 100 * Starter.krw / Starter.worthKrw).round();
    // 무엇이 들었는지 한눈에: 큰 아이콘 + 큰 숫자
    final items = [
      ('garden_pass', tr('starter.passShort', {'d': Starter.pass.inDays})),
      ('diamond', '×${Starter.gems}'),
      ('energy_crate', '×${Starter.energy}'),
      ('boost_bundle', tr('starter.boostShort', {'h': hours})),
      ('season_fx', tr('starter.effectShort')),
      ('outfit', tr('starter.outfitShort')),
    ];
    return Padding(
      padding: const EdgeInsets.only(top: 14, right: 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF1B8), Color(0xFFFFD3E2)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFFE0A21B), width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x44E0A21B),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 제목은 배지 자리만 비우고 한 줄 전체로, 그림은 미끼 줄 왼쪽에 (D-200: 좁은 폰에서 한 낱말씩 쌓였다)
                Padding(
                  padding: const EdgeInsets.only(right: 66),
                  child: FitLine(
                    tr('starter.title'),
                    maxLines: 2,
                    minScale: 0.7,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.1,
                      color: Color(0xFF6B3A10),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                // 할인 배지(오른쪽 위)와 겹치지 않게 (D-201)
                Padding(
                  padding: const EdgeInsets.only(right: 62),
                  child: Row(
                    children: [
                      // 좁은 폰(320)에서는 그림을 빼 글 칸을 넓힌다
                      if (Art.frame('promo_hero').available &&
                          MediaQuery.sizeOf(context).width >= 360) ...[
                        Image.asset(Art.frame('promo_hero').path, width: 48),
                        const SizedBox(width: 6),
                      ],
                      Expanded(
                        child: IconText(
                          tr('starter.hook'),
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFFB0472E),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                // 한정 기간: 빨간 알약 띠 + 자명종 + 남은 시간 (그림 대신 깔끔하게 그린다)
                // 남은 시간이 없을 때는 띠를 그리지 않는다 (D-201: '계정당 한 번'이 큰 빨간 버튼처럼 보였고
                // 바로 위 미끼 줄과 같은 말이었다)
                if (game.starterOfferActive) ...[
                  Container(
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Color(0xFFF26B4F), Color(0xFFD8392A)],
                      ),
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x44B0301F),
                          blurRadius: 6,
                          offset: Offset(0, 3),
                        ),
                      ],
                    ),
                    child: IconText(
                      tr('starter.timerBig', {
                        't': _clock(game.starterOfferLeft),
                      }),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17, color: Colors.white),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.2,
                  children: [
                    for (final (icon, label) in items)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xE6FFFFFF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFF3D9A4),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // 좁은 폰에서 칸이 낮아지면 그림이 줄어든다 (넘치지 않게)
                            Flexible(
                              child: FittedBox(
                                child: ArtImage(Art.icon(icon), size: 38),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FitLine.oneLine(
                              label,
                              style: const TextStyle(
                                fontSize: 15,
                                color: Color(0xFF4A3A22),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 8),
                PackCardLine(card: PhotoCards.starter, owned: game.cards),
                const SizedBox(height: 10),
                // 가격: 정가 줄긋기 → 판매가, 버튼은 살짝 숨 쉬듯 커졌다 작아진다
                _Pulse(
                  child: FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(minimumSize: const Size(0, 58)),
                      'button_green',
                    ),
                    onPressed: d == null || billing.purchasing
                        ? null
                        : billing.buyStarter,
                    child: d == null
                        ? FitLine.oneLine(
                            tr('shop.connecting'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 18),
                          )
                        : Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (showKrwComparison) ...[
                                Text(
                                  '₩${fmtInt(Starter.worthKrw)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xCCFFFFFF),
                                    decoration: TextDecoration.lineThrough,
                                    decorationColor: Colors.white,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              Text(
                                tr('starter.buy', {'p': price}),
                                style: const TextStyle(fontSize: 21),
                              ),
                            ],
                          ),
                  ),
                ),
                const RefundLine(),
              ],
            ),
          ),
          // 할인 배지: 크게, 오른쪽 위 테두리에 걸쳐서 살짝 기울여
          // 딱지는 카드 안쪽으로 내려서 (가장자리에서 잘리지 않게, D-090)
          if (showKrwComparison)
            Positioned(
              top: 2,
              right: 2,
              child: Transform.rotate(
                angle: 0.18,
                child: Container(
                  width: 78,
                  height: 78,
                  alignment: Alignment.center,
                  decoration: Art.frame('sale_badge').available
                      ? BoxDecoration(
                          image: DecorationImage(
                            image: AssetImage(Art.frame('sale_badge').path),
                            fit: BoxFit.contain,
                          ),
                        )
                      : BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const RadialGradient(
                            colors: [Color(0xFFFF6A4D), Color(0xFFD8392A)],
                          ),
                          border: Border.all(color: Colors.white, width: 3.5),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x55000000),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$pct%',
                        style: const TextStyle(
                          fontSize: 26,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        tr('starter.off'),
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 정원 패스 카드 (D-089): 첫 구매 카드와 같은 무게로. 혜택 6칸 + 숨 쉬는 구매 버튼 + '최대 n배' 톱니 딱지.
/// 구독 중이면 '이용 중' + 혜택 화면 버튼, 기간제 패스 이용 중이면 언제까지인지.
class PassCard extends StatelessWidget {
  const PassCard({super.key, required this.billing, required this.game});
  final BillingService billing;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final subscribed = billing.adFree;
    final items = [
      ('no_ads', tr('pass.card.noAds')),
      ('diamond', tr('pass.card.gems', {'n': OrderQuota.passDailyGems})),
      ('energy', '+${OrderQuota.passEnergyCap}'),
      ('star', tr('pass.card.quota', {'n': OrderQuota.passShown})),
      ('storage', tr('pass.card.vault', {'n': GameConfig.passVault.length})),
      ('boost', tr('pass.card.instant')),
    ];
    final until = game.passUntil;
    return Padding(
      padding: const EdgeInsets.only(top: 14, right: 8),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFE6F7C8), Color(0xFFC9EBD9)],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF5FA83A), width: 3),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x445FA83A),
                  blurRadius: 14,
                  offset: Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 제목은 배지 자리만 비우고 한 줄 전체로, 그림은 미끼 줄 왼쪽에 (D-200)
                Padding(
                  padding: EdgeInsets.only(right: subscribed ? 0 : 66),
                  child: FitLine(
                    IconText.plain(tr('shop.adFree')),
                    maxLines: 2,
                    minScale: 0.7,
                    style: const TextStyle(
                      fontSize: 22,
                      height: 1.1,
                      color: Color(0xFF2F5E1E),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    ArtImage(Art.icon('garden_pass'), size: 48),
                    const SizedBox(width: 6),
                    Expanded(
                      child: FitLine(
                        subscribed ? tr('shop.active') : tr('pass.card.hook'),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF3F7F34),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 6,
                  crossAxisSpacing: 6,
                  childAspectRatio: 1.2,
                  children: [
                    for (final (icon, label) in items)
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xE6FFFFFF),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: const Color(0xFFBFE0A8),
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            ArtImage(Art.icon(icon), size: 36),
                            const SizedBox(height: 2),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 4,
                              ),
                              child: FitLine.oneLine(
                                label,
                                style: const TextStyle(
                                  fontSize: 15,
                                  color: Color(0xFF2F4A22),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                if (!subscribed && until != null && game.passActive)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: IconText(
                      tr('pass.until', {
                        'date': fmtDateTime(until),
                        'd': (game.passLeft.inHours + 23) ~/ 24,
                      }),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Palette.primary,
                      ),
                    ),
                  ),
                if (game.passActive)
                  Padding(
                    padding: EdgeInsets.only(bottom: subscribed ? 0 : 8),
                    child: FilledButton(
                      style: framedButton(
                        FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                        'button_white',
                      ),
                      onPressed: () =>
                          showPassSheet(context, game, subscribed: subscribed),
                      child: IconText(
                        tr('pass.open'),
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                if (!subscribed)
                  _Pulse(
                    child: FilledButton(
                      style: framedButton(
                        FilledButton.styleFrom(minimumSize: const Size(0, 58)),
                        'button_gold',
                      ),
                      onPressed: billing.product == null || billing.purchasing
                          ? null
                          : billing.buyRemoveAds,
                      child: FitLine.oneLine(
                        billing.product == null
                            ? tr('shop.connecting')
                            : tr('shop.subscribe', {
                                'price': billing.product!.price,
                              }),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 21),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          // '최대 n배' 톱니 딱지: 첫 구매 할인 딱지와 같은 모양
          if (!subscribed)
            // 딱지는 카드 안쪽으로 내려서 (가장자리에서 잘리지 않게, D-090)
            Positioned(
              top: 2,
              right: 2,
              child: Transform.rotate(
                angle: 0.18,
                child: Container(
                  width: 78,
                  height: 78,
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
                      Text(
                        tr('pass.card.badgeTop'),
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.1,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        tr('pass.card.badgeBig', {'x': PassValue.timesPack}),
                        style: const TextStyle(
                          fontSize: 26,
                          height: 1,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// 남은 시간 시계 표기: 47:59:12 (초까지 흘러가 보이게).
String _clock(Duration d) {
  String two(int n) => n.toString().padLeft(2, '0');
  final hms =
      '${two(d.inHours % 24)}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}';
  // 하루가 넘게 남았으면 '7일 5시간' (D-322: '7일 00:00:00')
  if (d.inDays == 0) return hms;
  final h = d.inHours % 24;
  return h == 0
      ? tr('unit.day', {'n': d.inDays})
      : tr('time.dayClock', {
          'd': d.inDays,
          't': tr('unit.hour', {'n': h}),
        });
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

/// 새싹 정원 패키지 팝업 (첫 구역 완성 직후 · 에너지가 떨어졌을 때 한 번 더).
Future<void> showStarterSheet(
  BuildContext context,
  BillingService billing,
  GameState game,
) {
  Analytics.instance.starterView(game, 'popup');
  return _starterSheet(context, billing, game);
}

Future<void> _starterSheet(
  BuildContext context,
  BillingService billing,
  GameState game,
) => showGameSheet(
  context,
  Listenable.merge([billing, game]),
  () => SheetFrame(
    title: tr('starter.sheetTitle'),
    icon: 'welcome_gift',
    child: game.starterBought
        ? IconText(
            tr('starter.thanks'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 17),
          )
        : StarterCard(billing: billing, game: game),
  ),
);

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
  final String button;
  final bool enabled;
  final bool ad;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final row = _row(context);
    if (!dot && tag == null) return row;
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
                  sw(tr('settings.music'), a.musicOn, a.setMusic),
                  sw(tr('settings.sfx'), a.sfxOn, (v) {
                    a.setSfx(v);
                    if (v) sfx(Sfx.tap);
                  }),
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
                  if (game != null && game.effects.contains(Starter.effect))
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

class SheetFrame extends StatelessWidget {
  const SheetFrame({
    super.key,
    required this.title,
    required this.child,
    this.wallet = const [],
    this.pinned,
    this.icon,
    this.lead,
  });
  final String title;
  final Widget child;

  /// 제목 왼쪽에 두는 작은 버튼 (강화 창 구매 수량, D-310). 재화 캡슐이 있는 창에서만.
  final Widget? lead;

  /// 제목 앞 그림 (제목 글에 그림이 없을 때). 모든 창 머리를 '그림 + 제목' 가운데로 맞춘다 (D-201).
  final String? icon;

  /// 제목 아래에 고정하는 줄 (상점의 바로가기 탭, D-109). 스크롤해도 보인다.
  final Widget? pinned;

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
            Expanded(child: heading),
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
            mainAxisSize: MainAxisSize.min,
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
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: SproutScrollbar(
                    builder: (c) => SingleChildScrollView(
                      controller: c,
                      padding: const EdgeInsets.fromLTRB(10, 2, 14, 8),
                      child: child,
                    ),
                  ),
                ),
              ),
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
  final text = await showDialog<String>(
    context: context,
    builder: (ctx) => GameDialog(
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
  String until() {
    final u = game.passUntil;
    if (subscribed || u == null) return tr('pass.sub');
    return tr('pass.until', {
      'date': fmtDateTime(u),
      'd': (game.passLeft.inHours + 23) ~/ 24,
    });
  }

  Widget row(
    String icon,
    String label,
    String value, {
    bool done = false,
  }) => Container(
    margin: const EdgeInsets.only(bottom: 6),
    padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
    ),
    child: Row(
      children: [
        ArtImage(IconText.resolve(icon), size: 30),
        const SizedBox(width: 10),
        Expanded(child: FitLine(label, style: const TextStyle(fontSize: 15))),
        const SizedBox(width: 6),
        // 오른쪽 값도 칸에 맞게 (좁은 폰에서 왼쪽 이름이 밀려 나지 않게)
        Flexible(
          child: FitLine.oneLine(
            done ? '[[check]] $value' : value,
            style: TextStyle(
              fontSize: 15,
              color: done ? Palette.primary : const Color(0xFF6B5A44),
            ),
          ),
        ),
      ],
    ),
  );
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
        Center(child: ArtImage(Art.icon('garden_pass'), size: 72)),
        const SizedBox(height: 4),
        IconText(
          until(),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, color: Palette.primary),
        ),
        const SizedBox(height: 12),
        IconText(tr('pass.todayAds'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        for (final (icon, label, k, open) in ads)
          if (open) row(icon, label, left(k), done: game.adsLeft(k) == 0),
        const SizedBox(height: 10),
        IconText(tr('pass.daily'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        row(
          'diamond',
          tr('pass.gems', {'n': OrderQuota.passDailyGems}),
          tr(game.passGemsClaimedToday ? 'pass.got' : 'pass.inMail'),
          done: game.passGemsClaimedToday,
        ),
        row(
          'energy',
          tr('pass.energy', {'n': OrderQuota.passEnergyCap}),
          tr('pass.on'),
          done: true,
        ),
        row(
          'xp',
          tr('pass.xp', {'p': OrderQuota.passXpPct}),
          tr('pass.on'),
          done: true,
        ),
        row(
          'star',
          tr('pass.quota', {'n': OrderQuota.passShown}),
          tr('pass.on'),
          done: true,
        ),
        row(
          'storage',
          tr('pass.vault', {'n': GameConfig.passVault.length}),
          tr('pass.vaultUsed', {
            'n': game.passVaultUsed,
            'max': GameConfig.passVault.length,
          }),
        ),
        const SizedBox(height: 10),
        IconText(tr('pass.value'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 6),
        const PassValueTable(),
        const SizedBox(height: 10),
        IconText(tr('pass.total'), style: const TextStyle(fontSize: 17)),
        const SizedBox(height: 4),
        const SizedBox(height: 2),
        PassTotals(game: game),
      ],
    ),
  );
});

/// 정원 패스 가치표 (D-081): 광고처럼 한눈에. 큰 배율 + 작은 칸 4개 + 한 줄 각주.
class PassValueTable extends StatelessWidget {
  const PassValueTable({super.key});

  static String _comma(int n) => n.toString().replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+(?!\d))'),
    (_) => ',',
  );

  @override
  Widget build(BuildContext context) {
    const brown = Color(0xFF7A5230);
    const outline = [
      Shadow(color: brown, offset: Offset(2, 0)),
      Shadow(color: brown, offset: Offset(-2, 0)),
      Shadow(color: brown, offset: Offset(0, 2)),
      Shadow(color: brown, offset: Offset(0, -2)),
    ];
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
        // 큰 배율 배너
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFE58A), Color(0xFFFFC94A)],
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: brown, width: 2),
          ),
          child: Shine(
            child: Column(
              children: [
                IconText(
                  tr('pass.value.hero1'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: brown),
                ),
                Text(
                  tr('pass.value.hero2', {'x': PassValue.timesPack}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 34,
                    height: 1.15,
                    color: Colors.white,
                    shadows: outline,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF0),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: brown, width: 1.5),
                  ),
                  child: IconText(
                    tr('pass.value.month', {
                      'month': _comma(PassValue.monthTotal),
                    }),
                    style: const TextStyle(fontSize: 15, color: brown),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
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
            IconText(
              label,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 12, color: Color(0xFF6B5A44)),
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
