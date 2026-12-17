import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-181: 씨앗 나무 (출발 · 벽 넘기 · 정원과 자동).
void main() {
  final now = DateTime(2026, 1, 1, 12);
  GameState make() => GameState(random: Random(3), clock: () => now);

  GameState readyToRenew() {
    final g = make();
    g.level = 60;
    g.upgrades[UpgradeType.basketTier] = 13;
    g.lifetimeCoins = 8e12;
    g.currentArea = 4;
    return g;
  }

  test('비용: 끝없는 줄은 단계마다 배수, 표가 있으면 표', () {
    final b = Renewal.of(SeedPerk.startBasket);
    expect(b.costAt(0), 10);
    expect(b.costAt(2), (10 * pow(1.7, 2)).round());
    expect(b.maxLevel, Renewal.endless);
    final m = Renewal.of(SeedPerk.gardenMemory);
    expect(
      [for (var i = 0; i < 6; i++) m.costAt(i)],
      [40, 100, 240, 560, 1200, 2400],
    );
    // 예전 줄은 그대로
    expect(Renewal.of(SeedPerk.decorDiscount).costAt(1), 12);
  });

  test('회차가 차야 열리고, 출발 바구니는 다음 회차 상한 − 3 까지', () {
    final g = make()..seeds = 1 << 30;
    expect(g.perkLocked(SeedPerk.mastery), isTrue);
    expect(g.canBuyPerk(SeedPerk.mastery), isFalse);
    g.renewCount = 2;
    expect(g.perkLocked(SeedPerk.mastery), isFalse);
    expect(g.buyPerk(SeedPerk.mastery), isTrue);
    expect(g.perkLocked(SeedPerk.autoBuy), isTrue);
    final cap = Upgrades.basketTierCap(g.renewCount + 1) - 3;
    expect(g.perkMax(SeedPerk.startBasket), cap);
    for (var i = 0; i < cap; i++) {
      expect(g.buyPerk(SeedPerk.startBasket), isTrue);
    }
    expect(g.buyPerk(SeedPerk.startBasket), isFalse);
  });

  test('숙련은 바구니 등급 레벨 조건을, 배움은 경험치를', () {
    final g = make();
    g.upgrades[UpgradeType.basketTier] = 20;
    final need = g.upgradeLevelNeeded(UpgradeType.basketTier);
    g.seedPerks[SeedPerk.mastery] = 3;
    final base = Upgrades.of(UpgradeType.basketTier).levelFor(12);
    expect(
      g.upgradeLevelNeeded(UpgradeType.basketTier),
      base + ((need - base) * pow(0.96, 3)).ceil(),
    );
    // 등급 12 까지(이른 계단)는 그대로
    g.upgrades[UpgradeType.basketTier] = 5;
    g.seedPerks[SeedPerk.mastery] = 0;
    final early = g.upgradeLevelNeeded(UpgradeType.basketTier);
    g.seedPerks[SeedPerk.mastery] = 10;
    expect(g.upgradeLevelNeeded(UpgradeType.basketTier), early);
    // D-269: 바구니 등급 값도 단계마다 −10%, 최대 10단계
    g.seedPerks[SeedPerk.mastery] = 0;
    final cost0 = g.upgradeCost(UpgradeType.basketTier);
    g.seedPerks[SeedPerk.mastery] = 3;
    expect(
      g.upgradeCost(UpgradeType.basketTier),
      closeTo(cost0 * pow(0.9, 3), cost0 * 1e-9),
    );
    expect(Renewal.of(SeedPerk.mastery).maxLevel, 10);
    expect(g.xpMult, 1);
    g.seedPerks[SeedPerk.learning] = 5;
    expect(g.xpMult, closeTo(1.10, 1e-9));
    final before = g.xp;
    g.debugGainXp(20);
    expect(g.xp - before, 22);
    // 정원 패스: 경험치 +passXpPct% (D-183)
    g.passUntil = now.add(const Duration(days: 3));
    expect(g.xpMult, closeTo(1.10 * (1 + OrderQuota.passXpPct / 100), 1e-9));
  });

  test('정원 기억: 재단장해도 앞 구역이 남는다 (닿은 곳까지만)', () {
    final g = readyToRenew();
    g.seedPerks[SeedPerk.gardenMemory] = 2;
    expect(g.renew(), greaterThan(0));
    expect(g.currentArea, 2);
    final h = readyToRenew()..currentArea = 1;
    h.seedPerks[SeedPerk.gardenMemory] = 6;
    h.renew();
    expect(h.currentArea, 1);
  });

  test('바구니 미리 열기: 1구역에서도 찻잎 · 별가루 바구니', () {
    final keep = Chains.ready;
    Chains.ready = (_) => true;
    addTearDown(() => Chains.ready = keep);
    final g = make();
    g.level = 60;
    expect(g.basketOpen(1), isFalse);
    g.seedPerks[SeedPerk.basketPreopen] = 1;
    expect(g.basketOpen(1), isTrue);
    expect(g.basketOpen(2), isTrue);
  });

  test('강화 도우미: 켜 두면 가장 싼 강화를 산다', () {
    final g = make();
    g.level = 60;
    g.coins = 1e6;
    final before = g.lv(UpgradeType.flowerPower) + g.lv(UpgradeType.income);
    g.tick(5);
    expect(g.lv(UpgradeType.flowerPower) + g.lv(UpgradeType.income), before);
    g.seedPerks[SeedPerk.autoBuy] = 1;
    final c0 = g.coins;
    g.tick(5);
    expect(g.coins, lessThan(c0 + 1e5));
    g.setAutoBuy(false);
    final c1 = g.coins;
    final up = [for (final t in UpgradeType.values) g.lv(t)];
    g.tick(5);
    expect([for (final t in UpgradeType.values) g.lv(t)], up);
    expect(g.coins, greaterThanOrEqualTo(c1));
  });
}
