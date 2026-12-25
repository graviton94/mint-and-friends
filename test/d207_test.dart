import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-207: 부탁은 반짝 아이템을 아껴 쓰고, 반짝으로 전달하면 보너스. 부탁 사이 쉬는 시간.
void main() {
  late DateTime now;
  GameState make() {
    final g = GameState(random: Random(3), clock: () => now)..tutorial = 99;
    for (var i = 0; i < g.board.length; i++) {
      g.board[i] = null;
    }
    return g;
  }

  setUp(() => now = DateTime(2026, 12, 10, 12));

  List<int> free(GameState g) => [
    for (final c in g.unlockedCells.toList()..sort())
      if (g.board[c] == null) c,
  ];

  void want(GameState g, Chain c, int lv) {
    final f = g.orders.isEmpty ? g.friends.first : g.orders.first.friendId;
    if (g.orders.isEmpty) g.orders.add(Order(9999, f, c, lv, 2));
    g.orders[0] = Order(9999, f, c, lv, 2);
  }

  test('보통 아이템이 있으면 반짝은 남겨 둔다', () {
    final g = make();
    final [a, b, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4, special: 2);
    g.board[b] = Item(902, Chain.flower, 4);
    want(g, Chain.flower, 4);
    expect(g.deliver(0), isTrue);
    expect(g.board[a]?.special, 2);
    expect(g.board[b], isNull);
  });

  test('무지개로 전달하면 별 두 배', () {
    final g = make();
    final [a, b, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4);
    g.board[b] = Item(902, Chain.flower, 4, special: 2);
    want(g, Chain.flower, 4);
    final s0 = g.stars;
    g.deliver(0);
    final plain = g.stars - s0;
    want(g, Chain.flower, 4);
    final s1 = g.stars;
    g.deliver(0);
    expect(g.stars - s1, greaterThanOrEqualTo(plain * 2));
  });

  test('선물로 전달하면 선물 보상이 따로 들어온다', () async {
    final g = make();
    final [a, ...] = free(g);
    g.board[a] = Item(901, Chain.snack, 4, special: 1);
    want(g, Chain.snack, 4);
    final got = <GameEvent>[];
    final sub = g.events.listen(got.add);
    g.deliver(0);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(
      got.whereType<SpecialMergeEvent>().any((e) => e.reward != null),
      isTrue,
    );
  });

  test('부탁은 친구별 60초 쉬고, 한꺼번에 켜지지 않는다 (D-211)', () {
    final g = make();
    final [a, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4);
    g.friends.addAll([for (final f in Friends.all.take(4)) f.id]);
    g.orders.clear();
    now = now.add(GameState.orderStagger);
    g.fillOrdersForTest();
    // 한 번에 하나씩: 조금 뒤에 다음 친구
    expect(g.orders.length, 1);
    now = now.add(GameState.orderStagger);
    g.fillOrdersForTest();
    expect(g.orders.length, 2);
    // 한 친구의 부탁을 들어주면 그 친구만 60초 쉰다
    want(g, Chain.flower, 4);
    final who = g.orders.first.friendId;
    g.deliver(0);
    for (var t = 0; t < 50; t += 6) {
      now = now.add(GameState.orderStagger);
      g.fillOrdersForTest();
      expect(g.orders.any((o) => o.friendId == who), isFalse);
    }
    now = now.add(GameState.orderRest);
    for (var t = 0; t < 6; t++) {
      now = now.add(GameState.orderStagger);
      g.fillOrdersForTest();
    }
    expect(g.orders.length, greaterThanOrEqualTo(2));
  });

  test('부탁이 하나도 없어도 쉬는 시간이 지나야 새 부탁이 온다', () {
    final g = make();
    g.areaBest = 2; // 첫 앞마당 · 연못은 쉬는 시간이 짧다 (D-315 · D-323)
    final [a, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4);
    g.orders
      ..clear()
      ..add(Order(9999, g.friends.first, Chain.flower, 4, 2));
    g.deliver(0);
    expect(g.orders, isEmpty);
    expect(g.ordersDoneToday, isFalse); // 쉬는 중이지 '오늘 끝'이 아니다
    now = now.add(const Duration(seconds: 30));
    g.fillOrdersForTest();
    expect(g.orders, isEmpty);
    now = now.add(GameState.orderGap);
    g.fillOrdersForTest();
    expect(g.orders, isNotEmpty);
  });

  test('첫날 부탁 별 상한 뒤에는 코인만, 부탁은 남는다 (D-208)', () {
    final g = make();
    g.stats[Stat.daysPlayed] = 1;
    g.stats[Stat.orderStars] = OrderQuota.firstDayStars;
    expect(g.firstDayStarsDone, isTrue);
    final [a, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4);
    want(g, Chain.flower, 4);
    expect(g.orderGivesStars(g.orders.first), isFalse);
    final s0 = g.stars;
    expect(g.deliver(0), isTrue);
    expect(g.stars, s0);
    // 둘째 날부터는 상한 없음
    g.stats[Stat.daysPlayed] = 2;
    expect(g.firstDayStarsDone, isFalse);
  });

  test('부탁 쉬는 시간은 앞마당에서 연못까지 천천히 길어진다 (D-323)', () {
    final g = make();
    final n = Garden.areaAt(0).decor.length;
    expect(g.inFirstYard, isTrue);
    expect(g.restNow, GameState.firstYardRest);
    g.placed.addAll([for (var i = 0; i < n; i++) i]);
    // 랜드마크를 세울 때까지는 첫 정원의 짧은 쉬는 시간 (D-394)
    expect(g.restNow, GameState.firstYardRest);
    g.landmarks[0] = 1;
    expect(g.restNow, const Duration(seconds: 15));
    g.placed.clear();
    g.currentArea = g.areaBest = 1;
    expect(g.restNow, const Duration(seconds: 30));
    g.currentArea = g.areaBest = 2;
    expect(g.restNow, GameState.orderRest);
  });
}
