import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/ui/reveal_ui.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';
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

  // D-449 여행 카드 창은 한 번만
  Future<void> home(WidgetTester t, GameState g) async {
    await init(t);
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
  }

  PhotoCard card() =>
      PhotoCard('bori', '', 'yard', CardGrade.shiny, CardEffect.values.first);

  testWidgets('여행 카드는 메인 화면이 또 띄우지 않는다 (다른 카드는 띄운다)', (t) async {
    final g = player();
    await home(t, g);
    g.addCard(card(), 'card.src.trip');
    g.tick(1);
    await pumps(t, 60);
    expect(find.byType(CardOpeningStage), findsNothing);
    g.addCard(card(), 'card.src.pass');
    g.tick(1);
    await pumps(t, 60);
    expect(find.byType(CardOpeningStage), findsOneWidget);
    await end(t);
  });

  testWidgets('카드가 나온 여행은 결과 창이 카드를 보여 준다', (t) async {
    final g = player();
    g.tripSlotsList;
    final d = g.tripDests.first.id;
    g.postcards[d] = const [
      Postcard('kwak', '', false),
      Postcard('dubu', '', false),
      Postcard('nabi', '', false),
    ].toList();
    g.trips[0] = Trip(
      friend: 'bori',
      look: '',
      dest: d,
      start: g.now.subtract(const Duration(hours: 9)),
      cost: 1,
      reward: const TripReward(postcards: 1),
    );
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
    await t.tapAt(const Offset(180, 400));
    await pumps(t, 60);
    await t.tap(says(tr('card.make')).hitTestable().first);
    await pumps(t, 8);
    expect(find.byType(CardOpeningStage), findsOneWidget);
    await end(t);
  });

  group('여행 추천 순서', () {
    GameState g0() {
      final g = player();
      for (final a in g.tripDests) {
        g.tripGiftIx[a.id] = 1; // 어디나 코인 차례
        for (final f in g.friends) {
          g.tripBook.add('$f||${a.id}');
        }
      }
      g.tripBookTaken.addAll([
        for (final a in g.tripDests)
          for (final m in Trips.bookMarks) '${a.id}|${m.$1}',
      ]);
      return g;
    }

    test('카드가 완성되는 여행 > 처음 가는 곳', () {
      final g = g0();
      final a = g.tripDests.first.id, b = g.tripDests.last.id;
      g.tripBook.removeWhere((k) => k.endsWith('|$b'));
      expect(g.tripRecommend()!.dest, b);
      g.tripGiftIx[a] = 0;
      g.postcards[a] = [
        for (final f in ['x', 'y', 'z']) Postcard(f, '', false),
      ];
      expect(g.tripRecommend()!.dest, a);
      // 첫 카드를 받은 뒤에는, 일반 카드로 끝날 여행을 앞세우지 않는다
      g
        ..tripCardsMade = 1
        ..postcards[a] = [for (var i = 0; i < 3; i++) Postcard('x', '', false)];
      expect(g.tripRecommend()!.dest, b);
    });

    test('옷만 갈아입은 것은 처음 가는 곳을 이기지 못한다', () {
      final g = g0();
      final b = g.tripDests.last.id;
      g.outfits['bori'] = 'pajama';
      g.tripBook.remove('kwak||$b');
      expect(g.tripRecommend(), (friend: 'kwak', dest: b));
    });

    test('같은 값이면 덜 친한 친구 먼저', () {
      final g = g0();
      final d = g.tripDests.last.id;
      final fs = g.friends.where((f) => !TripLines.favorite(f, d)).toList();
      for (final f in g.friends) {
        g.deliveries[f] = 100;
      }
      g.deliveries[fs.last] = 0;
      final s = {for (final f in fs) f: g.tripPairScore(f, d)!};
      expect(s.values.every((v) => v <= s[fs.last]!), isTrue);
      expect(s[fs.first]!, lessThan(s[fs.last]!));
    });
  });

  group('도감에서 계절 장식 사기 (D-450)', () {
    test('하나씩 사고, 남은 것 모두의 값은 세트와 낱개 합 가운데 싼 쪽', () {
      final g = player()..gems = 1000;
      final slots = [for (var i = 0; i < Garden.slotsPerArea; i++) i];
      final st = g.seasonStyleNow;
      expect(g.seasonSetPrice(1, slots), Garden.seasonSetGems);
      for (final i in [0, 1, 2]) {
        expect(g.buySeasonPiece(1, i), StyleResult.ok);
        expect(g.ownsStyle(1, i, st), isTrue);
      }
      expect(g.gems, 1000 - 3 * Garden.seasonGems);
      // 이미 산 것은 또 사지 않는다
      g.buySeasonPiece(1, 0);
      expect(g.gems, 1000 - 3 * Garden.seasonGems);
      expect(g.seasonSetPrice(1, slots), 5 * Garden.seasonGems);
      expect(g.buySeasonSet(1, slots), StyleResult.ok);
      expect(g.gems, 1000 - 8 * Garden.seasonGems);
      expect(g.seasonSetComplete(1, st), isTrue);
    });

    test('다이아가 모자라면 사지 않는다', () {
      final g = player()..gems = Garden.seasonGems - 1;
      expect(g.buySeasonPiece(1, 0), StyleResult.noGems);
      expect(g.gems, Garden.seasonGems - 1);
    });

    test('파는 달이 실제 계절과 같다', () {
      for (final st in Garden.seasonOrder) {
        final (a, b) = Garden.seasonMonths(st);
        expect(Garden.seasonStyleFor(a), st);
        expect(Garden.seasonStyleFor(b), st);
      }
    });
  });

  group('여행 이야기 (D-451)', () {
    Trip trip(GameState g, String d) => Trip(
      friend: 'bori',
      look: '',
      dest: d,
      start: g.now.subtract(const Duration(hours: 9)),
      cost: 1,
      reward: const TripReward(energy: 1),
    );

    test('다녀올 때마다 하나씩 두 개까지, 저장해도 남는다', () {
      final g = player();
      final d = g.tripDests.first.id;
      g.tripSlotsList;
      expect(g.tripTale('bori', d), 0);
      for (final (now, fresh) in [(1, 0), (2, 1), (2, null)]) {
        g.trips[0] = trip(g, d);
        expect(g.claimTrip(0)!.newTale, fresh);
        expect(g.tripTale('bori', d), now);
      }
      final h = player()..loadJson(jsonDecode(jsonEncode(g.toJson())));
      expect(h.tripTale('bori', d), 2);
      expect(h.tripLatest(d).first, 'bori');
    });

    test('예전 저장: 수첩에 있으면 하나, 다른 옷으로도 갔으면 둘', () {
      final g = player();
      final d = g.tripDests.first.id;
      g.tripBook.addAll(['bori||$d', 'kwak||$d', 'kwak|winter|$d']);
      expect(g.tripTale('bori', d), 1);
      expect(g.tripTale('kwak', d), 2);
      g.tripSlotsList;
      g.trips[0] = trip(g, d);
      expect(g.claimTrip(0)!.newTale, 1);
    });

    test('일찍 부르면 이야기는 열리지 않는다', () {
      final g = player();
      final d = g.tripDests.first.id;
      g.tripSlotsList;
      g.trips[0] = Trip(
        friend: 'bori',
        look: '',
        dest: d,
        start: g.now.subtract(const Duration(minutes: 5)),
        cost: 1,
        reward: const TripReward(energy: 1),
      );
      expect(g.recallTrip(0)!.newTale, isNull);
      expect(g.tripTale('bori', d), 0);
    });

    test('여행 사진 카드는 한 주에 세 장까지', () {
      expect(Tuning.defaults['trip_cards_per_week'], 3);
      expect(Tuning.tripCardsPerWeek, 3);
    });
  });
}
