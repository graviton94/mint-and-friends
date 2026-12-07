import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-190 합칠 짝 힌트 · D-191 다음 단계 '?'.
void main() {
  GameState make() =>
      GameState(random: Random(3), clock: () => DateTime(2026, 1, 1, 12));

  test('합칠 짝: 같은 종류 · 단계 둘 이상만, 보관 칸 · 최고 단계 제외', () {
    final g = make();
    g.board.fillRange(0, g.board.length, null);
    final open = [
      for (var i = 0; i < GameConfig.coinCells; i++)
        if (g.isCellOpen(i)) i,
    ];
    g.board[open[0]] = Item(1, Chain.flower, 3);
    g.board[open[1]] = Item(2, Chain.flower, 3);
    g.board[open[2]] = Item(3, Chain.flower, 4);
    final max = Chains.maxLevel(Chain.flower);
    g.board[open[3]] = Item(4, Chain.flower, max);
    g.board[open[4]] = Item(5, Chain.flower, max);
    g.board[GameConfig.coinCells] = Item(6, Chain.flower, 4); // 보관 칸
    expect(g.mergeHintCells, {open[0], open[1]});
  });

  test('다음 단계 발견 보상: 못 본 단계만', () {
    final g = make();
    g.highest[Chain.flower] = 5;
    expect(g.nextDiscoveryBonus(Item(1, Chain.flower, 4)), isNull);
    expect(g.nextDiscoveryBonus(Item(2, Chain.flower, 5)), greaterThan(0));
    final max = Chains.maxLevel(Chain.flower);
    expect(g.nextDiscoveryBonus(Item(3, Chain.flower, max)), isNull);
  });
}
