import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-220: 첫 결제용 작은 팩 (₩1,200 · 50개, 첫 구매면 2배).
void main() {
  test('작은 팩: id 로 찾고, 첫 구매 2배, 그 뒤엔 상점에서 빠진다', () {
    expect(Gems.pack('gems_50'), Gems.mini);
    expect(Gems.packs.contains(Gems.mini), isFalse);
    final g = GameState(random: Random(1));
    final before = g.gems;
    expect(g.firstPackBonus(Gems.mini), isTrue);
    expect(g.grantGemPack(Gems.mini), 100);
    expect(g.gems, before + 100);
    expect(g.firstPackBonus(Gems.mini), isFalse);
    expect(g.grantGemPack(Gems.mini), 50);
  });

  test('환불이면 받은 만큼 거둔다', () {
    final g = GameState(random: Random(1));
    g.gems = 0;
    g.grantGemPack(Gems.mini);
    g.revokePurchase('GPA.9', 'gems_50', 100);
    expect(g.gems, 0);
  });
}
