import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/billing_service.dart';

/// D-402: 두 패스 가운데 하나를 쓰면 다른 하나가 한 번 싸진다. 정기 결제 값은 바뀌지 않는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  GameState make() => GameState(random: Random(1))
    ..level = 9
    ..currentArea = 1;

  setUp(() => EventPass.debugEvent = EventPass.byId('onsen'));
  tearDown(() => EventPass.debugEvent = null);

  ProductDetails pd(String id) => ProductDetails(
    id: id,
    title: id,
    description: '',
    price: '₩${Offers.krw[id]}',
    rawPrice: Offers.krw[id]!.toDouble(),
    currencyCode: 'KRW',
  );

  test('값: 하나를 쓰면 다른 하나가 2,000원 싸다', () {
    expect(Offers.krw[Offers.eventPass], 4900);
    expect(Offers.krw[Offers.eventPassDuo], 4900 - 2000);
    expect(Offers.krw[Offers.passMonth], 5900 - 2000);
    expect(
      Offers.ids,
      containsAll([Offers.eventPass, Offers.eventPassDuo, Offers.passMonth]),
    );
  });

  test('정원 패스를 쓰면 할인 상품, 스토어에 없으면 제값 상품을 판다', () {
    final b = BillingService();
    b.offerProducts[Offers.eventPass] = pd(Offers.eventPass);
    expect(b.eventPassSku(withGarden: false), Offers.eventPass);
    expect(b.eventPassSku(withGarden: true), Offers.eventPass);
    b.offerProducts[Offers.eventPassDuo] = pd(Offers.eventPassDuo);
    expect(b.eventPassSku(withGarden: true), Offers.eventPassDuo);
    expect(b.eventPassSku(withGarden: false), Offers.eventPass);
  });

  test('제값에 산 이벤트 패스 하나에 정원 패스 할인은 한 번뿐', () {
    final g = make();
    expect(g.currentEvent, isNotNull);
    expect(g.passMonthOffer, isFalse);
    g.grantEventPass();
    expect(g.passMonthOffer, isTrue);
    g.grantPassMonth();
    expect(g.passActive, isTrue);
    expect(g.passLeft.inDays, inInclusiveRange(29, 30));
    // 30일이 끝나도 다시 뜨지 않는다
    g.passUntil = g.now.subtract(const Duration(days: 1));
    expect(g.passActive, isFalse);
    expect(g.passMonthOffer, isFalse);
  });

  test('할인으로 산 이벤트 패스는 정원 패스 할인을 다시 주지 않는다', () {
    final g = make()..adFree = true;
    expect(g.eventPassDuoOffer, isTrue);
    g.grantEventPass(duo: true);
    expect(g.hasEventPass, isTrue);
    expect(g.eventPassDuoOffer, isFalse);
    g.adFree = false;
    expect(g.passMonthOffer, isFalse);
  });

  test('이벤트가 지나면 할인도 끝난다', () {
    final g = make()..grantEventPass();
    expect(g.passMonthOffer, isTrue);
    EventPass.debugEvent = EventPass.byId('cocoa');
    expect(g.currentEvent?.id, 'cocoa');
    expect(g.passMonthOffer, isFalse);
  });

  test('환불은 그 주문이 준 것만 거둔다', () {
    final g = make()..grantEventPass();
    g.notePassOrder('GPA.ev');
    g.grantPassMonth();
    // 이벤트 패스 환불: 정원 패스 30일은 그대로
    expect(g.revokePurchase('GPA.ev', Offers.eventPass, 0), isTrue);
    expect(g.hasEventPass, isFalse);
    expect(g.passActive, isTrue);
    // 정원 패스 30일 환불
    expect(g.revokePurchase('GPA.gp', Offers.passMonth, 0), isTrue);
    expect(g.passActive, isFalse);
    // 할인 상품으로 산 이벤트 패스도 똑같이 거둔다
    final h = make()..adFree = true;
    h.grantEventPass(duo: true);
    h.notePassOrder('GPA.duo');
    expect(h.revokePurchase('GPA.duo', Offers.eventPassDuo, 0), isTrue);
    expect(h.hasEventPass, isFalse);
  });

  test('정원 패스 7일이 남아 있을 때 30일을 돌려받으면 7일은 남는다', () {
    final g = make()..grantEventPass();
    g.grantPassMonth();
    g.grantStarter();
    expect(g.passLeft.inDays, inInclusiveRange(36, 37));
    g.revokePurchase('GPA.gp', Offers.passMonth, 0);
    expect(g.passLeft.inDays, inInclusiveRange(6, 7));
  });

  test('새싹 묶음을 환불해도 따로 산 30일은 남는다', () {
    final g = make()..grantEventPass();
    g.grantPassMonth();
    g.grantStarter();
    g.revokePurchase('GPA.st', Starter.productId, Starter.gems);
    expect(g.passLeft.inDays, inInclusiveRange(29, 30));
  });

  test('저장하고 불러와도 할인과 산 횟수가 남는다', () {
    final g = make()..grantEventPass();
    final h = GameState(random: Random(1))..loadJson(g.toJson());
    expect(h.passMonthOffer, isTrue);
    h.grantPassMonth();
    final k = GameState(random: Random(1))..loadJson(h.toJson());
    expect(k.passMonths, 1);
    expect(k.passMonthOffer, isFalse);
    expect(k.passActive, isTrue);
  });

  test('다른 기기 저장에 빠진 결제를 다시 준다', () {
    final g = make();
    g.regrantPaid('GPA.a', Offers.eventPass, event: 'onsen');
    expect(g.passMonthOffer, isTrue);
    g.regrantPaid('GPA.b', Offers.passMonth);
    g.regrantPaid('GPA.b', Offers.passMonth);
    expect(g.passMonths, 1);
    // 이벤트가 지난 할인 패스는 낸 값만큼 다이아로
    final h = make();
    final before = h.gems;
    h.regrantPaid('GPA.c', Offers.eventPassDuo, event: 'cocoa');
    expect(h.gems - before, GameState.duoGemsInstead);
  });

  test('끝 알림은 사흘 안에, 이벤트마다 한 번', () {
    final g = make()..grantEventPass();
    final soon = g.passDealLeft <= const Duration(days: 3);
    expect(g.passMonthEndingDue, soon);
    g.markBigNotice('onsen:gpassLast');
    expect(g.passMonthEndingDue, isFalse);
  });
}
