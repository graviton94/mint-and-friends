import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/prompt_service.dart';

void main() {
  final t0 = DateTime(2027, 1, 10, 12);

  test('알림 안내: 꺼진 사람만, 2주 간격, 4번까지', () {
    bool ask({bool on = false, int n = 0, DateTime? last}) =>
        Prompts.canAskNotify(enabled: on, count: n, last: last, now: t0);
    expect(ask(), isTrue);
    expect(ask(on: true), isFalse);
    expect(ask(n: 4), isFalse);
    expect(ask(n: 3, last: t0.subtract(const Duration(days: 14))), isTrue);
    expect(ask(n: 1, last: t0.subtract(const Duration(days: 13))), isFalse);
  });

  test('리뷰: 30일 간격, 6번까지, 첫날 전 · 결제 직후 · 오류 판은 쉰다', () {
    bool ask({
      int n = 0,
      DateTime? last,
      int days = 5,
      DateTime? paid,
      bool err = false,
    }) => Prompts.canAskReview(
      count: n,
      last: last,
      now: t0,
      daysPlayed: days,
      lastPurchase: paid,
      hadError: err,
    );
    expect(ask(), isTrue);
    expect(ask(n: 6), isFalse);
    expect(ask(n: 5, last: t0.subtract(const Duration(days: 30))), isTrue);
    expect(ask(n: 1, last: t0.subtract(const Duration(days: 29))), isFalse);
    expect(ask(days: 1), isTrue);
    expect(ask(days: 0), isFalse);
    expect(ask(paid: t0.subtract(const Duration(minutes: 10))), isFalse);
    expect(ask(paid: t0.subtract(const Duration(hours: 2))), isTrue);
    expect(ask(err: true), isFalse);
    expect(Prompts.reviewLevel(10), isFalse);
    expect(Prompts.reviewLevel(12), isTrue);
    expect(Prompts.reviewLevel(32), isTrue);
    expect(Prompts.reviewLevel(15), isFalse);
    expect(Prompts.reviewLevel(0), isFalse);
  });

  test('알림 고마움 선물: 계정당 한 번, 저장에 남는다', () {
    final g = GameState(random: Random(1));
    expect(g.grantNotifyThanks(20), isTrue);
    expect(g.grantNotifyThanks(20), isFalse);
    final m = g.mail.firstWhere((m) => m.id == 'notify-thanks');
    expect(m.reward.gems, 20);
    final g2 = GameState(random: Random(1))..loadJson(g.toJson());
    expect(g2.notifyThanked, isTrue);
    expect(g2.grantNotifyThanks(20), isFalse);
  });
}
