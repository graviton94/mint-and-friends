import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-178: 재단장 회차 · 회차 상한 · 정원도 처음부터 · 합친 바구니 · 정원 앨범 · 장식 할인.
void main() {
  final now = DateTime(2026, 1, 1, 12);
  GameState make() => GameState(random: Random(3), clock: () => now);

  GameState readyToRenew() {
    final g = make();
    g.level = 40;
    g.upgrades[UpgradeType.basketTier] = 13;
    g.lifetimeCoins = 8e12;
    g.currentArea = 3;
    g.placed = {0, 2};
    g.friends.add('dubu');
    g.landmarks[1] = 2;
    g.decorStyle['1:0'] = 2;
    g.ownedStyles.add('1:0:2');
    return g;
  }

  test('회차 상한: 1회차 13 · 회차마다 +1, 6회차부터 +2 · 최대 70 (D-180 · D-431 · D-432)', () {
    expect(Upgrades.basketTierCap(1), 13);
    expect(Upgrades.basketTierCap(2), 14);
    expect(Upgrades.basketTierCap(5), 17);
    expect(Upgrades.basketTierCap(6), 19);
    expect(Upgrades.basketTierCap(7), 21);
    expect(Upgrades.basketTierCap(100), Upgrades.basketTierMax);
    final g = make();
    g.level = 200;
    g.coins = 1e300;
    g.upgrades[UpgradeType.basketTier] = 13;
    expect(g.upgradeRunCapped(UpgradeType.basketTier), isTrue);
    expect(g.affordableUpgrades(UpgradeType.basketTier), 0);
    g.renewCount = 3;
    expect(g.upgradeRunCapped(UpgradeType.basketTier), isFalse);
  });

  test('재단장: 장식 · 구역은 처음부터, 랜드마크 · 디자인 · 친구 · 닿은 구역은 남고 앨범에 한 장', () async {
    final g = readyToRenew();
    expect(g.canRenew, isTrue);
    g.renew();
    expect(g.currentArea, 0);
    expect(g.placed, isEmpty);
    expect(g.basket, 0);
    expect(g.areaBest, 3);
    expect(g.areaTop, 3);
    expect(g.landmarkLevel(1), 2);
    expect(g.styleOf(1, 0), 2);
    expect(g.friends, contains('dubu'));
    final snap = g.gardens.single;
    expect(snap.run, 1);
    expect(snap.areas, 3);
    expect(snap.placed, [0, 2]);
    expect(snap.styles, {'1:0': 2});
    // 저장 · 불러오기
    final g2 = make()..loadJson(g.toJson());
    expect(g2.areaBest, 3);
    expect(g2.currentArea, 0);
    expect(g2.gardens.single.placed, [0, 2]);
    // 다시 꾸민 구역: 산 디자인은 그대로, 완성해도 '처음' 이 아니다
    expect(g2.isPlaced(1, 0), isFalse);
    g2.stars = 1 << 40;
    g2.level = 99;
    final events = <GameEvent>[];
    final sub = g2.events.listen(events.add);
    for (var s = 0; s < Garden.slotsPerArea; s++) {
      expect(g2.placeDecor(s), isTrue, reason: 'slot $s');
    }
    expect(g2.buildLandmark(0), isTrue);
    expect(g2.buildPath(), isTrue);
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    final done = events.whereType<AreaCompletedEvent>().single;
    expect(done.first, isFalse);
    expect(events.whereType<PathBuiltEvent>().single.first, isFalse);
    expect(g2.styleOf(0, 0), 0);
    expect(g2.currentArea, 1);
  });

  test('예전 저장(areaBest 없음)은 지금 구역이 닿은 구역', () {
    final g = make();
    g.currentArea = 4;
    final j = g.toJson();
    expect(j.containsKey('areaBest'), isFalse);
    final g2 = make()..loadJson(j);
    expect(g2.areaTop, 4);
    expect(g2.currentArea, 4);
  });

  test('저장 비교: 재단장 뒤 저장이 재단장 전 저장보다 앞선다', () {
    final g = readyToRenew();
    final before = g.progressScore;
    g.renew();
    expect(g.progressScore, greaterThan(before));
  });

  test('장식 할인: 단계마다 −5%, 최대 −40%', () {
    final g = make();
    final base = g.decorCost(0);
    g.seedPerks[SeedPerk.decorDiscount] = 8;
    expect(Renewal.of(SeedPerk.decorDiscount).maxLevel, 8);
    expect(g.decorCost(0), (base * 0.6).round());
  });

  test('합친 바구니: 사과 상자가 열리고 그림이 있으면 찻잎 · 별가루가 하나로', () {
    final ready = Chains.ready;
    final art = Chains.basketArtReady;
    final gReady = Garden.ready;
    addTearDown(() {
      Chains.ready = ready;
      Chains.basketArtReady = art;
      Garden.ready = gReady;
      Tuning.orchardOpen = false;
      Garden.visited = [];
    });
    Garden.ready = (_) => true;
    Tuning.orchardOpen = true;
    Garden.visited = [];
    Chains.ready = (_) => true;
    Chains.basketArtReady = (_) => false;
    final g = make();
    g.level = 200;
    final orchard = Garden.sequence(9).take(10).toList().indexOf('orchard');
    expect(orchard, greaterThan(3));
    g.currentArea = orchard;
    expect(g.openBaskets, [0, 1, 2, 3]); // 그림이 없으면 따로
    Chains.basketArtReady = (_) => true;
    expect(g.openBaskets, [0, 4, 3].toList()..sort());
    expect(g.basketOf(Chain.tea), 4);
    expect(g.basketOf(Chain.stardust), 4);
    // 반반으로 나온다
    g.basket = 4;
    final seen = <Chain>{};
    for (var i = 0; i < 40; i++) {
      final cell = g.spawnForTest();
      if (cell == null) break;
      seen.add(g.board[cell]!.chain);
      g.board[cell] = null;
    }
    expect(seen, {Chain.tea, Chain.stardust});
    // 재단장 뒤 과수원 전으로 돌아가면 다시 따로
    g.currentArea = 3;
    expect(g.openBaskets.contains(4), isFalse);
    expect(g.openBaskets, containsAll([1, 2]));
  });
}
