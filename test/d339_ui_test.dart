import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/event_ui.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:mint_and_friends/ui/levelup_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Ads extends AdsService {
  _Ads() : super(isAdFree: () => false);
  int shown = 0;
  @override
  Future<void> maybeShowInterstitial() async => shown++;
}

/// D-339: 이야기 앞 광고 · 겹치는 창 · 모두 받기 · 남의 이름.
void main() {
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

  Future<_Ads> boot(WidgetTester t, GameState g) async {
    await init(t);
    final ads = _Ads();
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: HomeScreen(
          game: g,
          ads: ads,
          billing: BillingService(),
          openSettings: (_) {},
        ),
      ),
    );
    await t.pump(const Duration(milliseconds: 300));
    return ads;
  }

  /// 장식 보여 주기는 진짜 시계로 잰다.
  Future<void> live(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 200; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  GameState make({required int days, required int decor}) {
    final g = GameState(random: Random(3))
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..stars = 900;
    g.tick(0.1);
    for (var i = 0; i < decor; i++) {
      g.placeDecor(i);
    }
    g.stats[Stat.daysPlayed] = days;
    return g;
  }

  testWidgets('전면 광고: 새 친구 · 이야기가 이어지면 장면보다 먼저, 평범한 장식에도 한 번 (D-386)', (
    t,
  ) async {
    // 첫 정원을 꾸미는 동안에는 전면 광고가 없어 한 번 끝낸 저장으로 (D-390)
    final g = make(days: 2, decor: 1)..areaBest = 1;
    final ads = await boot(t, g);
    expect(g.placeDecor(1), isTrue); // 두 번째 장식: 세이지를 만난다
    expect(g.friends, contains('dubu'));
    await live(t, 2000);
    expect(ads.shown, 1);
    await live(t, 3000);
    expect(ads.shown, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));

    final g2 = make(days: 2, decor: 3)
      ..areaBest = 1
      ..eventStorySeen.add('scrap');
    final ads2 = await boot(t, g2);
    expect(g2.placeDecor(3), isTrue);
    await live(t, 4000);
    expect(ads2.shown, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('전면 광고: 이튿날이라도 첫 정원을 꾸미는 동안에는 없다 (D-390)', (t) async {
    final g = make(days: 2, decor: 3)..eventStorySeen.add('scrap');
    final ads = await boot(t, g);
    expect(g.placeDecor(3), isTrue);
    await live(t, 4000);
    expect(ads.shown, 0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('전면 광고: 설치한 날에는 없다', (t) async {
    final g = make(days: 1, decor: 3)
      ..areaBest = 1
      ..eventStorySeen.add('scrap');
    final ads = await boot(t, g);
    expect(g.placeDecor(3), isTrue);
    await live(t, 4000);
    expect(ads.shown, 0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('구역 완성과 레벨업이 같이 와도 창은 하나씩', (t) async {
    final g = make(days: 2, decor: 7)..landmarks[0] = 1;
    await boot(t, g);
    g.xp = g.xpToNext - 1;
    final lv = g.level;
    expect(g.placeDecor(7), isTrue);
    expect(g.areaFull, isTrue);
    expect(g.level, greaterThan(lv));
    await live(t, 1400);
    expect(find.byType(LevelUpStage), findsNothing, reason: '장식을 보는 동안');
    await live(t, 1600);
    expect(find.byType(LevelUpStage), findsNothing, reason: '완성 창이 먼저');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  });

  testWidgets('이벤트 모두 받기: 배지 · 마지막 보상도 그림으로 보여 준다', (t) async {
    await init(t);
    final now = DateTime(2027, 1, 3, 10);
    final g = GameState(random: Random(1), clock: () => now)
      ..setTutorial(99)
      ..level = 12
      ..currentArea = 1;
    expect(g.currentEvent, isNotNull);
    g.eventStep = 20;
    // 재화 칸은 미리 받고, 배지 · 마지막 보상만 남긴다
    var left = 0;
    for (var i = 0; i < 20; i++) {
      final k = EventPass.free[i].kind;
      if (k == RewardKind.badge || k == RewardKind.finale) {
        left++;
      } else {
        g.claimEventStep(i, premium: false);
      }
    }
    expect(left, greaterThan(0));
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
    claimAllEvent(ctx, g);
    await t.pump();
    // 상자가 열리고 다 튀어나올 때까지 (D-467)
    await t.pump(const Duration(seconds: 4));
    expect(t.takeException(), isNull);
    expect(g.eventClaimable, 0);
    expect(
      find.byWidgetPredicate(
        (w) => w is ArtImage && w.ref.path == g.currentEvent!.badge,
      ),
      findsWidgets,
    );
    await t.pump(const Duration(seconds: 5));
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  test('남이 지은 이름: 아이콘 문법 · 큰 구역 번호 · 운영팀 흉내', () {
    expect(cleanName('[[friend:x]]'), 'friend:x');
    final p = SocialProfile.fromMap('u', {
      'name': '[[item:a:1]]',
      'area': 99999,
    });
    expect(p.name.contains('['), isFalse);
    expect(p.area, SocialProfile.areaMax);
    Mail m(MailKind k) => Mail(
      id: 'x',
      kind: k,
      from: 'team',
      titleKey: 'social.mail.gift',
      reward: const Reward(),
      at: DateTime(2026),
    );
    expect(mailFrom(m(MailKind.social)), 'team');
    // 이미 저장된 이름이 이상해도 화면이 깨지지 않는다
    for (final bad in ['friend:zzz', 'item:zzz:1', 'item', 'decor:zzz']) {
      expect(() => IconText.resolve(bad), returnsNormally, reason: bad);
    }
  });
}
