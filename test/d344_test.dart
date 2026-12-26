import 'dart:convert';
import 'dart:io';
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
import 'package:mint_and_friends/ui/garden/garden_scene.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/reward_popup.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-344 연출 (정원 완성 축하 · 부탁 감사 인사) · D-345 여행 앞당기기 · D-346 첫날 별 110.
void main() {
  final now = DateTime(2026, 12, 21, 12);
  setUp(() => SharedPreferences.setMockInitialValues({}));

  GameState yard(int decor) {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 3
      ..coins = 500
      ..stars = 7
      ..boostTrialOffered = true;
    g.stats[Stat.daysPlayed] = 3;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.placed = {for (var i = 0; i < decor; i++) i};
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
    g.eventStorySeen.addAll([
      'scrap',
      for (var i = 0; i < 10; i++) 'meet:$i',
      for (final a in Garden.areas)
        for (final n in [1, 2]) 'mid:${a.id}:$n',
    ]);
    return g;
  }

  Finder says(String s) => find.byWidgetPredicate((w) {
    final t = switch (w) {
      Text(:final data, :final textSpan) => data ?? textSpan?.toPlainText(),
      RichText(:final text) => text.toPlainText(),
      _ => null,
    };
    return t != null && t.replaceAll('\u2060', '').contains(s);
  });

  Future<void> boot(WidgetTester t, GameState g) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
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
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('부탁을 들어주면 그 친구가 자기 말투로 인사하고 별은 날아가 닿은 뒤 오른다', (t) async {
    final g = yard(5);
    final cell = [
      for (var i = 0; i < g.board.length; i++)
        if (g.canTake(i)) i,
    ].first;
    g.board[cell] = Item(901, Chain.flower, 4);
    g.orders
      ..clear()
      ..add(const Order(902, 'kwak', Chain.flower, 4, 3));
    await boot(t, g);
    expect(says('전달!'), findsWidgets);
    await t.tap(says('전달!').first);
    await t.pump(const Duration(milliseconds: 100));
    expect(g.stars, 10); // 별은 바로 받았고 (저장)
    expect(says('꽥!'), findsNothing); // 아이템이 닿기 전
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(says('꽥!'), findsWidgets);
    for (var i = 0; i < 25; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(says('꽥!'), findsNothing);
    expect(says('10'), findsWidgets);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('정원을 다 꾸미면 공유 창 대신 축하 창이 뜬다', (t) async {
    final g = yard(Garden.areaAt(0).decor.length - 1);
    g.orders.clear();
    await boot(t, g);
    g.stars = 400;
    g.placeDecor(Garden.areaAt(0).decor.length - 1);
    expect(g.areaFull, isFalse); // 랜드마크까지 세워야 완성 (D-394)
    g.buildLandmark(0);
    Future<void> pumps(int n) async {
      for (var i = 0; i < n; i++) {
        await t.pump(const Duration(milliseconds: 150));
      }
    }

    // 되감기: 빈 정원에서 시작해 놓은 순서대로 하나씩 (D-356)
    await pumps(14);
    final bloom = t
        .widgetList<GardenScene>(find.byType(GardenScene))
        .firstWhere((s) => s.party)
        .bloom!;
    expect(bloom.value, lessThan(3));
    expect(says('좋아!').hitTestable(), findsNothing);
    await pumps(8);
    expect(bloom.value, inInclusiveRange(3, 7));
    // 랜드마크가 맨 마지막에 솟는다
    await pumps(22);
    expect(bloom.value, 9);
    expect(says('완성!'), findsWidgets);
    // 꽃가루가 도는 동안에는 버튼이 없다 (D-393)
    expect(says('좋아!').hitTestable(), findsNothing);
    await pumps(24);
    // 다음 정원은 마무리 이야기 뒤에 (D-358)
    expect(says('다음은'), findsNothing);
    final party = t.widgetList<GardenScene>(find.byType(GardenScene));
    expect(party.where((s) => s.party), hasLength(1));
    // 자랑하기는 작은 그림 버튼 (D-393)
    expect(find.bySemanticsLabel('자랑하기'), findsWidgets);
    await t.tap(says('좋아!').hitTestable().first);
    await pumps(8);
    // 사진 속으로 들어가 홈 화면 없이 바로 마무리 이야기 (D-356)
    final talk = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_TalkView',
    );
    expect(talk, findsOneWidget);
    // 축하 창만 닫히고 공유 창은 뜨지 않는다
    final left = t.widgetList<GardenScene>(find.byType(GardenScene));
    expect(left.where((s) => s.party), isEmpty);
    expect(says('자랑하기'), findsNothing);
    // 이야기가 끝나면 찾은 선물만 받고 완성한 정원에 머문다 (D-403): 다음 정원 창은 '길 놓기'를 눌러야
    Navigator.of(t.element(talk)).pop();
    await pumps(8);
    expect(talk, findsNothing);
    expect(RewardPopup.showing, isTrue);
    expect(says('길 놓기').hitTestable(), findsNothing);
    await t.tap(says(tr('common.ok')).hitTestable().last);
    await pumps(20);
    expect(RewardPopup.showing, isFalse);
    expect(find.byType(RichDialog), findsNothing);
    final area = g.currentArea;
    await t.tap(says('길 놓기').hitTestable().last);
    await pumps(8);
    expect(find.byType(RichDialog), findsOneWidget);
    expect(says('연못'), findsWidgets);
    await t.tap(says('길 놓기').hitTestable().last);
    await pumps(30);
    expect(g.currentArea, area + 1);
    // 선물 창은 닫히고 새 정원 공개 창 하나만 (D-359)
    expect(says('새 정원이 열렸어요'), findsWidgets);
    expect(says('찾은 선물'), findsNothing);
    expect(find.byType(RichDialog), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  test('친구 모두 6개 언어로 인사가 두 개씩 있다', () {
    for (final l in ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr']) {
      final d = jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final f in Friends.all) {
        final a = d['friend.${f.id}.thanks.0'] as String?;
        final b = d['friend.${f.id}.thanks.1'] as String?;
        expect(a, isNotNull, reason: '$l ${f.id}');
        expect(b, isNotNull, reason: '$l ${f.id}');
        expect(a, isNot(b));
        // 작은 정원 창의 한 줄 말풍선
        expect(max(a!.length, b!.length), lessThanOrEqualTo(26));
      }
    }
  });

  test('여행은 네 번째 정원에 닿으면 열리고, 그때 한 번 알린다', () {
    final g = yard(0)..level = 9;
    expect(g.tripsOpen, isFalse);
    expect(g.tripNoticeDue, isFalse); // 레벨 8 이어도 잠긴 채로는 알리지 않는다
    g.eventStorySeen.add('trip:notice'); // 예전 '재단장하면 열려요' 창을 본 유저
    g.currentArea = Trips.openArea;
    expect(g.tripsOpen, isTrue);
    expect(g.tripSlotsList, hasLength(1));
    expect(g.tripNoticeDue, isTrue);
    g.markTripNotice();
    expect(g.tripNoticeDue, isFalse);
    // 이미 재단장해서 쓰던 유저에게는 다시 알리지 않는다
    final old = yard(0)
      ..renewCount = 3
      ..eventStorySeen.add('trip:notice');
    expect(old.tripsOpen, isTrue);
    expect(old.tripNoticeDue, isFalse);
  });

  test('첫날 부탁 별은 110개까지', () {
    expect(OrderQuota.firstDayStars, 110);
  });
}
