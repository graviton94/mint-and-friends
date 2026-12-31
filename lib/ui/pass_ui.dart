import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_pass.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import '../services/billing_service.dart';
import 'bundle_ui.dart';
import 'cards_ui.dart';
import 'event_ui.dart' show claimAllEvent, rewardShow;
import 'offers_ui.dart' show RefundLine;
import 'reveal_ui.dart';
import 'theme.dart';
import 'widgets/deal_ui.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';

const _ink = Color(0xFF5A3B1E), _soft = Color(0xFF8A6A4A);

/// 이벤트 그림 위에 한정 의상을 입은 친구 (패스 탭 · 산 직후 창이 함께 쓴다).
/// [tag] = 왼쪽 위에 딱지가 있는 창: 귀를 가리지 않게 조금 낮고 작게.
Widget eventScene(EventDef def, {bool tag = false}) => Stack(
  fit: StackFit.expand,
  children: [
    RichBand.image(
      def.banner,
      fallback: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFE08A), Color(0xFFFFF6DC)],
          ),
        ),
      ),
    ),
    if (Art.eventStar(def).available)
      LayoutBuilder(
        builder: (_, c) => Align(
          alignment: tag
              ? const Alignment(-0.62, 0.85)
              : const Alignment(-0.82, 0.1),
          child: ArtImage(
            Art.eventStar(def),
            size: c.maxHeight * (tag ? 0.72 : 0.74),
          ),
        ),
      ),
  ],
);

/// 금빛 칸 [from] ~ [to] 를 종류별로 합친 것: 다이아 · 에너지 · 부스트 · 코인.
List<(ArtRef, String)> passGoods(GameState g, EventDef def, int from, int to) {
  final sum = <RewardKind, int>{};
  var boosts = 0;
  for (var i = from; i < to && i < EventPass.steps; i++) {
    final r = EventPass.premium[i];
    switch (r.kind) {
      case RewardKind.gems || RewardKind.energy || RewardKind.coins:
        sum[r.kind] = (sum[r.kind] ?? 0) + g.rewardAmount(r);
      case RewardKind.boostCoins ||
          RewardKind.boostEnergy ||
          RewardKind.boostLucky:
        boosts++;
      default:
        break;
    }
  }
  return [
    if (sum[RewardKind.gems] case final n?) (Art.icon('diamond'), fmtInt(n)),
    if (sum[RewardKind.energy] case final n?) (Art.icon('energy'), fmtInt(n)),
    if (boosts > 0) (Art.icon('boost'), '×$boosts'),
    if (sum[RewardKind.coins] case final n?)
      (Art.icon('coins_m'), fmt(n.toDouble())),
  ];
}

/// 그림 + 수량 한 줄.
class _Chips extends StatelessWidget {
  const _Chips(this.items, {this.size = 24});
  final List<(ArtRef, String)> items;
  final double size;

  @override
  Widget build(BuildContext context) => FittedBox(
    fit: BoxFit.scaleDown,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (i, (art, n)) in items.indexed) ...[
          if (i > 0) const SizedBox(width: 10),
          ArtImage(art, size: size),
          const SizedBox(width: 3),
          Text(
            n,
            style: TextStyle(fontSize: size * 0.68, color: _ink),
          ),
        ],
      ],
    ),
  );
}

/// 머리 딱지가 달린 종이.
class _Box extends StatelessWidget {
  const _Box({required this.label, required this.child, this.hot = false});
  final String label;
  final Widget child;
  final bool hot;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
    decoration: BoxDecoration(
      gradient: hot
          ? const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFFFF7D6), Color(0xFFFFE9A6)],
            )
          : null,
      color: hot ? null : Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(
        color: hot ? const Color(0xFFE0A93A) : const Color(0xFFE9D9B4),
        width: hot ? 2 : 1.5,
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FitLine.oneLine(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            color: hot ? const Color(0xFFC2371F) : _ink,
          ),
        ),
        const SizedBox(height: 7),
        child,
      ],
    ),
  );
}

/// 앞으로 받을 큰 선물 세 가지: 10칸 카드 · 20칸 카드 · 20칸 한정 의상.
class _Later extends StatelessWidget {
  const _Later({required this.game, required this.def});
  final GameState game;
  final EventDef def;

  @override
  Widget build(BuildContext context) {
    final finale = rewardShow(game, def, EventPass.premium.last, true);
    Widget one(int at, Widget Function(double w) pic, {VoidCallback? onTap}) =>
        Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Column(
              children: [
                SizedBox(
                  height: 88,
                  child: LayoutBuilder(
                    builder: (_, b) =>
                        Center(child: pic(b.maxWidth.clamp(0, 72))),
                  ),
                ),
                const SizedBox(height: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE9D3A0),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: FitLine.oneLine(
                    tr('event.cardStep', {'n': at}),
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.15,
                      color: Color(0xFF6B4A1E),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
    return Row(
      children: [
        for (final (at, card) in PhotoCards.passCards(def))
          if (at > 0) ...[
            one(
              at,
              (w) => PhotoCardView(card: card, width: w),
              onTap: () => showCardDetail(
                context,
                card,
                game.cards[card.key] ?? 1,
                game.cards,
              ),
            ),
            const SizedBox(width: 8),
          ],
        one(EventPass.steps, (_) => ArtImage(finale.$1, size: 86)),
      ],
    );
  }
}

/// 패스 사기 (D-465): 그림 → 사면 바로 받는 것 → 하루 한 칸씩 받는 것 → 모두 합치면 → 값.
class PassShop extends StatelessWidget {
  const PassShop({
    super.key,
    required this.billing,
    required this.game,
    required this.def,
  });
  final BillingService billing;
  final GameState game;
  final EventDef def;

  @override
  Widget build(BuildContext context) {
    final sku = billing.eventPassSku(withGarden: game.passActive);
    final duo = sku == Offers.eventPassDuo;
    final now = PhotoCards.passCards(def).where((c) => c.$1 == 0).firstOrNull;
    final past = passGoods(game, def, 0, game.eventStep);
    return RoundFrame(
      radius: 18,
      width: 2.5,
      line: const Color(0xFFD9A21E),
      child: ColoredBox(
        color: const Color(0xFFFFFBEF),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 132,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  eventScene(def),
                  const PaperFade(from: 0.48),
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 0,
                    child: FitLine.oneLine(
                      tr('event.passTitle'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 24, color: _ink),
                    ),
                  ),
                  if (duo)
                    Positioned(
                      right: 10,
                      top: 10,
                      child: TagRibbon(
                        tr('deal.withGarden'),
                        tone: TagTone.red,
                        size: 14,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SizedBox(height: 7),
                  _Box(
                    hot: true,
                    label: tr('pass.nowTitle'),
                    child: Row(
                      children: [
                        if (now != null) ...[
                          PhotoCardView(card: now.$2, width: 76),
                          const SizedBox(width: 12),
                        ],
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              FitLine(
                                past.isEmpty
                                    ? tr('pass.nowNone')
                                    : tr('pass.nowSteps', {
                                        'n': game.eventStep,
                                      }),
                                maxLines: 2,
                                minScale: 0.9,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 14.5,
                                  height: 1.25,
                                  color: _ink,
                                ),
                              ),
                              if (past.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                _Chips(past.take(2).toList(), size: 28),
                                if (past.length > 2) ...[
                                  const SizedBox(height: 4),
                                  _Chips(past.skip(2).toList(), size: 28),
                                ],
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Box(
                    label: tr('pass.laterTitle'),
                    child: Column(
                      children: [
                        _Later(game: game, def: def),
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Divider(height: 1, color: Color(0xFFEADBB8)),
                        ),
                        FitLine.oneLine(
                          tr('pass.allTitle', {'n': EventPass.steps}),
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 13.5, color: _soft),
                        ),
                        const SizedBox(height: 4),
                        _Chips(passGoods(game, def, 0, EventPass.steps)),
                      ],
                    ),
                  ),
                  // 정원 패스를 쓰면 얼마인지: 누르면 정원 패스 창
                  if (!game.passActive &&
                      billing.offerProducts.containsKey(Offers.eventPassDuo))
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        sfx(Sfx.tap);
                        Analytics.instance.log('notice_view', {
                          'id': 'gpass_event',
                        });
                        showBundle(context, billing, game, passBundle);
                      },
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(0, 9, 0, 3),
                        child: FitLine.oneLine(
                          '[[garden_pass]] ${tr('event.passDuo', {'price': billing.offerPrice(Offers.eventPassDuo)})} ›',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14.5,
                            color: Palette.primary,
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
  }
}

/// 패스 탭 아래에 붙박은 값 버튼 (D-465): 작은 폰에서도 늘 보인다.
class PassBuyBar extends StatelessWidget {
  const PassBuyBar({super.key, required this.billing, required this.game});
  final BillingService billing;
  final GameState game;

  @override
  Widget build(BuildContext context) {
    final sku = billing.eventPassSku(withGarden: game.passActive);
    final duo = sku == Offers.eventPassDuo;
    final d = billing.offerProducts[sku];
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 0, 14, 0),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          if (duo)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    tr('deal.regular'),
                    style: const TextStyle(fontSize: 14, color: _soft),
                  ),
                  const SizedBox(width: 8),
                  StrikePrice(billing.offerPrice(Offers.eventPass)),
                ],
              ),
            ),
          FilledButton(
            style: framedButton(
              FilledButton.styleFrom(minimumSize: const Size(0, 54)),
              'button_green',
            ),
            onPressed: d == null || billing.purchasing
                ? null
                : () => billing.buyOffer(sku),
            child: IconText(
              billing.purchasing
                  ? tr('shop.connecting')
                  : '${tr('offer.getNow')} ${billing.offerPrice(sku)}',
              style: const TextStyle(fontSize: 20),
            ),
          ),
          const SizedBox(height: 4),
          FitLine.oneLine(
            tr('event.passOnce'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: _soft),
          ),
          const RefundLine(),
        ],
      ),
    );
  }
}

/// 이벤트 패스를 산 직후 (D-465): 열렸다는 창 → 카드 뒤집기 → 지나온 칸의 금빛 보상 모두 받기.
/// 다른 패스 할인은 여기서 권하지 않는다 (패스 탭과 다음에 켤 때).
Future<void> showEventPassOpened(
  BuildContext context,
  GameState game,
  EventDef def,
) async {
  final now = PhotoCards.passCards(def).where((c) => c.$1 == 0).firstOrNull;
  final past = passGoods(game, def, 0, game.eventStep);
  sfx(Sfx.area);
  await popDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xCC1E1A14),
    builder: (ctx) => RichDialog(
      band: eventScene(def, tag: true),
      bandRatio: 1.75,
      party: true,
      closable: false,
      tag: tr('reward.purchase'),
      tagColor: const Color(0xFF3F9A4E),
      title: tr('pass.opened'),
      body: [
        const SizedBox(height: 10),
        _Box(
          hot: true,
          label: tr('pass.gotTitle'),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (now != null) PhotoCardView(card: now.$2, width: 70),
              if (past.isNotEmpty) ...[
                const SizedBox(width: 12),
                Flexible(
                  child: Column(
                    children: [
                      _Chips(past.take(2).toList(), size: 28),
                      if (past.length > 2) ...[
                        const SizedBox(height: 6),
                        _Chips(past.skip(2).toList(), size: 28),
                      ],
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        _Box(
          label: tr('pass.laterTitle'),
          child: _Later(game: game, def: def),
        ),
      ],
      cta: tr('trip.take'),
      onCta: () => Navigator.pop(ctx),
    ),
  );
  if (!context.mounted) return;
  if (now != null) {
    await showCardOpening(
      context,
      now.$2,
      count: game.cards[now.$2.key] ?? 1,
      owned: game.cards,
      source: tr('event.passTitle'),
    );
  }
  if (context.mounted && game.eventClaimable > 0) claimAllEvent(context, game);
}

/// 정원 패스를 산 직후 (D-465): 오늘부터 켜지는 혜택을 그대로 보여 준다.
Future<void> showGardenPassOpened(BuildContext context, {String? note}) {
  sfx(Sfx.area);
  return popDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierColor: const Color(0xCC1E1A14),
    builder: (ctx) => RichDialog(
      band: RichBand.image(
        'assets/art/events/garden_pass_banner.webp',
        fallback: RichBand.art(
          ArtImage(Art.icon('garden_pass'), size: 130),
          const [Color(0xFFE6F7D9), Color(0xFFFFF1B8)],
        ),
      ),
      party: true,
      closable: false,
      tag: tr('reward.purchase'),
      tagColor: const Color(0xFF3F9A4E),
      title: tr('pass.gardenOpened'),
      subtitle: note,
      body: [const SizedBox(height: 10), PerkPaper(passPerks)],
      cta: tr('levelUp.ok'),
      onCta: () => Navigator.pop(ctx),
    ),
  );
}
