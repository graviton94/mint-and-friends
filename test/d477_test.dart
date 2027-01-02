import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// 부탁을 한 단계 쉽게 · 한 단계 많이 (D-477).
void main() {
  late DateTime now;
  setUp(() => now = DateTime(2027, 1, 12, 12));

  GameState make(int seed, {int level = 25}) {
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

  Order put(GameState g, int steps, {Chain chain = Chain.flower}) {
    final lvl = g.spawnLevelOf(chain) + steps;
    final o = Order(
      9000 + steps,
      g.orders[0].friendId,
      chain,
      lvl,
      g.orderStarsFor(chain, lvl),
    );
    g.orders
      ..clear()
      ..add(o);
    return o;
  }

  test('더 많이! 는 한 단계 위로, 별이 늘 더 많고, 미리 보인 그대로 온다', () {
    final g = make(1);
    var o = put(g, 1);
    while (g.shiftedOrder(o, easy: false) != null) {
      final see = g.shiftedOrder(o, easy: false)!;
      final n = g.refreshOrder(0)!;
      expect((n.chain, n.level, n.stars), (see.chain, see.level, see.stars));
      expect(n.friendId, o.friendId);
      expect(g.orderSteps(n), g.orderSteps(o) + 1);
      expect(n.stars, greaterThan(o.stars));
      expect(g.orders[0], same(n), reason: '그 자리에 그대로');
      o = n;
    }
    // 기본 부탁의 한계(6)보다 한 단계 위까지
    expect(g.orderTopSteps, 6);
    expect(g.orderSteps(o), 7);
    final used = g.rerollsToday;
    expect(g.refreshOrder(0), isNull);
    expect(g.rerollsToday, used, reason: '못 바꾸면 횟수도 그대로');
  });

  test('더 쉽게! 는 한 단계 아래로, 바구니 바로 위에서 멈춘다', () {
    final g = make(2);
    var o = put(g, 4);
    for (var k = 3; k >= 1; k--) {
      final n = g.refreshOrder(0, easy: true)!;
      expect(g.orderSteps(n), k);
      expect(n.stars, lessThanOrEqualTo(o.stars));
      o = n;
    }
    expect(g.shiftedOrder(o, easy: true), isNull);
    expect(g.refreshOrder(0, easy: true), isNull);
    expect(g.easyRerollsToday, 3);
  });

  test('올렸다 내려도 별이 늘지 않는다', () {
    final g = make(3);
    final o = put(g, 3);
    g.refreshOrder(0);
    final back = g.refreshOrder(0, easy: true)!;
    expect(back.level, o.level);
    expect(back.stars, o.stars);
  });

  test('다른 친구가 같은 것을 부탁했으면 다른 종류로', () {
    final g = make(4);
    final o = put(g, 3);
    g.orders.add(Order(9100, 'dubu', Chain.flower, o.level + 1, 5));
    final n = g.refreshOrder(0)!;
    expect(n.chain, isNot(Chain.flower));
    expect(g.orderSteps(n), 4);
  });

  test('횟수는 둘이 따로, 하루 3번 무료와 광고도 따로, 저장된다', () {
    final g = make(5);
    for (var k = 0; k < OrderQuota.freeRerolls; k++) {
      put(g, 3);
      g.refreshOrder(0, easy: true);
    }
    expect(g.freeEasyLeft, 0);
    expect(g.freeRerollsLeft, OrderQuota.freeRerolls);
    expect(
      GameConfig.adDailyCap[AdKind.easy],
      GameConfig.adDailyCap[AdKind.refresh],
    );
    final h = GameState(random: Random(1), clock: () => now);
    expect(h.loadJson(g.toJson()), isTrue);
    expect(h.freeEasyLeft, 0);
    now = now.add(const Duration(days: 1));
    expect(h.freeEasyLeft, OrderQuota.freeRerolls);
  });

  test('줄 수 있는 부탁도 바꿀 수 있다 (맨 처음 몇 번은 그냥 전달)', () {
    final g = make(6);
    final o = put(g, 2);
    final cell = g.unlockedCells.first;
    g.board[cell] = Item(777, o.chain, o.level);
    expect(g.canDeliver(0), isTrue);
    expect(g.canRaise(0), isTrue);
    g.stats[Stat.orders] = 3;
    expect(g.canRaise(0), isFalse);
  });

  test('운영 설정으로 별 덤을 바꿀 수 있다', () {
    expect(Tuning.defaults['reroll_stars'], Tuning.rerollStars);
    expect(Tuning.rerollStars, inInclusiveRange(1.0, 1.3));
  });
}
