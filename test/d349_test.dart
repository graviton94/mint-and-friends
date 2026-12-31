// D-349: 큰 보상 꽃가루 · 쉬는 동안 코인 창 하나 · 옷 입히기 연출 · 이야기/밤 음악
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/audio_service.dart';
import 'package:mint_and_friends/ui/offline_ui.dart';
import 'package:mint_and_friends/ui/widgets/confetti.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:mint_and_friends/ui/widgets/offer_parts.dart';
import 'package:mint_and_friends/ui/widgets/reward_popup.dart';
import 'package:mint_and_friends/ui/widgets/wear_pop.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<BuildContext> _home(WidgetTester t) async {
  late BuildContext ctx;
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (c) {
          ctx = c;
          return const Scaffold(body: SizedBox.expand());
        },
      ),
    ),
  );
  return ctx;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await L10n.instance.init();
    await L10n.instance.setLanguage('ko');
  });

  testWidgets('큰 보상은 꽃가루가 터지고 누를 때까지 남는다', (t) async {
    final ctx = await _home(t);
    RewardPopup.showBig(
      ctx,
      const Reward(gems: 20, energy: 50),
      title: tr('checkIn.week'),
      sub: tr('checkIn.weekSub'),
    );
    await t.pump();
    // 떨어지고 들썩이는 동안은 아직, 열리는 순간 터진다 (D-467)
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ConfettiBurst), findsNothing);
    await t.pump(const Duration(milliseconds: 700));
    await t.pump();
    expect(find.byType(ConfettiBurst), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    final ok = find.byWidgetPredicate(
      (w) => w is IconText && w.text == tr('trip.take'),
    );
    expect(ok, findsOneWidget);
    await t.tap(ok);
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    await t.pump();
    expect(ok, findsNothing);
  });

  testWidgets('보상 창은 넣자마자 떠 있는 것으로 친다: 뒤에서 다른 창이 뜨지 않게', (t) async {
    final ctx = await _home(t);
    RewardPopup.showBig(ctx, const Reward(gems: 20), title: 'big');
    expect(RewardPopup.showing, isTrue); // 첫 프레임 전 (D-467)
    await t.pump();
    expect(RewardPopup.showing, isTrue);
    await t.pump(const Duration(seconds: 5));
    await t.tap(find.byType(GestureDetector).last);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    await t.pump();
    expect(RewardPopup.showing, isFalse);
  });

  testWidgets('매일 받는 작은 보상은 꽃가루 없이 저절로 닫힌다', (t) async {
    final ctx = await _home(t);
    RewardPopup.show(ctx, const Reward(gems: 3), title: tr('reward.checkIn'));
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ConfettiBurst), findsNothing);
    await t.pump(const Duration(seconds: 4));
    await t.pump(const Duration(milliseconds: 600));
    expect(
      find.textContaining(tr('reward.checkIn'), findRichText: true),
      findsNothing,
    );
  });

  testWidgets('쉬는 동안 모인 코인: 받기는 창을 닫고 false, 광고는 맡긴 쪽이 닫는다', (t) async {
    final ctx = await _home(t);
    bool? result;
    var ads = 0;
    showOfflineWelcome(
      ctx,
      reward: OfflineReward(
        const Duration(hours: 3),
        1200,
        cap: const Duration(hours: 8),
        full: false,
      ),
      adFree: false,
      onAd: (_) async => ads++,
    ).then((v) => result = v);
    await t.pump(const Duration(milliseconds: 600));
    // 두 카드 가운데 광고 쪽 · 그냥 쪽 (D-399)
    Finder pick(bool ad) => find
        .descendant(
          of: find.byType(OfferPair),
          matching: find.byType(FilledButton),
        )
        .at(ad ? 1 : 0);
    await t.tap(pick(true));
    await t.pump(const Duration(milliseconds: 100));
    expect(ads, 1);
    expect(result, isNull);
    await t.tap(pick(false));
    await t.pump(const Duration(milliseconds: 600));
    expect(result, isFalse);
  });

  testWidgets('옷을 갈아입으면 한 번 출렁이고 끝난다', (t) async {
    Future<void> show(bool on) => t.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: WearPop(on: on, child: const SizedBox(width: 80, height: 80)),
      ),
    );
    await show(false);
    expect(find.byType(Transform), findsNothing);
    await show(true);
    await t.pump(const Duration(milliseconds: 200));
    expect(find.byType(Transform), findsWidgets);
    await t.pumpAndSettle();
    expect(find.byType(Transform), findsNothing);
  });

  test('배경 음악: 낮 · 밤 · 이야기, 창이 겹쳐도 다 닫혀야 정원 곡으로', () async {
    final a = AudioService.instance;
    a.night = false;
    expect(a.track, Bgm.garden);
    a.night = true;
    expect(a.track, Bgm.night);
    await a.duringStory(() async {
      expect(a.track, Bgm.story);
      await a.duringStory(() async => expect(a.track, Bgm.story));
      expect(a.track, Bgm.story);
    });
    expect(a.track, Bgm.night);
    a.night = false;
    for (final b in Bgm.values) {
      expect(File('assets/${b.asset}').existsSync(), isTrue);
    }
  });
}
