import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// 바꾼 부탁은 별이 더 많다 (D-409).
void main() {
  late DateTime now;
  setUp(() => now = DateTime(2026, 12, 26, 12));

  GameState make(int seed, {int level = 25, int tier = 0}) {
    final g = GameState(random: Random(seed), clock: () => now);
    g.setTutorial(99);
    g.level = level;
    g.friends.addAll(['bori', 'dubu', 'kwak', 'nabi']);
    g.stats[Stat.orders] = 300;
    g.stats[Stat.daysPlayed] = 9;
    g.highest[Chain.flower] = 12;
    g.highest[Chain.snack] = 12;
    now = now.add(const Duration(minutes: 1));
    g.tick(1);
    return g;
  }

  test('바꾸면 늘 별이 더 많고, 바로 오고, 다른 부탁이다', () {
    for (var seed = 1; seed <= 60; seed++) {
      final g = make(seed);
      for (var k = 0; k < 8; k++) {
        final n = g.orders.length;
        expect(n, greaterThan(0));
        final old = g.orders[0];
        final o = g.refreshOrder(0)!;
        expect(o.stars, greaterThan(old.stars), reason: '$seed $k');
        expect(o.cleanup, isFalse);
        expect((o.chain, o.level), isNot((old.chain, old.level)));
        // 간격(6초)을 기다리지 않고 그 자리에서
        expect(g.orders.length, n);
        expect(g.orders, contains(o));
      }
    }
  });

  test('별 적은 부탁을 바꾸면 보통 부탁이 온다', () {
    for (var seed = 1; seed <= 40; seed++) {
      final g = make(seed);
      final base = g.spawnLevelOf(Chain.flower);
      g.orders[0] = Order(
        9001,
        g.orders[0].friendId,
        Chain.flower,
        base + 1,
        g.orderStarsFor(Chain.flower, base + 1),
        cleanup: seed.isEven,
      );
      final o = g.refreshOrder(0)!;
      expect(o.level, greaterThan(g.spawnLevelOf(o.chain) + 2));
    }
  });

  test('아이템 값보다 별이 한도 넘게 쌓이지 않는다', () {
    final g = make(5);
    for (var k = 0; k < 30; k++) {
      final o = g.refreshOrder(0)!;
      if (o.big || o.level >= GameConfig.maxLevel - 2) continue;
      expect(
        o.stars,
        lessThanOrEqualTo(
          (g.orderStarsFor(o.chain, o.level) * GameState.rerollTop).ceil(),
        ),
      );
    }
  });

  test('운영 설정으로 배율을 바꿀 수 있다', () {
    expect(Tuning.defaults['reroll_stars'], Tuning.rerollStars);
    expect(Tuning.rerollStars, inInclusiveRange(1.2, 1.5));
  });
}
