import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

/// D-317 구역 중간 이야기: 연못 3개째 · 5개째 · 완성.
void main() {
  GameState pond() =>
      GameState(random: Random(3), clock: () => DateTime(2026, 12, 23, 10))
        ..tutorial = 99
        ..currentArea = 1
        ..areaBest = 1
        ..level = 9
        ..stars = 100000
        ..diaryFound.add(0)
        ..friends.add('dubu')
        ..eventStorySeen.addAll(['meet:1', 'scrap', 'meet:2']);

  test('세 번째 · 다섯 번째 장식에 차례로 나오고, 본 장면은 다시 안 나온다', () {
    final g = pond();
    g.placeDecor(0);
    g.placeDecor(1);
    expect(g.midDue, isNull);
    g.placeDecor(2);
    expect(g.midDue, 'mid:pond:1');
    g.markEventStorySeen('mid:pond:1');
    expect(g.midDue, isNull);
    g.placeDecor(3);
    expect(g.midDue, isNull);
    g.placeDecor(4);
    expect(g.midDue, 'mid:pond:2');
    g.markEventStorySeen('mid:pond:2');
    expect(g.midDue, isNull);
  });

  test('못 본 장면이 밀려 있으면 앞 장면부터, 다 꾸미면 중간 장면은 건너뛴다', () {
    final g = pond();
    for (var i = 0; i < 6; i++) {
      g.placeDecor(i);
    }
    expect(g.midDue, 'mid:pond:1');
    final events = <GameEvent>[];
    final sub = g.events.listen(events.add);
    g.placeDecor(6);
    g.placeDecor(7);
    expect(g.areaFull, isTrue);
    expect(g.diaryFound, contains(1));
    expect(g.midDue, isNull);
    sub.cancel();
  });

  test('저장하고 불러와도 본 장면이 남는다', () {
    final g = pond();
    for (var i = 0; i < 3; i++) {
      g.placeDecor(i);
    }
    g.markEventStorySeen('mid:pond:1');
    final back = GameState(clock: () => DateTime(2026, 12, 23, 10))
      ..loadJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
    expect(back.midDue, isNull);
    expect(back.eventStorySeen, contains('mid:pond:1'));
  });

  test('표의 장면이 모두 있고 줄 수 · 그림 · 6개 언어 글이 맞다', () {
    final keys = [
      for (final e in GameState.midScenes.entries)
        for (final (n, k) in e.value) ...[
          if (n > 0 && n < Garden.byId(e.key).decor.length) k,
        ],
      ...GameState.endScenes.values,
    ];
    expect(keys.toSet(), {for (final s in TalkScene.mids) s.key});
    for (final s in TalkScene.mids) {
      final n = s.speakers.length;
      expect(s.camera?.length ?? n, n, reason: s.key);
      expect(s.stage?.length ?? n, n, reason: s.key);
      expect(s.pictures?.length ?? n, n, reason: s.key);
      for (final it in [...?s.stage?.expand((x) => x)]) {
        if (it.id.startsWith('*')) continue;
        final f = 'assets/art/friends/${it.id}_${it.pose}.webp';
        expect(File(f).existsSync(), isTrue, reason: f);
      }
    }
    for (final l in ['ko', 'en', 'ja', 'es', 'vi', 'id']) {
      final d = jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final s in TalkScene.mids) {
        for (final k in [
          '${s.prefix}.t',
          for (var i = 0; i < s.speakers.length; i++) '${s.prefix}.$i',
          s.goKey!,
        ]) {
          expect(d[k], isA<String>(), reason: '$l $k');
        }
      }
      // 장면에서 읽는 일기 = 일기장의 둘째 장 그대로
      String flat(Object? x) => '$x'.replaceAll(RegExp(r'\s'), '');
      expect(
        [for (var i = 1; i <= 3; i++) flat(d['story.pondEnd.$i'])].join(),
        flat(d['diary.p1']),
        reason: l,
      );
    }
  });
}
