import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';

/// M-1229-UXSAFE02: 낮은 화면의 출석 창. 도장 보상 줄까지 굴리지 않고 다 보인다 (8개 언어).
void main() {
  Future<void> prepare(WidgetTester t) => t.runAsync(() async {
    for (final (family, file) in [
      ('Jua', 'assets/fonts/Jua.ttf'),
      ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
      ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
    ]) {
      await (FontLoader(family)..addFont(rootBundle.load(file))).load();
    }
    await L10n.instance.init();
    await Art.init();
  });

  /// 받음 표시 · 수량 글자 크기 · 버튼이 도장 칸을 가리지 않는지.
  void look(WidgetTester t, GameState g) {
    final checks = find.byWidgetPredicate(
      (w) => w is ArtImage && w.ref.path == Art.icon('check').path,
    );
    expect(checks, findsNWidgets(3), reason: '받은 사흘');
    final button = find.byType(FilledButton).last;
    expect(t.getSize(button).height, 54);
    expect(button.hitTestable(), findsOneWidget);
    var amounts = 0;
    for (final e in find.byType(RichText).evaluate()) {
      final span = (e.widget as RichText).text;
      final text = span.toPlainText().replaceAll('\u2060', '');
      final box = e.renderObject! as RenderBox;
      final scale = box.getTransformTo(null).storage[0];
      final px = (span.style?.fontSize ?? 14) * scale;
      if (RegExp(r'^[0-9.]+[KMB]?$').hasMatch(text)) {
        amounts++;
        expect(px, greaterThanOrEqualTo(11), reason: '수량 $text');
      }
      // 버튼 글자가 아닌 글은 모두 버튼 위에서 끝난다
      final inButton = find
          .ancestor(of: find.byWidget(e.widget), matching: button)
          .evaluate()
          .isNotEmpty;
      if (!inButton) {
        final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
        expect(
          bottom,
          lessThanOrEqualTo(t.getTopLeft(button).dy),
          reason: text,
        );
      }
    }
    expect(amounts, greaterThanOrEqualTo(8));
  }

  /// 도장 칸이 가질 수 있는 모습마다 창을 열고, 창이 더 굴러가는 길이를 잰다.
  /// [big] 는 뒷부분 유저: 코인 수량이 길고(2.50K) 앞 사흘은 이미 받았다.
  Future<Map<String, double>> hidden(WidgetTester t, {bool big = false}) async {
    final out = <String, double>{};
    for (final k in const ['전', '받음', '다섯째', '별 전', '별 받음']) {
      final g = GameState(random: Random(3))..stampDays.clear();
      if (big) {
        g.level = 60;
        g.upgrades[UpgradeType.basketTier] = 10;
        g.checkInCount = 3;
      }
      int? at;
      if (k == '다섯째') g.stampDays.addAll(['1', '2', '3', '4']);
      if (k.startsWith('별')) g.debugDryDays(3);
      if (!k.endsWith('전')) {
        g.debugStamp();
        at = g.stamps - 1;
      }
      late BuildContext c;
      await t.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: buildTheme(),
          home: Builder(
            builder: (x) {
              c = x;
              return const SizedBox();
            },
          ),
        ),
      );
      showCheckInSheet(c, g, stampAt: at);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(t.takeException(), isNull);
      out[k] = t
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .maxScrollExtent;
      if (big) look(t, g);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 3));
    }
    return out;
  }

  for (final size in const [
    Size(320, 640),
    Size(360, 640),
    Size(360, 800),
    Size(412, 915),
  ]) {
    testWidgets('$size: 출석 창이 굴리지 않고 다 보인다', (t) async {
      await prepare(t);
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      for (final l in const ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
        await t.runAsync(() => L10n.instance.setLanguage(l));
        for (final e in (await hidden(t)).entries) {
          expect(e.value, 0, reason: '$l ${e.key}');
        }
      }
    });
  }

  // 낮은 화면 기준(740) 앞뒤. 독일어 · 인도네시아어가 가장 길다
  for (final (langs, heights) in const [
    (['de', 'id'], [699.0, 700.0, 720.0, 739.0, 740.0]),
    (['ko', 'en', 'ja', 'es', 'vi', 'tr'], [700.0, 739.0, 740.0]),
  ]) {
    for (final h in heights) {
      testWidgets('360×$h $langs: 다 보이고 큰 수량 · 받음 표시가 읽힌다', (t) async {
        await prepare(t);
        t.view.physicalSize = Size(360, h);
        t.view.devicePixelRatio = 1;
        addTearDown(t.view.reset);
        for (final l in langs) {
          await t.runAsync(() => L10n.instance.setLanguage(l));
          for (final big in const [false, true]) {
            for (final e in (await hidden(t, big: big)).entries) {
              expect(e.value, 0, reason: '$l ${e.key} big=$big');
            }
          }
        }
      });
    }
  }
}
