// D-404: 재단장 창 흐름. 광고를 못 보면 아무것도 바뀌지 않고, 창에 적힌 씨앗을 그대로 준다.
import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/services.dart';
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
import 'package:shared_preferences/shared_preferences.dart';

class _Ads extends AdsService {
  _Ads() : super(isAdFree: () => false);
  Completer<bool>? reward;
  int asked = 0;
  @override
  bool get rewardedReady => true;
  @override
  Future<bool> showRewarded({VoidCallback? onClosed}) {
    asked++;
    return (reward = Completer<bool>()).future;
  }
}

void main() {
  final now = DateTime(2026, 11, 5, 12); // 이달 이벤트가 없는 때

  GameState game() {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 24
      ..renewCount = 2
      ..boostTrialOffered = true
      ..lifetimeCoins = Renewal.coinsForSeeds(900);
    g.coins = g.lifetimeCoins / 2;
    g.upgrades[UpgradeType.basketTier] = 14;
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
    g.currentArea = g.areaBest = g.renewNeedArea;
    g.renewNoted = g.renewCount;
    g.trips = [
      Trip(
        friend: 'dubu',
        look: '',
        dest: 'yard',
        cost: 1000,
        start: now.subtract(Trips.length * 0.75),
        reward: const TripReward(stars: 9),
      ),
    ];
    return g;
  }

  Finder says(String s) => find.byWidgetPredicate(
    (w) =>
        w is RichText &&
        w.text.toPlainText().replaceAll('\u2060', '').contains(s),
  );

  Future<void> pumps(WidgetTester t, [int n = 8]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<(_Ads, VoidCallback)> home(WidgetTester t, GameState g) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
      await (FontLoader(
        'Jua',
      )..addFont(rootBundle.load('assets/fonts/Jua.ttf'))).load();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final ads = _Ads();
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          key: UniqueKey(),
          game: g,
          ads: ads,
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    await pumps(t, 4);
    final s = t.state(find.byType(HomeScreen)) as HomeDebug;
    return (ads, s.debugDialogs()['renewConfirm']!);
  }

  /// 확인 창의 광고 버튼 → 마지막 확인의 '재단장하기'. 마지막 창에 적힌 씨앗 수를 돌려준다.
  Future<int> pickAd(WidgetTester t, GameState g, VoidCallback open) async {
    final want = g.renewSeedsWith(ad: true);
    open();
    await pumps(t);
    expect(says(tr('renew.ask')), findsWidgets);
    await t.tap(says('+$want').hitTestable().first);
    await pumps(t);
    expect(says(tr('renew.sureTitle')), findsWidgets);
    expect(says('+$want'), findsWidgets);
    await t.tap(says(tr('renew.do')).hitTestable().last);
    await pumps(t);
    return want;
  }

  Future<void> end(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  }

  testWidgets('여행 중인 친구가 들고 오는 에너지를 확인 창에 적는다', (t) async {
    final g = game();
    final (_, open) = await home(t, g);
    open();
    await pumps(t);
    expect(g.tripRenewEnergyTotal, 30);
    expect(says('친구 1명이 들고 와요'), findsWidgets);
    expect(says('+30'), findsWidgets);
    await end(t);
  });

  testWidgets('작은 화면 · 여덟 언어에서도 확인 창이 넘치지 않는다', (t) async {
    final g = game()..renewCount = 4;
    g.trips = [
      for (final f in ['bori', 'dubu', 'kwak'])
        Trip(
          friend: f,
          look: '',
          dest: 'yard',
          cost: 1000,
          start: now.subtract(Trips.length * 0.9),
          reward: const TripReward(stars: 9),
        ),
    ];
    g.currentArea = g.areaBest = g.renewNeedArea;
    final (_, open) = await home(t, g);
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    for (final lang in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
      await t.runAsync(() => L10n.instance.setLanguage(lang));
      open();
      await pumps(t);
      expect(t.takeException(), isNull, reason: lang);
      expect(says('+${3 * 36}'), findsWidgets, reason: lang);
      Navigator.of(t.element(find.byType(HomeScreen))).pop();
      await pumps(t);
    }
    await end(t);
  });

  testWidgets('광고가 안 나오거나 그만두면 재단장하지 않고, 잃는 것도 없다', (t) async {
    final g = game();
    final (ads, open) = await home(t, g);
    expect(g.canRenew, isTrue);

    String snap() => jsonEncode(g.toJson());
    final a = snap();
    await pickAd(t, g, open);
    expect(ads.asked, 1);
    // 광고를 기다리는 동안 또 눌러도 창이 겹치지 않는다
    open();
    await pumps(t);
    expect(says(tr('renew.ask')), findsNothing);
    ads.reward!.complete(false);
    await pumps(t);
    expect(g.renewCount, 2);
    expect(snap(), a);
    // 다시 누르면 처음부터 다시 묻는다
    open();
    await pumps(t);
    expect(says(tr('renew.ask')), findsWidgets);
    await end(t);
  });

  testWidgets('광고를 보는 사이 남은 코인이 줄어도 창에 적힌 씨앗을 준다', (t) async {
    final g = game();
    final (ads, open) = await home(t, g);
    expect(g.renewSavingsSeeds, greaterThan(0));
    final shown = await pickAd(t, g, open);
    g.coins = 0; // 자동 강화가 썼다
    ads.reward!.complete(true);
    await pumps(t, 12);
    expect(g.renewCount, 3);
    expect(g.lastRenewGift!.seeds, shown);
    expect(g.seedsTotal, shown);
    // 파티 창은 그림을 풀고 나서 뜬다
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 600)),
    );
    await pumps(t, 20);
    expect(says('+$shown'), findsWidgets);
    expect(says('+${Renewal.giftEnergy + 30}'), findsWidgets);
    await end(t);
  });
}
