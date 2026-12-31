import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-246: 부스트 체험(광고 보상) · 끝 결산.
void main() {
  late DateTime now;
  GameState make() {
    now = DateTime(2027, 1, 10, 12);
    return GameState(random: Random(3), clock: () => now)
      ..level = 12
      ..tutorial = 99;
  }

  test('체험은 켜고, 60분이 차면 넘치는 만큼 보관함으로', () {
    final g = make();
    g.grantBoostTrial(BoostKind.lucky, Boosts.trial, 'test');
    expect(g.boostLeft(BoostKind.lucky).inMinutes, Boosts.trial.inMinutes);
    g.boosts[BoostKind.coins] = now.add(const Duration(minutes: 58));
    g.grantBoostTrial(BoostKind.coins, Boosts.trial, 'test');
    expect(g.boostLeft(BoostKind.coins).inMinutes, 60);
    expect(g.boostTokens[BoostKind.coins], 3);
  });

  test('고슴도치: 광고 선물에만 부스트', () {
    final g = make();
    g.visitorUntil = now.add(const Duration(seconds: 60));
    expect(g.claimVisitor(withAd: false)!.boost, isNull);
    g.visitorUntil = now.add(const Duration(seconds: 60));
    final r = g.claimVisitor(withAd: true)!;
    expect(r.boost, isNotNull);
    expect(g.boosted(r.boost!), isTrue);
  });

  test('부스트 방울: 꺼내면 칸은 비고 부스트가 켜진다', () {
    final g = make();
    final cell = g.board.indexWhere((x) => x == null);
    g.board[cell] = Item(
      999,
      Chain.values.first,
      3,
      bubbleUntil: now.add(const Duration(seconds: 30)),
      boost: BoostKind.energy,
    );
    // 저장 · 불러오기에서도 남는다
    final back = Item.fromJson(
      jsonDecode(jsonEncode(g.board[cell]!.toJson())) as Map<String, dynamic>,
    );
    expect(back.boost, BoostKind.energy);
    expect(g.popBubble(cell), isTrue);
    expect(g.board[cell], isNull);
    expect(g.boosted(BoostKind.energy), isTrue);
  });

  test('비눗방울에서 꺼낸 아이템은 황금 반짝, 합치면 선물 (D-460)', () {
    final g = make();
    final free = [
      for (var i = 0; i < g.board.length; i++)
        if (g.board[i] == null && g.isCellOpen(i)) i,
    ];
    g.board[free[0]] = Item(
      998,
      Chain.flower,
      5,
      bubbleUntil: now.add(const Duration(seconds: 30)),
    );
    expect(g.popBubble(free[0]), isTrue);
    expect(g.board[free[0]]!.special, 1);
    // 저장 · 불러오기에서도 남는다
    final back = Item.fromJson(
      jsonDecode(jsonEncode(g.board[free[0]]!.toJson()))
          as Map<String, dynamic>,
    );
    expect(back.special, 1);
    g.board[free[1]] = Item(997, Chain.flower, 5);
    final used = g.stat(Stat.specials);
    g.move(free[1], free[0]);
    expect(g.stat(Stat.specials), used + 1);
    expect(g.board[free[0]]!.level, 6);
  });

  test('맛보기: 세 가지 모두 10분, 한 번만', () {
    final g = make();
    expect(g.boostTrialDue, isTrue);
    g.claimBoostTrial();
    for (final k in BoostKind.values) {
      expect(g.boostLeft(k).inMinutes, Boosts.firstTrial.inMinutes);
    }
    expect(g.boostTrialDue, isFalse);
    final g2 = GameState(random: Random(3), clock: () => now)..load(g.encode());
    expect(g2.boostTrialOffered, isTrue);
    expect(make().boostTrialDue, isTrue);
    expect((make()..level = 1).boostTrialDue, isFalse);
  });

  test('끝나면 결산 이벤트: 코인 2배로 더 번 몫', () async {
    final g = make();
    final events = <GameEvent>[];
    g.events.listen(events.add);
    g.grantBoostAd(BoostKind.coins);
    g.tick(0.1);
    g.coins = 0;
    final before = g.boostGains[BoostKind.coins] ?? 0;
    // 플레이 수입 (방치 수입이 2배로 들어온다)
    g.tick(1);
    expect((g.boostGains[BoostKind.coins] ?? 0) >= before, isTrue);
    now = now.add(const Duration(minutes: 16));
    g.tick(0.1);
    await Future<void>.delayed(Duration.zero);
    final end = events.whereType<BoostEndEvent>().toList();
    expect(end.length, 1);
    expect(end.first.kind, BoostKind.coins);
    expect(g.boostGains[BoostKind.coins], isNull);
  });
}
