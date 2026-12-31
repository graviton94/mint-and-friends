import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ads extends AdsService {
  _Ads() : super(isAdFree: () => false);
  @override
  Future<void> maybeShowInterstitial() async {}
}

/// D-404: 첫 정원에서 창이 잇따라 뜨지 않는다.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  GameState fresh({int level = 2, Set<int> placed = const {0}}) {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = level
      ..coins = 0
      ..placed = {...placed}
      ..boostTrialOffered = true;
    g.claimCheckIn();
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost', 'snack']);
    return g;
  }

  void met(GameState g) {
    g.friends.add('dubu');
    g.eventStorySeen.addAll(['scrap', 'meet:1']);
    for (final n in [1, 2]) {
      g.eventStorySeen.add('mid:${Garden.areaAt(0).id}:$n');
    }
  }

  Finder says(String s) => find.byWidgetPredicate((w) {
    final t = switch (w) {
      Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
      RichText(:final text) => text.toPlainText(),
      _ => null,
    };
    return t != null && t.replaceAll('\u2060', '').contains(s);
  });
  final thanks = find.byType(DecorStage);
  final talk = find.byWidgetPredicate((w) => '${w.runtimeType}' == '_TalkView');

  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  /// 장식이 솟아오르는 모습은 진짜 시계로 잰다.
  Future<void> live(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 200; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  /// 잠잠한 시간은 화면 박자로 잰다.
  Future<void> calm(WidgetTester t, int seconds) async {
    for (var i = 0; i < seconds * 2; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> home(WidgetTester t, GameState g) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          key: UniqueKey(),
          game: g,
          ads: _Ads(),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    await pumps(t, 4);
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  }

  testWidgets('첫 정원의 장식: 축하 창 없이 정원의 이름표로', (t) async {
    final g = fresh(placed: {0, 1, 2});
    met(g);
    await home(t, g);
    g.stars = g.decorCost(3);
    expect(g.placeDecor(3), isTrue);
    final tag = says(decorName(Garden.areaAt(0).decor[3]));
    var seen = false;
    for (var i = 0; i < 25; i++) {
      await live(t, 200);
      seen |= tag.evaluate().isNotEmpty;
      expect(thanks, findsNothing);
    }
    expect(seen, isTrue);
    await end(t);
  });

  testWidgets('첫 정원의 장식 뒤에 장면이 이어지면 장면만', (t) async {
    final g = fresh();
    await home(t, g);
    g.stars = g.decorCost(1);
    expect(g.placeDecor(1), isTrue); // 세이지를 만난다
    await live(t, 3000);
    expect(talk, findsOneWidget);
    expect(thanks, findsNothing);
    await t.tap(says(tr('story.skip')).hitTestable().first);
    await live(t, 1600);
    await t.tap(says('어서 와').hitTestable().last);
    await live(t, 2400);
    expect(talk, findsNothing);
    expect(thanks, findsNothing, reason: '장면 뒤에 축하 창이 또 떴다');
    await end(t);
  });

  testWidgets('부스트 맛보기는 켜자마자 뜨지 않고 잠잠할 때', (t) async {
    final g = fresh(level: 3, placed: {0, 1, 2, 3})..boostTrialOffered = false;
    met(g);
    await home(t, g);
    await calm(t, 8);
    expect(says(tr('boost.trialTitle')), findsNothing);
    await calm(t, 10);
    expect(says(tr('boost.trialTitle')), findsWidgets);
    await end(t);
  });

  testWidgets('새싹 패키지: 첫 정원을 끝낸 직후에는 뜨지 않는다 (D-462)', (t) async {
    final g = fresh(level: 3, placed: {for (var i = 0; i < 8; i++) i})
      ..landmarks[0] = 1;
    met(g);
    expect(g.areaFull, isTrue);
    expect(g.beforeBasil, isTrue);
    await home(t, g);
    await calm(t, 40);
    expect(g.starterShows, 0);
    await end(t);
  });

  testWidgets('이달 이벤트: 첫 회차는 바질을 만나기 전에는 알리지 않는다 (D-462)', (t) async {
    EventPass.debugEvent = EventPass.byId('onsen');
    addTearDown(() => EventPass.debugEvent = null);
    final g = fresh(level: 3, placed: {0})
      ..currentArea = 1
      ..areaBest = 1
      ..landmarks[0] = 1
      ..starterShows = 2
      ..stars = 40;
    met(g);
    g.diaryFound.add(0);
    g.markTripNotice();
    g.markGardenPassPromo();
    g.eventStorySeen.addAll([
      for (var i = 0; i < 13; i++) 'meet:$i',
      for (final a in Garden.areas)
        for (final n in [1, 2]) 'mid:${a.id}:$n',
    ]);
    await home(t, g);
    await calm(t, 40);
    expect(g.eventStorySeen, isNot(contains('onsen:notice')));
    expect(g.homeArea, 1);
    // 수련을 놓으면 바질이 온다 → 환영 창을 닫고 한숨 돌리면 알림
    expect(g.placeDecor(1), isTrue);
    expect(g.beforeBasil, isFalse);
    for (var i = 0; i < 90; i++) {
      if (g.eventStorySeen.contains('onsen:notice')) break;
      await live(t, 1000);
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      if (nav.canPop()) nav.pop();
    }
    expect(g.eventStorySeen, contains('onsen:notice'));
    await end(t);
  });

  testWidgets('새싹 패키지: 바질을 만난 뒤 한숨 돌리고 한 번 (D-462)', (t) async {
    final g = fresh(level: 4, placed: {0, 1})
      ..currentArea = 1
      ..areaBest = 1
      ..landmarks[0] = 1;
    met(g);
    g.friends.add('kwak');
    g.diaryFound.add(0);
    g.markTripNotice();
    g.markGardenPassPromo();
    g.markEventNotice('onsen');
    g.eventStorySeen.addAll([
      for (var i = 0; i < 13; i++) 'meet:$i',
      for (final a in Garden.areas)
        for (final n in [1, 2]) 'mid:${a.id}:$n',
    ]);
    expect(g.starterDue, isTrue);
    await home(t, g);
    await calm(t, 14);
    expect(g.starterShows, 0);
    await calm(t, 12);
    expect(g.starterShows, 1);
    await end(t);
  });

  testWidgets('연못에 들어서면 공개 → 첫 손님 장면이 먼저, 파는 창은 한참 뒤', (t) async {
    final g = fresh(level: 3, placed: {for (var i = 0; i < 8; i++) i})
      ..landmarks[0] = 1
      ..starterShows = 2
      ..stars = 900;
    met(g);
    await home(t, g);
    expect(g.buildPath(), isTrue);
    expect(g.milestoneActive, isTrue);
    final offer = says(tr('msOffer.title'));
    var reveal = false, scene = false;
    for (var i = 0; i < 90 && !scene; i++) {
      await live(t, 400);
      expect(offer, findsNothing, reason: '장면보다 먼저 떴다');
      final go = says(tr('area.newGo')).hitTestable();
      if (!reveal && go.evaluate().isNotEmpty) {
        reveal = true;
        await t.tap(go.first);
      }
      scene = talk.evaluate().isNotEmpty;
    }
    expect(reveal, isTrue);
    expect(scene, isTrue);
    await end(t);
  });

  testWidgets('첫 도장의 출석판은 첫 정원에서 장식 · 장면과 겹치지 않는다', (t) async {
    final g = fresh();
    await home(t, g);
    g.stars = g.decorCost(1);
    expect(g.placeDecor(1), isTrue);
    g.debugStamp();
    await live(t, 3000);
    expect(talk, findsOneWidget);
    expect(says('출석 선물'), findsNothing);
    await t.tap(says(tr('story.skip')).hitTestable().first);
    await live(t, 1600);
    await t.tap(says('어서 와').hitTestable().last);
    await live(t, 3400);
    expect(talk, findsNothing);
    expect(says('출석 선물'), findsNothing, reason: '장면 바로 뒤에 또 떴다');
    await calm(t, 10);
    expect(says('출석 선물'), findsWidgets);
    await end(t);
  });

  testWidgets('민트가 말하는 동안에는 별 모임 창이 덮지 않는다', (t) async {
    final g = fresh(level: 3, placed: {for (var i = 0; i < 7; i++) i});
    met(g);
    await home(t, g);
    g.stars = g.decorCost(7);
    expect(g.placeDecor(7), isTrue);
    expect(g.landmarkDue, isTrue);
    final said = says('마지막은');
    for (var i = 0; i < 40 && said.evaluate().isEmpty; i++) {
      await live(t, 200);
    }
    // 민트가 말하는 사이에 별이 다 모였다
    g.stars = g.landmarkBuildStars(0);
    g.tick(0.1);
    final window = says(tr('landmark.placeSub'));
    var spoke = false, both = false, opened = false;
    for (var i = 0; i < 70 && !opened; i++) {
      g.tick(1); // 게임은 늘 1초마다 알린다
      await live(t, 200);
      final a = said.evaluate().isNotEmpty;
      opened = window.evaluate().isNotEmpty;
      spoke |= a;
      both |= a && opened;
    }
    expect(spoke, isTrue);
    expect(both, isFalse);
    expect(opened, isTrue, reason: '말이 끝나면 떠야 한다');
    await end(t);
  });

  testWidgets('강화 손 힌트는 같은 단계에서 두 번까지, 그 뒤로는 합치기를 짚는다', (t) async {
    final g = fresh(placed: {0, 1, 2})
      ..coins = 90000
      ..upgrades[UpgradeType.flowerPower] = 1;
    met(g);
    for (var i = 0; i < 6; i++) {
      g.tapSpawner();
    }
    // 전달할 부탁이 없어야 다음 순서로 간다
    expect(g.orders.any(g.canDeliverOrder), isFalse);
    await home(t, g);
    final up = says('더 힘내게');
    final merge = says('똑같은 게 둘');
    var ups = 0, merges = 0;
    var was = false, wasMerge = false;
    for (var i = 0; i < 240; i++) {
      await t.pump(const Duration(milliseconds: 500));
      final u = up.evaluate().isNotEmpty, m = merge.evaluate().isNotEmpty;
      if (u && !was) ups++;
      if (m && !wasMerge) merges++;
      was = u;
      wasMerge = m;
    }
    expect(ups, 2);
    expect(merges, greaterThan(0));
    await end(t);
  });
}
