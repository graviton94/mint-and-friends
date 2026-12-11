// QA overlay only. The candidate app itself is not modified.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/main.dart' as app;
import 'package:mint_and_friends/services/save_service.dart';
import 'package:mint_and_friends/ui/account_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/tutorial.dart';
import 'package:mint_and_friends/ui/start_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'Indonesian guest: first merge, 3 stars, first decoration and disk save',
    (tester) async {
      // Run on a dedicated fresh emulator. Select the locale in the real UI.
      // Keep native audio tickers from outliving Flutter's test harness.
      // These are ordinary settings on this fresh test emulator only.
      final testPrefs = await SharedPreferences.getInstance();
      await testPrefs.setBool('audio_music_on', false);
      await testPrefs.setBool('audio_sfx_on', false);
      final originalOnError = FlutterError.onError;
      FlutterError.onError = (details) {
        if (details.exceptionAsString().contains('A RenderFlex overflowed')) {
          FlutterError.dumpErrorToConsole(details, forceReport: true);
        }
        originalOnError?.call(details);
      };
      addTearDown(() => FlutterError.onError = originalOnError);
      await app.main();

      final coach = find.byType(CoachOverlay);
      Future<void> waitFor(bool Function() ready, String step) async {
        for (var i = 0; i < 120 && !ready(); i++) {
          await tester.pump(const Duration(milliseconds: 250));
        }
        expect(ready(), isTrue, reason: step);
      }

      bool shown(Finder finder) => finder.hitTestable().evaluate().isNotEmpty;
      Future<void> press(Finder finder, String step) async {
        await waitFor(() => shown(finder), step);
        await tester.tap(finder.hitTestable().first);
        await tester.pump(const Duration(milliseconds: 250));
      }

      // The production app pauses at the title until the player taps it.
      final title = find.byType(TitleView);
      await waitFor(() => shown(title), 'Title screen after app boot');
      await tester.pump(const Duration(milliseconds: 2400));
      await press(title, 'Tap to start');
      if (const bool.fromEnvironment('ID_RESTART_VERIFY')) {
        expect(L10n.instance.lang, 'id', reason: 'App reloaded the saved language');
        final savedGuest = find.text('Main sebagai tamu', findRichText: true);
        await waitFor(() => shown(find.byType(HomeScreen)) || savedGuest.evaluate().isNotEmpty,
            'Saved guest is offered or already resumed');
        if (savedGuest.evaluate().isNotEmpty) {
          await tester.ensureVisible(savedGuest);
          await press(savedGuest, 'Resume guest game');
        }
        await waitFor(() => shown(find.byType(HomeScreen)) && GameState.active != null,
            'Reopened guest reaches the game');
        final reopened = GameState.active!;
        expect(reopened.placed, contains(0));
        expect(reopened.totalMerges, 1);
        expect(reopened.stars, 0);
        expect(reopened.firstOrderBonus, isFalse);
        debugPrint('ID_RECOVERY_DATA: language and guest save restored before layout check');
        expect(tester.takeException(), isNull);
        debugPrint('ID_RESTART: language, decoration and spent stars survived Android force-stop');
        return;
      }
      await waitFor(() => find.byType(LoginScreen).evaluate().isNotEmpty,
          'Initial login screen');
      final locale = find.text('Bahasa Indonesia');
      await tester.ensureVisible(locale);
      await press(locale, 'Select Bahasa Indonesia');
      final guest = find.text('Main sebagai tamu', findRichText: true);
      await waitFor(
        () => guest.evaluate().isNotEmpty,
        'Indonesian sign-in screen',
      );
      await tester.ensureVisible(guest);
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(L10n.instance.lang, 'id');
      await press(guest, 'Enter as a new guest');
      await waitFor(
        () =>
            shown(find.byType(HomeScreen)) &&
            GameState.active != null &&
            coach.evaluate().isNotEmpty,
        'Home and onboarding loaded',
      );
      final game = GameState.active!;
      expect(game.placed, isEmpty, reason: 'Use a fresh ephemeral emulator');
      expect(game.totalMerges, 0);
      expect(game.stars, 0);

      final welcome = find
          .descendant(of: coach.first, matching: find.byType(FilledButton))
          .last;
      await press(welcome, 'Acknowledge welcome');

      CoachOverlay overlay() => tester.widget<CoachOverlay>(coach.first);
      for (var i = 0; i < 10 && game.tutorial != 2; i++) {
        await waitFor(
          () => coach.evaluate().isNotEmpty && overlay().pointAt != null,
          'Basket coach pointer',
        );
        await tester.tapAt(overlay().pointAt!);
        await tester.pump(const Duration(milliseconds: 400));
      }
      expect(game.tutorial, 2);
      await waitFor(
        () =>
            coach.evaluate().isNotEmpty &&
            overlay().pointAt != null &&
            overlay().dragTo != null,
        'Merge coach drag path',
      );
      final from = overlay().pointAt!;
      final to = overlay().dragTo!;
      final gesture = await tester.startGesture(from);
      for (var i = 1; i <= 12; i++) {
        await gesture.moveTo(Offset.lerp(from, to, i / 12)!);
        await tester.pump(const Duration(milliseconds: 30));
      }
      await gesture.up();
      await waitFor(
        () => game.totalMerges == 1 && game.canDeliver(0),
        'First merge makes the tutorial request deliverable',
      );

      await press(
        find.byKey(const ValueKey('order-0')),
        'Deliver first request',
      );
      await waitFor(
        () => game.tutorial == 4,
        'Get the first decoration tutorial',
      );
      expect(game.stars, 3);
      expect(game.firstOrderBonus, isFalse);
      expect(game.placed, isEmpty);
      await waitFor(
        () => coach.evaluate().isNotEmpty && overlay().pointAt != null,
        'Open decoration right after the first request',
      );
      await tester.tapAt(overlay().pointAt!);
      await tester.pump(const Duration(milliseconds: 300));
      final cost = find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == 'CostButton',
      );
      await press(cost, 'Buy first decoration without another request');
      await waitFor(
        () => game.placed.contains(0),
        'First decoration is placed',
      );
      expect(game.stars, 0);
      expect(game.tutorial, 5);
      final prefs = await SharedPreferences.getInstance();
      // The real App event listener persists asynchronously after placement.
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await prefs.reload();
      expect(prefs.getString('lang'), 'id');
      final restored = GameState();
      expect(SaveService(prefs).loadLocal(restored), isTrue);
      expect(restored.placed, contains(0));
      expect(restored.totalMerges, 1);
      expect(restored.stars, 0);
      expect(restored.firstOrderBonus, isFalse);
      expect(tester.takeException(), isNull);
      debugPrint('ID_QA: guest, merge, first request 3 stars, decoration and native save verified');
    },
  );
}
