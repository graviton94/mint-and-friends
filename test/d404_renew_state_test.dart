// D-404: 재단장 · 저장 · 불러오기에서 빠뜨린 값이 없는지 한 표로 본다.
// 여행 값이 85억이 된 것은 저장하지 않는 값(_winCoins)을 재단장이 잊어서였다.
// 새 필드 · 새 저장 키를 만들면 아래 표에 적어야 통과한다: 재단장 때 남길지, 비울지.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/game/trips.dart';

final _at = DateTime(2027, 1, 5, 12);
const _today = '2027-1-5';
int _ms([Duration d = Duration.zero]) => _at.add(d).millisecondsSinceEpoch;

/// 모든 저장 키가 들어 있는, 4회차를 끝낸 저장. 여행: 가는 중 · 다녀온 코인 · 다녀온 별.
Map<String, dynamic> _rich() {
  final g = GameState(clock: () => _at)
    ..level = 34
    ..tutorial = 99;
  final cells = GameConfig.startCells.toList();
  Map<String, Object> item(int id, int c, int l) => {'i': id, 'c': c, 'l': l};
  final j = g.toJson();
  j.addAll({
    'starKeep': .2, 'coins': 3.4e9, 'stars': 1284, 'gems': 512, 'checkIn': 3,
    'checkInDay': _today,
    'stamps': ['2027-1-4', _today], 'stampStars': 12, 'decorAt': _ms(),
    'album': ['bori:winter:2'],
    'cards': {'bori||yard|1|0': 2}, 'newCards': ['bori||yard|1|0'],
    'cardStreak': 2,
    'starDays': {'2027-1-4': 900, _today: 300},
    'evBase': {'onsen': 700},
    'evGardens': {
      'onsen': [0, 1, 2],
    },
    'gardens': [
      {
        'r': 1,
        'a': 3,
        'p': [0, 1],
        'd': '2026-12-1',
      },
    ],
    'bonusSp': 2, 'bookRows': ['flower:1'],
    'offers': [
      {'c': 0, 'l': 3, 'p': 0, 's': true, 'k': 1},
      {'c': 0, 'l': 15, 'p': 9000},
      {'c': 0, 'l': 16, 'p': 30, 'k': 3},
    ],
    'offersDay': _today, 'shopSeen': _today, 'designSeen': _today,
    'upgSeenLv': {'flowerPower': 60},
    'revoked': ['r1'], 'paid': ['p1'], 'evPassOrd': {'o1': 'onsen'},
    'evPassDeal': 'onsen', 'passMonths': 1, 'evPassSt': {'cocoa': 20},
    'gemRefills': 1,
    'life': Renewal.coinsForSeeds(2000),
    'renew': 4,
    'fob': true,
    'ordDay': _today, 'ordToday': 40, 'stOrdToday': 41,
    'seedsT': 900, 'seedsC': 700,
    'born': DateTime(2026, 11, 1).millisecondsSinceEpoch,
    'stageFx': ['yard', 'pond'], 'stageFxOff': ['pond'],
    'bloom': 3, 'bloomDay': _today,
    // 화면 꾸미기 (D-446): 받은 선물 · 새 표시 · 쓰는 세트와 테두리
    'dress': [
      'set:flower', 'ring:sprout', 'ring:vine', 'ring:blossom', //
      'outfit:kongtteok:cheer',
    ],
    'dressNew': ['set:flower'], 'skin': 'flower', 'ring': 'vine',
    'featured': [0, 14, _today],
    'seeds': 55,
    'runStart': Renewal.coinsForSeeds(700),
    'perks': {'startBasket': 2, 'autoMemory': 1},
    'xp': 77,
    'board': [
      for (var i = 0; i < GameConfig.cellCount; i++)
        i == cells[0]
            ? item(1, 0, 24)
            : i == cells[1]
            ? {...item(2, 0, 20), 'b': _ms(const Duration(minutes: 2))}
            : null,
    ],
    'cells': [...cells, 0, 1, 2]..sort(),
    'store': [null, null], 'nextId': 40,
    'up': {
      for (final t in UpgradeType.values) t.name: 5,
      'basketTier': 24,
      'flowerPower': 60,
    },
    'upb': {'basketTier': 20, 'flowerPower': 70}, 'bStep': 2,
    'aso': false, 'abo': false, 'energy': 12, 'ep': 4.0,
    'adsDay': _today, 'ads': {'gems': 2},
    'hi': {'flower': 24, 'snack': 18, 'tea': 9, 'stardust': 4, 'fruit': 0},
    'seenHi': {'flower': 24, 'snack': 18, 'tea': 9, 'stardust': 4, 'fruit': 0},
    'area': 9, 'areaBest': 10, 'showcase': 2, 'placed': [0, 1, 2, 3],
    'areaIds': Garden.sequence(10).take(11).toList(),
    'bSeen': [0, 1, 2], 'basket': 2, 'bCharge': [0.0, 1.0, 1.0, 0.0, 0.0],
    'styles': {'0:1': 2}, 'beds': {'0:1': 2}, 'ownedStyles': ['0:1:2'],
    'outfits': {'bori': 'sprout'}, 'ownedOutfits': ['bori:sprout'],
    'seenGoods': ['o:bori:sprout'],
    'friends': [for (final f in Friends.all.take(6)) f.id],
    'deliv': {for (final f in Friends.all.take(6)) f.id: 40},
    'friendLv': {for (final f in Friends.all.take(6)) f.id: 5},
    'orders': [
      {'i': 7, 'f': Friends.all[4].id, 'c': 0, 'l': 24, 's': 90},
    ],
    'boost': _ms(const Duration(minutes: 10)),
    'boostE': _ms(const Duration(minutes: 10)),
    'boostL': _ms(const Duration(minutes: 10)),
    'bTrial': true, 'bGain': {'coins': 5.0e11, 'energy': 30.0},
    'quotaDay': _today, 'quotaUsed': {Friends.all[4].id: 40},
    'quotaBonus': {'*': 2}, 'quotaRenew': '2027-1-1', 'rerolls': 2,
    'easyRerolls': 1,
    'vault': [30, 31],
    'passDay': _today, 'passAds': 5, 'passGems': 40,
    'passUntil': _ms(const Duration(days: 9)), 'starter': true,
    'starterMore': true, 'piggy': 60, 'buys': 2, 'piggyN': 1,
    'eBundleDay': _today, 'msKey': 'area:9',
    'msUntil': _ms(const Duration(hours: 5)), 'msSeen': ['area:9'],
    'evId': 'onsen', 'evStep': 6, 'evDay': _today, 'qDay': _today,
    'lastVisit': _ms(), 'qCounts': {'basket': 12, 'merge': 9},
    'evFree': [0, 1], 'evPrem': [0], 'evPass': ['onsen'],
    'souvenirs': ['onsen'], 'keeps': ['k1', 'k2', 'k3'],
    'field': {
      'bg': 'renew_studio',
      'p': [
        ['d:0:1', 2, 0.4, 0.5, 1.2],
      ],
      'lm': 0,
      'lx': 0.4,
      'ly': 0.6,
      'ls': 1.1,
    },
    'fTheme': [3000, 2], 'fSeen': 3000, 'fPick': [3000, 'd:0:1'],
    'badges': ['onsen'], 'diary': [0, 1, 2], 'storyIntro': true,
    'letterQ': ['bori:3'], 'letterAt': _ms(), 'letters': ['bori:1'],
    'epF': Friends.all[4].id, 'epS': 1, 'epDone': ['bori'],
    'epParts': {'dubu': 1}, 'epParts2': {'bori': 1}, 'epAt': _ms(),
    'evStory': ['onsen:notice'], 'packs': ['x'], 'invitedBy': 'someone',
    'invitedAt': _ms(), 'inviteRewarded': ['a'], 'shareDay': _today,
    'earnRate': 4.2e11,
    'runSecs': 7200,
    'runPrev': 1e9, 'runPrice': 1, 'runDay': 4,
    'tripFast': 4, 'tripGiftLv': 6, 'tripGemPart': 0.4,
    'landmarks': {'0': 3, '1': 2},
    'landmarkSeen': {'0': 1},
    'starterUntil': _ms(), 'starterShows': 2, 'hintMiss': 3, 'bareArea': 9,
    'goal': '4:9:4', 'renewNoted': 4, 'passNoticeSeen': 1,
    'bigNoticeDay': _today, 'gpPromos': 1, 'gpPromoAt': _ms(),
    'ppPromo': ['onsen', 2, 6], 'boostTokens': {'coins': 30},
    'boostSeen': {'coins': 30}, 'effects': ['petal'], 'effectOn': 'petal',
    'bag': _ms(const Duration(hours: 1)), 'seen': _ms(),
    'clockFloor': _ms(const Duration(hours: -1)),
    'maxDay': 20270105, 'trustDay': 20270105,
    'visitorNext': _ms(const Duration(minutes: 9)), 'merges': 4000,
    'guestStep': 3, 'guestThanks': true, 'guestAt': _ms(),
    'guestHere': 'yuja', 'guestTale': true,
    'guestCard': 'yuja||pond|0|1|idle', 'taleAt': _ms(),
    'stats': {'orders': 900, 'daysPlayed': 40, 'orderStars': 5000, 'trips': 3},
    'spSeen': [1, 2], 'spGemDay': _today, 'spStarDay': _today, 'spStarN': 2,
    'spDay': _today, 'spToday': 3, 'ach': {'merges': 2}, 'achV': 2,
    'mornDay': _today,
    'mail': [
      {
        'id': 'fg-1',
        'k': 'friendGift',
        'f': 'bori',
        't': 'mail.friendGift.0',
        'r': {'c': 5000},
        'at': _ms(),
      },
    ],
    'seedSeen': ['incomeUp:1'],
    'updateSeen': 1122, 'fgNext': _ms(const Duration(hours: 3)),
    'fgFrom': 'bori', 'playDay': _today, 'fdr': 2, 'nThx': true,
    // 여행: 절반 다녀온 친구 · 다녀와 코인을 든 친구 · 다녀와 별을 든 친구
    'trips': [
      Trip(
        friend: Friends.all[1].id,
        look: '',
        dest: 'yard',
        cost: 1e9,
        start: _at.subtract(Trips.length * 0.5),
        reward: const TripReward(gems: 5),
      ).toJson(),
      Trip(
        friend: Friends.all[2].id,
        look: '',
        dest: 'pond',
        cost: 1e9,
        start: _at.subtract(Trips.length * 2),
        first: true,
        reward: const TripReward(coins: 2e9),
      ).toJson(),
      Trip(
        friend: Friends.all[3].id,
        look: '',
        dest: 'pond',
        cost: 1e9,
        start: _at.subtract(Trips.length * 2),
        reward: const TripReward(stars: 30),
      ).toJson(),
    ],
    'tripRest': {'bori': _ms(const Duration(hours: 1))},
    'tripGift': {'yard': 3}, 'tripWeek': Trips.weekOf(_at),
    'tripWeekCount': {'bori|yard': 1}, 'tripBook': ['bori||yard'],
    'tripBookGot': ['yard:3'], 'tripTales': {'bori|yard': 1},
    'postcards': {
      'yard': ['bori||0'],
    },
    'tripGemDay': _today, 'tripGemCount': 1, 'tripCards': 2,
  });
  return j;
}

GameState _load(
  Map<String, dynamic> j, {
  DateTime Function()? clock,
  int seed = 1,
}) {
  final g = GameState(clock: clock ?? () => _at, random: Random(seed));
  expect(g.loadJson(jsonDecode(jsonEncode(j)) as Map<String, dynamic>), isTrue);
  return g;
}

/// 재단장해도 한 글자도 바뀌지 않는 것.
final _kept =
    '''
v born stageFx stageFxOff bloom bloomDay epoch checkIn checkInDay stamps stampStars decorAt album starDays evBase evGardens
bonusSp bookRows offersDay shopSeen designSeen revoked paid evPassOrd evPassDeal passMonths evPassSt
gemRefills econ life tut fob tips ordDay ordToday stOrdToday seedV perks level xp cells store
upg2 lv312 am2 aso abo ep adsDay ads hi areaBest areaIds bSeen bCharge
styles beds outfits ownedOutfits ownedStyles seenGoods friends bTrial quotaDay quotaBonus rerolls easyRerolls vault
passDay passAds passGems friendLv passUntil starter starterMore piggy buys piggyN eBundleDay
msKey msUntil msSeen evId evStep evDay qDay lastVisit qCounts evFree evPrem evPass souvenirs
field fTheme fSeen fPick badges diary storyIntro letterQ letterAt epF epS epDone epParts epParts2 epAt
letters evStory packs invitedBy invitedAt inviteRewarded shareDay landmarks landmarkSeen
starterUntil starterShows hintMiss lmRule goal renewNoted passNoticeSeen bigNoticeDay gpPromos gpPromoAt
ppPromo boostSeen effects effectOn bag seen clockFloor maxDay trustDay visitorNext merges
spSeen spGemDay spStarDay spStarN spDay spToday ach achV mornDay updateSeen fgNext fgFrom playDay welcome fdr nThx
seenHi lvOff savedAt tripRest tripGift tripWeek tripWeekCount tripBookGot postcards
tripGemDay tripGemCount tripCards keeps tripFast tripGiftLv tripGemPart
dress dressNew skin ring
guestStep guestThanks guestAt taleAt guestHere guestTale guestCard
'''
        .trim()
        .split(RegExp(r'\s+'))
        .toSet();

/// 새 회차 값으로 바뀌는 것 (null = 저장에서 사라진다).
const Map<String, Object?> _reset = {
  'stars': 0,
  'earnRate': null,
  'runSecs': 0,
  'starKeep': null, // 옛 부탁 별 효과는 그 회차에만 (D-443)
  'seedSeen': null,
  'area': 0,
  'placed': <int>[],
  'basket': 0,
  'bStep': null,
  'bareArea': null,
  'showcase': null,
  'featured': null,
  'upgSeenLv': <String, Object>{},
  'quotaUsed': <String, Object>{},
  'quotaRenew': _today,
  'renew': 5,
};

/// 셈이 있는 것: 바뀐 뒤가 맞는지.
typedef _Check = void Function(
  Map<String, dynamic> a,
  Map<String, dynamic> b,
  RenewGift gift,
);
final Map<String, _Check> _turned = {
  'coins': (_, b, _) => expect(b['coins'], 0),
  // 다음 재단장 조건 · 강화 값의 기준 (D-431)
  // 회차가 길었으면 18일치만큼만 (D-432): 논 날 40일째, 4일째에 시작한 회차
  'runPrev': (a, b, _) =>
      expect(b['runPrev'], (a['life'] - a['runStart']) * 18 / 36),
  'runDay': (_, b, _) => expect(b['runDay'], 40),
  'runPrice': (a, b, _) => expect(b['runPrice'], a['runPrice'] + 1),
  'runStart': (a, b, _) => expect(b['runStart'], a['life']),
  'seeds': (a, b, g) => expect(b['seeds'], a['seeds'] + g.seeds),
  'seedsT': (a, b, g) => expect(b['seedsT'], a['seedsT'] + g.seeds),
  'seedsC': (a, b, _) =>
      expect(b['seedsC'], Renewal.seedsFor((a['life'] as num).toDouble())),
  'gems': (a, b, g) {
    expect(g.gems, Renewal.giftGems);
    expect(b['gems'], a['gems'] + g.gems);
  },
  // 가득 채우고, 졸업 선물 100 + 절반 다녀온 친구 20
  'energy': (a, b, g) {
    expect(g.energy, Renewal.giftEnergy + 20);
    expect(b['energy'], _load(a).energyCap + g.energy);
  },
  'board': (_, b, _) => expect(b['board'], everyElement(isNull)),
  'nextId': (a, b, _) =>
      expect(b['nextId'], greaterThanOrEqualTo(a['nextId'] as int)),
  'up': (a, b, _) {
    final up = b['up'] as Map;
    for (final t in UpgradeType.values) {
      final want = t == UpgradeType.basketTier
          ? 2
          : Upgrades.autoLines.contains(t)
          ? Upgrades.autoStart
          : Renewal.startAtOne.contains(t)
          ? 1
          : null;
      expect(up[t.name] ?? 0, want ?? 0, reason: t.name);
    }
  },
  'upb': (a, b, _) {
    expect(b['upb']['basketTier'], 24);
    expect(b['upb']['flowerPower'], 70);
  },
  'orders': (_, b, _) {
    // 앞 회차의 높은 부탁은 가고, 새 부탁이 바로 하나
    expect(b['orders'], hasLength(1));
    expect(b['orders'][0]['l'], lessThan(12));
  },
  'offers': (a, b, _) => expect(b['offers'], [a['offers'][0]]),
  'gardens': (a, b, _) {
    expect(b['gardens'], hasLength(2));
    expect(b['gardens'][0], a['gardens'][0]);
  },
  'cards': (a, b, g) => expect(_sum(b['cards']), _sum(a['cards']) + 1),
  'newCards': (a, b, g) => expect(b['newCards'], contains(g.card.key)),
  'cardStreak': (_, _, _) {}, // 반짝 카드 뽑기 줄: 카드를 한 장 받아 움직인다
  for (final k in ['boost', 'boostE', 'boostL'])
    k: (a, b, g) {
      final mine =
          k == ['boost', 'boostE', 'boostL'][BoostKind.values.indexOf(g.boost)];
      expect(
        b[k] - a[k],
        mine ? Renewal.giftBoost.inMilliseconds : 0,
        reason: k,
      );
    },
  'boostTokens': (a, b, _) => expect(b['boostTokens'], a['boostTokens']),
  // 코인 부스트 결산은 새 회차 코인만
  'bGain': (a, b, _) => expect(b['bGain'], {'energy': 30.0}),
  // 도중에 온 친구 하트 1, 코인을 들고 온 친구 하트 2 · 수첩 · 횟수
  'deliv': (a, b, _) {
    int up(int i) =>
        b['deliv'][Friends.all[i].id] - a['deliv'][Friends.all[i].id];
    expect(up(1), Friends.deliveriesPerAffection);
    expect(up(2), 2 * Friends.deliveriesPerAffection);
    expect(up(3), 0);
  },
  // 다녀와 기다리던 여행은 이야기로도 남는다 (D-451)
  'tripTales': (a, b, _) =>
      expect(b['tripTales'], {...a['tripTales'] as Map, 'kwak|pond': 1}),
  'tripBook': (a, b, _) => expect(b['tripBook'], [
    ...a['tripBook'] as List,
    '${Friends.all[2].id}||pond',
  ]),
  'stats': (a, b, _) => expect(b['stats'], {...a['stats'] as Map, 'trips': 4}),
  // 안 받은 쪽지의 코인은 씨앗이 된다
  'mail': (a, b, _) {
    expect(b['mail'][0]['r'], isNull);
    expect(b['mail'][0]['c'], isTrue);
  },
  // 별을 들고 기다리는 친구만 그대로
  'trips': (a, b, _) {
    expect(b['trips'].take(2), [null, null]);
    expect(b['trips'][2], a['trips'][2]);
  },
};
int _sum(Object? m) => (m as Map).values.fold(0, (a, b) => a + (b as int));

String _source() => File('lib/game/game_state.dart').readAsStringSync();
String _cut(String src, String from, String to) {
  final i = src.indexOf(from);
  expect(i, greaterThanOrEqualTo(0), reason: from);
  return src.substring(i, src.indexOf(to, i));
}

String _saveCode(String src) =>
    _cut(src, '  Map<String, dynamic> toJson() {\n', '  String encode()') +
    _cut(src, '  Map<String, dynamic> _tripsJson()', '  void _tripsFromJson');

void _compare(int seed) {
  final g = _load(_rich(), seed: seed);
  expect(g.canRenew, isTrue);
  Map<String, dynamic> snap() =>
      jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>;
  final a = snap();
  final shown = g.renewSeedsWith(ad: true);
  expect(g.renew(withAd: true), shown);
  final gift = g.lastRenewGift!;
  expect(gift.seeds, shown);
  final b = snap();
  for (final k in {...a.keys, ...b.keys}) {
    if (_reset.containsKey(k)) {
      expect(b[k], _reset[k], reason: '$k 는 새로 시작한다');
    } else if (_turned.containsKey(k)) {
      _turned[k]!(a, b, gift);
    } else {
      expect(_kept, contains(k), reason: '$k 가 표에 없다');
      expect(jsonEncode(b[k]), jsonEncode(a[k]), reason: '$k 는 그대로 남는다');
    }
  }
}

void main() {
  test('표에는 저장하는 모든 키가 한 번씩 있고, 시험 저장에도 다 들어 있다', () {
    final keys = {
      for (final m in RegExp(
        r"(?:^ {4,6}|^ {4,6}if \(.*\) ?|^ {8})'(\w+)':",
        multiLine: true,
      ).allMatches(_saveCode(_source())))
        m[1]!,
    }..removeAll(['p', 'lm', 'lx', 'ly', 'ls', 'bg']); // 졸업 정원 안쪽 키
    final table = [..._kept, ..._reset.keys, ..._turned.keys];
    expect(table.toSet().length, table.length, reason: '두 번 적은 키');
    expect(
      keys.difference(table.toSet()),
      isEmpty,
      reason: '새 저장 키: 재단장 때 남길지 비울지 정해 표에 적는다',
    );
    expect(table.toSet().difference(keys), isEmpty, reason: '없어진 키');
    final before = _load(_rich()).toJson().keys.toSet();
    expect(keys.difference(before), isEmpty, reason: '시험 저장에 빠진 키');
  });

  // 졸업 선물(카드 · 부스트)이 무작위라 여러 번
  for (var seed = 1; seed <= 6; seed++) {
    test('재단장 앞뒤 저장을 키마다 비교한다 ($seed)', () => _compare(seed));
  }

  test('저장하지 않는 값도 모두 어떻게 할지 정해져 있다', () {
    final src = _source();
    // GameState 안의 바뀌는 필드 (final 목록 · 표 포함, static · getter 빼고)
    final cls = src.substring(src.indexOf('class GameState extends'));
    final fields = <String>{};
    for (final m in RegExp(
      r'^  (?=\S)(?!static|return|case|const|external)(?:late )?(?:final )?'
      r'(?:[\w<>?, ]+|\([^)]*\)\??) (\w+)(?: =[^>]|;)([^\n]*)',
      multiLine: true,
    ).allMatches(cls)) {
      fields.add(m[1]!);
      for (final n in RegExp(r', (\w+) = ').allMatches(m[2]!)) {
        fields.add(n[1]!);
      }
    }
    expect(
      fields,
      containsAll(['_winCoins', '_winSec', 'coins', '_restUntil']),
    );
    final save = _saveCode(src);
    final loose = {
      for (final f in fields)
        if (!RegExp('(?<!\\w)$f(?!\\w)').hasMatch(save)) f,
    };
    // 재단장 · 불러오기 때 비운다 ([GameState._clearScratch] 안에 꼭 있어야 한다)
    const scratch = {
      '_winCoins', '_winSec', '_noBuySecs', '_autoBuyClock',
      'autoMergeProgress', 'autoSpawnProgress', '_basketSaved', '_lastSale',
      '_restUntil', '_lastNewOrderAt', '_recentOrders', //
    };
    // 저장 키 이름이 다른 것 (getter 로 저장한다)
    const saved = {'_stars', '_basketsSeen'};
    // 회차와 상관없어 그대로 두는 것
    const stays = {
      // 도구 · 화면 신호 · 시계
      'tickNotifying', 'beat', '_sinceTick', '_rng', '_mono', '_maxSeenMono',
      '_events',
      'monotonic',
      '_clock',
      '_maxSeen',
      'loads',
      '_bulkHold',
      'debugNextGift', 'debugNextSpecial', 'debugFieldWeek',
      // 결제 · 계정 (화면이 채운다)
      'adFree', 'tipsKnown', 'paidKnown', 'lastPurchaseGems',
      // 재단장이 새로 적는 것
      'lastRenewGift',
      // 다른 값에서 다시 셈하는 것
      '_skyKey', '_skyBonus', '_cardTotals', '_lowFriend', '_lowFriendHour',
      // 손에 든 것 · 한 번 알림 · 손님 · 쉬는 시간 (금방 지나간다)
      '_holdAt', '_holdCell', '_emptyReported', '_lastBubble', '_lastRescue',
      '_friendTapReady', '_doneDay', '_backDue', '_fieldGuest', '_boostOn',
      'visitorUntil', 'guestId', 'guestTale',
    };
    expect(
      loose.difference({...scratch, ...stays, ...saved}),
      isEmpty,
      reason: '저장하지 않는 새 필드: 재단장 때 비울지 정해 적는다',
    );
    final clear = _cut(src, '  void _clearScratch() {', '\n  }\n');
    for (final f in scratch) {
      expect(clear, contains(f), reason: f);
    }
    for (final f in ['  int renew({', '  bool _loadJson(']) {
      expect(_cut(src, f, '\n  }\n'), contains('_clearScratch();'));
    }
  });

  test('저장 → 불러오기: 다른 게임이 떠 있던 자리에 불러와도 저장 그대로다', () {
    // 불러오면 빈 부탁 자리가 하나 찬다: 부탁과 그 번호는 빼고 본다
    String same(Map<String, dynamic> j) => jsonEncode(
      {...j}
        ..remove('orders')
        ..remove('nextId'),
    );
    final a = _load(_rich()).toJson();
    // 놀던 게임 (재던 수입 · 쉬는 친구 · 부스트가 있는 상태)
    final g = _load(_rich()..['earnRate'] = 9e12);
    for (var i = 0; i < 200; i++) {
      g.tick(1);
    }
    expect(g.loadJson(jsonDecode(jsonEncode(a)) as Map<String, dynamic>), true);
    expect(same(g.toJson()), same(a));
    // 아무것도 없는 새 저장을 불러오면 앞 게임 것이 하나도 남지 않는다
    final fresh = GameState(clock: () => _at).toJson();
    final h = _load(fresh).toJson();
    expect(
      g.loadJson(jsonDecode(jsonEncode(fresh)) as Map<String, dynamic>),
      true,
    );
    expect(same(g.toJson()), same(h));
  });

  test('다른 기기 저장으로 바꾸면 앞 게임에서 재던 수입이 섞이지 않는다', () {
    final g = _load(_rich());
    for (var i = 0; i < 290; i++) {
      g.tick(1);
    }
    final small = GameState(clock: () => _at)..level = 5;
    expect(g.loadJson(small.toJson()), isTrue);
    for (var i = 0; i < 20; i++) {
      g.tick(1);
    }
    expect(g.hourlyIncome, lessThan(1e5));
  });

  group('별 부탁', () {
    test('재단장하면 오늘 별 부탁이 다시 차고, 하루에 한 번만이다', () {
      var now = _at;
      final g = _load(_rich(), clock: () => now);
      final cap = g.starOrdersCapToday;
      expect(g.starOrdersLeftToday, cap - 40);
      final milestones = g.gems;
      g.renew();
      expect(g.starOrdersLeftToday, cap); // 광고로 받은 +2 도 그대로
      expect(g.ordersDoneToday, isFalse);
      expect(g.ordersToday, 40); // 단계 보상은 이어서 센다 (두 번 받지 않는다)
      expect(g.nextOrderMilestone, isNull);
      expect(g.gems - milestones, Renewal.giftGems);

      // 저장했다 다시 켜고 같은 날 또 재단장해도 그대로 (쓴 만큼 남는다)
      void again(int left) {
        final j = jsonDecode(jsonEncode(g.toJson())) as Map<String, dynamic>;
        j['quotaUsed'] = {'bori': 33};
        j['up']['basketTier'] = 30;
        j['area'] = g.renewNeedArea;
        j['life'] = (j['life'] as double) * 40;
        j.remove('runPrev'); // 수입 조건은 다른 시험에서 (D-431)
        expect(g.loadJson(j), isTrue);
        expect(g.renew(), greaterThan(0));
        expect(g.starOrdersLeftToday, left);
      }

      again(cap - 33);
      now = now.add(const Duration(days: 1));
      g.tick(1);
      expect(g.starOrdersLeftToday, cap - 2); // 새날: 광고 몫만 빠진다
      again(cap - 2);
    });

    test('오늘 쓴 별 부탁이 없으면 다시 채우기를 아껴 둔다', () {
      final g = _load(_rich()..['quotaUsed'] = <String, int>{});
      g.renew();
      expect(g.toJson()['quotaRenew'], '2027-1-1');
    });

    test('옛 저장에는 기록이 없다: 오늘 한 번 채울 수 있다', () {
      final j = _rich()..remove('quotaRenew');
      final g = _load(j);
      expect(g.toJson().containsKey('quotaRenew'), isFalse);
      g.renew();
      expect(g.starOrdersLeftToday, g.starOrdersCapToday);
    });
  });

  group('재단장 때 여행 간 친구', () {
    Trip trip(double p, {TripReward reward = const TripReward(stars: 9)}) =>
        Trip(
          friend: Friends.all[1].id,
          look: '',
          dest: 'yard',
          cost: 1e9,
          start: _at.subtract(Trips.length * p),
          reward: reward,
        );
    for (final (p, want) in [(0.0, 10), (0.2, 10), (0.5, 20), (0.9, 36)]) {
      test('${(p * 100).round()}% 다녀왔으면 에너지 $want · 하트 1', () {
        final g = _load(_rich()..['trips'] = [trip(p).toJson(), null, null]);
        final hearts = g.affection(Friends.all[1].id);
        expect(g.tripRenewEnergyTotal, want);
        final cap = g.energyCap; // 졸업 사진 카드가 에너지 통을 늘리기 전
        g.renew();
        expect(g.lastRenewGift!.energy, Renewal.giftEnergy + want);
        expect(g.energy, cap + Renewal.giftEnergy + want);
        expect(g.affection(Friends.all[1].id), hearts + 1);
        expect(g.trips.whereType<Trip>(), isEmpty);
      });
    }

    test('다녀와 기다리는 선물은 재단장 뒤에도 받는다', () {
      final g = _load(_rich());
      g.renew();
      final slot = g.tripReadySlot(Friends.all[3].id)!;
      expect(g.claimTrip(slot)!.got.stars, 30);
      expect(g.stars, 30);
    });
  });

  test('창을 보는 사이 남은 코인을 써도 보여 준 씨앗보다 적게 주지 않는다', () {
    final g = _load(_rich()..['coins'] = Renewal.coinsForSeeds(2000) / 2);
    final shown = g.renewSeedsWith(ad: false);
    expect(g.renewSavingsSeeds, greaterThan(0));
    g.coins = 0; // 자동 강화가 썼다
    expect(g.renewSeedsWith(ad: false), lessThan(shown));
    expect(g.renew(atLeast: shown), shown);
    expect(g.lastRenewGift!.seeds, shown);
  });

  test('재단장 조건이 안 되면 아무것도 바뀌지 않는다', () {
    final g = _load(_rich()..['area'] = 1);
    final a = jsonEncode(g.toJson());
    expect(g.canRenew, isFalse);
    expect(g.renew(withAd: true, atLeast: 500), 0);
    expect(jsonEncode(g.toJson()), a);
  });

  test('재단장 직후 부탁이 비지 않고, 판 되돌리기로 지난 코인을 못 가져온다', () {
    final g = _load(_rich());
    final cell = GameConfig.startCells.first;
    expect(g.sell(cell), greaterThan(0));
    expect(g.canUndoSell, isTrue);
    g.renew();
    expect(g.canUndoSell, isFalse);
    expect(g.orders, isNotEmpty);
  });
}
