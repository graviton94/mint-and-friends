// D-404 (일반 유저): 앱을 열 때 뜨는 창은 한 줄로, 권하는 창은 잇달아 뜨지 않게
import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/main.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/auth_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:mint_and_friends/ui/decor_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/reward_popup.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  var now = DateTime(2027, 1, 5, 9);
  setUp(() => now = DateTime(2027, 1, 5, 9));

  /// 두 번째 정원을 꾸미는 유저 (이달 이벤트 알림은 봤다).
  GameState player() {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 17
      ..coins = 500
      ..areaBest = 1
      ..currentArea = 1
      ..starterShows =
          2 // 새싹 패키지는 이미 봤다 (D-462)
      ..boostTrialOffered = true;
    g.placed = {0, 1};
    g.landmarks[0] = 1;
    g.stats[Stat.daysPlayed] = 12;
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
    g.diaryFound.add(0);
    g.markTripNotice();
    g.markGardenPassPromo();
    g.markEventNotice('onsen');
    g.eventStorySeen.addAll([
      'scrap',
      for (var i = 0; i < 13; i++) 'meet:$i',
      for (final a in Garden.areas)
        for (final n in [1, 2]) 'mid:${a.id}:$n',
    ]);
    return g;
  }

  Finder says(String s) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        w.text
            .toPlainText()
            .replaceAll('\u2060', '')
            .replaceAll('\n', ' ')
            .contains(s),
  );
  Finder kind(String s) =>
      find.byWidgetPredicate((w) => '${w.runtimeType}' == s);

  Future<void> init(WidgetTester t) async {
    for (final c in [
      'plugins.flutter.io/google_mobile_ads',
      'mint/update',
      'mint/update/progress',
    ]) {
      t.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        MethodChannel(c),
        (_) async => null,
      );
    }
    SharedPreferences.setMockInitialValues({
      'tutorial_v1': 99,
      'local_guest': true,
    });
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
  }

  Future<void> pumps(WidgetTester t, double seconds) async {
    for (var i = 0; i < seconds * 5; i++) {
      // 그림은 진짜 시간에 읽힌다
      if (i % 5 == 0) {
        await t.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 12)),
        );
      }
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  Future<void> home(WidgetTester t, GameState g) => t.pumpWidget(
    MaterialApp(
      theme: buildTheme(),
      home: HomeScreen(
        key: UniqueKey(),
        game: g,
        ads: AdsService(isAdFree: () => false),
        billing: BillingService(),
        openSettings: (_) {},
      ),
    ),
  );

  bool homeFree(WidgetTester t) =>
      ModalRoute.of(t.element(find.byType(HomeScreen)))!.isCurrent;

  /// 맨 위 창을 닫는다.
  Future<void> close(WidgetTester t) async {
    Navigator.of(t.element(find.byType(HomeScreen))).pop();
    await pumps(t, 1);
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  }

  testWidgets('여는 창: 출석 선물 다음에 하나만, 나머지는 다음에 열 때', (t) async {
    await init(t);
    final g = player();
    g.eventStorySeen.remove('onsen:notice'); // 새 달 이벤트 알림
    g.placed = {0, 1, 2, 3, 4};
    g.eventStorySeen.remove('mid:pond:1'); // 놓친 이야기
    g.boostTrialOffered = false; // 부스트 맛보기
    g.starterShows = 1; // 곧 끝나는 패키지
    g.starterOfferUntil = now.add(const Duration(hours: 5));
    expect(g.offerEndingDue, 'starter:last');
    expect(g.midDue, isNotNull);
    await home(t, g);
    await pumps(t, 2);
    expect(kind('_CheckInWindow'), findsOneWidget);
    expect(g.checkInReady, isTrue);
    await t.tap(says(tr('checkIn.claim')).hitTestable().first);
    await pumps(t, 1);
    expect(g.checkInReady, isFalse);
    // 받은 선물을 보여 주는 동안에는 다음 창이 겹쳐 뜨지 않는다
    expect(RewardPopup.showing, isTrue);
    expect(homeFree(t), isTrue);
    for (var i = 0; i < 30 && homeFree(t); i++) {
      await pumps(t, 0.2);
      if (!homeFree(t)) expect(RewardPopup.showing, isFalse);
    }
    expect(homeFree(t), isFalse, reason: '이벤트 알림');
    expect(g.eventStorySeen, contains('onsen:notice'));
    await close(t);
    await pumps(t, 60);
    expect(homeFree(t), isTrue, reason: '더 뜨지 않는다');
    expect(g.offerEndingDue, 'starter:last', reason: '보여 줬다고 치지 않는다');
    expect(g.midDue, isNotNull);
    expect(g.boostTrialDue, isTrue);
    await t.pumpWidget(const SizedBox());

    // 저녁에 다시 열면: 곧 끝나는 것부터 하나
    now = now.add(const Duration(hours: 2));
    await home(t, g);
    await pumps(t, 3);
    expect(homeFree(t), isFalse);
    expect(g.offerEndingDue, isNull);
    await close(t);
    await pumps(t, 30);
    expect(homeFree(t), isTrue);
    expect(g.midDue, isNotNull);
    await t.pumpWidget(const SizedBox());

    // 그다음에는 놓친 이야기
    await home(t, g);
    await pumps(t, 3);
    expect(kind('_TalkView'), findsOneWidget);
    await end(t);
  });

  testWidgets('쉬는 동안 창이 곧 뜨면 홈 화면의 창은 기다린다', (t) async {
    await init(t);
    HomeScreen.welcomePending = true;
    addTearDown(() => HomeScreen.welcomePending = false);
    await home(t, player());
    await pumps(t, 4);
    expect(kind('_CheckInWindow'), findsNothing);
    HomeScreen.welcomePending = false;
    await pumps(t, 2);
    expect(kind('_CheckInWindow'), findsOneWidget);
    await end(t);
  });

  testWidgets('별이 모였어요: 여는 창을 본 뒤에는 정원을 먼저 보고', (t) async {
    await init(t);
    // 이벤트 정원을 꾸미는 동안은 본 정원 장식을 권하지 않으니 (D-472) 다 꾸민 사람으로
    final g = player()
      ..eventGardens['onsen'] = {for (var i = 0; i < 8; i++) i}
      ..eventStorySeen.addAll(['onsen:1a', 'onsen:1', 'onsen:2'])
      ..stars = 900;
    await home(t, g);
    await pumps(t, 2);
    expect(kind('_CheckInWindow'), findsOneWidget);
    await close(t);
    for (var i = 0; i < 12; i++) {
      g.showCoinsHome(0);
      g.coins += 1;
      g.setTutorial(99);
      await pumps(t, 1);
    }
    expect(find.byType(DecorStage), findsNothing);
    await t.runAsync(() => Future<void>.delayed(const Duration(seconds: 1)));
    await pumps(t, 14);
    expect(find.byType(DecorStage), findsOneWidget);
    await end(t);
  });

  testWidgets('권하는 창은 하나 보고 3분 뒤에 다음 것', (t) async {
    await init(t);
    final g = player()..claimCheckIn();
    await home(t, g);
    await pumps(t, 3);
    expect(homeFree(t), isTrue);
    final seen = <String>[];
    final at = t.element(find.byType(HomeScreen));
    Future<bool> Function() show(String id) => () async {
      seen.add(id);
      await showDialog<void>(
        context: at,
        builder: (_) => Center(child: Text(id)),
      );
      return true;
    };
    HomeScreen.ask!('none', () async => false); // 띄울 것이 없으면 바로 다음 것
    HomeScreen.ask!('a', show('a'));
    HomeScreen.ask!('b', show('b'));
    HomeScreen.ask!('b', show('b')); // 같은 것은 하나만
    await pumps(t, 8);
    expect(seen, ['a']);
    await pumps(t, 200);
    expect(seen, ['a'], reason: '열려 있는 동안에는 시간이 가지 않는다');
    await close(t);
    await pumps(t, 170);
    expect(seen, ['a']);
    await pumps(t, 18);
    expect(seen, ['a', 'b']);
    await close(t);
    await pumps(t, 200);
    expect(seen, ['a', 'b']);
    await end(t);
    expect(HomeScreen.ask, isNull);
  });

  testWidgets('하루 한 번 오는 유저: 소식은 출석 선물 뒤에도, 파는 창은 아니다', (t) async {
    await init(t);
    now = DateTime(2027, 1, 31, 9);
    for (final last in [true, false]) {
      final g = player();
      g.gardenPassPromos = 0;
      g.gardenPassPromoAt = null;
      g.bigNoticeDay = '';
      if (!last) g.eventStorySeen.add('onsen:last');
      expect(g.eventLastDayDue, last);
      await home(t, g);
      await pumps(t, 2);
      expect(kind('_CheckInWindow'), findsOneWidget);
      await close(t);
      await pumps(t, 5);
      expect(homeFree(t), !last);
      expect(g.eventLastDayDue, isFalse);
      expect(g.gardenPassPromos, 0);
      await t.pumpWidget(const SizedBox());
    }
    await end(t);
  });

  testWidgets('단계 묶음: 못 보고 앱을 껐으면 다음에 열 때 한 번', (t) async {
    await init(t);
    final g = player()..claimCheckIn();
    g.milestoneKey = 'area:1';
    g.milestoneUntil = now.add(const Duration(hours: 20));
    expect(g.milestoneNew, isTrue);
    await home(t, g);
    await pumps(t, 3);
    expect(homeFree(t), isFalse);
    expect(says(tr('msOffer.title')), findsWidgets);
    expect(g.milestoneNew, isFalse);
    await close(t);
    await t.pumpWidget(const SizedBox());
    await home(t, g);
    await pumps(t, 30);
    expect(homeFree(t), isTrue);
    await end(t);
  });

  testWidgets('작은 보상 창은 저절로 닫히고, 큰 축하는 누를 때까지', (t) async {
    await init(t);
    await home(t, player()..claimCheckIn());
    await pumps(t, 2);
    final at = t.element(find.byType(HomeScreen));
    RewardPopup.show(at, const Reward(gems: 5));
    await pumps(t, 1);
    expect(RewardPopup.showing, isTrue);
    // 저절로 닫히고, 다이아가 칸으로 날아갈 때까지 (D-467)
    await pumps(t, 4);
    expect(RewardPopup.showing, isFalse);
    RewardPopup.showBig(at, const Reward(gems: 5), title: 'big');
    await pumps(t, 6);
    expect(RewardPopup.showing, isTrue);
    await end(t);
  });

  test('곧 끝나는 묶음: 몇 분 안 남았으면 알리지 않는다', () {
    final g = player();
    g.milestoneKey = 'lv:20';
    g.milestoneUntil = now.add(const Duration(minutes: 40));
    expect(g.offerEndingDue, 'ms:last:lv:20');
    now = now.add(const Duration(minutes: 35));
    expect(g.milestoneActive, isTrue);
    expect(g.offerEndingDue, isNull);
  });

  for (final (min, window) in [(20, false), (45, true)]) {
    testWidgets('$min분 쉬고 오면 ${window ? '창' : '창 없이 알림 한 줄'}, 코인은 그대로', (
      t,
    ) async {
      await init(t);
      final prefs = await SharedPreferences.getInstance();
      final g = player()..claimCheckIn();
      g.board[0] = Item(900, Chain.flower, 6);
      g.lastSeen = now;
      now = now.add(Duration(minutes: min));
      final was = g.coins;
      final auth = AuthService()..ready = true;
      await auth.signInGuest();
      // 지표용 15초 시계는 앱이 꺼질 때까지 돈다: 시험 끝에 멈춘다
      final clocks = <Timer>[];
      await runZoned(
        () => t.pumpWidget(
          GameApp(
            game: g,
            ads: AdsService(isAdFree: () => false),
            billing: BillingService(),
            auth: auth,
            save: SaveService(prefs),
          ),
        ),
        zoneSpecification: ZoneSpecification(
          createPeriodicTimer: (self, parent, zone, d, f) {
            final timer = parent.createPeriodicTimer(zone, d, f);
            if (d == const Duration(seconds: 15)) clocks.add(timer);
            return timer;
          },
        ),
      );
      // 첫 화면이 잔잔해지기를 진짜 시계로 기다린다 (calmFrames): 느린 컴퓨터에서도 나올 때까지
      final line = says('$min분 동안 모았어요');
      for (var i = 0; i < 200; i++) {
        await t.pump(const Duration(milliseconds: 50));
        if (window ? !homeFree(t) : line.evaluate().isNotEmpty) break;
      }
      expect(g.coins, greaterThan(was));
      expect(line, window ? findsNothing : findsOneWidget);
      expect(homeFree(t), !window);
      expect(HomeScreen.welcomePending, isFalse);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 60));
      for (final timer in clocks) {
        timer.cancel();
      }
    });
  }
}
