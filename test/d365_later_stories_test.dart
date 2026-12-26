import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/later_scenes.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-365 친구 두 번째 이야기 (친구 레벨 45 · 50 · 55 · 60) 와 다시 찾은 정원 장면.
void main() {
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  final texts = {
    for (final l in langs)
      l: jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>,
  };
  bool art(String p) => File('assets/art/$p').existsSync();
  final gardens = [
    for (final a in Garden.areas)
      if (a.round == 1 && GameState.diaryAreas.contains(a.id)) a,
  ];

  group('장면', () {
    test('모든 친구의 두 번째 이야기 시작 · 완성과 모든 정원의 다시 찾은 장면이 있다', () {
      expect(Friends.all.length, 16);
      for (final f in Friends.all) {
        for (final part in [0, 3]) {
          final s = TalkScene.byKey('ep2:${f.id}:$part');
          expect(s, isNotNull, reason: '${f.id} $part');
          expect(s!.speakers, contains(f.id), reason: '${f.id} $part');
        }
      }
      expect(gardens.length, 12);
      for (final a in gardens) {
        expect(TalkScene.byKey('re:${a.id}')?.area, a.id, reason: a.id);
      }
      final keys = [
        for (final s in [...smallScenes, ...laterScenes]) s.key,
      ];
      expect(keys.toSet().length, keys.length);
      expect(laterScenes.length, 16 * 2 + 12);
    });

    test('줄 수가 맞고, 말하는 친구가 무대에 있고, 그림이 모두 있다', () {
      for (final s in laterScenes) {
        final n = s.speakers.length;
        expect(n, inInclusiveRange(3, 4), reason: s.key);
        expect(s.camera!.length, n, reason: s.key);
        expect(s.stage!.length, n, reason: s.key);
        expect(art('areas/${s.area}_bg.webp'), isTrue, reason: s.key);
        for (final p in s.set?.pieces ?? const []) {
          expect(
            File('assets/art/decor/${p.id.substring(2)}.webp').existsSync(),
            isTrue,
            reason: '${s.key} ${p.id}',
          );
        }
        for (final (i, cut) in s.stage!.indexed) {
          expect(
            cut.any((it) => it.id == s.speakers[i]),
            isTrue,
            reason: '${s.key} $i',
          );
          for (final it in cut) {
            final why = '${s.key} $i ${it.id}';
            if (!it.isFriend) {
              expect(File(it.artOf('').path).existsSync(), isTrue, reason: why);
              continue;
            }
            for (final p in it.poses) {
              expect(art('friends/${it.id}_$p.webp'), isTrue, reason: why);
            }
            // 친구가 화면 끝에 잘리지 않는다
            expect(it.x - it.w / 2, greaterThan(-.05), reason: why);
            expect(it.x + it.w / 2, lessThan(1.05), reason: why);
          }
        }
      }
    });

    test('6개 언어 글이 모두 있고, 제목 · 단추가 짧고, 빈칸 이름이 같다', () {
      final want = {
        for (final k in texts['ko']!.keys)
          if (k.startsWith(RegExp(r'(ep2|eps2|re)\.'))) k,
      };
      expect(want.length, 16 * 3 + 16 * 6 + 12 + 39 + 3);
      for (final l in langs) {
        final d = texts[l]!;
        for (final k in want) {
          expect(d[k], isA<String>(), reason: '$l $k');
          expect((d[k] as String).trim(), isNotEmpty, reason: '$l $k');
        }
        for (final s in laterScenes) {
          for (var i = 0; i < s.speakers.length; i++) {
            final t = d['${s.prefix}.$i'] as String;
            expect('\n'.allMatches(t).length, 1, reason: '$l ${s.prefix}.$i');
          }
          final title = d[s.titleKey ?? '${s.prefix}.t'] as String;
          expect(title.length, lessThanOrEqualTo(26), reason: '$l ${s.key}');
          expect((d[s.goKey!] as String).length, lessThanOrEqualTo(26));
        }
        expect(d['ep2.soon'], contains('{n}'), reason: l);
      }
    });

    for (final l in langs) {
      testWidgets('360 폭 대화창에서 정한 두 줄 그대로: $l', (tester) async {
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
        const width = 286.0; // 360 - 바깥 24 - 테두리 6 - 안쪽 36 - 여유 8
        final style = appFontStyle(const TextStyle(fontSize: 17, height: 1.6));
        final long = <String>[];
        for (final s in laterScenes) {
          for (var i = 0; i < s.speakers.length; i++) {
            final t = texts[l]!['${s.prefix}.$i'] as String;
            final n = proseLayout(
              keepBreaks(t),
              style,
              width,
              TextScaler.noScaling,
            ).split('\n');
            if (n.length > 2) long.add('${s.prefix}.$i ${n.join(' / ')}');
            for (final line in n) {
              final tp = TextPainter(
                text: TextSpan(text: line, style: style),
                textDirection: TextDirection.ltr,
              )..layout();
              if (tp.width > width) {
                long.add('${s.prefix}.$i $line ${tp.width.round()}');
              }
            }
          }
        }
        // 친구 레벨 물음표 안내도 정한 석 줄 그대로 (위 말풍선 안쪽 279 에서 여유 7)
        final hint = tr('hint.friendStory', {
          'a': GameState.episodeLevels.join(' · '),
          'c': GameState.episodeLevels2.join(' · '),
          'b': [for (final x in GameState.letters.values) x.$1].join(' · '),
        });
        expect(hint, isNot(contains('{')));
        for (final line in hint.split('\n')) {
          final tp = TextPainter(
            text: TextSpan(
              text: line,
              style: appFontStyle(const TextStyle(fontSize: 15)),
            ),
            textDirection: TextDirection.ltr,
          )..layout();
          if (tp.width > 272) long.add('$line ${tp.width.round()}');
        }
        expect(long, isEmpty, reason: long.join('\n'));
      });
    }
  });

  group('친구 두 번째 이야기', () {
    var now = DateTime(2026, 12, 24, 10);
    final log = <GameEvent>[];
    GameState make() {
      final g = GameState(random: Random(3), clock: () => now)
        ..tutorial = 99
        ..level = 90
        ..coins = 1e30;
      g.stats[Stat.orders] = 100;
      g.events.listen(log.add);
      return g;
    }

    setUp(() {
      now = DateTime(2026, 12, 24, 10);
      log.clear();
    });

    Future<List<EpisodeEvent>> parts() async {
      await pumpEventQueue();
      final out = log.whereType<EpisodeEvent>().toList();
      log.clear();
      return out;
    }

    test('첫 이야기를 끝낸 친구만, 레벨 45 · 50 · 55 · 60 에 하나씩', () async {
      final g = make()..episodesDone.add('bori');
      await parts();
      final e0 = g.energy;
      final seen = <(int, int, bool, bool)>[];
      for (var lv = 40; lv <= 70; lv++) {
        g.friendLevels['bori'] = lv;
        for (var i = 0; i < 3; i++) {
          g.debugEpisode('bori'); // 부탁을 아무리 많이 해도 레벨이 먼저
          for (final e in await parts()) {
            seen.add((lv, e.step, e.done, e.second));
          }
        }
        now = now.add(const Duration(hours: 2));
      }
      expect(seen, [
        (45, 0, false, true),
        (50, 1, false, true),
        (55, 2, false, true),
        (60, 3, true, true),
      ]);
      expect(g.energy, e0 + GameState.episodeReward.energy);
      expect(g.nextEpisodeLevel('bori'), isNull);
    });

    test('레벨이 이미 높아도 첫 이야기부터, 한 시간에 한 토막', () async {
      final g = make()..friendLevels['bori'] = 60;
      await parts();
      final seen = <(int, bool)>[];
      for (var i = 0; i < 20; i++) {
        g.debugEpisode('bori');
        g.debugEpisode('bori');
        for (final e in await parts()) {
          seen.add((e.step, e.second));
        }
        now = now.add(GameState.episodeGap);
      }
      expect(seen, [
        for (final second in [false, true])
          for (var step = 0; step < 4; step++) (step, second),
      ]);
    });

    test('다음 레벨 안내가 두 번째 이야기로 이어진다', () {
      final g = make();
      expect(g.nextEpisodeLevel('bori'), 2);
      g.episodesDone.add('bori');
      expect(g.nextEpisodeLevel('bori'), 45);
      g.episodeParts2['bori'] = 2;
      expect(g.nextEpisodeLevel('bori'), 55);
    });

    test('저장하고 불러와도 이어지고, 예전 저장은 처음부터 열린다', () async {
      final g = make()
        ..episodesDone.add('bori')
        ..friendLevels['bori'] = 52;
      g.debugEpisode('bori');
      now = now.add(GameState.episodeGap);
      g.debugEpisode('bori');
      expect(g.episodeParts2, {'bori': 2});
      final h = make()..loadJson(jsonDecode(jsonEncode(g.toJson())));
      expect(h.episodeParts2, {'bori': 2});
      expect(h.nextEpisodeLevel('bori'), 55);
      // 1.2.5 까지의 저장: 새 칸이 없다
      final old = g.toJson()..remove('epParts2');
      final o = make()..loadJson(jsonDecode(jsonEncode(old)));
      expect(o.episodeParts2, isEmpty);
      expect(o.nextEpisodeLevel('bori'), 45);
      // 이상한 값이 와도 멈추지 않는다
      final bad = g.toJson()..['epParts2'] = {'bori': 99, 'dubu': 'x'};
      final b = make()..loadJson(jsonDecode(jsonEncode(bad)));
      expect(b.episodeParts2, {'bori': 4});
      expect(b.nextEpisodeLevel('bori'), isNull);
    });
  });

  test('다시 찾은 정원 장면은 정원마다 한 번, 순환 · 졸업 정원에는 없다', () {
    final g = GameState(random: Random(3));
    // 열두 정원을 다 지나온 순서
    final was = Garden.visited;
    addTearDown(() => Garden.visited = was);
    Garden.visited = [for (final a in gardens) a.id];
    final seen = <String>[];
    for (var i = 0; i < 30; i++) {
      final a = Garden.areaAt(i);
      if (a.round != 1) {
        expect(g.revisitDue(i), isNull, reason: '$i ${a.id}');
        continue;
      }
      final key = g.revisitDue(i);
      expect(key, 're:${a.id}');
      expect(TalkScene.byKey(key!), isNotNull);
      g.eventStorySeen.add(key);
      expect(g.revisitDue(i), isNull);
      seen.add(key);
    }
    expect(seen.length, 12);
    expect(g.revisitDue(FieldGarden.view), isNull);
  });

  testWidgets('재단장한 뒤 정원을 다시 완성하면: 축하 → 짧은 장면 → 길 놓기를 누르면 다음 정원 가는 길', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    final last = Garden.areaAt(0).decor.length - 1;
    final now = DateTime(2026, 12, 24, 12);
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 30
      ..boostTrialOffered = true
      ..renewCount = 1
      ..areaBest = 8
      ..landmarks[0] = 1
      ..placed = {for (var i = 0; i < last; i++) i};
    g.stats[Stat.daysPlayed] = 40;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.diaryFound.addAll([for (var i = 0; i < 9; i++) i]);
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
    g.eventStorySeen.addAll([
      'scrap',
      for (var i = 0; i < 12; i++) 'meet:$i',
      for (final k in GameState.midScenes.values)
        for (final (_, x) in k) x,
    ]);
    g.orders.clear();
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          game: g,
          ads: AdsService(isAdFree: () => false),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    Future<void> pumps(int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    Finder says(String s) => find.byWidgetPredicate((w) {
      final x = switch (w) {
        Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
        RichText(:final text) => text.toPlainText(),
        _ => null,
      };
      return x != null && x.replaceAll('\u2060', '').contains(s);
    });

    await pumps(16);
    g.stars = 1000000;
    expect(g.placeDecor(last), isTrue);
    await pumps(60);
    expect(says('완성!'), findsWidgets);
    await t.tap(says('좋아!').hitTestable().first);
    await pumps(8);
    final talk = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_TalkView',
    );
    expect(talk, findsOneWidget);
    expect(says(texts['ko']!['re.yard.t'] as String), findsWidgets);
    Navigator.of(t.element(talk)).pop(true); // 끝까지 봤다
    await pumps(8);
    expect(talk, findsNothing);
    expect(g.eventStorySeen, contains('re:yard'));
    expect(g.revisitDue(0), isNull);
    // 완성한 정원에 머문다 (D-403): 다음 정원 창은 '길 놓기'를 눌러야 뜬다
    expect(find.byType(RichDialog), findsNothing);
    await pumps(20);
    expect(find.byType(RichDialog), findsNothing);
    await t.tap(says('길 놓기').hitTestable().last);
    await pumps(8);
    // 이어서 다음 정원 가는 길이 한 창에
    expect(find.byType(RichDialog), findsOneWidget);
    await t.tap(says('길 놓기').hitTestable().last);
    await pumps(30);
    expect(g.currentArea, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });
}
