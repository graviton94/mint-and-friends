import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import 'reveal_ui.dart';
import 'field_ui.dart';
import 'garden/garden_scene.dart';
import 'share_card.dart';
import 'share_flow.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/top_toast.dart';
import 'widgets/why_tap.dart';
import 'trip_ui.dart';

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

/// 정원 재단장 (D-031): 강화 화면 맨 위 한 줄 · 안내 시트 · 확인 창 · 황금 씨앗 강화 시트.

/// 다음 회차에 좋아지는 것 / 이번 회차 혜택을 같은 모양 숫자 세 칸으로 (D-265).
/// 안내 시트 · 확인 창 · 새 회차 창이 함께 쓴다.
class RenewGains extends StatelessWidget {
  const RenewGains({super.key, required this.tiles});

  /// (그림, 라벨, 숫자)
  final List<(String, String, String)> tiles;

  /// 재단장하면 다음 회차에 달라지는 것: 영구 수입 · 부탁 별 · 지나온 구역 장식.
  static List<(String, String, String)> next(GameState g) => [
    (
      'golden_seed',
      tr('renew.gainIncome'),
      '×${g.seedMultiplierAfterRenew.toStringAsFixed(1)}',
    ),
    (
      'star',
      tr('renew.gainStars'),
      '+${(GameConfig.roundStarBonus(g.renewCount + 1) * 100).round()}%',
    ),
    ('star', tr('renew.gainRevisit'), tr('renew.gainHalf')),
  ];

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < tiles.length; i++) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Container(
              padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7E2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFF0DDA8)),
              ),
              child: Column(
                children: [
                  ArtImage(Art.icon(tiles[i].$1), size: 26),
                  const SizedBox(height: 2),
                  FitLine(
                    tiles[i].$2,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.15,
                      color: Color(0xFF7A5A22),
                    ),
                  ),
                  FitLine.oneLine(
                    tiles[i].$3,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      color: Color(0xFF4A3A28),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// 재단장 조건 세 줄 (값 0~1): 구역 · 바구니 등급 · 씨앗(번 코인).
List<(String, double)> _conds(GameState game) {
  final tier = game.lv(UpgradeType.basketTier);
  return [
    (
      tr('renew.condArea', {
        'now': min(game.currentArea + 1, game.renewNeedArea + 1),
        'n': game.renewNeedArea + 1,
      }),
      (game.currentArea + 1) / (game.renewNeedArea + 1),
    ),
    (
      tr('renew.condTier', {
        'now': min(tier, Renewal.needBasketTier),
        'n': Renewal.needBasketTier,
      }),
      tier / Renewal.needBasketTier,
    ),
    (
      tr('renew.condSeeds', {
        'have': min(game.renewSeedsPreview, game.renewMinSeeds),
        'n': game.renewMinSeeds,
        // 씨앗 수는 숨기고 번 코인만 (D-266): 목표를 넘으면 목표치로 (900B/16.2B 처럼 보이지 않게)
        'c': fmt(
          game.renewSeedsPreview >= game.renewMinSeeds
              ? game.renewCoinsTarget
              : min(game.lifetimeCoins, game.renewCoinsTarget),
        ),
        't': fmt(game.renewCoinsTarget),
      }),
      game.renewSeedsPreview >= game.renewMinSeeds
          ? 1.0
          : game.lifetimeCoins / game.renewCoinsTarget,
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
    final conds = _conds(game);
    final done = conds.where((c) => c.$2 >= 1).length;
    final weakest = conds.reduce((a, b) => a.$2 <= b.$2 ? a : b);
    final sub = ready
        ? tr('renew.readyShort', {'n': game.renewSeedsPreview})
        : '${tr('renew.condCount', {'k': done, 'n': conds.length})} · '
              '${weakest.$1.split('\n').first}';
    final value = ready ? 1.0 : weakest.$2.clamp(0.0, 1.0).toDouble();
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

/// 안내 시트 한 칸: 흰 바탕 · 갈색 소제목.
class _Sec extends StatelessWidget {
  const _Sec({required this.title, required this.child, this.trailing});
  final String title;
  final Widget child;

  /// 소제목 오른쪽 작은 글 (회차 등).
  final String? trailing;

  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(top: 8),
    padding: const EdgeInsets.fromLTRB(12, 9, 12, 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: IconText(
                title,
                style: const TextStyle(fontSize: 16, color: Color(0xFF7A5A22)),
              ),
            ),
            if (trailing != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 1),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF1C9),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFE9C46A)),
                ),
                child: Text(
                  trailing!,
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF8A4A08),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 4),
        child,
      ],
    ),
  );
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

/// 회차 기념품 작은 길 (D-265): 받은 것 초록 테두리 · 다음 것 금빛 고리.
class KeepsakeRoad extends StatelessWidget {
  const KeepsakeRoad({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final next = game.nextKeepsake;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, box) {
            // 기념품이 늘어도 한 줄에 6개까지, 넘치면 다음 줄 (D-278).
            const perRow = 6;
            final all = Renewal.keepsakes;
            final d = min(46.0, box.maxWidth / perRow - 6);
            Widget cell(Keepsake k) => SizedBox(
              width: box.maxWidth / perRow,
              child: Column(
                children: [
                  Container(
                    width: d,
                    height: d,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: game.hasKeepsake(k)
                          ? const Color(0xFFEAF6DF)
                          : const Color(0xFFFFF3D0),
                      border: Border.all(
                        color: game.hasKeepsake(k)
                            ? Palette.primary
                            : const Color(0xFFE9C46A),
                        width: 2.5,
                      ),
                      boxShadow: k == next
                          ? const [
                              BoxShadow(
                                color: Color(0x88E0A21E),
                                spreadRadius: 3,
                              ),
                            ]
                          : null,
                    ),
                    alignment: Alignment.center,
                    child: Opacity(
                      opacity: game.hasKeepsake(k) || k == next ? 1 : 0.55,
                      child: keepsakeImage(
                        k,
                        k.kind == KeepsakeKind.background ? d - 5 : d - 8,
                      ),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${k.done}',
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF7A6A52),
                    ),
                  ),
                ],
              ),
            );
            return Column(
              children: [
                for (var i = 0; i < all.length; i += perRow)
                  Padding(
                    padding: EdgeInsets.only(top: i == 0 ? 0 : 6),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final k in all.skip(i).take(perRow)) cell(k),
                      ],
                    ),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 4),
        IconText(
          next == null
              ? tr('keep.allDone')
              : tr('keep.next', {'n': next.done, 'name': tr(next.nameKey)}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 13.5, color: Color(0xFF6B5A44)),
        ),
      ],
    );
  }
}

/// 재단장 안내 시트 (D-265): 조건 → 좋아지는 것 → 기념품 → 씨앗 · 앨범 · 졸업 정원 → 재단장.
Future<void> showRenewGuide(
  BuildContext context,
  GameState game, {
  required VoidCallback onRenew,
}) => showGameSheet(context, game, () {
  final ready = game.canRenew;
  Widget smallButton(String label, VoidCallback onTap, {bool dot = false}) =>
      Expanded(
        child: FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              fixedSize: const Size.fromHeight(48),
              padding: const EdgeInsets.symmetric(horizontal: 6),
              backgroundColor: Colors.white,
              foregroundColor: const Color(0xFF4A3A22),
            ),
            'button_white',
          ),
          onPressed: onTap,
          // 빨간 점이 숫자를 가리지 않게 글 오른쪽에 자리를 둔다
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: dotted(
              dot,
              Padding(
                padding: EdgeInsets.only(right: dot ? 18 : 0, top: 2),
                child: IconText(
                  label,
                  maxLines: 1,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
            ),
          ),
        ),
      );
  final small = [
    if (game.renewCount > 1 || game.seeds > 0)
      smallButton(
        '[[golden_seed]] ${tr('renew.seedsButton', {'n': game.seeds})}',
        () => showSeedSheet(context, game),
        dot: game.seedDot,
      ),
    if (game.gardens.isNotEmpty)
      smallButton(
        '[[$gardenAlbumIcon]] ${tr('gardens.title')}',
        () => showGardenAlbum(context, game),
      ),
    if (game.fieldOpen)
      smallButton('[[party]] ${tr('field.title')}', () {
        final nav = Navigator.of(context);
        nav.pop();
        nav.push(
          MaterialPageRoute<void>(builder: (_) => FieldEditor(game: game)),
        );
      }),
  ];
  return SheetFrame(
    // 회차는 조건 칸 오른쪽 딱지에 (320 폭에서 제목이 두 줄로 꺾이던 것)
    title: tr('renew.title'),
    icon: 'golden_seed',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Sec(
          title: tr('renew.condTitle'),
          trailing: tr('renew.round', {'n': game.renewCount}),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final c in _conds(game)) _CondRow(text: c.$1, value: c.$2),
              if (ready) ...[
                const SizedBox(height: 6),
                IconText(
                  tr('renew.preview', {
                    'n': game.renewSeedsPreview + game.renewSavingsSeeds,
                  }),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF8A4A08),
                  ),
                ),
              ],
            ],
          ),
        ),
        _Sec(
          title: tr('renew.gainTitle'),
          child: Column(
            children: [
              RenewGains(tiles: RenewGains.next(game)),
              TripRenewNote(game: game),
            ],
          ),
        ),
        _Sec(
          title: tr('keep.title'),
          child: KeepsakeRoad(game: game),
        ),
        // 버튼이 셋이면 두 줄 (좁은 폰 · 긴 언어에서 글씨가 너무 작아지지 않게)
        for (final row in [small.take(2).toList(), small.skip(2).toList()])
          if (row.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                for (var i = 0; i < row.length; i++) ...[
                  if (i > 0) const SizedBox(width: 6),
                  row[i],
                ],
              ],
            ),
          ],
        const SizedBox(height: 8),
        WhyTap(
          why: ready ? null : tr('why.renewCond'),
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                minimumSize: const Size(0, 52),
                fixedSize: const Size.fromHeight(52),
                backgroundColor: const Color(0xFFF2C14E),
                foregroundColor: const Color(0xFF5A3A08),
              ),
              'button_gold',
            ),
            onPressed: ready
                ? () {
                    Navigator.pop(context);
                    onRenew();
                  }
                : null,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: IconText(
                '[[renew]] ${tr('renew.open')}',
                maxLines: 1,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        ),
      ],
    ),
  );
});

/// 재단장 확인 창. 광고를 보면 씨앗 1.5배. 결과: null(취소) · false(그냥) · true(광고).
/// D-265: 좋아지는 것은 숫자 세 칸, '처음부터 다시 · 남는 것' 은 접어 두고 첫 재단장에만 펼친다.
Future<bool?> showRenewConfirm(
  BuildContext context,
  GameState game, {
  required bool adFree,
}) {
  final base = game.renewSeedsPreview;
  final save = game.renewSavingsSeeds;
  final n = base + save;
  final adN = (base * Renewal.adBonus).round() + save;
  final keep = Renewal.keepsakeAt(game.renewCount);
  var open = game.renewCount == 1;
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
  Widget chip(String t) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3C9),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFF2C14E)),
    ),
    child: IconText(
      t,
      style: const TextStyle(fontSize: 13, color: Color(0xFF5A3A08)),
    ),
  );
  return showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => GameDialog(
        banner: 'gold',
        title: IconText(tr('renew.title'), textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PopupHero(
              // 낮은 화면(640)에서는 그림을 빼서 버튼까지 한 화면에 (D-202)
              art: MediaQuery.sizeOf(ctx).height < 720
                  ? const SizedBox.shrink()
                  : GlowHalo(
                      size: 120,
                      child: ArtImage(Art.frame('renew_hero'), size: 104),
                    ),
              big: '[[golden_seed]] +$n',
            ),
            // 남은 코인 씨앗 (D-277)
            if (save > 0)
              IconText(
                tr('renew.savings', {'n': save}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF8A4A08)),
              ),
            const SizedBox(height: 6),
            RenewGains(tiles: RenewGains.next(game)),
            TripRenewNote(game: game),
            const SizedBox(height: 8),
            // 졸업 선물 미리 보기 (D-252) + 이번 회차 기념품 (D-265)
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
                if (keep != null) chip('[[party]] ${tr(keep.nameKey)}'),
                chip(tr('party.card')),
                chip(
                  '[[diamond]] ${Renewal.giftGems + (game.renewCount == 1 ? Renewal.firstGiftGems : 0)}',
                ),
                chip('[[energy]] ${Renewal.giftEnergy}'),
                chip(
                  tr('party.boostShort', {'n': Renewal.giftBoost.inMinutes}),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // 처음부터 다시 · 남는 것: 접은 한 줄 (D-265)
            InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => setState(() => open = !open),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF4ECDC),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FitLine(
                        tr('renew.foldTitle'),
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF5A4A32),
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      tr(open ? 'renew.foldHide' : 'renew.foldShow'),
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF8A4A08),
                      ),
                    ),
                    Icon(
                      open
                          ? Icons.expand_less_rounded
                          : Icons.expand_more_rounded,
                      color: const Color(0xFF8A4A08),
                      size: 20,
                    ),
                  ],
                ),
              ),
            ),
            if (open) ...[
              const SizedBox(height: 6),
              column(
                tr('renew.resetTitle'),
                tr('renew.resetChips'),
                const Color(0xFFFBE9E4),
                const Color(0xFFA2462E),
              ),
              const SizedBox(height: 6),
              column(
                tr('renew.keepTitle'),
                tr('renew.keepChips'),
                const Color(0xFFE6F2DC),
                const Color(0xFF3E7A38),
              ),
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
                    style: const TextStyle(
                      fontSize: 13,
                      color: Color(0xFF6B5A44),
                    ),
                  ),
                ),
            ],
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
    // 가진 씨앗은 오른쪽 위 캡슐로 (D-285)
    wallet: ['[[golden_seed]]${fmt(game.seeds.toDouble())}'],
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('seeds.summary', {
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
                        : '${tr('seeds.${def.perk.name}')}  ${lvText(lv)}',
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
  // 회차 기념품 (D-265): 받은 회차에만 한 장 더
  final keep = gift.keepsake;
  if (keep != null) {
    await showKeepsakeScene(context, game, keep);
    if (!context.mounted) return;
  }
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: ArtImage(art, size: 140)),
          const SizedBox(height: 6),
          IconText(
            tr('renew.startStory2', {'n': game.renewNeedArea + 1}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFF6B5A44)),
          ),
          const SizedBox(height: 10),
          RenewGains(
            tiles: [
              ('golden_seed', tr('renew.seeds'), '${game.seeds}'),
              (
                'star',
                tr('renew.gainStars'),
                '+${(GameConfig.roundStarBonus(game.renewCount) * 100).round()}%',
              ),
              ('star', tr('renew.gainRevisit'), tr('renew.gainHalf')),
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

/// 회차 기념품 장면 (D-265): 졸업 파티 다음, 기념품을 받은 회차에만.
/// 옷은 바로 입힐 수 있고, 소품 · 배경은 졸업 정원에서 쓴다.
Future<void> showKeepsakeScene(
  BuildContext context,
  GameState game,
  Keepsake k,
) async {
  sfx(Sfx.levelup);
  final outfit = k.kind == KeepsakeKind.outfit;
  final wear = await showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      title: IconText(
        tr('keep.gotTitle', {'n': k.done}),
        textAlign: TextAlign.center,
      ),
      stackActions: true,
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: GlowHalo(
              size: 190,
              child: k.kind == KeepsakeKind.background
                  ? ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.asset(
                        keepsakeArt(k).path,
                        width: 210,
                        height: 140,
                        fit: BoxFit.cover,
                      ),
                    )
                  : ArtImage(keepsakeArt(k), size: 160),
            ),
          ),
          const SizedBox(height: 6),
          IconText(
            tr(k.nameKey),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 22, color: Color(0xFF8A4A08)),
          ),
          if (outfit)
            IconText(
              friendName(k.friend),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF7A6A52)),
            ),
          const SizedBox(height: 6),
          IconText(
            tr(switch (k.kind) {
              KeepsakeKind.outfit => 'keep.descOutfit',
              KeepsakeKind.souvenir => 'keep.descSouvenir',
              KeepsakeKind.landmark => 'keep.descLandmark',
              KeepsakeKind.background => 'keep.descBg',
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF6B5A44)),
          ),
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 50),
              backgroundColor: outfit
                  ? Palette.primary
                  : const Color(0xFFF2C14E),
              foregroundColor: outfit ? Colors.white : const Color(0xFF5A3A08),
            ),
            outfit ? 'button_green' : 'button_gold',
          ),
          onPressed: () => Navigator.pop(ctx, outfit),
          child: IconText(
            tr(outfit ? 'keep.wearNow' : 'keep.ok'),
            style: const TextStyle(fontSize: 17),
          ),
        ),
        if (outfit)
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: IconText(tr('keep.later')),
          ),
      ],
    ),
  );
  if (wear == true && game.friends.contains(k.friend)) {
    game.wearOwnedOutfit(k.friend, k.id);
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
