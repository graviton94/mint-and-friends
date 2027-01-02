// D-432: 끝나는 날이 겹치지 않게 · 더 한 사람이 늦어지지 않게 (docs/plan/economy_model.md)
import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/econ.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/finale.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

final _at = DateTime(2027, 1, 5, 12);
GameState _make() => GameState(random: Random(3), clock: () => _at)
  ..tutorial = 99
  ..level = 40;

void _finish(GameState g, int area) {
  g.currentArea = area;
  g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
  for (var a = 0; a <= area; a++) {
    g.landmarks[a] = 1;
  }
}

void main() {
  group('재단장 조건', () {
    test('첫 재단장은 10등급 · 씨앗 8개, 그 뒤로는 받을 씨앗이 가진 씨앗만큼', () {
      expect(Renewal.needTierAt(1), 10);
      expect(Renewal.needTierAt(2), 11);
      expect(Renewal.minSeedsFor(1, 0), 8);
      for (final run in [2, 5, 6, 20]) {
        expect(Renewal.minSeedsFor(run, 40), 40, reason: '$run회차');
      }
      final g = _make()..lifetimeCoins = Renewal.coinsForSeeds(8);
      _finish(g, g.renewNeedArea - 1);
      g.upgrades[UpgradeType.basketTier] = 9;
      expect(g.canRenew, isFalse);
      g.upgrades[UpgradeType.basketTier] = 10;
      expect(g.canRenew, isTrue);
      g.lifetimeCoins = Renewal.coinsForSeeds(7);
      expect(g.canRenew, isFalse);
    });

    test('업데이트하던 회차는 예전 조건 그대로: 할 수 있던 재단장이 막히지 않는다', () {
      final g = _make()
        ..renewCount = 4
        ..seedsTotal = 90;
      expect(g.priceRuns, 0);
      expect(g.renewMinSeeds, 15);
      g.priceRuns = 1;
      expect(g.renewMinSeeds, 90);
      // 6회차부터는 예전에도 가진 씨앗만큼이었다
      g
        ..priceRuns = 0
        ..renewCount = 7;
      expect(g.renewMinSeeds, 90);
    });

    test('추천: 다음 정원이 이미 본 곳이면 더 가 보라고 하지 않는다', () {
      final was = Garden.ready;
      Garden.ready = (_) => true;
      addTearDown(() => Garden.ready = was);
      final g = _make()..lifetimeCoins = Renewal.coinsForSeeds(400);
      g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
      final last = g.renewNeedArea - 1;
      _finish(g, last);
      g.areaBest = last;
      expect(g.canRenew, isTrue);
      expect(g.renewRecommended, isFalse, reason: '다음은 처음 보는 정원');
      g.renewCount = 2;
      _finish(g, g.renewNeedArea - 1);
      g.areaBest = g.renewNeedArea;
      expect(g.atRoadEnd, isFalse);
      expect(g.renewRecommended, isTrue);
    });
  });

  test('회차가 길었으면 18일치만큼만 다음 수입 조건에 친다 (한 번 늘어진 회차가 계속 늘어지지 않게)', () {
    double prev(int days) {
      final g = _make()..lifetimeCoins = Renewal.coinsForSeeds(400);
      g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
      _finish(g, g.renewNeedArea - 1);
      g
        ..runStartDay = 10
        ..stats[Stat.daysPlayed] = 10 + days;
      final run = g.runCoins;
      expect(g.renew(), greaterThan(0));
      expect(g.runStartDay, 10 + days);
      return g.prevRunCoins / run;
    }

    expect(prev(5), 1);
    expect(prev(18), 1);
    expect(prev(36), closeTo(0.5, 1e-9));
    // 저장했다 켜도 남고, 예전 저장은 다음 재단장부터 센다
    final g = _make()..runStartDay = 7;
    expect((_make()..load(g.encode())).runStartDay, 7);
    expect((_make()..load(_make().encode())).runStartDay, isNull);
  });

  test('다시 꾸미는 정원: 5회차까지 절반, 6회차부터 앞쪽일수록 싸고 4분의 1 밑으로는 안 내려간다', () {
    for (var n = 0; n < 12; n++) {
      expect(Renewal.revisitCost(n, 2), Renewal.revisitDecorCost);
      expect(Renewal.revisitCost(n, 5), Renewal.revisitDecorCost);
    }
    // 지난번에 멈춘 정원은 이어서 꾸민다
    expect(Renewal.revisitCost(0, 6), Renewal.resumeCost);
    for (var n = 1; n < 12; n++) {
      expect(
        Renewal.revisitCost(n + 1, 6),
        lessThanOrEqualTo(Renewal.revisitCost(n, 6)),
      );
      expect(Renewal.revisitCost(n, 6), greaterThanOrEqualTo(0.25));
    }
    // 그래도 뒤 정원이 앞 정원보다 싸지는 않다
    final g = _make()
      ..renewCount = 9
      ..areaBest = 6;
    var was = 0;
    for (var a = 0; a < 6; a++) {
      g.currentArea = a;
      expect(g.decorCost(0), greaterThan(was), reason: '$a');
      was = g.decorCost(0);
    }
  });

  test('재단장 창의 "놓아 본 장식 −70%" 는 6회차부터 다시 꾸밀 정원들의 평균과 맞는다', () {
    for (var best = 5; best < 12; best++) {
      final all = [for (var b = 0; b <= best; b++) Renewal.revisitCost(b, 6)];
      final off = 1 - all.reduce((a, b) => a + b) / all.length;
      expect(off, closeTo(0.7, 0.04), reason: '$best');
    }
  });

  test('이벤트가 붙잡는 별: 첫 회차 3분의 2, 꽃을 다 피운 뒤 6회차부터 1.75배 (D-433 · D-472)', () {
    int cost(int run, {int bloom = 0}) {
      final g = _make()
        ..renewCount = run
        ..bloom = bloom
        ..starDays.addAll({'2027-01-03': 1000, '2027-01-04': 1000});
      return g.eventBase(EventGardens.all.first.event);
    }

    // 본 정원 값에 맞춰 내리기(D-475)는 따로 본다 (d239_test)
    Tuning.eventLow = 1;
    addTearDown(
      () => Tuning.eventLow = Tuning.defaults['event_low']! as double,
    );
    expect(cost(2), 1000);
    expect(cost(1), 667);
    expect(cost(5), 1000);
    expect(cost(6), 1000);
    expect(cost(6, bloom: Bloom.waters), 1750);
  });

  group('끝나는 날', () {
    test('값이 끝나는 차례가 뚜렷하다: 이웃한 만렙 값이 열 배 넘게 다르다', () {
      final ends = [
        Econ.friendCost(0, 59),
        Econ.tripFastCost(Econ.tripFastMax - 1),
        Econ.tripGiftCost(Econ.tripGiftMax - 1),
        Econ.friendCost(15, 59),
        Econ.landmarkCost(11, 99),
      ];
      for (var i = 1; i < ends.length; i++) {
        expect(ends[i], greaterThan(ends[i - 1] * 10), reason: '$i');
      }
    });

    test('뒤 정원 디자인이 늘 더 비싸고, 뒤 친구가 늘 같거나 더 비싸다', () {
      for (var a = 1; a < 13; a++) {
        expect(Econ.styleCost(a, 0), greaterThan(Econ.styleCost(a - 1, 0)));
      }
      for (var f = 1; f < 16; f++) {
        for (final lv in [0, 20, 59]) {
          expect(
            Econ.friendCost(f, lv),
            greaterThanOrEqualTo(Econ.friendCost(f - 1, lv)),
          );
        }
      }
    });

    test('바구니 등급은 52 뒤에도 값이 오르지만 나오는 단계는 그대로', () {
      final g = _make()..upgrades[UpgradeType.basketTier] = 52;
      final level = g.spawnLevelOf(Chain.flower);
      final value = g.valueOf(Chain.flower, level);
      g.upgrades[UpgradeType.basketTier] = 60;
      expect(g.spawnLevelOf(Chain.flower), level);
      expect(
        g.valueOf(Chain.flower, level) / value,
        closeTo(pow(GameConfig.valueGrowth, 8), 1),
      );
    });
  });

  test('늦게 열리는 바구니일수록 아이템 값이 높다', () {
    final v = [for (final c in Chain.values) GameConfig.chainValue[c]!];
    expect(v[0], v[1]);
    for (var i = 2; i < v.length; i++) {
      expect(v[i], greaterThan(v[i - 1]), reason: Chain.values[i].name);
    }
  });

  test('저장했다 켜도 재단장 조건이 그대로', () {
    final g = _make()
      ..renewCount = 3
      ..seedsTotal = 50
      ..priceRuns = 2;
    final h = _make()..load(jsonEncode(jsonDecode(g.encode())));
    expect(h.renewMinSeeds, 50);
  });
}
