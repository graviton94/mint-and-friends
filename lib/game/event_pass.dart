// 월간 이벤트 패스 (D-112, 기획: docs/plan/monthly_events.md).
// 매달 컨셉 하나. 하루 퀘스트 4개 중 3개 = 사다리 1칸 (하루 한 칸), 20칸. 칸마다 무료 · 패스 보상.
// 패스는 그달에만 (달 중간에 사도 지난 칸의 패스 보상까지 받는다).

import 'tuning.dart';

/// 이달의 이벤트 정의. 그림(배너)이 들어온 달만 열린다.
class EventDef {
  final String id; // 'onsen' (그림 · 문구 키)
  final int year;
  final int month;
  final String friend; // 패스 최종 의상을 입는 친구
  final String outfit; // 의상 id (Outfits 에 없어도 됨: 이벤트 전용)

  /// 무료 최종 보상: 기념품 장식 id (null 이면 정원 효과 [effect]).
  final String? souvenir;
  final String? effect;
  const EventDef(
    this.id,
    this.year,
    this.month,
    this.friend,
    this.outfit, {
    this.souvenir,
    this.effect,
  });

  String get banner => 'assets/art/events/${id}_banner.webp';
  String get badge => 'assets/art/badges/$id.webp';
}

/// 오늘의 퀘스트 넷. 창에 보이는 차례 그대로 (D-474).
enum QuestKind { visit, merge, spark, ad }

enum RewardKind {
  energy,
  coins,
  stars,
  gems,
  boostCoins,
  boostEnergy,
  boostLucky,
  badge,
  finale,
}

/// 사다리 한 칸의 보상 하나. coins = 시간당 수입 n시간치, stars = 다음 장식 값의 n%.
class StepReward {
  final RewardKind kind;
  final int amount;
  const StepReward(this.kind, this.amount);
}

class EventPass {
  static const int steps = 20;

  /// 하루에 칸을 오르려면 퀘스트 몇 개.
  static const int questsNeeded = 3;

  static Map<QuestKind, int> get target => {
    QuestKind.merge: 30, // 합치기 30번
    // 반짝 아이템 쓰기 (D-474, 원격 event_spark_quest): 넷 중 가장 오래 걸려, 이벤트 광고로 넘기기 좋은 자리
    QuestKind.spark: Tuning.eventSparkQuest,
    // 하루 두 번 들르기 (2시간 이상 떨어져서, D-116): 귀찮으면 광고 퀘스트로 대신 (4개 중 3개면 되므로)
    // D-352: 3 → 2. 아침저녁으로 오고 광고를 안 보는 유저는 칸을 채울 수 없었다
    QuestKind.visit: 2,
    QuestKind.ad: 1, // 광고 1번 (광고 없이 보상 받는 사람은 저절로)
  };

  static const List<EventDef> events = [
    EventDef('onsen', 2027, 1, 'bori', 'onsen', souvenir: 'onsen'),
    EventDef('cocoa', 2027, 2, 'dubu', 'cocoa', souvenir: 'cocoa'),
    EventDef('bloom', 2027, 3, 'kongtteok', 'bloom', souvenir: 'bloom'),
    EventDef('rain', 2027, 4, 'kwak', 'rain', effect: 'rain'),
    EventDef('leafy', 2027, 5, 'bangul', 'leafy', souvenir: 'leafy'),
    EventDef('rainbow', 2027, 6, 'nabi', 'rainbow', effect: 'rainbow'),
    EventDef('beach', 2027, 7, 'bogeul', 'beach', souvenir: 'beach'),
    EventDef('meteor', 2027, 8, 'porong', 'meteor', effect: 'meteor'),
    EventDef('moon', 2027, 9, 'mochi', 'moon', souvenir: 'moon'),
    EventDef('harvest', 2027, 10, 'dotori', 'harvest', souvenir: 'harvest'),
    EventDef('camp', 2027, 11, 'danpung', 'camp', effect: 'camp'),
    EventDef('snowfest', 2027, 12, 'pposong', 'snowfest', souvenir: 'snowfest'),
  ];

  static EventDef? at(int year, int month) =>
      events.where((e) => e.year == year && e.month == month).firstOrNull;

  static EventDef? byId(String id) =>
      events.where((e) => e.id == id).firstOrNull;

  /// 무료 줄 (다이아 합 30).
  static const List<StepReward> free = [
    StepReward(RewardKind.energy, 20),
    StepReward(RewardKind.coins, 1),
    StepReward(RewardKind.stars, 10),
    StepReward(RewardKind.boostLucky, 15),
    StepReward(RewardKind.gems, 5),
    StepReward(RewardKind.energy, 30),
    StepReward(RewardKind.coins, 2),
    StepReward(RewardKind.boostCoins, 30),
    StepReward(RewardKind.stars, 15),
    StepReward(RewardKind.badge, 1),
    StepReward(RewardKind.energy, 30),
    StepReward(RewardKind.coins, 3),
    StepReward(RewardKind.boostEnergy, 30),
    StepReward(RewardKind.stars, 20),
    StepReward(RewardKind.gems, 15),
    StepReward(RewardKind.energy, 40),
    StepReward(RewardKind.coins, 4),
    StepReward(RewardKind.gems, 10),
    StepReward(RewardKind.stars, 25),
    StepReward(RewardKind.finale, 1),
  ];

  /// 패스 줄 (다이아 합 130).
  static const List<StepReward> premium = [
    StepReward(RewardKind.gems, 10),
    StepReward(RewardKind.energy, 50),
    StepReward(RewardKind.boostCoins, 60),
    StepReward(RewardKind.coins, 4),
    StepReward(RewardKind.gems, 15),
    StepReward(RewardKind.energy, 60),
    StepReward(RewardKind.boostEnergy, 60),
    StepReward(RewardKind.coins, 6),
    StepReward(RewardKind.gems, 15),
    StepReward(RewardKind.gems, 20),
    StepReward(RewardKind.energy, 80),
    StepReward(RewardKind.boostLucky, 60),
    StepReward(RewardKind.coins, 8),
    StepReward(RewardKind.gems, 20),
    StepReward(RewardKind.energy, 100),
    StepReward(RewardKind.boostCoins, 120),
    StepReward(RewardKind.coins, 12),
    StepReward(RewardKind.gems, 30),
    StepReward(RewardKind.energy, 120),
    StepReward(RewardKind.finale, 1),
  ];

  /// 이벤트 그림(배너)이 들어왔는지 (Art.init 이 연결). 그림이 없는 달은 열지 않는다.
  static bool Function(EventDef e) ready = (_) => true;

  /// 미리보기 · 테스트용: 날짜와 상관없이 이 이벤트를 연다.
  static EventDef? debugEvent;

  /// 들르기 퀘스트: 앞 방문과 이만큼 떨어져야 한 번으로 센다.
  static const Duration visitGap = Duration(hours: 2);

  /// 무료 최종 선물(기념품 · 정원 효과) 하나마다 정원 매력.
  static const double souvenirCharm = 0.005;

  /// 무료 최종 선물로 받는 정원 효과들 (상점에서 산 계절 효과는 들어가지 않는다).
  static final Set<String> giftEffects = {
    for (final e in events)
      if (e.effect != null) e.effect!,
  };
}
