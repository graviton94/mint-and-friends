import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

void main() {
  var t = DateTime(2026, 12, 24, 9);
  setUp(() {
    t = DateTime(2026, 12, 24, 9);
    Garden.ready = (_) => true;
  });

  GameState make({int seed = 7}) =>
      GameState(random: Random(seed), clock: () => t)
        ..tutorial = 99
        ..level = 60;

  /// 재단장 조건을 채운다.
  void ripe(GameState g) {
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins =
        Renewal.coinsForSeeds(g.seedsClaimed + g.renewMinSeeds) * 1.01;
  }

  test('정원 별: 4 ~ 6번째는 싸게, 7번째는 그대로, 뒤는 1.7배씩', () {
    // 별값은 서로 다른 정원의 순서로 (D-430): 열두 정원이 다 열려 있을 때로 잰다
    final open = Garden.storyOpen;
    Garden.storyOpen = (_) => true;
    addTearDown(() => Garden.storyOpen = open);
    double raw(int a) => Garden.areaStars(a) / Tuning.areaStarScale;
    expect(
      [for (var a = 0; a < 7; a++) raw(a).round()],
      [24, 160, 480, 1000, 2200, 7000, 12800],
    );
    expect(raw(7), closeTo(12800 * 1.7, 1));
    expect(raw(11), closeTo(12800 * pow(1.7, 5), 1));
    for (var a = 1; a < 12; a++) {
      expect(raw(a), greaterThan(raw(a - 1)));
    }
  });

  test('재단장: 꾸미다 만 정원에서도 놓아 본 장식은 절반, 새 장식은 제값', () {
    final g = make()..currentArea = 3;
    g.areaBest = 3;
    final full = [for (var i = 0; i < 8; i++) g.decorCost(i)];
    g.placed = {0, 1, 5};
    ripe(g);
    expect(g.renew(), greaterThan(0));
    g.currentArea = 3;
    expect(g.revisitArea, isFalse);
    for (var i = 0; i < 8; i++) {
      final half = {0, 1, 5}.contains(i);
      expect(
        g.decorCost(i),
        closeTo(full[i] * (half ? Renewal.revisitDecorCost : 1), 1),
      );
    }
    // 저장했다 켜도 그대로 (새로 저장하는 값 없이 앨범으로 안다)
    final h = make()..load(g.encode());
    expect(
      [for (var i = 0; i < 8; i++) h.placedBefore(i)],
      [
        for (var i = 0; i < 8; i++) {0, 1, 5}.contains(i),
      ],
    );
  });

  test('길을 놓기 전에 재단장해도 다 꾸민 정원은 완성한 정원', () async {
    final g = make()..currentArea = 3;
    g.areaBest = 3;
    g.stars = 1 << 30;
    final done = <AreaCompletedEvent>[];
    final sub = g.events.listen((e) {
      if (e is AreaCompletedEvent) done.add(e);
    });
    for (var i = 0; i < 8; i++) {
      expect(g.placeDecor(i), isTrue);
    }
    g.buildLandmark(g.currentArea);
    ripe(g);
    g.renew();
    g.currentArea = 3;
    expect([for (var i = 0; i < 8; i++) g.placedBefore(i)], everyElement(true));
    g.stars = 1 << 30;
    for (var i = 0; i < 8; i++) {
      g.placeDecor(i);
    }
    g.buildLandmark(g.currentArea);
    await Future<void>.delayed(Duration.zero);
    expect([for (final e in done) e.first], [true, false]);
    await sub.cancel();
  });

  test('재단장 추천은 목표 정원을 다 꾸민 뒤에, 재단장은 그 전에도 된다', () {
    final g = make()..currentArea = 3;
    g.areaBest = 3;
    ripe(g);
    expect(g.canRenew, isTrue);
    expect(g.renewRecommended, isFalse);
    g.placed = {0, 1, 2, 3, 4, 5, 6};
    expect(g.renewRecommended, isFalse);
    g.placed = {0, 1, 2, 3, 4, 5, 6, 7};
    expect(g.renewRecommended, isFalse); // 랜드마크까지 세운 뒤에 (D-394)
    g.landmarks[3] = 1;
    expect(g.renewRecommended, isTrue);
    // 목표보다 더 간 유저에게는 바로
    g.currentArea = 4;
    g.placed = {};
    expect(g.renewRecommended, isTrue);
  });

  test('장식을 이틀 못 놓으면 도장에 별이 같이 온다', () {
    final g = make()..currentArea = 2;
    g.areaBest = 2;
    g.stars = 1 << 20;
    expect(g.stampStarsDue, 0); // 놓은 적이 없으면 없음
    g.placeDecor(0);
    g.stars = 0;
    g.debugStamp();
    expect(g.stars, 0);
    t = t.add(const Duration(days: 1)); // 어제 놓았다
    g.debugStamp();
    expect(g.stars, 0);
    expect(g.stampStars, 0);
    t = t.add(const Duration(days: 1)); // 하루를 통째로 못 놓았다
    final avg =
        [for (var i = 0; i < 8; i++) g.decorCost(i)].reduce((a, b) => a + b) /
        8;
    final due = g.stampStarsDue;
    expect(due, (avg * 0.8).round());
    g.debugStamp();
    expect(g.stars, due);
    expect(g.stampStars, due);
    g.debugStamp(); // 하루 한 번
    expect(g.stars, due);
    // 저장했다 켜도 센 날과 받은 별이 남는다
    final h = make()..load(g.encode());
    expect(h.stampStars, due);
    expect(h.stampStarsDue, due);
    // 다시 놓으면 처음부터
    h.stars = 1 << 20;
    h.placeDecor(1);
    expect(h.stampStarsDue, 0);
  });

  test('예전 저장: 업데이트한 날부터 이틀을 센다, 놓은 장식과 별은 그대로', () {
    final g = make()..currentArea = 3;
    g.areaBest = 4;
    g.placed = {0, 2};
    g.stars = 777;
    final j = jsonDecode(g.encode()) as Map<String, dynamic>
      ..remove('decorAt')
      ..remove('stampStars')
      ..remove('spStarDay')
      ..remove('spStarN');
    final h = make()..load(jsonEncode(j));
    expect(h.placed, {0, 2});
    expect(h.stars, 777);
    expect(h.areaBest, 4);
    expect(h.stampStarsDue, 0);
    t = t.add(const Duration(days: 2));
    expect(h.stampStarsDue, greaterThan(0));
    // 아무것도 안 놓은 새 유저는 세지 않는다
    final n = make()..load(make().encode());
    t = t.add(const Duration(days: 5));
    expect(n.stampStarsDue, 0);
  });

  test('반짝 선물의 별은 하루 10번까지, 다음 날 다시', () {
    final g = make();
    int starGifts() {
      var n = 0;
      for (var i = 0; i < 400; i++) {
        if (g.debugSpecialGift(Chain.flower, 5).stars > 0) n++;
      }
      return n;
    }

    expect(starGifts(), GameConfig.giftStarPerDay);
    expect(starGifts(), 0);
    final h = make()..load(g.encode()); // 껐다 켜도 이어서 센다
    expect(h.debugSpecialGift(Chain.flower, 5).stars, 0);
    t = t.add(const Duration(days: 1));
    expect(starGifts(), GameConfig.giftStarPerDay);
  });

  test('바뀐 문구가 6개 언어에 다 있다', () {
    for (final l in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
      final j =
          jsonDecode(File('assets/i18n/$l.json').readAsStringSync()) as Map;
      expect(j['stamp.leftStars'], allOf(contains('{n}'), contains('{s}')));
      expect(j['stamp.gotStars'], contains('{s}'));
      expect(j['renew.gainRevisit'], isNotEmpty);
    }
  });
}
