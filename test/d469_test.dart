import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/start_screens.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-469: 첫 별이 다 날아온 뒤에 첫 장식 창 · 불러오기 화면의 팁 줄바꿈.
void main() {
  Future<void> ready(WidgetTester t, {int tut = 99}) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': tut});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
      for (final (family, file) in const [
        ('Jua', 'assets/fonts/Jua.ttf'),
        ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
        ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
    });
    t.view.physicalSize = const Size(360, 800);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
  }

  testWidgets('첫 부탁을 건네면 별이 쌓인 뒤에 첫 장식 창이 뜬다', (t) async {
    await ready(t, tut: 3);
    final g = GameState(random: Random(5))
      ..setTutorial(3)
      ..storyIntroSeen = true;
    final o = g.orders.first;
    g.board[g.unlockedCells.first] = Item(900, o.chain, o.level);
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
    expect(g.deliver(0), isTrue);
    expect(g.stars, greaterThanOrEqualTo(3));
    for (var i = 0; i < 15; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(FirstDecorPick), findsNothing, reason: '$i');
    }
    for (var i = 0; i < 4; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(find.byType(FirstDecorPick), findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('팁은 낱말 하나만 다음 줄로 떨어지지 않는다 (8개 언어)', (t) async {
    await ready(t);
    final bad = <String>[];
    for (final lang in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
      await t.runAsync(() => L10n.instance.setLanguage(lang));
      final n =
          (jsonDecode(File('assets/i18n/$lang.json').readAsStringSync()) as Map)
              .keys
              .where((k) => RegExp(r'^start\.tip\.\d+$').hasMatch('$k'))
              .length;
      for (var tip = 0; tip < n; tip++) {
        await t.pumpWidget(
          MaterialApp(
            key: ValueKey('$lang$tip'),
            theme: buildTheme(),
            home: EnterView(tip: tip),
          ),
        );
        await t.pump(const Duration(milliseconds: 50));
        final strip = tr('start.tip.$tip').replaceAll(RegExp(r'\s|\u2060'), '');
        final box = t.renderObject<RenderParagraph>(
          find.byWidgetPredicate(
            (w) =>
                w is RichText &&
                w.text.toPlainText().replaceAll(RegExp(r'\s|\u2060'), '') ==
                    strip,
          ),
        );
        final s = box.text.toPlainText();
        // 우리가 나눈 줄 수와 실제로 그려진 줄 수가 같아야 한다 (넘쳐서 저절로 꺾인 줄이 없다)
        final tops = {
          for (final b in box.getBoxesForSelection(
            TextSelection(baseOffset: 0, extentOffset: s.length),
          ))
            b.top.round(),
        };
        if (tops.length != s.split('\n').length)
          bad.add('$lang $tip $tops w${box.size.width} $s');
      }
    }
    expect(bad, isEmpty);
    await t.pumpWidget(const SizedBox.shrink());
    await t.pump(const Duration(seconds: 60));
  });
}
