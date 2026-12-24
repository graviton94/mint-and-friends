import 'package:material_ui/material_ui.dart';

import '../i18n/l10n.dart';

import 'widgets/frame_box.dart';

/// 아트가 들어오기 전 임시 팔레트. 3~50대 대상: 큰 글씨, 높은 대비, 부드러운 색.
class Palette {
  static const bgTop = Color(0xFFE8F5E1);
  static const bgBottom = Color(0xFFCDE8C4);
  static const board = Color(0xFFF7F1E3);
  static const cell = Color(0xFFEDE3CC);
  static const cellAlt = Color(0xFFE6DABF);
  static const primary = Color(0xFF3E8E5A);
  static const accent = Color(0xFFF2A541);
  static const ad = Color(0xFF7B61C9);
  static const text = Color(0xFF2F3B2F);
  static const coin = Color(0xFFE0A100);
}

String languageFont(String language) => switch (language) {
  'ja' => 'MochiyPop',
  // Jua 에는 베트남어 성조가 없다 (독일어 · 터키어 글자는 D-376 에서 넣었다: tool/font_de_tr.py)
  'vi' => 'NunitoVi',
  _ => 'Jua',
};

List<String> languageFontFallback(String language) => switch (language) {
  'ja' => const ['Jua', 'NunitoVi'],
  'vi' => const ['Jua', 'MochiyPop'],
  _ => const ['MochiyPop', 'NunitoVi'], // ₩ ∞ 는 NunitoVi 에만 있다
};

/// 앱 글꼴을 붙인다 (언어별: 일본어 Mochiy Pop, 그 밖 Jua). 이미 정해져 있으면 그대로.
TextStyle appFontStyle(TextStyle s) {
  if (s.fontFamily != null) return s;
  final language = L10n.instance.lang;
  return s.copyWith(
    fontFamily: languageFont(language),
    fontFamilyFallback: languageFontFallback(language),
  );
}

ThemeData buildTheme() {
  // 일본어는 Mochiy Pop One 이 기본, 다른 언어는 Jua (서로 없는 글자는 상대 글꼴로)
  final language = L10n.instance.lang;
  final base = ThemeData(
    useMaterial3: true,
    fontFamily: languageFont(language),
    fontFamilyFallback: languageFontFallback(language),
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.primary,
      brightness: Brightness.light,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(
      bodyColor: Palette.text,
      displayColor: Palette.text,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: framedButton(
        FilledButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: buttonTextStyle,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        'button_green',
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: framedButton(
        OutlinedButton.styleFrom(minimumSize: const Size(48, 44)),
        'button_white',
      ),
    ),
  );
}
