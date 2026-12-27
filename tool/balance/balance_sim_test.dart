// 밸런스 시뮬레이션 (14일, 플레이어 3유형). 실행: cp 후 flutter test, 또는 BALANCE_OUT=경로 BALANCE_DAYS=21
// ignore_for_file: avoid_print
// 밸런스 감사용 임시 시뮬레이션 (감사 후 삭제).
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/photo_cards.dart';
import 'package:mint_and_friends/game/trips.dart';
import 'package:mint_and_friends/game/tuning.dart';

class Profile {
  final String name;
  final List<double> sessionHours; // 하루 접속 시각
  final int sessionMin;
  final double tapsPerMin;
  final int starterGems;
  final bool spendGems;
  final bool buyStyles;
  final int seed;
  final bool focusZone; // 가장 새 바구니만 쓴다 (디자이너처럼)
  final bool boostAds;

  /// 고과금 수집가: 놓은 장식마다 특별 디자인을 바로 가진다 (D-046 비교용).
  final bool ownSpecial;
  const Profile(
    this.name,
    this.sessionHours, {
    this.sessionMin = 12,
    this.tapsPerMin = 27,
    this.starterGems = 0,
    this.spendGems = false,
    this.buyStyles = true,
    this.seed = 1,
    this.focusZone = false,
    this.boostAds = true,
    this.ownSpecial = false,
  });
  Profile withSeed(int s) => Profile(
    name,
    sessionHours,
    sessionMin: sessionMin,
    tapsPerMin: tapsPerMin,
    starterGems: starterGems,
    spendGems: spendGems,
    buyStyles: buyStyles,
    seed: s,
    focusZone: focusZone,
    boostAds: boostAds,
    ownSpecial: ownSpecial,
  );
}

class Acc {
  final Map<String, double> m = {};
  void add(String k, num v) => m[k] = (m[k] ?? 0) + v;
  double operator [](String k) => m[k] ?? 0;
}

class Sim {
  final Profile p;
  late GameState g;
  late DateTime now;
  final DateTime start = DateTime(2026, 3, 2); // 월요일
  final energyIn = Acc(); // 에너지 공급원
  final coinsIn = Acc(); // 코인 수입원
  final coinsOut = Acc(); // 코인 소비처
  final starsIn = Acc();
  int freeSpawns = 0, paidSpawns = 0;
  final Map<Chain, int> maxDay = {};
  final Map<Chain, int> spawnsBy = {for (final c in Chain.values) c: 0};
  final List<String> rows = [];
  final List<String> areaDay = []; // 구역 i+2 에 들어간 날.세션
  final List<int> pathWaits = []; // 구역마다 길을 놓기까지 기다린 플레이 분 (D-223)
  var pathWait = 0;
  int gifts = 0, sells = 0, maxMerges = 0, delivered = 0;
  int adsBoost = 0, adsOther = 0;
  final rng = Random(99);

  // ---- 회차 기록 (D-180): 벽(상한) · 재단장 가능 · 실제 재단장 시점과 그 사이 에너지 · 정체
  final List<String> runLog = [];
  int runStart = 0;
  double? capAt, renewableAt;
  int runPlay = 0, runAtCap = 0, runStall = 0, runNoE = 0, runFull = 0;
  int runSpawns = 0;
  int runSessions = 0, runBuySessions = 0, dryStreak = 0;
  final Map<String, int> stallWhy = {};

  /// 못 사는 이유 (1분마다): 바구니 등급이 레벨에 막힘 / 상한 / 코인 (다음 강화까지 수입 몇 시간).
  void sampleStall() {
    final t = UpgradeType.basketTier;
    final tierWhy = g.upgradeMaxed(t)
        ? 'tierMax'
        : g.upgradeRunCapped(t)
        ? 'tierCap'
        : g.level < g.upgradeLevelNeeded(t)
        ? 'tierLv'
        : 'tierCoin';
    var best = double.infinity;
    for (final u in UpgradeType.values) {
      if (g.upgradeFeatureLocked(u) ||
          g.upgradeMaxed(u) ||
          g.upgradeCapped(u)) {
        continue;
      }
      best = min(best, g.upgradeCost(u) / max(1, earnPerHour));
    }
    final b = best == double.infinity
        ? 'none'
        : best < 1
        ? '<1h'
        : best < 4
        ? '1-4h'
        : best < 12
        ? '4-12h'
        : '12h+';
    stallWhy[tierWhy] = (stallWhy[tierWhy] ?? 0) + 1;
    stallWhy['next:$b'] = (stallWhy['next:$b'] ?? 0) + 1;
  }

  late DateTime lastBuy = now;
  double dayF = 0;

  Sim(this.p) {
    now = start.add(Duration(hours: p.sessionHours.first.floor()));
    g = GameState(random: Random(p.seed), clock: () => now)
      ..tutorial = 99; // 튜토리얼 끝난 플레이어 (튜토리얼 중엔 행운 없음, D-101)
    // D-413: SIM_FX=1 첫날부터 이벤트 정원 효과 네 가지를 모두 가진 가장 센 경우
    if (Platform.environment['SIM_FX'] == '1') {
      g.effects.addAll(EventPass.giftEffects);
    }
    if (p.starterGems > 0) g.grantGems(p.starterGems);
    // 과금 유저 (D-181): 1년 내내 정원 패스
    if (p.spendGems) g.passUntil = start.add(const Duration(days: 400));
  }

  /// 호출 전후 차이로 에너지 · 코인 · 별 출처를 기록한다.
  T track<T>(String src, T Function() fn) {
    final e0 = g.energy, l0 = g.level, c0 = g.lifetimeCoins, s0 = g.stars;
    final sp0 = g.stat(Stat.energySpent);
    final r = fn();
    var lvE = 0;
    for (var l = l0 + 1; l <= g.level; l++) {
      lvE += Leveling.levelUpEnergy(l, 0);
    }
    final dE = g.energy - e0 + (g.stat(Stat.energySpent) - sp0) - lvE;
    if (dE != 0) energyIn.add(src, dE);
    if (lvE > 0) energyIn.add('levelUp', lvE);
    final dC = g.lifetimeCoins - c0;
    if (dC > 0) coinsIn.add(src, dC);
    final dS = g.stars - s0;
    if (dS > 0) starsIn.add(src, dS);
    return r;
  }

  /// 판 위 생산 수입의 사슬별 몫 (D-170: 사과가 수입을 다 먹지 않는지).
  String chainShare() {
    final m = {for (final c in Chain.values) c: 0.0};
    for (final it in g.board) {
      if (it == null) continue;
      m[it.chain] = m[it.chain]! + g.itemIncomePerSec(it);
    }
    final tot = m.values.fold(0.0, (a, b) => a + b);
    return [
      for (final c in Chain.values)
        '${c.name.substring(0, 2)}${(100 * m[c]! / max(1e-9, tot)).round()}%',
    ].join(' ');
  }

  void spend(String cat, double before) {
    final d = before - g.coins;
    if (d > 0) coinsOut.add(cat, d);
  }

  bool _ad(AdKind k) {
    if (!g.canWatchAd(k)) return false;
    g.recordAd(k);
    if (k == AdKind.boost) {
      adsBoost++;
    } else {
      adsOther++;
    }
    return true;
  }

  bool isOrderTarget(Item it) =>
      g.orders.any((o) => o.chain == it.chain && o.level == it.level);

  /// 같은 아이템 한 쌍씩 모두 합친다 (부탁에 걸린 단계는 하나 남긴다).
  void mergeAll() {
    for (var guard = 0; guard < 60; guard++) {
      final groups = <String, List<int>>{};
      for (var i = 0; i < g.board.length; i++) {
        final it = g.board[i];
        if (it == null || it.isBubble || !g.isCellOpen(i)) continue;
        if (it.level >= Chains.maxLevel(it.chain)) continue;
        groups.putIfAbsent('${it.chain.index}-${it.level}', () => []).add(i);
      }
      var did = false;
      final keys = groups.keys.toList()..sort();
      for (final k in keys) {
        final c = groups[k]!;
        final it = g.board[c.first]!;
        // 부탁 대상이면 1개는 남긴다 (3개 이상일 때만 합침)
        final need = isOrderTarget(it) ? 3 : 2;
        if (c.length >= need) {
          track('merge', () => g.move(c[1], c[0]));
          did = true;
          break;
        }
      }
      if (!did) return;
    }
  }

  // D-409: SIM_REROLL=low(별 적은 것부터) · high(별 많은 것부터) 부탁을 하루 SIM_REROLL_N 번 바꾼다
  static final String _reroll = Platform.environment['SIM_REROLL'] ?? '';
  static final int _rerollN =
      int.tryParse(Platform.environment['SIM_REROLL_N'] ?? '') ?? 3;
  int rerolled = 0;
  void rerollOrders() {
    if (_reroll.isEmpty || g.tutorial < 99) return;
    // 날이 바뀌었으면 여기서 0 으로 (freeRerollsLeft 가 하루를 굴린다)
    if (g.freeRerollsLeft < 0 || g.rerollsToday >= _rerollN) return;
    // 한 번에 하나씩 (부르는 곳이 접속 중에 되풀이한다)
    final can = [
      for (var i = 0; i < g.orders.length; i++)
        if (!g.canDeliver(i) && g.orderGivesStars(g.orders[i])) i,
    ]..sort((a, b) => g.orders[a].stars.compareTo(g.orders[b].stars));
    if (can.isEmpty) return;
    g.refreshOrder(_reroll == 'low' ? can.first : can.last);
    rerolled++;
  }

  void deliverAll() {
    for (var again = true; again;) {
      again = false;
      for (var i = 0; i < g.orders.length; i++) {
        if (track('order', () => g.deliver(i))) {
          delivered++;
          again = true;
          break;
        }
      }
    }
  }

  /// 최고 단계: 하트가 덜 찬 친구에게 선물 (코인 · 하트), 모두 찼으면 별 30.
  void handleMax() {
    for (var i = 0; i < g.board.length; i++) {
      final it = g.board[i];
      if (it == null || !g.isMaxItem(it)) continue;
      final gf = g.giftableFriends;
      final to = gf.isNotEmpty ? gf.first : g.friends.first;
      if (track('gift', () => g.giftMaxItem(i, to))) gifts++;
    }
  }

  void freeSpace() {
    // 판이 꽉 차면 부탁과 상관없는 가장 낮은 아이템을 판다
    if (!g.boardFull) return;
    var low = -1;
    for (var i = 0; i < g.board.length; i++) {
      final it = g.board[i];
      if (it == null || it.isBubble || !g.isCellOpen(i) || isOrderTarget(it)) {
        continue;
      }
      if (low < 0 || it.level < g.board[low]!.level) low = i;
    }
    if (low >= 0 && track('sell', () => g.sell(low)) != null) sells++;
  }

  void buyStuff() {
    for (var guard = 0; guard < 50; guard++) {
      final cands = <(double, String, void Function())>[];
      for (final t in UpgradeType.values) {
        if (g.canBuyUpgrade(t)) {
          cands.add((g.upgradeCost(t), 'up:${t.name}', () => g.buyUpgrade(t)));
        }
      }
      if (g.level >= g.nextCellLevel && g.coins >= g.nextCellCost) {
        for (var c = 0; c < GameConfig.coinCells; c++) {
          if (!g.isCellOpen(c)) {
            cands.add((g.nextCellCost, 'cell', () => g.buyCell(c)));
            break;
          }
        }
      }
      for (final f in g.friends) {
        if (g.canLevelFriend(f)) {
          cands.add((g.friendLevelCost(f), 'friend', () => g.levelFriend(f)));
        }
      }
      if (p.ownSpecial) {
        for (var a = 0; a <= g.currentArea; a++) {
          for (var s = 0; s < Garden.slotsPerArea; s++) {
            if (g.isPlaced(a, s)) g.ownedStyles.add('$a:$s:2');
          }
        }
      }
      if (p.buyStyles) {
        for (var a = 0; a <= g.currentArea; a++) {
          for (var s = 0; s < Garden.slotsPerArea; s++) {
            if (g.isPlaced(a, s) && !g.ownsStyle(a, s, 1)) {
              final c = g.styleCost(a, s);
              if (g.coins >= c) {
                cands.add((c, 'style', () => g.setStyle(a, s, 1)));
              }
            }
          }
        }
      }
      // 랜드마크 (D-048): 별이 남으면 세우고, 레벨업은 코인
      for (var a = 0; a < Landmarks.ids.length; a++) {
        if (g.placed.length == Garden.slotsPerArea || a < g.currentArea) {
          g.buildLandmark(a);
        }
        if (g.canUpgradeLandmark(a)) {
          cands.add((
            g.landmarkCost(a),
            'landmark',
            () => g.upgradeLandmark(a),
          ));
        }
      }
      if (cands.isEmpty) return;
      cands.sort((a, b) => a.$1.compareTo(b.$1));
      final (cost, cat, fn) = cands.first;
      final before = g.coins;
      buys++;
      lastBuy = now;
      final grp = cat.startsWith('up:') ? 'upgrade' : cat;
      buysBy[grp] = (buysBy[grp] ?? 0) + 1;
      audit(cat, cost);
      if (cat == 'up:basketTier') {
        tierLog.add(
          'R${g.renewCount}:T${g.lv(UpgradeType.basketTier) + 1}@D${curDay + 1} ${(earnPerHour).toStringAsExponential(1)}/h cost ${cost.toStringAsExponential(1)}',
        );
      }
      fn();
      spend(grp, before);
    }
  }

  void market() {
    if (!g.dailyShopOpen) return;
    final offs = g.offers;
    for (var i = 0; i < offs.length; i++) {
      final o = offs[i];
      if (o.sold) continue;
      if (o.kind == 1 || o.kind == 2) {
        final before = g.coins;
        if (g.buyOffer(i) == BuyResult.ok) spend('market', before);
      }
    }
  }

  // D-414: SIM_BEDS=some(다음 장식을 못 놓을 때, 그 값의 5% 안쪽이면) · all(별이 있을 때마다)
  static final String _beds = Platform.environment['SIM_BEDS'] ?? '';
  int bedStars = 0, bedSteps = 0;

  void growBeds() {
    if (_beds.isEmpty) return;
    final next = g.nextDecorCost;
    for (var a = 0; a < g.currentArea; a++) {
      if (!g.bedsOpen(a)) continue;
      for (var s = 0; s < Garden.slotsPerArea; s++) {
        final c = g.bedCost(a, s);
        if (c == null) continue;
        if (_beds == 'some' && (next == null || c > next * 0.05)) continue;
        if (!g.growBed(a, s)) continue;
        bedStars += c;
        bedSteps++;
      }
    }
  }

  void placeDecor() {
    for (var s = 0; s < Garden.slotsPerArea; s++) {
      if (g.canPlace(s)) {
        track('decor', () => g.placeDecor(s));
        return placeDecor();
      }
    }
    growBeds();
    // 장식 다음은 랜드마크 (D-394)
    if (g.landmarkDue) {
      track('decor', () => g.buildLandmark(g.currentArea));
    }
    // 다 꾸민 구역: 별을 모아 길 (D-223). 기다린 플레이 시간(분)을 남긴다
    if (g.areaFull) {
      pathWait += 5;
      if (g.buildPath()) {
        pathWaits.add(pathWait ~/ 60);
        pathWait = 0;
      }
    }
  }

  void housekeeping() {
    track('checkIn', () => g.claimCheckIn());
    track('mail', () => g.claimAllMail());
    // D-408: 업적이 날마다 몇 단계 · 무엇을 얼마나 주는지 (코인은 그때 수입 몇 분치)
    int tiers() => g.achClaimed.values.fold(0, (a, n) => a + n);
    final had = tiers();
    late Reward ach;
    track('achievement', () => ach = g.claimAllAchievements());
    final w = achWeek.putIfAbsent(curDay ~/ 7, () => List.filled(5, 0.0));
    w[0] += tiers() - had;
    w[1] += ach.coins / max(1, g.hourlyIncome) * 60;
    w[2] += ach.energy;
    w[3] += ach.stars;
    w[4] += ach.gems;
    if (const [13, 29, 44, 59, 89].contains(curDay)) {
      achStats[curDay + 1] = {
        for (final d in Achievements.all)
          d.id: g.achievementValue(d),
      };
    }
    g.claimAllBookRows(); // 도감 줄 보상 (D-158)
    trips();
  }

  final Map<int, List<double>> achWeek = {};
  final Map<int, Map<String, num>> achStats = {};

  // ---- 친구 여행 (D-298): 접속할 때마다 받고, 빈 자리에 보낸다
  int tripSends = 0, tripRecalls = 0;
  double tripCostSum = 0, tripCoinBack = 0;
  final List<String> tripCards = [];
  final Map<int, double> tripCostByDay = {};
  final Map<int, double> tripRatio = {}, tripHourly = {};
  void trips() {
    if (!g.tripsOpen) return;
    tripRatio[curDay] = max(
      tripRatio[curDay] ?? 0,
      g.coins / max(1, g.tripCost),
    );
    tripHourly[curDay] = g.incomePerHour;
    for (var i = 0; i < g.tripSlotsList.length; i++) {
      final t = g.trips[i];
      if (t != null && t.done(g.now)) {
        final r = g.claimTrip(i)!;
        tripCoinBack += r.got.coins;
        if (r.card case final c?)
          tripCards.add(
            'D${curDay + 1}:${(c as PhotoCard).grade.index}:${Postcard.score(r.used)}',
          );
      }
    }
    // 계획형: 이번 주 처음인 (친구, 여행지) 중 엽서 차례 > 인기 > 그 밖. 친구는 돌아가며
    for (var i = 0; i < g.tripSlotsList.length; i++) {
      if (g.trips[i] != null) continue;
      if (g.coins < g.tripCost * 1.2) return;
      final fs = [
        for (final f in g.friends.toList()..sort())
          if (g.tripFree(f)) f,
      ];
      if (fs.isEmpty) return;
      // D-306: 게임 안 추천(친구 × 여행지)을 그대로 따른다
      // 추천이 없으면 이번 주 처음인 아무 짝
      final coin = Platform.environment['SIM_TRIP_COIN'] == '1'
          ? [
              for (final f in fs)
                for (final a in g.tripDests)
                  if (g.tripPreview(f, a.id).coins > 0)
                    (friend: f, dest: a.id, c: g.tripPreview(f, a.id).coins),
            ]
          : const <({String friend, String dest, double c})>[];
      final top = coin.isEmpty
          ? null
          : coin.reduce((a, b) => b.c > a.c ? b : a);
      final rec =
          (top == null ? null : (friend: top.friend, dest: top.dest)) ??
          g.tripRecommend() ??
          [
            for (final f in fs)
              for (final a in g.tripDests)
                if (g.tripRepeat(f, a.id) == TripRepeat.fresh)
                  (friend: f, dest: a.id),
          ].firstOrNull;
      if (rec == null) return;
      final bf = rec.friend, bd = rec.dest;
      final c = g.tripCost;
      if (g.sendTrip(i, bf, bd)) {
        tripSends++;
        tripCostSum += c;
        tripCostByDay[curDay] = (tripCostByDay[curDay] ?? 0) + c;
      }
    }
  }

  /// 매 초 · 수시로 하는 광고 · 보너스.
  void ads(double sessionLeftSec) {
    // 에너지 광고 (에너지 < 20)
    if (g.energyAdAvailable && _ad(AdKind.energy)) {
      track('energyAd', () => g.grantEnergyAd());
    }
    // 부스트 광고: 에너지 절약을 세션 끝까지 덮게 쌓는다
    if (p.boostAds && g.isUnlocked(Feature.boost)) {
      while (g.boostLeft(BoostKind.energy).inSeconds < sessionLeftSec &&
          g.canAddBoostOf(BoostKind.energy) &&
          _ad(AdKind.boost)) {
        g.grantBoostAd(BoostKind.energy);
      }
    }
    if (g.isUnlocked(Feature.coinBag) &&
        g.coinBagAvailable &&
        _ad(AdKind.coinBag)) {
      track('coinBag', () => g.grantCoinBag());
    }
    if (g.visitorVisible) track('visitor', () => g.claimVisitor(withAd: true));
    for (var c = 0; c < g.board.length; c++) {
      final it = g.board[c];
      if (it != null && it.isBubble) g.popBubble(c);
    }
    // 부탁 한도 광고: 별 부탁이 끝난 친구에게
    if (g.quotaActive && g.orders.length < GameConfig.orderSlots) {
      for (final f in g.friends.toList()..sort()) {
        if (g.starOrdersLeft(f) <= 0 && _ad(AdKind.quota)) {
          g.grantQuotaAd(f);
          break;
        }
      }
    }
  }

  void heavyGems(double sessionLeftSec) {
    if (!p.spendGems) return;
    if (g.isUnlocked(Feature.boost) &&
        !g.boosted(BoostKind.energy) &&
        sessionLeftSec > 300 &&
        g.gems >= Boosts.gemCost[BoostKind.energy]!) {
      g.buyBoost(BoostKind.energy);
    }
    if (g.energy <= 0 &&
        !g.energyAdAvailable &&
        sessionLeftSec > 240 &&
        g.gems >= g.refillCost) {
      track('refill', () => g.buyEnergyRefill());
    }
  }

  int basketIdx = 0;
  bool basketReady(int b) {
    try {
      return (g as dynamic).basketReady(b) as bool;
    } on NoSuchMethodError {
      return true;
    }
  }

  void tap() {
    g.noteInput(); // 손으로 하는 중: 자동 정원 보너스 없음
    final open = g.openBaskets.where(basketReady).toList();
    if (open.isEmpty) open.add(0);
    if (p.focusZone) {
      g.selectBasket(open.last);
    } else {
      g.selectBasket(open[basketIdx % open.length]);
    }
    final sp0 = g.stat(Stat.energySpent);
    final r = track('tap', () => g.tapSpawner());
    if (r == TapResult.noEnergy) {
      runNoE++;
      g.claimFreeRefill(); // 첫날 에너지 선물 (D-314)
    }
    if (r == TapResult.boardFull) runFull++;
    if (r == TapResult.spawned) runSpawns++;
    if (r == TapResult.spawned) {
      if (g.stat(Stat.energySpent) == sp0) {
        freeSpawns++;
      } else {
        paidSpawns++;
      }
    }
    mergeAll();
    deliverAll();
    handleMax();
    if (r == TapResult.boardFull) freeSpace();
  }

  /// 세션 하나. 반환: 세션 동안 생성 수.
  int session(int day, double hour) {
    now = start.add(Duration(days: day, minutes: (hour * 60).round()));
    curDay = day;
    // BALANCE_OFFMAX=1: 오프라인 한도 강화를 그 레벨 최대까지 산 사람 기준 (D-212)
    if (Platform.environment['BALANCE_OFFMAX'] == '1' && g.level >= 8) {
      final d = Upgrades.of(UpgradeType.offlineCap);
      var n = 0;
      while (n < d.maxLevel && d.levelFor(n) <= g.level) {
        n++;
      }
      if (n > g.lv(UpgradeType.offlineCap))
        g.upgrades[UpgradeType.offlineCap] = n;
    }
    final off = track('offline', () => g.computeOffline());
    if (off != null) track('offline', () => g.grantOffline(off, doubled: true));
    housekeeping();
    final sp0 = freeSpawns + paidSpawns;
    final b0 = buys;
    final secs = p.sessionMin * 60;
    var acc = 0.0;
    for (var s = 0; s < secs; s++) {
      now = now.add(const Duration(seconds: 1));
      track('regen', () => g.tick(1));
      dayF = day + (hour * 3600 + s) / 86400;
      runPlay++;
      if (g.energy >= g.energyCap) runAtCap++;
      if (now.difference(lastBuy).inMinutes >= 30) {
        runStall++;
        if (s % 60 == 0) sampleStall();
      }
      if (capAt == null && g.upgradeRunCapped(UpgradeType.basketTier)) {
        capAt = dayF;
      }
      if (renewableAt == null && g.canRenew) renewableAt = dayF;
      final left = (secs - s).toDouble();
      ads(left);
      heavyGems(left);
      if (s % 60 == 0) basketIdx++;
      acc += p.tapsPerMin / 60;
      while (acc >= 1) {
        acc -= 1;
        tap();
      }
      if (s % 60 == 0) _earnLog.add((now, g.lifetimeCoins));
      if (s % 5 == 0) {
        mergeAll();
        deliverAll();
        handleMax();
        placeDecor();
        maybeRenew(day);
        buyStuff();
        if (s % 60 == 0) market();
        if (s % 60 == 30) rerollOrders();
        housekeeping();
      }
    }
    runSessions++;
    if (buys > b0) runBuySessions++;
    dryStreak = buys > b0 ? 0 : dryStreak + 1;
    while (areaDay.length < g.currentArea) {
      areaDay.add('${day + 1}.${p.sessionHours.indexOf(hour) + 1}');
    }
    for (final c in Chain.values) {
      if (!maxDay.containsKey(c) && g.highest[c]! >= Chains.maxLevel(c)) {
        maxDay[c] = day + 1;
      }
    }
    return freeSpawns + paidSpawns - sp0;
  }

  void runDays(int days, {void Function(int day)? afterDay}) {
    for (var d = 0; d < days; d++) {
      for (final h in p.sessionHours) {
        session(d, h);
      }
      rows.add(dayRow(d + 1));
      if (const [
        3,
        7,
        14,
        30,
        45,
        60,
        90,
        120,
        180,
        270,
        365,
      ].contains(d + 1)) {
        idleRows.add(idleProbe(d + 1));
      }
      afterDay?.call(d + 1);
    }
  }

  final List<String> idleRows = [];

  /// 화면 켜 둔 채 1시간 방치(자동 줄만 일함) vs 자동 없이 방치 vs 오프라인 1시간.
  /// 값 = 번 코인 + 판 가치 변화(초당 수입 증가분 × 1시간).
  String idleProbe(int day) {
    final saved = g.encode();
    (double, double, int) run(bool auto) {
      var t = now;
      final c = GameState(random: Random(5), clock: () => t);
      c.load(saved);
      if (!auto) {
        c.upgrades[UpgradeType.autoSpawn] = 0;
        c.upgrades[UpgradeType.autoMerge] = 0;
      }
      final l0 = c.lifetimeCoins, i0 = c.baseIncomePerSec;
      final s0 = c.stat(Stat.spawns);
      for (var k = 0; k < 3600; k++) {
        t = t.add(const Duration(seconds: 1));
        c.tick(1);
      }
      return (
        c.lifetimeCoins - l0,
        (c.baseIncomePerSec - i0) * 3600,
        c.stat(Stat.spawns) - s0,
      );
    }

    final (onC, onV, onS) = run(true);
    final (noC, noV, _) = run(false);
    var t = now;
    final o = GameState(random: Random(5), clock: () => t);
    o.load(saved);
    t = t.add(const Duration(hours: 1));
    final off = o.computeOffline()?.coins ?? 0;
    String f(double v) => v.toStringAsExponential(2);
    final e = g.lv(UpgradeType.energyRegen),
        sp = g.lv(UpgradeType.autoSpawn),
        m = g.lv(UpgradeType.autoMerge);
    final r1 = off > 0 ? (onC + onV) / off : 0;
    final r0 = off > 0 ? (noC + noV) / off : 0;
    return 'idle D$day R${g.renewCount} E$e S$sp M$m energy${g.energy} '
        'on=${f(onC)}+${f(onV)} spawns$onS | noAuto=${f(noC)}+${f(noV)} | offline=${f(off)} '
        '| on/off=${r1.toStringAsFixed(2)} noAuto/off=${r0.toStringAsFixed(2)}';
  }

  final List<String> renews = [];

  /// 재단장: 지금 받을 씨앗이 가진 씨앗의 절반(최소 3) 이상이면 한다 (흔한 환생 기준). 씨앗 강화는 싼 것부터.
  void maybeRenew(int day) {
    if (!g.canRenew) return;
    final n = g.renewSeedsPreview;
    // 게임의 '추천' 표시를 그대로 따른다: 씨앗이 절반 이상 · 30분 못 삼 · 회차 상한 (D-178/D-180)
    if (Platform.environment['SIM_RENEW'] == 'rec') {
      if (!g.renewRecommended) return;
    } else if (Platform.environment['SIM_RENEW'] == 'smart') {
      // 똑똑한 플레이어 (D-181): 추천이거나, 세 번 연속 살 게 없고 씨앗이 10% 이상 늘면
      if (!g.renewRecommended &&
          !(dryStreak >= 3 && n >= max(Renewal.minSeeds, g.seedsTotal ~/ 10))) {
        return;
      }
    } else if (n < max(Renewal.minSeeds, g.seedsTotal ~/ 2) &&
        !g.upgradeRunCapped(UpgradeType.basketTier)) {
      return;
    }
    final h = g.highest;
    String d(double? x) => x == null ? '-' : 'D${(x + 1).toStringAsFixed(1)}';
    String hr(int secs) => (secs / 3600).toStringAsFixed(1);
    runLog.add(
      'R${g.renewCount} D${runStart + 1}~${(dayF + 1).toStringAsFixed(1)} '
      'T${g.lv(UpgradeType.basketTier)}/${g.basketTierCap} 벽${d(capAt)} 가능${d(renewableAt)} '
      'f${h[Chain.flower]} s${h[Chain.snack]} t${h[Chain.tea]} d${h[Chain.stardust]} '
      '구역${g.currentArea + 1}(${g.placed.length}) 플레이${hr(runPlay)}h '
      '에너지꽉참${hr(runAtCap)}h 에너지부족탭$runNoE 판꽉참$runFull 생성$runSpawns '
      '산세션$runBuySessions/$runSessions '
      '30분+못삼${hr(runStall)}h 수입${earnPerHour.toStringAsExponential(1)}/h '
      'Lv${g.level} 다음등급Lv${g.upgradeLevelNeeded(UpgradeType.basketTier)} '
      '못삼이유${stallWhy.entries.map((e) => '${e.key}=${e.value}').join(',')}',
    );
    stallWhy.clear();
    final got = g.renew(withAd: true);
    renews.add('D${day + 1}:+$got');
    runStart = day;
    capAt = renewableAt = null;
    runPlay = runAtCap = runStall = runNoE = runFull = runSpawns = 0;
    runSessions = runBuySessions = dryStreak = 0;
    lastBuy = now;
    for (var guard = 0; guard < 50; guard++) {
      final c =
          [
            for (final d in Renewal.perks)
              if (g.canBuyPerk(d.perk)) d,
          ]..sort(
            (a, b) => a
                .costAt(g.perkLv(a.perk))
                .compareTo(b.costAt(g.perkLv(b.perk))),
          );
      if (c.isEmpty) break;
      g.buyPerk(c.first.perk);
    }
  }

  // ---- 경제 감사: 살 때 값이 '최근 24시간 실제 수입'의 몇 시간치인가
  final List<(DateTime, double)> _earnLog = [];

  /// 최근 24시간(게임 시각) 동안 번 코인 ÷ 24 = 시간당 실수입.
  double get earnPerHour {
    final cut = now.subtract(const Duration(hours: 24));
    final old = _earnLog.lastWhere(
      (e) => !e.$1.isAfter(cut),
      orElse: () => _earnLog.isEmpty ? (now, g.lifetimeCoins) : _earnLog.first,
    );
    final hrs = max(1.0, now.difference(old.$1).inMinutes / 60);
    return max(1.0, (g.lifetimeCoins - old.$2) / hrs);
  }

  static String bucket(int day) => day <= 7
      ? 'W1'
      : day <= 30
      ? 'M1'
      : day <= 90
      ? 'M3'
      : 'Y1';
  final Map<String, Map<String, List<double>>> auditH = {};
  int curDay = 0;
  void audit(String cat, double cost) {
    final h = cost / earnPerHour;
    auditH
        .putIfAbsent(cat, () => {})
        .putIfAbsent(bucket(curDay + 1), () => [])
        .add(h);
  }

  String auditReport() {
    String f(double h) => h < 1 / 60
        ? '${(h * 3600).toStringAsFixed(0)}s'
        : h < 1
        ? '${(h * 60).toStringAsFixed(1)}m'
        : '${h.toStringAsFixed(1)}h';
    final b = StringBuffer(
      'audit (cost in hours of real income; median [p10..p90] n):\n',
    );
    final keys = auditH.keys.toList()..sort();
    for (final k in keys) {
      final row = StringBuffer('  ${k.padRight(18)}');
      for (final bk in ['W1', 'M1', 'M3', 'Y1']) {
        final l = auditH[k]![bk];
        if (l == null || l.isEmpty) {
          row.write(' | $bk -');
          continue;
        }
        l.sort();
        double q(double p) => l[((l.length - 1) * p).round()];
        row.write(' | $bk ${f(q(.5))} [${f(q(.1))}..${f(q(.9))}] ${l.length}');
      }
      b.writeln(row);
    }
    return b.toString();
  }

  final List<String> tierLog = [];
  int buys = 0;
  final Map<String, int> buysBy = {};
  double _lastRate = 0;

  String dayRow(int day) {
    final rate = g.incomePerSec * 3600;
    final rateGrowth = _lastRate > 0 ? rate / _lastRate : 0;
    _lastRate = rate;
    final buyStr =
        'buys $buys ${buysBy.entries.map((e) => '${e.key}:${e.value}').join(',')} '
        'rate/h ${rate.toStringAsExponential(2)} x${rateGrowth.toStringAsFixed(2)} ';
    buys = 0;
    buysBy.clear();
    final earned = g.lifetimeCoins;
    final spent = coinsOut.m.values.fold(0.0, (a, b) => a + b);
    final funcSpent = spent - coinsOut['style'];
    final shares = coinsIn.m.entries.toList()
      ..sort((x, y) => y.value.compareTo(x.value));
    final totalIn = shares.fold(0.0, (a, e) => a + e.value);
    final shareStr = shares
        .take(5)
        .map((e) => '${e.key}${(100 * e.value / max(1, totalIn)).round()}%')
        .join(' ');
    final h = g.highest;
    final up = UpgradeType.values.map((t) => g.lv(t)).join('/');
    final fl = [for (final f in g.friends.toList()..sort()) g.friendLevel(f)];
    return 'D$day R${g.renewCount} seeds${g.seedsTotal} Lv${g.level} area${g.currentArea + 1}(${g.placed.length}/8) '
        'items f${h[Chain.flower]} s${h[Chain.snack]} t${h[Chain.tea]} d${h[Chain.stardust]} a${h[Chain.fruit]} '
        'coins earned ${earned.toStringAsExponential(2)} spent ${spent.toStringAsExponential(2)} '
        '(sink ${(100 * spent / max(1, earned)).round()}% func ${(100 * funcSpent / max(1, earned)).round()}%) '
        'bal ${g.coins.toStringAsExponential(2)} stars ${g.stars} gems ${g.gems} '
        'spawns paid $paidSpawns free $freeSpawns '
        'upg[$up] lm${[for (var a = 0; a < Landmarks.ids.length; a++) g.landmarkLevel(a)]} cells ${g.cellsPurchased} friends ${fl.join(',')} '
        'gifts $gifts sells $sells orders ${g.stat(Stat.orders)} | $buyStr| in: $shareStr'
        ' | board: ${chainShare()}';
  }

  String summary() {
    String fmt(Acc a) =>
        (a.m.entries.toList()..sort((x, y) => y.value.compareTo(x.value)))
            .map((e) => '${e.key}=${e.value.round()}')
            .join(' ');
    return [
      '== ${p.name} ==',
      ...rows,
      'areaEnter(2..): $areaDay',
      'pathWaitMin: $pathWaits',
      'maxDay: ${maxDay.map((k, v) => MapEntry(k.name, v))}',
      'renews(${renews.length}): ${renews.join(' ')}',
      'beds: steps=$bedSteps stars=$bedStars',
      'trips: sends=$tripSends cost=${tripCostSum.toStringAsExponential(2)} coinBack=${tripCoinBack.toStringAsExponential(2)} cards(${tripCards.length})=${tripCards.join(' ')}',
      'tripRatio(coins/cost, hourly): ${[for (final e in tripRatio.entries) 'D${e.key + 1}:${e.value.toStringAsFixed(2)}/${tripHourly[e.key]!.toStringAsExponential(1)}'].join(' ')}',
      if (_reroll.isNotEmpty) 'rerolled: $rerolled',
      'achWeek(tiers/coinMin/energy/stars/gems): ${[for (final e in achWeek.entries) 'W${e.key + 1}:${e.value.map((v) => v.round()).join('/')}'].join(' ')}',
      for (final e in achStats.entries) 'achStats D${e.key}: ${e.value}',
      'tripCostByDay: ${[for (final e in tripCostByDay.entries) 'D${e.key + 1}:${e.value.toStringAsExponential(1)}'].join(' ')}',
      'runs:',
      ...runLog,
      'landmarks: ${[for (var a = 0; a < Landmarks.ids.length; a++) g.landmarkLevel(a)]} charm=${g.landmarkCharm.toStringAsFixed(2)}',
      'decor: score=${g.decorScore.toStringAsFixed(1)} tiers=${[for (var a = 0; a < DecorSets.areas; a++) g.setTier(a)]} gm=${g.gardenMultiplier.toStringAsFixed(2)} cap=${g.energyCap} luck=${g.luckyChance.toStringAsFixed(3)}',
      'energyIn: ${fmt(energyIn)} | freeSpawns=$freeSpawns',
      'coinsIn: ${fmt(coinsIn)}',
      'coinsOut: ${fmt(coinsOut)}',
      'starsIn: ${fmt(starsIn)}',
      'ads: boost=$adsBoost other=$adsOther delivered=$delivered',
      auditReport(),
      'tiers: ${tierLog.take(40).join(' | ')}',
      ...idleRows,
    ].join('\n');
  }
}

const profA = Profile('A engaged free', [8, 12.5, 18, 22]);
const profC = Profile('C focus-zone (designer-like, 4x12min)', [
  8,
  12.5,
  18,
  22,
], focusZone: true);
// 가벼운 사용자 (D-212): 아침 · 밤 두 번, 오프라인 의존이 가장 크다
const profL = Profile('L light', [8, 21]);
const profN = Profile('A-noBoostAds', [8, 12.5, 18, 22], boostAds: false);
const profS = Profile('A-noStyles (coins only on functional sinks)', [
  8,
  12.5,
  18,
  22,
], buyStyles: false);
const profW = Profile('W whale-collector (A + all special designs)', [
  8,
  12.5,
  18,
  22,
], ownSpecial: true);
const profB = Profile(
  'B heavy',
  [7, 9, 11, 13, 15, 17, 19, 22],
  starterGems: 500,
  spendGems: true,
);

void main() {
  final out = Platform.environment['BALANCE_OUT'] ?? 'build/balance.txt';
  final days = int.tryParse(Platform.environment['BALANCE_DAYS'] ?? '') ?? 14;
  final buf = StringBuffer();

  setUp(() {
    Chains.ready = (_) => true; // 찻잎 · 별가루 그림은 assets 에 모두 있다
    Garden.ready = (_) => true;
    // D-170: SIM_ORCHARD 0 = 과수원 닫힘(지금), 1 = 과수원만 열림, 2 = 과수원 + 사과 상자
    final orchard =
        int.tryParse(Platform.environment['SIM_ORCHARD'] ?? '') ?? 0;
    Tuning.orchardOpen = orchard >= 1;
    if (orchard == 1) Chains.ready = (c) => c != Chain.fruit;
    // D-280: SIM_FOREST 1 = 8장 버섯 숲도 열림
    Tuning.forestOpen = Platform.environment['SIM_FOREST'] == '1';
    // D-282: SIM_CLOUD 1 = 9장 구름 정원도 열림
    Tuning.cloudOpen = Platform.environment['SIM_CLOUD'] == '1';
    // D-333: SIM_CH 10 ~ 12 = 그 장까지 모두 열림
    final ch = int.tryParse(Platform.environment['SIM_CH'] ?? '') ?? 0;
    Tuning.bambooOpen = ch >= 10;
    Tuning.candyOpen = ch >= 11;
    Tuning.springOpen = ch >= 12;
    final a = double.tryParse(Platform.environment['AREA_STAR_SCALE'] ?? '');
    if (a != null) Tuning.areaStarScale = a;
    final ps = double.tryParse(Platform.environment['PATH_SCALE'] ?? '');
    if (ps != null) Tuning.pathScale = ps;
    final q = int.tryParse(Platform.environment['SIM_QUOTA'] ?? '');
    if (q != null) Tuning.orderQuotaPerFriend = q;
    final qc = int.tryParse(Platform.environment['SIM_QCAP'] ?? '');
    if (qc != null) Tuning.orderQuotaCap = qc;
    final qe = int.tryParse(Platform.environment['SIM_QAD_E'] ?? '');
    if (qe != null) Tuning.quotaAdEnergy = qe;
    final sh = double.tryParse(Platform.environment['SIM_SHIFT'] ?? '');
    if (sh != null) Tuning.orderLevelShift = sh;
    // D-305: SIM_TRIP_COST 여행 비용(시간당 수입 × 시간)
    final tc = double.tryParse(Platform.environment['SIM_TRIP_COST'] ?? '');
    if (tc != null) Tuning.tripCostHours = tc;
    // D-407: SIM_TRIP_RETURN 코인 선물 배율(비용의 몇 배), SIM_TRIP_COIN=1 이면 코인을 챙겨 올 곳만 골라 보낸다
    final tr = double.tryParse(Platform.environment['SIM_TRIP_RETURN'] ?? '');
    if (tr != null) Tuning.tripCoinReturn = tr;
    // D-414: SIM_BED_SHARE 정원 화단 전체의 별 (정원을 꾸민 별의 몇 배)
    if (double.tryParse(Platform.environment['SIM_BED_SHARE'] ?? '')
        case final v?) {
      Tuning.bedShare = v;
    }
    // D-306: SIM_PC_EVERY · SIM_PC_POP · SIM_CARD_WEEK · SIM_PC_PER
    int? ei(String k) => int.tryParse(Platform.environment[k] ?? '');
    if (ei('SIM_PC_EVERY') case final v?) Tuning.tripPostcardEvery = v;
    // D-312: SIM_FRIEND_MAX · SIM_FRIEND_LATE · SIM_SPARK_GATE · SIM_BASKET_GATE · SIM_BASKET_GROW
    double? ed(String k) => double.tryParse(Platform.environment[k] ?? '');
    if (ed('SIM_FRIEND_COST') case final v?) Tuning.friendCostGrowth = v;
    if (ed('SIM_SPARK_GATE') case final v?) Tuning.sparkGateStep = v;
    if (ed('SIM_BASKET_GATE') case final v?) Tuning.basketLateGateStep = v;
    if (ed('SIM_BASKET_GROW') case final v?) Tuning.basketLateGrowth = v;
    if (ei('SIM_SPARK_SPLIT') case final v?) Tuning.sparkSplit = v;
    if (ei('SIM_POWER_SPLIT') case final v?) Tuning.powerSplit = v;
    if (ed('SIM_POWER_MILE') case final v?) Tuning.powerMilestone = v;
    if (ed('SIM_COST_STEEP') case final v?) Tuning.costSteep = v;
    if (ei('SIM_PC_POP') case final v?) Tuning.tripPopularPostcards = v;
    if (ei('SIM_CARD_WEEK') case final v?) Tuning.tripCardsPerWeek = v;
    if (ei('SIM_PC_PER') case final v?) Tuning.tripPostcardsPerCard = v;
    final ez = double.tryParse(Platform.environment['SIM_EASY'] ?? '');
    if (ez != null) Tuning.easyOrderChance = ez;
  });

  test('profiles', () {
    final only = Platform.environment['BALANCE_PROFILES'];
    final seedEnv = Platform.environment['BALANCE_SEEDS'];
    final seeds = seedEnv != null
        ? [for (final x in seedEnv.split(',')) int.parse(x)]
        : only == null
        ? [1, 2, 3]
        : [1];
    for (final p in [profA, profB, profC, profN, profS, profW, profL]) {
      if (only != null && !only.split(',').contains(p.name.split(' ').first))
        continue;
      for (final seed in seeds) {
        final s = Sim(p.withSeed(seed));
        s.runDays(days);
        buf.writeln('seed $seed');
        buf.writeln(s.summary());
      }
    }
    File(out).writeAsStringSync(buf.toString());
  }, timeout: const Timeout(Duration(minutes: 30)));

  test('boost per-session multiplier', () {
    // 7일차 A 상태에서 같은 세션을 부스트 조건만 바꿔 돌린다
    final base = Sim(profA)..runDays(6);
    final saved = base.g.encode();
    final lines = StringBuffer(
      '\n== boost session test (day7 08:00, A state Lv${base.g.level}) ==\n',
    );
    for (final mode in ['none', 'cover(3 ads)', 'none30', 'stack6']) {
      var tot = 0, totFree = 0;
      for (var seed = 1; seed <= 10; seed++) {
        final s = Sim(
          Profile(
            'x',
            [8],
            buyStyles: true,
            seed: 7,
            sessionMin: mode == 'none30' || mode == 'stack6' ? 30 : 12,
          ),
        );
        s.now = s.start.add(const Duration(days: 6, hours: 7, minutes: 59));
        s.g = GameState(random: Random(seed), clock: () => s.now);
        s.g.load(saved);
        // 광고 자동 부스트는 끈다: 모드별로 직접 준다
        s.now = s.start.add(const Duration(days: 6, hours: 8));
        final off = s.g.computeOffline();
        if (off != null) s.g.grantOffline(off);
        if (mode == 'cover(3 ads)' || mode == 'stack6') {
          final n = mode == 'stack6' ? 6 : 3;
          for (var i = 0; i < n; i++) {
            s.g.grantBoostAd(BoostKind.energy);
            s.g.recordAd(AdKind.boost);
          }
        }
        for (var i = 0; i < 5; i++) {
          s.g.recordAd(AdKind.energy);
        }
        s.g.claimAllAchievements();
        s.g.claimAllMail();
        s.g.energy = 100;
        if (mode == 'none' || mode == 'none30') {
          for (var i = 0; i < 6; i++) {
            s.g.recordAd(AdKind.boost); // 광고 부스트 소진 처리
          }
        }
        if (mode == 'gems15') {
          s.g.grantGems(40);
          s.g.buyBoost(BoostKind.energy);
        }
        final e0 = s.g.energy;
        final n = s.session(6, 8.0 + 1 / 60);
        tot += n;
        totFree += s.freeSpawns;
        if (seed == 1) lines.writeln('$mode seed1 startE=$e0 spawns=$n');
      }
      lines.writeln('$mode: mean spawns ${tot / 10} free ${totFree / 10}');
    }
    File(out).writeAsStringSync(lines.toString(), mode: FileMode.append);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
