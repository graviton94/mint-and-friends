import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/garden/garden_scene.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/reward_popup.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mail_samples.dart';

/// D-369: 새 쪽지함 · 쪽지 창.
void main() {
  Future<BuildContext> boot(
    WidgetTester t, {
    String lang = 'ko',
    Size size = const Size(360, 800),
  }) async {
    SharedPreferences.setMockInitialValues({'tutorial_v1': 99});
    await t.runAsync(() async {
      for (final (family, file) in [
        ('Jua', 'assets/fonts/Jua.ttf'),
        ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
        ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
      ]) {
        await (FontLoader(family)..addFont(rootBundle.load(file))).load();
      }
      await L10n.instance.init();
      await L10n.instance.setLanguage(lang);
      await Art.init();
    });
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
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
    return ctx;
  }

  GameState game() {
    final g = GameState(
      random: Random(3),
      clock: () => DateTime(2026, 1, 5, 12),
    )..setTutorial(99);
    g.friends.addAll(['bori', 'dubu', 'nabi']);
    g.mail.clear();
    return g;
  }

  /// 보이지 않는 글자를 빼고, 줄바꿈 · 붙임 빈칸은 빈칸으로.
  String bare(String x) => x
      .replaceAll(RegExp('[\u2060\u200b]'), '')
      .replaceAll(RegExp('[\u00a0\n]'), ' ');
  Finder txt(String key, [Map<String, Object> args = const {}]) =>
      find.byWidgetPredicate(
        (w) =>
            w is RichText && bare(w.text.toPlainText()) == bare(tr(key, args)),
      );

  Future<void> wait(WidgetTester t, int ms) async {
    for (var i = 0; i < ms ~/ 50; i++) {
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('받기: 도장이 찍힌 뒤 창이 닫히고 받은 것을 축하 창으로 보여 준다', (t) async {
    final ctx = await boot(t);
    final g = game();
    final m = giftFrom('dubu', 2, at: g.now);
    g.mail.add(m);
    final before = g.energy;
    showMailDetail(ctx, g, m);
    await wait(t, 1200);
    expect(find.byType(MailSeal), findsNothing);
    expect(find.byType(GardenBubble), findsOneWidget);
    await t.tap(txt('mail.claim'));
    await wait(t, 200);
    expect(g.energy, before + 15);
    expect(m.claimed, isTrue);
    expect(find.byType(MailSeal), findsOneWidget);
    // 두 번 눌러도 한 번만 받는다 (창만 닫힌다)
    await wait(t, 1600);
    expect(find.byType(MailWindow), findsNothing);
    expect(g.energy, before + 15);
    expect(RewardPopup.showing, isTrue);
    expect(txt('reward.mail'), findsOneWidget);
    await t.tap(txt('common.ok'));
    await wait(t, 400);
    expect(RewardPopup.showing, isFalse);
  });

  testWidgets('글이 긴 업데이트 쪽지: 상태 줄이 있는 화면에서도 선물 칸이 다 보인다', (t) async {
    final ctx = await boot(t);
    final g = game();
    addTearDown(t.view.reset);
    t.view.devicePixelRatio = 1;
    for (final (size, top, bottom) in const [
      (Size(412, 915), 52.0, 48.0),
      (Size(360, 800), 32.0, 48.0),
      (Size(360, 640), 24.0, 48.0),
    ]) {
      t.view.physicalSize = size;
      t.view.padding = FakeViewPadding(top: top, bottom: bottom);
      final m = Mail(
        id: 'update-${size.height}',
        kind: MailKind.notice,
        from: 'team',
        titleKey: 'mail.update',
        args: const {'v': '1.3.0'},
        body: tr('patch.1.3.0'),
        reward: const Reward(energy: 30),
        at: g.now,
      );
      g.mail.add(m);
      showMailDetail(ctx, g, m);
      await wait(t, 1200);
      final gift = t.getRect(find.text('+30'));
      final button = t.getRect(find.byType(FilledButton));
      expect(gift.bottom, lessThan(button.top), reason: '$size');
      expect(button.bottom, lessThan(size.height - bottom), reason: '$size');
      expect(find.text('+30').hitTestable(), findsOneWidget, reason: '$size');
      // 글 칸 하나만 구른다: 바깥 내용은 넘치지 않는다 (아주 낮은 화면 빼고)
      if (size.height >= 800) {
        final outer = t.state<ScrollableState>(
          find
              .descendant(
                of: find.byType(MailWindow),
                matching: find.byType(Scrollable),
              )
              .first,
        );
        expect(outer.position.maxScrollExtent, 0, reason: '$size');
      }
      await t.tap(txt('mail.claim'));
      await wait(t, 1600);
      expect(find.byType(MailWindow), findsNothing);
      await t.tap(txt('common.ok'));
      await wait(t, 400);
      expect(RewardPopup.showing, isFalse);
    }
  });

  testWidgets('받은 쪽지: 도장이 찍혀 있고 확인으로 닫는다 · 선물 없는 쪽지는 닫으면 읽음', (t) async {
    final ctx = await boot(t);
    final g = game();
    final got = giftFrom('dubu', 0, at: g.now, claimed: true);
    final notice = Mail(
      id: 'notice-1',
      kind: MailKind.notice,
      from: 'team',
      titleKey: '',
      text: '점검 안내',
      body: '오늘 밤 점검이 있어요.',
      at: g.now,
    );
    g.mail.addAll([got, notice]);
    showMailDetail(ctx, g, got);
    await wait(t, 1200);
    expect(find.byType(MailSeal), findsOneWidget);
    expect(txt('mail.claim'), findsNothing);
    await t.tap(txt('common.ok'));
    await wait(t, 600);
    expect(find.byType(MailWindow), findsNothing);

    showMailDetail(ctx, g, notice);
    await wait(t, 1200);
    expect(find.byType(MailSeal), findsNothing);
    await t.tap(txt('common.ok'));
    await wait(t, 600);
    expect(notice.claimed, isTrue);
  });

  testWidgets('쪽지함: 받아도 자리를 지키고, 다시 열면 지난 쪽지로 · 모두 받기 · 골라 지우기', (t) async {
    final ctx = await boot(t, size: const Size(412, 1600));
    final g = game();
    final a = giftFrom('dubu', 2, at: g.now);
    final b = giftFrom(
      'nabi',
      0,
      reward: const Reward(coins: 500),
      at: g.now.subtract(const Duration(hours: 2)),
    );
    final c = letterFrom(
      'kwak',
      5,
      at: g.now.subtract(const Duration(days: 1)),
    );
    g.mail.addAll([a, b, c]);
    showMailSheet(ctx, g);
    await wait(t, 600);
    expect(txt('mail.past'), findsNothing);
    expect(txt('mail.newN', {'n': 3}), findsOneWidget);

    // 한 통만 받는다: 줄은 그대로, 도장만
    final row = find.byKey(ValueKey(a.id));
    final y = t.getTopLeft(row).dy;
    await t.tap(row);
    await wait(t, 1200);
    await t.tap(txt('mail.claim'));
    await wait(t, 1800);
    expect(find.byType(MailWindow), findsNothing);
    await t.tap(txt('common.ok')); // 받은 것 축하 창
    await wait(t, 400);
    expect(t.getTopLeft(row).dy, y);
    expect(find.byType(MailSeal), findsOneWidget);
    expect(txt('mail.newN', {'n': 2}), findsOneWidget);

    // 모두 받기: 도장이 찍힌 뒤에 모은 보상 창
    final coins = g.coins, energy = g.energy;
    await t.tap(txt('ach.claimAll', {'n': 2}));
    await wait(t, 100);
    expect(g.coins, coins + 500);
    expect(g.energy, energy + 20);
    expect(RewardPopup.showing, isFalse);
    expect(t.getTopLeft(row).dy, y);
    await wait(t, 900);
    expect(RewardPopup.showing, isTrue);
    expect(txt('mail.none'), findsOneWidget);
    await t.tap(txt('common.ok'));
    await wait(t, 400);
    expect(RewardPopup.showing, isFalse);

    // 다시 열면 모두 지난 쪽지
    Navigator.of(ctx).pop();
    await wait(t, 600);
    showMailSheet(ctx, g);
    await wait(t, 600);
    expect(txt('mail.past'), findsOneWidget);

    // 골라 지우기
    await t.tap(txt('mail.select'));
    await wait(t, 200);
    await t.tap(find.byKey(ValueKey(b.id)));
    await wait(t, 200);
    await t.tap(txt('mail.deleteN', {'n': 1}));
    await wait(t, 400);
    expect(g.mail.map((m) => m.id), [a.id, c.id]);
    expect(txt('mail.select'), findsOneWidget);
    await wait(t, 4000);
  });

  testWidgets('쪽지함: 새 쪽지도 골라 지우면 선물은 받고 지운다', (t) async {
    final ctx = await boot(t, size: const Size(412, 1600));
    final g = game();
    final a = giftFrom('dubu', 2, at: g.now);
    final old = giftFrom('nabi', 1, at: g.now, claimed: true);
    g.mail.addAll([a, old]);
    final energy = g.energy;
    showMailSheet(ctx, g);
    await wait(t, 600);
    await t.tap(txt('mail.select'));
    await wait(t, 200);
    await t.tap(txt('mail.pickAll'));
    await wait(t, 200);
    await t.tap(txt('mail.deleteN', {'n': 2}));
    await wait(t, 400);
    expect(g.mail, isEmpty);
    expect(g.energy, energy + 15);
    expect(txt('mail.none'), findsOneWidget);
    await wait(t, 4000);
  });

  for (final lang in L10n.supported.keys) {
    testWidgets('친구 한마디: $lang 말풍선이 그림 안에 다 들어온다', (t) async {
      final ctx = await boot(t, lang: lang);
      final g = game();
      for (final f in allFriendIds) {
        for (var n = 0; n < 4; n++) {
          final k = 'mail.gift.$f.$n';
          expect(L10n.instance.has(k), isTrue, reason: k);
          showMailDetail(ctx, g, giftFrom(f, n, at: g.now));
          await t.pump();
          await t.pump(const Duration(milliseconds: 900));
          final band = t.getRect(find.byType(RichDialog));
          final bubble = t.getRect(find.byType(GardenBubble));
          expect(
            bubble.top,
            greaterThan(band.top + 4),
            reason: '$lang $k 말풍선 위가 잘림: ${tr(k)}',
          );
          expect(bubble.height, lessThan(84), reason: '$lang $k 세 줄: ${tr(k)}');
          Navigator.of(ctx).pop();
          await t.pump();
          await t.pump(const Duration(milliseconds: 400));
        }
      }
      expect(t.takeException(), isNull);
    });
  }
}
