import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/garden/garden_scene.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// M-1229-UXSAFE01: 낮은 화면에서도 방금 놓은 장식이 정원 창에 보인다. 다 보이는 화면은 움직이지 않는다.
void main() {
  Future<GameState> boot(WidgetTester t, Size size, {int area = 0}) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameState(random: Random(5))
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..stars = 40
      ..currentArea = area;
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
    return g;
  }

  double focus(WidgetTester t) =>
      t.widget<GardenScene>(find.byType(GardenScene).first).focusY;

  /// 놓은 장식의 가운데가 정원 창 안에서 어디인지 (창 위에서부터)
  double seenAt(WidgetTester t, double y) {
    final b = t.getSize(find.byType(GardenScene).first);
    final canvas = b.width / GardenScene.aspect;
    return y * canvas + (b.height - canvas) * focus(t);
  }

  Future<void> settle(WidgetTester t) async {
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('360×640: 위쪽 장식(큰 나무)을 놓으면 보였다가 제자리로', (t) async {
    final g = await boot(t, const Size(360, 640));
    expect(focus(t), 1);
    expect(seenAt(t, 0.38), lessThan(50), reason: '고치기 전에 이름표에 가리던 자리');
    g.placeDecor(0);
    await settle(t);
    expect(seenAt(t, 0.38), greaterThan(50), reason: '이름표 아래로 보여야 한다');
    await t.pump(const Duration(seconds: 3));
    await settle(t);
    expect(focus(t), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('390×844 과 360×800: 정원이 다 보이면 움직이지 않는다', (t) async {
    for (final s in const [Size(390, 844), Size(360, 800)]) {
      final g = await boot(t, s);
      g.placeDecor(0);
      await settle(t);
      expect(focus(t), 1, reason: '$s');
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    }
  });

  testWidgets('360×640: 앞쪽 장식(등불)은 이미 보이니 움직이지 않는다', (t) async {
    final g = await boot(t, const Size(360, 640));
    g.placeDecor(4);
    await settle(t);
    expect(focus(t), 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('360×640: 첫 정원의 어느 자리에 놓아도 장식 가운데가 창 안에 보인다', (t) async {
    final decor = Garden.areaAt(0).decor;
    for (var i = 0; i < decor.length; i++) {
      final g = await boot(t, const Size(360, 640));
      g.stars = 999;
      g.placeDecor(i);
      expect(g.isPlaced(0, i), isTrue);
      await settle(t);
      final h = t.getSize(find.byType(GardenScene).first).height;
      expect(
        seenAt(t, decor[i].y),
        inInclusiveRange(50, h),
        reason: decor[i].id,
      );
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 5));
    }
  });

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    expect(t.takeException(), isNull);
  }

  testWidgets('연달아 놓기: 뒤쪽 뒤에 앞쪽을 놓으면 바로 제자리, 늦은 움직임 없음', (t) async {
    final g = await boot(t, const Size(360, 640));
    g.stars = 999;
    g.placeDecor(0);
    await settle(t);
    expect(focus(t), lessThan(1));
    g.placeDecor(4);
    await settle(t);
    expect(focus(t), 1, reason: '앞쪽 장식은 이미 보인다');
    // 뒤쪽을 다시 놓은 뒤 첫 번째 예약이 끝날 때가 되어도 새 장식은 계속 보인다
    g.placeDecor(1);
    await settle(t);
    await t.pump(const Duration(milliseconds: 1200));
    expect(seenAt(t, 0.36), greaterThan(40));
    final placed = {...g.placed}, stars = g.stars;
    await t.pump(const Duration(seconds: 3));
    await settle(t);
    expect(focus(t), 1);
    expect(g.placed, placed);
    expect(g.stars, stars);
    await end(t);
  });

  testWidgets('보여 주는 동안 정원을 바꾸면 새 정원은 제자리에서 시작한다', (t) async {
    final g = await boot(t, const Size(360, 640), area: 1);
    g.stars = 99999;
    g.level = 60;
    final top = Garden.areaAt(1).decor.indexWhere((d) => d.y < 0.4);
    g.placeDecor(top);
    expect(g.isPlaced(1, top), isTrue);
    await settle(t);
    expect(focus(t), lessThan(1));
    final left = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_PillArrow',
    );
    expect(left, findsWidgets);
    await t.tap(left.first, warnIfMissed: false);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(t.widget<GardenScene>(find.byType(GardenScene).first).area, 0);
    expect(focus(t), 1);
    await t.pump(const Duration(seconds: 4));
    expect(focus(t), 1);
    await end(t);
  });

  testWidgets('보여 주는 동안 화면 크기가 바뀌면 이전 자리를 버린다', (t) async {
    final g = await boot(t, const Size(360, 640));
    g.placeDecor(0);
    await settle(t);
    expect(focus(t), lessThan(1));
    t.view.physicalSize = const Size(390, 844);
    await t.pump();
    await t.pump(const Duration(milliseconds: 16));
    expect(focus(t), 1);
    await end(t);
  });

  testWidgets('움직이는 도중 화면이 사라져도 예외와 남은 예약이 없다', (t) async {
    for (final ms in const [120, 2500]) {
      final g = await boot(t, const Size(360, 640));
      g.placeDecor(0);
      await t.pump();
      await t.pump(Duration(milliseconds: ms));
      await end(t);
    }
  });
}
