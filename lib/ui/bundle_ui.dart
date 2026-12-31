import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/deal.dart';
import '../game/event_pass.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../game/photo_cards.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/billing_service.dart';
import 'offers_ui.dart';
import 'widgets/deal_ui.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';

/// 묶음 상품 하나를 보여 주는 데 필요한 것 전부. 창과 상점 카드가 같은 값을 쓴다 (D-350).
class Bundle {
  const Bundle({
    required this.title,
    required this.reason,
    required this.lines,
    required this.art,
    required this.colors,
    required this.border,
    required this.price,
    required this.now,
    required this.money,
    required this.onBuy,
    required this.owned,
    this.banner,
    this.star,
    this.combo = false,
    this.scene,
    this.props = const [],
    this.left,
    this.progress,
    this.note,
    this.locked,
    this.done,
    this.perks,
  });
  final String title;

  /// 왜 지금 이 상품인지 한 줄 ('계정당 딱 한 번!' · '레벨 20 달성 기념').
  final String reason;
  final List<DealLine> lines;
  final ArtRef art;
  final List<Color> colors;
  final Color border;

  /// 파는 값: 스토어 글자 · 숫자, 따로 살 때 값의 기준.
  final String price;
  final double now;
  final Money? money;
  final VoidCallback? onBuy;
  final Map<String, int> owned;
  final String? banner;

  /// 배너 앞에 서는 친구 (한정 의상 차림).
  final ArtRef? star;

  /// 두 패스 콤보 할인 (D-402): [reason] 을 두근거리는 큰 딱지로.
  final bool combo;

  /// 배너가 없는 상품: 정원 배경 이름과 창에만 놓는 소품.
  final String? scene;
  final List<BandProp> props;
  final Duration Function()? left;
  final Widget? progress;
  final String? note;

  /// 아직 살 수 없는 까닭 (저금통이 덜 찼을 때).
  final String? locked;

  /// 물건 대신 혜택을 적는 상품 (정원 패스): 영수증 자리에 같은 종이로.
  final Widget? perks;

  /// 창을 열어 둔 사이 샀거나 끝났을 때 보일 말.
  final String? done;

  /// 위 그림 띠. [card] = 상점 카드 (왼쪽에 이름이 얹히므로 그림은 오른쪽에).
  Widget band({bool card = false}) => banner != null
      ? Stack(
          fit: StackFit.expand,
          children: [
            RichBand.image(
              banner!,
              fallback: RichBand.art(ArtImage(art, size: 130), colors),
            ),
            if (star?.available ?? false)
              LayoutBuilder(
                builder: (_, c) => Align(
                  alignment: card
                      ? const Alignment(0.94, 0.9)
                      // 배너 그림은 왼쪽이 비어 있다
                      : const Alignment(-0.82, 0.9),
                  child: ArtImage(star!, size: c.maxHeight * 0.76),
                ),
              ),
          ],
        )
      : RichBand.scene(
          bg: scene ?? 'yard',
          colors: colors,
          hero: card
              ? BandProp(art, 0.94, 0.8, 0.5)
              : BandProp(art, 0.9, 0.63, 0.5),
          props: card ? const [] : props,
        );

  String get cta => locked ?? '${tr('offer.getNow')} $price';

  /// 시간판 → 저금통 막대 → 영수증 → 한 줄 안내. 창과 카드가 똑같다.
  List<Widget> get body => [
    if (left != null) ...[TimeBoard(left!), const SizedBox(height: 10)],
    if (progress != null) ...[progress!, const SizedBox(height: 8)],
    if (perks != null)
      perks!
    else if (locked == null)
      Receipt(lines: lines, price: now, money: money, owned: owned),
    if (note != null) ...[
      if (locked == null) const SizedBox(height: 8),
      for (final line in note!.split('\n'))
        IconText(
          line,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Color(0xFF6B5638)),
        ),
    ],
  ];
}

/// 새싹 정원 패키지.
Bundle starterBundle(BillingService b, GameState g) => Bundle(
  title: tr('starter.title'),
  reason: tr('deal.once'),
  lines: Deal.starter,
  banner: 'assets/art/events/starter_banner.webp',
  art: Art.icon('welcome_gift'),
  colors: const [Color(0xFFE6F7D9), Color(0xFFFFF1B8)],
  border: const Color(0xFF7DB85C),
  left: g.starterOfferActive ? () => g.starterOfferLeft : null,
  price: storePriceLabel(b.starter?.price, '₩${fmtInt(Starter.krw)}'),
  now: b.starter?.rawPrice ?? Starter.krw.toDouble(),
  money: b.money,
  owned: g.cards,
  onBuy: b.starter == null || b.purchasing ? null : b.buyStarter,
  done: g.starterBought ? tr('starter.thanks') : null,
);

Bundle _offer(
  BillingService b,
  GameState g,
  String id, {
  required String title,
  required String reason,
  required List<DealLine> lines,
  required ArtRef art,
  required List<Color> colors,
  required Color border,
  String? banner,
  String? scene,
  List<BandProp> props = const [],
  Duration Function()? left,
  Widget? progress,
  String? note,
  String? locked,
  String? done,
}) {
  final d = b.offerProducts[id];
  return Bundle(
    title: title,
    reason: reason,
    lines: lines,
    banner: banner,
    scene: scene,
    props: props,
    art: art,
    colors: colors,
    border: border,
    left: left,
    progress: progress,
    note: note,
    locked: locked,
    done: done,
    price: storePriceLabel(d?.price, '₩${fmtInt(Offers.krw[id]!)}'),
    now: d?.rawPrice ?? Offers.krw[id]!.toDouble(),
    money: b.money,
    owned: g.cards,
    onBuy: d == null || b.purchasing || locked != null
        ? null
        : () => b.buyOffer(id),
  );
}

/// 성장 기념 묶음 (24시간 한정).
Bundle milestoneBundle(BillingService b, GameState g) => _offer(
  b,
  g,
  Offers.milestone,
  title: tr('msOffer.title'),
  reason: milestoneReason(g.milestoneKey),
  lines: Deal.milestone(fmt(g.milestoneCoins), g.milestoneKey ?? ''),
  banner: 'assets/art/events/milestone_banner.webp',
  art: offerArt('milestone_hero', 'milestone_gift', 'welcome_gift'),
  colors: const [Color(0xFFFFF3C4), Color(0xFFFFD9A8)],
  border: const Color(0xFFD9A21E),
  left: () => g.milestoneLeft,
  done: g.milestoneActive ? null : tr('reward.purchase'),
);

/// 다이아 저금통. [rules] = 상점 카드를 눌러 연 창: 쌓이는 규칙까지 적는다 (D-164).
Bundle piggyBundle(BillingService b, GameState g, {bool rules = false}) {
  final can = g.piggyBreakable;
  final now =
      b.offerProducts[Offers.piggy]?.rawPrice ??
      Offers.krw[Offers.piggy]!.toDouble();
  final m = b.money ?? const Money();
  final full = tr('deal.piggyFull', {'n': Deal.pct(now, m.gem * Piggy.cap)});
  return _offer(
    b,
    g,
    Offers.piggy,
    title: tr('piggy.title'),
    reason: can ? tr('deal.breakNow') : full,
    lines: [
      DealLine(
        'diamond',
        '${tr('party.gems')} ${fmtInt(g.piggyGems)}',
        g.piggyGems,
      ),
    ],
    art: offerArt('piggy_hero', 'piggy', 'dia_basket'),
    scene: 'greenhouse',
    props: [
      BandProp(Art.icon('dia_4'), 0.42, 0.27, 0.62),
      BandProp(Art.frame('orn_pots'), 0.36, 0.1, 0.72),
      BandProp(Art.frame('orn_bush'), 0.46, 0.94, 0.78),
    ],
    colors: const [Color(0xFFE4F4FF), Color(0xFFBFE3FA)],
    border: const Color(0xFF4AA3D8),
    progress: PiggyBar(game: g),
    note: [
      if (!can || rules) tr('piggy.note', {'n': Piggy.perOrder}),
      if (can && g.piggyGems < Piggy.cap) full,
      if (rules) tr('piggy.capNote', {'n': fmtInt(Piggy.cap)}),
    ].join('\n').nullIfEmpty,
    locked: can ? null : tr('piggy.locked', {'n': fmtInt(Piggy.minBreak)}),
  );
}

extension on String {
  String? get nullIfEmpty => isEmpty ? null : this;
}

/// 에너지 충전 묶음 (하루 한 번).
Bundle energyBundle(BillingService b, GameState g) => _offer(
  b,
  g,
  Offers.energy,
  title: tr('energyBundle.title'),
  reason: tr('offer.daily'),
  lines: Deal.energyBundle(g.dayKey),
  art: offerArt('energy_hero', 'energy_bundle', 'energy_crate'),
  scene: 'orchard',
  colors: const [Color(0xFFFFF0D0), Color(0xFFFFD08A)],
  border: const Color(0xFFE0903A),
);

/// 정원 패스 혜택 여섯 줄 (알림 창 · 상점 카드 · 끝 알림이 함께 쓴다).
/// 먼저 느끼는 차례: 광고 → 매일 다이아 → 에너지 → 보관 칸 → 경험치. 하루 별 부탁은 둘째 주부터
/// 한도(42~49번)를 다 쓰는 사람이 드물어(가볍게 하면 14~17번) 맨 뒤에 둔다.
List<(String, String)> get passPerks => [
  ('no_ads', tr('notice.gpNoAds')),
  ('diamond', tr('pass.gems', {'n': OrderQuota.passDailyGems})),
  ('energy', tr('pass.energy', {'n': OrderQuota.passEnergyCap})),
  ('storage', tr('pass.vault', {'n': GameConfig.passVault.length})),
  ('lamp', tr('pass.lamp')),
  ('xp', tr('pass.xp', {'p': OrderQuota.passXpPct})),
  ('star', tr('pass.quota', {'n': OrderQuota.passShown})),
];

/// 정원 패스 (한 달 구독, D-357): 다른 상품과 같은 그림 띠 → 종이 → 값 버튼.
Bundle passBundle(BillingService b, GameState g) => Bundle(
  title: tr('pass.notice.title'),
  reason: tr('notice.gpSub'),
  lines: const [],
  banner: 'assets/art/events/garden_pass_banner.webp',
  art: Art.icon('garden_pass'),
  colors: const [Color(0xFFE6F7D9), Color(0xFFFFF1B8)],
  border: const Color(0xFF5FA83A),
  perks: PerkPaper(
    [
      ...passPerks,
      // 이벤트가 열려 있고 이벤트 패스가 없으면: 함께 쓰면 싸진다 (D-402)
      if (g.currentEvent != null &&
          !g.hasEventPass &&
          b.offerProducts.containsKey(Offers.eventPassDuo))
        (
          'event_pass',
          tr('pass.perkEvent', {
            'n': Deal.pct(
              b.offerRaw(Offers.eventPassDuo),
              b.offerRaw(Offers.eventPass),
            ),
          }),
        ),
    ],
    value: (
      tr('pass.value.hero1'),
      tr('pass.value.month', {'month': fmtInt(PassValue.monthTotal)}),
      tr('pass.card.badgeTop'),
      tr('pass.card.badgeBig', {'x': PassValue.timesPack}),
    ),
  ),
  price: tr('shop.subscribe', {
    'price': storePriceLabel(b.product?.price, '₩${fmtInt(5900)}'),
  }),
  now: b.product?.rawPrice ?? 5900,
  money: b.money,
  owned: g.cards,
  onBuy: b.product == null || b.purchasing ? null : b.buyRemoveAds,
  done: b.adFree ? tr('shop.active') : null,
);

/// 정원 패스 30일 (D-402): 이벤트 패스를 제값에 산 사람에게 한 번. 자동 결제가 없다.
Bundle passMonthBundle(BillingService b, GameState g) {
  final now = b.offerRaw(Offers.passMonth);
  return Bundle(
    title: tr('passMonth.title'),
    reason: tr('deal.withEvent'),
    combo: true,
    lines: const [],
    banner: 'assets/art/events/garden_pass_banner.webp',
    art: Art.icon('garden_pass'),
    colors: const [Color(0xFFE6F7D9), Color(0xFFFFF1B8)],
    border: const Color(0xFF5FA83A),
    perks: PerkPaper(
      passPerks,
      was: (
        storePriceLabel(b.product?.price, '₩${fmtInt(5900)}'),
        Deal.pct(now, b.product?.rawPrice ?? 5900),
      ),
    ),
    left: () => g.passDealLeft,
    note: tr('passMonth.note'),
    price: b.offerPrice(Offers.passMonth),
    now: now,
    money: b.money,
    owned: g.cards,
    onBuy: b.offerProducts[Offers.passMonth] == null || b.purchasing
        ? null
        : () => b.buyOffer(Offers.passMonth),
    done: g.passMonthOffer ? null : tr('reward.purchase'),
  );
}

/// 정원 패스를 쓰는 동안의 이벤트 패스 (D-402).
Bundle eventDuoBundle(BillingService b, GameState g, EventDef def) {
  int sum(Set<RewardKind> k) => EventPass.premium
      .where((r) => k.contains(r.kind))
      .fold(0, (a, r) => a + r.amount);
  final card = PhotoCards.eventPass(def);
  final now = b.offerRaw(Offers.eventPassDuo);
  return Bundle(
    title: tr('event.passTitle'),
    reason: tr('deal.withGarden'),
    combo: true,
    lines: const [],
    banner: def.banner,
    star: Art.eventStar(def),
    art: Art.icon('outfit'),
    colors: const [Color(0xFFFFF3C4), Color(0xFFFFE08A)],
    border: const Color(0xFFD9A21E),
    perks: PerkPaper(
      [
        ('outfit', tr('event.outfit.${def.id}')),
        ('diamond', '${tr('party.gems')} ${sum({RewardKind.gems})}'),
        ('energy', '${tr('party.energy')} ${sum({RewardKind.energy})}'),
        (
          'boost',
          tr('starter.boostShort', {
            'h':
                sum({
                  RewardKind.boostCoins,
                  RewardKind.boostEnergy,
                  RewardKind.boostLucky,
                }) ~/
                60,
          }),
        ),
        (
          'album',
          PhotoCards.passCards(def).length > 1
              ? tr('event.passCards', {'n': PhotoCards.passCards(def).length})
              : tr('notice.passCard', {
                  'g': tr('card.grade.${card.grade.name}'),
                }),
        ),
      ],
      was: (
        b.offerPrice(Offers.eventPass),
        Deal.pct(now, b.offerRaw(Offers.eventPass)),
      ),
    ),
    left: () => g.passDealLeft,
    note: tr('event.passOnce'),
    price: b.offerPrice(Offers.eventPassDuo),
    now: now,
    money: b.money,
    owned: g.cards,
    onBuy: b.offerProducts[Offers.eventPassDuo] == null || b.purchasing
        ? null
        : () => b.buyOffer(Offers.eventPassDuo),
    done: g.eventPassDuoOffer ? null : tr('reward.purchase'),
  );
}

/// 두 패스 가운데 하나를 산 바로 뒤: 다른 하나를 2,000원쯤 싸게 (D-402). 권할 것이 없으면 아무 일도 없다.
Future<void> showPassDeal(
  BuildContext context,
  BillingService b,
  GameState g, {
  String from = 'after_buy',
}) {
  final def = g.currentEvent;
  if (g.passMonthOffer && b.offerProducts[Offers.passMonth] != null) {
    Analytics.instance.offerView(Offers.passMonth, from);
    return showBundle(context, b, g, passMonthBundle);
  }
  if (def != null &&
      g.eventPassDuoOffer &&
      b.offerProducts[Offers.eventPassDuo] != null) {
    Analytics.instance.offerView(Offers.eventPassDuo, from);
    return showBundle(context, b, g, (b, g) => eventDuoBundle(b, g, def));
  }
  return Future.value();
}

/// 묶음 창: 큰 그림 → 이름 → 시간판 → 영수증 → 버튼.
/// [tag] = 그림 위 빨간 딱지 (비우면 [Bundle.reason]).
Future<void> showBundle(
  BuildContext context,
  BillingService b,
  GameState g,
  Bundle Function(BillingService, GameState) of, {
  String? tag,
}) => popDialog<void>(
  context: context,
  barrierColor: const Color(0xAA1E1A14),
  builder: (ctx) => ListenableBuilder(
    listenable: Listenable.merge([b, g]),
    builder: (ctx, _) {
      final d = of(b, g);
      if (d.done != null) {
        return GameDialog(
          title: IconText(d.title, textAlign: TextAlign.center),
          onClose: () => Navigator.pop(ctx),
          content: IconText(d.done!, textAlign: TextAlign.center),
        );
      }
      return RichDialog(
        band: d.band(),
        tag: d.combo ? null : tag ?? d.reason,
        front: d.combo ? ComboTag(d.reason) : null,
        title: d.title,
        body: [const SizedBox(height: 10), ...d.body],
        cta: b.purchasing ? tr('shop.connecting') : d.cta,
        onCta: d.onBuy,
        footer: const RefundLine(),
        later: tr('notifyAsk.later'),
      );
    },
  ),
);

/// 새싹 정원 패키지 창 (첫 구역 완성 직후 · 에너지가 떨어졌을 때 한 번 더).
/// [ending] = 곧 끝난다는 알림으로 뜰 때.
Future<void> showStarterOffer(
  BuildContext context,
  BillingService billing,
  GameState game, {
  bool ending = false,
}) {
  Analytics.instance.starterView(game, ending ? 'ending' : 'popup');
  return showBundle(
    context,
    billing,
    game,
    starterBundle,
    tag: ending ? tr('offer.endsSoon') : null,
  );
}

/// 성장 기념 묶음 창.
Future<void> showMilestoneOffer(
  BuildContext context,
  BillingService billing,
  GameState game, {
  bool ending = false,
}) {
  if (!game.milestoneActive) return Future.value();
  Analytics.instance.offerView(Offers.milestone, ending ? 'ending' : 'popup');
  return showBundle(
    context,
    billing,
    game,
    milestoneBundle,
    tag: ending ? tr('offer.endsSoon') : null,
  );
}

/// 다이아 저금통 창 (정원 오른쪽 아래 칸 · 상점 카드에서 연다).
Future<void> showPiggyOffer(
  BuildContext context,
  BillingService billing,
  GameState game, {
  bool rules = false,
}) {
  Analytics.instance.offerView(Offers.piggy, rules ? 'shop' : 'slot');
  return showBundle(
    context,
    billing,
    game,
    (b, g) => piggyBundle(b, g, rules: rules),
  );
}

/// 창 그림 위의 콤보 할인 딱지: 다른 딱지보다 크고 두근거린다 (D-402).
class ComboTag extends StatelessWidget {
  const ComboTag(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 12, 54, 0),
      child: Align(
        alignment: Alignment.topLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: TagRibbon(text, size: 18),
        ),
      ),
    ),
  );
}

/// 상점 카드: 창과 같은 순서. 그림 띠 왼쪽에 이름을 얹어 키를 줄인다.
class BundleCard extends StatelessWidget {
  const BundleCard(
    this.d, {
    super.key,
    required this.billing,
    this.compact = false,
  });
  final Bundle d;
  final BillingService billing;

  /// 다른 창 안에 들어갈 때 (에너지 창): 그림 띠를 낮추고 청약철회 줄을 붙인다.
  final bool compact;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: d.border, width: 2.5),
    ),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBF0),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: compact ? 66 : 104,
          child: Stack(
            fit: StackFit.expand,
            // 그림과 덮개를 1px 넘치게 그리고 점 단위로 자른다 (아래 끝에 실선이 비치지 않게)
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(bottom: -1, child: d.band(card: true)),
              const Positioned.fill(
                bottom: -1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Color(0xF2FFFBF0),
                        Color(0xD9FFFBF0),
                        Color(0x00FFFBF0),
                      ],
                      stops: [0, 0.42, 0.66],
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 14,
                top: 0,
                bottom: 0,
                width: compact || d.combo ? 164 : 140,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine(
                      d.title,
                      maxLines: compact ? 1 : 2,
                      minScale: 0.7,
                      style: const TextStyle(
                        fontSize: 20,
                        height: 1.15,
                        color: Color(0xFF5A3B1E),
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (d.combo)
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: TagRibbon(d.reason, size: 14),
                      )
                    else
                      FitLine(
                        d.reason,
                        maxLines: 2,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.2,
                          color: Color(0xFFB02A1C),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...d.body,
              const SizedBox(height: 10),
              SizedBox(
                height: 50,
                child: FilledButton(
                  style: framedButton(
                    FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                    ),
                    'button_green',
                  ),
                  onPressed: d.onBuy,
                  child: FitLine.oneLine(
                    billing.purchasing ? tr('shop.connecting') : d.cta,
                    style: const TextStyle(fontSize: 20),
                  ),
                ),
              ),
              if (compact) const RefundLine(),
            ],
          ),
        ),
      ],
    ),
  );
}
