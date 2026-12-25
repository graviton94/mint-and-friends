// ignore_for_file: avoid_print
// 황금 씨앗 강화 점검: 여러 회차를 이어 플레이하며 재단장 간격 · 받는 씨앗 · 강화별 효과를 잰다.
// flutter test tool/seed_sim_test.dart --dart-define=POLICY=none|greedy|<SeedPerk 이름> --dart-define=DAYS=150
//
// 플레이 패턴은 balance_sim_test 와 같다 (하루 4번 × 12분). 재단장은 할 수 있게 되는 즉시.
// POLICY: none = 씨앗을 쓰지 않는다, greedy = 가장 싼 강화부터, <perk> = 그 강화에만 쏟는다.
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/tuning.dart';

import 'balance_sim_test.dart' show handMerge;

const policy = String.fromEnvironment('POLICY', defaultValue: 'none');
const days = int.fromEnvironment('DAYS', defaultValue: 150);

/// 재단장 시점: min = 되자마자, half = 받을 씨앗이 지금까지 받은 씨앗의 절반 이상일 때.
const renewRule = String.fromEnvironment('RENEW', defaultValue: 'min');

const sessions = [
  Duration(hours: 8),
  Duration(hours: 12, minutes: 30),
  Duration(hours: 18, minutes: 30),
  Duration(hours: 22),
];
const sessionLength = Duration(minutes: 12);

/// 씨앗 공식 비교용 (비우면 앱 기본값).
const power = String.fromEnvironment('POWER');
const base = String.fromEnvironment('BASE');

void main() => test('seed sim $policy', () {
  if (power.isNotEmpty) Tuning.seedPower = double.parse(power);
  if (base.isNotEmpty) Tuning.seedCoinBase = double.parse(base);
  sim();
});

void spend(GameState g) {
  if (policy == 'none') return;
  for (var guard = 0; guard < 500; guard++) {
    final options = SeedPerk.values.where((p) {
      if (!g.canBuyPerk(p)) return false;
      if (policy == 'greedy') return p != SeedPerk.autoBuy;
      return p.name == policy;
    }).toList();
    if (options.isEmpty) return;
    options.sort(
      (a, b) =>
          Renewal.of(a)
              .costAt(g.perkLv(a))
              .compareTo(Renewal.of(b).costAt(g.perkLv(b))),
    );
    g.buyPerk(options.first);
  }
}

void sim() {
  final start = DateTime(2026, 3, 1);
  var now = start;
  final g = GameState(random: Random(7), clock: () => now);
  final runs = <String>[];
  var runStartDay = 0.0;
  var ads = 0;
  bool watch(AdKind k) {
    if (!g.canWatchAd(k)) return false;
    g.recordAd(k);
    ads++;
    return true;
  }

  for (var day = 0; day < days; day++) {
    var boosts = 0, bags = 0;
    if (day % 5 == 0) {
      final ups = UpgradeType.values
          .where((u) => g.lv(u) > 0)
          .map((u) => '${u.name.substring(0, min(5, u.name.length))}${g.lv(u)}')
          .join(' ');
      print(
        '  d$day r${g.renewCount} Lv${g.level} 구역${g.currentArea} 코인/시 ${g.incomePerHour.toStringAsExponential(1)} 잔고 ${g.coins.toStringAsExponential(1)} 등급${g.lv(UpgradeType.basketTier)} 다음등급 ${g.upgradeCost(UpgradeType.basketTier).toStringAsExponential(1)} 막힘 ${g.upgradeCapped(UpgradeType.basketTier)} 칸${g.unlockedCells.length} | $ups',
      );
    }
    for (final s in sessions) {
      now = DateTime(
        start.year,
        start.month,
        start.day,
      ).add(Duration(days: day)).add(s);
      final off = g.computeOffline();
      if (off != null) g.grantOffline(off);
      var t = 0.0, act = 0.0;
      while (t < sessionLength.inSeconds) {
        now = now.add(const Duration(milliseconds: 500));
        g.tick(0.5);
        t += 0.5;
        act += 0.5;
        if (act >= 1.5) {
          act = 0;
          if (g.tapSpawner() == TapResult.noEnergy &&
              g.isUnlocked(Feature.energyAd) &&
              watch(AdKind.energy)) {
            g.grantEnergyAd();
          }
          handMerge(g);
        }
        if (boosts < 2 &&
            g.isUnlocked(Feature.boost) &&
            !g.boostActive &&
            watch(AdKind.boost)) {
          g.grantBoost();
          boosts++;
        }
        if (bags < 2 &&
            g.isUnlocked(Feature.coinBag) &&
            g.coinBagAvailable &&
            watch(AdKind.coinBag)) {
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
        final slots = [
          for (var x = 0; x < Garden.slotsPerArea; x++)
            if (!g.placed.contains(x)) x,
        ]..sort((a, b) => g.decorCost(a).compareTo(g.decorCost(b)));
        if (slots.isNotEmpty) g.placeDecor(slots.first);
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
          if (!g.buyCell(locked.first) && ups.isNotEmpty)
            g.buyUpgrade(ups.first);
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
        if (g.canRenew &&
            (renewRule == 'min' ||
                g.renewSeedsPreview >=
                    max(Renewal.minSeeds, g.seedsTotal ~/ 2))) {
          final d = now.difference(start).inMinutes / 1440;
          final run = g.renewCount;
          final got = g.renew();
          runs.add(
            '$run회차: ${(d - runStartDay).toStringAsFixed(1).padLeft(5)}일 (누적 ${d.toStringAsFixed(1)}일)  Lv${g.level}  씨앗 +$got (총 ${g.seedsTotal})',
          );
          runStartDay = d;
          spend(g);
        }
      }
    }
  }
  final d = now.difference(start).inMinutes / 1440;
  print('=== POLICY $policy · RENEW $renewRule · $days일 ===');
  runs.forEach(print);
  print(
    '지금 ${g.renewCount}회차 ${(d - runStartDay).toStringAsFixed(1)}일째: 구역 ${g.currentArea}  바구니 등급 ${g.lv(UpgradeType.basketTier)}  Lv${g.level}  남은 씨앗 ${g.seeds}/${g.seedsTotal}  다음 씨앗 몫 +${g.renewSeedsPreview}',
  );
  print(
    '강화: ${g.seedPerks.entries.map((e) => '${e.key.name} ${e.value}').join(', ')}  광고 $ads',
  );
}
