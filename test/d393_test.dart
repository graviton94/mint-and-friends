// 랜드마크는 장식을 다 놓은 구역부터 (D-393): 빈 랜드마크 자리가 남았는데 '완성'이라고 뜨지 않게.
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  GameState at(int area, int best, int placed) => GameState()
    ..level = 30
    ..currentArea = area
    ..areaBest = best
    ..stars = 100000
    ..placed = {for (var i = 0; i < placed; i++) i};

  test('꾸미는 중인 구역에는 세우기 자리가 없고, 다 놓으면 생긴다', () {
    for (final best in [1, 5]) {
      final g = at(1, best, Garden.slotsPerArea - 1);
      expect(g.landmarkOpen(1), isFalse, reason: '가장 먼 구역 $best');
      expect(g.canBuildLandmark(1), isFalse);
      expect(g.landmarkOpen(0), isTrue, reason: '지나온 구역은 그대로');
      g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
      expect(g.landmarkOpen(1), isTrue);
      expect(g.buildLandmark(1), isTrue);
    }
  });

  test('이미 세운 랜드마크는 재단장 뒤 꾸미는 중에도 키울 수 있다', () {
    final g = at(1, 5, 0)..landmarks[1] = 4;
    expect(g.landmarkOpen(1), isTrue);
  });
}
