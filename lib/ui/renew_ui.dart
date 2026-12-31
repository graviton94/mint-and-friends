import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import 'renew_guide_ui.dart';
import 'reveal_ui.dart';
import 'garden/garden_scene.dart';
import 'share_card.dart';
import 'share_flow.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets/offer_parts.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'trip_ui.dart' show tripIcon;
import 'widgets/top_toast.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';

export 'renew_guide_ui.dart'
    show showKeepsakes, showRenewConfirm, showRenewGuide, showRenewSure;

/// 정원 재단장 (D-031): 강화 화면 맨 위 한 줄 · 안내 시트 · 확인 창 · 황금 씨앗 강화 시트.

/// 다음 회차에 좋아지는 것 / 이번 회차 혜택 칸 (D-265 → D-367: 다른 창들과 같은 흰 칸).
/// 안내 창 · 새 회차 창이 함께 쓴다.
class RenewGains extends StatelessWidget {
  const RenewGains({super.key, required this.tiles});

  /// (그림, 라벨, 숫자)
  final List<(String, String, String)> tiles;

  /// 재단장하면 다음 회차에 달라지는 것: 영구 수입 · 부탁 별 · 지나온 구역 장식 · 여행 자리(없으면 바구니 상한).
  static List<(String, String, String)> next(GameState g, {int? got}) {
    // 조건을 다 채우기 전에는 채웠을 때 받을 씨앗으로 (×1.0 은 좋아지는 것으로 보이지 않는다)
    final seeds = got ?? max(g.renewSeedsPreview, g.renewMinSeeds);
    final cap = Upgrades.basketTierCap(g.renewCount + 1);
    return [
      (
        'coin',
        tr('renew.gainIncome'),
        '×${g.seedMultiplierWith(seeds).toStringAsFixed(1)}',
      ),
      (
        'star',
        tr('renew.gainStars'),
        '+${(GameConfig.roundStarBonus(g.renewCount + 1) * 100).round()}%',
      ),
      revisit(g.renewCount + 1),
      if (renewTripSlots(g) > 0)
        (tripIcon, tr('renew.gainTrip'), '+${renewTripSlots(g)}')
      else if (cap > Upgrades.basketTierCap(g.renewCount))
        ('basket', tr('renew.gainCap'), 'Lv.$cap'),
    ];
  }

  /// 놓아 본 장식의 별값: 절반, [Renewal.fadeRun]회차부터는 정원마다 달라 다시 꾸밀 곳 전체의 어림으로 (D-432).
  static (String, String, String) revisit(int run) => (
    'decorate',
    tr('renew.gainRevisit'),
    run < Renewal.fadeRun ? '[[star]]½' : '[[star]]−70%',
  );

  /// 앞 회차에 올려 본 강화 단계는 싸다 (D-404).
  static (String, String, String) get reclimb => (
    'upgrade',
    tr('renew.gainReclimb'),
    '−${((1 - Renewal.reclimbCost) * 100).round()}%',
  );

  /// 마지막 확인 창: 더 벌고, 빨리 돌아온다 (D-404).
  static List<(String, String, String)> sure(GameState g, int got) {
    final all = next(g, got: got);
    return [all[0], all[2], reclimb];
  }

  @override
  Widget build(BuildContext context) => RichTiles(perRow: tiles.length, [
    for (final (icon, label, value) in tiles)
      RichTile(art: Art.icon(icon), label: label, value: value),
  ]);
}

/// 재단장 조건 하나: 그림 · 짧은 이름 · 숫자(3/6) · 채운 정도(0~1) · 무엇을 하면 되는지 한 줄.
typedef RenewCond = ({
  ArtRef art,
  String label,
  String count,
  double value,
  String hint,
});

/// 재단장 조건 셋: 구역 · 바구니 등급 · 씨앗(번 코인).
List<RenewCond> renewConds(GameState game) {
  final needTier = Renewal.needTierAt(game.renewCount);
  final tier = min(game.lv(UpgradeType.basketTier), needTier);
  final area = min(game.gardensDone, game.renewNeedArea);
  // 씨앗 수는 숨기고 번 코인만 (D-266): 목표를 넘으면 목표치로 (900B/16.2B 처럼 보이지 않게)
  final enough = game.renewCoinsReady;
  final coins = fmt(
    enough
        ? game.renewCoinsTarget
        : min(game.lifetimeCoins, game.renewCoinsTarget),
  );
  final target = fmt(game.renewCoinsTarget);
  return [
    (
      art: Art.areaIcon(Garden.areaAt(game.renewNeedArea - 1)),
      label: tr('renew.mArea'),
      count: '$area/${game.renewNeedArea}',
      value: area / game.renewNeedArea,
      hint: tr('renew.condArea', {'now': area, 'n': game.renewNeedArea}),
    ),
    (
      art: Art.icon('basket'),
      label: tr('renew.mTier'),
      count: '$tier/$needTier',
      value: tier / needTier,
      hint: tr('renew.condTier', {'now': tier, 'n': needTier}),
    ),
    (
      art: Art.icon('coin'),
      label: tr('renew.mCoins'),
      count: '$coins/$target',
      value: enough ? 1.0 : game.lifetimeCoins / game.renewCoinsTarget,
      hint: tr('renew.condSeeds', {
        'have': min(game.renewSeedsPreview, game.renewMinSeeds),
        'n': game.renewMinSeeds,
        'c': coins,
        't': target,
      }),
    ),
  ];
}

/// 강화 화면 맨 위 한 줄 (D-265): 회차 · 가장 덜 찬 조건 하나 · 막대. 누르면 재단장 안내 시트.
/// 바구니 등급 Lv.5 부터 (또는 2회차부터) 보인다.
class RenewCard extends StatelessWidget {
  const RenewCard({super.key, required this.game, required this.onOpen});
  final GameState game;

  /// 재단장 진행 (확인 창부터).
  final VoidCallback onOpen;

  static bool visible(GameState g) =>
      g.renewCount > 1 || g.lv(UpgradeType.basketTier) >= 5;

  @override
  Widget build(BuildContext context) {
    final ready = game.canRenew;
    final conds = renewConds(game);
    final done = conds.where((c) => c.value >= 1).length;
    final weakest = conds.reduce((a, b) => a.value <= b.value ? a : b);
    final sub = ready
        ? tr('renew.readyShort', {'n': game.renewSeedsPreview})
        : '${tr('renew.condCount', {'k': done, 'n': conds.length})} · '
              '${weakest.hint.split('\n').first}';
    final value = ready ? 1.0 : weakest.value.clamp(0.0, 1.0).toDouble();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () {
            sfx(Sfx.open);
            showRenewGuide(context, game, onRenew: onOpen);
          },
          child: Ink(
            padding: const EdgeInsets.fromLTRB(10, 8, 8, 9),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: ready
                    ? const [Color(0xFFFFF0B8), Color(0xFFFFD866)]
                    : const [Color(0xFFFFF3D0), Color(0xFFFFE9AE)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: const Color(0xFFE0A21E),
                width: ready ? 3 : 2.5,
              ),
            ),
            child: Row(
              children: [
                dotted(
                  game.seedDot,
                  ArtImage(Art.icon('golden_seed'), size: 42),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: FitLine.oneLine(
                              '${tr('renew.title')} · ${tr('renew.round', {'n': game.renewCount})}',
                              style: const TextStyle(fontSize: 17),
                            ),
                          ),
                          if (game.renewRecommended) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 1,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE8739A),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                tr('renew.recommend'),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      FitLine(
                        sub,
                        maxLines: 2,
                        style: TextStyle(
                          fontSize: 13,
                          color: ready
                              ? const Color(0xFF8A4A08)
                              : const Color(0xFF7A5A22),
                        ),
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: value,
                          minHeight: 7,
                          backgroundColor: const Color(0x33C98B1C),
                          color: ready
                              ? Palette.primary
                              : const Color(0xFFE0A21E),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFF9A6A12),
                  size: 28,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 기념품 그림 (옷은 그 친구가 입은 모습).
ArtRef keepsakeArt(Keepsake k) => switch (k.kind) {
  KeepsakeKind.outfit => Art.friend(Friends.byId(k.friend), outfit: k.id),
  KeepsakeKind.souvenir => ArtRef('assets/art/souvenirs/${k.id}.webp', ''),
  KeepsakeKind.landmark => ArtRef('assets/art/souvenirs/${k.id}.webp', ''),
  KeepsakeKind.background => ArtRef('assets/art/areas/${k.id}_bg.webp', ''),
};

/// 기념품 그림 한 칸: 배경은 둥근 사진, 나머지는 그림 그대로.
Widget keepsakeImage(Keepsake k, double size) =>
    k.kind == KeepsakeKind.background
    ? ClipOval(
        child: Image.asset(
          keepsakeArt(k).path,
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (_, _, _) => SizedBox(width: size, height: size),
        ),
      )
    : ArtImage(keepsakeArt(k), size: size);

/// 황금 씨앗 영구 강화 시트.
/// [guide]: 재단장 직후 안내 (D-261) — 지금 심을 수 있는 강화에 금빛 테두리 · 맨 위 안내 한 줄.
Future<void> showSeedSheet(
  BuildContext context,
  GameState game, {
  bool guide = false,
}) async {
  game.markSeedsSeen();
  await _seedSheet(context, game, guide: guide);
  // 심은 뒤의 다음 단계도 이 창에서 봤다
  game.markSeedsSeen();
}

Future<void> _seedSheet(
  BuildContext context,
  GameState game, {
  required bool guide,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('seeds.title'),
    // 가진 씨앗은 오른쪽 위 캡슐로 (D-285)
    wallet: ['[[golden_seed]]${fmt(game.seeds.toDouble())}'],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetHero(
          bg: 'renew_meadow',
          tag: tr('seeds.summary', {'r': game.renewCount}),
          big: tr('seeds.income', {
            'v': game.seedMultiplier >= 1000
                ? fmt(game.seedMultiplier)
                : game.seedMultiplier.toStringAsFixed(1),
          }),
          note: tr('seeds.note'),
          art: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              ArtImage(Art.friend(Friends.byId('bori'), happy: true), size: 88),
              ArtImage(Art.icon('golden_seed'), size: 58),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FitLine(
          tr(
            guide && SeedPerk.values.any(game.canBuyPerk)
                ? 'seeds.guide'
                : 'seeds.keep',
          ),
          maxLines: 2,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Color(0xFFB0640A)),
        ),
        // 씨앗 나무 세 갈래 (D-181)
        for (final b in SeedBranch.values) ...[
          const SizedBox(height: 10),
          IconText(
            tr('seeds.branch.${b.name}'),
            style: const TextStyle(fontSize: 17, color: Color(0xFF6B5638)),
          ),
          for (final d in Renewal.perks)
            if (d.branch == b) _PerkRow(game: game, def: d, glow: guide),
        ],
      ],
    ),
  ),
);

class _PerkRow extends StatelessWidget {
  const _PerkRow({required this.game, required this.def, this.glow = false});
  final GameState game;
  final SeedPerkDef def;

  /// 재단장 직후 안내: 지금 살 수 있으면 금빛 테두리 (D-261)
  final bool glow;

  /// 이 단계에서 받는 효과 (한 번 심으면 끝인 강화는 null).
  String? _at(int lv) => switch (def.perk) {
    SeedPerk.startBasket || SeedPerk.orderBook =>
      '+${def.perk == SeedPerk.orderBook ? lv * OrderQuota.perBook : lv}',
    SeedPerk.incomeUp => '×${pow(Renewal.incomePerk, lv).toStringAsFixed(1)}',
    SeedPerk.energyJar => '+${10 * lv}',
    SeedPerk.moonRest => '+${10 * lv}%',
    SeedPerk.learning => '+${2 * lv}%',
    SeedPerk.starWish => '${5 * lv}%',
    SeedPerk.decorDiscount => '−${5 * lv}%',
    SeedPerk.mastery =>
      '−${((1 - pow(Renewal.masteryCostCut, min(lv, 10))) * 100).round()}%',
    SeedPerk.gardenMemory => tr('seeds.areas', {'n': lv}),
    SeedPerk.basketPreopen ||
    SeedPerk.autoBuy ||
    SeedPerk.helperFriends => null,
  };

  String _effect(int lv, {required bool maxed}) {
    if (def.perk == SeedPerk.basketPreopen) {
      return tr('seeds.preopen.${maxed ? 2 : lv + 1}');
    }
    final now = _at(lv);
    if (now == null) return tr('seeds.once');
    final v = maxed ? now : '$now → ${_at(lv + 1)}';
    return def.perk == SeedPerk.starWish ? tr('seeds.chance', {'v': v}) : v;
  }

  @override
  Widget build(BuildContext context) {
    final lv = game.perkLv(def.perk);
    final maxed = game.perkMaxed(def.perk);
    final locked = game.perkLocked(def.perk);
    // 강화 도우미 (D-181): 산 뒤에는 켜고 끄는 버튼
    final toggle = def.perk == SeedPerk.autoBuy && lv > 0;
    final gold = glow && game.canBuyPerk(def.perk);
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: gold ? const Color(0xFFF2B53A) : const Color(0xFFE2D3B5),
          width: gold ? 2.5 : 1.5,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(11, 9, 10, 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ArtImage(Art.icon(def.icon), size: 42),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FitLine(
                        tr('seeds.${def.perk.name}'),
                        maxLines: 2,
                        style: const TextStyle(fontSize: 16, height: 1.2),
                      ),
                      // 지금 → 심은 뒤 (D-401: 'Lv.4' 만으로는 무엇이 얼마나 좋은지 몰랐다)
                      FitLine.oneLine(
                        _effect(lv, maxed: maxed),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFFB0640A),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CostButton(
                  width: 96,
                  frame: toggle && !game.autoBuyOn
                      ? 'button_white'
                      : 'button_gold',
                  label: toggle
                      ? tr(game.autoBuyOn ? 'seeds.on' : 'seeds.off')
                      : locked
                      ? tr('seeds.lockShort', {'n': def.needRun})
                      : maxed
                      ? tr('common.max')
                      : '[[golden_seed]] ${fmt(def.costAt(lv).toDouble())}',
                  why: locked
                      ? tr('why.run', {'n': def.needRun})
                      : maxed
                      ? tr('why.max')
                      : tr('why.seeds', {
                          'n': fmt((def.costAt(lv) - game.seeds).toDouble()),
                        }),
                  onPressed: toggle
                      ? () => game.setAutoBuy(!game.autoBuyOn)
                      : game.canBuyPerk(def.perk)
                      ? () {
                          if (!game.buyPerk(def.perk)) return;
                          sfx(Sfx.unlock);
                          // 산 뒤 알림 (D-285)
                          final name = tr('seeds.${def.perk.name}');
                          TopToast.show(
                            context,
                            '[[${def.icon}]] ${def.maxLevel == 1 ? tr('seeds.boughtOne', {'name': name}) : tr('seeds.bought', {'name': name, 'n': game.perkLv(def.perk)})}',
                          );
                        }
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 4),
            FitLine(
              locked
                  ? tr('seeds.lockLine', {'n': def.needRun})
                  : tr('seeds.${def.perk.name}.desc'),
              maxLines: 2,
              minScale: 0.92,
              style: const TextStyle(
                fontSize: 13.5,
                height: 1.25,
                color: Color(0xFF7A6650),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 정원 앨범 그림: 전용 그림이 들어오면 그것, 아니면 앨범.
String get gardenAlbumIcon =>
    Art.has('assets/art/icons/garden_album.webp') ? 'garden_album' : 'album';

/// 정원 앨범 (D-178): 재단장 직전의 정원을 한 장씩 (최근 것부터). 보기만.
Future<void> showGardenAlbum(BuildContext context, GameState game) {
  sfx(Sfx.open);
  return showGameSheet(
    context,
    game,
    () => SheetFrame(
      title: tr('gardens.title'),
      icon: 'garden_album',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (game.gardens.isEmpty)
            IconText(
              tr('gardens.empty'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Color(0xFF6B5638)),
            ),
          for (final g in game.gardens.reversed)
            _GardenCard(key: ObjectKey(g), game: game, snap: g),
        ],
      ),
    ),
  );
}

class _GardenCard extends StatefulWidget {
  const _GardenCard({super.key, required this.game, required this.snap});
  final GameState game;
  final GardenSnap snap;

  @override
  State<_GardenCard> createState() => _GardenCardState();
}

class _GardenCardState extends State<_GardenCard> {
  GameState get game => widget.game;
  GardenSnap get snap => widget.snap;

  /// 그때 정원으로 만든 일회용 상태 (보기 전용, 카드가 있는 동안 하나).
  late final GameState _view = _make();

  GameState _make() {
    final g = GameState()
      ..level = game.level
      ..currentArea = snap.areas
      ..areaBest = game.areaTop
      ..placed = {...snap.placed}
      ..decorStyle = {...snap.styles}
      ..friends = {...game.friends};
    g.landmarks.addAll(game.landmarks);
    g.landmarkSeen.addAll(game.landmarkSeen);
    g.mail.clear();
    return g;
  }

  @override
  Widget build(BuildContext context) {
    // 가장 멀리 꾸민 구역: 꾸미던 구역에 하나라도 놓았으면 그곳, 아니면 마지막 완성 구역
    final area = snap.placed.isNotEmpty || snap.areas == 0
        ? snap.areas
        : snap.areas - 1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconText(
            '${tr('gardens.run', {'n': snap.run})}  ·  '
            '${tr('gardens.areas', {'n': snap.areas})}',
            style: const TextStyle(fontSize: 16),
          ),
          if (snap.day.isNotEmpty)
            Text(
              snap.day,
              style: const TextStyle(fontSize: 12.5, color: Colors.black45),
            ),
          const SizedBox(height: 4),
          AspectRatio(
            aspectRatio: GardenScene.aspect,
            child: IgnorePointer(
              child: GardenScene(
                game: _view,
                area: area,
                radius: 16,
                showEmptySlots: false,
                onSlotTap: (_) {},
                onVisitorTap: () {},
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 졸업 파티 (D-252)

/// 졸업 배지 그림 (1 · 2 · 3 · 5 · 10 · 20 · 30 · 50회).
class RenewBadge extends StatelessWidget {
  const RenewBadge({super.key, required this.tier, this.size = 56});
  final int tier;
  final double size;

  static ArtRef art(int tier) => ArtRef(
    'assets/art/badges/renew_${Renewal.badgeSteps[(tier - 1).clamp(0, Renewal.badgeSteps.length - 1)]}.webp',
    '',
  );

  @override
  Widget build(BuildContext context) => ArtImage(art(tier), size: size);
}

const _confettiColors = [
  Color(0xFFE8739A),
  Color(0xFFF2C14E),
  Color(0xFF8BD36A),
  Color(0xFF6FB7E8),
];

/// 내려오는 색종이.
class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.t) : super(repaint: t);
  final Animation<double> t;
  static final _bits = List.generate(46, (i) {
    final r = Random(i * 7919);
    return (r.nextDouble(), r.nextDouble(), r.nextDouble(), r.nextInt(4));
  });

  @override
  void paint(Canvas canvas, Size size) {
    for (final (x, phase, spin, ci) in _bits) {
      final v = (t.value + phase) % 1.0;
      final dx = size.width * x + sin((v + phase) * pi * 4) * 14;
      final dy = size.height * v - 20;
      canvas.save();
      canvas.translate(dx, dy);
      canvas.rotate((v * 6 + spin) * pi);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(-4, -2.5, 8, 5),
          const Radius.circular(1.5),
        ),
        Paint()..color = _confettiColors[ci].withValues(alpha: 0.85),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) => false;
}

/// 졸업 파티 창: 색종이 · 깃발 · 선물 상자가 하나씩 열린다. 닫으면 카드 공개 → 새 회차 창.
Future<void> showRenewParty(
  BuildContext context,
  GameState game,
  RenewGift gift,
) async {
  await showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xCC2A1A08),
    pageBuilder: (ctx, _, _) => _RenewParty(game: game, gift: gift),
  );
  if (!context.mounted) return;
  // 회차 기념품은 파티 창 가운데에서 바로 보여 준다 (D-404: 재단장 뒤 창이 여섯 장 이어졌다)
  // 카드 공개 (D-239 그대로)
  await showCardOpening(
    context,
    gift.card,
    count: gift.cardCount,
    owned: game.cards,
    source: tr('card.src.renew'),
    // 자랑하기는 카드 창 아래로 (D-252). 씨앗 강화는 다음 '새 정원' 창에서 바로 (D-261)
    extraActions: (ctx) => [
      TextButton(
        onPressed: () {
          Navigator.pop(ctx);
          showShareDialog(context, game, ShareKind.renew, seeds: gift.seeds);
        },
        child: IconText(tr('share.button')),
      ),
    ],
  );
  if (!context.mounted) return;
  await showRenewStart(context, game);
}

/// 새 회차 시작 창 (D-261): 첫 구역이 다시 열렸다는 알림 + 황금 씨앗 심으러 바로 가기.
/// 재단장 뒤 씨앗을 모른 채 지나가면 새 회차가 느리기만 하다 (사용자 피드백).
/// D-265: 글 상자 대신 숫자 세 칸 + 이번 목표 구역.
Future<void> showRenewStart(BuildContext context, GameState game) async {
  final ready = SeedPerk.values.where(game.canBuyPerk).length;
  final art = Art.frame('renew_start').available
      ? Art.frame('renew_start')
      : Art.frame('renew_done');
  final go = await popDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => GameDialog(
      bg: 'renew_meadow',
      banner: 'gold',
      stage: ArtImage(art, size: 140),
      title: IconText(
        tr('renew.startTitle', {'n': game.renewCount}),
        textAlign: TextAlign.center,
      ),
      stackActions: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconText(
            tr('renew.startStory2', {'n': game.renewNeedArea}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFF6B5A44)),
          ),
          const SizedBox(height: 10),
          RenewGains(
            tiles: [
              // 씨앗 수는 바로 앞 파티 창과 다음 씨앗 창에 있다 (D-404)
              (
                'star',
                tr('renew.gainStars'),
                '+${(GameConfig.roundStarBonus(game.renewCount) * 100).round()}%',
              ),
              RenewGains.revisit(game.renewCount),
              RenewGains.reclimb,
            ],
          ),
          if (ready > 0) ...[
            const SizedBox(height: 8),
            IconText(
              tr('renew.startReady', {'k': ready}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFFB07A10)),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              backgroundColor: const Color(0xFFF2C14E),
              foregroundColor: const Color(0xFF5A3A08),
            ),
            'button_gold',
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: IconText(
            '[[golden_seed]] ${tr('renew.startGo')}',
            style: const TextStyle(fontSize: 17),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: IconText(tr('renew.startLater')),
        ),
      ],
    ),
  );
  if (go == true && context.mounted) {
    await showSeedSheet(context, game, guide: true);
  }
}

class _RenewParty extends StatefulWidget {
  const _RenewParty({required this.game, required this.gift});
  final GameState game;
  final RenewGift gift;

  @override
  State<_RenewParty> createState() => _RenewPartyState();
}

class _RenewPartyState extends State<_RenewParty>
    with TickerProviderStateMixin {
  late final AnimationController _fall = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();
  late final AnimationController _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  )..forward();

  @override
  void dispose() {
    _fall.dispose();
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.gift;
    final keep = g.keepsake;
    final short = MediaQuery.sizeOf(context).height < 720;
    final tiles = <(Widget, String, String)>[
      (
        ArtImage(Art.icon('golden_seed'), size: 44),
        tr('renew.seeds'),
        '+${g.seeds}',
      ),
      (
        // 등급은 카드를 직접 뒤집을 때 처음 본다 (D-338)
        const CardBack(width: 40),
        tr('party.card'),
        '+1',
      ),
      (ArtImage(Art.icon('diamond'), size: 44), tr('party.gems'), '+${g.gems}'),
      (
        ArtImage(Art.icon('energy'), size: 44),
        tr('party.energy'),
        '+${g.energy}',
      ),
      (
        ArtImage(Art.icon(boostIcon(g.boost)), size: 44),
        tr('boost.${g.boost.name}'),
        tr('party.minutes', {'n': Renewal.giftBoost.inMinutes}),
      ),
      if (g.newBadge > 0)
        (
          RenewBadge(tier: g.newBadge, size: 44),
          tr('party.badge'),
          tr('party.badge${g.newBadge}'),
        ),
    ];
    Widget tile(int i, double w) => _GiftTile(
      width: w,
      open: CurvedAnimation(
        parent: _open,
        curve: Interval(i / (tiles.length + 2), (i + 3) / (tiles.length + 2)),
      ),
      art: tiles[i].$1,
      label: tiles[i].$2,
      value: tiles[i].$3,
    );
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: RoundFrame(
                radius: 26,
                line: const Color(0xFFC98B1C),
                // 파티 배경 그림 아래는 잔디 색으로 이어진다
                color: const Color(0xFFBEC94D),
                child: Stack(
                  children: [
                    // 파티 배경 그림: 폭에 맞춰 위쪽, 아래 가장자리는 잔디 색으로 스르르 사라진다 (D-254)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      child: ShaderMask(
                        blendMode: BlendMode.dstIn,
                        shaderCallback: (r) => const LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.white,
                            Colors.white,
                            Color(0x00FFFFFF),
                          ],
                          stops: [0, 0.62, 1],
                        ).createShader(r),
                        child: Image.asset(
                          'assets/art/frames/renew_party_bg.webp',
                          fit: BoxFit.fitWidth,
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: IgnorePointer(
                        child: CustomPaint(painter: _ConfettiPainter(_fall)),
                      ),
                    ),
                    SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 52, 16, 16),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // 제목 판 (D-252): 배경 그림의 아치 · 깃발 위에서도 글이 잘 보이게
                          Container(
                            padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.8),
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                IconText(
                                  tr(
                                    g.round == 1
                                        ? 'party.titleFirst'
                                        : 'party.title',
                                    {'n': g.round},
                                  ),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    color: Color(0xFF8A4A08),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                IconText(
                                  tr('party.sub'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    color: Color(0xFF6B5A44),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                // 예전 완료 창의 영구 수입 줄 (D-252: 3단계로 줄이며 여기로)
                                Center(
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withValues(
                                        alpha: 0.85,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: IconText(
                                      '[[coin]] ${tr('renew.income')} ×${widget.game.seedMultiplier.toStringAsFixed(1)}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        color: Color(0xFF8A4A08),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 6),
                          Center(
                            child: GlowHalo(
                              size: short ? 110 : 150,
                              child: keep != null
                                  ? keepsakeImage(keep, short ? 96 : 132)
                                  : ArtImage(
                                      Art.frame('renew_grad'),
                                      size: short ? 96 : 132,
                                    ),
                            ),
                          ),
                          if (keep != null)
                            Center(
                              child: Container(
                                margin: const EdgeInsets.only(top: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: 0.9),
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: Column(
                                  children: [
                                    IconText(
                                      tr('keep.gotTitle', {'n': keep.done}),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF7A6A52),
                                      ),
                                    ),
                                    IconText(
                                      tr(keep.nameKey),
                                      style: const TextStyle(
                                        fontSize: 18,
                                        color: Color(0xFF8A4A08),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          LayoutBuilder(
                            builder: (context, c) {
                              // 다섯이면 두 칸 + 세 칸으로 빈 자리 없이 (D-404)
                              final rows = tiles.length == 5
                                  ? [2, 3]
                                  : [3, tiles.length - 3];
                              var at = 0;
                              return Column(
                                children: [
                                  for (final n in rows)
                                    Padding(
                                      padding: const EdgeInsets.only(bottom: 8),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          for (var k = 0; k < n; k++)
                                            tile(
                                              at++,
                                              (c.maxWidth - 8 * (n - 1)) / n,
                                            ),
                                        ],
                                      ),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 14),
                          FilledButton(
                            style: framedButton(
                              FilledButton.styleFrom(
                                minimumSize: const Size(double.infinity, 56),
                                backgroundColor: const Color(0xFFF2C14E),
                                foregroundColor: const Color(0xFF5A3A08),
                              ),
                              'button_gold',
                            ),
                            onPressed: () => Navigator.pop(context),
                            child: IconText(
                              tr('party.openCard'),
                              style: const TextStyle(fontSize: 18),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 선물 상자 한 칸: 차례로 통통 튀며 열린다.
class _GiftTile extends StatelessWidget {
  const _GiftTile({
    required this.width,
    required this.open,
    required this.art,
    required this.label,
    required this.value,
  });
  final double width;
  final Animation<double> open;
  final Widget art;
  final String label;
  final String value;

  /// 상자 · 선물 모두 같은 높이 (열릴 때 줄이 들썩이지 않게).
  static const double height = 136;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: open,
      builder: (context, child) {
        // 닫힌 상자가 흔들리다 → 열린 상자 → 선물이 통통 튀어나온다
        final v = open.value;
        if (v < 0.55) {
          final opened = v >= 0.35;
          return Container(
            width: width,
            height: _GiftTile.height,
            alignment: Alignment.center,
            child: Opacity(
              opacity: (v * 6).clamp(0.0, 1.0).toDouble(),
              child: Transform.rotate(
                angle: opened ? 0 : sin(v * 60) * 0.12,
                child: ArtImage(
                  Art.icon(opened ? 'renew_gift_open' : 'renew_gift_closed'),
                  size: 68,
                ),
              ),
            ),
          );
        }
        final t = Curves.elasticOut.transform((v - 0.55) / 0.45);
        return Transform.scale(scale: 0.4 + 0.6 * t, child: child);
      },
      child: Container(
        width: width,
        height: _GiftTile.height,
        padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFF2C14E), width: 2),
        ),
        child: Column(
          children: [
            // 그림이 남는 높이에 맞춘다: 이름이 두 줄이거나 글자가 커도 넘치지 않는다 (D-404)
            Expanded(
              child: Center(
                child: FittedBox(fit: BoxFit.scaleDown, child: art),
              ),
            ),
            const SizedBox(height: 2),
            FitLine(
              label,
              maxLines: 2,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF6B5A44)),
            ),
            FitLine.oneLine(
              value,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Color(0xFFB0640A)),
            ),
          ],
        ),
      ),
    );
  }
}
