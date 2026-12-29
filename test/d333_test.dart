import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-333: 10장 대나무 찻집 · 11장 과자 마을 · 12장 온천 마을 (원격으로 연다).
void main() {
  final now = DateTime(2027, 4, 1, 12);
  final readyBefore = Garden.ready;
  void open(int upTo) {
    Tuning.orchardOpen = upTo >= 7;
    Tuning.forestOpen = upTo >= 8;
    Tuning.cloudOpen = upTo >= 9;
    Tuning.bambooOpen = upTo >= 10;
    Tuning.candyOpen = upTo >= 11;
    Tuning.springOpen = upTo >= 12;
    Tuning.bambooInvite = Tuning.candyInvite = Tuning.springInvite = false;
  }

  setUp(() {
    Garden.ready = (_) => true;
    Garden.visited = [];
    open(0);
  });
  tearDown(() {
    Garden.ready = readyBefore;
    Garden.visited = [];
    open(0);
  });
  GameState make() =>
      GameState(random: Random(1), clock: () => now)
        ..startedAt = DateTime(2025);

  const chapters = {
    10: ('bamboo_garden', 'danbi', 'pagoda', SetEffect.tripCoins),
    11: ('candy_village', 'malang', 'candy_castle', SetEffect.orderCoins),
    12: ('hot_spring', 'dalong', 'bathhouse', SetEffect.tripRest),
  };

  test('닫혀 있으면 순환에도 · 도감에도 없고, 기본값은 닫힘', () {
    open(9);
    for (final (id, friend, _, _) in chapters.values) {
      expect(Garden.live.any((a) => a.id == id), isFalse);
      expect(Garden.hiddenFriend(friend), isTrue);
      expect(Tuning.defaults['area_${id}_open'], 0);
      expect(Tuning.defaults['area_${id}_invite'], 0);
    }
  });

  for (final MapEntry(key: ch, value: (id, friend, landmark, _))
      in chapters.entries) {
    test('$ch장: 앞 장 다음에 열리고, 다 꾸미면 친구 · 일기 · 지도 조각', () {
      open(ch);
      final g = make()
        ..currentArea = ch - 2
        ..level = 99
        ..stars = 1 << 40;
      g.diaryFound.addAll([for (var i = 0; i < ch - 2; i++) i]);
      g.eventStorySeen.addAll([
        for (var c = 0; c < ch - 1; c++)
          ?GameState.chapterScenes[GameState.diaryAreas[c]],
      ]);
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        g.placeDecor(i);
      }
      g.buildLandmark(g.currentArea);
      g.buildPath();
      expect(Garden.areaAt(g.currentArea).id, id);
      expect(g.pendingScene, 'meet:$ch');
      g.markReunionSeen(g.pendingScene!);
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        g.placeDecor(i);
      }
      g.buildLandmark(g.currentArea);
      expect(g.friends, contains(friend));
      expect(g.diaryFound, contains(ch - 1));
      expect(g.seedMapPieces, ch - 7);
      expect(Landmarks.idOf(g.currentArea), landmark);
      expect(DecorSets.storyPriceArea[id], ch - 1);
    });

    test('$ch장 초대장: 앞 장을 읽은 사람에게 한 번', () {
      open(ch - 1);
      if (ch == 10) Tuning.bambooInvite = true;
      if (ch == 11) Tuning.candyInvite = true;
      if (ch == 12) Tuning.springInvite = true;
      final g = make()..level = 40;
      int n() => g.mail.where((m) => m.id == 'story-invite$ch').length;
      g.diaryFound.addAll([for (var i = 0; i < ch - 2; i++) i]);
      g.tick(1);
      expect(n(), 0);
      g.diaryFound.add(ch - 2);
      g
        ..tick(1)
        ..tick(1);
      expect(n(), 1);
    });
  }

  test('세트 효과: 여행 코인 +20% · 부탁 코인 +5% · 쉬는 시간 -20%', () {
    open(12);
    final g = make()
      ..currentArea = 11
      ..level = 60;
    final order = Order(1, 'bori', Chain.flower, 6, 2);
    final coins = g.orderCoins(order);
    expect(g.tripRestTime, Trips.rest);
    for (final (_, _, _, e) in chapters.values) {
      final a = g.setAreaOf(e);
      expect(g.setEffectAt(a), e);
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        g.ownedStyles.add('$a:$i:2');
      }
    }
    expect(
      g.tripCoinGift / (g.tripCost * Tuning.tripCoinReturn),
      closeTo(1.2, 1e-9),
    );
    expect(g.orderCoins(order) / coins, greaterThan(1.049));
    expect(g.tripRestTime.inMinutes, (Trips.rest.inMinutes * .8).round());
  });

  test('그림이 모두 앱에 있고, 글이 6개 언어에 있다', () {
    for (final (id, friend, landmark, effect) in chapters.values) {
      final a = Garden.byId(id);
      final art = [
        'areas/${id}_bg',
        'icons/area_$id',
        for (var i = 1; i <= 4; i++) 'landmarks/${landmark}_$i',
        for (final p in ['idle', 'happy', 'wave', 'sleep'])
          'friends/${friend}_$p',
        for (final d in a.decor)
          for (final s in [
            '',
            '_b',
            '_c',
            '_winter',
            '_spring',
            '_summer',
            '_autumn',
          ])
            'decor/${d.id}$s',
      ];
      for (final p in art) {
        expect(File('assets/art/$p.webp').existsSync(), isTrue, reason: p);
      }
      for (final l in ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr']) {
        final t = jsonDecode(
          File('assets/i18n/$l.json').readAsStringSync(),
        ) as Map<String, dynamic>;
        for (final k in [
          'area.$id',
          'area.tag.$id',
          'landmark.$landmark',
          'set.effect.${effect.name}',
          for (final d in a.decor) 'decor.${d.id}',
          for (final f in ['name', 'species', 'line']) 'friend.$friend.$f',
          for (var i = 0; i < 6; i++) 'friend.$friend.line.$i',
          for (final n in GameState.letters.keys) 'story.$friend.$n',
          for (final i in [1, 2]) 'ep.$friend.$i',
          for (final c in chapters.keys) ...[
            'story.invite$c',
            'story.invite${c}Title',
          ],
        ]) {
          expect(t[k], isNotNull, reason: '$l $k');
        }
      }
    }
  });
}
