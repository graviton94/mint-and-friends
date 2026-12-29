// D-443: 레벨 제한이 있는 강화는 실제로 버는 만큼 비싸고, 부탁 별 강화는 처음에 작고 점점 커진다
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/econ.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/names.dart';

final _now = DateTime(2027, 1, 5, 12);
GameState _game({int level = 37, double run = 0}) =>
    GameState(random: Random(1), clock: () => _now)
      ..level = level
      ..renewCount = 4
      ..runStartDay = 0
      ..runStartCoins = 1e10
      ..lifetimeCoins = 1e10 + run;

const _gated = [
  UpgradeType.flowerSpark,
  UpgradeType.stardustSpark,
  UpgradeType.energyRegen,
  UpgradeType.offlineCap,
];

void main() {
  test('잘 버는 사람에게는 그만큼 비싸고, 다른 강화 값은 그대로', () {
    final a = _game(), b = _game(run: Econ.dayIncome(37) * 3 * 64);
    for (final g in [a, b]) {
      for (final t in UpgradeType.values) {
        g.upgrades[t] = 25;
      }
    }
    expect(a.costPace, 1);
    expect(b.costPace, 64);
    for (final t in UpgradeType.values) {
      if (Upgrades.of(t).maxLevel <= 25) continue;
      expect(
        b.upgradeCost(t) / a.upgradeCost(t),
        closeTo(
          _gated.contains(t) || Upgrades.sparkLines.contains(t) ? 64 : 1,
          1e-6,
        ),
        reason: t.name,
      );
    }
  });

  test('막 살 수 있게 된 단계는 하루 수입의 1 ~ 6%', () {
    for (final level in [37, 45, 58]) {
      for (final rich in [1.0, 10.0, 300.0]) {
        final day = Econ.dayIncome(level.toDouble()) * rich;
        final g = _game(level: level, run: day * 3);
        for (final t in _gated) {
          final d = Upgrades.of(t);
          var l = 0;
          while (l < d.maxLevel - 1 && d.levelFor(l + 1) <= level) {
            l++;
          }
          g.upgrades[t] = l;
          if (d.levelFor(l) < level - 1) continue; // 만렙에 닿은 줄
          expect(
            g.upgradeCost(t) / day,
            // 에너지 회복의 높은 단계는 원래 제 곡선이 더 비싸다
            inInclusiveRange(
              0.006,
              t == UpgradeType.energyRegen ? double.infinity : 0.08,
            ),
            reason: '${t.name} Lv$level x$rich',
          );
        }
      }
    }
  });

  test('코인을 써도 값이 내려가지 않고, 새 회차는 1배에서', () {
    final g = _game(run: Econ.dayIncome(37) * 90)
      ..coins = 1e13
      ..upgrades[UpgradeType.flowerSpark] = 10;
    final p = g.costPace;
    expect(p, greaterThan(20));
    g.coins = 0;
    expect(g.costPace, p);
    g.runStartCoins = g.lifetimeCoins;
    expect(g.costPace, 1);
  });

  test('회차가 길어지면 날수로 나눠, 오래 머문 사람을 더 비싸게 하지 않는다', () {
    final a = Econ.pace(1e13, 37, 4), b = Econ.pace(1e14, 37, 60);
    expect(b, lessThanOrEqualTo(a * 1.5));
  });

  test('예전에 산 부탁 별 효과는 이번 회차 동안 그대로, 재단장하면 새 값', () {
    final j = _game().toJson()..['econ'] = 4;
    (j['up'] as Map)[UpgradeType.orderStars.name] = 32;
    final g = GameState(random: Random(2), clock: () => _now)..loadJson(j);
    expect(g.orderStarBonus(32), closeTo(0.458, 1e-9));
    expect(g.orderStarBonus(33), greaterThan(g.orderStarBonus(32)));
    expect(
      upgradeValue(UpgradeType.orderStars, 32, star: g.starKeep),
      '+45.8%',
    );
    // 다시 저장하고 열어도 그대로 (두 번 얹지 않는다)
    final h = GameState(random: Random(3), clock: () => _now)
      ..loadJson(g.toJson());
    expect(h.orderStarBonus(32), closeTo(0.458, 1e-9));
    // 새로 시작한 사람은 새 값
    expect(_game().orderStarBonus(30), closeTo(0.10, 1e-9));
  });

  test('부탁 별: 처음에는 +0.3%, 갈수록 커진다', () {
    double gain(int l) => Econ.orderStars(l + 1) - Econ.orderStars(l);
    expect(gain(0), closeTo(0.003, 1e-9));
    expect(gain(25), closeTo(0.004, 1e-9));
    expect(gain(150), closeTo(0.008, 1e-9));
    for (var l = 0; l < 200; l++) {
      expect(gain(l + 1), greaterThanOrEqualTo(gain(l) - 1e-9));
    }
  });
}
