// 밸런스 시뮬레이션 (14일, 플레이어 3유형). 실행: cp 후 flutter test, 또는 BALANCE_OUT=경로 BALANCE_DAYS=21
// ignore_for_file: avoid_print
// 밸런스 감사용 임시 시뮬레이션 (감사 후 삭제).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/game/finale.dart';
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
  bool get _pay => p.spendGems || Platform.environment['SIM_PAY'] == '1';
  final Profile p;
  late GameState g;
  late DateTime now;
  final DateTime start = DateTime.parse(Platform.environment['SIM_START'] ?? '2026-12-28'); // 월요일
  final energyIn = Acc(); // 에너지 공급원
  final coinsIn = Acc(); // 코인 수입원
  final coinsOut = Acc(); // 코인 소비처
  final starsIn = Acc();
  int freeSpawns = 0, paidSpawns = 0;
  final Map<Chain, int> maxDay = {};
  final Map<Chain, int> spawnsBy = {for (final c in Chain.values) c: 0};
  final List<String> rows = [];
  final Map<String, String> firstAt = {};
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
    if (p.starterGems > 0 || _pay) g.grantGems(_pay ? 500 : p.starterGems);
    // 과금 유저 (D-181): 1년 내내 정원 패스
    if (_pay || Platform.environment['SIM_PASS'] == '1') g.passUntil = start.add(const Duration(days: 400));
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
  // ---- 리뷰 기록
  final List<String> nv = []; final Set<String> _nvs = {};
  void once(String kind, String what, [bool ok = true]) { if (ok && _nvs.add('$kind|$what')) nv.add('NV ${(dayF + 1).toStringAsFixed(2)} R${g.renewCount} $kind $what'); }
  final Map<int, Map<String, double>> mon = {};
  void cnt(String k, [num v = 1]) { final m = mon.putIfAbsent(curDay ~/ 30, () => {}); m[k] = (m[k] ?? 0) + v; run[k] = (run[k] ?? 0) + v; dayc[k] = (dayc[k] ?? 0) + v; }
  final Map<String, double> run = {}; final Map<String, double> dayc = {}; final List<String> runRows = [], dayRows2 = [];
  double runDay0 = 0; double? firstNewDecor, firstNewItem, firstNewTier; int playAtNew = 0;
  void nvProbe() {
    for (final f in Feature.values) { once('기능', f.name, g.isUnlocked(f)); }
    for (final t in UpgradeType.values) { once('강화종류', t.name, !g.upgradeFeatureLocked(t) && g.level >= g.upgradeLevelNeeded(t)); }
    once('기능', '여행', g.tripsOpen);
    for (var i = 0; i < g.tripSlots; i++) { once('여행자리', '${i + 1}'); }
    for (final c in Chain.values) { once('바구니', c.name, (g.highest[c] ?? 0) > 0); for (final l in const [10, 15, 20, 25, 30]) { once('단계$l', c.name, (g.highest[c] ?? 0) >= l); } }
    for (final f in g.friends) { once('친구', f); for (final l in const [20, 40, 60]) { once('친구Lv$l', f, g.friendLevel(f) >= l); } }
    final id = Garden.areaAt(g.currentArea).id; once('정원시작', id); once('정원완성', id, g.placed.length == 8);
    for (final e in g.landmarks.entries) { once('랜드마크세움', '${e.key}', e.value > 0); final st = Landmarks.stageOf(e.value); for (var k = 1; k <= st; k++) { once('랜드마크모습', '${e.key}-$k'); } once('랜드마크만렙', '${e.key}', e.value >= 100); }
    for (var a = 0; a < 12; a++) { once('고급세트', '$a', [for (var i = 0; i < 8; i++) i].every((i) => g.ownedStyles.contains('$a:$i:1'))); }
    for (final d in Renewal.perks) { final l = g.perkLv(d.perk); once('씨앗강화', d.perk.name, l > 0); once('씨앗강화끝', d.perk.name, l > 0 && l >= d.maxLevel); }
    once('여행강화끝', '시간', g.tripFastLv >= 30); once('여행강화끝', '선물', g.tripGiftLv >= 50);
    for (final e in evDays.entries) { once('이벤트시작', e.key); once('이벤트완성', e.key, e.value.length >= 8); }
    for (final l in const [16, 24, 32, 40, 48, 52]) { once('바구니등급', '$l', g.lv(UpgradeType.basketTier) >= l); }
  }
  void runClose() {
    final d = dayF - runDay0;
    runRows.add('RUN R${g.renewCount} days${d.toStringAsFixed(1)} play${(runPlay / 60).round()} newDecor${firstNewDecor == null ? '-' : (firstNewDecor! - runDay0).toStringAsFixed(1)} newDecorMin$playAtNew newItem${firstNewItem == null ? '-' : (firstNewItem! - runDay0).toStringAsFixed(1)} newTier${firstNewTier == null ? '-' : (firstNewTier! - runDay0).toStringAsFixed(1)} ${run.entries.map((e) => '${e.key}=${e.value.round()}').join(' ')}');
    run.clear(); runDay0 = dayF; firstNewDecor = firstNewItem = firstNewTier = null; playAtNew = 0;
  }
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
  int rerolled = 0, eased = 0;
  static final int _easyN = int.tryParse(Platform.environment['SIM_EASY_N'] ?? '') ?? 0;
  // 가장 어려운 부탁부터 쉬운 것으로. 다이아 · 에너지가 모자랄 때 누르는 사람처럼 에너지가 적을 때만
  void easeOrders() {
    if (_easyN == 0 || g.tutorial < 99) return;
    if (g.freeEasyLeft < 0 || g.easyRerollsToday >= _easyN) return;
    if (Platform.environment['SIM_EASY_LOW'] == '1' && g.energy > 30) return;
    final can = [for (var i = 0; i < g.orders.length; i++) if (!g.canDeliver(i) && g.orderGivesStars(g.orders[i]) && g.orderSteps(g.orders[i]) >= 4) i]..sort((a, b) => g.orderSteps(g.orders[b]).compareTo(g.orderSteps(g.orders[a])));
    if (can.isEmpty) return;
    g.refreshOrder(can.first, easy: true); eased++;
  }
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
        final oc = g.orders[i].chain, c0 = g.lifetimeCoins;
        if (track('order', () => g.deliver(i))) {
          cnt('ord'); cnt('oc.${oc.name}', 1); cnt('on.${oc.name}', (g.lifetimeCoins - c0) / earnPerHour * 1e4);
          delivered++;
          again = true;
          break;
        }
      }
    }
  }

  /// 최고 단계: 하트가 덜 찬 친구에게 선물 (코인 · 하트), 모두 찼으면 별 30.
  final Map<int, Map<String, int>> max30 = {};
  final Map<int, List<double>> brd = {}; // 달 → [표본, 찬 칸 합, 꽉 참, 값 차이 합, 값 차이 최대, 새 바구니 떨어진 정도]
  void boardProbe() {
    final m = brd.putIfAbsent(curDay ~/ 30, () => List.filled(5, 0.0));
    m[0]++;
    m[1] += g.board.where((e) => e != null).length;
    if (g.boardFull) m[2]++;
    final rk = [for (final c in g.availableChains) if (g.basketOpen(Chains.baskets.indexWhere((b) => b.contains(c)))) g.rankOf(c, g.spawnLevelOf(c))];
    if (rk.length > 1) { final d = (rk.reduce(max) - rk.reduce(min)).toDouble(); m[3] += d; m[4] = max(m[4], d); }
  }

  void handleMax() {
    for (var i = 0; i < g.board.length; i++) {
      final it = g.board[i];
      if (it == null || !g.isMaxItem(it)) continue;
      final gf = g.giftableFriends;
      final to = gf.isNotEmpty ? gf.first : g.friends.first;
      final ch = it.chain;
      if (track('gift', () => g.giftMaxItem(i, to))) { gifts++; (max30[curDay ~/ 30] ??= {}).update(ch.name, (v) => v + 1, ifAbsent: () => 1); }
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

  static final _ban = (Platform.environment['SIM_BAN'] ?? '').split(',').toSet();
  static String pb(int d) => d < 7 ? 'W1' : d < 30 ? 'M1' : d < 60 ? 'M2' : 'M4';
  final Map<String, Map<String, double>> flowBy = {};
  // 장부 (회차마다): 코인 · 별이 어디로 갔나
  final Map<String, double> ledC = {}, ledS = {};
  Map<String, double> _ci0 = {};
  double ledC0 = 0, ledS0 = 0, ledBal = 0; int ledDay = 0; final List<String> ledRows = [];
  T sst<T>(String cat, T Function() fn) { final a = g.stars; final r = fn(); if (g.stars < a) ledS[cat] = (ledS[cat] ?? 0) + a - g.stars; return r; }
  String _areaTag(int a) => a < g.areaBest || (a == g.areaBest && _nd.isNotEmpty && _lmBuilt.contains(Garden.areaAt(a).id)) ? 'Rep' : 'New';
  final Set<String> _lmBuilt = {};
  void ledClose() {
    final sin = starsIn.m.values.fold(0.0, (a, v) => a + v);
    ledRows.add('LEDC R${g.renewCount} d${ledDay + 1}~${curDay + 1} in=${g.lifetimeCoins - ledC0} left=${g.coins} ${ledC.entries.map((e) => '${e.key}=${e.value}').join(' ')}');
    ledRows.add('LEDS R${g.renewCount} d${ledDay + 1}~${curDay + 1} in=${(sin - ledS0).round()} left=${g.stars} ${ledS.entries.map((e) => '${e.key}=${e.value.round()}').join(' ')}');
    ledRows.add('LEDE d${curDay + 1} ${energyIn.m.entries.map((e) => '${e.key}=${e.value.round()}').join(' ')} spent=${g.stat(Stat.energySpent)} gems=${g.gems} merge=${g.stat(Stat.merges)}');
    { final t = <String, double>{for (final e in coinsIn.m.entries) e.key: e.value - (_ci0[e.key] ?? 0)}; final tt = t.values.fold(1e-9, (a, v) => a + v); _ci0 = Map.of(coinsIn.m);
      ledRows.add('LEDI R${g.renewCount} d${ledDay + 1}~${curDay + 1} ${t.entries.map((e) => '${e.key}=${(100 * e.value / tt).toStringAsFixed(1)}').join(' ')}'); }
    ledC.clear(); ledS.clear(); ledC0 = g.lifetimeCoins; ledS0 = sin; ledDay = curDay;
  }
  void flow(String cat, double v) { ledC[cat] = (ledC[cat] ?? 0) + v; final m = flowBy.putIfAbsent(pb(curDay), () => {}); m[cat] = (m[cat] ?? 0) + v; }
  final Map<String, List<int>> gate = {}; // period|type -> [분, 레벨막힘, 막힘중 이미 살 돈 있음, 돈 모자람]
  final Map<String, List<double>> openCost = {}; // 레벨이 열린 순간 값 / 하루 수입
  final Map<String, bool> was = {};
  double dayInc = 1;
  void diag() {
    if (_earnLog.length < 60) return;
    for (final t in UpgradeType.values) {
      if (g.upgradeFeatureLocked(t) || g.upgradeMaxed(t)) continue;
      final k = '${pb(curDay)}|${t.name}';
      final r = gate.putIfAbsent(k, () => [0, 0, 0, 0, 0]);
      r[0]++;
      final c = g.upgradeCost(t);
      if (g.upgradeRunCapped(t)) { r[4]++; continue; }
      final blocked = g.level < g.upgradeLevelNeeded(t);
      if (blocked) { r[1]++; if (g.coins >= c) r[2]++; }
      else if (g.coins < c) r[3]++;
    }
  }
  void noteBuy(String cat, double cost) {
    if (cat.startsWith('up:')) { final t = UpgradeType.values.byName(cat.substring(3)); if (g.lv(t) < (g.upgradeBest[t] ?? 0)) return; }
    openCost.putIfAbsent('${pb(curDay)}|$cat', () => []).add(cost / (earnPerHour * 24));
  }
  void buyStuff() {
    for (var guard = 0; guard < 50; guard++) {
      final cands = <(double, String, void Function())>[];
      for (final t in UpgradeType.values) {
        if (!_ban.contains(t.name) && g.canBuyUpgrade(t)) {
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
      for (var a = 0; a < g.areaBest + 1; a++) {
        if (g.placed.length == Garden.slotsPerArea || a < g.currentArea) {
          sst('landmark${_areaTag(a)}', () => g.buildLandmark(a)); if (g.landmarks.containsKey(a)) _lmBuilt.add(Garden.areaAt(a).id);
        }
        if (g.canUpgradeLandmark(a)) {
          cands.add((
            g.landmarkCost(a),
            'landmark',
            () => g.upgradeLandmark(a),
          ));
        }
      }
      if (Platform.environment['SIM_TRIPUP'] == '1') {
        if (g.canTripFast) cands.add((g.tripFastCost, 'tripup', g.levelTripFast));
        if (g.canTripGift) cands.add((g.tripGiftCost, 'tripup', g.levelTripGift));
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
      noteBuy(cat, cost);
      { var rep = false; if (cat.startsWith('up:')) { final t = UpgradeType.values.byName(cat.substring(3)); rep = g.lv(t) < (g.upgradeBest[t] ?? 0); if (t == UpgradeType.basketTier && !rep) firstNewTier ??= dayF; }
        cnt(rep ? 'buyRep' : cat.startsWith('up:') ? 'buyUp' : 'buyKeep'); }
      if (cat == 'up:basketTier') {
        tierLog.add(
          'R${g.renewCount}:T${g.lv(UpgradeType.basketTier) + 1}@D${curDay + 1} ${(earnPerHour).toStringAsExponential(1)}/h cost ${cost.toStringAsExponential(1)}',
        );
      }
      fn();
      act();
      spend(grp, before);
      flow(cat, before - g.coins);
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
        if (!sst('bed', () => g.growBed(a, s))) continue;
        bedStars += c;
        bedSteps++;
      }
    }
  }

  // 매달 이벤트: 정원 장식을 먼저 놓고, 칸 보상도 받는다
  static final bool _ev = Platform.environment['SIM_EV'] == '1';
  double evStars = 0;
  final Map<String, List<double>> evDays = {}; // 이벤트 → 장식 놓은 날
  final Map<String, int> evSteps = {};
  void eventDecor() {
    if (!_ev) return;
    final ev = g.currentEvent;
    if (ev == null) return;
    evSteps[ev.id] = g.eventStep;
    for (var i = 0; i < g.eventStep; i++) {
      track('event', () => g.claimEventStep(i, premium: false));
      if (g.hasEventPass) track('event', () => g.claimEventStep(i, premium: true));
    }
    for (var i = 0; i < 8; i++) {
      if (!g.canPlaceEvent(ev.id, i)) continue;
      final c = g.eventDecorCost(ev.id);
      if (sst('event', () => g.placeEventDecor(ev.id, i))) { evStars += c; (evDays[ev.id] ??= []).add(dayF + 1); act(); fresh('이벤트'); }
    }
  }

  // ---- 막힘 재기: act = 무언가 했다(사기 · 놓기 · 재단장), fresh = 처음 보는 것
  double lastAct = 0, lastFresh = 0, lastSpawn = 0;
  final List<(double, double)> actGaps = [], freshGaps = [];
  final Map<String, double> firsts = {};
  final Map<int, List<int>> month = {}; // 달 → [분, 에너지 없음, 별 부탁 끝, 아무것도 못함, 접속, 빈 접속]
  int actsNow = 0;
  void act() { if (dayF - lastAct > .5) actGaps.add((lastAct + 1, dayF - lastAct)); lastAct = dayF; actsNow++; }
  void fresh(String k) { if (dayF - lastFresh > .5) freshGaps.add((lastFresh + 1, dayF - lastFresh)); lastFresh = dayF; }
  void first(String k, bool ok) { if (ok && !firsts.containsKey(k)) { firsts[k] = dayF + 1; } }
  final Map<Chain, int> _hi = {}; final Set<String> _seenDecor = {}; final Map<int, int> _lmSt = {}; int _fr = 0;
  void probe() {
    nvProbe();
    for (final c in Chain.values) { final h = g.highest[c]!; if (h > (_hi[c] ?? 0)) { _hi[c] = h; fresh('아이템'); cnt('itemNew'); firstNewItem ??= dayF; } first('${c.name}30', h >= 30); }
    final id = Garden.areaAt(g.currentArea).id;
    for (final s in g.placed) { if (_seenDecor.add('$id:$s')) fresh('장식'); }
    if (g.placed.length == 8) first('done:$id', true);
    first('in:$id', true);
    for (final e in g.landmarks.entries) { final st = Landmarks.stageOf(e.value); if (st > (_lmSt[e.key] ?? 0)) { _lmSt[e.key] = st; fresh('랜드마크'); } }
    if (g.friends.length > _fr) { _fr = g.friends.length; fresh('친구'); }
    first('친구 첫 만렙', g.friends.any((f) => g.friendLevel(f) >= 60));
    first('친구 모두 만렙', g.friends.length >= 16 && g.friends.every((f) => g.friendLevel(f) >= 60));
    first('랜드마크 첫 만렙', g.landmarks.values.any((v) => v >= 100));
    first('랜드마크 12개 만렙', g.landmarks.values.where((v) => v >= 100).length >= 12);
    first('여행시간 만렙', g.tripFastLv >= 30); first('여행선물 만렙', g.tripGiftLv >= 50);
    first('바구니 끝', g.lv(UpgradeType.basketTier) >= 52);
    first('고급디자인 96', g.ownedStyles.length >= 96);
  }

  // 이벤트 장식과 본 정원 장식 중 무엇을 먼저 사나: SIM_EVMODE=event(기본) | home (D-472)
  static final String _evm = Platform.environment['SIM_EVMODE'] ?? 'event';
  final List<String> evLog = []; int _evD = -1;
  final Set<String> _nd = {}; bool _nw = false;
  void placeDecor() {
    final open = _ev && g.currentEvent != null && !g.eventDone(g.currentEvent!.id);
    if (_evm == 'event' && open && g.areaTop >= 1 && g.stars < (g.nextDecorCost ?? 0) + g.eventDecorCost(g.currentEvent!.id)) return;
    for (var s = 0; s < Garden.slotsPerArea; s++) {
      if (g.canPlace(s)) {
        { final k = '${Garden.areaAt(g.currentArea).id}:$s'; final nw = _nd.add(k); _nw = nw; cnt(nw ? 'decNew' : 'decRep'); if (nw && firstNewDecor == null) { firstNewDecor = dayF; playAtNew = runPlay ~/ 60; } }
        sst(_nw ? 'decorNew' : 'decorRep', () => track('decor', () => g.placeDecor(s)));
        act();
        return placeDecor();
      }
    }
    growBeds();
    // 장식 다음은 랜드마크 (D-394)
    if (g.landmarkDue) {
      sst('landmark${_areaTag(g.currentArea)}', () => track('decor', () => g.buildLandmark(g.currentArea))); if (g.landmarks.containsKey(g.currentArea)) _lmBuilt.add(Garden.areaAt(g.currentArea).id);
    }
    // 다 꾸민 구역: 별을 모아 길 (D-223). 기다린 플레이 시간(분)을 남긴다
    if (g.areaFull) {
      pathWait += 5;
      if (sst(g.currentArea < g.areaBest ? 'pathRep' : 'pathNew', () => g.buildPath())) {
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
    if (g.visitorVisible) {
      g.finishGuestTale();
      track('visitor', () => g.claimVisitor(withAd: true));
    }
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
    if (!_pay) return;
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

  /// 사람처럼: 가장 빨리 끝낼 수 있는 부탁의 바구니를 누른다. 부탁이 없으면 새 바구니.
  int wantBasket(List<int> open) {
    var best = -1; var cost = double.infinity;
    for (final o in g.orders) {
      final b = open.where((b) => Chains.baskets[b].contains(o.chain));
      if (b.isEmpty) continue;
      final sp = g.spawnLevelOf(o.chain);
      double need = pow(2.0, o.level - sp).toDouble();
      for (final it in g.board) {
        if (it != null && !it.isBubble && it.chain == o.chain && it.level >= sp && it.level < o.level) need -= pow(2.0, it.level - sp).toDouble();
      }
      need = max(1.0, need) * Chains.baskets[b.first].length;
      if (need < cost) { cost = need; best = b.first; }
    }
    return best < 0 ? open.last : best;
  }

  int _bk = 0;
  void tap() {
    g.noteInput(); // 손으로 하는 중: 자동 정원 보너스 없음
    final open = g.openBaskets.where(basketReady).toList();
    if (open.isEmpty) open.add(0);
    _bk = p.focusZone ? open.last : wantBasket(open); g.selectBasket(_bk);
    final sp0 = g.stat(Stat.energySpent);
    final r = track('tap', () => g.tapSpawner());
    if (r == TapResult.noEnergy) {
      runNoE++;
      g.claimFreeRefill(); // 첫날 에너지 선물 (D-314)
    }
    if (r == TapResult.boardFull) runFull++;
    if (r == TapResult.spawned) runSpawns++;
    if (r == TapResult.spawned) {
      cnt('tap'); cnt('en.$_bk', g.stat(Stat.energySpent) - sp0);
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


    if (Platform.environment['SIM_CAL'] == '1') {
      bool at(int m, int d) => !now.isBefore(DateTime(2027, m, d));
      // 여는 날은 게임 기본값 그대로 (D-433). SIM_DATES=1.15,3.15,… 로 바꿔 본다
      final cal = Platform.environment['SIM_DATES']?.split(',').map((x) => x.split('.').map(int.parse).toList()).toList() ??
          [for (final v in Tuning.areaDaysDefault.values) [v ~/ 100 % 100, v % 100]];
      bool o(int i) => at(cal[i][0], cal[i][1]);
      Tuning.forestOpen = o(0); Tuning.cloudOpen = o(1); Tuning.bambooOpen = o(2); Tuning.candyOpen = o(3); Tuning.springOpen = o(4);
    }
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
    final mo = month.putIfAbsent(day ~/ 30, () => List.filled(6, 0));
    actsNow = 0;
    var a0 = 0, sp1 = freeSpawns + paidSpawns;
    for (var s = 0; s < secs; s++) {
      if (s % 60 == 59) {
        mo[0]++;
        final spn = freeSpawns + paidSpawns;
        final noE = spn - sp1 < 8;
        if (noE) mo[1]++;
        if (g.quotaActive && g.starOrdersLeftToday <= 0) mo[2]++;
        if (noE && actsNow == a0) mo[3]++;
        a0 = actsNow; sp1 = spn;
        probe();
        boardProbe();
      }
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
      if (s % 60 == 0) rcTick();
      if (s % 60 == 0) { _earnLog.add((now, g.lifetimeCoins)); diag(); }
      if (s % 5 == 0) {
        mergeAll();
        deliverAll();
        handleMax();
        bloom();
        if (_ev && g.currentEvent != null && !g.eventDone(g.currentEvent!.id) && g.level >= 3 && dayF.floor() != _evD) { _evD = dayF.floor(); final h = [for (var i = 0; i < 8; i++) if (!g.placed.contains(i) && !g.areaLocked) g.decorCost(i)]..sort(); evLog.add('${_evD + 1}:${g.currentEvent!.id}:R${g.renewCount}a${g.currentArea + 1}:${g.eventPlaced(g.currentEvent!.id).length}:ev${g.eventDecorCost(g.currentEvent!.id)}:home${h.isEmpty ? 0 : h.first}:inc${g.dailyStarIncome}:st${g.stars}'); }
        if (_evm == 'home') { placeDecor(); eventDecor(); } else { eventDecor(); placeDecor(); }
        stageFx();
        maybeRenew(day);
        buyStuff();
        if (s % 60 == 0) market();
        if (s % 60 == 30) rerollOrders();
        if (s % 60 == 45) easeOrders();
        housekeeping();
      }
    }
    mo[4]++; if (actsNow == 0) mo[5]++;
    runSessions++;
    if (buys > b0) runBuySessions++;
    dryStreak = buys > b0 ? 0 : dryStreak + 1;
    firstAt.putIfAbsent(Garden.areaAt(g.currentArea).id, () => '${day + 1}@${g.currentArea + 1}');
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
      // SIM_SKIP: weekend = 주말만 접속 · gap = 46 ~ 60일째 두 주 쉼
      final wd = start.add(Duration(days: d)).weekday, sk = Platform.environment['SIM_SKIP'];
      final off = sk == 'weekend' ? wd < 6 : sk == 'gap' && d >= 45 && d < 60;
      for (final h in p.sessionHours) {
        if (off) break;
        session(d, h);
      }
      dayRows2.add('DC ${d + 1} st=${g.stars} gm=${g.gems} lv=${g.level} ren=${g.renewCount} area=${g.currentArea + 1} inc=${(earnPerHour*24).toStringAsExponential(2)} ${dayc.entries.map((e) => '${e.key}=${e.value.round()}').join(' ')}'); dayc.clear();
      rows.add(dayRow(d + 1));
      cday.add('${d + 1} R${g.renewCount} Lv${g.level} area${g.currentArea + 1}.${g.placed.length} stars${starsIn.m.values.fold(0.0, (a, v) => a + v).round()} life${g.lifetimeCoins.toStringAsExponential(2)} day${(earnPerHour * 24).toStringAsExponential(2)} bal/day${(g.coins / (earnPerHour * 24)).toStringAsFixed(2)} T${g.lv(UpgradeType.basketTier)}.${g.basketStep} SL${g.lv(UpgradeType.orderStars)} E${g.lv(UpgradeType.energyRegen)} ord${g.stat(Stat.orders)} sp${g.stat(Stat.spawns)} max${g.highest[Chain.flower]} fr${[for (final f in g.friends) g.friendLevel(f)].join('/')} lm${[for (var a = 0; a <= g.areaBest; a++) g.landmarkLevel(a)].join('/')} tt${g.tripFastLv}/${g.tripGiftLv} sty${g.ownedStyles.length} inc${g.hourlyIncome.toStringAsExponential(1)} ch${[for (final c in Chain.values) g.highest[c]].join('/')} bon${g.gems} seeds${g.seedsTotal}');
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

  /// 배경 효과 (SIM_STAGEFX=1): 기다리는 동안 열린 정원 것을 앞에서부터 산다.
  void stageFx() {
    if (Platform.environment['SIM_STAGEFX'] != '1' || g.bloomOpen || !g.atRoadEnd) return;
    final ev = g.currentEvent; if (ev != null && !g.eventDone(ev.id)) return;
    for (var a = 0; a <= g.currentArea; a++) {
      if (g.ownsStageFx(a) || !g.stageFxOpen(a)) continue;
      final c = StageFx.price(a);
      if (!g.buyStageFx(a)) return;
      ledS['fx'] = (ledS['fx'] ?? 0) + c; act(); once('배경효과', '$a');
    }
  }

  /// 모두의 꽃 (D-436): 마지막 정원을 다 꾸미면 별이 모이는 대로 물을 준다.
  void bloom() {
    if (!g.bloomHere || !g.waterBloom()) return;
    ledS['flower'] = (ledS['flower'] ?? 0) + Bloom.price; act(); once('모두의꽃', '${g.bloom}');
  }

  /// 재단장: 지금 받을 씨앗이 가진 씨앗의 절반(최소 3) 이상이면 한다 (흔한 환생 기준). 씨앗 강화는 싼 것부터.
  void maybeRenew(int day) {
    if (g.bloomHere) return; // 꽃을 피우는 동안은 재단장하지 않는다
    if (!g.canRenew) return;
    final n = g.renewSeedsPreview;
    // 게임의 '추천' 표시를 그대로 따른다: 씨앗이 절반 이상 · 30분 못 삼 · 회차 상한 (D-178/D-180)
    if (Platform.environment['SIM_RENEW'] == 'asap') {
    } else if (Platform.environment['SIM_RENEW'] == 'rec') {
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
    final preInc = _peak, preT = g.lv(UpgradeType.basketTier) + g.basketStep / 10, preRun = g.runCoins, preArea = g.areasDone;
    runClose(); ledClose();
    final got = g.renew(withAd: true); once('재단장', '${g.renewCount}');
    act();
    _peak = 0; rc = [preInc, preT, preRun, preArea.toDouble()]; hit.clear(); cin0 = Map.of(coinsIn.m);
    rcLog.add('RC R${g.renewCount} day${(dayF + 1).toStringAsFixed(1)} Lv${g.level} seeds$got x${g.seedMultiplier.toStringAsFixed(1)} inc${g.perkLv(SeedPerk.incomeUp)} startTier${g.perkLv(SeedPerk.startBasket)} preT$preT');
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
              if (g.canBuyPerk(d.perk) &&
                  !(d.perk == SeedPerk.incomeUp &&
                      g.perkLv(d.perk) >= int.parse(Platform.environment['SIM_INCMAX'] ?? '8')))
                d,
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

  String diagOut() {
    final b = StringBuffer('@@ ${p.name} seed${p.seed}\n');
    for (final e in gate.entries) { b.writeln('GATE ${e.key} ${e.value.join(' ')}'); }
    for (final e in openCost.entries) { final l = e.value..sort(); double q(double p) => l[((l.length - 1) * p).round()];
      b.writeln('COST ${e.key} n${l.length} med ${(100*q(.5)).toStringAsFixed(3)}% p90 ${(100*q(.9)).toStringAsFixed(3)}% max ${(100*l.last).toStringAsFixed(2)}%'); }
    for (final e in flowBy.entries) { final t = e.value.values.fold(0.0, (a, c) => a + c); final l = e.value.entries.toList()..sort((a, c) => c.value.compareTo(a.value));
      b.writeln('FLOW ${e.key} ${l.map((x) => '${x.key}=${(100 * x.value / t).toStringAsFixed(1)}%').join(' ')}'); }
    b.writeln('STARS ${starsIn.m.map((k, v) => MapEntry(k, v.round()))}');
    b.writeln('JSON ${jsonEncode({
      'max30': {for (final e in max30.entries) '${e.key}': e.value}, 'brd': {for (final e in brd.entries) '${e.key}': e.value},
      'first': firsts, 'ev': evDays, 'evSteps': evSteps,
      'act': ([...actGaps]..sort((a, b) => b.$2.compareTo(a.$2))).take(8).map((e) => [e.$1, e.$2]).toList(),
      'fresh': ([...freshGaps, (lastFresh + 1, dayF - lastFresh)]..sort((a, b) => b.$2.compareTo(a.$2))).take(10).map((e) => [e.$1, e.$2]).toList(),
      'month': {for (final e in month.entries) '${e.key}': e.value},
    })}');
    b.writeln('TRIPS $tripSends cards ${tripCards.length}');
    b.writeln('EVSTARS ${evStars.round()}');
    b.writeln('EVLOG ${evLog.join(' ')}');
    ledClose(); ledRows.forEach(b.writeln);
    runClose(); for (final x in [...nv, ...runRows, ...dayRows2]) { b.writeln(x); }
    for (final e in mon.entries) { b.writeln('MON ${e.key + 1} ${e.value.entries.map((x) => '${x.key}=${x.value.round()}').join(' ')}'); }
    b.writeln('RENEW ${renews.join(' ')}');
    for (final r in rcLog) { b.writeln(r); }
    b.writeln('AREA $areaDay');
    b.writeln('FIRST $firstAt');
    for (final r in cday) { b.writeln('DAY $r'); }
    return b.toString();
  }
  final List<String> cday = [];
  final List<String> rcLog = []; Map<String, double> cin0 = {};
  double _peak = 0; List<double> rc = []; final Set<String> hit = {};
  void rcTick() {
    final inc = g.baseIncomePerSec; _peak = max(_peak, inc);
    if (rc.isEmpty) return;
    if (runPlay >= 3600 && hit.add('src')) {
      final d = {for (final e in coinsIn.m.entries) e.key: e.value - (cin0[e.key] ?? 0)}; final tot = d.values.fold(0.0, (a, b) => a + b);
      final l = d.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      rcLog[rcLog.length - 1] += ' [1h: of earned; ${l.take(4).map((e) => '${e.key}${(100 * e.value / tot).round()}%').join(' ')}]';
    }
    void h(String k, bool c) { if (c && hit.add(k)) rcLog[rcLog.length - 1] += ' $k=${(runPlay / 60).round()}m'; }
    h('i10', inc >= rc[0] * .1); h('i50', inc >= rc[0] * .5); h('i100', inc >= rc[0]); h('i10x', inc >= rc[0] * 10);
    h('T', g.lv(UpgradeType.basketTier) + g.basketStep / 10 >= rc[1]);
    for (var a = 1; a <= rc[3]; a++) { h('g$a', g.areasDone >= a); }
    h('new', g.areasDone > rc[3]);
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
      if (_easyN > 0) 'eased: $eased',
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
const profM = Profile('M once a day', [20.5], sessionMin: 10);
const profK = Profile('K 업데이트 전부터', [8, 11, 14, 17, 20, 22.5], sessionMin: 13, starterGems: 100);
const profF = Profile('F front runner', [8, 11, 14, 17, 20, 22.5], sessionMin: 13, starterGems: 100);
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
    // D-440: 앱처럼 합친 바구니로. SIM_MERGE=0 = 예전 셈(따로), SIM_MOCHI=0 = 떡 없이
    Chains.basketArtReady = (_) => Platform.environment['SIM_MERGE'] != '0';
    if (Platform.environment['SIM_MOCHI'] == '0') {
      final before = Chains.ready;
      Chains.ready = (c) => c != Chain.mochi && before(c);
    }
    // D-444: 서버에 넣을 값을 그대로 시험한다. SIM_RC='up_growth_autoMerge=1.62 landmark_scale=1.2'
    for (final x
        in (Platform.environment['SIM_RC'] ?? '')
            .split(' ')
            .where((x) => x.isNotEmpty)) {
      final [k, v] = x.split('=');
      if (!Tuning.apply(k, num.parse(v))) throw ArgumentError('SIM_RC: $x');
    }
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
    for (final p in [profM, profK, profF, profA, profB, profC, profN, profS, profW, profL]) {
      if (only != null && !only.split(',').contains(p.name.split(' ').first))
        continue;
      for (final seed in seeds) {
        final s = Sim(p.withSeed(seed));
        s.runDays(days);
        buf.writeln('seed $seed');
        buf.writeln(Platform.environment['SIM_DIAG'] == '1' ? s.diagOut() : s.summary());
        // D-444: 기준표(tool/balance/model_ref.py)가 읽는 엔딩 줄
        buf.writeln(s.nv.where((x) => x.contains('모두의꽃')).join('\n'));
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
