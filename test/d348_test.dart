import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';

/// D-348 진단 잔손질: 앞서간 시계에서 보낸 여행 · 자정을 넘긴 시장 광고.
void main() {
  final real = DateTime(2026, 12, 21, 10);
  var now = real;
  setUp(() => now = real);

  GameState make() {
    final g = GameState(random: Random(3), clock: () => now)
      ..renewCount = 3
      ..coins = 1e15;
    g.friends.addAll(['dubu', 'kwak', 'nabi']);
    return g;
  }

  test('앞서간 시계에서 보낸 여행은 시계를 바로잡으면 남은 시간만큼만 남는다', () {
    final g = make();
    now = real.add(const Duration(days: 30));
    expect(g.sendTrip(0, 'dubu', g.tripDests.first.id), isTrue);
    g.coinBagReadyAt = now.add(const Duration(hours: 1));
    now = now.add(const Duration(hours: 1));
    g.now;
    now = real.add(const Duration(hours: 1));
    g.now;
    final left = g.trips[0]!.end.difference(now);
    expect(left, Trips.length - const Duration(hours: 1));
    expect(g.coinBagReadyAt!.difference(now), Duration.zero);
  });

  test('시계가 앞서가기 전에 보낸 여행의 떠난 때는 그대로', () {
    final g = make();
    expect(g.sendTrip(0, 'dubu', g.tripDests.first.id), isTrue);
    final start = g.trips[0]!.start;
    now = real.add(const Duration(days: 30));
    g.now;
    now = real.add(const Duration(minutes: 5));
    g.now;
    expect(g.trips[0]!.start, start);
  });

  test('광고를 보는 사이 시장 진열이 바뀌어도 보던 물건을 준다 (한 번만)', () {
    final g = make();
    final seen = ShopOffer(Chain.flower, 5, 0, kind: 4);
    g.level = 9;
    g.offers[0] = ShopOffer(Chain.flower, 1, 0, kind: 4);
    expect(g.buyOffer(0, adWatched: true, expect: seen), BuyResult.ok);
    expect(g.board.whereType<Item>().any((i) => i.level == 5), isTrue);
    expect(g.offers.first.sold, isFalse);
    expect(g.buyOffer(0, adWatched: true, expect: seen), BuyResult.sold);
    // 광고가 아닌 물건은 바뀌면 팔지 않는다
    final coin = ShopOffer(Chain.flower, 3, 10);
    expect(g.buyOffer(0, expect: coin), BuyResult.sold);
  });
}
