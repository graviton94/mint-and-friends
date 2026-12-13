import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-245: 2월 코코아 정원 자리 · 지난 구역 디자인 구매 측정.
void main() {
  test('2월 코코아 정원 E-02: 8자리, 정원 창 번호 1002', () {
    final g = EventGardens.of('cocoa')!;
    expect(g.decor.length, 8);
    expect(g.code, 'E-02');
    expect(g.view, 1002);
    expect(Garden.areaAt(1002).decor.length, 8);
    expect(EventGardens.byView(1002)?.event, 'cocoa');
  });

  test('지난 구역 꾸미기: 놓인 장식으로 보이고 디자인을 살 수 있다 (측정 style_buy)', () {
    var now = DateTime(2027, 1, 10, 12);
    final g = GameState(random: Random(1), clock: () => now)
      ..level = 20
      ..currentArea = 2;
    expect(g.isPlaced(0, 3), isTrue);
    expect(g.editable(0), isFalse);
    final events = <GameEvent>[];
    g.events.listen(events.add);
    g.coins = 1e12;
    expect(g.setStyle(0, 3, 1), StyleResult.ok);
    return Future<void>.delayed(Duration.zero, () {
      final t = events.whereType<TrackEvent>().where(
        (e) => e.name == 'style_buy',
      );
      expect(t, isNotEmpty);
      expect(t.first.params['past'], 1);
    });
  });
}
