// D-350: 묶음 상품 영수증 (따로 살 때 값 · 할인율 · 나라별 값 모양).
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/deal.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/widgets/deal_ui.dart';

void main() {
  const won = Money();

  test('첫 묶음: 상점에서 파는 값으로 더해 90%', () {
    final l = Deal.starter;
    expect(won.of(l.first).floor(), 1376); // 패스 7일
    expect(won.of(l[4]), 120 * 19); // 옷 한 벌
    expect(won.of(l[5]), Gems.effectGems * 19); // 계절 효과
    expect(l.last.gift, isTrue);
    final total = Deal.total(l, won);
    expect(total.floor(), 31586);
    expect(Deal.pct(Starter.krw, total), 90);
  });

  test('부스트 15시간을 실제로 준다', () {
    final g = GameState();
    expect(g.grantStarter(), isTrue);
    expect(g.boostTokens.values.fold(0, (a, b) => a + b), 15 * 60);
  });

  test('다른 묶음의 할인율', () {
    expect(
      Deal.pct(
        Offers.krw[Offers.milestone]!,
        Deal.total(Deal.milestone('1', 'lv:20'), won),
      ),
      54,
    );
    expect(
      Deal.pct(
        Offers.krw[Offers.energy]!,
        Deal.total(Deal.energyBundle('2026-12-24'), won),
      ),
      72, // ₩1,900 (D-458)
    );
    expect(Deal.pct(Offers.krw[Offers.piggy]!, won.gem * Piggy.cap), 65);
    // 비싸거나 같으면 도장을 찍지 않는다
    expect(Deal.pct(1900, 1900), 0);
    expect(Deal.pct(5900, 1000), 0);
  });

  test('나라마다 스토어가 쓴 모양 그대로', () {
    String f(String price, double raw, int gems) {
      final m = Money.from(price: price, raw: raw)!;
      return m.label(m.gem * gems);
    }

    expect(f('₩1,900', 1900, 612), '₩11,620'); // 큰 단위는 끝자리를 버린다
    expect(f(r'$1.49', 1.49, 1000), r'$14.90');
    expect(f(r'US$1.49', 1.49, 100000), r'US$1,490.00');
    expect(f('Rp 29.000', 29000, 1000), 'Rp 290.000');
    expect(f('Rp29.000,00', 29000, 1000), 'Rp290.000,00');
    expect(f('49.000 ₫', 49000, 250), '122.500 ₫');
    expect(f('1,79 €', 1.79, 1000), '17,90 €');
    expect(f('¥300', 300, 1000), '¥3,000');
    expect(f('MXN 35.00', 35, 6000), 'MXN 2,100.00');
    expect(f('1 490 Ft', 1490, 200), '2 980 Ft');
  });

  test('구독 값이 무료 체험(0)으로 와도 패스 값을 어림한다', () {
    final m = Money.from(price: r'$1.49', raw: 1.49, pass: 0)!;
    expect(m.pass, closeTo(1.49 * 5900 / 1900, 0.001));
    expect(Money.from(price: '', raw: 1), isNull);
    expect(Money.from(price: '무료', raw: 0), isNull);
  });

  test('환불하면 준 부스트만큼만 거둔다 (예전 묶음 7시간 · 새 묶음 15시간)', () {
    int kept({required bool before}) {
      final g = GameState();
      g.boostTokens[BoostKind.coins] = 500;
      g.grantStarter();
      if (before) {
        // 1.2.5 에서 산 저장: 7시간만 받았고 표시가 없다
        g.starterMore = false;
        for (final e in Starter.boosts.entries) {
          g.boostTokens[e.key] =
              g.boostTokens[e.key]! -
              e.value.inMinutes +
              Starter.boostsBefore[e.key]!.inMinutes;
        }
      }
      g.revokePurchase('GPA.1', Starter.productId, Starter.gems);
      return g.boostTokens[BoostKind.coins]!;
    }

    expect(kept(before: false), 500);
    expect(kept(before: true), 500);
    final g = GameState()..grantStarter();
    expect(g.toJson()['starterMore'], isTrue);
  });

  testWidgets('할인이 없으면(0%) 지운 값과 도장을 그리지 않는다 (D-458)', (tester) async {
    Future<int> stamps(int pct) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: PerkPaper(const [('diamond', 'x')], was: ('₲10.000', pct)),
          ),
        ),
      );
      await tester.pump(const Duration(seconds: 2));
      return tester.widgetList(find.byType(SaleStamp)).length;
    }

    expect(await stamps(40), 1);
    expect(await stamps(0), 0);
    expect(find.byType(StrikePrice), findsNothing);
  });
}
