import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/meta.dart';

/// D-285: 황금 반짝 코인 선물은 그 아이템의 시간당 수입(판매가 = 1시간치) 기준.
void main() {
  test('황금 반짝 코인 = 결과 아이템 판매가 × 3 (대박 × 30), 단계가 낮으면 적다', () async {
    final g = GameState(random: Random(3), clock: () => DateTime(2027, 1, 15));
    final got = <Reward>[];
    final sub = g.events.listen((e) {
      if (e is SpecialMergeEvent && e.reward != null) got.add(e.reward!);
    });
    final chain = Chain.values.first;
    final cells = g.unlockedCells.toList();
    final a = cells[0], b = cells[1];
    Future<double> coinsAt(int level) async {
      for (var i = 0; i < 200; i++) {
        got.clear();
        g.board[a] = Item(9000 + i * 2, chain, level, special: 1);
        g.board[b] = Item(9001 + i * 2, chain, level);
        g.board[a]!.special = 1;
        g.move(a, b);
        await Future<void>.delayed(Duration.zero);
        g.board[b] = null;
        if (got.isNotEmpty && got.first.coins > 0)
          return got.first.coins.toDouble();
      }
      return -1;
    }

    for (final lv in [6, 9]) {
      final c = await coinsAt(lv);
      final sell = g.sellPrice(Item(1, chain, lv + 1)) * g.giftSize(chain);
      final ratio = c / sell;
      expect(
        (ratio - GameConfig.specialGiftHours).abs() < 0.2 ||
            (ratio - GameConfig.specialJackpotHours).abs() < 1,
        isTrue,
        reason: 'lv$lv coins $c sell $sell',
      );
    }
    await sub.cancel();
  });
}
