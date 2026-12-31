// 정원의 내일 열리는 선물 상자 (D-461): 약속 → 다음 날 열기 → 셋째 날까지, 쪽지함에는 또 보이지 않는다.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/garden/gift_box.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GameState newbie(int day) => GameState()
    ..tutorial = 99
    ..mail.clear()
    ..stats[Stat.daysPlayed] = day
    ..stats[Stat.spawns] = 20
    ..placed = {0};
  Mail gift(int d) => Mail(
    id: 'beginner-$d',
    kind: MailKind.notice,
    from: 'bori',
    titleKey: 'mail.beginner$d',
    reward: d == 2 ? Beginner.day2 : Beginner.day3,
    at: DateTime(2026, 1, d),
  );

  test('상자: 첫날은 기다리고, 둘째 · 셋째 날에 열리고, 그 뒤에는 없다', () {
    final g = newbie(1);
    expect(g.giftBoxShown, isTrue);
    expect(g.giftBoxMail, isNull);

    g.stats[Stat.daysPlayed] = 2;
    g.addMail(gift(2));
    expect(g.giftBoxMail?.id, 'beginner-2');
    g.claimMail('beginner-2');
    expect(g.giftBoxMail, isNull);
    expect(g.giftBoxShown, isTrue, reason: '셋째 날 것을 기다린다');

    g.stats[Stat.daysPlayed] = 3;
    g.addMail(gift(3));
    expect(g.giftBoxMail?.id, 'beginner-3');
    g.claimMail('beginner-3');
    expect(g.giftBoxShown, isFalse);
  });

  test('둘 다 안 열었으면 먼저 온 것부터 하나씩', () {
    final g = newbie(3)
      ..addMail(gift(2))
      ..addMail(gift(3));
    expect(g.giftBoxMail?.id, 'beginner-2');
    g.claimMail('beginner-2');
    expect(g.giftBoxMail?.id, 'beginner-3');
  });

  test('안 연 상자는 쪽지함 · 모두 받기에 들지 않고, 열면 지난 쪽지로 남는다', () {
    final g = newbie(2)..addMail(gift(2));
    final gems = g.gems;
    expect(g.inbox, isEmpty);
    expect(g.unreadMail, 0);
    expect(g.claimAllMail(inboxOnly: true).gems, 0);
    expect(g.giftBoxMail, isNotNull);
    g.claimMail('beginner-2');
    expect(g.gems, gems + Beginner.day2.gems);
    expect(g.inbox.single.id, 'beginner-2');
  });

  testWidgets('상자: 기다릴 때는 바로, 열 때는 뚜껑이 열린 뒤 한 번만', (t) async {
    await t.runAsync(() => L10n.instance.init());
    var n = 0;
    Future<void> show(bool ready) => t.pumpWidget(
      MaterialApp(
        home: Center(
          child: SizedBox(
            width: 120,
            height: 80,
            child: GiftBox(
              key: ValueKey(ready),
              size: 50,
              ready: ready,
              onTap: () => n++,
            ),
          ),
        ),
      ),
    );
    await show(false);
    await t.tap(find.byType(GiftBox));
    await t.pump();
    expect(n, 1);

    await show(true);
    await t.tap(find.byType(GiftBox));
    await t.pump(const Duration(milliseconds: 100));
    await t.tap(find.byType(GiftBox));
    expect(n, 1, reason: '열리는 동안에는 아직');
    await t.pump(const Duration(milliseconds: 500));
    await t.pump(const Duration(milliseconds: 500));
    await t.pump();
    expect(n, 2);
    await t.pumpWidget(const SizedBox());
  });
}
