import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 반짝 아이템: 직접 합칠 때도 등장 (D-159).
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(7), clock: () => now);
  setUp(() => now = DateTime(2026, 12, 10, 12));

  GameState ready() {
    final g = make();
    g.level = 10;
    g.tutorial = 99;
    for (final c in g.unlockedCells) {
      g.board[c] = null;
    }
    return g;
  }

  /// 같은 단계 두 개를 놓고 합친다. 결과 칸의 반짝 값.
  int mergeOnce(GameState g, {bool auto = false, int special = 0}) {
    final cells = g.unlockedCells.toList();
    final a = cells[0], b = cells[1];
    g.board[a] = Item(9000, Chain.flower, 3, special: special);
    g.board[b] = Item(9001, Chain.flower, 3);
    if (auto) {
      g.autoMergeOnce();
    } else {
      g.move(a, b);
    }
    final out = g.board[a] ?? g.board[b];
    g.board[a] = null;
    g.board[b] = null;
    return out?.special ?? 0;
  }

  test('직접 합치면 가끔 반짝이 나오고, 하루 상한을 넘지 않는다', () {
    final g = ready();
    var found = 0;
    for (var i = 0; i < 3000; i++) {
      if (mergeOnce(g) != 0) found++;
    }
    expect(found, greaterThan(0));
    expect(found, lessThanOrEqualTo(g.specialDailyMax));
    expect(g.specialsToday, found);
  });

  test('자동 합치기에서는 나오지 않는다', () {
    final g = ready();
    for (var i = 0; i < 2000; i++) {
      expect(mergeOnce(g, auto: true), 0);
    }
    expect(g.specialsToday, 0);
  });

  test('반짝을 쓴 합치기 결과는 보통 아이템', () {
    final g = ready();
    for (var i = 0; i < 500; i++) {
      expect(mergeOnce(g, special: 2), 0);
    }
  });

  test('낮은 레벨이면 나오지 않는다', () {
    final g = ready();
    g.level = GameConfig.specialMinLevel - 1;
    for (var i = 0; i < 2000; i++) {
      expect(mergeOnce(g), 0);
    }
  });
}
