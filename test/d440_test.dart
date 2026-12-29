import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-440: 10장 떡 · 사과 · 떡 바구니.
void main() {
  final chainsBefore = Chains.ready,
      gardenBefore = Garden.ready,
      artBefore = Chains.basketArtReady;
  void open(int gardens) {
    Tuning.orchardOpen = gardens > 6;
    Tuning.forestOpen = gardens > 7;
    Tuning.cloudOpen = gardens > 8;
    Tuning.bambooOpen = gardens > 9;
  }

  setUp(() {
    Garden.ready = (_) => true;
    Chains.ready = (_) => true;
    Chains.basketArtReady = (_) => true;
    Garden.visited = [];
    open(10);
  });
  tearDown(() {
    Chains.ready = chainsBefore;
    Garden.ready = gardenBefore;
    Chains.basketArtReady = artBefore;
    Garden.visited = [];
    open(0);
  });
  GameState at(int area) => GameState(random: Random(1))
    ..level = 60
    ..currentArea = area;

  test('저장 번호는 맨 뒤: 예전 저장의 아이템 번호가 밀리지 않는다', () {
    expect(Chain.values.last, Chain.mochi);
    expect(Chain.mochi.index, 5);
  });

  test('대나무 찻집에 닿으면 사과 상자가 사과 · 떡 바구니가 된다. 바구니는 늘 셋까지', () {
    final before = at(8);
    expect(before.openBaskets, [0, 3, 4]);
    expect(before.availableChains, isNot(contains(Chain.mochi)));
    final g = at(9);
    expect(Garden.areaAt(9).id, 'bamboo_garden');
    expect(g.openBaskets, [0, 4, 6]);
    expect(Chains.baskets[6], [Chain.fruit, Chain.mochi]);
    expect(g.availableChains.toSet(), Chain.values.toSet());
    expect(g.availableChains.length, Chain.values.length);
    expect(g.basketOf(Chain.fruit), 6);
    expect(g.basketOf(Chain.mochi), 6);
  });

  test('떡 강화는 떡이 나와야 보이고, 사과 강화는 합쳐도 그대로 보인다', () {
    final a = at(8), b = at(9);
    for (final t in [UpgradeType.mochiPower, UpgradeType.mochiSpark]) {
      expect(a.upgradeHidden(t), isTrue);
      expect(b.upgradeHidden(t), isFalse);
      expect(b.upgradeBasketLocked(t), isFalse);
    }
    for (final t in [UpgradeType.fruitPower, UpgradeType.fruitSpark]) {
      expect(a.upgradeHidden(t), isFalse);
      expect(b.upgradeHidden(t), isFalse);
      expect(b.upgradeBasketLocked(t), isFalse);
    }
  });

  test('사과 상자를 쓰던 사람도 새 바구니로 이어진다. 저장해도 그대로', () {
    final g = at(9)..basket = 3;
    g.upgrades[UpgradeType.mochiPower] = 4;
    g.board[0] = Item(9001, Chain.mochi, 5);
    final h = GameState(random: Random(1))..loadJson(g.toJson());
    expect(h.lv(UpgradeType.mochiPower), 4);
    expect(h.board[0]?.chain, Chain.mochi);
    expect(h.board[0]?.level, 5);
    expect(h.openBaskets, [0, 4, 6]);
  });

  test('바구니 미리 열기: 찻집에 한 번 닿았으면 재단장 뒤 첫 정원부터 나온다', () {
    final g = at(0)
      ..areaBest = 9
      ..seedPerks[SeedPerk.basketPreopen] = 2;
    expect(g.openBaskets, [0, 4, 6]);
    final before = at(0)
      ..areaBest = 8
      ..seedPerks[SeedPerk.basketPreopen] = 2;
    expect(before.openBaskets, isNot(contains(6)));
  });

  testWidgets('실제 그림: 찻집이 닫혀 있으면 도감에도 없고, 열리면 준비됨', (tester) async {
    await tester.runAsync(Art.init);
    expect(Art.has('assets/art/icons/apple_mochi_basket.webp'), isTrue);
    open(9);
    expect(Chains.ready(Chain.mochi), isFalse);
    expect(at(8).openBaskets, [0, 3, 4]);
    open(10);
    expect(Chains.ready(Chain.mochi), isTrue);
  });
}
