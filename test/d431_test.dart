// D-431: 긴 경제 다시 짜기 (docs/plan/economy_v2.md)
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/econ.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

var _now = DateTime(2027, 1, 5, 12);
GameState _game({int run = 1}) =>
    GameState(random: Random(1), clock: () => _now)
      ..level = 60
      ..renewCount = run;

GameState _reload(GameState g, [void Function(Map<String, dynamic>)? edit]) {
  final j = g.toJson();
  edit?.call(j);
  return GameState(random: Random(2), clock: () => _now)..loadJson(j);
}

void main() {
  final readyBefore = Garden.ready;
  setUp(() {
    _now = DateTime(2027, 1, 5, 12);
    Garden.ready = (_) => true;
    Tuning.orchardOpen = true;
    Garden.visited = [];
  });
  tearDown(() {
    Garden.ready = readyBefore;
    Tuning.orchardOpen = false;
    Garden.visited = [];
  });

  group('바구니', () {
    test('16등급까지는 예전과 같은 단계가 나온다', () {
      for (final c in Chain.values) {
        for (var t = 0; t <= 16; t++) {
          expect(
            Chains.spawnAt(c, t),
            max(1, 1 + t - Chains.levelOffset(c)),
            reason: '${c.name} $t',
          );
        }
      }
    });

    test('끝까지 올려도 앞 바구니에서 23단계, 단계와 가치가 거꾸로 가지 않는다', () {
      final g = _game();
      for (final c in Chain.values) {
        var level = 0;
        var value = 0.0;
        for (var t = 0; t <= Upgrades.basketTierMax; t++) {
          g.upgrades[UpgradeType.basketTier] = t;
          final l = g.spawnLevelOf(c), v = g.valueOf(c, l);
          expect(l, greaterThanOrEqualTo(level), reason: '${c.name} $t');
          expect(v, greaterThanOrEqualTo(value), reason: '${c.name} $t');
          level = l;
          value = v;
        }
        expect(level, lessThanOrEqualTo(23));
        expect(level, lessThan(Chains.maxLevel(c)));
      }
      expect(Chains.spawnAt(Chain.flower, Upgrades.basketTierMax), 23);
      expect(Chains.spawnAt(Chain.fruit, Upgrades.basketTierMax), 18);
    });

    test('등급이 오르면 어느 바구니든 새 아이템 값이 ×2.2 (열린 뒤)', () {
      final g = _game();
      for (final c in Chain.values) {
        for (var t = Chains.levelOffset(c); t < Upgrades.basketTierMax; t++) {
          g.upgrades[UpgradeType.basketTier] = t;
          final a = g.valueOf(c, g.spawnLevelOf(c));
          g.upgrades[UpgradeType.basketTier] = t + 1;
          final b = g.valueOf(c, g.spawnLevelOf(c));
          expect(b / a, closeTo(GameConfig.valueGrowth, 1e-6));
        }
      }
    });

    test('회차마다 상한이 오르고 끝에서 멈춘다', () {
      for (var r = 1; r < 40; r++) {
        final a = Upgrades.basketTierCap(r), b = Upgrades.basketTierCap(r + 1);
        expect(b, greaterThanOrEqualTo(a));
        expect(b, lessThanOrEqualTo(Upgrades.basketTierMax));
      }
      expect(Upgrades.basketTierCap(5), 17);
      expect(Upgrades.basketTierCap(6), 19);
    });
  });

  group('값', () {
    test('재단장하면 사라지는 편의 강화는 그 레벨 하루 수입의 일부', () {
      const t = UpgradeType.energyRegen;
      final d = Upgrades.of(t);
      // 0단계는 여는 값이라 뺀다
      for (var l = 1; l < d.maxLevel - 1; l++) {
        expect(d.costAt(l + 1), greaterThanOrEqualTo(d.costAt(l) * 0.999));
      }
      expect(d.costAt(30), greaterThan(Econ.dayIncome(20) * 0.001));
      for (var l = 2.0; l < 150; l += 0.5) {
        expect(
          Econ.dayIncome(l + 0.5),
          greaterThanOrEqualTo(Econ.dayIncome(l)),
        );
      }
    });

    test('남는 강화(랜드마크 · 친구 · 고급 디자인)는 수입이 올라도 값이 그대로', () {
      final g = _game()
        ..landmarks[0] = 5
        ..earnRate = 100;
      g.friendLevels['bori'] = 3;
      final a = [
        g.landmarkCost(0),
        g.friendLevelCost('bori'),
        g.styleCost(0, 0),
      ];
      g
        ..earnRate = 1e20
        ..upgrades[UpgradeType.basketTier] = 30;
      final b = [
        g.landmarkCost(0),
        g.friendLevelCost('bori'),
        g.styleCost(0, 0),
      ];
      expect(b, a);
    });

    test('뒤 정원 · 높은 단계일수록 비싸다', () {
      for (var s = 0; s < 20; s++) {
        expect(Econ.firstDayOf(s + 1), greaterThan(Econ.firstDayOf(s)));
      }
      for (var l = 0; l < 60; l++) {
        expect(Econ.friendCost(3, l + 1), greaterThan(Econ.friendCost(3, l)));
        expect(
          Econ.landmarkCost(3, l + 1),
          greaterThan(Econ.landmarkCost(3, l)),
        );
      }
    });

    test('코인 강화는 재단장할 때마다 ×1.15, 하루 수입 줄은 그대로', () {
      final g = _game(run: 5);
      const p = UpgradeType.flowerPower, e = UpgradeType.energyRegen;
      final a = g.upgradeCost(p), b = g.upgradeCost(e);
      g.priceRuns = 2;
      expect(g.upgradeCost(p), closeTo(a * 1.15 * 1.15, a * 1e-9));
      expect(g.upgradeCost(e), b);
    });
  });

  test('고급 디자인은 회차마다 한 정원씩, 친구 첫 단계는 첫날부터 살 수 있다', () {
    double set(int step) =>
        [for (var i = 0; i < Garden.slotsPerArea; i++) Econ.styleCost(step, i)]
            .reduce((a, b) => a + b);
    // 회차마다 버는 코인 (D-432 시뮬: 첫 회차가 짧아졌다, 덜 하는 사람 기준). 1회차에 첫 정원, 재단장마다 그다음 정원.
    const earned = [
      2.4e9,
      3.6e10,
      5.6e11,
      8.8e12,
      3e14,
      1.3e16,
      5.7e17,
      3e19,
      8e20,
      2e22,
    ];
    for (var r = 0; r < earned.length; r++) {
      expect(set(r), lessThan(earned[r] * 0.2), reason: '${r + 1}회차');
      // 다음 정원까지 한 회차에 사지는 못한다
      expect(set(r + 1), greaterThan(earned[r] * 0.2), reason: '${r + 1}회차');
    }
    // 첫날(약 2e5)에는 디자인을 하나도 못 산다
    expect(Econ.styleCost(0, 0), greaterThan(4e6));
    expect(Econ.friendCost(0, 0), lessThan(1e4));
    // 만렙까지는 아주 멀다
    expect(Econ.friendCost(0, 59), greaterThan(1e17));
    expect(Econ.landmarkCost(0, 99), greaterThan(1e22));
  });

  test('부탁 별: 강화한 만큼 더 받고, 재단장하면 처음부터', () {
    final g = _game();
    final o = g.orders.first.withStars(100);
    final a = g.orderShownStars(o);
    g.upgrades[UpgradeType.orderStars] = 30;
    expect(g.orderShownStars(o), (a * 1.24).round());
    expect(Econ.orderStars(40), closeTo(0.27, 1e-9));
    _readyToRenew(g);
    g.renew();
    expect(g.lv(UpgradeType.orderStars), 0);
  });

  group('재단장 조건', () {
    test('6회차부터 직전 회차의 60배에서 16배까지, 저장해도 이어진다', () {
      expect(Econ.runGate(5), 0);
      expect(Econ.runGate(6), 60);
      expect(Econ.runGate(10), 40);
      expect(Econ.runGate(15), 16);
      expect(Econ.runGate(40), 16);
      final g = _game(run: 6);
      _readyToRenew(g);
      expect(g.canRenew, isTrue, reason: '직전 회차를 모르는 예전 저장은 막지 않는다');
      g.prevRunCoins = g.runCoins / 30;
      expect(g.canRenew, isFalse);
      expect(g.coinsToRenew, closeTo(g.runCoins, g.runCoins * 1e-6));
      expect(_reload(g).prevRunCoins, g.prevRunCoins);
      g.lifetimeCoins += g.coinsToRenew * 1.0001;
      expect(g.renewCoinsReady, isTrue);
      expect(g.canRenew, isTrue);
      final run = g.runCoins;
      g.renew();
      expect(g.prevRunCoins, run);
      expect(g.priceRuns, 1);
    });

    test('정원 수: 8 · 11 · 14회차에 하나씩 더', () {
      expect(
        [for (var r = 7; r <= 15; r++) Renewal.needArea(r)],
        [
          9, 10, 10, 10, 11, 11, 11, 12, 12, //
        ],
      );
    });
  });

  group('씨앗 강화', () {
    test('코인 수입 늘리기: 단계마다 ×1.3', () {
      final g = _game(run: 2)
        ..seeds = 1000
        ..seedsTotal = 50;
      final a = g.seedMultiplier;
      expect(g.buyPerk(SeedPerk.incomeUp), isTrue);
      expect(g.seeds, 994);
      expect(g.seedMultiplier, closeTo(a * 1.3, 1e-9));
      while (g.buyPerk(SeedPerk.incomeUp)) {}
      expect(g.perkLv(SeedPerk.incomeUp), 3);
    });

    test('없앤 코인 들고 시작: 쓴 씨앗을 한 번만 돌려준다', () {
      final g = _game(run: 3)..seeds = 4;
      final back = _reload(g, (j) => j['perks'] = {'startCoins': 3});
      expect(back.seeds, 4 + 6 + 10 + 15);
      expect(_reload(back).seeds, back.seeds);
    });
  });

  test('업데이트하는 순간 찻잎 · 별가루 수입이 줄지 않는다', () {
    final g = _game();
    g.upgrades[UpgradeType.teaPower] = 12;
    g.upgrades[UpgradeType.stardustPower] = 9;
    final back = _reload(
      g,
      (j) => j
        ..['econ'] = 3
        ..remove('tips'),
    );
    for (final (c, t, l) in [
      (Chain.tea, UpgradeType.teaPower, 12),
      (Chain.stardust, UpgradeType.stardustPower, 9),
    ]) {
      expect(
        Upgrades.chainPower(back.lv(t)) * GameConfig.chainValue[c]!,
        greaterThanOrEqualTo(
          Upgrades.chainPower(l) * GameConfig.chainValueBefore[c]!,
        ),
      );
    }
    // 두 번째부터는 그대로
    expect(
      _reload(back).lv(UpgradeType.teaPower),
      back.lv(UpgradeType.teaPower),
    );
  });

  group('여행 강화', () {
    GameState traveler() => _game(run: 4)
      ..coins = 1e30
      ..lifetimeCoins = 1e12
      ..currentArea = 3;

    test('빨리 다녀오기: 새로 떠나는 여행만 짧아지고, 저장해도 그대로', () {
      final g = traveler();
      final f = g.friends.first, dest = g.tripDests.first.id;
      expect(g.sendTrip(0, f, dest), isTrue);
      while (g.levelTripFast()) {}
      expect(g.tripFastLv, Econ.tripFastMax);
      expect(g.tripLength, const Duration(hours: 4));
      expect(g.trips[0]!.length, Trips.length);
      final back = _reload(g);
      expect(back.tripFastLv, Econ.tripFastMax);
      expect(back.trips[0]!.length, Trips.length);
      _now = _now.add(const Duration(hours: 13));
      back.claimTrip(0);
      _now = _now.add(Trips.rest);
      expect(back.sendTrip(0, f, dest), isTrue);
      final again = _reload(back);
      expect(again.trips[0]!.length, const Duration(hours: 4));
      _now = _now.add(const Duration(hours: 4));
      expect(again.tripsReady, 1);
    });

    test('여행 선물: 다이아는 모아서 정해진 만큼만 (+20%), 엽서는 그대로', () {
      final g = traveler();
      while (g.levelTripGift()) {}
      expect(g.tripGiftLv, Econ.tripGiftMax);
      final f = g.friends.first, dest = g.tripDests.first.id;
      var got = 0, trips = 0;
      for (var i = 0; i < 20; i++) {
        _now = _now.add(const Duration(days: 7));
        g.tripGiftIx[dest] = Trips.cycle.indexOf(TripGift.gems);
        final base = Trips.gemGift * (g.tripPopular(dest) ? 2 : 1);
        final shown = g.tripPreview(f, dest).gems;
        expect(shown, inInclusiveRange(base, base * 1.2 + 1));
        expect(g.sendTrip(0, f, dest), isTrue);
        expect(g.trips[0]!.reward.gems, shown);
        got += shown;
        trips += base;
        _now = _now.add(const Duration(hours: 13));
        g.claimTrip(0);
      }
      expect(got, inInclusiveRange((trips * 1.2).floor() - 1, trips * 1.2));
      g.tripGiftIx[dest] = Trips.cycle.indexOf(TripGift.postcard);
      _now = _now.add(const Duration(days: 7));
      if (g.tripGiftKind(dest) == TripGift.postcard && !g.tripPopular(dest)) {
        expect(g.tripPreview(f, dest).postcards, 1);
      }
    });
  });
}

/// 재단장할 수 있는 만큼 채운다.
void _readyToRenew(GameState g) {
  g
    ..upgrades[UpgradeType.basketTier] = Renewal.needBasketTier
    ..lifetimeCoins = 1e14;
  g.currentArea = min(g.renewNeedArea, Garden.live.length - 1);
  Garden.visited = Garden.sequence(g.currentArea)
      .take(g.currentArea + 1)
      .toList();
  if (!g.renewAreaReady) {
    g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
    g.landmarks[g.currentArea] = 1;
  }
}
