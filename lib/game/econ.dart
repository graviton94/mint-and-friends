// 긴 경제의 기준값 (D-431). 설계와 1년 시뮬레이션: docs/plan/economy_v2.md
//
// 원칙
// - 재단장하면 사라지는 강화(반짝 · 쉬는 동안 수입 · 에너지 회복)는 그 레벨의 하루 수입에 비례한 값.
// - 재단장해도 남고 만렙이 있는 강화(랜드마크 · 친구 · 고급 디자인 · 여행)는 정해진 값:
//   회차가 오를수록 더 멀리 올릴 수 있다.
import 'dart:math';

import 'tuning.dart';

class Econ {
  /// 저장의 경제 버전 (D-431 에서 3 → 4, D-443 에서 4 → 5).
  static const int version = 5;

  /// 정원마다 처음 닿을 무렵의 하루 수입 (정해진 값들의 기준).
  static const List<double> firstDay = [
    1e7,
    5e7,
    5e8,
    1e9,
    7e9,
    5e10,
    5e12,
    5e13,
    7e14,
    1e16,
    1e17,
    5e17,
  ];

  /// [step] 번째 정원의 기준 수입. 열두 정원 뒤로는 하나마다 ×5.
  static double firstDayOf(num step) {
    final i = max(0, step.floor());
    return i < firstDay.length
        ? firstDay[i]
        : firstDay.last * pow(5, i - firstDay.length + 1);
  }

  /// 플레이어 레벨 → 그 무렵의 하루 수입 (사이는 로그로 곧게).
  static const List<(int, double)> _day = [
    (3, 2e4),
    (6, 9e4),
    (10, 1.4e6),
    (13, 1.2e7),
    (16, 8e7),
    (19, 3e8),
    (22, 1e9),
    (25, 3.5e9),
    (28, 9e9),
    (31, 2e10),
    (34, 7e10),
    (37, 2.5e11),
    (40, 1.2e12),
    (43, 7e12),
    (46, 2.5e13),
    (49, 1.2e14),
    (52, 7e14),
    (55, 3e15),
    (58, 2e16),
    (62, 1.5e17),
    (67, 2.5e18),
    (72, 1e20),
    (77, 1.6e21),
    (82, 2.4e22),
    (87, 2e23),
    (92, 5e24),
    (97, 1e26),
    (107, 2e27),
    (117, 1e29),
    (130, 3e29),
    (150, 1e30),
  ];
  static double dayIncome(double level) {
    if (level <= _day.first.$1) return _day.first.$2;
    for (var i = 1; i < _day.length; i++) {
      final (b, vb) = _day[i];
      if (level > b) continue;
      final (a, va) = _day[i - 1];
      final t = (level - a) / (b - a);
      return exp(log(va) * (1 - t) + log(vb) * t);
    }
    return _day.last.$2;
  }

  /// 재단장하면 사라지는 강화의 값: 하루 수입의 이만큼.
  static double sparkShare = 0.02;
  static double restShare = 0.02;
  static double energyShare = 0.04;

  /// 표보다 잘 버는 사람에게는 그만큼 비싸게 (D-443, 사용자: 레벨 제한이 있는 강화가 너무 싸다).
  /// 같은 레벨이라도 오래 키운 사람 · 회차가 높은 사람은 표의 몇 배씩 번다. 표만 보면 그 사람에게는 공짜였다.
  /// 이번 회차에 번 코인으로 하루 수입을 어림한다: 회차 중간까지 번 것의 약 3분의 1이 그날 번 것이고,
  /// 회차가 길어지면 날수의 절반으로 나눈다 (날수를 모르는 예전 저장은 열흘로 친다). 코인을 쓴다고 내려가지 않고, 새 회차는 다시 1배에서.
  /// 값이 1초마다 바뀌어 보이지 않게 √2 배 계단으로만 움직인다. 표보다 덜 버는 사람은 1배.
  static double pace(double runCoins, double level, int? days) {
    final day = runCoins / max(3, (days ?? 10) / 2);
    final k = day / (dayIncome(level) * Tuning.coinScale);
    if (k <= 1) return 1;
    return pow(2, (log(k) / ln2 * 2 + 1e-9).floor() / 2).toDouble();
  }

  /// 재단장할 때마다 코인 강화가 이만큼 비싸진다.
  static const double runPrice = 1.15;

  // ---- 재단장해도 남는 것 (정해진 값)
  // 처음 몇 단계는 쉽고, 만렙은 몇 달 걸린다 (사용자).
  // 단계마다 오르는 배율은 그 강화가 끝나는 날만 움직인다. 서로 겹치지 않게 벌려 두었다
  // (D-432, 식과 계수표: docs/plan/economy_model.md).
  static double landmarkCost(int step, int lv) =>
      firstDayOf(step) * 0.02 * pow(1.57, lv);

  /// 고급 디자인의 정원마다 기준 값: 첫 회차에 첫 정원, 재단장할 때마다 그다음 정원을 살 만큼 (사용자).
  /// 한 정원(여덟 개)이 그 회차에 버는 코인의 10분의 1쯤이다 (다른 강화에도 쓰고 남는 만큼).
  static const List<double> styleBase = [
    5e6,
    4e7,
    1e9,
    7e9,
    4e11,
    2e13,
    1e15,
    6e16,
    3e18,
    1.2e20,
    3e23,
    1e27,
  ];
  static double styleCost(int step, int slot) =>
      (step < styleBase.length
          ? styleBase[step]
          : styleBase.last * pow(30, step - styleBase.length + 1)) *
      (1 + slot / 2);

  /// 친구 순서 × 0.7 번째 정원의 수입 기준. 25단계까지는 완만하게.
  /// 처음 열 단계는 싸게 시작해 여섯 단계마다 열 배씩 제값에 가까워진다 (첫날에도 올릴 것이 있게).
  /// 끝 무렵에 오는 네 친구는 더 비싸다: 마지막 정원과 같은 때 모두 끝나지 않게 (D-432).
  static double friendCost(int order, int lv) =>
      firstDayOf(order * 0.7 + max(0, order - 11) * 1.1) *
      0.01 *
      pow(1.25, min(lv, 25)) *
      pow(2.1, max(0, lv - 25)) *
      pow(10, min(0, lv - 10) / 6);

  // ---- 친구 여행 강화
  static const int tripFastMax = 30, tripGiftMax = 50;
  static const Duration tripFastStep = Duration(minutes: 4);
  static double tripFastCost(int lv) => 4e7 * pow(4.4, lv);
  static double tripGiftCost(int lv) => 2e7 * pow(2.7, lv);

  /// 코인 · 별 · 에너지 · 경험치는 단계마다 +1%, 다이아는 +0.4% (끝에 +20%).
  /// 엽서는 늘지 않는다: 사진 카드가 한 주에 한 장이라 더 받아도 쓸 곳이 없다.
  static double tripGift(int lv) => 1 + 0.01 * lv;
  static double tripGems(int lv) => 0.004 * lv;

  // ---- 부탁 별 강화
  /// 처음에는 단계당 +0.3%, 스무 단계마다 0.1%p 씩 커져 101단계부터 +0.8% (D-443, 사용자: 처음에는 작게,
  /// 점점 크게. 대신 값은 계속 비싼 편). 앞 단계에 효과가 몰려 있으면 재단장할 때마다 거의 공짜로 받는다.
  static double orderStars(int lv) {
    var sum = 0.0;
    for (var i = 0; i < starSteps.length; i++) {
      final from = i * 20;
      if (lv <= from) break;
      sum +=
          starSteps[i] *
          (i == starSteps.length - 1 ? lv - from : min(20, lv - from));
    }
    return sum;
  }

  static const List<double> starSteps = [
    0.003,
    0.004,
    0.005,
    0.006,
    0.007,
    0.008,
  ];

  /// 1.4.0 (1132)까지의 효과. 그때 산 단계를 이번 회차 동안 지켜 주는 데만 쓴다 (D-443).
  static double orderStarsBefore(int lv) =>
      0.015 * min(lv, 30) + 0.004 * max(0, lv - 30);

  // ---- 재단장 조건: 이번 회차에 직전 회차의 몇 배를 벌어야 하나
  /// 6회차 60배에서 회차마다 5배씩 줄어 15회차부터 16배.
  /// 고정 배수는 낮으면 회차가 나흘로 짧아지고, 높으면 끝에서 석 달을 막았다 (시뮬).
  static const int gateFrom = 6;
  static double runGate(int run) =>
      run < gateFrom ? 0 : max(16, 60 - 5.0 * (run - gateFrom));

  /// 직전 회차가 이보다 길었으면 이 날수만큼 번 것으로 친다 (D-432).
  static const int runGateDays = 18;
}
