import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';

/// 사진 카드 (D-239) · 이벤트 정원 (D-240).
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(5), clock: () => now);
  setUp(() {
    now = DateTime(2027, 1, 3, 12);
    EventPass.debugEvent = null;
  });
  tearDown(() => EventPass.debugEvent = null);

  test('카드 키는 저장 · 해석이 같다', () {
    const c = PhotoCard(
      'bori',
      'winter',
      'pond',
      CardGrade.gold,
      CardEffect.lucky,
    );
    expect(PhotoCard.parse(c.key)?.key, c.key);
    expect(PhotoCard.parse('bad'), isNull);
    expect(PhotoCard.parse('a|b|c|9|0'), isNull);
  });

  test('같은 카드는 ×n, 효과는 n배로 쌓이고 상한이 없다', () {
    final g = make();
    final base = g.gardenMultiplier;
    const c = PhotoCard(
      'bori',
      '',
      'yard',
      CardGrade.rainbow,
      CardEffect.coins,
    );
    for (var i = 0; i < 20; i++) {
      g.addCard(c, 'card.src.pack');
    }
    expect(g.cards[c.key], 20);
    expect(g.cardFx(CardEffect.coins), closeTo(c.value * 20, 1e-9));
    expect(g.gardenMultiplier, closeTo(base + c.value * 20, 1e-9));
  });

  test('카드 효과가 기존 효과 자리에 더해진다', () {
    final g = make();
    final cap0 = g.energyCap;
    final regen0 = g.energyRegenSeconds;
    g.addCard(
      const PhotoCard(
        'bori',
        '',
        'yard',
        CardGrade.rainbow,
        CardEffect.energyCap,
      ),
      'x',
    );
    g.addCard(
      const PhotoCard(
        'dubu',
        '',
        'yard',
        CardGrade.rainbow,
        CardEffect.energyRegen,
      ),
      'x',
    );
    expect(g.energyCap, cap0 + 10);
    expect(g.energyRegenSeconds, lessThan(regen0));
  });

  test('무료 카드: 일반이 3번 이어지면 4번째는 반짝 이상', () {
    var hits = 0;
    for (var seed = 0; seed < 200; seed++) {
      final g = GameState(random: Random(seed), clock: () => now);
      var streak = 0;
      for (var i = 0; i < 12; i++) {
        final c = g.rollCard('card.src.stamp');
        if (c.grade == CardGrade.normal) {
          streak++;
          expect(streak, lessThan(PhotoCards.pity));
        } else {
          streak = 0;
          hits++;
        }
      }
    }
    expect(hits, greaterThan(0));
  });

  test('재단장하면 카드 한 장, 카드 · 이벤트 정원은 그대로', () {
    final g = make();
    g.level = 40;
    g.upgrades[UpgradeType.basketTier] = 13;
    g.lifetimeCoins = 8e12;
    g.eventGardens['onsen'] = {0, 1};
    g.addCard(
      const PhotoCard('bori', '', 'yard', CardGrade.normal, CardEffect.coins),
      'x',
    );
    expect(g.canRenew, isTrue);
    final n = g.cardCount;
    g.renew();
    expect(g.cardCount, n + 1);
    expect(g.eventPlaced('onsen'), {0, 1});
  });

  test('예전 앨범 사진은 일반 카드로 옮겨 담긴다', () {
    final g = make();
    final j = g.toJson()
      ..remove('cards')
      ..['album'] = ['bori:winter:0', 'dubu:spring:1'];
    final g2 = make()..loadJson(j);
    expect(g2.cardCount, 2);
    expect(g2.cards.keys.map((k) => PhotoCard.parse(k)!.grade).toSet(), {
      CardGrade.normal,
    });
  });

  test('결제 묶음 카드는 정해져 있다 (같은 키 = 같은 카드)', () {
    expect(PhotoCards.milestone('lv10').key, PhotoCards.milestone('lv10').key);
    expect(
      PhotoCards.energy('2027-1-3').key,
      PhotoCards.energy('2027-1-3').key,
    );
    final g = make();
    g.grantStarter();
    expect(g.cards[PhotoCards.starter.key], 1);
  });

  test('이벤트 정원: 그달에만 별로 놓고, 8개면 무지개 카드, 저장 · 매력 유지', () {
    final g = make();
    g.level = 10;
    EventPass.debugEvent = EventPass.byId('onsen');
    expect(g.eventGardenOpen?.event, 'onsen');
    g.stars = 2000;
    final m0 = g.gardenMultiplier;
    for (var i = 0; i < EventGardens.costs.length; i++) {
      expect(g.placeEventDecor('onsen', i), isTrue);
    }
    expect(g.stars, 2000 - EventGardens.costs.fold(0, (a, b) => a + b));
    expect(g.cards[PhotoCards.eventGarden(EventPass.byId('onsen')!).key], 1);
    expect(g.placeEventDecor('onsen', 0), isFalse);
    final cardCoins = g.cardFx(CardEffect.coins);
    expect(
      g.gardenMultiplier,
      closeTo(m0 + 8 * EventGardens.charm + cardCoins, 1e-9),
    );
    final g2 = make()..loadJson(g.toJson());
    expect(g2.eventPlaced('onsen').length, 8);
    // 달이 지나면 놓을 수 없지만 남는다
    EventPass.debugEvent = null;
    now = DateTime(2027, 2, 3);
    expect(g2.eventGardenOpen?.event, isNot('onsen'));
    expect(g2.eventGardenCharm, closeTo(8 * EventGardens.charm, 1e-9));
  });

  test('이벤트 정원: 별이 모자라거나 레벨이 낮으면 못 놓는다', () {
    final g = make();
    EventPass.debugEvent = EventPass.byId('onsen');
    g.level = 1;
    g.stars = 1000;
    expect(g.eventGardenOpen, isNull);
    g.level = 10;
    g.stars = EventGardens.costs.first - 1;
    expect(g.placeEventDecor('onsen', 0), isFalse);
    expect(Garden.areas, isNotEmpty);
  });

  test('이벤트 정원 = 정원 창 스테이지 E-01: 기본 정원이 되고, 다 꾸미면 원래 구역으로', () {
    final g = make();
    g.level = 10;
    EventPass.debugEvent = EventPass.byId('onsen');
    final ev = EventGardens.of('onsen')!;
    expect(ev.code, 'E-01');
    expect(ev.view, 1001);
    expect(Garden.areaAt(ev.view).id, 'ev_onsen');
    expect(Garden.areaAt(ev.view).decor.first.id, 'ev_onsen_pool');
    expect(g.homeArea, ev.view);
    expect(g.editable(ev.view), isTrue);
    expect(g.editable(g.currentArea), isTrue);
    expect(g.eventGardensVisible, [ev]);
    g.stars = 5000;
    expect(g.slotCost(ev.view, 3), EventGardens.costs.first);
    expect(g.placeAt(ev.view, 3), isTrue);
    expect(g.isPlaced(ev.view, 3), isTrue);
    expect(g.isPlaced(ev.view, 0), isFalse);
    expect(g.slotCost(ev.view, 0), EventGardens.costs[1]);
    for (var i = 0; i < 8; i++) {
      if (i != 3) g.placeAt(ev.view, i);
    }
    expect(g.eventDone('onsen'), isTrue);
    expect(g.homeArea, g.currentArea);
    expect(g.editable(ev.view), isFalse);
    // 일반 구역 진행은 그대로
    expect(g.placed, isEmpty);
    // 달이 지나도 정원 창에서 볼 수 있다
    EventPass.debugEvent = null;
    now = DateTime(2027, 2, 3);
    expect(g.eventGardensVisible, [ev]);
    expect(g.homeArea, g.currentArea);
  });

  test('장식 값 합: 하루 별 약 120 기준 8~9일치 (하루 한 개쯤)', () {
    final total = EventGardens.costs.fold(0, (a, b) => a + b);
    expect(total / 120, inInclusiveRange(7.5, 9.5));
  });
}
