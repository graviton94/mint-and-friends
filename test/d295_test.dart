import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-295: 1월 1일 온천 시작 점검 (12월엔 이벤트 없음 → 해가 바뀌는 순간 열림).
void main() {
  late DateTime now;
  setUp(() {
    EventPass.ready = (_) => true;
    EventPass.debugEvent = null;
  });
  GameState make() =>
      GameState(random: Random(5), clock: () => now)..areaBest = 1;

  test('12월 31일엔 없고, 1월 1일 0시가 지나면 켜 둔 채로도 온천이 열린다', () {
    now = DateTime(2026, 12, 31, 23, 59, 50);
    final g = make();
    expect(g.currentEvent, isNull);
    for (var i = 0; i < 30; i++) {
      g.debugQuest(QuestKind.merge);
    }
    now = DateTime(2027, 1, 1, 0, 0, 5);
    g.tick(1);
    expect(g.currentEvent?.id, 'onsen');
    expect(g.eventStep, 0);
    expect(
      g.questCount(QuestKind.merge),
      0,
      reason: '12월 31일 퀘스트는 1월 1일로 넘어오지 않는다',
    );
    expect(g.eventEnds, DateTime(2027, 2));
    expect(
      g.mail.where((m) => m.id.startsWith('event-left')),
      isEmpty,
      reason: '정산할 지난 이벤트가 없다',
    );
  });

  test('12월에 저장하고 1월에 켜도 온천이 처음부터', () {
    now = DateTime(2026, 12, 20, 10);
    final g = make();
    expect(g.currentEvent, isNull);
    now = DateTime(2027, 1, 3, 9);
    final g2 = GameState(random: Random(5), clock: () => now)
      ..loadJson(g.toJson());
    expect(g2.currentEvent?.id, 'onsen');
    expect(g2.eventStep, 0);
  });

  test('이벤트 · 이벤트 정원 문구가 6개 언어에 다 있다 (2월 코코아 정원 이름이 빠졌던 것)', () {
    for (final l in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
      final j = jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      final keys = <String>[
        for (final e in EventPass.events) ...[
          'event.name.${e.id}',
          'event.free.${e.id}',
          'event.outfit.${e.id}',
        ],
        for (final g in EventGardens.all) ...[
          'event.${g.event}.garden',
          'area.ev_${g.event}',
          for (final d in g.decor) 'decor.ev_${g.event}_${d.$1}',
        ],
      ];
      for (final k in keys) {
        expect((j[k] as String?)?.trim() ?? '', isNotEmpty, reason: '$l: $k');
      }
    }
  });
}
