import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/ui/event_ui.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:mint_and_friends/ui/renew_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/fit_line.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:mint_and_friends/ui/widgets/one_liner.dart';

/// D-401: 업적은 '지금 / 목표', 씨앗 강화는 '지금 → 다음', 손님 · 돌아온 창은 매번 다른 한마디.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await Art.init();
    await L10n.instance.init();
    await L10n.instance.setLanguage('ko');
  });

  Future<void> open(
    WidgetTester t,
    Future<void> Function(BuildContext) show,
  ) async {
    t.view.physicalSize = const Size(360 * 3, 2400 * 3);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(onPressed: () => show(c), child: const Text('go')),
          ),
        ),
      ),
    );
    await t.tap(find.text('go'));
    for (var i = 0; i < 12; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('업적: 단계 대신 몇 번 했는지, 거의 다 한 것이 위로', (t) async {
    final g = GameState(random: Random(1));
    g.stats[Stat.merges] = 9;
    g.stats[Stat.spawns] = 5;
    await open(t, (c) => showAchievementsSheet(c, g));
    expect(find.text('9 / 10'), findsOneWidget);
    expect(find.text('5 / 50'), findsOneWidget);
    expect(find.textContaining('0단계'), findsNothing);
    expect(
      t.getTopLeft(find.text('9 / 10')).dy,
      lessThan(t.getTopLeft(find.text('5 / 50')).dy),
    );
  });

  testWidgets('씨앗 강화: 심기 전후 효과를 보여 준다', (t) async {
    final g = GameState(random: Random(1))
      ..renewCount = 2
      ..seeds = 500;
    g.seedPerks[SeedPerk.incomeUp] = 1;
    await open(t, (c) => showSeedSheet(c, g));
    bool has(String s) => find
        .byWidgetPredicate((w) => w is IconText && w.text.contains(s))
        .evaluate()
        .isNotEmpty;
    expect(has('×1.3 → ×1.7'), isTrue);
    expect(has('회차'), isFalse);
  });

  testWidgets('이달의 패스: 다음 보상이 위에 보이고, 다 받은 지난 칸은 접힌다', (t) async {
    final def = EventPass.byId('onsen')!;
    EventPass.debugEvent = def;
    addTearDown(() => EventPass.debugEvent = null);
    final g = GameState(random: Random(1))
      ..level = 12
      ..currentArea = 1;
    expect(g.currentEvent?.id, 'onsen');
    g.eventStorySeen.add('onsen:0');
    g.eventStep = 6;
    for (var i = 0; i < 4; i++) {
      g.claimEventStep(i, premium: false);
    }
    // 창은 셋으로 나뉜다 (D-448): 오늘 · 보상 · 패스
    await open(t, (c) => showEventSheet(c, BillingService(), g, tab: 0));
    bool has(String s) => find
        .byWidgetPredicate((w) => w is FitLine && w.text.contains(s))
        .evaluate()
        .isNotEmpty;
    expect(has('7번째 칸 보상'), isTrue);
    expect(has('20칸 중 6칸'), isTrue);
    expect(has('지난 4칸 다시 보기'), isFalse);
    await t.tap(
      find.byWidgetPredicate((w) => w is IconText && w.text == '보상').first,
    );
    await t.pump(const Duration(milliseconds: 400));
    expect(has('7번째 칸 보상'), isFalse);
    expect(has('칸 더 보기'), isTrue);
    expect(find.text('4'), findsNothing);
    final fold = find.byWidgetPredicate(
      (w) => w is FitLine && w.text.contains('지난 4칸 다시 보기'),
    );
    await t.ensureVisible(fold);
    await t.pump(const Duration(milliseconds: 400));
    await t.tap(fold);
    await t.pump();
    expect(find.text('4'), findsOneWidget);
  });

  test('여덟 언어: 한마디는 모두 다르고, 바로 앞 말은 되풀이하지 않는다', () async {
    for (final lang in L10n.supported.keys) {
      await L10n.instance.setLanguage(lang);
      for (final o in [
        ...OneLiner.guestSay.values,
        ...OneLiner.guestBye.values,
        OneLiner.back,
        OneLiner.offline,
      ]) {
        final all = {for (var i = 0; i < o.count; i++) tr('${o.key}.$i')};
        expect(all.length, o.count, reason: '$lang ${o.key}');
        expect(all.any((s) => s.startsWith(o.key)), isFalse, reason: lang);
        String? last;
        for (var i = 0; i < 40; i++) {
          final s = o.say();
          expect(s, isNot(last));
          last = s;
        }
      }
    }
    await L10n.instance.setLanguage('ko');
  });

  test('옛 보관함 창은 없다: 보관함은 판의 다이아 보관함(D-402)만 가리킨다', () async {
    // 지난 패치 노트는 그때 쓰던 말 그대로 둔다
    final raw = (await rootBundle.loadString('assets/i18n/ko.json'))
        .split('\n')
        .where((l) => !l.contains('"patch.'))
        .join('\n');
    expect(raw.replaceAll('다이아 보관함', '').contains('보관함'), isFalse);
    expect(raw.contains('회차'), isFalse);
  });
}
