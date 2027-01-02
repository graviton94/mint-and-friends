import 'dart:math';

/// 업적 · 쪽지 같은 장기 콘텐츠의 정의 (순수 데이터, 화면 문구는 i18n 키로).

// ------------------------------------------------------------------ 누적 기록

/// 업적이 세는 누적 기록. 저장 키 = 이름이므로 바꾸지 말 것 (추가만).
enum Stat {
  merges,
  maxMerges,
  spawns,
  orders,
  orderStars,
  decor,
  areas,
  sells,
  cellsBought,
  upgradesBought,
  visitors,
  bubblesPopped,
  friendTaps,
  adsWatched,
  daysPlayed,
  mailClaimed,
  giftsSent,
  coinsEarned,
  energySpent,
  gemsSpent,
  shopBuys,
  stylesBought,
  autoSpawns,

  /// 반짝 아이템을 합친 횟수 (D-150).
  specials,

  /// 여행을 다 다녀온 횟수 (D-342).
  trips,

  /// 더 큰 부탁을 들어준 횟수 · 한꺼번에 여행 보낸 친구가 가장 많았을 때 · 도장판을 다 채운 횟수 ·
  /// 아침에 들른 날 (D-408).
  bigOrders,
  tripTogether,
  stampBoards,
  mornings,
}

// ------------------------------------------------------------------ 업적

/// 보상 한 칸.
class Reward {
  final int coins;
  final int energy;
  final int stars;
  final int gems;
  const Reward({
    this.coins = 0,
    this.energy = 0,
    this.stars = 0,
    this.gems = 0,
  });

  bool get isEmpty => coins == 0 && energy == 0 && stars == 0 && gems == 0;

  Map<String, dynamic> toJson() => {
    if (coins > 0) 'c': coins,
    if (energy > 0) 'e': energy,
    if (stars > 0) 's': stars,
    if (gems > 0) 'g': gems,
  };

  static Reward fromJson(Map<String, dynamic>? j) => j == null
      ? const Reward()
      : Reward(
          coins: (j['c'] as num?)?.toInt() ?? 0,
          energy: (j['e'] as num?)?.toInt() ?? 0,
          stars: (j['s'] as num?)?.toInt() ?? 0,
          gems: (j['g'] as num?)?.toInt() ?? 0,
        );
}

/// 무엇을 세는 업적인지. [stat] 말고는 지금 가진 것 · 해 둔 것을 그대로 센다 (D-408).
enum AchKind {
  stat,
  coins,
  level,
  flowerLevel,
  snackLevel,
  teaLevel,
  dustLevel,
  friends,
  maxAffection,
  friendLevels,
  episodes,
  outfits,
  landmarks,
  styles,
  eventDecor,
  renews,
  tripBook,
  cards,
  goldCards,
}

/// 업적 창의 탭 (저장하지 않는다).
enum AchGroup { merge, friend, garden, trip, daily }

/// 업적 한 줄 (여러 단계). id 는 i18n `ach.<id>` (이름) · `ach.<id>.desc` ({n} = 목표).
class AchievementDef {
  final String id;
  final String icon; // 아이콘 토큰 (예: 'sparkle', 'item:flower:5')
  final AchKind kind;
  final Stat? stat;
  final AchGroup group;

  /// 손으로 정한 앞 단계들. 실제 단계는 [tiers].
  final List<int> base;

  /// 뒤 단계 간격 (D-408): 앞 단계 사이가 이보다 벌어지는 곳부터는 이 간격의 배수로 끝없이.
  /// 보통 유저가 2~3주에 한 단계씩, 몇 달 뒤에도 같은 빠르기로 열리게 잡는다.
  final int? every;

  /// 스스로 불어나는 값(코인 · 부탁 별)은 곱하기로 끝없이.
  final double? grow;

  /// 더 셀 것이 없는 업적의 끝.
  final int? cap;
  const AchievementDef(
    this.id,
    this.icon,
    this.kind,
    this.base, {
    this.stat,
    this.group = AchGroup.merge,
    this.every,
    this.grow,
    this.cap,
  });

  static final Map<String, List<double>> _cache = {};

  /// 단계 목표 (작은 것부터).
  List<double> get tiers => _cache[id] ??= _build();
  static const int maxTiers = 1000;

  /// 보기 좋은 수 (앞 두 자리만 남김: 1234 → 1200).
  static double nice(double v) {
    if (v < 100) return v.roundToDouble();
    final p = pow(10.0, (log(v) / ln10).floor() - 1).toDouble();
    return (v / p).round() * p;
  }

  List<double> _build() {
    final out = <double>[];
    for (final b in base) {
      if (every != null && out.isNotEmpty && b - out.last > every!) break;
      out.add(b.toDouble());
    }
    while ((every != null || grow != null) && out.length < maxTiers) {
      final last = out.last;
      final next = every != null
          ? ((last / every!).floor() + 1) * every!.toDouble()
          : nice(last * grow!);
      if (next > (cap ?? 1e300)) break;
      out.add(next);
    }
    if (cap != null && out.last < cap!) out.add(cap!.toDouble());
    return out;
  }

  /// [v] 로 도달한 단계 수.
  int reached(double v) {
    final t = tiers;
    var lo = 0, hi = t.length;
    while (lo < hi) {
      final m = (lo + hi) >> 1;
      t[m] <= v ? lo = m + 1 : hi = m;
    }
    return lo;
  }

  /// 단계별 보상 (코인 · 별은 game_state 가 지금 수입 · 장식 값에 맞춰 더 준다, D-064).
  /// 앞 단계는 조금씩 커지고, 아홉째 단계부터는 늘 같은 크기로 끝없이 (D-408).
  Reward rewardFor(int tier) => Reward(
    coins: (50 * pow(1.8, min(tier, 12))).round(),
    energy: tier < 1 ? 0 : min(25, 5 + 5 * (tier ~/ 2)),
    stars: tier < 2 ? 0 : min(20, (1.5 * pow(1.4, min(tier, 9))).round()),
    // 다섯 단계마다 셋, 나머지는 하나
    gems: tier < 2 ? 0 : (tier % 5 == 4 ? 3 : 1),
  );
}

class Achievements {
  static const List<AchievementDef> all = [
    // ---- 합치기
    AchievementDef(
      'merges',
      'sparkle',
      AchKind.stat,
      [10, 50, 200, 500, 1000, 2500, 5000, 10000, 25000],
      stat: Stat.merges,
      every: 20000,
    ),
    AchievementDef(
      'maxMerges',
      'trophy',
      AchKind.stat,
      [1, 3, 10, 25, 50],
      stat: Stat.maxMerges,
      every: 25,
    ),
    AchievementDef(
      'spawns',
      'basket',
      AchKind.stat,
      [50, 200, 1000, 3000, 8000, 20000],
      stat: Stat.spawns,
      every: 20000,
    ),
    AchievementDef(
      'energySpent',
      'energy',
      AchKind.stat,
      [100, 500, 2000, 6000, 15000],
      stat: Stat.energySpent,
      every: 20000,
    ),
    AchievementDef(
      'specials',
      'free_gift',
      AchKind.stat,
      [5, 25, 100, 300, 800, 1500],
      stat: Stat.specials,
      every: 1500,
    ),
    AchievementDef(
      'flowerLevel',
      'item:flower:8',
      AchKind.flowerLevel,
      [3, 5, 7, 9, 11, 13, 15],
      every: 1,
      cap: 30,
    ),
    AchievementDef(
      'snackLevel',
      'item:snack:8',
      AchKind.snackLevel,
      [3, 5, 7, 9, 11, 13, 15],
      every: 1,
      cap: 30,
    ),
    AchievementDef(
      'teaLevel',
      'item:tea:8',
      AchKind.teaLevel,
      [3, 5, 7, 9, 11, 13, 15],
      every: 1,
      cap: 30,
    ),
    AchievementDef(
      'dustLevel',
      'item:stardust:8',
      AchKind.dustLevel,
      [3, 5, 7, 9, 11, 13, 15],
      every: 1,
      cap: 30,
    ),
    AchievementDef(
      'bubblesPopped',
      'bubble',
      AchKind.stat,
      [1, 5, 20, 50, 100],
      stat: Stat.bubblesPopped,
      every: 100,
    ),
    AchievementDef(
      'sells',
      'coin',
      AchKind.stat,
      [5, 25, 100, 300],
      stat: Stat.sells,
      every: 250,
    ),
    // ---- 친구
    AchievementDef(
      'orders',
      'order_book',
      AchKind.stat,
      [5, 25, 100, 250, 500, 1000],
      stat: Stat.orders,
      group: AchGroup.friend,
      every: 1000,
    ),
    AchievementDef(
      'orderStars',
      'star',
      AchKind.stat,
      [10, 50, 150, 400, 1000, 2500, 6000],
      stat: Stat.orderStars,
      group: AchGroup.friend,
      grow: 1.4,
    ),
    AchievementDef(
      'bigOrders',
      'apple_crate',
      AchKind.stat,
      [1, 5, 20, 50],
      stat: Stat.bigOrders,
      group: AchGroup.friend,
      every: 50,
    ),
    AchievementDef('friends', 'friends', AchKind.friends, [
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      10,
      12,
      14,
      16,
    ], group: AchGroup.friend),
    AchievementDef(
      'friendLevels',
      'heart_level',
      AchKind.friendLevels,
      [10, 30, 60, 100],
      group: AchGroup.friend,
      every: 50,
      cap: 960,
    ),
    AchievementDef('maxAffection', 'heart', AchKind.maxAffection, [
      1,
      2,
      4,
      6,
      8,
      10,
      13,
      16,
    ], group: AchGroup.friend),
    AchievementDef('episodes', 'diary_page', AchKind.episodes, [
      1,
      3,
      6,
      9,
      12,
      16,
      20,
      24,
      28,
      32,
    ], group: AchGroup.friend),
    AchievementDef(
      'outfits',
      'outfit',
      AchKind.outfits,
      [2, 4, 7, 10],
      group: AchGroup.friend,
      every: 5,
    ),
    AchievementDef(
      'friendTaps',
      'hand_press',
      AchKind.stat,
      [10, 50, 200, 500],
      stat: Stat.friendTaps,
      group: AchGroup.friend,
      every: 500,
    ),
    AchievementDef(
      'giftsSent',
      'gift',
      AchKind.stat,
      [1, 10, 50],
      stat: Stat.giftsSent,
      group: AchGroup.friend,
      every: 50,
    ),
    // ---- 정원
    AchievementDef(
      'decor',
      'decorate',
      AchKind.stat,
      [1, 8, 16, 32, 48, 64, 96, 128],
      stat: Stat.decor,
      group: AchGroup.garden,
      every: 64,
    ),
    AchievementDef(
      'areas',
      'area_yard',
      AchKind.stat,
      [1, 2, 3, 4, 6, 8, 12, 16],
      stat: Stat.areas,
      group: AchGroup.garden,
      every: 8,
    ),
    AchievementDef(
      'landmarks',
      'landmark:0:6',
      AchKind.landmarks,
      [1, 4, 10, 20, 30],
      group: AchGroup.garden,
      every: 15,
    ),
    AchievementDef(
      'styles',
      'edit',
      AchKind.styles,
      [1, 4, 8, 16],
      group: AchGroup.garden,
      every: 16,
      cap: 192,
    ),
    AchievementDef(
      'eventDecor',
      'event_flag',
      AchKind.eventDecor,
      [1, 4, 8],
      group: AchGroup.garden,
      every: 8,
    ),
    AchievementDef(
      'renews',
      'renew',
      AchKind.renews,
      [1],
      group: AchGroup.garden,
      every: 1,
    ),
    AchievementDef(
      'level',
      'xp',
      AchKind.level,
      [5, 10, 15, 20, 25, 30],
      group: AchGroup.garden,
      every: 5,
    ),
    AchievementDef(
      'upgradesBought',
      'upgrade',
      AchKind.stat,
      [1, 10, 30, 60, 100, 200, 400, 800, 1500],
      stat: Stat.upgradesBought,
      group: AchGroup.garden,
      every: 1500,
    ),
    AchievementDef(
      'coinsEarned',
      'coinbag',
      AchKind.coins,
      [1000, 5000, 20000, 75000, 250000, 1000000],
      group: AchGroup.garden,
      grow: 10,
    ),
    AchievementDef(
      'cellsBought',
      'lock',
      AchKind.stat,
      [1, 3, 6, 10, 14, 18],
      stat: Stat.cellsBought,
      group: AchGroup.garden,
    ),
    // ---- 추억
    AchievementDef(
      // '정리 정돈'(보관함에 맡기기)은 그 창이 없어져 절대 깰 수 없었다 (D-342)
      'trips',
      'trip',
      AchKind.stat,
      [1, 5, 20, 60],
      stat: Stat.trips,
      group: AchGroup.trip,
      every: 60,
    ),
    AchievementDef(
      'tripTogether',
      'trip_sign',
      AchKind.stat,
      [2, 3],
      stat: Stat.tripTogether,
      group: AchGroup.trip,
    ),
    AchievementDef(
      'tripBook',
      'trip_book',
      AchKind.tripBook,
      [1, 5, 12, 24],
      group: AchGroup.trip,
      every: 16,
      cap: 192,
    ),
    AchievementDef(
      'cards',
      'album',
      AchKind.cards,
      [1, 5, 10],
      group: AchGroup.trip,
      every: 10,
    ),
    AchievementDef(
      'goldCards',
      'postcard',
      AchKind.goldCards,
      [1, 3],
      group: AchGroup.trip,
      every: 3,
    ),
    // ---- 매일
    AchievementDef(
      'daysPlayed',
      'calendar',
      AchKind.stat,
      [1, 3, 7, 14],
      stat: Stat.daysPlayed,
      group: AchGroup.daily,
      every: 14,
    ),
    AchievementDef(
      'stampBoards',
      'stamp',
      AchKind.stat,
      [1, 2],
      stat: Stat.stampBoards,
      group: AchGroup.daily,
      every: 2,
    ),
    AchievementDef(
      'mornings',
      'alarm',
      AchKind.stat,
      [3, 7, 14],
      stat: Stat.mornings,
      group: AchGroup.daily,
      every: 10,
    ),
    AchievementDef(
      'visitors',
      'friend:visitor',
      AchKind.stat,
      [1, 5, 20, 50],
      stat: Stat.visitors,
      group: AchGroup.daily,
      every: 50,
    ),
    AchievementDef(
      'mailClaimed',
      'letter',
      AchKind.stat,
      [1, 10, 50],
      stat: Stat.mailClaimed,
      group: AchGroup.daily,
      every: 50,
    ),
    AchievementDef(
      'adsWatched',
      'ad',
      AchKind.stat,
      [5, 25, 100, 200],
      stat: Stat.adsWatched,
      group: AchGroup.daily,
      every: 200,
    ),
  ];

  static int get totalGoals => all.fold(0, (a, d) => a + d.tiers.length);
}

/// 1.3.4 까지의 단계 목표 (D-408): 옛 저장에서 '아직 안 받은 보상'이 몇 단계였는지 셀 때만 쓴다.
class OldAchievements {
  /// 이 번호보다 낮은 저장은 옛 단계로 세어 새 단계로 옮긴다.
  static const int version = 2;

  /// id → (앞 단계, 곱하기, 더하기, 끝).
  static const Map<String, (List<int>, double?, int?, int?)> _defs = {
    'merges': (
      [10, 50, 200, 500, 1000, 2500, 5000, 10000, 25000, 50000],
      1.6,
      null,
      null,
    ),
    'maxMerges': ([1, 3, 10, 25, 50, 100], 1.6, null, null),
    'spawns': (
      [50, 200, 1000, 3000, 8000, 20000, 50000, 100000],
      1.6,
      null,
      null,
    ),
    'energySpent': (
      [100, 500, 2000, 6000, 15000, 40000, 100000],
      1.6,
      null,
      null,
    ),
    'flowerLevel': ([3, 5, 7, 9, 11, 13, 15], null, 1, 30),
    'snackLevel': ([3, 5, 7, 9, 11, 13, 15], null, 1, 30),
    'orders': (
      [5, 25, 100, 250, 500, 1000, 2500, 5000, 10000],
      1.6,
      null,
      null,
    ),
    'orderStars': ([10, 50, 150, 400, 1000, 2500, 6000], 1.6, null, null),
    'friends': ([2, 3, 4, 5, 6, 7, 8], null, null, null),
    'maxAffection': ([1, 2, 4, 6, 8], null, null, null),
    'friendTaps': ([10, 50, 200, 500, 1500, 4000], 1.6, null, null),
    'visitors': ([1, 5, 20, 50, 100, 250, 500], 1.6, null, null),
    'decor': ([1, 8, 16, 32, 48, 64, 96, 128], null, 16, null),
    'areas': ([1, 2, 3, 4, 6, 8, 12, 16], null, 2, null),
    'level': ([5, 10, 15, 20, 25, 30, 40, 50, 60, 75, 100], null, 5, null),
    'cellsBought': ([1, 3, 6, 10, 14, 18], null, null, null),
    'upgradesBought': ([1, 10, 30, 60, 100, 150, 200], 1.5, null, null),
    'coinsEarned': (
      [1000, 5000, 20000, 75000, 250000, 1000000, 5000000],
      4,
      null,
      null,
    ),
    'sells': ([5, 25, 100, 300, 1000], 1.6, null, null),
    'trips': ([1, 5, 20, 60, 150], 1.6, null, null),
    'bubblesPopped': ([1, 5, 20, 50, 150], 1.6, null, null),
    'daysPlayed': (
      [1, 3, 7, 14, 30, 60, 100, 200, 365, 500, 1000],
      null,
      50,
      null,
    ),
    'mailClaimed': ([1, 10, 50, 150, 400, 1000], 1.6, null, null),
    'giftsSent': ([1, 10, 50, 150, 400, 1000], 1.6, null, null),
    'adsWatched': ([5, 25, 100, 300, 1000], 1.6, null, null),
  };

  /// 옛 단계로 [v] 까지 도달한 수 (옛날에 없던 업적은 null).
  static int? reached(String id, double v) {
    final d = _defs[id];
    if (d == null) return null;
    final (base, grow, step, cap) = d;
    var n = base.where((t) => v >= t).length;
    if (n < base.length || (grow == null && step == null)) return n;
    for (var t = base.last.toDouble(); n < 400; n++) {
      t = grow != null ? AchievementDef.nice(t * grow) : t + step!;
      if (t > v || t > (cap ?? 9e18)) break;
    }
    return n;
  }
}

// ------------------------------------------------------------------ 쪽지

enum MailKind { notice, friendGift, social }

/// 쪽지 한 통. 제목 · 본문은 i18n 키 + 인자 (원격 공지는 text 를 그대로).
class Mail {
  final String id;
  final MailKind kind;

  /// 보낸 이: 동물 친구 id, 'team'(운영), 또는 소셜 친구 이름.
  final String from;
  final String titleKey;
  final Map<String, String> args;

  /// 원격 공지처럼 번역 키가 없는 글 (제목).
  final String? text;

  /// 본문: 원격 공지 본문, 또는 번역 키(bodyKey). 상세 창에 보인다.
  final String? body;
  final String? bodyKey;

  /// 재단장하면 코인만 빠진다 (D-404).
  Reward reward;
  final DateTime at;

  /// 읽음 / 받음 (보상이 있으면 받았을 때, 없으면 열어 봤을 때).
  bool claimed;

  /// 읽은 때 (읽은 쪽지는 [MailConfig.keepRead] 뒤 자동으로 지운다).
  DateTime? readAt;

  Mail({
    required this.id,
    required this.kind,
    required this.from,
    required this.titleKey,
    this.args = const {},
    this.text,
    this.body,
    this.bodyKey,
    this.reward = const Reward(),
    required this.at,
    this.claimed = false,
    this.readAt,
  });

  bool get hasReward => !reward.isEmpty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'k': kind.name,
    'f': from,
    't': titleKey,
    if (args.isNotEmpty) 'a': args,
    if (text != null) 'x': text,
    if (body != null) 'b': body,
    if (bodyKey != null) 'bk': bodyKey,
    if (readAt != null) 'ra': readAt!.millisecondsSinceEpoch,
    if (!reward.isEmpty) 'r': reward.toJson(),
    'at': at.millisecondsSinceEpoch,
    if (claimed) 'c': true,
  };

  static Mail fromJson(Map<String, dynamic> j) => Mail(
    id: j['id'] as String,
    kind: MailKind.values.byName(j['k'] as String? ?? 'notice'),
    from: j['f'] as String? ?? 'team',
    titleKey: j['t'] as String? ?? '',
    args: ((j['a'] as Map?) ?? {}).map((k, v) => MapEntry('$k', '$v')),
    text: j['x'] as String?,
    body: j['b'] as String?,
    bodyKey: j['bk'] as String?,
    readAt: j['ra'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch((j['ra'] as num).toInt()),
    reward: Reward.fromJson((j['r'] as Map?)?.cast<String, dynamic>()),
    at: DateTime.fromMillisecondsSinceEpoch((j['at'] as num).toInt()),
    claimed: j['c'] == true,
  );
}

/// 새 친구 환영 선물 (D-314): 플레이 2일째 · 3일째 처음 열면 쪽지로.
class Beginner {
  static const Reward day2 = Reward(energy: 100, gems: 10);
  static const Reward day3 = Reward(energy: 100, gems: 20);
}

class MailConfig {
  /// 동물 친구 깜짝 선물: 3~6시간마다, 받지 않은 선물은 최대 3통.
  static const Duration friendGiftMinGap = Duration(hours: 3);
  static const Duration friendGiftMaxGap = Duration(hours: 6);
  static const int friendGiftMaxUnread = 3;

  /// 쪽지 보관 개수 (오래된 받은 쪽지부터 지운다).
  static const int keep = 60;

  /// 읽은 쪽지는 이만큼 지나면 오래된 것부터 지운다.
  static const Duration keepRead = Duration(days: 14);

  /// 업데이트 안내 쪽지에 담는 작은 선물.
  static const int updateGiftEnergy = 30;

  /// 버전 이름은 그대로 두고 다시 올린 작은 수정 (D-442): 이 빌드부터 쓰던 사람에게는
  /// 업데이트 쪽지 · 선물이 또 가지 않는다 (새로 시작했거나 쪽지를 지운 사람도).
  static const (String, int) quietPatch = ('1.4.4', 1142);
}
