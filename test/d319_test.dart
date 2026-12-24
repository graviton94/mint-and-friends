import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/ui/story_scenes.dart';
import 'package:mint_and_friends/ui/story_stage.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

/// D-319 이야기 무대: 친구들이 걸어 들어와 마주 보고, 순간이동하지 않는다.
void main() {
  final known = {for (final f in Friends.all) f.id};
  final scenes = [...TalkScene.mids, ...laterMids]
      .where((s) => s.stage != null)
      // 10 ~ 12장 친구들은 그 정원이 열릴 때 들어온다
      .where((s) => s.speakers.every((f) => f.isEmpty || known.contains(f)))
      .where(
        (s) => s.stage!.every(
          (c) => c.every((x) => !x.isFriend || known.contains(x.id)),
        ),
      )
      .toList();
  const size = Size(412, 690);

  Widget stage(TalkScene s, int cut) => Directionality(
    textDirection: TextDirection.ltr,
    child: Center(
      child: SizedBox.fromSize(
        size: size,
        child: StoryStage(
          back: const SizedBox.expand(),
          items: s.stage![cut],
          cut: cut,
          who: s.speakers[cut],
          air: StageAir.none,
          size: size,
        ),
      ),
    ),
  );

  StoryStageState state(WidgetTester t) => t.state(find.byType(StoryStage));

  testWidgets('자리를 잡으면 서로 마주 본다', (t) async {
    for (final s in scenes) {
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < s.stage!.length; i++) {
        await t.pumpWidget(stage(s, i));
        for (var n = 0; n < 40; n++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        final friends = s.stage![i].where((x) => x.isFriend).toList();
        final on = state(t).debugFriends;
        expect(on.keys.toSet(), {for (final f in friends) f.id});
        for (final f in friends) {
          final (x, face, pose, _) = on[f.id]!;
          expect(x, closeTo(f.x, .03), reason: '${s.key} $i ${f.id}');
          // 줄 안에서 이어지는 몸짓이 있으면 그 마지막 자세로 끝난다 (D-358)
          expect(
            pose,
            [for (final b in f.beats) ?b.pose].lastOrNull ?? f.poses.last,
            reason: '${s.key} $i ${f.id}',
          );
          if (friends.length != 2) continue;
          final other = friends.firstWhere((o) => o != f);
          final toward = other.x > f.x ? 1 : -1;
          expect(
            face,
            f.face.endsWith('away') ? -toward : toward,
            reason: '${s.key} $i ${f.id}',
          );
        }
      }
    }
  });

  testWidgets('들어오거나 나갈 때 서 있는 친구를 뚫고 지나가지 않는다', (t) async {
    for (final s in scenes) {
      await t.pumpWidget(const SizedBox());
      for (var i = 0; i < s.stage!.length; i++) {
        await t.pumpWidget(stage(s, i));
        final order = <String, int>{};
        for (var n = 0; n < 60; n++) {
          await t.pump(const Duration(milliseconds: 32));
          final on = state(t).debugFriends;
          for (final MapEntry(key: a, value: x) in on.entries) {
            for (final MapEntry(key: b, value: y) in on.entries) {
              // 함께 나가는 친구끼리, 자리를 바꿔 들어오는 친구끼리는 잠깐 겹쳐도 된다
              if (a == b || x.$4 || y.$4) continue;
              final now = (x.$1 - y.$1).sign.toInt();
              expect(
                order.putIfAbsent('$a>$b', () => now),
                now,
                reason: '${s.key} $i $a ↔ $b',
              );
            }
          }
        }
      }
    }
  });

  testWidgets('대사를 아무 때나 넘겨도 순간이동하지 않는다', (t) async {
    final rng = Random(7);
    for (var round = 0; round < 3; round++) {
      for (final s in scenes) {
        await t.pumpWidget(const SizedBox());
        var last = <String, (double, int, String, bool)>{};
        for (var i = 0; i < s.stage!.length; i++) {
          await t.pumpWidget(stage(s, i));
          final frames = 3 + rng.nextInt(round == 0 ? 20 : 90);
          for (var f = 0; f < frames; f++) {
            await t.pump(const Duration(milliseconds: 16));
            final now = state(t).debugFriends;
            for (final MapEntry(:key, :value) in now.entries) {
              final was = last[key];
              final why = '${s.key} $i +$f $key $was → $value';
              if (was == null) {
                // 새로 나오는 친구: 화면 밖에서 오거나, 첫 컷에 이미 서 있다
                expect(
                  value.$1 < 0 || value.$1 > 1 || i == 0,
                  isTrue,
                  reason: why,
                );
              } else {
                expect((value.$1 - was.$1).abs(), lessThan(.05), reason: why);
              }
            }
            // 사라지는 친구는 화면 밖이거나 (그림 컷이라) 스르르 옅어진 뒤
            for (final MapEntry(:key, :value) in last.entries) {
              if (now.containsKey(key)) continue;
              final (x, _, _, leaving) = value;
              expect(
                leaving &&
                    (x < 0 ||
                        x > 1 ||
                        s.stage![i].isEmpty ||
                        (i > 0 && s.stage![i - 1].isEmpty)),
                isTrue,
                reason: '${s.key} $i +$f $key 갑자기 사라짐 $value',
              );
            }
            last = now;
          }
        }
      }
    }
  });
}
