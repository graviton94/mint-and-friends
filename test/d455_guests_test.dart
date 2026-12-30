import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/ui/cards_ui.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/guest_scenes.dart';
import 'package:mint_and_friends/ui/later_scenes.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';

/// D-455 깜짝 손님 넷 (로즈힙 · 유자 · 재스민 · 클로브): 오는 때 · 이야기 차례 · 선물 · 글.
void main() {
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  final texts = {
    for (final l in langs)
      l: jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>,
  };

  group('언제 오나', () {
    var now = DateTime(2027, 1, 5, 9);
    setUp(() => now = DateTime(2027, 1, 5, 9));
    GameState make({int seed = 3}) =>
        GameState(random: Random(seed), clock: () => now)
          ..tutorial = 99
          ..level = 20
          ..friends.add('kwak');

    /// 앱을 켜 둔 채 [d] 만큼.
    void play(
      GameState g,
      Duration d, {
      Duration step = const Duration(seconds: 30),
    }) {
      for (var t = Duration.zero; t < d; t += step) {
        now = now.add(step);
        g.tick(step.inSeconds.toDouble());
        if (g.visitorVisible) return;
      }
    }

    /// 손님이 올 때까지 켜 두고, 이야기를 듣고, 선물을 받는다. 들은 이야기 키.
    String? meet(GameState g) {
      play(g, const Duration(days: 2), step: const Duration(minutes: 1));
      expect(g.visitorVisible, isTrue);
      final key = g.guestTale == null
          ? null
          : GameState.guestSceneOf(g.guestTale!);
      g.finishGuestTale();
      expect(g.claimVisitor(withAd: false), isNotNull);
      return key;
    }

    test('첫 손님은 로즈힙이고 이야기와 함께 온다', () {
      final g = make();
      expect(meet(g), 'guest:visitor:0');
      expect(g.guestStep, 1);
      expect(g.guestPartsOf('visitor'), 1);
      expect(g.guestPartsOf('yuja'), 0);
    });

    test('바질을 만나기 전에는 오지 않는다', () {
      final g = make()..friends.remove('kwak');
      play(g, const Duration(hours: 3));
      expect(g.visitorVisible, isFalse);
    });

    test('다음 손님까지 8시간이 넘고, 앱을 켜자마자는 오지 않는다', () {
      final g = make();
      meet(g);
      final got = now;
      meet(g);
      expect(now.difference(got), greaterThan(const Duration(hours: 8)));
      // 하루 뒤에 다시 켠다: 올 때가 지났어도 2분은 지나야 온다
      final save = g.encode();
      now = now.add(const Duration(days: 1));
      final b = make()..load(save);
      final open = now;
      play(b, const Duration(minutes: 30), step: const Duration(seconds: 5));
      expect(b.visitorVisible, isTrue);
      expect(
        now.difference(open),
        greaterThanOrEqualTo(GameConfig.visitorOpenMin),
      );
      expect(
        now.difference(open),
        lessThan(GameConfig.visitorOpenMax + const Duration(minutes: 1)),
      );
    });

    test('둘째 이야기부터: 네 번째 정원 · 사흘 간격 · 다른 새 이야기가 없는 날', () {
      final g = make();
      meet(g);
      now = now.add(const Duration(days: 5));
      expect(meet(g), isNull); // 아직 둘째 정원
      g.areaBest = GameState.guestFromArea;
      g.markEventStorySeen('meet:4');
      expect(meet(g), isNull); // 오늘 새 이야기를 봤다
      now = now.add(const Duration(days: 1));
      expect(meet(g), 'guest:visitor:1');
      expect(meet(g), isNull); // 사흘이 안 지났다
      now = now.add(const Duration(days: 3));
      // 알림을 봤다는 표시는 이야기가 아니다
      g.markEventStorySeen('teaser:onsen');
      expect(meet(g), 'guest:visitor:2');
      expect(g.guestPartsOf('visitor'), 3);
    });

    test('열두 편이 차례대로 나오고, 다 본 뒤에는 넷이 번갈아 선물만 들고 온다', () {
      final g = make()..areaBest = 5;
      final got = <String>[];
      while (got.length < GameState.guestTales) {
        final k = meet(g);
        if (k != null) got.add(k);
        now = now.add(const Duration(days: 1));
      }
      expect(got, [
        for (final f in Friends.guests)
          for (var i = 0; i < 3; i++) 'guest:${f.id}:$i',
      ]);
      final ids = <String>[];
      for (var i = 0; i < 40; i++) {
        expect(meet(g), isNull);
        if (ids.isNotEmpty) expect(g.guestId, isNot(ids.last));
        ids.add(g.guestId);
      }
      expect(ids.toSet(), {for (final f in Friends.guests) f.id});
    });

    test('이야기 손님은 누를 때까지 기다리고, 껐다 켜도 같은 이야기로 그대로 있다', () {
      final g = make();
      play(g, const Duration(days: 1));
      expect(g.guestTale, 0);
      now = now.add(const Duration(hours: 3));
      g.tick(1);
      expect(g.visitorVisible, isTrue);
      final b = make()..load(g.encode());
      expect(b.visitorVisible, isTrue);
      expect(b.guestTale, 0);
      expect(meet(b), 'guest:visitor:0');
    });

    test('선물만 가져온 손님도 누를 때까지 기다리고, 받으면 다음은 8시간 뒤부터', () {
      final g = make();
      meet(g);
      play(g, const Duration(days: 1), step: const Duration(minutes: 1));
      expect(g.guestTale, isNull);
      expect(g.visitorVisible, isTrue);
      final id = g.guestId;
      // 켜 둔 채로도, 며칠 꺼 두었다 켜도 그대로
      for (var i = 0; i < 12; i++) {
        now = now.add(const Duration(hours: 1));
        g.tick(1);
      }
      expect(g.visitorVisible, isTrue);
      now = now.add(const Duration(days: 3));
      final b = make()..load(g.encode());
      b.tick(1);
      expect(b.visitorVisible, isTrue);
      expect(b.guestId, id);
      expect(b.guestTale, isNull);
      expect(b.claimVisitor(withAd: false), isNotNull);
      expect(b.visitorVisible, isFalse);
      expect(
        b.nextVisitorAt.difference(now),
        greaterThanOrEqualTo(GameConfig.visitorMinGap),
      );
      // 받은 뒤의 저장에는 남지 않는다
      expect((make()..load(b.encode())).visitorVisible, isFalse);
    });

    test('이야기를 보고 선물을 안 받아도 선물은 남고, 이야기는 되풀이하지 않는다', () {
      final g = make();
      play(g, const Duration(days: 1));
      g.finishGuestTale();
      g.finishGuestTale();
      expect(g.guestStep, 1);
      expect(g.visitorVisible, isTrue);
      expect(g.claimVisitor(withAd: true), isNotNull);
    });

    test('세 편을 마친 손님의 답례는 다음 선물에 한 번, 저장해도 남는다', () {
      final g = make()
        ..guestStep = 2
        ..areaBest = 4;
      play(g, const Duration(days: 1));
      expect(g.guestTale, 2);
      g.finishGuestTale();
      expect(g.guestThanks, isTrue);
      final b = make()..load(g.encode());
      expect(b.guestThanks, isTrue);
      expect(b.guestStep, 3);
      b.visitorUntil = now.add(const Duration(minutes: 1));
      final before = b.energy;
      final r = b.claimVisitor(withAd: false)!;
      expect(r.energy, GameState.episodeReward.energy);
      expect(b.energy, before + r.energy);
      b.visitorUntil = now.add(const Duration(minutes: 1));
      expect(b.claimVisitor(withAd: false)!.energy, 0);
    });

    test('광고 선물의 별은 지금 정원 꾸미기 별 총합에 비례하고, 적어도 하루 버는 별의 몫', () {
      int total(GameState g) =>
          [for (var i = 0; i < Garden.slotsPerArea; i++) g.decorCost(i)]
              .reduce((a, b) => a + b);
      var last = 0;
      for (final a in [2, 3, 4]) {
        final g = make()
          ..currentArea = a
          ..areaBest = a;
        g.starDays['2027-01-04'] = 40;
        final want = max(
          GameConfig.visitorAdStars,
          (total(g) * Tuning.guestStarShare).round(),
        );
        expect(g.guestStars, want, reason: '정원 $a');
        expect(want, greaterThanOrEqualTo(last));
        last = want;
      }
      expect(last, greaterThan(50));
      // 재단장 직후: 첫 정원은 총합이 작아 하루 버는 별의 몫으로
      final g = make()..starDays['2027-01-04'] = 1600;
      expect(g.guestStars, (1600 * Tuning.guestStarDay).round());
      g.visitorUntil = now.add(const Duration(minutes: 1));
      final want = g.guestStars, before = g.stars;
      expect(g.claimVisitor(withAd: true)!.stars, want);
      expect(g.stars, before + want);
      g.visitorUntil = now.add(const Duration(minutes: 1));
      expect(g.claimVisitor(withAd: false)!.stars, 0);
    });

    test('광고 선물은 손님마다 다르다: 창에 보인 그대로 받는다', () {
      final seen = <String, Object>{};
      for (final f in Friends.guests) {
        final g = make()
          ..guestStep = GameState.guestTales
          ..guestId = f.id
          ..visitorUntil = now.add(const Duration(minutes: 1));
        final show = g.guestGift(withAd: true);
        final plain = g.guestGift(withAd: false);
        expect((plain.stars, plain.energy, plain.gems), (0, 0, 0));
        expect(plain.boost, isNull);
        expect(show.coins, plain.coins * GameConfig.visitorAdMultiplier);
        final was = (g.stars, g.energy, g.gems);
        final got = g.claimVisitor(withAd: true)!;
        expect(got, show);
        expect(
          (g.stars, g.energy, g.gems),
          (was.$1 + show.stars, was.$2 + show.energy, was.$3 + show.gems),
        );
        if (show.boost case final k?) {
          expect(g.boostLeft(k), GameState.guestBoost);
        }
        seen[f.id] = (
          show.boost,
          show.energy,
          show.stars ~/ g.guestStars,
          show.gems,
        );
      }
      expect(seen, {
        'visitor': (BoostKind.coins, 0, 1, 0),
        'yuja': (null, GameState.guestEnergy, 1, 0),
        'jasmine': (null, 0, GameState.guestStarTimes, 0),
        'clove': (null, 0, 1, GameState.guestGems),
      });
    });

    test('카드: 열에 하나, 그 손님의 없는 카드가 먼저, 다 모으면 보통 카드. 껐다 켜도 같은 카드', () {
      addTearDown(() => Tuning.guestCardRate = 0.1);
      GameState at(String id, int seed) => make(seed: seed)
        ..guestStep = GameState.guestTales
        ..guestId = id;
      // 확률
      var n = 0;
      final g = at('yuja', 5);
      for (var i = 0; i < 1500; i++) {
        meet(g);
        if (g.guestCard != null) fail('받은 뒤에는 남지 않는다');
        g.nextVisitorAt = now;
        play(g, const Duration(minutes: 9), step: const Duration(minutes: 1));
        if (g.guestCard != null) n++;
        g.claimVisitor(withAd: false);
      }
      expect(n / 1500, closeTo(0.1, 0.03));
      expect(g.cards, isEmpty); // 그냥 받기에는 카드가 없다

      Tuning.guestCardRate = 1;
      final h = make()..guestStep = GameState.guestTales;
      final got = <String, List<CardGrade>>{};
      while (got.values.fold(0, (a, b) => a + b.length) < 16) {
        now = now.add(const Duration(hours: 13));
        h.tick(1);
        play(h, const Duration(minutes: 9), step: const Duration(minutes: 1));
        final c = h.guestCard!;
        final b = make()..load(h.encode());
        expect(b.guestCard!.key, c.key);
        final mine = got[h.guestId] ??= [];
        if (mine.length < 4) {
          expect(c.friend, h.guestId);
          expect(mine, isNot(contains(c.grade)));
          mine.add(c.grade);
        } else {
          expect(Friends.guests.any((f) => f.id == c.friend), isFalse);
        }
        final had = h.cards[c.key] ?? 0;
        expect(h.claimVisitor(withAd: true)!.card, c);
        expect(h.cards[c.key], had + 1);
      }
      expect(got.length, 4);
      for (final f in Friends.guests) {
        for (final c in PhotoCards.guest(f.id)) {
          expect(PhotoCard.parse(c.key)!.key, c.key);
          expect(
            File('assets/art/friends/${c.friend}_${c.pose}.webp').existsSync(),
            isTrue,
          );
        }
      }
    });

    test('카드 효과 글자: 더한 값이 딱 떨어져도 점이 남지 않는다', () {
      for (final (v, t) in [
        (0.0, '+0%'),
        (0.002, '+0.2%'),
        (0.0025, '+0.25%'),
        (0.01, '+1%'),
        (0.0400000001, '+4%'),
        (0.0399999999, '+4%'),
        (0.039, '+3.9%'),
        (0.1, '+10%'),
        (0.2000001, '+20%'),
        (0.125, '+12.5%'),
        (1.0, '+100%'),
      ]) {
        expect(cardFxValue(CardEffect.coins, v), t);
      }
      expect(cardWho(PhotoCards.guest('yuja').first), isNot(contains('·')));
    });

    test('예전 저장(로즈힙을 이미 여러 번 만남)도 첫 편부터, 망가진 값은 바로잡는다', () {
      final j = jsonDecode(make().encode()) as Map<String, dynamic>
        ..['visitorNext'] = now
            .add(const Duration(days: 400))
            .millisecondsSinceEpoch;
      final g = make()..load(jsonEncode(j));
      expect(g.guestStep, 0);
      expect(
        g.nextVisitorAt.difference(now),
        lessThan(const Duration(hours: 13)),
      );
      final b = make()..load(jsonEncode({...j, 'guestStep': 99}));
      expect(b.guestStep, GameState.guestTales);
    });
  });

  group('이야기', () {
    test('열두 장면이 차례대로 있고, 말하는 친구가 무대에 있고, 그림이 모두 있다', () {
      expect(
        [for (final s in guestScenes) s.key],
        [
          for (var i = 0; i < GameState.guestTales; i++)
            GameState.guestSceneOf(i),
        ],
      );
      final all = [
        for (final s in [...smallScenes, ...laterScenes, ...guestScenes]) s.key,
      ];
      expect(all.toSet().length, all.length);
      for (final f in Friends.guests) {
        for (final p in ['idle', 'walk', 'happy', 'wave', 'sleep', 'gift']) {
          expect(
            File('assets/art/friends/${f.id}_$p.webp').existsSync(),
            isTrue,
            reason: '${f.id} $p',
          );
        }
      }
      // 처음부터 만나는 다섯 친구만 나온다: 아직 못 만난 친구가 먼저 나오지 않게
      const known = {'bori', 'dubu', 'kwak', 'nabi', 'dotori'};
      for (final (n, s) in guestScenes.indexed) {
        final guests = {
          for (final f in Friends.guests.take(n ~/ GameState.guestParts + 1))
            f.id,
        };
        expect(s.stage!.length, s.speakers.length, reason: s.key);
        expect(s.camera!.length, s.speakers.length, reason: s.key);
        expect(
          File('assets/art/areas/${s.area}_bg.webp').existsSync(),
          isTrue,
          reason: s.key,
        );
        for (final (i, cut) in s.stage!.indexed) {
          final why = '${s.key} $i';
          // '' = 해설
          if (s.speakers[i].isNotEmpty) {
            expect(
              cut.any((it) => it.id == s.speakers[i]),
              isTrue,
              reason: why,
            );
          }
          for (final it in cut) {
            if (!it.isFriend) {
              expect(File(it.artOf('').path).existsSync(), isTrue, reason: why);
              continue;
            }
            expect(
              known.contains(it.id) || guests.contains(it.id),
              isTrue,
              reason: '$why ${it.id}',
            );
            for (final p in it.poses) {
              expect(
                File('assets/art/friends/${it.id}_$p.webp').existsSync(),
                isTrue,
                reason: '$why ${it.id} $p',
              );
            }
          }
        }
      }
    });

    for (final l in langs) {
      testWidgets('글이 모두 있고 360 폭 대화창에서 석 줄을 넘지 않는다: $l', (tester) async {
        await tester.runAsync(() async {
          for (final (family, file) in [
            ('Jua', 'assets/fonts/Jua.ttf'),
            ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
            ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
          ]) {
            await (FontLoader(family)..addFont(rootBundle.load(file))).load();
          }
          await L10n.instance.init();
          await L10n.instance.setLanguage(l);
        });
        final d = texts[l]!;
        final bad = <String>[];
        void fit(String key, double size, double width, int max) {
          final t = d[key];
          if (t is! String || t.trim().isEmpty) return bad.add('$key 없음');
          final style = appFontStyle(TextStyle(fontSize: size, height: 1.4));
          final n = proseLayout(
            keepBreaks(t),
            style,
            width,
            TextScaler.noScaling,
          ).split('\n');
          if (n.length > max) bad.add('$key ${n.join(' / ')}');
        }

        for (final s in guestScenes) {
          for (var i = 0; i < s.speakers.length; i++) {
            fit('${s.prefix}.$i', 17, 286, 3);
          }
          for (final k in ['${s.prefix}.t', s.goKey!]) {
            if ((d[k] as String).length > 32) bad.add('$k ${d[k]}');
          }
        }
        fit('guest.visitor.0.0b', 17, 286, 3);
        for (final f in Friends.guests) {
          fit('friend.${f.id}.name', 17, 200, 1);
          for (var i = 0; i < 3; i++) {
            fit('guest.say.${f.id}.$i', 15, 250, 3);
            fit('guest.open.${f.id}.$i', 15, 250, 3);
          }
          for (var i = 0; i < 2; i++) {
            fit('guest.bye.${f.id}.$i', 15, 250, 3);
          }
        }
        for (final k in ['guest.gift', 'guest.tales']) {
          if (!(d[k] as String).contains('{name}')) bad.add(k);
        }
        expect(bad, isEmpty, reason: bad.join('\n'));
      });
    }
  });
}
