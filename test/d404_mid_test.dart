import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/format.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/pass_ui.dart';
import 'package:mint_and_friends/ui/dress_ui.dart';
import 'package:mint_and_friends/ui/cards_ui.dart';
import 'package:mint_and_friends/ui/event_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/renew_ui.dart';
import 'package:mint_and_friends/ui/social_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/trip_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_test.dart' show FakeBackend;

/// D-404 중반 기능: 이벤트 정원 꾸미기 버튼 · 여행 보내기 기본 선택 · 씨앗/초대 빨간 점 ·
/// 계정 없는 친구 창 · 이벤트 퀘스트 · 카드 등급 고르기.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  // 줄바꿈 방지 글자 · 빈칸은 빼고 견준다
  String plain(String s) => s.replaceAll(RegExp('[\\s\u2060\u00A0]'), '');
  Finder says(String s) => find.byWidgetPredicate((w) {
    final t = switch (w) {
      Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
      RichText(:final text) => text.toPlainText(),
      _ => null,
    };
    return t != null && plain(t).contains(plain(s));
  });
  Finder kind(String type) =>
      find.byWidgetPredicate((w) => '${w.runtimeType}' == type);

  Future<void> init(WidgetTester t, {double height = 2400}) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = Size(1080, height);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> open(
    WidgetTester t,
    Future<void> Function(BuildContext) show,
  ) async {
    await init(t, height: 6000);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) =>
                TextButton(onPressed: () => show(c), child: const Text('go')),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await pumps(t, 8);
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
      ..renewCount = 2
      ..areaBest = 4
      ..boostTrialOffered = true;
    g.stats[Stat.daysPlayed] = 30;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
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

  group('이벤트 정원을 볼 때 꾸미기 버튼', () {
    Future<GameState> home(WidgetTester t, int stars, Set<int> placed) async {
      final def = EventPass.byId('onsen')!;
      EventPass.debugEvent = def;
      addTearDown(() => EventPass.debugEvent = null);
      final g = player();
      expect(g.currentEvent?.id, 'onsen');
      g.eventStorySeen.addAll(['onsen:notice', 'onsen:0', 'onsen:g']);
      g.placed = placed;
      if (placed.length == Garden.slotsPerArea) g.landmarks[0] = 1;
      g.stars = stars;
      expect(g.eventGardenActive, isNotNull);
      await init(t);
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
      await pumps(t, 4);
      return g;
    }

    ({String? sub, bool badge, String label}) decor(WidgetTester t) {
      final w =
          t
                  .widgetList(kind('_BarTile'))
                  .firstWhere(
                    (w) => {
                      tr('menu.decorate'),
                      tr('path.tile'),
                    }.contains((w as dynamic).label),
                  )
              as dynamic;
      return (sub: w.sub, badge: w.badge, label: w.label);
    }

    testWidgets('정원을 다 꾸몄어도 이벤트 장식을 살 수 있으면 그 값과 점', (t) async {
      final g = await home(t, 100000, {for (var i = 0; i < 8; i++) i});
      expect(g.areaFull, isTrue);
      final d = decor(t);
      expect(d.label, tr('menu.decorate'));
      expect(d.badge, isTrue);
      expect(d.sub, contains(fmt(g.eventDecorCost('onsen').toDouble())));
      await end(t);
    });

    testWidgets('아무것도 못 사면 이벤트 장식까지 모은 별을 보여 준다', (t) async {
      final g = await home(t, 0, {0, 1});
      final d = decor(t);
      expect(d.label, tr('menu.decorate'));
      expect(d.badge, isFalse);
      expect(d.sub, '[[star]] 0/${fmt(g.eventDecorCost('onsen').toDouble())}');
      await end(t);
    });
  });

  group('여행 보내기', () {
    test('여행지를 고르면 그곳에 맞는 친구를 추천한다', () {
      final g = player();
      final to = g.tripDests.first.id;
      final first = g.tripRecommend(null, to)!;
      expect(first.dest, to);
      // 그 친구가 이번 주에 다녀왔으면 다른 친구
      g.tripWeekCount['${first.friend}|$to'] = 2;
      final next = g.tripRecommend(null, to)!;
      expect(next.dest, to);
      expect(next.friend, isNot(first.friend));
    });

    testWidgets('친구를 바꾸면 여행지도 그 친구에게 맞게, 직접 고른 뒤에는 그대로', (t) async {
      final g = player();
      final ds = [for (final a in g.tripDests) a.id];
      expect(ds.length, greaterThan(1));
      g.tripRepeat('dubu', ds.first); // 이번 주로 넘긴다
      // 두부는 마지막 여행지만 남았다
      for (final d in ds) {
        g.tripGiftIx[d] = 1;
        if (d != ds.last) g.tripWeekCount['dubu|$d'] = 2;
      }
      await open(t, (c) => showTripSend(c, g, 0));
      String dest() =>
          (t
                          .widgetList(kind('_DestPick'))
                          .firstWhere((w) => (w as dynamic).selected as bool)
                      as dynamic)
                  .area
                  .id
              as String;
      Future<void> pick(String f) async {
        final w = kind('_FriendPick')
            .evaluate()
            .firstWhere((e) => (e.widget as dynamic).friend == f);
        ((w.widget as dynamic).onTap as VoidCallback)();
        await pumps(t, 2);
      }

      await pick('dubu');
      expect(dest(), g.tripRecommend('dubu')!.dest);
      expect(dest(), ds.last);
      final other = kind('_DestPick')
          .evaluate()
          .firstWhere((e) => (e.widget as dynamic).area.id == ds.first);
      ((other.widget as dynamic).onTap as VoidCallback)();
      await pumps(t, 2);
      await pick('kwak');
      expect(dest(), ds.first);
      await end(t);
    });

    testWidgets('보낼 친구가 없으면 먼저 돌아올 친구로 까닭을 말한다', (t) async {
      final g = player();
      for (final (i, f) in g.friends.indexed) {
        g.tripRest[f] = now.add(Duration(hours: 5 - (f == 'dubu' ? 4 : i % 2)));
      }
      await open(t, (c) => showTripSend(c, g, 0));
      final go = find.byType(FilledButton).last;
      expect(t.widget<FilledButton>(go).onPressed, isNull);
      await t.tapAt(t.getCenter(go));
      await pumps(t, 2);
      expect(
        says(tr('why.tripRest', {'name': friendName('dubu')})),
        findsWidgets,
      );
      expect(says(tr('why.tripPick')), findsNothing);
      await end(t);
    });
  });

  group('황금 씨앗 점', () {
    test('창을 본 뒤에는 꺼지고, 새로 심을 수 있게 되면 다시 켜진다', () {
      final g = player()..seeds = 6;
      expect(g.seedDot, isTrue);
      g.markSeedsSeen();
      expect(g.seedDot, isTrue, reason: '아직 하나도 안 심었으면 잊지 않게');
      g.seedPerks[SeedPerk.incomeUp] = 1;
      g.seeds = 10;
      g.markSeedsSeen();
      expect(g.seedDot, isFalse);
      // 저장하고 다시 열어도 그대로
      final back = GameState(random: Random(5), clock: () => now)
        ..loadJson(g.toJson());
      expect(back.seedPerks[SeedPerk.incomeUp], 1);
      expect(back.seedDot, isFalse);
      // 씨앗이 많아져 새 강화를 심을 수 있다
      back.seeds = 100000;
      expect(back.seedDot, isTrue);
      back.markSeedsSeen();
      expect(back.seedDot, isFalse);
    });

    testWidgets('씨앗 창을 열면 본 것으로', (t) async {
      final g = player()..seeds = 500;
      g.seedPerks[SeedPerk.incomeUp] = 1;
      expect(g.seedDot, isTrue);
      await open(t, (c) => showSeedSheet(c, g));
      expect(g.seedDot, isFalse);
      await end(t);
    });
  });

  group('친구 창', () {
    testWidgets('계정이 없으면 설정으로 가는 버튼', (t) async {
      final g = player();
      late SocialService s;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        s = SocialService(
          backend: FakeBackend(),
          prefs: await SharedPreferences.getInstance(),
          uid: () => null,
        );
      });
      var opened = 0;
      await open(
        t,
        (c) => showFriendsSheet(c, s, g, openSettings: (_) => opened++),
      );
      expect(says('온라인 계정이 필요해요'), findsWidgets);
      await t.tap(
        find
            .ancestor(
              of: says(tr('menu.settings')),
              matching: find.byType(FilledButton),
            )
            .first,
      );
      await pumps(t, 6);
      expect(opened, 1);
      expect(says('온라인 계정이 필요해요'), findsNothing);
      await end(t);
    });

    testWidgets('초대 점은 그 칸을 한 번 열면 꺼진다', (t) async {
      final g = player()..level = 3;
      expect(g.canBeInvited, isTrue);
      late SocialService s;
      await t.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        final server = FakeBackend()..sender = 'me';
        s = SocialService(
          backend: server,
          prefs: await SharedPreferences.getInstance(),
          uid: () => 'me',
        );
        await s.ensureProfile(g);
      });
      await open(t, (c) => showFriendsSheet(c, s, g));
      Iterable<bool> dots() =>
          t.widgetList(kind('_Tab')).map((w) => (w as dynamic).dot as bool);
      expect(dots(), [false, true]);
      await t.tap(says(tr('social.tabAdd')).hitTestable().first);
      await pumps(t, 6);
      expect(dots(), [false, false]);
      expect(g.tipsSeen, contains('invite:tab'));
      await end(t);
    });

    // 옷 · 테두리를 두른 친구의 카드가 비어 있던 것 (D-446)
    for (final avatar in ['kwak', 'kwak:winter', 'kwak:winter:b', 'kwak::k']) {
      testWidgets('친구 카드가 그려진다: $avatar', (t) async {
        final g = player();
        late SocialService s;
        await t.runAsync(() async {
          SharedPreferences.setMockInitialValues({});
          final server = FakeBackend()..sender = 'me';
          s = SocialService(
            backend: server,
            prefs: await SharedPreferences.getInstance(),
            uid: () => 'me',
          );
          await s.ensureProfile(g);
          server.profiles['u2'] = {
            'name': '하늘정원',
            'code': 'ABCDEFGH',
            'level': 14,
            'avatar': avatar,
          };
          server.links['me'] = {'u2': null};
          await s.refresh(g, force: true);
        });
        expect(s.friends.length, 1);
        await open(t, (c) => showFriendsSheet(c, s, g));
        expect(t.takeException(), isNull);
        expect(kind('_FriendGarden'), findsOneWidget);
        expect(
          t.widgetList<RingOver>(find.byType(RingOver)).map((r) => r.ring),
          avatarRing(avatar) == null ? isEmpty : [avatarRing(avatar)],
        );
        await end(t);
      });
    }
  });

  group('이벤트 퀘스트', () {
    GameState eventPlayer(int step) {
      EventPass.debugEvent = EventPass.byId('onsen')!;
      addTearDown(() => EventPass.debugEvent = null);
      final g = player();
      expect(g.currentEvent?.id, 'onsen');
      g.eventStep = step;
      g.eventStorySeen.add('onsen:0');
      return g;
    }

    Future<void> sheet(WidgetTester t, GameState g) => open(
      t,
      (c) => showEventSheet(
        c,
        BillingService(),
        g,
        watchAd: (_) async => true,
        tab: 0,
      ),
    );

    testWidgets('오늘 칸을 올렸으면 광고 보기 버튼이 없다', (t) async {
      final watch = find.descendant(
        of: kind('_Quests'),
        matching: find.byType(FilledButton),
      );
      final g = eventPlayer(3);
      await sheet(t, g);
      expect(watch, findsOneWidget);
      await end(t);
      final up = eventPlayer(2);
      for (final k in [QuestKind.spark, QuestKind.merge, QuestKind.visit]) {
        for (var i = 0; i < EventPass.target[k]!; i++) {
          up.debugQuest(k);
        }
      }
      expect(up.eventSteppedToday, isTrue);
      await sheet(t, up);
      expect(watch, findsNothing);
      // 할 수 없는 퀘스트 줄도 남기지 않는다 (D-476)
      expect(says('이벤트 광고'), findsNothing);
      expect(says('0 / 1'), findsNothing);
      expect(says('30번 합치기'), findsWidgets);
      await end(t);
      // 퀘스트가 바뀌기 전에 오늘 칸을 올린 사람: 체크가 둘뿐이어도 못 하는 줄이 없다
      final old = eventPlayer(2);
      for (var i = 0; i < EventPass.target[QuestKind.merge]!; i++) {
        old.debugQuest(QuestKind.merge);
      }
      old.eventDay = old.questDay;
      expect(old.eventSteppedToday, isTrue);
      await sheet(t, old);
      expect(says('0 / 5'), findsNothing);
      expect(says('이벤트 광고'), findsNothing);
      await end(t);
    });

    testWidgets('20칸을 다 채우면 퀘스트 줄이 없다', (t) async {
      final g = eventPlayer(EventPass.steps);
      await sheet(t, g);
      expect(says('20칸을 다 채웠어요'), findsWidgets);
      expect(says('0 / 30'), findsNothing);
      await end(t);
    });

    testWidgets('하루 한 칸: 도장 창에서 바로 받는다 (D-465)', (t) async {
      final g = eventPlayer(4);
      g.eventStorySeen.addAll(['onsen:notice', 'onsen:g', 'onsen:sheet']);
      await init(t);
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: HomeScreen(
            key: UniqueKey(),
            game: g,
            ads: AdsService(isAdFree: () => true),
            billing: BillingService(),
            openSettings: (_) {},
          ),
        ),
      );
      await pumps(t, 4);
      for (final k in QuestKind.values) {
        for (var i = 0; i < EventPass.target[k]!; i++) {
          g.debugQuest(k);
        }
      }
      await pumps(t, 24);
      expect(g.eventStep, 5);
      expect(says(tr('event.dayTitle', {'n': 5})), findsWidgets);
      expect(says(tr('event.passLocked')), findsWidgets);
      expect(g.eventClaimedFree, isEmpty);
      await t.tap(says(tr('trip.take')).last);
      await pumps(t, 2);
      expect(g.eventClaimedFree, {0, 1, 2, 3, 4});
      expect(g.eventClaimable, 0);
      await end(t);
    });

    testWidgets('패스를 산 직후: 창 → 카드 뒤집기 → 지나온 칸 모두 받기 (D-465)', (t) async {
      final g = eventPlayer(4);
      await init(t);
      late BuildContext ctx;
      await t.pumpWidget(
        MaterialApp(
          theme: buildTheme(),
          home: Builder(
            builder: (c) {
              ctx = c;
              return const Scaffold();
            },
          ),
        ),
      );
      g.grantEventPass();
      final done = showEventPassOpened(ctx, g, g.currentEvent!);
      await pumps(t, 5);
      expect(says(tr('pass.opened')), findsWidgets);
      await t.tap(says(tr('trip.take')).last);
      await pumps(t, 12);
      expect(says(tr('card.flip')), findsWidgets);
      await t.tapAt(const Offset(180, 330));
      await pumps(t, 24);
      expect(g.eventClaimedPrem, isEmpty);
      await t.tap(says(tr('trip.take')).last);
      await pumps(t, 2);
      await done;
      expect(g.eventClaimedPrem, {0, 1, 2, 3});
      await end(t);
    });
  });

  test('새해 선물: 1월 1일 ~ 7일에 한 번만 (D-466)', () {
    var t = DateTime(2026, 12, 31, 23, 59);
    final g = GameState(random: Random(5), clock: () => t)..setTutorial(99);
    final gems = g.gems, energy = g.energy;
    expect(g.claimNewYear(), isFalse);
    t = DateTime(2027, 1, 1);
    expect(g.newYearDue, isTrue);
    expect(g.claimNewYear(), isTrue);
    expect(g.claimNewYear(), isFalse);
    expect(g.gems - gems, GameState.newYearGift.gems);
    expect(g.energy - energy, GameState.newYearGift.energy);
    // 저장했다 불러와도 다시 주지 않는다
    final h = GameState(random: Random(5), clock: () => t)
      ..loadJson(g.toJson());
    expect(h.newYearDue, isFalse);
    final k = GameState(random: Random(5), clock: () => DateTime(2027, 1, 8));
    expect(k.newYearDue, isFalse);
  });

  testWidgets('사진첩: 가진 등급만 고를 수 있다', (t) async {
    final g = player();
    PhotoCard card(int grade) => PhotoCard(
      'bori',
      '',
      Garden.areas[grade].id,
      CardGrade.values[grade],
      CardEffect.values.first,
    );
    g.cards[card(0).key] = 1;
    await open(t, (c) => showCardAlbum(c, g));
    expect(find.byType(ChoiceChip), findsOneWidget);
    await end(t);
    g.cards[card(1).key] = 1;
    await open(t, (c) => showCardAlbum(c, g));
    expect(find.byType(ChoiceChip), findsNWidgets(3));
    await end(t);
  });
}
