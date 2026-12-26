// D-404: 재단장한 회차의 수입 측정 · 여행 · 랜드마크 · 강화 값 · 코인 보상을 한 기준으로
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

var _now = DateTime(2027, 1, 5, 12);

GameState _make({int run = 1}) {
  final g = GameState(random: Random(7), clock: () => _now)
    ..level = 30
    ..renewCount = run
    ..energy = 0;
  g.board.fillRange(0, g.board.length, null);
  return g;
}

/// 재단장 직전까지 간 게임 (앞 회차 수입이 아주 큰 상태).
GameState _rich({int startCoins = 0}) {
  final g = _make()
    ..earnRate = 4e10
    ..upgrades[UpgradeType.basketTier] = Renewal.needBasketTier
    ..lifetimeCoins = Renewal.coinsForSeeds(40);
  g.currentArea = g.renewNeedArea;
  if (startCoins > 0) g.seedPerks[SeedPerk.startCoins] = startCoins;
  // 재던 창에도 앞 회차 코인이 남아 있다
  g.board[g.unlockedCells.first] = Item(900, Chain.flower, 12);
  g.sell(g.unlockedCells.first);
  g.tick(1);
  return g;
}

void _seconds(GameState g, int n) {
  for (var i = 0; i < n; i++) {
    g.tick(1);
    _now = _now.add(const Duration(seconds: 1));
  }
}

/// 판 수입만으로 도는 게임: [level] 꽃 하나.
void _flower(GameState g, int level) =>
    g.board[g.unlockedCells.first] = Item(901, Chain.flower, level);

/// 코인 2배 부스트 한 시간.
void _boost(GameState g) =>
    g.boosts[BoostKind.coins] = _now.add(const Duration(hours: 1));

void main() {
  setUp(() => _now = DateTime(2027, 1, 5, 12));

  test('첫 회차는 그대로: 5분마다 재고, 여행은 수입 × 0.2시간', () {
    final g = _make();
    _flower(g, 8);
    _seconds(g, 299);
    expect(g.earnRate, 0);
    _seconds(g, 1);
    final first = g.earnRate;
    expect(first, greaterThan(0));
    _flower(g, 12);
    _seconds(g, 300);
    final fast = g.incomePerSec * g.idleMult * 3600;
    expect(g.earnRate, closeTo(first * 0.7 + fast * 0.3, fast * 0.02));
    expect(g.tripCost, g.hourlyIncome * Tuning.tripCostHours);
    expect(g.rewardIncomePerSec, g.baseIncomePerSec);
  });

  test('재단장하면 앞 회차 수입이 섞이지 않는다', () {
    final g = _rich();
    expect(g.renew(), greaterThan(0));
    expect(g.earnRate, 0);
    _flower(g, 3);
    _seconds(g, 330);
    // 판의 꽃 하나로 버는 만큼 (업적 등 덤이 섞여도 앞 회차의 100만분의 1도 안 된다)
    expect(g.hourlyIncome, lessThan(4e4));
  });

  test('재단장한 회차: 수입이 오르내리면 몇 분 안에 따라간다', () {
    final g = _make(run: 2);
    _flower(g, 4);
    _seconds(g, 60);
    double real() => max(100, g.incomePerSec * g.idleMult * 3600);
    expect(g.earnRate, closeTo(g.incomePerSec * g.idleMult * 3600, 1));
    _flower(g, 11);
    _seconds(g, 180);
    expect(g.hourlyIncome / real(), inInclusiveRange(0.6, 1.05));
    _flower(g, 6);
    final before = g.hourlyIncome;
    _seconds(g, 240);
    expect(g.hourlyIncome, lessThan(before * 0.7));
  });

  test('재단장한 회차: 코인 2배 부스트를 켜도 여행 · 랜드마크 값은 그대로', () {
    double cost({required bool boost}) {
      final g = _make(run: 2)..lifetimeCoins = 1e15;
      _flower(g, 12);
      if (boost) _boost(g);
      _seconds(g, 120);
      expect(g.boostActive, boost);
      return g.tripCost + g.landmarkCost(0);
    }

    final plain = cost(boost: false);
    expect(cost(boost: true), closeTo(plain, plain * 0.01));
  });

  test('재단장한 회차: 여행은 이번 회차에 번 코인의 4분의 1까지', () {
    final g = _make(run: 2)
      ..earnRate = 8.5e9 / Tuning.tripCostHours
      ..lifetimeCoins = 1e13
      ..runStartCoins = 1e13 - 44e6;
    expect(g.tripCost, 44e6 * Trips.runShare);
    g.runStartCoins = g.lifetimeCoins; // 막 재단장했다
    expect(g.tripCost, 100 * Tuning.tripCostHours);
    g.runStartCoins = 0;
    expect(g.tripCost, closeTo(8.5e9, 1));
  });

  test('출발 코인으로 랜드마크를 공짜처럼 올리지 못한다 (10분에 걸쳐 풀린다)', () {
    final g = _rich(startCoins: 3)..landmarks[0] = 5;
    g.renew();
    final gift = g.runGift;
    expect(gift, greaterThan(0));
    expect(g.coins, greaterThanOrEqualTo(gift));
    final rate = Landmarks.hoursAt(5) * (1 - g.fx(SetEffect.landmarkCost));
    expect(g.landmarkCost(0), closeTo(gift * rate, gift * rate * 0.01));
    _seconds(g, 300);
    expect(g.landmarkCost(0), closeTo(gift * rate / 2, gift * rate * 0.02));
    _seconds(g, 310);
    expect(g.landmarkCost(0), closeTo(g.hourlyIncome * rate, 1));
  });

  test('앞 회차에 올려 본 강화 단계는 싸고, 새 단계는 제값', () {
    const t = UpgradeType.basketTier;
    final a = _make(), b = _make(run: 2);
    for (final g in [a, b]) {
      g.upgrades[t] = 5;
    }
    b.upgradeBest[t] = 6;
    expect(b.upgradeCost(t), closeTo(a.upgradeCost(t) * 0.2, 1e-3));
    a.upgrades[t] = b.upgrades[t] = 6;
    expect(b.upgradeCost(t), a.upgradeCost(t));
  });

  test('한 번에 올리기 합계 = 하나씩 산 값 (앞 회차 최고 단계를 넘어가도)', () {
    for (final t in UpgradeType.values) {
      final g = _make(run: 2)
        ..coins = 1e12
        ..upgrades[t] = 1
        ..upgradeBest[t] = 4;
      if (!g.canBuyUpgrade(t)) continue;
      final plan = g.upgradeBulkPlan(t, 6);
      final can = g.affordableUpgrades(t, cap: 6);
      final n = g.buyUpgradeN(t, 6);
      expect(plan.n, n, reason: t.name);
      expect(can, n, reason: t.name);
      expect(1e12 - g.coins, closeTo(plan.cost, 1), reason: t.name);
    }
  });

  test('코인 보상은 판이 비어도 지금 버는 속도의 4% 밑으로 꺼지지 않는다', () {
    final g = _make(run: 2)..earnRate = 3.6e12;
    expect(g.baseIncomePerSec, 0);
    expect(g.rewardIncomePerSec, 1e9 * GameConfig.rewardIncomeShare);
    final bag = g.coinBagAmount, pack = g.coinPackAmount(0);
    final first = _make()..earnRate = 3.6e12;
    expect(bag, greaterThan(first.coinBagAmount));
    expect(pack, greaterThan(first.coinPackAmount(0)));
    // 판 수입이 더 크면 예전 그대로
    _flower(g, 12);
    g.earnRate = 1;
    expect(g.rewardIncomePerSec, g.baseIncomePerSec);
  });

  test('저장: 잰 시간과 출발 코인을 이어 가고, 예전 저장의 틀린 수입은 버린다', () {
    final g = _rich(startCoins: 2);
    g.renew();
    _flower(g, 9);
    _seconds(g, 200);
    final back = _make()..loadJson(g.toJson());
    expect(back.runSecs, g.runSecs);
    expect(back.runGift, g.runGift);
    expect(back.earnRate, g.earnRate);
    expect(back.landmarkCost(0), closeTo(g.landmarkCost(0), 1));

    GameState old(double rate, double run) {
      final j =
          (_make(run: 2)
                ..earnRate = rate
                ..lifetimeCoins = 1e13
                ..runStartCoins = 1e13 - run)
              .toJson()
            ..remove('runSecs')
            ..remove('runGift');
      return _make()..loadJson(j);
    }

    // 앞 회차 수입이 섞여 저장된 것
    expect(old(4.25e10, 44e6).earnRate, 0);
    // 옳게 잰 것은 다 자란 회차로 이어 간다 (한 번에 출렁이지 않는다)
    final fine = old(1e9, 1e12);
    expect(fine.earnRate, 1e9);
    _seconds(fine, 15);
    expect(fine.earnRate, greaterThan(0.97e9));
  });

  test('재단장한 회차: 팔기 · 되돌리기로 수입 측정을 흔들 수 없다', () {
    double rate({required bool trick, required bool boost}) {
      final g = _make(run: 2);
      _flower(g, 9);
      final cell = g.unlockedCells.elementAt(1);
      g.board[cell] = Item(902, Chain.flower, 12);
      if (boost) _boost(g);
      for (var i = 0; i < 200; i++) {
        if (trick) g.sell(cell);
        _seconds(g, 1); // 재는 창이 그 사이에 닫히기도 한다
        if (trick) expect(g.undoSell(), isTrue);
        _seconds(g, 4);
      }
      return g.earnRate;
    }

    for (final boost in [false, true]) {
      final fair = rate(trick: false, boost: boost);
      final got = rate(trick: true, boost: boost);
      expect(got / fair, inInclusiveRange(0.7, 1.1), reason: 'boost $boost');
    }
  });
}
