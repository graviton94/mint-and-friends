// D-427: 다 꾸민 정원의 꾸미기 창에서 꽃 심기
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/beds.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/sheets.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => L10n.instance.setLanguage('ko'));

  Finder says(String s) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        w.text.toPlainText().replaceAll('\u2060', '').contains(s),
  );

  Future<GameState> open(WidgetTester t, int view, {int stars = 5000}) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameState(random: Random(1))
      ..currentArea = 4
      ..areaBest = 4
      ..stars = stars;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () => showDecorSheet(c, g, view: view),
              child: const Text('열기'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('열기'));
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    return g;
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 30));
  }

  testWidgets('심으면 별이 줄고, 창은 그대로 열려 있다', (t) async {
    final g = await open(t, 1);
    expect(says('0/${FlowerBeds.perArea}'), findsOneWidget);
    expect(says(tr('bed.lead')), findsWidgets);
    final cost = g.bedCost(1, 0)!;
    final button = says(tr('bed.plant')).first;
    await t.ensureVisible(button);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(button);
    await t.pump(const Duration(milliseconds: 600));
    expect(g.bedSteps(1), 1);
    expect(g.stars, 5000 - cost);
    expect(says('1/${FlowerBeds.perArea}'), findsOneWidget);
    expect(says(tr('bed.plant')), findsWidgets);
    expect(t.takeException(), isNull);
    await end(t);
  });

  testWidgets('별이 모자라면 심어지지 않는다', (t) async {
    final g = await open(t, 1, stars: 0);
    final button = says(tr('bed.plant')).first;
    await t.ensureVisible(button);
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(button);
    await t.pump(const Duration(milliseconds: 600));
    expect(g.bedSteps(1), 0);
    expect(g.stars, 0);
    await end(t);
  });

  testWidgets('지금 꾸미는 정원에는 심기 버튼이 없다', (t) async {
    await open(t, 4);
    expect(says(tr('bed.plant')), findsNothing);
    expect(says(tr('bed.title')), findsNothing);
    await end(t);
  });
}
