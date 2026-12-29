import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-282: 9장 구름 정원 + 레몬밤 (원격으로 연다), 씨앗 지도 둘째 조각, 구름 정원 세트 = 랜드마크 강화 할인.
void main() {
  var now = DateTime(2027, 2, 15, 12);
  final readyBefore = Garden.ready;
  void closeAll() {
    Tuning.orchardOpen = false;
    Tuning.forestOpen = false;
    Tuning.cloudOpen = false;
    Tuning.cloudInvite = false;
  }

  setUp(() {
    now = DateTime(2027, 2, 15, 12);
    Garden.ready = (_) => true;
    Garden.visited = [];
    closeAll();
  });
  tearDown(() {
    Garden.ready = readyBefore;
    closeAll();
  });
  GameState make() =>
      GameState(random: Random(1), clock: () => now)
        ..startedAt = DateTime(2025);

  test('닫혀 있으면 순환에도 · 도감에도 없다', () {
    Tuning.orchardOpen = true;
    Tuning.forestOpen = true;
    expect(Garden.live.any((a) => a.id == 'cloud_garden'), isFalse);
    expect(Garden.hiddenFriend('porong'), isTrue);
  });

  test('초대장 → 버섯 숲 다음이 구름 정원 → 첫 만남 → 일기 9장 · 지도 2/5', () {
    Tuning.orchardOpen = true;
    Tuning.forestOpen = true;
    final g = make()
      ..currentArea = 7
      ..level = 99;
    g.diaryFound.addAll([0, 1, 2, 3, 4, 5, 6]);
    Tuning.cloudInvite = true;
    g.tick(1);
    expect(g.mail.any((m) => m.id == 'story-invite9'), isFalse);
    g.diaryFound.add(7);
    g.tick(1);
    g.tick(1);
    expect(g.mail.where((m) => m.id == 'story-invite9').length, 1);

    Tuning.cloudOpen = true;
    Garden.visited = [];
    final h = make()
      ..currentArea = 7
      ..level = 99
      ..stars = 1 << 30;
    h.diaryFound.addAll([0, 1, 2, 3, 4, 5, 6]);
    h.markReunionSeen();
    h.markReunionSeen('meet:8');
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    expect(h.seedMapPieces, 1);
    h.buildPath();
    expect(Garden.areaAt(h.currentArea).id, 'cloud_garden');
    expect(h.pendingScene, 'meet:9');
    h.markReunionSeen(h.pendingScene!);
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    expect(h.friends, contains('porong'));
    expect(h.diaryFound, contains(8));
    expect(h.seedMapPieces, 2);
    expect(Landmarks.idOf(h.currentArea), 'balloon');
  });

  test('구름 정원 세트: 특별 8개면 랜드마크 강화 -10%, 고급은 -4%', () {
    Tuning.orchardOpen = true;
    Tuning.forestOpen = true;
    Tuning.cloudOpen = true;
    final g = make()
      ..currentArea = 8
      ..level = 40;
    final a = g.setAreaOf(SetEffect.landmarkCost);
    expect(a, 8);
    final base = g.landmarkCost(0);
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.ownedStyles.add('$a:$i:2');
    }
    expect(g.fx(SetEffect.landmarkCost), closeTo(0.10, 1e-9));
    expect(g.landmarkCost(0), closeTo(base * 0.9, base * 1e-9));
    g.ownedStyles.clear();
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.ownedStyles.add('$a:$i:1');
    }
    expect(g.fx(SetEffect.landmarkCost), closeTo(0.04, 1e-9));
    expect(DecorSets.storyPriceArea['cloud_garden'], 8);
  });
}
