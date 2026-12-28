import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(5), clock: () => now);
  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    Season.debug = 'winter';
  });
  tearDown(() => Season.debug = null);

  test('재단장에 필요한 구역은 회차마다 한 구역씩 멀어진다', () {
    expect(Renewal.needArea(1), 3);
    expect(Renewal.needArea(2), 4);
    expect(Renewal.needArea(3), 5);
    expect(Renewal.needArea(50), 12); // 열두 곳에서 멈춘다 (D-431)
    final g = make();
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins = Renewal.coinsForSeeds(50);
    g.currentArea = 2;
    expect(g.canRenew, isFalse);
    g.currentArea = 3;
    expect(g.canRenew, isTrue);
    g.renewCount = 2;
    expect(g.canRenew, isFalse);
    g.currentArea = 4;
    expect(g.canRenew, isTrue);
  });

  test('앞 회차에 완성한 구역은 장식 별 절반, 새 구역은 제값', () {
    final g = make();
    g.level = 40;
    g.currentArea = 3;
    final full = g.decorCost(7);
    g.renewCount = 2;
    g.areaBest = 4;
    expect(g.revisitArea, isTrue);
    expect(g.decorCost(7), (full * Renewal.revisitDecorCost).round());
    g.currentArea = 4;
    expect(g.revisitArea, isFalse);
  });
}
