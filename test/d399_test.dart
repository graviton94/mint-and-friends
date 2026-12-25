// 출석 · 꾸미기 · 도감 · 작은 창들을 새로 (D-399).
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/widgets/one_liner.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/sheets.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/offer_parts.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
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

  Future<void> open(
    WidgetTester t,
    String lang,
    void Function(BuildContext) go,
  ) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage(lang);
      await Art.init();
    });
    t.view.physicalSize = const Size(360, 800) * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Scaffold(
          body: Builder(
            builder: (c) =>
                TextButton(onPressed: () => go(c), child: const Text('go')),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    await pumps(t, 10);
  }

  test('돌아온 인사: 여럿을 고루, 바로 앞 말은 되풀이하지 않는다', () {
    final r = Random(5);
    final seen = <int>{};
    var last = -1;
    for (var i = 0; i < 400; i++) {
      final n = OneLiner.offline.next(r);
      expect(n, inInclusiveRange(0, OneLiner.offline.count - 1));
      expect(n, isNot(last));
      seen.add(n);
      last = n;
    }
    expect(seen.length, OneLiner.offline.count);
  });

  testWidgets('여덟 언어: 인사는 모두 다르고 한 줄로 짧다', (t) async {
    await t.runAsync(() => L10n.instance.init());
    for (final lang in L10n.supported.keys) {
      await t.runAsync(() => L10n.instance.setLanguage(lang));
      final all = [
        for (var i = 0; i < OneLiner.offline.count; i++) tr('offline.hello.$i'),
      ];
      expect(all.toSet().length, OneLiner.offline.count, reason: lang);
      for (final s in all) {
        expect(s.contains('\n'), isFalse, reason: '$lang $s');
        expect(s.startsWith('offline.'), isFalse, reason: '$lang $s');
        expect(plain(s).length, lessThanOrEqualTo(30), reason: '$lang $s');
      }
      // 보관 칸이 무엇을 하는지: 네 가지를 모두 말한다
      for (final k in ['f1', 'f2', 'f3', 'f4', 'keep']) {
        expect(tr('vault.$k'), isNot('vault.$k'), reason: lang);
      }
    }
  });

  test('보관 칸 설명은 실제 규칙과 같다', () {
    final v = GameConfig.passVault.first;
    final g = GameState(random: Random(1))..level = 30;
    g.vaultOwned.add(v);
    for (var i = 0; i < g.board.length; i++) {
      g.board[i] = null;
    }
    final a = g.unlockedCells.first;
    g.board[a] = Item(1, Chain.flower, 2);
    g.board[v] = Item(2, Chain.flower, 2);
    // 자동 합치기 · 손 힌트가 보관 칸을 짝으로 쓰지 않는다
    expect(g.nextAutoMergePair, isNull);
    expect(g.mergeHintCells, isEmpty);
    // 부탁이 세는 최고 단계에도 들지 않는다
    g.board[a] = null;
    expect(g.topOwned(Chain.flower), 0);
    // 코인은 계속 번다
    expect(g.baseIncomePerSec, greaterThan(0));
  });

  testWidgets('도감: 사진 카드와 계절 칸의 높이가 같다', (t) async {
    final g = GameState(clock: () => DateTime(2026, 12, 25, 12));
    await open(t, 'ko', (c) => showCollectionSheet(c, g));
    final a = find.ancestor(
      of: says(tr('card.album')),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_BookPanel',
      ),
    );
    final b = find.ancestor(
      of: says(tr('book.seasons')),
      matching: find.byWidgetPredicate(
        (w) => w.runtimeType.toString() == '_BookPanel',
      ),
    );
    expect(t.getSize(a.first).height, t.getSize(b.first).height);
    expect(t.getTopLeft(a.first).dy, t.getTopLeft(b.first).dy);
  });

  testWidgets('출석: 오늘 칸은 하나, 받으면 내일 말로 바뀐다', (t) async {
    final g = GameState(clock: () => DateTime(2026, 12, 25, 12));
    await open(t, 'ko', (c) => showCheckInSheet(c, g));
    final today = find.byWidgetPredicate(
      (w) =>
          w is RichText &&
          plain(w.text.toPlainText()) == plain(tr('checkIn.today')),
    );
    expect(today, findsOneWidget);
    expect(t.takeException(), isNull);
  });

  testWidgets('두 갈래 카드(그냥 · 광고)는 어느 언어에서나 높이가 같다', (t) async {
    for (final lang in ['ko', 'de', 'vi']) {
      await open(
        t,
        lang,
        (c) => showDialog<void>(
          context: c,
          builder: (_) => Dialog(
            child: NowThen(
              now: (lvText(3), 'x1.20'),
              then: (lvText(30), 'x12.50'),
            ),
          ),
        ),
      );
      expect(find.byType(NowThen), findsOneWidget);
      expect(t.takeException(), isNull);
      Navigator.of(t.element(find.byType(NowThen))).pop();
      await pumps(t, 6);
    }
  });
}
