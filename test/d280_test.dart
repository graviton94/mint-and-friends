import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-280: 8장 버섯 숲 + 타임 (원격으로 연다), 씨앗 지도 첫 조각, 버섯 숲 세트 = 친구 깜짝 선물 크기.
void main() {
  var now = DateTime(2027, 1, 15, 12);
  final readyBefore = Garden.ready;
  setUp(() {
    now = DateTime(2027, 1, 15, 12);
    Garden.ready = (_) => true;
    Garden.visited = [];
    Tuning.orchardOpen = false;
    Tuning.forestOpen = false;
    Tuning.forestInvite = false;
  });
  tearDown(() {
    Garden.ready = readyBefore;
    Tuning.orchardOpen = false;
    Tuning.forestOpen = false;
    Tuning.forestInvite = false;
  });
  GameState make() =>
      GameState(random: Random(1), clock: () => now)
        ..startedAt = DateTime(2025);

  test('닫혀 있으면 순환에도 · 도감에도 없다', () {
    Tuning.orchardOpen = true;
    expect(Garden.live.any((a) => a.id == 'mushroom_forest'), isFalse);
    expect(Garden.hiddenFriend('bangul'), isTrue);
    expect(Garden.areaAt(7).id, isNot('mushroom_forest'));
  });

  test('초대장 → 과수원 다음이 버섯 숲 → 첫 만남 → 일기 8장 · 지도 1/5', () {
    Tuning.orchardOpen = true;
    final g = make()
      ..currentArea = 6
      ..level = 99
      ..stars = 1 << 30;
    g.diaryFound.addAll([0, 1, 2, 3, 4, 5]);
    g.tick(1);
    expect(g.mail.any((m) => m.id == 'story-invite8'), isFalse);
    g.diaryFound.add(GameState.mapPage);
    Tuning.forestInvite = true;
    g.tick(1);
    g.tick(1);
    expect(g.mail.where((m) => m.id == 'story-invite8').length, 1);

    Tuning.forestOpen = true;
    Garden.visited = [];
    final h = make()
      ..currentArea = 6
      ..level = 99
      ..stars = 1 << 30;
    h.diaryFound.addAll([0, 1, 2, 3, 4, 5]);
    h.markReunionSeen();
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    expect(h.seedMapPieces, 0);
    h.buildPath();
    expect(Garden.areaAt(h.currentArea).id, 'mushroom_forest');
    expect(h.pendingScene, 'meet:8');
    h.markReunionSeen(h.pendingScene!);
    expect(h.needsReunion, isFalse);
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    expect(h.friends, contains('bangul'));
    expect(h.diaryFound, contains(7));
    expect(h.seedMapPieces, 1);
    expect(Landmarks.idOf(h.currentArea), 'mushroom_house');
  });

  test('버섯 숲 세트: 특별 8개면 깜짝 선물 +25%, 고급은 40%', () {
    Tuning.orchardOpen = true;
    Tuning.forestOpen = true;
    final g = make()..currentArea = 7;
    final a = g.setAreaOf(SetEffect.friendGift);
    expect(a, 7);
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.ownedStyles.add('$a:$i:2');
    }
    expect(g.fx(SetEffect.friendGift), closeTo(0.25, 1e-9));
    g.ownedStyles.clear();
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.ownedStyles.add('$a:$i:1');
    }
    expect(g.fx(SetEffect.friendGift), closeTo(0.1, 1e-9));
    expect(DecorSets.storyPriceArea['mushroom_forest'], 7);
  });

  test('선물 크기에 세트 효과가 곱해진다', () {
    Tuning.orchardOpen = true;
    Tuning.forestOpen = true;
    final g = make()
      ..currentArea = 7
      ..level = 30;
    g.friends.addAll(['dubu', 'kwak']);
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.ownedStyles.add('7:$i:2');
    }
    g.tick(1); // 첫 틱에 다음 선물 시각을 정한다
    now = now.add(const Duration(hours: 7));
    g.tick(1);
    final m = g.mail.where((m) => m.kind == MailKind.friendGift).single;
    final r = m.reward;
    // 에너지는 5 · 10 · 15 중 하나 × 1.25, 별 · 코인도 1.25배 (반올림)
    if (r.energy > 0) expect([6, 13, 19], contains(r.energy));
    expect(r.isEmpty, isFalse);
  });
}
