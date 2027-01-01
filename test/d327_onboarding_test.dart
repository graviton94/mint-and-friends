import 'dart:math';

import 'package:flutter/services.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';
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
    g.markBigNotice(GameState.newYearKey); // 1월 첫 주에 돌려도 새해 창이 덮지 않게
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

  /// 첫 앞마당을 다 꾸민 뒤: 강화 안내는 이때부터 나온다 (D-426).
  void finishYard(GameState g) => g
    ..placed = {0, 1, 2, 3, 4, 5, 6, 7}
    ..landmarks[0] = 1;

  testWidgets('첫 앞마당을 꾸미는 동안은 강화 안내가 덮지 않는다 (D-426)', (t) async {
    final g = lv1()
      ..level = 2
      ..coins = 200;
    expect(g.inFirstYard, isTrue);
    await boot(t, g);
    await breathe(t);
    await settle(t, 12);
    expect(find.byType(CoachOverlay), findsNothing);
    expect(g.tipsSeen, isNot(contains('upGuide')));
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  test('첫 앞마당 부탁은 별을 적어도 2개 준다 (D-426)', () {
    final g = lv1();
    expect(g.inFirstYard, isTrue);
    for (var l = 1; l <= 6; l++) {
      expect(g.orderStarsFor(Chain.flower, l), greaterThanOrEqualTo(2));
    }
    finishYard(g);
    expect(g.orderStarsFor(Chain.flower, 1), 1);
  });

  testWidgets('Lv2: 레벨업 창 → 꽃 누르기 → 강화 버튼 → 한 단계 → 끝, 한 번만', (t) async {
    final g = lv1()..coins = 0;
    finishYard(g);
    await boot(t, g);
    await settle(t);
    // 앞마당을 마치면 찢어진 종이 이야기가 먼저 나온다
    await t.tap(text('건너뛰기').last);
    await settle(t);
    await t.tap(text('마저 찾아보자').last);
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
    // 앞마당을 마친 뒤의 다른 안내 카드가 먼저 지나간다
    for (
      var i = 0;
      i < 8 && t.widgetList(find.byType(CoachOverlay)).isEmpty;
      i++
    ) {
      await breathe(t);
      await settle(t);
    }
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
    finishYard(g);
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
      3: ('부스트', 5),
      4: ('오늘의 시장', 5), // 연못은 레벨 3 에 열려 있다 (D-462): 다음 것만 알려 준다
      5: ('오늘의 시장', 6),
      6: ('자동 합치기', 7),
      7: ('깜짝 손님', 8),
      8: ('쉬는 동안 수입', 9),
      9: ('자동 놓기', 10),
      10: ('햇살 텃밭', 15), // 새 정원 (D-342)
    };
    for (final MapEntry(key: lv, value: (name, next)) in names.entries) {
      g.debugGainXp(Leveling.xpToNext(lv - 1) - g.xp);
      await settle(t);
      expect(g.level, lv);
      expect(text(name), findsWidgets, reason: '$lv');
      expect(text('다음 Lv.$next에는'), findsOneWidget, reason: '$lv');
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

  // D-389: 첫 정원에서 멈춰 있으면 지금 할 일을 손으로 짚는다
  Future<void> rest(WidgetTester t, int sec) async {
    for (var i = 0; i < sec * 2; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  CoachHand hand(WidgetTester t) => t.widget<CoachHand>(find.byType(CoachHand));

  testWidgets('멈춰 있으면 바구니 → 짝 순서로 짚고, 만지면 사라진다', (t) async {
    final g = lv1()..tipsSeen.addAll(['upGuide', 'snack', 'coinBag']);
    g.board.fillRange(0, g.board.length, null);
    g.orders = [];
    await boot(t, g);
    await rest(t, 4);
    expect(find.byType(CoachHand), findsNothing);
    await rest(t, 4);
    expect(hand(t).to, isNull, reason: '짝이 없으면 바구니');
    await t.tapAt(const Offset(180, 330));
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(CoachHand), findsNothing);
    final open = [
      for (var i = 0; i < g.board.length; i++)
        if (g.isCellOpen(i) && !GameConfig.isVault(i)) i,
    ];
    g.board[open[0]] = Item(9001, Chain.flower, 1);
    g.board[open[2]] = Item(9002, Chain.flower, 1);
    g.tick(0.1);
    await rest(t, 8);
    expect(hand(t).to, isNotNull, reason: '짝이 있으면 끌어 합치기');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('첫 정원 뒤: 21초에 한 번만 짚고, 다섯 번 다른 곳을 누르면 그만한다 (D-392)', (t) async {
    final g = lv1()
      ..level = 6
      ..tipsSeen.add('upGuide')
      ..boostTrialOffered = true
      ..eventStorySeen.add('meet:2');
    g
      ..areaBest = 1
      ..currentArea = 1;
    await boot(t, g);
    await rest(t, 15);
    expect(find.byType(CoachHand), findsNothing);
    await rest(t, 12);
    expect(find.byType(CoachHand), findsOneWidget);
    // 폰을 놓아둔 사람에게는 되풀이하지 않는다
    await rest(t, 60);
    expect(find.byType(CoachHand), findsNothing);
    expect(g.hintMiss, 0);
    for (var i = 1; i <= GameState.hintMissMax; i++) {
      await t.tapAt(const Offset(3, 395));
      await rest(t, 25);
      expect(find.byType(CoachHand), findsOneWidget, reason: '$i');
      await t.tapAt(const Offset(3, 395));
      await t.pump();
      expect(g.hintMiss, i);
    }
    expect(g.hintsOn, isFalse);
    await rest(t, 60);
    expect(find.byType(CoachHand), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  test('힌트를 따라 누르면 이어지고, 저장에도 남는다 (D-392)', () {
    final g = lv1()
      ..level = 6
      ..areaBest = 1
      ..currentArea = 1;
    g
      ..noteHint(false)
      ..noteHint(false)
      ..noteHint(true);
    expect(g.hintMiss, 1);
    expect(g.toJson()['hintMiss'], 1);
    g.level = 20;
    expect(g.hintsOn, isFalse);
  });

  testWidgets('20레벨부터는 멈춰도 짚지 않는다', (t) async {
    final g = lv1()
      ..level = 20
      ..tipsSeen.add('upGuide')
      ..boostTrialOffered = true
      ..eventStorySeen.add('meet:2');
    g
      ..areaBest = 1
      ..currentArea = 1;
    await boot(t, g);
    await rest(t, 30);
    expect(find.byType(CoachHand), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('꾸미기 창에서도 멈춰 있으면 놓을 장식을 짚고, 만지면 사라진다', (t) async {
    final g = lv1()..stars = 9;
    g.orders = [];
    // 낮은 폰에서도 첫 화면에 살 버튼이 보여야 짚을 수 있다 (D-399)
    t.view.physicalSize = const Size(360, 640) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => showDecorSheet(c, g),
            child: const Text('go'),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(CoachHand), findsNothing);
    await rest(t, 6);
    expect(find.byType(CoachHand), findsOneWidget);
    await t.tap(find.byType(LinearProgressIndicator));
    await t.pump();
    expect(find.byType(CoachHand), findsNothing);
    // 별이 없으면 짚을 곳도 없다
    g.stars = 0;
    g.tick(0.1);
    await rest(t, 8);
    expect(find.byType(CoachHand), findsNothing);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('설치한 날에는 광고 주머니가 나오지 않고 이튿날 나온다 (D-389)', () {
    var now = DateTime(2026, 12, 25, 12);
    final g = GameState(clock: () => now)..level = 5;
    g.tick(0.1);
    expect(g.onInstallDay, isTrue);
    expect(g.coinBagAvailable, isFalse);
    now = now.add(const Duration(days: 1));
    g.tick(0.1);
    expect(g.coinBagAvailable, isTrue);
  });

  testWidgets('첫 정원에서 강화를 살 수 있으면 꽃 → 강화 버튼을 민트가 짚어 준다', (t) async {
    final g = lv1()
      ..level = 3
      ..coins = 9000
      ..tipsSeen.addAll(['upGuide', 'snack', 'coinBag']);
    g.boostTrialOffered = true;
    g.upgrades[UpgradeType.flowerPower] = 1;
    g.orders = [];
    g.board.fillRange(0, g.board.length, null);
    final cell = [
      for (var i = 0; i < g.board.length; i++)
        if (g.isCellOpen(i) && !GameConfig.isVault(i)) i,
    ].first;
    g.board[cell] = Item(9001, Chain.flower, 1);
    await boot(t, g);
    await rest(t, 10);
    expect(find.byType(CoachHand), findsOneWidget);
    expect(find.byType(CoachSay), findsOneWidget);
    expect(hand(t).to, isNull);
    await t.tapAt(hand(t).from);
    await t.pump(const Duration(milliseconds: 300));
    expect(find.byType(CoachHand), findsNothing);
    await rest(t, 10);
    expect(hand(t).from.dy, greaterThan(330), reason: '이제 강화 버튼');
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('민트의 한마디는 8개 언어 모두 두 줄 (폭 360)', (t) async {
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      for (final (family, file) in [
        ('Jua', 'assets/fonts/Jua.ttf'),
        ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
        ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
    });
    final long = <String>[];
    for (final l in L10n.supported.keys) {
      await t.runAsync(() async {
        await L10n.instance.init();
        await L10n.instance.setLanguage(l);
        await Art.init();
      });
      for (final k in [
        for (final e
            in 'deliver decor merge sell basket upItem place back'.split(' '))
          'idle.$e',
      ]) {
        await t.pumpWidget(
          MaterialApp(
            theme: buildTheme(),
            home: Material(
              child: Center(
                child: SizedBox(
                  width: 336,
                  child: CoachSay(key: ValueKey('$l$k'), text: tr(k)),
                ),
              ),
            ),
          ),
        );
        await t.pump(const Duration(milliseconds: 400));
        final h = t.getSize(find.byType(ProseText)).height;
        if (h > 60) long.add('$l $k $h');
      }
    }
    await t.runAsync(() => L10n.instance.setLanguage('ko'));
    expect(long, isEmpty);
  });
}
