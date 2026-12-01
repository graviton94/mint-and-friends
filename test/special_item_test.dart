import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 반짝 아이템 (D-150).
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(11), clock: () => now);
  setUp(() => now = DateTime(2026, 12, 10, 12));

  (int, int) twoCells(GameState g) {
    final cells = g.unlockedCells.toList()..sort();
    final free = [
      for (final c in cells)
        if (g.board[c] == null) c,
    ];
    return (free[0], free[1]);
  }

  test('무지개: 합치면 2단계 위, 결과는 보통 아이템', () {
    final g = make();
    final (a, b) = twoCells(g);
    g.board[a] = Item(901, Chain.flower, 5, special: 2);
    g.board[b] = Item(902, Chain.flower, 5);
    g.move(a, b);
    expect(g.board[b]!.level, 7);
    expect(g.board[b]!.special, 0);
  });

  test('무지개: 최고 단계를 넘지 않는다', () {
    final g = make();
    final (a, b) = twoCells(g);
    final top = Chains.maxLevel(Chain.flower);
    g.board[a] = Item(901, Chain.flower, top - 1, special: 2);
    g.board[b] = Item(902, Chain.flower, top - 1);
    g.move(a, b);
    expect(g.board[b]!.level, top);
  });

  test('선물: 합치면 보상이 하나 들어오고 반짝은 사라진다', () {
    final g = make();
    final (a, b) = twoCells(g);
    g.board[a] = Item(901, Chain.snack, 4);
    g.board[b] = Item(902, Chain.snack, 4, special: 1);
    final before = (g.coins, g.energy, g.stars, g.gems);
    g.move(a, b);
    expect(g.board[b]!.level, 5);
    expect(g.board[b]!.special, 0);
    final after = (g.coins, g.energy, g.stars, g.gems);
    expect(after, isNot(before));
  });

  test('선물 다이아는 하루 1개까지', () {
    final g = make();
    var gems = 0;
    for (var i = 0; i < 400; i++) {
      final (a, b) = twoCells(g);
      g.board[a] = Item(1000 + i * 2, Chain.flower, 3, special: 1);
      g.board[b] = Item(1001 + i * 2, Chain.flower, 3);
      final g0 = g.gems;
      g.move(a, b);
      gems += g.gems - g0;
      g.board[b] = null;
    }
    expect(gems, lessThanOrEqualTo(1));
  });

  test('자동 합치기는 반짝 아이템을 건드리지 않는다', () {
    final g = make();
    final (a, b) = twoCells(g);
    g.highest[Chain.flower] = 10;
    g.board[a] = Item(901, Chain.flower, 3, special: 1);
    g.board[b] = Item(902, Chain.flower, 3);
    final p = g.nextAutoMergePair;
    expect(p == null || (p.$1 != a && p.$2 != a), isTrue);
  });

  test('저장 · 불러오기 뒤에도 반짝은 그대로', () {
    final g = make();
    final (a, _) = twoCells(g);
    g.board[a] = Item(901, Chain.tea, 4, special: 2);
    final g2 = make()..loadJson(g.toJson());
    expect(g2.board[a]!.special, 2);
  });

  test('6레벨부터 바구니에서 가끔 나온다 (튜토리얼 끝난 뒤)', () {
    final g = make();
    g.level = 10;
    g.tutorial = 99;
    g.energy = 100000;
    var found = 0;
    for (var i = 0; i < 3000; i++) {
      final cells = g.unlockedCells.toList();
      for (final c in cells) {
        g.board[c] = null;
      }
      g.spawnForTest();
      found += g.board.where((it) => it != null && it.special != 0).length;
    }
    // 하루 상한 8개
    expect(found, inInclusiveRange(4, GameConfig.specialDailyMax));
  });
}
