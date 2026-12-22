import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-312 강화를 촘촘히: 예전 저장은 친구 레벨 · 하트, 생산력 · 수익 · 반짝 단계를 1.5배(반올림)로 옮긴다.
void main() {
  GameState make() => GameState(random: Random(5))..friends.add('dubu');

  test('예전 저장: 단계 1.5배, 하트도 1.5배 (부탁 4번에 하트 1개)', () {
    final g = make();
    g.friendLevels['dubu'] = 30;
    g.deliveries['dubu'] = 61; // 예전 하트 30 + 부탁 하나
    g.upgrades[UpgradeType.flowerPower] = 25;
    g.upgrades[UpgradeType.income] = 7;
    g.upgrades[UpgradeType.flowerSpark] = 50;
    g.upgrades[UpgradeType.basketTier] = 5;
    final j = g.toJson()..remove('lv312');
    final g2 = make();
    expect(g2.loadJson(j), isTrue);
    expect(g2.friendLevel('dubu'), 45);
    expect(g2.affection('dubu'), 45);
    expect(g2.deliveries['dubu'], 45 * Friends.deliveriesPerAffection + 2);
    expect(g2.lv(UpgradeType.flowerPower), 38);
    expect(g2.lv(UpgradeType.income), 11);
    expect(g2.lv(UpgradeType.flowerSpark), 75);
    // 바구니 등급 같은 다른 줄은 그대로
    expect(g2.lv(UpgradeType.basketTier), 5);
    // 기존 유저 보상 쪽지: 다이아 100, 다시 불러와도 한 번만
    final comp = g2.mail.where((m) => m.id == 'comp-312').toList();
    expect(comp.length, 1);
    expect(comp.single.reward.gems, 100);
    final g3 = make();
    expect(g3.loadJson(g2.toJson()), isTrue);
    expect(g3.mail.where((m) => m.id == 'comp-312').length, 1);
    expect(g3.friendLevel('dubu'), 45);
  });

  test('저장 버전: 3(예전)은 옮겨서 읽고, 더 새 버전은 읽지 않는다', () {
    final g = make();
    final j = g.toJson();
    expect(j['v'], GameState.saveVersion);
    expect(make().loadJson({...j, 'v': 3}), isTrue);
    expect(make().loadJson({...j, 'v': GameState.saveVersion + 1}), isFalse);
  });

  test('새 저장은 한 번만 옮긴다', () {
    final g = make();
    g.friendLevels['dubu'] = 10;
    g.upgrades[UpgradeType.flowerPower] = 20;
    final g2 = make();
    expect(g2.loadJson(g.toJson()), isTrue);
    expect(g2.friendLevel('dubu'), 10);
    expect(g2.lv(UpgradeType.flowerPower), 20);
    expect(g2.mail.any((m) => m.id == 'comp-312'), isFalse);
  });

  test('친구: 60레벨 효과 = 예전 30레벨 효과, 여행은 하트 2개', () {
    expect(Friends.maxAffection, 60);
    expect(Friends.effectiveLevel(60), 45);
    expect(Friends.effectiveLevel(30), 15);
  });
}
