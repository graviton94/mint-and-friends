import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-306 여행 사진 카드 주 1장 · 친구 × 여행지 추천.
void main() {
  var now = DateTime(2026, 12, 21, 10); // 월요일
  GameState make() {
    final g = GameState(random: Random(3), clock: () => now)
      ..renewCount = 2
      ..coins = 1e15;
    g.friends.addAll(['dubu', 'kwak', 'nabi']);
    return g;
  }

  setUp(() {
    now = DateTime(2026, 12, 21, 10);
    Tuning.tripCardsPerWeek = 1;
  });

  test('이번 주 카드를 받으면 엽서 차례가 별로, 다음 주에 돌아온다', () {
    final g = make();
    final d = g.tripDests.first.id;
    g.tripGiftIx[d] = 0;
    expect(g.tripGiftKind(d), TripGift.postcard);
    g.tripCardsThisWeek;
    g.tripWeekCount['*card'] = 1;
    expect(g.tripGiftKind(d), TripGift.stars);
    now = now.add(const Duration(days: 7));
    expect(g.tripCardsThisWeek, 0);
    expect(g.tripGiftKind(d), TripGift.postcard);
  });

  test('엽서 계획: 다른 친구면 추억이 오르고, 4장째면 카드 등급', () {
    final g = make();
    final d = g.tripDests.first.id;
    g.postcards[d] = [
      const Postcard('kwak', '', false),
      const Postcard('nabi', '', false),
      const Postcard('dubu', '', false),
    ];
    final p = g.tripPostcardPlan('bori', d);
    expect(p.n, min(4, 4));
    expect(p.gain, 1);
    expect(p.grade, isNotNull);
    final same = g.tripPostcardPlan('kwak', d);
    expect(same.gain, 0);
  });

  test('추천: 엽서 차례 + 새 친구인 여행지를 고른다', () {
    final g = make();
    final ds = g.tripDests;
    for (final a in ds) {
      g.tripGiftIx[a.id] = 1; // 코인 차례
    }
    final target = ds.last.id;
    g.tripGiftIx[target] = 0; // 엽서 차례
    final r = g.tripRecommend('dubu');
    expect(r?.dest, target);
  });

  test('추천: 여행 중 · 쉬는 친구는 빼고 차선을 고른다, 다 간 곳이어도 하나는 고른다', () {
    final g = make();
    g.tripRest['dubu'] = now.add(const Duration(hours: 2));
    g.tripRest['kwak'] = now.add(const Duration(hours: 2));
    final r = g.tripRecommend();
    expect(r, isNotNull);
    expect(r!.friend, isNot(anyOf('dubu', 'kwak')));
    for (final a in g.tripDests) {
      for (final f in g.friends) {
        g.tripWeekCount['$f|${a.id}'] = 2;
      }
    }
    expect(g.tripRecommend(), isNotNull);
    g.tripRest
      ..['nabi'] = now.add(const Duration(hours: 2))
      ..['bori'] = now.add(const Duration(hours: 2));
    expect(g.tripRecommend(), isNull);
  });

  test('좋아하는 곳: 16명 모두 두 곳, 실제 여행지 id', () {
    expect(TripLines.favorites.length, 16);
    const areas = {
      'yard',
      'pond',
      'greenhouse',
      'starry_hill',
      'seaside',
      'snow_village',
      'orchard',
      'mushroom_forest',
      'cloud_garden',
      'bamboo_garden',
      'candy_village',
      'hot_spring',
    };
    for (final e in TripLines.favorites.entries) {
      expect(e.value.length, 2, reason: e.key);
      expect(areas.containsAll(e.value), isTrue, reason: e.key);
    }
  });
}
