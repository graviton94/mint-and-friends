import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/ui/story_talk.dart';

/// 본 정원 값에 맞춰 내리기(D-475)를 끄고 제 값만 본다.
void fullPrice() {
  Tuning.eventLow = 1;
  addTearDown(() => Tuning.eventLow = Tuning.defaults['event_low']! as double);
}

/// 사진 카드 (D-239) · 이벤트 정원 (D-240).
void main() {
  late DateTime now;
  GameState make() =>
      GameState(random: Random(5), clock: () => now)
        ..areaBest = 1; // 시즌 이벤트는 두 번째 구역부터 (D-244)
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

  test('같은 카드는 ×n, 효과는 쌓이지만 효과마다 천장에 점점 가까워진다 (D-298)', () {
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
    final want = PhotoCards.effective(CardEffect.coins, c.value * 20);
    expect(g.cardFx(CardEffect.coins), closeTo(want, 1e-9));
    expect(want, lessThan(PhotoCards.caps[CardEffect.coins]!));
    expect(g.gardenMultiplier, closeTo(base + want, 1e-9));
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
    // 무지개 +10 → 천장 80 에 맞춘 실제 값 (+9)
    expect(g.energyCap - cap0, inInclusiveRange(9, 10));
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
    g.currentArea = g.renewNeedArea;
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
    g.stars = 20000;
    final s0 = g.stars;
    var paid = 0;
    for (var i = 0; i < EventGardens.count; i++) {
      paid += g.eventDecorCost('onsen');
      expect(g.placeEventDecor('onsen', i), isTrue);
    }
    expect(g.stars, s0 - paid);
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
    g.stars = 0;
    g.stars = g.eventDecorCost('onsen') - 1;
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
    // 큰 알림을 보기 전에는 원래 구역 그대로
    expect(g.homeArea, g.currentArea);
    g.markEventNotice('onsen');
    expect(g.homeArea, ev.view);
    expect(g.editable(ev.view), isTrue);
    expect(g.editable(g.currentArea), isTrue);
    expect(g.eventGardensVisible, [ev]);
    g.stars = 5000;
    final base = g.eventBase('onsen');
    expect(g.slotCost(ev.view, 3), EventGardens.costAt(base));
    expect(g.placeAt(ev.view, 3), isTrue);
    expect(g.isPlaced(ev.view, 3), isTrue);
    expect(g.isPlaced(ev.view, 0), isFalse);
    // 다음 장식 값: 별이 줄었으니 얹힌 몫도 준다 (D-355)
    expect(g.slotCost(ev.view, 0), lessThan(EventGardens.costAt(base)));
    for (var i = 0; i < 8; i++) {
      g.stars = 5000;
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
    // (2월엔 코코아 정원 E-02 도 함께 열린다, D-245)
    expect(g.eventGardensVisible, contains(ev));
    expect(g.homeArea, g.currentArea);
  });

  test('이벤트 이야기는 정원 꾸미기를 따라간다: 3 · 5개째와 완성 (D-354)', () {
    final g = make();
    g.level = 10;
    EventPass.debugEvent = EventPass.byId('onsen');
    g.stars = 20000;
    expect(g.eventStoryByGarden, isTrue);
    final seen = <String>[];
    for (var i = 0; i < 8; i++) {
      g.placeEventDecor('onsen', i);
      final act = g.eventActDue;
      if (act != null) {
        seen.add('${i + 1}:$act');
        expect(TalkScene.byKey('ev:onsen:$act'), isNotNull);
        g.markEventStorySeen('onsen:$act');
      }
    }
    expect(seen, ['3:1a', '5:1', '8:2']);
    expect(g.eventActDue, isNull);
    // 놓친 장면은 앞에서부터 다시
    g.eventStorySeen.removeAll(['onsen:1a', 'onsen:2']);
    expect(g.eventActDue, '1a');
    // 정원이 있는 이벤트는 네 장면이 모두 있다
    for (final e in EventGardens.all) {
      for (final (_, act) in GameState.eventActs) {
        expect(TalkScene.byKey('ev:${e.event}:$act'), isNotNull);
      }
    }
    EventPass.debugEvent = null;
  });

  GameState earning(Map<int, int> days) {
    final g = make()..level = 10;
    for (final MapEntry(:key, :value) in days.entries) {
      g.starDays['2027-1-$key'] = value;
    }
    EventPass.debugEvent = EventPass.byId('onsen');
    addTearDown(() => EventPass.debugEvent = null);
    return g;
  }

  test('다음 이벤트 장식 값: 앞 장식을 놓을 때의 별 수입, 그 뒤로는 내려가기만 (D-355)', () {
    fullPrice();
    final g = earning({for (var d = 1; d <= 6; d++) d: 400})..renewCount = 2;
    now = DateTime(2027, 1, 7);
    expect(g.eventDecorCost('onsen'), 240);
    // 적게 버는 날이 이어지면 내려간다
    for (var d = 7; d <= 13; d++) {
      g.starDays['2027-1-$d'] = 100;
    }
    g.starDays.removeWhere((k, _) => int.parse(k.split('-').last) < 7);
    now = DateTime(2027, 1, 14);
    expect(g.eventDecorCost('onsen'), 60);
    // 많이 벌어도 지금 모으던 장식 값은 그대로, 다음 장식부터 오른다
    for (var d = 14; d <= 20; d++) {
      g.starDays['2027-1-$d'] = 900;
    }
    g.starDays.removeWhere((k, _) => int.parse(k.split('-').last) < 14);
    now = DateTime(2027, 1, 21);
    expect(g.eventDecorCost('onsen'), 60);
    g.stars = 60;
    expect(g.placeEventDecor('onsen', 0), isTrue);
    expect(g.eventDecorCost('onsen'), 540);
  });

  test('본 정원 다음 장식보다 조금 싸게, 제 값의 3분의 2 밑으로는 아니다 (D-475)', () {
    now = DateTime(2027, 1, 7);
    for (final day in [30, 120, 400, 1500]) {
      final g = earning({for (var d = 1; d <= 6; d++) d: day})..renewCount = 2;
      final full = EventGardens.costAt(EventGardens.baseOf(day));
      final home = g.nextDecorCost!, cost = g.eventDecorCost('onsen');
      expect(cost, lessThanOrEqualTo(full));
      expect(cost, greaterThanOrEqualTo((full * Tuning.eventLow).floor() - 5));
      if (home * 0.9 < full * Tuning.eventLow) continue;
      expect(cost, lessThan(home), reason: '$day');
    }
    // 첫 회차는 제 값 그대로
    final g = earning({for (var d = 1; d <= 6; d++) d: 400});
    expect(g.renewCount, 1);
    expect(g.eventDecorCost('onsen'), 160);
  });

  test('칸 보상 별은 이벤트 장식 값을 따른다 (D-475)', () {
    now = DateTime(2027, 1, 7);
    final g = earning({for (var d = 1; d <= 6; d++) d: 400})..renewCount = 2;
    expect(g.currentEvent?.id, 'onsen');
    const r = StepReward(RewardKind.stars, 25);
    // 본 정원 장식(몇 별)이 아니라 이벤트 장식 제 값 240 의 25%
    expect(g.nextDecorCost, lessThan(100));
    expect(g.rewardAmount(r), 60);
    // 별을 모아 두어도 늘지 않는다
    g.stars = 9999;
    expect(g.rewardAmount(r), 60);
  });

  test('이벤트 정원을 꾸미는 날은 도장 별이 나오지 않는다 (D-355)', () {
    fullPrice();
    final g = earning({for (var d = 1; d <= 6; d++) d: 400})..renewCount = 2;
    g.markEventNotice('onsen');
    now = DateTime(2027, 1, 7);
    g.debugDryDays(5);
    // 며칠 못 놓았으면: 본 정원이 아니라 이벤트 장식 값의 0.8
    expect(g.stampStarsDue, (240 * CheckIn.stampStarShare).round());
    g.stars = 240;
    expect(g.placeEventDecor('onsen', 0), isTrue);
    expect(g.stampStarsDue, 0);
    now = DateTime(2027, 1, 8);
    expect(g.stampStarsDue, 0);
    // 도장 별은 하루 별 수입으로 세지 않는다
    g.debugDryDays(5);
    final before = g.stars;
    g.debugStamp();
    expect(g.stars, greaterThan(before));
    expect(g.starDays['2027-1-8'] ?? 0, 0);
  });

  test('이벤트 정원을 꾸미는 동안은 더 싼 본 정원 장식을 먼저 권하지 않는다 (D-472)', () {
    final g = earning({for (var d = 1; d <= 6; d++) d: 400})..renewCount = 2;
    now = DateTime(2027, 1, 7);
    final ev = g.eventGardenOpen!;
    final home = g.nextDecorCost!, cost = g.eventDecorCost('onsen');
    expect(home, lessThan(cost));
    // 알림을 보기 전에는 예전처럼 본 정원
    g.stars = home;
    expect(g.decorReady?.area, g.currentArea);
    expect(g.starGoal?.kind, GoalKind.decor);
    g.markEventNotice('onsen');
    expect(g.starGoal, isNull);
    // 둘 다 살 수 있으면 이벤트 장식
    g.stars = cost;
    expect(g.decorReady?.area, ev.view);
    for (var i = 0; i < EventGardens.count; i++) {
      g.stars = 99999;
      expect(g.placeEventDecor('onsen', i), isTrue);
    }
    // 다 꾸미면 다시 본 정원
    expect(g.decorReady?.area, g.currentArea);
    expect(g.starGoal?.kind, GoalKind.decor);
  });

  test('장식 값 = 유저마다의 하루 별 수입 × 0.6 + 모아 둔 별의 절반 (D-355)', () {
    fullPrice();
    expect(EventGardens.step, 0.6);
    final g = make()..renewCount = 2; // 첫 회차는 반값 (D-432)
    g.level = 10;
    g.stars = 0;
    g.starDays.clear();
    for (final (d, n) in [(1, 200), (2, 200), (3, 200), (4, 700), (5, 200)]) {
      g.starDays['2027-1-$d'] = n;
    }
    now = DateTime(2027, 1, 6);
    expect(g.dailyStarIncome, 300);
    EventPass.debugEvent = EventPass.byId('onsen');
    expect(g.eventBase('onsen'), 300);
    expect(g.eventDecorCost('onsen'), 180);
    // 수입이 늘어도 지금 장식 값은 그대로, 저장 · 불러오기에도
    g.starDays['2027-1-5'] = 9000;
    expect(g.eventBase('onsen'), 300);
    final g2 = make()..loadJson(g.toJson());
    expect(g2.eventBase('onsen'), 300);
    // 하루치까지는 얹지 않고(D-464), 하루 수입의 다섯 배면 넘는 만큼의 절반이 얹힌다. 별을 쓰면 다시 보통 값
    expect(EventGardens.costAt(EventGardens.baseOf(300, saved: 300)), 180);
    expect(
      EventGardens.costAt(EventGardens.baseOf(300, saved: 1500)),
      180 + 600,
    );
    // 이야기만 본 사람은 이벤트 창을 아직 모른다 (D-464). 저장에도 남는다
    g.markEventStorySeen('onsen:0');
    expect(g.eventSheetSeen('onsen'), isFalse);
    g.markEventSheet('onsen');
    expect((make()..loadJson(g.toJson())).eventSheetSeen('onsen'), isTrue);
    // 기록이 없는 새 유저는 지금 구역 장식 평균, 하한 80
    final g3 = make();
    expect(g3.dailyStarIncome, greaterThan(0));
    expect(EventGardens.baseOf(10), EventGardens.baseMin);
    // 별을 얻으면 그날 수입으로 적힌다
    final before = g3.starDays[g3.dayKey] ?? 0;
    g3.stars += 25;
    expect(g3.starDays[g3.dayKey], before + 25);
  });
}
