import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/meta.dart';

/// D-314 첫날 에너지 선물 · 2일째 · 3일째 환영 쪽지.
void main() {
  var now = DateTime(2026, 12, 22, 10);
  GameState make() => GameState(random: Random(7), clock: () => now);
  setUp(() => now = DateTime(2026, 12, 22, 10));

  test('첫날 에너지가 바닥나면 두 번까지 광고 없이 +50', () {
    final g = make();
    g.tick(1);
    expect(g.firstPlayDay, isTrue);
    g.energy = 0;
    expect(g.freeRefillReady, isTrue);
    expect(g.lastFreeRefill, isFalse);
    expect(g.claimFreeRefill(), isTrue);
    expect(g.energy, GameConfig.firstDayRefillEnergy);
    expect(g.freeRefillReady, isFalse); // 에너지가 있으면 아님
    g.energy = 0;
    expect(g.lastFreeRefill, isTrue);
    expect(g.claimFreeRefill(), isTrue);
    g.energy = 0;
    expect(g.claimFreeRefill(), isFalse);
    // 저장해도 횟수는 남는다
    final g2 = make();
    expect(g2.loadJson(g.toJson()), isTrue);
    expect(g2.firstDayRefills, 2);
  });

  test('둘째 날부터는 첫날 선물이 없고, 2 · 3일째 환영 쪽지가 한 번씩', () {
    final g = make();
    g.tick(1);
    g.stats[Stat.spawns] = 30;
    now = now.add(const Duration(days: 1));
    g.tick(1);
    expect(g.firstPlayDay, isFalse);
    g.energy = 0;
    expect(g.freeRefillReady, isFalse);
    final d2 = g.mail.where((m) => m.id == 'beginner-2').toList();
    expect(d2.single.reward.gems, Beginner.day2.gems);
    now = now.add(const Duration(days: 1));
    g.tick(1);
    expect(g.mail.where((m) => m.id == 'beginner-3').length, 1);
    now = now.add(const Duration(days: 1));
    g.tick(1);
    expect(g.mail.where((m) => m.id.startsWith('beginner-')).length, 2);
  });

  test('첫날 거의 안 한 기기는 환영 쪽지를 받지 않는다', () {
    now = DateTime(2026, 12, 22, 10);
    final g = make();
    g.tick(1);
    now = now.add(const Duration(days: 1));
    g.tick(1);
    expect(g.mail.any((m) => m.id.startsWith('beginner-')), isFalse);
  });
}
