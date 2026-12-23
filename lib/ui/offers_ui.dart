import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/billing_service.dart';
import '../i18n/names.dart';
import 'cards_ui.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';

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
    this.note,
    this.enabled = true,
    this.disabledLabel,
    this.colors = const [Color(0xFFFFF1D6), Color(0xFFFFE0C2)],
    this.border = const Color(0xFFE0903D),
    this.refundLine = false,
    this.card,
    this.owned = const {},
  });

  /// 상품 안의 정해진 사진 카드 (D-239, 확률 없음).
  final PhotoCard? card;
  final Map<String, int> owned;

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

  /// 막대 아래 한 줄 (저금통이 어떻게 차는지, D-325).
  final String? note;
  final bool enabled;
  final String? disabledLabel;
  final List<Color> colors;
  final Color border;

  @override
  Widget build(BuildContext context) {
    final d = billing.offerProducts[id];
    final price = storePriceLabel(d?.price, '₩${fmtInt(Offers.krw[id] ?? 0)}');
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
          if (note != null) ...[
            const SizedBox(height: 4),
            IconText(
              note!,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 14, color: Color(0xFF2F4F6B)),
            ),
          ],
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
          if (card != null) ...[
            const SizedBox(height: 8),
            PackCardLine(card: card!, owned: owned),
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

/// 저금통 막대 (D-113, D-202): 모은 수는 막대 위 오른쪽, 막대 안엔 파란 다이아 물만.
/// 깰 수 있는 자리는 막대를 가로지르는 눈금 + 그 아래 작은 자물쇠(모이면 체크).
/// 손잡이처럼 보이던 메달과 숫자를 가리던 문제를 없앴다.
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
      const h = 22.0, inset = 4.0, top = 22.0, icon = 16.0;
      final w = c.maxWidth;
      final inner = w - inset * 2;
      final mx = inset + inner * mark;
      final ready = value >= mark;
      return SizedBox(
        height: top + h + icon + 2,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: top - 2,
              child: Align(
                alignment: Alignment.centerRight,
                child: IconText(
                  label,
                  maxLines: 1,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF2F4F6B),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: top,
              height: h,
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
              top: top + inset,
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
                ),
              ),
            ),
            // 깰 수 있는 자리: 막대를 가로지르는 눈금
            Positioned(
              left: mx - 1.5,
              top: top - 3,
              width: 3,
              height: h + 6,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: const Color(0xFF5A3A22),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Positioned(
              left: mx - icon / 2,
              top: top + h + 2,
              width: icon,
              height: icon,
              child: ArtImage(
                ready ? Art.icon('check') : Art.icon('event_gold_lock'),
                size: icon,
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
  note: refundLine ? null : tr('piggy.note', {'n': Piggy.perOrder}),
  enabled: game.piggyBreakable,
  disabledLabel: tr('piggy.locked', {'n': fmtInt(Piggy.minBreak)}),
  colors: const [Color(0xFFE4F4FF), Color(0xFFCDE8F8)],
  border: const Color(0xFF4AA3D8),
);

/// 에너지 묶음 카드 (하루 한 번).
Widget energyBundleCard(
  BillingService billing,
  GameState game, {
  bool refundLine = false,
}) => OfferCard(
  refundLine: refundLine,
  billing: billing,
  id: Offers.energy,
  card: PhotoCards.energy(game.dayKey),
  owned: game.cards,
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
  card: PhotoCards.milestone(game.milestoneKey ?? ''),
  owned: game.cards,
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

/// 단계 묶음이 열렸을 때 한 번 띄우는 창 (레벨 10 · 20 … · 새 구역): 큰 알림 틀 (D-276).
Future<void> showMilestoneOffer(
  BuildContext context,
  BillingService billing,
  GameState game,
) {
  if (!game.milestoneActive) return Future.value();
  Analytics.instance.offerView(Offers.milestone, 'popup');
  return showDialog<void>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([billing, game]),
      builder: (ctx, _) {
        if (!game.milestoneActive) {
          return GameDialog(
            title: IconText(
              tr('msOffer.popTitle'),
              textAlign: TextAlign.center,
            ),
            onClose: () => Navigator.pop(ctx),
            content: IconText(
              tr('reward.purchase'),
              textAlign: TextAlign.center,
            ),
          );
        }
        final id = Offers.milestone;
        final d = billing.offerProducts[id];
        final price = storePriceLabel(
          d?.price,
          '₩${fmtInt(Offers.krw[id] ?? 0)}',
        );
        final card = PhotoCards.milestone(game.milestoneKey ?? '');
        return RichDialog(
          band: RichBand.image(
            'assets/art/events/milestone_banner.webp',
            fallback: RichBand.art(
              ArtImage(
                offerArt('milestone_hero', 'milestone_gift', 'welcome_gift'),
                size: 120,
              ),
              const [Color(0xFFFFF3C4), Color(0xFFFFD9A8)],
            ),
          ),
          tag: milestoneReason(game.milestoneKey),
          title: tr('msOffer.title'),
          subtitle:
              '[[timer]] ${tr('msOffer.left', {'time': fmtDuration(game.milestoneLeft)})}',
          subtitleRed: true,
          body: [
            const SizedBox(height: 10),
            RichTiles(perRow: 4, [
              RichTile(
                art: Art.icon('diamond'),
                value: '${MilestoneBundle.gems}',
                label: tr('party.gems'),
              ),
              RichTile(
                art: Art.icon('energy'),
                value: '${MilestoneBundle.energy}',
                label: tr('party.energy'),
              ),
              RichTile(
                art: Art.icon('coins_m'),
                value: fmt(game.milestoneCoins),
                label: tr('party.coins'),
              ),
              RichTile(
                art: Art.icon(boostIcon(BoostKind.coins)),
                value: tr('unit.hour', {
                  'n': MilestoneBundle.boost.inMinutes ~/ 60,
                }),
                label: tr('party.coinBoost'),
              ),
            ]),
            const SizedBox(height: 8),
            PackCardLine(card: card, owned: game.cards),
          ],
          cta: billing.purchasing ? tr('shop.connecting') : tr('offer.getNow'),
          ctaSub: billing.purchasing ? null : price,
          onCta: d != null && !billing.purchasing
              ? () => billing.buyOffer(id)
              : null,
          footer: const RefundLine(),
          later: tr('notifyAsk.later'),
        );
      },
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
    barrierColor: const Color(0xAA1E1A14),
    builder: (ctx) => ListenableBuilder(
      listenable: Listenable.merge([billing, game]),
      builder: (ctx, _) {
        final id = Offers.piggy;
        final d = billing.offerProducts[id];
        final price = storePriceLabel(
          d?.price,
          '₩${fmtInt(Offers.krw[id] ?? 0)}',
        );
        final can = game.piggyBreakable;
        return RichDialog(
          band: RichBand.art(
            ArtImage(offerArt('piggy_hero', 'piggy', 'dia_basket'), size: 130),
            const [Color(0xFFE4F4FF), Color(0xFFBFE3FA)],
          ),
          tag: tr('piggy.tag'),
          tagColor: const Color(0xFFD9A21E),
          title: tr('piggy.title'),
          body: [
            const SizedBox(height: 8),
            _PiggyBar(
              value: game.piggyGems / Piggy.cap,
              mark: Piggy.minBreak / Piggy.cap,
              label:
                  '[[diamond]] ${fmtInt(game.piggyGems)} / ${fmtInt(Piggy.cap)}',
            ),
            const SizedBox(height: 6),
            IconText(
              tr('piggy.note', {'n': Piggy.perOrder}),
              textAlign: TextAlign.center,
              style: note,
            ),
            // 쌓이는 규칙 전부는 상점에서 카드를 눌렀을 때만
            if (rules) ...[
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
          cta: !can
              ? tr('piggy.locked', {'n': fmtInt(Piggy.minBreak)})
              : billing.purchasing
              ? tr('shop.connecting')
              : tr('piggy.breakNow'),
          ctaSub: can && !billing.purchasing ? price : null,
          onCta: can && d != null && !billing.purchasing
              ? () => billing.buyOffer(id)
              : null,
          footer: const RefundLine(),
          later: tr('notifyAsk.later'),
        );
      },
    ),
  );
}
