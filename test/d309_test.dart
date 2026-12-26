import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';

/// D-309 여행 간 친구는 정원 · 부탁에서 빠지고, 들고 있던 부탁은 다른 친구에게 넘어간다.
void main() {
  var now = DateTime(2026, 12, 21, 10);
  GameState make([int seed = 3]) {
    final g = GameState(random: Random(seed), clock: () => now)
      ..renewCount = 2
      ..coins = 1e15;
    g.friends.addAll(['dubu', 'kwak', 'nabi']);
    return g;
  }

  setUp(() => now = DateTime(2026, 12, 21, 10));

  test('보낼 때 들고 있던 부탁은 집에 있는 다른 친구에게', () {
    // 누구에게 갈지는 무작위라 여러 번 (처음부터 있는 민트도 집에 있다)
    for (var seed = 1; seed <= 20; seed++) {
      final g = make(seed);
      g.orders = [Order(900, 'dubu', Chain.flower, 3, 2)];
      expect(g.sendTrip(0, 'dubu', g.tripDests.first.id), isTrue);
      expect(g.orders.single.id, 900);
      expect(g.orders.single.stars, 2);
      expect(g.orders.single.friendId, isNot('dubu'));
      expect(['bori', 'kwak', 'nabi'], contains(g.orders.single.friendId));
    }
  });

  test('여행 중 · 보상 기다리는 동안은 부탁하지 않고, 받은 뒤 다시 부탁한다', () {
    final g = make();
    g.orders = [];
    g.sendTrip(0, 'dubu', g.tripDests.first.id);
    expect(g.tripOut('dubu'), isTrue);
    expect(g.tripReadySlot('dubu'), isNull);
    for (var i = 0; i < 20; i++) {
      now = now.add(const Duration(minutes: 1));
      g.fillOrdersForTest();
    }
    expect(g.orders.any((o) => o.friendId == 'dubu'), isFalse);
    now = now.add(Trips.length);
    expect(g.tripOut('dubu'), isFalse);
    expect(g.tripReadySlot('dubu'), 0);
    g.fillOrdersForTest();
    expect(g.orders.any((o) => o.friendId == 'dubu'), isFalse);
    expect(g.claimTrip(0), isNotNull);
    expect(g.tripReadySlot('dubu'), isNull);
    expect(g.tripsOut, isEmpty);
  });

  test('예전 세이브: 여행 중인 친구가 든 부탁은 채울 때 넘어간다', () {
    final g = make();
    g.sendTrip(0, 'dubu', g.tripDests.first.id);
    g.orders = [Order(901, 'dubu', Chain.flower, 3, 1)];
    g.fillOrdersForTest();
    final o = g.orders.firstWhere((o) => o.id == 901);
    expect(o.friendId, isNot('dubu'));
  });

  test('모두 여행 중이면 부탁은 그대로 두고 새 부탁은 없다', () {
    final g = make()..friends.retainWhere((f) => f == 'dubu');
    g.orders = [Order(902, 'dubu', Chain.flower, 3, 1)];
    g.sendTrip(0, 'dubu', g.tripDests.first.id);
    g.fillOrdersForTest();
    expect(g.orders.map((o) => o.id), [902]);
  });
}
