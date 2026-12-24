import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

/// D-283: 1~6장 첫 만남 장면 (화면 가득한 이야기 장면) · 일기 다시 보기.
void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    Garden.visited = [];
  });
  tearDown(() => Garden.ready = readyBefore);

  test('2~6장 구역에 처음 들어오면 그 장 첫 만남, 보고 나면 다시 안 나온다', () {
    final g = GameState(random: Random(1), clock: () => DateTime(2027, 1, 15));
    for (final (i, k) in [
      (1, 'meet:2'),
      (2, 'meet:3'),
      (3, 'meet:4'),
      (4, 'meet:5'),
      (5, 'meet:6'),
    ]) {
      g.currentArea = i;
      expect(g.pendingScene, k, reason: Garden.areaAt(i).id);
      g.markReunionSeen(k);
      expect(g.needsReunion, isFalse);
    }
    // 1장 앞마당은 튜토리얼 끝 첫 만남이 맡는다
    g.currentArea = 0;
    expect(g.pendingScene, isNull);
  });

  test('모든 장면 키에 장면이 있고, 일기 페이지 순서와 장이 맞다', () {
    for (final k in GameState.chapterScenes.values) {
      expect(TalkScene.byKey(k), isNotNull, reason: k);
    }
    expect(TalkScene.byKey('meet:1'), isNotNull);
    expect(TalkScene.forDiaryPage(0)!.key, 'meet:1');
    expect(TalkScene.forDiaryPage(6)!.key, 'reunion:7');
    expect(TalkScene.forDiaryPage(8)!.key, 'meet:9');
    for (final s in TalkScene.all) {
      expect(Garden.byId(s.area).id, s.area, reason: s.key);
      for (final f in s.speakers) {
        expect(s.focus.containsKey(f), isTrue, reason: '${s.key} $f');
      }
    }
  });

  test('6개 언어 모두 대사 · 제목 · 버튼이 있다', () {
    for (final l in ['ko', 'en', 'es', 'id', 'ja', 'vi', 'de', 'tr']) {
      final d = jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final s in TalkScene.all) {
        for (final k in [
          '${s.prefix}.t',
          for (var i = 0; i < s.speakers.length; i++) '${s.prefix}.$i',
          ?s.goKey,
        ]) {
          expect(d[k], isA<String>(), reason: '$l $k');
        }
        // 제목은 리본에 글자를 줄이지 않고 들어가게
        expect(
          (d['${s.prefix}.t'] as String).length,
          lessThanOrEqualTo(25),
          reason: '$l ${s.prefix}.t',
        );
      }
      expect(d['story.skip'], isA<String>());
      expect(d['story.replay'], isA<String>());
    }
  });
}
