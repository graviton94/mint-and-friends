import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 터키어 · 독일어 (D-375). 원어민 검수 전이라 출시 빌드에는 안 나오고,
/// `flutter test --dart-define=REVIEW_LANGS=true` 로 돌리면 화면 시험까지 두 언어를 포함한다.
Map<String, String> _load(String l) =>
    L10n.parse(File('assets/i18n/$l.json').readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final en = _load('en');
  final token = RegExp(r'\{\w+\}|\[\[[^\]]+\]\]');

  for (final l in ['tr', 'de']) {
    final t = _load(l);

    test('$l: 키 · 자리표시자 · 아이콘 · 줄 수가 영어와 같다', () {
      expect(t.keys.toSet(), en.keys.toSet());
      Set<String> marks(String s) => {
        for (final m in token.allMatches(s)) m[0]!,
      };
      expect([
        for (final k in en.keys)
          if (!marks(t[k]!).containsAll(marks(en[k]!)) ||
              !marks(en[k]!).containsAll(marks(t[k]!)) ||
              '\n'.allMatches(t[k]!).length != '\n'.allMatches(en[k]!).length)
            k,
      ], isEmpty);
    });

    test('$l: 빈 글은 24시간제의 오전 · 오후뿐이고, 한글이 섞이지 않는다', () {
      expect(
        {
          for (final e in t.entries)
            if (e.value.trim().isEmpty) e.key,
        },
        {'time.am', 'time.pm'},
      );
      expect([
        for (final e in t.entries)
          if (RegExp('[가-힣]').hasMatch(e.value)) e.key,
      ], isEmpty);
    });

    test('$l: 친구 이름은 영어 이름 그대로', () {
      for (final k in en.keys.where((k) => k.endsWith('.name'))) {
        if (k.startsWith('friend.')) expect(t[k], en[k], reason: k);
      }
    });

    test('$l: 같은 키를 두 번 쓰지 않는다', () {
      final raw = File('assets/i18n/$l.json').readAsStringSync();
      final keys = RegExp(
        r'^\s*"([^"]+)":',
        multiLine: true,
      ).allMatches(raw).length;
      expect(keys, (jsonDecode(raw) as Map).length);
    });

    test('$l: 다른 언어와 같은 게임 글꼴 (Jua, D-376)', () {
      expect(languageFont(l), 'Jua');
      expect(languageFontFallback(l), contains('NunitoVi')); // → ① ② ③
    });
  }

  test('검수 빌드에서만 고를 수 있다', () {
    for (final l in ['tr', 'de']) {
      expect(L10n.supported.containsKey(l), L10n.reviewLangs);
      expect(
        L10n.resolveLanguage(device: l),
        L10n.reviewLangs ? l : L10n.fallbackLang,
      );
    }
    expect(L10n.resolveLanguage(device: 'fr'), 'en');
    expect(L10n.resolveLanguage(saved: 'ko', device: 'de'), 'ko');
  });

  testWidgets('기기 언어로 시작하고, 직접 고른 언어는 다시 켜도 남는다', (t) async {
    if (!L10n.reviewLangs) return;
    final l10n = L10n.instance;
    addTearDown(() => l10n.debugSetTables('en', {}));
    await t.runAsync(() async {
      final at = DateTime(2026, 12, 8, 5, 7);
      for (final (l, date) in [('tr', '8.12 05:07'), ('de', '8.12. 05:07')]) {
        SharedPreferences.setMockInitialValues({});
        await l10n.init(deviceLanguage: l);
        expect(l10n.lang, l);
        expect(buildTheme().textTheme.bodyMedium?.fontFamily, 'Jua');
        expect(fmtDateTime(at), date);
        await l10n.setLanguage('es');
        await l10n.setLanguage(l);
        await l10n.init(deviceLanguage: 'ko'); // 다시 켬
        expect(l10n.lang, l);
        await l10n.setLanguage('ko');
        await l10n.init(deviceLanguage: l);
        expect(l10n.lang, 'ko');
      }
      SharedPreferences.setMockInitialValues({});
      await l10n.init(deviceLanguage: 'fr');
      expect(l10n.lang, 'en');
    });
  });
}
