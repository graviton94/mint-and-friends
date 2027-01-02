import 'config.dart';

/// 출시 뒤 앱 업데이트 없이 바꿀 수 있는 경제 변수 (Firebase Remote Config, 바이블 D-014).
/// 값은 게임 코드의 기본값이고, RemoteTuning 이 서버 값으로 덮어쓴다. 범위를 벗어난 값은 무시한다.
class Tuning {
  /// 에너지 1 회복 간격(초).
  static double energyRegenSeconds = 150;

  /// 에너지 광고 1회 보상.
  static int energyAdAmount = 20;

  /// 다이아 에너지 충전: 첫 가격 · 같은 날 다시 살 때 오르는 폭 · 상한.
  static int refillBase = 60;
  static int refillStep = 30;
  static int refillMax = 150;

  /// 낮은 단계 부탁 확률 (판에 남는 낮은 아이템 소모처).
  static double easyOrderChance = 0.33;

  /// 부탁 단계 중심 이동 (D-189): 음수면 부탁이 낮아져 더 자주 전달한다. 별 · 코인은 에너지 비례라 하루 별은 그대로.
  static double orderLevelShift = -1;

  /// 큰 부탁(D-347)의 별 배율: 단계가 오른 만큼의 별에 곱한다. 0 = 큰 부탁 없음.
  static double bigOrderStars = 0.8;

  /// 구조 부탁 확률.
  static double rescueChance = 0.25;

  /// 정리 부탁 확률: 바구니보다 낮은 아이템이 판에 있을 때 새 부탁이 그것을 원할 확률 (D-054).
  static double cleanupChance = 0.15;

  /// 오늘의 시장 가격 계수 (에너지값 × (base + 2·레벨)).
  static int marketPriceBase = 10;

  /// 정원 재단장: 씨앗 1개당 영구 수입 · 씨앗 공식 기준 코인 (D-031).
  /// D-268: 씨앗을 5배로 잘게 나눠서 1개당 0.10 → 0.02 (씨앗 15개 = 예전 3개와 같은 배율).
  static double seedIncome = 0.02;

  /// D-252: 씨앗 3개(지금 15개) = 누적 162억, 바구니 11등급과 비슷한 날 찬다.
  static double seedCoinBase = 6e8;

  /// 씨앗 몫 = 5 × (누적 코인 ÷ 기준)^[seedPower]. D-268: 0.4 로 올려 봤더니 오래 하는 유저 씨앗이
  /// 45일에 30만 개로 폭주하고 코인이 남아돌았다 (balance_sim) → 세제곱근 유지, 원격으로만 조정.
  static double seedPower = 1 / 3;

  /// 코인 수입 · 가격 전체 배율 (인플레이션 조정용, 둘 다 같은 배율이라 비율은 그대로).
  static double coinScale = 1.0;

  /// 구역 꾸미기 별 합계 배율 (구역 진행 속도 A/B).
  static double areaStarScale = 1.6;

  /// 다 꾸민 구역에서 다음 구역으로 길을 놓는 별 배율 (다음 구역 가장 싼 장식 × 이 값, D-223: 시뮬 0.5 = 플레이 10~20분).
  static double pathScale = 0.5;

  /// 회차별 바구니 등급 상한 (D-178 · D-180): 1회차 [runCapBase] · 회차마다 +[runCapStep].
  static int runCapBase = 13;
  static int runCapStep = 1;

  /// 이 버전 코드보다 낮은 앱은 필수 업데이트 (전체 화면). 0 = 없음.
  static int minVersionCode = 0;

  /// 지금 스토어에 올라간 최신 버전 코드 (Play 가 늦게 알려 줄 때 업데이트 안내용).
  static int latestVersionCode = 0;

  /// 친구 한 명의 하루 별 부탁 기본 횟수 (테스트 중 원격으로 조정).
  static int orderQuotaPerFriend = 3;

  /// 하루 별 부탁 총량 상한 (D-230): 친구가 늘어도 이 수에서 멈춘다 (광고 · 패스 · 친구 단계 보너스는 그 위에). 0 = 없음.
  static int orderQuotaCap = 40;

  /// 광고로 별 부탁을 더 받을 때 같이 주는 에너지 (D-230). 0 = 안 줌.
  static int quotaAdEnergy = 30;

  /// 7장 사과 과수원을 여는가 (D-128, 원격 area_orchard_open 1 = 열림).
  static bool orchardOpen = false;

  /// 7장 초대장을 보내기 시작하는가 (원격 area_orchard_invite 1).
  static bool orchardInvite = false;

  /// 8장 버섯 숲을 여는가 (D-280, 원격 area_mushroom_forest_open 1 = 열림) · 초대장 (area_mushroom_forest_invite).
  static bool forestOpen = false;
  static bool forestInvite = false;

  /// 9장 구름 정원을 여는가 (D-282, 원격 area_cloud_garden_open 1 = 열림) · 초대장 (area_cloud_garden_invite).
  static bool cloudOpen = false;
  static bool cloudInvite = false;

  /// 10장 대나무 찻집 · 11장 과자 마을 · 12장 온천 마을 (D-333): 원격 area_(구역)_open · area_(구역)_invite.
  static bool bambooOpen = false;
  static bool bambooInvite = false;
  static bool candyOpen = false;
  static bool candyInvite = false;
  static bool springOpen = false;
  static bool springInvite = false;

  /// 이야기 정원이 열리는 날 (D-433, 원격 area_(구역)_day = yyyymmdd, 0 = 아직 정하지 않음).
  /// 남은 날을 보여 주는 데만 쓴다. 여는 것은 area_(구역)_open.
  static const Map<String, int> areaDaysDefault = {
    'mushroom_forest': 20270115,
    'cloud_garden': 20270315,
    'bamboo_garden': 20270520,
    'candy_village': 20270722,
    'hot_spring': 20270920,
  };
  static final Map<String, int> areaDays = {...areaDaysDefault};

  /// 모두의 꽃에 물 한 번 주는 별 (D-436).
  static int bloomStars = 100000;

  /// 깜짝 손님의 광고 선물 별 (D-455): 지금 정원 꾸미기 별 총합의 몫 · 적어도 하루 버는 별의 몫.
  static double guestStarShare = 0.015, guestStarDay = 0.05;

  /// 깜짝 손님이 사진 카드도 들고 올 확률.
  static double guestCardRate = 0.1;

  /// 친구 여행 (D-298): 켜기 · 비용(시간당 수입 × 시간) · 코인 선물 배율 · 인기 여행지 덮어쓰기.
  /// 비용 기준은 플레이 중 수입(earnRate)이라 하루 실제 수입이 1~1.5시간치 정도 (시뮬 A, D-298).
  /// 0.35(21분치)는 지갑에 1.5~2번치밖에 없어 너무 비쌌다 (가벼운 유저는 한 번도 못 보내는 날도) → 0.2(12분치), D-305
  /// → 0.1(6분치), D-417. 선물 배율을 함께 올려 돌아오는 코인은 그대로다.
  /// [tripPopularMask] 0 = 자동 (1·5·9 / 2·6·10 / 3·7·11 / 4·8·12 주마다), 아니면 스테이지 비트.
  static bool tripOpen = true;
  static double tripCostHours = 0.1;

  /// 친구 레벨 한 단계마다 가격 배율 (D-312: 한도 60).
  static double friendCostGrowth = 1.15;

  /// 반짝 강화 쪼개기 (D-312): k 배 단계 · 단계당 효과와 가격은 1/k · 레벨 문턱도 1/k.
  static int sparkSplit = 2;

  /// 생산력 · 수익 줄 쪼개기 (D-312): k 배 단계 · 단계당 효과 1/k · 가격 성장 k제곱근.
  static int powerSplit = 2;

  /// 생산력 10단계 계단 배율.
  static double powerMilestone = 1.12;

  /// 생산력 · 수익 · 반짝 가격이 오르는 속도 (1 = 지금, 클수록 어렵게).
  static double costSteep = 1.0;

  /// 반짝 강화 단계마다 필요한 플레이어 레벨 (D-312 시뮬 중, 기본 1.5).
  static double sparkGateStep = 1.5;

  /// 바구니 등급 12 뒤 등급마다 필요한 플레이어 레벨 (D-312 시뮬 중, 기본 5).
  static double basketLateGateStep = 5.0;

  /// 바구니 등급 12 뒤 등급마다 가격 배율 (기본 5).
  static double basketLateGrowth = 6.0;

  /// 코인 선물은 비용의 몇 배인가 (D-407). 1배면 낸 만큼만 돌아와 보낼 까닭이 없다.
  /// 이번 주에 또 가서 절반이 되어도 비용보다 많아야 하니 2 보다 크게 둔다.
  static double tripCoinReturn = 5.0;

  /// 화단 (D-414): 정원 하나를 모두 금빛으로 만드는 별 = 그 정원을 꾸민 별 × 이 값. 0 이면 닫힌다.
  static double bedShare = 0.3;

  /// 이벤트 정원 장식 하나 = 하루 별 수입의 몇 배 (D-472, 원격 event_share).
  static double eventShare = 0.6;

  /// 본 정원 장식보다 싸게 맞출 때 제 값의 몇 배까지 내리나 (D-475, 원격 event_low, 1 = 맞추지 않음).
  static double eventLow = 0.67;

  /// 이벤트 하루 퀘스트: 반짝 아이템을 몇 개 쓰나 (D-474, 원격 event_spark_quest).
  static int eventSparkQuest = 5;

  /// '더 많이!'로 한 단계 올린 부탁의 별 = 아이템 값의 몇 배 (D-477, 원격 reroll_stars).
  static double rerollStars = 1.1;
  static int tripPopularMask = 0;
  static int tripPopularShift = 0;

  /// 사진 카드 희소성 (D-306): 선물 순서 10칸에 엽서 몇 번(1 · 2) · 인기 주간 엽서 수(1 · 2) ·
  /// 한 주에 여행 사진 카드 최대(0 = 제한 없음, 다 차면 그 주 엽서 차례는 별로) · 카드 하나에 엽서 수.
  static int tripPostcardEvery = 2;
  static int tripPopularPostcards = 2;
  static int tripCardsPerWeek = 3;
  static int tripPostcardsPerCard = 4;

  // ---- 강화 값 (D-444): 앱을 고치지 않고 서버에서 조절한다. 비어 있으면 config.dart 의 값.
  // 키 이름: up_base_(강화) 시작 값 · up_growth_(강화) 단계마다 곱하는 수 · up_open_(강화) 여는 값.
  // 이미 산 단계는 그대로고, 다음 단계의 값만 바뀐다.
  static final Map<UpgradeType, double> upBase = {}, upGrowth = {}, upOpen = {};

  /// 시작 값 · 여는 값은 기본의 10분의 1 ~ 10배, 증가율은 (증가율 - 1) 의 0.7 ~ 1.4배까지만 받는다.
  static final Map<String, (num, num, void Function(num))> _upKeys = {
    for (final d in Upgrades.all)
      if (d.maxLevel > 0) ...{
        'up_base_${d.type.name}': (
          d.baseCost / 10,
          d.baseCost * 10,
          (v) => upBase[d.type] = v.toDouble(),
        ),
        // 바구니 등급은 구간마다 증가율이 달라 시작 값만
        if (d.type != UpgradeType.basketTier)
          'up_growth_${d.type.name}': (
            1 + (d.costGrowth - 1) * 0.7,
            1 + (d.costGrowth - 1) * 1.4,
            (v) => upGrowth[d.type] = v.toDouble(),
          ),
        if (d.unlockCost > 0)
          'up_open_${d.type.name}': (
            d.unlockCost / 10,
            d.unlockCost * 10,
            (v) => upOpen[d.type] = v.toDouble(),
          ),
      },
  };
  static Map<String, Object> get _upDefaults => {
    for (final d in Upgrades.all)
      if (d.maxLevel > 0) ...{
        'up_base_${d.type.name}': d.baseCost,
        if (d.type != UpgradeType.basketTier)
          'up_growth_${d.type.name}': d.costGrowth,
        if (d.unlockCost > 0) 'up_open_${d.type.name}': d.unlockCost,
      },
  };

  /// 부탁 별 강화의 단계당 효과: 처음 스무 단계 · 101단계부터 (사이는 고르게, D-443).
  static double starStepFirst = 0.003, starStepLast = 0.008;

  /// 앞 회차에 올려 본 단계의 값 몫 (D-404) · 회차마다 비싸지는 배율 (D-431).
  static double reclimbCost = 0.25, runPrice = 1.15;

  /// 재단장 조건(직전 회차의 몇 배를 벌어야 하나)과 영구 강화 값의 배수 (1 = 기본).
  static double runGateScale = 1,
      landmarkScale = 1,
      friendScale = 1,
      styleScale = 1,
      tripUpScale = 1;

  /// 경제 값을 바꿀 때마다 1씩 오르는 번호. 하루 기록에 함께 남겨 바꾸기 전과 뒤를 비교한다.
  static int econRev = 0;

  /// 서버 키 → (최소, 최대, 적용).
  static final Map<String, (num, num, void Function(num))> keys = {
    'energy_regen_seconds': (60, 600, (v) => energyRegenSeconds = v.toDouble()),
    'energy_ad_amount': (5, 100, (v) => energyAdAmount = v.toInt()),
    'refill_base': (10, 200, (v) => refillBase = v.toInt()),
    'refill_step': (0, 100, (v) => refillStep = v.toInt()),
    'refill_max': (10, 500, (v) => refillMax = v.toInt()),
    'rescue_chance': (0, 1, (v) => rescueChance = v.toDouble()),
    'cleanup_chance': (0, 1, (v) => cleanupChance = v.toDouble()),
    'easy_order_chance': (0, 1, (v) => easyOrderChance = v.toDouble()),
    'order_level_shift': (-3, 2, (v) => orderLevelShift = v.toDouble()),
    'big_order_stars': (0, 1.5, (v) => bigOrderStars = v.toDouble()),
    'market_price_base': (1, 100, (v) => marketPriceBase = v.toInt()),
    'run_cap_base': (5, 40, (v) => runCapBase = v.toInt()),
    'run_cap_step': (1, 10, (v) => runCapStep = v.toInt()),
    'area_star_scale': (0.3, 3, (v) => areaStarScale = v.toDouble()),
    'path_scale': (0, 5, (v) => pathScale = v.toDouble()),
    'coin_scale': (0.1, 10, (v) => coinScale = v.toDouble()),
    'seed_income': (0.01, 1, (v) => seedIncome = v.toDouble()),
    'seed_coin_base': (1e6, 1e15, (v) => seedCoinBase = v.toDouble()),
    'seed_power': (0.2, 1, (v) => seedPower = v.toDouble()),
    'min_version_code': (0, 1e9, (v) => minVersionCode = v.toInt()),
    'latest_version_code': (0, 1e9, (v) => latestVersionCode = v.toInt()),
    'order_quota_per_friend': (2, 12, (v) => orderQuotaPerFriend = v.toInt()),
    'order_quota_cap': (0, 200, (v) => orderQuotaCap = v.toInt()),
    'quota_ad_energy': (0, 100, (v) => quotaAdEnergy = v.toInt()),
    'area_orchard_open': (0, 1, (v) => orchardOpen = v >= 1),
    'area_orchard_invite': (0, 1, (v) => orchardInvite = v >= 1),
    'area_mushroom_forest_open': (0, 1, (v) => forestOpen = v >= 1),
    'area_mushroom_forest_invite': (0, 1, (v) => forestInvite = v >= 1),
    'area_cloud_garden_open': (0, 1, (v) => cloudOpen = v >= 1),
    'area_cloud_garden_invite': (0, 1, (v) => cloudInvite = v >= 1),
    'area_bamboo_garden_open': (0, 1, (v) => bambooOpen = v >= 1),
    'area_bamboo_garden_invite': (0, 1, (v) => bambooInvite = v >= 1),
    'area_candy_village_open': (0, 1, (v) => candyOpen = v >= 1),
    'area_candy_village_invite': (0, 1, (v) => candyInvite = v >= 1),
    'area_hot_spring_open': (0, 1, (v) => springOpen = v >= 1),
    'area_hot_spring_invite': (0, 1, (v) => springInvite = v >= 1),
    for (final id in areaDaysDefault.keys)
      'area_${id}_day': (0, 21000101, (v) => areaDays[id] = v.toInt()),
    'bloom_stars': (1000, 1000000, (v) => bloomStars = v.toInt()),
    'guest_star_share': (0, 0.2, (v) => guestStarShare = v.toDouble()),
    'guest_star_day': (0, 0.5, (v) => guestStarDay = v.toDouble()),
    'guest_card_rate': (0, 1, (v) => guestCardRate = v.toDouble()),
    'bed_share': (0, 3, (v) => bedShare = v.toDouble()),
    'event_share': (0.2, 1.5, (v) => eventShare = v.toDouble()),
    'event_low': (0.2, 1, (v) => eventLow = v.toDouble()),
    'event_spark_quest': (1, 50, (v) => eventSparkQuest = v.toInt()),
    'trip_open': (0, 1, (v) => tripOpen = v >= 1),
    'trip_cost_hours': (0.02, 48, (v) => tripCostHours = v.toDouble()),
    'trip_coin_return': (0, 5, (v) => tripCoinReturn = v.toDouble()),
    'reroll_stars': (1, 2, (v) => rerollStars = v.toDouble()),
    'trip_popular_mask': (0, 4095, (v) => tripPopularMask = v.toInt()),
    'trip_popular_shift': (0, 3, (v) => tripPopularShift = v.toInt()),
    'trip_postcard_every': (1, 2, (v) => tripPostcardEvery = v.toInt()),
    'trip_popular_postcards': (1, 2, (v) => tripPopularPostcards = v.toInt()),
    'trip_cards_per_week': (0, 20, (v) => tripCardsPerWeek = v.toInt()),
    'trip_postcards_per_card': (2, 10, (v) => tripPostcardsPerCard = v.toInt()),
    'star_step_first': (0.001, 0.02, (v) => starStepFirst = v.toDouble()),
    'star_step_last': (0.001, 0.03, (v) => starStepLast = v.toDouble()),
    'reclimb_cost': (0.05, 1, (v) => reclimbCost = v.toDouble()),
    'run_price': (1, 1.5, (v) => runPrice = v.toDouble()),
    'run_gate_scale': (0, 3, (v) => runGateScale = v.toDouble()),
    'landmark_scale': (0.1, 10, (v) => landmarkScale = v.toDouble()),
    'friend_scale': (0.1, 10, (v) => friendScale = v.toDouble()),
    'style_scale': (0.1, 10, (v) => styleScale = v.toDouble()),
    'trip_up_scale': (0.1, 10, (v) => tripUpScale = v.toDouble()),
    'econ_rev': (0, 1e6, (v) => econRev = v.toInt()),
    ..._upKeys,
  };

  /// 기본값 표 (Remote Config 콘솔에 넣을 값과 같다).
  static Map<String, Object> get defaults => {
    'energy_regen_seconds': 150,
    'energy_ad_amount': 20,
    'refill_base': 60,
    'refill_step': 30,
    'refill_max': 150,
    'rescue_chance': 0.25,
    'cleanup_chance': 0.15,
    'easy_order_chance': 0.33,
    'order_level_shift': -1,
    'big_order_stars': 0.8,
    'market_price_base': 10,
    'area_star_scale': 1.6,
    'path_scale': 0.5,
    'run_cap_base': 13,
    'run_cap_step': 1,
    'coin_scale': 1.0,
    'seed_income': 0.02,
    'seed_coin_base': 6e8,
    'seed_power': 1 / 3,
    'min_version_code': 0,
    'latest_version_code': 0,
    'order_quota_per_friend': 4,
    'order_quota_cap': 40,
    'quota_ad_energy': 30,
    'area_orchard_open': 0,
    'area_orchard_invite': 0,
    'area_mushroom_forest_open': 0,
    'area_mushroom_forest_invite': 0,
    'area_cloud_garden_open': 0,
    'area_cloud_garden_invite': 0,
    'area_bamboo_garden_open': 0,
    'area_bamboo_garden_invite': 0,
    'area_candy_village_open': 0,
    'area_candy_village_invite': 0,
    'area_hot_spring_open': 0,
    'area_hot_spring_invite': 0,
    for (final e in areaDaysDefault.entries) 'area_${e.key}_day': e.value,
    'bloom_stars': 100000,
    'guest_star_share': 0.015,
    'guest_star_day': 0.05,
    'guest_card_rate': 0.1,
    'bed_share': 0.3,
    'event_share': 0.6,
    'event_low': 0.67,
    'event_spark_quest': 5,
    'trip_open': 1,
    'trip_cost_hours': 0.1,
    'trip_coin_return': 5.0,
    'reroll_stars': 1.1,
    'trip_popular_mask': 0,
    'trip_popular_shift': 0,
    'trip_postcard_every': 2,
    'trip_popular_postcards': 2,
    'trip_cards_per_week': 3,
    'trip_postcards_per_card': 4,
    'star_step_first': 0.003,
    'star_step_last': 0.008,
    'reclimb_cost': 0.25,
    'run_price': 1.15,
    'run_gate_scale': 1,
    'landmark_scale': 1,
    'friend_scale': 1,
    'style_scale': 1,
    'trip_up_scale': 1,
    'econ_rev': 0,
    ..._upDefaults,
  };

  /// 서버 값 하나 적용. 범위 밖이면 false.
  static bool apply(String key, num value) {
    final k = keys[key];
    if (k == null || !value.isFinite || value < k.$1 || value > k.$2) {
      return false;
    }
    k.$3(value);
    return true;
  }
}
