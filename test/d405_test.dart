import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-405: 에너지 창은 채우는 두 길이 상품보다 위 · 여행 선물을 받으며 바로 다음 친구를 보낸다.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  String plain(String s) => s.replaceAll(RegExp('[\\s\u2060\u00A0]'), '');
  Finder says(String s) => find.byWidgetPredicate((w) {
    final t = switch (w) {
      Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
      RichText(:final text) => text.toPlainText(),
      _ => null,
    };
    return t != null && plain(t).contains(plain(s));
  });

  Future<void> init(WidgetTester t) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  }

  GameState player() {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 21
      ..coins = 1e12
      ..gems = 500
      ..renewCount = 2
      ..areaBest = 4
      ..boostTrialOffered = true;
    g.stats[Stat.daysPlayed] = 30;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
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

  Trip back(String friend) => Trip(
    friend: friend,
    look: '',
    dest: 'pond',
    start: now.subtract(const Duration(hours: 7)),
    cost: 0,
    reward: const TripReward(energy: 40),
  );

  group('여행에서 돌아온 창', () {
    Future<void> open(WidgetTester t, GameState g) async {
      await init(t);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Scaffold(
            body: Builder(
              builder: (c) => TextButton(
                onPressed: () => showTripResult(c, g, g.claimTrip(0)!),
                child: const Text('go'),
              ),
            ),
          ),
        ),
      );
      await t.tap(find.text('go'));
      await pumps(t, 10);
      await t.tapAt(const Offset(180, 400)); // 가방 열기
      await pumps(t, 44);
    }

    testWidgets('받고 다른 친구 보내기: 선물은 받은 채로 보내기 창이 바로', (t) async {
      final g = player();
      g.tripSlotsList;
      g.trips[0] = back('bori');
      final was = g.energy;
      await open(t, g);
      expect(g.energy, was + 40);
      expect(says(tr('trip.take')).hitTestable(), findsWidgets);
      await t.tap(says(tr('trip.takeMore')).hitTestable().first);
      await pumps(t, 8);
      expect(says(tr('trip.sendTitle')), findsWidgets);
      expect(g.trips[0], isNull);
      await end(t);
    });

    testWidgets('갈 친구나 여행 값이 없으면 받기만', (t) async {
      final g = player();
      g.tripSlotsList;
      g.trips[0] = back('bori');
      g.coins = 0;
      await open(t, g);
      expect(g.tripMoreSlot, isNull);
      expect(says(tr('trip.takeMore')), findsNothing);
      await t.tap(says(tr('trip.take')).hitTestable().first);
      await pumps(t, 8);
      expect(says(tr('trip.sendTitle')), findsNothing);
      await end(t);
    });
  });

  testWidgets('에너지 창: 무료 · 다이아 카드가 상품보다 위, 카드 어디를 눌러도 된다', (t) async {
    await init(t);
    final g = player()..energy = 3;
    final before = g.gems;
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          game: g,
          ads: AdsService(isAdFree: () => false),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    await pumps(t, 20);
    (t.state(find.byType(HomeScreen)) as HomeDebug).debugDialogs()['energy']!();
    await pumps(t, 10);
    final free = says(tr('energy.leftShort', {'n': g.adsLeft(AdKind.energy)}));
    final gems = says(tr('energy.now'));
    expect(gems, findsWidgets);
    if (g.energyAdAvailable) expect(free, findsWidgets);
    final offer = says(tr('offer.energy.title'));
    if (offer.evaluate().isNotEmpty) {
      expect(t.getCenter(gems.first).dy, lessThan(t.getCenter(offer.first).dy));
    }
    // 카드의 글자를 눌러도 사기 전 확인 창으로
    await t.tap(gems.hitTestable().first);
    await pumps(t, 8);
    expect(g.gems, before);
    expect(
      says(tr('shop.refillShort', {'n': Gems.refillEnergy})),
      findsWidgets,
    );
    await end(t);
  });
}
