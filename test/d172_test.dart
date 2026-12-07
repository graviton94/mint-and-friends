import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/services/gift_watch.dart';
import 'package:mint_and_friends/services/save_service.dart';
import 'package:mint_and_friends/services/social_service.dart';

void main() {
  test('선물 감시: 7일 넘게 안 열면 멈춘다', () {
    final now = DateTime(2027, 1, 10, 12);
    int ms(Duration d) => now.subtract(d).millisecondsSinceEpoch;
    expect(GiftWatch.idle(now, null), isFalse);
    expect(GiftWatch.idle(now, ms(const Duration(days: 6))), isFalse);
    expect(GiftWatch.idle(now, ms(const Duration(days: 8))), isTrue);
  });

  test('선물 감시: 표지가 바뀌었을 때만 목록을 읽는다', () {
    expect(GiftWatch.changed(null, null), isFalse); // 받은 선물 없음
    expect(GiftWatch.changed(1000, null), isTrue);
    expect(GiftWatch.changed(1000, 1000), isFalse);
    expect(GiftWatch.changed(2000, 1000), isTrue);
  });

  test('서버 비용 간격', () {
    expect(SaveService.cloudInterval, const Duration(minutes: 15));
    expect(SocialConfig.refreshGap, const Duration(minutes: 10));
    expect(
      SocialConfig.recommendPool,
      greaterThanOrEqualTo(SocialConfig.recommendShow * 3),
    );
  });
}
