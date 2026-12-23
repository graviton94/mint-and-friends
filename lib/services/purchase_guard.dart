import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'app_config.dart';

/// 환불된 결제 되돌리기 (D-066).
/// - 지급할 때 purchases/{주문번호} 에 uid · 상품 · 준 다이아를 남긴다.
/// - tool/refunds.py (매시간)가 Play 환불 목록과 맞춰 revocations/{uid}/items/{주문번호} 를 만든다.
/// - 앱은 접속할 때 그것을 읽어 되돌린다. 지우지는 못한다 (D-324): 반영한 주문번호는 저장(revokedOrders)이 기억한다.
class PurchaseGuard {
  PurchaseGuard._();
  static final instance = PurchaseGuard._();

  FirebaseFirestore get _db => FirebaseFirestore.instance;

  Future<void> record(
    String uid,
    String orderId,
    String product,
    int gems,
  ) async {
    if (orderId.isEmpty || orderId.length > 200 || orderId.contains('/'))
      return;
    try {
      await _db.collection('purchases').doc(orderId).set({
        'uid': uid,
        'product': product,
        'gems': gems,
        'at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('purchase record failed: $e');
    }
  }

  /// 되돌릴 결제들 (주문번호, 상품, 준 다이아).
  Future<List<(String, String, int)>> pending(String uid) async {
    try {
      final q = await _db
          .collection('revocations')
          .doc(uid)
          .collection('items')
          .limit(50)
          .get();
      return [
        for (final d in q.docs)
          (
            d.id,
            d.data()['product'] as String? ?? '',
            (d.data()['gems'] as num?)?.toInt() ?? 0,
          ),
      ];
    } catch (e) {
      debugPrint('revocations read failed: $e');
      return const [];
    }
  }

  /// 소모형 결제가 진짜인지 서버에 물어본다 (D-324). 로그인 전 · 오프라인 · 장애는 'unknown'.
  Future<String> verify(String product, String token) async {
    try {
      if (Firebase.apps.isEmpty || FirebaseAuth.instance.currentUser == null) {
        return 'unknown';
      }
      final r =
          await FirebaseFunctions.instanceFor(region: AppConfig.functionsRegion)
              .httpsCallable(
                'verifyPurchase',
                options: HttpsCallableOptions(
                  timeout: const Duration(seconds: 8),
                ),
              )
              .call<dynamic>({'product': product, 'token': token});
      final d = r.data;
      return d is Map ? '${d['result'] ?? 'unknown'}' : 'unknown';
    } catch (e) {
      debugPrint('purchase verify failed: $e');
      return 'unknown';
    }
  }
}
