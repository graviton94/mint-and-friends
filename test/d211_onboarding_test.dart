import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-211: 새 게스트 첫 합치기 → 첫 부탁 → 별 3 → 첫 장식이 한 번에.
void main() {
  late DateTime now;
  setUp(() => now = DateTime(2026, 12, 10, 12));

  GameState fresh([int seed = 1]) =>
      GameState(random: Random(seed), clock: () => now);

  /// 바구니를 눌러 합칠 짝을 만들고 첫 합치기 (튜토리얼 1~2단계).
  void firstMerge(GameState g) {
    g.setTutorial(1);
    final made = <int>[];
    while (true) {
      final c = g.spawnForTest();
      expect(c, isNotNull);
      made.add(c!);
      for (final a in made) {
        for (final b in made) {
          final x = g.board[a], y = g.board[b];
          if (a != b &&
              x != null &&
              y != null &&
              x.chain == y.chain &&
              x.level == y.level) {
            g.setTutorial(2);
            g.move(a, b);
            g.setTutorial(3);
            return;
          }
        }
      }
    }
  }

  int cheapestSlot(GameState g) {
    var best = 0;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      if (g.decorCost(i) < g.decorCost(best)) best = i;
    }
    return best;
  }

  test('첫 장식 값은 별 3 이하 (첫 부탁 보너스로 바로 살 수 있게)', () {
    expect(
      Garden.decorCost(0, 0),
      lessThanOrEqualTo(GameState.tutorialOrderStars),
    );
  });

  for (var seed = 0; seed < 6; seed++) {
    test('새 게스트 (seed $seed): 첫 합치기 → 전달 → 별 3 → 바로 장식, 추가 부탁 · 기다림 없이', () {
      final g = fresh(seed);
      expect(g.firstOrderBonus, isTrue);
      expect(g.stars, 0);
      firstMerge(g);
      // 첫 부탁이 방금 만든 아이템을 원하고, 별 3으로 보인다
      expect(g.orders, isNotEmpty);
      expect(g.canDeliverOrder(g.orders.first), isTrue);
      expect(g.orders.first.stars, GameState.tutorialOrderStars);
      expect(g.deliver(0), isTrue);
      expect(g.stars, GameState.tutorialOrderStars);
      expect(g.firstOrderBonus, isFalse);
      // 시간을 보내지 않고 바로 장식
      expect(g.placeDecor(cheapestSlot(g)), isTrue);
      expect(g.placed.length, 1);
    });
  }

  test('저장 · 다시 실행 · 동기화 뒤에도 보너스는 한 번만', () {
    final g = fresh();
    firstMerge(g);
    // 전달 전에 저장 → 다시 열기: 보너스와 별 3 부탁이 그대로
    final before = fresh(9)..loadJson(g.toJson());
    expect(before.firstOrderBonus, isTrue);
    expect(before.tutorial, 3); // 튜토리얼도 이어서
    expect(before.orders.first.stars, GameState.tutorialOrderStars);
    expect(before.deliver(0), isTrue);
    expect(before.stars, GameState.tutorialOrderStars);
    // 전달 뒤 저장 → 다른 기기에서 불러오기 (클라우드): 보너스 꺼짐
    final after = fresh(10)..loadJson(before.toJson());
    expect(after.firstOrderBonus, isFalse);
    expect(after.stars, GameState.tutorialOrderStars);
    // 두 번째 부탁은 아직 별이 넉넉해 평소 별 (D-315 는 장식 값이 모자랄 때만 맞춘다)
    after.tutorial = 99;
    after.orders.clear();
    now = now.add(const Duration(minutes: 5));
    after.fillOrdersForTest();
    for (final o in after.orders) {
      expect(o.stars, lessThan(GameState.tutorialOrderStars + 1));
      // 첫 앞마당에서는 적어도 2개 (D-426)
      expect(
        o.stars,
        max(2, Garden.orderStars(after.relLevel(o.chain, o.level))),
      );
    }
  });

  test('기존 계정(예전 저장)에는 소급되지 않는다', () {
    // 예전 앱이 만든 저장: 보너스 표시 없음, 부탁은 평소 별
    final g = fresh()..firstOrderBonus = false;
    g.orders.clear();
    g.fillOrdersForTest();
    final j = g.toJson()..remove('fob');
    j['tut'] = 3; // 튜토리얼 도중이던 예전 저장이라도
    final old = fresh(5)..loadJson(j);
    expect(old.firstOrderBonus, isFalse);
    expect(old.tutorial, 3);
    final o = old.orders.first;
    expect(o.stars, lessThan(GameState.tutorialOrderStars));
    // 합쳐도 부탁이 바뀌거나 별이 올라가지 않는다
    firstMerge(old);
    for (final x in old.orders) {
      expect(x.stars, lessThan(GameState.tutorialOrderStars));
    }
  });

  test('이후 부탁 쿨다운 · 장식 값은 그대로', () {
    expect(GameState.orderRest, const Duration(seconds: 60));
    expect(Garden.decorCost(0, 0), 3);
  });
}
