import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/garden/garden_scene.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// M-1229-UXSAFE01-R1 후속: 실제 첫 고르기 · 제자리로 돌아가는 0.36초 사이의 정원 · 크기 바뀜.
void main() {
  tearDown(() => EventPass.debugEvent = null);

  /// [yard] 첫 정원: 이야기를 다 본 뒤라 장식을 놓아도 창이 뜨지 않는다 (D-404).
  Future<GameState> boot(
    WidgetTester t, {
    int tut = 99,
    bool yard = false,
  }) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': tut});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final g = GameState(random: Random(5))
      ..setTutorial(tut)
      ..storyIntroSeen = true
      ..level = yard ? 2 : 60
      ..areaBest = yard ? 0 : 1
      ..boostTrialOffered = true
      ..stars = 3;
    g.claimCheckIn();
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost', 'snack']);
    g.friends.add('dubu');
    g.eventStorySeen.addAll(['scrap', 'meet:1']);
    for (final n in const [1, 2]) {
      g.eventStorySeen.add('mid:${Garden.areaAt(0).id}:$n');
    }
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

  GardenScene scene(WidgetTester t) =>
      t.widget<GardenScene>(find.byType(GardenScene).first);
  double focus(WidgetTester t) => scene(t).focusY;
  double seenAt(WidgetTester t, double y) {
    final b = t.getSize(find.byType(GardenScene).first);
    final canvas = b.width / GardenScene.aspect;
    return y * canvas + (b.height - canvas) * focus(t);
  }

  bool covered(WidgetTester t) =>
      t.state<NavigatorState>(find.byType(Navigator).first).canPop();

  Future<void> run(WidgetTester t, int ms) async {
    for (var i = 0; i < ms; i += 20) {
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  /// 되돌아가기 시작한 뒤 100ms 까지 간다.
  Future<void> returning(WidgetTester t, double held) async {
    for (var i = 0; i < 200 && focus(t) == held; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    await run(t, 100);
    expect(focus(t), inExclusiveRange(held, 1), reason: '돌아가는 도중');
  }

  /// 장식 축하 창([DecorStage])이 뜨게 하고, 그 창의 확인을 눌러 닫는다.
  /// 솟아오르는 시간은 진짜 시계로 재므로 진짜 시간을 흘려 늘 같은 때에 뜨게 한다.
  /// 다른 창은 닫지 않는다. 창이 덮은 동안에는 예약이 끝나도 정원이 멈춰 있어야 한다.
  /// [open] 은 창을 열어 두는 시간 (예약은 놓은 뒤 2300ms).
  Future<double> thanks(WidgetTester t, {int open = 600}) async {
    // 600ms 를 여섯 장으로: 장이 많으면 컴퓨터가 바쁠 때 진짜 시간이 먼저 흘러 창이 일찍 뜬다
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    final held = focus(t);
    expect(held, lessThan(1));
    expect(find.byType(DecorStage), findsNothing);
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 2000)),
    );
    for (var i = 0; i < 60 && find.byType(DecorStage).evaluate().isEmpty; i++) {
      await t.pump(const Duration(milliseconds: 20));
    }
    expect(find.byType(DecorStage), findsOneWidget, reason: '축하 창 열림');
    await run(t, open);
    expect(find.byType(DecorStage), findsOneWidget);
    expect(focus(t), held, reason: '창이 덮은 동안은 멈춤');
    await t.tap(
      find.descendant(
        of: find.byType(DecorStage),
        matching: find.byType(FilledButton),
      ),
    );
    await t.pump();
    expect(covered(t), isFalse, reason: '축하 창 닫힘');
    return held;
  }

  /// 바뀐 첫 프레임부터 끝까지 제자리.
  Future<void> still(WidgetTester t) async {
    for (var i = 0; i < 40; i++) {
      expect(focus(t), 1, reason: '바뀐 뒤 ${i * 20}ms');
      await t.pump(const Duration(milliseconds: 20));
    }
  }

  Future<void> end(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
    expect(t.takeException(), isNull);
  }

  Future<void> arrow(WidgetTester t, {required bool left}) async {
    final all = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_PillArrow',
    );
    await t.tap(left ? all.first : all.last);
    await t.pump();
  }

  testWidgets('실제 첫 고르기 → 이어 놓기 → 첫 예약(3500ms)이 지나도 그대로 → 다시 읽기', (t) async {
    final g = await boot(t, tut: 4, yard: true);
    expect(find.byType(FirstDecorPick), findsOneWidget);
    final tile = find.descendant(
      of: find.byType(FirstDecorPick),
      matching: find.byType(GestureDetector),
    );
    await t.tap(tile.first);
    await t.pump();
    expect(g.placed, {0});
    expect(g.stars, 0);
    await run(t, 600);
    expect(seenAt(t, 0.38), greaterThan(50), reason: '첫 장식이 보인다');
    // 민트가 말하는 동안 이어서 앞쪽(600ms) → 뒤쪽(1200ms)
    g.stars = 100;
    final lantern = g.decorCost(4);
    expect(g.placeDecor(4), isTrue);
    await run(t, 600);
    expect(focus(t), 1);
    final bench = g.decorCost(1);
    expect(g.placeDecor(1), isTrue);
    await run(t, 600);
    final held = focus(t);
    expect(seenAt(t, 0.36), greaterThan(40));
    // 첫 고르기의 예약은 3500ms. 그 앞뒤로 마지막 장식이 그대로 보인다
    for (var ms = 1800; ms < 4000; ms += 20) {
      await t.pump(const Duration(milliseconds: 20));
      expect(focus(t), held, reason: '${ms + 20}ms');
    }
    void saved() {
      expect(g.placed, {0, 1, 4});
      expect(g.stars, 100 - lantern - bench);
      final again = GameState(random: Random(9))
        ..loadJson(jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>);
      expect(again.placed, g.placed);
      expect(again.stars, g.stars);
      expect(again.currentArea, g.currentArea);
    }

    saved();
    await run(t, 1600);
    expect(covered(t), isFalse);
    expect(focus(t), 1);
    saved();
    await end(t);
  });

  testWidgets('축하 창 열림 → 닫힘 → 돌아가는 도중 일반 → 이벤트 정원', (t) async {
    EventPass.debugEvent = EventPass.byId('onsen');
    final g = await boot(t);
    final ev = EventGardens.of('onsen')!;
    g.stars = 5000;
    g.showEventGarden('onsen');
    await t.pump();
    await arrow(t, left: true);
    expect(scene(t).area, 0);
    g.placeDecor(0);
    await returning(t, await thanks(t));
    await arrow(t, left: false);
    expect(scene(t).area, ev.view);
    await still(t);
    await end(t);
  });

  testWidgets('축하 창 열림 → 닫힘 → 돌아가는 도중 이벤트 → 일반 정원', (t) async {
    EventPass.debugEvent = EventPass.byId('onsen');
    final g = await boot(t);
    final ev = EventGardens.of('onsen')!;
    g.stars = 5000;
    final decor = ev.area.decor;
    final back = [for (var i = 0; i < decor.length; i++) i]
      ..sort((a, b) => decor[a].y.compareTo(decor[b].y));
    expect(g.placeAt(ev.view, back.first), isTrue);
    await returning(t, await thanks(t));
    expect(scene(t).area, ev.view);
    await arrow(t, left: true);
    expect(scene(t).area, 0);
    await still(t);
    await end(t);
  });

  testWidgets('예약이 끝난 뒤에 축하 창을 닫으면 바로 제자리, 늦은 움직임 없음', (t) async {
    final g = await boot(t);
    g.stars = 5000;
    g.placeDecor(0);
    await thanks(t, open: 3000);
    // 창이 옅어지며 사라지는 첫 프레임 다음부터 (멈췄던 시간이 한 번에 지나간다)
    await t.pump(const Duration(milliseconds: 20));
    await still(t);
    await end(t);
  });

  testWidgets('창 없이 돌아가는 도중 화면 크기가 바뀜', (t) async {
    for (final to in const [Size(390, 844), Size(360, 600)]) {
      final g = await boot(t, yard: true);
      g.placeDecor(0);
      await run(t, 600);
      final held = focus(t);
      expect(held, lessThan(1));
      await returning(t, held);
      expect(covered(t), isFalse);
      t.view.physicalSize = to;
      await t.pump();
      await still(t);
      await end(t);
    }
  });
}
