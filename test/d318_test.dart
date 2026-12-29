import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/ui/story_scenes.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';

/// D-318 모든 장의 중간 · 마무리 이야기 (2 ~ 12장 + 끝 이야기).
void main() {
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  final texts = {
    for (final l in langs)
      l: jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>,
  };
  final scenes = [...TalkScene.mids, ...laterMeets, ...laterMids];

  bool art(String path) => File('assets/art/$path').existsSync();

  setUp(() {
    Garden.ready = (_) => true;
    Tuning.orchardOpen = Tuning.forestOpen = Tuning.cloudOpen = true;
  });
  tearDown(() {
    Garden.ready = (a) => Garden.areas.indexOf(a) < Garden.coreAreas;
    Tuning.orchardOpen = Tuning.forestOpen = Tuning.cloudOpen = false;
  });

  test('2 ~ 9장: 셋째 · 다섯째 장식과 완성에 그 장의 장면이 나온다', () {
    for (var a = 1; a < 9; a++) {
      final id = Garden.areaAt(a).id;
      final g =
          GameState(random: Random(a), clock: () => DateTime(2027, 2, 1, 10))
            ..tutorial = 99
            ..currentArea = a
            ..areaBest = a
            ..level = 40
            ..stars = 1000000
            ..diaryFound.addAll([for (var i = 0; i < a; i++) i])
            ..eventStorySeen.addAll([
              'scrap',
              ...GameState.chapterScenes.values,
            ]);
      final seen = <String>[];
      for (var i = 0; i < 8; i++) {
        g.placeDecor(i);
        final k = g.midDue;
        if (k != null) {
          seen.add('${i + 1}:$k');
          g.markEventStorySeen(k);
        }
      }
      expect(seen, ['3:mid:$id:1', '5:mid:$id:2'], reason: id);
      expect(g.diaryFound, isNot(contains(a)), reason: id);
      g.buildLandmark(a); // 랜드마크까지 세워야 완성 (D-394)
      expect(g.diaryFound, contains(a), reason: id);
      expect(TalkScene.byKey(GameState.endScenes[id]!), isNotNull);
    }
  });

  test('표에 적힌 장면과 만든 장면이 같다', () {
    expect(
      {
        for (final l in GameState.midScenes.values)
          for (final (_, k) in l) k,
        ...GameState.endScenes.values,
        ...GameState.epilogue,
        ...GameState.bloomScenes,
        'meet:10',
        'meet:11',
        'meet:12',
      },
      {for (final s in scenes) s.key},
    );
    expect(scenes.map((s) => s.key).toSet().length, scenes.length);
  });

  test('일기장 다시 보기: 장마다 첫 만남부터 마무리까지, 12장은 끝 이야기까지', () {
    expect(TalkScene.forDiaryPage(2)!.chapter(null), [
      'meet:3',
      'mid:greenhouse:1',
      'mid:greenhouse:2',
      'end:greenhouse',
    ]);
    expect(TalkScene.forDiaryPage(0)!.chapter(null), [
      'open',
      'meet:1',
      'scrap',
      'join',
    ]);
    expect(TalkScene.forDiaryPage(11)!.chapter(null), [
      'meet:12',
      'mid:hot_spring:1',
      'mid:hot_spring:2',
      'end:hot_spring',
      ...GameState.epilogue,
    ]);
    expect(TalkScene.forDiaryPage(12), isNull);
    for (var p = 0; p < 12; p++) {
      for (final k in TalkScene.forDiaryPage(p)!.chapter(null)) {
        expect(TalkScene.byKey(k), isNotNull, reason: k);
      }
    }
  });

  test('줄 수가 맞고, 그림 · 소품 · 친구 자세가 모두 있다', () {
    for (final s in scenes) {
      final n = s.speakers.length;
      // 마무리 장면은 약속을 지키는 순간까지 보여 주느라 두 줄 더 길 수 있다 (D-358)
      final most = s.key.startsWith('end:') ? 8 : 6;
      expect(n, inInclusiveRange(4, most), reason: s.key);
      expect(s.camera!.length, n, reason: s.key);
      expect(s.stage?.length ?? n, n, reason: s.key);
      expect(s.pictures?.length ?? n, n, reason: s.key);
      for (final p in s.pictures ?? const <String>[]) {
        if (p != garden) expect(art('story/$p.webp'), isTrue, reason: p);
      }
      for (final f in s.speakers.where((f) => f.isNotEmpty)) {
        expect(art('friends/${f}_happy.webp'), isTrue, reason: '${s.key} $f');
      }
      for (final it in [...?s.stage?.expand((x) => x)]) {
        if (it.id.startsWith('*')) continue;
        final i = it.id.indexOf(':');
        final paths = i < 0
            ? [for (final p in it.poses) 'friends/${it.id}_$p.webp']
            : [
                '${{'d': 'decor', 'i': 'items', 'k': 'icons', 'u': 'ui'}[it.id[0]]}/${it.id.substring(2)}.webp',
              ];
        for (final path in paths) {
          expect(art(path), isTrue, reason: '${s.key} $path');
        }
      }
    }
  });

  test('6개 언어 글이 모두 있고, 제목 · 버튼이 짧다', () {
    for (final l in langs) {
      final d = texts[l]!;
      for (final s in scenes) {
        for (var i = 0; i < s.speakers.length; i++) {
          final t = d['${s.prefix}.$i'];
          expect(t, isA<String>(), reason: '$l ${s.prefix}.$i');
          expect('\n'.allMatches(t as String).length, lessThan(2));
        }
        expect(
          (d['${s.prefix}.t'] as String).length,
          lessThanOrEqualTo(26),
          reason: '$l ${s.prefix}.t',
        );
        expect(
          (d[s.goKey!] as String).length,
          lessThanOrEqualTo(26),
          reason: '$l ${s.goKey}',
        );
      }
      for (var p = 9; p < 12; p++) {
        expect(d['diary.p$p'], isA<String>());
        expect(d['diary.p$p.t'], isA<String>());
      }
    }
  });

  test('1부 마무리에서 읽는 일기는 일기장 글 그대로이고, 끝 줄은 첫 일기와 같다', () {
    String flat(Object? x) => '$x'.replaceAll(RegExp(r'[\s“”„「」]'), '');
    for (final l in langs) {
      final d = texts[l]!;
      for (final (p, id) in [
        (1, 'pond'),
        (2, 'greenhouse'),
        (3, 'starry_hill'),
        (4, 'seaside'),
        (5, 'snow_village'),
      ]) {
        final s = TalkScene.byKey('end:$id')!;
        final read = [
          for (final (i, w) in s.speakers.indexed)
            if (w.isEmpty) flat(d['${s.prefix}.$i']),
        ].join();
        expect(read, flat(d['diary.p$p']), reason: '$l $id');
      }
      expect(
        flat(d['diary.p0']),
        startsWith(flat(d['story.ending3.3'])),
        reason: l,
      );
    }
  });

  for (final l in langs) {
    testWidgets('360 폭 대화창에서 석 줄 안: $l', (tester) async {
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
      // 360 - 바깥 24 - 테두리 6 - 안쪽 36
      const width = 286.0; // 여유 8
      final style = appFontStyle(const TextStyle(fontSize: 17, height: 1.6));
      final long = <String>[];
      for (final s in scenes) {
        for (final (i, w) in s.speakers.indexed) {
          final n = proseLayout(
            keepBreaks(texts[l]!['${s.prefix}.$i'] as String),
            style,
            width,
            TextScaler.noScaling,
          ).split('\n').length;
          if (n > (w.isEmpty ? 4 : 3)) long.add('${s.prefix}.$i $n줄');
        }
      }
      expect(long, isEmpty);
    });
  }
}
