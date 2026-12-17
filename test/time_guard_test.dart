import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/time_guard.dart';

void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(5), clock: () => now);
  setUp(() {
    now = DateTime(2026, 1, 1, 12);
    Season.debug = 'winter';
  });
  tearDown(() {
    Season.debug = null;
    GameState.clockTrusted = null;
    TimeGuard.resetForTest();
  });

  test('시계를 크게 되돌리면 부스트 끝나는 시각도 같이 당겨진다', () {
    final g = make();
    g.now; // 마지막 본 시각 기록
    g.boosts[BoostKind.coins] = now.add(const Duration(hours: 1));
    now = now.subtract(const Duration(days: 10));
    g.now;
    expect(g.boosts[BoostKind.coins], DateTime(2025, 12, 22, 13));
    expect(g.boosted(BoostKind.coins), isTrue);
    // 다시 앞으로 돌려도 남은 시간이 늘지 않는다
    now = DateTime(2026, 1, 1, 12);
    expect(g.boosted(BoostKind.coins), isFalse);
  });

  test('서버 시각을 못 받으면 하루 초기화는 마지막 확인된 날의 다음 날까지만', () {
    var trusted = true;
    GameState.clockTrusted = () => trusted;
    final g = make();
    g.recordAd(AdKind.boost);
    expect(g.adsToday[AdKind.boost], 1);
    trusted = false;
    now = now.add(const Duration(days: 1));
    expect(g.adsLeft(AdKind.boost), GameConfig.adDailyCap[AdKind.boost]);
    g.recordAd(AdKind.boost);
    // 시계를 더 앞으로 돌려도 같은 날로 본다
    now = now.add(const Duration(days: 3));
    g.adsLeft(AdKind.boost);
    expect(g.adsToday[AdKind.boost], 1);
    // 서버 시각을 다시 받으면 정상
    trusted = true;
    g.adsLeft(AdKind.boost);
    expect(g.adsToday[AdKind.boost] ?? 0, 0);
  });

  test('TimeGuard: 기기 시계가 기준과 크게 다르면 기준 시각을 쓴다', () {
    expect(TimeGuard.trusted, isFalse);
    TimeGuard.anchor(DateTime.now().subtract(const Duration(days: 2)));
    expect(TimeGuard.trusted, isTrue);
    final t = TimeGuard.now();
    expect(DateTime.now().difference(t).inHours, greaterThanOrEqualTo(47));
    expect(TimeGuard.skewed, isTrue);
    TimeGuard.anchor(DateTime.now());
    expect(
      DateTime.now().difference(TimeGuard.now()).inSeconds.abs(),
      lessThan(2),
    );
  });

  test('오프라인 동안 찬 에너지도 패스 · 구독 상한까지 찬다', () {
    for (final sub in [false, true]) {
      final g = make();
      if (sub) {
        g.adFree = true;
      } else {
        g.passUntil = now.add(const Duration(days: 30));
      }
      g.energy = 0;
      g.lastSeen = now;
      now = now.add(const Duration(days: 2));
      g.computeOffline();
      expect(g.energyCap, GameConfig.energyCap + OrderQuota.passEnergyCap);
      expect(g.energy, g.energyCap);
      now = DateTime(2026, 1, 1, 12);
    }
  });
}
