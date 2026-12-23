import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

/// D-334: 정원에 나오는 친구의 우선순위.
void main() {
  var now = DateTime(2027, 4, 1, 12);
  final area = Garden.byId('hot_spring');
  GameState make() {
    final g = GameState(random: Random(1), clock: () => now);
    g.friends.addAll([for (final f in Friends.all) f.id]);
    g.orders = [
      Order(1, 'dubu', Chain.flower, 4, 1),
      Order(2, 'kwak', Chain.flower, 4, 1),
      Order(3, 'nabi', Chain.flower, 4, 1),
    ];
    return g;
  }

  setUp(() => now = DateTime(2027, 4, 1, 12));

  test('8명까지: 부탁을 든 친구와 그 정원 친구는 늘 있다', () {
    final g = make();
    for (var h = 0; h < 50; h++) {
      now = now.add(const Duration(hours: 1));
      final s = g.gardenFriends(area, 8);
      expect(s.length, 8);
      expect(s, containsAll(['dubu', 'kwak', 'nabi', 'dalong']));
    }
  });

  test('옷을 입히고 키운 친구 셋은 언제나 나온다', () {
    final g = make();
    g.outfits['mochi'] = 'picnic';
    g.ownedOutfits.addAll(['mochi:picnic', 'mochi:winter', 'danpung:winter']);
    g.friendLevels.addAll({'mochi': 10, 'danpung': 40, 'pposong': 45});
    for (var h = 0; h < 200; h++) {
      now = now.add(const Duration(hours: 1));
      expect(
        g.gardenFriends(area, 8),
        containsAll(['mochi', 'danpung', 'pposong']),
      );
    }
  });

  test('레벨이 가장 낮은 친구는 언제나 나오고, 키우는 도중에 사라지지 않는다', () {
    final g = make();
    for (final f in Friends.all) {
      g.friendLevels[f.id] = 20;
    }
    g.friendLevels['bangul'] = 5;
    g.friendLevels['porong'] = 6;
    for (var h = 0; h < 200; h++) {
      now = now.add(const Duration(hours: 1));
      expect(g.gardenFriends(area, 8), contains('bangul'));
    }
    // 키워서 꼴찌를 벗어나도 이번 시간에는 그대로, 다음 시간부터 새 꼴찌
    g.friendLevels['bangul'] = 7;
    expect(g.gardenFriends(area, 8), contains('bangul'));
    now = now.add(const Duration(hours: 1));
    expect(g.gardenFriends(area, 8), contains('porong'));
  });

  test('레벨이 같으면 시간마다 돌아가며 한 명', () {
    final g = make();
    for (final f in Friends.all) {
      g.friendLevels[f.id] = 20;
    }
    g.friendLevels['bangul'] = 5;
    g.friendLevels['porong'] = 5;
    final seen = <String>{};
    for (var h = 0; h < 100; h++) {
      now = now.add(const Duration(hours: 1));
      final s = g.gardenFriends(area, 8);
      expect(s.contains('bangul') || s.contains('porong'), isTrue);
      if (!s.contains('porong')) seen.add('bangul');
      if (!s.contains('bangul')) seen.add('porong');
    }
    expect(seen, {'bangul', 'porong'});
  });

  test('나머지도 돌아가며 모두 나오고, 아끼는 친구가 더 자주 나온다', () {
    final g = make();
    // 꼴찌(두부)는 부탁을 들고 있어 추첨 자리가 하나 남는다.
    // 1 ~ 3등은 늘 나온다, 4등(보통보다 아끼는 친구)과 보통 친구를 비교
    for (final f in Friends.all) {
      g.friendLevels[f.id] = f.id == 'dubu' ? 1 : 10;
    }
    g.friendLevels.addAll({
      'mochi': 60,
      'danpung': 60,
      'pposong': 60,
      'porong': 55,
    });
    final seen = <String, int>{};
    for (var h = 0; h < 2000; h++) {
      now = now.add(const Duration(hours: 1));
      for (final f in g.gardenFriends(area, 8)) {
        seen[f] = (seen[f] ?? 0) + 1;
      }
    }
    for (final f in Friends.all) {
      expect(seen[f.id] ?? 0, greaterThan(20), reason: f.id);
    }
    expect(seen['porong']!, greaterThan(seen['bangul']! * 1.3));
  });

  test('같은 시간에는 그대로이고, 한 명이 빠져도 나머지는 바뀌지 않는다', () {
    final g = make();
    final a = g.gardenFriends(area, 8);
    now = now.add(const Duration(minutes: 20));
    expect(g.gardenFriends(area, 8), a);
    final gone = a.lastWhere(
      (f) => !['dubu', 'kwak', 'nabi', 'dalong'].contains(f),
    );
    g.friends.remove(gone);
    expect(g.gardenFriends(area, 8), containsAll(a.difference({gone})));
  });
}
