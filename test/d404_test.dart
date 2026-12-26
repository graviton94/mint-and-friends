// D-404: 재단장한 뒤가 매끄럽게 (수입 기준 · 마지막 확인 · 한 번 연 칸)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/renew_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 재단장 직전: 수입이 큰 판.
GameState _rich() {
  final g = GameState(clock: () => DateTime(2027, 1, 5, 12));
  g.level = 24;
  g.upgrades[UpgradeType.basketTier] = 30;
  g.upgrades[UpgradeType.flowerPower] = 60;
  g.lifetimeCoins = 4.6e13;
  g.currentArea = g.renewNeedArea;
  g.areaBest = g.renewNeedArea;
  g.board[g.unlockedCells.first] = Item(1, Chain.flower, 24);
  return g;
}

void main() {
  test('재단장하면 지난 회차 수입이 새 회차 값에 남지 않는다', () {
    final g = _rich();
    // 5분이 다 차기 전에 재단장한다 (재던 몫이 남아 여행이 85억이었다)
    for (var i = 0; i < 250; i++) {
      g.tick(1);
    }
    final before = g.baseIncomePerSec * 3600;
    expect(g.renew(), greaterThan(0));
    for (var i = 0; i < 400; i++) {
      g.tick(1);
    }
    expect(g.hourlyIncome, lessThan(before / 1000));
    expect(g.tripCost, lessThan(before / 1000));
  });

  test('앞 회차 수입이 섞여 저장된 기록은 불러올 때 바로잡는다', () {
    final g = _rich()..renew();
    final j = g.toJson();
    j['earnRate'] = 4.2e10;
    j.remove('runSecs'); // 1.3.3 까지의 저장에는 없다
    final h = GameState(clock: () => DateTime(2027, 1, 5, 12))..loadJson(j);
    expect(h.hourlyIncome, lessThan(1e7));
  });

  testWidgets('마지막 확인: 그만두기는 아무것도 하지 않고, 재단장은 한 번 더 눌러야 한다', (t) async {
    SharedPreferences.setMockInitialValues({});
    await t.runAsync(() async {
      await L10n.instance.init();
      await L10n.instance.setLanguage('ko');
      await Art.init();
      await (FontLoader(
        'Jua',
      )..addFont(rootBundle.load('assets/fonts/Jua.ttf'))).load();
    });
    t.view.physicalSize = const Size(1080, 2400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    final g = _rich()
      ..stars = 1284
      ..coins = 3.4e9;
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
    Finder says(String s) => find.byWidgetPredicate(
      (w) =>
          w is RichText &&
          w.text.toPlainText().replaceAll('\u2060', '').contains(s),
    );
    for (final (label, want) in [
      (tr('way.stay'), false),
      (tr('renew.do'), true),
    ]) {
      final f = showRenewSure(ctx, g, ad: false, adFree: false);
      await t.pump();
      await t.pump(const Duration(milliseconds: 600));
      expect(says(tr('renew.sureTitle')), findsOneWidget);
      expect(says('+${g.renewSeedsPreview}'), findsWidgets);
      await t.tap(says(label).hitTestable().last);
      await t.pump(const Duration(milliseconds: 600));
      expect(await f, want);
    }
    expect(g.renewCount, 1, reason: '묻기만 한다');
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  test('안 받은 쪽지의 코인은 재단장하면 씨앗이 되고, 다른 선물은 남는다', () {
    Mail letter(String id, Reward r) => Mail(
      id: id,
      kind: MailKind.friendGift,
      from: 'bori',
      titleKey: 'mail.friendGift.0',
      reward: r,
      at: DateTime(2027, 1, 5),
    );
    final g = _rich();
    final plain = g.renewSeedsWith(ad: false);
    g.addMail(letter('a', const Reward(coins: 20000000000000)));
    g.addMail(letter('b', const Reward(coins: 1000, energy: 20)));
    final shown = g.renewSeedsWith(ad: false);
    expect(shown, greaterThan(plain));
    expect(g.renew(), shown);
    final before = g.coins;
    expect(g.claimMail('a'), isNull);
    final got = g.claimMail('b')!;
    expect(got.energy, 20);
    expect(got.coins, 0);
    expect(g.coins, before);
  });
}
