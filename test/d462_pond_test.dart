// 첫 정원 뒤 연못 앞부분 (D-462): 레벨 3 에 바로 꾸미고, 앞 두 개만 싸고, 다 꾸미는 별과 다른 값은 그대로.
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  int sum(int Function(int) f) =>
      [for (var i = 0; i < Garden.slotsPerArea; i++) f(i)]
          .reduce((a, b) => a + b);

  test('연못 값: 앞 두 개는 싸고 합계는 그대로, 뒤로 갈수록 오른다', () {
    final cost = [for (var i = 0; i < 8; i++) Garden.decorCost(1, i)];
    expect(cost[0], lessThan(Garden.decorBase(1, 0) * 0.6));
    expect(cost[1], lessThan(Garden.decorBase(1, 1) * 0.8));
    for (var i = 1; i < 8; i++) {
      expect(cost[i], greaterThanOrEqualTo(cost[i - 1]));
    }
    expect(
      sum((i) => Garden.decorCost(1, i)),
      closeTo(sum((i) => Garden.decorBase(1, i)), 2),
    );
  });

  test('다른 정원의 값은 그대로', () {
    for (final a in [0, 2, 3, 4, 5]) {
      for (var i = 0; i < 8; i++) {
        expect(Garden.decorCost(a, i), Garden.decorBase(a, i));
      }
    }
  });

  test('앞마당을 끝낸 레벨 3 이면 연못을 바로 꾸밀 수 있다', () {
    final g = GameState()
      ..tutorial = 99
      ..level = 3
      ..currentArea = 1
      ..areaBest = 1
      ..stars = Garden.decorCost(1, 0);
    expect(g.areaLocked, isFalse);
    expect(g.canPlace(0), isTrue);
  });
}
