import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';

import 'sky.dart';
import 'config.dart';
import 'dress.dart';
import 'econ.dart';
import 'event_pass.dart';
import 'event_garden.dart';
import 'field_theme.dart';
import 'finale.dart';
import 'photo_cards.dart';
import 'trips.dart';
import 'tuning.dart';
import 'beds.dart';
import 'meta.dart';

export 'meta.dart';

class Item {
  final int id;
  final Chain chain;
  int level;

  /// 비눗방울 아이템이면 터지는 시각. 광고를 보면 꺼낼 수 있다. null 이면 보통 아이템.
  DateTime? bubbleUntil;

  /// 반짝 아이템 (D-150): 0 보통 · 1 선물 반짝(합치면 랜덤 보상) · 2 무지개(합치면 2단계 위).
  /// 합치면 효과를 한 번 쓰고 사라진다 (결과는 보통 아이템).
  int special;

  /// 부스트 방울 (D-246): 아이템 대신 이 부스트가 들어 있다. 꺼내면 아이템은 사라지고 부스트가 켜진다.
  BoostKind? boost;

  Item(
    this.id,
    this.chain,
    this.level, {
    this.bubbleUntil,
    this.special = 0,
    this.boost,
  });

  /// 같은 아이템을 새 번호로 (번호가 겹칠 때만, D-100).
  Item withId(int newId) => Item(
    newId,
    chain,
    level,
    bubbleUntil: bubbleUntil,
    special: special,
    boost: boost,
  );

  bool get isBubble => bubbleUntil != null;
  ItemDef get def => Chains.item(chain, level);

  Map<String, dynamic> toJson() => {
    'i': id,
    'c': chain.index,
    'l': level,
    if (bubbleUntil != null) 'b': bubbleUntil!.millisecondsSinceEpoch,
    if (special != 0) 'x': special,
    if (boost != null) 'bk': boost!.name,
  };

  static Item fromJson(Map<String, dynamic> j) => Item(
    j['i'] as int,
    Chain.values[j['c'] as int],
    j['l'] as int,
    bubbleUntil: j['b'] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch(j['b'] as int),
    special: (j['x'] as num?)?.toInt() ?? 0,
    boost: BoostKind.values.where((k) => k.name == j['bk']).firstOrNull,
  );
}

class Order {
  final int id;
  final String friendId;
  final Chain chain;
  final int level;
  final int stars;

  /// 정리 부탁 (D-054): 바구니보다 낮은 아이템을 원한다. 하루 별 부탁 한도 · 단계 보상에 세지 않는다.
  final bool cleanup;

  /// 에너지가 가득일 때 오는 더 큰 부탁 (업적이 센다, D-408).
  final bool big;
  const Order(
    this.id,
    this.friendId,
    this.chain,
    this.level,
    this.stars, {
    this.cleanup = false,
    this.big = false,
  });

  Order withStars(int s) =>
      Order(id, friendId, chain, level, s, cleanup: cleanup, big: big);

  ItemDef get item => Chains.item(chain, level);

  Map<String, dynamic> toJson() => {
    'i': id,
    'f': friendId,
    'c': chain.index,
    'l': level,
    's': stars,
    if (cleanup) 'x': true,
    if (big) 'b': true,
  };
  static Order fromJson(Map<String, dynamic> j) => Order(
    j['i'] as int,
    j['f'] as String,
    Chain.values[j['c'] as int],
    j['l'] as int,
    j['s'] as int,
    cleanup: j['x'] == true,
    big: j['b'] == true,
  );
}

/// 오늘의 시장 한 칸.
class ShopOffer {
  final Chain chain;
  final int level;
  final int price;
  bool sold;

  /// 0 보통 · 1 오늘의 무료 선물 · 2 부탁 도우미(지금 부탁의 한 단계 아래) · 3 다이아로 사는 고단계 · 4 광고 보고 받는 고단계.
  final int kind;
  ShopOffer(
    this.chain,
    this.level,
    this.price, {
    this.sold = false,
    this.kind = 0,
  });

  Map<String, dynamic> toJson() => {
    'c': chain.index,
    'l': level,
    'p': price,
    if (sold) 's': true,
    if (kind != 0) 'k': kind,
  };
  static ShopOffer fromJson(Map<String, dynamic> j) => ShopOffer(
    Chain.values[(j['c'] as num).toInt()],
    (j['l'] as num).toInt(),
    (j['p'] as num).toInt(),
    sold: j['s'] == true,
    kind: (j['k'] as num?)?.toInt() ?? 0,
  );
}

enum BuyResult { ok, noCoins, noGems, noSpace, sold, needAd }

enum StyleResult { ok, noCoins, noGems, notPlaced }

class _Sale {
  final int cell;
  final Item item;
  final double price;

  /// 수입 측정에 들어간 몫.
  final double measured;
  final DateTime at;
  _Sale(this.cell, this.item, this.price, this.measured, this.at);
}

enum TapResult { spawned, noEnergy, boardFull, basketEmpty }

enum MoveResult { none, moved, swapped, merged, maxMerged }

sealed class GameEvent {}

class DiscoveryEvent extends GameEvent {
  final Chain chain;
  final int level;
  final double bonus;

  /// 새 단계가 나온 칸 (판 위 'NEW!' 연출, D-190). 모르면 -1.
  final int cell;
  DiscoveryEvent(this.chain, this.level, this.bonus, {this.cell = -1});
}

/// 쉬는 동안 모인 코인을 받았다: 홈에서 코인이 코인 칸으로 날아간다 (D-349).
class CoinsHomeEvent extends GameEvent {
  CoinsHomeEvent(this.coins);
  final double coins;
}

class MaxMergeEvent extends GameEvent {
  final double payout;

  /// 합친 칸과 아이템 (판에서 코인으로 터지는 연출, D-361).
  final int cell;
  final Item item;
  MaxMergeEvent(this.payout, this.cell, this.item);
}

class OrderDeliveredEvent extends GameEvent {
  final String friendId;
  final int stars;
  final double coins;
  final bool affectionUp;
  final int xp;
  OrderDeliveredEvent(
    this.friendId,
    this.stars,
    this.coins,
    this.affectionUp, [
    this.xp = 0,
  ]);
}

/// 이벤트 정원에 장식을 놓았다 (D-240). [done] = 8자리를 다 채웠다.
class EventDecorEvent extends GameEvent {
  final EventGardenDef garden;
  final int slot;
  final bool done;
  EventDecorEvent(this.garden, this.slot, {this.done = false});
}

/// 정원 창을 이 구역으로 넘겨 달라 (이벤트 시트 · 도감에서 이벤트 정원 열기).
class ViewAreaEvent extends GameEvent {
  final int area;
  ViewAreaEvent(this.area);
}

class DecorPlacedEvent extends GameEvent {
  final int area;
  final int slot;
  DecorPlacedEvent(this.area, this.slot);
}

/// 앞마당 세 번째 장식 뒤: 찢어진 일기 위 조각 (D-315).
class ScrapFoundEvent extends GameEvent {}

/// 구역 중간 이야기를 볼 차례 (D-317).
class MidSceneEvent extends GameEvent {}

class FriendJoinedEvent extends GameEvent {
  final String friendId;
  FriendJoinedEvent(this.friendId);
}

/// 재단장 뒤 그 친구를 데려온 장식을 다시 놓았다 (D-178: 친구는 떠나지 않는다, 짧은 인사만).
/// 꾸미기 한 번에 (D-287): 여러 장식을 놓고 축하 창은 한 번. [back] = 다시 놀러 온 친구.
class DecorBulkEvent extends GameEvent {
  final int area;
  final List<int> slots;
  final List<String> back;

  /// 이번에 구역을 다 꾸몄으면 그 완성 알림 (축하 창 뒤에 이어서).
  final AreaCompletedEvent? completed;
  DecorBulkEvent(this.area, this.slots, this.back, this.completed);
}

class FriendBackEvent extends GameEvent {
  final String friendId;
  FriendBackEvent(this.friendId);
}

/// 정원 앨범 한 장 (D-178).
class GardenSnap {
  const GardenSnap({
    required this.run,
    required this.areas,
    required this.placed,
    required this.day,
    required this.styles,
    this.finished,
  });
  static const keep = 60;

  /// 몇 회차의 정원인지 · 완성한 구역 수 · 꾸미던 구역에 놓은 슬롯 · 날짜 · 입힌 디자인.
  final int run;
  final int areas;
  final List<int> placed;
  final String day;
  final Map<String, int> styles;

  /// 꾸미던 구역까지 완성했는가 (D-394). 예전 기록은 장식 8개가 곧 완성이었다.
  final bool? finished;
  bool get done => finished ?? placed.length >= Garden.slotsPerArea;

  bool isPlaced(int area, int slot) =>
      area < areas || (area == areas && placed.contains(slot));
  int styleOf(int area, int slot) => styles['$area:$slot'] ?? 0;

  Map<String, Object> toJson() => {
    'r': run,
    'a': areas,
    if (placed.isNotEmpty) 'p': placed,
    'd': day,
    if (styles.isNotEmpty) 's': styles,
    // 장식은 다 놓고 랜드마크를 안 세운 채 재단장했다
    if (!done && placed.length >= Garden.slotsPerArea) 'u': 1,
  };

  factory GardenSnap.fromJson(Map j) => GardenSnap(
    run: (j['r'] as num?)?.toInt() ?? 1,
    areas: (j['a'] as num?)?.toInt() ?? 0,
    placed: [for (final e in (j['p'] as List? ?? const [])) (e as num).toInt()],
    day: '${j['d'] ?? ''}',
    styles: {
      for (final e in ((j['s'] as Map?) ?? const {}).entries)
        '${e.key}': (e.value as num).toInt(),
    },
    finished: j['u'] == 1 ? false : null,
  );
}

/// 장식 8개를 다 놓아 이제 랜드마크만 세우면 완성 (D-394).
class LandmarkDueEvent extends GameEvent {
  final int area;
  LandmarkDueEvent(this.area);
}

class AreaCompletedEvent extends GameEvent {
  final int area;

  /// 이 구역을 처음 끝냈는가 (재단장 뒤 다시 끝낸 것이 아니라, D-178).
  final bool first;
  AreaCompletedEvent(this.area, {this.first = true});
}

/// 길을 놓아 [area] 구역으로 넘어갔다 (D-223).
class PathBuiltEvent extends GameEvent {
  final int area;

  /// 처음 가는 구역인가 (재단장 뒤 다시 온 것이 아니라).
  final bool first;
  PathBuiltEvent(this.area, {this.first = true});
}

class LevelUpEvent extends GameEvent {
  final int level;
  final List<Feature> unlocked;
  final double coins;
  final int stars;
  final int energy;
  final int gems;
  LevelUpEvent(
    this.level,
    this.unlocked,
    this.coins,
    this.stars,
    this.energy, [
    this.gems = 0,
  ]);
}

/// 화면 꾸미기 선물을 새로 받았다 (D-446).
class DressEvent extends GameEvent {
  final List<DressDef> got;
  DressEvent(this.got);
}

/// 합치기 연출용 (UI 이펙트 레이어가 사용).
class MergedEvent extends GameEvent {
  final int cell;
  final int level;

  /// 자동 합치기가 합쳤다: 소리를 작게 (D-342).
  final bool auto;
  MergedEvent(this.cell, this.level, {this.auto = false});
}

/// 반짝 아이템을 합쳤다 (D-150): 선물이면 [reward], 무지개면 [rainbow].
class SpecialMergeEvent extends GameEvent {
  final int cell;
  final Reward? reward;
  final bool rainbow;
  SpecialMergeEvent(this.cell, {this.reward, this.rainbow = false});
}

/// 반짝 아이템이 처음 나왔다 (종류마다 한 번 안내).
class SpecialFoundEvent extends GameEvent {
  final int cell;
  final int kind;

  /// 이 종류를 처음 본다 (설명 알림)
  final bool first;

  /// 자동 놓기에서 나왔다: 소리는 작게, 진동은 없이 (D-114 · D-342).
  final bool auto;
  SpecialFoundEvent(
    this.cell,
    this.kind, {
    this.first = false,
    this.auto = false,
  });
}

/// 바구니에서 한 단계 높은 아이템이 나왔다 (행운, D-080).
class LuckySpawnEvent extends GameEvent {
  final int cell;

  /// 몇 단계 높게 (1 보통, 2 대박).
  final int jump;

  /// 행운 부스트가 없었으면 안 나왔을 행운 (D-246): 글자를 늘 띄운다.
  final bool byBoost;

  /// 자동 놓기에서 나왔다: 소리는 작게, 진동은 없이 (D-114 · D-342).
  final bool auto;
  LuckySpawnEvent(
    this.cell, {
    this.jump = 1,
    this.byBoost = false,
    this.auto = false,
  });
}

/// 에너지 절약 부스트가 터져 바구니 한 번이 무료였다 (D-246).
class EnergySavedEvent extends GameEvent {}

/// 부스트 하나가 끝났다 (D-246). [gain] = 코인은 더 번 코인, 에너지는 아낀 에너지, 행운은 더 나온 횟수.
class BoostEndEvent extends GameEvent {
  final BoostKind kind;
  final double gain;
  BoostEndEvent(this.kind, this.gain);
}

class BubbleEvent extends GameEvent {
  final int cell;
  BubbleEvent(this.cell);
}

/// 에너지가 바닥나 바구니를 못 눌렀다 (바닥날 때마다 한 번).
class EnergyEmptyEvent extends GameEvent {}

/// 계절 세트(한 구역 8종)를 다 모았다.
class MaxGiftEvent extends GameEvent {
  final String friendId;
  final double coins;
  final int stars;
  final Chain chain;
  final int level;
  MaxGiftEvent(this.friendId, this.coins, this.stars, this.chain, this.level);
}

/// 지표용 (D-118): 기능 사용 기록 (강화 · 부스트 · 퀘스트 · 이벤트 보상 · 세트 …). 화면은 쓰지 않는다.
class TrackEvent extends GameEvent {
  final String name;
  final Map<String, Object> params;
  TrackEvent(this.name, [this.params = const {}]);
}

/// 친구 이야기 토막: 시작(step 0) · 중간(1 · 2) · 완성(3, done). [second] 는 두 번째 이야기 (D-365).
class EpisodeEvent extends GameEvent {
  final String friendId;
  final int step;
  final bool done, second;
  EpisodeEvent(
    this.friendId,
    this.step, {
    this.done = false,
    this.second = false,
  });
}

/// 정원사 일기 한 장을 찾았다 (구역 완성).
class DiaryEvent extends GameEvent {
  final int page;
  DiaryEvent(this.page);
}

/// 이벤트 사다리 한 칸 올랐다.
class EventStepEvent extends GameEvent {
  final int step;
  EventStepEvent(this.step);
}

/// 저금통: 깰 수 있게 됨(full=false) · 가득 참(full=true).
class PiggyEvent extends GameEvent {
  final bool full;
  PiggyEvent(this.full);
}

/// 단계 묶음이 새로 열렸다 (24시간).
class MilestoneOfferEvent extends GameEvent {
  final String key;
  MilestoneOfferEvent(this.key);
}

/// 출석 도장을 받았다 (D-158). [n] = 이번 주기 도장 수.
class StampEvent extends GameEvent {
  final int n;
  StampEvent(this.n);
}

/// 도장 7개: 그 주 친구 앨범 사진 (D-158).
/// 사진 카드를 얻었다 (D-239). [count] = 얻은 뒤 같은 카드 장 수, [source] = 문구 키.
/// 깜짝 손님의 선물 (D-455).
typedef GuestGift = ({
  double coins,
  int stars,
  int energy,
  int gems,
  BoostKind? boost,
  PhotoCard? card,
});

class CardEvent extends GameEvent {
  final PhotoCard card;
  final int count;
  final String source;
  CardEvent(this.card, this.count, this.source);
}

class OrderMilestoneEvent extends GameEvent {
  final int count;
  final int gems;
  OrderMilestoneEvent(this.count, this.gems);
}

/// 오늘 별 부탁을 모두 썼다 (하루 한 번, 분석용: 한도가 너무 빡빡한지 본다).
class OrdersDoneEvent extends GameEvent {
  final int ordersToday;
  OrdersDoneEvent(this.ordersToday);
}

/// 재단장 졸업 선물 (D-252): 파티 화면이 보여 준다.
class RenewGift {
  const RenewGift({
    required this.round,
    required this.seeds,
    required this.gems,
    required this.energy,
    required this.boost,
    required this.card,
    required this.cardCount,
    required this.newBadge,
    this.keepsake,
  });

  /// 끝낸 재단장 횟수 (1 = 첫 졸업).
  final int round;
  final int seeds;
  final int gems;
  final int energy;
  final BoostKind boost;
  final PhotoCard card;
  final int cardCount;

  /// 이번에 새로 받은 배지 단계 (0 = 없음).
  final int newBadge;

  /// 이번 회차에 받은 기념품 (D-265, 없으면 null).
  final Keepsake? keepsake;
}

/// 졸업 정원에 놓은 조각 하나 (D-265). [key]: 'd:구역:자리' · 'e:이벤트:자리' · 'souv:그림'.
class FieldPiece {
  FieldPiece(this.key, this.style, this.x, this.y, [this.scale = 1]);
  final String key;
  final int style;
  double x, y;

  /// 고른 크기 (D-386). 1 이면 저장하지 않는다 (예전 앱은 다섯째 값을 그냥 지나친다).
  double scale;

  List<Object> toJson() => [key, style, x, y, if (scale != 1) scale];
  static FieldPiece? fromJson(Object? j) {
    if (j is! List || j.length < 4) return null;
    return FieldPiece(
      '${j[0]}',
      (j[1] as num).toInt(),
      (j[2] as num).toDouble(),
      (j[3] as num).toDouble(),
      j.length > 4 ? clampScale((j[4] as num).toDouble()) : 1,
    );
  }

  static double clampScale(double v) => v.isFinite
      ? v.clamp(FieldGarden.minScale, FieldGarden.maxScale).toDouble()
      : 1;
}

/// 졸업 정원에 놓을 수 있는 것 하나 (한 번이라도 연 장식 · 기념품).
class FieldOption {
  const FieldOption(this.key, this.def, this.style);
  final String key;

  /// 그림 · 이름 (기념품은 id 가 'souv:그림').
  final DecorDef def;
  final int style;
}

class RenewEvent extends GameEvent {
  final int round;
  final int seeds;
  RenewEvent(this.round, this.seeds);
}

class SeasonSetEvent extends GameEvent {
  final int area;
  final int style;
  SeasonSetEvent(this.area, this.style);
}

/// 보상형 광고를 끝까지 봤다.
/// 다이아를 썼다 (어디에 · 얼마나) — 분석용.
/// 새 쪽지가 왔다 (게임 안 '편지가 도착했어요' 알림).
class MailEvent extends GameEvent {
  final Mail mail;
  MailEvent(this.mail);
}

/// 랜드마크를 세웠거나 그림 단계가 올랐다 (D-048).
class LandmarkEvent extends GameEvent {
  final int area;
  final int level;
  final bool newStage;

  /// 이걸 세워 정원이 완성됐다 (D-394): 완성 축하가 이어지니 따로 창을 띄우지 않는다.
  final bool finishes;
  LandmarkEvent(
    this.area,
    this.level, {
    required this.newStage,
    this.finishes = false,
  });
}

/// 생산력 강화가 25단계 고비를 넘어 ×2 가 됐다 (D-048).
class UpgradeMilestoneEvent extends GameEvent {
  final UpgradeType type;
  final int level;
  UpgradeMilestoneEvent(this.type, this.level);
}

class GemsSpentEvent extends GameEvent {
  final int amount;
  final String what;
  GemsSpentEvent(this.amount, this.what);
}

class AdRewardEvent extends GameEvent {
  final String kind;
  AdRewardEvent(this.kind);
}

/// 튜토리얼 단계가 바뀌었다 (첫 몇 분에 어디서 멈추는지 보는 지표).
class TutorialStepEvent extends GameEvent {
  final int step;
  TutorialStepEvent(this.step);
}

class SoldEvent extends GameEvent {
  final Item item;
  final double price;
  SoldEvent(this.item, this.price);
}

/// 오래 쉬다 온 날 가장 친한 친구가 건네는 작은 선물 ([GameState.takeBackGift]).
class BackGift {
  const BackGift({
    required this.friend,
    required this.energy,
    required this.stars,
  });
  final String friend;
  final int energy, stars;

  /// 마지막으로 논 날에서 이만큼 지나야 '돌아왔다'.
  static const int days = 3;
  static const int energyGift = 60;

  /// 별 = 지금 정원 장식 평균 값 × 이만큼 (장식이 별 한두 개인 첫 정원에서도 [starMin] 은 준다).
  static const double starShare = 0.5;
  static const int starMin = 10;
}

class OfflineReward {
  final Duration away;
  final double coins;

  /// 한도(cap)까지 다 찼는지 (실제로 나가 있던 시간이 한도보다 길었다, D-157)
  final bool full;
  final Duration cap;
  const OfflineReward(
    this.away,
    this.coins, {
    this.full = false,
    this.cap = Duration.zero,
  });
}

/// 별이 모여 할 수 있게 된 일 ([GameState.starGoal]).
enum GoalKind { decor, landmark, way }

/// 0.1초마다 뛰는 게임의 박자 (D-403). 코인 숫자 · 차오르는 칸처럼 매끄러워야 하는 것만 듣는다.
class GameBeat extends ChangeNotifier {
  void _hit() => notifyListeners();
}

/// 게임의 모든 규칙과 상태. UI·광고·저장소와 분리되어 있어 단위 테스트할 수 있다.
class GameState extends ChangeNotifier {
  /// 틱이 알리는 중인지 (D-157). 창은 스크롤 중엔 끝난 뒤에 다시 그린다.
  bool tickNotifying = false;

  /// 지금 알림이 시간만 흐른 것인지: 게임이 아닌 여러 가지를 묶어 듣는 창이 가려 듣는다 (D-453).
  static bool ticking = false;

  /// 0.1초 박자. 화면 전체([notifyListeners])는 1초에 한 번만 알린다: 전에는 상점 · 꾸미기 · 친구 창이
  /// 열려 있는 동안 창 전체와 뒤의 첫 화면을 1초에 열 번 다시 만들었다 (D-403).
  final GameBeat beat = GameBeat();
  double _sinceTick = 1;
  GameState({
    Random? random,
    DateTime Function()? clock,
    bool monotonic = false,
  }) : _rng = random ?? Random(),
       _clock = clock ?? DateTime.now,
       _mono = monotonic ? (Stopwatch()..start()) : null {
    lastSeen = _clock();
    startedAt = lastSeen;
    nextVisitorAt = _clock().add(GameConfig.visitorFirst);
    // 새 게임만 (D-211): 저장을 불러오면 fromJson 이 저장 값(없으면 false)으로 덮는다
    firstOrderBonus = true;
    _fillOrders();
    _sendWelcome();
  }

  /// 새 계정 튜토리얼 첫 부탁은 별 [tutorialOrderStars] 개 (D-211): 첫 장식(별 3)까지 한 번에.
  /// 첫 부탁을 전달하면 꺼진다. 예전 저장(키 없음)은 false 라 소급되지 않는다.
  bool firstOrderBonus = false;
  static const int tutorialOrderStars = 3;

  /// 막 시작한 사람: 튜토리얼 중이거나 아직 Lv1 (업데이트 창을 미룬다, D-316).
  bool get newcomer => _inTut || level < 2;

  bool get _inTut => tutorial >= 0 && tutorial < 99;

  /// 첫 부탁의 별을 보너스 값으로 (부탁 말풍선에도 그대로 보이게).
  void _applyFirstOrderBonus() {
    if (!firstOrderBonus || !_inTut || stat(Stat.orders) > 0) return;
    if (orders.isEmpty) return;
    final o = orders.first;
    if (o.stars < tutorialOrderStars) {
      orders[0] = o.withStars(tutorialOrderStars);
    }
  }

  final Random _rng;
  final DateTime Function() _clock;

  /// 앱이 켜진 동안 실제로 흐른 시간 (기기 시계를 뒤로 돌려도 게임 시각이 멈추지 않게, D-262).
  final Stopwatch? _mono;
  int _maxSeenMono = 0;

  /// 지금 시각이 서버 시각으로 확인됐는지 (앱이 연결한다). 없거나 false 면 하루 초기화를
  /// 마지막으로 확인된 날의 다음 날까지만 (인터넷을 끄고 날짜를 하루씩 넘기며 하루 보상을 받지 못하게).
  static bool Function()? clockTrusted;

  /// 서버 시각으로 확인된 가장 늦은 날 (yyyymmdd).
  int _trustDay = 0;
  final _events = StreamController<GameEvent>.broadcast();
  Stream<GameEvent> get events => _events.stream;

  /// 미리보기 · 테스트용: 바구니가 늘 행운(+1단계)으로 나온다.
  static bool debugAlwaysLucky = false;

  /// 미리보기 · 테스트용: 이벤트를 직접 흘려보낸다.
  void debugEmit(GameEvent e) => _events.add(e);

  /// 이미 넣은 코인이 코인 칸으로 날아가는 모습만 (D-349).
  void showCoinsHome(double coins) => _events.add(CoinsHomeEvent(coins));

  double coins = 0;

  /// 별. 늘어난 만큼은 그날 번 별로 적는다 (이벤트 정원 장식 값 = 유저마다의 하루 별 수입, D-240).
  int _stars = 0;
  int get stars => _stars;
  set stars(int v) {
    final d = v - _stars;
    _stars = v;
    if (d > 0) _noteStars(d);
  }

  /// 날짜 → 그날 번 별 (최근 8일만).
  final Map<String, int> starDays = {};
  void _noteStars(int d) {
    final k = _dayKey(now);
    starDays[k] = (starDays[k] ?? 0) + d;
    if (starDays.length > 8) {
      final keys = starDays.keys.toList()..sort(_dayCmp);
      for (final x in keys.take(starDays.length - 8)) {
        starDays.remove(x);
      }
    }
  }

  static int _dayCmp(String a, String b) {
    List<int> p(String s) => [
      for (final x in s.split('-')) int.tryParse(x) ?? 0,
    ];
    final x = p(a), y = p(b);
    for (var i = 0; i < 3 && i < x.length && i < y.length; i++) {
      if (x[i] != y[i]) return x[i] - y[i];
    }
    return 0;
  }

  /// 하루 별 수입: 오늘을 뺀 최근 논 날(이레까지)의 평균. 며칠에 한 번 오는 큰 부탁도 수입이라 그대로 넣는다 (D-355).
  /// 기록이 없으면 지금 구역 장식 평균 값으로 어림.
  int get dailyStarIncome {
    final today = _dayKey(now);
    final v = [
      for (final e in starDays.entries)
        if (e.key != today) e.value,
    ];
    if (v.isNotEmpty) return (v.reduce((a, b) => a + b) / v.length).round();
    final avg =
        [for (var i = 0; i < Garden.slotsPerArea; i++) decorCost(i)]
            .reduce((a, b) => a + b) /
        Garden.slotsPerArea;
    return avg.round();
  }

  double lifetimeCoins = 0;

  // ---- 튜토리얼 · 기능 안내 (계정 저장, 기기 설정이 아니라): -1 = 예전 저장(기기 값 사용)
  int tutorial = 0;
  final Set<String> tipsSeen = {};
  void markTip(String k) {
    if (tipsSeen.add(k)) notifyListeners();
  }

  bool tipsKnown = true;
  void setTutorial(int step) {
    if (step != tutorial) _events.add(TutorialStepEvent(step));
    tutorial = step;
    notifyListeners();
  }

  // ---- 정원 재단장 (D-031)
  /// 몇 번째 회차인가 (1부터).
  int renewCount = 1;

  /// 지금까지 받은 황금 씨앗 (영구 수입 배율) · 쓸 수 있는 씨앗.
  int seedsTotal = 0;
  int seeds = 0;

  /// 공식으로 받은 씨앗 (광고 보너스 제외). 받을 씨앗 = 누적 코인으로 정해지는 몫 − 이 값 (D-038).
  int seedsClaimed = 0;

  /// 이번 회차가 시작될 때의 누적 코인 (이번 회차에 번 코인 = lifetimeCoins − 이 값).
  double runStartCoins = 0;
  final Map<SeedPerk, int> seedPerks = {};
  int perkLv(SeedPerk p) => seedPerks[p] ?? 0;

  double get runCoins => max(0, lifetimeCoins - runStartCoins);
  double get seedMultiplier =>
      (1 + Renewal.seedIncome * seedsTotal) * _seedIncomePerk;
  double get _seedIncomePerk =>
      pow(Renewal.incomePerk, perkLv(SeedPerk.incomeUp)).toDouble();

  /// 지금까지 번 모든 코인으로 정해지는 씨앗 몫 (쿠키 클리커 · 애드캡 방식: 같은 지점에서 다시 해도 0).
  int get seedsEntitled => Renewal.seedsFor(lifetimeCoins);
  bool get canRenew =>
      lv(UpgradeType.basketTier) >= Renewal.needTierAt(renewCount) &&
      renewAreaReady &&
      renewCoinsReady;

  /// 직전 회차에 번 코인 (D-431). 이 값이 없는 예전 저장은 0: 다음 재단장부터 센다.
  /// 회차가 [Econ.runGateDays]일보다 길었으면 그 날수만큼만 친다 (D-432): 그대로 두면 한 번 길어진 회차가
  /// 다음 조건을 키우고, 그 회차가 또 길어져 뒤로 갈수록 40일까지 늘어졌다.
  double prevRunCoins = 0;

  /// 이번 회차를 시작한 날 (논 날 수). 예전 저장은 null: 다음 재단장부터 센다.
  int? runStartDay;

  /// D-431 뒤로 재단장한 횟수: 코인 강화 값이 회차마다 [Econ.runPrice] 배. 예전 저장은 0 에서 시작한다.
  int priceRuns = 0;

  /// 이번 회차에 벌어야 하는 코인: 직전 회차의 [Econ.runGate] 배.
  double get _runGateCoins => Econ.runGate(renewCount) * prevRunCoins;
  bool get renewCoinsReady =>
      renewSeedsPreview >= renewMinSeeds && runCoins >= _runGateCoins;

  /// 이번 회차 졸업에 필요한 씨앗 (D-278: 높은 회차는 가진 씨앗만큼).
  /// 업데이트하던 회차([priceRuns] 0)는 예전 조건 그대로 (D-432).
  int get renewMinSeeds {
    final n = Renewal.minSeedsFor(renewCount, seedsTotal);
    return priceRuns == 0 &&
            renewCount > 1 &&
            renewCount < Renewal.lateRunBefore
        ? min(n, Renewal.minSeedsBefore)
        : n;
  }

  /// 이번 회차에 재단장하려면 완성해야 하는 정원 수 (D-403: 전에는 그다음 정원에 들어서야 했다.
  /// 이제 마지막 정원의 엔딩을 보면 재단장과 다음 정원 가운데 고른다).
  /// 아직 열리지 않은 정원까지 바라지는 않는다 (D-430).
  /// 업데이트하던 회차([priceRuns] 0)는 예전 조건 그대로 (D-439: 할 수 있던 재단장이 막히지 않게).
  int get renewNeedArea => min(
    priceRuns == 0
        ? Renewal.needAreaBefore(renewCount)
        : Renewal.needArea(renewCount),
    Garden.live.where((a) => !_held(a.id)).length,
  );
  bool get renewAreaReady => gardensDone >= renewNeedArea;

  /// 재단장할 수 있게 되기까지 더 벌어야 하는 코인 (씨앗 [Renewal.minSeeds]개, D-160).
  double get coinsToRenew => max(0, renewCoinsTarget - lifetimeCoins);
  int get renewSeedsPreview => max(0, seedsEntitled - seedsClaimed);

  /// 남은 코인으로 더 받는 씨앗 (D-277).
  int get renewSavingsSeeds => Renewal.savingsSeeds(
    renewSeedsPreview,
    coins + tripCoinsOut + mailCoins,
    runCoins,
  );

  /// 안 받은 쪽지에 든 코인. 지갑의 코인처럼 재단장하면 씨앗으로 바뀐다 (D-404):
  /// 남겨 두면 지난 회차 몇 시간치 코인으로 새 회차의 첫 바구니들을 건너뛰었다.
  double get mailCoins =>
      mail.fold(0.0, (a, m) => m.claimed ? a : a + m.reward.coins);

  /// 재단장하면 받는 씨앗: 확인 창과 실제 지급이 같은 셈을 쓴다 (D-404).
  int renewSeedsWith({required bool ad}) =>
      (ad ? (renewSeedsPreview * Renewal.adBonus).round() : renewSeedsPreview) +
      renewSavingsSeeds;

  /// 재단장할 수 있다고 창으로 알린 회차 (D-403).
  int renewNoted = 0;

  /// 재단장에 필요한 누적 코인: 씨앗 [Renewal.minSeeds]개가 나오는 지점(D-251)과
  /// 직전 회차의 몇 배를 버는 지점(D-431) 가운데 먼 쪽.
  double get renewCoinsTarget => max(
    Renewal.coinsForSeeds(seedsClaimed + renewMinSeeds),
    runStartCoins + _runGateCoins,
  );

  /// 다음 씨앗 1개까지 더 벌어야 하는 코인.
  double get coinsToNextSeed => max(
    0,
    Renewal.coinsForSeeds(max(seedsEntitled, seedsClaimed) + 1) - lifetimeCoins,
  );

  /// 재단장 추천: 받을 씨앗이 가진 씨앗의 절반(최소 3) 이상이거나, 살 수 있는 강화가 30분 넘게 없을 때.
  /// 이번 회차 목표 정원에 막 들어왔으면 장식 8개를 다 놓을 때까지 권하지 않는다 (D-351). 재단장은 할 수 있다.
  double _noBuySecs = 0;

  /// 모두의 꽃을 피우는 동안에도 권하지 않는다 (D-436): 12번째 정원까지 다시 오느라 한 달이 늦어진다.
  bool get renewRecommended =>
      canRenew &&
      !bloomHere &&
      (atRoadEnd ||
          currentArea > renewNeedArea ||
          currentArea == renewNeedArea && areaFull ||
          // 다음 정원이 이미 본 곳이면 더 가 보라고 하지 않는다 (D-432: 추천만 따르면 200일째 수입이
          // 바로 재단장한 사람의 3천분의 1이었다)
          revisitArea && areaFull) &&
      (renewSeedsPreview >= max(renewMinSeeds, seedsTotal ~/ 2) ||
          // 오래 살 게 없을 때 (D-180: 30분은 너무 일러 재단장을 사흘마다 권해 정원이 못 자랐다)
          _noBuySecs >= 4 * 3600 ||
          // 이번 회차 바구니 등급 상한에 닿았다 (D-178)
          upgradeRunCapped(UpgradeType.basketTier));

  /// 재단장하면 바뀌는 영구 수입 배율.
  double get seedMultiplierAfterRenew => seedMultiplierWith(renewSeedsPreview);

  /// 씨앗을 [more] 개 더 모았을 때의 영구 수입 배율.
  double seedMultiplierWith(int more) =>
      (1 + Renewal.seedIncome * (seedsTotal + more)) * _seedIncomePerk;

  // ---- 하루 부탁 단계 보상 (D-032)
  String _ordersDay = '';
  int _ordersToday = 0;

  /// 출석 도장용: 오늘 별을 받은 부탁 수 (D-185). 하루 한도와 상관없이 센다.
  /// 예전엔 한도가 걸리는 부탁만 세서, 첫 구역 · 처음 20개 부탁을 하는 첫날에는 도장이 안 찍혔다.
  int _stampOrdersToday = 0;
  int get ordersToday {
    _rollOrdersDay();
    return _ordersToday;
  }

  void _rollOrdersDay() {
    final k = _dayKey(now);
    if (k == _ordersDay) return;
    _ordersDay = k;
    _ordersToday = 0;
    _stampOrdersToday = 0;
  }

  /// 다음 단계 보상 (없으면 null): (목표 수, 다이아).
  (int, int)? get nextOrderMilestone {
    final n = ordersToday;
    for (var i = 0; i < GameConfig.orderMilestones.length; i++) {
      if (n < GameConfig.orderMilestones[i]) {
        return (
          GameConfig.orderMilestones[i],
          GameConfig.orderMilestoneGems[i],
        );
      }
    }
    return null;
  }

  /// 광고 보고 다이아 (하루 5번).
  bool get gemAdAvailable => canWatchAd(AdKind.gems);
  void grantGemAd() {
    gems += GameConfig.adGems;
    notifyListeners();
  }

  /// 최대 에너지 (씨앗 강화 '에너지 통'으로 +10씩).
  int get energyCap =>
      GameConfig.energyCap +
      (passActive ? OrderQuota.passEnergyCap : 0) +
      10 * perkLv(SeedPerk.energyJar) +
      fx(SetEffect.energyCap).round();

  /// 씨앗 강화의 지금 최대 단계 (출발 바구니는 다음 회차 상한 − 3 까지, D-181).
  int perkMax(SeedPerk p) {
    final d = Renewal.of(p);
    if (p == SeedPerk.startBasket) {
      return max(
        0,
        min(
          d.maxLevel,
          Upgrades.basketTierCap(renewCount + 1) - Renewal.startBasketGap,
        ),
      );
    }
    return d.maxLevel;
  }

  bool perkMaxed(SeedPerk p) => perkLv(p) >= perkMax(p);

  /// 이 회차가 되어야 열리는 씨앗 강화 (D-181, [renewCount] = 지금 회차).
  bool perkLocked(SeedPerk p) => renewCount < Renewal.of(p).needRun;

  /// 심을 수 있는 황금 씨앗 강화가 있다 (D-261: 재단장 뒤 씨앗을 잊지 않게 강화 버튼 · 씨앗 버튼에 빨간 점)
  /// 씨앗 창을 열어 본 뒤에는 그때 심을 수 있던 단계는 끄고, 새로 심을 수 있는 것이 생기거나 다시 재단장하면 켠다
  /// (강화 점 D-098 과 같게). 아직 하나도 안 심었으면 잊지 않게 계속 켠다.
  bool get seedDot => SeedPerk.values.any(
    (p) =>
        canBuyPerk(p) &&
        (seedPerks.isEmpty || !_seedSeen.contains(_seedKey(p))),
  );
  final Set<String> _seedSeen = {};
  String _seedKey(SeedPerk p) => '${p.name}:${perkLv(p)}';
  void markSeedsSeen() {
    var changed = false;
    for (final p in SeedPerk.values) {
      if (canBuyPerk(p) && _seedSeen.add(_seedKey(p))) changed = true;
    }
    if (changed) notifyListeners();
  }

  /// 씨앗 강화 정리 (D-434): 없앤 '자동 기능 빨리 키우기'와 끝을 넘겨 산 단계의 씨앗을 모두 돌려주고,
  /// 사과 상자 미리 열기는 바구니 미리 열기 2단계로 옮긴다.
  void _tidyPerks(Map old) {
    if (old['autoMemory'] case final num n when n > 0) seeds += 12;
    if (old['appleMemory'] case final num n when n > 0) {
      // 앞 단계 없이 사과 상자만 산 사람도 두 단계 모두 받은 것으로
      seedPerks[SeedPerk.basketPreopen] = 2;
    }
    for (final p in const [
      SeedPerk.learning,
      SeedPerk.starWish,
      SeedPerk.orderBook,
    ]) {
      final d = Renewal.of(p);
      for (; perkLv(p) > d.maxLevel; seedPerks[p] = perkLv(p) - 1) {
        seeds += d.costAt(perkLv(p) - 1);
      }
    }
  }

  bool canBuyPerk(SeedPerk p) {
    final d = Renewal.of(p);
    return !perkLocked(p) && !perkMaxed(p) && seeds >= d.costAt(perkLv(p));
  }

  /// 자동 강화 (D-181): 산 뒤 켜고 끈다.
  bool autoBuyOn = true;
  double _autoBuyClock = 0;
  void setAutoBuy(bool v) {
    autoBuyOn = v;
    notifyListeners();
  }

  /// 강화 도우미가 지난 회차까지 올린 단계: 지금 / 끝 (강화 창의 막대).
  ({int now, int best}) get helperProgress {
    var a = 0, b = 0;
    for (final e in upgradeBest.entries) {
      if (upgradeHidden(e.key)) continue;
      b += e.value;
      a += min(e.value, lv(e.key));
    }
    return (now: a, best: b);
  }

  /// 지난 회차에 올려 본 단계 가운데 지금 살 수 있는 가장 싼 것.
  UpgradeType? _cheapest({required bool again}) {
    UpgradeType? best;
    var bestCost = double.infinity;
    for (final t in UpgradeType.values) {
      if (again && reclimbLeft(t) == 0 || !canBuyUpgrade(t)) continue;
      final c = upgradeCost(t);
      if (c < bestCost) {
        bestCost = c;
        best = t;
      }
    }
    return best;
  }

  /// 자동 강화: 몇 초마다 지난 단계까지는 한 번에 (D-434), 그다음은 가장 싼 강화 하나 (바구니 등급 · 끝없는 줄).
  void _autoBuyTick(double dt) {
    if (perkLv(SeedPerk.autoBuy) == 0 || !autoBuyOn) return;
    _autoBuyClock += dt;
    if (_autoBuyClock < 3) return;
    _autoBuyClock = 0;
    var n = 0;
    for (; n < 200; n++) {
      final t = _cheapest(again: true);
      if (t == null || !_buyUpgradeOnce(t)) break;
    }
    if (n > 0) {
      notifyListeners();
      return;
    }
    final best = _cheapest(again: false);
    // 친구도 챙기기 (D-434): 가장 싼 강화보다 싸면 친구 레벨을
    if (perkLv(SeedPerk.helperFriends) > 0) {
      String? pal;
      for (final id in friends) {
        if (canLevelFriend(id) &&
            (pal == null || friendLevelCost(id) < friendLevelCost(pal))) {
          pal = id;
        }
      }
      if (pal != null &&
          (best == null || friendLevelCost(pal) <= upgradeCost(best))) {
        levelFriend(pal);
        return;
      }
    }
    if (best != null) buyUpgrade(best);
  }

  bool buyPerk(SeedPerk p) {
    if (!canBuyPerk(p)) return false;
    seeds -= Renewal.of(p).costAt(perkLv(p));
    seedPerks[p] = perkLv(p) + 1;
    notifyListeners();
    return true;
  }

  /// 정원 재단장: 판 · 코인 · 바구니 등급 · 생산력/수익 강화를 처음부터, 씨앗을 받는다.
  /// 정원 · 구역 · 친구 · 하트 · 레벨 · 도감 · 업적 · 다이아 · 의상 · 에너지/오프라인/품질 강화는 그대로.
  /// 마지막 재단장의 졸업 선물 (저장하지 않는다: 파티 화면용).
  RenewGift? lastRenewGift;

  /// 재단장 직전 저장 사본을 남기는 곳 (D-260: 기기 + 클라우드 users/{uid}/backups). 앱이 연결한다.
  static void Function(GameState g)? beforeRenew;

  /// [atLeast] 는 확인 창에 보여 준 씨앗 수: 창 · 광고를 보는 사이 자동 강화가 남은 코인을 써도
  /// 보여 준 것보다 적게 주지 않는다 (D-404).
  int renew({bool withAd = false, int atLeast = 0}) {
    if (!canRenew) return 0;
    try {
      beforeRenew?.call(this);
    } catch (_) {}
    final base = renewSeedsPreview;
    final got = max(atLeast, renewSeedsWith(ad: withAd));
    final lastRun = runCoins;
    final tripEnergy = _recallTripsForRenew();
    seedsClaimed += base;
    seedsTotal += got;
    seeds += got;
    renewCount += 1;
    _seedSeen.clear();
    // 저장하지 않고 재던 값도 모두 새로 (D-181 · D-404)
    _clearScratch();
    // 판은 보관 칸까지 모두 비운다 (D-259: 보관 칸의 높은 아이템이 남아 새 회차를 건너뛰었다).
    // 다이아로 연 보관 칸 자체는 남는다.
    for (var i = 0; i < board.length; i++) {
      board[i] = null;
    }
    // 보관함 아이템 · 남은 별도 이번 회차 것이라 비운다 (D-259 재단장 점검: 6만 별이 남아
    // 재단장 직후 장식 · 랜드마크를 바로 사고, 보관함의 높은 아이템을 꺼내 새 회차를 건너뛰었다)
    for (var i = 0; i < storage.length; i++) {
      storage[i] = null;
    }
    _dropMailCoins();
    stars = 0;
    // 지금 수입(5분 평균)도 새로: 지난 회차 수입으로 코인 주머니 · 반짝 선물 · 랜드마크 값이 매겨졌다.
    // 재던 몫도 비운다 (D-404): 남은 몫이 새 회차 첫 수입이 되어 여행이 85억, 지갑은 4천만이었다
    _resetEarn();
    // 켜 둔 코인 부스트의 결산도 이번 회차 코인만 (지난 회차 몇백억을 '벌었어요' 라고 알렸다)
    boostGains.remove(BoostKind.coins);
    // 강화 버튼의 점도 새로: 지난 회차에 본 단계에 다시 닿으면 점이 안 떴다
    _upgradeSeenLv.clear();
    // 코인 강화는 모두 처음 단계로 (D-259, 사용자 결정: 편의 줄까지). 랜드마크 · 친구 레벨은 남는다.
    for (final t in UpgradeType.values) {
      upgradeBest[t] = max(upgradeBest[t] ?? 0, lv(t));
      if (Renewal.keepUpgrades.contains(t)) continue;
      upgrades.remove(t);
    }
    for (final t in Renewal.startAtOne) {
      upgrades[t] = 1;
    }
    // 자동 줄은 8단계에서 시작 (D-434)
    for (final t in Upgrades.autoLines) {
      upgrades[t] = Upgrades.autoStart;
    }
    // 한 번 연 칸은 남는다 (D-404, 사용자: "무한반복인듯"). 값이 몇만 코인이라 다시 누르는 일만 남았다
    upgrades[UpgradeType.basketTier] = min(
      perkLv(SeedPerk.startBasket),
      max(0, basketTierCap - Renewal.startBasketGap),
    );
    basketStep = 0;
    // 정원도 처음부터 (D-178): 놓은 장식 · 구역 진행. 랜드마크 · 산 디자인(스킨) · 친구 · 이야기는 남는다
    _saveAlbum();
    areaBest = areaTop;
    // 졸업 정원 · 이벤트 정원 대표는 재단장해도 남는다 (구역 대표만 처음으로)
    if (showcaseArea != null && showcaseArea! <= areaTop) showcaseArea = null;
    // 정원 기억 (D-181): 앞 구역 몇 개는 꾸민 채로 남는다
    currentArea = min(perkLv(SeedPerk.gardenMemory), areaBest);
    placed = {};
    bareArea = null;
    basket = 0;
    // 자동 줄(에너지 충전 · 자동 놓기 · 자동 합치기)은 남는다 (D-059)
    coins = 0;
    final today = stats[Stat.daysPlayed] ?? 0;
    prevRunCoins =
        lastRun *
        min(1, Econ.runGateDays / max(1, today - (runStartDay ?? today)));
    runStartDay = today;
    priceRuns++;
    starKeep = 0;
    runStartCoins = lifetimeCoins;
    _featured = null;
    // 지난 판 등급으로 만든 장터 물건 · 판매 되돌리기는 새 판에 가져오지 않는다
    // (오늘 받은 무료 선물 표시만 남겨 두면 같은 날 다시 만들 때 또 받지 못한다)
    _offers = [
      for (final o in _offers)
        if (o.kind == 1 && o.sold) o,
    ];
    orders.clear();
    _refillQuotaForRenew();
    energy = max(energy, energyCap);
    _fillOrders();
    _trace('renew', '$renewCount,$got,${lastRun.round()}');
    _events.add(RenewEvent(renewCount, got));
    // 졸업 선물 (D-239 · D-252): 무작위 사진 카드 (첫 졸업은 반짝 이상) · 다이아 · 에너지 · 부스트 30분
    final done = renewCount - 1;
    final card = rollCard(
      'card.src.renew',
      atLeast: done == 1 ? CardGrade.shiny : null,
    );
    final gems = Renewal.giftGems + (done == 1 ? Renewal.firstGiftGems : 0);
    this.gems += gems;
    final giftEnergy = Renewal.giftEnergy + tripEnergy;
    energy += giftEnergy;
    final boost = BoostKind.values[_rng.nextInt(BoostKind.values.length)];
    grantBoostTrial(boost, Renewal.giftBoost, 'renew');
    final tier = Renewal.badgeTier(done);
    final keep = _grantKeepsakes().where((k) => k.done == done).firstOrNull;
    _checkDress();
    lastRenewGift = RenewGift(
      round: done,
      seeds: got,
      gems: gems,
      energy: giftEnergy,
      boost: boost,
      card: card,
      cardCount: cards[card.key] ?? 1,
      newBadge: tier > Renewal.badgeTier(done - 1) ? tier : 0,
      keepsake: keep,
    );
    notifyListeners();
    return got;
  }

  /// 저장하지 않고 재던 값을 비운다: 재단장 · 다른 저장 불러오기 (D-404).
  /// 여기 빠진 값이 있으면 앞 회차 · 앞 저장의 수입과 쉬는 시간이 새 것에 섞인다.
  void _clearScratch() {
    _winCoins = 0;
    _winSec = 0;
    _noBuySecs = 0;
    _autoBuyClock = 0;
    autoMergeProgress = 0;
    autoSpawnProgress = 0;
    _basketSaved = null;
    _lastSale = null;
    // 친구들이 쉬던 시간도 끝: 새 정원에 부탁이 하나도 없는 채로 시작하지 않게
    _restUntil.clear();
    _lastNewOrderAt = DateTime(2000);
    _recentOrders.clear();
  }

  int level = 1;
  int xp = 0;
  int energy = GameConfig.energyStart;
  double energyProgress = 0;

  /// 오늘 본 보상형 광고 수 (종류별). 날짜가 바뀌면 초기화.
  final Map<AdKind, int> adsToday = {};
  String _adsDay = '';
  List<Item?> board = List<Item?>.filled(GameConfig.cellCount, null);
  Set<int> unlockedCells = {...GameConfig.startCells};

  /// 보관함 (길이 = 열린 칸 수, 빈 칸은 null).
  /// 없어진 보관함(D-017)의 아이템: 옛 저장에서 읽어 판 빈칸으로 돌려주는 데만 쓴다.
  List<Item?> storage = List<Item?>.filled(Storage.startSlots, null);
  int _nextId = 1;

  /// 바구니 등급 한 칸 안의 계단 (0 ~ [Upgrades.tierSteps] − 1, D-151 · D-180). 마지막 계단에서 등급이 오른다.
  int basketStep = 0;

  final Map<UpgradeType, int> upgrades = {
    for (final u in UpgradeType.values) u: 0,
  };

  /// 지난 회차들에서 올려 본 가장 높은 단계 (재단장할 때 적는다).
  final Map<UpgradeType, int> upgradeBest = {};

  /// 다시 오르는 단계가 이만큼 남았다 (처음 올려 보는 단계면 0). 재단장한 날 강화를 450~900번 사야 해서,
  /// 이 동안은 꾹 누르기가 보너스마다 멈추지 않고 점점 크게 산다. 값 · 효과는 그대로.
  int reclimbLeft(UpgradeType t) => max(0, (upgradeBest[t] ?? 0) - lv(t));
  double autoMergeProgress = 0;
  double autoSpawnProgress = 0;

  /// 자동 놓기 켜기/끄기 (에너지를 아끼고 싶을 때 끈다).
  bool autoSpawnOn = true;
  void setAutoSpawn(bool v) {
    autoSpawnOn = v;
    autoSpawnProgress = 0;
    notifyListeners();
  }

  /// 체인별 발견한 최고 단계. 늦게 열리는 체인은 0 (첫 아이템도 발견 카드가 뜨게).
  final Map<Chain, int> highest = {
    for (final c in Chain.values) c: Chains.levelOffset(c) > 0 ? 0 : 1,
  };

  int currentArea = 0; // 이번 회차에 꾸미는 구역 (이번 회차의 이전 구역은 모두 완성)

  /// 지금까지 닿은 가장 먼 구역 (재단장해도 남는다, D-178). 이야기 · 스킨 · 기능 열림은 이것으로.
  int areaBest = 0;
  int get areaTop => max(areaBest, currentArea);
  Set<int> placed = {}; // 현재 구역에 설치한 장식 슬롯

  /// 정원 앨범 (D-178): 재단장 직전의 정원 (회차 · 완성한 구역 수 · 그때 입힌 디자인).
  final List<GardenSnap> gardens = [];

  void _saveAlbum() {
    if (currentArea <= 0 && placed.isEmpty) return;
    gardens.add(
      GardenSnap(
        run: renewCount - 1,
        areas: currentArea,
        placed: placed.toList()..sort(),
        finished: areaFull,
        day: _dayKey(_clock()),
        styles: {
          for (final e in decorStyle.entries)
            if ((int.tryParse(e.key.split(':').first) ?? 99) <= currentArea)
              e.key: e.value,
        },
      ),
    );
    if (gardens.length > GardenSnap.keep) gardens.removeAt(0);
  }

  /// 친구 의상: 친구 id → 입은 의상 id, 산 의상 'friend:outfit'.
  Map<String, String> outfits = {};
  Set<String> ownedOutfits = {};

  /// 장식 디자인: 'area:slot' → 고른 디자인(0 기본 · 1 고급 · 2 특별), 산 디자인 'area:slot:v'.
  Map<String, int> decorStyle = {};

  // ---------------------------------------------------------------- 화단 (D-414)

  /// '구역:자리' → 화단 단계 (1 ~ [FlowerBeds.maxStage]). 재단장해도 남는다.
  Map<String, int> beds = {};
  int bedOf(int area, int slot) => beds['$area:$slot'] ?? 0;

  /// 같은 계정의 다른 저장에 있던 화단과 합친다: 자리마다 더 높은 단계 (D-421).
  /// 달라진 것이 있으면 true.
  bool mergeBeds(Map<String, int> other) {
    var changed = false;
    for (final MapEntry(:key, :value) in other.entries) {
      if (value <= (beds[key] ?? 0)) continue;
      beds[key] = min(value, FlowerBeds.maxStage);
      changed = true;
    }
    if (changed) notifyListeners();
    return changed;
  }

  /// 화단을 가꿀 수 있는 정원: 이번 회차에 다 꾸미고 지나온 곳.
  bool bedsOpen(int area) =>
      Tuning.bedShare > 0 &&
      area >= 0 &&
      area < currentArea &&
      (renewCount > 1 || currentArea >= FlowerBeds.openAt);

  /// 그 정원의 화단을 키운 걸음 수 (모두 금빛이면 [FlowerBeds.perArea]).
  int bedSteps(int area) {
    var n = 0;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      n += bedOf(area, i);
    }
    return n;
  }

  /// 다음 단계로 키우는 별. 이미 금빛이면 null.
  int? bedCost(int area, int slot) {
    final s = bedOf(area, slot);
    return s >= FlowerBeds.maxStage ? null : FlowerBeds.cost(area, s);
  }

  bool growBed(int area, int slot) {
    if (!bedsOpen(area) || slot < 0 || slot >= Garden.slotsPerArea) {
      return false;
    }
    final cost = bedCost(area, slot);
    if (cost == null || stars < cost) return false;
    stars -= cost;
    final stage = bedOf(area, slot) + 1;
    beds['$area:$slot'] = stage;
    _trace('bed', '$area:$slot:$stage');
    final steps = bedSteps(area);
    // 한 걸음마다 보내면 너무 많다: 처음과 다 채웠을 때만
    if (steps == 1 || steps == FlowerBeds.perArea) {
      _events.add(
        TrackEvent('bed_grow', {
          'area': area + 1,
          'steps': steps,
          'run': renewCount,
          'level': level,
        }),
      );
    }
    notifyListeners();
    return true;
  }

  /// 정원마다 어울리는 등불 (D-414): 정원 패스를 쓰는 동안만.
  bool get lampOn => passActive;
  Set<String> ownedStyles = {};
  Set<String> friends = {Friends.starter};
  final Map<String, int> deliveries = {};
  List<Order> orders = [];

  /// 시간제 부스트가 끝나는 시각.
  final Map<BoostKind, DateTime> boosts = {};

  /// 친구 부탁 하루 한도 (친구 id → 오늘 별 받은 횟수 / 광고로 늘린 횟수), 오늘 부탁 바꾸기 횟수.
  final Map<String, int> starOrdersUsed = {};
  final Map<String, int> starOrdersBonus = {};
  String _quotaDay = '';
  int rerollsToday = 0;

  /// 더 쉬운 부탁으로 바꾼 수 (별 더 많은 부탁과 따로 센다).
  int easyRerollsToday = 0;

  /// 다이아로 영구 해금한 보관 칸 (맨 아랫줄).
  Set<int> vaultOwned = {};

  /// 기간제 정원 패스 (새싹 정원 패키지 등). 구독(adFree)과 같은 혜택.
  DateTime? passUntil;

  /// 새싹 정원 패키지: 샀는지 · 한정 타이머 끝 · 몇 번 보여 줬는지.
  bool starterBought = false;

  /// 부스트 15시간(D-350)으로 받은 첫 묶음인지. 예전 묶음은 7시간.
  bool starterMore = false;

  // ---------------------------------------------------------------- 결제 묶음 (D-110)

  /// 다이아 저금통에 쌓인 다이아.
  int piggyGems = 0;

  /// 저금통 알림을 보낸 단계 (0 없음 · 1 깰 수 있음 · 2 가득).
  int piggyNotified = 0;

  /// 에너지 묶음을 산 날 (하루 한 번).
  String energyBundleDay = '';

  /// 지금 열린 단계 묶음 (이유 'area:3' · 'lv:20', 끝나는 때). 이미 띄운 이유는 다시 띄우지 않는다.
  String? milestoneKey;
  DateTime? milestoneUntil;
  final Set<String> milestoneSeen = {};

  // ---------------------------------------------------------------- 월간 이벤트 (D-112)

  /// 진행 중인 이벤트 id (달이 바뀌면 새 이벤트로 처음부터).
  String? eventId;
  int eventStep = 0;

  /// 마지막으로 칸을 오른 날 (하루 한 칸).
  String eventDay = '';
  String questDay = '';
  final Map<QuestKind, int> questCounts = {};
  final Set<int> eventClaimedFree = {};
  final Set<int> eventClaimedPrem = {};

  /// 패스를 산 이벤트 id.
  final Set<String> eventPasses = {};

  // ---------------------------------------------------------------- 이야기 (D-119)

  /// 찾은 정원사 일기 페이지 (구역 번호). 구역을 완성할 때마다 한 장.
  final Set<int> diaryFound = {};

  /// 첫 만남 장면(찢어진 일기 조각)을 봤는지.
  bool storyIntroSeen = false;

  /// 친구 이야기 네 토막 (D-122 → D-352): 친구 → 본 토막 수(1 ~ 3), 끝까지 본 친구.
  final Map<String, int> episodeParts = {};
  final Set<String> episodesDone = {};

  /// 친구 두 번째 이야기 (D-365): 친구 → 본 토막 수 (1 ~ 4, 4 = 끝까지 봤다).
  final Map<String, int> episodeParts2 = {};
  DateTime? lastEpisodeAt;

  /// 1.2.5 까지 시작한 이야기 (부탁 3번으로 끝나는 예전 방식): 약속대로 부탁으로 끝낸다.
  String? episodeFriend;
  int episodeStep = 0;

  /// 본 이벤트 이야기 ('onsen:0' · 'onsen:1' · 'onsen:2').
  final Set<String> eventStorySeen = {};

  /// 모은 기념품 · 배지 (이벤트 id).
  final Set<String> souvenirs = {};

  /// 받은 회차 기념품 (D-265, Keepsake.key).
  final Set<String> keepsakes = {};

  /// 받은 화면 꾸미기 (D-446, DressDef.key) · 그중 아직 못 본 것 · 쓰고 있는 세트와 테두리.
  final Set<String> dress = {};
  final Set<String> dressNew = {};
  String? _skin;
  String? _ring;
  final Set<String> badges = {};

  /// 친구 초대 (D-045): 나를 초대한 사람 · 그때, 보상을 받은 초대 친구, 마지막으로 공유 보상을 받은 날.
  String? invitedBy;
  DateTime? invitedAt;
  final Set<String> inviteRewarded = {};
  String shareDay = '';

  /// 초대 환영 선물을 받을 수 있는 새 계정인지.
  bool get canBeInvited =>
      invitedBy == null && level <= Invite.newPlayerMaxLevel;

  /// 초대 코드로 시작: 환영 선물을 쪽지로 (계정당 한 번).
  bool acceptInvite(String inviterUid, String inviterName) {
    if (!canBeInvited || inviterUid.isEmpty) return false;
    invitedBy = inviterUid;
    invitedAt = now;
    addMail(
      Mail(
        id: 'invite-welcome',
        kind: MailKind.social,
        from: inviterName,
        titleKey: 'mail.inviteWelcome',
        args: {'name': inviterName},
        reward: const Reward(gems: Invite.welcomeGems),
        at: now,
      ),
    );
    _trace('invite', 'accepted');
    notifyListeners();
    return true;
  }

  /// 초대한 친구가 조건을 채웠다: 초대 보상 (친구마다 한 번, 최대 [Invite.maxRewards]명).
  bool grantInviteReward(String friendUid, String friendName) {
    if (inviteRewarded.contains(friendUid) ||
        inviteRewarded.length >= Invite.maxRewards) {
      return false;
    }
    inviteRewarded.add(friendUid);
    addMail(
      Mail(
        id: 'invite-$friendUid',
        kind: MailKind.social,
        from: friendName,
        titleKey: 'mail.inviteReward',
        args: {'name': friendName},
        reward: const Reward(gems: Invite.rewardGems),
        at: now,
      ),
    );
    _trace('invite', 'reward');
    notifyListeners();
    return true;
  }

  /// 오늘 공유 보상을 아직 받지 않았는지.
  bool get shareRewardReady => shareDay != _dayKey(now);

  /// 자랑하기: 하루 한 번 에너지. 받았으면 그 양.
  int claimShareReward() {
    if (!shareRewardReady) return 0;
    shareDay = _dayKey(now);
    energy += Invite.shareEnergy;
    _trace('share', '+${Invite.shareEnergy}');
    notifyListeners();
    return Invite.shareEnergy;
  }

  /// 한 번이라도 산 다이아 팩 (팩마다 첫 구매는 다이아 2배, D-042).
  final Set<String> boughtPacks = {};

  /// 첫 결제 2배는 다이아 팩 전체에서 한 번만 (어느 팩이든 처음 산 한 번).
  bool firstPackBonus(GemPack p) => boughtPacks.isEmpty;
  DateTime? starterOfferUntil;
  int starterShows = 0;

  /// 아직 켜지 않은 부스트 (패키지로 받은 것, 분 단위).
  final Map<BoostKind, int> boostTokens = {};

  /// 부스트 창을 열었을 때 가진 양 (D-262): 이보다 늘었을 때만 빨간 점.
  final Map<BoostKind, int> boostTokensSeen = {};

  /// 부스트 빨간 점 (D-262): 새로 받은 부스트가 있거나, 지금 광고로 켤 수 있는 무료 부스트가 있을 때만.
  /// 사 둔 부스트를 안 쓰고 있다는 이유로는 켜지 않는다.
  bool get boostDot =>
      isUnlocked(Feature.boost) &&
      (BoostKind.values.any(
            (k) => (boostTokens[k] ?? 0) > (boostTokensSeen[k] ?? 0),
          ) ||
          (!onInstallDay &&
              canWatchAd(AdKind.boost) &&
              BoostKind.values.any((k) => !boosted(k))));
  void markBoostSeen() {
    boostTokensSeen
      ..clear()
      ..addAll(boostTokens);
    notifyListeners();
  }

  /// 가진 양이 줄면 본 양도 같이 (나중에 받은 만큼만 새로 센다).
  void _clampBoostSeen() {
    for (final k in BoostKind.values) {
      final s = boostTokensSeen[k];
      if (s != null && s > (boostTokens[k] ?? 0)) {
        boostTokensSeen[k] = boostTokens[k] ?? 0;
      }
    }
  }

  /// 가진 정원 효과 · 켜 둔 효과.
  Set<String> effects = {};
  String? effectOn;

  /// 지금 활성 게임 (광고 서비스가 기간제 패스를 확인할 때).
  static GameState? active;
  String _passDay = '';

  /// 정원 패스로 아낀 광고 수 · 받은 다이아 (패스 화면 '지금까지 받은 혜택', D-074).
  int passAdsSkipped = 0;
  int passGemsGiven = 0;

  /// 오늘 패스 다이아(쪽지)를 받았는지.
  bool get passGemsClaimedToday {
    final id = 'pass-${_dayKey(now)}';
    return mail.any((m) => m.id == id && m.claimed);
  }

  /// 패스 보관 칸 중 쓰고 있는 칸 수.
  int get passVaultUsed => [
    for (final i in GameConfig.passVault)
      if (board[i] != null) i,
  ].length;
  DateTime? coinBagReadyAt;
  late DateTime lastSeen;
  late DateTime nextVisitorAt;
  DateTime? visitorUntil;

  // ---- 깜짝 손님 넷의 이야기 (D-455): 로즈힙 → 유자 → 재스민 → 클로브, 저마다 세 편
  static const int guestParts = 3;

  static int get guestTales => Friends.guests.length * guestParts;

  /// 둘째 편부터: 네 번째 정원부터, 다른 새 이야기가 하루쯤 없고 앞 손님 이야기에서 사흘쯤 지났을 때.
  static const int guestFromArea = 3;
  static const Duration guestTaleGap = Duration(hours: 66);
  static const Duration guestQuiet = Duration(hours: 20);

  /// 손님은 누를 때까지 기다린다: 하루 두 번뿐이라 못 보고 놓치면 아깝다.
  static const Duration guestWait = Duration(days: 365);

  /// 지금까지 들은 손님 이야기 수 (0 ~ [guestTales]).
  int guestStep = 0;
  DateTime? lastGuestAt, lastTaleAt;

  /// 세 편을 마친 손님의 답례가 다음 선물에 함께 온다.
  bool guestThanks = false;

  /// 지금 와 있는 (마지막으로 왔던) 손님과, 이번에 들려줄 이야기 (없으면 선물만).
  String guestId = 'visitor';
  int? guestTale;

  /// 이번 손님이 들고 온 사진 카드 (광고 선물에 함께, 없으면 null). 올 때 정해지고 창에 그대로 보인다.
  PhotoCard? guestCard;

  /// 그 손님의 아직 없는 카드가 먼저, 넉 장을 다 모았으면 보통 카드 가운데서.
  PhotoCard? _drawGuestCard() {
    if (_rng.nextDouble() >= Tuning.guestCardRate) return null;
    final left = [
      for (final c in PhotoCards.guest(guestId))
        if (!cards.containsKey(c.key)) c,
    ];
    return left.isEmpty ? _pickCard() : PhotoCards.pickOf(_rng, left);
  }

  /// 이 손님의 이야기를 몇 편 들었는지 (0 ~ 3).
  int guestPartsOf(String id) =>
      (guestStep - Friends.guests.indexWhere((f) => f.id == id) * guestParts)
          .clamp(0, guestParts);

  static String guestSceneOf(int step) =>
      'guest:${Friends.guests[step ~/ guestParts].id}:${step % guestParts}';

  /// 첫 이야기에는 바질이 나온다: 바질을 만난 뒤부터 손님이 온다.
  bool get _guestsReady =>
      isUnlocked(Feature.visitor) &&
      (guestStep > 0 || friends.contains('kwak'));

  bool get _guestTaleDue {
    if (guestStep >= guestTales) return false;
    if (guestStep == 0) return true;
    return areaTop >= guestFromArea &&
        _gapPassed(lastGuestAt, guestTaleGap) &&
        _gapPassed(lastTaleAt, guestQuiet);
  }

  void _guestComes() {
    _guestArrives();
    guestCard = _drawGuestCard();
  }

  void _guestArrives() {
    visitorUntil = now.add(guestWait);
    if (_guestTaleDue) {
      guestTale = guestStep;
      guestId = Friends.guests[guestStep ~/ guestParts].id;
      return;
    }
    guestTale = null;
    // 만난 손님이 번갈아 온다
    final met = [
      for (final f in Friends.guests)
        if (guestPartsOf(f.id) > 0) f.id,
    ];
    final others = [
      for (final id in met)
        if (id != guestId) id,
    ];
    guestId = others.isEmpty
        ? (met.firstOrNull ?? 'visitor')
        : others[_rng.nextInt(others.length)];
  }

  /// 이번 손님의 이야기를 끝까지 봤다. 선물은 그대로 남아 있다.
  void finishGuestTale() {
    if (guestTale == null) return;
    final key = guestSceneOf(guestTale!);
    guestTale = null;
    guestStep++;
    lastGuestAt = lastTaleAt = now;
    if (guestStep % guestParts == 0) guestThanks = true;
    _trace('guest', key);
    notifyListeners();
  }

  /// 앱을 막 켰다: 손님은 조금 놀고 난 뒤에 온다.
  void _guestAfterOpen() {
    const a = GameConfig.visitorOpenMin, b = GameConfig.visitorOpenMax;
    final t = now.add(
      a + Duration(seconds: _rng.nextInt((b - a).inSeconds + 1)),
    );
    if (nextVisitorAt.isBefore(t)) nextVisitorAt = t;
    // 시계를 되돌린 폰에서 한참 안 오지 않게
    final far = now.add(GameConfig.visitorMaxGap);
    if (nextVisitorAt.isAfter(far)) nextVisitorAt = far;
  }

  int totalMerges = 0;

  /// 마지막 저장 시각 (클라우드 동기화 시 최신 판단용).
  DateTime? savedAt;

  final Map<String, DateTime> _friendTapReady = {};
  _Sale? _lastSale;

  // ---- 업적 · 쪽지
  final Map<Stat, int> stats = {};

  /// 업적별 받은 단계 수.
  final Map<String, int> achClaimed = {};
  List<Mail> mail = [];
  DateTime? nextFriendGiftAt;

  /// 다음 깜짝 선물을 보낼 친구 (D-262: 알림의 이름과 실제로 두고 간 친구가 달랐다). 미리 정해 저장한다.
  String? nextFriendGiftFrom;

  /// 다음 깜짝 선물이 실제로 온다 (안 받은 선물이 가득이면 오지 않는다: 알림도 보내지 않는다).
  bool get friendGiftWillArrive =>
      friends.length >= 2 &&
      mail.where((m) => m.kind == MailKind.friendGift && !m.claimed).length <
          MailConfig.friendGiftMaxUnread;

  /// 알림에 쓸 다음 선물 친구 (없으면 지금 정한다).
  String get nextGiftFriend {
    final f = nextFriendGiftFrom;
    if (f != null && friends.contains(f)) return f;
    final pool = friends.toList()..sort();
    return nextFriendGiftFrom = pool[_rng.nextInt(pool.length)];
  }

  /// 7일 출석: 이번 주기에서 받은 날 수(0~6) · 마지막으로 받은 날.
  int checkInCount = 0;

  /// 이번 출석 주기에 도장을 받은 날 (D-158)
  final List<String> stampDays = [];

  /// 친구 앨범 사진 ('친구:계절', 받은 순서). D-239 부터 사진 카드로 옮겨 담고 기록으로만 남긴다.
  final List<String> album = [];

  /// 사진 카드 (D-239): 카드 키 → 장 수. 재단장해도 남는다.
  final Map<String, int> cards = {};

  /// 아직 사진첩에서 보지 않은 카드 (빨간 점).
  final Set<String> newCards = {};

  /// 무료 카드에서 일반이 이어진 수 (4번째는 반짝 이상).
  int cardStreak = 0;

  /// 이벤트 정원 (D-240): 이벤트 id → 놓은 자리. 재단장 · 달이 지나도 남는다.
  final Map<String, Set<int>> eventGardens = {};

  /// 다음 바구니 몇 번이 반짝 선물로 나오는지 (도장 5개 보상, 하루 상한과 별개)
  int bonusSpecials = 0;

  /// 받은 도감 줄 ('체인:줄', D-158)
  final Set<String> bookRowsClaimed = {};
  String _checkInDay = '';

  /// 오늘의 시장 (날이 바뀌면 새로 차린다).
  List<ShopOffer> _offers = [];
  String _offersDay = '';

  /// 다이아 (하드 통화) · 오늘 다이아로 에너지를 산 횟수.
  int gems = 0;
  int _gemRefillsToday = 0;
  String _playDay = '';
  bool _welcomeSent = false;

  /// 알림 켜기 안내를 보고 알림을 켰다: 고마움 선물 (계정당 한 번, D-171).
  bool notifyThanked = false;
  bool grantNotifyThanks(int gemsAmount) {
    if (notifyThanked) return false;
    notifyThanked = true;
    addMail(
      Mail(
        id: 'notify-thanks',
        kind: MailKind.notice,
        from: 'team',
        titleKey: 'mail.notifyThanks',
        reward: Reward(gems: gemsAmount),
        at: now,
      ),
    );
    _trace('notify', 'thanks');
    notifyListeners();
    return true;
  }

  /// 도감에서 이미 본 최고 단계 (새 발견 빨간 점용).
  final Map<Chain, int> seenHighest = {
    for (final c in Chain.values) c: Chains.levelOffset(c) > 0 ? 0 : 1,
  };

  /// 최근 전달한 부탁 (종류-단계), 최대 3개. 새 부탁이 같은 것을 바로 다시 원하지 않게.
  final List<String> _recentOrders = [];

  /// 결제 서비스가 넣어준다 (저장하지 않음).
  bool adFree = false;

  // ---------------------------------------------------------------- 파생 값

  /// 게임 시각: 기기 시계를 뒤로 돌려도 거꾸로 가지 않는다 (시계 조작으로 방치 수익 ·
  /// 하루 한도를 되풀이해 받지 못하게). 크게(3일 넘게) 뒤로 가면 기기 시계를 믿되
  /// 방치 수익은 주지 않고, 하루 초기화는 이미 지난 날짜까지 다시 하지 않는다.
  DateTime get now {
    final t = _clock();
    final m = _maxSeen;
    final mono = _mono?.elapsedMilliseconds ?? 0;
    if (m == null || !t.isBefore(m)) {
      _maxSeen = t;
      _maxSeenMono = mono;
      return t;
    }
    if (m.difference(t) > clockRollbackLimit) {
      final back = m.difference(t);
      _maxSeen = t;
      _maxSeenMono = mono;
      lastSeen = t;
      // 시계를 다시 앞으로 돌려도 이미 지난 시간만큼 방치 보상을 또 받지 못하게
      if (_clockFloor == null || m.isAfter(_clockFloor!)) _clockFloor = m;
      // 끝나는 시각도 같이 당긴다 (D-262: 크게 되돌리면 부스트 · 패스 · 기간 상품이 그만큼 늘었다)
      _shiftTimers(-back);
      return t;
    }
    // 조금 뒤로 돌렸으면 마지막 시각에서 실제로 흐른 만큼 (D-262: 예전엔 그 자리에 멈춰
    // 부스트 · 패스 남은 시간이 줄지 않았다)
    if (_mono != null) {
      final est = m.add(Duration(milliseconds: mono - _maxSeenMono));
      _maxSeen = est;
      _maxSeenMono = mono;
      return est;
    }
    return m;
  }

  void _shiftTimers(Duration d) {
    for (final k in boosts.keys.toList()) {
      boosts[k] = boosts[k]!.add(d);
    }
    if (passUntil != null) passUntil = passUntil!.add(d);
    if (milestoneUntil != null) milestoneUntil = milestoneUntil!.add(d);
    if (starterOfferUntil != null) {
      starterOfferUntil = starterOfferUntil!.add(d);
    }
    // 앞서간 시계에서 보낸 여행 · 쉬는 시간 · 모으는 시간도 함께 당긴다
    // (안 그러면 시계를 바로잡은 뒤 앞서갔던 만큼 묶인다)
    final t = _maxSeen!;
    for (var i = 0; i < trips.length; i++) {
      final s = trips[i]?.start;
      if (s != null && s.isAfter(t)) trips[i] = trips[i]!.shifted(d);
    }
    for (final m in [tripRest, _restUntil, _friendTapReady]) {
      m.updateAll((_, v) => v.isAfter(t) ? v.add(d) : v);
    }
    if (coinBagReadyAt?.isAfter(t) ?? false) {
      coinBagReadyAt = coinBagReadyAt!.add(d);
    }
    if (nextFriendGiftAt?.isAfter(t) ?? false) {
      nextFriendGiftAt = nextFriendGiftAt!.add(d);
    }
    if (_lastDecorAt?.isAfter(t) ?? false) {
      _lastDecorAt = _lastDecorAt!.add(d);
    }
    // 앞서간 주에 받은 주제 선물은 이번 주에 받은 것으로 (다음 주부터 다시)
    fieldThemeWeek = min(fieldThemeWeek, Trips.weekOf(t));
    fieldThemeSeen = min(fieldThemeSeen, Trips.weekOf(t));
  }

  static const Duration clockRollbackLimit = Duration(days: 3);
  DateTime? _maxSeen;

  /// 시계를 크게 되돌리기 전 가장 늦게 본 시각: 방치 시간은 이 뒤부터만 센다.
  DateTime? _clockFloor;

  /// 하루 초기화에 쓴 가장 늦은 날 (yyyymmdd). 날짜는 이보다 앞으로 돌아가지 않는다.
  int _maxDay = 0;

  bool isUnlocked(Feature f) =>
      level >= (Leveling.unlockLevel[f] ?? 1) ||
      (f == Feature.snack && _firstDecorDone);

  /// 간식은 첫 장식을 놓으면 바로 열린다 (D-315: 첫 5분에 꽃만 나오지 않게). Lv3 은 그대로 안전판.
  bool get _firstDecorDone =>
      placed.isNotEmpty || currentArea > 0 || renewCount > 1;

  void _openSnackOrder() {
    if (orders.isEmpty) return;
    orders[0] = _placeholder;
    orders[0] = _newOrder(preferChain: Chain.snack);
  }

  /// 앞마당에서 세이지가 오는 장식 수 · 일기 위 조각이 나오는 장식 수 (어느 장식이든, D-315).
  static const int sageDecor = 2;
  static const int scrapDecor = 3;

  /// 이 장식을 놓으면 올 새 친구 (없으면 null). 앞마당은 자리가 아니라 놓은 수로 정한다.
  String? friendFor(int area, int slot) {
    final f = Garden.areaAt(area).decor[slot].bringsFriend;
    if (area != 0) return f != null && !friends.contains(f) ? f : null;
    if (area != currentArea || friends.contains('dubu')) return null;
    return placed.length >= sageDecor - 1 ? 'dubu' : null;
  }

  /// 일기 위 조각 장면을 볼 차례 (앱을 껐다 켜도 놓치지 않게).
  bool get scrapDue =>
      currentArea == 0 &&
      placed.length >= scrapDecor &&
      friends.contains('dubu') &&
      !diaryFound.contains(0) &&
      !eventStorySeen.contains('scrap');

  /// 구역 중간 이야기 (D-317): 구역 id → (놓은 장식 수, 장면 키). 글 · 그림은 TalkScene.mids.
  static const Map<String, List<(int, String)>> midScenes = {
    'pond': [(3, 'mid:pond:1'), (5, 'mid:pond:2')],
    'greenhouse': [(3, 'mid:greenhouse:1'), (5, 'mid:greenhouse:2')],
    'starry_hill': [(3, 'mid:starry_hill:1'), (5, 'mid:starry_hill:2')],
    'seaside': [(3, 'mid:seaside:1'), (5, 'mid:seaside:2')],
    'snow_village': [(3, 'mid:snow_village:1'), (5, 'mid:snow_village:2')],
    'orchard': [(3, 'mid:orchard:1'), (5, 'mid:orchard:2')],
    'mushroom_forest': [
      (3, 'mid:mushroom_forest:1'),
      (5, 'mid:mushroom_forest:2'),
    ],
    'cloud_garden': [(3, 'mid:cloud_garden:1'), (5, 'mid:cloud_garden:2')],
    'bamboo_garden': [(3, 'mid:bamboo_garden:1'), (5, 'mid:bamboo_garden:2')],
    'candy_village': [(3, 'mid:candy_village:1'), (5, 'mid:candy_village:2')],
    'hot_spring': [(3, 'mid:hot_spring:1'), (5, 'mid:hot_spring:2')],
  };

  /// 구역을 다 꾸미면 일기 창 대신 나오는 마무리 장면.
  static const Map<String, String> endScenes = {
    'pond': 'end:pond',
    'greenhouse': 'end:greenhouse',
    'starry_hill': 'end:starry_hill',
    'seaside': 'end:seaside',
    'snow_village': 'end:snow_village',
    'orchard': 'end:orchard',
    'mushroom_forest': 'end:mushroom_forest',
    'cloud_garden': 'end:cloud_garden',
    'bamboo_garden': 'end:bamboo_garden',
    'candy_village': 'end:candy_village',
    'hot_spring': 'end:hot_spring',
  };

  /// 1권 마지막 장과, 그 마무리 뒤에 이어지는 끝 이야기 (D-318).
  static const String lastChapter = 'hot_spring';
  static const List<String> epilogue = ['ending:1'];

  /// 모두의 꽃이 활짝 핀 뒤의 엔딩 장면 (D-436: 마지막 장 끝에 이어지던 것을 꽃이 피는 날로).
  static const List<String> bloomScenes = ['ending:2', 'ending:3'];

  /// 지금 볼 차례인 중간 이야기 (없으면 null). 앱을 껐다 켜거나 한꺼번에 놓아도 앞 장면부터.
  String? get midDue {
    final a = Garden.areaAt(currentArea);
    final list = midScenes[a.id];
    if (list == null || a.round != 1) return null;
    final page = diaryPageOf(currentArea);
    if (page == null || diaryFound.contains(page)) return null;
    for (final (n, key) in list) {
      if (placed.length >= n && !eventStorySeen.contains(key)) return key;
    }
    return null;
  }

  /// 이벤트 정원 이야기 (D-354): 정규 정원처럼 장식 3 · 5개째에 중간 장면, 다 꾸미면 마무리.
  static const List<(int, String)> eventActs = [(3, '1a'), (5, '1'), (8, '2')];

  /// 이달 이벤트의 이야기가 정원 꾸미기를 따라가는지. 정원이 없는 달은 패스 10 · 20칸에 나온다.
  bool get eventStoryByGarden => eventGardenOpen != null;

  /// 지금 볼 차례인 이벤트 장면 (없으면 null). 앱을 껐다 켜도 앞 장면부터.
  String? get eventActDue {
    final g = eventGardenOpen;
    if (g == null) return null;
    final n = eventPlaced(g.event).length;
    for (final (at, act) in eventActs) {
      if (n >= at && !eventStorySeen.contains('${g.event}:$act')) return act;
    }
    return null;
  }

  int get xpToNext => Leveling.xpToNext(level);

  List<Chain> get availableChains => [
    Chain.flower,
    if (isUnlocked(Feature.snack)) Chain.snack,
    for (var b = 1; b < Chains.baskets.length; b++)
      if (basketOpen(b)) ...Chains.baskets[b],
  ];

  /// 바구니(생성기) — 하단 바구니를 좌우로 넘겨 고른다 (바이블 D-013).
  int basket = 0;

  /// 구역 바구니 남은 횟수 (충전식).
  late final List<double> basketCharge = [
    for (final c in Chains.basketCharges) c.toDouble(),
  ];
  bool basketReady(int b) =>
      Chains.basketCharges[b] <= 0 || basketCharge[b] >= 1;
  int basketChargesLeft(int b) => basketCharge[b].floor();

  /// 다음 1회가 차기까지 남은 시간.
  Duration basketNextIn(int b) {
    final r = Chains.basketRechargeSec[b];
    if (r <= 0 || basketCharge[b] >= Chains.basketCharges[b]) {
      return Duration.zero;
    }
    final frac = basketCharge[b] - basketCharge[b].floor();
    return Duration(seconds: ((1 - frac) * r).ceil());
  }

  void _rechargeBaskets(double dt) {
    for (var b = 0; b < basketCharge.length; b++) {
      final r = Chains.basketRechargeSec[b];
      if (r <= 0) continue;
      basketCharge[b] = min(
        Chains.basketCharges[b].toDouble(),
        basketCharge[b] + dt / r,
      );
    }
  }

  bool basketOpen(int b) {
    if (b == 0) return true;
    if (b >= Chains.baskets.length) return false;
    // 합친 바구니 (D-178): 그때만 보이고, 합쳐진 바구니들은 숨는다
    if (Chains.basketMerges.containsKey(b)) return _merged(b);
    for (final e in Chains.basketMerges.entries) {
      if (e.value.$1.contains(b) && _merged(e.key)) return false;
    }
    return _basketOpenAlone(b);
  }

  bool _merged(int m) {
    final (parts, after) = Chains.basketMerges[m]!;
    return Chains.basketArtReady(m) &&
        Chains.baskets[m].every(Chains.ready) &&
        _basketOpenAlone(after) &&
        parts.every(_basketOpenAlone);
  }

  /// 합치기 전 그 바구니가 열릴 자리인지 (합친 것과 상관없이).
  bool _basketOpenAlone(int b) {
    if (!Chains.baskets[b].every(Chains.ready)) return false;
    // 이야기 구역 바구니(사과 상자, D-170): 이번 판에 그 구역에 닿았을 때
    // (사과 상자 기억 D-181: 한 번이라도 닿았으면 1구역부터)
    final id = Chains.basketAreaId[b];
    if (id != null) {
      if (perkLv(SeedPerk.basketPreopen) > 1) {
        final i = areaIndexOf(id);
        if (i != null && i <= areaTop) return true;
      }
      return reachedArea(id);
    }
    // 바구니 미리 열기 (D-181)
    if (perkLv(SeedPerk.basketPreopen) > 0) {
      return level >= Leveling.areaLevel(Chains.basketArea[b]);
    }
    return currentArea >= Chains.basketArea[b] &&
        level >= Leveling.areaLevel(Chains.basketArea[b]);
  }

  /// 이번 회차에 이 구역에 닿았는지 (지금 구역 포함).
  bool reachedArea(String id) {
    final i = areaIndexOf(id);
    return i != null && i <= currentArea;
  }

  /// 이 저장본에서 이 구역이 처음 오는 자리 (아직 한 번도 안 갔으면 null). 자리는 회차가 바뀌어도 같다.
  int? areaIndexOf(String id) {
    final i = Garden.sequence(areaTop).take(areaTop + 1).toList().indexOf(id);
    return i < 0 ? null : i;
  }

  /// 이미 '새 바구니!' 를 알려 준 바구니 (D-085). 예전 저장은 처음 볼 때 지금 열린 것으로.
  Set<int>? _basketsSeen;
  Set<int> get basketsSeen => _basketsSeen ??= openBaskets.toSet();

  /// 새로 열렸는데 아직 안 알려 준 바구니를 돌려주고 알린 것으로 표시.
  List<int> takeNewBaskets() {
    final fresh = [
      for (final b in openBaskets)
        if (!basketsSeen.contains(b)) b,
    ];
    basketsSeen.addAll(fresh);
    return fresh;
  }

  /// 이 체인이 나오는 열린 바구니 (합친 바구니 포함). 없으면 처음 담기는 바구니.
  int basketOf(Chain c) {
    for (final b in openBaskets) {
      if (Chains.baskets[b].contains(c)) return b;
    }
    return max(0, Chains.baskets.indexWhere((b) => b.contains(c)));
  }

  List<int> get openBaskets => [
    for (var b = 0; b < Chains.baskets.length; b++)
      if (basketOpen(b)) b,
  ];

  void selectBasket(int b) {
    if (!basketOpen(b) || b == basket) return;
    basket = b;
    notifyListeners();
  }

  int lv(UpgradeType t) => upgrades[t] ?? 0;

  int affection(String friendId) => min(
    Friends.maxAffection,
    (deliveries[friendId] ?? 0) ~/ Friends.deliveriesPerAffection,
  );

  /// 옮긴 것이 있으면 true (기존 유저 보상 쪽지).
  bool _migrateLevels312() {
    var moved = false;
    int up(int v) {
      if (v > 0) moved = true;
      return (v * 1.5).round();
    }

    for (final e in friendLevels.entries.toList()) {
      friendLevels[e.key] = min(Friends.maxAffection, up(e.value));
    }
    // 예전 하트 = 부탁 2번에 1개. 새 하트 = 부탁 4번에 1개, 수는 1.5배
    for (final e in deliveries.entries.toList()) {
      final hearts = up(e.value ~/ 2);
      deliveries[e.key] =
          hearts * Friends.deliveriesPerAffection + (e.value % 2) * 2;
    }
    for (final t in {...Upgrades.powerLines, ...Upgrades.sparkLines}) {
      final v = lv(t);
      if (v > 0) upgrades[t] = min(Upgrades.of(t).maxLevel, up(v));
    }
    return moved;
  }

  /// 다음 하트까지 남은 부탁 수 (강화 창 안내용, D-216).
  int deliveriesToNextHeart(String friendId) =>
      Friends.deliveriesPerAffection -
      (deliveries[friendId] ?? 0) % Friends.deliveriesPerAffection;

  /// 친구 레벨 (강화로 올림). 하트(호감도)보다 높을 수 없다.
  final Map<String, int> friendLevels = {};
  int friendLevel(String id) => friendLevels[id] ?? 0;
  bool canLevelFriend(String id) =>
      friends.contains(id) &&
      friendLevel(id) < Friends.maxAffection &&
      friendLevel(id) < affection(id) &&
      coins >= friendLevelCost(id);

  /// 고정 가격 소모처(친구 레벨 · 칸 · 고급 장식)는 바구니 등급만큼 물가가 오른다 (수입 인플레이션을 따라감).
  double get inflation =>
      pow(GameConfig.valueGrowth, spawnLevel - 1).toDouble();

  /// 재단장해도 남는 친구 레벨 · 고급 디자인은 정해진 값 (D-431): 회차가 오를수록 더 멀리 간다.
  double friendLevelCost(String id) =>
      Econ.friendCost(
        max(0, Friends.all.indexWhere((f) => f.id == id)),
        friendLevel(id),
      ) *
      Tuning.coinScale;
  double styleCost(int area, int slot) => EventGardens.isView(area)
      ? Garden.styleCoins(area, slot) * inflation
      : Econ.styleCost(Garden.orderOf(area), slot) * Tuning.coinScale;

  bool levelFriend(String id) {
    if (!canLevelFriend(id)) return false;
    coins -= friendLevelCost(id);
    friendLevels[id] = friendLevel(id) + 1;
    _friendLetter(id, friendLevel(id));
    _bump(Stat.upgradesBought);
    _checkDress();
    notifyListeners();
    return true;
  }

  double buff(FriendBuff b) {
    double sum = 0;
    for (final f in Friends.all) {
      if (f.buff == b && friends.contains(f.id))
        sum += f.perLevel * Friends.effectiveLevel(friendLevel(f.id));
    }
    return sum;
  }

  /// 에너지 1 회복에 걸리는 시간(초): 강화 + 친구 버프.
  double get energyRegenSeconds =>
      Upgrades.energyRegenSeconds(lv(UpgradeType.energyRegen)) /
      (1 + buff(FriendBuff.energyRegen) + fx(SetEffect.energyRegen));

  /// 화면을 만졌다 (D-215 부터 보너스와 무관, 호출하는 곳을 위해 남김).
  void noteInput() {}

  /// 자동 정원 보너스 크기 (자동 놓기 · 합치기 중 하나라도 있어야).
  double get autoIdleBonus =>
      lv(UpgradeType.autoMerge) == 0 && lv(UpgradeType.autoSpawn) == 0
      ? 0
      : Upgrades.autoIdleBonus(
          lv(UpgradeType.energyRegen) +
              lv(UpgradeType.autoSpawn) +
              lv(UpgradeType.autoMerge),
        );

  /// 자동 정원 보너스가 붙는 중인지. D-215: 예전엔 화면을 켜 두고 1분 넘게 손대지 않을 때만 붙어
  /// 직접 플레이하는 동안의 시간당 수입이 방치보다 낮게 보였다(역전) → 자동 줄이 있으면 늘 붙는다.
  /// 시뮬 A: 진행 그대로 (D1 Lv9 area2 5/8, D14 Lv25).
  bool get autoIdle => autoIdleBonus > 0;

  double get idleMult => 1 + autoIdleBonus;

  double? get autoSpawnInterval =>
      Upgrades.autoSpawnInterval(lv(UpgradeType.autoSpawn));

  double? get autoMergeInterval {
    final i = Upgrades.autoMergeInterval(lv(UpgradeType.autoMerge));
    return i == null ? null : i / (1 + buff(FriendBuff.autoMerge));
  }

  /// 바구니 기본 단계 = 1 + 바구니 등급 (D-029).
  int get spawnLevel => 1 + lv(UpgradeType.basketTier);

  /// 그 체인 바구니에서 나오는 단계 (늦게 열리는 체인은 1단계부터, D-053).
  /// 상한([Chains.spawnCap])을 넘지 않는다 (D-176).
  /// 등급이 오를수록 단계는 천천히, 가치가 대신 오른다 (D-431, [Chains.spawnCurve]).
  int spawnLevelOf(Chain c) =>
      Chains.spawnAt(c, spawnLevel - 1).clamp(1, Chains.spawnCap(c));

  /// 바구니 등급만큼 단계가 못 오른 몫: 그 체인 아이템 가치가 이만큼 높은 등급으로 셈 (D-176 · D-431).
  int rankBonus(Chain c) =>
      max(0, spawnLevel - Chains.levelOffset(c) - spawnLevelOf(c));

  /// 이 아이템의 가치 · 초당 수익 (등급 보너스 포함).
  double valueOf(Chain c, int level) =>
      GameConfig.valueOf(c, level, rankBonus(c));
  double incomeOf(Chain c, int level) =>
      GameConfig.incomeOf(c, level, rankBonus(c));

  /// 등급 비교용 단계 (체인 사이 공통 눈금): 단계 + 체인 보정 + 등급 보너스.
  int rankOf(Chain c, int level) =>
      level + Chains.levelOffset(c) + rankBonus(c);

  /// 공통 눈금 단계를 그 체인의 단계로.
  int levelAtRank(Chain c, int rank) =>
      (rank - Chains.levelOffset(c) - rankBonus(c)).clamp(
        1,
        Chains.maxLevel(c),
      );

  /// 바구니 기준 상대 단계 (부탁 별 · 경험치는 이 값으로: 등급이 올라도 별 · 레벨 속도는 그대로).
  int relLevel(Chain c, int level) => max(1, level - spawnLevelOf(c) + 1);

  /// 바구니에서 2단계가 나올 확률 (기본 + 품질 강화 + 친구 버프).
  double get luckyChance =>
      GameConfig.luckySpawnChance +
      Upgrades.qualityChance(lv(UpgradeType.spawnLevel)) +
      basketStep * Upgrades.tierStepLucky +
      buff(FriendBuff.lucky) +
      fx(SetEffect.lucky) +
      (boosted(BoostKind.lucky) ? Boosts.luckyBonus : 0);
  Duration get offlineCap =>
      Upgrades.offlineCap(lv(UpgradeType.offlineCap)) +
      Duration(minutes: fx(SetEffect.offline).round());

  bool isPlaced(int area, int slot) {
    if (area == FieldGarden.view) return slot >= 0 && slot < field.length;
    if (EventGardens.isView(area)) {
      final g = EventGardens.byView(area);
      return g != null && eventPlaced(g.event).contains(slot);
    }
    return area < currentArea || (area == currentArea && placed.contains(slot));
  }

  int get decorCount => currentArea * Garden.slotsPerArea + placed.length;

  /// 지금 구역을 꾸미는 데 필요한 레벨. 모자라면 별이 있어도 설치할 수 없다.
  int get areaRequiredLevel => Leveling.areaLevel(currentArea);
  bool get areaLocked => level < areaRequiredLevel;

  /// 정원 매력도 = 수익 배율.
  double get gardenMultiplier =>
      1 +
      decorCount * GameConfig.decorIncomeBonus +
      areasDone * GameConfig.areaIncomeBonus +
      seasonPiecesOwned * Garden.seasonPieceBonus +
      completedSeasonSets * Garden.seasonCompleteBonus +
      decorScore * DecorSets.incomePerPoint +
      landmarkCharm +
      eventGiftCount * EventPass.souvenirCharm +
      cardFx(CardEffect.coins) +
      eventGardenCharm;

  /// 이벤트 무료 최종 선물 수: 기념품 + 정원 효과. 어느 달이든 매력이 같다 (D-413).
  int get eventGiftCount =>
      souvenirs.length + effects.where(EventPass.giftEffects.contains).length;

  /// 친구 앨범 사진 효과 (D-237).
  double get albumCharm => album.length * CheckIn.albumCharm;

  // ---------------------------------------------------------------- 랜드마크 (D-048)

  /// 구역 → 랜드마크 레벨 (0 = 아직 안 세움). 재단장해도 남는다.
  final Map<int, int> landmarks = {};
  int landmarkLevel(int area) => landmarks[area] ?? 0;

  /// 구역 → 레벨보다 앞서 본 모습 (D-352: 새 모습이 늦게 열리게 바꾸기 전에 이미 본 단계).
  final Map<int, int> landmarkSeen = {};

  /// 그림을 고르는 레벨: 보통 지금 레벨, 예전에 더 멋진 모습을 봤으면 그 모습의 레벨.
  int landmarkLook(int area) {
    final lv = landmarkLevel(area);
    final seen = landmarkSeen[area];
    return lv <= 0 || seen == null ? lv : max(lv, Landmarks.stageAt[seen - 1]);
  }

  /// 이 레벨에서 모습이 새로 바뀌었는지 (예전에 본 모습이면 아니다).
  bool landmarkLookNew(int area) {
    final lv = landmarkLevel(area);
    return Landmarks.stageAt.contains(lv) &&
        Landmarks.stageOf(lv) > (landmarkSeen[area] ?? 0);
  }

  /// 세울 수 있는 구역: 장식 8개를 다 놓은 구역 (D-394: 랜드마크까지 세워야 정원 완성).
  /// 이미 세운 것은 그대로 키운다.
  /// 강화가 열린 뒤부터 (튜토리얼 첫 몇 분에는 안 보이게). 지금 구역의 마지막 하나는 언제나.
  bool landmarkOpen(int area) =>
      Landmarks.idOf(area) != null &&
      (area == currentArea && decorFull ||
          isUnlocked(Feature.upgrades) &&
              (landmarks[area] != null ||
                  area != currentArea && area <= areaTop));

  /// 다음 레벨 가격 (D-431): 그 정원에 처음 닿을 무렵의 수입이 기준인 정해진 값. 재단장해도 남으니
  /// 회차가 오를수록 더 멀리 올릴 수 있다. 구름 정원 세트 (D-282): 그만큼 싸다.
  double landmarkCost(int area) =>
      Econ.landmarkCost(Garden.orderOf(area), landmarkLevel(area)) *
      Tuning.coinScale *
      (1 - fx(SetEffect.landmarkCost));

  /// 랜드마크 레벨 상한: 플레이어 레벨 − 5 (초반 싼 수입으로 몰아 올리지 못하게), 최대 [Landmarks.maxLevel].
  int get landmarkCap => min(Landmarks.maxLevel, max(1, level - 5));
  bool landmarkCapped(int area) => landmarkLevel(area) >= landmarkCap;

  /// 세우기(Lv0 → 1)는 다른 장식처럼 별로: 그 구역 가장 비싼 장식만큼 (앞 회차에 와 본 구역은 장식처럼 싸게).
  /// 첫 정원만 가장 싼 장식 값 (D-394: 처음 온 사람이 완성 앞에서 오래 멈추지 않게).
  int landmarkBuildStars(int area) => max(
    1,
    (Garden.decorBase(area, area == 0 ? 0 : Garden.slotsPerArea - 1) *
            (area == currentArea && revisitArea ? _revisitCost(area) : 1))
        .round(),
  );

  bool canBuildLandmark(int area) =>
      landmarkOpen(area) &&
      landmarkLevel(area) == 0 &&
      stars >= landmarkBuildStars(area);

  bool buildLandmark(int area) {
    if (!canBuildLandmark(area)) return false;
    final finishes = area == currentArea && landmarkDue;
    stars -= landmarkBuildStars(area);
    landmarks[area] = 1;
    _events.add(LandmarkEvent(area, 1, newStage: true, finishes: finishes));
    _trace('landmark', '$area,1,build');
    if (finishes) _completeArea(area);
    notifyListeners();
    return true;
  }

  /// 레벨업(Lv1 부터)은 코인.
  bool canUpgradeLandmark(int area) =>
      landmarkOpen(area) &&
      landmarkLevel(area) >= 1 &&
      landmarkLevel(area) < landmarkCap &&
      coins >= landmarkCost(area);

  bool upgradeLandmark(int area) {
    if (!canUpgradeLandmark(area)) return false;
    coins -= landmarkCost(area);
    final lv = landmarkLevel(area) + 1;
    landmarks[area] = lv;
    _events.add(LandmarkEvent(area, lv, newStage: landmarkLookNew(area)));
    _bump(Stat.upgradesBought);
    _trace('landmark', '$area,$lv');
    notifyListeners();
    return true;
  }

  /// 일괄: 살 수 있는 만큼. 올린 레벨 수.
  int upgradeLandmarkMax(int area) {
    var n = 0;
    while (n < Landmarks.maxLevel && upgradeLandmark(area)) {
      n++;
    }
    return n;
  }

  /// 모든 랜드마크의 정원 매력 합.
  double get landmarkCharm =>
      landmarks.values.fold(0.0, (a, lv) => a + Landmarks.charm(lv));

  // ---------------------------------------------------------------- 꾸밈 점수 · 세트 (D-046)

  /// 구역 세트 단계: 2 = 8자리 모두 특별, 1 = 8자리 모두 고급 이상, 0 = 아직.
  int setTier(int area) {
    if (setEffectAt(area) == null || area > areaTop) return 0;
    var tier = 2;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      if (ownedStyles.contains('$area:$i:2')) continue;
      if (ownedStyles.contains('$area:$i:1')) {
        tier = 1;
        continue;
      }
      return 0;
    }
    return tier;
  }

  /// 이 구역에서 특별 디자인을 가진 자리 수 · 고급 이상을 가진 자리 수.
  ({int special, int premium}) setProgress(int area) {
    var sp = 0, pr = 0;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      if (ownedStyles.contains('$area:$i:2')) {
        sp++;
        pr++;
      } else if (ownedStyles.contains('$area:$i:1')) {
        pr++;
      }
    }
    return (special: sp, premium: pr);
  }

  /// 이 구역 세트로 받는 효과 크기 (특별 1 · 고급 0.4 · 없음 0) × 그 효과의 최대치.
  /// 이 구역 자리의 세트 효과: 1~6구역은 자리 순서, 이야기 구역(과수원)은 처음 간 자리 (D-170).
  SetEffect? setEffectAt(int area) {
    if (area < 0) return null;
    if (area < DecorSets.areas) return DecorSets.effects[area];
    for (final MapEntry(:key, :value) in DecorSets.storyEffects.entries) {
      if (areaIndexOf(key) == area) return value;
    }
    return null;
  }

  /// 이 효과가 붙는 구역 자리 (없으면 -1).
  int setAreaOf(SetEffect e) {
    final i = DecorSets.effects.indexOf(e);
    if (i >= 0) return i;
    for (final MapEntry(:key, :value) in DecorSets.storyEffects.entries) {
      if (value == e) return areaIndexOf(key) ?? -1;
    }
    return -1;
  }

  /// 특별 디자인 한 자리 가격: 이야기 구역은 그 장 번호로 (과수원 320, D-170).
  int styleGemsAt(int area) {
    for (final MapEntry(:key, :value) in DecorSets.storyPriceArea.entries) {
      if (areaIndexOf(key) == area) return 80 + 40 * value;
    }
    return Garden.styleGems(area);
  }

  double setBonus(SetEffect e) {
    final i = setAreaOf(e);
    if (i < 0 || i > areaTop) return 0;
    final t = setTier(i);
    final p = setProgress(i);
    // 장식 하나하나 (특별 · 고급) + 8자리를 다 모으면 세트 보너스 (D-063)
    return p.special * DecorSets.piece(e) +
        (p.premium - p.special) * DecorSets.piece(e, special: false) +
        (t == 2
            ? DecorSets.setPart(e)
            : t == 1
            ? DecorSets.setPart(e, special: false)
            : 0);
  }

  /// 꾸밈 점수: 특별 디자인 1점 · 고급 0.4점 (6구역까지).
  double get decorScore {
    var n = 0.0;
    for (final a in [
      for (var a = 0; a < DecorSets.areas && a <= areaTop; a++) a,
      for (final id in DecorSets.storyEffects.keys) ?areaIndexOf(id),
    ]) {
      for (var i = 0; i < Garden.slotsPerArea; i++) {
        if (ownedStyles.contains('$a:$i:2')) {
          n += DecorSets.specialPoint;
        } else if (ownedStyles.contains('$a:$i:1')) {
          n += DecorSets.premiumPoint;
        }
      }
    }
    return n;
  }

  /// 이 구역의 이 시즌 장식 8종을 모두 가졌는지 (계절 세트 완성).
  bool seasonSetComplete(int area, int style) =>
      [for (var i = 0; i < Garden.slotsPerArea; i++) i]
          .every((i) => ownedStyles.contains('$area:$i:$style'));

  int seasonSetOwned(int area, int style) => [
    for (var i = 0; i < Garden.slotsPerArea; i++)
      if (ownedStyles.contains('$area:$i:$style')) i,
  ].length;

  /// 가진 시즌 장식 수 (모든 구역 · 시즌).
  int get seasonPiecesOwned {
    var n = 0;
    // 순환 회차 구역에서 산 계절 장식도 화면에 적힌 대로 매력에 더한다 (D-140)
    for (var a = 0; a <= areaTop; a++) {
      for (final st in Garden.seasonStyles.keys) {
        n += seasonSetOwned(a, st);
      }
    }
    return n;
  }

  // ---------------------------------------------------------------- 디자인 빨간 점 (D-063)
  // 사 두고 아직 안 써 본 디자인만 (D-322). 살 수 있다고 점을 켜면 줄마다 점이 떴다.

  bool designDot(int area, int slot) => slotStyleNew(area, slot);

  // ---------------------------------------------------------------- 새로 산 것 빨간 점 (D-231)
  // 가졌지만 아직 입히지 · 쓰지 않은 의상 · 디자인. 그 창을 한 번 열어 보면 꺼진다.
  // 키: 'o:친구:의상', 's:구역:자리:디자인'.
  Set<String> seenGoods = {};

  bool outfitNew(String friendId, String outfit) =>
      ownsOutfit(friendId, outfit) &&
      outfitOf(friendId) != outfit &&
      !seenGoods.contains('o:$friendId:$outfit');

  Iterable<String> _ownedOutfitsOf(String friendId) sync* {
    for (final k in ownedOutfits) {
      if (k.startsWith('$friendId:')) yield k.substring(friendId.length + 1);
    }
  }

  bool friendOutfitDot(String friendId) =>
      friends.contains(friendId) &&
      _ownedOutfitsOf(friendId).any((o) => outfitNew(friendId, o));

  /// 메뉴 '옷장' 점.
  bool get wardrobeDot => friends.any(friendOutfitDot);

  void seeOutfits(String friendId) {
    var changed = false;
    for (final o in _ownedOutfitsOf(friendId).toList()) {
      changed |= seenGoods.add('o:$friendId:$o');
    }
    if (changed) notifyListeners();
  }

  bool styleNew(int area, int slot, int style) =>
      style != 0 &&
      isPlaced(area, slot) &&
      ownedStyles.contains('$area:$slot:$style') &&
      styleOf(area, slot) != style &&
      !seenGoods.contains('s:$area:$slot:$style');

  Iterable<int> _ownedStylesAt(int area, int slot) sync* {
    final pre = '$area:$slot:';
    for (final k in ownedStyles) {
      if (k.startsWith(pre)) {
        final st = int.tryParse(k.substring(pre.length));
        if (st != null) yield st;
      }
    }
  }

  bool slotStyleNew(int area, int slot) =>
      _ownedStylesAt(area, slot).any((st) => styleNew(area, slot, st));

  /// 꾸미기 버튼 점: 지금 구역에 산 뒤 아직 안 쓴 디자인.
  bool get styleNewAny =>
      [for (var i = 0; i < Garden.slotsPerArea; i++) i]
          .any((i) => slotStyleNew(currentArea, i));

  void seeStyles(int area, int slot) {
    var changed = false;
    for (final st in _ownedStylesAt(area, slot).toList()) {
      changed |= seenGoods.add('s:$area:$slot:$st');
    }
    if (changed) notifyListeners();
  }

  /// 꾸미기 버튼의 점: 지금 구역에 코인으로 살 디자인이 있고, 오늘 꾸미기를 아직 안 열어 봤을 때.
  bool get designDotAny =>
      _designSeenDay != _dayKey(now) &&
      [for (var i = 0; i < Garden.slotsPerArea; i++) i]
          .any((i) => designDot(currentArea, i));

  /// 강화 빨간 점 (D-068): 방치 게임은 늘 살 게 있어 점이 꺼지지 않으므로, 살 수 있는 강화가 있어도
  /// 그날 강화 화면을 한 번 열면 꺼진다. 재단장 추천은 늘.
  /// 강화 빨간 점 (D-098): 살 수 있는 강화가 있으면 켜진다.
  /// 강화 창을 열어 본 뒤에는 그때 살 수 있던 단계는 끄고, 새 강화 · 다음 단계를 살 수 있게 되면 다시 켠다.
  bool get upgradeDot =>
      renewRecommended ||
      seedDot ||
      Upgrades.all.any(
        (u) => canBuyUpgrade(u.type) && _upgradeSeenLv[u.type] != lv(u.type),
      );
  final Map<UpgradeType, int> _upgradeSeenLv = {};
  void markUpgradesSeen() {
    var changed = false;
    for (final u in Upgrades.all) {
      if (canBuyUpgrade(u.type) && _upgradeSeenLv[u.type] != lv(u.type)) {
        _upgradeSeenLv[u.type] = lv(u.type);
        changed = true;
      }
    }
    if (changed) notifyListeners();
  }

  String _designSeenDay = '';
  void markDesignSeen() {
    final k = _dayKey(now);
    if (_designSeenDay == k) return;
    _designSeenDay = k;
    notifyListeners();
  }

  int get completedSeasonSets {
    var n = 0;
    // 순환 회차 구역에서 산 계절 장식도 화면에 적힌 대로 매력에 더한다 (D-140)
    for (var a = 0; a <= areaTop; a++) {
      for (final st in Garden.seasonStyles.keys) {
        if (seasonSetComplete(a, st)) n++;
      }
    }
    return n;
  }

  /// 구역에 켜진 계절 풍경: 완성한 세트를 8자리 모두 입혀 두었을 때 그 시즌 (아니면 null).
  int? landscapeOf(int area) {
    if (area > currentArea) return null;
    for (final st in Garden.seasonStyles.keys) {
      if (!seasonSetComplete(area, st)) continue;
      final all = [for (var i = 0; i < Garden.slotsPerArea; i++) i]
          .every((i) => isPlaced(area, i) && styleOf(area, i) == st);
      if (all) return st;
    }
    return null;
  }

  /// 방치 수익 배율 (수익 강화 · 친구 버프). 정원 매력은 부탁 코인에만.
  double get _incomeMult =>
      Upgrades.incomeMultiplier(lv(UpgradeType.income)) *
      (1 + buff(FriendBuff.income)) *
      seedMultiplier;

  bool boosted(BoostKind k) => boosts[k]?.isAfter(now) ?? false;
  Duration boostLeft(BoostKind k) =>
      boosted(k) ? boosts[k]!.difference(now) : Duration.zero;
  bool canAddBoostOf(BoostKind k) =>
      boostLeft(k) < Boosts.max - const Duration(minutes: 1);

  /// 다이아 부스트는 산 시간이 모두 들어갈 자리가 있을 때만 (상한에 잘려 다이아만 날리지 않게).
  bool canBuyBoostOf(BoostKind k) =>
      boostLeft(k) + Boosts.perGems[k]! <= Boosts.max;

  /// 코인 2배 부스트 (예전 이름 유지).
  bool get boostActive => boosted(BoostKind.coins);
  Duration get boostRemaining => boostLeft(BoostKind.coins);
  bool get anyBoost => BoostKind.values.any(boosted);

  bool get coinBagReady =>
      coinBagReadyAt == null || !coinBagReadyAt!.isAfter(now);

  /// 코인 주머니를 지금 열 수 있다: 쉬는 시간이 끝났고 오늘 광고 횟수가 남았다
  /// (D-262: 하루치를 다 써도 칸에 계속 돌며 눌러야 '오늘 다 봤어요'가 떴다).
  /// 설치한 날에는 나오지 않는다 (D-389: 시작하자마자 광고 권유가 많다는 의견).
  bool get coinBagAvailable =>
      coinBagReady && !onInstallDay && canWatchAd(AdKind.coinBag);
  Duration get coinBagCooldownLeft =>
      coinBagReady ? Duration.zero : coinBagReadyAt!.difference(now);

  bool get visitorVisible => visitorUntil != null && visitorUntil!.isAfter(now);

  /// 아이템 1개의 초당 방치 수익 (단계 × 종류별 생산력 × 수익 강화 · 버프).
  double itemIncomePerSec(Item it) => it.isBubble
      ? 0
      : incomeOf(it.chain, it.level) *
            Upgrades.chainPower(lv(Upgrades.powerOf(it.chain))) *
            _incomeMult *
            (1 + (skyBonus[it.chain] ?? 0));

  // ---------------------------------------------------------------- 시간대 · 날씨 (D-274)

  /// 정원 구역의 계절 풍경을 계절 번호(0봄 1여름 2가을 3겨울)로.
  int? landscapeSeason(int area) => switch (landscapeOf(area)) {
    final st? => Garden.seasonIndexOf(st),
    null => null,
  };

  /// 구역 id (졸업 정원은 그 모양의 id).
  String areaIdOf(int area) =>
      area == FieldGarden.view ? fieldArea.id : Garden.areaAt(area).id;

  /// 그 정원에 지금 보일 하늘.
  Sky skyFor(int area) =>
      SkyClock.skyOf(now, areaIdOf(area), landscapeSeason(area));

  int _skyKey = -1;
  Map<Chain, double> _skyBonus = const {};

  /// 아이템 종류별 방치 수익 보너스 (이스터에그, 0 ~ 5%). 분 단위로만 다시 계산한다.
  Map<Chain, double> get skyBonus {
    final h = homeArea;
    final key = now.millisecondsSinceEpoch ~/ 60000 * 100000 + h + 10;
    if (key != _skyKey) {
      _skyKey = key;
      _skyBonus = SkyClock.bonus(now, areaIdOf(h), landscapeSeason(h));
    }
    return _skyBonus;
  }

  /// 칸에 표시하는 시간당 값 (2배 부스트 포함).
  double itemIncomePerHour(Item it) =>
      itemIncomePerSec(it) * 3600 * (boostActive ? 2 : 1);

  double get baseIncomePerSec {
    double sum = 0;
    for (final it in board) {
      if (it != null) sum += itemIncomePerSec(it);
    }
    return sum;
  }

  double get incomePerSec => baseIncomePerSec * (boostActive ? 2 : 1);

  /// 코인 보상(쪽지 · 출석 · 손님 · 코인 주머니 · 꾸러미)의 기준 수입. 재단장한 회차 (D-404):
  /// 판이 비거나 큰 물건을 막 건네면 판 수입이 바닥이라 보상도 같이 꺼졌다 →
  /// 지금 버는 속도의 [GameConfig.rewardIncomeShare] (첫 회차의 보통 비율) 밑으로는 내려가지 않는다.
  double get rewardIncomePerSec => renewCount > 1 && earnRate > 0
      ? max(baseIncomePerSec, earnRate / 3600 * GameConfig.rewardIncomeShare)
      : baseIncomePerSec;

  /// 시간당 방치 수익 (화면 표시용).
  double get incomePerHour => incomePerSec * 3600;

  /// 코인 보상 배율 (정원 매력 · 친구 버프 · 2배 부스트). 수익 강화는 방치 수익에만 걸린다
  /// (부탁 코인에까지 곱하면 코인이 눈덩이처럼 불어난다).
  double get coinRewardMult => _coinMult;
  double get _coinMult =>
      gardenMultiplier * (1 + buff(FriendBuff.income)) * (boostActive ? 2 : 1);

  /// 에너지 광고: 해금 · 하루 횟수 · 에너지가 적을 때만.
  bool get energyAdAvailable =>
      isUnlocked(Feature.energyAd) &&
      canWatchAd(AdKind.energy) &&
      energy < GameConfig.energyAdBelow;

  /// 정원 패스 혜택 중 (구독 또는 기간제).
  /// 패키지로 받은 기간제 패스 끝 알림 단계: 0 없음 · 1 사흘 전 · 2 하루 전 · 3 끝남 (본 단계까지 저장).
  int passNoticeSeen = 0;

  /// 지금 보여 줄 패스 끝 알림 단계 (구독 중이면 없음).
  int? get passNoticeDue {
    if (adFree || passUntil == null) return null;
    final left = passUntil!.difference(now);
    final stage = left.isNegative
        ? 3
        : left <= const Duration(days: 1)
        ? 2
        : left <= const Duration(days: 3)
        ? 1
        : 0;
    return stage > passNoticeSeen ? stage : null;
  }

  void markPassNotice(int stage) {
    passNoticeSeen = max(passNoticeSeen, stage);
    notifyListeners();
  }

  bool get passActive => adFree || (passUntil?.isAfter(now) ?? false);
  Duration get passLeft => passUntil == null || !passUntil!.isAfter(now)
      ? Duration.zero
      : passUntil!.difference(now);

  bool isCellOpen(int i) =>
      unlockedCells.contains(i) ||
      (GameConfig.isVault(i) &&
          (vaultOwned.contains(i) ||
              (passActive && GameConfig.passVault.contains(i))));

  /// 집어 들 수 있는 칸: 열린 칸 + 패스가 끝나 잠긴 보관 칸에 남은 아이템 (꺼내기만 가능).
  bool canTake(int i) =>
      isCellOpen(i) || (GameConfig.isVault(i) && board[i] != null);

  /// 패스가 끝나 잠겼지만 아이템이 남아 있는 보관 칸.
  bool vaultHeld(int i) => !isCellOpen(i) && canTake(i);

  int get vaultCostNext => GameConfig.vaultCost(vaultOwned.length);

  /// 보관 칸 다이아로 영구 해금.
  bool buyVault(int i) {
    if (!GameConfig.isVault(i) || vaultOwned.contains(i)) return false;
    final cost = vaultCostNext;
    if (!_spendGems(cost, 'vault')) return false;
    vaultOwned.add(i);
    _trace('vault', '$i,$cost');
    notifyListeners();
    return true;
  }

  /// 직접 놓을 빈 칸. 자동 놓기가 다음에 채울 칸은 마지막에 쓴다 (D-107: 차오르던 칸을 가로채지 않게).
  int? get _emptyCell {
    final auto = autoSpawnInterval != null && autoSpawnOn ? _autoCell : null;
    for (var i = 0; i < board.length; i++) {
      if (i != auto && board[i] == null && isCellOpen(i)) return i;
    }
    return auto;
  }

  /// 자동 놓기가 채울 칸: 첫 일반 빈 칸 (보관 칸은 자동으로 채우지 않는다, D-071).
  int? get _autoCell {
    for (var i = 0; i < board.length; i++) {
      if (board[i] == null && isCellOpen(i) && !GameConfig.isVault(i)) {
        return i;
      }
    }
    return null;
  }

  /// 손으로 끌고 있는 칸: 자동 합치기가 이 칸을 쓸 차례면 놓을 때까지 가득 찬 채 기다린다 (D-107).
  /// D-214: 놓기 신호를 잃어 들린 채 남아도 자동 합치기가 영영 멈추지 않게, [holdMax] 가 지나면 없는 것으로 본다.
  int? get holdCell {
    final at = _holdAt;
    if (_holdCell == null || at == null) return null;
    final d = now.difference(at);
    return d.isNegative || d > holdMax ? null : _holdCell;
  }

  set holdCell(int? v) {
    _holdCell = v;
    _holdAt = v == null ? null : now;
  }

  static const Duration holdMax = Duration(seconds: 15);
  int? _holdCell;
  DateTime? _holdAt;

  bool get boardFull => _emptyCell == null;

  /// 꽉 찼고 합칠 수 있는 쌍도 없으면 true (판매를 안내할 때 사용).
  bool get boardStuck => boardFull && !_hasMergeablePair();

  bool _hasMergeablePair() {
    // 같은 것 두 개 중 적어도 하나는 열린 칸에 있어야 합칠 수 있다 (패스가 끝난 보관 칸끼리는 못 합침)
    final n = <String, int>{};
    final open = <String>{};
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it == null || it.isBubble || it.level >= Chains.maxLevel(it.chain))
        continue;
      final k = '${it.chain.index}-${it.level}';
      n[k] = (n[k] ?? 0) + 1;
      if (isCellOpen(i)) open.add(k);
      if (n[k]! >= 2 && open.contains(k)) return true;
    }
    return false;
  }

  // ---------------------------------------------------------------- 경험치

  /// 미리보기 · 테스트용: 경험치를 바로 준다.
  @visibleForTesting
  void debugGainXp(int amount) {
    _gainXp(amount);
    notifyListeners();
  }

  /// 배움 (D-181): 경험치 +3%씩.
  double get xpMult =>
      (1 + 0.02 * perkLv(SeedPerk.learning)) *
      (passActive ? 1 + OrderQuota.passXpPct / 100 : 1);

  /// 레벨업 코인 (D-296): 지금 시간당 수입의 30분치 (처음엔 10 + 5 × 레벨이 더 크다).
  double levelUpCoinsAt(int lv) => max(
    Leveling.levelUpCoins(lv),
    incomePerHour * Leveling.levelUpIncomeHours,
  );

  /// 레벨업 다이아 (D-296): 레벨의 절반 (최소 [Gems.levelUp]).
  int levelUpGemsAt(int lv) => max(Gems.levelUp, lv ~/ 2);

  void _gainXp(int amount) {
    xp += (amount * xpMult).round();
    while (xp >= xpToNext) {
      xp -= xpToNext;
      level++;
      final c = levelUpCoinsAt(level);
      _earn(c, live: false); // 보너스는 플레이 수입 측정에서 뺀다 (D-145)
      stars += Leveling.levelUpStars;
      final gotGems = levelUpGemsAt(level);
      gems += gotGems;
      final gotEnergy = Leveling.levelUpEnergy(level, energy);
      energy += gotEnergy;
      final snackWasOpen = _firstDecorDone;
      final opened = [
        for (final f in Leveling.unlockedAt(level))
          if (f != Feature.snack || !snackWasOpen) f,
      ];
      if (MilestoneBundle.levels.contains(level)) _openMilestone('lv:$level');
      _events.add(
        LevelUpEvent(
          level,
          opened,
          c,
          Leveling.levelUpStars,
          gotEnergy,
          gotGems,
        ),
      );
      // 간식이 열리면 첫 부탁을 간식으로 바꿔 바로 체감되게 한다
      if (opened.contains(Feature.snack)) _openSnackOrder();
    }
    _checkDress();
  }

  // ---------------------------------------------------------------- 진행

  /// 오늘 별 부탁이 남은 친구를 먼저 고른다 (다 썼으면 아무나).
  /// 방금 부탁을 들어준 친구가 다시 부탁하기까지 쉬는 시간 (같은 친구가 연달아 부탁하지 않게).
  /// 친구별 쉬는 시간 (D-211): 부탁을 들어주면 그 친구는 60초 뒤에 다음 부탁.
  /// 다른 친구들은 각자 시계대로 (쉬는 시간이 겹치면 잠깐 아무 부탁도 없을 수 있다). 튜토리얼 중에는 없음.
  static const Duration orderRest = Duration(seconds: 60);
  static const Duration orderGap = orderRest;

  /// 첫 앞마당에서는 친구가 한둘뿐이라 60초면 부탁이 아예 없는 시간이 된다 (D-315).
  static const Duration firstYardRest = Duration(seconds: 6);

  /// 지금 쉬는 시간 (D-323): 앞마당 6초 → 연못 길 놓기 전 15초 → 첫 연못 30초 → 60초.
  /// 앞마당이 끝나자마자 6초가 60초로 늘어, 친구 둘뿐인 화면에 부탁이 없는 시간이 길었다.
  Duration get restNow {
    if (inFirstYard) return firstYardRest;
    if (areaBest == 0) return const Duration(seconds: 15);
    if (areaBest == 1 && !areaFull) return const Duration(seconds: 30);
    return orderRest;
  }

  /// 처음 하는 앞마당을 꾸미는 중 (재단장 뒤에는 아님).
  bool get inFirstYard => areaBest == 0 && currentArea == 0 && !areaFull;

  /// 재단장하고 첫 정원을 다시 꾸미는 동안 (D-404): 전면 광고가 끼어들지 않는다.
  bool get inFreshYard => renewCount > 1 && currentArea == 0 && !areaFull;

  /// 손 힌트를 보고도 다른 곳을 누른 횟수 (따라 누르면 하나 준다, D-392).
  int hintMiss = 0;
  static const int hintMissMax = 5;

  /// 오래 멈추면 손으로 짚어 주는지: 첫 정원에서는 늘, 그 뒤로는 힌트를 따라 누르는 사람에게만.
  /// 설정 없이 저절로 맞춘다: 다른 곳을 다섯 번 누르면 그만한다. 20레벨 · 첫 재단장까지.
  bool get hintsOn =>
      inFirstYard || (renewCount <= 1 && level < 20 && hintMiss < hintMissMax);

  void noteHint(bool followed) {
    if (inFirstYard) return;
    hintMiss = (hintMiss + (followed ? -1 : 1)).clamp(0, hintMissMax);
  }

  /// 두 번째 · 세 번째 부탁 (D-315): 간식 3단계 → 꽃 3단계. 하나 전달하면 장식 하나를 살 수 있다.
  bool get _earlyOrder =>
      inFirstYard &&
      (stat(Stat.orders) == 1 || stat(Stat.orders) == 2) &&
      placed.length < scrapDecor;

  /// 이른 부탁의 별을 다음 장식 값에 맞춘다 (말풍선에도 그대로 보이게).
  void _applyEarlyStars() {
    if (!_earlyOrder || orders.isEmpty) return;
    final need = (nextDecorCost ?? 0) - stars;
    if (orders.first.stars < need) {
      orders[0] = orders.first.withStars(need);
    }
  }

  /// 새 부탁끼리 최소 간격 (D-211: 여러 친구 부탁이 한꺼번에 켜지지 않게).
  static const Duration orderStagger = Duration(seconds: 6);
  DateTime _lastNewOrderAt = DateTime(2000);
  final Map<String, DateTime> _restUntil = {};
  String _doneDay = '';

  /// 쉬는 중인 친구.
  bool _resting(String f) {
    final t = _restUntil[f];
    return t != null && now.isBefore(t);
  }

  String _pickFriend(List<String> pool) {
    // 지금 다른 부탁을 들고 있지 않은 친구 먼저 (정원에서 한 친구 머리 위에 말풍선이 겹치지 않게),
    // 그중에서도 방금 부탁을 들어준 친구는 빼고
    final busy = {for (final o in orders) o.friendId};
    final rested = [
      for (final f in pool)
        if (!busy.contains(f) && !_resting(f)) f,
    ];
    final free = rested.isNotEmpty
        ? rested
        : [
            for (final f in pool)
              if (!busy.contains(f)) f,
          ];
    final base = free.isEmpty ? pool : free;
    // 이야기 중인 친구가 쉬는 중이 아니면 먼저 (이야기가 끊기지 않게, D-149)
    final ep = episodeFriend;
    if (ep != null && rested.contains(ep)) return ep;
    final left = [
      for (final f in base)
        if (starOrdersLeft(f) > 0) f,
    ];
    var from = left.isEmpty ? base : left;
    // 총량을 쓰면 (D-230) 정이 덜 든 친구가 먼저: 친구 레벨 아래쪽 절반에서 고른다.
    // 친구 수만큼 부탁이 늘지 않으니 한 친구만 크고 나머지가 멈추지 않게.
    if (quotaTotal && quotaActive && from.length > 2) {
      final byLv = from.toList()
        ..sort((a, b) => friendLevel(a).compareTo(friendLevel(b)));
      final cut = friendLevel(byLv[(byLv.length - 1) ~/ 2]);
      from = [
        for (final f in byLv)
          if (friendLevel(f) <= cut) f,
      ];
    }
    return from[_rng.nextInt(from.length)];
  }

  /// 보관함 창은 없어지고 판 맨 아랫줄 보관 칸으로 합쳐졌다 (D-017).
  /// 보관함에 있던 아이템은 판 빈칸으로 꺼내고, 코인으로 산 보관함 칸 수만큼 보관 칸을 무료로 연다.
  void _drainStorage() {
    for (var i = 0; i < storage.length; i++) {
      final it = storage[i];
      if (it == null) continue;
      final cell = _emptyCell;
      if (cell == null) return;
      board[cell] = it;
      storage[i] = null;
    }
  }

  void _migrateStorage() {
    final bought = storage.length - Storage.startSlots;
    if (bought > 0) {
      var n = bought;
      for (final c in [32, 33, 34, 35, 30, 31]) {
        if (n <= 0) break;
        if (vaultOwned.add(c)) n--;
      }
    }
    final keep = <Item?>[];
    for (final it in storage) {
      if (it == null) continue;
      final cell = _emptyCell;
      if (cell == null) {
        keep.add(it); // 판이 가득하면 다음에 다시
      } else {
        board[cell] = it;
      }
    }
    // 남은 아이템은 잃지 않게 그대로 두고, 틱마다 빈칸이 생기면 꺼낸다 ([_drainStorage]).
    // (보관 칸 무료 개방은 최대 6칸이라 다시 세어도 더 열리지 않는다)
    storage = [
      ...keep,
      ...List<Item?>.filled(max(0, Storage.startSlots - keep.length), null),
    ];
  }

  // ---------------------------------------------------------------- 부탁 하루 한도

  void _rollQuotaDay() {
    final k = _dayKey(now);
    if (k == _quotaDay) return;
    _quotaDay = k;
    starOrdersUsed.clear();
    starOrdersBonus.clear();
    rerollsToday = 0;
    easyRerollsToday = 0;
  }

  /// 재단장으로 오늘 별 부탁을 다시 채운 날 (D-404).
  String _quotaRefillDay = '';

  /// 재단장하면 오늘 들어준 별 부탁 수를 0으로 (D-404, 하루 한 번): 저녁에 재단장하면 새 정원을 부탁 없이 시작했다.
  /// 광고 · 패스로 더 받은 몫은 그대로 두고, 단계 보상 · 도장이 세는 오늘 부탁 수([_ordersToday])도 이어 가
  /// 같은 보상을 두 번 주지 않는다. 오늘 쓴 것이 없으면 기회를 아껴 둔다.
  void _refillQuotaForRenew() {
    if (starOrdersUsedToday == 0 || _quotaRefillDay == _quotaDay) return;
    _quotaRefillDay = _quotaDay;
    starOrdersUsed.clear();
    _trace('quota', 'renew');
  }

  /// 하루 별 부탁 한도: 첫 구역을 끝냈거나, 첫 구역에서도 부탁을 [OrderQuota.freeOrders]번 들어준 뒤부터.
  /// (첫 구역에서 별을 쓰지 않고 머물며 한도 없이 별을 모으던 구멍을 막는다. 튜토리얼 흐름은 그대로)
  /// 하루 별 부탁 한도. 설치한 날(플레이 1일째)은 없다 (D-187): 첫 구역에서 오늘 한도를 다 써
  /// 둘째 구역에 닿자마자 부탁이 하나도 없던 문제. 첫날은 에너지만이 벽.
  bool get quotaActive => !firstPlayDay && quotaReached;

  /// 설치한 날 (플레이 1일째): 하루 부탁 한도 대신 첫날 별 상한 [OrderQuota.firstDayStars] (D-208).
  bool get firstPlayDay => (stats[Stat.daysPlayed] ?? 0) == 1;

  /// 한도를 세기 시작하는 진행 (첫 구역을 끝냈거나 부탁 [OrderQuota.freeOrders]번).
  bool get quotaReached =>
      areaTop >= 1 || (stats[Stat.orders] ?? 0) >= OrderQuota.freeOrders;

  /// 첫날 부탁으로 받은 별 (상한까지).
  int get firstDayStarsGot =>
      min(stats[Stat.orderStars] ?? 0, OrderQuota.firstDayStars);
  int starOrderLimit(String friendId) {
    _rollQuotaDay();
    if (quotaTotal) return starOrdersCapToday;
    return OrderQuota.perFriend +
        (friendLevel(friendId) >= Friends.starMilestone ? 1 : 0) +
        (starOrdersBonus[friendId] ?? 0) +
        (passActive ? OrderQuota.pass : 0);
  }

  /// 하루 별 부탁을 친구별이 아니라 모두 합친 총량으로 센다 (D-230, 원격 상한이 0보다 클 때).
  bool get quotaTotal => Tuning.orderQuotaCap > 0;

  int starOrdersLeft(String friendId) => !quotaActive
      ? 99
      : quotaTotal
      ? starOrdersLeftToday
      : min(
          max(0, starOrderLimit(friendId) - (starOrdersUsed[friendId] ?? 0)),
          starOrdersLeftToday,
        );

  /// 오늘 별 부탁 총량 (D-230). 친구 수와 상관없는 상한 + 광고 · 패스 · 친구 단계 · 부탁 수첩 보너스.
  /// 상한이 없으면 아주 큰 수.
  int get starOrdersCapToday {
    final cap = Tuning.orderQuotaCap;
    if (cap <= 0) return 1 << 20;
    _rollQuotaDay();
    return cap +
        starOrdersBonus.values.fold<int>(0, (a, b) => a + b) +
        (passActive ? OrderQuota.passTotal : 0) +
        OrderQuota.perBook * perkLv(SeedPerk.orderBook) +
        friends.where((f) => friendLevel(f) >= Friends.starMilestone).length;
  }

  /// 오늘 들어준 별 부탁 수 (모두 합쳐).
  int get starOrdersUsedToday {
    _rollQuotaDay();
    return starOrdersUsed.values.fold<int>(0, (a, b) => a + b);
  }

  int get starOrdersLeftToday =>
      max(0, starOrdersCapToday - starOrdersUsedToday);
  bool orderGivesStars(Order o) =>
      starOrdersLeft(o.friendId) > 0 && !firstDayStarsDone;

  /// 첫날 부탁 별을 다 받았다 (D-208). 둘째 날부터는 하루 한도.
  bool get firstDayStarsDone =>
      (stats[Stat.daysPlayed] ?? 0) == 1 &&
      (stats[Stat.orderStars] ?? 0) >= OrderQuota.firstDayStars;

  /// 광고를 보고 오늘 별 부탁 +2 (총량을 쓰면 모두의 총량에, 아니면 그 친구에게).
  void grantQuotaAd([String? friendId]) {
    _rollQuotaDay();
    final key = quotaTotal || friendId == null ? '*' : friendId;
    starOrdersBonus[key] = (starOrdersBonus[key] ?? 0) + OrderQuota.perAd;
    // 더 받은 부탁을 할 에너지도 같이 (D-230, 상한을 넘어도 된다)
    energy += Tuning.quotaAdEnergy;
    _trace('quota', '$key,+${OrderQuota.perAd}');
    _fillOrders();
    notifyListeners();
  }

  int get freeRerollsLeft {
    _rollQuotaDay();
    return max(0, OrderQuota.freeRerolls - rerollsToday);
  }

  int get freeEasyLeft {
    _rollQuotaDay();
    return max(0, OrderQuota.freeRerolls - easyRerollsToday);
  }

  /// 바구니에서 몇 단계 위인가 (1 = 한 번만 합치면 된다: 더 쉬울 수 없다).
  int orderSteps(Order o) => o.level - spawnLevelOf(o.chain);

  /// 정원 패스: 하루 한 번 다이아 쪽지.
  void _passDaily() {
    if (!passActive) return;
    final k = _dayKey(now);
    if (k == _passDay) return;
    _passDay = k;
    passGemsGiven += OrderQuota.passDailyGems;
    addMail(
      Mail(
        id: 'pass-$k',
        kind: MailKind.notice,
        from: 'team',
        titleKey: 'mail.passDaily',
        reward: const Reward(gems: OrderQuota.passDailyGems),
        at: now,
      ),
    );
  }

  void tick(double dt) {
    if (dt <= 0) return;
    // 틱이 말없이 바꾸는 것 중 바로 보여야 하는 것 (에너지 · 손님 · 터진 방울)
    final was = (energy, visitorUntil);
    var popped = false;
    _rollPlayDay();
    if (!hasDress(Dress.welcome) &&
        dressHave(Dress.welcome) >= Dress.welcome.need) {
      _checkDress();
    }
    _passDaily();
    currentEvent; // 달이 바뀌었으면 지난 이벤트 정산 (화면보다 먼저, 틱에서)
    // 예전 보관함에 남은 아이템은 판에 빈칸이 생기는 대로 꺼낸다 (D-140: 보관함 창이 없어 보이지 않았다)
    if (storage.any((it) => it != null) && _emptyCell != null) _drainStorage();
    // 날이 바뀌어 한도가 다시 차거나 친구가 새로 오면 부탁을 채운다
    _fillOrders();
    _maybeFriendGift();
    _deliverPendingLetter();
    _maybeInvites();
    _earn(incomePerSec * idleMult * dt);
    _sampleEarn(dt);
    _regenEnergy(dt);
    _rechargeBaskets(dt);
    _autoBuyTick(dt);
    _noBuySecs = UpgradeType.values.any(canBuyUpgrade) ? 0 : _noBuySecs + dt;

    final ami = autoMergeInterval;
    if (ami != null) {
      autoMergeProgress += dt;
      if (autoMergeProgress >= ami) {
        final p = nextAutoMergePair;
        if (p != null && holdCell != null) {
          // 끄는 중에는 기다린다: 든 칸뿐 아니라 놓으려는 칸도 바뀌지 않게 (D-140)
          autoMergeProgress = ami;
        } else {
          autoMergeProgress = 0;
          autoMergeOnce();
        }
      }
    }
    final asi = autoSpawnInterval;
    if (asi != null && autoSpawnOn) {
      autoSpawnProgress += dt;
      if (autoSpawnProgress >= asi) {
        autoSpawnProgress = 0;
        autoSpawnOnce();
      }
    }

    _checkBoostEnds();

    // 시간이 다 된 비눗방울은 터진다
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it != null && it.isBubble && !it.bubbleUntil!.isAfter(now)) {
        board[i] = null;
        popped = true;
      }
    }

    // 한참 닫아 두었던 앱을 다시 켰다
    if (now.difference(lastSeen) > const Duration(minutes: 10)) {
      _guestAfterOpen();
    }
    if (_guestsReady && !visitorVisible && !now.isBefore(nextVisitorAt)) {
      _guestComes();
    }

    lastSeen = now;
    beat._hit();
    _sinceTick += dt;
    if (_sinceTick < 0.95 && !popped && was == (energy, visitorUntil)) return;
    _sinceTick = 0;
    tickNotifying = ticking = true;
    notifyListeners();
    tickNotifying = ticking = false;
  }

  Duration _randomVisitorGap() {
    final a = GameConfig.visitorMinGap.inSeconds;
    final b = GameConfig.visitorMaxGap.inSeconds;
    return Duration(seconds: a + _rng.nextInt(b - a + 1));
  }

  void _earn(double v, {bool live = true}) {
    coins += v;
    lifetimeCoins += v;
    _bump(Stat.coinsEarned, v.round());
    if (live) _winCoins += _measured(v);
    // 코인 2배로 더 번 몫 (플레이 수입만, D-246)
    if (live && boostActive) _boostGain(BoostKind.coins, v / 2);
  }

  /// 플레이하는 동안 실제로 버는 코인 속도 (시간당, 5분 창의 지수 평균. 오프라인 보상은 빼고).
  /// D-145: 플레이로 번 것만 (방치 · 부탁 · 합치기 · 팔기 · 발견 · 친구 탭). 코인 꾸러미 · 광고 주머니 ·
  /// 손님 · 레벨업 보너스를 세면 한 번에 몇십 배로 튀어, 친구 선물이 '6시간치'로 나왔다.
  /// 랜드마크처럼 '지금 수입 × 시간' 으로 값이 정해지는 것의 기준 (D-048).
  ///
  /// 재단장한 회차 (D-404): 몇 분 사이에 수입이 천 배씩 오르므로 15초마다 재고, 기억은 회차를 시작한 뒤
  /// 흐른 시간의 절반까지만 (다 자라면 첫 회차와 같은 약 17분). 앞 회차 수입은 하나도 섞이지 않는다.
  double earnRate = 0;
  double _winCoins = 0, _winSec = 0;

  /// 수입 측정에 넣는 몫. 재단장한 회차는 코인 2배 부스트로 더 받은 만큼을 뺀다 (D-404):
  /// 부스트를 켜면 여행 · 랜드마크 값도 두 배가 됐다.
  double _measured(double v) => boostActive && renewCount > 1 ? v / 2 : v;

  /// 이번 회차를 플레이한 시간(초).
  double runSecs = 0;

  static const double _earnMemory = 1000;

  void _resetEarn() {
    earnRate = 0;
    runSecs = 0;
    _winCoins = 0;
    _winSec = 0;
  }

  void _sampleEarn(double dt) {
    final again = renewCount > 1;
    runSecs += dt;
    _winSec += dt;
    if (_winSec < (again ? 15 : 300)) return;
    final rate = _winCoins / _winSec * 3600;
    final memory = again ? min(_earnMemory, runSecs / 2) : _earnMemory;
    final k = earnRate <= 0 ? 1.0 : min(1.0, _winSec / memory);
    earnRate = max(0, earnRate * (1 - k) + rate * k);
    _winCoins = 0;
    _winSec = 0;
  }

  /// 지금 시간당 수입 (재 본 값이 없으면 기본 수입의 10배로 어림).
  double get hourlyIncome =>
      max(100.0, earnRate > 0 ? earnRate : baseIncomePerSec * 3600 * 10);

  // ---------------------------------------------------------------- 에너지

  void _regenEnergy(double dt) {
    if (energy >= energyCap) {
      energyProgress = 0;
      return;
    }
    energyProgress += dt;
    while (energyProgress >= energyRegenSeconds && energy < energyCap) {
      energyProgress -= energyRegenSeconds;
      energy++;
    }
  }

  /// 다음 에너지 1이 차기까지 남은 시간.
  Duration get energyNextIn => energy >= energyCap
      ? Duration.zero
      : Duration(seconds: (energyRegenSeconds - energyProgress).ceil());

  /// 바구니 탭: 에너지 1로 즉시 하나 생성. 결과를 돌려준다.
  TapResult tapSpawner({int? at}) {
    if (boardFull) return TapResult.boardFull;
    if (!basketOpen(basket)) basket = 0;
    if (!basketReady(basket)) return TapResult.basketEmpty;
    // 에너지 절약 부스트: 에너지가 있을 때만, 바구니 한 번에 [Boosts.energySaveChance] 확률로 에너지가 들지 않는다
    final free =
        energy >= GameConfig.energyPerTap &&
        boosted(BoostKind.energy) &&
        _rng.nextDouble() < Boosts.energySaveChance;
    if (!free && energy < GameConfig.energyPerTap) {
      if (!_emptyReported) {
        _emptyReported = true;
        _events.add(EnergyEmptyEvent());
      }
      return TapResult.noEnergy;
    }
    _emptyReported = false;
    _bump(Stat.spawns);
    if (!free) {
      energy -= GameConfig.energyPerTap;
      _bump(Stat.energySpent, GameConfig.energyPerTap);
    } else {
      _boostGain(BoostKind.energy, GameConfig.energyPerTap.toDouble());
      _events.add(EnergySavedEvent());
    }
    if (Chains.basketCharges[basket] > 0) basketCharge[basket] -= 1;
    _spawnOne(at: at);
    notifyListeners();
    return TapResult.spawned;
  }

  void grantEnergyAd() {
    energy += Tuning.energyAdAmount; // 상한을 넘어도 된다 (Travel Town 방식)
    notifyListeners();
  }

  // ---------------------------------------------------------------- 광고 하루 상한

  String _dayKey(DateTime t) {
    var d = t.year * 10000 + t.month * 100 + t.day;
    final trusted = clockTrusted;
    if (trusted != null) {
      if (trusted()) {
        if (d > _trustDay) _trustDay = d;
      } else if (_trustDay > 0) {
        // 서버 시각을 못 받았으면 마지막으로 확인된 날의 다음 날까지만 (D-262)
        final n = DateTime(
          _trustDay ~/ 10000,
          _trustDay ~/ 100 % 100,
          _trustDay % 100 + 1,
        );
        final next = n.year * 10000 + n.month * 100 + n.day;
        if (d > next) d = next;
      }
    }
    if (d < _maxDay) {
      d = _maxDay;
    } else {
      _maxDay = d;
    }
    return '${d ~/ 10000}-${d ~/ 100 % 100}-${d % 100}';
  }

  void _rollAdDay() {
    final k = _dayKey(now);
    if (k != _adsDay) {
      _adsDay = k;
      adsToday.clear();
      _gemRefillsToday = 0;
    }
  }

  int adsLeft(AdKind kind) {
    _rollAdDay();
    return max(0, (GameConfig.adDailyCap[kind] ?? 999) - (adsToday[kind] ?? 0));
  }

  bool canWatchAd(AdKind kind) => adsLeft(kind) > 0;

  bool _emptyReported = false;

  void recordAd(AdKind kind) {
    // 이벤트 창의 '보기' 로 본 광고만 이벤트 퀘스트로 센다 (D-473). 코인 · 에너지 광고는 세지 않는다
    if (kind == AdKind.event) _quest(QuestKind.ad);
    _events.add(AdRewardEvent(kind.name));
    _rollAdDay();
    adsToday[kind] = (adsToday[kind] ?? 0) + 1;
    _bump(Stat.adsWatched);
    if (passActive) passAdsSkipped++;
    notifyListeners();
  }

  @visibleForTesting
  int? spawnForTest() => _spawnOne();

  int? _spawnOne({int? at}) {
    final cell = at ?? _emptyCell;
    if (cell == null) return null;
    if (!basketOpen(basket)) basket = 0;
    final chains = [
      for (final c in Chains.baskets[basket])
        if (availableChains.contains(c)) c,
    ];
    final chain = chains[_rng.nextInt(chains.length)];
    var lvl = spawnLevelOf(chain);
    // 튜토리얼 중에는 행운 없음: 한 단계 높게 나오면 합칠 짝이 안 생겨 첫 합치기에서 갇힐 수 있었다 (D-101)
    final inTutorial = tutorial >= 0 && tutorial < 99;
    final roll = _rng.nextDouble();
    final lucky = debugAlwaysLucky || (!inTutorial && roll < luckyChance);
    // 부스트 덕 (D-246): 부스트 몫을 뺀 확률로는 안 나왔을 때
    final byBoost =
        lucky &&
        !debugAlwaysLucky &&
        boosted(BoostKind.lucky) &&
        roll >= luckyChance - Boosts.luckyBonus;
    if (byBoost) _boostGain(BoostKind.lucky, 1);
    final jump = !lucky
        ? 0
        : _rng.nextDouble() < GameConfig.luckyJackpotChance
        ? 2
        : 1;
    lvl += jump;
    lvl = min(lvl, Chains.maxLevel(chain));
    // 반짝 아이템 (D-150): 튜토리얼 중에는 없음
    var special = inTutorial ? 0 : _rollSpecial(chain);
    if (special == 0 && bonusSpecials > 0 && !inTutorial) {
      // 도장 보상 반짝 선물 (하루 상한과 별개, D-158)
      bonusSpecials--;
      special = 1;
    }
    board[cell] = Item(_nextId++, chain, lvl, special: special);
    if (lucky) {
      _events.add(
        LuckySpawnEvent(cell, jump: jump, byBoost: byBoost, auto: at != null),
      );
    }
    if (special != 0) {
      _events.add(
        SpecialFoundEvent(
          cell,
          special,
          first: specialSeen.add(special),
          auto: at != null,
        ),
      );
    }
    _trace('spawn', '${chain.name},$lvl,$basket');
    _checkDiscovery(chain, lvl, cell: cell);
    return cell;
  }

  // ---------------------------------------------------------------- 반짝 아이템 (D-150)

  /// 종류마다 처음 나왔을 때 한 번 안내했는지.
  final Set<int> specialSeen = {};

  /// 선물 반짝 보상에서 다이아를 받은 날 (하루 1개 상한).
  String _giftGemDay = '';

  /// 오늘 바구니에서 나온 반짝 아이템 수 (하루 상한).
  int specialsToday = 0;

  /// 미리보기 · 테스트: 다음 반짝 굴림 결과 (1 선물, 2 무지개).
  int? debugNextSpecial;
  String _specialDay = '';

  /// 반짝 굴리기 (바구니 · 합치기 공통, D-150 · D-159). 하루 상한 안에서만. 0 = 보통, 1 = 선물, 2 = 무지개.
  int _rollSpecial(Chain chain, {double scale = 1}) {
    // 미리보기 · 테스트: 다음 한 번을 정해 둔다
    final forced = debugNextSpecial;
    if (forced != null) {
      debugNextSpecial = null;
      return forced;
    }
    // 하루 상한은 없앴다 (D-262, 사용자 결정): 무지개 · 금빛 선물은 늘 나오고,
    // 선물의 다이아만 하루 1번 (_giftGemDay). 오늘 나온 수는 통계로만 센다.
    final today = _dayKey(now);
    if (_specialDay != today) {
      _specialDay = today;
      specialsToday = 0;
    }
    // 이벤트가 열린 사람에게는 늘 나온다 (D-474: 오늘의 퀘스트가 반짝 아이템을 쓴다)
    if (level < GameConfig.specialMinLevel && !seasonOpen) return 0;
    final r = _rng.nextDouble();
    var special = 0;
    if (r < giftChance(chain) * scale) {
      special = 1;
    } else if (r < (giftChance(chain) + rainbowChance(chain)) * scale) {
      special = 2;
    }
    if (special != 0) specialsToday++;
    return special;
  }

  // 과수원 세트(D-170)는 반짝 확률 합에 더한다: 선물 2 : 무지개 1 (기본 확률과 같은 비율)
  double giftChance(Chain c) =>
      GameConfig.specialGiftChance +
      Upgrades.sparkGift(lv(Upgrades.sparkOf(c))) +
      bookSpark(c) +
      fx(SetEffect.sparkle) * 2 / 3;
  double rainbowChance(Chain c) =>
      GameConfig.specialRainbowChance +
      Upgrades.sparkRainbow(lv(Upgrades.sparkOf(c))) +
      fx(SetEffect.sparkle) / 3;

  /// 선물 크기 배율 (코인 · 에너지에만, 별 · 다이아는 고정).
  double giftSize(Chain c) => Upgrades.sparkSize(lv(Upgrades.sparkOf(c)));

  /// 하루 상한: 기본 + 반짝 강화 계단 (체인 중 가장 높은 것).
  /// 선물 반짝 보상 하나: 코인 55% · 에너지 30% · 별 12% · 다이아 3% (다이아는 하루 1개).
  /// 미리보기 · 테스트: 다음 반짝 선물 보상.
  Reward? debugNextGift;

  /// 반짝 선물 코인 (D-285): 그 아이템의 시간당 수입 × [hours] (판매가 = 1시간치).
  /// 예전엔 정원 전체 수입 몫이라 낮은 단계 아이템도 큰 보상을 줬다.
  double _giftCoins(Chain c, int level, double hours) =>
      max(
        1.0,
        incomeOf(c, level) *
            3600 *
            Upgrades.chainPower(lv(Upgrades.powerOf(c))) *
            _incomeMult *
            (1 + (skyBonus[c] ?? 0)),
      ) *
      hours *
      giftSize(c);

  /// 반짝 선물에서 별이 나오는 것은 하루 [GameConfig.giftStarPerDay]번까지, 넘으면 코인 (D-351).
  String _giftStarDay = '';
  int _giftStarCount = 0;
  bool _takeGiftStar() {
    final k = _dayKey(now);
    if (_giftStarDay != k) {
      _giftStarDay = k;
      _giftStarCount = 0;
    }
    if (_giftStarCount >= GameConfig.giftStarPerDay) return false;
    _giftStarCount++;
    return true;
  }

  /// 테스트용: 반짝 선물 하나.
  Reward debugSpecialGift(Chain c, int level) => _specialGift(c, level);

  Reward _specialGift(Chain c, int level) {
    final forced = debugNextGift;
    if (forced != null) {
      debugNextGift = null;
      return forced;
    }
    final r = _rng.nextDouble();
    final size = giftSize(c);
    if (r < 0.03 && _giftGemDay != _dayKey(now)) {
      _giftGemDay = _dayKey(now);
      return const Reward(gems: 1);
    }
    if (r < 0.15 && _takeGiftStar()) {
      final cost = nextDecorCost ?? Garden.decorCost(currentArea, 0);
      return Reward(stars: max(1, (cost * 0.02).round()));
    }
    if (r >= 0.15 && r < 0.15 + GameConfig.specialJackpotChance) {
      return Reward(
        coins: max(
          1,
          _giftCoins(c, level, GameConfig.specialJackpotHours).round(),
        ),
        energy: (GameConfig.specialJackpotEnergy * size).round(),
      );
    }
    if (r >= 0.15 && r < 0.46) {
      return Reward(energy: (GameConfig.specialGiftEnergy * size).round());
    }
    return Reward(
      coins: max(1, _giftCoins(c, level, GameConfig.specialGiftHours).round()),
    );
  }

  /// 지금 구역에서 아직 안 놓은 장식 중 가장 싼 값 (없으면 null).
  int? get nextDecorCost {
    int? best;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      if (placed.contains(i)) continue;
      final c = decorCost(i);
      if (best == null || c < best) best = c;
    }
    // 장식을 다 놓았으면 랜드마크가 마지막 (D-394)
    return best ?? (landmarkDue ? landmarkBuildStars(currentArea) : null);
  }

  void _checkDiscovery(Chain chain, int lvl, {int cell = -1}) {
    if (lvl > (highest[chain] ?? 1)) {
      highest[chain] = lvl;
      final bonus = GameConfig.discoveryBonusOf(chain, lvl) * _coinMult;
      _earn(bonus);
      _events.add(DiscoveryEvent(chain, lvl, bonus, cell: cell));
      _gainXp(Leveling.xpForDiscovery);
    }
  }

  /// 드래그 앤 드롭. 잠긴 칸, 비눗방울은 움직일 수 없다.
  MoveResult move(int from, int to) {
    if (from == to ||
        from < 0 ||
        to < 0 ||
        from >= board.length ||
        to >= board.length) {
      return MoveResult.none;
    }
    if (!canTake(from) || !isCellOpen(to)) return MoveResult.none;
    final a = board[from];
    final b = board[to];
    if (a == null || a.isBubble || (b != null && b.isBubble))
      return MoveResult.none;
    MoveResult r;
    if (b == null) {
      board[to] = a;
      board[from] = null;
      r = MoveResult.moved;
    } else if (a.chain == b.chain && a.level == b.level) {
      // 손으로 끌어 합치기는 보관 칸에서도 된다 (D-261, 사용자 결정). 자동 합치기 · 부탁만 보관 칸을 쓰지 않는다
      r = _merge(from, to);
    } else {
      board[to] = a;
      board[from] = b;
      r = MoveResult.swapped;
    }
    notifyListeners();
    return r;
  }

  /// 반짝 아이템을 하나 썼다 (합치기 · 전달).
  void _usedSpecial() {
    _bump(Stat.specials);
    _quest(QuestKind.spark);
  }

  MoveResult _merge(int from, int to, {bool manual = true}) {
    final a = board[from]!;
    final b = board[to]!;
    // 반짝 (D-150): 둘 중 하나라도 반짝이면 효과를 한 번 쓰고, 결과는 보통 아이템
    final gift = a.special == 1 || b.special == 1;
    final rainbow = a.special == 2 || b.special == 2;
    b.special = 0;
    if (gift) {
      final r = _specialGift(
        b.chain,
        min(b.level + 1, Chains.maxLevel(b.chain)),
      );
      _applyReward(r);
      _usedSpecial();
      _events.add(SpecialMergeEvent(to, reward: r));
    }
    totalMerges++;
    _bump(Stat.merges);
    _quest(QuestKind.merge);
    board[from] = null;
    if (b.level >= Chains.maxLevel(b.chain)) {
      final payout =
          GameConfig.maxMergePayoutOf(b.chain, b.level, rankBonus(b.chain)) *
          _coinMult;
      board[to] = null;
      _earn(payout);
      _bump(Stat.maxMerges);
      _trace('merge', '${b.chain.name},${b.level},max,${payout.round()}');
      _events.add(MaxMergeEvent(payout, to, b));
      _gainXp(Leveling.xpForMerge(b.level));
      return MoveResult.maxMerged;
    }
    // 무지개: 2단계 위로 (최고 단계를 넘지 않게)
    final up = rainbow ? min(2, Chains.maxLevel(b.chain) - b.level) : 1;
    if (rainbow) {
      _usedSpecial();
      _events.add(SpecialMergeEvent(to, rainbow: true));
    }
    b.level += up;
    _trace('merge', '${b.chain.name},${b.level - up},${b.level}');
    // 튜토리얼 첫 부탁 (D-211): 첫 합치기로 만든 아이템을 원하게 해서, 합치자마자 전달 → 별 3 → 장식
    if (firstOrderBonus &&
        _inTut &&
        stat(Stat.orders) == 0 &&
        orders.isNotEmpty &&
        !canDeliverOrder(orders.first)) {
      final o = orders.first;
      orders[0] = Order(o.id, o.friendId, b.chain, b.level, o.stars);
      _applyFirstOrderBonus();
    }
    _events.add(MergedEvent(to, b.level, auto: !manual));
    // 합치기에서도 반짝 (D-159): 직접 합칠 때만(자동 합치기 제외), 반짝을 쓴 합치기 결과는 보통 아이템
    final inTutorial = tutorial >= 0 && tutorial < 99;
    if (manual && !gift && !rainbow && !inTutorial) {
      final sp = _rollSpecial(b.chain, scale: GameConfig.specialMergeScale);
      if (sp != 0) {
        b.special = sp;
        _events.add(SpecialFoundEvent(to, sp, first: specialSeen.add(sp)));
      }
    }
    _checkDiscovery(b.chain, b.level, cell: to);
    _gainXp(Leveling.xpForMerge(b.level));
    // 비눗방울은 광고로 꺼내는 것이라 설치한 날에는 나오지 않는다 (D-389)
    if (!onInstallDay &&
        relLevel(b.chain, b.level) >= GameConfig.bubbleMinLevel &&
        !board.any((it) => it != null && it.isBubble) &&
        board.indexed.where((e) => e.$2 == null && isCellOpen(e.$1)).length >=
            GameConfig.bubbleMinFree &&
        (_lastBubble == null ||
            now.difference(_lastBubble!) >= GameConfig.bubbleGap) &&
        _rng.nextDouble() < GameConfig.bubbleChance) {
      _lastBubble = now;
      final cell = _emptyCell;
      if (cell != null) {
        // 부스트 방울 (D-246): 부스트가 열렸으면 몇 개 중 하나는 아이템 대신 부스트
        final boostIn =
            isUnlocked(Feature.boost) && _rng.nextDouble() < Boosts.bubbleShare
            ? BoostKind.values[_rng.nextInt(BoostKind.values.length)]
            : null;
        board[cell] = Item(
          _nextId++,
          b.chain,
          b.level,
          bubbleUntil: now.add(GameConfig.bubbleLife),
          boost: boostIn,
          // 꺼낸 아이템은 황금 반짝 (D-460)
          special: boostIn == null ? 1 : 0,
        );
        _trace('bubble', '${b.chain.name},${b.level}');
        _events.add(BubbleEvent(cell));
      }
    }
    return MoveResult.merged;
  }

  /// 비눗방울 꺼내기 (보상형 광고를 본 뒤 호출).
  DateTime? _lastBubble;

  bool popBubble(int cell) {
    final it = board[cell];
    if (it == null || !it.isBubble) return false;
    if (it.boost case final k?) {
      board[cell] = null;
      grantBoostTrial(k, Boosts.trial, 'bubble');
      _bump(Stat.bubblesPopped);
      return true;
    }
    it.bubbleUntil = null;
    it.special = 1; // 황금 반짝 (D-460)
    _bump(Stat.bubblesPopped);
    notifyListeners();
    return true;
  }

  /// 자동 놓기 한 번: 빈칸이 2칸 이상(직접 움직일 자리 1칸은 남긴다) · 에너지 · 바구니가 있을 때만.
  /// 에너지가 없으면 조용히 쉰다 (에너지 없음 창을 띄우지 않는다).
  bool autoSpawnOnce() {
    // 빈 칸이 하나뿐이어도 채운다 (D-104, 예전엔 하나를 남겨 합치기 자리와 겹쳐 보였다).
    // 보관 칸은 자동으로 채우지 않는다 (D-071): 첫 빈 칸이 보관 칸이면 일반 빈 칸이 없는 것
    final cell = _autoCell;
    if (cell == null) return false;
    if (energy < GameConfig.energyPerTap) return false;
    if (!basketOpen(basket)) basket = 0;
    if (!basketReady(basket)) return false;
    final r = tapSpawner(at: cell);
    if (r == TapResult.spawned) _bump(Stat.autoSpawns);
    return r == TapResult.spawned;
  }

  bool _isOrderTarget(Item it) =>
      orders.any((o) => o.chain == it.chain && o.level == it.level);

  /// 다음 자동 합치기가 합칠 한 쌍 (받는 칸, 사라지는 칸). 없으면 null.
  /// 가장 낮은 레벨의 같은 아이템 한 쌍. 부탁에 필요한 아이템은 건드리지 않는다.
  /// 이 아이템을 합치면 처음 보는 단계가 나오나 (D-191): 그 발견 보상 코인, 아니면 null.
  double? nextDiscoveryBonus(Item it) {
    final n = it.level + 1;
    if (it.isBubble || n > Chains.maxLevel(it.chain)) return null;
    if (n <= (highest[it.chain] ?? 1)) return null;
    return GameConfig.discoveryBonusOf(it.chain, n) * _coinMult;
  }

  /// 이 칸을 끌어다 합칠 수 있는 다른 칸 (없으면 null).
  int? pairOf(int i) {
    final a = board[i];
    if (a == null ||
        a.isBubble ||
        !canTake(i) ||
        a.level >= Chains.maxLevel(a.chain)) {
      return null;
    }
    for (var j = 0; j < board.length; j++) {
      final b = board[j];
      if (j != i &&
          b != null &&
          !b.isBubble &&
          isCellOpen(j) &&
          b.chain == a.chain &&
          b.level == a.level) {
        return j;
      }
    }
    return null;
  }

  /// 지금 손으로 합칠 수 있는 칸들 (같은 종류 · 같은 단계가 둘 이상, D-190).
  /// 보관 칸 · 잠긴 칸 · 비눗방울 · 최고 단계는 뺀다. 판 위 옅은 테두리 힌트에 쓴다.
  Set<int> get mergeHintCells {
    final groups = <int, List<int>>{};
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it == null || it.isBubble) continue;
      if (GameConfig.isVault(i) || !isCellOpen(i)) continue;
      if (it.level >= Chains.maxLevel(it.chain)) continue;
      (groups[it.chain.index * 1000 + it.level] ??= []).add(i);
    }
    return {
      for (final g in groups.values)
        if (g.length >= 2) ...g,
    };
  }

  (int, int)? get nextAutoMergePair {
    final groups = <String, List<int>>{};
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      // 보관 칸(맨 아랫줄)은 일부러 맡겨 둔 것이라 손대지 않는다 (D-071)
      if (GameConfig.isVault(i) || !isCellOpen(i)) continue;
      if (it == null ||
          it.isBubble ||
          // 반짝 아이템은 직접 고르는 재미로 남긴다 (D-150)
          it.special != 0 ||
          it.level >= Chains.maxLevel(it.chain) ||
          // 발견한 최고 단계 바로 아래까지만 (새 단계를 처음 만드는 발견은 손으로, D-072)
          it.level >= (highest[it.chain] ?? 1) ||
          _isOrderTarget(it))
        continue;
      groups
          .putIfAbsent(
            '${it.level.toString().padLeft(2, '0')}-${it.chain.index}',
            () => [],
          )
          .add(i);
    }
    final keys = groups.keys.toList()..sort();
    for (final k in keys) {
      final cells = groups[k]!;
      if (cells.length >= 2) return (cells[0], cells[1]);
    }
    return null;
  }

  bool autoMergeOnce() {
    final p = nextAutoMergePair;
    if (p == null) return false;
    _merge(p.$2, p.$1, manual: false);
    notifyListeners();
    return true;
  }

  /// 자동 합치기 · 자동 놓기 진행 (0~1, 판에 차오름으로 보여 준다, D-094).
  double get autoMergeFrac {
    final i = autoMergeInterval;
    return i == null ? 0 : (autoMergeProgress / i).clamp(0.0, 1.0);
  }

  double get autoSpawnFrac {
    final i = autoSpawnInterval;
    return i == null || !autoSpawnOn
        ? 0
        : (autoSpawnProgress / i).clamp(0.0, 1.0);
  }

  /// 다음 자동 놓기가 아이템을 놓을 칸 (놓을 수 없으면 null).
  int? get nextAutoSpawnCell {
    if (autoSpawnInterval == null || !autoSpawnOn) return null;
    final cell = _autoCell;
    if (cell == null) return null;
    if (energy < GameConfig.energyPerTap) return null;
    if (!basketReady(basketOpen(basket) ? basket : 0)) return null;
    return cell;
  }

  // ---------------------------------------------------------------- 낮은 단계 정리 (D-054)

  /// 바구니보다 낮은 단계라 더는 바구니에서 나오지 않는 아이템 칸 (보관 칸 · 비눗방울 · 부탁 대상 제외).
  List<int> get lowCells => [
    for (var i = 0; i < board.length; i++)
      if (_isLow(i)) i,
  ];

  bool _isLow(int i) {
    final it = board[i];
    return it != null &&
        !it.isBubble &&
        !GameConfig.isVault(i) &&
        it.level < spawnLevelOf(it.chain) &&
        !_isOrderTarget(it);
  }

  /// 판이 꽉 막혔을 때(빈 칸도 합칠 쌍도 없음) 팔아도 가장 덜 아까운 칸 하나:
  /// 바구니보다 낮은 아이템 중 가장 싼 것, 없으면 판에서 가장 싼 것 (보관 칸 · 비눗방울 · 부탁 대상 제외).
  int? get cheapestSellCell {
    if (!boardStuck) return null;
    // 팔지 않고 풀 수 있으면 (부탁 전달 · 최고 단계 선물) 팔라고 하지 않는다
    if (orders.any(canDeliverOrder)) return null;
    if (friends.isNotEmpty && board.any((it) => it != null && isMaxItem(it))) {
      return null;
    }
    int? best;
    double bestKey = double.infinity;
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it == null || it.isBubble || GameConfig.isVault(i)) continue;
      if (_isOrderTarget(it)) continue;
      // 낮은 아이템을 먼저 (같은 값이라도)
      final key = sellPrice(it) * (_isLow(i) ? 1 : 1e9);
      if (key < bestKey) {
        bestKey = key;
        best = i;
      }
    }
    return best;
  }

  // ---------------------------------------------------------------- 칸 해금, 판매

  int get cellsPurchased => unlockedCells.length - GameConfig.startCells.length;
  int get lockedCellCount =>
      GameConfig.coinCells -
      unlockedCells.where((c) => c < GameConfig.coinCells).length;
  double get nextCellCost => cellCost(cellsPurchased) * inflation;
  int get nextCellLevel => Leveling.cellLevel(cellsPurchased);

  bool canBuyCell(int cell) =>
      cell >= 0 &&
      cell < GameConfig.coinCells &&
      !isCellOpen(cell) &&
      level >= nextCellLevel &&
      coins >= nextCellCost;

  bool buyCell(int cell) {
    if (!canBuyCell(cell)) return false;
    coins -= nextCellCost;
    unlockedCells.add(cell);
    _bump(Stat.cellsBought);
    notifyListeners();
    return true;
  }

  /// 판매 가격 (D-141): 그 아이템의 시간당 수입 1시간치 (칸에 보이는 '시간당' 값과 같다, 2배 부스트 제외).
  /// 예전에는 기본 가치의 절반이라 강화 · 씨앗 배율이 빠져 수입과 동떨어졌다.
  /// 부탁 보상(가치 2배 × 정원 배율까지)보다 늘 작아 '팔기 위해 만드는' 길은 부탁보다 못하다.
  double sellPrice(Item it) =>
      it.isBubble ? 0 : max(1, itemIncomePerSec(it) * 3600).toDouble();

  /// 최고 단계 아이템인가 (친구에게 선물할 수 있다).
  bool isMaxItem(Item it) =>
      !it.isBubble && it.level >= Chains.maxLevel(it.chain);

  /// 선물하면 받는 코인 (안내 창 표시용, 실제 지급과 같은 값).
  double giftCoins(Item it) =>
      GameConfig.maxGiftCoinsOf(it.chain, it.level) * _coinMult;

  /// 하트가 아직 다 차지 않은 친구 (선물 받을 수 있는 친구).
  List<String> get giftableFriends => [
    for (final f in Friends.all)
      if (friends.contains(f.id) && affection(f.id) < Friends.maxAffection)
        f.id,
  ];

  /// 최고 단계 아이템을 친구에게 선물: 하트 +1 · 코인. 하트가 모두 찼으면 별로 바꿔 준다.
  bool giftMaxItem(int cell, String friendId) {
    final it = board[cell];
    if (it == null || !isMaxItem(it) || !friends.contains(friendId)) {
      return false;
    }
    board[cell] = null;
    final full = affection(friendId) >= Friends.maxAffection;
    deliveries[friendId] =
        (deliveries[friendId] ?? 0) + Friends.deliveriesPerAffection;
    final coins = giftCoins(it);
    _earn(coins);
    final s = full ? GameConfig.maxGiftStars : 0;
    stars += s;
    _trace('gift', '${it.chain.name},${it.level},$friendId');
    _events.add(MaxGiftEvent(friendId, coins, s, it.chain, it.level));
    notifyListeners();
    return true;
  }

  /// 아이템 판매. 판매 금액을 돌려준다.
  double? sell(int cell) {
    final it = board[cell];
    if (it == null || it.isBubble) return null;
    final price = sellPrice(it);
    board[cell] = null;
    _earn(price);
    _lastSale = _Sale(cell, it, price, _measured(price), now);
    _bump(Stat.sells);
    _events.add(SoldEvent(it, price));
    notifyListeners();
    return price;
  }

  bool get canUndoSell {
    final s = _lastSale;
    return s != null &&
        now.difference(s.at) < GameConfig.sellUndoWindow &&
        board[s.cell] == null &&
        coins >= s.price;
  }

  bool undoSell() {
    if (!canUndoSell) return false;
    final s = _lastSale!;
    coins -= s.price;
    lifetimeCoins -= s.price;
    // 수입 측정도 되돌린다 (D-140). 재단장한 회차는 재는 간격이 짧아, 판 것이 이미 재어졌으면
    // 음수로 두어 다음 측정에서 상쇄한다 (D-404).
    _winCoins -= s.measured;
    if (renewCount <= 1) _winCoins = max(0, _winCoins);
    board[s.cell] = s.item;
    _lastSale = null;
    // 팔기 · 되돌리기 반복으로 업적 기록이 쌓이지 않게 함께 되돌린다
    stats[Stat.sells] = max(0, (stats[Stat.sells] ?? 0) - 1);
    stats[Stat.coinsEarned] = max(
      0,
      (stats[Stat.coinsEarned] ?? 0) - s.price.round(),
    );
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- 부탁

  /// 오늘 부탁할 수 있는 친구: 첫 구역 뒤에는 오늘 별 부탁이 남은 친구만
  /// (이미 들고 있는 부탁 수만큼 빼고). 별 부탁을 다 쓴 친구는 내일까지 부탁하지 않는다.
  List<String> get _askers {
    // 여행 간 친구 · 다녀와서 보상을 기다리는 친구는 부탁하지 않는다 (D-309)
    final pool = [
      for (final f in friends.toList()..sort())
        if (!tripAway(f)) f,
    ];
    if (!quotaActive) return pool;
    final ep = episodeFriend;
    bool epAsks(String f) => f == ep && !orders.any((o) => o.friendId == f);
    if (quotaTotal) {
      // 총량 (D-230): 이미 받아 둔 별 부탁(최대 3개)도 총량에서 미리 뺀다. 남으면 누구든 부탁한다.
      final inFlight = orders.where((o) => !o.cleanup).length;
      final room = starOrdersLeftToday - inFlight > 0;
      return [
        for (final f in pool)
          if (room || epAsks(f)) f,
      ];
    }
    return [
      for (final f in pool)
        if (starOrdersLeft(f) -
                    orders.where((o) => o.friendId == f && !o.cleanup).length >
                0 ||
            // 이야기 중인 친구는 오늘 별 부탁이 끝나도 (코인) 부탁을 계속한다 (D-149: 이야기가 다음 날까지 멈췄다)
            epAsks(f))
          f,
    ];
  }

  @visibleForTesting
  void fillOrdersForTest() => _fillOrders();

  /// 부탁을 채운다. 한도를 다 쓴 친구의 부탁은 거둬들이고, 부탁할 친구가 없으면 빈 채로 둔다.
  void _fillOrders() {
    // 여행 간 친구가 들고 있는 부탁은 다른 친구에게 (예전 세이브 · 보낸 뒤 남은 것, D-309)
    for (final t in tripSlotsList) {
      if (t != null && orders.any((o) => o.friendId == t.friend)) {
        _handOverOrders(t.friend);
      }
    }
    // 더는 만들 수 없는 낮은 단계 부탁(정리 부탁의 아이템을 합치거나 팔았을 때)은 거둔다
    orders.removeWhere(
      (o) =>
          o.level < spawnLevelOf(o.chain) &&
          !canDeliverOrder(o) &&
          !storage.any(
            (it) => it != null && it.chain == o.chain && it.level == o.level,
          ),
    );
    if (quotaActive) {
      orders.removeWhere(
        (o) =>
            !canDeliverOrder(o) &&
            starOrdersLeft(o.friendId) <= 0 &&
            o.friendId != episodeFriend,
      );
    }
    // 친구 한 명당 부탁 하나 (정원에서 친구 머리 위 말풍선 하나)
    // 여행 중인 친구는 빼고 (D-309)
    final slots = min(
      GameConfig.orderSlots,
      friends.where((f) => !tripAway(f)).length,
    );
    final inTutorial = tutorial >= 0 && tutorial < 99;
    bool freeAsker() {
      final busy = {for (final o in orders) o.friendId};
      // 쉬는 친구는 부탁하지 않는다 (튜토리얼 중에는 기다리지 않는다)
      return _askers.any(
        (f) => !busy.contains(f) && (inTutorial || !_resting(f)),
      );
    }

    while (orders.length < slots && freeAsker()) {
      if (!inTutorial &&
          now.difference(_lastNewOrderAt) < orderStagger &&
          !now.isBefore(_lastNewOrderAt)) {
        break; // 다음 친구는 조금 뒤에
      }
      orders.add(_newOrder());
      _lastNewOrderAt = now;
      if (!inTutorial) break; // 한 번에 하나씩
    }
    _applyFirstOrderBonus();
    _applyEarlyStars();
  }

  bool canDeliverOrder(Order o) => _findItem(o.chain, o.level) >= 0;

  /// 바구니 등급이 바뀐 뒤: 바구니가 더는 만들 수 없는 낮은 부탁(판에도 없음)은 같은 친구의 새 부탁으로,
  /// 남는 부탁은 별이 오를 때만 지금 등급 기준으로 다시 매긴다 (재단장 뒤 낮은 부탁이 판을 영영 막던 버그 · D-152).
  void _refreshOrdersForTier() {
    for (var i = 0; i < orders.length; i++) {
      final o = orders[i];
      final inStorage = storage.any(
        (it) => it != null && it.chain == o.chain && it.level == o.level,
      );
      if (o.level < spawnLevelOf(o.chain) &&
          !canDeliverOrder(o) &&
          !inStorage) {
        final n = _newOrder();
        orders[i] = Order(
          n.id,
          o.friendId,
          n.chain,
          n.level,
          n.stars,
          cleanup: n.cleanup,
        );
      } else {
        // 별은 올라갈 때만 다시 매긴다 (재단장으로 등급이 내려간 경우). 등급을 올렸다고 이미 받은
        // 부탁의 별이 바로 깎이면 강화한 게 손해처럼 느껴진다 (D-152). 새 부탁부터 새 기준.
        final st = orderStarsFor(o.chain, o.level);
        if (st > o.stars) {
          orders[i] = o.withStars(st);
        }
      }
    }
  }

  /// 오늘 별 부탁이 모두 끝나 부탁이 하나도 없다 (정원에 '내일 또 와요' 표시).
  /// 쉬는 시간(D-207)으로 잠깐 빈 것과 구분: 오늘 부탁할 친구가 정말 없을 때만.
  bool get ordersDoneToday => quotaActive && orders.isEmpty && _askers.isEmpty;

  DateTime? _lastRescue;

  /// 판에서 부탁 범위보다 높아 쓸 데 없이 칸을 막는 아이템 (가장 높은 것).
  Item? get stuckItem {
    final top = orderCenter + 2;
    final chains = availableChains;
    Item? best;
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it == null || it.isBubble || !chains.contains(it.chain)) continue;
      // 보관 칸 아이템은 구조 부탁으로 원하지 않는다 (D-259)
      if (GameConfig.isVault(i)) continue;
      final r = rankOf(it.chain, it.level);
      if (r <= top || it.level >= Chains.maxLevel(it.chain)) continue;
      if (orders.any((o) => o.chain == it.chain && o.level == it.level)) {
        continue;
      }
      if (best == null || r > rankOf(best.chain, best.level)) best = it;
    }
    return best;
  }

  /// 부탁 별 (D-259): 단계가 오를수록 2배씩 커지므로 상한을 둔다 — 구조 부탁(막힌 고단계) 대박 수준인
  /// 보통 부탁 중심 +5 단계까지. 재단장 직후 바구니가 낮을 때 높은 아이템을 전달하면 한 번에 별 수만 개가
  /// 나왔다 (실제 저장: 부탁 524번에 별 6.5만). 대박은 남기고 오류만 막는다.
  int orderStarsFor(Chain chain, int lvl) {
    final top = max(
      1,
      (Leveling.orderLevelCenter(level) + Tuning.orderLevelShift).round() + 5,
    );
    final v = Garden.orderStars(min(relLevel(chain, lvl), top));
    // 첫 앞마당은 별 1개짜리 부탁이 없다: 네 번째 장식부터 늘어지던 것 (D-426)
    return inFirstYard ? max(2, v) : v;
  }

  /// 부탁 단계의 중심: 바구니 기본 단계 + 레벨에 따른 폭 (Lv1 ≈ +1.5, Lv20 이상 +6.5).
  double get orderCenter =>
      spawnLevel -
      1 +
      Leveling.orderLevelCenter(level) +
      Tuning.orderLevelShift;

  /// 큰 부탁 (D-347): 에너지가 가득이고 합칠 자리가 있으면 새 부탁을 이만큼 높은 단계로.
  int get bigOrderStep {
    if (Tuning.bigOrderStars <= 0 || !quotaActive || energy < energyCap) {
      return 0;
    }
    var free = 0;
    for (var i = 0; i < board.length; i++) {
      if (board[i] == null && isCellOpen(i) && !GameConfig.isVault(i)) free++;
    }
    return free < OrderQuota.bigFreeCells ? 0 : OrderQuota.bigStep(level);
  }

  /// 기본 부탁이 가장 높을 때 바구니에서 몇 단계 위인가 (Lv20 부터 6).
  int get orderTopSteps =>
      (orderCenter - spawnLevel + 1 - 0.01).round().clamp(1, 99);

  /// 한 단계 위 · 아래로 바꾼 부탁의 단계. 더 못 가면 null.
  /// 아래는 바구니 바로 위까지, 위는 기본 부탁의 한계보다 한 단계 위까지.
  int? shiftedLevel(Order o, {required bool easy}) {
    final steps = orderSteps(o);
    final to = easy ? steps - 1 : max(1, steps + 1);
    if (to < 1 || (!easy && to > orderTopSteps + 1)) return null;
    final lvl = spawnLevelOf(o.chain) + to;
    return lvl > Chains.maxLevel(o.chain) ? null : lvl;
  }

  /// 말풍선의 바꾸기 단추는 부탁에 익숙해진 뒤부터 (처음엔 눌러서 전달하는 것만 배운다).
  static const int raiseAfter = 10;

  /// 지금 줄 수 있는 부탁이지만 별을 더 받는 쪽으로 바꿀 수도 있다 (말풍선에 바꾸기 단추).
  bool canRaise(int i) =>
      stat(Stat.orders) >= raiseAfter &&
      canDeliver(i) &&
      orderGivesStars(orders[i]) &&
      shiftedLevel(orders[i], easy: false) != null &&
      (freeRerollsLeft > 0 || adsLeft(AdKind.refresh) > 0);

  /// 바꾸면 받을 별 (카드에 미리 보인다). 위로 갈 때는 아이템 값에 [Tuning.rerollStars] 배를 얹는다 (D-477).
  int shiftedStars(Order o, {required bool easy}) {
    final lvl = shiftedLevel(o, easy: easy);
    if (lvl == null) return o.stars;
    final v = orderStarsFor(o.chain, lvl);
    return easy
        ? min(v, o.stars)
        : max(o.stars + 1, (v * Tuning.rerollStars).round());
  }

  /// 같은 친구가 같은 종류를 한 단계 위 · 아래로 (창에 미리 보이는 것과 바꾼 것이 같다). 더 못 가면 null.
  /// 이미 다른 친구가 같은 것을 부탁했을 때만 다른 종류로. 무엇이 될지 보고 고르므로 가장 높은 아이템도 괜찮다.
  Order? shiftedOrder(Order old, {required bool easy}) {
    final lvl = shiftedLevel(old, easy: easy);
    if (lvl == null) return null;
    final steps = lvl - spawnLevelOf(old.chain);
    bool free(Chain c) {
      final l = spawnLevelOf(c) + steps;
      return l <= Chains.maxLevel(c) &&
          !orders.any((o) => o.id != old.id && o.chain == c && o.level == l);
    }

    final chain = free(old.chain)
        ? old.chain
        : availableChains.where(free).firstOrNull ?? old.chain;
    return Order(
      -1,
      old.friendId,
      chain,
      spawnLevelOf(chain) + steps,
      shiftedStars(old, easy: easy),
    );
  }

  Order _newOrder({Chain? preferChain}) {
    final askers = _askers;
    final home = [
      for (final f in friends.toList()..sort())
        if (!tripAway(f)) f,
    ];
    final pool = askers.isNotEmpty
        ? askers
        : home.isNotEmpty
        ? home
        : (friends.toList()..sort());
    final chains = availableChains;
    if (_earlyOrder) {
      // 이미 다른 친구가 부탁한 종류는 피한다 (같은 것을 별만 다르게 부탁하던 것)
      final asked = {for (final o in orders) o.chain};
      final snack =
          chains.contains(Chain.snack) &&
          !asked.contains(Chain.snack) &&
          (stat(Stat.orders) == 1 || asked.contains(Chain.flower));
      final chain = preferChain ?? (snack ? Chain.snack : Chain.flower);
      var lvl = spawnLevelOf(chain) + 2;
      while ((_findItem(chain, lvl) >= 0 ||
              _recentOrders.contains('${chain.index}-$lvl') ||
              orders.any((o) => o.chain == chain && o.level == lvl)) &&
          lvl < spawnLevelOf(chain) + 4) {
        lvl++;
      }
      return Order(
        _nextId++,
        _pickFriend(pool),
        chain,
        lvl,
        orderStarsFor(chain, lvl),
      );
    }
    final big = bigOrderStep;
    final center = orderCenter + big;
    // 구조 부탁: 막힌 고단계 아이템을 가끔(1/4, 10분에 한 번까지) 원한다. 별 · 코인은 에너지 비례라 공정하다.
    final stuck = preferChain == null ? stuckItem : null;
    if (stuck != null &&
        (_lastRescue == null ||
            now.difference(_lastRescue!) >= GameConfig.rescueOrderGap) &&
        _rng.nextDouble() < Tuning.rescueChance) {
      _lastRescue = now;
      return Order(
        _nextId++,
        _pickFriend(pool),
        stuck.chain,
        stuck.level,
        orderStarsFor(stuck.chain, stuck.level),
      );
    }
    // 정리 부탁: 바구니보다 낮아 쓸 데가 없어진 아이템 (별은 적지만 코인은 그 가치만큼).
    // D-211: 판에 남아 있고 친구 별 부탁 횟수가 남았으면 이것부터 (아니면 예전처럼 가끔).
    // (lowCells 는 이미 부탁받은 종류를 빼고 준다: 같은 아이템을 두 친구가 원하지 않게)
    if (preferChain == null) {
      final low = [
        for (final i in lowCells)
          if (chains.contains(board[i]!.chain)) board[i]!,
      ];
      final starsLeft = !quotaActive || pool.any((f) => starOrdersLeft(f) > 0);
      final first = low.isNotEmpty && starsLeft;
      if (low.isNotEmpty &&
          (first || _rng.nextDouble() < Tuning.cleanupChance)) {
        final it = low[_rng.nextInt(low.length)];
        return Order(
          _nextId++,
          _pickFriend(pool),
          it.chain,
          it.level,
          orderStarsFor(it.chain, it.level),
          cleanup: true,
        );
      }
    }
    for (var attempt = 0; ; attempt++) {
      final friendId = _pickFriend(pool);
      final chain = preferChain ?? chains[_rng.nextInt(chains.length)];
      // 피할 것이 많아 고를 게 없으면 단계 폭을 조금씩 넓힌다 (±1 → ±2 → ±3)
      final spread = 1.0 + min(1, attempt ~/ 15);
      // 3번에 1번은 낮은 단계(바구니 +1~2) 부탁: 판에 남는 낮은 아이템을 쓸 데가 생기게
      final easy = attempt < 20 && _rng.nextDouble() < Tuning.easyOrderChance;
      final base = spawnLevelOf(chain);
      double roll() => _rng.nextDouble() * 2 - 1;
      final lvl =
          (easy
                  ? base + 1 + _rng.nextInt(2)
                  : levelAtRank(chain, (center + roll() * spread).round()))
              .clamp(base + 1, Chains.maxLevel(chain));
      final dup = orders.any((o) => o.chain == chain && o.level == lvl);
      // 같은 부탁을 연달아 받아 별을 쉽게 모으지 못하게: 최근 전달한 것 · 판에 이미 있는 것은 피한다
      // (부탁은 합쳐서 만들어야 하는 아이템이 기본 · 장르 표준)
      final recent = _recentOrders.contains('${chain.index}-$lvl');
      final onBoard = _findItem(chain, lvl) >= 0;
      final justGiven =
          _recentOrders.isNotEmpty &&
          _recentOrders.last == '${chain.index}-$lvl';
      // 30번 안에 못 찾으면 '방금 전달한 것'만 피하고, 60번 넘으면 아무거나
      // 낮은 단계 부탁은 판에 있는 것도 원한다 (별 1개짜리라 공짜 별 걱정이 작고, 칸을 비워 준다)
      if (_isTopOwned(chain, lvl) && attempt <= 90) continue;
      if ((!dup && !recent && (!onBoard || easy)) ||
          (attempt > 30 && !justGiven && !onBoard) ||
          attempt > 60) {
        return Order(
          _nextId++,
          friendId,
          chain,
          lvl,
          big > 0 && !easy
              ? max(
                  1,
                  (orderStarsFor(chain, lvl) * Tuning.bigOrderStars).round(),
                )
              : orderStarsFor(chain, lvl),
          big: big > 0 && !easy,
        );
      }
    }
  }

  /// 부탁이 가져갈 판 칸. 반짝 아이템(선물 · 무지개)은 보통 아이템이 없을 때만 (D-207).
  /// 보관 칸은 부탁에 쓰지 않는다 (D-259: 보관 칸은 맡겨 두는 곳).
  int _findItem(Chain chain, int lvl) {
    int find(bool plainOnly) {
      for (var i = 0; i < board.length; i++) {
        final it = board[i];
        if (it == null || it.isBubble || GameConfig.isVault(i)) continue;
        if (it.chain != chain || it.level != lvl) continue;
        if (plainOnly && it.special != 0) continue;
        return i;
      }
      return -1;
    }

    final plain = find(true);
    return plain >= 0 ? plain : find(false);
  }

  /// 이 사슬에서 판(보관 칸 제외)에 가진 가장 높은 단계 (없으면 0).
  int topOwned(Chain chain) {
    var top = 0;
    for (var i = 0; i < board.length; i++) {
      final it = board[i];
      if (it == null || it.isBubble || GameConfig.isVault(i)) continue;
      if (it.chain == chain && it.level > top) top = it.level;
    }
    return top;
  }

  /// 새 부탁이 원하면 안 되는 단계: 지금 가진 그 사슬의 최고 단계 아이템 (D-259, 사용자 결정).
  /// 바구니 +2 단계까지(쉬운 부탁)는 예외. 이미 받은 부탁은 그대로 (합쳐서 만들면 최고가 되는 게 당연하다).
  bool _isTopOwned(Chain chain, int lvl) =>
      lvl > spawnLevelOf(chain) + 2 && lvl == topOwned(chain);

  /// 이 부탁을 전달하면 나갈 판 칸 (없으면 -1). 비눗방울은 빼고 (D-152).
  int deliverCellOf(int orderIndex) {
    if (orderIndex < 0 || orderIndex >= orders.length) return -1;
    final o = orders[orderIndex];
    return _findItem(o.chain, o.level);
  }

  /// 지금 전달할 수 있는 부탁이 가져갈 칸들 (판에서 살짝 반짝인다).
  Set<int> get readyCells => {
    for (var i = 0; i < orders.length; i++)
      if (deliverCellOf(i) >= 0) deliverCellOf(i),
  };

  bool canDeliver(int orderIndex) {
    if (orderIndex < 0 || orderIndex >= orders.length) return false;
    final o = orders[orderIndex];
    return _findItem(o.chain, o.level) >= 0;
  }

  /// 부탁 코인도 생산력 · 수익 강화를 따라 커진다 (부탁이 수입에서 밀려나지 않게).
  double orderCoins(Order o) =>
      GameConfig.orderCoinsOf(o.chain, o.level, rankBonus(o.chain)) *
      Upgrades.chainPower(lv(Upgrades.powerOf(o.chain))) *
      _incomeMult *
      _coinMult *
      (1 + buff(FriendBuff.orderCoins) + fx(SetEffect.orderCoins));

  /// 부탁에 보이는 별 = 실제로 받는 별 (D-267). 회차 보너스와 온실 세트는 고정 배율이라 미리 곱해 보여 준다.
  /// 단풍 · 무지개 · 첫 부탁 보장 같은 운 · 특수 보너스만 그 위에 더해진다.
  int orderShownStars(Order o) {
    var s = o.stars.toDouble();
    if (renewCount > 1) s *= 1 + GameConfig.roundStarBonus(renewCount);
    final sb = fx(SetEffect.orderStars);
    if (sb > 0) s *= 1 + sb;
    s *= 1 + orderStarBonus(lv(UpgradeType.orderStars));
    return s.round();
  }

  bool deliver(int orderIndex) {
    if (!canDeliver(orderIndex)) return false;
    final o = orders[orderIndex];
    final cell = _findItem(o.chain, o.level);
    final special = board[cell]!.special;
    board[cell] = null;
    // 정리 부탁(판에 남은 낮은 아이템)도 오늘 별 부탁을 다 쓴 뒤에는 코인만 (D-262: 한도 뒤에도 별이 샜다)
    final withStars =
        (o.cleanup && !(quotaActive && starOrdersLeftToday <= 0)) ||
        orderGivesStars(o);
    final shown = orderShownStars(o);
    var gained = withStars ? shown : 0;
    // 새 계정 첫 부탁 (D-211): 별 3 보장, 한 번만 (전달하면 꺼지고 저장된다)
    if (firstOrderBonus) {
      firstOrderBonus = false;
      if (withStars && _inTut && stat(Stat.orders) == 0) {
        gained = max(gained, tutorialOrderStars);
      }
    }
    // 반짝 아이템으로 전달하면 (D-207): 선물은 그 보상을 그대로, 무지개는 별 · 코인 두 배
    if (special == 1) {
      final r = _specialGift(o.chain, o.level);
      _applyReward(r);
      _usedSpecial();
      _events.add(SpecialMergeEvent(cell, reward: r));
    } else if (special == 2) {
      gained *= 2;
      _usedSpecial();
      _events.add(SpecialMergeEvent(cell, rainbow: true));
    }
    // 단풍(별 보너스): 가끔 별을 반만큼 더
    if (withStars &&
        _rng.nextDouble() <
            buff(FriendBuff.starBonus) + 0.05 * perkLv(SeedPerk.starWish)) {
      gained += max(1, shown ~/ 2);
    }
    // 하루 부탁 단계 보상: 하루 한도가 걸리는 별 부탁만 센다 (첫 구역의 한도 없는 부탁으로 쉽게 채우지 않게)
    _rollOrdersDay();
    final counts = withStars && quotaActive && !o.cleanup;
    if (counts) _ordersToday += 1;
    if (withStars && !o.cleanup) {
      _stampOrdersToday += 1;
      if (_stampOrdersToday >= CheckIn.stampOrders) _addStamp();
    }
    final mi = counts ? GameConfig.orderMilestones.indexOf(_ordersToday) : -1;
    if (mi >= 0) {
      final g = GameConfig.orderMilestoneGems[mi];
      gems += g;
      _events.add(OrderMilestoneEvent(_ordersToday, g));
    }
    if (counts) {
      starOrdersUsed[o.friendId] = (starOrdersUsed[o.friendId] ?? 0) + 1;
    }
    stars += gained;
    _fillPiggy();
    _bump(Stat.orders);
    if (o.big) _bump(Stat.bigOrders);
    _episodeAfterOrder(o.friendId);
    _bump(Stat.orderStars, gained);
    final c = orderCoins(o) * (special == 2 ? 2 : 1);
    _earn(c);
    final before = affection(o.friendId);
    deliveries[o.friendId] = (deliveries[o.friendId] ?? 0) + 1;
    final up = affection(o.friendId) > before;
    _recentOrders.add('${o.chain.index}-${o.level}');
    if (_recentOrders.length > 3) _recentOrders.removeAt(0);
    orders.removeAt(orderIndex);
    _restUntil[o.friendId] = now.add(restNow);
    _fillOrders();
    if (ordersDoneToday && _doneDay != _dayKey(now)) {
      _doneDay = _dayKey(now);
      _events.add(OrdersDoneEvent(_ordersToday));
    }
    _trace(
      'order',
      '${o.friendId},${o.chain.name},${o.level},$gained,${c.round()}',
    );
    final gx = Leveling.xpForOrder(relLevel(o.chain, o.level));
    _events.add(OrderDeliveredEvent(o.friendId, gained, c, up, gx));
    _gainXp(gx);
    notifyListeners();
    return true;
  }

  static const _placeholder = Order(-1, '', Chain.flower, 0, 0);

  /// 부탁 바꾸기 (D-477): 더 쉽게 · 더 많이 저마다 하루 3번 무료, 그다음 광고. 한 단계 옮긴 부탁이 그 자리에.
  Order? refreshOrder(int orderIndex, {bool easy = false}) {
    if (orderIndex < 0 || orderIndex >= orders.length) return null;
    if (shiftedLevel(orders[orderIndex], easy: easy) == null) return null;
    _rollQuotaDay();
    easy ? easyRerollsToday++ : rerollsToday++;
    final old = orders[orderIndex];
    final to = shiftedOrder(old, easy: easy)!;
    final o = Order(_nextId++, to.friendId, to.chain, to.level, to.stars);
    // 바꾼 부탁은 그 자리에 그대로
    orders[orderIndex] = o;
    _lastNewOrderAt = now;
    _fillOrders();
    _trace(
      'reroll',
      '${old.chain.name},${old.level},${old.stars}>${o.chain.name},${o.level},${o.stars}',
    );
    notifyListeners();
    return o;
  }

  // ---------------------------------------------------------------- 꾸미기

  /// 맨 처음 놓는 장식은 앞의 셋(나무 · 벤치 · 우체통) 중에 고른다 (D-327). 무엇을 골라도 값이 같다.
  static const int firstPicks = 3;
  bool get firstDecor => renewCount <= 1 && currentArea == 0 && placed.isEmpty;

  int decorCost(int slot) =>
      _decorCostOf(firstDecor && slot < firstPicks ? 0 : slot);

  /// 첫 장식 값을 맞추기 전의 원래 값.
  int _decorCostOf(int slot) => max(
    1,
    (Garden.decorCost(currentArea, slot) *
            (1 - 0.05 * perkLv(SeedPerk.decorDiscount)) *
            (placedBefore(slot) ? _revisitCost(currentArea) : 1))
        .round(),
  );

  /// 앞 회차에서 이미 완성한 구역 (D-264): 장식 별이 덜 든다. 새 구역은 제값.
  bool get revisitArea => renewCount > 1 && currentArea < areaBest;

  /// 다시 꾸미는 정원의 별 배율: 가장 멀리 간 정원에서 앞쪽일수록 싸다.
  double _revisitCost(int area) =>
      Renewal.revisitCost(areaBest - area, renewCount);

  /// 지금 구역의 이 자리를 앞 회차에 놓아 보았는지 (D-351). 꾸미다 만 구역 · 다 꾸미고 길을 안 놓은 구역도
  /// 재단장 앨범([gardens])에 놓은 자리가 남아 있어 예전 저장에도 그대로 쓴다.
  bool placedBefore(int slot) =>
      revisitArea ||
      gardens.any((g) => g.areas == currentArea && g.placed.contains(slot));

  bool canPlace(int slot) =>
      slot >= 0 &&
      slot < Garden.slotsPerArea &&
      !placed.contains(slot) &&
      !areaLocked &&
      stars >= decorCost(slot);

  /// 꾸미기 한 번에 (D-287): 싼 것부터 별이 되는 만큼 놓을 자리들. 튜토리얼 · 잠긴 구역은 빈 목록.
  // 첫 장식 하나만 값이 맞춰지니(D-327) 여러 개를 셀 때는 원래 값으로
  List<int> get bulkDecorPlan {
    if (_inTut || areaLocked) return const [];
    final open = [
      for (var i = 0; i < Garden.slotsPerArea; i++)
        if (!placed.contains(i)) i,
    ]..sort((a, b) => _decorCostOf(a).compareTo(_decorCostOf(b)));
    final plan = <int>[];
    var left = stars;
    for (final i in open) {
      final c = _decorCostOf(i);
      if (c > left) break;
      left -= c;
      plan.add(i);
    }
    return plan;
  }

  /// [bulkDecorPlan] 의 별 합계.
  int get bulkDecorCost => bulkDecorPlan.fold(0, (a, i) => a + _decorCostOf(i));

  // 한 번에 놓는 동안 장식마다의 축하 · '다시 왔어' · 구역 완성 알림을 모았다가 한 번에
  List<GameEvent>? _bulkHold;

  void _emitDecor(GameEvent e) {
    final h = _bulkHold;
    if (h != null) {
      h.add(e);
    } else {
      _events.add(e);
    }
  }

  /// 꾸미기 한 번에 (D-287): 놓은 수. 새 친구 환영은 그대로, 장식 축하는 한 창으로.
  int placeAllDecor() {
    final plan = bulkDecorPlan;
    if (plan.length < 2) return 0;
    final area = currentArea;
    final hold = _bulkHold = [];
    final done = <int>[];
    try {
      for (final i in plan) {
        if (placeDecor(i)) done.add(i);
      }
    } finally {
      _bulkHold = null;
    }
    final back = [
      for (final e in hold)
        if (e is FriendBackEvent) e.friendId,
    ];
    _events.add(
      DecorBulkEvent(
        area,
        done,
        back,
        hold.whereType<AreaCompletedEvent>().firstOrNull,
      ),
    );
    _trace('decorBulk', '$area,${done.length}');
    return done.length;
  }

  bool placeDecor(int slot) {
    if (!canPlace(slot)) return false;
    final cost = decorCost(slot);
    final area = currentArea;
    _lastDecorAt = now;
    final joins = friendFor(area, slot);
    final snackWasOpen = isUnlocked(Feature.snack);
    stars -= cost;
    placed.add(slot);
    _bump(Stat.decor);
    if (!snackWasOpen) _openSnackOrder();
    _applyEarlyStars();
    final def = Garden.areaAt(area).decor[slot];
    // 이 구역이 모두 같은 계절 디자인을 입고 있고 이 장식의 것도 가졌으면 그대로 입혀 놓는다 (D-065)
    final others = [
      for (final i in placed)
        if (i != slot) styleOf(area, i),
    ];
    if (others.isNotEmpty &&
        Garden.isSeasonStyle(others.first) &&
        others.every((x) => x == others.first) &&
        ownsStyle(area, slot, others.first)) {
      decorStyle['$area:$slot'] = others.first;
    }
    _emitDecor(DecorPlacedEvent(area, slot));
    final f = def.bringsFriend;
    if (joins != null) {
      friends.add(joins);
      _events.add(FriendJoinedEvent(joins));
    } else if (f != null && friends.contains(f) && area < areaBest) {
      _emitDecor(FriendBackEvent(f));
    }
    if (scrapDue && placed.length == scrapDecor) _events.add(ScrapFoundEvent());
    if (midDue != null) _events.add(MidSceneEvent());
    if (areaFull) {
      _completeArea(area);
    } else if (landmarkDue) {
      _events.add(LandmarkDueEvent(area));
    }
    _gainXp(Leveling.xpForDecor(area, slot));
    notifyListeners();
    return true;
  }

  /// 장식과 랜드마크를 다 세운 구역에 머문다: 별을 모아 길을 놓아야 다음 구역으로 (D-223).
  void _completeArea(int area) {
    _findDiary(area);
    _bump(Stat.areas);
    _emitDecor(
      AreaCompletedEvent(
        area,
        // 앞 회차에 다 꾸미고 길을 놓기 전에 재단장한 구역도 이미 끝낸 구역 (D-351)
        first: area >= areaBest && !_doneBefore(area),
      ),
    );
  }

  // ---------------------------------------------------------------- 대표 정원 (D-224)

  /// 메인 화면 정원 창에 띄울 구역 (null = 지금 꾸미는 구역을 따라간다).
  int? showcaseArea;

  /// 메인 화면이 처음 보여 줄 구역: 고른 대표 정원 (이번 회차에 닿은 곳만), 아니면 지금 구역.
  int get homeArea {
    // 이달 이벤트 정원을 다 꾸미기 전에는 그 정원이 기본 (D-240)
    final a = showcaseArea;
    // 졸업 정원 · 지난 이벤트 정원을 대표로 고르면 그대로 (D-266)
    if (a != null && a > currentArea && showcaseAllowed(a)) return a;
    final ev = eventGardenActive;
    if (ev != null) return ev.view;
    return a != null && a >= 0 && a <= currentArea ? a : currentArea;
  }

  /// 고른 대표 정원 (친구에게 보이는 정원). 이달 이벤트 정원이 먼저 열려 있어도 고른 그대로 (D-414).
  int get showcaseNow {
    final a = showcaseArea;
    return a != null && showcaseAllowed(a) ? a : currentArea;
  }

  /// 대표 정원이 될 수 있는 곳: 이번 회차에 닿은 구역 · 열린 졸업 정원 · 한 번이라도 꾸민 이벤트 정원.
  bool showcaseAllowed(int area) {
    if (area >= 0 && area <= currentArea) return true;
    if (area == FieldGarden.view) return fieldOpen;
    final g = EventGardens.byView(area);
    return g != null &&
        EventGardens.isView(area) &&
        eventPlaced(g.event).isNotEmpty;
  }

  /// 대표 정원 고르기. 지금 구역을 고르면 '따라가기' 로 (다음 구역으로 가면 같이 넘어간다).
  void setShowcase(int area) {
    if (!showcaseAllowed(area)) return;
    showcaseArea = area == currentArea ? null : area;
    _trace('showcase', '$area');
    // 대표 정원 고르기 지표 (D-293): 어떤 종류를 고르는지 (지금 · 지난 구역 · 졸업 · 이벤트)
    final kind = area == currentArea
        ? 'follow'
        : area == FieldGarden.view
        ? 'field'
        : EventGardens.isView(area)
        ? 'event'
        : 'past';
    _events.add(
      TrackEvent('showcase_set', {
        'kind': kind,
        'area': area >= EventGardens.viewBase ? area : area + 1,
        'run': renewCount,
        'level': level,
      }),
    );
    notifyListeners();
  }

  // ---------------------------------------------------------------- 다음 구역 길 (D-223)

  /// 지금 구역 장식 8개를 다 놓았다. 완성은 랜드마크까지 ([areaFull]).
  bool get decorFull => placed.length >= Garden.slotsPerArea;

  /// 랜드마크 없이 이미 완성했던 구역 (D-394 앞의 저장): 다시 막지 않는다.
  int? bareArea;

  /// 지금 구역은 랜드마크까지 세워야 완성인가 (되풀이 구역에는 랜드마크가 없다).
  bool get _landmarkCounts =>
      landmarkLevel(currentArea) > 0 ||
      (Landmarks.idOf(currentArea) != null && bareArea != currentArea);

  /// 장식은 다 놓았고 랜드마크만 남았다.
  bool get landmarkDue =>
      decorFull && _landmarkCounts && landmarkLevel(currentArea) == 0;

  /// 지금 구역 완성: 장식 8개와 랜드마크 (D-394). 길을 놓기 전까지 이 구역에 머문다.
  bool get areaFull => decorFull && !landmarkDue;

  /// 정원 하나를 이루는 수: 장식 8 + 랜드마크. 랜드마크 없이 지나온 구역은 8.
  int areaTotal(int area) =>
      Garden.slotsPerArea +
      (area == currentArea
          ? (_landmarkCounts ? 1 : 0)
          : landmarkLevel(area) > 0
          ? 1
          : 0);

  /// 그중 세운 수.
  int areaBuilt(int area) => area < currentArea
      ? areaTotal(area)
      : placed.length + (landmarkLevel(area) > 0 ? 1 : 0);

  bool _doneBefore(int area) => gardens.any((g) => g.areas == area && g.done);

  /// 다 꾸민 구역 수 (지금 구역을 다 꾸몄으면 포함).
  int get areasDone => currentArea + (areaFull ? 1 : 0);

  /// 이번 회차에 다 꾸민 서로 다른 정원 수 (재단장 조건).
  int get gardensDone => areaFull
      ? Garden.sequence(currentArea).take(currentArea + 1).toSet().length
      : Garden.stepOf(currentArea);

  /// 다음에 갈 정원의 번호. 열린 정원을 다 가꿨으면 null (D-430).
  int? get nextArea {
    final n = Garden.nextArea(currentArea);
    return n == null || _held(Garden.sequence(n)[n]) ? null : n;
  }

  // ---------------------------------------------------------------- 여는 날 (D-433)

  /// 게임을 시작한 때. 예전 저장은 논 날 수와 정원 앨범으로 어림한다.
  late DateTime startedAt;

  /// 시작한 날이 없는 예전 저장: 논 날 수만큼 앞, 앨범의 첫 정원이 더 앞이면 그날.
  DateTime _guessStart() {
    final n = max(0, (stats[Stat.daysPlayed] ?? 1) - 1);
    var t = _clock().subtract(Duration(days: n));
    for (final g in gardens) {
      final p = [for (final x in g.day.split('-')) ?int.tryParse(x)];
      if (p.length != 3) continue;
      final d = DateTime(p[0], p[1], p[2]);
      if (d.isBefore(t)) t = d;
    }
    return t;
  }

  /// 시작한 날부터 지난 날 수 (첫날 0).
  /// 시작한 날은 [_dayKey] 로 읽지 않는다: 시계를 되돌린 것으로 보고 오늘로 당긴다.
  int get ageDays => max(
    0,
    _daysBetween(
      '${startedAt.year}-${startedAt.month}-${startedAt.day}',
      _dayKey(now),
    ),
  );

  int _daysHeld(String id) =>
      max(0, (AreaCalendar.needDays[id] ?? 0) - ageDays);

  /// 열렸지만 나에게는 아직인 정원 (한 번이라도 들어간 정원은 막지 않는다).
  bool _held(String id) => _daysHeld(id) > 0 && !_visitedArea(id);
  bool _visitedArea(String id) =>
      Garden.sequence(areaTop).take(areaTop + 1).contains(id);

  /// 다음에 열릴 정원과 남은 날 (모르면 null). 모든 정원에 들어가 봤거나 지금 갈 수 있으면 null.
  ({AreaDef area, int? days})? get waitingArea {
    for (final a in Garden.areas) {
      if (!Garden.ready(a) || _visitedArea(a.id)) continue;
      final mine = _daysHeld(a.id);
      if (Garden.storyOpen(a)) {
        if (mine == 0) return null;
        return (area: a, days: mine);
      }
      final d = AreaCalendar.dayOf(a.id);
      if (d == null) return (area: a, days: null);
      final left = d
          .difference(DateTime.utc(now.year, now.month, now.day))
          .inDays;
      final days = max(left, mine);
      return (area: a, days: days > 0 ? days : null);
    }
    return null;
  }

  // ---------------------------------------------------------------- 배경 효과 (D-435)

  /// 산 정원 배경 효과 (정원 id) · 꺼 둔 것.
  final Set<String> stageFx = {};
  final Set<String> stageFxOff = {};

  /// 이 정원의 배경 효과를 살 수 있는 곳: 장식과 랜드마크를 다 놓아 본 정원 (재단장해도 그대로).
  bool stageFxOpen(int area) =>
      area >= 0 &&
      area <= currentArea &&
      Garden.areaAt(area).round == 1 &&
      (stageFx.contains(Garden.areaAt(area).id) || landmarkLevel(area) > 0);
  bool ownsStageFx(int area) => stageFx.contains(Garden.areaAt(area).id);
  bool stageFxOn(int area) =>
      ownsStageFx(area) && !stageFxOff.contains(Garden.areaAt(area).id);

  bool buyStageFx(int area) {
    if (!stageFxOpen(area) || ownsStageFx(area)) return false;
    final cost = StageFx.price(area);
    if (stars < cost) return false;
    stars -= cost;
    final id = Garden.areaAt(area).id;
    stageFx.add(id);
    _trace('stageFx', '$id $cost');
    _events.add(TrackEvent('stage_fx', {'area': id, 'run': renewCount}));
    notifyListeners();
    return true;
  }

  void toggleStageFx(int area) {
    if (!ownsStageFx(area)) return;
    final id = Garden.areaAt(area).id;
    if (!stageFxOff.remove(id)) stageFxOff.add(id);
    notifyListeners();
  }

  // ---------------------------------------------------------------- 모두의 꽃 (D-436)

  /// 준 물 (0 ~ [Bloom.waters]). 재단장해도 남는다.
  int bloom = 0;

  /// 마지막 정원을 끝까지 꾸며 봤다: 재단장한 뒤에도 이어서 물을 줄 수 있다.
  bool get bloomOpen {
    final i = areaIndexOf(lastChapter);
    return bloom < Bloom.waters && i != null && landmarkLevel(i) > 0;
  }

  bool get bloomHere =>
      bloomOpen && atRoadEnd && Garden.areaAt(currentArea).id == lastChapter;
  bool get canWater => bloomOpen && stars >= Bloom.price;

  /// 물 한 번. 여섯 번째에는 민트 황금 카드.
  bool waterBloom() {
    if (!canWater) return false;
    stars -= Bloom.price;
    bloom++;
    if (bloom >= Bloom.waters) bloomDay = _dayKey(now);
    _trace('bloom', '$bloom');
    _events.add(TrackEvent('bloom', {'n': bloom, 'run': renewCount}));
    if (bloom == Bloom.cardAt) addCard(Bloom.goldCard, 'card.src.bloom');
    notifyListeners();
    return true;
  }

  /// 꽃이 다 폈고 엔딩을 아직 안 봤다.
  bool get endingDue => bloom >= Bloom.waters && !endingSeen;
  bool get endingSeen => eventStorySeen.contains(bloomScenes.last);

  /// 꽃이 활짝 핀 날 · 엔딩을 본 날에는 상품 · 광고 창을 띄우지 않는다.
  String bloomDay = '';
  bool get bloomToday => bloomDay.isNotEmpty && bloomDay == _dayKey(now);

  /// 엔딩을 끝까지 봤다: 엔딩 카드를 한 번 준다.
  void finishEnding() {
    if (!endingDue) return;
    for (final k in bloomScenes) {
      eventStorySeen.add(k);
    }
    bloomDay = _dayKey(now);
    addCard(Bloom.endCard, 'card.src.ending');
    _events.add(
      TrackEvent('ending', {
        'days': stats[Stat.daysPlayed] ?? 0,
        'run': renewCount,
      }),
    );
    notifyListeners();
  }

  /// 열린 마지막 정원까지 다 꾸몄다: 길 대신 재단장으로 이끈다.
  bool get atRoadEnd => areaFull && nextArea == null;

  /// 길 값: 다음 구역 가장 싼 장식의 [Tuning.pathScale] 배 (별).
  /// 앞 회차에 놓아 본 길은 장식처럼 [Renewal.revisitCost] 배.
  int get pathStars => max(
    1,
    (Garden.decorCost(nextArea ?? currentArea + 1, 0) *
            Tuning.pathScale *
            (revisitArea ? _revisitCost(currentArea + 1) : 1))
        .round(),
  );

  bool get canBuildPath => areaFull && nextArea != null && stars >= pathStars;

  /// 별이 모여 할 수 있게 된 일을 알리는 창을 마지막으로 띄운 때 (D-403). 같은 일로 두 번 띄우지 않는다.
  String goalNoted = '';

  /// 지금 별로 할 수 있는 다음 일 (본 정원): 장식 → 랜드마크 → 갈 길 고르기. 없으면 null.
  /// 정원을 완성하지 않았는데 재단장할 수 있게 되면 그것도 회차에 한 번.
  ({GoalKind kind, String key})? get starGoal {
    // 모두의 꽃은 창으로 권하지 않는다: 칸이 별로 차오르고, 다 차면 점이 켜진다
    if (bloomHere || endingDue && atRoadEnd) return null;
    if (atRoadEnd) {
      // 여기까지라고 한 번, 재단장할 수 있게 되면 한 번 더
      return (
        kind: GoalKind.way,
        key: '$renewCount:$currentArea:e${canRenew ? 1 : 0}',
      );
    }
    if (areaFull) {
      if (!canBuildPath && !canRenew) return null;
      return (
        kind: GoalKind.way,
        key: '$renewCount:$currentArea:w${canRenew ? 1 : 0}',
      );
    }
    if (landmarkDue) {
      return canBuildLandmark(currentArea)
          ? (kind: GoalKind.landmark, key: '$renewCount:$currentArea:l')
          : null;
    }
    // 이벤트 정원을 꾸미는 동안은 본 정원 장식을 창으로 권하지 않는다 (D-472): 더 싼 본 정원 장식에 별을 다 써
    // 이벤트 장식 값이 안 모이던 것
    if (eventGardenActive != null) return null;
    final d = decorReady;
    return d != null && d.area == currentArea
        ? (
            kind: GoalKind.decor,
            key: '$renewCount:$currentArea:${placed.length}',
          )
        : null;
  }

  bool buildPath() {
    if (!canBuildPath) return false;
    final from = currentArea, to = nextArea!;
    stars -= pathStars;
    final first = from >= areaBest || to > areaBest;
    currentArea = to;
    areaBest = areaTop;
    Garden.visited = Garden.sequence(areaTop).take(areaTop + 1).toList();
    placed = {};
    bareArea = null;
    _openMilestone('area:$currentArea');
    _trace('path', '$from');
    _events.add(PathBuiltEvent(currentArea, first: first));
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- 장식 디자인

  int styleOf(int area, int slot) => area == FieldGarden.view
      ? (slot < field.length ? field[slot].style : 0)
      : decorStyle['$area:$slot'] ?? 0;

  bool ownsStyle(int area, int slot, int style) => style == 0
      ? isPlaced(area, slot)
      : ownedStyles.contains('$area:$slot:$style');

  /// 디자인 바꾸기: 이미 산 것은 무료, 아니면 고급은 코인 · 특별은 다이아로 사서 바로 놓는다.
  StyleResult setStyle(int area, int slot, int style) {
    if (!isPlaced(area, slot) || style < 0 || style >= Garden.styles) {
      return StyleResult.notPlaced;
    }
    if (!ownsStyle(area, slot, style)) {
      if (Garden.isSeasonStyle(style)) {
        // 시즌 디자인은 그 시즌에만 판다
        if (style != seasonStyleNow) return StyleResult.notPlaced;
        if (!_spendGems(Garden.seasonGems, 'season_decor'))
          return StyleResult.noGems;
      } else if (style == 1) {
        final c = styleCost(area, slot);
        if (coins < c) return StyleResult.noCoins;
        coins -= c;
      } else {
        if (!_spendGems(styleGemsAt(area), 'style')) return StyleResult.noGems;
      }
      ownedStyles.add('$area:$slot:$style');
      _bump(Stat.stylesBought);
      // 디자인 구매 (D-245): 코인 고급 디자인은 다이아 소비 기록에 안 잡혀서 따로
      _events.add(
        TrackEvent('style_buy', {
          'area': area > EventGardens.viewBase ? area : area + 1,
          'style': style,
          'past': area < currentArea ? 1 : 0,
        }),
      );
      if (Garden.isSeasonStyle(style) && seasonSetComplete(area, style)) {
        _events.add(SeasonSetEvent(area, style));
      }
    }
    if (style == 0) {
      decorStyle.remove('$area:$slot');
    } else {
      decorStyle['$area:$slot'] = style;
    }
    notifyListeners();
    return StyleResult.ok;
  }

  int get seasonStyleNow => Garden.seasonStyleNow;

  /// 이 구역 시즌 세트를 다 가졌는지 ([slots] = 그림이 있는 자리들).
  bool ownsSeasonSet(int area, Iterable<int> slots) =>
      slots.every((i) => ownedStyles.contains('$area:$i:$seasonStyleNow'));

  /// 남은 것을 모두 사는 값 (D-450): 세트 값과 낱개 합 가운데 싼 쪽 (몇 개 산 뒤 세트가 더 비싸지 않게).
  int seasonSetPrice(int area, Iterable<int> slots) => min(
    Garden.seasonSetGems,
    Garden.seasonGems *
        slots
            .where((i) => !ownedStyles.contains('$area:$i:$seasonStyleNow'))
            .length,
  );

  /// 도감에서 제철 장식 하나 사기 (D-450): 아직 안 놓은 자리는 놓은 뒤 무료로 고른다.
  StyleResult buySeasonPiece(int area, int slot) {
    final s = seasonStyleNow;
    if (ownsStyle(area, slot, s)) return StyleResult.ok;
    if (isPlaced(area, slot)) return setStyle(area, slot, s);
    if (!_spendGems(Garden.seasonGems, 'season_decor')) {
      return StyleResult.noGems;
    }
    ownedStyles.add('$area:$slot:$s');
    _bump(Stat.stylesBought);
    if (seasonSetComplete(area, s)) _events.add(SeasonSetEvent(area, s));
    notifyListeners();
    return StyleResult.ok;
  }

  /// 구역 시즌 세트 (8종 한 번에, 할인). 놓은 장식에는 바로 입히고, 아직 안 놓은 자리는 놓은 뒤 무료로 고른다.
  StyleResult buySeasonSet(int area, Iterable<int> slots) {
    final s = seasonStyleNow;
    if (ownsSeasonSet(area, slots)) return StyleResult.ok;
    if (!_spendGems(seasonSetPrice(area, slots), 'season_set'))
      return StyleResult.noGems;
    for (final i in slots) {
      ownedStyles.add('$area:$i:$s');
      if (isPlaced(area, i)) decorStyle['$area:$i'] = s;
    }
    _bump(Stat.stylesBought);
    _trace('seasonSet', '$area,$s');
    _events.add(SeasonSetEvent(area, s));
    notifyListeners();
    return StyleResult.ok;
  }

  // ---------------------------------------------------------------- 이야기 (D-119)

  /// 일기 페이지 = 구역 (처음 가는 구역 하나에 한 장, D-128: 구역 id 로 찾는다).
  static const List<String> diaryAreas = [
    'yard',
    'pond',
    'greenhouse',
    'starry_hill',
    'seaside',
    'snow_village',
    'orchard',
    'mushroom_forest',
    'cloud_garden',
    'bamboo_garden',
    'candy_village',
    'hot_spring',
  ];

  /// 1부 마지막 장 (눈꽃 마을).
  static const int part1Last = 5;

  /// 7장(과수원) 일기: 빈 씨앗 지도를 받는다.
  static const int mapPage = 6;

  /// 지금 열린 일기 페이지 수 (원격으로 아직 열지 않은 이야기 구역의 장은 빼고).
  static int get diaryPages => diaryAreas
      .where(
        (id) =>
            !Garden.storyAreas.contains(id) ||
            Garden.storyOpen(Garden.byId(id)),
      )
      .length;

  /// 일기장에 보여 줄 페이지 수 (이미 찾은 장은 원격으로 닫혀도 보인다).
  int get diaryPageCount =>
      max(diaryPages, diaryFound.isEmpty ? 0 : diaryFound.reduce(max) + 1);

  /// [area] 번째 구역의 일기 페이지 (순환 회차 · 일기가 없는 구역이면 null).
  static int? diaryPageOf(int area) {
    final a = Garden.areaAt(area);
    if (a.round != 1) return null;
    final i = diaryAreas.indexOf(a.id);
    return i < 0 ? null : i;
  }

  /// 페이지 선물 (D-120): 에너지 30, 1부 마지막 장은 다이아 30, 7장(빈 지도)은 다이아 10. 다이아로 주면 시뮬에서 D30 무료 다이아가
  /// +43%(10/50) · +25%(5/30) 늘어 첫 결제 동기를 깎았다 → 이야기 선물은 에너지로.
  static Reward diaryReward(int page) => page == part1Last
      ? const Reward(gems: 30, energy: 30)
      : page == mapPage
      ? const Reward(gems: 10, energy: 30)
      : const Reward(energy: 30);

  /// 씨앗 지도를 받았는가 (7장). 조각은 8 ~ 12장 일기마다 하나 (D-280, 최대 5).
  bool get hasSeedMap => diaryFound.contains(mapPage);
  int get seedMapPieces => min(5, diaryFound.where((p) => p > mapPage).length);

  void _findDiary(int area) {
    final page = diaryPageOf(area);
    if (page == null || !diaryFound.add(page)) return;
    _applyReward(diaryReward(page));
    _trace('diary', '$page');
    _events.add(DiaryEvent(page));
    // 1부 마지막 장: 정원사 캐모마일의 예고 편지 (7구역 과수원 업데이트로 이어진다)
    if (page == part1Last) {
      addMail(
        Mail(
          id: 'story-teaser',
          kind: MailKind.notice,
          from: 'gardener',
          titleKey: 'story.teaserTitle',
          bodyKey: 'story.teaser',
          reward: const Reward(energy: 50),
          at: now,
        ),
      );
    }
  }

  // ---- 친구 이야기 (D-122 → D-352): 네 토막이 친구 레벨을 따라 열리고, 끝까지 보면 에너지 40.
  /// 토막이 열리는 친구 레벨: 시작 · 중간 둘 · 완성. (예전에는 부탁하다 우연히 시작해 부탁 3번이면 끝났다)
  static const List<int> episodeLevels = [2, 10, 20, 35];

  /// 두 번째 이야기 (D-365): 첫 이야기를 끝낸 친구에게 이어서 열린다. 틀 · 간격 · 선물은 첫 이야기와 같다.
  static const List<int> episodeLevels2 = [45, 50, 55, 60];
  static const int episodeMinOrders = 20;

  /// 토막 사이 간격: 여러 친구를 한꺼번에 올려도 이야기가 줄줄이 뜨지 않게.
  static const Duration episodeGap = Duration(hours: 1);
  static const Reward episodeReward = Reward(energy: 40);

  /// 이 친구 이야기를 몇 토막 봤는지 (0 ~ 4).
  int episodePartsOf(String friendId) => episodesDone.contains(friendId)
      ? episodeLevels.length
      : friendId == episodeFriend
      ? episodeStep + 1
      : episodeParts[friendId] ?? 0;

  /// 다음 토막이 열리는 친구 레벨. 첫 이야기 다음은 두 번째 이야기 (다 봤거나 예전 방식으로 진행 중이면 null).
  int? nextEpisodeLevel(String friendId) {
    if (friendId == episodeFriend) return null;
    final n = episodePartsOf(friendId);
    if (n < episodeLevels.length) return episodeLevels[n];
    final m = episodeParts2[friendId] ?? 0;
    return m < episodeLevels2.length ? episodeLevels2[m] : null;
  }

  bool _episodeReady(String friendId) {
    final at = nextEpisodeLevel(friendId);
    return at != null && friendLevel(friendId) >= at && !tripAway(friendId);
  }

  void _finishEpisode(String friendId) {
    episodesDone.add(friendId);
    episodeParts.remove(friendId);
    _applyReward(episodeReward);
    _trace('episode', '$friendId,done');
    _events.add(EpisodeEvent(friendId, episodeLevels.length - 1, done: true));
  }

  @visibleForTesting
  void debugEpisode(String friendId) => _episodeAfterOrder(friendId);

  /// 부탁을 전한 뒤 (deliver 에서): 레벨이 찬 다음 토막을 하나 보여 준다. 방금 부탁한 친구가 먼저.
  void _episodeAfterOrder(String friendId) {
    if (episodeFriend == friendId) {
      episodeStep++;
      if (episodeStep >= 3) {
        episodeFriend = null;
        episodeStep = 0;
        _finishEpisode(friendId);
      } else {
        _events.add(EpisodeEvent(friendId, episodeStep));
      }
      lastEpisodeAt = lastTaleAt = now;
      return;
    }
    if (stat(Stat.orders) < episodeMinOrders ||
        !_gapPassed(lastEpisodeAt, episodeGap)) {
      return;
    }
    final f = [
      friendId,
      for (final d in Friends.all)
        if (friends.contains(d.id)) d.id,
    ].where(_episodeReady).firstOrNull;
    if (f == null) return;
    lastEpisodeAt = lastTaleAt = now;
    final part = episodePartsOf(f);
    if (part == episodeLevels.length) return _secondEpisode(f);
    if (part == episodeLevels.length - 1) return _finishEpisode(f);
    episodeParts[f] = part + 1;
    if (part == 0) _trace('episode', '$f,start');
    _events.add(EpisodeEvent(f, part));
  }

  /// 두 번째 이야기의 다음 토막 (D-365). 마지막 토막이면 첫 이야기와 같은 선물.
  void _secondEpisode(String friendId) {
    final part = episodeParts2[friendId] ?? 0;
    final done = part == episodeLevels2.length - 1;
    episodeParts2[friendId] = part + 1;
    if (done) _applyReward(episodeReward);
    if (part == 0 || done) {
      _trace('episode', '$friendId,${done ? 'done2' : 'start2'}');
    }
    _events.add(EpisodeEvent(friendId, part, done: done, second: true));
  }

  /// 다시 찾은 정원 (D-365): 재단장한 뒤 같은 정원을 처음 다시 완성하면, 지난번과 달라진 작은 것 하나를
  /// 짧은 장면으로 보여 준다. 이미 봤거나 장면이 없는 정원이면 null. 본 기록은 [eventStorySeen] 에.
  String? revisitDue(int area) {
    final a = Garden.areaAt(area);
    final key = 're:${a.id}';
    return a.round != 1 ||
            !diaryAreas.contains(a.id) ||
            eventStorySeen.contains(key)
        ? null
        : key;
  }

  /// 사연 편지 세 통: 편지 이름 → (친구 레벨, 에너지). D-352: 레벨 3 · 5 · 10 → 5 · 15 · 30.
  /// 이름은 처음 정한 레벨 그대로다 (글 `story.<친구>.<이름>` · 쪽지 id · 저장이 이 이름을 쓴다).
  static const Map<int, (int, int)> letters = {
    3: (5, 15),
    5: (15, 20),
    10: (30, 30),
  };

  /// 이미 보냈거나 기다리는 편지 'friend:이름' (두 번 오지 않게).
  final Set<String> lettersSent = {};

  /// 사연 편지 간격 (D-125): 여러 친구를 한꺼번에 올려도 편지가 몰려 오지 않게, 4시간에 한 통.
  static const Duration letterGap = Duration(hours: 4);
  final List<String> pendingLetters = []; // 'friend:이름'
  DateTime? lastLetterAt;

  void _friendLetter(String id, int lv) {
    for (final e in letters.entries) {
      if (lv < e.value.$1 || !lettersSent.add('$id:${e.key}')) continue;
      if (pendingLetters.isNotEmpty || !_gapPassed(lastLetterAt, letterGap)) {
        pendingLetters.add('$id:${e.key}');
      } else {
        _sendLetter(id, e.key);
      }
    }
  }

  /// 간격이 지났는지. 기기 시계를 되돌려 마지막 편지가 '미래'면 지난 것으로 본다 (편지가 멈추지 않게).
  bool _gapPassed(DateTime? last, Duration gap) {
    if (last == null) return true;
    final d = now.difference(last);
    return d.isNegative || d >= gap;
  }

  void _sendLetter(String id, int lv) {
    final g = letters[lv]!.$2;
    lastLetterAt = now;
    addMail(
      Mail(
        id: 'story-$id-$lv',
        kind: MailKind.notice,
        from: id,
        titleKey: 'story.letterTitle',
        bodyKey: 'story.$id.$lv',
        reward: Reward(energy: g),
        at: now,
      ),
    );
    _trace('letter', '$id,$lv');
  }

  /// 7 ~ 12장 초대장 (D-128): 원격으로 초대(또는 열기)를 켜면, 앞 장을 읽은 사람에게 장마다 한 번. 캐모마일이 보낸다.
  static bool _inviting(int chapter) => switch (chapter) {
    7 => Tuning.orchardInvite || Tuning.orchardOpen,
    8 => Tuning.forestInvite || Tuning.forestOpen,
    9 => Tuning.cloudInvite || Tuning.cloudOpen,
    10 => Tuning.bambooInvite || Tuning.bambooOpen,
    11 => Tuning.candyInvite || Tuning.candyOpen,
    12 => Tuning.springInvite || Tuning.springOpen,
    _ => false,
  };

  void _maybeInvites() {
    for (var ch = part1Last + 2; ch <= diaryAreas.length; ch++) {
      if (!_inviting(ch)) continue;
      if (!diaryFound.contains(ch - 2)) continue;
      // 시작한 날이 모자라 한참 뒤에 열리는 정원은 보름 앞에 (D-433)
      if (_daysHeld(diaryAreas[ch - 1]) > 14) continue;
      if (!eventStorySeen.add('invite:$ch')) continue;
      addMail(
        Mail(
          id: 'story-invite$ch',
          kind: MailKind.notice,
          from: 'gardener',
          titleKey: 'story.invite${ch}Title',
          bodyKey: 'story.invite$ch',
          reward: const Reward(energy: 30),
          at: now,
        ),
      );
      _trace('invite', '$ch');
    }
  }

  /// 이야기 구역에 처음 들어와서 보는 장면 (구역 id → 본 표시 키): 2~6장 첫 만남 (D-283) · 7장 재회 · 8장 첫 만남 (D-280).
  /// 1장(앞마당)은 튜토리얼 끝의 첫 만남(showStoryIntro)이 맡는다.
  static const Map<String, String> chapterScenes = {
    'pond': 'meet:2',
    'greenhouse': 'meet:3',
    'starry_hill': 'meet:4',
    'seaside': 'meet:5',
    'snow_village': 'meet:6',
    'orchard': 'reunion:7',
    'mushroom_forest': 'meet:8',
    'cloud_garden': 'meet:9',
    'bamboo_garden': 'meet:10',
    'candy_village': 'meet:11',
    'hot_spring': 'meet:12',
  };

  /// 지금 구역에서 아직 안 본 장면 키 (없으면 null).
  String? get pendingScene {
    final a = Garden.areaAt(currentArea);
    final k = chapterScenes[a.id];
    if (k == null || a.round != 1 || eventStorySeen.contains(k)) return null;
    return k;
  }

  /// 이야기 구역에 처음 들어왔고 그 장면을 아직 안 봤는가.
  bool get needsReunion => pendingScene != null;

  /// 첫 이야기 장면을 봤다 (메뉴의 '일기'가 바로 생기게 알린다).
  void markIntroSeen() {
    if (storyIntroSeen) return;
    storyIntroSeen = true;
    notifyListeners();
  }

  /// 이야기 장면의 키 (알림 · 안내를 봤다는 표시가 아닌 것).
  static final RegExp _taleKey = RegExp(
    r'^(meet|reunion|mid|end|re|ending):|^\w+:(0|1a|1|2)$|^scrap$',
  );

  void markEventStorySeen(String key) {
    if (!eventStorySeen.add(key)) return;
    if (_taleKey.hasMatch(key)) lastTaleAt = now;
    notifyListeners();
  }

  /// 오늘 날짜 키 (하루 한 번 상품의 정해진 카드 등).
  String get dayKey => _dayKey(now);

  /// 이달 이벤트 큰 알림을 봤다 (그달 한 번, D-240).
  void markEventNotice(String id) {
    if (eventStorySeen.add('$id:notice')) notifyListeners();
  }

  /// 이벤트 창을 한 번이라도 열어 봤는지 (D-464). 이야기만 보고 정원으로 간 사람은 아직 모른다.
  bool eventSheetSeen(String id) => eventStorySeen.contains('$id:sheet');
  void markEventSheet(String id) {
    if (eventStorySeen.add('$id:sheet')) notifyListeners();
  }

  // ---- 큰 알림 창 (D-243): 그달 첫 알림 말고는 하루에 하나만

  /// 마지막으로 큰 알림을 띄운 날.
  String bigNoticeDay = '';
  bool get bigNoticeFree => bigNoticeDay != dayKey;
  void markBigNotice(String key) {
    bigNoticeDay = dayKey;
    if (key.isNotEmpty) eventStorySeen.add(key);
    _trace('bigNotice', key);
    notifyListeners();
  }

  /// 새해 인사 선물 (D-466): 2027년 1월 1일 ~ 7일, 한 번.
  static const String newYearKey = 'newyear:2027';
  static const Reward newYearGift = Reward(gems: 20, energy: 100);
  bool get newYearDue =>
      now.year == 2027 &&
      now.month == 1 &&
      now.day <= 7 &&
      !eventStorySeen.contains(newYearKey);

  /// 받기를 눌러야 준다. 창이 떠 있을 때 앱이 꺼지면 다음에 다시 보인다.
  bool claimNewYear() {
    if (!newYearDue) return false;
    _applyReward(newYearGift);
    markBigNotice(newYearKey);
    return true;
  }

  /// 친구 여행 소개 (D-298 · D-345): 정말 보낼 수 있게 됐을 때 한 번.
  /// 예전에 '첫 재단장을 하면 열려요' 창만 본 유저에게는 열렸다고 다시 알린다.
  static const String tripNotice = 'trip:notice', tripOpened = 'trip:open';
  bool get tripNoticeDue =>
      tripsOpen &&
      !eventStorySeen.contains(tripOpened) &&
      (renewCount < Trips.openRenewCount ||
          !eventStorySeen.contains(tripNotice));
  void markTripNotice() {
    eventStorySeen.add(tripNotice);
    markBigNotice(tripOpened);
  }

  /// 이달 이벤트 끝나기 하루 전 알림 (그달 마지막 날, 한 번).
  bool get eventLastDayDue {
    final def = currentEvent;
    if (def == null || level < 3) return false;
    if (!eventStorySeen.contains('${def.id}:notice')) return false;
    if (eventStorySeen.contains('${def.id}:last')) return false;
    return eventEnds.difference(now) <= const Duration(days: 1);
  }

  /// 이달 패스 알림 (D-244): 장기 이벤트라 기간 안에 3번까지. 패스가 없고 이벤트를 4칸 넘게 올렸을 때,
  /// 앞 알림에서 6칸 더 오른 뒤에 (하루 한 칸이라 6일 넘게 떨어진다). 끝나는 날은 종료 알림이 대신한다.
  static const int passPromoStep = 4, passPromoGap = 6, passPromoMax = 3;
  int passPromoCount = 0, passPromoLastStep = 0;
  String passPromoEvent = '';
  bool get eventPassPromoDue {
    final def = currentEvent;
    if (def == null || level < 3) return false;
    if (eventPasses.contains(def.id)) return false;
    if (!eventStorySeen.contains('${def.id}:notice')) return false;
    if (eventEnds.difference(now) <= const Duration(days: 1)) return false;
    final n = passPromoEvent == def.id ? passPromoCount : 0;
    if (n >= passPromoMax) return false;
    if (eventStep < passPromoStep) return false;
    return n == 0 || eventStep >= passPromoLastStep + passPromoGap;
  }

  void markEventPassPromo() {
    final def = currentEvent;
    if (def == null) return;
    if (passPromoEvent != def.id) {
      passPromoEvent = def.id;
      passPromoCount = 0;
    }
    passPromoCount++;
    passPromoLastStep = eventStep;
    markBigNotice('${def.id}:passPromo$passPromoCount');
  }

  /// 기간 한정 묶음 마감 알림 (D-244): 새싹 정원 패키지는 끝나기 하루 전, 단계 묶음(24시간)은 4시간 전에 한 번.
  /// 하루 한 번 큰 알림 규칙과 따로 (놓치면 다시 살 수 없으니).
  /// 몇 분 안 남았으면 알리지 않는다 (D-404: 앱을 켜자 '20초 남음' 창이 떴다).
  static const Duration starterEndingAt = Duration(days: 1),
      milestoneEndingAt = Duration(hours: 4),
      offerEndingMin = Duration(minutes: 10);
  String? get offerEndingDue {
    if (starterOfferActive &&
        starterOfferLeft <= starterEndingAt &&
        starterOfferLeft >= offerEndingMin &&
        !eventStorySeen.contains('starter:last')) {
      return 'starter:last';
    }
    final k = milestoneKey;
    if (k != null &&
        milestoneActive &&
        milestoneLeft <= milestoneEndingAt &&
        milestoneLeft >= offerEndingMin &&
        !eventStorySeen.contains('ms:last:$k')) {
      return 'ms:last:$k';
    }
    return null;
  }

  /// 정원 패스 알림: Lv8 부터, 패스가 없을 때, 14일 간격으로 3번까지.
  int gardenPassPromos = 0;
  DateTime? gardenPassPromoAt;
  static const int gardenPassPromoLevel = 8, gardenPassPromoMax = 3;
  bool get gardenPassPromoDue {
    if (passActive || level < gardenPassPromoLevel) return false;
    if (gardenPassPromos >= gardenPassPromoMax) return false;
    final at = gardenPassPromoAt;
    return at == null || now.difference(at) >= const Duration(days: 14);
  }

  void markGardenPassPromo() {
    gardenPassPromos++;
    gardenPassPromoAt = now;
    markBigNotice('');
  }

  /// 졸업 정원이 열렸고 소개 이야기를 아직 안 봤는가 (D-267: 첫 재단장 뒤 · 이미 재단장한 유저는 다음 실행).
  bool get needsFieldIntro =>
      fieldOpen && !eventStorySeen.contains('field:intro');

  void markFieldIntroSeen() {
    if (eventStorySeen.add('field:intro')) {
      _trace('field', 'intro');
      notifyListeners();
    }
  }

  void markReunionSeen([String key = 'reunion:7']) {
    if (eventStorySeen.add(key)) {
      _trace('scene', key);
      notifyListeners();
    }
  }

  /// 틱마다: 기다리는 편지가 있고 간격이 지났으면 한 통.
  void _deliverPendingLetter() {
    if (pendingLetters.isEmpty) return;
    if (!_gapPassed(lastLetterAt, letterGap)) return;
    final p = pendingLetters.removeAt(0).split(':');
    _sendLetter(p[0], int.parse(p[1]));
  }

  // ---------------------------------------------------------------- 월간 이벤트 (D-112)

  /// 지금 열린 이벤트 (없으면 null). 달이 바뀌었으면 진행을 새로 시작한다.
  EventDef? get currentEvent {
    final dbg = EventPass.debugEvent;
    final def = dbg ?? EventPass.at(now.year, now.month);
    final open = def != null && (dbg != null || EventPass.ready(def));
    // 지난 이벤트 정산: 다른 이벤트가 열렸거나, 그 이벤트 달이 지났을 때만
    final was = eventId == null ? null : EventPass.byId(eventId!);
    final ended =
        was == null ||
        DateTime(was.year, was.month + 1).isBefore(now) ||
        DateTime(was.year, was.month + 1) == now;
    if (eventId != null && ((open && eventId != def.id) || (!open && ended))) {
      _settleEvent();
    }
    if (!open || !seasonOpen) return null;
    if (eventId != def.id) {
      eventId = def.id;
      eventStep = 0;
      eventDay = '';
      eventClaimedFree.clear();
      eventClaimedPrem.clear();
    }
    return def;
  }

  /// 시즌 이벤트가 보이는지 (D-244): 두 번째 구역에 들어선 적이 있을 때부터.
  /// 첫 구역의 새 유저는 기본 진도와 섞이지 않게, 두 번째 구역에 들어서는 순간 그달 이벤트가 열린다.
  bool get seasonOpen => areaTop >= 1;

  /// 이벤트가 끝나는 때 (다음 달 1일 0시).
  DateTime get eventEnds => DateTime(now.year, now.month + 1);

  /// 결제한 적이 있는지 (지표 구분용, D-118).
  bool get isPayer =>
      starterBought ||
      boughtPacks.isNotEmpty ||
      eventPasses.isNotEmpty ||
      revokedOrders.isNotEmpty ||
      purchaseCount > 0;

  /// 결제 묶음 · 패스까지 센 결제 횟수 (지표용).
  int purchaseCount = 0;

  bool get hasEventPass => eventId != null && eventPasses.contains(eventId);

  int questCount(QuestKind k) {
    if (k == QuestKind.ad && (adFree || passActive)) {
      return EventPass.target[k]!;
    }
    if (questDay != _dayKey(now)) return 0;
    return min(questCounts[k] ?? 0, EventPass.target[k]!);
  }

  bool questDone(QuestKind k) => questCount(k) >= EventPass.target[k]!;
  int get questsDone => QuestKind.values.where(questDone).length;

  /// 오늘 이미 한 칸 올랐는지.
  bool get eventSteppedToday => eventDay == _dayKey(now);

  @visibleForTesting
  void debugQuest(QuestKind k) => _quest(k);

  /// 마지막으로 센 방문 (들르기 퀘스트).
  DateTime? lastVisitAt;

  /// 앱을 열거나 다시 돌아올 때 (main 이 부른다). 앞 방문과 2시간 이상 떨어졌거나 날이 바뀌었으면 한 번.
  void noteVisit() {
    final last = lastVisitAt;
    if (last != null &&
        _dayKey(last) == _dayKey(now) &&
        now.difference(last) < EventPass.visitGap) {
      return;
    }
    lastVisitAt = now;
    _quest(QuestKind.visit);
    notifyListeners();
  }

  void _quest(QuestKind k) {
    if (currentEvent == null) return;
    final today = _dayKey(now);
    if (questDay != today) {
      questDay = today;
      questCounts.clear();
    }
    questCounts[k] = (questCounts[k] ?? 0) + 1;
    if (questCounts[k] == EventPass.target[k]) {
      _events.add(
        TrackEvent('event_quest', {'kind': k.name, 'step': eventStep}),
      );
    }
    _checkEventStep();
  }

  void _checkEventStep() {
    if (currentEvent == null || eventSteppedToday) return;
    if (eventStep >= EventPass.steps) return;
    if (questsDone < EventPass.questsNeeded) return;
    eventStep++;
    eventDay = _dayKey(now);
    _events.add(EventStepEvent(eventStep));
  }

  /// 받을 수 있는 칸 보상 수 (빨간 점).
  int get eventClaimable {
    if (currentEvent == null) return 0;
    var n = 0;
    for (var i = 0; i < eventStep; i++) {
      if (!eventClaimedFree.contains(i)) n++;
      if (hasEventPass && !eventClaimedPrem.contains(i)) n++;
    }
    return n;
  }

  /// 보상 양 (그때 진행도 기준): 코인 = 시간당 수입 n시간, 별 = 다음 장식 값의 n%.
  int rewardAmount(StepReward r) => switch (r.kind) {
    RewardKind.coins => max(
      500 * inflation * Tuning.coinScale,
      rewardIncomePerSec * 3600 * r.amount,
    ).round(),
    RewardKind.stars => max(5, (_eventStarUnit * r.amount / 100).round()),
    _ => r.amount,
  };

  /// 칸 보상 별의 기준 (D-475): 본 정원 다음 장식 값과 이벤트 장식 값 중 큰 쪽. 재단장 직후에는 본 정원 장식이 싸서
  /// 별이 몇 개뿐이었다.
  int get _eventStarUnit {
    final id = eventId;
    return id == null
        ? _nextDecorStars
        : max(
            _nextDecorStars,
            EventGardens.costAt(EventGardens.baseOf(_eventDayStars)),
          );
  }

  int get _nextDecorStars {
    final area = min(currentArea, DecorSets.areas - 1);
    var best = 0;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      if (placed.contains(i)) continue;
      final c = Garden.decorCost(area, i);
      if (best == 0 || c < best) best = c;
    }
    return best == 0 ? Garden.decorCost(area, Garden.slotsPerArea - 1) : best;
  }

  /// 칸 보상 받기. 받았으면 그 보상.
  StepReward? claimEventStep(int i, {required bool premium}) {
    final def = currentEvent;
    if (def == null || i < 0 || i >= eventStep) return null;
    if (premium && !hasEventPass) return null;
    final claimed = premium ? eventClaimedPrem : eventClaimedFree;
    if (!claimed.add(i)) return null;
    final r = (premium ? EventPass.premium : EventPass.free)[i];
    final n = rewardAmount(r);
    switch (r.kind) {
      case RewardKind.energy:
        energy += n;
      case RewardKind.coins:
        _earn(n.toDouble(), live: false);
      case RewardKind.stars:
        stars += n;
      case RewardKind.gems:
        gems += n;
      case RewardKind.boostCoins ||
          RewardKind.boostEnergy ||
          RewardKind.boostLucky ||
          RewardKind.badge ||
          RewardKind.finale:
        _grantEventItem(def, r, n, premium);
    }
    if (premium) _grantPassCard(def, i + 1);
    _trace('eventClaim', '${def.id} $i ${premium ? 'P' : 'F'}');
    notifyListeners();
    return r;
  }

  /// 이벤트가 끝났다: 받지 않은 칸 보상을 모두 챙겨 준다 (D-140).
  /// 재화는 쪽지 한 통으로, 부스트 · 배지 · 의상 · 기념품은 바로.
  void _settleEvent() {
    final id = eventId ?? '';
    final old = EventPass.byId(id);
    final pass = eventPasses.contains(id);
    if (pass) passSteps[id] = min(eventStep, EventPass.premium.length);
    var coins = 0, energyN = 0, starsN = 0, gemsN = 0;
    if (old != null) {
      for (final premium in [false, true]) {
        if (premium && !pass) continue;
        final claimed = premium ? eventClaimedPrem : eventClaimedFree;
        final list = premium ? EventPass.premium : EventPass.free;
        for (var i = 0; i < eventStep && i < list.length; i++) {
          if (!claimed.add(i)) continue;
          final r = list[i];
          final n = rewardAmount(r);
          switch (r.kind) {
            case RewardKind.energy:
              energyN += n;
            case RewardKind.coins:
              coins += n;
            case RewardKind.stars:
              starsN += n;
            case RewardKind.gems:
              gemsN += n;
            case RewardKind.boostCoins ||
                RewardKind.boostEnergy ||
                RewardKind.boostLucky ||
                RewardKind.badge ||
                RewardKind.finale:
              _grantEventItem(old, r, n, premium);
          }
          if (premium) _grantPassCard(old, i + 1);
        }
      }
    }
    final reward = Reward(
      coins: coins,
      energy: energyN,
      stars: starsN,
      gems: gemsN,
    );
    if (!reward.isEmpty) {
      addMail(
        Mail(
          id: 'event-left-$id',
          kind: MailKind.notice,
          from: 'team',
          titleKey: 'mail.eventLeft',
          reward: reward,
          at: now,
        ),
        // 화면을 그리는 중(이 getter)에 불릴 수 있어 여기서는 알리지 않는다 (틱이 알린다)
        notify: false,
      );
    }
    _trace('eventSettle', '$id ${reward.toJson()}');
    eventId = null;
    eventStep = 0;
    eventDay = '';
    eventClaimedFree.clear();
    eventClaimedPrem.clear();
  }

  /// 재화가 아닌 칸 보상 (부스트 · 배지 · 마지막 보상).
  void _grantEventItem(EventDef def, StepReward r, int n, bool premium) {
    switch (r.kind) {
      case RewardKind.boostCoins:
        boostTokens[BoostKind.coins] = (boostTokens[BoostKind.coins] ?? 0) + n;
      case RewardKind.boostEnergy:
        boostTokens[BoostKind.energy] =
            (boostTokens[BoostKind.energy] ?? 0) + n;
      case RewardKind.boostLucky:
        boostTokens[BoostKind.lucky] = (boostTokens[BoostKind.lucky] ?? 0) + n;
      case RewardKind.badge:
        badges.add(def.id);
      case RewardKind.finale:
        if (premium) {
          ownedOutfits.add('${def.friend}:${def.outfit}');
        } else if (def.souvenir != null) {
          souvenirs.add(def.souvenir!);
        } else if (def.effect != null) {
          effects.add(def.effect!);
        }
      case RewardKind.energy ||
          RewardKind.coins ||
          RewardKind.stars ||
          RewardKind.gems:
        break;
    }
  }

  /// 결제 완료 → 이달 패스. 이벤트가 이미 끝났으면 같은 값의 다이아로.
  /// 정원 패스 30일 할인을 받을 수 있는 이벤트 (D-402): 정원 패스 없이 이벤트 패스를 제값에 산 달.
  /// 한 번 쓰면 지운다: 할인은 이벤트 패스 하나에 한 번뿐이고, 정기 결제 값은 늘 그대로다.
  String? passDealEvent;
  bool get passMonthOffer =>
      passDealEvent != null &&
      !passActive &&
      passDealEvent == currentEvent?.id &&
      hasEventPass;

  /// 이벤트가 끝날 때까지 (두 할인 모두 그때 끝난다).
  Duration get passDealLeft => eventEnds.difference(now);

  /// 할인 끝 알림: 정원 패스 할인을 안 쓴 채 사흘 안에 끝나면 한 번.
  bool get passMonthEndingDue =>
      passMonthOffer &&
      passDealLeft <= const Duration(days: 3) &&
      !eventStorySeen.contains('$passDealEvent:gpassLast');

  /// 정원 패스를 쓰는 동안 이벤트 패스를 깎아 준다 (아직 안 샀을 때).
  bool get eventPassDuoOffer =>
      currentEvent != null && !hasEventPass && passActive;

  /// 지금까지 산 정원 패스 30일 (환불 때 그만큼만 거두려고).
  int passMonths = 0;

  /// 결제 완료 → 정원 패스 30일. 그사이 할인이 끝났어도 준다 (돈은 이미 받았다).
  void grantPassMonth() {
    purchaseCount++;
    passMonths++;
    lastPurchaseGems = 0;
    passDealEvent = null;
    passNoticeSeen = 0;
    final u = passUntil;
    passUntil = (u != null && u.isAfter(now) ? u : now).add(
      Offers.passMonthTime,
    );
    _trace('passMonth', '${Offers.krw[Offers.passMonth]}');
    notifyListeners();
  }

  /// 할인한 패스를 줄 수 없을 때(이미 있거나 이벤트가 끝남) 대신 주는 다이아: 낸 값만큼.
  static const int duoGemsInstead = 210;

  /// 환불: 준 날수만큼만 줄인다.
  void _takePass(Duration d) {
    final u = passUntil?.subtract(d);
    passUntil = u != null && u.isAfter(now) ? u : null;
  }

  /// 패스 칸 [step](0 = 산 순간)에 걸린 한정 카드 (D-446).
  void _grantPassCard(
    EventDef def,
    int step, {
    String source = 'card.src.pack',
  }) {
    for (final (at, card) in PhotoCards.passCards(def)) {
      if (at == step && !cards.containsKey(card.key)) {
        addCard(card, source);
      }
    }
  }

  /// 예전 버전에서 패스를 샀거나 칸을 받은 뒤 업데이트한 사람: 빠진 한정 카드를 채운다.
  void _catchUpPassCards() {
    final def = currentEvent;
    if (def == null || !eventPasses.contains(def.id)) return;
    _grantPassCard(def, 0);
    for (final i in eventClaimedPrem.toList()) {
      _grantPassCard(def, i + 1);
    }
  }

  void grantEventPass({bool duo = false}) {
    purchaseCount++;
    final def = currentEvent;
    if (def == null || eventPasses.contains(def.id)) {
      final n = duo ? duoGemsInstead : 430;
      gems += n;
      lastPurchaseGems = n;
    } else {
      eventPasses.add(def.id);
      if (!duo && !passActive) passDealEvent = def.id;
      lastPurchaseGems = 0;
      // 산 직후 창이 직접 뒤집어 보여 준다 (D-465)
      _grantPassCard(def, 0, source: 'card.src.eventPass');
    }
    _trace('eventPass', def?.id ?? '-');
    notifyListeners();
  }

  // ---------------------------------------------------------------- 큰 세트 (D-111)

  /// 이 구역에서 특별 디자인(그림이 있는 자리) 중 아직 안 산 자리.
  List<int> specialSetMissing(int area) {
    final def = Garden.areaAt(area);
    return [
      for (var i = 0; i < def.decor.length; i++)
        if (Garden.styleReady(def.decor[i], 2) &&
            !ownedStyles.contains('$area:$i:2'))
          i,
    ];
  }

  /// 특별 디자인 구역 세트 값 (안 산 자리만, 25% 할인). 0 이면 이미 다 가짐.
  int specialSetGems(int area) =>
      (styleGemsAt(area) * specialSetMissing(area).length * Garden.setDiscount)
          .round();

  /// 이 구역 특별 디자인을 한 번에 산다. 입히기는 결과 창에서 묻는다 ([useStyles], D-229).
  /// 안 놓은 자리는 놓은 뒤 무료로 고른다.
  StyleResult buySpecialSet(int area) {
    if (area > currentArea) return StyleResult.notPlaced;
    final missing = specialSetMissing(area);
    if (missing.isEmpty) return StyleResult.ok;
    if (!_spendGems(specialSetGems(area), 'special_set')) {
      return StyleResult.noGems;
    }
    for (final i in missing) {
      ownedStyles.add('$area:$i:2');
    }
    _bump(Stat.stylesBought, missing.length);
    _trace('specialSet', '$area ${missing.length}');
    notifyListeners();
    return StyleResult.ok;
  }

  /// 옷 가게 세트에 드는 친구 (D-273): 그 옷 그림이 있는 친구. 아직 못 만난 친구 옷도 미리 판다
  /// (만나면 옷장에 바로 있다). 아직 열지 않은 이야기 구역 친구는 깜짝 재회를 위해 뺀다.
  List<String> outfitSetFriends(
    String outfit,
    bool Function(String friendId) canWear,
  ) => [
    for (final f in Friends.all)
      if (canWear(f.id) &&
          (friends.contains(f.id) || !Garden.hiddenFriend(f.id)))
        f.id,
  ];

  /// 세트 친구 중 아직 안 산 친구 ([canWear] = 그 친구 의상 그림이 있는지).
  List<String> outfitSetMissing(
    String outfit,
    bool Function(String friendId) canWear,
  ) => [
    for (final f in outfitSetFriends(outfit, canWear))
      if (!ownsOutfit(f, outfit)) f,
  ];

  /// 안 산 옷만 할인해서 (계절 25% · 상시 20%).
  int outfitSetGems(String outfit, bool Function(String) canWear) {
    final o = Outfits.byId(outfit);
    if (o == null || o.limited) return 0;
    return (o.gems *
            outfitSetMissing(outfit, canWear).length *
            Outfits.setDiscountOf(o))
        .round();
  }

  /// 세트 친구들의 옷을 한 번에 (할인). 입히지는 않는다 (결과 창에서 묻는다).
  StyleResult buyOutfitSet(String outfit, bool Function(String) canWear) {
    final o = Outfits.byId(outfit);
    if (o == null || o.limited || !o.onSaleIn(Season.month)) {
      return StyleResult.notPlaced;
    }
    final missing = outfitSetMissing(outfit, canWear);
    if (missing.length < 2) return StyleResult.notPlaced; // 세트는 둘 이상일 때만
    if (!_spendGems(outfitSetGems(outfit, canWear), 'outfit_set')) {
      return StyleResult.noGems;
    }
    for (final f in missing) {
      ownedOutfits.add('$f:$outfit');
    }
    _bump(Stat.stylesBought, missing.length);
    _trace('outfitSet', '$outfit ${missing.length}');
    notifyListeners();
    return StyleResult.ok;
  }

  /// 옷 가게에서 한 벌 사기 (D-273): 못 만난 친구 옷도 살 수 있다. 입히지는 않는다.
  StyleResult buyOutfit(String friendId, String outfit) {
    final o = Outfits.byId(outfit);
    if (o == null || o.limited || !o.onSaleIn(Season.month)) {
      return StyleResult.notPlaced;
    }
    if (ownsOutfit(friendId, outfit)) return StyleResult.notPlaced;
    if (!friends.contains(friendId) && Garden.hiddenFriend(friendId)) {
      return StyleResult.notPlaced;
    }
    if (!Friends.all.any((f) => f.id == friendId)) return StyleResult.notPlaced;
    if (!_spendGems(o.gems, 'outfit')) return StyleResult.noGems;
    ownedOutfits.add('$friendId:$outfit');
    _bump(Stat.stylesBought);
    _trace('outfitOne', '$friendId:$outfit');
    notifyListeners();
    return StyleResult.ok;
  }

  /// 산 디자인을 놓은 장식에 한꺼번에 입힌다 (산 것만, 무료). 바꾼 자리 수.
  int useStyles(int area, Iterable<int> slots, int style) {
    var n = 0;
    for (final i in slots) {
      if (!isPlaced(area, i) || !ownsStyle(area, i, style)) continue;
      decorStyle['$area:$i'] = style;
      n++;
    }
    if (n > 0) notifyListeners();
    return n;
  }

  // ---------------------------------------------------------------- 친구 의상

  /// 산 의상을 여러 친구에게 한꺼번에 입힌다 (산 것만). 입힌 친구 수.
  int wearOutfitAll(String outfit, Iterable<String> friendIds) {
    var n = 0;
    for (final f in friendIds) {
      if (!friends.contains(f) || !ownsOutfit(f, outfit)) continue;
      outfits[f] = outfit;
      n++;
    }
    if (n > 0) notifyListeners();
    return n;
  }

  String? outfitOf(String friendId) => outfits[friendId];

  // ---------------------------------------------------------------- 정원에 나오는 친구 (D-334)

  /// 늘 정원에 있는 '가장 아끼는 친구' 수.
  static const int gardenFavorites = 3;

  // 이번 시간에 고른 '레벨이 가장 낮은 친구': 키우는 도중에 다른 친구로 바뀌지 않게 붙들어 둔다.
  String? _lowFriend;
  int _lowFriendHour = -1;

  /// 이 친구를 얼마나 아끼는가: 지금 입힌 옷 · 사 준 옷 · 올린 레벨 · 쌓은 하트.
  double friendBond(String id) =>
      (outfitOf(id) != null ? 3 : 0) +
      min(5, _ownedOutfitsOf(id).length) +
      friendLevel(id) * 0.1 +
      affection(id) * 0.02;

  /// 정원 [area] 에 나와 있을 친구, 많아야 [max] 명 (꼭 있어야 하는 친구가 더 많으면 그만큼).
  /// ① 부탁을 든 친구 · 여행에서 돌아온 친구 · 이 정원에 사는 친구 ② 가장 아끼는 친구 셋
  /// ③ 레벨이 가장 낮은 친구 한 명 (자주 보여야 키운다)
  /// ④ 남은 자리는 한 시간마다 바뀌고, 아끼는 친구일수록 자주 뽑힌다 (누구나 언젠가는 나온다).
  /// 여행 간 친구는 빠진다 (D-309).
  Set<String> gardenFriends(AreaDef area, int max) {
    final all = [
      for (final f in Friends.all)
        if (friends.contains(f.id) && !tripOut(f.id)) f.id,
    ];
    if (all.length <= max) return all.toSet();
    final out = <String>{
      for (final o in orders)
        if (all.contains(o.friendId)) o.friendId,
      for (final f in all)
        if (tripReadySlot(f) != null) f,
      for (final d in area.decor)
        if (all.contains(d.bringsFriend)) d.bringsFriend!,
    };
    final bond = {for (final f in all) f: friendBond(f)};
    // 같으면 부탁을 더 많이 들어준 친구, 그것도 같으면 먼저 만난 친구
    int byBond(String a, String b) {
      final c = bond[b]!.compareTo(bond[a]!);
      if (c != 0) return c;
      final d = (deliveries[b] ?? 0).compareTo(deliveries[a] ?? 0);
      return d != 0 ? d : all.indexOf(a).compareTo(all.indexOf(b));
    }

    out.addAll((all.toList()..sort(byBond)).take(gardenFavorites));
    // 친구마다 시간별 제비를 따로 뽑는다: 한 명이 여행을 떠나도 나머지 자리는 그대로
    final hour = now.millisecondsSinceEpoch ~/ 3600000;
    final top = bond.values.reduce((a, b) => a > b ? a : b);
    final draw = {
      for (final f in all)
        f: pow(
          Random(hour * 1009 + Friends.all.indexWhere((d) => d.id == f) * 7919)
              .nextDouble(),
          1 / (1 + (top > 0 ? bond[f]! / top : 0)),
        ).toDouble(),
    };
    if (_lowFriendHour != hour || !all.contains(_lowFriend)) {
      _lowFriendHour = hour;
      // 레벨이 같은 친구가 여럿이면 시간마다 돌아가며
      _lowFriend = all.reduce((a, b) {
        final c = friendLevel(a).compareTo(friendLevel(b));
        return c < 0 || (c == 0 && draw[a]! >= draw[b]!) ? a : b;
      });
    }
    out.add(_lowFriend!);
    final rest = all.where((f) => !out.contains(f)).toList()
      ..sort((a, b) => draw[b]!.compareTo(draw[a]!));
    out.addAll(rest.take(max - out.length < 0 ? 0 : max - out.length));
    return out;
  }

  bool ownsOutfit(String friendId, String outfit) =>
      ownedOutfits.contains('$friendId:$outfit');

  /// 의상 입히기 (null = 기본 옷). 안 산 의상은 다이아로 사서 바로 입힌다.
  /// 이미 가진 옷만 입힌다 (다이아를 쓰지 않는다: 회차 기념품 '지금 입히기').
  void wearOwnedOutfit(String friendId, String outfit) {
    if (!ownsOutfit(friendId, outfit)) return;
    wearOutfit(friendId, outfit);
  }

  StyleResult wearOutfit(String friendId, String? outfit) {
    if (!friends.contains(friendId)) return StyleResult.notPlaced;
    if (outfit != null) {
      final o = Outfits.byId(outfit);
      if (o == null) return StyleResult.notPlaced;
      if (!ownsOutfit(friendId, outfit)) {
        if (o.limited) return StyleResult.notPlaced; // 한정 의상은 패키지로만
        if (!o.onSaleIn(Season.month))
          return StyleResult.notPlaced; // 계절 의상은 그 계절에만
        if (!_spendGems(o.gems, 'outfit')) return StyleResult.noGems;
        ownedOutfits.add('$friendId:$outfit');
        _bump(Stat.stylesBought);
      }
      outfits[friendId] = outfit;
    } else {
      outfits.remove(friendId);
    }
    notifyListeners();
    return StyleResult.ok;
  }

  // ---------------------------------------------------------------- 친구, 손님

  bool friendTapReady(String id) {
    final t = _friendTapReady[id];
    return t == null || !t.isAfter(now);
  }

  /// 친구 탭. 쿨다운이 아니면 코인을 주고 금액을 돌려준다.
  double? tapFriend(String id) {
    if (!friends.contains(id) || !friendTapReady(id)) return null;
    _friendTapReady[id] = now.add(GameConfig.friendTapCooldown);
    final v = GameConfig.friendTapCoins;
    _earn(v);
    _bump(Stat.friendTaps);
    notifyListeners();
    return v;
  }

  double visitorCoins({required bool withAd}) =>
      GameConfig.visitorCoinsOf(level, rewardIncomePerSec) *
      _coinMult *
      (1 + fx(SetEffect.visitorCoins)) *
      (withAd ? GameConfig.visitorAdMultiplier : 1);

  /// 광고 선물의 별 (D-455): 지금 꾸미는 정원의 꾸미기 별 총합에 비례한다.
  /// 재단장 직후처럼 총합이 작을 때는 하루 버는 별의 몫으로.
  int get guestStars {
    var total = 0;
    for (var i = 0; i < Garden.slotsPerArea; i++) {
      total += _decorCostOf(i);
    }
    return max(
      GameConfig.visitorAdStars,
      max(
        total * Tuning.guestStarShare,
        dailyStarIncome * Tuning.guestStarDay,
      ).round(),
    );
  }

  /// 광고 선물에 손님마다 다르게 얹는 것 (D-455): 로즈힙 코인 2배 30분 · 유자 에너지 · 재스민 별 두 배 · 클로브 다이아.
  static const Duration guestBoost = Duration(minutes: 30);
  static const int guestEnergy = 30, guestGems = 3, guestStarTimes = 2;

  /// 지금 온 손님의 선물. 창에 보이는 것과 받는 것이 늘 같게 여기서만 셈한다.
  GuestGift guestGift({required bool withAd}) => (
    coins: visitorCoins(withAd: withAd),
    stars: withAd
        ? guestStars * (guestId == 'jasmine' ? guestStarTimes : 1)
        : 0,
    // 세 편을 마친 손님의 답례는 그냥 받아도 온다 (친구 이야기와 같은 선물)
    energy:
        (guestThanks ? episodeReward.energy : 0) +
        (withAd && guestId == 'yuja' ? guestEnergy : 0),
    gems: withAd && guestId == 'clove' ? guestGems : 0,
    boost: withAd && guestId == 'visitor' && isUnlocked(Feature.boost)
        ? BoostKind.coins
        : null,
    card: withAd ? guestCard : null,
  );

  /// 깜짝 손님 선물 받기. 광고를 봤으면 더 크게.
  GuestGift? claimVisitor({required bool withAd}) {
    if (!visitorVisible) return null;
    final gift = guestGift(withAd: withAd);
    if (gift.boost case final k?) grantBoostTrial(k, guestBoost, 'visitor');
    _earn(gift.coins, live: false); // 보너스는 플레이 수입 측정에서 뺀다 (D-145)
    stars += gift.stars;
    guestThanks = false;
    final more = Reward(energy: gift.energy, gems: gift.gems);
    if (!more.isEmpty) _applyReward(more);
    if (gift.card case final c?) addCard(c, 'card.src.guest');
    guestCard = null;
    visitorUntil = null;
    nextVisitorAt = now.add(_randomVisitorGap());
    _bump(Stat.visitors);
    notifyListeners();
    return gift;
  }

  // ---------------------------------------------------------------- 누적 기록 · 업적

  int stat(Stat s) => stats[s] ?? 0;
  void _bump(Stat s, [int n = 1]) {
    // 누적 코인은 9e18(정수 한계)을 넘으면 거기서 멈춘다 (넘치면 음수가 된다)
    const top = 9000000000000000000;
    final v = stat(s);
    stats[s] = n > 0 && v > top - n ? top : v + n;
    if (!_detailed.contains(s)) _trace('act', '${s.name},$n');
  }

  /// 개발자 성장 로그로 보내는 행동 기록 (꺼져 있으면 아무것도 안 함).
  /// [type] 이 행 종류, [data] 는 쉼표로 구분한 값.
  static void Function(String type, String data)? tracer;
  void _trace(String type, String data) {
    tracer?.call(type, data);
    // 지표로도 남길 행동 (D-118): 결제 · 기능 사용. 잦은 것(합치기 · 생성)은 빼고
    final n = _tracked[type];
    if (n != null) {
      _events.add(
        TrackEvent(n, {
          'd': data.length > 90 ? data.substring(0, 90) : data,
          'level': level,
          'area': currentArea + 1,
        }),
      );
    }
  }

  static const _tracked = {
    'boost': 'boost_on',
    'buy': 'market_buy',
    'featured': 'featured_buy',
    'gift': 'max_gift',
    'guest': 'guest_tale',
    'quota': 'quota_ad',
    'vault': 'vault_buy',
    'upgrade': 'upgrade_buy',
    'upgradeMax': 'upgrade_max',
    'coinPack': 'coin_pack',
    'piggy': 'piggy_break',
    'energyBundle': 'energy_bundle',
    'milestone': 'milestone_bundle',
    'eventClaim': 'event_claim',
    'eventPass': 'event_pass',
    'specialSet': 'special_set',
    'outfitSet': 'outfit_set',
    'outfitOne': 'outfit_buy',
    'seasonSet': 'season_set',
    'landmark': 'landmark_up',
    'revoke': 'refund_revoke',
    'starter': 'starter_grant',
    'gemPack': 'gem_pack_grant',
    'diary': 'diary_page',
    'letter': 'friend_letter',
    'episode': 'friend_episode',
  };

  /// 따로 자세히 남기거나(합치기 · 생성 · 부탁) 너무 잦은(코인 생산) 기록은 'act' 에서 뺀다.
  static const _detailed = {
    Stat.merges,
    Stat.maxMerges,
    Stat.spawns,
    Stat.energySpent,
    Stat.orders,
    Stat.orderStars,
    Stat.coinsEarned,
    Stat.shopBuys,
    Stat.gemsSpent,
  };

  /// 판 상태 한 줄: 칸마다 사슬 글자(f 꽃 · s 간식 · t 차 · d 별가루)+단계, 빈칸 '.', 잠긴 칸 '#', 비눗방울은 뒤에 '*'.
  String boardCode() => [
    for (var i = 0; i < board.length; i++)
      if (!isCellOpen(i))
        '#'
      else if (board[i] == null)
        '.'
      else
        '${const ['f', 's', 't', 'd'][board[i]!.chain.index]}${board[i]!.level}${board[i]!.isBubble ? '*' : ''}',
  ].join(' ');

  /// 소셜 친구에게 선물을 보냈다 (업적 '선물 보내기'용).
  /// 친구에게 선물을 보냈다. 보낸 사람도 에너지를 받는다 (D-397).
  void recordGiftSent({int energyBack = 0}) {
    energy += energyBack;
    _bump(Stat.giftsSent);
    notifyListeners();
  }

  /// 업적이 세는 현재 값.
  double achievementValue(AchievementDef d) => switch (d.kind) {
    AchKind.stat => stat(d.stat!),
    // 정수 한계(9e18)를 넘어도 이어지게 소수로 센다
    AchKind.coins => max(lifetimeCoins, stat(Stat.coinsEarned).toDouble()),
    AchKind.level => level,
    AchKind.flowerLevel => highest[Chain.flower] ?? 1,
    AchKind.snackLevel => highest[Chain.snack] ?? 1,
    AchKind.teaLevel => highest[Chain.tea] ?? 0,
    AchKind.dustLevel => highest[Chain.stardust] ?? 0,
    AchKind.friends => friends.length,
    AchKind.maxAffection => [
      for (final f in friends)
        if (affection(f) >= Friends.maxAffection) f,
    ].length,
    AchKind.friendLevels => friendLevels.values.fold(0, (a, n) => a + n),
    AchKind.episodes =>
      episodesDone.length +
          episodeParts2.values.where((n) => n >= episodeLevels2.length).length,
    AchKind.outfits => ownedOutfits.length,
    AchKind.landmarks => landmarks.values.fold(0, (a, n) => a + n),
    AchKind.styles => ownedStyles.length,
    AchKind.eventDecor => eventGardens.values.fold(0, (a, s) => a + s.length),
    AchKind.renews => renewCount - 1,
    AchKind.tripBook => {
      for (final k in tripBook.map((x) => x.split('|'))) '${k.first}|${k.last}',
    }.length,
    AchKind.cards => cardCount,
    AchKind.goldCards => cards.entries.fold(0, (a, e) {
      final gold =
          (PhotoCard.parse(e.key)?.grade.index ?? 0) >= CardGrade.gold.index;
      return gold ? a + e.value : a;
    }),
  }.toDouble();

  /// 도달한 단계 수 (0 ~ tiers.length).
  int achievementReached(AchievementDef d) => d.reached(achievementValue(d));

  /// 옛 저장(1.3.4 까지)의 받은 단계를 새 단계로 옮긴다 (D-408).
  /// 이미 있던 업적은 안 받은 보상 수를 그대로 남기고, 새 업적은 마지막 한 단계만 받게 한다.
  void _moveAchievements() {
    for (final d in Achievements.all) {
      final v = achievementValue(d);
      final old = OldAchievements.reached(d.id, v);
      final due = old == null ? 1 : max(0, old - achievementClaimedTiers(d));
      final n = max(0, d.reached(v) - due);
      if (n > 0) {
        achClaimed[d.id] = n;
      } else {
        achClaimed.remove(d.id);
      }
    }
  }

  int achievementClaimedTiers(AchievementDef d) => achClaimed[d.id] ?? 0;
  bool achievementClaimable(AchievementDef d) =>
      achievementClaimedTiers(d) < achievementReached(d);
  int get claimableAchievements =>
      Achievements.all.where(achievementClaimable).length;

  /// 업적 보상 (D-096 · D-408): 지금 진행도에 맞춰 커진다.
  /// 코인 = 지금 수입의 (3 + 단계)분치, 최대 12분치 (고정값보다 작아지지 않음).
  /// 별 = 지금 구역 가장 싼 장식 값의 3% (정해진 수보다 작아지지 않음).
  /// 에너지 · 다이아는 그대로 (다이아는 유료 재화라 늘리지 않는다).
  /// 단계가 고른 간격으로 끝없이 열리므로, 한 번에 주는 크기로 전체 양을 맞춘다 (시뮬).
  Reward achievementReward(AchievementDef d, int tier) {
    final r = d.rewardFor(tier);
    final minutes = min(12, 3 + tier) * GameConfig.incomeRewardScale;
    final c = max(r.coins.toDouble(), hourlyIncome * minutes / 60);
    final decor = Garden.decorBase(currentArea, 0).toDouble();
    final st = r.stars <= 0 ? 0 : max(r.stars, (decor * 0.03).round());
    return Reward(
      coins: min(c, 9e18).round(),
      energy: r.energy,
      stars: st,
      gems: r.gems,
    );
  }

  /// 다음 단계 보상을 받는다.
  Reward? claimAchievement(AchievementDef d) {
    if (!achievementClaimable(d)) return null;
    final tier = achievementClaimedTiers(d);
    final r = achievementReward(d, tier);
    achClaimed[d.id] = tier + 1;
    _applyReward(r);
    notifyListeners();
    return r;
  }

  /// 받을 수 있는 업적 보상을 모두 받는다 (단계가 여럿 쌓였으면 전부).
  Reward claimAllAchievements() {
    var c = 0, e = 0, st = 0, gm = 0;
    for (final d in Achievements.all) {
      for (Reward? r; (r = claimAchievement(d)) != null;) {
        c += r!.coins;
        e += r.energy;
        st += r.stars;
        gm += r.gems;
      }
    }
    return Reward(coins: c, energy: e, stars: st, gems: gm);
  }

  void _applyReward(Reward r) {
    _trace('reward', '${r.coins},${r.energy},${r.stars},${r.gems}');
    // 보상 코인은 지금 수입(earnRate) 계산에 넣지 않는다: 수입에 비례한 보상이 다시 수입을 키우는 고리 방지 (D-096)
    if (r.coins > 0) _earn(r.coins.toDouble(), live: false);
    energy += r.energy; // 상한을 넘어도 된다
    stars += r.stars;
    gems += r.gems;
  }

  // ---------------------------------------------------------------- 출석

  bool get checkInReady => _checkInDay != _dayKey(now);
  int get checkInToday => checkInCount % CheckIn.days;
  Reward checkInReward(int day) =>
      CheckIn.reward(day, level, rewardIncomePerSec * 3600);

  Reward? claimCheckIn() {
    if (!checkInReady) return null;
    final r = checkInReward(checkInToday);
    _checkInDay = _dayKey(now);
    checkInCount = (checkInCount + 1) % CheckIn.days;
    _applyReward(r);
    notifyListeners();
    return r;
  }

  // ---------------------------------------------------------------- 출석 도장 (D-158)

  int get stamps => stampDays.length;

  /// 정원에 마지막으로 장식을 놓은 때 (본 정원 · 이벤트 정원 모두, D-355).
  DateTime? _lastDecorAt;

  /// 테스트 · 미리보기: 장식을 [d]일째 못 놓은 상태로.
  void debugDryDays(int d) => _lastDecorAt = now.subtract(Duration(days: d));

  /// 마지막 도장과 함께 받은 별 (0 = 없음).
  int stampStars = 0;

  /// 지금 정원에 장식을 [CheckIn.stampDryDays]일째 못 놓았으면 다음 도장과 함께 받을 별, 아니면 0 (D-351).
  int get stampStarsDue {
    final a = _lastDecorAt;
    if (a == null) return 0;
    final t = now;
    final days = DateTime.utc(
      t.year,
      t.month,
      t.day,
    ).difference(DateTime.utc(a.year, a.month, a.day)).inDays;
    if (days < CheckIn.stampDryDays) return 0;
    return _decorStars(CheckIn.stampStarShare);
  }

  /// 지금 정원 장식 평균 값 × [share] 만큼의 별.
  int _decorStars(double share) {
    // 이벤트 정원을 꾸미는 중이면 그 장식 값으로 (D-355: 본 정원 값을 주면 이벤트가 이틀 만에 끝난다)
    final ev = eventGardenActive;
    if (ev != null) return (eventDecorCost(ev.event) * share).round();
    final avg =
        [for (var i = 0; i < Garden.slotsPerArea; i++) decorCost(i)]
            .reduce((a, b) => a + b) /
        Garden.slotsPerArea;
    return (avg * share).round();
  }

  // ---------------------------------------------------------------- 돌아온 유저

  /// 오래 쉬다 온 날인데 아직 환영 선물을 주지 않았다 (저장하지 않는다).
  bool _backDue = false;

  /// 오래 쉬다 온 날의 환영 선물. 받을 게 없으면 null, 있으면 바로 넣고 알려 준다.
  /// 논 날([_playDay])과 함께 저장되어 앱을 껐다 켜도 한 번만 받는다.
  BackGift? takeBackGift() {
    _rollPlayDay();
    if (!_backDue) return null;
    _backDue = false;
    final gift = BackGift(
      friend: _closestFriend,
      energy: BackGift.energyGift,
      stars: max(BackGift.starMin, _decorStars(BackGift.starShare)),
    );
    energy += gift.energy; // 상한을 넘어도 된다
    _stars += gift.stars; // 도장 별처럼 하루 별 수입에는 넣지 않는다 (D-355)
    _trace('backGift', '${gift.friend},${gift.energy},${gift.stars}');
    notifyListeners();
    return gift;
  }

  /// 친구 레벨이 가장 높은 친구 (같으면 먼저 온 친구).
  String get _closestFriend => [
    for (final f in Friends.all)
      if (friends.contains(f.id)) f.id,
  ].fold(Friends.starter, (a, b) => friendLevel(b) > friendLevel(a) ? b : a);

  /// 테스트 · 미리보기: 오늘 도장 받기
  void debugStamp() => _addStamp();
  bool get stampedToday => stampDays.contains(_dayKey(now));

  /// 오늘 도장까지 남은 별 부탁 수 (0 = 이미 받음)
  int get stampOrdersLeft =>
      stampedToday ? 0 : max(0, CheckIn.stampOrders - stampOrdersToday);

  int get stampOrdersToday {
    _rollOrdersDay();
    return _stampOrdersToday;
  }

  void _addStamp() {
    final k = _dayKey(now);
    if (stampDays.contains(k)) return;
    // 도장판은 출석 주기와 따로: 7개를 다 채운 다음 도장부터 새 판 (D-162).
    // 예전엔 출석 7일 주기가 돌면 모은 도장을 지워, 7일째에 받은 도장이 다음 날 0 이 됐다
    if (stampDays.length >= CheckIn.days) stampDays.clear();
    stampDays.add(k);
    final n = stampDays.length;
    stampStars = stampStarsDue;
    if (stampStars > 0) {
      // 하루 별 수입에는 넣지 않는다 (이벤트 정원 값이 튄다, D-355)
      _stars += stampStars;
      _trace('stampStars', '$stampStars');
    }
    _events.add(StampEvent(n));
    if (n == CheckIn.days) _bump(Stat.stampBoards);
    if (n == CheckIn.stampBonusAt) {
      bonusSpecials += CheckIn.stampBonusSpecials;
      gems += CheckIn.stampBonusGems;
    }
    if (n == CheckIn.stampAlbumAt) {
      final f = albumFriendNext;
      final m = now.month;
      final season = m == 12 || m <= 2
          ? 'winter'
          : m <= 5
          ? 'spring'
          : m <= 8
          ? 'summer'
          : 'autumn';
      album.add('$f:$season:$currentArea'); // 기록 (D-239 부터 카드가 보상)
      rollCard('card.src.stamp');
    }
  }

  /// 다음 앨범 사진 친구: 만난 친구를 차례로
  String get albumFriendNext {
    final pool = [
      for (final f in Friends.all)
        if (friends.contains(f.id)) f.id,
    ];
    if (pool.isEmpty) return Friends.starter;
    return pool[album.length % pool.length];
  }

  // ---------------------------------------------------------------- 사진 카드 (D-239)

  /// 꾸밈 세트 효과 + 사진 카드 효과 (같은 자리에 더한다).
  double fx(SetEffect e) {
    final c = CardEffect.values.asNameMap()[e.name];
    return setBonus(e) + (c == null ? 0 : cardFx(c));
  }

  Map<CardEffect, double>? _cardTotals;

  /// 사진 카드 효과 합계 (상한 없음).
  double cardFx(CardEffect e) =>
      (_cardTotals ??= PhotoCards.totals(cards))[e] ?? 0;

  int get cardCount => cards.values.fold(0, (a, n) => a + n);
  int get cardScenes =>
      {for (final k in cards.keys) ?PhotoCard.parse(k)?.scene}.length;

  /// 카드 한 장 넣기. [source] = 얻은 곳 문구 키 (card.src.*).
  PhotoCard addCard(PhotoCard c, String source) {
    final n = (cards[c.key] ?? 0) + 1;
    cards[c.key] = n;
    newCards.add(c.key);
    _cardTotals = null;
    _events.add(CardEvent(c, n, source));
    _events.add(
      TrackEvent('card', {
        'src': source,
        'grade': c.grade.name,
        'fx': c.effect.name,
      }),
    );
    _trace('card', '$source ${c.key} x$n');
    return c;
  }

  PhotoCard _pickCard() => PhotoCards.roll(
    _rng,
    PhotoCards.looks(),
    PhotoCards.backgrounds(),
    normalStreak: cardStreak,
  );

  /// 무료 카드 (출석 · 재단장): 친구 · 옷 · 배경 · 등급 · 효과 모두 무작위.
  PhotoCard rollCard(String source, {CardGrade? atLeast}) {
    var c = _pickCard();
    if (atLeast != null && c.grade.index < atLeast.index) {
      c = PhotoCard(c.friend, c.look, c.bg, atLeast, c.effect);
    }
    cardStreak = c.grade == CardGrade.normal ? cardStreak + 1 : 0;
    return addCard(c, source);
  }

  void seenCards() {
    if (newCards.isEmpty) return;
    newCards.clear();
    notifyListeners();
  }

  // ---------------------------------------------------------------- 친구 여행 (D-298)

  /// 자리마다 여행 중인 친구 (null = 빈 자리).
  List<Trip?> trips = [];

  /// 다녀온 친구가 쉬는 끝 시각.
  final Map<String, DateTime> tripRest = {};

  /// 여행지마다 다음 선물 순서 ([Trips.cycle] 의 위치).
  final Map<String, int> tripGiftIx = {};

  /// 이번 주 (친구|여행지) 보낸 횟수 · 그 주 번호.
  int tripWeek = -1;
  final Map<String, int> tripWeekCount = {};

  /// 여행 수첩: 다녀온 (친구|옷|여행지).
  final Set<String> tripBook = {};

  /// 받은 수첩 보상: '여행지|친구 수' (D-395).
  final Set<String> tripBookTaken = {};

  /// [dest] 에 다녀온 친구들 (옷과 상관없이).
  Set<String> tripBeen(String dest) => {
    for (final k in tripBook)
      if (k.split('|').last == dest) k.split('|').first,
  };

  /// [dest] 의 다음 수첩 보상 (친구 수, 다이아). 다 받았으면 null.
  (int, int)? tripBookNext(String dest) => Trips.bookMarks
      .where((m) => !tripBookTaken.contains('$dest|${m.$1}'))
      .firstOrNull;
  bool tripBookReady(String dest) {
    final m = tripBookNext(dest);
    return m != null && tripBeen(dest).length >= m.$1;
  }

  /// 여행 이야기 (D-451): '친구|여행지' → 들은 이야기 수(두 개까지). 다녀올 때마다 맨 뒤로 옮겨 순서가 곧 최근 순.
  final Map<String, int> tripTales = {};

  /// 이 친구가 [dest] 에서 들려준 이야기 수 (0 ~ 2). 예전 기록은 수첩에 적힌 옷 가짓수로 센다.
  int tripTale(String friend, String dest) {
    final looks = tripBook
        .where((k) => k.startsWith('$friend|') && k.endsWith('|$dest'))
        .length;
    return min(
      Trips.tales,
      max(tripTales[_tripPair(friend, dest)] ?? 0, looks),
    );
  }

  /// [dest] 에 다녀온 친구, 최근 순.
  List<String> tripLatest(String dest) => {
    for (final k in tripTales.keys.toList().reversed)
      if (k.endsWith('|$dest')) k.split('|').first,
    for (final k in tripBook.toList().reversed)
      if (k.endsWith('|$dest')) k.split('|').first,
  }.toList();

  bool get tripBookDot =>
      tripsOpen && tripDests.any((a) => tripBookReady(a.id));

  /// 수첩 보상 받기. 받은 다이아 (없으면 0).
  int claimTripBook(String dest) {
    final m = tripBookNext(dest);
    if (m == null || !tripBookReady(dest)) return 0;
    tripBookTaken.add('$dest|${m.$1}');
    gems += m.$2;
    _events.add(TrackEvent('trip_book', {'dest': dest, 'n': m.$1}));
    notifyListeners();
    return m.$2;
  }

  /// 여행지마다 모인 엽서.
  final Map<String, List<Postcard>> postcards = {};

  /// 오늘 받은 다이아 선물 (하루 [Trips.gemGiftsPerDay] 번).
  String tripGemDay = '';
  int tripGemCount = 0;

  /// 지금까지 여행으로 만든 사진 카드 수 (자세 · 효과 순서).
  int tripCardsMade = 0;

  bool get tripsOpen => Tuning.tripOpen && tripSlots > 0;
  int get tripSlots => Trips.slotsFor(renewCount, areaTop);

  /// 자리 수에 맞춘 여행 목록 (회차가 올라 자리가 늘면 빈 자리를 붙인다).
  List<Trip?> get tripSlotsList {
    while (trips.length < tripSlots) {
      trips.add(null);
    }
    return trips;
  }

  /// 여행지: 한 번이라도 가 본 스테이지 (회차와 상관없이), 스테이지 순서.
  List<AreaDef> get tripDests {
    final seen = {...Garden.sequence(areaTop)};
    return [
      for (final a in Garden.areas)
        if (seen.contains(a.id)) a,
    ];
  }

  int tripStage(String dest) => Garden.areas.indexWhere((a) => a.id == dest);
  int get tripWeekNow => Trips.weekOf(now);
  bool tripPopular(String dest) => Trips.popular(tripStage(dest), tripWeekNow);

  /// 보내는 값: 지금 시간당 수입 × [Tuning.tripCostHours].
  /// 재단장한 회차에서는 이번 회차에 번 코인의 4분의 1까지 (D-404: 갓 시작한 지갑으로도 보낼 수 있게).
  double get tripCost {
    final c = hourlyIncome * Tuning.tripCostHours;
    if (renewCount <= 1) return c;
    return min(c, max(100 * Tuning.tripCostHours, runCoins * Trips.runShare));
  }

  /// 코인 선물 한 번 (대나무 찻집 세트만큼 더, D-333).
  double get tripCoinGift =>
      tripCost * Tuning.tripCoinReturn * (1 + fx(SetEffect.tripCoins));

  /// 다녀온 뒤 쉬는 시간 (온천 마을 세트만큼 짧게, D-333).
  Duration get tripRestTime => Trips.rest * (1 - fx(SetEffect.tripRest));

  /// 여행 간 친구가 돌아오는 때.
  DateTime? tripEndOf(String friend) {
    for (final t in tripSlotsList) {
      if (t != null && t.friend == friend) return t.end;
    }
    return null;
  }

  bool tripAway(String friend) =>
      tripSlotsList.any((t) => t != null && t.friend == friend);

  /// 아직 여행지에 있는 친구 (돌아와서 보상을 기다리는 친구는 빼고): 정원에서 빠지고 부탁하지 않는다.
  bool tripOut(String friend) =>
      tripSlotsList.any((t) => t != null && t.friend == friend && !t.done(now));

  /// 다녀와서 보상을 기다리는 친구의 자리 (정원에서 친구를 누르면 받는다).
  int? tripReadySlot(String friend) {
    final l = tripSlotsList;
    for (var i = 0; i < l.length; i++) {
      final t = l[i];
      if (t != null && t.friend == friend && t.done(now)) return i;
    }
    return null;
  }

  /// 여행 중인 친구들 (돌아오는 순서).
  List<Trip> get tripsOut => [
    for (final t in tripSlotsList)
      if (t != null && !t.done(now)) t,
  ]..sort((a, b) => a.end.compareTo(b.end));

  /// 여행 가는 친구가 들고 있던 부탁은 다른 친구에게 넘긴다 (부탁이 사라지지 않게).
  void _handOverOrders(String friend) {
    for (var i = 0; i < orders.length; i++) {
      final o = orders[i];
      if (o.friendId != friend) continue;
      final pool = [
        for (final f in friends.toList()..sort())
          if (f != friend && !tripAway(f)) f,
      ];
      if (pool.isEmpty) continue;
      final busy = {for (final x in orders) x.friendId};
      bool ok(String f) => !busy.contains(f) && !_resting(f);
      final free = pool.where(ok).toList();
      final withStars = free.where((f) => starOrdersLeft(f) > 0).toList();
      final from = withStars.isNotEmpty
          ? withStars
          : free.isNotEmpty
          ? free
          : pool;
      orders[i] = Order(
        o.id,
        from[_rng.nextInt(from.length)],
        o.chain,
        o.level,
        o.stars,
        cleanup: o.cleanup,
        big: o.big,
      );
    }
  }

  DateTime? tripRestUntil(String friend) {
    final r = tripRest[friend];
    return r != null && now.isBefore(r) ? r : null;
  }

  bool tripFree(String friend) =>
      friends.contains(friend) &&
      !tripAway(friend) &&
      tripRestUntil(friend) == null;

  // ---- 여행 강화 (D-431): 재단장해도 남고, 만렙이 있고, 정해진 값
  int tripFastLv = 0, tripGiftLv = 0;

  /// 다이아 선물에 붙는 몫이 1개가 될 때까지 모은다 (확률 없이 정해진 만큼).
  double _tripGemPart = 0;

  /// 지금 보내면 걸리는 시간. 떠난 여행은 떠날 때의 시간을 지킨다.
  Duration tripLengthAt(int lv) => Trips.length - Econ.tripFastStep * lv;
  Duration get tripLength => tripLengthAt(tripFastLv);
  double get tripFastCost => Econ.tripFastCost(tripFastLv) * Tuning.coinScale;
  double get tripGiftCost => Econ.tripGiftCost(tripGiftLv) * Tuning.coinScale;
  bool get canTripFast =>
      tripsOpen && tripFastLv < Econ.tripFastMax && coins >= tripFastCost;
  bool get canTripGift =>
      tripsOpen && tripGiftLv < Econ.tripGiftMax && coins >= tripGiftCost;

  bool levelTripFast() {
    if (!canTripFast) return false;
    coins -= tripFastCost;
    tripFastLv++;
    _trace('trip', 'fast $tripFastLv');
    notifyListeners();
    return true;
  }

  bool levelTripGift() {
    if (!canTripGift) return false;
    coins -= tripGiftCost;
    tripGiftLv++;
    _trace('trip', 'gift $tripGiftLv');
    notifyListeners();
    return true;
  }

  String _tripPair(String friend, String dest) => '$friend|$dest';
  void _rollTripWeek() {
    final w = tripWeekNow;
    if (w == tripWeek) return;
    tripWeek = w;
    tripWeekCount.clear();
  }

  /// 이번 주에 만든 여행 사진 카드 수 (주간 횟수 표에 함께 저장).
  static const _tripCardKey = '*card';
  int get tripCardsThisWeek {
    _rollTripWeek();
    return tripWeekCount[_tripCardKey] ?? 0;
  }

  TripRepeat tripRepeat(String friend, String dest) {
    _rollTripWeek();
    final n = tripWeekCount[_tripPair(friend, dest)] ?? 0;
    return n == 0
        ? TripRepeat.fresh
        : n == 1
        ? TripRepeat.half
        : TripRepeat.swapped;
  }

  bool tripFirst(String friend, String dest) =>
      !tripBook.contains('$friend|${outfitOf(friend) ?? ''}|$dest');

  int get tripGemsLeftToday => tripGemDay == _dayKey(now)
      ? max(0, Trips.gemGiftsPerDay - tripGemCount)
      : Trips.gemGiftsPerDay;

  /// 이 여행지가 이번에 들고 올 선물 종류 (다이아는 하루 한도가 차면 별로).
  TripGift tripGiftKind(String dest) {
    final i = tripGiftIx[dest] ?? Trips.startIndex(dest);
    final g = Trips.cycle[i % Trips.cycle.length];
    if (g == TripGift.gems && tripGemsLeftToday <= 0) return TripGift.stars;
    if (g == TripGift.postcard) {
      // 사진 카드 희소성 (D-306): 두 번째 엽서 칸 끄기 · 이번 주 카드가 다 찼으면 별로
      if (Tuning.tripPostcardEvery < 2 && i % Trips.cycle.length == 5) {
        return TripGift.stars;
      }
      if (Tuning.tripCardsPerWeek > 0 &&
          tripCardsThisWeek >= Tuning.tripCardsPerWeek) {
        return TripGift.stars;
      }
    }
    return g;
  }

  int get _tripStars =>
      Trips.starOrders *
      Garden.orderStars(max(1, orderCenter.round() - spawnLevel + 1));
  int get _tripXp => max(1, (xpToNext * Trips.xpShare).round());

  /// 보내기 전에 보여 주는 선물 (이번 주 횟수 · 인기 여행지까지 반영).
  TripReward tripPreview(String friend, String dest) {
    final rep = tripRepeat(friend, dest);
    final k = tripPopular(dest) ? 2 : 1;
    if (rep == TripRepeat.swapped) {
      return TripReward(stars: _tripStars ~/ 2 * k, xp: _tripXp ~/ 2 * k);
    }
    final half = rep == TripRepeat.half;
    final m = (half ? 0.5 : 1.0) * k, up = Econ.tripGift(tripGiftLv);
    switch (tripGiftKind(dest)) {
      case TripGift.postcard:
        // 엽서는 반으로 나눌 수 없어 두 번째부터는 별 · 경험치로
        return half
            ? TripReward(stars: _tripStars ~/ 2 * k, xp: _tripXp ~/ 2 * k)
            : TripReward(
                postcards: tripPopular(dest) ? Tuning.tripPopularPostcards : 1,
              );
      case TripGift.coins:
        return TripReward(coins: tripCoinGift * m * up);
      case TripGift.stars:
        return TripReward(stars: (_tripStars * m * up).round());
      case TripGift.energy:
        return TripReward(energy: (Trips.energyGift * m * up).round());
      case TripGift.gems:
        // 보탠 몫은 모아 뒀다 1개가 되는 때에 (보내기 전에 보이는 그대로 받는다)
        final g = (Trips.gemGift * m).round();
        return TripReward(
          gems: g + (_tripGemPart + g * Econ.tripGems(tripGiftLv)).floor(),
        );
      case TripGift.xp:
        return TripReward(xp: (_tripXp * m * up).round());
    }
  }

  /// 이 친구(지금 옷)가 이 여행지 엽서를 가져오면: 엽서 몇 장째, 추억 점수 몇 오르나, 카드가 되면 등급 (D-306).
  ({int n, int gain, int? grade}) tripPostcardPlan(String friend, String dest) {
    final have = postcards[dest] ?? const <Postcard>[];
    final pop = tripPopular(dest);
    final k = pop ? Tuning.tripPopularPostcards : 1;
    final add = Postcard(friend, outfitOf(friend) ?? '', pop);
    final next = [...have, for (var i = 0; i < k; i++) add];
    final per = Trips.postcardsPerCard;
    final used = next.take(per).toList();
    final gain = Postcard.score(used) - Postcard.score(have);
    return (
      n: min(per, next.length),
      gain: max(0, gain),
      grade: next.length >= per
          ? Postcard.gradeIndex(Postcard.score(used))
          : null,
    );
  }

  /// 친구 × 여행지 추천 점수 (D-306, D-449). 못 보내면 null. 앞의 것이 늘 뒤의 것을 이긴다:
  /// 이번 주에 안 간 곳 > 사진 카드(첫 카드 · 반짝부터)가 완성되는 여행 > 수첩 보상까지 한 명 > 그 친구가 처음 가는 곳
  /// > 엽서 차례(추억이 오를수록) · 인기 · 다이아 > 새 옷 · 좋아하는 곳 · 어울리는 옷 · 덜 친한 친구.
  double? tripPairScore(String friend, String dest) {
    if (!tripFree(friend)) return null;
    final fresh = tripRepeat(friend, dest) == TripRepeat.fresh;
    var s = fresh ? 0.0 : -2000.0;
    final kind = tripGiftKind(dest);
    if (fresh) {
      final been = tripBeen(dest);
      if (!been.contains(friend)) {
        s += 200;
        final next = tripBookNext(dest);
        if (next != null && next.$1 - been.length == 1) s += 200;
      } else if (tripTale(friend, dest) < Trips.tales) {
        s += 30; // 아직 못 들은 두 번째 이야기 (D-451)
      }
      if (kind == TripGift.postcard) {
        final plan = tripPostcardPlan(friend, dest);
        if (plan.grade == 0 && tripCardsMade > 0) {
          // 일반 카드로 끝날 마지막 한 장은 추억을 더 올려 줄 친구를 기다린다 (첫 카드는 빨리)
          s -= 60;
        } else {
          s += 40 + 8 * plan.gain + (plan.grade != null ? 800 : 0);
        }
      }
      // 옷만 갈아입은 것은 새 여행으로 치지 않고 조금만 (수첩에는 적힌다)
      if (tripFirst(friend, dest)) s += 6;
    }
    if (tripPopular(dest)) s += 20;
    if (kind == TripGift.gems) s += 10;
    if (TripLines.favorite(friend, dest)) s += 4;
    if (TripLines.fits(outfitOf(friend) ?? '', dest)) s += 2;
    // 같은 값이면 덜 친한 친구 먼저 (다녀오면 하트를 받는다)
    return s + 3 * (1 - affection(friend) / Friends.maxAffection);
  }

  /// 지금 보낼 수 있는 친구(여행 중 · 쉬는 중 빼고) 중 가장 좋은 (친구, 여행지).
  /// 다 이번 주에 간 곳이어도 그중 나은 짝을 고른다. 보낼 친구가 없으면 null.
  /// 친구나 여행지를 이미 골랐으면 [onlyFriend] · [onlyDest] 안에서 고른다.
  ({String friend, String dest})? tripRecommend([
    String? onlyFriend,
    String? onlyDest,
  ]) {
    ({String friend, String dest})? best;
    var top = double.negativeInfinity;
    for (final f in [
      for (final d in Friends.all)
        if (friends.contains(d.id)) d.id,
    ]) {
      if (onlyFriend != null && f != onlyFriend) continue;
      for (final a in tripDests) {
        if (onlyDest != null && a.id != onlyDest) continue;
        final s = tripPairScore(f, a.id);
        if (s != null && s > top) {
          top = s;
          best = (friend: f, dest: a.id);
        }
      }
    }
    return best;
  }

  /// 지금 바로 다른 친구를 보낼 수 있는 빈 자리 (D-405). 갈 친구나 여행 값이 없으면 null.
  int? get tripMoreSlot {
    if (!tripsOpen || coins < tripCost || !friends.any(tripFree)) return null;
    final i = tripSlotsList.take(tripSlots).toList().indexOf(null);
    return i < 0 ? null : i;
  }

  bool canSendTrip(int slot, String friend, String dest) =>
      tripsOpen &&
      slot >= 0 &&
      slot < tripSlots &&
      tripSlotsList[slot] == null &&
      tripFree(friend) &&
      tripDests.any((a) => a.id == dest) &&
      coins >= tripCost;

  bool sendTrip(int slot, String friend, String dest) {
    if (!canSendTrip(slot, friend, dest)) return false;
    final cost = tripCost;
    final reward = tripPreview(friend, dest);
    coins -= cost;
    if (reward.gems > 0) {
      final half = tripRepeat(friend, dest) == TripRepeat.half ? 0.5 : 1.0;
      final base = (Trips.gemGift * half * (tripPopular(dest) ? 2 : 1)).round();
      _tripGemPart += base * Econ.tripGems(tripGiftLv) - (reward.gems - base);
      final d = _dayKey(now);
      if (tripGemDay != d) {
        tripGemDay = d;
        tripGemCount = 0;
      }
      tripGemCount++;
    }
    // 선물 순서는 보낼 때 넘긴다 (다음 친구는 다음 선물을 본다)
    tripGiftIx[dest] =
        ((tripGiftIx[dest] ?? Trips.startIndex(dest)) + 1) % Trips.cycle.length;
    _handOverOrders(friend);
    _rollTripWeek();
    final pair = _tripPair(friend, dest);
    tripWeekCount[pair] = (tripWeekCount[pair] ?? 0) + 1;
    trips[slot] = Trip(
      friend: friend,
      look: outfitOf(friend) ?? '',
      dest: dest,
      start: now,
      cost: cost,
      reward: reward,
      first: tripFirst(friend, dest),
      popular: tripPopular(dest),
      length: tripLength,
    );
    final away = tripSlotsList.where((t) => t != null).length;
    if (away > stat(Stat.tripTogether)) stats[Stat.tripTogether] = away;
    _events.add(
      TrackEvent('trip_send', {
        'dest': dest,
        'gift': reward.toJson().keys.join(','),
      }),
    );
    _trace('trip', 'send $slot $friend $dest ${cost.round()}');
    notifyListeners();
    return true;
  }

  int get tripsReady =>
      tripSlotsList.where((t) => t != null && t.done(now)).length;
  bool get tripDot => tripsOpen && (tripsReady > 0 || tripBookDot);

  /// 다녀온 여행 받기 (끝나지 않았으면 null).
  TripResult? claimTrip(int slot) {
    final t = slot < tripSlotsList.length ? trips[slot] : null;
    if (t == null || !t.done(now)) return null;
    return _endTrip(slot, t, 1);
  }

  /// 지금 부르기: 다녀온 만큼 비례해서 (엽서 · 첫 여행 기록 · 하트는 끝까지 다녀와야).
  TripResult? recallTrip(int slot) {
    final t = slot < tripSlotsList.length ? trips[slot] : null;
    if (t == null) return null;
    final p = t.progress(now);
    if (p >= 1) return _endTrip(slot, t, 1);
    return _endTrip(slot, t, p);
  }

  /// 코인 선물은 돌아온 때 수입으로 다시 잰다 (보낸 뒤 수입이 올라도 값이 줄지 않게, 사용자 요청).
  /// 보낼 때 비용 대비 배율은 그대로, 보낼 때 값보다 적어지지는 않는다.
  TripReward _tripCoinsNow(Trip t, TripReward r) {
    if (r.coins <= 0 || t.cost <= 0) return r;
    final c = max(r.coins, r.coins / t.cost * tripCost);
    return TripReward(
      coins: c,
      stars: r.stars,
      energy: r.energy,
      gems: r.gems,
      xp: r.xp,
      postcards: r.postcards,
    );
  }

  /// 지금 받는 코인 (화면 표시용, 돌아온 때 기준).
  TripReward tripRewardNow(Trip t) =>
      _tripCoinsNow(t, t.progress(now) >= 1 ? t.reward : recallPreview(t));

  /// 지금 부르면 받는 것.
  TripReward recallPreview(Trip t) {
    final p = t.progress(now);
    if (p >= 1) return t.reward;
    if (t.reward.postcards > 0) {
      return TripReward(stars: _tripStars ~/ 2, xp: _tripXp ~/ 2).scaled(p);
    }
    return t.reward.scaled(p);
  }

  TripResult _endTrip(int slot, Trip t, double p) {
    final full = p >= 1;
    final got = _tripCoinsNow(t, full ? t.reward : recallPreview(t));
    trips[slot] = null;
    // 쉬는 시간도 다녀온 만큼
    tripRest[t.friend] = now.add(
      Duration(seconds: (tripRestTime.inSeconds * p).round()),
    );
    if (got.coins > 0) _earn(got.coins, live: false);
    stars += got.stars;
    energy += got.energy;
    gems += got.gems;
    if (got.xp > 0) _gainXp(got.xp);
    var firstRecorded = false;
    final told = tripTale(t.friend, t.dest);
    if (full) firstRecorded = _tripDone(t);
    PhotoCard? card;
    var used = <Postcard>[];
    final list = postcards.putIfAbsent(t.dest, () => []);
    for (var i = 0; i < got.postcards; i++) {
      list.add(Postcard(t.friend, t.look, t.popular));
      if (list.length >= Trips.postcardsPerCard) {
        used = List.of(list);
        list.clear();
        card = _postcardCard(t.dest, used);
        _rollTripWeek();
        tripWeekCount[_tripCardKey] = tripCardsThisWeek + 1;
      }
    }
    _events.add(
      TrackEvent('trip_back', {
        'dest': t.dest,
        'full': full ? 1 : 0,
        if (card != null) 'card': card.grade.name,
      }),
    );
    _trace('trip', 'back $slot ${t.friend} ${t.dest} ${p.toStringAsFixed(2)}');
    notifyListeners();
    return TripResult(
      trip: t,
      got: got,
      recalled: !full,
      firstRecorded: firstRecorded,
      newTale: full && told < Trips.tales ? told : null,
      postcardsNow: list.length,
      card: card,
      used: used,
    );
  }

  void _tripHearts(String friend, int n) => deliveries[friend] =
      (deliveries[friend] ?? 0) + n * Friends.deliveriesPerAffection;

  /// 끝까지 다녀온 여행의 기록: 횟수 · 하트 2개 (D-312) · 수첩. 수첩에 처음 적었으면 true.
  bool _tripDone(Trip t) {
    _bump(Stat.trips);
    _tripHearts(t.friend, Trips.hearts);
    final pair = _tripPair(t.friend, t.dest);
    final n = min(Trips.tales, tripTale(t.friend, t.dest) + 1);
    tripTales
      ..remove(pair)
      ..[pair] = n;
    return t.first && tripBook.add('${t.friend}|${t.look}|${t.dest}');
  }

  /// 엽서 4장 → 사진 카드 (등급 = 추억 점수, 황금까지). 친구 · 옷 = 마지막 엽서, 배경 = 여행지.
  PhotoCard _postcardCard(String dest, List<Postcard> used) {
    final g = Postcard.gradeIndex(Postcard.score(used));
    final last = used.last;
    final ps = PhotoCards.poses(last.friend, last.look);
    final n = tripCardsMade++;
    final pose = ps.isEmpty ? '' : ps[n % ps.length];
    final e =
        CardEffect.values[(n * 3 + tripStage(dest)) % CardEffect.values.length];
    return addCard(
      PhotoCard(
        last.friend,
        last.look,
        dest,
        CardGrade.values[g],
        e,
        pose: pose,
      ),
      'card.src.trip',
    );
  }

  /// 재단장: 여행 간 친구는 바로 돌아온다 (보낸 코인은 남은 코인으로 쳐 씨앗에, D-298).
  /// 이미 돌아와 기다리는 친구의 선물은 재단장 뒤에도 그대로 받는다 (D-341: 말없이 사라졌다).
  /// 코인 선물만은 이번 회차 것이라 남은 코인으로 친다.
  bool tripKeeps(Trip? t) => t != null && t.done(now) && t.reward.coins <= 0;

  double get tripCoinsOut => tripSlotsList.fold(0.0, (a, t) {
    if (t == null || tripKeeps(t)) return a;
    return a + (t.done(now) ? tripRewardNow(t).coins : t.cost);
  });

  /// 재단장으로 도중에 돌아오는 친구가 들고 오는 에너지 (D-404): 다녀온 만큼, 적어도 [Trips.renewEnergyMin].
  /// 코인은 이미 씨앗으로 쳤고 별은 새 회차에 비워지니 에너지로 준다.
  int tripRenewEnergy(Trip t) =>
      max(Trips.renewEnergyMin, (Trips.energyGift * t.progress(now)).round());

  /// 지금 재단장하면 여행 중인 친구들이 들고 오는 에너지 (확인 창).
  int get tripRenewEnergyTotal =>
      tripsOut.fold(0, (a, t) => a + tripRenewEnergy(t));

  /// 여행 간 친구를 부르고, 들고 온 에너지를 돌려준다 (넣는 것은 [renew]).
  int _recallTripsForRenew() {
    final got = tripRenewEnergyTotal;
    for (var i = 0; i < trips.length; i++) {
      final t = trips[i];
      if (t == null || tripKeeps(t)) continue;
      trips[i] = null;
      if (t.done(now)) {
        // 다녀와 기다리던 코인 선물은 씨앗이 됐다. 하트 · 수첩 기록까지 사라지지는 않게 (D-404)
        _tripDone(t);
      } else {
        _tripHearts(t.friend, Trips.renewHearts);
      }
      _trace('trip', 'renew $i ${t.friend} ${t.dest}');
    }
    return got;
  }

  Map<String, dynamic> _tripsJson() => {
    if (trips.any((t) => t != null))
      'trips': [for (final t in trips) t?.toJson()],
    if (tripRest.isNotEmpty)
      'tripRest': {
        for (final e in tripRest.entries) e.key: e.value.millisecondsSinceEpoch,
      },
    if (tripGiftIx.isNotEmpty) 'tripGift': tripGiftIx,
    if (tripWeekCount.isNotEmpty) 'tripWeek': tripWeek,
    if (tripWeekCount.isNotEmpty) 'tripWeekCount': tripWeekCount,
    if (tripBook.isNotEmpty) 'tripBook': tripBook.toList(),
    if (tripTales.isNotEmpty) 'tripTales': tripTales,
    if (tripBookTaken.isNotEmpty) 'tripBookGot': tripBookTaken.toList(),
    if (postcards.values.any((l) => l.isNotEmpty))
      'postcards': {
        for (final e in postcards.entries)
          if (e.value.isNotEmpty) e.key: [for (final p in e.value) p.key],
      },
    if (tripGemDay.isNotEmpty) 'tripGemDay': tripGemDay,
    if (tripGemCount > 0) 'tripGemCount': tripGemCount,
    if (tripCardsMade > 0) 'tripCards': tripCardsMade,
    if (tripFastLv > 0) 'tripFast': tripFastLv,
    if (tripGiftLv > 0) 'tripGiftLv': tripGiftLv,
    if (_tripGemPart > 0) 'tripGemPart': _tripGemPart,
  };

  void _tripsFromJson(Map<String, dynamic> j) {
    final t = j['trips'];
    trips = t is List ? [for (final x in t) Trip.fromJson(x)] : [];
    tripRest.clear();
    final r = j['tripRest'];
    if (r is Map) {
      r.forEach((k, v) {
        if (k is String && v is num) {
          tripRest[k] = DateTime.fromMillisecondsSinceEpoch(v.toInt());
        }
      });
    }
    tripGiftIx.clear();
    final g = j['tripGift'];
    if (g is Map) {
      g.forEach((k, v) {
        if (k is String && v is num) tripGiftIx[k] = v.toInt();
      });
    }
    tripWeek = (j['tripWeek'] as num?)?.toInt() ?? -1;
    tripFastLv = ((j['tripFast'] as num?)?.toInt() ?? 0).clamp(
      0,
      Econ.tripFastMax,
    );
    tripGiftLv = ((j['tripGiftLv'] as num?)?.toInt() ?? 0).clamp(
      0,
      Econ.tripGiftMax,
    );
    _tripGemPart = (j['tripGemPart'] as num?)?.toDouble() ?? 0;
    tripTales.clear();
    final tales = j['tripTales'];
    if (tales is Map) {
      tales.forEach((k, v) {
        if (k is String && v is num) tripTales[k] = v.toInt();
      });
    }
    tripWeekCount.clear();
    final w = j['tripWeekCount'];
    if (w is Map) {
      w.forEach((k, v) {
        if (k is String && v is num) tripWeekCount[k] = v.toInt();
      });
    }
    tripBook
      ..clear()
      ..addAll([
        for (final x in (j['tripBook'] as List? ?? const []))
          if (x is String) x,
      ]);
    tripBookTaken
      ..clear()
      ..addAll([
        for (final x in (j['tripBookGot'] as List? ?? const []))
          if (x is String) x,
      ]);
    postcards.clear();
    final pc = j['postcards'];
    if (pc is Map) {
      pc.forEach((k, v) {
        if (k is String && v is List) {
          postcards[k] = [
            for (final x in v)
              if (x is String) ?Postcard.parse(x),
          ];
        }
      });
    }
    tripGemDay = j['tripGemDay'] as String? ?? '';
    tripGemCount = (j['tripGemCount'] as num?)?.toInt() ?? 0;
    tripCardsMade = (j['tripCards'] as num?)?.toInt() ?? 0;
  }

  // ---------------------------------------------------------------- 회차 기념품 · 졸업 정원 (D-265)

  /// 지금까지 한 재단장 횟수에 맞는 기념품 중 아직 안 받은 것을 준다. 새로 받은 것.
  List<Keepsake> _grantKeepsakes() {
    final done = renewCount - 1;
    final got = <Keepsake>[];
    for (final k in Renewal.keepsakes) {
      if (k.done > done || keepsakes.contains(k.key)) continue;
      keepsakes.add(k.key);
      switch (k.kind) {
        case KeepsakeKind.outfit:
          ownedOutfits.add('${k.friend}:${k.id}');
        case KeepsakeKind.souvenir:
        case KeepsakeKind.landmark:
        case KeepsakeKind.background:
          break;
      }
      got.add(k);
      _trace('keepsake', k.key);
    }
    return got;
  }

  /// 업데이트 전에 이미 그 회차를 지난 유저: 한 번에 주고 쪽지로 알린다.
  void _catchUpKeepsakes() {
    final got = _grantKeepsakes();
    if (got.isEmpty) return;
    addMail(
      Mail(
        id: 'keepsakes-${got.map((k) => k.done).join('-')}',
        kind: MailKind.notice,
        from: 'bori',
        titleKey: 'keep.mailTitle',
        bodyKey: 'keep.mailBody',
        args: {
          'n': '${renewCount - 1}',
          'keeps': got.map((k) => k.nameKey).join(','),
        },
        at: now,
      ),
      notify: false,
    );
  }

  // ---------------------------------------------------------------- 화면 꾸미기 (D-446)

  /// 지금까지 채운 만큼 (진행 막대).
  int dressHave(DressDef d) => switch (d.by) {
    // 앞마당을 꾸미는 동안에는 아직 (해야 할 일만 보이게)
    DressBy.days =>
      onInstallDay || inFirstYard ? 1 : max(2, stat(Stat.daysPlayed)),
    DressBy.level => level,
    DressBy.renew => renewCount - 1,
    DressBy.orders => stat(Stat.orders),
    DressBy.friend => friendLevel(d.friend),
  };
  bool hasDress(DressDef d) => dress.contains(d.key);

  /// 조건에 닿은 꾸미기 선물 중 아직 안 받은 것을 준다. 옷은 그 친구를 만난 뒤에.
  List<DressDef> _grantDress({bool welcome = true}) {
    final got = <DressDef>[];
    for (final d in Dress.all) {
      if (!welcome && d == Dress.welcome) continue;
      if (dress.contains(d.key) || dressHave(d) < d.need) continue;
      if (d.kind == DressKind.outfit) {
        if (!friends.contains(d.friend)) continue;
        ownedOutfits.add('${d.friend}:${d.id}');
      } else {
        dressNew.add(d.key);
      }
      dress.add(d.key);
      got.add(d);
      _trace('dress', d.key);
    }
    return got;
  }

  void _checkDress() {
    final got = _grantDress();
    if (got.isNotEmpty) _events.add(DressEvent(got));
  }

  /// 이미 조건을 지난 유저: 한 번에 주고 쪽지 한 통으로 알린다.
  void _catchUpDress() {
    final got = _grantDress(welcome: false);
    if (got.isEmpty) return;
    addMail(
      Mail(
        id: 'dress-${got.map((d) => d.key).join('-').hashCode}-${got.length}',
        kind: MailKind.notice,
        from: 'bori',
        titleKey: 'dress.mailTitle',
        bodyKey: got.any((d) => d.kind == DressKind.outfit)
            ? 'dress.mailBodyOutfit'
            : 'dress.mailBody',
        args: {'keeps': got.map((d) => d.nameKey).join(',')},
        at: now,
      ),
      notify: false,
    );
  }

  /// 쓰고 있는 배경 · 보드 세트 / 아이콘 테두리 (null = 원래 모습).
  String? get skin => _skin;
  String? get ring => _ring;
  void wearDress(DressKind kind, String? id) {
    if (id != null && !dress.contains('${kind.name}:$id')) return;
    if (kind == DressKind.set) {
      _skin = id;
    } else if (kind == DressKind.ring) {
      _ring = id;
    }
    _trace('dressUse', '${kind.name} ${id ?? '-'}');
    notifyListeners();
  }

  /// 메뉴 · 탭의 빨간 점: 받고 아직 못 본 것.
  bool dressDot([DressKind? kind]) => kind == null
      ? dressNew.isNotEmpty
      : dressNew.any((k) => k.startsWith('${kind.name}:'));
  void seeDress(DressKind kind) {
    final n = dressNew.length;
    dressNew.removeWhere((k) => k.startsWith('${kind.name}:'));
    if (dressNew.length != n) notifyListeners();
  }

  bool hasKeepsake(Keepsake k) => keepsakes.contains(k.key);

  /// 다음에 받을 기념품 (없으면 null).
  Keepsake? get nextKeepsake =>
      Renewal.keepsakes.where((k) => !hasKeepsake(k)).firstOrNull;

  /// 졸업 정원: 놓은 조각 · 랜드마크 · 배경.
  final List<FieldPiece> field = [];
  int? fieldLandmark;
  double fieldLandmarkX = FieldGarden.landmarkX;
  double fieldLandmarkY = FieldGarden.landmarkY;
  double fieldLandmarkScale = 1;
  String? fieldBg;

  /// 첫 재단장 뒤 열린다.
  bool get fieldOpen => renewCount > 1;

  // ---------------------------------------------------------------- 이번 주 주제

  /// 선물을 받은 마지막 주 · 지금까지 완성한 주제 수.
  int fieldThemeWeek = -1;
  int fieldThemesDone = 0;

  /// 새 주제를 보러 간 마지막 주. 첫 화면 화살표의 빨간 점은 한 주에 한 번만.
  int fieldThemeSeen = -1;

  /// 미리보기 · 시험용: 이 주의 주제로 본다.
  @visibleForTesting
  int? debugFieldWeek;

  /// 이번 주에 정해진 주제 (주 · id). 주 중간에 새 장식을 열어도 바뀌지 않는다.
  (int, String)? _fieldPick;

  /// 이번 주 주제 (정원이 안 열렸거나 아직 완성할 수 있는 주제가 없으면 null).
  FieldTheme? get fieldTheme {
    if (!fieldOpen) return null;
    final week = debugFieldWeek ?? Trips.weekOf(now);
    if (_fieldPick case (final w, final id) when w == week) {
      if (FieldThemes.byId(id) case final t?) return t;
    }
    final t = FieldThemes.of(week, {for (final o in fieldCatalog) o.def.id});
    if (t != null) _fieldPick = (week, t.id);
    return t;
  }

  /// 지금 정원에 놓인, 주제에 어울리는 조각 (놓은 순서대로).
  List<FieldPiece> fieldThemePieces(FieldTheme t) => [
    for (final p in field)
      if (t.fits(fieldDef(p.key)?.id ?? '')) p,
  ];

  /// 이번 주 선물을 받았는가.
  bool get fieldThemeClaimed => fieldThemeWeek >= Trips.weekOf(now);

  /// 아직 보러 가지 않은 이번 주 주제가 있는가.
  bool get fieldThemeNew =>
      fieldThemeSeen < Trips.weekOf(now) &&
      !fieldThemeClaimed &&
      fieldTheme != null;

  void seeFieldTheme() {
    if (!fieldThemeNew) return;
    fieldThemeSeen = Trips.weekOf(now);
    notifyListeners();
  }

  bool get fieldThemeReady {
    final t = fieldTheme;
    return t != null &&
        !fieldThemeClaimed &&
        fieldThemePieces(t).length >= FieldThemes.need;
  }

  /// 완성 선물 받기: 한 주에 한 번.
  Reward? claimFieldTheme() {
    if (!fieldThemeReady) return null;
    fieldThemeWeek = Trips.weekOf(now);
    fieldThemesDone++;
    _applyReward(FieldThemes.reward);
    _trace('field', 'theme ${fieldTheme?.id}');
    notifyListeners();
    return FieldThemes.reward;
  }

  /// 조각 키 → 그림 · 이름. 모르는 키면 null.
  DecorDef? fieldDef(String key) {
    final p = key.split(':');
    if (p.first == 'souv' && p.length == 2) {
      return DecorDef(key, '', 0.5, 0.5);
    }
    if (p.length != 3) return null;
    final slot = int.tryParse(p[2]);
    if (slot == null) return null;
    if (p.first == 'd') {
      final a = int.tryParse(p[1]);
      if (a == null || a < 0) return null;
      final d = Garden.areaAt(a).decor;
      return slot < d.length ? d[slot] : null;
    }
    if (p.first == 'e') {
      final d = EventGardens.of(p[1])?.area.decor;
      return d != null && slot < d.length ? d[slot] : null;
    }
    return null;
  }

  /// 놓을 수 있는 것: 한 번이라도 놓은 구역 장식 · 이벤트 정원 장식 · 기념품. 같은 그림은 하나만.
  List<FieldOption> get fieldCatalog {
    final out = <FieldOption>[];
    final seen = <String>{};
    void add(String key, DecorDef? d, int style) {
      if (d == null || !seen.add(d.id)) return;
      out.add(FieldOption(key, d, style));
    }

    int bestStyle(int a, int slot) {
      var best = decorStyle['$a:$slot'] ?? 0;
      for (var st = 1; st < Garden.styles; st++) {
        if (best == 0 && ownedStyles.contains('$a:$slot:$st')) best = st;
      }
      return best;
    }

    for (final k in Renewal.keepsakes) {
      if (k.kind == KeepsakeKind.souvenir && hasKeepsake(k)) {
        add(k.piece, fieldDef(k.piece), 0);
      }
    }
    for (final sv in souvenirs) {
      add('souv:$sv', fieldDef('souv:$sv'), 0);
    }
    for (var a = 0; a <= areaTop; a++) {
      final n = Garden.areaAt(a).decor.length;
      for (var i = 0; i < n; i++) {
        final ever = a < areaTop || isPlaced(a, i);
        if (ever) add('d:$a:$i', fieldDef('d:$a:$i'), bestStyle(a, i));
      }
    }
    for (final g in EventGardens.all) {
      for (final i in eventPlaced(g.event)) {
        add('e:${g.event}:$i', fieldDef('e:${g.event}:$i'), 0);
      }
    }
    return out;
  }

  /// 세울 수 있는 랜드마크: 기념품 랜드마크 (음수 번호) · 지은 구역 (같은 랜드마크는 하나만).
  List<int> get fieldLandmarks {
    final seen = <String>{};
    return [
      for (final k in Renewal.keepsakes)
        if (k.kind == KeepsakeKind.landmark && hasKeepsake(k)) k.landmarkCode,
      ...<int>[
        for (final e in landmarks.entries)
          if (e.value >= 1 &&
              Landmarks.idOf(e.key) != null &&
              seen.add(Landmarks.idOf(e.key)!))
            e.key,
      ]..sort(),
    ];
  }

  /// 고를 수 있는 배경: 지나온 구역 · 꾸민 이벤트 정원 · 5회차 기념품 사진관.
  List<String> get fieldBgs {
    final out = <String>[];
    for (final k in Renewal.keepsakes) {
      if (k.kind == KeepsakeKind.background && hasKeepsake(k)) out.add(k.id);
    }
    for (var a = 0; a <= areaTop; a++) {
      final id = Garden.areaAt(a).id;
      if (!out.contains(id)) out.add(id);
    }
    for (final g in EventGardens.all) {
      if (eventPlaced(g.event).isNotEmpty) out.add(g.id);
    }
    return out;
  }

  String get fieldBgNow {
    if (_fieldGuest) return fieldBg ?? Garden.areaAt(0).id;
    final bgs = fieldBgs;
    final b = fieldBg;
    if (b != null && bgs.contains(b)) return b;
    return bgs.contains('renew_studio') ? 'renew_studio' : Garden.areaAt(0).id;
  }

  /// 정원 씬이 그리는 졸업 정원 모양.
  AreaDef get fieldArea => AreaDef(
    fieldBgNow,
    '',
    0xFFE9F2DA,
    0xFFF4F8EA,
    [
      for (final p in field)
        DecorDef(fieldDef(p.key)?.id ?? p.key, '', p.x, p.y, scale: p.scale),
    ],
    landmarkX: fieldLandmarkX,
    landmarkY: fieldLandmarkY,
    landmarkScale: fieldLandmarkScale,
  );

  bool fieldHas(String key) => field.any((p) => p.key == key);

  /// 조각 놓기: 비어 있는 첫 자리에. 꽉 찼거나 이미 놓았으면 false.
  bool fieldAdd(FieldOption o) {
    if (!fieldOpen || field.length >= FieldGarden.maxPieces) return false;
    if (fieldHas(o.key)) return false;
    final spot = FieldGarden.spots.firstWhere(
      (s) => !field.any(
        (p) => (p.x - s.$1).abs() < 0.05 && (p.y - s.$2).abs() < 0.05,
      ),
      orElse: () => FieldGarden.spots.first,
    );
    field.add(FieldPiece(o.key, o.style, spot.$1, spot.$2));
    _trace('field', 'add ${o.key}');
    notifyListeners();
    return true;
  }

  void fieldMove(int i, double x, double y) {
    if (i < 0 || i >= field.length) return;
    final (px, py) = fieldAt(x, y);
    field[i]
      ..x = px
      ..y = py;
    notifyListeners();
  }

  /// 조각 · 랜드마크를 놓을 수 있는 자리로 당긴 값.
  static (double, double) fieldAt(double x, double y) => (
    x.clamp(FieldGarden.minX, FieldGarden.maxX).toDouble(),
    y.clamp(FieldGarden.minY, FieldGarden.maxY).toDouble(),
  );
  static (double, double) fieldLandmarkAt(double x, double y) => (
    x.clamp(0.15, 0.85).toDouble(),
    y.clamp(FieldGarden.minY + 0.1, FieldGarden.maxY).toDouble(),
  );

  /// 크기 바꾸기 (D-386). [i] 가 -1 이면 랜드마크.
  void fieldResize(int i, double scale) {
    if (i == -1) {
      fieldLandmarkScale = scale
          .clamp(FieldGarden.lmMinScale, FieldGarden.lmMaxScale)
          .toDouble();
    } else if (i >= 0 && i < field.length) {
      field[i].scale = FieldPiece.clampScale(scale);
    } else {
      return;
    }
    notifyListeners();
  }

  /// 친구에게서 받은 모습을 보여 주는 일회용 정원.
  bool _fieldGuest = false;

  /// 친구 구경용 한 줄 (D-386): '배경;랜드마크,레벨,x,y,크기;조각,디자인,x,y,크기;…'. 비었으면 ''.
  /// 대표 정원을 골랐으면 맨 앞에 'h,정원 번호,칸마다 디자인(빈칸 -),랜드마크 레벨;' (D-387).
  String get fieldShare {
    final home = showcaseArea, first = StringBuffer();
    if (home != null && showcaseAllowed(home)) {
      final n = home == FieldGarden.view ? 0 : Garden.areaAt(home).decor.length;
      first.write('h,$home,');
      for (var i = 0; i < n; i++) {
        first.write(isPlaced(home, i) ? styleOf(home, i) : '-');
      }
      final lv = home < EventGardens.viewBase ? landmarkLevel(home) : 0;
      first.write(',${lv > 0 ? landmarkLook(home) : 0};');
    }
    return '$first$_fieldPieces';
  }

  String get _fieldPieces {
    if (!fieldOpen || (field.isEmpty && fieldLandmark == null)) return '';
    String n(double x, double y, double s) =>
        '${(x * 1000).round()},${(y * 1000).round()},${(s * 100).round()}';
    final lm = fieldLandmark;
    return [
      fieldBgNow,
      lm == null
          ? ''
          : '$lm,${lm < 0 ? 1 : landmarkLook(lm)},'
                '${n(fieldLandmarkX, fieldLandmarkY, fieldLandmarkScale)}',
      for (final p in field) '${p.key},${p.style},${n(p.x, p.y, p.scale)}',
    ].join(';');
  }

  /// [fieldShare] 를 읽어 놓는다. 남이 쓴 값이라 모르는 것 · 이상한 값은 버린다. 보여 줄 것이 있으면 true.
  bool loadFieldShare(String text) {
    _fieldGuest = true;
    field.clear();
    fieldLandmark = null;
    showcaseArea = null;
    if (text.length > 700) return false;
    final rows = text.split(';');
    if (rows.first.startsWith('h,')) _loadHome(rows.removeAt(0).split(','));
    if (rows.length < 2) {
      if (showcaseArea == FieldGarden.view) showcaseArea = null;
      return showcaseArea != null;
    }
    final known =
        Renewal.keepsakes.any((k) => k.id == rows[0]) ||
        EventGardens.all.any((g) => g.id == rows[0]) ||
        Garden.areas.any((a) => a.id == rows[0]);
    fieldBg = known ? rows[0] : null;
    (double, double, double)? at(List<String> c) {
      final v = [for (final e in c.skip(2)) int.tryParse(e)];
      if (v.length != 3 || v.contains(null)) return null;
      return (v[0]! / 1000, v[1]! / 1000, v[2]! / 100);
    }

    final l = rows[1].split(',');
    final code = int.tryParse(l.first),
        lv = l.length > 1 ? int.tryParse(l[1]) : null;
    if (code != null && code > -100 && code < 500 && lv != null) {
      if (at(l) case (final x, final y, final s)) {
        fieldLandmark = code;
        if (code >= 0) landmarks[code] = lv.clamp(1, 99);
        fieldMoveLandmark(x, y);
        fieldResize(-1, s);
      }
    }
    for (final r in rows.skip(2).take(FieldGarden.maxPieces)) {
      final c = r.split(',');
      final style = c.length > 1 ? int.tryParse(c[1]) : null;
      if (style == null || style < 0 || style >= Garden.styles) continue;
      if (fieldDef(c.first) == null || fieldHas(c.first)) continue;
      if (at(c) case (final x, final y, final s)) {
        field.add(FieldPiece(c.first, style, 0, 0, FieldPiece.clampScale(s)));
        fieldMove(field.length - 1, x, y);
      }
    }
    final shown = field.isNotEmpty || fieldLandmark != null;
    if (!shown && showcaseArea == FieldGarden.view) showcaseArea = null;
    return shown || showcaseArea != null;
  }

  /// 친구가 고른 대표 정원: 놓은 칸과 디자인.
  void _loadHome(List<String> c) {
    final view = c.length == 4 ? int.tryParse(c[1]) : null;
    if (view == null) return;
    if (view == FieldGarden.view) {
      showcaseArea = view;
      return;
    }
    final ev = EventGardens.isView(view) ? EventGardens.byView(view) : null;
    if (ev == null && (view < 0 || view > currentArea)) return;
    final n = Garden.areaAt(view).decor.length;
    final on = <int>{};
    for (var i = 0; i < n && i < c[2].length; i++) {
      final style = int.tryParse(c[2][i]);
      if (style == null) continue;
      on.add(i);
      if (style > 0 && style < Garden.styles) decorStyle['$view:$i'] = style;
    }
    if (on.isEmpty) return;
    if (ev != null) eventGardens[ev.event] = on;
    final lv = int.tryParse(c[3]) ?? 0;
    if (ev == null && lv > 0) landmarks[view] = lv.clamp(1, 99);
    showcaseArea = view;
  }

  void fieldRemove(int i) {
    if (i < 0 || i >= field.length) return;
    field.removeAt(i);
    notifyListeners();
  }

  void setFieldLandmark(int? area) {
    if (area != null && !fieldLandmarks.contains(area)) return;
    fieldLandmark = area;
    notifyListeners();
  }

  void fieldMoveLandmark(double x, double y) {
    final (px, py) = fieldLandmarkAt(x, y);
    fieldLandmarkX = px;
    fieldLandmarkY = py;
    notifyListeners();
  }

  void setFieldBg(String id) {
    if (!fieldBgs.contains(id)) return;
    fieldBg = id;
    notifyListeners();
  }

  // ---------------------------------------------------------------- 이벤트 정원 (D-240)

  /// 지금 꾸밀 수 있는 이벤트 정원 (이달 이벤트 + 레벨).
  EventGardenDef? get eventGardenOpen {
    if (level < EventGardens.minLevel) return null;
    final g = EventGardens.forEvent(currentEvent);
    return g != null && EventGardens.ready(g) ? g : null;
  }

  Set<int> eventPlaced(String event) => eventGardens[event] ?? const {};

  /// 지난 정원까지 모든 이벤트 정원 장식 매력.
  double get eventGardenCharm =>
      eventGardens.values.fold(0, (a, s) => a + s.length) * EventGardens.charm;

  /// 이벤트 정원 장식 값의 기준: 앞 장식을 놓은 날의 하루 별 수입 (첫 장식은 정원을 처음 연 날).
  /// 별을 적게 버는 날이 이어지면 따라 내려가고, 다음 장식 전에는 오르지 않는다 → 누구나 하루 한 개쯤 (D-355).
  final Map<String, int> eventCostBase = {};

  /// 최근에 며칠에 하루꼴로 놀았는지 (1 ~ 3). 주말에만 오는 사람의 '논 날 평균'은 달력 하루보다 커서,
  /// 별이 모두 이벤트 정원에 묶였다 (D-433).
  double get _playSpan {
    final today = _dayKey(now);
    final days = [
      for (final k in starDays.keys)
        if (k != today) k,
    ]..sort(_dayCmp);
    if (days.isEmpty) return 1;
    return (_daysBetween(days.first, today) / days.length).clamp(1.0, 3.0);
  }

  /// 새 정원이나 모두의 꽃이 남아 있는 동안은 이벤트 정원이 하루 수입보다 많이 붙잡지 않는다 (D-433).
  double get _eventShare {
    final s = EventGardens.shareOf(renewCount);
    return bloom >= Bloom.waters ? s : min(s, 1);
  }

  int get _eventDayStars => (dailyStarIncome / _playSpan * _eventShare).round();

  int get _eventBaseNow {
    final base = EventGardens.baseOf(_eventDayStars, saved: stars);
    // 본 정원의 다음 장식보다 조금 싸게 (D-475, 사용자 제안). 그래도 제 값의 [Tuning.eventLow] 밑으로는 내리지 않는다:
    // 재단장 직후에는 본 정원 장식이 아주 싸서 하루 만에 다 꾸미게 된다. 첫 회차는 이미 싼 값 그대로
    final home = nextDecorCost;
    if (home == null || renewCount <= 1) return base;
    final under = (home * EventGardens.underHome / EventGardens.step).floor();
    return min(base, max((base * Tuning.eventLow).round(), under));
  }

  int eventBase(String event) {
    final base = eventCostBase.putIfAbsent(event, () => _eventBaseNow);
    return eventCostBase[event] = min(base, _eventBaseNow);
  }

  /// 이벤트 정원 장식 값 (어느 자리든 같다).
  int eventDecorCost(String event) {
    final n = eventPlaced(event).length;
    return n < EventGardens.count ? EventGardens.costAt(eventBase(event)) : 0;
  }

  bool canPlaceEvent(String event, int slot) {
    final g = eventGardenOpen;
    if (g == null || g.event != event) return false;
    if (eventPlaced(event).contains(slot)) return false;
    if (slot < 0 || slot >= g.decor.length) return false;
    return stars >= eventDecorCost(event);
  }

  /// 이벤트 정원을 다 꾸몄는지.
  bool eventDone(String event) =>
      eventPlaced(event).length >= EventGardens.count;

  /// 이달 이벤트 정원이 아직 덜 꾸며졌으면 그 정원 (메인 화면 기본 정원이 이것으로 바뀐다).
  /// 그달 큰 알림을 본 뒤부터 (튜토리얼 · 첫 장식 중인 새 유저의 정원이 갑자기 바뀌지 않게).
  EventGardenDef? get eventGardenActive {
    final g = eventGardenOpen;
    return g != null &&
            !eventDone(g.event) &&
            eventStorySeen.contains('${g.event}:notice')
        ? g
        : null;
  }

  /// 정원 창에서 넘겨 볼 수 있는 이벤트 정원: 이달 정원 + 한 번이라도 꾸민 지난 정원.
  List<EventGardenDef> get eventGardensVisible => [
    for (final g in EventGardens.all)
      if (EventGardens.ready(g) &&
          (eventGardenOpen?.event == g.event ||
              eventPlaced(g.event).isNotEmpty))
        g,
  ];

  /// 넘겨 볼 수 있는 정원 순서: 지난 구역 … 지금 구역, 이벤트 정원들, 졸업 정원(맨 끝).
  List<int> get gardenViews => [
    for (var a = 0; a <= currentArea; a++) a,
    for (final g in eventGardensVisible) g.view,
    if (fieldOpen) FieldGarden.view,
  ];

  /// 이 구역(정원 창 번호)에 지금 장식을 놓을 수 있는 곳인지: 지금 구역 · 이달 이벤트 정원.
  bool editable(int area) =>
      area == currentArea ||
      (EventGardens.isView(area) &&
          eventGardenOpen?.view == area &&
          !eventDone(eventGardenOpen!.event));

  /// 구역 번호 기준 장식 값 · 놓기 (정원 씬 · 정원 창이 쓴다).
  int slotCost(int area, int slot) {
    final g = EventGardens.byView(area);
    return g != null ? eventDecorCost(g.event) : decorCost(slot);
  }

  bool lockedAt(int area) => !EventGardens.isView(area) && areaLocked;

  /// 지금 바로 살 수 있는 새 장식 (D-386): 꾸미는 중인 이벤트 정원이 먼저 (D-472), 다음이 지금 구역. 가장 싼 것.
  ({int area, int slot})? get decorReady {
    for (final area in [
      ?eventGardenActive?.view,
      currentArea,
      ?eventGardenOpen?.view,
    ]) {
      if (!editable(area)) continue;
      int? best;
      for (var i = 0; i < Garden.areaAt(area).decor.length; i++) {
        if (isPlaced(area, i) || lockedAt(area) || !canPlaceAt(area, i)) {
          continue;
        }
        if (best == null || slotCost(area, i) < slotCost(area, best)) best = i;
      }
      if (best != null) return (area: area, slot: best);
    }
    return null;
  }

  bool canPlaceAt(int area, int slot) {
    final g = EventGardens.byView(area);
    return g != null ? canPlaceEvent(g.event, slot) : canPlace(slot);
  }

  bool placeAt(int area, int slot) {
    final g = EventGardens.byView(area);
    return g != null ? placeEventDecor(g.event, slot) : placeDecor(slot);
  }

  /// 메인 화면 정원 창을 이벤트 정원으로 넘긴다.
  void showEventGarden(String event) {
    final g = EventGardens.of(event);
    if (g == null) return;
    _events.add(ViewAreaEvent(g.view));
    notifyListeners();
  }

  bool placeEventDecor(String event, int slot) {
    if (!canPlaceEvent(event, slot)) return false;
    final cost = eventDecorCost(event);
    stars -= cost;
    final set = eventGardens.putIfAbsent(event, () => <int>{})..add(slot);
    final g = EventGardens.of(event)!;
    _trace('eventDecor', '${g.code} $slot $cost');
    // 다음 장식 값은 지금 별 수입으로 다시 (D-355). 두 정원 어디든 꾸몄으면 '이틀째 못 놓음' 이 아니다
    eventCostBase[event] = _eventBaseNow;
    _lastDecorAt = now;
    final done = set.length == EventGardens.count;
    _events.add(EventDecorEvent(g, slot, done: done));
    if (done) {
      final def = EventPass.byId(event);
      if (def != null) addCard(PhotoCards.eventGarden(def), 'card.src.garden');
    }
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- 도감 줄 (D-158)

  bool _bookOpen(Chain c) =>
      Chains.ready(c) && (c == Chain.flower || isUnlocked(Feature.snack));

  /// 줄 [row](0~5)의 단계를 모두 찾았는지
  bool bookRowDone(Chain c, int row) =>
      _bookOpen(c) && (highest[c] ?? 1) >= (row + 1) * BookRows.per;
  bool bookRowClaimed(Chain c, int row) =>
      bookRowsClaimed.contains('${c.name}:$row');
  bool bookRowClaimable(Chain c, int row) =>
      bookRowDone(c, row) && !bookRowClaimed(c, row);
  int get bookRowsTotal =>
      Chain.values.where(Chains.ready).length * BookRows.rows;
  int get bookRowsDoneCount => [
    for (final c in Chain.values.where(Chains.ready))
      for (var r = 0; r < BookRows.rows; r++)
        if (bookRowDone(c, r)) 1,
  ].length;
  int get claimableBookRows => [
    for (final c in Chain.values.where(Chains.ready))
      for (var r = 0; r < BookRows.rows; r++)
        if (bookRowClaimable(c, r)) 1,
  ].length;

  /// 줄 보상으로 늘어난 반짝 선물 확률 (받은 20 · 25 · 30줄)
  double bookSpark(Chain c) {
    var n = 0;
    for (var r = BookRows.sparkFrom; r < BookRows.rows; r++) {
      if (bookRowClaimed(c, r)) n++;
    }
    return n * BookRows.spark;
  }

  /// 줄 보상 받기. 받은 다이아 수 (못 받으면 0)
  int claimBookRow(Chain c, int row) {
    if (!bookRowClaimable(c, row)) return 0;
    bookRowsClaimed.add('${c.name}:$row');
    final g = BookRows.gems[row];
    gems += g;
    _trace('bookRow', '${c.name},$row');
    notifyListeners();
    return g;
  }

  /// 받을 수 있는 줄을 모두 받는다 (시뮬 · 테스트용)
  int claimAllBookRows() {
    var sum = 0;
    for (final c in Chain.values.where(Chains.ready)) {
      for (var r = 0; r < BookRows.rows; r++) {
        sum += claimBookRow(c, r);
      }
    }
    return sum;
  }

  // ---------------------------------------------------------------- 오늘의 시장

  bool get dailyShopOpen => level >= DailyShop.unlockLevel;

  /// 오늘의 시장: ① 무료 선물 하나 ② 부탁 도우미(지금 부탁 아이템의 한 단계 아래) ③④ 부탁 단계 근처 아이템.
  /// 낮은 단계만 팔던 때는 바구니 탭보다 나을 게 없어서, 진행에 실제로 도움이 되는 것을 판다.
  List<ShopOffer> get offers {
    final k = _dayKey(now);
    // 예전 저장(다이아 · 광고 칸이 없던 목록)도 한 번 새로 만든다
    if (k != _offersDay || !_offers.any((o) => o.kind >= 3)) {
      // 같은 날 다시 만들 때(예전 저장 옮기기) 이미 받은 무료 선물은 그대로 받은 것으로
      final freeTaken =
          k == _offersDay && _offers.any((o) => o.kind == 1 && o.sold);
      _offersDay = k;
      final chains = availableChains;
      Chain pick() => chains[_rng.nextInt(chains.length)];
      final center = orderCenter.round();
      ShopOffer at(Chain c, int up, int price, {int kind = 0}) => ShopOffer(
        c,
        min(Chains.maxLevel(c), spawnLevelOf(c) + up),
        price,
        kind: kind,
      );
      final list = <ShopOffer>[at(pick(), min(3, 1 + level ~/ 6), 0, kind: 1)];
      final pending = [
        for (final o in orders)
          if (!canDeliver(orders.indexOf(o)) && relLevel(o.chain, o.level) >= 3)
            o,
      ];
      if (pending.isNotEmpty) {
        final o = pending[_rng.nextInt(pending.length)];
        list.add(
          ShopOffer(
            o.chain,
            o.level - 1,
            DailyShop.price(o.chain, o.level - 1, level, rankBonus(o.chain)),
            kind: 2,
          ),
        );
      }
      while (list.length < DailyShop.slots) {
        final c = pick();
        final l = max(
          spawnLevelOf(c) + 1,
          levelAtRank(c, center - 2 + _rng.nextInt(2)),
        ).clamp(1, Chains.maxLevel(c));
        list.add(ShopOffer(c, l, DailyShop.price(c, l, level, rankBonus(c))));
      }
      // 고단계 두 칸: 다이아로 사기 · 광고 보고 받기
      list.add(at(pick(), Gems.marketGemLevelUp, Gems.marketGemPrice, kind: 3));
      list.add(at(pick(), Gems.marketAdLevelUp, 0, kind: 4));
      if (freeTaken) list.first.sold = true;
      _offers = list;
    }
    return _offers;
  }

  /// 오늘의 무료 선물을 아직 안 받았다 (상점 빨간 점).
  bool get freeOfferReady =>
      dailyShopOpen && offers.any((o) => o.kind == 1 && !o.sold);

  // ---------------------------------------------------------------- 상점 빨간 점 (D-062)
  // 장르 보편 방식: 다이아(유료 재화) · 결제 상품은 점을 띄우지 않는다.
  // 무료 · 광고로 받을 수 있는 것은 늘, 코인으로 살 수 있는 시장 물건은 그날 상점을 열어 보기 전까지만.

  /// 이 시장 물건에 점: 무료 · 광고(남은 횟수) · 코인으로 지금 살 수 있음. 판이 가득하면 못 받으니 없음.
  bool offerDot(ShopOffer o) {
    if (o.sold || boardFull || !dailyShopOpen) return false;
    return switch (o.kind) {
      1 => true,
      4 => canWatchAd(AdKind.market),
      3 => false, // 다이아
      _ => coins >= o.price,
    };
  }

  /// 무료 · 광고로 받을 것 (늘 점).
  bool get shopFreeDot =>
      gemAdAvailable ||
      offers.any((o) => (o.kind == 1 || o.kind == 4) && offerDot(o));

  /// 코인으로 살 수 있는 시장 물건 (그날 상점을 열어 보면 꺼짐).
  bool get shopCoinDot =>
      _shopSeenDay != _dayKey(now) &&
      offers.any((o) => o.kind != 1 && o.kind != 4 && offerDot(o));

  bool get shopDot => shopFreeDot || shopCoinDot;

  String _shopSeenDay = '';
  void markShopSeen() {
    final k = _dayKey(now);
    if (_shopSeenDay == k) return;
    _shopSeenDay = k;
    notifyListeners();
  }

  /// 판에 빈칸이 있는지.
  bool get hasEmptyCell => _emptyCell != null;

  /// [expect]: 화면에서 고른 그 상품 (그 사이 날이 바뀌어 목록이 새로 바뀌었으면 사지 않는다, D-140).
  BuyResult buyOffer(int i, {bool adWatched = false, ShopOffer? expect}) {
    if (i < 0 || i >= offers.length) return BuyResult.sold;
    var o = offers[i];
    if (expect != null && !identical(o, expect)) {
      // 광고를 보는 사이 자정이 지나 진열이 바뀌었다: 보던 물건을 그대로 준다
      if (!adWatched || expect.kind != 4) return BuyResult.sold;
      o = expect;
    }
    if (o.sold) return BuyResult.sold;
    if (o.kind == 4 && !adWatched) return BuyResult.needAd;
    if (o.kind == 3 ? gems < o.price : (o.kind != 4 && coins < o.price)) {
      return o.kind == 3 ? BuyResult.noGems : BuyResult.noCoins;
    }
    final cell = _emptyCell;
    if (cell == null) return BuyResult.noSpace;
    if (o.kind == 3) {
      _spendGems(o.price, 'market');
    } else if (o.kind != 4) {
      coins -= o.price;
    }
    o.sold = true;
    board[cell] = Item(_nextId++, o.chain, o.level);
    _bump(Stat.shopBuys);
    _trace('buy', '${o.chain.name},${o.level},${o.price.round()},${o.kind}');
    notifyListeners();
    return BuyResult.ok;
  }

  // ---------------------------------------------------------------- 다이아

  /// 결제 · 보상으로 받은 다이아.
  /// 다이아 팩 결제 완료: 그 팩을 처음 사면 2배. 받은 다이아 수를 돌려준다.
  /// 마지막 결제로 준 다이아 (환불 기록용).
  int lastPurchaseGems = 0;

  /// 이미 되돌린 주문번호 (두 번 되돌리지 않게).
  final Set<String> revokedOrders = {};

  /// 이 저장에 들어 있는 결제들 (D-341, PaidJournal 이 빠진 결제를 찾는 데 쓴다).
  final Set<String> paidIds = {};

  /// 불러온 저장이 [paidIds] 를 적는 버전에서 온 것인가.
  bool paidKnown = true;

  /// 지급하기 직전에 적는다. 이미 있으면 false.
  bool notePaid(String id) {
    if (!paidIds.add(id)) return false;
    while (paidIds.length > 60) {
      paidIds.remove(paidIds.first);
    }
    return true;
  }

  /// 결제는 됐는데 불러온 저장에 없던 것을 다시 준다 (화면 연출 없이).
  void regrantPaid(String id, String product, {int gems = 0, String? event}) {
    if (!notePaid(id)) return;
    if (product == Starter.productId) {
      if (!grantStarter()) {
        purchaseCount++;
        grantGemsInstead(Starter.gems * 2);
      }
    } else if (product == Offers.piggy) {
      if (grantPiggy() <= 0) grantGemsInstead(max(gems, Piggy.minBreak));
    } else if (product == Offers.passMonth) {
      grantPassMonth();
    } else if (Offers.isEventPass(product)) {
      if (event != null && event == currentEvent?.id) {
        grantEventPass(duo: product == Offers.eventPassDuo);
        if (id.startsWith('GPA.')) notePassOrder(id);
      } else {
        purchaseCount++;
        grantGemsInstead(product == Offers.eventPassDuo ? duoGemsInstead : 430);
      }
    } else if (product == Offers.energy) {
      grantEnergyBundle();
    } else if (product == Offers.milestone) {
      grantMilestone();
    } else {
      purchaseCount++;
      boughtPacks.add(product);
      grantGems(gems);
    }
    _trace('regrant', '$product $id');
  }

  /// 이벤트 패스 주문번호 → 이벤트 (환불 때 그 달 패스만 거두려고, D-341).
  final Map<String, String> passOrders = {};
  void notePassOrder(String orderId) {
    final id = eventId;
    if (id != null && hasEventPass) passOrders[orderId] = id;
  }

  /// 끝난 이벤트에서 패스 보상을 몇 칸까지 받았나 (끝난 뒤 환불되면 되돌리려고).
  final Map<String, int> passSteps = {};

  /// 환불이 이만큼 쌓이면 결제를 막는다 (D-068: 악용 방지, 문의로 풀어 준다).
  static const int refundBlockAfter = 2;
  bool get purchaseBlocked => revokedOrders.length >= refundBlockAfter;

  /// 환불된 결제 되돌리기 (D-066): 새싹 정원 → 정원 패스 · 계절 효과 · 의상 · 보관 부스트 회수 + 다이아,
  /// 다이아 팩 → 준 다이아. 이미 써서 모자라면 다이아가 마이너스(빚)가 되고, 0 이상이 될 때까지
  /// 다이아로 사는 것은 모두 막힌다 (D-067, 장르 관행). 되돌렸으면 true.
  bool revokePurchase(String orderId, String product, int gemsGiven) {
    if (!revokedOrders.add(orderId)) return false;
    if (product == Starter.productId) {
      // 따로 산 30일은 남긴다 (예전 묶음은 날수가 달랐으니, 산 적이 없으면 통째로)
      if (passMonths > 0) {
        _takePass(Starter.pass);
      } else {
        passUntil = null;
      }
      effects.remove(Starter.effect);
      if (effectOn == Starter.effect) effectOn = null;
      final o = '${Starter.outfitFriend}:${Starter.outfit}';
      ownedOutfits.remove(o);
      if (outfits[Starter.outfitFriend] == Starter.outfit) {
        outfits.remove(Starter.outfitFriend);
      }
      final given = starterMore ? Starter.boosts : Starter.boostsBefore;
      for (final e in given.entries) {
        final left = (boostTokens[e.key] ?? 0) - e.value.inMinutes;
        if (left > 0) {
          boostTokens[e.key] = left;
        } else {
          boostTokens.remove(e.key);
        }
      }
      _clampBoostSeen();
      gems -= gemsGiven > 0 ? gemsGiven : Starter.gems;
    } else if (product == Offers.passMonth) {
      _takePass(Offers.passMonthTime);
      passMonths = max(0, passMonths - 1);
    } else if (Offers.isEventPass(product) && gemsGiven == 0) {
      // 패스 회수 (D-140): 받은 프리미엄 다이아 · 부스트 · 의상도.
      // 그 결제가 산 달의 것만 (D-341: 지금 이벤트 것을 거둬 1월 환불에 2월 패스가 사라졌다).
      // 어느 달인지 모르는 예전 결제는 주인을 모르는 패스 가운데 가장 나중 것
      final id =
          passOrders.remove(orderId) ??
          eventPasses.where((e) => !passOrders.containsValue(e)).lastOrNull;
      if (id != null && eventPasses.remove(id)) {
        final def = EventPass.byId(id);
        final now = id == eventId;
        final claimed = now
            ? eventClaimedPrem.toList()
            : [for (var i = 0; i < (passSteps.remove(id) ?? 0); i++) i];
        // 끝난 이벤트인데 몇 칸 받았는지 모르면 의상만
        if (!now && claimed.isEmpty) claimed.add(EventPass.premium.length - 1);
        for (final i in claimed) {
          if (i >= EventPass.premium.length) continue;
          final r = EventPass.premium[i];
          final n = rewardAmount(r);
          switch (r.kind) {
            case RewardKind.gems:
              gems -= n;
            case RewardKind.boostCoins:
              _takeBoost(BoostKind.coins, n);
            case RewardKind.boostEnergy:
              _takeBoost(BoostKind.energy, n);
            case RewardKind.boostLucky:
              _takeBoost(BoostKind.lucky, n);
            case RewardKind.finale when def != null:
              final o = '${def.friend}:${def.outfit}';
              ownedOutfits.remove(o);
              if (outfits[def.friend] == def.outfit) outfits.remove(def.friend);
            default:
              break;
          }
        }
        if (now) eventClaimedPrem.clear();
      }
    } else if (product == Offers.energy) {
      gems -= gemsGiven > 0 ? gemsGiven : EnergyBundle.gems;
      energy = max(0, energy - EnergyBundle.energy);
      _takeBoost(BoostKind.energy, EnergyBundle.boost.inMinutes);
    } else if (product == Offers.milestone) {
      gems -= gemsGiven > 0 ? gemsGiven : MilestoneBundle.gems;
      energy = max(0, energy - MilestoneBundle.energy);
      _takeBoost(BoostKind.coins, MilestoneBundle.boost.inMinutes);
    } else {
      final p = Gems.pack(product);
      gems -= gemsGiven > 0 ? gemsGiven : (p?.gems ?? 0);
    }
    _trace('revoke', '$product $orderId');
    notifyListeners();
    return true;
  }

  /// 부스트 남은 분 줄이기 (환불 회수).
  void _takeBoost(BoostKind k, int minutes) {
    final left = (boostTokens[k] ?? 0) - minutes;
    if (left > 0) {
      boostTokens[k] = left;
    } else {
      boostTokens.remove(k);
    }
    _clampBoostSeen();
  }

  int grantGemPack(GemPack p) {
    purchaseCount++;
    final n = p.gems * (firstPackBonus(p) ? Gems.firstBuyMultiplier : 1);
    lastPurchaseGems = n;
    boughtPacks.add(p.id);
    _trace('gemPack', '${p.id} +$n');
    grantGems(n);
    return n;
  }

  void grantGems(int n) {
    if (n <= 0) return;
    gems += n;
    _trace('gems', '+$n');
    notifyListeners();
  }

  bool _spendGems(int n, [String what = 'other']) {
    if (gems < n) return false;
    gems -= n;
    _bump(Stat.gemsSpent, n);
    _trace('gems', '-$n $what');
    _events.add(GemsSpentEvent(n, what));
    return true;
  }

  int get refillCost => Gems.refillCost(_gemRefillsToday);

  /// 다이아로 에너지 100 충전 (상한을 넘어도 된다).
  bool buyEnergyRefill() {
    _rollAdDay();
    if (!_spendGems(refillCost, 'energy_refill')) return false;
    _gemRefillsToday++;
    energy += Gems.refillEnergy;
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- 쪽지

  /// 쪽지함에 보이는 쪽지. 아직 안 연 환영 선물은 정원의 상자에서만 받는다 (D-461).
  List<Mail> get inbox => [
    for (final m in mail)
      if (m.claimed || !m.id.startsWith('beginner-')) m,
  ];
  int get unreadMail => inbox.where((m) => !m.claimed).length;

  void addMail(Mail m, {bool notify = true}) {
    if (mail.any((x) => x.id == m.id)) return;
    mail.insert(0, m);
    _events.add(MailEvent(m));
    // 오래된 받은 쪽지부터 정리
    while (mail.length > MailConfig.keep) {
      final i = mail.lastIndexWhere((x) => x.claimed);
      if (i < 0) break;
      mail.removeAt(i);
    }
    if (notify) notifyListeners();
  }

  /// 쪽지 열기 · 보상 받기. 받은 보상을 돌려준다.
  /// 보상 없는 쪽지를 열어 봤다 (읽음).
  void readMail(String id) {
    final m = mail.where((x) => x.id == id).firstOrNull;
    if (m == null || m.claimed || m.hasReward) return;
    m.claimed = true;
    m.readAt = now;
    notifyListeners();
  }

  /// 쪽지 지우기: 안 받은 보상은 먼저 받고(읽음 → 받기 → 지우기) 지운다. 지운 수 · 받은 보상.
  ({int count, Reward reward}) deleteMail(Iterable<String> ids) {
    final set = ids.toSet();
    var c = 0, e = 0, st = 0, g = 0;
    for (final m
        in mail.where((x) => set.contains(x.id) && !x.claimed).toList()) {
      final r = claimMail(m.id);
      if (r == null) continue;
      c += r.coins;
      e += r.energy;
      st += r.stars;
      g += r.gems;
    }
    final before = mail.length;
    mail.removeWhere((m) => set.contains(m.id));
    final n = before - mail.length;
    if (n > 0) notifyListeners();
    return (count: n, reward: Reward(coins: c, energy: e, stars: st, gems: g));
  }

  /// 읽은 지 [MailConfig.keepRead] 지난 쪽지를 지운다 (오래된 것부터).
  void _expireMail() {
    final cut = now.subtract(MailConfig.keepRead);
    mail.removeWhere((m) => m.claimed && (m.readAt ?? m.at).isBefore(cut));
  }

  /// 새 버전으로 처음 열었을 때 업데이트 안내 쪽지 (그 버전의 바뀐 점 + 작은 선물). 한 번만.
  bool addUpdateMail(int versionCode, String versionName) {
    final id = 'update-$versionCode';
    if (versionCode <= 0 ||
        mail.any((m) => m.id == id) ||
        _updateSeen >= versionCode) {
      return false;
    }
    // 처음 설치한 사람(진행이 거의 없음)에게는 '업데이트' 안내를 보내지 않는다
    final fresh = _updateSeen == 0 && level <= 1;
    // 같은 버전을 다시 올린 빌드(버전 코드만 다름)면 먼저 온 안내로 충분하다 (글은 새 빌드 것이 보인다)
    final same = mail.any(
      (m) => m.id.startsWith('update-') && m.args['version'] == versionName,
    );
    final (name, from) = MailConfig.quietPatch;
    final quiet = versionName == name && _updateSeen >= from;
    _updateSeen = versionCode;
    if (fresh || same || quiet) return false;
    addMail(
      Mail(
        id: id,
        kind: MailKind.notice,
        from: 'team',
        titleKey: 'mail.updateTitle',
        args: {'version': versionName},
        bodyKey: 'patch.$versionName',
        reward: const Reward(energy: MailConfig.updateGiftEnergy),
        at: now,
      ),
    );
    return true;
  }

  /// 마지막으로 업데이트 안내를 확인한 버전 코드.
  int _updateSeen = 0;

  Reward? claimMail(String id) {
    final m = mail.where((x) => x.id == id).firstOrNull;
    if (m == null || m.claimed) return null;
    m.claimed = true;
    m.readAt = now;
    _applyReward(m.reward);
    _bump(Stat.mailClaimed);
    notifyListeners();
    return m.reward;
  }

  /// 재단장: 안 받은 쪽지의 코인은 씨앗이 됐으니 뺀다. 에너지 · 별 · 다이아는 그대로 받을 수 있다 (D-404).
  void _dropMailCoins() {
    for (final m in mail.where((x) => !x.claimed && x.reward.coins > 0)) {
      final r = m.reward;
      m.reward = Reward(energy: r.energy, stars: r.stars, gems: r.gems);
      if (m.hasReward) continue;
      m.claimed = true;
      m.readAt = now;
    }
  }

  Reward claimAllMail({bool inboxOnly = false}) {
    var c = 0, e = 0, s = 0, g = 0;
    for (final m in [
      for (final x in inboxOnly ? inbox : mail)
        if (!x.claimed) x,
    ]) {
      final r = claimMail(m.id)!;
      c += r.coins;
      e += r.energy;
      s += r.stars;
      g += r.gems;
    }
    return Reward(coins: c, energy: e, stars: s, gems: g);
  }

  void _sendWelcome() {
    if (_welcomeSent) return;
    _welcomeSent = true;
    mail.insert(
      0,
      Mail(
        id: 'welcome',
        kind: MailKind.notice,
        from: 'team',
        titleKey: 'mail.welcome',
        reward: const Reward(energy: 20, coins: 50),
        at: now,
      ),
    );
  }

  /// 동물 친구가 가끔 보내는 깜짝 선물 (3~6시간마다, 안 받은 선물은 최대 3통).
  void _maybeFriendGift() {
    final t = now;
    nextFriendGiftAt ??= t.add(MailConfig.friendGiftMinGap);
    if (t.isBefore(nextFriendGiftAt!) || friends.length < 2) return;
    final unread = mail
        .where((m) => m.kind == MailKind.friendGift && !m.claimed)
        .length;
    final gap =
        MailConfig.friendGiftMinGap.inMinutes +
        _rng.nextInt(
          MailConfig.friendGiftMaxGap.inMinutes -
              MailConfig.friendGiftMinGap.inMinutes +
              1,
        );
    nextFriendGiftAt = t.add(Duration(minutes: gap));
    if (unread >= MailConfig.friendGiftMaxUnread) return;
    final from = nextGiftFriend;
    nextFriendGiftFrom = null; // 다음 선물 친구는 다음에 (알림을 걸 때) 정한다
    // 에너지 · 코인 · 드물게 별
    final roll = _rng.nextDouble();
    final reward = roll < 0.5
        ? Reward(energy: 5 + _rng.nextInt(3) * 5)
        : roll < 0.9
        // 코인은 화면의 시간당 수입 2~3시간치 (D-157: 예전엔 부탁까지 넣은 수입 기준이라 3~6시간치로 컸다)
        ? Reward(
            coins: max(
              (20 + level * 5) * (1 + _rng.nextInt(2)),
              (rewardIncomePerSec * 3600 * (2 + _rng.nextDouble())).round(),
            ),
          )
        // 별은 지금 구역의 가장 싼 장식 값의 12% (구역이 뒤일수록 장식이 비싸져 같이 늘어난다, D-087)
        : Reward(
            stars: max(
              4 + level,
              (Garden.decorBase(currentArea, 0) * 0.12).round(),
            ),
          );
    // 버섯 숲 세트 (D-280): 깜짝 선물이 그만큼 크다
    final up = 1 + fx(SetEffect.friendGift);
    final gift = up <= 1
        ? reward
        : Reward(
            energy: (reward.energy * up).round(),
            coins: (reward.coins * up).round(),
            stars: (reward.stars * up).round(),
          );
    addMail(
      Mail(
        id: 'fg-${t.millisecondsSinceEpoch}',
        kind: MailKind.friendGift,
        from: from,
        titleKey: 'mail.friendGift.${_rng.nextInt(4)}',
        reward: gift,
        at: t,
      ),
    );
  }

  /// 아직 설치한 날인지 (D-327, 화면용). [firstPlayDay] 와 달리 앱을 켠 직후
  /// 날 수가 아직 안 올라간 순간(첫 틱 전)에도 맞다.
  bool get onInstallDay {
    final d = stats[Stat.daysPlayed] ?? 0;
    return d == 0 || (d == 1 && _playDay == _dayKey(now));
  }

  /// 친구 메뉴(친구 맺기 · 선물)는 둘째 날부터 (D-447). 이미 소개받았거나 초대로 온 사람은 그대로 보인다.
  bool get friendsOpen =>
      !onInstallDay || invitedBy != null || tipsSeen.contains('friends');

  /// '아침 인사' 업적 (D-408): 새벽 4시 ~ 아침 10시 전에 들른 날.
  String _morningDay = '';
  static const (int, int) morningHours = (4, 10);

  void _rollPlayDay() {
    // 하루 초기화와 같은 날짜 (시계를 앞뒤로 돌려 날 수를 쌓지 못하게)
    final k = _dayKey(now);
    final h = now.hour;
    if (h >= morningHours.$1 && h < morningHours.$2 && k != _morningDay) {
      _morningDay = k;
      _bump(Stat.mornings);
    }
    if (k == _playDay) return;
    // 서버 시각을 못 받은 날은 넘어간다 (시계를 앞으로 돌려 환영 선물을 받지 못하게)
    if (_playDay.isNotEmpty &&
        _daysBetween(_playDay, k) >= BackGift.days &&
        (clockTrusted?.call() ?? true)) {
      _backDue = true;
    }
    _playDay = k;
    _bump(Stat.daysPlayed);
    _beginnerMail();
    _expireMail();
  }

  /// 날짜 글([_dayKey]) 사이의 날 수.
  static int _daysBetween(String a, String b) {
    DateTime? d(String k) {
      final p = [for (final x in k.split('-')) ?int.tryParse(x)];
      return p.length == 3 ? DateTime.utc(p[0], p[1], p[2]) : null;
    }

    final x = d(a), y = d(b);
    return x == null || y == null ? 0 : y.difference(x).inDays;
  }

  /// 2일째 · 3일째 환영 선물 (D-314). 첫날 진행이 거의 없으면(바로 그만둔 기기) 보내지 않는다.
  void _beginnerMail() {
    final d = stats[Stat.daysPlayed] ?? 0;
    if (d != 2 && d != 3) return;
    final id = 'beginner-$d';
    if (mail.any((m) => m.id == id) || (stats[Stat.spawns] ?? 0) < 5) return;
    mail.insert(
      0,
      Mail(
        id: id,
        kind: MailKind.notice,
        from: 'bori',
        titleKey: 'mail.beginner$d',
        bodyKey: 'mail.beginner${d}Body',
        reward: d == 2 ? Beginner.day2 : Beginner.day3,
        at: now,
      ),
    );
  }

  /// 내일 처음 열면 환영 선물 쪽지가 온다 (1 · 2일째, 바구니 5번 이상).
  bool get beginnerGiftTomorrow {
    final d = stats[Stat.daysPlayed] ?? 0;
    return (d == 1 || d == 2) && (stats[Stat.spawns] ?? 0) >= 5;
  }

  /// 내일 오면 받는 선물 (D-396). 1 · 2일째에만, 첫 장식을 놓은 뒤부터 보여 준다.
  Reward? get tomorrowGift =>
      !beginnerGiftTomorrow || (placed.isEmpty && currentArea == 0)
      ? null
      : stats[Stat.daysPlayed] == 1
      ? Beginner.day2
      : Beginner.day3;

  /// 정원의 선물 상자 (D-461): 열 수 있는 환영 선물 쪽지 (둘째 · 셋째 날). 없으면 null.
  Mail? get giftBoxMail =>
      mail.where((m) => m.id.startsWith('beginner-') && !m.claimed).lastOrNull;

  /// 상자가 정원에 있는지: 내일 열리거나, 지금 열 수 있거나.
  bool get giftBoxShown => giftBoxMail != null || tomorrowGift != null;

  /// 다음에 만날 친구: 지금 정원부터 다음 정원까지, 아직 안 놓은 장식이 데려오는 친구.
  FriendDef? get nextFriendDue {
    for (final a in [currentArea, currentArea + 1]) {
      for (final d in Garden.areaAt(a).decor) {
        final id = d.bringsFriend;
        if (id != null && !friends.contains(id)) return Friends.byId(id);
      }
    }
    return null;
  }

  /// 오늘 헤어질 때 민트의 인사를 아직 안 했으면 true (하루 한 번).
  bool takeGoodbye() {
    if (tomorrowGift == null) return false;
    final k = 'bye${stats[Stat.daysPlayed] ?? 0}';
    if (tipsSeen.contains(k)) return false;
    markTip(k);
    return true;
  }

  /// 첫날 에너지 선물을 받은 횟수 (D-314).
  int firstDayRefills = 0;

  /// 설치한 날 에너지가 바닥났고 선물이 남았다.
  bool get freeRefillReady =>
      firstPlayDay &&
      firstDayRefills < GameConfig.firstDayRefills &&
      energy < GameConfig.energyPerTap;

  /// 이번이 첫날 마지막 선물인지 (내일 선물 안내).
  bool get lastFreeRefill => firstDayRefills == GameConfig.firstDayRefills - 1;

  bool claimFreeRefill() {
    if (!freeRefillReady) return false;
    firstDayRefills++;
    energy += GameConfig.firstDayRefillEnergy;
    _events.add(TrackEvent('free_refill', {'n': firstDayRefills}));
    notifyListeners();
    return true;
  }

  /// 도감에 새로 발견한 게 있는지 (빨간 점).
  bool get hasNewDiscovery => Chain.values
      .where(Chains.ready)
      .any((c) => (highest[c] ?? 1) > (seenHighest[c] ?? 1));

  /// 도감 빨간 점: 새로 발견 · 받을 수 있는 줄 (D-158)
  bool get bookDot => hasNewDiscovery || claimableBookRows > 0;
  void markBookSeen() {
    for (final c in Chain.values) {
      seenHighest[c] = highest[c] ?? 1;
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- 강화

  /// 끝없는 강화(생산력 · 수익)는 바구니 등급 물가를 따라간다 (D-038):
  /// 등급을 올렸다고 다른 강화가 상대적으로 싸지지 않게 (눈덩이 방지).
  double upgradeCost(UpgradeType t) {
    final step = t == UpgradeType.basketTier
        ? Upgrades.tierStepShare[basketStep.clamp(0, Upgrades.tierSteps - 1)]
        : 1.0;
    return _costAtLevel(t, lv(t)) *
        step *
        // 숙련 (D-269): 바구니 등급 값 단계마다 −10% — 시뮬 플레이어는 늘 코인에 막혀 레벨 조건만으론 효과 0
        (t == UpgradeType.basketTier
            ? pow(Renewal.masteryCostCut, min(perkLv(SeedPerk.mastery), 10))
            : 1);
  }

  /// 부탁 별 강화로 더 받는 몫. [starKeep] 은 1.4.0 (1132)까지 이미 산 단계의 옛 효과로,
  /// 이번 회차에만 남는다 (D-443: 산 것이 업데이트 순간 줄지 않게).
  double orderStarBonus(int l) => Econ.orderStars(l) + starKeep;
  double starKeep = 0;

  /// [l] 단계의 값 (계단 몫 · 숙련 빼고). 한 번에 올리기도 이 값으로 센다.
  /// 앞 회차에 이미 올려 본 단계는 싸다 (D-404, [Renewal.reclimbCost]).
  double _costAtLevel(UpgradeType t, int l) {
    final d = Upgrades.of(t);
    return d.costAt(l) *
        (l < (upgradeBest[t] ?? 0) ? Renewal.reclimbCost : 1) *
        // 회차마다 조금씩 비싸진다 (D-431)
        pow(Econ.runPrice, priceRuns) *
        (d.maxLevel == Upgrades.endless && t != UpgradeType.orderStars
            ? _endlessInflationAt(l)
            : 1);
  }

  /// 끝없는 강화의 물가 (D-160): 바구니 등급을 따라가되, 그 강화 단계의 절반 등급까지만.
  /// 재단장 뒤 등급만 먼저 올리면 0단계 생산력 · 수익이 지금 등급 물가(×1,000 넘게)로 막혀 수입이 안 붙었다.
  /// 고르게 키우는 경우(강화 단계 ≥ 등급 × 2)는 그대로.
  double endlessInflation(UpgradeType t) => _endlessInflationAt(lv(t));
  double _endlessInflationAt(int l) => pow(
    GameConfig.valueGrowth,
    min(spawnLevel - 1, l ~/ (Upgrades.endlessPriceStep * Tuning.powerSplit)),
  ).toDouble();

  /// D-431: 찻잎 · 별가루 가치가 내려간 만큼 그 수입 강화를 얹어, 업데이트하는 순간 수입이 줄지 않게 한다.
  /// 재단장하면 다른 강화처럼 처음부터.
  void _keepChainIncome() {
    for (final c in Chain.values) {
      final t = Upgrades.powerOf(c), was = lv(t);
      if (was <= 0) continue;
      final want =
          Upgrades.chainPower(was) *
          GameConfig.chainValueBefore[c]! /
          GameConfig.chainValue[c]!;
      var l = was;
      while (Upgrades.chainPower(l) < want && l < was + 60) {
        l++;
      }
      upgrades[t] = l;
    }
  }

  bool upgradeMaxed(UpgradeType t) => lv(t) >= Upgrades.of(t).maxLevel;

  /// 사과 · 떡 강화는 그 아이템이 나와야 보인다 (D-170, D-440).
  bool upgradeHidden(UpgradeType t) {
    for (final c in const [Chain.fruit, Chain.mochi]) {
      if (Upgrades.powerOf(c) == t || Upgrades.sparkOf(c) == t) {
        return !availableChains.contains(c);
      }
    }
    return false;
  }

  /// 그 사슬의 바구니가 아직 안 열렸다 (D-262: 재단장 뒤 구역은 처음인데 레벨은 높아,
  /// 별가루 바구니가 없는데 별가루 강화를 살 수 있었다. 자동 강화 도우미도 코인을 썼다).
  bool upgradeBasketLocked(UpgradeType t) {
    for (final c in Chain.values) {
      if (Upgrades.powerOf(c) == t || Upgrades.sparkOf(c) == t) {
        return !availableChains.contains(c);
      }
    }
    return false;
  }

  bool upgradeFeatureLocked(UpgradeType t) {
    if (upgradeHidden(t) || upgradeBasketLocked(t)) return true;
    final f = Upgrades.of(t).feature;
    return !isUnlocked(Feature.upgrades) || (f != null && !isUnlocked(f));
  }

  /// 플레이어 레벨 상한에 걸렸는지.
  bool upgradeCapped(UpgradeType t) =>
      level < upgradeLevelNeeded(t) || upgradeRunCapped(t);

  /// 회차 상한은 바구니 등급만 (D-262: 자동 줄의 회차 상한은 재단장으로 Lv.1 부터 시작하며 의미가 없어져
  /// 레벨이 되는데도 '재단장' 으로 막혔다).
  bool upgradeRunCapped(UpgradeType t) =>
      (t == UpgradeType.basketTier &&
      basketTierCap < Upgrades.basketTierMax &&
      lv(t) >= basketTierCap);

  /// 이번 회차의 바구니 등급 상한 (D-178): 회차가 오를수록 높아져, n회차 전에는 30단계에 닿지 않는다.
  int get basketTierCap => Upgrades.basketTierCap(renewCount);
  int upgradeLevelNeeded(UpgradeType t) {
    final d = Upgrades.of(t);
    final need = d.levelFor(lv(t));
    if (t != UpgradeType.basketTier) return need;
    // 바구니 등급 계단 (D-180): 등급 사이 레벨 문턱을 계단마다 나눠, 레벨이 오를 때마다 한 계단씩 열린다.
    // 마지막 계단(등급이 오르는 칸)은 예전과 같은 레벨.
    final prev = lv(t) == 0 ? 0 : d.levelFor(lv(t) - 1);
    final step =
        prev + ((need - prev) * (basketStep + 1) / Upgrades.tierSteps).ceil();
    // 숙련 (D-181): 등급 12 뒤 레벨 문턱(늦은 계단)을 단계마다 4%씩 줄인다 — 재단장을 거듭할수록 벽이 낮아진다
    final m = perkLv(SeedPerk.mastery);
    final base = d.levelFor(Upgrades.of(t).gateLateFrom);
    if (m == 0 || step <= base) return step;
    return base + ((step - base) * pow(0.96, min(m, 10))).ceil();
  }

  /// 강화마다 지금 무엇을 기다리는지 한 글자씩 (D-444, 하루 기록용. 순서는 [UpgradeType]).
  /// - 아직 안 열림 · M 끝까지 올림 · G 코인은 되는데 레벨에 막힘 · C 코인을 모으는 중 · A 살 수 있음
  String get upgradeStates => [
    for (final t in UpgradeType.values)
      upgradeFeatureLocked(t) || Upgrades.of(t).maxLevel == 0
          ? '-'
          : upgradeMaxed(t)
          ? 'M'
          : coins < upgradeCost(t)
          ? 'C'
          : upgradeCapped(t)
          ? 'G'
          : 'A',
  ].join();

  bool canBuyUpgrade(UpgradeType t) =>
      !upgradeFeatureLocked(t) &&
      !upgradeMaxed(t) &&
      !upgradeCapped(t) &&
      coins >= upgradeCost(t);

  bool buyUpgrade(UpgradeType t) {
    if (!_buyUpgradeOnce(t)) return false;
    _trace('upgrade', '${t.name},${lv(t)}');
    notifyListeners();
    return true;
  }

  bool _buyUpgradeOnce(UpgradeType t) {
    if (!canBuyUpgrade(t)) return false;
    // 지난 회차에 이미 올려 본 단계면 보너스 축하 카드를 다시 띄우지 않는다
    final again = reclimbLeft(t) > 0;
    coins -= upgradeCost(t);
    // 바구니 등급 (D-151): 앞 계단은 확률만 오르고, 마지막 계단에서 등급이 오른다
    if (t == UpgradeType.basketTier && basketStep < Upgrades.tierSteps - 1) {
      basketStep++;
      _bump(Stat.upgradesBought);
      if (!again) _events.add(UpgradeMilestoneEvent(t, -basketStep));
      return true;
    }
    if (t == UpgradeType.basketTier) basketStep = 0;
    upgrades[t] = lv(t) + 1;
    if (t == UpgradeType.basketTier) _refreshOrdersForTier();
    _bump(Stat.upgradesBought);
    final every = Upgrades.milestoneEvery(t);
    if (every != null && lv(t) % every == 0 && !again) {
      _events.add(UpgradeMilestoneEvent(t, lv(t)));
    }
    return true;
  }

  /// '최대' 강화를 쓸 수 있는 강화. 바구니도 (D-259: 재단장 뒤 계단을 하나씩 누르기 번거롭다).
  bool bulkUpgradable(UpgradeType t) => true;

  /// 바구니 한 번에 올리기의 도착점: (등급, 막대 칸, 산 횟수). 상태는 그대로 돌려 둔다.
  ({int tier, int step, int n}) basketAllTarget() {
    const t = UpgradeType.basketTier;
    final n = _affordableBasket(999, keep: true);
    final r = (tier: lv(t), step: basketStep, n: n);
    _affordableBasket(0, restore: true);
    return r;
  }

  ({double coins, int tier, int step})? _basketSaved;

  /// 바구니: 지금 코인 · 레벨로 오를 수 있는 칸 수 (등급을 넘어가며). [keep] 이면 도착 상태로 두고
  /// [restore] 로 되돌린다 (도착점 보기용). 기본은 바로 되돌린다.
  int _affordableBasket(int cap, {bool keep = false, bool restore = false}) {
    const t = UpgradeType.basketTier;
    if (restore) {
      final b = _basketSaved;
      if (b != null) {
        coins = b.coins;
        upgrades[t] = b.tier;
        basketStep = b.step;
      }
      _basketSaved = null;
      return 0;
    }
    final c0 = coins, l0 = lv(t), s0 = basketStep;
    var n = 0;
    while (n < cap && canBuyUpgrade(t)) {
      coins -= upgradeCost(t);
      if (basketStep < Upgrades.tierSteps - 1) {
        basketStep++;
      } else {
        basketStep = 0;
        upgrades[t] = lv(t) + 1;
      }
      n++;
    }
    if (keep) {
      _basketSaved = (coins: c0, tier: l0, step: s0);
      return n;
    }
    coins = c0;
    upgrades[t] = l0;
    basketStep = s0;
    return n;
  }

  /// 지금 코인으로 한 번에 살 수 있는 단계 수 (최대 [cap]). 바구니는 계단 수.
  int affordableUpgrades(UpgradeType t, {int cap = 999}) {
    if (t == UpgradeType.basketTier) return _affordableBasket(cap);
    if (!bulkUpgradable(t) || !canBuyUpgrade(t))
      return canBuyUpgrade(t) ? 1 : 0;
    final d = Upgrades.of(t);
    // 실제 값(upgradeCost)과 같은 물가로 센다 (D-160 뒤 옛 물가로 세어 '최대' 버튼이 안 뜨던 것, D-163)
    var c = coins, l = lv(t), n = 0;
    while (n < cap &&
        l < d.maxLevel &&
        level >= d.levelFor(l) &&
        !(t == UpgradeType.basketTier && l >= basketTierCap)) {
      final cost = _costAtLevel(t, l);
      if (c < cost) break;
      c -= cost;
      l++;
      n++;
    }
    return n;
  }

  /// 한 번에 올리기 (D-310): [cap] 단계까지의 단계 수와 합계 가격.
  /// [exact] 면 코인과 상관없이 레벨 · 최고 단계까지만 세고 ([afford] 로 살 수 있는지), 아니면 지금 코인으로 살 수 있는 만큼.
  ({int n, double cost, bool afford}) upgradeBulkPlan(
    UpgradeType t,
    int cap, {
    bool exact = false,
  }) {
    if (upgradeFeatureLocked(t) || upgradeMaxed(t) || upgradeCapped(t)) {
      return (n: 0, cost: upgradeCost(t), afford: false);
    }
    var sum = 0.0;
    var n = 0;
    if (t == UpgradeType.basketTier) {
      final c0 = coins, l0 = lv(t), s0 = basketStep;
      coins = exact ? double.maxFinite : coins;
      while (n < cap && canBuyUpgrade(t)) {
        final cost = upgradeCost(t);
        sum += cost;
        coins -= cost;
        if (basketStep < Upgrades.tierSteps - 1) {
          basketStep++;
        } else {
          basketStep = 0;
          upgrades[t] = lv(t) + 1;
        }
        n++;
      }
      coins = c0;
      upgrades[t] = l0;
      basketStep = s0;
    } else {
      final d = Upgrades.of(t);
      var c = coins, l = lv(t);
      while (n < cap && l < d.maxLevel && level >= d.levelFor(l)) {
        final cost = _costAtLevel(t, l);
        if (!exact && c < cost) break;
        c -= cost;
        sum += cost;
        l++;
        n++;
      }
    }
    if (n == 0) return (n: 0, cost: upgradeCost(t), afford: false);
    return (n: n, cost: sum, afford: coins >= sum);
  }

  /// [cap] 단계까지 한 번에 산다 (D-310). 산 단계 수.
  int buyUpgradeN(UpgradeType t, int cap) {
    var n = 0;
    while (n < cap && _buyUpgradeOnce(t)) {
      n++;
    }
    if (n > 0) {
      _trace('upgradeN', '${t.name},$n');
      notifyListeners();
    }
    return n;
  }

  /// 일괄 강화 (D-048): 살 수 있는 만큼 한 번에. 산 단계 수.
  int buyUpgradeMax(UpgradeType t) {
    if (!bulkUpgradable(t)) return buyUpgrade(t) ? 1 : 0;
    var n = 0;
    while (n < 999 && _buyUpgradeOnce(t)) {
      n++;
    }
    if (n > 0) {
      _trace('upgradeMax', '${t.name},$n');
      notifyListeners();
    }
    return n;
  }

  // ---------------------------------------------------------------- 광고 보상

  void _addBoost(BoostKind k, Duration d) {
    if (!boosted(k)) boostGains.remove(k); // 새로 켜면 결산을 처음부터
    final start = boosted(k) ? boosts[k]! : now;
    var until = start.add(d);
    final cap = now.add(Boosts.max);
    if (until.isAfter(cap)) until = cap;
    boosts[k] = until;
    notifyListeners();
  }

  /// 광고 보상 부스트.
  void grantBoostAd(BoostKind k) {
    _addBoost(k, Boosts.perAd[k]!);
    _trace('boost', '${k.name},ad');
  }

  /// 다이아로 부스트.
  bool buyBoost(BoostKind k) {
    if (!canBuyBoostOf(k)) return false;
    if (!_spendGems(Boosts.gemCost[k]!, 'boost_${k.name}')) return false;
    _addBoost(k, Boosts.perGems[k]!);
    _trace('boost', '${k.name},gems');
    return true;
  }

  void grantBoost() => grantBoostAd(BoostKind.coins);

  // ---------------------------------------------------------------- 부스트 체험 · 결산 (D-246)

  /// 이번에 켠 부스트로 얻은 몫 (끝날 때 알려 준다).
  final Map<BoostKind, double> boostGains = {};
  final Set<BoostKind> _boostOn = {};

  /// 맛보기 광고 창을 이미 보였나 (한 번만).
  bool boostTrialOffered = false;

  void _boostGain(BoostKind k, double v) =>
      boostGains[k] = (boostGains[k] ?? 0) + v;

  /// 체험 부스트를 켠다. 60분이 꽉 찼으면 넘치는 만큼 보관함으로.
  void grantBoostTrial(BoostKind k, Duration d, String source) {
    final room = Boosts.max - boostLeft(k);
    final on = d <= room ? d : (room.isNegative ? Duration.zero : room);
    if (on > Duration.zero) _addBoost(k, on);
    final rest = (d - on).inMinutes;
    if (rest > 0) boostTokens[k] = (boostTokens[k] ?? 0) + rest;
    _trace('boost', '${k.name},trial,$source');
    _events.add(TrackEvent('boost_trial', {'kind': k.name, 'source': source}));
    notifyListeners();
  }

  /// 부스트가 열렸고 아직 맛보기 창을 안 보였을 때 (튜토리얼 뒤).
  bool get boostTrialDue =>
      isUnlocked(Feature.boost) && !boostTrialOffered && !_inTut;

  /// 맛보기: 광고 한 번에 세 가지 모두 [Boosts.firstTrial].
  void claimBoostTrial() {
    boostTrialOffered = true;
    for (final k in BoostKind.values) {
      grantBoostTrial(k, Boosts.firstTrial, 'first');
    }
  }

  void skipBoostTrial() {
    boostTrialOffered = true;
    notifyListeners();
  }

  /// 켜져 있던 부스트가 끝났으면 결산 이벤트.
  void _checkBoostEnds() {
    for (final k in BoostKind.values) {
      if (boosted(k)) {
        _boostOn.add(k);
      } else if (_boostOn.remove(k)) {
        final g = boostGains.remove(k) ?? 0;
        _events.add(BoostEndEvent(k, g));
        _events.add(
          TrackEvent('boost_end', {'kind': k.name, 'gain': g.round()}),
        );
      } else {
        boostGains.remove(k);
      }
    }
  }

  /// 보관 부스트 한 묶음 크기(분)와 개수.
  int boostTokenPack(BoostKind k) => Starter.boostUse.inMinutes;
  int boostTokenCount(BoostKind k) =>
      ((boostTokens[k] ?? 0) / boostTokenPack(k)).ceil();

  /// 보관한 부스트 하나 켜기 (최대 60분까지만 쌓이고 남는 건 보관에 남긴다).
  bool useBoostToken(BoostKind k) {
    final have = boostTokens[k] ?? 0;
    if (have <= 0 || !canAddBoostOf(k)) return false;
    final room = (Boosts.max - boostLeft(k)).inMinutes;
    final use = min(min(have, boostTokenPack(k)), room);
    _addBoost(k, Duration(minutes: use));
    if (have - use > 0) {
      boostTokens[k] = have - use;
    } else {
      boostTokens.remove(k);
    }
    _clampBoostSeen();
    _trace('boost', '${k.name},token,$use');
    return true;
  }

  // ---------------------------------------------------------------- 새싹 정원 패키지

  /// 상점에 패키지를 보여 줄지: 안 샀고, 아직 처음 보여 주기 전이거나 7일 안.
  bool get starterVisible =>
      !starterBought && (starterOfferUntil == null || starterOfferActive);

  bool get starterOfferActive =>
      !starterBought &&
      starterOfferUntil != null &&
      starterOfferUntil!.isAfter(now);
  Duration get starterOfferLeft =>
      starterOfferActive ? starterOfferUntil!.difference(now) : Duration.zero;

  /// 첫 회차에 연못의 바질을 만나기 전 (D-462): 앞마당 뒤 가장 많이 그만두는 때라 파는 창과
  /// 그달 이벤트 알림을 띄우지 않는다 (알림을 보면 첫 화면 정원이 별이 많이 드는 이벤트 정원으로 바뀐다).
  bool get beforeBasil =>
      renewCount <= 1 && areaBest <= 1 && !friends.contains('kwak');

  /// 새싹 패키지를 처음 보여 줄 때: 바질을 만난 뒤 연못을 꾸미는 동안.
  bool get starterDue =>
      renewCount <= 1 &&
      areaBest == 1 &&
      friends.contains('kwak') &&
      !starterBought &&
      starterShows == 0;

  /// 팝업으로 보여 줄 때 (처음이면 48시간 타이머 시작). 보여 줄 차례가 아니면 false.
  bool showStarterOffer() {
    if (starterBought || starterShows >= 2) return false;
    if (starterShows == 1 && !starterOfferActive) return false;
    starterShows++;
    starterOfferUntil ??= now.add(Starter.offerWindow);
    notifyListeners();
    return true;
  }

  // ---------------------------------------------------------------- 결제 묶음 (D-110)

  /// 저금통이 보이는지: 첫 구역을 끝낸 뒤부터 (다이아를 쓸 줄 알게 된 다음).
  bool get piggyOpen => areaTop >= 1;
  bool get piggyBreakable => piggyGems >= Piggy.minBreak;
  bool get piggyFull => piggyGems >= Piggy.cap;

  void _fillPiggy() {
    if (!piggyOpen || piggyFull) return;
    piggyGems = min(Piggy.cap, piggyGems + Piggy.perOrder);
    if (piggyFull && piggyNotified < 2) {
      piggyNotified = 2;
      _events.add(PiggyEvent(true));
    } else if (piggyBreakable && piggyNotified < 1) {
      piggyNotified = 1;
      _events.add(PiggyEvent(false));
    }
  }

  /// 결제 완료 → 저금통을 깬다. 받은 다이아 수 (깰 수 없으면 0).
  int grantPiggy() {
    purchaseCount++;
    final got = piggyGems;
    if (got <= 0) return 0;
    gems += got;
    lastPurchaseGems = got;
    piggyGems = 0;
    piggyNotified = 0;
    _trace('piggy', '$got');
    notifyListeners();
    return got;
  }

  /// 결제는 됐는데 줄 것이 없을 때(이미 받음 · 빈 저금통): 같은 값의 다이아.
  int grantGemsInstead(int n) {
    gems += n;
    lastPurchaseGems = n;
    _trace('gemsInstead', '$n');
    notifyListeners();
    return n;
  }

  /// 에너지 묶음: 오늘 아직 안 샀으면 살 수 있다.
  bool get energyBundleAvailable =>
      piggyOpen && energyBundleDay != _dayKey(now);

  void grantEnergyBundle() {
    purchaseCount++;
    energyBundleDay = _dayKey(now);
    addCard(PhotoCards.energy(energyBundleDay), 'card.src.pack');
    energy += EnergyBundle.energy;
    gems += EnergyBundle.gems;
    lastPurchaseGems = EnergyBundle.gems;
    boostTokens[BoostKind.energy] =
        (boostTokens[BoostKind.energy] ?? 0) + EnergyBundle.boost.inMinutes;
    _trace('energyBundle', '${Offers.krw[Offers.energy]}');
    notifyListeners();
  }

  /// 열린 단계 묶음 창을 아직 안 보여 줬다 (D-404: 조금 놀다가 보여 주니, 그 전에 앱을 끌 수 있다).
  bool get milestoneNew =>
      milestoneActive && !eventStorySeen.contains('ms:open:$milestoneKey');
  void markMilestoneOpened() {
    if (eventStorySeen.add('ms:open:$milestoneKey')) notifyListeners();
  }

  void _openMilestone(String key) {
    if (milestoneSeen.contains(key)) return;
    milestoneSeen.add(key);
    eventStorySeen.remove('ms:open:$key');
    milestoneKey = key;
    milestoneUntil = now.add(MilestoneBundle.window);
    _events.add(MilestoneOfferEvent(key));
  }

  /// 지금 살 수 있는 단계 묶음 (없으면 null).
  bool get milestoneActive =>
      milestoneKey != null &&
      milestoneUntil != null &&
      now.isBefore(milestoneUntil!);

  Duration get milestoneLeft =>
      milestoneActive ? milestoneUntil!.difference(now) : Duration.zero;

  /// 단계 묶음의 코인 (그때 시간당 수입 기준).
  double get milestoneCoins => max(
    1000 * inflation * Tuning.coinScale,
    rewardIncomePerSec * 3600 * MilestoneBundle.coinHours,
  ).roundToDouble();

  /// 결제 완료 → 지급. 결제 뒤에 시간이 끝났어도 준다 (돈은 이미 받았다).
  void grantMilestone() {
    purchaseCount++;
    final c = milestoneCoins;
    gems += MilestoneBundle.gems;
    lastPurchaseGems = MilestoneBundle.gems;
    energy += MilestoneBundle.energy;
    _earn(c, live: false);
    boostTokens[BoostKind.coins] =
        (boostTokens[BoostKind.coins] ?? 0) + MilestoneBundle.boost.inMinutes;
    milestoneUntil = null;
    addCard(PhotoCards.milestone(milestoneKey ?? ''), 'card.src.pack');
    _trace('milestone', milestoneKey ?? '');
    notifyListeners();
  }

  /// 결제 완료 → 지급 (한 번만).
  bool grantStarter() {
    if (starterBought) return false;
    purchaseCount++;
    starterBought = true;
    starterMore = true;
    lastPurchaseGems = Starter.gems;
    gems += Starter.gems;
    energy += Starter.energy;
    final from = passActive && passUntil != null && passUntil!.isAfter(now)
        ? passUntil!
        : now;
    passUntil = from.add(Starter.pass);
    for (final e in Starter.boosts.entries) {
      boostTokens[e.key] = (boostTokens[e.key] ?? 0) + e.value.inMinutes;
    }
    effects.add(Starter.effect);
    effectOn = Starter.effect;
    ownedOutfits.add('${Starter.outfitFriend}:${Starter.outfit}');
    addCard(PhotoCards.starter, 'card.src.pack');
    _trace('starter', '${Starter.krw}');
    notifyListeners();
    return true;
  }

  /// 코인 꾸러미 (다이아).
  double coinPackAmount(int i) {
    final (_, hours, floor) = Gems.coinPacks[i];
    return max(
      floor * inflation * Tuning.coinScale,
      // 코인 부스트 중에 사도 같은 양 (부스트 2배는 방치 수익에만)
      rewardIncomePerSec * 3600 * hours,
    ).roundToDouble();
  }

  bool buyCoinPack(int i) {
    if (!_spendGems(Gems.coinPacks[i].$1, 'coin_pack_$i')) return false;
    _earn(coinPackAmount(i), live: false); // 산 코인은 플레이 수입이 아니다 (D-145)
    _trace('coinPack', '$i');
    notifyListeners();
    return true;
  }

  /// 지금 판 · 보관함에 있는 가장 높은 단계 (공통 눈금, 비눗방울 제외).
  int get _fieldTop {
    var top = spawnLevel;
    for (final it in [...board, ...storage]) {
      if (it != null && !it.isBubble)
        top = max(top, rankOf(it.chain, it.level));
    }
    return top;
  }

  /// 추천 아이템 단계 범위: 판 최고 단계 -2 ~ -1 (최소 바구니 +1).
  int get surpriseMax => max(spawnLevel + 1, _fieldTop - 1);
  int get surpriseMin => max(spawnLevel + 1, _fieldTop - 2);

  /// 추천 아이템 (다이아): 무엇을 받는지 사기 전에 정확히 보여 주고 그대로 준다 (무작위 상품이 아님, D-039).
  /// 정해진 상품은 사거나, 날이 바뀌거나, 바구니가 더 높아져 쓸모없어질 때만 새로 정한다 (다시 뽑기 없음).
  (Chain, int)? _featured;
  String _featuredDay = '';
  (Chain, int) get featuredItem {
    final f = _featured;
    if (f == null ||
        _featuredDay != _dayKey(now) ||
        f.$2 <= spawnLevelOf(f.$1) ||
        f.$2 > spawnLevelOf(f.$1) + Gems.featuredMaxAbove) {
      final chains = availableChains;
      final c = chains[_rng.nextInt(chains.length)];
      final hi = min(surpriseMax, spawnLevel + Gems.featuredMaxAbove);
      final lo = min(surpriseMin, hi);
      final l = max(
        spawnLevelOf(c) + 1,
        levelAtRank(c, lo + _rng.nextInt(hi - lo + 1)),
      ).clamp(1, Chains.maxLevel(c));
      _featured = (c, l);
      _featuredDay = _dayKey(now);
      // 화면을 그리는 중에 정해질 수 있으니, 저장은 다음 틈에 (껐다 켜도 같은 상품)
      scheduleMicrotask(notifyListeners);
    }
    return _featured!;
  }

  /// 추천 아이템 값: 그 아이템을 바구니로 만드는 에너지 × 0.7.
  int get surpriseGems {
    final (c, l) = featuredItem;
    return (pow(2, l - spawnLevelOf(c)) * Gems.surpriseGemPerEnergy)
        .round()
        .clamp(Gems.surpriseMinGems, Gems.surpriseMaxGems);
  }

  /// 추천 아이템 사기: 보여 준 그 아이템을 빈 칸에.
  /// [shown] = 화면에 보여 준 상품. 그사이 날이 바뀌어 상품이 달라졌으면 사지 않는다 (본 적 없는 값을 받지 않게).
  bool buySurprise({(Chain, int)? shown}) {
    final cell = _emptyCell;
    if (cell == null) return false;
    final (c, l) = featuredItem;
    if (shown != null && shown != (c, l)) {
      notifyListeners();
      return false;
    }
    if (!_spendGems(surpriseGems, 'featured')) return false;
    board[cell] = Item(_nextId++, c, l);
    _trace('featured', '${c.name}$l');
    _featured = null;
    notifyListeners();
    return true;
  }

  /// 계절 정원 효과 따로 사기.
  bool buyEffect(String id) {
    if (effects.contains(id) || !_spendGems(Gems.effectGems, 'season_effect'))
      return false;
    effects.add(id);
    effectOn = id;
    notifyListeners();
    return true;
  }

  void setEffect(String? id) {
    if (id != null && !effects.contains(id)) return;
    effectOn = id;
    notifyListeners();
  }

  bool get canAddBoost => canAddBoostOf(BoostKind.coins);

  double get coinBagAmount =>
      GameConfig.coinBagOf(level, rewardIncomePerSec) * _coinMult;

  double grantCoinBag() {
    final amount = coinBagAmount;
    _earn(amount, live: false); // 광고 보너스는 플레이 수입 측정에서 뺀다 (D-145)
    coinBagReadyAt = now.add(GameConfig.coinBagCooldown);
    notifyListeners();
    return amount;
  }

  // ---------------------------------------------------------------- 오프라인

  OfflineReward? computeOffline() {
    final t = now;
    var from = lastSeen;
    final floor = _clockFloor;
    if (floor != null && floor.isAfter(from)) {
      if (!t.isAfter(floor)) {
        lastSeen = t;
        return null;
      }
      from = floor;
      _clockFloor = null;
    }
    var away = t.difference(from);
    if (away <= Duration.zero) return null;
    // 짧게 나갔다 와도(광고 등) 에너지 · 바구니는 그 시간만큼 찬다 (D-140)
    _rechargeBaskets(away.inMilliseconds / 1000);
    _regenEnergy(away.inMilliseconds / 1000); // 에너지는 오프라인 상한 없이 찬다 (최대치까지)
    lastSeen = t;
    if (away < const Duration(minutes: 1)) return null;
    // 잠깐 나갔다 온 것은 보상 없음 (최소 시간), 길수록 효율이 줄어든다 (감쇄)
    if (away < GameConfig.offlineMinAway) return null;
    final cap = offlineCap;
    final full = away > cap;
    if (full) away = cap;
    final c =
        GameConfig.offlineEarnings(
          baseIncomePerSec,
          away.inSeconds.toDouble(),
        ) *
        (1 + buff(FriendBuff.offline)) *
        (1 + 0.1 * perkLv(SeedPerk.moonRest));
    if (c <= 0) return null;
    return OfflineReward(away, c, full: full, cap: cap);
  }

  void grantOffline(OfflineReward r, {bool doubled = false}) {
    _earn(r.coins * (doubled ? 2 : 1), live: false);
    notifyListeners();
  }

  // ---------------------------------------------------------------- 저장

  /// 4 (D-312): 강화 단계를 촘촘히 나눈 저장. 구버전 앱은 4를 못 읽어서, 새 단계 저장을 예전 단계로 덮어쓰지 않는다.
  static const int saveVersion = 4;

  /// 정식 출시 리셋 (D-179): 이 값보다 낮은(또는 없는) 저장은 비공개 테스트 저장이라 새로 시작한다.
  /// 테스터 동의를 받았다. 기기 · 클라우드 모두. 다시 올리면 모든 사람이 한 번 더 처음부터.
  static const int launchEpoch = 1;
  static bool isPreLaunch(Map j) =>
      ((j['epoch'] as num?)?.toInt() ?? 0) < launchEpoch;

  /// 경제 규칙 판. 2 = 부탁 별이 에너지에 비례.
  static const int econVersion = Econ.version;

  /// 경제 v3: 옛 버전(조 단위 방치형 시절)에서 넘어온 코인이 수백만이면 코인이 의미가 없어진다.
  /// 레벨에 맞는 상한까지 줄인다 (Lv9 ≈ 2.4만).
  static double coinCapFor(int level) => 300.0 * level * level + 2000;

  /// 진행도 비교용 점수 (클라우드와 로컬 중 어느 쪽이 더 진행됐는지).
  double get progressScore =>
      progressOf(level, renewCount, decorCount, lifetimeCoins);

  /// 저장 둘 중 더 나아간 것: 레벨 → 재단장 회차 → 이번 회차 장식 수 → 번 코인 (D-178).
  static double progressOf(int level, int renews, int decor, double coins) =>
      level * 1e8 + renews * 1e5 + decor * 1e2 + log(coins + 1);

  Map<String, dynamic> toJson() {
    savedAt = now;
    return {
      'v': saveVersion,
      'epoch': launchEpoch,
      'coins': coins,
      'stars': stars,
      'gems': gems,
      'checkIn': checkInCount,
      'checkInDay': _checkInDay,
      if (stampDays.isNotEmpty) 'stamps': stampDays,
      if (stampStars > 0) 'stampStars': stampStars,
      if (_lastDecorAt != null) 'decorAt': _lastDecorAt!.millisecondsSinceEpoch,
      if (album.isNotEmpty) 'album': album,
      if (cards.isNotEmpty) 'cards': cards,
      ..._tripsJson(),
      if (newCards.isNotEmpty) 'newCards': newCards.toList(),
      if (cardStreak > 0) 'cardStreak': cardStreak,
      'born': startedAt.millisecondsSinceEpoch,
      if (stageFx.isNotEmpty) 'stageFx': stageFx.toList(),
      if (stageFxOff.isNotEmpty) 'stageFxOff': stageFxOff.toList(),
      if (bloom > 0) 'bloom': bloom,
      if (bloomDay.isNotEmpty) 'bloomDay': bloomDay,
      if (starDays.isNotEmpty) 'starDays': starDays,
      if (eventCostBase.isNotEmpty) 'evBase': eventCostBase,
      if (eventGardens.isNotEmpty)
        'evGardens': {
          for (final e in eventGardens.entries) e.key: e.value.toList(),
        },
      if (gardens.isNotEmpty) 'gardens': [for (final g in gardens) g.toJson()],
      if (bonusSpecials > 0) 'bonusSp': bonusSpecials,
      if (bookRowsClaimed.isNotEmpty) 'bookRows': bookRowsClaimed.toList(),
      'offers': [for (final o in _offers) o.toJson()],
      'offersDay': _offersDay,
      'shopSeen': _shopSeenDay,
      'designSeen': _designSeenDay,
      'upgSeenLv': {
        for (final e in _upgradeSeenLv.entries) e.key.name: e.value,
      },
      if (_seedSeen.isNotEmpty) 'seedSeen': _seedSeen.toList(),
      if (revokedOrders.isNotEmpty) 'revoked': revokedOrders.toList(),
      if (paidIds.isNotEmpty || purchaseCount > 0) 'paid': paidIds.toList(),
      if (passOrders.isNotEmpty) 'evPassOrd': passOrders,
      if (passDealEvent != null) 'evPassDeal': passDealEvent,
      if (passMonths > 0) 'passMonths': passMonths,
      if (passSteps.isNotEmpty) 'evPassSt': passSteps,
      'gemRefills': _gemRefillsToday,
      'econ': econVersion,
      'life': lifetimeCoins,
      'renew': renewCount,
      'tut': tutorial,
      if (firstOrderBonus) 'fob': true,
      'tips': {
        ...tipsSeen,
        lvOffTip,
        econTip,
        for (final id in stageFx) '$fxTip$id',
      }.toList(),
      'ordDay': _ordersDay,
      'ordToday': _ordersToday,
      'stOrdToday': _stampOrdersToday,
      'seedsT': seedsTotal,
      'seedsC': seedsClaimed,
      if (_featured != null)
        'featured': [_featured!.$1.index, _featured!.$2, _featuredDay],
      'seeds': seeds,
      'seedV': 2,
      'runStart': runStartCoins,
      if (prevRunCoins > 0) 'runPrev': prevRunCoins,
      if (runStartDay != null) 'runDay': runStartDay,
      if (priceRuns > 0) 'runPrice': priceRuns,
      if (starKeep > 0) 'starKeep': starKeep,
      'perks': {for (final e in seedPerks.entries) e.key.name: e.value},
      'level': level,
      'xp': xp,
      'board': [for (final it in board) it?.toJson()],
      'cells': unlockedCells.toList()..sort(),
      'store': [for (final it in storage) it?.toJson()],
      'nextId': _nextId,
      'up': {for (final e in upgrades.entries) e.key.name: e.value},
      if (upgradeBest.values.any((v) => v > 0))
        'upb': {
          for (final e in upgradeBest.entries)
            if (e.value > 0) e.key.name: e.value,
        },
      if (basketStep > 0) 'bStep': basketStep,
      'upg2': true,
      'lv312': true,
      'am2': true,
      if (!autoSpawnOn) 'aso': false,
      if (!autoBuyOn) 'abo': false,
      'energy': energy,
      'ep': energyProgress,
      'adsDay': _adsDay,
      'ads': {for (final e in adsToday.entries) e.key.name: e.value},
      'hi': {for (final e in highest.entries) e.key.name: e.value},
      'area': currentArea,
      if (areaBest > currentArea) 'areaBest': areaBest,
      if (showcaseArea != null) 'showcase': showcaseArea,
      'areaIds': Garden.sequence(areaTop).take(areaTop + 1).toList(),
      'bSeen': basketsSeen.toList(),
      'placed': placed.toList(),
      'basket': basket,
      if (decorStyle.isNotEmpty) 'styles': decorStyle,
      if (beds.isNotEmpty) 'beds': beds,
      if (outfits.isNotEmpty) 'outfits': outfits,
      if (ownedOutfits.isNotEmpty) 'ownedOutfits': ownedOutfits.toList(),
      if (ownedStyles.isNotEmpty) 'ownedStyles': ownedStyles.toList(),
      'seenGoods': seenGoods.toList(),
      'friends': friends.toList(),
      'deliv': deliveries,
      'orders': [for (final o in orders) o.toJson()],
      'boost': boosts[BoostKind.coins]?.millisecondsSinceEpoch,
      'boostE': boosts[BoostKind.energy]?.millisecondsSinceEpoch,
      'bCharge': basketCharge,
      'boostL': boosts[BoostKind.lucky]?.millisecondsSinceEpoch,
      if (boostTrialOffered) 'bTrial': true,
      if (boostGains.isNotEmpty)
        'bGain': {for (final e in boostGains.entries) e.key.name: e.value},
      'quotaDay': _quotaDay,
      'quotaUsed': starOrdersUsed,
      'quotaBonus': starOrdersBonus,
      if (_quotaRefillDay.isNotEmpty) 'quotaRenew': _quotaRefillDay,
      'rerolls': rerollsToday,
      if (easyRerollsToday > 0) 'easyRerolls': easyRerollsToday,
      'vault': vaultOwned.toList()..sort(),
      'passDay': _passDay,
      'passAds': passAdsSkipped,
      'passGems': passGemsGiven,
      'friendLv': friendLevels,
      'passUntil': passUntil?.millisecondsSinceEpoch,
      'starter': starterBought,
      if (starterMore) 'starterMore': true,
      if (piggyGems > 0) 'piggy': piggyGems,
      if (purchaseCount > 0) 'buys': purchaseCount,
      if (piggyNotified > 0) 'piggyN': piggyNotified,
      if (energyBundleDay.isNotEmpty) 'eBundleDay': energyBundleDay,
      if (milestoneKey != null) 'msKey': milestoneKey,
      'msUntil': milestoneUntil?.millisecondsSinceEpoch,
      if (milestoneSeen.isNotEmpty) 'msSeen': milestoneSeen.toList(),
      if (eventId != null) 'evId': eventId,
      if (eventStep > 0) 'evStep': eventStep,
      if (eventDay.isNotEmpty) 'evDay': eventDay,
      if (questDay.isNotEmpty) 'qDay': questDay,
      'lastVisit': lastVisitAt?.millisecondsSinceEpoch,
      if (questCounts.isNotEmpty)
        'qCounts': {for (final e in questCounts.entries) e.key.name: e.value},
      if (eventClaimedFree.isNotEmpty) 'evFree': eventClaimedFree.toList(),
      if (eventClaimedPrem.isNotEmpty) 'evPrem': eventClaimedPrem.toList(),
      if (eventPasses.isNotEmpty) 'evPass': eventPasses.toList(),
      if (souvenirs.isNotEmpty) 'souvenirs': souvenirs.toList(),
      if (keepsakes.isNotEmpty) 'keeps': keepsakes.toList(),
      if (dress.isNotEmpty) 'dress': dress.toList(),
      if (dressNew.isNotEmpty) 'dressNew': dressNew.toList(),
      if (_skin != null) 'skin': _skin,
      if (_ring != null) 'ring': _ring,
      if (field.isNotEmpty || fieldLandmark != null || fieldBg != null)
        'field': {
          if (fieldBg != null) 'bg': fieldBg,
          if (field.isNotEmpty) 'p': [for (final p in field) p.toJson()],
          if (fieldLandmark != null) 'lm': fieldLandmark,
          'lx': fieldLandmarkX,
          'ly': fieldLandmarkY,
          if (fieldLandmarkScale != 1) 'ls': fieldLandmarkScale,
        },
      if (fieldThemesDone > 0) 'fTheme': [fieldThemeWeek, fieldThemesDone],
      if (fieldThemeSeen >= 0) 'fSeen': fieldThemeSeen,
      if (_fieldPick case (final w, final id)) 'fPick': [w, id],
      if (badges.isNotEmpty) 'badges': badges.toList(),
      if (diaryFound.isNotEmpty) 'diary': diaryFound.toList()..sort(),
      if (storyIntroSeen) 'storyIntro': true,
      if (pendingLetters.isNotEmpty) 'letterQ': pendingLetters.toList(),
      'letterAt': lastLetterAt?.millisecondsSinceEpoch,
      if (episodeFriend != null) 'epF': episodeFriend,
      if (episodeStep > 0) 'epS': episodeStep,
      if (episodesDone.isNotEmpty) 'epDone': episodesDone.toList(),
      if (episodeParts.isNotEmpty) 'epParts': episodeParts,
      if (episodeParts2.isNotEmpty) 'epParts2': episodeParts2,
      'epAt': lastEpisodeAt?.millisecondsSinceEpoch,
      // D-352: 없으면 그 전 저장 → 이미 연 편지 · 모습을 불러올 때 옛 레벨로 채운다
      'letters': lettersSent.toList(),
      if (eventStorySeen.isNotEmpty) 'evStory': eventStorySeen.toList(),
      'packs': boughtPacks.toList(),
      if (invitedBy != null) 'invitedBy': invitedBy,
      if (invitedAt != null) 'invitedAt': invitedAt!.millisecondsSinceEpoch,
      if (inviteRewarded.isNotEmpty) 'inviteRewarded': inviteRewarded.toList(),
      if (shareDay.isNotEmpty) 'shareDay': shareDay,
      if (earnRate > 0) 'earnRate': earnRate,
      if (renewCount > 1) 'runSecs': runSecs.round(),
      if (landmarks.isNotEmpty)
        'landmarks': {for (final e in landmarks.entries) '${e.key}': e.value},
      if (landmarkSeen.isNotEmpty)
        'landmarkSeen': {
          for (final e in landmarkSeen.entries) '${e.key}': e.value,
        },
      'starterUntil': starterOfferUntil?.millisecondsSinceEpoch,
      'starterShows': starterShows,
      if (hintMiss > 0) 'hintMiss': hintMiss,
      // 랜드마크까지 세워야 완성 (D-394): 이 규칙으로 저장했다는 표시
      'lmRule': 1,
      'bareArea': ?bareArea,
      if (goalNoted.isNotEmpty) 'goal': goalNoted,
      if (renewNoted > 0) 'renewNoted': renewNoted,
      'passNoticeSeen': passNoticeSeen,
      if (bigNoticeDay.isNotEmpty) 'bigNoticeDay': bigNoticeDay,
      if (gardenPassPromos > 0) 'gpPromos': gardenPassPromos,
      if (gardenPassPromoAt != null)
        'gpPromoAt': gardenPassPromoAt!.millisecondsSinceEpoch,
      if (passPromoEvent.isNotEmpty)
        'ppPromo': [passPromoEvent, passPromoCount, passPromoLastStep],
      'boostTokens': {for (final e in boostTokens.entries) e.key.name: e.value},
      if (boostTokensSeen.isNotEmpty)
        'boostSeen': {
          for (final e in boostTokensSeen.entries) e.key.name: e.value,
        },
      'effects': effects.toList(),
      'effectOn': effectOn,
      'bag': coinBagReadyAt?.millisecondsSinceEpoch,
      'seen': lastSeen.millisecondsSinceEpoch,
      if (_clockFloor != null)
        'clockFloor': _clockFloor!.millisecondsSinceEpoch,
      'maxDay': _maxDay,
      if (_trustDay > 0) 'trustDay': _trustDay,
      'visitorNext': nextVisitorAt.millisecondsSinceEpoch,
      if (guestStep > 0) 'guestStep': guestStep,
      if (visitorVisible) 'guestHere': guestId,
      if (visitorVisible && guestTale != null) 'guestTale': true,
      if (visitorVisible) 'guestCard': ?guestCard?.key,
      if (guestThanks) 'guestThanks': true,
      'guestAt': ?lastGuestAt?.millisecondsSinceEpoch,
      'taleAt': ?lastTaleAt?.millisecondsSinceEpoch,
      'merges': totalMerges,
      'stats': {for (final e in stats.entries) e.key.name: e.value},
      if (specialSeen.isNotEmpty) 'spSeen': specialSeen.toList(),
      if (_giftGemDay.isNotEmpty) 'spGemDay': _giftGemDay,
      if (_giftStarDay.isNotEmpty) 'spStarDay': _giftStarDay,
      if (_giftStarCount > 0) 'spStarN': _giftStarCount,
      if (_specialDay.isNotEmpty) 'spDay': _specialDay,
      if (specialsToday > 0) 'spToday': specialsToday,
      'ach': achClaimed,
      'achV': OldAchievements.version,
      if (_morningDay.isNotEmpty) 'mornDay': _morningDay,
      'mail': [for (final m in mail) m.toJson()],
      if (_updateSeen > 0) 'updateSeen': _updateSeen,
      'fgNext': nextFriendGiftAt?.millisecondsSinceEpoch,
      if (nextFriendGiftFrom != null) 'fgFrom': nextFriendGiftFrom,
      'playDay': _playDay,
      'welcome': _welcomeSent,
      'fdr': firstDayRefills,
      if (notifyThanked) 'nThx': true,
      'seenHi': {for (final e in seenHighest.entries) e.key.name: e.value},
      'lvOff': 1,
      'savedAt': savedAt!.millisecondsSinceEpoch,
    };
  }

  String encode() => jsonEncode(toJson());

  /// 저장 데이터를 불러온다. 버전이 다르면 false (새로 시작).
  bool load(String raw) {
    final Object? j;
    try {
      j = jsonDecode(raw);
    } catch (_) {
      return false;
    }
    return j is Map<String, dynamic> && loadJson(j);
  }

  /// 저장 불러오기. 전부 되거나 전혀 안 되거나: 망가진 저장이면 원래 상태로 되돌리고 false.
  /// 단계 보정 표시. 1.0.6 앱은 모르는 키('lvOff')를 버리고 저장하지만 tips 목록의 글자는 그대로 남기므로
  /// 둘 다에 적는다 (1.0.6 기기가 한 번 열었다 저장한 1.0.7 저장을 다시 낮추지 않게).
  static const lvOffTip = '_lvOff';

  /// 1.3.8 은 모르는 칸을 버리고 다시 저장하지만 tips 는 그대로 남긴다. 폰 두 대 가운데 한 대만
  /// 업데이트해도 보정(D-439)이 거듭 들어가거나 산 배경 효과가 사라지지 않게 여기에도 적는다.
  static const econTip = '_econ4', fxTip = '_fx:';
  static bool chainLevelsMigrated(Map<String, dynamic> j) =>
      j['lvOff'] != null || ((j['tips'] as List?)?.contains(lvOffTip) ?? false);

  /// 체인 단계 보정(D-053) 이전 저장: 찻잎 · 별가루 아이템을 보정만큼 낮춘다 (가치는 그대로).
  static Map<String, dynamic> migrateChainLevels(Map<String, dynamic> src) {
    final j = (jsonDecode(jsonEncode(src)) as Map).cast<String, dynamic>();
    int shift(Object? c, int l) {
      final i = (c as num?)?.toInt();
      if (i == null || i < 0 || i >= Chain.values.length) return l;
      return max(1, l - Chains.levelOffset(Chain.values[i]));
    }

    for (final key in ['board', 'store', 'orders', 'offers']) {
      for (final e in (j[key] as List? ?? const [])) {
        if (e is Map && e['l'] is num) {
          e['l'] = shift(e['c'], (e['l'] as num).toInt());
        }
      }
    }
    final fe = j['featured'];
    if (fe is List && fe.length >= 2 && fe[1] is num) {
      fe[1] = shift(fe[0], (fe[1] as num).toInt());
    }
    for (final key in ['hi', 'seenHi']) {
      final m = j[key];
      if (m is! Map) continue;
      for (final c in Chain.values) {
        final v = m[c.name];
        if (v is num) m[c.name] = shift(c.index, v.toInt());
      }
    }
    j['lvOff'] = 1;
    // (tips 가 없던 아주 예전 저장은 그대로: 기기에 저장된 안내 기록을 쓰는 표시라서)
    if (j['tips'] is List) j['tips'] = [...(j['tips'] as List), lvOffTip];
    return j;
  }

  /// 아이템 번호가 겹치지 않게 (D-100): 저장의 다음 번호가 없거나 낮으면(예전 저장 · 복구)
  /// 새 아이템이 이미 있는 번호를 받아 판이 아이템을 서로 바꿔 그렸다. 겹치는 것은 새 번호로.
  void _fixItemIds() {
    var maxId = 0;
    for (final it in [...board, ...storage]) {
      if (it != null && it.id > maxId) maxId = it.id;
    }
    if (_nextId <= maxId) _nextId = maxId + 1;
    final seen = <int>{};
    for (final list in [board, storage]) {
      for (var i = 0; i < list.length; i++) {
        final it = list[i];
        if (it == null) continue;
        if (!seen.add(it.id)) {
          list[i] = it.withId(_nextId++);
          seen.add(list[i]!.id);
        }
      }
    }
  }

  /// 저장을 불러온 횟수: 화면이 '재화가 줄었다' 와 '저장이 바뀌었다' 를 가르는 데 (D-404).
  int loads = 0;

  bool loadJson(Map<String, dynamic> j) {
    // 되돌릴 사본은 깊은 복사 (toJson 이 살아 있는 목록 · 맵을 그대로 담으면, 불러오다 실패했을 때 사본까지 지워진다)
    final backup = jsonDecode(jsonEncode(toJson())) as Map<String, dynamic>;
    try {
      return _loadJson(j);
    } catch (e) {
      debugPrint('save load failed: $e');
      _loadJson(backup);
      return false;
    }
  }

  bool _loadJson(Map<String, dynamic> j) {
    // 3 = D-312 전 저장 (아래에서 단계를 옮긴다)
    if (j['v'] != saveVersion && j['v'] != 3) return false;
    if (!chainLevelsMigrated(j)) j = migrateChainLevels(j);
    // 경제 2판(별이 에너지에 비례)으로 옮기기: 남은 별은 4배, 부탁의 별은 다시 계산
    final econ = (j['econ'] as num?)?.toInt() ?? 1;
    DateTime? ts(String k) => j[k] == null
        ? null
        : DateTime.fromMillisecondsSinceEpoch((j[k] as num).toInt());

    loads++;
    // 떠 있던 게임이 재던 값은 버린다 (D-404): 다른 기기 저장으로 바꾸면 그 수입이 새 저장에 섞였다
    _clearScratch();
    _boostOn.clear();
    visitorUntil = guestTale = guestCard = null;
    guestId = 'visitor';
    coins = (j['coins'] as num).toDouble();
    _stars = (j['stars'] as num?)?.toInt() ?? 0;
    if (econ < 2) _stars *= 4;
    gems = (j['gems'] as num?)?.toInt() ?? 0;
    checkInCount = (j['checkIn'] as num?)?.toInt() ?? 0;
    _checkInDay = j['checkInDay'] as String? ?? '';
    stampDays
      ..clear()
      ..addAll([for (final e in (j['stamps'] as List? ?? const [])) '$e']);
    album
      ..clear()
      ..addAll([for (final e in (j['album'] as List? ?? const [])) '$e']);
    cards.clear();
    final cj = j['cards'];
    if (cj is Map) {
      for (final e in cj.entries) {
        final n = (e.value as num?)?.toInt() ?? 0;
        if (n > 0 && PhotoCard.parse('${e.key}') != null) cards['${e.key}'] = n;
      }
    } else {
      // D-239 전 저장: 앨범 사진을 일반 카드로 옮겨 담는다
      for (final (i, a) in album.indexed) {
        final c = PhotoCards.fromAlbum(a, i);
        cards[c.key] = (cards[c.key] ?? 0) + 1;
      }
    }
    _tripsFromJson(j);
    _cardTotals = null;
    newCards
      ..clear()
      ..addAll([
        for (final e in (j['newCards'] as List? ?? const []))
          if (cards.containsKey('$e')) '$e',
      ]);
    cardStreak = (j['cardStreak'] as num?)?.toInt() ?? 0;
    starDays
      ..clear()
      ..addAll({
        for (final e in ((j['starDays'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      });
    eventCostBase
      ..clear()
      ..addAll({
        for (final e in ((j['evBase'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      });
    eventGardens.clear();
    final eg = j['evGardens'];
    if (eg is Map) {
      for (final e in eg.entries) {
        eventGardens['${e.key}'] = {
          for (final v in (e.value as List? ?? const []))
            if (v is num) v.toInt(),
        };
      }
    }
    gardens
      ..clear()
      ..addAll([
        for (final e in (j['gardens'] as List? ?? const []))
          if (e is Map) GardenSnap.fromJson(e),
      ]);
    for (final (set, key) in [
      (stageFx, 'stageFx'),
      (stageFxOff, 'stageFxOff'),
    ]) {
      set
        ..clear()
        ..addAll([for (final e in (j[key] as List? ?? const [])) '$e']);
    }
    bloom = ((j['bloom'] as num?)?.toInt() ?? 0).clamp(0, Bloom.waters);
    bloomDay = j['bloomDay'] as String? ?? '';
    bonusSpecials = (j['bonusSp'] as num?)?.toInt() ?? 0;
    bookRowsClaimed
      ..clear()
      ..addAll([for (final e in (j['bookRows'] as List? ?? const [])) '$e']);
    _offers = [
      for (final o in (j['offers'] as List? ?? []))
        ShopOffer.fromJson((o as Map).cast<String, dynamic>()),
    ];
    _offersDay = j['offersDay'] as String? ?? '';
    _shopSeenDay = j['shopSeen'] as String? ?? '';
    _designSeenDay = j['designSeen'] as String? ?? '';
    _upgradeSeenLv
      ..clear()
      ..addAll({
        for (final e in ((j['upgSeenLv'] as Map?) ?? {}).entries)
          if (UpgradeType.values.any((t) => t.name == e.key))
            UpgradeType.values.byName(e.key as String): (e.value as num)
                .toInt(),
      });
    _seedSeen
      ..clear()
      ..addAll([for (final x in (j['seedSeen'] as List?) ?? const []) '$x']);
    revokedOrders
      ..clear()
      ..addAll([for (final x in (j['revoked'] as List?) ?? const []) '$x']);
    paidKnown = j['paid'] is List;
    paidIds
      ..clear()
      ..addAll([for (final x in (j['paid'] as List?) ?? const []) '$x']);
    passOrders
      ..clear()
      ..addAll({
        for (final e in ((j['evPassOrd'] as Map?) ?? const {}).entries)
          '${e.key}': '${e.value}',
      });
    passSteps
      ..clear()
      ..addAll({
        for (final e in ((j['evPassSt'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt(),
      });
    _gemRefillsToday = (j['gemRefills'] as num?)?.toInt() ?? 0;
    lifetimeCoins = (j['life'] as num?)?.toDouble() ?? coins;
    renewCount = (j['renew'] as num?)?.toInt() ?? 1;
    tutorial = (j['tut'] as num?)?.toInt() ?? -1;
    firstOrderBonus = j['fob'] == true;
    tipsSeen
      ..clear()
      ..addAll([for (final t in (j['tips'] as List?) ?? const []) '$t']);
    tipsKnown = j['tips'] != null;
    for (final t in tipsSeen) {
      if (t.startsWith(fxTip)) stageFx.add(t.substring(fxTip.length));
    }
    _ordersDay = j['ordDay'] as String? ?? '';
    _ordersToday = (j['ordToday'] as num?)?.toInt() ?? 0;
    _stampOrdersToday = (j['stOrdToday'] as num?)?.toInt() ?? _ordersToday;
    seedsTotal = (j['seedsT'] as num?)?.toInt() ?? 0;
    // 예전 저장(회차 코인 공식)은 '이번 회차 시작 때까지 번 코인'의 몫을 받은 것으로 본다 (광고 덤 · 옛 공식의 차이로 재단장이 오래 막히지 않게)
    final seedsC = (j['seedsC'] as num?)?.toInt();
    // D-270: seedV 없으면 옛 앱 저장. 옛 앱이 새 저장(이미 5배)을 다시 쓴 경우도 있어
    // 받은 씨앗×5 가 지금 몫을 넘지 않을 때만 옛 단위로 본다 (두 번 5배 방지)
    final oldUnits =
        (j['seedV'] as num? ?? 1) < 2 &&
        (seedsC == null ||
            seedsC * Renewal.seedScale <= Renewal.seedsFor(lifetimeCoins));
    if (oldUnits) seedsTotal *= Renewal.seedScale;
    seedsClaimed =
        (seedsC == null
            ? null
            : oldUnits
            ? seedsC * Renewal.seedScale
            : seedsC) ??
        min(
          seedsTotal,
          Renewal.seedsFor((j['runStart'] as num?)?.toDouble() ?? 0),
        );
    final fe = j['featured'];
    if (fe is List && fe.length == 3) {
      final fc = Chain
          .values[(fe[0] as num).toInt().clamp(0, Chain.values.length - 1)];
      _featured = (fc, (fe[1] as num).toInt().clamp(1, Chains.maxLevel(fc)));
      _featuredDay = fe[2] as String? ?? '';
    } else {
      _featured = null;
    }
    seeds = (j['seeds'] as num?)?.toInt() ?? 0;
    // D-268: 옛 단위 저장은 가진 씨앗도 5배로 (수입 배율은 그대로)
    if (oldUnits) seeds *= Renewal.seedScale;
    // 예전 저장(재단장 전)은 지금까지 번 코인을 이번 회차로 치지 않는다 (씨앗 과지급 방지)
    runStartCoins = (j['runStart'] as num?)?.toDouble() ?? lifetimeCoins;
    seedPerks.clear();
    for (final e in ((j['perks'] as Map?) ?? const {}).entries) {
      final k = SeedPerk.values.where((p) => p.name == e.key).firstOrNull;
      if (k != null) seedPerks[k] = (e.value as num).toInt();
    }
    final seedsWas = seeds;
    _tidyPerks((j['perks'] as Map?) ?? const {});
    prevRunCoins = (j['runPrev'] as num?)?.toDouble() ?? 0;
    runStartDay = (j['runDay'] as num?)?.toInt();
    priceRuns = (j['runPrice'] as num?)?.toInt() ?? 0;
    // D-431: '코인 들고 시작' 씨앗을 없앴다. 쓴 씨앗은 그대로 돌려준다
    final old = (j['perks'] as Map?)?['startCoins'];
    for (var i = 0; old is num && i < old; i++) {
      seeds += (6 * pow(1.6, i)).round();
    }
    level = (j['level'] as num?)?.toInt() ?? 1;
    xp = (j['xp'] as num?)?.toInt() ?? 0;
    final b = j['board'] as List;
    board = List<Item?>.filled(GameConfig.cellCount, null);
    for (var i = 0; i < b.length && i < board.length; i++) {
      if (b[i] != null)
        board[i] = Item.fromJson((b[i] as Map).cast<String, dynamic>());
    }
    unlockedCells = {
      ...GameConfig.startCells,
      for (final c in (j['cells'] as List? ?? [])) (c as num).toInt(),
    };
    final st = j['store'] as List? ?? const [];
    storage = List<Item?>.filled(
      st.length.clamp(Storage.startSlots, Storage.maxSlots),
      null,
    );
    for (var i = 0; i < st.length && i < storage.length; i++) {
      if (st[i] != null) {
        storage[i] = Item.fromJson((st[i] as Map).cast<String, dynamic>());
      }
    }
    _nextId = (j['nextId'] as num?)?.toInt() ?? 1;
    _fixItemIds();
    final up = (j['up'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final t in UpgradeType.values) {
      // 예전 저장의 바구니 속도(spawnSpeed) 단계는 에너지 회복 속도로 옮긴다.
      final v =
          up[t.name] ??
          (t == UpgradeType.energyRegen ? up['spawnSpeed'] : null);
      upgrades[t] = (v as num?)?.toInt() ?? 0;
    }
    final upb = j['upb'];
    upgradeBest.clear();
    for (final t in UpgradeType.values) {
      final v = upb is Map ? upb[t.name] : null;
      if (v is num && v > 0) upgradeBest[t] = v.toInt();
    }
    final starLv = lv(UpgradeType.orderStars);
    starKeep = econ == 4
        ? max(0, Econ.orderStarsBefore(starLv) - Econ.orderStars(starLv))
        : (j['starKeep'] as num?)?.toDouble() ?? 0;
    if (econ < 4 && !tipsSeen.contains(econTip)) {
      _keepChainIncome();
      // 업데이트하는 순간 손해 보는 것이 없게 (D-439)
      // 강화 도우미를 옛값(150)에 산 사람에게는 내린 만큼 돌려준다
      if (perkLv(SeedPerk.autoBuy) > 0) {
        seeds += 150 - Renewal.of(SeedPerk.autoBuy).costAt(0);
      }
      // 재단장한 사람의 자동 줄은 이번 회차부터 새 시작 단계로
      if (renewCount > 1) {
        for (final t in Upgrades.autoLines) {
          upgrades[t] = max(lv(t), Upgrades.autoStart);
        }
      }
    }
    final back = seeds - seedsWas;
    // 1.0.11: 자동 합치기 10단계 → 60단계 (같은 간격 이하가 되는 단계로 옮긴다)
    if (j['am2'] != true) {
      upgrades[UpgradeType.autoMerge] = Upgrades.migrateAutoMerge(
        lv(UpgradeType.autoMerge),
      );
    }
    // D-151: 오프라인 한도 10단계 → 40단계 (15분씩), 바구니 등급 계단
    if (j['upg2'] != true) {
      upgrades[UpgradeType.offlineCap] = min(
        40,
        lv(UpgradeType.offlineCap) * 4,
      );
    }
    basketStep = ((j['bStep'] as num?)?.toInt() ?? 0).clamp(
      0,
      Upgrades.tierSteps - 1,
    );
    autoSpawnOn = j['aso'] as bool? ?? true;
    autoBuyOn = j['abo'] as bool? ?? true;
    energy = (j['energy'] as num?)?.toInt() ?? GameConfig.energyStart;
    energyProgress = (j['ep'] as num?)?.toDouble() ?? 0;
    _adsDay = j['adsDay'] as String? ?? '';
    adsToday.clear();
    final ads = (j['ads'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final k in AdKind.values) {
      final v = (ads[k.name] as num?)?.toInt();
      if (v != null) adsToday[k] = v;
    }
    final hi = (j['hi'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final c in Chain.values) {
      highest[c] = (hi[c.name] as num?)?.toInt() ?? 1;
    }
    currentArea = (j['area'] as num?)?.toInt() ?? 0;
    areaBest = max(currentArea, (j['areaBest'] as num?)?.toInt() ?? 0);
    showcaseArea = (j['showcase'] as num?)?.toInt();
    // 지나온 구역 순서 (D-128). 예전 저장본은 이야기 구역 없이 순환하던 그대로.
    final ids = [for (final x in (j['areaIds'] as List? ?? [])) x as String];
    Garden.visited =
        (ids.isEmpty
                ? Garden.legacySequence(areaTop)
                : Garden.sequence(
                    areaTop,
                    from: ids.take(areaTop + 1).toList(),
                  ))
            .take(areaTop + 1)
            .toList();
    _basketsSeen = j['bSeen'] == null
        ? null
        : {for (final b in j['bSeen'] as List) (b as num).toInt()};
    placed = {for (final s in (j['placed'] as List? ?? [])) (s as num).toInt()};
    basket = (j['basket'] as num?)?.toInt() ?? 0;
    outfits = ((j['outfits'] as Map?) ?? {}).map(
      (k, v) => MapEntry('$k', '$v'),
    );
    ownedOutfits = {for (final s in (j['ownedOutfits'] as List? ?? [])) '$s'};
    decorStyle = ((j['styles'] as Map?) ?? {}).map(
      (k, v) => MapEntry('$k', (v as num).toInt()),
    );
    beds = {
      for (final MapEntry(:key, :value) in ((j['beds'] as Map?) ?? {}).entries)
        if (value is num && value >= 1)
          '$key': min(value.toInt(), FlowerBeds.maxStage),
    };
    ownedStyles = {for (final s in (j['ownedStyles'] as List? ?? [])) '$s'};
    // 새로 산 것 점 (D-231): 예전 저장본은 이미 가진 것을 모두 본 것으로 (업데이트하자마자 점이 쏟아지지 않게)
    seenGoods = j['seenGoods'] is List
        ? {for (final s in j['seenGoods'] as List) '$s'}
        : {
            for (final k in ownedOutfits) 'o:$k',
            for (final k in ownedStyles) 's:$k',
          };
    friends = {
      Friends.starter,
      for (final f in (j['friends'] as List? ?? [])) f as String,
    };
    deliveries
      ..clear()
      ..addAll(
        ((j['deliv'] as Map?) ?? {}).map(
          (k, v) => MapEntry(k as String, (v as num).toInt()),
        ),
      );
    orders = [
      for (final o in (j['orders'] as List? ?? []))
        Order.fromJson((o as Map).cast<String, dynamic>()),
    ];
    if (econ < 2) {
      orders = [
        for (final o in orders) o.withStars(orderStarsFor(o.chain, o.level)),
      ];
    }
    boosts.clear();
    for (final (k, key) in [
      (BoostKind.coins, 'boost'),
      (BoostKind.energy, 'boostE'),
      (BoostKind.lucky, 'boostL'),
    ]) {
      final t = ts(key);
      if (t != null) boosts[k] = t;
    }
    boostTrialOffered = j['bTrial'] == true;
    boostGains.clear();
    if (j['bGain'] case final Map m) {
      for (final e in m.entries) {
        final k = BoostKind.values.where((b) => b.name == e.key).firstOrNull;
        if (k != null && boosted(k))
          boostGains[k] = (e.value as num).toDouble();
      }
    }
    final bc = j['bCharge'] as List?;
    for (var b = 0; b < basketCharge.length; b++) {
      basketCharge[b] = bc != null && b < bc.length
          ? (bc[b] as num)
                .toDouble()
                .clamp(0, Chains.basketCharges[b])
                .toDouble()
          : Chains.basketCharges[b].toDouble();
    }
    _quotaDay = j['quotaDay'] as String? ?? '';
    _quotaRefillDay = j['quotaRenew'] as String? ?? '';
    Map<String, int> ints(Object? m) => {
      for (final e in ((m as Map?) ?? const {}).entries)
        e.key as String: (e.value as num).toInt(),
    };
    starOrdersUsed
      ..clear()
      ..addAll(ints(j['quotaUsed']));
    starOrdersBonus
      ..clear()
      ..addAll(ints(j['quotaBonus']));
    rerollsToday = (j['rerolls'] as num?)?.toInt() ?? 0;
    easyRerollsToday = (j['easyRerolls'] as num?)?.toInt() ?? 0;
    vaultOwned = {
      for (final c in (j['vault'] as List? ?? [])) (c as num).toInt(),
    };
    _passDay = j['passDay'] as String? ?? '';
    passAdsSkipped = (j['passAds'] as num?)?.toInt() ?? 0;
    passGemsGiven = (j['passGems'] as num?)?.toInt() ?? 0;
    friendLevels.clear();
    if (j['friendLv'] is Map) {
      for (final e in (j['friendLv'] as Map).entries) {
        friendLevels['${e.key}'] = (e.value as num).toInt();
      }
    } else {
      // 예전 저장: 호감도가 곧 효과였다 → 친구 레벨 2까지는 그대로 이어 준다
      for (final f in friends) {
        final a = min(affection(f), 2);
        if (a > 0) friendLevels[f] = a;
      }
    }
    // D-352: 편지가 늦게 열리게 바꾸기 전 저장. 그때 레벨로 이미 받은 편지는 보낸 것으로 (다시 오지 않게)
    lettersSent
      ..clear()
      ..addAll([
        if (j['letters'] is List)
          for (final x in j['letters'] as List) '$x'
        else
          for (final e in friendLevels.entries)
            for (final k in letters.keys)
              if (e.value >= k) '${e.key}:$k',
      ]);
    // D-312: 강화를 촘촘히 나눴다. 예전 단계는 1.5배(반올림)로 옮긴다 (친구 레벨 · 하트, 생산력 · 수익 · 반짝)
    final moved312 = j['lv312'] != true && _migrateLevels312();
    if (econ < 3) coins = min(coins, coinCapFor(level));
    passUntil = ts('passUntil');
    starterBought = j['starter'] as bool? ?? false;
    starterMore = j['starterMore'] as bool? ?? false;
    piggyGems = (j['piggy'] as num?)?.toInt() ?? 0;
    purchaseCount = (j['buys'] as num?)?.toInt() ?? 0;
    piggyNotified = (j['piggyN'] as num?)?.toInt() ?? 0;
    energyBundleDay = j['eBundleDay'] as String? ?? '';
    milestoneKey = j['msKey'] as String?;
    milestoneUntil = ts('msUntil');
    milestoneSeen
      ..clear()
      ..addAll([for (final x in (j['msSeen'] as List? ?? const [])) '$x']);
    eventId = j['evId'] as String?;
    eventStep = (j['evStep'] as num?)?.toInt() ?? 0;
    passDealEvent = j['evPassDeal'] as String?;
    passMonths = (j['passMonths'] as num?)?.toInt() ?? 0;
    eventDay = j['evDay'] as String? ?? '';
    questDay = j['qDay'] as String? ?? '';
    lastVisitAt = ts('lastVisit');
    // 예전 저장본은 마지막으로 놓은 때를 모른다: 오늘 놓은 것으로 치고 이틀 뒤부터 센다 (D-351)
    _lastDecorAt =
        ts('decorAt') ??
        (placed.isNotEmpty || currentArea > 0 || renewCount > 1
            ? _clock()
            : null);
    stampStars = (j['stampStars'] as num?)?.toInt() ?? 0;
    questCounts.clear();
    final qc = j['qCounts'];
    if (qc is Map) {
      for (final k in QuestKind.values) {
        final v = qc[k.name];
        if (v is num) questCounts[k] = v.toInt();
      }
    }
    List<int> evInts(String k) => [
      for (final x in (j[k] as List? ?? const []))
        if (x is num) x.toInt(),
    ];
    List<String> strs(String k) => [
      for (final x in (j[k] as List? ?? const [])) '$x',
    ];
    eventClaimedFree
      ..clear()
      ..addAll(evInts('evFree'));
    eventClaimedPrem
      ..clear()
      ..addAll(evInts('evPrem'));
    eventPasses
      ..clear()
      ..addAll(strs('evPass'));
    souvenirs
      ..clear()
      ..addAll(strs('souvenirs'));
    keepsakes
      ..clear()
      ..addAll(strs('keeps'));
    dress
      ..clear()
      ..addAll(strs('dress'));
    dressNew
      ..clear()
      ..addAll(strs('dressNew').where(dress.contains));
    String? worn(String k, DressKind kind) =>
        dress.contains('${kind.name}:${j[k]}') ? j[k] as String : null;
    _skin = worn('skin', DressKind.set);
    _ring = worn('ring', DressKind.ring);
    final fj = (j['field'] as Map?) ?? const {};
    fieldBg = fj['bg'] as String?;
    field
      ..clear()
      ..addAll([
        for (final e in (fj['p'] as List? ?? const [])) ?FieldPiece.fromJson(e),
      ]);
    fieldLandmark = (fj['lm'] as num?)?.toInt();
    fieldLandmarkX = (fj['lx'] as num?)?.toDouble() ?? FieldGarden.landmarkX;
    fieldLandmarkY = (fj['ly'] as num?)?.toDouble() ?? FieldGarden.landmarkY;
    fieldLandmarkScale = ((fj['ls'] as num?)?.toDouble() ?? 1)
        .clamp(FieldGarden.lmMinScale, FieldGarden.lmMaxScale)
        .toDouble();
    final ft = j['fTheme'];
    fieldThemeWeek = ft is List ? (ft.firstOrNull as num?)?.toInt() ?? -1 : -1;
    fieldThemesDone = ft is List && ft.length > 1
        ? (ft[1] as num?)?.toInt() ?? 0
        : 0;
    fieldThemeSeen = (j['fSeen'] as num?)?.toInt() ?? -1;
    _fieldPick = switch (j['fPick']) {
      [final num w, final String id] => (w.toInt(), id),
      _ => null,
    };
    badges
      ..clear()
      ..addAll(strs('badges'));
    diaryFound
      ..clear()
      ..addAll(evInts('diary'));
    storyIntroSeen = j['storyIntro'] as bool? ?? false;
    pendingLetters
      ..clear()
      ..addAll(strs('letterQ'));
    lastLetterAt = ts('letterAt');
    episodeFriend = j['epF'] as String?;
    episodeStep = (j['epS'] as num?)?.toInt() ?? 0;
    episodesDone
      ..clear()
      ..addAll(strs('epDone'));
    episodeParts
      ..clear()
      ..addAll({
        for (final e in ((j['epParts'] as Map?) ?? const {}).entries)
          if (e.value is num && !episodesDone.contains('${e.key}'))
            '${e.key}': (e.value as num).toInt().clamp(
              0,
              episodeLevels.length - 1,
            ),
      });
    episodeParts2
      ..clear()
      ..addAll({
        for (final e in ((j['epParts2'] as Map?) ?? const {}).entries)
          if (e.value is num)
            '${e.key}': (e.value as num).toInt().clamp(
              0,
              episodeLevels2.length,
            ),
      });
    lastEpisodeAt = ts('epAt');
    eventStorySeen
      ..clear()
      ..addAll(strs('evStory'));
    // 이야기가 생기기 전에 이미 끝낸 구역의 페이지는 조용히 채워 둔다 (선물 없이, 일기장에서 읽을 수 있게)
    // (D-140) 예전에는 재단장 한 번이면 1부 전체를 채웠다. 재단장은 정원을 그대로 두므로
    // 아직 끝내지 않은 구역의 페이지는 다시 뺀다 → 그 구역을 끝낼 때 페이지 · 선물이 제대로 온다.
    final done = <int>{};
    for (final a in Garden.firstAreas(areaTop - 1)) {
      final p = diaryPageOf(a);
      if (p != null && p <= part1Last) done.add(p);
    }
    diaryFound
      ..removeWhere((p) => p <= part1Last && !done.contains(p))
      ..addAll(done);
    boughtPacks
      ..clear()
      ..addAll([for (final x in (j['packs'] as List? ?? const [])) '$x']);
    invitedBy = j['invitedBy'] as String?;
    invitedAt = ts('invitedAt');
    inviteRewarded
      ..clear()
      ..addAll([
        for (final x in (j['inviteRewarded'] as List? ?? const [])) '$x',
      ]);
    shareDay = j['shareDay'] as String? ?? '';
    // 앞 회차 수입이 섞여 저장된 것 (D-404): 5분에 이번 회차 전부를 벌어도 시간당 12배까지다
    // (runSecs 가 없는 저장 = 1.3.3 까지). 옳은 값이면 다 자란 회차로 이어 간다.
    final secs = (j['runSecs'] as num?)?.toDouble();
    _resetEarn();
    earnRate = (j['earnRate'] as num?)?.toDouble() ?? 0;
    if (secs == null && renewCount > 1 && earnRate > runCoins * 12) {
      earnRate = 0;
    }
    runSecs = secs ?? (earnRate > 0 ? 2 * _earnMemory : 0);
    landmarks
      ..clear()
      ..addAll({
        for (final e in ((j['landmarks'] as Map?) ?? const {}).entries)
          if (int.tryParse('${e.key}') != null && e.value is num)
            int.parse('${e.key}'): (e.value as num).toInt().clamp(
              0,
              Landmarks.maxLevel,
            ),
      });
    // D-394 앞의 저장: 장식 8개로 이미 완성 축하까지 본 구역은 그대로 완성
    goalNoted = j['goal'] is String ? j['goal'] as String : '';
    renewNoted = (j['renewNoted'] as num?)?.toInt() ?? 0;
    bareArea = j['lmRule'] != null
        ? (j['bareArea'] as num?)?.toInt()
        : decorFull && landmarkLevel(currentArea) == 0
        ? currentArea
        : null;
    landmarkSeen
      ..clear()
      ..addAll({
        if (j['letters'] is! List)
          // D-352 전 저장: 옛 레벨로 이미 본 모습은 그대로 둔다
          for (final e in landmarks.entries)
            if (Landmarks.stageOf(e.value, Landmarks.stageAtBefore) >
                Landmarks.stageOf(e.value))
              e.key: Landmarks.stageOf(e.value, Landmarks.stageAtBefore),
        for (final e in ((j['landmarkSeen'] as Map?) ?? const {}).entries)
          if (int.tryParse('${e.key}') != null && e.value is num)
            int.parse('${e.key}'): (e.value as num).toInt().clamp(
              1,
              Landmarks.stageAt.length,
            ),
      });
    starterOfferUntil = ts('starterUntil');
    starterShows = (j['starterShows'] as num?)?.toInt() ?? 0;
    hintMiss = (j['hintMiss'] as num?)?.toInt() ?? 0;
    // 예전 저장: 이미 끝난 패스는 '끝났어요' 창을 새로 띄우지 않는다
    bigNoticeDay = j['bigNoticeDay'] as String? ?? '';
    gardenPassPromos = (j['gpPromos'] as num?)?.toInt() ?? 0;
    gardenPassPromoAt = j['gpPromoAt'] is num
        ? DateTime.fromMillisecondsSinceEpoch((j['gpPromoAt'] as num).toInt())
        : null;
    final pp = j['ppPromo'];
    final hasPp = pp is List && pp.length == 3;
    passPromoEvent = hasPp ? pp[0] as String? ?? '' : '';
    passPromoCount = hasPp ? (pp[1] as num?)?.toInt() ?? 0 : 0;
    passPromoLastStep = hasPp ? (pp[2] as num?)?.toInt() ?? 0 : 0;
    passNoticeSeen =
        (j['passNoticeSeen'] as num?)?.toInt() ??
        (passUntil != null && !passUntil!.isAfter(now) ? 3 : 0);
    boostTokens.clear();
    for (final e in ((j['boostTokens'] as Map?) ?? const {}).entries) {
      final k = BoostKind.values.where((b) => b.name == e.key).firstOrNull;
      if (k != null) boostTokens[k] = (e.value as num).toInt();
    }
    // 예전 저장은 지금 가진 것을 본 것으로 (업데이트하자마자 점이 뜨지 않게)
    boostTokensSeen.clear();
    final seen = j['boostSeen'] as Map?;
    if (seen == null) {
      boostTokensSeen.addAll(boostTokens);
    } else {
      for (final e in seen.entries) {
        final k = BoostKind.values.where((b) => b.name == e.key).firstOrNull;
        if (k != null) boostTokensSeen[k] = (e.value as num).toInt();
      }
    }
    effects = {for (final x in (j['effects'] as List? ?? [])) '$x'};
    effectOn = j['effectOn'] as String?;
    _migrateStorage();
    coinBagReadyAt = ts('bag');
    _maxDay = (j['maxDay'] as num?)?.toInt() ?? 0;
    _trustDay = (j['trustDay'] as num?)?.toInt() ?? 0;
    lastSeen = ts('seen') ?? now;
    _clockFloor = ts('clockFloor');
    // 저장한 때보다 기기 시계가 뒤에 있으면 그때부터 (위 now 규칙과 같다)
    if (_maxSeen == null || lastSeen.isAfter(_maxSeen!)) _maxSeen = lastSeen;
    nextVisitorAt = ts('visitorNext') ?? now.add(GameConfig.visitorFirst);
    guestStep = ((j['guestStep'] as num?)?.toInt() ?? 0).clamp(0, guestTales);
    guestThanks = j['guestThanks'] == true;
    lastGuestAt = ts('guestAt');
    // 와 있던 손님은 앱을 껐다 켜도 그대로 있다
    if (Friends.guests.any((f) => f.id == j['guestHere'])) {
      guestId = j['guestHere'] as String;
      visitorUntil = now.add(guestWait);
      guestCard = PhotoCard.parse('${j['guestCard']}');
      if (j['guestTale'] == true && guestStep < guestTales) {
        guestTale = guestStep;
        guestId = Friends.guests[guestStep ~/ guestParts].id;
      }
    }
    lastTaleAt = ts('taleAt');
    _guestAfterOpen();
    totalMerges = (j['merges'] as num?)?.toInt() ?? 0;
    specialSeen
      ..clear()
      ..addAll([
        for (final x in (j['spSeen'] as List? ?? const [])) (x as num).toInt(),
      ]);
    _giftGemDay = j['spGemDay'] as String? ?? '';
    _giftStarDay = j['spStarDay'] as String? ?? '';
    _giftStarCount = (j['spStarN'] as num?)?.toInt() ?? 0;
    _specialDay = j['spDay'] as String? ?? '';
    specialsToday = (j['spToday'] as num?)?.toInt() ?? 0;
    stats.clear();
    final savedStats = (j['stats'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final k in Stat.values) {
      final v = (savedStats[k.name] as num?)?.toInt();
      if (v != null) stats[k] = v;
    }
    if (savedStats.isEmpty) stats[Stat.merges] = totalMerges; // 예전 저장
    startedAt = ts('born') ?? _guessStart();
    achClaimed
      ..clear()
      ..addAll(
        ((j['ach'] as Map?) ?? {}).map(
          (k, v) => MapEntry(k as String, (v as num).toInt()),
        ),
      );
    mail = [
      for (final m in (j['mail'] as List? ?? []))
        Mail.fromJson((m as Map).cast<String, dynamic>()),
    ];
    // D-312 기존 유저 보상: 강화 개편 안내 + 다이아 (한 번만)
    // 돌려준 씨앗은 쪽지로도 알린다 (D-439)
    if (back > 0) {
      mail.add(
        Mail(
          id: 'seeds-140',
          kind: MailKind.notice,
          from: 'team',
          titleKey: 'mail.seeds140Title',
          bodyKey: 'mail.seeds140',
          args: {'n': '$back'},
          at: now,
        ),
      );
    }
    if (moved312 && !mail.any((m) => m.id == 'comp-312')) {
      mail.add(
        Mail(
          id: 'comp-312',
          kind: MailKind.notice,
          from: 'team',
          titleKey: 'mail.comp312Title',
          bodyKey: 'mail.comp312',
          reward: const Reward(gems: 100),
          at: now,
        ),
      );
    }
    nextFriendGiftAt = ts('fgNext');
    nextFriendGiftFrom = j['fgFrom'] as String?;
    _playDay = j['playDay'] as String? ?? '';
    _morningDay = j['mornDay'] as String? ?? '';
    _backDue = false;
    _welcomeSent = j['welcome'] as bool? ?? mail.isNotEmpty;
    firstDayRefills = (j['fdr'] as num?)?.toInt() ?? 0;
    notifyThanked = j['nThx'] as bool? ?? false;
    _sendWelcome();
    _updateSeen = (j['updateSeen'] as num?)?.toInt() ?? 0;
    _expireMail();
    _catchUpKeepsakes();
    _catchUpDress();
    _catchUpPassCards();
    final sh = (j['seenHi'] as Map?)?.cast<String, dynamic>() ?? {};
    for (final c in Chain.values) {
      seenHighest[c] = (sh[c.name] as num?)?.toInt() ?? (highest[c] ?? 1);
    }
    if (((j['achV'] as num?) ?? 1) < OldAchievements.version)
      _moveAchievements();
    savedAt = ts('savedAt');
    notifyListeners();
    // 한도 · 친구 레벨 · 패스를 다 읽은 뒤에 부탁을 채운다 (예전 저장의 막힌 낮은 부탁도 바꾼다)
    _refreshOrdersForTier();
    _fillOrders();
    return true;
  }

  @override
  void dispose() {
    _events.close();
    super.dispose();
  }
}
