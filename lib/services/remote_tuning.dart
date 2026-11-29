import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';

import '../game/tuning.dart';

/// Firebase Remote Config 의 경제 변수를 Tuning 에 적용한다 (바이블 D-014).
/// 새로 받지 못하면(오프라인 · 시간 초과) 지난번에 받아 둔 값을 쓴다 (D-140: 예전에는 기본값으로 돌아가
/// 원격으로 연 과수원이 오프라인 시작에서 빠졌다). 그것도 없으면 기본값 — 게임은 멈추지 않는다.
class RemoteTuning {
  static Future<void> load() async {
    if (Firebase.apps.isEmpty) return;
    final FirebaseRemoteConfig rc;
    try {
      rc = FirebaseRemoteConfig.instance;
      await rc.ensureInitialized().timeout(const Duration(seconds: 5));
      await rc.setConfigSettings(
        RemoteConfigSettings(
          fetchTimeout: const Duration(seconds: 8),
          minimumFetchInterval: const Duration(hours: 1),
        ),
      );
      await rc.setDefaults(Tuning.defaults);
    } catch (_) {
      return; // 기본값 유지
    }
    try {
      await rc.fetchAndActivate().timeout(const Duration(seconds: 10));
    } catch (_) {
      // 받아 둔 값으로 계속
    }
    for (final key in Tuning.keys.keys) {
      try {
        final v = rc.getValue(key);
        if (v.source != ValueSource.valueRemote) continue;
        // 숫자가 아닌 값('abc' → 0)은 버린다. 한 키가 잘못돼도 나머지는 적용
        final n = num.tryParse(v.asString().trim());
        if (n != null) Tuning.apply(key, n);
      } catch (_) {}
    }
  }
}
