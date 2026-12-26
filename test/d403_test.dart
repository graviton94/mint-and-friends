// D-403: 끊김 줄이기 · 별이 모이면 알리기 · 완성한 정원에서 갈 길 고르기
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/next_way_ui.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

GameState _game() {
  final g = GameState(clock: () => DateTime(2027, 1, 5, 12));
  g.level = 20;
  return g;
}

void _finish(GameState g, int area) {
  g.currentArea = area;
  g.areaBest = area;
  g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
  g.landmarks[area] = 1;
}

void main() {
  test('시간만 흐르면 알림은 1초에 한 번, 박자는 0.1초마다', () {
    final g = _game();
    var told = 0, beats = 0;
    g.tick(0.1);
    g.addListener(() => told++);
    g.beat.addListener(() => beats++);
    for (var i = 0; i < 50; i++) {
      g.tick(0.1);
    }
    expect(beats, 50);
    expect(told, lessThan(12));
  });

  test('마지막 정원의 엔딩을 보면 재단장할 수 있다 (다음 정원에 들어서지 않아도)', () {
    final g = _game();
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins = 4.6e12;
    final last = g.renewNeedArea - 1;
    _finish(g, last);
    g.landmarks.remove(last);
    expect(g.canRenew, isFalse, reason: '랜드마크 전');
    g.landmarks[last] = 1;
    expect(g.canRenew, isTrue);
    expect(g.renewRecommended, isFalse, reason: '권하는 것은 다음 정원까지 본 뒤');
    // 이미 다음 정원에 들어선 사람은 그대로 된다
    g.currentArea = g.renewNeedArea;
    g.placed = {};
    expect(g.canRenew, isTrue);
  });

  test('별로 할 수 있는 다음 일: 장식 → 랜드마크 → 갈 길', () {
    final g = _game();
    g.currentArea = 1;
    g.areaBest = 1;
    g.placed = {0, 1};
    g.stars = 0;
    expect(g.starGoal, isNull);
    g.stars = 1 << 30;
    expect(g.starGoal!.kind, GoalKind.decor);
    final key = g.starGoal!.key;
    g.placed = {for (var i = 0; i < Garden.slotsPerArea; i++) i};
    expect(g.starGoal!.kind, GoalKind.landmark);
    g.landmarks[1] = 1;
    expect(g.starGoal!.kind, GoalKind.way);
    expect(g.starGoal!.key, isNot(key));
    g.stars = 0;
    expect(g.starGoal, isNull);
  });

  test('알린 일은 저장에 남는다', () {
    final g = _game()
      ..goalNoted = '1:2:3'
      ..renewNoted = 1;
    final h = GameState(clock: () => DateTime(2027, 1, 5, 12))
      ..loadJson(g.toJson());
    expect(h.goalNoted, '1:2:3');
    expect(h.renewNoted, 1);
  });

  test('재단장해도 한 번 연 칸은 남는다 (D-404)', () {
    final g = _game();
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins = 4.6e12;
    _finish(g, g.renewNeedArea);
    final more = [
      for (var i = 0; i < GameConfig.coinCells; i++)
        if (!g.unlockedCells.contains(i)) i,
    ].take(5);
    g.unlockedCells.addAll(more);
    final cells = {...g.unlockedCells};
    expect(g.renew(), greaterThan(0));
    expect(g.unlockedCells, cells);
    expect(g.board.whereType<Item>(), isEmpty);
    expect(g.inFreshYard, isTrue);
  });

  Future<void> open(
    WidgetTester t,
    void Function(BuildContext) f, {
    String lang = 'ko',
  }) async {
    SharedPreferences.setMockInitialValues({'lang': 'ko'});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage(lang);
      await Art.init();
      for (final (family, file) in [
        ('Jua', 'assets/fonts/Jua.ttf'),
        ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
        ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    late BuildContext ctx;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (c) {
            ctx = c;
            return const Scaffold();
          },
        ),
      ),
    );
    f(ctx);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  for (final lang in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
    testWidgets('갈 길 고르기: 글이 잘리지 않는다 ($lang)', (t) async {
      final g = _game();
      g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
      g.lifetimeCoins = 4.6e12;
      _finish(g, g.renewNeedArea);
      g.stars = 900;
      await open(t, (c) => showNextWay(c, g), lang: lang);
      final texts = t.renderObjectList<RenderParagraph>(
        find.descendant(
          of: find.byType(NextWayDialog),
          matching: find.byType(RichText),
        ),
      );
      expect(texts, isNotEmpty);
      for (final p in texts) {
        expect(p.didExceedMaxLines, isFalse, reason: p.text.toPlainText());
      }
    });
  }

  testWidgets('갈 길 고르기: 별이 모자라면 길 놓기만 잠긴다', (t) async {
    final g = _game();
    g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
    g.lifetimeCoins = 4.6e12;
    _finish(g, g.renewNeedArea);
    g.stars = 0;
    NextWay? got;
    await open(t, (c) async => got = await showNextWay(c, g));
    Finder button(String s) => find.ancestor(
      of: find.byWidgetPredicate(
        (w) =>
            w is RichText &&
            w.text.toPlainText().replaceAll('\u2060', '').contains(s),
      ),
      matching: find.byType(FilledButton),
    );
    expect(t.widget<FilledButton>(button(tr('path.ok'))).onPressed, isNull);
    await t.tap(button(tr('way.renewGo')));
    await t.pump(const Duration(seconds: 1));
    expect(got, NextWay.renew);
  });

  testWidgets('여러 개를 묶어 듣는 창도 스크롤하는 동안 다시 만들지 않는다', (t) async {
    final g = _game();
    var built = 0;
    final other = ChangeNotifier();
    await open(
      t,
      (c) => showGameSheet(c, Listenable.merge([other, g]), () {
        built++;
        return SheetFrame(
          title: 'x',
          child: Column(
            children: [
              for (var i = 0; i < 60; i++)
                SizedBox(height: 40, child: Text('$i')),
            ],
          ),
        );
      }),
    );
    expect(find.text('59'), findsOneWidget, reason: '나눠 만든 줄이 다 붙었다');
    final hand = await t.startGesture(const Offset(200, 700));
    await hand.moveBy(const Offset(0, -40));
    await t.pump(const Duration(milliseconds: 16));
    final before = built;
    for (var i = 0; i < 20; i++) {
      await hand.moveBy(const Offset(0, -6));
      g.tick(0.1);
      await t.pump(const Duration(milliseconds: 16));
    }
    expect(built, before);
    await hand.up();
    await t.pumpAndSettle();
    expect(built, greaterThan(before));
  });
}
