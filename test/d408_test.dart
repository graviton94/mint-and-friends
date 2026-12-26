import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';

/// 업적 다시 짜기 (D-408): 고른 간격으로 끝없이, 새 업적 17가지, 옛 저장 옮기기.
void main() {
  late DateTime now;
  GameState make() => GameState(random: Random(3), clock: () => now);
  AchievementDef ach(String id) =>
      Achievements.all.firstWhere((d) => d.id == id);

  setUp(() => now = DateTime(2026, 12, 26, 12));

  test('끝없이 세는 업적은 간격이 벌어지지 않는다', () {
    for (final d in Achievements.all) {
      final every = d.every;
      if (every == null) continue;
      final t = d.tiers;
      for (var i = 1; i < t.length; i++) {
        expect(t[i] - t[i - 1], lessThanOrEqualTo(every), reason: '${d.id} $i');
      }
      if (d.cap == null) expect(t.length, AchievementDef.maxTiers);
    }
    // 합치기 1000만 번까지도 2만 번마다
    expect(ach('merges').tiers.last, greaterThan(1e7));
  });

  test('도달한 단계는 하나하나 센 것과 같다', () {
    for (final d in Achievements.all) {
      for (final i in {0, 1, d.tiers.length ~/ 2, d.tiers.length - 1}) {
        if (i >= d.tiers.length) continue;
        final v = d.tiers[i];
        expect(d.reached(v), i + 1, reason: d.id);
        expect(d.reached(v > 1e12 ? v * 0.99 : v - 1), i, reason: d.id);
      }
      expect(d.reached(0), 0, reason: d.id);
    }
  });

  test('모든 단계에 보상이 있고, 뒤 단계는 크기가 일정하다', () {
    final g = make();
    for (final d in Achievements.all) {
      for (var i = 0; i < min(300, d.tiers.length); i++) {
        final r = g.achievementReward(d, i);
        expect(r.coins, greaterThan(0), reason: '${d.id} $i');
        if (i >= 8) {
          expect(r.energy, 25);
          expect(r.stars, greaterThan(0));
          expect(r.gems, inInclusiveRange(1, 3));
        }
      }
    }
  });

  test('업적마다 갈래와 그림이 있다', () {
    expect(Achievements.all.length, 42);
    for (final g in AchGroup.values) {
      expect(
        Achievements.all.where((d) => d.group == g).length,
        greaterThanOrEqualTo(5),
        reason: g.name,
      );
    }
    for (final d in Achievements.all) {
      expect(IconText.resolve(d.icon), isNotNull, reason: d.id);
    }
    expect(IconText.resolve('landmark:0:6').path, Art.landmark(0, 6).path);
  });

  test('옛 저장: 안 받은 보상은 그대로, 새 업적은 한 단계만, 한 번만 옮긴다', () {
    final g = make();
    g.stats[Stat.merges] = 130000; // 옛 단계 11개 (…25000, 50000, 80000)
    g.stats[Stat.specials] = 2000;
    g.stats[Stat.adsWatched] = 1000; // 옛 단계 5개
    g.renewCount = 6;
    final j = g.toJson()..remove('achV');
    j['ach'] = {
      'merges': OldAchievements.reached('merges', 130000)! - 1,
      'adsWatched': 5,
    };
    final g2 = make()..loadJson(j);
    int due(String id) =>
        g2.achievementReached(ach(id)) - g2.achievementClaimedTiers(ach(id));
    expect(due('merges'), 1);
    expect(due('adsWatched'), 0);
    expect(due('specials'), 1);
    expect(due('renews'), 1);
    expect(due('cards'), 0);
    g2.claimAllAchievements();
    final g3 = make()..loadJson(g2.toJson());
    for (final d in Achievements.all) {
      expect(g3.achievementClaimable(d), isFalse, reason: d.id);
      expect(g3.achievementClaimedTiers(d), g2.achievementClaimedTiers(d));
    }
  });

  test('옛 단계 셈이 1.3.4 와 같다', () {
    expect(OldAchievements.reached('merges', 9), 0);
    expect(OldAchievements.reached('merges', 50000), 10);
    expect(OldAchievements.reached('merges', 80000), 11);
    expect(OldAchievements.reached('flowerLevel', 30), 22);
    expect(OldAchievements.reached('friends', 16), 7);
    expect(OldAchievements.reached('level', 104), 11);
    expect(OldAchievements.reached('level', 105), 12);
    expect(OldAchievements.reached('coinsEarned', 5000000 * 4), 8);
    expect(OldAchievements.reached('specials', 99), isNull);
  });

  test('아침에 들른 날은 하루에 한 번, 아침에만 센다', () {
    now = DateTime(2026, 12, 26, 7);
    final g = make()..tick(1);
    final n = g.stat(Stat.mornings);
    expect(n, 1);
    now = now.add(const Duration(hours: 1));
    g.tick(1);
    final g2 = make()..loadJson(g.toJson());
    g2.tick(1);
    expect(g2.stat(Stat.mornings), 1);
    now = DateTime(2026, 12, 27, 13);
    g2.tick(1);
    expect(g2.stat(Stat.mornings), 1);
    now = DateTime(2026, 12, 28, 9, 59);
    g2.tick(1);
    expect(g2.stat(Stat.mornings), 2);
  });

  test('함께 여행 보낸 친구 수는 가장 많았을 때를 센다', () {
    final g = make();
    g.currentArea = 7;
    g.level = 60;
    g.coins = 1e15;
    for (final f in Friends.all) {
      g.friends.add(f.id);
    }
    var sent = 0;
    for (var s = 0; s < g.tripSlotsList.length; s++) {
      for (final f in Friends.all) {
        final d = g.tripDests.firstOrNull;
        if (d != null && g.sendTrip(s, f.id, d.id)) {
          sent++;
          break;
        }
      }
    }
    expect(sent, greaterThan(0));
    expect(g.stat(Stat.tripTogether), sent);
    now = now.add(const Duration(days: 2));
    for (var s = 0; s < sent; s++) {
      g.claimTrip(s);
    }
    expect(g.stat(Stat.tripTogether), sent);
  });

  test('더 큰 부탁은 표시가 저장되고, 들어주면 센다', () {
    const o = Order(1, 'bori', Chain.flower, 3, 5, big: true);
    expect(Order.fromJson(o.toJson()).big, isTrue);
    expect(o.withStars(9).big, isTrue);
    final g = make();
    g.setTutorial(99);
    g.orders = [o];
    g.board[0] = Item(9001, Chain.flower, 3);
    expect(g.deliver(0), isTrue);
    expect(g.stat(Stat.bigOrders), 1);
  });
}
