import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/field_theme.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/sky.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/ui/garden/garden_scene.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/settings_kit.dart';

/// D-412: 열두 달 이벤트가 모두 들어감 (이야기 네 장면 · 대답 고르기 · 정원 말풍선 · 장식 · 효과 · 소리).
void main() {
  const langs = ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr'];
  final texts = {
    for (final l in langs)
      l: (jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map)
          .cast<String, String>(),
  };
  const acts = ['0', '1a', '1', '2'];

  test('한 해 열두 달이 차례대로 있고, 달마다 정원 · 옷 · 그림 · 글이 있다', () {
    expect(EventPass.events.map((e) => e.month), [
      for (var m = 1; m <= 12; m++) m,
    ]);
    for (final e in EventPass.events) {
      expect((e.souvenir == null) != (e.effect == null), isTrue);
      for (final p in [e.banner, e.badge]) {
        expect(File(p).existsSync(), isTrue, reason: p);
      }
      final g = EventGardens.of(e.id)!;
      expect(g.decor.length, 8);
      for (final act in acts) {
        expect(TalkScene.byKey('ev:${e.id}:$act'), isNotNull, reason: e.id);
      }
      for (final l in langs) {
        for (final k in [
          'event.name.${e.id}',
          'event.free.${e.id}',
          'area.ev_${e.id}',
          'outfit.${e.outfit}',
          for (final d in g.decor) 'decor.ev_${e.id}_${d.$1}',
        ]) {
          expect(texts[l]![k], isNotEmpty, reason: '$l $k');
        }
      }
    }
  });

  test('이벤트 장식은 모두 한 주제 이상에 어울린다', () {
    final none = [
      for (final g in EventGardens.all)
        for (final d in g.decor)
          if ('ev_${g.event}_${d.$1}' case final id
              when !FieldThemes.all.any((t) => t.fits(id)))
            id,
    ];
    expect(none, isEmpty);
  });

  test('대답 두 개와 이어지는 말이 8개 언어에 모두 있고 단추에 들어간다', () {
    var asked = 0;
    for (final s in smallScenes.where((s) => s.choiceAt != null)) {
      asked++;
      final last = s.speakers.length - 1;
      expect(s.choiceAt, last - 1, reason: s.key);
      for (final l in langs) {
        final d = texts[l]!;
        for (final c in ['c0', 'c1']) {
          final t = d['${s.prefix}.$c'];
          expect(t, isNotNull, reason: '$l ${s.prefix}.$c');
          expect(t!.length, lessThanOrEqualTo(18), reason: '$l $t');
        }
        expect(d['${s.prefix}.r1'], isNotEmpty, reason: '$l ${s.prefix}.r1');
        expect(d['${s.prefix}.r0'], d['${s.prefix}.$last'], reason: s.key);
        expect(d['${s.prefix}.c0'], isNot(d['${s.prefix}.c1']));
      }
    }
    expect(asked, greaterThanOrEqualTo(12));
  });

  test('이벤트 정원 말풍선: 달마다 친구 넷이 두 마디씩, 이야기가 풀리면 하지 않는다', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await L10n.instance.init();
    await L10n.instance.setLanguage('ko');
    for (final e in EventPass.events) {
      final who = {
        for (final k in texts['ko']!.keys)
          if (k.startsWith('evb.${e.id}.')) k.split('.')[2],
      };
      expect(who.length, 4, reason: e.id);
      for (final f in who) {
        expect(Friends.all.any((x) => x.id == f), isTrue, reason: f);
        final area = 'ev_${e.id}';
        final said = {
          for (final seen in [
            ['0'],
            ['0', '1a'],
            ['0', '1a', '1'],
          ])
            eventBubble(area, f, {for (final a in seen) '${e.id}:$a'}),
        };
        expect(said.length, 2, reason: '$area $f');
        expect(said, isNot(contains(null)));
        expect(eventBubble(area, f, {}), isNull);
        expect(eventBubble('pond', f, {'${e.id}:0'}), isNull);
        expect(
          eventBubble(area, f, {for (final a in acts) '${e.id}:$a'}),
          isNull,
        );
      }
    }
    expect(eventBubble('ev_onsen', 'dalong', {'onsen:0'}), isNull);
  });

  test('장면 소리: 이야기 소리는 모두 쓰이고, 줄 번호가 장면 안에 있다', () {
    final used = <Sfx>{};
    final around = <Around>{};
    for (final s in smallScenes) {
      expect(s.around.length, lessThanOrEqualTo(s.speakers.length));
      around.addAll(s.around.whereType<Around>());
      for (final MapEntry(key: row, value: cues) in s.cues.entries) {
        expect(row, inInclusiveRange(0, s.speakers.length - 1), reason: s.key);
        var at = 0.0;
        for (final (t, sound) in cues) {
          expect(t, greaterThanOrEqualTo(at), reason: '${s.key} $row');
          at = t;
          used.add(sound);
        }
      }
    }
    expect(used, containsAll(Sfx.values.where((s) => s.story)));
    expect(around, Around.values.toSet());
  });

  test('밤 그림 정원 · 눈 정원 · 바닷가의 하늘', () {
    // 2027년 겨울이어도 바닷가 이벤트 정원에는 눈이 오지 않는다
    expect(SkyClock.winterLook('ev_beach', null), isFalse);
    expect(SkyClock.winterLook('ev_snowfest', null), isTrue);
    expect(
      SkyClock.nightAreas,
      containsAll(['ev_meteor', 'ev_moon', 'ev_snowfest']),
    );
  });

  testWidgets('설정의 정원 효과: 이벤트 효과가 생기면 하나를 고른다', (t) async {
    t.view.physicalSize = const Size(360, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
    });
    final g = GameState(random: Random(1), clock: () => DateTime(2027, 4, 20));
    Future<void> open() async {
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showSettingsSheet(
                  c,
                  listen: g,
                  game: g,
                  version: '1',
                  accountSection: () => const SizedBox(),
                ),
                child: const Text('열기'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('열기'));
      await t.pumpAndSettle();
    }

    Finder button(String text) =>
        find.byWidgetPredicate((w) => w is SetButton && w.text == text);
    Finder section() =>
        find.byWidgetPredicate((w) => w is SetSection && w.title == '정원 효과');
    await open();
    expect(section(), findsNothing);
    g.effects.addAll([Starter.effect, 'rain']);
    g.effectOn = 'rain';
    await open();
    expect(section(), findsOneWidget);
    await t.tap(button('계절'));
    await t.pump();
    expect(g.effectOn, Starter.effect);
    await t.tap(button('봄비 물방울'));
    await t.pump();
    expect(g.effectOn, 'rain');
    await t.tap(button('끄기'));
    await t.pump();
    expect(g.effectOn, isNull);
  });

  testWidgets('코드로 그리는 효과를 그려도 오류가 없다', (t) async {
    for (final kind in ['rain', 'rainbow', 'meteor']) {
      final clock = ValueNotifier(0.0);
      await t.pumpWidget(
        CustomPaint(
          size: const Size(360, 480),
          painter: EventFxPainter(clock, () => clock.value, kind),
        ),
      );
      for (var i = 0; i < 40; i++) {
        clock.value += .4;
        await t.pump();
      }
      expect(t.takeException(), isNull, reason: kind);
    }
  });
}
