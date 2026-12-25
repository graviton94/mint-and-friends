// ignore_for_file: avoid_print
// 이벤트 정원 장식값 시뮬레이션 (D-245): flutter test tool/event_garden_sim_test.dart
//
// balance_sim 과 같은 생활 패턴(하루 4번 × 12분). 1월 온천 이벤트 정원(E-01)을
// - none: 안 함 (기준)
// - daily: 하루 한 개만 (살 수 있으면 그날 첫 번째로)
// - greedy: 별이 되면 이벤트 장식부터
// 로 놀 때, 8칸을 며칠에 채우는지 · 본 구역 진도가 얼마나 늦어지는지 본다.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';

void main() => test('event garden sim', () {
  for (final start in [
    DateTime(2026, 11, 20), // 기존 유저 (한 달 넘게 함)
    DateTime(2026, 12, 18), // 2주쯤 한 유저
    DateTime(2026, 12, 28), // 막 시작한 유저 (두 번째 구역에 들어서면 열린다)
  ]) {
    print('=== 시작 ${start.month}/${start.day} ===');
    final base = run(start, 'none');
    for (final m in ['daily', 'greedy']) {
      final r = run(start, m);
      print(
        '$m: 기준 ${r.base}  값 ${r.costs}  완성 ${r.doneDay ?? '-'}  '
        '1/31 구역 ${r.area}(${r.placed}/8) Lv${r.level}  '
        '(안 할 때 구역 ${base.area}(${base.placed}/8) Lv${base.level}, 늦어짐 ${(base.progress - r.progress).toStringAsFixed(1)}칸)',
      );
      if (m == 'daily') print('  하루 번 별: ${r.earned.join(' ')}');
    }
  }
});

class Result {
  int base = 0, area = 0, placed = 0, level = 0;
  List<int> costs = [];
  final List<String> earned = [];
  String? doneDay;
  double get progress => area * 8.0 + placed;
}

const sessions = [
  Duration(hours: 8),
  Duration(hours: 12, minutes: 30),
  Duration(hours: 18, minutes: 30),
  Duration(hours: 22),
];

Result run(DateTime start, String mode) {
  var now = start;
  final g = GameState(random: Random(7), clock: () => now);
  final r = Result();
  final end = DateTime(2027, 2, 1);
  var day = start;
  while (day.isBefore(end)) {
    var boosts = 0, bags = 0, boughtEvent = false;
    for (final s in sessions) {
      now = day.add(s);
      if (!now.isBefore(end)) break;
      final off = g.computeOffline();
      if (off != null) g.grantOffline(off);
      // 그달 큰 알림을 본 것으로 (이벤트 정원이 기본 정원이 된다)
      final ev = g.currentEvent;
      if (ev != null) g.markEventNotice(ev.id);
      var t = 0.0, act = 0.0;
      while (t < 720) {
        now = now.add(const Duration(milliseconds: 500));
        g.tick(0.5);
        t += 0.5;
        act += 0.5;
        if (act >= 1.5) {
          act = 0;
          if (g.tapSpawner() == TapResult.noEnergy &&
              g.isUnlocked(Feature.energyAd) &&
              g.canWatchAd(AdKind.energy)) {
            g.recordAd(AdKind.energy);
            g.grantEnergyAd();
          }
          handMerge(g);
        }
        if (boosts < 2 &&
            g.isUnlocked(Feature.boost) &&
            !g.boostActive &&
            g.canWatchAd(AdKind.boost)) {
          g.recordAd(AdKind.boost);
          g.grantBoost();
          boosts++;
        }
        if (bags < 2 &&
            g.isUnlocked(Feature.coinBag) &&
            g.coinBagAvailable &&
            g.canWatchAd(AdKind.coinBag)) {
          g.recordAd(AdKind.coinBag);
          g.grantCoinBag();
          bags++;
        }
        for (final d in Achievements.all) {
          while (g.achievementClaimable(d)) {
            g.claimAchievement(d);
          }
        }
        if (g.unreadMail > 0) g.claimAllMail();
        for (var i = 0; i < g.orders.length; i++) {
          g.deliver(i);
        }
        // 이벤트 정원
        final eg = g.eventGardenActive;
        if (mode != 'none' &&
            eg != null &&
            (mode == 'greedy' || !boughtEvent)) {
          final free = [
            for (var x = 0; x < eg.decor.length; x++)
              if (!g.eventPlaced(eg.event).contains(x)) x,
          ];
          if (free.isNotEmpty) {
            final c = g.eventDecorCost(eg.event);
            if (g.placeEventDecor(eg.event, free.first)) {
              r.costs.add(c);
              r.base = g.eventBase(eg.event);
              boughtEvent = true;
              if (g.eventDone(eg.event)) {
                r.doneDay = '${now.month}/${now.day}';
              }
            } else if (mode == 'greedy') {
              continue; // 별을 모은다
            }
          }
        }
        final slots = [
          for (var x = 0; x < Garden.slotsPerArea; x++)
            if (!g.placed.contains(x)) x,
        ]..sort((a, b) => g.decorCost(a).compareTo(g.decorCost(b)));
        // daily: 오늘 이벤트 장식을 아직 못 샀으면 그 값만큼은 남겨 둔다
        final keep = mode == 'daily' && eg != null && !boughtEvent
            ? g.eventDecorCost(eg.event)
            : 0;
        if (slots.isNotEmpty && g.stars - g.decorCost(slots.first) >= keep) {
          g.placeDecor(slots.first);
        }
        if (g.landmarkDue) g.buildLandmark(g.currentArea);
        g.buildPath();
        final ups =
            UpgradeType.values
                .where(
                  (u) =>
                      !g.upgradeMaxed(u) &&
                      !g.upgradeFeatureLocked(u) &&
                      !g.upgradeCapped(u),
                )
                .toList()
              ..sort((a, b) => g.upgradeCost(a).compareTo(g.upgradeCost(b)));
        final locked = [
          for (var i = 0; i < GameConfig.cellCount; i++)
            if (!g.isCellOpen(i)) i,
        ];
        if (locked.isNotEmpty &&
            g.level >= g.nextCellLevel &&
            (ups.isEmpty || g.nextCellCost <= g.upgradeCost(ups.first) * 2)) {
          g.buyCell(locked.first);
        } else if (ups.isNotEmpty) {
          g.buyUpgrade(ups.first);
        }
        if (g.boardStuck) {
          var low = -1;
          for (var i = 0; i < g.board.length; i++) {
            final it = g.board[i];
            if (it != null &&
                !it.isBubble &&
                (low < 0 || it.level < g.board[low]!.level)) {
              low = i;
            }
          }
          if (low >= 0) g.sell(low);
        }
      }
    }
    if (day.isAfter(DateTime(2026, 12, 24)) &&
        day.isBefore(DateTime(2027, 1, 12))) {
      r.earned.add('${day.month}/${day.day}:${g.starDays[g.dayKey] ?? 0}');
    }
    day = day.add(const Duration(days: 1));
  }
  r
    ..area = g.currentArea
    ..placed = g.placed.length
    ..level = g.level;
  return r;
}

/// 손으로 합치기 1회 (자동 합치기는 처음 만드는 단계를 건너뛰니, 시뮬레이션은 같은 것 둘을 직접 겹친다).
void handMerge(GameState g) {
  if (g.autoMergeOnce()) return;
  final seen = <String, int>{};
  for (var i = 0; i < g.board.length; i++) {
    final it = g.board[i];
    if (GameConfig.isVault(i) || !g.isCellOpen(i)) continue;
    if (it == null || it.isBubble || it.special != 0) continue;
    if (it.level >= Chains.maxLevel(it.chain)) continue;
    final k = '${it.chain.index}-${it.level}';
    final j = seen[k];
    if (j != null) {
      g.move(j, i);
      return;
    }
    seen[k] = i;
  }
}
