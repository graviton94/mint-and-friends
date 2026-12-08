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

  test('전달 뒤 빈자리는 쉬는 시간이 지나야 찬다 (부탁이 남아 있을 때)', () {
    final g = make();
    final [a, ...] = free(g);
    g.board[a] = Item(901, Chain.flower, 4);
    g.friends.addAll([for (final f in Friends.all.take(4)) f.id]);
    g.orders.clear();
    g.fillOrdersForTest();
    final n = g.orders.length;
    expect(n, greaterThanOrEqualTo(2));
    want(g, Chain.flower, 4);
    g.deliver(0);
    expect(g.orders.length, n - 1);
    now = now.add(const Duration(seconds: 30));
    g.fillOrdersForTest();
    expect(g.orders.length, n - 1);
    now = now.add(GameState.orderGap);
    g.fillOrdersForTest();
    expect(g.orders.length, n);
  });

  test('부탁이 하나도 없어도 쉬는 시간이 지나야 새 부탁이 온다', () {
    final g = make();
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
}
