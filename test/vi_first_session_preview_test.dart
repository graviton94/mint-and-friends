import 'dart:io';
import 'dart:ui' as ui;
import 'dart:math';
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/main.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/auth_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:mint_and_friends/ui/account_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/tutorial.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  for (final width in [320.0, 360.0, 412.0]) {
    testWidgets('Vietnamese preview guest at ${width.toInt()}dp', (t) async {
      SharedPreferences.setMockInitialValues({});
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      const updateMethod = MethodChannel('mint/update');
      const updateEvents = MethodChannel('mint/update/progress');
      messenger.setMockMethodCallHandler(updateMethod, (_) async => null);
      messenger.setMockMethodCallHandler(updateEvents, (_) async => null);
      addTearDown(() {
        messenger.setMockMethodCallHandler(updateMethod, null);
        messenger.setMockMethodCallHandler(updateEvents, null);
      });
      final englishFallback = <String, String>{};
      await t.runAsync(() async {
        final pilot = L10n.parse(
          File('assets/i18n/vi.json').readAsStringSync(),
        );
        final english = L10n.parse(
          File('assets/i18n/en.json').readAsStringSync(),
        );
        englishFallback.addEntries(
          english.entries.where((e) => !pilot.containsKey(e.key)),
        );
        L10n.instance.debugSetTables(
          'vi',
          pilot,
          fallback: {
            for (final entry in english.entries) entry.key: entry.value,
          },
        );
        await Art.init();
        await (FontLoader(
          'Jua',
        )..addFont(rootBundle.load('assets/fonts/Jua.ttf'))).load();
        await (FontLoader('NunitoVi')
              ..addFont(rootBundle.load('assets/fonts/Nunito-Vietnamese.ttf')))
            .load();
        await (FontLoader(
          'MochiyPop',
        )..addFont(rootBundle.load('assets/fonts/MochiyPopOne-ja.ttf'))).load();
      });
      t.view.devicePixelRatio = 2;
      t.view.physicalSize = Size(
        width * 2,
        (width == 320
                ? 568
                : width == 360
                ? 640
                : 892) *
            2,
      );
      addTearDown(t.view.reset);
      addTearDown(() => L10n.instance.debugSetTables('en', {}));
      var g = GameState(
        random: Random(width.toInt()),
        clock: () => t.binding.clock.now(),
      );
      final auth = AuthService()..ready = true;
      final prefs = await SharedPreferences.getInstance();
      final ads = AdsService(isAdFree: () => false);
      final billing = BillingService();
      expect(g.tutorial, 0);
      expect(g.totalMerges, 0);
      expect(g.stars, 0);
      expect(g.placed, isEmpty);
      Future<void> settle([int n = 8]) async {
        for (var i = 0; i < n; i++) {
          await t.pump(const Duration(milliseconds: 40));
        }
      }

      final fallbackKeys = <String>{};
      final captureKey = GlobalKey();
      Future<void> capture(String name) async {
        const dir = String.fromEnvironment('VI_CAPTURE_DIR');
        if (dir.isEmpty || width != 360) return;
        final ctx = captureKey.currentContext!;
        final providers = t
            .widgetList<Image>(find.byType(Image))
            .map((w) => w.image)
            .toSet();
        await t.runAsync(() async {
          await Future.wait(providers.map((p) => precacheImage(p, ctx)));
        });
        await t.pump(const Duration(milliseconds: 20));
        final boundary = ctx.findRenderObject()! as RenderRepaintBoundary;
        await t.runAsync(() async {
          final screen = await boundary.toImage(pixelRatio: 2);
          try {
            final bytes = (await screen.toByteData(
              format: ui.ImageByteFormat.png,
            ))!;
            final output = File('$dir/$name.png');
            await output.parent.create(recursive: true);
            await output.writeAsBytes(bytes.buffer.asUint8List());
          } finally {
            screen.dispose();
          }
        });
      }

      void snapshot() {
        for (final widget in t.widgetList<RichText>(find.byType(RichText))) {
          final content = widget.text.toPlainText(
            includeSemanticsLabels: false,
          );
          for (final entry in englishFallback.entries) {
            if (content == entry.value) fallbackKeys.add(entry.key);
          }
        }
      }

      Finder coach() => find.byType(CoachOverlay);
      CoachOverlay overlay() => t.widget<CoachOverlay>(coach().first);
      // 안내 손가락 좌표는 안내 화면 기준 (상대좌표): 화면 좌표로 바꿔 누른다 (D-311 기준 폭 축소에도 맞게)
      Offset onScreen(Offset p) =>
          t.renderObject<RenderBox>(coach().first).localToGlobal(p);
      Future<void> press(Finder f) async {
        await t.tap(f);
        await settle();
      }

      Future<void> guest() async {
        final f = find.text('Chơi không cần đăng nhập', findRichText: true);
        await press(f);
      }

      final analyticsTimers = <Timer>[];
      Future<void> boot() async {
        await runZoned(
          () => t.pumpWidget(
            RepaintBoundary(
              key: captureKey,
              child: GameApp(
                game: g,
                ads: ads,
                billing: billing,
                auth: auth,
                save: SaveService(prefs),
              ),
            ),
          ),
          zoneSpecification: ZoneSpecification(
            createPeriodicTimer: (self, parent, zone, duration, callback) {
              final timer = parent.createPeriodicTimer(
                zone,
                duration,
                callback,
              );
              if (duration == const Duration(seconds: 15))
                analyticsTimers.add(timer);
              return timer;
            },
          ),
        );
      }

      await boot();
      await settle();
      expect(find.byType(LoginScreen), findsOneWidget);
      snapshot();
      await capture('01-login');
      await guest();
      await settle();
      expect(find.byType(HomeScreen), findsOneWidget);
      snapshot();
      // 여는 이야기 (D-315): 네 컷을 눌러 넘기고 마지막 버튼으로 튜토리얼에
      for (var i = 0; i < 3; i++) {
        expect(find.textContaining('Bỏ qua'), findsOneWidget);
        await t.tapAt(const Offset(180, 200));
        await settle();
        snapshot();
      }
      await press(find.text('Cùng đi tìm nào!', findRichText: true));
      await settle(12);
      snapshot();
      for (int i = 0; i < 6 && g.tutorial == 1; i++) {
        final offset = onScreen(overlay().pointAt!);
        await t.tapAt(offset);
        await settle();
      }
      expect(g.tutorial, 2);
      snapshot();
      await capture('02-merge');
      final start = onScreen(overlay().pointAt!),
          dest = onScreen(overlay().dragTo!);

      final drag = await t.startGesture(start);
      for (int i = 1; i <= 12; i++) {
        await drag.moveTo(Offset.lerp(start, dest, i / 12)!);
        await t.pump(const Duration(milliseconds: 30));
      }
      await drag.up();
      await settle();
      expect(g.totalMerges, 1);
      snapshot();
      expect(g.canDeliver(0), isTrue);
      await press(find.byKey(const ValueKey('order-0')));
      expect(g.stars, 3);
      expect(g.firstOrderBonus, isFalse);
      expect(g.tutorial, 4);
      expect(g.placed, isEmpty);
      snapshot();
      await capture('03-stars');

      if (width == 412) {
        await t.pump(const Duration(seconds: 12));
        await settle();
        final save = SaveService(prefs);
        save.saveLocal(g);
        await t.pumpWidget(const SizedBox.shrink());
        await settle();
        g = GameState(random: Random(777), clock: () => t.binding.clock.now());
        expect(save.loadLocal(g), isTrue);
        expect(g.stars, 3);
        expect(g.firstOrderBonus, isFalse);
        expect(g.tutorial, 4);
        expect(g.placed, isEmpty);
        await boot();
        await settle(24);
        if (find.byType(LoginScreen).evaluate().isNotEmpty) {
          await guest();
          await settle(24);
        }
        expect(find.byType(HomeScreen), findsOneWidget);
        expect(g.stars, 3);
        snapshot();
      }
      final decor = onScreen(overlay().pointAt!);

      await t.tapAt(decor);
      await settle(18);
      snapshot();
      final cost = find
          .byWidgetPredicate((w) => w.runtimeType.toString() == 'CostButton')
          .hitTestable();
      expect(cost, findsWidgets);
      // Take a clean proof after the earlier discovery/request banners leave.
      // The regular widget runs still verify immediate decoration without waiting.
      if (const String.fromEnvironment('VI_CAPTURE_DIR').isNotEmpty &&
          width == 360) {
        await t.pump(const Duration(milliseconds: 3300));
        await settle(16);
      }
      await press(cost.first);
      expect(g.placed, contains(0));
      expect(g.stars, 0);
      expect(g.tutorial, 5);
      final panel = t.getRect(
        find.byKey(const ValueKey('inline-reward-panel')),
      );
      final heading = t.getRect(
        find.byKey(const ValueKey('inline-reward-title')),
      );
      expect(heading.top, greaterThanOrEqualTo(panel.top + 12));
      expect(heading.bottom, lessThan(panel.bottom));
      snapshot();
      await capture('04-first-decoration');
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox.shrink());
      for (final timer in analyticsTimers) {
        timer.cancel();
      }
      await t.pump(const Duration(seconds: 8));
      await settle(12);
      // Exact visible text fallback audit for these screens only. The complete
      // locale must separately match all English translation keys.
      expect(fallbackKeys.toList()..sort(), isEmpty);
    });
  }
}
