import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

/// App Check (D-211): 서버 요청에 '진짜 우리 앱' 증명(Play Integrity)을 붙인다.
/// 콘솔에서 강제(enforce)를 켜기 전까지는 막지 않고 집계만 된다. 실패해도 게임은 그대로.
Future<void> activateAppCheck() async {
  if (kIsWeb || _done) return;
  _done = true;
  try {
    await FirebaseAppCheck.instance.activate(
      providerAndroid: kDebugMode
          ? const AndroidDebugProvider()
          : const AndroidPlayIntegrityProvider(),
    );
  } catch (e) {
    debugPrint('app check: $e');
  }
}

bool _done = false;
