import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-119: 정원사 일기(구역 완성마다 한 장) · 친구 사연 편지(레벨 5 · 15 · 30, D-352).
void main() {
  var now = DateTime(2026, 11, 28, 12);
  final readyBefore = Garden.ready;
  setUp(() {
    now = DateTime(2026, 11, 28, 12);
    Garden.ready = (_) => true; // 6구역 그림이 다 들어온 앱과 같게
    Garden.visited = [];
  });
  tearDown(() => Garden.ready = readyBefore);
  GameState make() => GameState(random: Random(1), clock: () => now);

  test('구역을 완성하면 그 구역의 일기 한 장 + 다이아, 같은 장은 한 번만', () {
    final g = make()
      ..level = 60
      ..stars = 1 << 30;
    final e0 = g.energy;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      expect(g.placeDecor(i), isTrue, reason: 'slot $i');
    }
    expect(g.diaryFound, isEmpty); // 랜드마크까지 세워야 완성 (D-394)
    expect(g.buildPath(), isFalse);
    expect(g.buildLandmark(0), isTrue);
    g.buildPath();
    expect(g.currentArea, 1);
    expect(g.diaryFound, {0});
    expect(
      g.energy,
      greaterThanOrEqualTo(e0 + GameState.diaryReward(0).energy),
    );
  });

  test('이야기 전에 이미 끝낸 구역은 불러올 때 일기장에 채워 둔다', () {
    final g = make()..currentArea = 3;
    final h = make()..loadJson(g.toJson());
    expect(h.diaryFound, {0, 1, 2});
  });

  test('친구 레벨 5 · 15 · 30 에 사연 편지 (D-352)', () {
    final g = make()
      ..coins = 1e30
      ..level = 60;
    g.friends.add('dubu');
    g.deliveries['dubu'] = 10000;
    void upTo(int lv) {
      while (g.friendLevel('dubu') < lv) {
        expect(g.levelFriend('dubu'), isTrue);
      }
    }

    upTo(4);
    expect(g.mail.where((m) => m.id.startsWith('story-dubu')), isEmpty);
    upTo(30);
    // 한꺼번에 올리면 첫 편지만 오고, 나머지는 4시간마다 한 통 (D-125)
    var ids = g.mail.map((m) => m.id).toSet();
    expect(ids, contains('story-dubu-3'));
    expect(g.pendingLetters, ['dubu:5', 'dubu:10']);
    now = now.add(GameState.letterGap);
    g.tick(1);
    ids = g.mail.map((m) => m.id).toSet();
    expect(ids, contains('story-dubu-5'));
    expect(ids, isNot(contains('story-dubu-10')));
    now = now.add(GameState.letterGap);
    g.tick(1);
    expect(g.mail.map((m) => m.id), contains('story-dubu-10'));
  });

  test('편지 대기열: 저장 · 실패한 불러오기 뒤에도 남고, 시계를 되돌려도 멈추지 않는다', () {
    final g = make()
      ..coins = 1e30
      ..level = 60;
    g.friends.add('dubu');
    g.deliveries['dubu'] = 10000;
    while (g.friendLevel('dubu') < 30) {
      expect(g.levelFriend('dubu'), isTrue);
    }
    expect(g.pendingLetters, ['dubu:5', 'dubu:10']);
    // 저장본을 다시 불러와도 그대로
    g.loadJson(g.toJson());
    expect(g.pendingLetters, ['dubu:5', 'dubu:10']);
    // 망가진 저장본: 되돌려도 대기열이 남는다
    final bad = g.toJson()..['board'] = 'broken';
    g.loadJson(bad);
    expect(g.pendingLetters, ['dubu:5', 'dubu:10']);
    // 마지막 편지가 '미래'(시계를 되돌림)여도 다음 편지가 온다
    g.lastLetterAt = now.add(const Duration(days: 30));
    g.tick(1);
    expect(g.mail.map((m) => m.id), contains('story-dubu-5'));
  });

  test('예전 방식으로 시작한 이야기: 같은 친구 부탁 3번이면 완성 + 에너지, 친구마다 한 번', () {
    final g = make();
    g.episodeFriend = 'kwak';
    final e0 = g.energy;
    void deliverFrom(String f) {
      // 그 친구의 부탁을 하나 만들어 바로 전한다
      final o = g.orders.first;
      g.orders[0] = Order(o.id, f, o.chain, o.level, o.stars);
      final cell = g.board.indexWhere((x) => x == null);
      g.board[cell] = Item(90000 + cell, o.chain, o.level);
      expect(g.deliver(0), isTrue);
    }

    deliverFrom('nabi');
    expect(g.episodeStep, 0, reason: '다른 친구 부탁은 세지 않는다');
    deliverFrom('kwak');
    deliverFrom('kwak');
    expect(g.episodeStep, 2);
    deliverFrom('kwak');
    expect(g.episodeFriend, isNull);
    expect(g.episodesDone, contains('kwak'));
    expect(g.energy, greaterThanOrEqualTo(e0 + GameState.episodeReward.energy));
  });

  test('일기 마지막 장을 찾으면 정원사의 예고 편지', () {
    final g = make()..currentArea = 5;
    g.diaryFound.addAll([0, 1, 2, 3, 4]);
    g.level = 99;
    g.stars = 1 << 30;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      g.placeDecor(i);
    }
    g.buildLandmark(g.currentArea);
    expect(g.diaryFound, contains(5));
    expect(g.mail.any((m) => m.id == 'story-teaser'), isTrue);
  });

  test('7장: 초대장(원격) → 과수원 재회 → 빈 지도 일기 + 다이아 10', () {
    Tuning.orchardOpen = false;
    Tuning.orchardInvite = false;
    final g = make()
      ..currentArea = 6
      ..level = 99
      ..stars = 1 << 30;
    g.diaryFound.addAll([0, 1, 2, 3, 4, 5]);
    g.tick(1);
    expect(g.mail.any((m) => m.id == 'story-invite7'), isFalse);
    Tuning.orchardInvite = true;
    g.tick(1);
    expect(g.mail.where((m) => m.id == 'story-invite7').length, 1);
    g.tick(1);
    expect(g.mail.where((m) => m.id == 'story-invite7').length, 1);
    // 닫혀 있을 때 저장한 두 바퀴째(6번째 = 앞마당)는 그대로, 그다음이 과수원
    final saved = (make()..currentArea = 6).toJson();
    Tuning.orchardOpen = true;
    Garden.visited = [];
    make().loadJson(saved);
    expect(Garden.areaAt(6).id, 'yard');
    expect(Garden.areaAt(7).id, 'orchard');
    // 처음 가는 사람: 6구역(눈꽃 마을)을 끝내면 바로 과수원
    Garden.visited = [];
    final h = make()
      ..currentArea = 5
      ..level = 99
      ..stars = 1 << 30;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    h.buildPath();
    expect(h.currentArea, 6);
    expect(Garden.areaAt(6).id, 'orchard');
    expect(h.needsReunion, isTrue);
    h.markReunionSeen();
    expect(h.needsReunion, isFalse);
    final gems = h.gems;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      h.placeDecor(i);
    }
    h.buildLandmark(h.currentArea);
    expect(h.friends, contains('monggeul'));
    expect(h.diaryFound, contains(GameState.mapPage));
    expect(h.hasSeedMap, isTrue);
    expect(h.gems, greaterThanOrEqualTo(gems + 10));
    Tuning.orchardOpen = false;
    Tuning.orchardInvite = false;
  });
}
