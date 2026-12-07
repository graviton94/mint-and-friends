import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-176: 바구니마다 나오는 단계에 상한(30 − 5)을 두고, 등급이 더 오르면 그 체인은 가치가 오른다.
/// 바구니 등급은 40까지 (25부터 단계마다 가격 ×3, 시뮬).
void main() {
  final now = DateTime(2026, 1, 1, 12);
  GameState make() => GameState(random: Random(3), clock: () => now);

  test('등급 24까지는 예전과 같다 (상한에 닿지 않음 · 보너스 0)', () {
    final g = make();
    for (var t = 0; t <= 24; t++) {
      g.upgrades[UpgradeType.basketTier] = t;
      for (final c in Chain.values) {
        expect(g.rankBonus(c), 0, reason: '$c @ $t');
        expect(
          g.spawnLevelOf(c),
          max(1, 1 + t - Chains.levelOffset(c)),
          reason: '$c @ $t',
        );
      }
    }
  });

  test('상한을 넘으면 단계 대신 가치가 오르고, 체인 사이 눈금은 그대로', () {
    final g = make();
    g.upgrades[UpgradeType.basketTier] = 30;
    expect(g.spawnLevelOf(Chain.flower), Chains.spawnCap(Chain.flower));
    expect(g.rankBonus(Chain.flower), 6);
    expect(g.rankBonus(Chain.tea), 3);
    expect(g.rankBonus(Chain.stardust), 1);
    expect(g.rankBonus(Chain.fruit), 0);
    expect(g.spawnLevelOf(Chain.fruit), 31 - Chains.fruitOffset);
    // 같은 등급에서 바구니가 낸 아이템은 체인이 달라도 같은 눈금
    final r = g.rankOf(Chain.flower, g.spawnLevelOf(Chain.flower));
    for (final c in Chain.values) {
      expect(g.rankOf(c, g.spawnLevelOf(c)), r, reason: '$c');
      expect(g.levelAtRank(c, r), g.spawnLevelOf(c), reason: '$c');
    }
    // 가치: 체인 값 비율만큼만 차이 (D-130: 꽃 1.6 · 찻잎 3 · 별가루 5)
    final f = g.valueOf(Chain.flower, g.spawnLevelOf(Chain.flower));
    final s = g.valueOf(Chain.stardust, g.spawnLevelOf(Chain.stardust));
    expect(s / f, closeTo(5 / 1.6, 1e-9));
    // 합치면 여전히 가치 ×2.2
    expect(
      g.valueOf(Chain.flower, 26) / g.valueOf(Chain.flower, 25),
      closeTo(GameConfig.valueGrowth, 1e-9),
    );
  });

  test('최고 등급에서 사과도 30단계까지 합칠 거리가 남는다', () {
    final g = make();
    g.upgrades[UpgradeType.basketTier] = Upgrades.basketTierMax;
    expect(Upgrades.of(UpgradeType.basketTier).maxLevel, 40);
    for (final c in Chain.values) {
      expect(g.spawnLevelOf(c), lessThanOrEqualTo(Chains.spawnCap(c)));
      expect(
        Chains.maxLevel(c) - g.spawnLevelOf(c),
        inInclusiveRange(Chains.spawnHeadroom, 7),
        reason: '$c',
      );
    }
  });

  test('등급 25부터 가격은 단계마다 ×3', () {
    final d = Upgrades.of(UpgradeType.basketTier);
    expect(d.costAt(24) / d.costAt(23), closeTo(5, 1e-6));
    expect(d.costAt(25) / d.costAt(24), closeTo(3, 1e-6));
    expect(d.costAt(40) / d.costAt(39), closeTo(3, 1e-6));
  });

  test('D-177: 등급 12까지는 레벨 2마다 (예전과 같음), 그 뒤로는 5마다', () {
    final d = Upgrades.of(UpgradeType.basketTier);
    for (var l = 0; l <= 12; l++) {
      expect(d.levelFor(l), 3 + 2 * l, reason: '$l');
    }
    expect(d.levelFor(13), 27 + 5);
    expect(d.levelFor(24), 27 + 5 * 12);
  });

  test('D-180: 등급 한 칸은 10계단, 계단마다 레벨 문턱이 조금씩 오른다', () {
    expect(Upgrades.tierSteps, 10);
    final g = make();
    final d = Upgrades.of(UpgradeType.basketTier);
    g.upgrades[UpgradeType.basketTier] = 20;
    final prev = d.levelFor(19);
    final need = d.levelFor(20);
    var last = prev;
    for (var s = 0; s < Upgrades.tierSteps; s++) {
      g.basketStep = s;
      final n = g.upgradeLevelNeeded(UpgradeType.basketTier);
      expect(n, greaterThanOrEqualTo(last), reason: '$s');
      expect(n, lessThanOrEqualTo(need), reason: '$s');
      last = n;
    }
    expect(last, need);
    expect(
      Upgrades.tierStepLucky * (Upgrades.tierSteps - 1),
      closeTo(0.10, 1e-9),
    );
  });
}
