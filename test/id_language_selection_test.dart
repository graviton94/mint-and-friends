import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'current and legacy Indonesian codes with saved preference precedence',
    () {
      expect(L10n.resolveLanguage(device: 'id'), 'id');
      expect(L10n.resolveLanguage(device: 'in'), 'id');
      expect(L10n.resolveLanguage(saved: 'in', device: 'en'), 'id');
      expect(L10n.resolveLanguage(saved: 'ja', device: 'id'), 'ja');
      expect(L10n.resolveLanguage(saved: 'unknown', device: 'id'), 'id');
      expect(L10n.resolveLanguage(device: 'zz'), 'en');
    },
  );

  testWidgets(
    'device selection loads the bundled table and a user override persists',
    (tester) async {
      SharedPreferences.setMockInitialValues({});
      final l10n = L10n.instance;
      addTearDown(() => l10n.debugSetTables('en', {}));
      await tester.runAsync(() async {
        await l10n.init(deviceLanguage: 'id');
        expect(l10n.lang, 'id');
        expect(l10n.t('start.tap'), 'Ketuk untuk mulai');
        expect(fmtDateTime(DateTime(2026, 12, 8, 5, 7)), '8/12 05:07');
        await l10n.setLanguage('ja');
        await l10n.init(deviceLanguage: 'id');
        expect(l10n.lang, 'ja');
        expect(fmtDateTime(DateTime(2026, 12, 8, 5, 7)), '12/8 05:07');
      });
    },
  );

  test('Indonesian UI does not show unverified Korean fallback prices', () {
    final l10n = L10n.instance;
    addTearDown(() => l10n.debugSetTables('en', {}));
    l10n.debugSetTables('id', {});
    expect(storePriceLabel('Rp19.000', '₩1,900'), 'Rp19.000');
    expect(storePriceLabel(null, '₩1,900'), '—');
    l10n.debugSetTables('ko', {});
    expect(storePriceLabel(null, '₩1,900'), '₩1,900');
  });
}
