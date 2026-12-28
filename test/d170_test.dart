import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

/// D-170: 7장 사과 사슬 · 사과 상자 · 사과 강화 · 과수원 세트(반짝).
void main() {
  final chainsBefore = Chains.ready;
  final gardenBefore = Garden.ready;
  setUp(() {
    Garden.ready = (_) => true;
    Chains.ready = (_) => true;
    Tuning.orchardOpen = false;
    Garden.visited = [];
  });
  tearDown(() {
    Chains.ready = chainsBefore;
    Garden.ready = gardenBefore;
    Tuning.orchardOpen = false;
    Garden.visited = [];
  });
  GameState make() => GameState(random: Random(1));

  test('사과 사슬은 맨 뒤에 붙고 30단계 · 상자는 4번째', () {
    expect(Chain.values.last, Chain.fruit);
    expect(Chains.baseArtLevels(Chain.fruit), 30);
    expect(Chains.maxLevel(Chain.fruit), 30);
    expect(Chains.baskets[3], [Chain.fruit]);
    expect(Chains.basketIcon[3], 'apple_crate');
    expect(
      UpgradeType.values.skip(UpgradeType.stardustSpark.index + 1).take(2),
      [UpgradeType.fruitPower, UpgradeType.fruitSpark],
    );
    expect(Upgrades.sparkOf(Chain.fruit), UpgradeType.fruitSpark);
    expect(Upgrades.powerOf(Chain.fruit), UpgradeType.fruitPower);
  });

  test('과수원이 닫혀 있으면 사과 상자 · 사과 강화가 숨는다', () {
    final g = make()..currentArea = 9;
    expect(g.basketOpen(3), isFalse);
    expect(g.openBaskets.contains(3), isFalse);
    expect(g.upgradeHidden(UpgradeType.fruitPower), isTrue);
    expect(g.upgradeHidden(UpgradeType.fruitSpark), isTrue);
    expect(g.upgradeFeatureLocked(UpgradeType.fruitPower), isTrue);
    expect(g.canBuyUpgrade(UpgradeType.fruitPower), isFalse);
    expect(g.upgradeHidden(UpgradeType.teaPower), isFalse);
  });

  test('그림이 없으면 과수원에 가도 사과 상자는 닫혀 있다', () {
    Tuning.orchardOpen = true;
    Chains.ready = (c) => c != Chain.fruit;
    final g = make()..currentArea = 6;
    expect(Garden.areaAt(6).id, 'orchard');
    expect(g.reachedArea('orchard'), isTrue);
    expect(g.basketOpen(3), isFalse);
    expect(g.upgradeHidden(UpgradeType.fruitPower), isTrue);
  });

  test('과수원에 닿고 그림이 있으면 열린다 (그 전 구역에서는 닫혀 있다)', () {
    Tuning.orchardOpen = true;
    final g = make()..currentArea = 5;
    expect(g.reachedArea('orchard'), isFalse);
    expect(g.basketOpen(3), isFalse);
    g.currentArea = 6;
    expect(g.basketOpen(3), isTrue);
    expect(g.openBaskets, contains(3));
    expect(g.upgradeHidden(UpgradeType.fruitSpark), isFalse);
  });

  test('사과는 30단계 모두 바로 (오프셋만큼 높은 단계로 나온다)', () {
    expect(Chains.levelOffset(Chain.fruit), Chains.fruitOffset);
    expect(
      GameConfig.valueOf(Chain.fruit, 1) > GameConfig.valueOf(Chain.tea, 1),
      isTrue,
    );
  });

  test('과수원 세트 = 반짝: 과수원 자리에만 붙고 확률에 더해진다', () {
    Tuning.orchardOpen = true;
    final g = make()..currentArea = 6;
    expect(g.setEffectAt(6), SetEffect.sparkle);
    expect(g.setEffectAt(5), DecorSets.effects[5]);
    expect(g.setAreaOf(SetEffect.sparkle), 6);
    expect(g.styleGemsAt(6), 80 + 40 * 6);
    final g0 = g.giftChance(Chain.flower), r0 = g.rainbowChance(Chain.flower);
    g.ownedStyles = {for (var i = 0; i < Garden.slotsPerArea; i++) '6:$i:2'};
    expect(g.setTier(6), 2);
    final full = DecorSets.full[SetEffect.sparkle]!;
    expect(g.setBonus(SetEffect.sparkle), closeTo(full, 1e-9));
    expect(g.giftChance(Chain.flower) - g0, closeTo(full * 2 / 3, 1e-9));
    expect(g.rainbowChance(Chain.flower) - r0, closeTo(full / 3, 1e-9));
    // 꾸밈 점수에도 과수원 자리가 들어간다
    expect(
      g.decorScore,
      closeTo(Garden.slotsPerArea * DecorSets.specialPoint, 1e-9),
    );
  });

  test('과수원이 없는 저장본: 7번째 자리에는 세트 효과가 없다', () {
    final g = make()..currentArea = 7;
    expect(Garden.areaAt(6).id, 'yard');
    expect(g.setEffectAt(6), isNull);
    expect(g.setAreaOf(SetEffect.sparkle), -1);
    expect(g.setBonus(SetEffect.sparkle), 0);
  });

  test('사과 강화 · 사과 아이템이 저장 · 불러오기에서 그대로', () {
    Tuning.orchardOpen = true;
    final g = make()..currentArea = 6;
    g.upgrades[UpgradeType.fruitPower] = 3;
    g.upgrades[UpgradeType.fruitSpark] = 2;
    g.board[0] = Item(9001, Chain.fruit, 5);
    g.basket = 3;
    final h = make()..loadJson(g.toJson());
    expect(h.lv(UpgradeType.fruitPower), 3);
    expect(h.lv(UpgradeType.fruitSpark), 2);
    expect(h.board[0]?.chain, Chain.fruit);
    expect(h.board[0]?.level, 5);
    expect(h.basketOpen(3), isTrue);
  });

  test('예전 저장본(사과 없음)은 그대로 불러온다', () {
    final g = make()..currentArea = 3;
    g.upgrades[UpgradeType.teaPower] = 4;
    final j = g.toJson();
    final h = make()..loadJson(j);
    expect(h.lv(UpgradeType.teaPower), 4);
    expect(h.lv(UpgradeType.fruitPower), 0);
    expect(h.basketOpen(3), isFalse);
  });

  testWidgets('실제 그림(30장 + 상자): 과수원이 닫혀 있으면 숨고, 열리면 준비됨', (tester) async {
    await tester.runAsync(Art.init);
    for (var l = 1; l <= 30; l++) {
      expect(
        Art.has('assets/art/items/fruit_${l.toString().padLeft(2, '0')}.webp'),
        isTrue,
        reason: 'fruit $l',
      );
    }
    expect(Art.has('assets/art/icons/apple_crate.webp'), isTrue);
    Tuning.orchardOpen = false;
    expect(Chains.ready(Chain.fruit), isFalse);
    expect(Chains.ready(Chain.tea), isTrue);
    final g = make()..currentArea = 9;
    expect(g.basketOpen(3), isFalse);
    expect(g.upgradeHidden(UpgradeType.fruitPower), isTrue);
    Tuning.orchardOpen = true;
    expect(Chains.ready(Chain.fruit), isTrue);
  });
}
