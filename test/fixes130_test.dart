import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/ui/renew_guide_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/bundle_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/prose_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 1.3.0 잔손질: 다시 놓는 길 값 · 돌아온 날 선물 · 재단장 뒤 강화 · 값 표 자리 · 광고 소리 · 낱말.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  var now = DateTime(2026, 12, 1, 12);
  setUp(() {
    now = DateTime(2026, 12, 1, 12);
    Garden.ready = (_) => true;
    EventPass.debugEvent = null;
    GameState.clockTrusted = null;
  });
  tearDown(() => GameState.clockTrusted = null);

  GameState make() => GameState(random: Random(5), clock: () => now)
    ..tutorial = 99
    ..level = 40;

  group('길 값', () {
    test('앞 회차에 놓아 본 길은 장식처럼 절반, 처음 놓는 길은 제값', () {
      final g = make()..currentArea = 3;
      final full = g.pathStars;
      expect(full, (Garden.decorCost(4, 0) * Tuning.pathScale).round());
      g.renewCount = 2;
      g.areaBest = 4;
      expect(g.revisitArea, isTrue);
      expect(g.pathStars, (full * Renewal.revisitDecorCost).round());
      // 지난번에 닿은 마지막 정원에서 나가는 길은 처음이다
      g.currentArea = 4;
      expect(g.pathStars, (Garden.decorCost(5, 0) * Tuning.pathScale).round());
    });

    test('놓을 때도 보인 값만큼만 쓴다', () {
      final g = make()
        ..currentArea = 3
        ..renewCount = 2
        ..areaBest = 5
        ..placed = {0, 1, 2, 3, 4, 5, 6, 7}
        ..landmarks[3] = 1;
      g.stars = g.pathStars;
      expect(g.canBuildPath, isTrue);
      g.buildPath();
      expect(g.currentArea, 4);
      expect(g.stars, 0);
    });
  });

  group('돌아온 날', () {
    /// [days] 일 뒤에 다시 켠다.
    GameState back(int days, {bool reload = true}) {
      final a = make()
        ..currentArea = 2
        ..areaBest = 2
        ..placed = {0};
      a.tick(0.1);
      final json = a.encode();
      now = now.add(Duration(days: days));
      return reload ? (make()..load(json)) : a;
    }

    test('사흘부터 한 번: 에너지와 지금 정원 장식 반 개 값의 별', () {
      final g = back(3);
      final e = g.energy, s = g.stars;
      final gift = g.takeBackGift()!;
      final avg =
          [for (var i = 0; i < 8; i++) g.decorCost(i)].reduce((a, b) => a + b) /
          8;
      expect(gift.stars, (avg * BackGift.starShare).round());
      expect(gift.stars, greaterThan(BackGift.starMin));
      expect(g.energy, e + BackGift.energyGift);
      expect(g.stars, s + gift.stars);
      expect(g.takeBackGift(), isNull);
      // 저장했다 켜도, 그날 다시 켜도 또 주지 않는다
      final h = make()..load(g.encode());
      expect(h.takeBackGift(), isNull);
      now = now.add(const Duration(hours: 9));
      expect(h.takeBackGift(), isNull);
    });

    test('앱을 켜 둔 채 사흘이 지나도 같다, 이틀은 아니다', () {
      expect(back(3, reload: false).takeBackGift(), isNotNull);
      expect(back(2).takeBackGift(), isNull);
      expect(back(1).takeBackGift(), isNull);
      expect(make().takeBackGift(), isNull); // 처음 켠 날
    });

    test('서버 시각을 못 받은 날은 주지 않고, 나중에 몰아 주지도 않는다', () {
      var trusted = false;
      GameState.clockTrusted = () => trusted;
      final g = back(10);
      expect(g.takeBackGift(), isNull);
      trusted = true;
      expect(g.takeBackGift(), isNull);
    });

    test('시계를 앞으로 돌렸다 되돌려도 하루에 한 번', () {
      final g = back(5);
      expect(g.takeBackGift(), isNotNull);
      now = now.subtract(const Duration(days: 5));
      expect(g.takeBackGift(), isNull);
      now = now.add(const Duration(days: 5));
      expect(g.takeBackGift(), isNull);
    });

    test('인사는 가장 친한 친구가, 같으면 먼저 온 친구가 한다', () {
      final g = back(4);
      g.friends.addAll(['dubu', 'kwak', 'nabi']);
      g.friendLevels.addAll({'bori': 3, 'dubu': 9, 'kwak': 12, 'nabi': 12});
      expect(g.takeBackGift()!.friend, 'kwak');
      expect(back(4).takeBackGift()!.friend, 'bori');
    });

    test('첫 정원이어도 별 ${BackGift.starMin}개는 준다', () {
      final a = make()
        ..level = 3
        ..placed = {0};
      a.tick(0.1);
      now = now.add(const Duration(days: 3));
      expect(a.takeBackGift()!.stars, greaterThanOrEqualTo(BackGift.starMin));
    });

    test('친구 말: 여섯 언어 모두 짧은 두 문장, 말풍선에서 한 줄씩', () async {
      SharedPreferences.setMockInitialValues({});
      await L10n.instance.init(deviceLanguage: 'ko');
      await _fonts();
      // 폭 360 에서 말풍선 안쪽 224, 글자 16.5 (WelcomeBackStage)
      const width = 224.0, size = 16.5;
      final bad = <String>[];
      for (final lang in L10n.supported.keys) {
        await L10n.instance.setLanguage(lang);
        expect(tr('back.title'), isNot('back.title'), reason: lang);
        for (final f in Friends.all) {
          final key = 'back.${f.id}';
          final said = tr(key);
          expect(said, isNot(key), reason: '$lang $key');
          final lines = proseLayout(
            said,
            appFontStyle(const TextStyle(fontSize: size)),
            width,
            TextScaler.noScaling,
          ).split('\n');
          if (lines.length != 2)
            bad.add('$lang ${f.id} ${lines.length}줄 $lines');
        }
      }
      await L10n.instance.setLanguage('ko');
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  });

  test('정원 패스 혜택: 바로 느끼는 것부터, 하루 부탁 수는 마지막', () {
    expect(
      [for (final (icon, _) in passPerks) icon],
      ['no_ads', 'diamond', 'energy', 'storage', 'lamp', 'xp', 'star'],
    );
  });

  test('비슷한 말: 보관 칸 · 황금 씨앗은 어디서나 같은 이름으로', () {
    for (final lang in L10n.supported.keys) {
      final t = L10n.parse(File('assets/i18n/$lang.json').readAsStringSync());
      bool has(String key, String word) =>
          t[key]!.toLowerCase().contains(word.toLowerCase());
      expect(has('pass.vault', t['vault.title']!), isTrue, reason: lang);
      for (final key in ['renew.readyShort', 'renew.savings', 'why.seeds']) {
        expect(has(key, t['renew.seeds']!), isTrue, reason: '$lang $key');
      }
    }
  });

  group('재단장 뒤 강화', () {
    const t = UpgradeType.flowerPower;

    /// 꽃 강화를 35단계까지 올린 뒤 재단장한 저장.
    GameState renewed() {
      final g = make()
        ..level = 60
        ..currentArea = 3
        ..areaBest = 3;
      g.upgrades[t] = 35;
      g.upgrades[UpgradeType.basketTier] = Renewal.needBasketTier;
      g.lifetimeCoins =
          Renewal.coinsForSeeds(g.seedsClaimed + g.renewMinSeeds) * 1.01;
      expect(g.renew(), greaterThan(0));
      return g;
    }

    test('올려 본 단계를 적어 두고, 저장했다 켜도 남는다', () {
      final g = renewed();
      expect(g.upgradeBest[t], 35);
      expect(g.reclimbLeft(t), 35 - g.lv(t));
      final h = make()..load(g.encode());
      expect(h.upgradeBest[t], 35);
      expect(h.reclimbLeft(t), 35 - h.lv(t));
      // 처음 하는 유저 · 예전 저장에는 없다
      expect(make().reclimbLeft(t), 0);
    });

    /// 꽃 강화 버튼을 [ms] 동안 꾹 누른다.
    Future<void> hold(WidgetTester tester, GameState g, int ms) async {
      await _boot(tester, g, const Size(360, 800));
      showUpgradesSheet(tester.element(find.byType(HomeScreen)), g, focus: t);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 800));
      final buy = find.byWidgetPredicate(
        (w) => _is(w, '_UpgradeBuy') && (w as dynamic).type == t,
      );
      await tester.ensureVisible(buy.first);
      await tester.pump(const Duration(milliseconds: 300));
      final hand = await tester.startGesture(
        tester.getCenter(
          find.descendant(of: buy, matching: find.byType(HoldBuyButton)).first,
        ),
      );
      for (var at = 0; at < ms; at += 20) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      await hand.up();
      await tester.pump(const Duration(milliseconds: 100));
    }

    testWidgets('꾹 누르기 말풍선은 자리를 차지하지 않고 위에 뜬다 (D-445)', (tester) async {
      Finder row(UpgradeType u) => find.byWidgetPredicate(
        (w) => _is(w, '_UpgradeBuy') && (w as dynamic).type == u,
      );
      for (final (at, coins) in [(t, 1e4), (UpgradeType.basketTier, 1e12)]) {
        final g = make()..coins = coins;
        if (at == t) g.upgrades[UpgradeType.basketTier] = 30;
        await _boot(tester, g, const Size(360, 800));
        showUpgradesSheet(tester.element(find.byType(HomeScreen)), g);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 800));
        final bubble = find.text(tr('upgrade.holdTip'));
        expect(bubble, findsOneWidget);
        Rect card() => tester.getRect(
          find.ancestor(of: row(at), matching: find.byType(Card)).first,
        );
        final button = tester.getRect(row(at)), was = card();
        final tip = tester.getRect(bubble);
        expect(tip.overlaps(button), isFalse, reason: '$at');
        expect(tip.left, greaterThan(was.left));
        expect(tip.right, lessThanOrEqualTo(button.right));
        expect(tip.top, greaterThan(was.top - 8), reason: '창에 잘리지 않게');
        g.markTip('holdBuy');
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text(tr('upgrade.holdTip')), findsNothing);
        expect(card(), was, reason: '말풍선이 있든 없든 같은 높이');
        expect(tester.getRect(row(at)), button);
        await _done(tester);
      }
    });

    testWidgets('꾹 누르기 한 번으로 지난번 단계까지, 그 뒤엔 보너스에서 멈춘다', (tester) async {
      final g = renewed();
      g.coins = 1e30;
      await hold(tester, g, 3600);
      expect(g.lv(t), 40);
      await _done(tester);
    });

    testWidgets('처음 올리는 동안은 전처럼 열 단계 보너스에서 멈춘다', (tester) async {
      final g = make()..level = 60;
      g.coins = 1e30;
      await hold(tester, g, 3600);
      expect(g.lv(t), 10);
      await _done(tester);
    });
  });

  testWidgets('장식 값 표는 아래 두 모서리의 둥근 칸에 깔리지 않는다', (tester) async {
    Tuning.orchardOpen = Tuning.forestOpen = Tuning.cloudOpen = true;
    Tuning.bambooOpen = Tuning.candyOpen = Tuning.springOpen = true;
    addTearDown(() {
      Tuning.orchardOpen = Tuning.forestOpen = Tuning.cloudOpen = false;
      Tuning.bambooOpen = Tuning.candyOpen = Tuning.springOpen = false;
    });
    final bad = <String>[];
    for (final size in const [Size(360, 800), Size(412, 915)]) {
      for (var a = 0; a < Garden.areas.length; a++) {
        final g = make()
          ..level = 60
          ..currentArea = a
          ..areaBest = a;
        // 왼쪽 칸: 오늘 부탁 수
        g.stats[Stat.daysPlayed] = 9;
        g.stats[Stat.orders] = 200;
        g.orders.clear();
        await _boot(tester, g, size);
        final slots = find.byWidgetPredicate((w) => _is(w, '_OfferSlotHost'));
        final tags = find.byWidgetPredicate((w) => _is(w, '_CostTag'));
        final corners = [
          for (final e in slots.evaluate())
            tester.getRect(find.byWidget(e.widget)),
        ];
        expect(corners.where((r) => r.width > 40), hasLength(2), reason: '$a');
        expect(tags, findsWidgets);
        for (final e in tags.evaluate()) {
          final r = tester.getRect(find.byWidget(e.widget));
          for (final c in corners) {
            if (r.overlaps(c.inflate(-1))) {
              bad.add('${size.width.round()} 정원 $a: 값 표 $r · 칸 $c');
            }
          }
        }
        await _done(tester);
      }
    }
    expect(bad, isEmpty, reason: bad.join('\n'));
  });

  group('광고 소리', () {
    final channel = instanceManager.channel;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late List<int> loaded;
    late List<String> calls;

    Future<void> event(int id, String name, [Map<String, Object?>? more]) =>
        messenger.handlePlatformMessage(
          channel.name,
          channel.codec.encodeMethodCall(
            MethodCall('onAdEvent', {'adId': id, 'eventName': name, ...?more}),
          ),
          (_) {},
        );

    setUp(() {
      loaded = [];
      calls = [];
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c.method);
        if (c.method == 'loadRewardedAd') {
          final id = (c.arguments as Map)['adId'] as int;
          loaded.add(id);
          Timer.run(() => event(id, 'onAdLoaded'));
        }
        return null;
      });
    });
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    /// 보상 광고를 띄운 데까지.
    Future<Future<bool>> open() async {
      final got = AdsService(isAdFree: () => false).showRewarded();
      while (!calls.contains('showAdWithoutView')) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      return got;
    }

    final sound = AudioService.instance;

    test('보상 광고: 여는 순간 쉬고, 닫으면 돌아온다', () async {
      expect(sound.adOpen, isFalse);
      final got = await open();
      final id = loaded.first;
      expect(sound.adOpen, isTrue);
      await event(id, 'onAdShowedFullScreenContent');
      await event(id, 'onRewardedAdUserEarnedReward', {
        'rewardItem': RewardItem(1, 'r'),
      });
      expect(sound.adOpen, isTrue);
      await event(id, 'onAdDismissedFullScreenContent');
      expect(sound.adOpen, isFalse);
      expect(await got, isTrue);
    });

    test('못 띄운 광고도 소리를 되살린다', () async {
      final got = await open();
      expect(sound.adOpen, isTrue);
      await event(loaded.first, 'onFailedToShowFullScreenContent', {
        'error': AdError(1, 'd', 'm'),
      });
      expect(sound.adOpen, isFalse);
      expect(await got, isFalse);
    });

    test('광고 종류마다 빠짐없이 (전면 · 보상, 다른 곳에서는 띄우지 않는다)', () {
      final src = File('lib/services/ads_service.dart').readAsStringSync();
      int n(String s) => s.allMatches(src).length;
      expect(n('ad.show('), 2);
      // 여닫는 자리는 한 곳에 모았다 (D-386). 전면의 두 갈래(닫힘 · 못 띄움)는 end 하나로
      expect(n('_sound.adOpened();'), 1);
      expect(n('_sound.adClosed();'), 1);
      expect(n(' _opened();'), n('ad.show('));
      expect(n(' _closed();'), 3);
      for (final f in Directory(
        'lib',
      ).listSync(recursive: true).whereType<File>()) {
        if (!f.path.endsWith('.dart') || f.path.endsWith('ads_service.dart')) {
          continue;
        }
        expect(
          RegExp(
            r'(InterstitialAd|RewardedAd|RewardedInterstitialAd|AppOpenAd|BannerAd)\b',
          ).hasMatch(f.readAsStringSync()),
          isFalse,
          reason: f.path,
        );
      }
    });
  });

  test('재단장하면 늘어나는 여행 자리: 첫 회차는 네 번째 정원에서 이미 열려 있다', () {
    final g = GameState();
    int slots(int run, int area) {
      g.renewCount = run;
      g.areaBest = g.currentArea = area;
      return renewTripSlots(g);
    }

    expect(slots(1, 1), 0, reason: '아직 네 번째 정원 전');
    expect(slots(1, 3), 0);
    expect(slots(2, 0), 1);
    expect(slots(3, 0), 1);
    expect(slots(4, 0), 0, reason: '셋이 끝');
  });
}

bool _is(Widget w, String type) => w.runtimeType.toString() == type;

/// 홈 화면을 실제 글꼴 · 그림 이름으로 띄운다.
Future<void> _boot(WidgetTester t, GameState g, Size size) async {
  SharedPreferences.setMockInitialValues({
    'tutorial_v1': 99,
    'feature_tips_seen': [for (final f in Feature.values) f.name],
  });
  await t.runAsync(() async {
    await L10n.instance.init(deviceLanguage: 'ko');
    await Art.init();
    await _fonts();
  });
  t.view.physicalSize = size * 3;
  t.view.devicePixelRatio = 3;
  addTearDown(t.view.reset);
  await t.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: buildTheme(),
      home: HomeScreen(
        game: g,
        ads: AdsService(isAdFree: () => true),
        billing: BillingService(),
        openSettings: (_) {},
      ),
    ),
  );
  await t.pump(const Duration(milliseconds: 400));
}

/// 화면을 치우고 남은 타이머를 흘려보낸다.
Future<void> _done(WidgetTester t) async {
  await t.pumpWidget(const SizedBox());
  await t.pump(const Duration(seconds: 12));
}

Future<void> _fonts() async {
  for (final (family, file) in [
    ('Jua', 'assets/fonts/Jua.ttf'),
    ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
    ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
  ]) {
    await (FontLoader(family)..addFont(rootBundle.load(file))).load();
  }
}
