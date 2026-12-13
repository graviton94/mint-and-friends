import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-244: 시즌 이벤트는 두 번째 구역부터 · 기간 한정 묶음 마감 알림.
void main() {
  late DateTime now;
  GameState make() =>
      GameState(random: Random(3), clock: () => now)..level = 10;
  setUp(() => now = DateTime(2027, 1, 10, 12));

  test('첫 구역 유저에게는 그달 이벤트가 열리지 않고, 두 번째 구역에 들어서면 열린다', () {
    final g = make();
    expect(g.seasonOpen, isFalse);
    expect(g.currentEvent, isNull);
    expect(g.eventGardenActive, isNull);
    g.currentArea = 1;
    expect(g.seasonOpen, isTrue);
    expect(g.currentEvent?.id, 'onsen');
    // 재단장해서 첫 구역으로 돌아가도 (닿은 적이 있으니) 계속 열려 있다
    g.areaBest = 1;
    g.currentArea = 0;
    expect(g.currentEvent?.id, 'onsen');
  });

  test('새싹 정원 패키지: 끝나기 하루 전에 한 번', () {
    final g = make();
    expect(g.offerEndingDue, isNull);
    expect(g.showStarterOffer(), isTrue);
    expect(g.offerEndingDue, isNull);
    now = now.add(const Duration(days: 6, hours: 1));
    expect(g.offerEndingDue, 'starter:last');
    g.markBigNotice('starter:last');
    expect(g.offerEndingDue, isNull);
  });

  test('단계 묶음 (24시간): 4시간 남았을 때 한 번, 묶음마다', () {
    final g = make();
    g.milestoneKey = 'lv:20';
    g.milestoneUntil = now.add(const Duration(hours: 24));
    expect(g.offerEndingDue, isNull);
    now = now.add(const Duration(hours: 20, minutes: 1));
    expect(g.offerEndingDue, 'ms:last:lv:20');
    g.markBigNotice('ms:last:lv:20');
    expect(g.offerEndingDue, isNull);
    now = now.add(const Duration(hours: 5));
    expect(g.offerEndingDue, isNull);
  });
}
