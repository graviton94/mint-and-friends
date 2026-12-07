import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  test('일괄 강화 수는 실제로 한 번에 사지는 수와 같다 (D-163)', () {
    for (final t in UpgradeType.values) {
      for (final tier in [0, 3, 8]) {
        final g = GameState(random: Random(1));
        g.level = 60;
        g.tutorial = 99;
        g.upgrades[UpgradeType.basketTier] = tier;
        g.coins = 1e12;
        final want = g.affordableUpgrades(t);
        final got = g.buyUpgradeMax(t);
        if (g.bulkUpgradable(t))
          expect(got, want, reason: '${t.name} tier $tier');
      }
    }
  });
}
