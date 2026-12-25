import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-287: 꾸미기 한 번에 — 싼 것부터 별이 되는 만큼, 축하는 한 번.
void main() {
  final readyBefore = Garden.ready;
  setUp(() => Garden.ready = (_) => true);
  tearDown(() => Garden.ready = readyBefore);

  GameState fresh() {
    final g = GameState(random: Random(1), clock: () => DateTime(2027, 1, 15));
    g.tutorial = 99;
    return g;
  }

  test('싼 것부터 별이 되는 만큼 놓고, 장식 축하 대신 묶음 알림 한 번', () async {
    final g = fresh();
    // 첫 장식 하나만 값을 맞춰 준다 (D-327). 여러 개는 원래 값
    final costs = [
      for (var i = 0; i < Garden.slotsPerArea; i++) Garden.decorCost(0, i),
    ]..sort();
    g.stars = costs[0] + costs[1] + costs[2];
    final plan = g.bulkDecorPlan;
    expect(plan.length, 3);
    expect(g.bulkDecorCost, g.stars);
    final seen = <GameEvent>[];
    final sub = g.events.listen(seen.add);
    expect(g.placeAllDecor(), 3);
    await Future<void>.delayed(Duration.zero);
    expect(g.stars, 0);
    expect(seen.whereType<DecorPlacedEvent>(), isEmpty);
    final bulk = seen.whereType<DecorBulkEvent>().single;
    expect(bulk.slots.length, 3);
    expect(bulk.completed, isNull);
    await sub.cancel();
  });

  test('구역을 다 채우면 완성 알림은 묶음 알림 안에', () async {
    // 앞 회차에 랜드마크를 세워 둔 정원 (D-394)
    final g = fresh()..landmarks[0] = 1;
    g.stars = 1 << 30;
    final seen = <GameEvent>[];
    final sub = g.events.listen(seen.add);
    expect(g.placeAllDecor(), Garden.slotsPerArea);
    await Future<void>.delayed(Duration.zero);
    expect(seen.whereType<AreaCompletedEvent>(), isEmpty);
    expect(seen.whereType<DecorBulkEvent>().single.completed, isNotNull);
    await sub.cancel();
  });

  test('튜토리얼 중이거나 하나만 놓을 수 있으면 버튼 없음', () {
    final g = fresh();
    final costs = [for (var i = 0; i < Garden.slotsPerArea; i++) g.decorCost(i)]
      ..sort();
    g.stars = costs[0];
    expect(g.bulkDecorPlan.length, 1);
    expect(g.placeAllDecor(), 0);
    g.stars = 1 << 30;
    g.tutorial = 2;
    expect(g.bulkDecorPlan, isEmpty);
  });
}
