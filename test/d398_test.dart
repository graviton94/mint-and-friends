// 친구 목록 · 선물 · 구경을 새로 (D-398): 여덟 언어에서 넘치지 않고, 서버가 거절하면 창이 닫힌다.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/social_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'social_test.dart' show FakeBackend;

void main() {
  String plain(String t) =>
      t.replaceAll(RegExp('[\u200b\u2060]'), '').replaceAll('\u00a0', ' ');
  Finder says(String text) => find.byWidgetPredicate(
    (w) => w is RichText && plain(w.text.toPlainText()).contains(plain(text)),
  );
  Future<void> pumps(WidgetTester t, int n) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<(SocialService, FakeBackend, GameState)> open(
    WidgetTester t,
    String lang,
    Size size,
  ) async {
    SocialConfig.writeGap = Duration.zero;
    SharedPreferences.setMockInitialValues({});
    final server = FakeBackend();
    final g = GameState();
    late SocialService a;
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage(lang);
      await Art.init();
      final prefs = await SharedPreferences.getInstance();
      SocialService make(String uid) =>
          SocialService(backend: server, prefs: prefs, uid: () => uid);
      final names = ['Wonderful Garden', '하늘정원', 'M'];
      final codes = <String>[];
      for (final (i, n) in names.indexed) {
        server.sender = 'f$i';
        final s = make('f$i');
        await s.ensureProfile(GameState());
        await s.rename(n);
        codes.add(s.me!.code);
      }
      server.sender = 'me';
      a = make('me');
      await a.ensureProfile(g);
      for (final c in codes) {
        await a.addFriendByCode(c);
      }
    });
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) => TextButton(
              onPressed: () => showFriendsSheet(c, a, g),
              child: const Text('go'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await pumps(t, 8);
    return (a, server, g);
  }

  Finder giftButtons() =>
      says(tr('social.giftBtn', {'e': SocialConfig.giftEnergy}).split('[[')[0]);

  for (final lang in L10n.supported.keys) {
    for (final size in const [Size(360, 640), Size(412, 915)]) {
      testWidgets('친구 화면 $lang ${size.width.round()}', (t) async {
        final (a, _, g) = await open(t, lang, size);
        expect(a.friends.length, 3);
        final b = find.ancestor(
          of: giftButtons(),
          matching: find.byType(FilledButton),
        );
        await t.ensureVisible(b.first);
        await t.tap(b.first);
        await pumps(t, 8);
        expect(g.stat(Stat.giftsSent), 1);
        await t.tap(says(tr('ex.ok')).first);
        await pumps(t, 6);
        final v = says(tr('social.visitShort'));
        await t.ensureVisible(v.first);
        await t.tap(v.first);
        await pumps(t, 8);
        expect(says(tr('social.report')), findsWidgets);
        expect(t.takeException(), isNull);
        await t.pumpWidget(const SizedBox());
        await t.pump(const Duration(seconds: 6));
      });
    }
  }

  testWidgets('서버가 거절하면 보냈다는 창이 닫히고 오류를 알린다', (t) async {
    final (a, server, g) = await open(t, 'ko', const Size(360, 800));
    server.online = false;
    final e0 = g.energy;
    final b = find.ancestor(
      of: giftButtons(),
      matching: find.byType(FilledButton),
    );
    await t.ensureVisible(b.first);
    await t.tap(b.first);
    await pumps(t, 10);
    expect(says('선물을 보냈어요'), findsNothing);
    // 친구 화면은 그대로, 까닭을 알려 준다
    expect(says(tr('social.err.offline')), findsWidgets);
    expect(a.giftsLeft, 3);
    expect(g.energy, e0);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 6));
  });
}
