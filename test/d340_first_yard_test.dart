import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/board/board_view.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-340: 첫 10분. 부탁 만드는 순서 · 합치기 먼저 · 겹치지 않는 알림 · 첫 정원은 할 일만.
void main() {
  GameState yard() {
    final g = GameState(random: Random(5));
    g.setTutorial(99);
    g.storyIntroSeen = true;
    g.stars = 40;
    g.placeDecor(0);
    g.stars = 0;
    g.level = 1;
    for (var i = 0; i < g.board.length; i++) {
      g.board[i] = null;
    }
    return g;
  }

  // 화면 글에는 낱말이 끊기지 않게 하는 보이지 않는 글자(U+2060)가 끼어 있다
  Finder says(String x) => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        (w.data ?? w.textSpan?.toPlainText() ?? '')
            .replaceAll('\u2060', '')
            .contains(x),
  );

  var id = 9000;
  void put(GameState g, int cell, Chain c, int l) =>
      g.board[cell] = Item(id++, c, l);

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
    await t.pump(const Duration(milliseconds: 300));
  }

  test('첫 장식 뒤 두 친구가 같은 아이템을 부탁하지 않는다', () {
    for (var seed = 1; seed <= 25; seed++) {
      var now = DateTime(2026, 12, 24, 10);
      final g = GameState(random: Random(seed), clock: () => now);
      g.setTutorial(99);
      var first = true;
      for (var n = 0; n < 700 && g.stat(Stat.orders) < 3; n++) {
        now = now.add(const Duration(seconds: 2));
        g.tick(2);
        if (g.placed.length == 1 && first && g.orders.isNotEmpty) {
          first = false;
          // 안내 마지막 말("이게 먹고 싶어")은 민트의 간식 부탁이 전제
          expect(g.orders.first.friendId, 'bori');
          expect(g.orders.first.chain, Chain.snack);
        }
        final keys = [for (final o in g.orders) '${o.chain}${o.level}'];
        expect(keys.toSet().length, keys.length, reason: 'seed $seed: $keys');
        final ready = [
          for (var i = 0; i < g.orders.length; i++)
            if (g.canDeliver(i)) i,
        ];
        final pair = [
          for (var i = 0; i < g.board.length; i++)
            if (g.pairOf(i) != null) i,
        ];
        final d = [
          for (var i = 0; i < 8; i++)
            if (!g.placed.contains(i) && g.stars >= g.decorCost(i)) i,
        ];
        if (ready.isNotEmpty) {
          g.deliver(ready.first);
        } else if (pair.isNotEmpty) {
          g.move(pair.first, g.pairOf(pair.first)!);
        } else if (d.isNotEmpty) {
          g.placeDecor(d.first);
        } else {
          g.tapSpawner();
        }
      }
      expect(first, isFalse);
    }
  });

  test('짝 찾기: 같은 종류 · 같은 단계 · 열린 칸만, 최고 단계는 없음', () {
    final g = yard();
    final a = GameConfig.startCells.toList()..sort();
    put(g, a[0], Chain.flower, 1);
    put(g, a[1], Chain.flower, 2);
    expect(g.pairOf(a[0]), isNull);
    put(g, a[3], Chain.flower, 1);
    expect(g.pairOf(a[0]), a[3]);
    expect(g.pairOf(a[3]), a[0]);
    final top = Chains.maxLevel(Chain.flower);
    put(g, a[0], Chain.flower, top);
    put(g, a[3], Chain.flower, top);
    expect(g.pairOf(a[0]), isNull);
    // 잠긴 칸의 아이템은 짝이 아니다
    put(g, a[0], Chain.snack, 1);
    final locked = [
      for (var i = 0; i < g.board.length; i++)
        if (!g.canTake(i)) i,
    ].first;
    put(g, locked, Chain.snack, 1);
    g.board[a[3]] = null;
    expect(g.pairOf(a[0]), isNull);
  });

  testWidgets('부탁 창: 처음 만드는 것은 순서와 만들러 가기, 만들어 본 것은 순서 없이', (t) async {
    final g = yard();
    final a = GameConfig.startCells.toList()..sort();
    put(g, a[0], Chain.snack, 1);
    put(g, a[1], Chain.snack, 1);
    g.orders
      ..clear()
      ..add(const Order(1, 'bori', Chain.snack, 3, 5));
    await boot(t, g);
    final home = t.state(find.byType(HomeScreen)) as HomeDebug;
    home.debugDialogs()['order']!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(says('같은 것 둘을 합치면'), findsOneWidget);
    expect(says('만들러 가기'), findsWidgets);
    await t.tap(says('만들러 가기').first);
    await t.pump(const Duration(milliseconds: 500));
    expect(find.byType(CoachHand), findsOneWidget);
    // 합치면 손은 사라진다
    g.move(a[0], a[1]);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(CoachHand), findsNothing);

    g.highest[Chain.snack] = 3;
    home.debugDialogs()['order']!();
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(says('같은 것 둘을 합치면'), findsNothing);
    expect(says('더 쉽게!'), findsOneWidget);
    expect(says('더 많이!'), findsOneWidget);
    expect(t.takeException(), isNull);
    Navigator.of(t.element(find.byType(GameDialog))).pop();
    await t.pump(const Duration(seconds: 60));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('아이템 창은 짝이 있는 줄을 가리지 않는다 (아래 두 줄이면 위로)', (t) async {
    for (final low in [false, true]) {
      final g = yard();
      final cols = GameConfig.cols;
      g.unlockedCells = {for (var i = 0; i < g.board.length; i++) i};
      final from = low ? 4 * cols + 1 : cols + 1;
      final pair = low ? 3 * cols + 3 : 2 * cols + 3;
      put(g, from, Chain.flower, 2);
      put(g, pair, Chain.flower, 2);
      g.orders.clear();
      await boot(t, g);
      final b = t.getRect(find.byType(BoardView));
      final size = b.width / cols;
      Offset at(int i) =>
          b.topLeft + Offset((i % cols + .5) * size, (i ~/ cols + .5) * size);
      await t.tapAt(at(from));
      await t.pump(const Duration(milliseconds: 400));
      final btn = t.getRect(says('합치기').first);
      for (final i in [from, pair]) {
        final c = Rect.fromCenter(
          center: at(i),
          width: size * .8,
          height: size * .8,
        );
        expect(btn.overlaps(c), isFalse, reason: 'low=$low cell=$i');
      }
      await t.tap(says('합치기').first);
      await t.pump(const Duration(milliseconds: 400));
      expect(g.board[pair]?.level, 3);
      expect(g.board[from], isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 60));
    }
  });

  testWidgets('첫 정원에서는 빨간 점이 없고, 다 꾸미면 켜진다', (t) async {
    final g = yard();
    expect(g.inFirstYard, isTrue);
    expect(g.checkInReady || g.claimableAchievements > 0, isTrue);
    await boot(t, g);
    expect(find.byType(RedDot), findsNothing);
    g.areaBest = 1;
    g.grantGems(1);
    await t.pump(const Duration(milliseconds: 100));
    expect(find.byType(RedDot), findsWidgets);
    await t.pump(const Duration(seconds: 5));
  });
}
