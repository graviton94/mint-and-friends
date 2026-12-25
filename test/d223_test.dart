import 'dart:math';

import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:flutter_test/flutter_test.dart';

/// D-223: 다 꾸민 구역에 머물고, 별로 길을 놓아야 다음 구역.
void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    Garden.visited = [];
  });
  tearDown(() => Garden.ready = readyBefore);
  GameState make() =>
      GameState(random: Random(1), clock: () => DateTime(2026, 12, 13, 12));

  test('8개를 다 놓아도 구역에 머문다 · 길 값은 다음 구역 가장 싼 장식 × 배율', () async {
    final g = make()
      ..level = 60
      ..stars = 1 << 20;
    final events = <GameEvent>[];
    final sub = g.events.listen(events.add);
    final m0 = g.gardenMultiplier;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      expect(g.placeDecor(i), isTrue);
    }
    g.buildLandmark(g.currentArea);
    await Future<void>.delayed(Duration.zero);
    expect(g.currentArea, 0);
    expect(g.areaFull, isTrue);
    expect(g.areasDone, 1);
    expect(events.whereType<AreaCompletedEvent>().single.area, 0);
    expect(events.whereType<PathBuiltEvent>(), isEmpty);
    // 구역 완성 보너스는 길을 놓기 전부터 (수입이 늦지 않게)
    expect(
      g.gardenMultiplier,
      greaterThan(
        m0 +
            Garden.slotsPerArea * GameConfig.decorIncomeBonus +
            GameConfig.areaIncomeBonus -
            1e-9,
      ),
    );
    expect(g.canPlace(0), isFalse);
    expect(g.pathStars, (Garden.decorCost(1, 0) * Tuning.pathScale).round());
    // 별이 모자라면 못 놓는다
    g.stars = g.pathStars - 1;
    expect(g.buildPath(), isFalse);
    expect(g.currentArea, 0);
    // 다 모이면 놓고 다음 구역
    final multBefore = g.gardenMultiplier;
    g.stars = g.pathStars + 5;
    expect(g.buildPath(), isTrue);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(g.stars, 5);
    expect(g.currentArea, 1);
    expect(g.placed, isEmpty);
    expect(g.areaFull, isFalse);
    expect(g.gardenMultiplier, closeTo(multBefore, 1e-9));
    final p = events.whereType<PathBuiltEvent>().single;
    expect(p.area, 1);
    expect(p.first, isTrue);
    // 한 번 더는 안 된다
    expect(g.buildPath(), isFalse);
  });

  test('다 꾸민 채 저장 · 불러오기 해도 머문 상태 그대로', () {
    final g = make()
      ..level = 60
      ..stars = 1 << 20;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.placeDecor(i);
    }
    g.buildLandmark(g.currentArea);
    final g2 = make()..loadJson(g.toJson());
    expect(g2.currentArea, 0);
    expect(g2.areaFull, isTrue);
    expect(g2.isPlaced(0, 7), isTrue);
    expect(g2.buildPath(), isTrue);
    expect(g2.currentArea, 1);
  });

  test('원격 path_scale: 0 이어도 별 1개', () {
    final g = make()
      ..level = 60
      ..stars = 1 << 20;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.placeDecor(i);
    }
    g.buildLandmark(g.currentArea);
    expect(Tuning.apply('path_scale', 0), isTrue);
    expect(g.pathStars, 1);
    Tuning.apply('path_scale', 0.5);
  });

  test('D-224 대표 정원: 고른 구역 저장, 지금 구역을 고르면 따라가기, 닿지 않은 구역은 무시', () {
    final g = make()..currentArea = 3;
    expect(g.homeArea, 3);
    g.setShowcase(1);
    expect(g.homeArea, 1);
    g.setShowcase(5);
    expect(g.homeArea, 1);
    final g2 = make()..loadJson(g.toJson());
    expect(g2.homeArea, 1);
    g2.setShowcase(3);
    expect(g2.showcaseArea, isNull);
    g2.currentArea = 4;
    expect(g2.homeArea, 4);
    // 구역이 줄면(재단장) 고른 구역이 아직 안 닿은 곳이 되어 지금 구역을 보여 준다
    g.currentArea = 0;
    expect(g.homeArea, 0);
  });
}
