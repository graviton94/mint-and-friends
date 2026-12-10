import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/format.dart';

/// D-213: 칸 안 수입 표는 숫자 세 자리 이내 (레벨 표와 겹치지 않게).
void main() {
  test('fmtShort', () {
    expect(fmtShort(3.2), '3.2');
    expect(fmtShort(234), '234');
    expect(fmtShort(999.4), '999');
    expect(fmtShort(999.6), '1.0K');
    expect(fmtShort(1140), '1.1K');
    expect(fmtShort(6590), '6.6K');
    expect(fmtShort(9960), '10K');
    expect(fmtShort(70100), '70K');
    expect(fmtShort(135000), '135K');
    expect(fmtShort(999600), '1.0M');
    expect(fmtShort(2.5e9), '2.5B');
    for (var v = 1.0; v < 1e15; v *= 1.37) {
      final s = fmtShort(v).replaceAll(RegExp(r'[A-Za-z]'), '');
      expect(s.replaceAll('.', '').length, lessThanOrEqualTo(3), reason: '$v');
    }
  });
}
