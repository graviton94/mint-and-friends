// D-453: 창 위에서 꽃가루가 날리는 동안 뒤의 화면은 쉰다 · 친구가 많아도 보이는 줄만 만든다
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/social_ui.dart';
import 'package:mint_and_friends/ui/widgets/confetti.dart';
import 'package:mint_and_friends/ui/widgets/lazy_rows.dart';
import 'package:mint_and_friends/ui/widgets/rich_dialog.dart';
import 'package:mint_and_friends/ui/widgets/rest_behind.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_test.dart' show FakeBackend;

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await L10n.instance.init();
    await L10n.instance.setLanguage('ko');
    await Art.init();
  });

  Future<(SocialService, GameState)> friends(int n) async {
    final server = FakeBackend()..sender = 'u1';
    server.links['u1'] = {};
    for (var i = 0; i < n; i++) {
      final f = Friends.all[i % Friends.all.length].id;
      server.profiles['x$i'] = {
        'name': 'Friend $i',
        'code': 'X$i',
        'level': 5 + i % 40,
        'area': i % 6,
        'placed': [0, 1, 2, 3],
        'friends': [f],
        'avatar': f,
      };
      server.links['u1']!['x$i'] = null;
    }
    final now = DateTime(2027, 1, 5, 12);
    final game = GameState(clock: () => now)
      ..tutorial = 99
      ..level = 20;
    final social = SocialService(
      backend: server,
      prefs: await SharedPreferences.getInstance(),
      uid: () => 'u1',
      accountName: () => 'Mint',
      random: Random(2),
      clock: () => now,
    );
    await social.ensureProfile(game);
    await social.refresh(game, force: true);
    return (social, game);
  }

  Finder rows() => find.descendant(
    of: find.byType(LazyRows),
    matching: find.byWidgetPredicate((w) => '${w.runtimeType}' == '_FriendRow'),
  );

  testWidgets('친구 50명: 보이는 줄만 만들고, 줄 높이는 정한 값과 같다', (t) async {
    t.view.physicalSize = const Size(412, 915);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final (social, game) = await friends(50);
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () => showFriendsSheet(c, social, game),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(rows().evaluate().length, inInclusiveRange(4, 10));
    expect(find.byKey(const ValueKey('x39')), findsOneWidget);

    // 줄 안의 내용이 정한 높이에 딱 맞는다 (남거나 넘치지 않는다)
    final row = t.getSize(rows().first);
    final inner = t.getSize(
      find.descendant(of: rows().first, matching: find.byType(ClipRRect)).first,
    );
    expect(row.height, 196);
    expect(inner.height, closeTo(196 - 10 - 2, 1));

    // 끝까지 굴려도 마지막 친구가 나온다
    final pos = t
        .stateList<ScrollableState>(
          find.ancestor(
            of: find.byType(LazyRows),
            matching: find.byType(Scrollable),
          ),
        )
        .first
        .position;
    pos.jumpTo(pos.maxScrollExtent);
    await t.pump();
    await t.pump();
    // 레벨이 같은 둘(0 · 40) 다 맨 아래에 있다
    for (final k in ['x0', 'x40']) {
      expect(find.byKey(ValueKey(k)), findsOneWidget);
    }
    expect(rows().evaluate().length, inInclusiveRange(4, 10));
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('꽃가루가 날리는 동안 뒤의 창은 다시 만들지 않고, 지면 한 번 따라잡는다', (t) async {
    final game = GameState(clock: () => DateTime(2027, 1, 5, 12))
      ..tutorial = 99;
    final news = ValueNotifier(0);
    var built = 0;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) => TextButton(
            onPressed: () =>
                showGameSheet(c, Listenable.merge([game, news]), () {
                  built++;
                  return SizedBox(height: 300, child: Text('n${news.value}'));
                }),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    news.value++;
    await t.pump();
    expect(find.text('n1'), findsOneWidget, reason: '창이 맨 앞이면 바로');

    final at = t.element(find.text('n1'));
    showDialog<void>(
      context: at,
      builder: (_) => const RichDialog(
        party: true,
        band: SizedBox(),
        title: 'party',
        body: [],
        cta: 'ok',
      ),
    );
    await t.pump();
    await t.pump(const Duration(milliseconds: 600));
    expect(ConfettiBurst.falling.value, 1);
    expect(RestBehind.maybeOf(at)!.covered, isTrue);
    final before = built;
    for (var i = 0; i < 20; i++) {
      game.tick(0.1);
      if (i == 5) news.value++;
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(built, before);

    // 다 지면 미뤄 둔 진짜 변화를 한 번만
    await t.pump(const Duration(seconds: 8));
    await t.pump();
    await t.pump();
    expect(ConfettiBurst.falling.value, 0);
    expect(built, before + 1);
    expect(find.text('n2'), findsOneWidget);

    // 창이 떠 있어도 진짜 변화는 바로, 시간만 흐른 것은 앞으로 나올 때
    news.value++;
    await t.pump();
    expect(find.text('n3'), findsOneWidget);
    final calm = built;
    for (var i = 0; i < 12; i++) {
      game.tick(0.1);
    }
    await t.pump();
    expect(built, calm);
    Navigator.of(at).pop();
    await t.pumpAndSettle();
    expect(built, calm + 1);
    expect(RestBehind.maybeOf(at)!.covered, isFalse);
  });

  testWidgets('꽃가루가 도는 중에 창을 닫아도 세는 수가 남지 않는다', (t) async {
    await t.pumpWidget(const MaterialApp(home: ConfettiBurst()));
    expect(ConfettiBurst.falling.value, 1);
    await t.pumpWidget(const SizedBox());
    await t.pump();
    expect(ConfettiBurst.falling.value, 0);
  });
}
