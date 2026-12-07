import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-185: 첫날 출석 도장 (한도 없는 첫 구역 · 처음 부탁도 센다).
void main() {
  var now = DateTime(2026, 1, 1, 12);
  GameState make() => GameState(random: Random(3), clock: () => now);

  test('첫 구역 · 처음 20개 부탁에서도 별 부탁 5개면 도장', () {
    final g = make();
    g.friends.add('dubu');
    expect(g.quotaActive, isFalse);
    expect(g.stampOrdersLeft, CheckIn.stampOrders);
    for (var i = 0; i < CheckIn.stampOrders; i++) {
      g.orders = [Order(900 + i, 'dubu', Chain.flower, 3, 1)];
      g.board[8] = Item(990 + i, Chain.flower, 3);
      expect(g.deliver(0), isTrue);
    }
    expect(g.stamps, 1);
    expect(g.stampedToday, isTrue);
    expect(g.stampOrdersLeft, 0);
    // 하루 단계 보상(다이아)은 여전히 한도가 걸리는 부탁만
    expect(g.ordersToday, 0);
    // 저장 · 다음 날
    final g2 = make()..loadJson(g.toJson());
    expect(g2.stampOrdersToday, CheckIn.stampOrders);
    now = now.add(const Duration(days: 1));
    expect(g2.stampOrdersLeft, CheckIn.stampOrders);
  });
}
