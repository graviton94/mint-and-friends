import 'dart:math';

import '../i18n/l10n.dart';
import 'config.dart';
import 'format.dart';
import 'photo_cards.dart';
import 'tuning.dart';

/// 상점이 알려 준 현지 값으로 '따로 사면 얼마'를 적는다 (D-350).
/// 원화 환산이 아니라 그 나라에서 실제로 파는 다이아 100개 값 · 패스 값이 기준이다.
class Money {
  const Money({this.gem = 19, this.pass = 5900, this.sample = '₩1,900'});

  /// [price] = 스토어 글자('$1.49' · 'Rp 29.000'), [raw] = 같은 값의 숫자. 값이 이상하면 null.
  static Money? from({
    required String price,
    required double raw,
    double? pass,
  }) {
    if (raw <= 0 || !_num.hasMatch(price)) return null;
    final gem = raw / Gems.packs.first.gems;
    // 구독의 첫 단계가 무료 체험이면 0 으로 온다 → 우리 값의 비율로
    final p = pass != null && pass > 0
        ? pass
        : raw * 5900 / Gems.packs.first.krw;
    return Money(gem: gem, pass: p, sample: price);
  }

  final double gem;
  final double pass;
  final String sample;
  static final _num = RegExp(r"\d(?:[\d.,'\s\u00a0\u202f\u2019]*\d)?");

  double of(DealLine l) =>
      l.passDays > 0 ? pass * l.passDays / 30 : gem * l.gems;

  /// 스토어가 쓴 모양 그대로 (기호 자리 · 쉼표 · 소수점). 끝자리는 버린다: 실제보다 크게 적지 않는다.
  String label(double v) {
    final m = _num.firstMatch(sample)!;
    final s = m[0]!;
    final digits = s.replaceAll(RegExp(r'\D'), '');
    final raw = gem * Gems.packs.first.gems;
    final dec = max(0, (log(int.parse(digits) / raw) / ln10).round());
    final point = dec > 0 && s.length > dec ? s[s.length - dec - 1] : '';
    final group =
        s
            .split('')
            .where((c) => c != point && int.tryParse(c) == null)
            .firstOrNull ??
        (point == ',' ? '.' : ',');
    var n = (v * pow(10, dec) + 1e-6).floor();
    // 큰 단위 화폐는 끝자리를 0 으로 (₩1,376 → ₩1,370)
    if (dec == 0 && raw >= 1000) n = n ~/ 10 * 10;
    final whole = '${n ~/ pow(10, dec)}'.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (x) => '${x[1]}$group',
    );
    final tail = dec > 0
        ? '$point${(n % pow(10, dec).toInt()).toString().padLeft(dec, '0')}'
        : '';
    return sample.replaceRange(m.start, m.end, '$whole$tail');
  }
}

/// 묶음 상품의 '따로 살 때' 값: 게임 안에서 실제로 파는 값으로만 더한다.
/// 한정 의상은 옷 가게의 옷 한 벌 값으로, 팔지 않는 사진 카드는 덤으로 적는다 (D-350).
class DealLine {
  const DealLine(
    this.icon,
    this.label,
    this.gems, {
    this.passDays = 0,
    this.card,
  });
  DealLine.card(PhotoCard this.card)
    : icon = 'album',
      label = tr('deal.card.${card.grade.name}'),
      gems = 0,
      passDays = 0;
  final String icon;
  final String label;

  /// 다이아로 살 때 값.
  final int gems;

  /// 정원 패스 날수 (다이아가 아니라 한 달 값을 날수로 나눈다).
  final int passDays;
  final PhotoCard? card;
  bool get gift => gems == 0 && passDays == 0;
}

class Deal {
  static int energy(int n) =>
      (n * Tuning.refillBase / Gems.refillEnergy).round();
  static int boost(BoostKind k, Duration d) =>
      (d.inMinutes / Boosts.perGems[k]!.inMinutes * Boosts.gemCost[k]!).round();

  /// 내림: 실제보다 크게 적지 않는다.
  static int pct(num price, num worth) =>
      worth <= price ? 0 : (100 - 100 * price / worth).floor();
  static double total(List<DealLine> l, Money m) =>
      l.fold(0, (a, e) => a + m.of(e));

  static List<DealLine> get starter => [
    DealLine(
      'garden_pass',
      tr('starter.passShort', {'d': Starter.pass.inDays}),
      0,
      passDays: Starter.pass.inDays,
    ),
    DealLine(
      'diamond',
      '${tr('party.gems')} ${fmtInt(Starter.gems)}',
      Starter.gems,
    ),
    DealLine(
      'energy_crate',
      '${tr('party.energy')} ${Starter.energy}',
      energy(Starter.energy),
    ),
    DealLine(
      'boost_bundle',
      tr('starter.boostShort', {
        'h': Starter.boosts.values.fold(0, (a, b) => a + b.inMinutes) ~/ 60,
      }),
      Starter.boosts.entries.fold(0, (a, e) => a + boost(e.key, e.value)),
    ),
    DealLine('outfit', tr('starter.outfitShort'), Outfits.gems),
    DealLine('season_fx', tr('starter.effectShort'), Gems.effectGems),
    DealLine.card(PhotoCards.starter),
  ];
  static List<DealLine> milestone(String coins, String key) => [
    DealLine(
      'diamond',
      '${tr('party.gems')} ${MilestoneBundle.gems}',
      MilestoneBundle.gems,
    ),
    DealLine(
      'energy',
      '${tr('party.energy')} ${MilestoneBundle.energy}',
      energy(MilestoneBundle.energy),
    ),
    DealLine('coins_m', '${tr('party.coins')} $coins', Gems.coinPacks.last.$1),
    DealLine(
      'boost',
      '${tr('party.coinBoost')} ${tr('unit.hour', {'n': MilestoneBundle.boost.inMinutes ~/ 60})}',
      boost(BoostKind.coins, MilestoneBundle.boost),
    ),
    DealLine.card(PhotoCards.milestone(key)),
  ];
  static List<DealLine> energyBundle(String day) => [
    DealLine(
      'energy',
      '${tr('party.energy')} ${EnergyBundle.energy}',
      energy(EnergyBundle.energy),
    ),
    DealLine(
      'diamond',
      '${tr('party.gems')} ${EnergyBundle.gems}',
      EnergyBundle.gems,
    ),
    DealLine(
      'energy_jar',
      '${tr('boost.energy')} ${tr('shop.boostTime', {'n': EnergyBundle.boost.inMinutes})}',
      boost(BoostKind.energy, EnergyBundle.boost),
    ),
    DealLine.card(PhotoCards.energy(day)),
  ];
}
