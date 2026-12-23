import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/services/billing_service.dart';
import 'package:mint_and_friends/services/prompt_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

PurchaseDetails buy(String product, String id, PurchaseStatus status) =>
    PurchaseDetails(
      purchaseID: id,
      productID: product,
      verificationData: PurchaseVerificationData(
        localVerificationData: '',
        serverVerificationData: 'token-$id',
        source: 'google_play',
      ),
      transactionDate: '0',
      status: status,
    )..pendingCompletePurchase = true;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late List<String> completed, consumed;
  late List<GemPack> gems;
  late int starters;

  BillingService make() {
    final b = BillingService(
      complete: (p) async => completed.add(p.purchaseID!),
      consume: (p) async => consumed.add(p.purchaseID!),
    );
    b.onGems = gems.add;
    b.onStarter = () => starters++;
    return b;
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    completed = [];
    consumed = [];
    gems = [];
    starters = 0;
  });

  final pack = Gems.packs.first;

  test('복원(restored)으로 온 소모형 결제도 지급하고 소비한다', () async {
    final b = make();
    await b.handlePurchases([buy(pack.id, 'o1', PurchaseStatus.restored)]);
    await b.handlePurchases([
      buy(Starter.productId, 'o2', PurchaseStatus.restored),
    ]);
    expect(gems, [pack]);
    expect(starters, 1);
    expect(consumed, ['o1', 'o2']);
    expect(completed, ['o1', 'o2']);
  });

  test('같은 결제가 여러 번 와도 (앱을 다시 켜도) 한 번만 지급한다', () async {
    await make().handlePurchases([
      buy(pack.id, 'o1', PurchaseStatus.purchased),
    ]);
    await make().handlePurchases([buy(pack.id, 'o1', PurchaseStatus.restored)]);
    expect(gems, [pack]);
    expect(consumed, ['o1', 'o1']); // 소비는 다시 시도해도 괜찮다
  });

  test('대기(pending) 결제는 지급 · 소비하지 않고, 완료되면 지급한다', () async {
    final b = make();
    await b.handlePurchases([buy(pack.id, 'o1', PurchaseStatus.pending)]);
    expect(gems, isEmpty);
    expect(consumed, isEmpty);
    await b.handlePurchases([buy(pack.id, 'o1', PurchaseStatus.purchased)]);
    expect(gems, [pack]);
    expect(consumed, ['o1']);
  });

  test('게임이 연결되기 전에 온 결제는 연결될 때 지급한다', () async {
    final b = BillingService(
      complete: (p) async => completed.add(p.purchaseID!),
      consume: (p) async => consumed.add(p.purchaseID!),
    );
    await b.handlePurchases([buy(pack.id, 'o1', PurchaseStatus.restored)]);
    expect(consumed, isEmpty);
    b.onGems = gems.add;
    await pumpEventQueue();
    expect(gems, [pack]);
    expect(consumed, ['o1']);
  });

  group('서버 영수증 확인 (D-324)', () {
    test('진짜가 아니면 지급도 소비도 하지 않고, 방금 산 것만 알린다', () async {
      final b = make();
      final told = <String>[];
      b.verify = (product, token) async => 'invalid';
      b.onInvalid = told.add;
      await b.handlePurchases([buy(pack.id, 'f1', PurchaseStatus.purchased)]);
      await b.handlePurchases([buy(pack.id, 'f1', PurchaseStatus.restored)]);
      expect(gems, isEmpty);
      expect(consumed, isEmpty);
      expect(told, [pack.id]);
    });

    test('확인하지 못하면(장애 · 오프라인) 그대로 지급한다', () async {
      final b = make();
      b.verify = (_, _) async => 'unknown';
      await b.handlePurchases([buy(pack.id, 'u1', PurchaseStatus.purchased)]);
      b.verify = (_, _) async => throw StateError('down');
      await b.handlePurchases([buy(pack.id, 'u2', PurchaseStatus.purchased)]);
      expect(gems, [pack, pack]);
      expect(consumed, ['u1', 'u2']);
    });

    test('확인을 기다리는 사이 같은 결제가 또 와도 한 번만 지급한다', () async {
      final b = make();
      final gate = Completer<String>();
      var asked = 0;
      b.verify = (_, token) {
        asked++;
        expect(token, 'token-w1');
        return gate.future;
      };
      final first = b.handlePurchases([
        buy(pack.id, 'w1', PurchaseStatus.purchased),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await b.handlePurchases([buy(pack.id, 'w1', PurchaseStatus.restored)]);
      gate.complete('ok');
      await first;
      expect(asked, 1);
      expect(gems, [pack]);
      expect(consumed, ['w1']);
    });
  });

  test('에너지 창의 묶음은 하루 두 번까지 (D-325)', () async {
    expect(await Prompts.takeEnergyOffer('d1'), isTrue);
    expect(await Prompts.takeEnergyOffer('d1'), isTrue);
    expect(await Prompts.takeEnergyOffer('d1'), isFalse);
    expect(await Prompts.takeEnergyOffer('d2'), isTrue);
  });
}
