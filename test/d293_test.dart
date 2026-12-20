import 'dart:math';

import 'package:mint_and_friends/game/game_state.dart';
import 'package:flutter_test/flutter_test.dart';

/// D-293: 대표 정원 고르기 지표.
void main() {
  test('대표 정원을 고르면 showcase_set (지난 구역 past · 지금 구역 follow)', () async {
    final g = GameState(
      random: Random(1),
      clock: () => DateTime(2026, 12, 20, 12),
    )..currentArea = 3;
    final got = <TrackEvent>[];
    final sub = g.events.listen((e) {
      if (e is TrackEvent && e.name == 'showcase_set') got.add(e);
    });
    g.setShowcase(1);
    g.setShowcase(3);
    g.setShowcase(5); // 닿지 않은 구역: 무시, 기록도 없음
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(got.length, 2);
    expect(got[0].params['kind'], 'past');
    expect(got[0].params['area'], 2);
    expect(got[1].params['kind'], 'follow');
    expect(got[1].params['area'], 4);
  });
}
