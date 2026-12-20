import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-296: 레벨업 보상은 최소 30분 수입 코인 + 다이아 max(3, 레벨/2).
void main() {
  test('코인은 예전 값과 30분 수입 중 큰 쪽', () {
    final g = GameState(random: Random(1));
    for (final lv in [2, 10, 30, 60]) {
      expect(
        g.levelUpCoinsAt(lv),
        max(Leveling.levelUpCoins(lv), g.incomePerHour * 0.5),
      );
      expect(g.levelUpCoinsAt(lv), greaterThanOrEqualTo(g.incomePerHour / 2));
    }
  });

  test('다이아는 최소 3, 레벨 2마다 1 (레벨당 0.5)', () {
    final g = GameState(random: Random(1));
    expect(g.levelUpGemsAt(2), 3);
    expect(g.levelUpGemsAt(7), 3);
    expect(g.levelUpGemsAt(8), 4);
    expect(g.levelUpGemsAt(31), 15);
    expect(g.levelUpGemsAt(60), 30);
  });
}
