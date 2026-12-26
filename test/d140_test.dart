import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// 기능 점검(D-140)에서 고친 것들이 다시 깨지지 않게.
void main() {
  late DateTime now;
  GameState make() =>
      GameState(random: Random(7), clock: () => now)
        ..areaBest = 1; // 시즌 이벤트는 두 번째 구역부터 (D-244)
  setUp(() {
    EventPass.debugEvent = null;
    now = DateTime(2027, 1, 20, 12);
  });

  test('달이 바뀌면 받지 않은 이벤트 보상(패스 포함)을 챙겨 준다', () {
    final g = make();
    expect(g.currentEvent?.id, 'onsen');
    g.eventStep = EventPass.steps; // 끝까지 갔지만 하나도 안 받음
    g.grantEventPass();
    final gems0 = g.gems;
    now = DateTime(2027, 2, 1, 9);
    expect(g.currentEvent?.id, 'cocoa');
    expect(g.eventStep, 0);
    // 재화는 쪽지로, 의상 · 기념품은 바로
    final m = g.mail.where((m) => m.id == 'event-left-onsen').single;
    expect(m.reward.gems, greaterThan(0));
    expect(g.ownedOutfits, contains('bori:onsen'));
    expect(g.souvenirs, contains('onsen'));
    g.claimMail(m.id);
    expect(g.gems, greaterThan(gems0));
    // 두 번 챙기지 않는다
    now = DateTime(2027, 2, 2, 9);
    g.currentEvent;
    expect(g.mail.where((m) => m.id.startsWith('event-left')).length, 1);
  });

  test('다음 달 이벤트로 넘어가도, 마지막 이벤트가 끝난 뒤에도 남은 보상을 받는다', () {
    now = DateTime(2027, 3, 10, 12);
    final g = make();
    expect(g.currentEvent?.id, 'bloom');
    g.eventStep = 3;
    now = DateTime(2027, 4, 2, 12);
    expect(g.currentEvent?.id, 'rain');
    expect(g.eventStep, 0);
    expect(g.mail.any((m) => m.id == 'event-left-bloom'), isTrue);

    now = DateTime(2027, 12, 10, 12);
    expect(g.currentEvent?.id, 'snowfest');
    g.eventStep = 3;
    now = DateTime(2028, 1, 2, 12);
    expect(g.currentEvent, isNull);
    expect(g.mail.any((m) => m.id == 'event-left-snowfest'), isTrue);
  });

  test('이벤트 패스 환불: 패스와 받은 프리미엄 다이아를 되돌린다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 5;
    g.grantEventPass();
    final before = g.gems;
    final r = g.claimEventStep(0, premium: true)!;
    final got = g.rewardAmount(r);
    expect(g.gems, before + got);
    expect(g.revokePurchase('o1', Offers.eventPass, 0), isTrue);
    expect(g.hasEventPass, isFalse);
    expect(g.gems, before);
  });

  test('에너지 묶음 환불: 다이아 · 에너지 · 부스트를 되돌린다', () {
    final g = make();
    final e0 = g.energy, g0 = g.gems;
    g.grantEnergyBundle();
    expect(g.revokePurchase('o2', Offers.energy, EnergyBundle.gems), isTrue);
    expect(g.gems, g0);
    expect(g.energy, e0);
    expect(g.boostTokens[BoostKind.energy] ?? 0, 0);
  });

  test('재단장해도 아직 끝내지 않은 구역의 일기는 열리지 않는다', () {
    GameState plain() => GameState(random: Random(7), clock: () => now);
    final g = plain();
    g.renewCount = 2;
    g.diaryFound.addAll([0, 1, 2, 3, 4, 5]); // 예전 버전이 채운 것
    final g2 = plain()..loadJson(g.toJson());
    expect(g2.currentArea, 0);
    expect(g2.diaryFound.where((p) => p <= 5), isEmpty);
  });

  test('팔기 · 되돌리기를 반복해도 시간당 수입이 부풀지 않는다', () {
    final g = make();
    final cell = g.unlockedCells.first;
    g.board[cell] = Item(999, Chain.flower, 12);
    for (var i = 0; i < 30; i++) {
      g.sell(cell);
      g.undoSell();
    }
    for (var i = 0; i < 400; i++) {
      g.tick(1);
    }
    final fresh = make();
    fresh.board[cell] = Item(999, Chain.flower, 12);
    for (var i = 0; i < 400; i++) {
      fresh.tick(1);
    }
    expect(g.earnRate, closeTo(fresh.earnRate, fresh.earnRate * 0.05 + 1));
  });

  test('짧게 나갔다 와도 에너지는 그만큼 찬다', () {
    final g = make();
    g.energy = 0;
    g.tick(1);
    now = now.add(const Duration(seconds: 50));
    expect(g.computeOffline(), isNull);
    expect(g.energyProgress, greaterThan(0));
  });

  test('장터: 고른 상품이 바뀌었으면 사지 않는다', () {
    final g = make();
    final o = g.offers.first;
    final other = g.offers.last;
    expect(g.buyOffer(0, expect: other), BuyResult.sold);
    expect(o.sold, isFalse);
  });

  test('판매가 = 칸에 보이는 시간당 값, 강화가 오르면 같이 오른다 (D-141)', () {
    final g = make();
    final it = Item(1, Chain.flower, 11);
    expect(g.sellPrice(it), closeTo(g.itemIncomePerHour(it), 1e-6));
    final before = g.sellPrice(it);
    g.upgrades[Upgrades.powerOf(Chain.flower)] = 20;
    expect(g.sellPrice(it), greaterThan(before));
  });

  test('이야기 중인 친구는 오늘 별 부탁이 끝나도 부탁을 계속한다 (D-149)', () {
    final g = make();
    g.currentArea = 1;
    g.friends.addAll(['dubu', 'kwak', 'nabi']);
    for (final f in g.friends) {
      g.starOrdersUsed[f] = g.starOrderLimit(f);
    }
    g.episodeFriend = 'kwak';
    g.orders.clear();
    g.fillOrdersForTest();
    expect(g.orders.map((o) => o.friendId), contains('kwak'));
    final o = g.orders.firstWhere((o) => o.friendId == 'kwak');
    expect(g.orderGivesStars(o), isFalse); // 별은 한도대로, 코인만
    // 이야기가 끝나면 다시 한도대로
    g.episodeFriend = null;
    g.orders.clear();
    g.fillOrdersForTest();
    expect(g.orders.where((o) => o.friendId == 'kwak'), isEmpty);
  });

  test('바구니 등급을 올려도 이미 받은 부탁의 별은 그대로 (D-152)', () {
    final g = make();
    g.level = 40;
    g.coins = 1e15;
    g.currentArea = 2;
    g.orders
      ..clear()
      ..add(
        Order(
          900,
          'bori',
          Chain.flower,
          10,
          Garden.orderStars(g.relLevel(Chain.flower, 10)),
        ),
      );
    final before = {for (final o in g.orders) o.id: o.stars};
    expect(before[900], greaterThan(1));
    // 다섯 번째 계단에서 등급이 오른다 (D-151)
    for (var i = 0; i < 5; i++) {
      expect(g.buyUpgrade(UpgradeType.basketTier), isTrue);
    }
    for (final o in g.orders) {
      if (before.containsKey(o.id)) expect(o.stars, before[o.id]);
    }
    expect(g.orders.any((o) => o.id == 900), isTrue);
  });
}
