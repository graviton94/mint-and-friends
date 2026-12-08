import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/billing_service.dart';
import '../i18n/names.dart';
import 'sheets.dart' show boostIcon;
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 결제 묶음 카드 (D-110, D-115 단순하게): 그림 + 제목 + 리본 딱지, 받는 것은 큰 아이콘 칸, 아래 가격.
class OfferCard extends StatelessWidget {
  const OfferCard({
    super.key,
    required this.billing,
    required this.id,
    required this.art,
    required this.title,
    this.items = const [],
    this.timer,
    this.tag,
    this.tagTone = TagTone.red,
    this.progress,
    this.enabled = true,
    this.disabledLabel,
    this.colors = const [Color(0xFFFFF1D6), Color(0xFFFFE0C2)],
    this.border = const Color(0xFFE0903D),
    this.refundLine = false,
  });

  /// 버튼 아래 청약철회 한 줄 (상점 밖 결제 창, D-196). 상점은 맨 아래 긴 안내가 있어 끈다.
  final bool refundLine;

  final BillingService billing;
  final String id;
  final ArtRef art;
  final String title;

  /// 받는 것: (그림, 양) 예: (다이아, '250').
  final List<(ArtRef, String)> items;
  final String? timer;
  final String? tag;
  final TagTone tagTone;

  /// 저금통처럼 차오르는 막대 (받는 것 칸 대신).
  final Widget? progress;
  final bool enabled;
  final String? disabledLabel;
  final List<Color> colors;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final d = billing.offerProducts[id];
    final price = d?.price ?? '₩${fmtInt(Offers.krw[id] ?? 0)}';
    final can = enabled && d != null && !billing.purchasing;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
        ),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: border, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 좁은 폰(320)에서는 꼬리표를 남은 시간 옆으로 내려 이름 칸을 넓힌다
          // (D-200: 꼬리표 때문에 'Pack de logro' 가 한 낱말씩 쌓였다)
          LayoutBuilder(
            builder: (context, c) {
              final narrow = c.maxWidth < 300;
              final ribbon = tag == null
                  ? null
                  : TagRibbon(tag!, tone: tagTone, size: 13);
              final timerLine = timer == null
                  ? null
                  : FitLine.oneLine(
                      '[[timer]] $timer',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFFC0442C),
                      ),
                    );
              return Row(
                children: [
                  ArtImage(art, size: 46),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FitLine(
                          title,
                          maxLines: 2,
                          minScale: 0.75,
                          style: const TextStyle(
                            fontSize: 19,
                            color: Color(0xFF5A3A22),
                          ),
                        ),
                        if (narrow && ribbon != null)
                          Row(
                            children: [
                              if (timerLine != null)
                                Flexible(child: timerLine)
                              else
                                const Spacer(),
                              const SizedBox(width: 6),
                              ribbon,
                            ],
                          )
                        else
                          ?timerLine,
                      ],
                    ),
                  ),
                  if (!narrow) ?ribbon,
                ],
              );
            },
          ),
          if (progress != null) ...[const SizedBox(height: 10), progress!],
          if (items.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (var k = 0; k < items.length; k++) ...[
                  if (k > 0) const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      height: 66,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.9),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE8D2AE)),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ArtImage(items[k].$1, size: 32),
                          const SizedBox(height: 2),
                          FitLine(
                            items[k].$2,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFF5A3A22),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ],
          const SizedBox(height: 10),
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size(0, 46)),
              'button_green',
            ),
            onPressed: can ? () => billing.buyOffer(id) : null,
            child: FitLine(
              !enabled && disabledLabel != null
                  ? disabledLabel!
                  : billing.purchasing
                  ? tr('shop.connecting')
                  : price,
              style: const TextStyle(fontSize: 17),
            ),
          ),
          if (refundLine) const RefundLine(),
        ],
      ),
    );
  }
}

/// 결제 버튼 아래 청약철회 안내 한 줄 (D-196, 전자상거래법: 철회 제한을 결제하는 곳에 알린다).
class RefundLine extends StatelessWidget {
  const RefundLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 6),
    child: FitLine(
      tr('shop.refundShort'),
      textAlign: TextAlign.center,
      minScale: 0.6,
      style: const TextStyle(fontSize: 12, color: Color(0xFF8A7560)),
    ),
  );
}

/// 저금통 막대 (D-113): 둥근 홈 막대 그림 안에 파란 다이아 물이 차오르고, 가운데에 모은 수,
/// 깰 수 있는 자리에 눈금 + 아래 '450부터 깨기'.
class _PiggyBar extends StatelessWidget {
  const _PiggyBar({
    required this.value,
    required this.mark,
    required this.label,
  });
  final double value;
  final double mark;
  final String label;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      const h = 30.0, inset = 6.0;
      final w = c.maxWidth;
      final inner = w - inset * 2;
      final mx = inset + inner * mark;
      final ready = value >= mark;
      return SizedBox(
        height: h,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h,
              // 그림 테두리(9조각)는 이 높이에서 양 끝이 깨져 보여 코드로 그린다
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFFF3E4C8),
                  borderRadius: BorderRadius.circular(h / 2),
                  border: Border.all(color: const Color(0xFF5A3A22), width: 2),
                ),
              ),
            ),
            Positioned(
              left: inset,
              top: inset,
              height: h - inset * 2,
              width: max(h - inset * 2, inner * value.clamp(0.0, 1.0)),
              child: Opacity(
                opacity: value <= 0 ? 0 : 1,
                child: Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF9FE2FF), Color(0xFF3F9AD6)],
                    ),
                    borderRadius: BorderRadius.circular(h),
                  ),
                  alignment: Alignment.topCenter,
                  padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
                  child: Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.55),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: h,
              // 모은 수는 오른쪽 끝 (가운데 메달과 겹치지 않게)
              child: Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: 14),
                  child: IconText(
                    label,
                    maxLines: 1,
                    style: const TextStyle(
                      fontSize: 15,
                      color: Colors.white,
                      shadows: [
                        Shadow(color: Color(0xFF2F4F6B), blurRadius: 3),
                        Shadow(color: Color(0xFF2F4F6B), offset: Offset(0, 1)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            // 깰 수 있는 자리 (D-116): 막대 위에 걸친 작은 메달. 모이기 전엔 자물쇠, 모이면 체크
            Positioned(
              left: mx - 15,
              top: (h - 30) / 2,
              width: 30,
              height: 30,
              child: Container(
                alignment: Alignment.center,
                decoration:
                    Art.frame(ready ? 'event_step_gold' : 'event_step')
                        .available
                    ? BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage(
                            Art.frame(ready ? 'event_step_gold' : 'event_step')
                                .path,
                          ),
                          fit: BoxFit.contain,
                        ),
                      )
                    : BoxDecoration(
                        shape: BoxShape.circle,
                        color: ready
                            ? const Color(0xFFFFC83D)
                            : const Color(0xFFFFF6E2),
                        border: Border.all(
                          color: const Color(0xFF5A3A22),
                          width: 2,
                        ),
                      ),
                child: ArtImage(
                  ready ? Art.icon('check') : Art.icon('event_gold_lock'),
                  size: 16,
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// 패키지 그림: 큰 그림(frames/*_hero) → 아이콘 → 대체 아이콘 순서로 있는 것 (D-164).
ArtRef offerArt(String hero, String icon, String fallback) {
  if (Art.frame(hero).available) return Art.frame(hero);
  if (Art.icon(icon).available) return Art.icon(icon);
  return Art.icon(fallback);
}

/// 다이아 저금통 카드.
Widget piggyCard(
  BillingService billing,
  GameState game, {
  bool refundLine = false,
}) => OfferCard(
  refundLine: refundLine,
  billing: billing,
  id: Offers.piggy,
  art: offerArt('piggy_hero', 'piggy', 'dia_basket'),
  title: tr('piggy.title'),
  tag: tr('piggy.tag'),
  tagTone: TagTone.gold,
  progress: _PiggyBar(
    value: game.piggyGems / Piggy.cap,
    mark: Piggy.minBreak / Piggy.cap,
    label: '[[diamond]] ${fmtInt(game.piggyGems)} / ${fmtInt(Piggy.cap)}',
  ),
  enabled: game.piggyBreakable,
  disabledLabel: tr('piggy.locked', {'n': fmtInt(Piggy.minBreak)}),
  colors: const [Color(0xFFE4F4FF), Color(0xFFCDE8F8)],
  border: const Color(0xFF4AA3D8),
);

/// 에너지 묶음 카드 (하루 한 번).
Widget energyBundleCard(BillingService billing, {bool refundLine = false}) =>
    OfferCard(
      refundLine: refundLine,
      billing: billing,
      id: Offers.energy,
      art: offerArt('energy_hero', 'energy_bundle', 'energy_crate'),
      title: tr('energyBundle.title'),
      tag: tr('offer.daily'),
      items: [
        (Art.icon('energy'), '${EnergyBundle.energy}'),
        (Art.icon('diamond'), '${EnergyBundle.gems}'),
        (
          Art.icon(boostIcon(BoostKind.energy)),
          tr('shop.boostTime', {'n': EnergyBundle.boost.inMinutes}),
        ),
      ],
    );

/// 단계 묶음 카드 (24시간 한정).
Widget milestoneCard(
  BillingService billing,
  GameState game, {
  bool refundLine = false,
}) => OfferCard(
  refundLine: refundLine,
  billing: billing,
  id: Offers.milestone,
  art: offerArt('milestone_hero', 'milestone_gift', 'welcome_gift'),
  title: tr('msOffer.title'),
  timer: tr('msOffer.left', {'time': fmtDuration(game.milestoneLeft)}),
  tag: tr('offer.limited'),
  items: [
    (Art.icon('diamond'), '${MilestoneBundle.gems}'),
    (Art.icon('energy'), '${MilestoneBundle.energy}'),
    (Art.icon('coins_m'), fmt(game.milestoneCoins)),
    (
      Art.icon(boostIcon(BoostKind.coins)),
      tr('unit.hour', {'n': MilestoneBundle.boost.inMinutes ~/ 60}),
    ),
  ],
  colors: const [Color(0xFFFFF3C4), Color(0xFFFFE08A)],
  border: const Color(0xFFD9A21E),
);

/// 단계 묶음이 열린 이유 한 줄 ('새 구역 기념' · '레벨 20 기념').
String milestoneReason(String? key) {
  if (key == null) return '';
  if (key.startsWith('lv:')) {
    return tr('msOffer.level', {'n': key.substring(3)});
  }
  return tr('msOffer.area');
}

/// 단계 묶음이 열렸을 때 한 번 띄우는 창 (레벨 10 · 20 … · 새 구역).
Future<void> showMilestoneOffer(
  BuildContext context,
  BillingService billing,
  GameState game,
) {
  if (!game.milestoneActive) return Future.value();
  Analytics.instance.offerView(Offers.milestone, 'popup');
  return showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([billing, game]),
      builder: (ctx, _) => GameDialog(
        banner: 'gold',
        title: IconText(tr('msOffer.popTitle'), textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: game.milestoneActive
            ? milestoneCard(billing, game, refundLine: true)
            : IconText(tr('reward.purchase'), textAlign: TextAlign.center),
      ),
    ),
  );
}

/// 다이아 저금통 창 (정원 오른쪽 아래 칸에서 연다): 지금 쌓인 양 + 쌓이는 규칙 세 줄 (D-164).
Future<void> showPiggyOffer(
  BuildContext context,
  BillingService billing,
  GameState game, {
  bool rules = false,
}) {
  Analytics.instance.offerView(Offers.piggy, rules ? 'shop' : 'slot');
  const note = TextStyle(fontSize: 14, color: Color(0xFF6B5638));
  return showDialog<void>(
    context: context,
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([billing, game]),
      builder: (ctx, _) => GameDialog(
        title: IconText(tr('piggy.title'), textAlign: TextAlign.center),
        onClose: () => Navigator.pop(ctx),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            piggyCard(billing, game, refundLine: true),
            // 쌓이는 규칙은 상점에서 카드를 눌렀을 때만 (구매 창에서는 카드만)
            if (rules) ...[
              const SizedBox(height: 10),
              IconText(
                tr('piggy.note', {'n': Piggy.perOrder}),
                textAlign: TextAlign.center,
                style: note,
              ),
              const SizedBox(height: 4),
              IconText(
                tr('piggy.locked', {'n': fmtInt(Piggy.minBreak)}),
                textAlign: TextAlign.center,
                style: note,
              ),
              const SizedBox(height: 4),
              IconText(
                tr('piggy.capNote', {'n': fmtInt(Piggy.cap)}),
                textAlign: TextAlign.center,
                style: note,
              ),
            ],
          ],
        ),
      ),
    ),
  );
}
