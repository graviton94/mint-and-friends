// D-404: 매일 쓰는 창에서 눌러야 할 곳과 말이 분명하게
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

Finder _kind(String name) =>
    find.byWidgetPredicate((w) => w.runtimeType.toString() == name);

Finder _says(String s) => find.byWidgetPredicate(
  (w) =>
      w is RichText &&
      w.text.toPlainText().replaceAll('\u2060', '').contains(s),
);

Future<void> _init(WidgetTester t, Size size) async {
  SharedPreferences.setMockInitialValues({});
  await t.runAsync(() async {
    await L10n.instance.init();
    await L10n.instance.setLanguage('ko');
    await Art.init();
    await (FontLoader(
      'Jua',
    )..addFont(rootBundle.load('assets/fonts/Jua.ttf'))).load();
  });
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
}

Future<BuildContext> _host(WidgetTester t) async {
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
  return ctx;
}

Future<void> _live(WidgetTester t, int ms) async {
  for (var i = 0; i < ms ~/ 100; i++) {
    await t.pump(const Duration(milliseconds: 100));
  }
}

GameState _game() {
  final g = GameState(random: Random(1), clock: () => DateTime(2027, 1, 5, 12))
    ..setTutorial(99)
    ..level = 24
    ..currentArea = 3
    ..areaBest = 3
    ..coins = 50000
    ..storyIntroSeen = true
    ..boostTrialOffered = true;
  // 첫 화면 위로 다른 창이 오지 않게 (d386_test 와 같은 준비)
  g.stats[Stat.daysPlayed] = 30;
  g.claimCheckIn();
  g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
  g.markFieldIntroSeen();
  g.markTripNotice();
  g.eventStorySeen.addAll([
    'scrap',
    for (var i = 0; i < 13; i++) 'meet:$i',
    for (final a in Garden.areas)
      for (final n in [1, 2]) 'mid:${a.id}:$n',
  ]);
  return g;
}

void main() {
  for (final w in [360.0, 412.0]) {
    testWidgets('정원 이름표 화살표: 그림 둘레까지 눌리고, 흐린 쪽은 다른 창을 열지 않는다 ($w)', (t) async {
      await _init(t, Size(w, 800));
      final g = _game();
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
      await _live(t, 1500);
      final arrows = _kind('_PillArrow');
      expect(arrows, findsNWidgets(2));
      for (final i in [0, 1]) {
        final s = t.getSize(arrows.at(i));
        expect(s.width, greaterThanOrEqualTo(34));
        expect(s.height, greaterThanOrEqualTo(38));
      }
      expect(t.getSize(_kind('_RoundButton')).width, 48);
      // 왼쪽 끝 모서리를 눌러도 앞 정원으로 (전에는 크게 보기가 열렸다)
      final before = areaName(Garden.areaAt(3));
      expect(_says(before), findsWidgets);
      await t.tapAt(t.getTopLeft(arrows.first) + const Offset(3, 6));
      await _live(t, 500);
      expect(
        _says(areaName(Garden.areaAt(2))),
        findsWidgets,
        reason:
            '${find.byType(RichText).evaluate().map((e) => (e.widget as RichText).text.toPlainText())}',
      );
      // 맨 앞 정원까지 가서 흐린 화살표를 눌러도 화면은 그대로
      for (var i = 0; i < 6; i++) {
        await t.tapAt(t.getCenter(arrows.first));
        await _live(t, 300);
      }
      expect(arrows, findsNWidgets(2));
      expect(Navigator.of(t.element(arrows.first)).canPop(), isFalse);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 30));
    });
  }

  testWidgets('여행지 칸의 선물은 모두 + 로 (값으로 읽히지 않게)', (t) async {
    await _init(t, const Size(360, 800));
    final ctx = await _host(t);
    final g = _game()..coins = 5e6;
    showTripSend(ctx, g, 0);
    await _live(t, 900);
    final cards = _kind('_DestPick');
    expect(cards, findsWidgets);
    for (final e in cards.evaluate()) {
      final texts = find
          .descendant(
            of: find.byWidget(e.widget),
            matching: find.byType(RichText),
          )
          .evaluate()
          .map((x) => (x.widget as RichText).text.toPlainText())
          .where(
            (s) =>
                RegExp(r'\d').hasMatch(s) &&
                !s.contains('×') &&
                !s.contains('/'),
          );
      for (final s in texts) {
        expect(s, contains('+'), reason: s);
      }
    }
    // 보내기 버튼은 '보내기 813' (전에는 '813 보내기')
    expect(tr('trip.go', {'cost': '813'}), startsWith('보내기'));
  });

  testWidgets('다이아를 사러 열면 상점이 다이아 칸부터 보인다', (t) async {
    await _init(t, const Size(412, 915));
    final ctx = await _host(t);
    final g = _game();
    showShopSheet(ctx, BillingService(), g, gems: true);
    await _live(t, 1200);
    // 다이아 묶음 구역의 머리글
    final head = find.byWidgetPredicate(
      (w) =>
          w.runtimeType.toString() == '_ShopHeader' &&
          (w as dynamic).icon == 'diamond',
    );
    expect(head, findsOneWidget);
    final y = t.getTopLeft(head).dy;
    expect(y, inInclusiveRange(150, 500), reason: '$y');
    Navigator.of(ctx).pop();
    await _live(t, 600);
    showShopSheet(ctx, BillingService(), g);
    await _live(t, 1200);
    expect(t.getTopLeft(head).dy, greaterThan(500));
  });
}
