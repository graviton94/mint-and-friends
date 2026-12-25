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
    await t.pump(const Duration(milliseconds: 600));
    expect(find.byType(ConfettiBurst), findsOneWidget);
    await t.pump(const Duration(seconds: 8));
    final ok = find.byWidgetPredicate(
      (w) => w is IconText && w.text == tr('levelUp.ok'),
    );
    expect(ok, findsOneWidget);
    await t.tap(ok);
    await t.pump(const Duration(milliseconds: 600));
    expect(ok, findsNothing);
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
