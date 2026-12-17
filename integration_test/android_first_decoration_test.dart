import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/main.dart' as app;
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized()
      as IntegrationTestWidgetsFlutterBinding;
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;
  testWidgets('Fresh Android guest: first merge, request, and decoration',
      (t) async {
    final coach = find.byType(CoachOverlay);
    final home = find.byType(HomeScreen);
    Finder label(String text) => find.byWidgetPredicate((w) =>
        (w is Text && w.data == text) || (w is IconText && w.text == text));
    Future<void> waitFor(bool Function() condition, String stage,
        {int seconds = 15}) async {
      final end = DateTime.now().add(Duration(seconds: seconds));
      while (!condition()) {
        if (DateTime.now().isAfter(end)) {
          debugDumpApp();
          fail('Android capture did not reach: $stage');
        }
        await t.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> hold(int ms) async {
      final end = DateTime.now().add(Duration(milliseconds: ms));
      while (DateTime.now().isBefore(end)) {
        await t.pump(const Duration(milliseconds: 40));
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    await L10n.instance.init();
    await L10n.instance.setLanguage('en');
    await app.main();
    final title = find.byKey(const ValueKey('title'));
    await waitFor(() => title.evaluate().isNotEmpty, 'title', seconds: 40);
    await hold(2600);
    await t.tap(title);
    final guest = label(tr('login.guest'));
    await waitFor(() => guest.evaluate().isNotEmpty, 'guest login', seconds: 25);
    await hold(550);
    await t.tap(guest.first);
    await waitFor(() => home.evaluate().length == 1 && coach.evaluate().length == 1,
        'guest tutorial', seconds: 35);
    final game = t.widget<HomeScreen>(home).game;
    expect(game.totalMerges, 0);
    expect(game.stars, 0);
    expect(game.placed, isEmpty);

    CoachOverlay overlay() => t.widget<CoachOverlay>(coach);
    Offset point(Offset p) => t.getTopLeft(coach) + p;
    bool tutorial(String key) =>
        coach.evaluate().length == 1 && overlay().text == tr(key);
    final next = label(tr('tut.next'));
    await waitFor(() => next.evaluate().isNotEmpty, 'first tutorial button');
    await t.tap(next.last);
    await waitFor(() => coach.evaluate().length == 1 && overlay().pointAt != null &&
        overlay().dragTo == null, 'basket pointer');
    debugPrint('MINT_EDITOR_CAPTURE_READY');
    // Give the host time to start Android screenrecord; do not start before it.
    await hold(4000);
    for (var n = 0; n < 12 && !tutorial('tut.merge'); n++) {
      await waitFor(() => coach.evaluate().length == 1 && overlay().pointAt != null,
          'basket focus');
      await t.tapAt(point(overlay().pointAt!));
      await hold(375);
    }
    await waitFor(() => tutorial('tut.merge') && overlay().dragTo != null,
        'merge gesture');
    await hold(700);
    final o = overlay();
    final gesture = await t.startGesture(point(o.pointAt!));
    for (var i = 1; i <= 20; i++) {
      await gesture.moveTo(point(Offset.lerp(o.pointAt!, o.dragTo!, i / 20)!));
      await hold(22);
    }
    await gesture.up();
    await waitFor(() => game.totalMerges == 1 && tutorial('tut.ordersReady'),
        'first flower merge and ready request');
    debugPrint('MINT_EDITOR_MERGE_OK');
    expect(game.canDeliver(0), isTrue);
    await hold(1800);
    final order = find.byKey(const ValueKey('order-0'));
    await waitFor(() => order.evaluate().length == 1, 'ready order bubble');
    await t.tap(order);
    await waitFor(() => game.stars == 3 && tutorial('tut.decorNow'),
        'request delivered and three stars earned');
    debugPrint('MINT_EDITOR_REQUEST_OK');
    await hold(1750);
    await t.tapAt(point(overlay().pointAt!));
    final cost = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'CostButton',
    ).hitTestable();
    await waitFor(() => cost.evaluate().isNotEmpty, 'first decoration purchase');
    await hold(1100);
    await t.tap(cost.first);
    await waitFor(() => game.placed.length == 1 && game.stars == 0 &&
        tutorial('tut.garden'), 'first decoration placed and rendered');
    expect(game.placed, contains(0));
    expect(game.firstOrderBonus, isFalse);
    expect(t.takeException(), isNull);
    await hold(2600);
    debugPrint('MINT_EDITOR_DECOR_OK');
  }, timeout: const Timeout(Duration(minutes: 3)));
}
