import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 큰 알림 (D-243): 이벤트 끝 하루 전 · 이달 패스 · 정원 패스, 하루에 하나.
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(3), clock: () => now)
    ..level = 10
    ..areaBest = 1;
  setUp(() => now = DateTime(2027, 1, 10, 12));

  test('이벤트 끝 하루 전: 그달 알림을 본 뒤, 마지막 날 한 번', () {
    final g = make();
    expect(g.eventLastDayDue, isFalse);
    g.markEventNotice('onsen');
    expect(g.eventLastDayDue, isFalse);
    now = DateTime(2027, 1, 31, 9);
    expect(g.eventLastDayDue, isTrue);
    g.markBigNotice('onsen:last');
    expect(g.eventLastDayDue, isFalse);
    expect(g.bigNoticeFree, isFalse);
    now = DateTime(2027, 2, 1, 9);
    expect(g.eventLastDayDue, isFalse);
  });

  test('이달 패스 알림: 4칸부터, 패스가 없을 때만, 6칸 간격 3번', () {
    final g = make()..markEventNotice('onsen');
    g.eventStep = GameState.passPromoStep - 1;
    expect(g.eventPassPromoDue, isFalse);
    g.eventStep = GameState.passPromoStep;
    expect(g.eventPassPromoDue, isTrue);
    g.eventPasses.add('onsen');
    expect(g.eventPassPromoDue, isFalse);
    g.eventPasses.clear();
    g.markEventPassPromo();
    expect(g.eventPassPromoDue, isFalse);
    g.eventStep += GameState.passPromoGap - 1;
    expect(g.eventPassPromoDue, isFalse);
    g.eventStep++;
    expect(g.eventPassPromoDue, isTrue);
    g.markEventPassPromo();
    g.eventStep += GameState.passPromoGap;
    g.markEventPassPromo();
    g.eventStep = 20;
    expect(g.eventPassPromoDue, isFalse, reason: '3번까지');
    final g2 = make()..loadJson(g.toJson());
    expect(g2.passPromoCount, 3);
    expect(g2.passPromoEvent, 'onsen');
    // 다음 날엔 다른 큰 알림을 띄울 수 있다
    now = now.add(const Duration(days: 1));
    expect(g.bigNoticeFree, isTrue);
  });

  test('정원 패스 알림: Lv8 부터, 14일 간격 3번, 저장', () {
    final g = make();
    g.level = 7;
    expect(g.gardenPassPromoDue, isFalse);
    g.level = 8;
    expect(g.gardenPassPromoDue, isTrue);
    g.markGardenPassPromo();
    expect(g.gardenPassPromoDue, isFalse);
    now = now.add(const Duration(days: 14));
    expect(g.gardenPassPromoDue, isTrue);
    g.markGardenPassPromo();
    now = now.add(const Duration(days: 14));
    g.markGardenPassPromo();
    now = now.add(const Duration(days: 30));
    expect(g.gardenPassPromoDue, isFalse);
    final g2 = make()..loadJson(g.toJson());
    expect(g2.gardenPassPromos, 3);
    expect(g2.bigNoticeDay, g.bigNoticeDay);
    expect(EventPass.byId('onsen'), isNotNull);
  });
}
