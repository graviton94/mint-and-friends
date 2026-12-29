// 긴 경제의 기준값 (D-431). 설계와 1년 시뮬레이션: docs/plan/economy_v2.md
//
// 원칙
// - 강화 값은 모두 정해진 값이다. 수입에 비례해 움직이지 않는다 (D-444). 유형마다 시작 값과 증가율이 다르다.
// - 재단장해도 남고 만렙이 있는 강화(랜드마크 · 친구 · 고급 디자인 · 여행)는 회차가 오를수록 더 멀리 올릴 수 있다.
// - 여기 배수와 강화 값은 서버에서 조절할 수 있다 (Tuning).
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

  /// 재단장할 때마다 코인 강화가 이만큼 비싸진다.
  static double get runPrice => Tuning.runPrice;

  // ---- 재단장해도 남는 것 (정해진 값)
  // 처음 몇 단계는 쉽고, 만렙은 몇 달 걸린다 (사용자).
  // 단계마다 오르는 배율은 그 강화가 끝나는 날만 움직인다. 서로 겹치지 않게 벌려 두었다
  // (D-432, 식과 계수표: docs/plan/economy_model.md).
  static double landmarkCost(int step, int lv) =>
      firstDayOf(step) * 0.02 * pow(1.57, lv) * Tuning.landmarkScale;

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
      (1 + slot / 2) *
      Tuning.styleScale;

  /// 친구 순서 × 0.7 번째 정원의 수입 기준. 25단계까지는 완만하게.
  /// 처음 열 단계는 싸게 시작해 여섯 단계마다 열 배씩 제값에 가까워진다 (첫날에도 올릴 것이 있게).
  /// 끝 무렵에 오는 네 친구는 더 비싸다: 마지막 정원과 같은 때 모두 끝나지 않게 (D-432).
  static double friendCost(int order, int lv) =>
      firstDayOf(order * 0.7 + max(0, order - 11) * 1.1) *
      0.01 *
      pow(1.25, min(lv, 25)) *
      pow(2.1, max(0, lv - 25)) *
      pow(10, min(0, lv - 10) / 6) *
      Tuning.friendScale;

  // ---- 친구 여행 강화
  static const int tripFastMax = 30, tripGiftMax = 50;
  static const Duration tripFastStep = Duration(minutes: 4);
  static double tripFastCost(int lv) => 4e7 * pow(4.4, lv) * Tuning.tripUpScale;
  static double tripGiftCost(int lv) => 2e7 * pow(2.7, lv) * Tuning.tripUpScale;

  /// 코인 · 별 · 에너지 · 경험치는 단계마다 +1%, 다이아는 +0.4% (끝에 +20%).
  /// 엽서는 늘지 않는다: 사진 카드가 한 주에 한 장이라 더 받아도 쓸 곳이 없다.
  static double tripGift(int lv) => 1 + 0.01 * lv;
  static double tripGems(int lv) => 0.004 * lv;

  // ---- 부탁 별 강화
  /// 처음에는 단계당 +0.3%, 스무 단계마다 0.1%p 씩 커져 101단계부터 +0.8% (D-443, 사용자: 처음에는 작게,
  /// 점점 크게. 대신 값은 계속 비싼 편). 앞 단계에 효과가 몰려 있으면 재단장할 때마다 거의 공짜로 받는다.
  static double orderStars(int lv) {
    var sum = 0.0;
    for (var i = 0; i <= 5; i++) {
      final n = lv - i * 20;
      if (n <= 0) break;
      sum += starStep(i) * (i == 5 ? n : min(20, n));
    }
    return sum;
  }

  /// [i] 번째 스무 단계의 단계당 효과.
  static double starStep(int i) =>
      Tuning.starStepFirst +
      (Tuning.starStepLast - Tuning.starStepFirst) * min(i, 5) / 5;

  /// 1.4.0 (1132)까지의 효과. 그때 산 단계를 이번 회차 동안 지켜 주는 데만 쓴다 (D-443).
  static double orderStarsBefore(int lv) =>
      0.015 * min(lv, 30) + 0.004 * max(0, lv - 30);

  // ---- 재단장 조건: 이번 회차에 직전 회차의 몇 배를 벌어야 하나
  /// 6회차 60배에서 회차마다 5배씩 줄어 15회차부터 16배.
  /// 고정 배수는 낮으면 회차가 나흘로 짧아지고, 높으면 끝에서 석 달을 막았다 (시뮬).
  static const int gateFrom = 6;
  static double runGate(int run) => run < gateFrom
      ? 0
      : max(16, 60 - 5.0 * (run - gateFrom)) * Tuning.runGateScale;

  /// 직전 회차가 이보다 길었으면 이 날수만큼 번 것으로 친다 (D-432).
  static const int runGateDays = 18;
}
