import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/services/gift_watch.dart';
import 'package:mint_and_friends/services/notify_service.dart';

/// 알림 시간 문구가 실제 로직과 맞는지 (D-174): 문구에 숫자를 직접 쓰지 않고
/// NotifyService 의 시간을 받아 쓰는지, 채운 결과가 실제 시간과 같은지.
void main() {
  const keys = ['settings.notifyNote', 'notifyAsk.quiet'];
  const langs = ['ko', 'en', 'ja', 'es', 'de', 'tr'];

  String fill(String s, Map<String, Object> a) =>
      s.replaceAllMapped(RegExp(r'\{(\w+)\}'), (m) => '${a[m[1]] ?? m[0]}');

  for (final lang in langs) {
    test('알림 시간 문구 = 실제 시간: $lang', () {
      final d = jsonDecode(
        File('assets/i18n/$lang.json').readAsStringSync(),
      ) as Map<String, dynamic>;
      for (final k in keys) {
        final raw = d[k] as String;
        // 시간 숫자를 직접 쓰지 않는다 (코드가 바뀌면 문구가 어긋나므로)
        expect(
          raw.replaceAll(RegExp(r'\{\w+\}'), '').contains(RegExp(r'\d')),
          isFalse,
          reason: '$lang $k 에 숫자를 직접 썼어요: $raw',
        );
        expect(raw, contains('{start}'), reason: '$lang $k');
        expect(
          raw.contains('{end}') || raw.contains('{end12}'),
          isTrue,
          reason: '$lang $k',
        );
        final out = fill(raw, NotifyService.hoursArgs);
        expect(out.contains('{'), isFalse, reason: out);
      }
    });
  }

  test('채운 값이 실제 울리는 시간과 같다', () {
    final a = NotifyService.hoursArgs;
    final start = a['start'] as int, end = a['end'] as int;
    final end12 = a['end12'] as int;
    expect(end12 == end || end12 + 12 == end, isTrue);
    final day = DateTime(2027, 1, 10);
    for (var h = 0; h < 24; h++) {
      final t = day.add(Duration(hours: h));
      final quiet = h >= end || h < start;
      expect(NotifyService.inDay(t), !quiet, reason: '$h시');
      // 선물 알림(배경)도 같은 시간
      expect(GiftWatch.inDay(t), NotifyService.inDay(t), reason: '$h시');
    }
  });
}
