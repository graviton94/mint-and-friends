// D-407: 코인을 챙겨 오는 여행은 언제나 낸 비용보다 많이 가져온다 (1배일 때는 낸 만큼만 돌아왔다)
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

void main() {
  test('코인 여행: 처음 3배, 이번 주에 또 가도 비용보다 많다', () {
    var now = DateTime(2027, 1, 5, 12);
    final g = GameState(random: Random(3), clock: () => now)
      ..level = 40
      ..renewCount = 3
      ..currentArea = 7
      ..earnRate = 8e9
      ..lifetimeCoins = 1e15
      ..coins = 1e14;
    final f = g.friends.first;
    void coinTurn(String d) =>
        g.tripGiftIx[d] = Trips.cycle.indexOf(TripGift.coins);
    var seen = 0;
    for (final a in g.tripDests) {
      coinTurn(a.id);
      final k = g.tripPopular(a.id) ? 2 : 1;
      expect(g.tripPreview(f, a.id).coins, closeTo(g.tripCost * 3 * k, 1));
      seen++;
    }
    expect(seen, greaterThan(3));

    // 한 번 다녀와 보면: 지갑이 비용을 빼고도 늘어 있다
    final d = g.tripDests.firstWhere((a) => !g.tripPopular(a.id)).id;
    coinTurn(d);
    final before = g.coins, cost = g.tripCost;
    expect(g.sendTrip(0, f, d), isTrue);
    now = now.add(Trips.length);
    expect(g.claimTrip(0)!.got.coins, greaterThan(cost * 2.9));
    expect(g.coins, greaterThan(before + cost * 1.9));

    // 같은 친구가 이번 주에 또 가면 절반이지만 그래도 남는다
    now = now.add(Trips.rest);
    coinTurn(d);
    expect(g.tripRepeat(f, d), TripRepeat.half);
    expect(g.tripPreview(f, d).coins, greaterThan(g.tripCost * 1.4));
  });

  test('앱 기본값과 원격 기본값이 같다', () {
    expect(Tuning.tripCoinReturn, 3.0);
    expect(Tuning.defaults['trip_coin_return'], Tuning.tripCoinReturn);
  });
}
