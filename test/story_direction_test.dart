import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/story_voice.dart';
import 'package:mint_and_friends/ui/small_scenes.dart';
import 'package:mint_and_friends/ui/story_fx.dart';
import 'package:mint_and_friends/ui/story_talk.dart';
import 'package:mint_and_friends/ui/widgets/typed_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 이야기 연출: 줄마다 행동 → 말, 누르면 바로 넘어가고, 움직임 줄이기에서는 가만히.
void main() {
  final directed = [
    for (final s in smallScenes)
      if (s.key.startsWith('ev:onsen:')) s,
  ];

  test('온천 네 장면: 물건은 화면 안에 멈추고, 연기는 늦지 않게 시작해 4초 안에 끝난다', () {
    expect(directed.length, 4);
    for (final s in directed) {
      for (final (i, cut) in s.stage!.indexed) {
        for (final it in cut) {
          final why = '${s.key} $i ${it.id}';
          if (it.keys.isNotEmpty) {
            final end = stageSpot(it.keys, 99);
            expect(it.x + end.dx, inInclusiveRange(.04, .97), reason: why);
            expect(it.y + end.dy, inInclusiveRange(.3, .97), reason: why);
            expect(end.op, 1, reason: why);
            for (var n = 1; n < it.keys.length; n++) {
              expect(
                it.keys[n].at,
                greaterThan(it.keys[n - 1].at),
                reason: why,
              );
            }
            if (it.loop == 0) {
              expect(it.delay + it.keys.last.at, lessThan(4), reason: why);
            }
          }
          // 말하는 친구는 서자마자 움직이거나, 늦어도 1.8초에 첫 연기를 한다
          if (it.id == s.speakers[i] && it.beats.isNotEmpty) {
            expect(
              it.move != StageMove.still || it.beats.first.at <= 1.8,
              isTrue,
              reason: why,
            );
          }
          for (final b in it.beats) {
            expect(b.at, lessThanOrEqualTo(4), reason: why);
          }
        }
      }
      for (final list in s.cues.values) {
        for (final (at, _) in list) {
          expect(at, inInclusiveRange(0, 4), reason: s.key);
        }
      }
    }
  });

  test('무대에는 원래 게임에 있던 그림만 선다 (장면용으로 새로 그린 물건 없음)', () {
    const known = {
      'd:ev_onsen_pool',
      'd:ev_onsen_tea',
      'd:ev_onsen_yuzu',
      'd:ev_onsen_snowbunny',
      'k:invite',
      'k:heart',
    };
    for (final s in directed) {
      for (final it in s.stage!.expand((c) => c)) {
        if (!it.isFriend) expect(known, contains(it.id), reason: s.key);
      }
    }
    final drawn = Directory('assets/art/story')
        .listSync()
        .where((f) => f.uri.pathSegments.last.startsWith('st_'));
    expect(drawn, isEmpty);
  });

  test('떨어지고 날아가는 길은 끝 자리에 정확히 닿는다', () {
    const keys = [
      StageKey(0, 0, -.4, op: 0),
      StageKey(.5, 0, 0, ease: StageEase.fall),
      StageKey(1, .2, 0, ease: StageEase.arc, high: .2),
    ];
    expect(stageSpot(keys, .4999).dy, closeTo(0, .01));
    expect(stageSpot(keys, .75).dy, closeTo(-.2, .001));
    final end = stageSpot(keys, 1.2);
    expect((end.dx, end.dy), (.2, 0));
    expect(end.land, closeTo(.2, 1e-9));
  });

  test('말하는 시간은 1.7초를 넘지 않고, 모든 친구의 말소리 파일이 있다', () {
    expect(TypedText.time('응!').inMilliseconds, 320);
    expect(TypedText.time('가' * 300).inMilliseconds, 1700);
    for (final f in Friends.all) {
      expect(
        File('assets/${StoryVoice.assetOf(f.id)}').existsSync(),
        isTrue,
        reason: f.id,
      );
    }
  });

  Future<bool Function()> open(
    WidgetTester t,
    TalkScene s, {
    bool still = false,
  }) async {
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
    });
    var closed = false;
    await t.pumpWidget(
      MaterialApp(
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: still),
          child: child!,
        ),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => showTalkScene(c, s).then((_) => closed = true),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    for (var n = 0; n < 8; n++) {
      await t.runAsync(() => Future<void>.delayed(Duration.zero));
      await t.pump(const Duration(milliseconds: 100));
    }
    return () => closed;
  }

  for (final still in [false, true]) {
    testWidgets('연기 도중에 눌러도 바로 넘어가고 닫힌다 (움직임 줄이기: $still)', (t) async {
      for (final s in directed) {
        final closed = await open(t, s, still: still);
        for (var i = 0; i < s.speakers.length - 1; i++) {
          expect(find.byType(TypedText), findsWidgets, reason: s.key);
          await t.tapAt(const Offset(180, 700));
          await t.pump(const Duration(milliseconds: 120));
          expect(t.takeException(), isNull, reason: '${s.key} $i');
        }
        await t.pump(const Duration(milliseconds: 400));
        await t.tapAt(const Offset(180, 745)); // 마지막 버튼
        await t.pump(const Duration(milliseconds: 500));
        await t.pump(const Duration(milliseconds: 500));
        expect(closed(), isTrue, reason: s.key);
        expect(t.takeException(), isNull, reason: s.key);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 3));
      }
    });
  }
}
