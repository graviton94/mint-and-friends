import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

/// 게임 문구의 글자가 그 언어 글꼴에 들어 있는지 (D-318).
/// 일본어 글꼴은 쓰는 글자만 남겨 줄인 것이라, 새 글을 쓰면 다시 뽑아야 한다
/// (tool/font_ja_subset.py). 안 그러면 몇 글자만 다른 글꼴로 보인다.
Set<int> _chars(String file) {
  final d = ByteData.sublistView(File('assets/fonts/$file').readAsBytesSync());
  final out = <int>{};
  for (var i = 0; i < d.getUint16(4); i++) {
    final rec = 12 + i * 16;
    if (d.getUint32(rec) != 0x636D6170) continue; // cmap
    final cmap = d.getUint32(rec + 8);
    for (var t = 0; t < d.getUint16(cmap + 2); t++) {
      final sub = cmap + d.getUint32(cmap + 4 + t * 8 + 4);
      if (d.getUint16(sub) != 4) continue;
      final n = d.getUint16(sub + 6) ~/ 2;
      for (var s = 0; s < n; s++) {
        final end = d.getUint16(sub + 14 + s * 2);
        final start = d.getUint16(sub + 16 + n * 2 + s * 2);
        for (var c = start; c <= end && c < 0xFFFF; c++) {
          out.add(c);
        }
      }
    }
  }
  return out;
}

void main() {
  test('한글 · 가나 · 한자 · 라틴 글자가 언어 글꼴에 모두 있다', () {
    final jua = _chars('Jua.ttf');
    final ja = _chars('MochiyPopOne-ja.ttf');
    expect(jua.length, greaterThan(2000));
    final letter = RegExp(r'\p{L}', unicode: true);
    for (final (l, font) in [
      ('ko', jua),
      ('en', jua),
      ('ja', ja),
      ('es', jua),
      ('vi', jua),
      ('id', jua),
      ('de', jua),
      ('tr', jua),
    ]) {
      final all = (jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>).values.whereType<String>().join();
      final miss = {
        for (final c in all.runes)
          if (!font.contains(c) &&
              c > 0xBF && // ª º 는 기호라 빼 둔다
              letter.hasMatch(String.fromCharCode(c)))
            String.fromCharCode(c),
      };
      // 원본 글꼴에도 없는 글자는 Jua 로 보인다
      if (l == 'ja') miss.removeWhere((c) => jua.contains(c.runes.first));
      expect(miss, isEmpty, reason: l);
    }
  });

  test('베트남어 글자 134자가 모두 Jua 에 있다 (이름에 쓸 수 있게, D-400)', () {
    final jua = _chars('Jua.ttf');
    const all =
        'àáảãạăằắẳẵặâầấẩẫậèéẻẽẹêềếểễệìíỉĩịòóỏõọôồốổỗộơờớởỡợùúủũụưừứửữựỳýỷỹỵđ';
    expect({
      for (final c in '$all${all.toUpperCase()}'.runes)
        if (!jua.contains(c)) String.fromCharCode(c),
    }, isEmpty);
  });

  test('기호도 앱에 든 글꼴 어딘가에 있다 (폰마다 다른 모양 · 네모로 보이지 않게)', () {
    final all = _chars('Jua.ttf')
      ..addAll(_chars('MochiyPopOne-ja.ttf'))
      ..addAll(_chars('Nunito-Vietnamese.ttf'));
    for (final l in ['ko', 'en', 'ja', 'es', 'vi', 'id', 'de', 'tr']) {
      final text = (jsonDecode(
        File('assets/i18n/$l.json').readAsStringSync(),
      ) as Map<String, dynamic>).values.whereType<String>().join();
      expect(
        {
          for (final c in text.runes)
            // 이모지 자리는 그림으로 바뀐다
            if (c > 0x20 && c < 0x1F000 && !all.contains(c))
              String.fromCharCode(c),
        },
        isEmpty,
        reason: l,
      );
    }
  });
}
