import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/game/photo_cards.dart';

/// D-112: 월간 이벤트 — 하루 퀘스트 3개 = 한 칸, 하루 한 칸, 무료 · 패스 보상, 달이 바뀌면 처음부터.
void main() {
  late DateTime now;
  setUp(() {
    now = DateTime(2027, 1, 3, 10);
    EventPass.ready = (_) => true;
    EventPass.debugEvent = null;
  });
  GameState make() =>
      GameState(random: Random(2), clock: () => now)
        ..areaBest = 1; // 시즌 이벤트는 두 번째 구역부터 (D-244)

  void doQuests(GameState g, List<QuestKind> ks) {
    for (final k in ks) {
      for (var i = 0; i < EventPass.target[k]!; i++) {
        switch (k) {
          case QuestKind.ad:
            g.recordAd(AdKind.event);
          default:
            g.debugQuest(k);
        }
      }
    }
  }

  test('1월엔 온천 이벤트, 3개 끝내면 한 칸, 같은 날은 더 안 오른다', () {
    final g = make();
    expect(g.currentEvent?.id, 'onsen');
    doQuests(g, [QuestKind.spark, QuestKind.merge]);
    expect(g.eventStep, 0);
    doQuests(g, [QuestKind.visit]);
    expect(g.eventStep, 1);
    doQuests(g, [QuestKind.ad]);
    expect(g.eventStep, 1, reason: '하루 한 칸');
    now = now.add(const Duration(days: 1));
    expect(g.questsDone, 0, reason: '날이 바뀌면 퀘스트 새로');
    doQuests(g, [QuestKind.spark, QuestKind.merge, QuestKind.ad]);
    expect(g.eventStep, 2);
  });

  test('광고 퀘스트는 이벤트 광고만 센다 (D-473)', () {
    final g = make();
    for (final k in AdKind.values) {
      if (k != AdKind.event) g.recordAd(k);
    }
    expect(g.questCount(QuestKind.ad), 0);
    g.recordAd(AdKind.event);
    expect(g.questDone(QuestKind.ad), isTrue);
  });

  test('반짝 아이템을 쓰면 센다 (D-474)', () {
    final g = make()
      ..tutorial = 99
      ..setTutorial(99);
    expect(QuestKind.values.map((k) => k.name), [
      'visit',
      'merge',
      'spark',
      'ad',
    ]);
    final [a, b, ...] = [
      for (var c = 0; c < g.board.length; c++)
        if (g.isCellOpen(c)) c,
    ];
    for (var i = 1; i <= Tuning.eventSparkQuest; i++) {
      g.board[a] = Item(9000 + i * 2, Chain.flower, 1, special: 1 + i % 2);
      g.board[b] = Item(9001 + i * 2, Chain.flower, 1);
      expect(g.move(a, b), isNot(MoveResult.none));
      expect(g.questCount(QuestKind.spark), i);
    }
    expect(g.questDone(QuestKind.spark), isTrue);
    expect(g.questDone(QuestKind.merge), isFalse);
    // 이벤트 광고 하나가 나머지 하나를 대신한다
    doQuests(g, [QuestKind.merge]);
    expect(g.eventStep, 0);
    doQuests(g, [QuestKind.ad]);
    expect(g.eventStep, 1);
  });

  test('정원 패스는 광고 퀘스트가 저절로', () {
    final g = make()..adFree = true;
    expect(g.questDone(QuestKind.ad), isTrue);
  });

  test('무료 보상은 누구나, 패스 보상은 패스가 있어야 · 달 중간에 사도 지난 칸까지', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 5;
    final gems0 = g.gems;
    expect(g.claimEventStep(4, premium: false), isNotNull);
    expect(g.gems, gems0 + EventPass.free[4].amount);
    expect(g.claimEventStep(4, premium: false), isNull, reason: '두 번 못 받음');
    expect(g.claimEventStep(0, premium: true), isNull, reason: '패스 없음');
    expect(g.claimEventStep(5, premium: false), isNull, reason: '아직 안 오른 칸');
    g.grantEventPass();
    expect(g.hasEventPass, isTrue);
    expect(g.eventClaimable, 4 + 5);
    expect(g.claimEventStep(0, premium: true), isNotNull);
  });

  test('최종 보상: 패스 = 친구 의상, 무료 = 기념품 (정원 매력 +)', () {
    final g = make();
    final def = g.currentEvent!;
    g.eventStep = 20;
    g.grantEventPass();
    final m0 = g.gardenMultiplier;
    g.claimEventStep(19, premium: false);
    expect(g.souvenirs, contains(def.souvenir));
    expect(g.gardenMultiplier, closeTo(m0 + EventPass.souvenirCharm, 1e-9));
    // 20칸 패스 보상에는 한정 무지개 카드도 딸려 온다 (D-447)
    g.claimEventStep(19, premium: true);
    expect(g.cards, contains(PhotoCards.eventPass(def).key));
    expect(g.ownsOutfit(def.friend, def.outfit), isTrue);
  });

  test('무료 최종 선물이 정원 효과인 달도 기념품과 매력이 같다 (D-413)', () {
    for (final def in EventPass.events) {
      now = DateTime(def.year, def.month, 3, 9);
      final g = make();
      expect(g.currentEvent?.id, def.id);
      expect((def.souvenir == null) != (def.effect == null), isTrue);
      g.eventStep = 20;
      final m0 = g.gardenMultiplier;
      g.claimEventStep(19, premium: false);
      expect(
        g.gardenMultiplier,
        closeTo(m0 + EventPass.souvenirCharm, 1e-9),
        reason: def.id,
      );
      expect(
        (make()..loadJson(g.toJson())).gardenMultiplier,
        g.gardenMultiplier,
      );
    }
    // 상점에서 산 계절 효과는 매력이 없다
    final g = make();
    final m0 = g.gardenMultiplier;
    g.effects.add(Starter.effect);
    expect(g.gardenMultiplier, m0);
  });

  test('달이 바뀌면 새 이벤트로 처음부터, 저장해도 남는다', () {
    final g = make();
    g.currentEvent;
    g.eventStep = 7;
    g.grantEventPass();
    final h = make()..loadJson(g.toJson());
    expect(h.eventStep, 7);
    expect(h.hasEventPass, isTrue);
    now = DateTime(2027, 2, 1, 9);
    expect(h.currentEvent?.id, 'cocoa');
    expect(h.eventStep, 0);
    expect(h.hasEventPass, isFalse);
  });

  test('그림이 없는 달은 열지 않는다', () {
    EventPass.ready = (_) => false;
    expect(make().currentEvent, isNull);
  });

  test('이벤트가 끝난 뒤 패스 결제가 오면 다이아로', () {
    now = DateTime(2026, 12, 5);
    final g = make();
    final g0 = g.gems;
    g.grantEventPass();
    expect(g.gems, g0 + 430);
  });

  test('들르기: 2시간 이상 떨어져야 한 번, 날이 바뀌면 다시', () {
    final g = make();
    g.noteVisit();
    expect(g.questCount(QuestKind.visit), 1);
    now = now.add(const Duration(minutes: 90));
    g.noteVisit();
    expect(g.questCount(QuestKind.visit), 1, reason: '2시간 안');
    now = now.add(const Duration(minutes: 40));
    g.noteVisit();
    expect(g.questCount(QuestKind.visit), 2);
    // 하루 두 번이면 된다 (D-352)
    expect(g.questDone(QuestKind.visit), isTrue);
    now = DateTime(now.year, now.month, now.day + 1, 9);
    expect(g.questDone(QuestKind.visit), isFalse);
    g.noteVisit();
    expect(g.questCount(QuestKind.visit), 1);
  });
}
