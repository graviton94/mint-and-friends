import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-214: 끌기 놓기 신호를 잃어도 자동 합치기가 영영 멈추지 않는다.
void main() {
  test('든 칸은 holdMax 가 지나면 풀린다', () {
    var now = DateTime(2026, 12, 10, 12);
    final g = GameState(random: Random(1), clock: () => now);
    g.holdCell = 5;
    expect(g.holdCell, 5);
    now = now.add(const Duration(seconds: 10));
    expect(g.holdCell, 5);
    now = now.add(GameState.holdMax);
    expect(g.holdCell, isNull);
    g.holdCell = 3;
    expect(g.holdCell, 3);
    g.holdCell = null;
    expect(g.holdCell, isNull);
  });
}
