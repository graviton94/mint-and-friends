// 친구 여행 (D-298): 코인을 내고 친구를 6시간 여행 보내면 선물 · 엽서를 들고 온다.
// 확률 없음: 무엇을 들고 올지는 보내기 전에 보이고(여행지마다 정해진 순서로 돈다),
// 엽서 4장으로 만드는 사진 카드 등급도 엽서를 어떻게 모았는지(추억 점수)로 정해진다.
// 코인은 다이아로도 살 수 있어 무작위 보상을 주면 확률형 아이템이 되므로 (바이블 D-298).
import 'dart:math';

import 'tuning.dart';

enum TripGift { postcard, coins, stars, energy, gems, xp }

class Trips {
  /// 여행 시간 · 다녀온 친구가 쉬는 시간.
  static const Duration length = Duration(hours: 6);
  static const Duration rest = Duration(hours: 6);

  /// 끝까지 다녀오면 하트 (D-312).
  static const int hearts = 2;

  /// 재단장으로 도중에 돌아온 친구 (D-404): 다녀온 만큼의 에너지([energyGift] 까지, 적어도 이만큼)와 하트.
  static const int renewEnergyMin = 10;
  static const int renewHearts = 1;

  /// 1회차 재단장 뒤 열리고, 회차마다 자리 +1 (최대 3).
  static const int openRenewCount = 2;
  static const int maxSlots = 3;
  static int slotsFor(int renewCount, [int areaTop = 0]) =>
      renewCount < openRenewCount
      ? (areaTop >= openArea ? 1 : 0)
      : min(maxSlots, renewCount - 1);

  /// 첫 회차에도 네 번째 정원에 닿으면 한 자리로 열린다 (D-345).
  static const int openArea = 3;

  /// 여행지마다 이 순서로 선물이 돈다 (엽서 10번에 2번, D-298 시뮬로 주 1장 안팎).
  static const List<TripGift> cycle = [
    TripGift.postcard,
    TripGift.coins,
    TripGift.stars,
    TripGift.energy,
    TripGift.gems,
    TripGift.postcard,
    TripGift.coins,
    TripGift.xp,
    TripGift.stars,
    TripGift.coins,
  ];

  /// 처음 순서는 여행지마다 다르게 (모두 엽서부터 시작하지 않게).
  static int startIndex(String dest) {
    var h = 0;
    for (final c in dest.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return h % cycle.length;
  }

  /// 다이아 선물은 하루 이만큼 (넘으면 그날은 별로 바뀐다).
  static const int gemGiftsPerDay = 3;
  static const int gemGift = 5;
  static const int energyGift = 40;

  /// 비용 = 지금 시간당 수입 × [Tuning.tripCostHours]. 코인 선물 = 비용 × [Tuning.tripCoinReturn].
  /// 별 선물 = 지금 부탁 별 × [starOrders], 경험치 = 다음 레벨까지의 [xpShare].
  static const int starOrders = 4;

  /// 재단장한 회차의 비용 상한: 이번 회차에 번 코인의 이만큼 (D-404).
  static const double runShare = 0.25;
  static const double xpShare = 0.12;

  /// 엽서 이만큼 모이면 사진 카드 한 장.
  static int get postcardsPerCard => Tuning.tripPostcardsPerCard;

  /// 여행 수첩 (D-395): 여행지마다 다녀온 친구가 이만큼 모이면 다이아.
  static const List<(int, int)> bookMarks = [(3, 5), (6, 10), (10, 15)];

  /// 친구마다 여행지에서 들려주는 이야기 수 (`trip.d.<친구>.<여행지>.<번호>`, D-451).
  static const int tales = 2;

  /// 추억 점수 (다른 친구 − 1) + (다른 옷 − 1) + 인기 주간 엽서 수, 0~10.
  /// 이 점수 이상이면 반짝 · 황금. 여행 카드는 황금까지 (무지개는 출석 · 재단장만).
  static const int shinyScore = 5;
  static const int goldScore = 7;

  /// 인기 여행지: 스테이지 1·5·9 / 2·6·10 / 3·7·11 / 4·8·12 를 주마다 돌린다.
  /// [Tuning.tripPopularMask] 가 0 이 아니면 그 스테이지들 (비트 0 = 1스테이지).
  static bool popular(int stageIndex, int week) {
    final mask = Tuning.tripPopularMask;
    if (mask > 0) return (mask >> stageIndex) & 1 == 1;
    return stageIndex % 4 == (week + Tuning.tripPopularShift) % 4;
  }

  /// 주 번호 (월요일 0시에 바뀜). 2024-01-01 은 월요일.
  /// 날짜만 UTC 로 세어 서머타임에도 하루가 어긋나지 않게.
  static int weekOf(DateTime t) =>
      DateTime.utc(
        t.year,
        t.month,
        t.day,
      ).difference(DateTime.utc(2024)).inDays ~/
      7;

  /// 다음 주가 시작되기까지.
  static Duration untilNextWeek(DateTime t) {
    final start = DateTime(2024, 1, 1 + (weekOf(t) + 1) * 7);
    return start.difference(t);
  }
}

/// 보내기 전에 보여 주는 선물 (같은 값으로 들고 온다).
class TripReward {
  final double coins;
  final int stars;
  final int energy;
  final int gems;
  final int xp;
  final int postcards;
  const TripReward({
    this.coins = 0,
    this.stars = 0,
    this.energy = 0,
    this.gems = 0,
    this.xp = 0,
    this.postcards = 0,
  });

  TripReward scaled(double f) => TripReward(
    coins: coins * f,
    stars: (stars * f).floor(),
    energy: (energy * f).floor(),
    gems: (gems * f).floor(),
    xp: (xp * f).floor(),
    postcards: 0,
  );

  bool get isEmpty =>
      coins <= 0 &&
      stars <= 0 &&
      energy <= 0 &&
      gems <= 0 &&
      xp <= 0 &&
      postcards <= 0;

  Map<String, dynamic> toJson() => {
    if (coins > 0) 'c': coins,
    if (stars > 0) 's': stars,
    if (energy > 0) 'e': energy,
    if (gems > 0) 'g': gems,
    if (xp > 0) 'x': xp,
    if (postcards > 0) 'p': postcards,
  };

  static TripReward fromJson(Map j) => TripReward(
    coins: (j['c'] as num?)?.toDouble() ?? 0,
    stars: (j['s'] as num?)?.toInt() ?? 0,
    energy: (j['e'] as num?)?.toInt() ?? 0,
    gems: (j['g'] as num?)?.toInt() ?? 0,
    xp: (j['x'] as num?)?.toInt() ?? 0,
    postcards: (j['p'] as num?)?.toInt() ?? 0,
  );
}

/// 이번 주 이 친구 · 여행지에 몇 번째로 가는지에 따라: 0 그대로 · 1 절반 · 2+ 별 · 경험치로.
enum TripRepeat { fresh, half, swapped }

/// 지금 여행 중인 친구.
class Trip {
  final String friend;
  final String look; // '' = 기본 옷
  final String dest; // 구역 id
  final DateTime start;
  final double cost;
  final TripReward reward;
  final bool first; // 이 친구 · 옷 · 여행지 첫 여행
  final bool popular;

  /// 떠날 때 정해진 걸리는 시간 (D-431: 여행 강화로 짧아진다).
  final Duration length;
  const Trip({
    required this.friend,
    required this.look,
    required this.dest,
    required this.start,
    required this.cost,
    required this.reward,
    this.first = false,
    this.popular = false,
    this.length = Trips.length,
  });

  DateTime get end => start.add(length);

  /// 떠난 때만 옮긴 같은 여행 (앞서간 시계를 바로잡을 때).
  Trip shifted(Duration d) => Trip(
    friend: friend,
    look: look,
    dest: dest,
    start: start.add(d),
    cost: cost,
    reward: reward,
    first: first,
    popular: popular,
    length: length,
  );

  /// 0~1: 얼마나 다녀왔나 (시계가 뒤로 가면 0).
  double progress(DateTime now) {
    final s = now.difference(start).inSeconds / length.inSeconds;
    return s.isFinite ? s.clamp(0.0, 1.0) : 0;
  }

  bool done(DateTime now) => !now.isBefore(end);

  Map<String, dynamic> toJson() => {
    'f': friend,
    if (look.isNotEmpty) 'l': look,
    'd': dest,
    't': start.millisecondsSinceEpoch,
    'c': cost,
    'r': reward.toJson(),
    if (first) 'n': 1,
    if (popular) 'p': 1,
    if (length != Trips.length) 'm': length.inMinutes,
  };

  static Trip? fromJson(Object? o) {
    if (o is! Map) return null;
    final f = o['f'], d = o['d'], t = o['t'];
    if (f is! String || d is! String || t is! num) return null;
    return Trip(
      friend: f,
      look: o['l'] as String? ?? '',
      dest: d,
      start: DateTime.fromMillisecondsSinceEpoch(t.toInt()),
      cost: (o['c'] as num?)?.toDouble() ?? 0,
      reward: o['r'] is Map ? TripReward.fromJson(o['r']) : const TripReward(),
      first: o['n'] == 1,
      popular: o['p'] == 1,
      length: o['m'] is num
          ? Duration(minutes: (o['m'] as num).toInt())
          : Trips.length,
    );
  }
}

/// 엽서 한 장 (여행지마다 4장까지 모인다).
class Postcard {
  final String friend;
  final String look;
  final bool popular;
  const Postcard(this.friend, this.look, this.popular);
  String get key => '$friend|$look|${popular ? 1 : 0}';
  static Postcard? parse(String s) {
    final p = s.split('|');
    if (p.length != 3) return null;
    return Postcard(p[0], p[1], p[2] == '1');
  }

  /// 추억 점수 (0~10).
  static int score(List<Postcard> l) {
    if (l.isEmpty) return 0;
    return ({for (final p in l) p.friend}.length - 1) +
        ({for (final p in l) p.look}.length - 1) +
        l.where((p) => p.popular).length;
  }

  static int gradeIndex(int score) => score >= Trips.goldScore
      ? 2
      : score >= Trips.shinyScore
      ? 1
      : 0;
}

/// 여행이 끝나 받은 것 (돌아왔어요 창).
class TripResult {
  final Trip trip;
  final TripReward got;
  final bool recalled;
  final bool firstRecorded;

  /// 이번에 처음 들은 이야기 번호 (수첩에 남는다, 없으면 null).
  final int? newTale;
  final int postcardsNow; // 이 여행지에 모인 엽서 (카드가 되면 0)
  final Object? card; // 만들어진 사진 카드 (PhotoCard)
  final List<Postcard> used; // 카드가 된 엽서 4장
  const TripResult({
    required this.trip,
    required this.got,
    this.recalled = false,
    this.firstRecorded = false,
    this.newTale,
    this.postcardsNow = 0,
    this.card,
    this.used = const [],
  });
}

/// 여행 대사 (D-303): 친구 성격 × 여행지 × 상황 × 옷. 문장은 assets/i18n 의 trip.d/s/o 키,
/// 원본은 tool/trip_lines/lines_ko.py, 성격 정본은 docs/plan/personas.md.
class TripLines {
  /// 옷이 어울리는 여행지: 여기서만 옷 대사가 나온다.
  static const Map<String, List<String>> outfitFits = {
    'picnic': ['yard', 'orchard'],
    'summer': ['seaside', 'pond'],
    'autumn': ['mushroom_forest', 'orchard', 'bamboo_garden'],
    'winter': ['snow_village'],
    'pajama': ['starry_hill', 'cloud_garden', 'hot_spring'],
    'chef': ['greenhouse', 'orchard', 'candy_village'],
    'ocean': ['seaside', 'pond'],
    'starlight': ['starry_hill', 'cloud_garden'],
    'stargazer': ['starry_hill', 'cloud_garden'],
    'onsen': ['snow_village', 'hot_spring'],
    'cocoa': ['snow_village', 'candy_village'],
    'bloom': ['yard', 'greenhouse'],
    'rain': ['pond', 'seaside'],
    'leafy': ['greenhouse', 'mushroom_forest'],
    'rainbow': ['cloud_garden', 'starry_hill'],
    'beach': ['seaside', 'pond'],
    'meteor': ['starry_hill', 'cloud_garden'],
    'moon': ['bamboo_garden', 'pond'],
    'harvest': ['orchard', 'greenhouse'],
    'camp': ['mushroom_forest', 'starry_hill'],
    'snowfest': ['snow_village', 'hot_spring'],
    'sprout': ['greenhouse', 'yard'],
    'bee': ['greenhouse', 'orchard'],
    'golden': ['yard', 'greenhouse', 'orchard'],
    'royal': ['yard', 'cloud_garden'],
  };

  /// 친구마다 좋아하는 여행지 두 곳 (성격표 docs/plan/personas.md, D-306). 추천에서 같은 값이면 여기로.
  static const Map<String, List<String>> favorites = {
    'bori': ['yard', 'greenhouse'],
    'dubu': ['orchard', 'yard'],
    'kwak': ['pond', 'seaside'],
    'nabi': ['yard', 'hot_spring'],
    'dotori': ['mushroom_forest', 'orchard'],
    'mochi': ['bamboo_garden', 'greenhouse'],
    'danpung': ['starry_hill', 'mushroom_forest'],
    'kongtteok': ['greenhouse', 'candy_village'],
    'bogeul': ['seaside', 'pond'],
    'pposong': ['snow_village', 'candy_village'],
    'monggeul': ['orchard', 'cloud_garden'],
    'bangul': ['mushroom_forest', 'starry_hill'],
    'porong': ['cloud_garden', 'starry_hill'],
    'danbi': ['bamboo_garden', 'hot_spring'],
    'malang': ['candy_village', 'orchard'],
    'dalong': ['hot_spring', 'bamboo_garden'],
  };
  static bool favorite(String friend, String dest) =>
      favorites[friend]?.contains(dest) ?? false;

  static bool fits(String look, String dest) =>
      outfitFits[look]?.contains(dest) ?? false;

  /// 돌아왔을 때 한 줄: 앞에서부터 문장이 있는 첫 키를 쓴다.
  /// 첫 여행 > 어울리는 옷 > 인기 여행지(끝까지 다녀왔을 때 두 번에 한 번) > 친구 × 여행지 2개 중 하나 > 예전 공통.
  static List<String> back(
    Trip t, {
    bool first = false,
    bool recalled = false,
    int? tale,
  }) {
    final f = t.friend, d = t.dest;
    final seed = t.start.millisecondsSinceEpoch ~/ 1000 + f.length;
    return [
      if (first) 'trip.s.$f.first',
      // 수첩에 새로 남는 두 번째 이야기는 돌아온 자리에서 바로 들려준다
      if (tale != null && tale > 0) 'trip.d.$f.$d.$tale',
      if (t.look.isNotEmpty && fits(t.look, d)) 'trip.o.$f.${t.look}',
      if (t.popular && !recalled && seed.isEven) 'trip.s.$f.popular',
      'trip.d.$f.$d.${seed % 2}',
      'trip.d.$f.$d.${(seed + 1) % 2}',
      'trip.diary.$d.${seed % 2}',
      'trip.diary.any.${seed % 3}',
    ];
  }

  /// 이번 주에 또 갈 때 (half = 선물 절반, 아니면 별 · 경험치로).
  static List<String> again(String friend, bool half) => [
    'trip.s.$friend.${half ? 'half' : 'swap'}',
    half ? 'trip.again.half' : 'trip.again.swap',
  ];

  /// 일찍 부를 때.
  static List<String> recall(String friend) => [
    'trip.s.$friend.recall',
    'trip.recallSay',
  ];
}
