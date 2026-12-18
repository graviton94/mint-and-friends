import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/sky.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-274: 정원 시간대 · 날씨 이스터에그.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('시간대: 낮 7~17 · 저녁 17~20 · 밤 20~7', () {
    DayPart at(int h) => SkyClock.partOf(DateTime(2026, 5, 1, h, 30));
    expect(at(6), DayPart.night);
    expect(at(7), DayPart.day);
    expect(at(16), DayPart.day);
    expect(at(17), DayPart.evening);
    expect(at(19), DayPart.evening);
    expect(at(20), DayPart.night);
    expect(at(23), DayPart.night);
  });

  test('비 · 눈 시간: 날짜로 정해지고, 낮 · 저녁(8~20시) 안에서 2~3시간', () {
    var wetDays = 0;
    final start = DateTime(2026, 1, 1);
    for (var d = 0; d < 365; d++) {
      final day = start.add(Duration(days: d));
      final w = SkyClock.wetWindows(day);
      expect(SkyClock.wetWindows(day), w, reason: '같은 날은 늘 같은 날씨');
      if (w.isNotEmpty) wetDays++;
      expect(w.length, lessThanOrEqualTo(2));
      for (final (a, b) in w) {
        expect(a, greaterThanOrEqualTo(8 * 60));
        expect(b, lessThanOrEqualTo(20 * 60));
        expect(b - a, lessThanOrEqualTo(180));
        expect(b > a, isTrue);
      }
    }
    // 사흘에 하루쯤
    expect(wetDays, inInclusiveRange(90, 160));
  });

  test('눈 · 비는 같이 오지 않는다: 겨울로 보이는 정원만 눈', () {
    // 눈 덮인 그림은 계절과 상관없이 눈
    expect(SkyClock.winterLook('snow_village', null), isTrue);
    expect(SkyClock.winterLook('ev_onsen', 1), isTrue);
    // 계절 세트 풍경이 있으면 그 계절을 따른다
    expect(SkyClock.winterLook('pond', 3), isTrue);
    expect(SkyClock.winterLook('pond', 1), isFalse);
    // 바닷가는 겨울에도 비
    expect(SkyClock.winterLook('seaside', 3), isFalse);
    // 풍경이 없으면 지금 계절 (앱에 실린 계절 키)
    Season.debug = 'summer';
    expect(SkyClock.winterLook('pond', null), isFalse);
    Season.debug = 'winter';
    expect(SkyClock.winterLook('pond', null), isTrue);
    Season.debug = null;

    final wet = _wetMoment();
    expect(SkyClock.skyOf(wet, 'pond', 1), Sky.rain);
    expect(SkyClock.skyOf(wet, 'pond', 3), Sky.snow);
  });

  test('보너스: 그때 어울리는 종류 +2%, 대표 정원까지 어울리면 +5% (넘지 않음)', () {
    final night = _dryAt(22);
    final b = SkyClock.bonus(night, 'yard', null);
    expect(b, {Chain.stardust: 0.02});
    expect(SkyClock.bonus(night, 'starry_hill', null), {Chain.stardust: 0.05});
    expect(SkyClock.bonus(_dryAt(12), 'greenhouse', null), {Chain.fruit: 0.05});
    expect(SkyClock.bonus(_dryAt(18), 'seaside', null), {Chain.snack: 0.05});

    final wet = _wetMoment();
    final summerPond = SkyClock.bonus(wet, 'pond', 1);
    expect(summerPond[Chain.flower], 0.05, reason: '반짝 연못 + 비');
    final snowy = SkyClock.bonus(wet, 'snow_village', null);
    expect(snowy[Chain.tea], 0.05, reason: '눈꽃 마을 + 눈');
    expect(snowy.containsKey(Chain.flower), isFalse);
    for (final m in [summerPond, snowy]) {
      for (final v in m.values) {
        expect(v, lessThanOrEqualTo(SkyClock.cap));
      }
    }
  });

  test('방치 수익에 곱해진다 (그 종류만, 최대 5%)', () {
    // 게임 시계는 뒤로 가지 않으니 낮 → 밤 순서로
    var now = _dryAt(12);
    final g = GameState(random: Random(3), clock: () => now);
    final star = Item(1, Chain.stardust, 3);
    final flower = Item(2, Chain.flower, 3);
    final s2 = g.itemIncomePerSec(star);
    final f = g.itemIncomePerSec(flower);
    now = _dryAt(22);
    final s = g.itemIncomePerSec(star);
    expect(s / s2, closeTo(1.02, 1e-9));
    expect(g.itemIncomePerSec(flower), closeTo(f, 1e-9));
  });
}

/// 비 · 눈이 안 오는 날의 그 시각.
DateTime _dryAt(int hour) {
  var d = DateTime(2026, 3, 1);
  while (SkyClock.wetWindows(d).isNotEmpty) {
    d = d.add(const Duration(days: 1));
  }
  return DateTime(d.year, d.month, d.day, hour);
}

/// 비 · 눈이 오는 한 순간.
DateTime _wetMoment() {
  var d = DateTime(2026, 3, 1);
  while (SkyClock.wetWindows(d).isEmpty) {
    d = d.add(const Duration(days: 1));
  }
  final m = SkyClock.wetWindows(d).first.$1 + 10;
  return DateTime(d.year, d.month, d.day, m ~/ 60, m % 60);
}
