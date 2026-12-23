import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-327: 레벨별 온보딩. 첫 장식 고르기 값 · 출석은 이튿날부터.
void main() {
  test('첫 장식 셋은 값이 같고, 하나를 놓으면 나머지는 원래 값', () {
    for (var pick = 0; pick < GameState.firstPicks; pick++) {
      final g = GameState(random: Random(pick))..stars = 3;
      expect(g.firstDecor, isTrue);
      for (var i = 0; i < GameState.firstPicks; i++) {
        expect(g.decorCost(i), Garden.decorCost(0, 0));
        expect(g.canPlace(i), isTrue);
      }
      expect(g.decorCost(3), Garden.decorCost(0, 3));
      expect(g.placeDecor(pick), isTrue);
      expect(g.stars, 0);
      expect(g.firstDecor, isFalse);
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        expect(g.decorCost(i), Garden.decorCost(0, i));
      }
      // 두 번째 장식에는 무엇을 골랐든 세이지가 온다
      g.stars = 10;
      expect(g.placeDecor((pick + 1) % 3), isTrue);
      expect(g.friends, contains('dubu'));
    }
  });

  test('설치한 날과 이튿날을 앱을 켠 직후에도 가린다', () {
    var now = DateTime(2026, 12, 23, 12);
    final g = GameState(random: Random(1), clock: () => now);
    expect(g.onInstallDay, isTrue); // 첫 틱 전
    g.tick(0.1);
    expect(g.onInstallDay, isTrue);
    now = now.add(const Duration(days: 1));
    final next = GameState(random: Random(2), clock: () => now)
      ..loadJson(g.toJson());
    expect(next.onInstallDay, isFalse); // 이튿날 첫 틱 전
    next.tick(0.1);
    expect(next.onInstallDay, isFalse);
  });

  Future<void> boot(WidgetTester t, GameState g) async {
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
          game: g,
          ads: AdsService(isAdFree: () => true),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
  }

  /// 안내가 뜨기 전 숨 고르기는 진짜 시계로 잰다.
  Future<void> breathe(WidgetTester t) => t.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 1600)),
  );

  Future<void> settle(WidgetTester t, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  GameState lv1() {
    final g = GameState(random: Random(3))
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..stars = 40;
    g.placeDecor(0);
    g.placeDecor(1);
    g
      ..level = 1
      ..xp = 0
      ..stars = 0;
    for (var i = 0; i < 9; i++) {
      g.tapSpawner();
    }
    return g;
  }

  CoachOverlay coach(WidgetTester t) =>
      t.widget<CoachOverlay>(find.byType(CoachOverlay));

  // 줄바꿈 방지 글자(U+2060)는 빼고 찾는다
  Finder text(String s) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        w.text.toPlainText().replaceAll('\u2060', '').contains(s),
  );

  testWidgets('Lv2: 레벨업 창 → 꽃 누르기 → 강화 버튼 → 한 단계 → 끝, 한 번만', (t) async {
    final g = lv1()..coins = 0;
    await boot(t, g);
    await settle(t);
    g.debugGainXp(Leveling.xpToNext(1));
    await settle(t);
    expect(g.level, 2);
    expect(text('다음 Lv.3에는'), findsOneWidget);
    await t.tap(text(tr('levelUp.ok')).last);
    await settle(t);
    await breathe(t);
    await settle(t);
    // 코인이 모자라면 기다린다
    expect(find.byType(CoachOverlay), findsNothing);
    g
      ..coins = 200
      ..tick(0.1);
    await settle(t);
    expect(coach(t).text, contains('씨앗'));
    await t.tapAt(coach(t).pointAt!);
    await settle(t, 3);
    expect(coach(t).text, tr('guide.upButton'));
    await t.tapAt(coach(t).pointAt!);
    await settle(t);
    expect(coach(t).text, tr('guide.upBuy'));
    await t.tapAt(coach(t).pointAt!);
    await settle(t, 2);
    expect(g.lv(UpgradeType.flowerPower), 1);
    await settle(t, 6);
    // 창이 닫히고 민트가 한마디, 그 뒤엔 아무것도 덮지 않는다
    expect(find.byType(CoachOverlay), findsNothing);
    expect(find.byType(CoachSay), findsOneWidget);
    await settle(t, 12);
    expect(find.byType(CoachSay), findsNothing);
    expect(g.tipsSeen, contains('upGuide'));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('첫 강화 안내는 건너뛸 수 있고 다시 나오지 않는다', (t) async {
    final g = lv1()
      ..level = 2
      ..coins = 200;
    await boot(t, g);
    await breathe(t);
    await settle(t, 12);
    expect(coach(t).text, contains('씨앗'));
    await t.tap(find.text(tr('tut.skip')));
    await settle(t, 12);
    expect(find.byType(CoachOverlay), findsNothing);
    expect(g.lv(UpgradeType.flowerPower), 0);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('레벨업 창은 한 레벨에 하나씩 소개하고 다음 레벨을 알려 준다', (t) async {
    final g = lv1()
      ..level = 2
      ..tipsSeen.add('upGuide');
    await boot(t, g);
    await settle(t);
    const names = {
      3: ('부스트', 4),
      4: ('반짝 연못', 5),
      5: ('오늘의 시장', 6),
      6: ('자동 합치기', 7),
      7: ('깜짝 손님', 8),
      8: ('쉬는 동안 수입', 9),
      9: ('자동 놓기', 10),
      10: ('바구니 품질', null),
    };
    for (final MapEntry(key: lv, value: (name, next)) in names.entries) {
      g.debugGainXp(Leveling.xpToNext(lv - 1) - g.xp);
      await settle(t);
      expect(g.level, lv);
      expect(text(name), findsWidgets, reason: '$lv');
      expect(
        text('다음 Lv.'),
        next == null ? findsNothing : findsOneWidget,
        reason: '$lv',
      );
      if (next != null) expect(text('다음 Lv.$next에는'), findsOneWidget);
      final nav = t.state<NavigatorState>(find.byType(Navigator).first);
      // 이어지는 강화 창 · 부스트 맛보기도 닫고 다음 레벨로
      for (var i = 0; i < 4; i++) {
        if (nav.canPop()) nav.pop();
        await settle(t, 4);
      }
    }
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });
}
