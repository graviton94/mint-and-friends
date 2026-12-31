import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/field_theme.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/services/ads_service.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/field_ui.dart';
import 'package:mint_and_friends/ui/garden/garden_screen.dart';
import 'package:mint_and_friends/ui/home_screen.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 졸업 정원 이번 주 주제: 화면에서 놓고 받기까지 · 첫 재단장 뒤 안내 한 번.
void main() {
  final now = DateTime(2026, 12, 30, 12);

  GameState graduated() {
    final g = GameState(random: Random(5), clock: () => now)
      ..setTutorial(99)
      ..storyIntroSeen = true
      ..level = 21
      ..coins = 500
      ..renewCount = 2
      ..areaBest = 4
      ..currentArea = 0
      ..boostTrialOffered = true;
    g.stats[Stat.daysPlayed] = 30;
    g.claimCheckIn();
    g.friends.addAll(['bori', 'dubu', 'kwak']);
    g.tipsSeen.addAll(['upGuide', 'upgrades', 'boost']);
    g.eventStorySeen.addAll([
      'scrap',
      for (var i = 0; i < 13; i++) 'meet:$i',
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

  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 150));
    }
  }

  Future<void> boot(WidgetTester t, Widget home) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(theme: buildTheme(), home: home));
    await pumps(t, 4);
  }

  testWidgets('어울리는 장식 다섯 개를 누르면 줄에서 바로 선물을 받는다', (t) async {
    final g = graduated()..markFieldIntroSeen();
    final theme = g.fieldTheme!;
    await boot(t, FieldEditor(game: g));
    expect(says(tr(theme.nameKey)), findsWidgets);
    expect(says('0/${FieldThemes.need}'), findsWidgets);
    // 카드: 어울리는 장식 다섯 칸과 버튼 하나
    await t.tap(says(tr(theme.nameKey)).first);
    await pumps(t, 4);
    expect(find.byType(RichDialog), findsOneWidget);
    await t.tap(says('꾸미러 가기').hitTestable().first);
    await pumps(t, 4);
    expect(find.byType(RichDialog), findsNothing);
    // 목록 맨 앞이 어울리는 장식이다
    final fits = [
      for (final o in g.fieldCatalog)
        if (theme.fits(o.def.id)) o,
    ].take(FieldThemes.need).toList();
    for (final o in fits) {
      final tile = says(tr('decor.${o.def.id}')).hitTestable().first;
      await t.tap(tile);
      await pumps(t, 1);
    }
    expect(g.field.map((p) => p.key), fits.map((o) => o.key));
    expect(says('선물 받기').hitTestable(), findsWidgets);
    final e = g.energy;
    await t.tap(says('선물 받기').hitTestable().first);
    await pumps(t, 20); // 상자가 열리고 다 나올 때까지 (D-467)
    expect(g.energy, e + FieldThemes.reward.energy);
    expect(says('${tr(theme.nameKey)} 완성!'), findsWidgets);
    expect(says('월요일'), findsWidgets);
    await t.tap(says(tr('trip.take')).hitTestable().last);
    await pumps(t, 4);
    expect(says('선물 받기'), findsNothing);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('졸업 정원을 보고 있으면 꾸미기 버튼이 바로 꾸미기 화면을 연다 (D-371)', (t) async {
    final g = graduated()..markFieldIntroSeen();
    // 지금 정원을 다 꾸며 버튼이 '길 만들기' 여도 졸업 정원에서는 꾸미기
    for (final full in [false, true]) {
      if (full) g.placed.addAll([for (var i = 0; i < 8; i++) i]);
      g.setShowcase(FieldGarden.view);
      await boot(
        t,
        HomeScreen(
          key: UniqueKey(),
          game: g,
          ads: AdsService(isAdFree: () => false),
          billing: BillingService(),
          openSettings: (_) {},
        ),
      );
      await pumps(t, 6);
      expect(says('0/${FieldGarden.maxPieces}'), findsWidgets);
      await t.tap(says(tr('menu.decorate')).hitTestable().first);
      await pumps(t, 6);
      expect(find.byType(FieldEditor), findsOneWidget);
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 60));
    }
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('크게 보기에서도 졸업 정원까지 넘겨 보고 바로 꾸민다 (D-371)', (t) async {
    final g = graduated()
      ..markFieldIntroSeen()
      ..currentArea = 2;
    expect(g.gardenViews, [0, 1, 2, FieldGarden.view]);
    await boot(
      t,
      GardenScreen(game: g, area: FieldGarden.view, onVisitorTap: () {}),
    );
    expect(says(tr('field.title')), findsWidgets);
    // 왼쪽 화살표 (정원 친구도 좌우로 뒤집혀 있어 위 이름표 안에서만 찾는다)
    final prev = find.descendant(
      of: find.byType(FrameBox),
      matching: find.byWidgetPredicate(
        (w) => w is Transform && w.transform.storage[0] == -1,
      ),
    );
    // 왼쪽: 바로 앞 정원(지금 정원), 다시 오른쪽: 졸업 정원
    await t.tap(prev.hitTestable().first);
    await pumps(t, 3);
    expect(says(areaName(Garden.areaAt(2))), findsWidgets);
    expect(says(tr('field.open')), findsNothing);
    await t.pumpWidget(const SizedBox());
    await boot(
      t,
      GardenScreen(
        key: UniqueKey(),
        game: g,
        area: FieldGarden.view,
        onVisitorTap: () {},
      ),
    );
    await t.tap(says(tr('field.open')).hitTestable().first);
    await pumps(t, 6);
    expect(find.byType(FieldEditor), findsOneWidget);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });

  testWidgets('첫 재단장 뒤 소개가 한 번 뜨고, 가 보기를 누르면 바로 꾸미기 화면', (t) async {
    // 다시 꾸미는 첫 정원에서는 미루고(D-404), 그 정원을 마친 뒤 앱을 켰을 때 뜬다
    final g = graduated();
    expect(g.inFreshYard, isTrue);
    g.currentArea = 1;
    expect(g.inFreshYard, isFalse);
    expect(g.needsFieldIntro, isTrue);
    await boot(
      t,
      HomeScreen(
        game: g,
        ads: AdsService(isAdFree: () => false),
        billing: BillingService(),
        openSettings: (_) {},
      ),
    );
    final talk = find.byWidgetPredicate(
      (w) => '${w.runtimeType}' == '_TalkView',
    );
    for (var i = 0; i < 60 && talk.evaluate().isEmpty; i++) {
      await pumps(t, 1);
    }
    expect(talk, findsOneWidget);
    for (var i = 0; i < 40; i++) {
      if (says('가 보기').hitTestable().evaluate().isNotEmpty) break;
      await t.tapAt(const Offset(180, 560));
      await pumps(t, 4);
    }
    await t.tap(says('가 보기').hitTestable().first);
    await pumps(t, 12);
    expect(talk, findsNothing);
    expect(find.byType(FieldEditor), findsOneWidget);
    expect(g.needsFieldIntro, isFalse);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 60));
  });
}
