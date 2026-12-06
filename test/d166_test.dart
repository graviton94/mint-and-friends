import 'package:mint_and_friends/services/gift_watch.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('알린 적 없는 친구 선물만 고른다', () {
    final got = GiftWatch.fresh(
      [('a', 'gift', '토끼'), ('b', 'gift', '오리'), ('c', 'welcome', '')],
      {'a'},
    );
    expect(got, [('b', '오리')]);
  });
  test('제목: 한 명이면 이름, 여럿이면 몇 명', () {
    const one = '\u0001 님이 선물을 보냈어요', many = '친구 \u0002명이 선물을 보냈어요';
    expect(GiftWatch.title(['오리'], one, many), '오리 님이 선물을 보냈어요');
    expect(GiftWatch.title(['오리', '오리'], one, many), '오리 님이 선물을 보냈어요');
    expect(GiftWatch.title(['오리', '토끼'], one, many), '친구 2명이 선물을 보냈어요');
    expect(GiftWatch.title([''], one, many), '친구 1명이 선물을 보냈어요');
  });
  test('09~21시에만', () {
    expect(GiftWatch.inDay(DateTime(2026, 12, 6, 8, 59)), isFalse);
    expect(GiftWatch.inDay(DateTime(2026, 12, 6, 9)), isTrue);
    expect(GiftWatch.inDay(DateTime(2026, 12, 6, 21)), isFalse);
  });
}
