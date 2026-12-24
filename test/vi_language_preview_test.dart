import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Vietnamese is available by default and respects saved locale', (
    t,
  ) async {
    SharedPreferences.setMockInitialValues({});
    final l10n = L10n.instance;
    addTearDown(() => l10n.debugSetTables('en', {}));
    await t.runAsync(() async {
      await l10n.init(deviceLanguage: 'vi');
      expect(
        L10n.supported.keys,
        unorderedEquals([
          ...['ko', 'en', 'ja', 'es', 'id', 'vi'],
          if (L10n.reviewLangs) ...['de', 'tr'],
        ]),
      );
      expect(l10n.lang, 'vi');
      expect(L10n.supported['vi'], 'Tiếng Việt');
      expect(l10n.t('start.tap'), 'Chạm để bắt đầu');
      expect(buildTheme().textTheme.bodyMedium?.fontFamily, 'NunitoVi');
      expect(fmtDateTime(DateTime(2026, 12, 8, 5, 7)), '8/12 05:07');
      expect(storePriceLabel(null, '₩1,900'), '—');
      expect(storePriceLabel('19.000 ₫', '₩1,900'), '19.000 ₫');
      expect(
        l10n.t('account.synced', {'time': '05:07'}),
        'Đã lưu lên đám mây · 05:07',
      );
      expect(
        l10n.t('offline.timeOf', {'time': '2 giờ', 'max': '4 giờ'}),
        'Đã tích lũy trong 2 giờ\nTối đa 4 giờ',
      );
      expect(
        l10n.t('energy.gems', {'n': 30, 'cost': 10}),
        '[[energy]]+30 · [[diamond]] 10',
      );
      expect(
        l10n.t('notifyAsk.quiet', {'end12': 10, 'start': 7}),
        'Không báo từ 10 giờ tối đến 7 giờ sáng',
      );
      await l10n.setLanguage('id');
      await l10n.init(deviceLanguage: 'vi');
      expect(l10n.lang, 'id');
      expect(buildTheme().textTheme.bodyMedium?.fontFamily, 'Jua');
    });
  });
}
