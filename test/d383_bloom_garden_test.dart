import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';

/// D-383: 3월 소풍 정원 자리. 그림이 들어오기 전에는 정원 없이 이벤트만 열린다.
void main() {
  tearDown(() => EventGardens.ready = (_) => true);

  GameState march() =>
      GameState(random: Random(1), clock: () => DateTime(2027, 3, 5, 12))
        ..areaBest = 1
        ..level = 10
        ..stars = 1000000;

  test('E-03: 8자리 · 온천과 같은 자리 규칙 · 이야기 네 장면', () {
    final g = EventGardens.of('bloom')!;
    expect(g.code, 'E-03');
    expect(g.view, 1003);
    Set<(double, double)> spots(String e) => {
      for (final d in EventGardens.of(e)!.decor) (d.$2, d.$3),
    };
    expect(spots('bloom'), spots('onsen'));
    expect(g.decor.map((d) => d.$1).toSet().length, 8);
    for (final act in ['0', '1a', '1', '2']) {
      expect(smallScenes.any((s) => s.key == 'ev:bloom:$act'), isTrue);
    }
  });

  test('그림이 없으면 이벤트는 열리고 정원은 숨는다', () {
    EventGardens.ready = (g) => g.event != 'bloom';
    final g = march();
    expect(g.currentEvent?.id, 'bloom');
    expect(g.eventGardenOpen, isNull);
    expect(g.eventGardensVisible, isEmpty);
    expect(g.gardenViews, isNot(contains(1003)));
    expect(g.canPlaceAt(1003, 0), isFalse);
    expect(g.eventActDue, isNull);
    expect(g.eventStoryByGarden, isFalse);
  });

  test('그림이 들어오면 여덟 개를 놓고 이야기가 따라온다', () {
    final g = march();
    expect(g.eventGardenOpen?.event, 'bloom');
    final due = <String>[];
    for (var i = 0; i < 8; i++) {
      g.stars = 1000000;
      expect(g.placeAt(1003, i), isTrue);
      final act = g.eventActDue;
      if (act != null) {
        due.add(act);
        g.eventStorySeen.add('bloom:$act');
      }
    }
    expect(due, ['1a', '1', '2']);
    expect(g.eventDone('bloom'), isTrue);
  });
}
