// D-414 ~ D-417: 화단 · 이달의 등불 · 정원마다 다른 음악 · 광고 줄이기 · 여행 비용
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/beds.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/pass_lamp.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/services/rest_ad_count.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final now = DateTime(2027, 3, 10, 12);
  GameState make({int area = 4, int renew = 1}) =>
      GameState(clock: () => now, random: Random(1))
        ..renewCount = renew
        ..currentArea = area
        ..stars = 100000;

  group('화단', () {
    test('다 꾸미고 지나온 정원에서만, 처음 하는 사람은 네 번째 정원부터', () {
      final g = make(area: FlowerBeds.openAt - 1);
      expect(g.bedsOpen(0), isFalse);
      g.currentArea = FlowerBeds.openAt;
      expect(g.bedsOpen(0), isTrue);
      expect(g.bedsOpen(FlowerBeds.openAt), isFalse); // 지금 꾸미는 곳
      expect(g.bedsOpen(EventGardens.viewBase + 1), isFalse);
      expect(make(area: 1, renew: 2).bedsOpen(0), isTrue);
    });

    test('세 번 키우면 금빛, 별만 줄고 수입은 그대로', () {
      final g = make();
      final income = g.hourlyIncome;
      for (var s = 0; s < FlowerBeds.maxStage; s++) {
        final before = g.stars, cost = g.bedCost(2, 5)!;
        expect(cost, FlowerBeds.cost(2, s));
        expect(g.growBed(2, 5), isTrue);
        expect(g.stars, before - cost);
      }
      expect(g.bedOf(2, 5), 3);
      expect(g.bedCost(2, 5), isNull);
      expect(g.growBed(2, 5), isFalse);
      expect(g.hourlyIncome, income);
      expect(g.bedSteps(2), 3);
    });

    test('별이 모자라거나 0 으로 닫으면 안 자란다', () {
      final g = make()..stars = 0;
      expect(g.growBed(2, 0), isFalse);
      g.stars = 1000;
      Tuning.bedShare = 0;
      addTearDown(
        () => Tuning.bedShare = Tuning.defaults['bed_share']! as double,
      );
      expect(g.growBed(2, 0), isFalse);
    });

    test('정원 하나를 모두 금빛으로: 그 정원을 꾸민 별의 30% 안팎', () {
      for (var a = 1; a < 12; a++) {
        var sum = 0;
        for (var s = 0; s < FlowerBeds.maxStage; s++) {
          sum += FlowerBeds.cost(a, s) * Garden.slotsPerArea;
        }
        expect(sum / Garden.areaStars(a), inInclusiveRange(0.24, 0.36));
      }
    });

    test('저장 · 재단장 뒤에도 남는다. 이상한 값은 버린다', () {
      final g = make()
        ..growBed(1, 0)
        ..growBed(1, 0);
      final j = jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>;
      expect(j['beds'], {'1:0': 2});
      (j['beds'] as Map)
        ..['2:1'] = 9
        ..['2:2'] = 0
        ..['2:3'] = 'x';
      final h = GameState(clock: () => now, random: Random(1));
      expect(h.loadJson(j), isTrue);
      expect(h.beds, {'1:0': 2, '2:1': 3});
    });
  });

  test('정원 등불: 패스를 쓰는 동안만, 열두 정원과 열두 달이 하나씩 짝', () {
    final g = make();
    expect(g.lampOn, isFalse);
    g.passUntil = now.add(const Duration(days: 3));
    expect(g.lampOn, isTrue);
    for (var n = 1; n <= 12; n++) {
      expect(File(PassLamp.art(n)).existsSync(), isTrue);
    }
    Set<int> lamps(Iterable<String> ids) => {
      for (final id in ids) PassLamp.of(id).$1,
    };
    expect(lamps(Garden.areas.map((a) => a.id)).length, 12);
    expect(PassLamp.of('ev_onsen').$1, 1);
    expect(PassLamp.of('ev_snowfest').$1, 12);
    expect(lamps(EventGardens.all.map((e) => e.id)).length, 12);
    // 장식 자리와 겹치지 않는다 (장식 폭 0.15 · 등불 폭 0.08)
    for (final a in [...Garden.areas, ...EventGardens.all.map((e) => e.area)]) {
      final (_, x, y) = PassLamp.of(a.id);
      for (final d in a.decor) {
        final far = (d.x - x).abs() > 0.09 || (d.y + 0.1 - y).abs() > 0.1;
        expect(far, isTrue, reason: '${a.id} ${d.id}');
      }
    }
  });

  test('대표 정원: 이벤트 정원이 먼저 열려 있어도 고른 정원이 대표', () {
    final g = make();
    expect(g.showcaseNow, 4);
    g.setShowcase(2);
    expect(g.showcaseNow, 2);
    g.setShowcase(4);
    expect(g.showcaseArea, isNull);
    expect(g.showcaseNow, 4);
  });

  group('배경 음악', () {
    test('열두 기본 정원과 열두 이벤트 정원에 모두 곡이 있다', () {
      final by = <Bgm, List<String>>{};
      for (final a in Garden.areas) {
        by.putIfAbsent(Bgm.of(a.id), () => []).add(a.id);
      }
      expect(by.keys, {Bgm.garden, Bgm.water, Bgm.starlight, Bgm.village});
      expect(by.values.map((v) => v.length), everyElement(3));
      final songs = {for (final e in EventGardens.all) Bgm.of(e.area.id)};
      expect(songs.length, 12);
      expect(songs.every((b) => b.isEvent), isTrue);
    });

    test('밤에는 밤 편곡, 이벤트 정원은 낮밤이 같다', () {
      final a = AudioService.instance;
      final home = Object(), over = Object();
      addTearDown(() {
        a
          ..leave(over)
          ..place(home, 'yard')
          ..leave(home)
          ..night = false;
      });
      a.place(home, 'pond');
      expect(a.track, Bgm.water);
      a.night = true;
      expect(a.track, Bgm.waterNight);
      a.place(home, 'candy_village');
      expect(a.track, Bgm.villageNight);
      a.place(home, 'cloud_garden');
      expect(a.track, Bgm.starlight);
      a.place(home, 'yard');
      expect(a.track, Bgm.night);
      // 위에 뜬 화면(친구 정원)의 곡, 닫으면 원래대로
      a.place(over, 'ev_meteor');
      expect(a.track, Bgm.meteor);
      a.leave(over);
      expect(a.track, Bgm.night);
    });

    test('이벤트 이야기는 그 달의 곡, 다른 이야기는 오르골', () async {
      final a = AudioService.instance;
      final before = a.track;
      await a.duringStory(() async {
        expect(a.track, Bgm.camp);
        await a.duringStory(() async => expect(a.track, Bgm.story));
        expect(a.track, Bgm.camp);
      }, place: 'ev_camp');
      await a.duringStory(
        () async => expect(a.track, Bgm.story),
        place: 'pond',
      );
      expect(a.track, before);
    });
  });

  test('전면 광고는 하루 두 번까지, 다음 날 다시', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await RestAdCount.left(now), isTrue);
    await RestAdCount.add(now);
    await RestAdCount.add(now);
    expect(await RestAdCount.left(now), isFalse);
    expect(await RestAdCount.left(now.add(const Duration(days: 1))), isTrue);
  });

  test('전면 광고 10분 간격은 앱을 껐다 켜도 이어진다 (D-420)', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await RestAdCount.rested(now), isTrue);
    await RestAdCount.add(now);
    // 앱을 다시 켠 셈: 메모리는 비우고 기기에 적힌 것만 남긴다
    final p = await SharedPreferences.getInstance();
    SharedPreferences.setMockInitialValues({
      for (final k in p.getKeys()) k: p.get(k)!,
    });
    Future<bool> after(Duration d) => RestAdCount.rested(now.add(d));
    expect(await after(const Duration(minutes: 3)), isFalse);
    expect(await after(const Duration(minutes: 9, seconds: 59)), isFalse);
    expect(await after(const Duration(minutes: 10)), isTrue);
    // 시계를 하루 뒤로 돌려도 영영 막히지 않는다
    expect(await after(const Duration(days: -1)), isTrue);
    // 보상형 광고를 봐도 여기서부터 다시 센다. 하루 횟수에는 넣지 않는다
    final later = now.add(const Duration(minutes: 20));
    await RestAdCount.seen(later);
    expect(
      await RestAdCount.rested(later.add(const Duration(minutes: 5))),
      isFalse,
    );
    expect(await RestAdCount.left(later), isTrue);
  });

  test('저장 고르기: 재단장 횟수', () {
    expect(SaveSummary.of({'level': 9, 'renew': 3}).renews, 2);
    expect(SaveSummary.of({'level': 9}).renews, 0);
  });
}
