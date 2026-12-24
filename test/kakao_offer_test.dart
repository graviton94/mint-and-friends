import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/auth_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 카카오 단추는 한국어에서만 (D-376).
class _Auth extends AuthService {
  @override
  bool get kakaoEnabled => true;
}

class _Off extends AuthService {
  @override
  bool get kakaoEnabled => false;
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final l10n = L10n.instance;
  tearDown(() => l10n.debugSetTables('en', {}));

  test('한국어에서만 보인다', () async {
    SharedPreferences.setMockInitialValues({});
    final auth = _Auth();
    await auth.init();
    for (final l in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
      l10n.debugSetTables(l, {});
      expect(auth.kakaoOffered, l == 'ko', reason: l);
    }
    l10n.debugSetTables('ko', {});
    expect(_Off().kakaoOffered, false);
  });

  test('카카오로 들어온 적이 있는 기기에서는 다른 언어에서도 남는다', () async {
    SharedPreferences.setMockInitialValues({'auth_used_kakao': true});
    final auth = _Auth();
    await auth.init();
    l10n.debugSetTables('en', {});
    expect(auth.kakaoOffered, true);
  });
}
