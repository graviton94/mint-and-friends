import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-317 구역 중간 이야기: 연못 3개째 · 5개째 · 완성.
void main() {
  GameState pond() =>
      GameState(random: Random(3), clock: () => DateTime(2026, 12, 23, 10))
        ..tutorial = 99
        ..currentArea = 1
        ..areaBest = 1
        ..level = 9
        ..stars = 100000
        ..diaryFound.add(0)
        ..friends.add('dubu')
        ..eventStorySeen.addAll(['meet:1', 'scrap', 'meet:2']);

  test('세 번째 · 다섯 번째 장식에 차례로 나오고, 본 장면은 다시 안 나온다', () {
    final g = pond();
    g.placeDecor(0);
    g.placeDecor(1);
    expect(g.midDue, isNull);
    g.placeDecor(2);
    expect(g.midDue, 'mid:pond:1');
    g.markEventStorySeen('mid:pond:1');
    expect(g.midDue, isNull);
    g.placeDecor(3);
    expect(g.midDue, isNull);
    g.placeDecor(4);
    expect(g.midDue, 'mid:pond:2');
    g.markEventStorySeen('mid:pond:2');
    expect(g.midDue, isNull);
  });

  test('못 본 장면이 밀려 있으면 앞 장면부터, 다 꾸미면 중간 장면은 건너뛴다', () {
    final g = pond();
    for (var i = 0; i < 6; i++) {
      g.placeDecor(i);
    }
    expect(g.midDue, 'mid:pond:1');
    final events = <GameEvent>[];
    final sub = g.events.listen(events.add);
    g.placeDecor(6);
    g.placeDecor(7);
    // 랜드마크를 세우기 전에는 밀린 장면을 볼 수 있다 (D-394)
    expect(g.areaFull, isFalse);
    expect(g.midDue, 'mid:pond:1');
    g.buildLandmark(1);
    expect(g.areaFull, isTrue);
    expect(g.diaryFound, contains(1));
    expect(g.midDue, isNull);
    sub.cancel();
  });

  test('저장하고 불러와도 본 장면이 남는다', () {
    final g = pond();
    for (var i = 0; i < 3; i++) {
      g.placeDecor(i);
    }
    g.markEventStorySeen('mid:pond:1');
    final back = GameState(clock: () => DateTime(2026, 12, 23, 10))
      ..loadJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(back.midDue, isNull);
    expect(back.eventStorySeen, contains('mid:pond:1'));
  });
}
