// D-443: 부탁 별 강화는 처음에 작고 점점 커진다
// D-444: 강화 값은 유형마다 정해진 값이고, 서버에서 조절할 수 있다
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/econ.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/analytics_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2027, 1, 5, 12);
GameState _game({int level = 37, double run = 0}) =>
    GameState(random: Random(1), clock: () => _now)
      ..level = level
      ..renewCount = 4
      ..runStartDay = 0
      ..runStartCoins = 1e10
      ..lifetimeCoins = 1e10 + run;

const _sparks = [
  UpgradeType.flowerSpark,
  UpgradeType.teaSpark,
  UpgradeType.stardustSpark,
  UpgradeType.fruitSpark,
  UpgradeType.mochiSpark,
];

void main() {
  tearDown(() {
    for (final e in Tuning.defaults.entries) {
      Tuning.apply(e.key, e.value as num);
    }
    Tuning.upBase.clear();
    Tuning.upGrowth.clear();
    Tuning.upOpen.clear();
  });

  group('값 (D-444)', () {
    test('많이 벌어도 값은 그대로, 오를수록 비싸진다', () {
      final a = _game(), b = _game(run: 1e20);
      for (final t in UpgradeType.values) {
        final d = Upgrades.of(t);
        if (d.maxLevel == 0) continue;
        a.upgrades[t] = b.upgrades[t] = 25;
        expect(b.upgradeCost(t), a.upgradeCost(t), reason: t.name);
        // 0단계는 여는 값이라 뺀다
        for (var l = 1; l < min(d.maxLevel, 200) - 1; l++) {
          expect(d.costAt(l + 1), greaterThan(d.costAt(l)), reason: '$t $l');
        }
      }
    });

    test('기능을 여는 값은 다음 단계 값보다 비싸다 (여는 데 값을, 올리는 데는 싸게)', () {
      for (final t in [
        UpgradeType.teaPower,
        UpgradeType.stardustPower,
        UpgradeType.fruitPower,
        UpgradeType.mochiPower,
        UpgradeType.autoMerge,
        UpgradeType.autoSpawn,
      ]) {
        final d = Upgrades.of(t);
        expect(d.costAt(0), greaterThan(d.costAt(1) * 10), reason: t.name);
      }
    });

    test('늦게 열리는 반짝일수록 만렙도 나중', () {
      final last = [
        for (final t in _sparks)
          Upgrades.of(t).costAt(Upgrades.of(t).maxLevel - 1),
      ];
      for (var i = 1; i < last.length; i++) {
        expect(last[i], greaterThan(last[i - 1]));
      }
    });
  });

  group('서버에서 조절 (D-444)', () {
    test('시작 값 · 증가율 · 여는 값, 산 단계는 그대로', () {
      final g = _game()..upgrades[UpgradeType.autoMerge] = 20;
      final was = g.upgradeCost(UpgradeType.autoMerge);
      expect(Tuning.apply('up_base_autoMerge', 4000), isTrue);
      expect(
        g.upgradeCost(UpgradeType.autoMerge),
        closeTo(was * 2, was * 1e-9),
      );
      expect(Tuning.apply('up_growth_autoMerge', 1.65), isTrue);
      expect(
        g.upgradeCost(UpgradeType.autoMerge),
        closeTo(was * 2 * pow(1.65 / 1.6, 20), was * 1e-6),
      );
      expect(g.lv(UpgradeType.autoMerge), 20);
      expect(Tuning.apply('up_open_mochiPower', 1e13), isTrue);
      expect(Upgrades.of(UpgradeType.mochiPower).costAt(0), 1e13);
    });

    test('너무 크게 바꾸는 값은 받지 않는다', () {
      for (final (k, v) in [
        ('up_growth_flowerSpark', 3.0),
        ('up_growth_flowerSpark', 1.0),
        ('up_base_flowerSpark', 1e9),
        ('up_open_teaPower', 0),
        ('star_step_last', 0.5),
        ('landmark_scale', 0),
      ]) {
        expect(Tuning.apply(k, v), isFalse, reason: '$k $v');
      }
      expect(Tuning.upGrowth, isEmpty);
    });

    test('영구 강화 · 회차 값 배수', () {
      final a = [
        Econ.landmarkCost(3, 5),
        Econ.friendCost(4, 5),
        Econ.styleCost(2, 1),
        Econ.tripFastCost(3),
        Econ.runGate(8),
      ];
      for (final k in ['landmark', 'friend', 'style', 'trip_up', 'run_gate']) {
        expect(Tuning.apply('${k}_scale', 2), isTrue);
      }
      final b = [
        Econ.landmarkCost(3, 5),
        Econ.friendCost(4, 5),
        Econ.styleCost(2, 1),
        Econ.tripFastCost(3),
        Econ.runGate(8),
      ];
      for (var i = 0; i < a.length; i++) {
        expect(b[i], closeTo(a[i] * 2, a[i] * 1e-9));
      }
    });

    test('도구가 보는 열쇠 표가 앱과 같다 (고치기: ECON_KEYS=1 로 이 시험을 돌린다)', () {
      final f = File('tool/econ_keys.json');
      final want = {
        for (final e in Tuning.keys.entries)
          e.key: [e.value.$1, e.value.$2, Tuning.defaults[e.key]],
      };
      final text =
          '{\n${want.entries.map((e) => '  "${e.key}": ${jsonEncode(e.value)}').join(',\n')}\n}\n';
      if (Platform.environment['ECON_KEYS'] == '1') f.writeAsStringSync(text);
      expect(f.readAsStringSync(), text);
      for (final e in want.entries) {
        final [lo, hi, d] = e.value.cast<num>();
        expect(d, inInclusiveRange(lo, hi), reason: e.key);
      }
    });
  });

  group('하루 기록 (D-444)', () {
    test('강화마다 무엇을 기다리는지', () {
      final g = _game()
        ..coins = 1e8
        ..upgrades[UpgradeType.offlineCap] = Upgrades.offlineMax
        ..upgrades[UpgradeType.flowerSpark] = 10
        ..upgrades[UpgradeType.flowerPower] = 200;
      String at(UpgradeType t) => g.upgradeStates[t.index];
      expect(g.upgradeStates.length, UpgradeType.values.length);
      expect(at(UpgradeType.offlineCap), 'M');
      expect(at(UpgradeType.flowerPower), 'C');
      expect(at(UpgradeType.flowerSpark), 'A');
      expect(at(UpgradeType.mochiSpark), '-');
      g
        ..level = 10
        ..upgrades[UpgradeType.flowerSpark] = 12
        ..coins = 1e30;
      expect(at(UpgradeType.flowerSpark), 'G');
    });

    test('하루에 번 코인은 날수로 나누고, 처음에는 없다', () async {
      SharedPreferences.setMockInitialValues({});
      final p = await SharedPreferences.getInstance();
      final g = _game()
        ..lifetimeCoins = 1e10
        ..stats[Stat.daysPlayed] = 10;
      expect(Analytics.econDay(g, p).containsKey('inc_e'), isFalse);
      g
        ..lifetimeCoins = 3e10
        ..stats[Stat.daysPlayed] = 12;
      final m = Analytics.econDay(g, p);
      expect(m['inc_e'], 1000);
      // Firebase 는 글자 100자 · 항목 25개까지만 받는다
      expect(m.length, lessThanOrEqualTo(25));
      for (final t in UpgradeType.values) {
        g.upgrades[t] = 9999;
      }
      for (final v in Analytics.econDay(g, p).values) {
        expect('$v'.length, lessThanOrEqualTo(100));
      }
    });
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
