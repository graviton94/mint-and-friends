import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

/// D-315 첫 5분: 첫 장식에 간식, 두 번째에 세이지, 세 번째에 일기 위 조각.
void main() {
  GameState make() =>
      GameState(random: Random(3), clock: () => DateTime(2026, 12, 22, 10));

  test('첫 장식을 놓으면 간식이 열리고 부탁 하나가 간식으로 바뀐다', () {
    final g = make()..stars = 100;
    expect(g.isUnlocked(Feature.snack), isFalse);
    g.placeDecor(0);
    expect(g.level, lessThan(3));
    expect(g.isUnlocked(Feature.snack), isTrue);
    expect(g.availableChains, contains(Chain.snack));
    expect(g.orders.first.chain, Chain.snack);
  });

  test('두 번째 · 세 번째 부탁은 하나 전달하면 장식 하나를 살 수 있다', () {
    var now = DateTime(2026, 12, 22, 10);
    for (var seed = 0; seed < 8; seed++) {
      final g = GameState(random: Random(seed), clock: () => now)..tick(1);
      g.tutorial = 99;
      g.stats[Stat.orders] = 1;
      g.stars = 3;
      g.placeDecor(0);
      for (final chain in [Chain.snack, Chain.flower]) {
        if (g.orders.isEmpty) {
          now = now.add(GameState.firstYardRest + GameState.orderStagger);
          g.tick(1);
        }
        final o = g.orders.first;
        expect(o.chain, chain);
        expect(o.level, lessThanOrEqualTo(4));
        expect(g.stars + o.stars, greaterThanOrEqualTo(g.nextDecorCost!));
        g.board[0] = Item(9000 + seed, o.chain, o.level);
        expect(g.deliver(0), isTrue);
        final slot = List.generate(8, (i) => i).firstWhere(g.canPlace);
        expect(g.placeDecor(slot), isTrue);
      }
      expect(g.friends, contains('dubu'));
      expect(g.scrapDue, isTrue);
    }
  });

  test('첫 앞마당에서는 쉬는 시간이 짧고, 다음 구역부터는 60초', () {
    final g = make();
    expect(g.inFirstYard, isTrue);
    g.currentArea = 1;
    expect(g.inFirstYard, isFalse);
    expect(GameState.orderRest, const Duration(seconds: 60));
  });

  test('Lv3 에 간식을 또 열지 않는다', () async {
    final g = make()..stars = 100;
    final ups = <LevelUpEvent>[];
    final sub = g.events.listen((e) {
      if (e is LevelUpEvent) ups.add(e);
    });
    for (var i = 0; i < 8; i++) {
      g.placeDecor(i);
    }
    while (g.level < 3) {
      g.debugGainXp(50);
    }
    await Future<void>.delayed(Duration.zero);
    expect(ups.map((e) => e.level), contains(3));
    expect(ups.expand((e) => e.unlocked), isNot(contains(Feature.snack)));
    await sub.cancel();
  });

  test('어느 장식이든 두 번째에 세이지, 세 번째에 조각이 한 번', () async {
    for (final order in [
      [0, 1, 2, 4],
      [3, 7, 5, 0], // 텃밭을 먼저 놓아도 두 번째에
    ]) {
      final g = make()..stars = 100;
      final ev = <GameEvent>[];
      final sub = g.events.listen(ev.add);
      g.placeDecor(order[0]);
      expect(g.friends, isNot(contains('dubu')));
      expect(g.friendFor(0, order[1]), 'dubu');
      g.placeDecor(order[1]);
      expect(g.friends, contains('dubu'));
      expect(g.scrapDue, isFalse);
      g.placeDecor(order[2]);
      expect(g.scrapDue, isTrue);
      g.placeDecor(order[3]);
      await Future<void>.delayed(Duration.zero);
      expect(ev.whereType<FriendJoinedEvent>().length, 1);
      expect(ev.whereType<ScrapFoundEvent>().length, 1);
      // 껐다 켜도 남고, 보면 끝
      final g2 = make();
      expect(g2.loadJson(g.toJson()), isTrue);
      expect(g2.scrapDue, isTrue);
      g2.markReunionSeen('scrap');
      expect(g2.scrapDue, isFalse);
      await sub.cancel();
    }
  });

  test('앞마당을 이미 거의 꾸민 예전 저장도 다음 장식에 세이지가 온다', () {
    final g = make()..stars = 100;
    g.placed.addAll([0, 1, 2, 4]);
    g.placeDecor(5);
    expect(g.friends, contains('dubu'));
  });

  test('첫날 장면 글이 6개 언어에 모두 있다', () {
    for (final l in ['ko', 'en', 'es', 'id', 'ja', 'vi', 'de', 'tr']) {
      final d = jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final s in [TalkScene.opening, TalkScene.scrap, TalkScene.join]) {
        for (final k in [
          '${s.prefix}.t',
          for (var i = 0; i < s.speakers.length; i++) '${s.prefix}.$i',
          s.goKey!,
        ]) {
          expect(d[k], isA<String>(), reason: '$l $k');
        }
        expect(s.props?.length ?? s.speakers.length, s.speakers.length);
        expect(s.pictures?.length ?? s.speakers.length, s.speakers.length);
      }
      // 두 조각을 이으면 일기 첫 장 그대로
      String flat(Object? x) => '$x'.replaceAll(RegExp(r'\s'), '');
      expect(
        flat(d['story.scrap.top']) + flat(d['story.scrap.bottom']),
        flat(d['diary.p0']),
        reason: l,
      );
    }
    for (final f in ['diary_top', 'diary_bottom']) {
      expect(File('assets/art/story/$f.webp').existsSync(), isTrue);
    }
  });

  test('튜토리얼과 Lv1 동안은 막 시작한 사람이다 (업데이트 창을 미룬다)', () {
    final g = make();
    expect(g.newcomer, isTrue);
    g.setTutorial(99);
    expect(g.newcomer, isTrue);
    g.level = 2;
    expect(g.newcomer, isFalse);
    g.tutorial = 3;
    expect(g.newcomer, isTrue);
  });
}
