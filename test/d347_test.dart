import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-347 큰 부탁: 에너지가 가득이면 Lv20 까지 더 높은 단계를 부탁한다. 부탁 수는 그대로.
void main() {
  var now = DateTime(2026, 12, 24, 10);
  setUp(() => now = DateTime(2026, 12, 24, 10));
  GameState make({int level = 10, int seed = 1, int day = 3}) {
    final g = GameState(random: Random(seed), clock: () => now)
      ..setTutorial(99)
      ..level = level
      ..currentArea = 1
      ..areaBest = 1;
    g.stats[Stat.daysPlayed] = day;
    g.stats[Stat.orders] = 60;
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.board.fillRange(0, g.board.length, null);
    g.orders.clear();
    g.energy = g.energyCap;
    return g;
  }

  /// 새 부탁 단계의 평균 (바구니 위 몇 단계인가).
  double avg(void Function(GameState) set, {int level = 10}) {
    var sum = 0.0, n = 0;
    for (var seed = 1; seed <= 60; seed++) {
      final g = make(level: level, seed: seed);
      set(g);
      now = now.add(GameState.orderGap * 2);
      g.fillOrdersForTest();
      for (final o in g.orders) {
        sum += g.relLevel(o.chain, o.level);
        n++;
      }
    }
    return sum / n;
  }

  tearDown(() => Tuning.bigOrderStars = 0.8);

  test('에너지가 가득이면 더 높은 단계를 부탁한다', () {
    final full = avg((_) {});
    final low = avg((g) => g.energy = g.energyCap - 1);
    expect(full - low, greaterThan(0.8));
  });

  test('Lv16 부터는 한 단계, Lv21 부터는 보통 부탁', () {
    expect(make(level: 15).bigOrderStep, 2);
    expect(make(level: 16).bigOrderStep, 1);
    expect(make(level: 20).bigOrderStep, 1);
    expect(make(level: 21).bigOrderStep, 0);
    expect(make(level: 40).bigOrderStep, 0);
  });

  test('첫날 · 에너지가 모자랄 때 · 칸이 거의 찼을 때는 보통 부탁', () {
    expect(make(day: 1).bigOrderStep, 0);
    expect((make()..energy = 5).bigOrderStep, 0);
    final g = make();
    for (var i = 0; i < g.board.length; i++) {
      if (g.isCellOpen(i)) g.board[i] = Item(100 + i, Chain.flower, 1);
    }
    expect(g.bigOrderStep, 0);
  });

  test('원격 값 0 이면 꺼진다', () {
    Tuning.bigOrderStars = 0;
    expect(make().bigOrderStep, 0);
  });

  test('큰 부탁은 보통 부탁보다 별을 적게 주지 않고, 하루 부탁 수는 그대로', () {
    final g = make();
    for (var l = 2; l <= 8; l++) {
      final big = (g.orderStarsFor(Chain.flower, l + 1) * Tuning.bigOrderStars)
          .round();
      expect(big, greaterThanOrEqualTo(g.orderStarsFor(Chain.flower, l)));
    }
    final a = g.starOrdersCapToday;
    g.energy = 0;
    expect(g.starOrdersCapToday, a);
  });
}
