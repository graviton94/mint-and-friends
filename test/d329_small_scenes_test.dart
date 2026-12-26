import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';

/// D-329 초상화 + 한 줄이던 작은 창을 이야기 장면으로 (이벤트 · 친구 부탁 이야기 · 새 친구 · 졸업 정원).
void main() {
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  final texts = {
    for (final l in langs)
      l: jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>,
  };
  bool art(String p) => File('assets/art/$p').existsSync();

  test('이벤트 3막 · 모든 친구의 이야기 시작과 완성 · 새 친구 장면이 빠짐없이 있다', () {
    for (final e in EventPass.events) {
      for (var act = 0; act < 3; act++) {
        expect(TalkScene.byKey('ev:${e.id}:$act'), isNotNull, reason: e.id);
      }
    }
    for (final f in Friends.all) {
      expect(TalkScene.byKey('ep:${f.id}:0'), isNotNull, reason: f.id);
      expect(TalkScene.byKey('ep:${f.id}:3'), isNotNull, reason: f.id);
    }
    for (final a in Garden.areas) {
      for (final d in a.decor) {
        final f = d.bringsFriend;
        if (f == null || f == 'dubu') continue; // 세이지는 meet:1 로 만난다
        final s = TalkScene.byKey('join:$f');
        expect(s, isNotNull, reason: f);
        // 방금 꾸민 그 정원에서, 놓은 장식 옆에서 인사한다
        expect(s!.area, a.id, reason: f);
        expect(
          s.stage!.first.map((i) => i.id),
          contains('d:${d.id}'),
          reason: f,
        );
      }
    }
    expect(TalkScene.byKey('field'), isNotNull);
    final keys = [for (final s in smallScenes) s.key];
    expect(keys.toSet().length, keys.length);
  });

  // 로즈메리가 들려주는 해적 이야기는 이야기 속 모습을 보여 준다 (말하는 친구는 화면 밖)
  const toldOffStage = {
    'ev:beach:0': {2, 4},
    'ev:beach:1a': {3},
    'ev:beach:1': {0},
  };

  test('줄 수가 맞고, 그림 · 옷 · 배경이 모두 있다', () {
    for (final s in smallScenes) {
      final n = s.speakers.length;
      expect(n, inInclusiveRange(2, 7), reason: s.key);
      expect(s.camera!.length, n, reason: s.key);
      expect(s.stage!.length, n, reason: s.key);
      final event = EventGardens.all.where((g) => g.id == s.area).firstOrNull;
      expect(
        art('areas/${s.area}_bg.webp') &&
            (event != null || Garden.areas.any((a) => a.id == s.area)),
        isTrue,
        reason: '${s.key} ${s.area}',
      );
      for (final (i, cut) in s.stage!.indexed) {
        final pic = s.pictures?[i] ?? s.picture;
        if (pic != TalkScene.garden) {
          expect(art('story/$pic.webp'), isTrue, reason: pic);
          continue;
        }
        expect(
          // '' = 해설: 아무도 없는 무대일 수 있다. toldOffStage = 들려주는 이야기 속 장면
          s.speakers[i].isEmpty ||
              toldOffStage[s.key]?.contains(i) == true ||
              cut.any((it) => it.id == s.speakers[i]),
          isTrue,
          reason: '${s.key} $i: 말하는 친구가 무대에 없다',
        );
        for (final it in cut) {
          if (it.isFriend) {
            // 옷을 입었으면 그 옷의 기본 · 웃는 그림 (손 흔드는 그림이 없으면 기본 그림으로 선다)
            final who = it.look == null ? it.id : '${it.id}_${it.look}';
            for (final p in it.look == null ? it.poses : ['idle', 'happy']) {
              expect(art('friends/${who}_$p.webp'), isTrue, reason: s.key);
            }
            continue;
          }
          final path = it.artOf('').path;
          expect(File(path).existsSync(), isTrue, reason: '${s.key} $path');
        }
      }
    }
  });

  test('6개 언어 글이 모두 있고, 제목 · 버튼이 짧다', () {
    for (final l in langs) {
      final d = texts[l]!;
      for (final s in smallScenes) {
        for (var i = 0; i < s.speakers.length; i++) {
          final t = d['${s.prefix}.$i'];
          expect(t, isA<String>(), reason: '$l ${s.prefix}.$i');
          expect('\n'.allMatches(t as String).length, lessThan(2));
        }
        final title = s.titleKey == null
            ? d['${s.prefix}.t'] as String
            : (d[s.titleKey!] as String).replaceAll(
                '{name}',
                d['friend.${s.titleFriend}.name'] as String,
              );
        expect(title.length, lessThanOrEqualTo(26), reason: '$l ${s.key}');
        expect((d[s.goKey!] as String).length, lessThanOrEqualTo(26));
      }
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
      const width = 286.0; // 360 - 바깥 24 - 테두리 6 - 안쪽 36 - 여유 8
      final style = appFontStyle(const TextStyle(fontSize: 17, height: 1.6));
      final long = <String>[];
      for (final s in smallScenes) {
        for (var i = 0; i < s.speakers.length; i++) {
          final n = proseLayout(
            keepBreaks(texts[l]!['${s.prefix}.$i'] as String),
            style,
            width,
            TextScaler.noScaling,
          ).split('\n');
          if (n.length > 3) long.add('${s.prefix}.$i ${n.join(' / ')}');
          // 일본어는 빈칸이 없어 계산이 줄을 못 나눈다: 정한 줄이 한 줄에 들어가야 한다
          for (final line in l == 'ja' ? n : const <String>[]) {
            final tp = TextPainter(
              text: TextSpan(text: line, style: style),
              textDirection: TextDirection.ltr,
            )..layout();
            if (tp.width > width) long.add('${s.prefix}.$i $line');
          }
        }
      }
      expect(long, isEmpty, reason: long.join('\n'));
    });
  }
}
