import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/services/billing_service.dart';

/// 자릿수가 가장 긴 나라(인도네시아) 값으로 채운 상점 (시험용).
void fakeStore(BillingService b) {
  ProductDetails pd(String id, int krw) {
    final v = krw * 11;
    final s = '$v'.replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]}.',
    );
    return ProductDetails(
      id: id,
      title: id,
      description: '',
      price: 'Rp $s',
      rawPrice: v.toDouble(),
      currencyCode: 'IDR',
    );
  }

  b.starter = pd(Starter.productId, Starter.krw);
  b.product = pd('remove_ads_monthly', 5900);
  for (final e in Offers.krw.entries) {
    b.offerProducts[e.key] = pd(e.key, e.value);
  }
  for (final g in Gems.packs) {
    b.gemProducts[g.id] = pd(g.id, g.krw);
  }
}
