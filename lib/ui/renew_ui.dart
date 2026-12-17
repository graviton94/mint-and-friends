import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import 'garden/garden_scene.dart';
import 'share_card.dart';
import 'share_flow.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 재단장 조건 한 줄: 글 + 얇은 막대, 다 되면 체크 (D-251).
class _CondRow extends StatelessWidget {
  const _CondRow({required this.text, required this.value});
  final String text;
  final double value;

  @override
  Widget build(BuildContext context) {
    final done = value >= 1;
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconText(
            '${done ? '[[check]] ' : ''}$text',
            style: TextStyle(
              fontSize: 14,
              color: done ? Palette.primary : const Color(0xFF5A3E12),
            ),
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value.clamp(0.0, 1.0).toDouble(),
              minHeight: 7,
              backgroundColor: const Color(0x33C98B1C),
              color: done ? Palette.primary : const Color(0xFFE0A21E),
            ),
          ),
        ],
      ),
    );
  }
}

/// 정원 재단장 (D-031): 강화 화면 맨 위 칸 · 확인 창 · 완료 창 · 황금 씨앗 강화 시트.

/// 강화 화면 맨 위: 이번 회차에 번 코인 · 지금 하면 받는 씨앗. 바구니 등급 Lv.5 부터 (또는 2회차부터) 보인다.
class RenewCard extends StatelessWidget {
  const RenewCard({super.key, required this.game, required this.onOpen});
  final GameState game;
  final VoidCallback onOpen;

  static bool visible(GameState g) =>
      g.renewCount > 1 || g.lv(UpgradeType.basketTier) >= 5;

  @override
  Widget build(BuildContext context) {
    final ready = game.canRenew;
    final tier = game.lv(UpgradeType.basketTier);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFF3C9), Color(0xFFFFE08A)],
              ),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: const Color(0xFFC98B1C), width: 3),
            ),
            child: Row(
              children: [
                GlowHalo(
                  size: 76,
                  child: ArtImage(Art.icon('golden_seed'), size: 58),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: IconText(
                              '${tr('renew.title')}  ·  ${tr('renew.round', {'n': game.renewCount})}',
                              style: const TextStyle(fontSize: 18),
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
                      // 조건 줄에 번 코인이 있으니, 재단장할 수 있을 때만 따로 보인다
                      if (ready)
                        IconText(
                          tr('renew.runCoins', {'v': fmt(game.lifetimeCoins)}),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF7A5A22),
                          ),
                        ),
                      if (ready)
                        IconText(
                          tr('renew.preview', {'n': game.renewSeedsPreview}),
                          style: const TextStyle(fontSize: 15),
                        )
                      else ...[
                        // 두 조건을 처음부터 함께 (D-251): 등급만 보고 왔다가 코인 조건에 놀라지 않게
                        const SizedBox(height: 4),
                        _CondRow(
                          text: tr('renew.condArea', {
                            'now': min(
                              game.currentArea + 1,
                              game.renewNeedArea + 1,
                            ),
                            'n': game.renewNeedArea + 1,
                          }),
                          value:
                              (game.currentArea + 1) / (game.renewNeedArea + 1),
                        ),
                        _CondRow(
                          text: tr('renew.condTier', {
                            'now': min(tier, Renewal.needBasketTier),
                            'n': Renewal.needBasketTier,
                          }),
                          value: tier / Renewal.needBasketTier,
                        ),
                        _CondRow(
                          text: tr('renew.condSeeds', {
                            'have': min(
                              game.renewSeedsPreview,
                              Renewal.minSeeds,
                            ),
                            'n': Renewal.minSeeds,
                            'c': fmt(game.lifetimeCoins),
                            't': fmt(game.renewCoinsTarget),
                          }),
                          value: game.lifetimeCoins / game.renewCoinsTarget,
                        ),
                      ],
                      if (ready)
                        IconText(
                          tr('renew.multChangeShort', {
                            'a': game.seedMultiplier.toStringAsFixed(1),
                            'b': game.seedMultiplierAfterRenew.toStringAsFixed(
                              1,
                            ),
                          }),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF7A5A22),
                          ),
                        )
                      else if (game.seedsTotal > 0)
                        IconText(
                          tr('renew.mult', {
                            'v': game.seedMultiplier.toStringAsFixed(1),
                          }),
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF7A5A22),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: framedButton(
                    FilledButton.styleFrom(
                      minimumSize: const Size(0, 50),
                      fixedSize: const Size.fromHeight(50),
                      backgroundColor: const Color(0xFFF2C14E),
                      foregroundColor: const Color(0xFF5A3A08),
                    ),
                    'button_gold',
                  ),
                  onPressed: ready ? onOpen : null,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: IconText(
                      '[[renew]] ${tr('renew.open')}',
                      maxLines: 1,
                      style: const TextStyle(fontSize: 17),
                    ),
                  ),
                ),
              ),
              if (game.renewCount > 1) ...[
                const SizedBox(width: 8),
                // 씨앗 버튼은 글자만큼: 재단장 버튼 글자가 두 줄로 꺾이지 않게
                IntrinsicWidth(
                  child: FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(
                        minimumSize: const Size(96, 50),
                        fixedSize: const Size.fromHeight(50),
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        backgroundColor: Colors.white,
                        foregroundColor: const Color(0xFF4A3A22),
                      ),
                      'button_white',
                    ),
                    onPressed: () => showSeedSheet(context, game),
                    child: dotted(
                      game.seedDot,
                      IconText(
                        '[[golden_seed]] ${game.seeds}',
                        style: const TextStyle(fontSize: 17),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
          // 정원 앨범 (D-178): 재단장 전 정원들. 버튼 줄이 좁아지지 않게 따로 한 줄
          if (game.gardens.isNotEmpty) ...[
            const SizedBox(height: 6),
            TextButton(
              // 재단장 · 씨앗 버튼과 같은 높이 (50)
              style: cancelButton().copyWith(
                minimumSize: const WidgetStatePropertyAll(Size(0, 50)),
                fixedSize: const WidgetStatePropertyAll(Size.fromHeight(50)),
              ),
              onPressed: () => showGardenAlbum(context, game),
              child: IconText(
                '[[$gardenAlbumIcon]] ${tr('gardens.title')}  ${game.gardens.length}',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// 재단장 확인 창. 광고를 보면 씨앗 1.5배. 결과: null(취소) · false(그냥) · true(광고).
Future<bool?> showRenewConfirm(
  BuildContext context,
  GameState game, {
  required bool adFree,
}) {
  final n = game.renewSeedsPreview;
  final adN = (n * Renewal.adBonus).round();
  final after = 1 + Renewal.seedIncome * (game.seedsTotal + n);
  // 버려지는 것 · 남는 것: 한 줄이 좁은 폭에서 꺾이지 않게 위아래로 (D-178)
  Widget column(String title, String body, Color bg, Color ink) => SizedBox(
    width: double.infinity,
    child: Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(fontSize: 15, color: ink)),
          const SizedBox(height: 6),
          // 줄줄이 목록 대신 짧은 칩 (D-254)
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              for (final t in body.split('\n'))
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: IconText(
                    t,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF4A3A2A),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
  return showDialog<bool>(
    context: context,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      title: IconText(tr('renew.title'), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(ctx),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          PopupHero(
            // 버려지는 것 · 남는 것 목록이 한 화면에 보이게 조금 작게 (D-178)
            // 낮은 화면(640)에서는 더 작게: 되돌릴 수 없는 동작이라 목록이 먼저 보여야 한다 (D-202)
            art: MediaQuery.sizeOf(ctx).height < 720
                ? const SizedBox.shrink()
                : GlowHalo(
                    size: 130,
                    child: ArtImage(Art.frame('renew_hero'), size: 112),
                  ),
            big: '[[golden_seed]] +$n',
            note: tr('renew.multChange', {
              'a': game.seedMultiplier.toStringAsFixed(1),
              'b': after.toStringAsFixed(1),
            }),
          ),
          const SizedBox(height: 8),
          // 졸업 선물 미리 보기 (D-252): 줄이 어색하게 꺾이지 않게 낱개 칩으로
          IconText(
            tr('renew.giftTitle'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF8A4A08)),
          ),
          const SizedBox(height: 4),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final t in [
                tr('party.card'),
                '[[diamond]] ${Renewal.giftGems + (game.renewCount == 1 ? Renewal.firstGiftGems : 0)}',
                '[[energy]] ${Renewal.giftEnergy}',
                tr('party.boostShort', {'n': Renewal.giftBoost.inMinutes}),
              ])
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF3C9),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFF2C14E)),
                  ),
                  child: IconText(
                    t,
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF5A3A08),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 4),
          const SizedBox(height: 6),
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              column(
                tr('renew.resetTitle'),
                tr('renew.resetChips'),
                const Color(0xFFFBE9E4),
                const Color(0xFFA2462E),
              ),
              const SizedBox(height: 8),
              column(
                tr('renew.keepTitle'),
                tr('renew.keepChips'),
                const Color(0xFFE6F2DC),
                const Color(0xFF3E7A38),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 정원도 처음부터 (D-178): 앨범에 남고, 산 디자인은 다시 놓으면 그대로
          for (final note in [
            tr('renew.gardenNote'),
            tr('renew.capNote', {
              'n': Upgrades.basketTierCap(game.renewCount + 1),
            }),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: IconText(
                note,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: Color(0xFF6B5A44)),
              ),
            ),
        ],
      ),
      actions: [
        DialogAdButton(
          label: tr('reward.times', {'n': '1.5'}),
          sub: '[[golden_seed]] +$adN',
          adFree: adFree,
          onTap: () => Navigator.pop(ctx, true),
        ),
        DialogPlainButton(
          label: '${tr('renew.do')}  [[golden_seed]] +$n',
          onTap: () => Navigator.pop(ctx, false),
        ),
      ],
    ),
  );
}

/// 황금 씨앗 영구 강화 시트.
/// [guide]: 재단장 직후 안내 (D-261) — 지금 심을 수 있는 강화에 금빛 테두리 · 맨 위 안내 한 줄.
Future<void> showSeedSheet(
  BuildContext context,
  GameState game, {
  bool guide = false,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('seeds.title'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('seeds.summary', {
            'n': game.seeds,
            'v': game.seedMultiplier.toStringAsFixed(1),
            'r': game.renewCount,
          }),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Color(0xFF6B5638)),
        ),
        IconText(
          tr('seeds.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12.5, color: Colors.black45),
        ),
        if (guide && SeedPerk.values.any(game.canBuyPerk)) ...[
          const SizedBox(height: 6),
          IconText(
            tr('seeds.guide'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFFB07A10)),
          ),
        ],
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

  @override
  Widget build(BuildContext context) {
    final lv = game.perkLv(def.perk);
    final maxed = game.perkMaxed(def.perk);
    final locked = game.perkLocked(def.perk);
    // 강화 도우미 (D-181): 산 뒤에는 켜고 끄는 버튼
    final toggle = def.perk == SeedPerk.autoBuy && lv > 0;
    return Card(
      color: Colors.white,
      margin: const EdgeInsets.symmetric(vertical: 4),
      shape: glow && game.canBuyPerk(def.perk)
          ? RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: Color(0xFFF2B53A), width: 2.5),
            )
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        // 이름 줄 위, 설명은 카드 너비 전체로 한 줄 (D-181: 줄이지 않고 한 줄에)
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                ArtImage(Art.icon(def.icon), size: 36),
                const SizedBox(width: 10),
                Expanded(
                  child: FitLine(
                    def.maxLevel == 1
                        ? tr('seeds.${def.perk.name}')
                        : '${tr('seeds.${def.perk.name}')}  Lv.$lv',
                    style: const TextStyle(fontSize: 16),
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
                      ? tr('seeds.needRun', {'n': def.needRun})
                      : maxed
                      ? tr('common.max')
                      : '[[golden_seed]] ${fmt(def.costAt(lv).toDouble())}',
                  onPressed: toggle
                      ? () => game.setAutoBuy(!game.autoBuyOn)
                      : game.canBuyPerk(def.perk)
                      ? () {
                          if (game.buyPerk(def.perk)) sfx(Sfx.unlock);
                        }
                      : null,
                ),
              ],
            ),
            const SizedBox(height: 4),
            FitLine.oneLine(
              tr('seeds.${def.perk.name}.desc'),

              style: const TextStyle(fontSize: 13, color: Color(0xFF5E6B5E)),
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
  // 카드 공개 (D-239 그대로)
  sfx(gift.card.grade.index >= 2 ? Sfx.levelup : Sfx.unlock);
  await showCardReveal(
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
Future<void> showRenewStart(BuildContext context, GameState game) async {
  final ready = SeedPerk.values.where(game.canBuyPerk).length;
  final art = Art.frame('renew_start').available
      ? Art.frame('renew_start')
      : Art.frame('renew_done');
  final go = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      title: IconText(
        tr('renew.startTitle', {'n': game.renewCount}),
        textAlign: TextAlign.center,
      ),
      stackActions: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtImage(art, size: 150),
          const SizedBox(height: 6),
          IconText(
            tr('renew.startStory'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFF6B5A44)),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3D0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE9C46A)),
            ),
            child: IconText(
              '${tr('renew.startSeeds', {'n': game.seeds, 'k': ready})}\n'
              '${tr('renew.startStars', {'p': (GameConfig.roundStarBonus(game.renewCount) * 100).round()})}\n'
              '[[star]] ${tr('renew.startRevisit')}',
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF7A4E08)),
            ),
          ),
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
    final short = MediaQuery.sizeOf(context).height < 720;
    final tiles = <(Widget, String, String)>[
      (
        ArtImage(Art.icon('golden_seed'), size: 44),
        tr('renew.seeds'),
        '+${g.seeds}',
      ),
      (
        PhotoCardView(card: g.card, width: 40),
        tr('party.card'),
        tr('card.grade.${g.card.grade.name}'),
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
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Container(
              margin: const EdgeInsets.all(12),
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                // 파티 배경 그림 아래는 잔디 색으로 이어진다
                color: const Color(0xFFBEC94D),
                borderRadius: BorderRadius.circular(26),
                border: Border.all(color: const Color(0xFFC98B1C), width: 3),
              ),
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
                        colors: [Colors.white, Colors.white, Color(0x00FFFFFF)],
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
                                    color: Colors.white.withValues(alpha: 0.85),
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
                            child: ArtImage(
                              Art.frame('renew_grad'),
                              size: short ? 96 : 132,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        LayoutBuilder(
                          builder: (context, c) {
                            final cols = c.maxWidth < 300 ? 2 : 3;
                            final w = (c.maxWidth - 8 * (cols - 1)) / cols;
                            return Wrap(
                              alignment: WrapAlignment.center,
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                for (var i = 0; i < tiles.length; i++)
                                  _GiftTile(
                                    width: w,
                                    open: CurvedAnimation(
                                      parent: _open,
                                      curve: Interval(
                                        i / (tiles.length + 2),
                                        (i + 3) / (tiles.length + 2),
                                      ),
                                    ),
                                    art: tiles[i].$1,
                                    label: tiles[i].$2,
                                    value: tiles[i].$3,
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
  static const double height = 134;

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
            SizedBox(height: 56, child: Center(child: art)),
            const SizedBox(height: 4),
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
