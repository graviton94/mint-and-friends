import 'dart:math';

import 'config.dart';
import 'tuning.dart';

/// 화단 (D-414): 다 꾸민 정원의 장식 둘레에 별로 꽃을 심는다. 보기 좋으라고 하는 일이라 수입에는 영향이 없다.
/// 한 장식을 세 번 키우면 금빛 화단. 재단장해도 남고, 그 자리에 장식을 다시 놓으면 함께 보인다.
class FlowerBeds {
  static const int maxStage = 3;

  /// 정원 하나를 모두 금빛으로 만드는 걸음 수.
  static const int perArea = Garden.slotsPerArea * maxStage;

  /// 처음 하는 사람이 앞 정원에 별을 써 버리지 않게, 이만큼 지난 뒤에 열린다 (재단장했으면 바로).
  static const int openAt = 3;

  static const List<int> _weight = [1, 2, 4];

  /// [stage] 단계에서 다음 단계로 키우는 별: 그 정원을 꾸민 별의 [Tuning.bedShare] 를 스물네 걸음에 나눈다.
  static int cost(int area, int stage) => max(
    1,
    (Garden.areaStars(area) *
            Tuning.bedShare *
            _weight[stage] /
            (Garden.slotsPerArea * _weight.fold(0, (a, b) => a + b)))
        .round(),
  );
}
