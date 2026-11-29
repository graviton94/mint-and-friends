import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// 소스 규칙 (D-139): 글이 잘리거나 '...' 으로 끝나는 화면은 상품에서 금지.
/// 칸이 좁으면 FitLine(조금 줄이고, 더 필요하면 나눔) · FitLine.oneLine · ProseText 를 쓴다.
void main() {
  test('lib/ 에 글 자르기(ellipsis · fade) 없음', () {
    final bad = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final lines = f.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (RegExp(r'TextOverflow\.(ellipsis|fade)').hasMatch(lines[i])) {
          bad.add('${f.path}:${i + 1}');
        }
      }
    }
    expect(bad, isEmpty, reason: '글이 잘리는 곳: FitLine 으로 바꿔 주세요');
  });
}
