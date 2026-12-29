import 'dart:math';

import 'event_garden.dart';
import 'meta.dart' show Reward;
import 'season_key.dart';
import 'econ.dart';
import 'tuning.dart';

/// 밸런스와 콘텐츠 상수. 숫자 튜닝은 대부분 이 파일에서 한다.
/// 화면에 보이는 이름·문구는 여기 두지 않는다. id 를 키로 assets/i18n/*.json 에서 찾는다.
/// 이모지는 아트가 들어오기 전까지 쓰는 임시 그림이다 (ArtRegistry 참고).
class GameConfig {
  static const int cols = 6;
  static const int rows = 6;
  static const int cellCount = cols * rows;

  /// 위 5줄(30칸)은 코인으로 여는 칸, 맨 아랫줄 6칸은 보관 칸 (다이아로 영구 해금 · 정원 패스는 2칸).
  static const int coinCells = 30;
  static bool isVault(int i) => i >= coinCells && i < cellCount;
  static const List<int> passVault = [30, 31];

  /// 보관 칸 다이아 가격: 이미 가진 칸 수에 따라 30 · 60 · 90 · …
  static int vaultCost(int owned) => 30 * (owned + 1);

  /// 처음부터 열려 있는 칸: 가운데 4x3.
  static final Set<int> startCells = {
    for (var r = 1; r <= 3; r++)
      for (var c = 1; c <= 4; c++) r * cols + c,
  };

  static const int maxLevel = 30;

  // ---- 코인 (머지 장르 기준: 코인은 주로 부탁으로 번다. 방치 수익은 부탁 수입의 약 10%)
  // 참고: Merge Mansion · Gossip Harbor 등 — 에너지 1 ≈ 코인 1, 코인은 칸 · 보관함 · 강화에 쓴다.

  /// 아이템 가치 (코인 인플레이션의 기준, D-029): 단계마다 ×2.2 → 두 개를 합치면 가치 ×1.1.
  /// D-431: 같은 에너지 · 같은 코인이면 뒤 바구니일수록 조금씩 더 벌게 (꽃 · 간식 바구니 1, 찻잎 · 별가루 약 1.2,
  /// 사과 약 1.4). 전에는 찻잎 · 별가루 약 1.9, 사과 약 1.3 으로 순서가 뒤집혀 있었다.
  /// D-130: 예전 1 · 3 · 8 은 같은 에너지로 찻잎 3배 · 별가루 8배를 벌어 꽃 · 간식이 쓸모없어 보였다
  /// → 꽃 · 간식을 올리고 별가루를 내려 1.9배 · 3.1배로. 시뮬: 재단장 D30 3회 · D365 16회로 진행 속도는 같음.
  static const double valueGrowth = 2.2;
  static const Map<Chain, double> chainValue = {
    Chain.flower: 1.8,
    Chain.snack: 1.8,
    Chain.tea: 2.6,
    Chain.stardust: 3.1,
    Chain.fruit: 3.25,
    Chain.mochi: 3.7,
  };

  /// D-431 앞의 가치 (예전 저장의 수입을 지켜 줄 때만 쓴다).
  static const Map<Chain, double> chainValueBefore = {
    Chain.flower: 1.6,
    Chain.snack: 1.6,
    Chain.tea: 3,
    Chain.stardust: 5,
    Chain.fruit: 3,
    Chain.mochi: 3.7,
  };

  /// [bonus]: 바구니 등급이 그 체인의 상한([Chains.spawnCap])을 넘은 만큼 (D-176, [GameState.rankBonus]).
  static double valueOf(Chain c, int level, [int bonus = 0]) =>
      chainValue[c]! *
      pow(valueGrowth, level + Chains.levelOffset(c) + bonus - 1) *
      Tuning.coinScale;

  /// 지금 수입에 맞춰 주는 보상(업적 코인 · 친구 선물 코인)의 배율 (D-145).
  /// 수입 측정에서 산 코인 · 광고 보너스를 빼면서(튀지 않게) 초반 진행 속도를 예전과 맞추는 값.
  static const double incomeRewardScale = 1.5;

  /// 재단장한 회차의 코인 보상 바닥: 플레이 수입의 이만큼 (D-404, 첫 회차의 판 수입 ÷ 플레이 수입 중앙값 약 0.04).
  static const double rewardIncomeShare = 0.04;

  /// 판 위 아이템 1개의 초당 방치 수익: 시간당 가치 1배.
  static double incomeOf(Chain c, int level, [int bonus = 0]) =>
      valueOf(c, level, bonus) / 3600;

  /// 부탁 보상 코인: 가치 2배 (2시간치 방치 수익).
  static double orderCoinsOf(Chain c, int level, [int bonus = 0]) =>
      2 * valueOf(c, level, bonus);

  /// 판매 가격: 가치의 절반 (최소 1).
  static double sellValueOf(Chain c, int level) =>
      max(1, 0.5 * valueOf(c, level));

  /// 판매 되돌리기 가능 시간.
  static const Duration sellUndoWindow = Duration(seconds: 6);

  /// 최고 레벨 두 개를 합치면 사라지면서 지급되는 코인.
  static double maxMergePayoutOf(Chain c, int level, [int bonus = 0]) =>
      3 * valueOf(c, level, bonus);

  /// 최고 단계 아이템을 친구에게 선물할 때 코인 (하트 +1 과 함께).
  static double maxGiftCoinsOf(Chain c, int level) => 2 * valueOf(c, level);

  /// 하트가 다 찬 친구에게 선물하면 대신 별.
  static const int maxGiftStars = 30;

  /// 신규 아이템 발견 보너스 코인.
  static double discoveryBonusOf(Chain c, int level) => valueOf(c, level);

  /// 바구니에서 2단계가 나올 확률 (기본). 바구니 품질 강화로 더 오른다.
  static const double luckySpawnChance = 0.08;

  /// 행운 대박 (D-189): 행운이 터질 때 이 확률로 +2단계. 기대값은 거의 그대로(+2% 남짓), 가끔 크게 반갑게.
  static const double luckyJackpotChance = 0.08;

  /// 합칠 때 같은 아이템이 든 비눗방울이 생길 확률. 광고를 보면 꺼내서 가질 수 있다.
  /// 비눗방울: 합치기(4단계 이상) 3%, 판에 하나만, 빈칸이 4칸 이상일 때만, 5분에 한 번까지 (진행을 막지 않게).
  static const double bubbleChance = 0.03;

  /// 반짝 아이템 (D-150): 바구니에서 나올 확률 (강화 전 기본), 선물 보상 크기, 열리는 레벨.
  static const double specialGiftChance = 0.01;
  static const double specialRainbowChance = 0.005;

  /// 선물 보상 (D-189: 평균은 그대로, 가끔 대박): 에너지 27% · 코인 54% · 대박 4%(코인 ×10 + 에너지).
  /// 예전 평균: 에너지 0.30 × 5 = 1.5, 코인 0.55 × 0.05 = 0.0275 시간.
  static const int specialGiftEnergy = 4;

  /// 코인 선물 = 그 아이템 시간당 수입 × 이 시간 (D-285: 정원 전체 수입 몫 → 아이템 값 기준. 판매가 = 1시간치)
  static const double specialGiftHours = 3;
  static const double specialJackpotChance = 0.04;

  /// 별이 나오는 반짝 선물은 하루 이만큼까지, 넘으면 코인 (D-351: 장식 값을 따라 커져 오래 하는 사람만 더 벌던 것).
  static const int giftStarPerDay = 10;
  static const double specialJackpotHours = 30;
  static const int specialJackpotEnergy = 10;
  static const int specialMinLevel = 6;

  /// 직접 합칠 때 반짝 확률 = 바구니 확률 × 이 값 (D-159, 하루 상한은 같이 쓴다)
  static const double specialMergeScale = 1.0;
  static const int bubbleMinFree = 4;
  static const Duration bubbleGap = Duration(minutes: 5);
  static const Duration bubbleLife = Duration(seconds: 60);
  static const int bubbleMinLevel = 4;

  /// 오프라인 보상: 최소 자리 비움 시간 (이보다 짧으면 보상 없음).
  static const Duration offlineMinAway = Duration(minutes: 15);

  /// 오프라인 수익 감쇄 (방치 장르 공통): 처음 1시간 50%, 1~3시간 25%, 그 뒤 10%.
  /// [seconds] 동안 초당 [perSec] 를 벌 때 받는 양.
  /// 휴식 보상 (D-157 → D-212 30%): 쉰 시간 × 시간당 수입의 30% (한도까지, 한도 강화를 레벨 최대로 산 기준 시뮬 A 오프라인 비중 17~26%). 예전 감쇄(50% → 25% → 10%)는
  /// 12시간에 1.75시간치뿐이라 너무 적었다.
  /// D-294: 30% → 20% (사용자 결정). 시뮬 A 14일 오프라인 비중 16~21% → 8~12%, 4×12분 41~44% → 26~28%, 진행 속도(레벨 · 구역) 차이 없음.
  static const double offlineRate = 0.2;
  static double offlineEarnings(double perSec, double seconds) {
    return perSec * seconds * offlineRate;
  }

  /// 보상형 광고: 코인 2배 (부탁 · 방치 수익 모두) 1회당 시간, 최대 누적.

  /// 보상형 광고: 코인 주머니 = 20 + 8 × 레벨, 쿨다운.
  /// 코인 주머니: 기본 + 지금 방치 수익 20분치 (수입 인플레이션을 따라간다).
  static double coinBagOf(int playerLevel, double incomePerSec) =>
      20.0 + 8 * playerLevel + incomePerSec * 1200;
  static const Duration coinBagCooldown = Duration(minutes: 30);

  /// 전면 광고 최소 간격 · 하루 횟수 (D-416), 앱 시작 후 유예.
  static const Duration interstitialGap = Duration(minutes: 10);
  static const int interstitialPerDay = 2;
  static const Duration interstitialGrace = Duration(minutes: 2);

  /// 동시에 떠 있는 부탁 수.
  static const int orderSlots = 3;

  /// 친구 탭 보상 코인, 친구별 쿨다운 (작은 즐거움).
  static const double friendTapCoins = 1;
  static const Duration friendTapCooldown = Duration(seconds: 30);

  /// 깜짝 손님.
  static const Duration visitorMinGap = Duration(minutes: 20);
  static const Duration visitorMaxGap = Duration(minutes: 45);
  static const Duration visitorStay = Duration(seconds: 60);

  /// 손님 선물: 기본 + 지금 방치 수익 10분치.
  static double visitorCoinsOf(int playerLevel, double incomePerSec) =>
      10.0 + 3 * playerLevel + incomePerSec * 600; // 그냥 받기
  static const double visitorAdMultiplier = 2; // 광고 보고 받기
  static const int visitorAdStars = 5;

  /// 구조 부탁(판에 막힌 고단계 아이템을 원하는 부탁) 최소 간격. 확률은 Tuning.rescueChance.
  static const Duration rescueOrderGap = Duration(minutes: 10);

  // ---- 에너지 (장르: 상한 100 · 2분에 1. 캐주얼 3~4회 접속에 맞춰 2분 30초로 조금 느리게)
  static const int energyCap = 100;
  static const int energyRegenSeconds = 150;
  static const int energyPerTap = 1;
  static const int energyStart = 100;

  /// 첫날 에너지 선물 (D-314): 설치한 날 에너지가 바닥나면 [firstDayRefills]번까지 광고 없이 +[firstDayRefillEnergy].
  /// 실제 사람 데이터에서 첫 세션 에너지 바닥이 2~15분에 와서 그 자리에서 그만두는 경우가 많았다.
  static const int firstDayRefills = 2;
  static const int firstDayRefillEnergy = 50;

  /// 보상형 광고 1회 에너지 (장르 15~25), 하루 5회 = 100. 에너지가 이만큼 아래일 때만 제안.
  static const int energyAdAmount = 20;
  static const int energyAdBelow = 20;

  /// 보상형 광고 종류별 하루 횟수 상한.
  static const Map<AdKind, int> adDailyCap = {
    AdKind.energy: 5,
    AdKind.boost: 6,
    AdKind.coinBag: 5,
    AdKind.refresh: 5,
    AdKind.quota: 6,
    AdKind.gems: 3,
    AdKind.market: 1,
    AdKind.event: 1, // 월간 이벤트 광고 퀘스트 (D-116)
  };

  /// 광고 보고 다이아: 하루 3번 × 3개 (한 달 최대 270 ≈ ₩5,100어치, D-036).
  static const int adGems = 3;

  /// 하루 부탁 단계 보상: 오늘 N번째 부탁을 들어주면 다이아 (하루 최대 10, 한 달 300).
  static const List<int> orderMilestones = [10, 20, 30];
  static const List<int> orderMilestoneGems = [2, 3, 5];

  /// 회차(round = renewCount, 첫 판 1)마다 부탁 별 보너스 (D-263): 재단장 1번마다 +35%, 최대 +300% (D-264).
  /// 예전(+5%, 3회차부터)은 체감이 없어 회차마다 별이 모자라 구역 4 근처에서 멈췄다.
  static const double roundStarStep = 0.5;
  static const double roundStarMax = 4.0;
  static double roundStarBonus(int round) =>
      min(roundStarMax, roundStarStep * max(0, round - 1));

  /// 장식 1개 / 구역 완성 시 정원 매력도 (코인 배율) 증가.
  static const double decorIncomeBonus = 0.02;
  static const double areaIncomeBonus = 0.10;
}

/// 하루 횟수 제한이 있는 보상형 광고 종류 (오프라인 2배·손님·비눗방울은 제한 없음).
enum AdKind { energy, boost, coinBag, refresh, quota, gems, market, event }

/// 시간제 부스트. coins = 코인 2배 (예전 '부스트'), energy = 바구니 에너지 무료, lucky = 행운 바구니.
enum BoostKind { coins, energy, lucky }

class Boosts {
  /// 광고 1번으로 얻는 시간.
  static const Map<BoostKind, Duration> perAd = {
    BoostKind.coins: Duration(minutes: 15),
    BoostKind.energy: Duration(minutes: 5),
    BoostKind.lucky: Duration(minutes: 5),
  };

  /// 에너지 절약: 바구니 한 번에 에너지가 들지 않을 확률 (예전 '무한 에너지'는 한 판에 1,000번 넘게 무료라 폐지).
  static const double energySaveChance = 0.25;

  /// 다이아로 사는 시간 · 가격.
  static const Map<BoostKind, Duration> perGems = {
    BoostKind.coins: Duration(minutes: 30),
    BoostKind.energy: Duration(minutes: 15),
    BoostKind.lucky: Duration(minutes: 20),
  };
  static const Map<BoostKind, int> gemCost = {
    BoostKind.coins: 20,
    BoostKind.energy: 20,
    BoostKind.lucky: 20,
  };

  /// 쌓을 수 있는 최대 남은 시간.
  static const Duration max = Duration(minutes: 60);

  /// 행운 바구니: 한 단계 높게 나올 확률 추가.
  static const double luckyBonus = 0.20;

  /// 체험 (D-246, 모두 광고 보상): 고슴도치 광고 선물 · 부스트 방울은 무작위 부스트 [trial],
  /// 부스트가 열린 뒤 한 번 '맛보기' 광고는 세 가지 모두 [firstTrial].
  static const Duration trial = Duration(minutes: 5);
  static const Duration firstTrial = Duration(minutes: 10);

  /// 비눗방울 중 부스트가 든 방울의 비율.
  static const double bubbleShare = 0.25;

  /// 끝 알림이 떠 있는 시간.
  static const Duration endToast = Duration(seconds: 10);
}

/// 친구 부탁 하루 한도: 친구마다 하루 [perFriend] 번까지 별을 준다.
/// 한도가 끝나도 부탁은 계속 나오고 코인 · 경험치만 준다. 첫 구역을 끝낼 때까지는 한도 없음.
/// 공유 · 친구 초대 (D-045).
class Invite {
  /// 초대받아 시작한 새 계정의 환영 선물.
  static const int welcomeGems = 50;

  /// 초대한 친구가 조건을 채우면 초대한 사람에게 (최대 [maxRewards]명).
  static const int rewardGems = 100;
  static const int maxRewards = 5;

  /// '일주일쯤 제대로 플레이': 초대 뒤 7일 · 서로 다른 5일 접속 · Lv15.
  static const int needLevel = 15;
  static const int needDays = 5;
  static const Duration wait = Duration(days: 7);

  /// 초대(환영 선물)를 받을 수 있는 새 계정: 이 레벨 이하 · 아직 초대받은 적 없음.
  static const int newPlayerMaxLevel = 10;

  /// 하루 한 번, 자랑하기를 누르면 에너지.
  static const int shareEnergy = 10;

  static const String package = 'io.github.graviton94.mintandfriends';

  /// 스토어 링크 + 설치 추천인 (설치 후 첫 실행 때 이 코드로 친구가 맺어진다).
  static String link(String? code) =>
      'https://play.google.com/store/apps/details?id=$package'
      '${code == null || code.isEmpty ? '' : '&referrer=code%3D$code'}';
}

class OrderQuota {
  /// 원격 조정 가능. 부탁 단계를 낮추면(D-189) 한 부탁이 작아지니 한도를 그만큼 늘려 하루 별은 그대로
  /// (원격 값 4 + 단계 −1 → 8).
  static int get perFriend =>
      (Tuning.orderQuotaPerFriend * pow(2, -Tuning.orderLevelShift)).round();

  /// 처음 이만큼은 한도 없이 (튜토리얼 · 첫 구역 초반).
  static const int freeOrders = 20;

  /// 설치한 날(플레이 1일째) 부탁으로 받는 별 상한 (D-208): 첫날 2구역 초중반까지.
  /// 다 받으면 부탁은 코인만 주고 계속 온다 (D-187 처럼 부탁이 사라지지 않게).
  /// D-315: 앞마당이 첫 접속에 끝나므로 40 → 70 (앞마당 약 40 + 길 9 + 연못 첫 장식 18).
  /// D-346: 70 → 110 (연못 장식 3개째 이야기까지 첫날에). 7 · 14 · 30일째 진도는 거의 같다.
  static int firstDayStars = 110;
  static const int perAd = 2;
  static const int pass = 2;

  /// 부탁 수첩 씨앗 강화 한 단계마다 하루 총량 + (D-230).
  static const int perBook = 2;

  /// 정원 패스: 하루 별 부탁 총량 상한 위에 더하는 수 (D-230, 상한을 쓸 때).
  static const int passTotal = 10;

  /// 패스 안내에 적는 별 부탁 수: 총량을 쓰면 하루 총량 +10, 예전 방식이면 친구마다 +2.
  static int get passShown => Tuning.orderQuotaCap > 0 ? passTotal : pass;

  /// 부탁 바꾸기: 하루 무료 횟수 (그다음은 광고).
  static const int freeRerolls = 3;

  /// 큰 부탁 (D-347): 에너지가 가득 남으면 친구가 더 높은 단계를 부탁한다 (Lv20 까지).
  /// 하루 별 부탁을 첫 접속에 다 써서 2 ~ 4일째에 다시 켜면 부탁이 없던 것. 부탁 수는 그대로 둔다.
  static int bigStep(int level) => level < 16
      ? 2
      : level < 21
      ? 1
      : 0;

  /// 큰 부탁은 합칠 자리가 있을 때만 (칸이 가득 차서 에너지가 남은 것일 수 있다).
  static const int bigFreeCells = 3;

  /// 정원 패스: 매일 다이아.
  static const int passDailyGems = 10;

  /// 정원 패스: 에너지 통 +50 (D-080).
  static const int passEnergyCap = 50;

  /// 정원 패스: 경험치 +% (D-183). 후반 벽인 레벨 대기를 줄여 과금 꽃 30단계 ≈ 3개월.
  static const int passXpPct = 20;
}

/// 정원 패스 가치표 (D-081): 광고 없이 바로 받는 보상을 게임 안 다이아 값으로 바꿔 30일을 더한다.
/// 에너지는 다이아 충전(100개 = Tuning.refillBase), 부스트는 다이아로 사는 코인 2배 값, 다이아 광고는 그대로.
class PassValue {
  static const int days = 30;

  /// 하루 최대 (광고 종류 · 횟수 · 다이아 값).
  static List<(AdKind, int, int)> perDay() {
    final energyAds = GameConfig.adDailyCap[AdKind.energy] ?? 0;
    final boostAds = GameConfig.adDailyCap[AdKind.boost] ?? 0;
    final gemAds = GameConfig.adDailyCap[AdKind.gems] ?? 0;
    final energyGems =
        (energyAds *
                Tuning.energyAdAmount *
                Tuning.refillBase /
                Gems.refillEnergy)
            .round();
    final boostOne =
        Boosts.gemCost[BoostKind.coins]! *
        Boosts.perAd[BoostKind.coins]!.inMinutes /
        Boosts.perGems[BoostKind.coins]!.inMinutes;
    return [
      (AdKind.energy, energyAds, energyGems),
      (AdKind.boost, boostAds, (boostAds * boostOne).round()),
      (AdKind.gems, gemAds, gemAds * GameConfig.adGems),
    ];
  }

  static int get dailyGems => OrderQuota.passDailyGems;
  static int get perDayTotal =>
      perDay().fold<int>(0, (a, e) => a + e.$3) + dailyGems;
  static int get monthTotal => perDayTotal * days;

  /// 같은 값(₩5,900)의 다이아 팩 대비 배율 (내림).
  static int get timesPack {
    final pack = Gems.packs.firstWhere((p) => p.id == 'gems_430');
    return monthTotal ~/ pack.gems;
  }
}

// ------------------------------------------------------------------ 레벨, 해금

/// 플레이어 레벨에 따라 열리는 기능.
enum Feature {
  energyAd,
  upgrades,
  boost,
  snack,
  coinBag,
  autoMerge,
  visitor,
  autoSpawn,
  spawnLevel,
  offlineCap,
}

class Leveling {
  /// 다음 레벨까지 필요한 경험치.
  /// 장르 기준(Merge Mansion 실측 x1.12~1.13): 초반은 가파르게(x1.25), Lv9 이후 완만하게(x1.12).
  /// 누적: Lv10 ≈ 520, Lv20 ≈ 2.8K, Lv30 ≈ 9.3K, Lv40 ≈ 29K, Lv50 ≈ 90K
  /// 기준값 = 초반 부탁 약 4건 분량 (부탁 1건 = 별1 = 5xp).
  /// 장르 조사 곡선(10 + 5·(L−1)^1.6)에 1.3배: 시뮬레이션(하루 4회 × 12분)에서
  /// Lv5 첫 세션 · Lv10 2~3일 · Lv20 약 2주 · Lv30 약 6주가 되도록 맞춘 값.
  /// 초반 가산(D-033, 실기기 로그: 14분에 Lv7 → 너무 빠름): Lv1 +30 → Lv10 +3, 그 뒤 0.
  /// 장기 곡선은 그대로 두고 첫 세션을 Lv5 안팎으로.
  static int xpToNext(int level) =>
      (13 + 6.5 * pow(level - 1, 1.6) + max(0, 30 - 3 * (level - 1))).round();

  /// 기능별 해금 레벨.
  static const Map<Feature, int> unlockLevel = {
    Feature.energyAd: 2,
    Feature.upgrades: 2,
    Feature.boost: 3,
    Feature.snack: 3,
    Feature.coinBag: 4,
    Feature.autoMerge: 6,
    Feature.visitor: 7,
    Feature.offlineCap: 8,
    Feature.autoSpawn: 9,
    Feature.spawnLevel: 10,
  };

  /// 구역별 입장 레벨. 별이 있어도 레벨이 낮으면 다음 구역을 꾸밀 수 없다.
  static const List<int> _areaLevels = [
    1,
    4,
    10,
    15,
    20,
  ]; // 연못 5 → 4 (D-315: 첫날 앞마당 뒤 막히지 않게)
  static int areaLevel(int area) => area < _areaLevels.length
      ? _areaLevels[area]
      : _areaLevels.last + (area - _areaLevels.length + 1) * 4;

  /// 강화 단계 상한 = 플레이어 레벨 기준.
  static int upgradeCap(int playerLevel) => 4 + playerLevel * 3;

  /// n번째(0부터) 칸 구매에 필요한 레벨. 바깥 18칸이 Lv32 까지 나뉘어 열린다 (약 한 달).
  static const List<int> _cellLevels = [
    2,
    3,
    4,
    5,
    6,
    7,
    8,
    9,
    10,
    12,
    14,
    16,
    18,
    20,
    23,
    26,
    29,
    32,
  ];
  static int cellLevel(int n) =>
      n < _cellLevels.length ? _cellLevels[n] : _cellLevels.last;

  /// 경험치: 부탁·꾸미기 위주 (머지 장르 표준). 합치기는 경험치 없음.
  static int xpForMerge(int resultLevel) => 0;

  /// 부탁 경험치: 아이템 단계별 표 (에너지 1 ≈ 경험치 0.7).
  static const List<int> _orderXp = [
    1,
    1,
    3,
    6,
    11,
    22,
    45,
    80,
    130,
    200,
    300,
    450,
    650,
    900,
    1200,
  ];
  static int xpForOrder(int itemLevel) =>
      _orderXp[(itemLevel - 1).clamp(0, _orderXp.length - 1)];

  /// 장식 경험치: 별 가격이 아니라 구역 · 자리 기준 (별이 에너지 비례로 커져도 레벨 속도는 그대로).
  static int xpForDecor(int area, int slot) => (2 + slot ~/ 2) * (1 + area);

  /// 부탁 아이템 단계의 중심값: 플레이어 레벨 기준 (Lv1 ≈ 3, Lv10 = 5, Lv20 이상 7.5).
  static double orderLevelCenter(int playerLevel) =>
      min(7.5, 2.5 + playerLevel * 0.25);

  /// 레벨업 코인.
  static double levelUpCoins(int newLevel) => 10.0 + 5 * newLevel;

  /// 레벨업 코인은 시간당 수입의 이만큼 (D-296: 레벨 31 에 165 코인이라 받으나 마나였다).
  static const double levelUpIncomeHours = 0.5;
  static const int xpForDiscovery = 2;

  /// 레벨업 에너지: Lv10 까지 +15, 이후 +10 (작은 선물. 에너지는 회복 · 광고가 주 공급원).
  static const int levelUpStars = 0; // 별은 부탁으로만 (꾸미기 속도 조절)
  static int levelUpEnergy(int newLevel, int current) =>
      newLevel <= 10 ? 15 : 10;

  static List<Feature> unlockedAt(int level) => [
    for (final e in unlockLevel.entries)
      if (e.value == level) e.key,
  ];
}

/// 칸 구매 비용 (지금까지 산 칸 수 기준, 살수록 비싸짐).
/// n번째(0부터) 칸 구매 비용: 150 × 1.3^n (Merge Mansion 보관함 +20%/칸보다 조금 가파르게).
double cellCost(int purchased) =>
    150 * pow(1.3, purchased).toDouble() * Tuning.coinScale;

/// 없어진 보관함(D-017)의 칸 수: 옛 저장에 남은 아이템 · 산 칸을 읽어 돌려주는 데만 쓴다.
class Storage {
  static const int startSlots = 2;
  static const int maxSlots = 10;
}

// ------------------------------------------------------------------ 아이템

enum Chain { flower, snack, tea, stardust, fruit, mochi }

class ItemDef {
  final Chain chain;
  final int level;
  final String emoji;
  const ItemDef(this.chain, this.level, this.emoji);

  /// 문구 키: item.flower.3
  String get key => 'item.${chain.name}.$level';
}

class Chains {
  static const Map<Chain, List<String>> _emoji = {
    Chain.flower: [
      '🌰',
      '🌱',
      '☘️',
      '🌿',
      '🪴',
      '🌼',
      '🌷',
      '🌸',
      '🌹',
      '🌺',
      '🌻',
      '🪷',
      '💐',
      '🌈',
      '🏵️',
    ],
    Chain.snack: [
      '🍒',
      '🍓',
      '🍎',
      '🍑',
      '🍋',
      '🍪',
      '🧁',
      '🍩',
      '🥞',
      '🥧',
      '🍮',
      '🍰',
      '🍨',
      '🎂',
      '🍱',
    ],
    // 새 체인은 그림이 들어와야 열린다 (이모지 대체 없음)
    Chain.tea: [],
    Chain.stardust: [],
    Chain.fruit: [],
    Chain.mochi: [],
  };

  /// 늦게 열리는 체인은 1단계부터 시작한다 (증분 성장, D-053): 바구니 등급에서 이만큼 뺀 단계가 나오고,
  /// 가치는 이만큼 올린 단계로 센다 (예전 찻잎 4단계 = 지금 찻잎 1단계, 경제는 그대로).
  /// 값 = 그 체인이 열리는 구역에 닿을 때 보통의 바구니 등급 (시뮬: 온실 ≈ 등급 3, 별빛 언덕 ≈ 등급 5).
  static int levelOffset(Chain c) => switch (c) {
    Chain.tea => 3,
    Chain.stardust => 5,
    // 과수원에 닿을 때 보통의 바구니 등급 (시뮬, D-170)
    Chain.fruit => fruitOffset,
    Chain.mochi => mochiOffset,
    _ => 0,
  };

  /// 체인별 최고 단계: 모두 30 (D-029, 방치 머지의 수입 인플레이션 · 바구니 등급으로 올라간다).
  static int maxLevel(Chain c) => GameConfig.maxLevel;

  /// 처음부터 그림이 있던 단계 수 (이 단계까지 그림이 있으면 체인이 열린다).
  static int baseArtLevels(Chain c) => switch (c) {
    Chain.tea || Chain.stardust => 10,
    // 사과 · 떡은 30단계를 한 번에 연다 (D-170, D-440)
    Chain.fruit || Chain.mochi => 30,
    _ => 15,
  };

  /// 사과 체인의 단계 이동 (D-170, 시뮬로 정함).
  static const int fruitOffset = 17;

  /// 떡 체인의 단계 이동 (D-440).
  static const int mochiOffset = 19;

  /// 바구니 등급에 따라 바구니마다 나오는 단계 (D-431, 여섯 바구니 기준으로 맞춤).
  /// 등급을 끝까지 올려도 앞 바구니에서 30단계가 쏟아지지 않고, 뒤 바구니와 단계가 너무 벌어지지 않게.
  /// 덜 오른 단계만큼 아이템 가치가 오른다 ([GameState.rankBonus]) → 바구니마다 값의 눈금이 같다.
  /// 16등급까지는 예전과 같다.
  static const List<int> spawnTiers = [0, 10, 16, 24, 32, 40, 52];
  static const Map<Chain, List<int>> spawnCurve = {
    Chain.flower: [1, 11, 17, 19, 20, 21, 23],
    Chain.snack: [1, 11, 17, 19, 20, 21, 23],
    Chain.tea: [1, 8, 14, 16, 18, 19, 21],
    Chain.stardust: [1, 6, 12, 15, 17, 18, 20],
    Chain.fruit: [1, 1, 1, 7, 11, 14, 18],
    Chain.mochi: [1, 1, 1, 5, 9, 13, 18],
  };
  static int spawnAt(Chain c, int tier) {
    final v = spawnCurve[c]!;
    for (var i = 1; i < spawnTiers.length; i++) {
      if (tier > spawnTiers[i]) continue;
      final a = spawnTiers[i - 1], b = spawnTiers[i];
      final l = v[i - 1] + (v[i] - v[i - 1]) * (tier - a) / (b - a);
      return min((l + 1e-9).floor(), 1 + tier - levelOffset(c)).clamp(1, 30);
    }
    return v.last;
  }

  /// 바구니에서 나오는 단계의 상한 (D-176): 최고 단계까지 늘 합칠 거리를 남긴다.
  /// 바구니 등급이 이보다 더 오르면 단계 대신 그 체인 아이템의 가치가 한 등급씩 오른다
  /// ([GameState.rankBonus]) → 바구니마다 같은 등급에서 같은 눈금의 수입 (앞 체인이 뒤처지지 않게).
  static const int spawnHeadroom = 5;
  static int spawnCap(Chain c) => maxLevel(c) - spawnHeadroom;

  static ItemDef item(Chain c, int level) {
    final l = level.clamp(1, maxLevel(c));
    final e = _emoji[c]!;
    return ItemDef(c, l, e.isEmpty ? '' : e[min(l, e.length) - 1]);
  }

  /// 체인 그림이 준비됐는지 (Art.init 이 바꿔 낀다). 기본: 꽃 · 간식만.
  static bool Function(Chain c) ready = (c) =>
      c == Chain.flower || c == Chain.snack;

  /// 바구니: 0 정원 바구니(꽃 · 간식), 1 찻잎 바구니(온실 구역부터), 2 별가루 병(별빛 언덕부터).
  static const List<List<Chain>> baskets = [
    [Chain.flower, Chain.snack],
    [Chain.tea],
    [Chain.stardust],
    [Chain.fruit],
    [Chain.tea, Chain.stardust],
    [Chain.mochi],
    [Chain.fruit, Chain.mochi],
  ];

  /// 합친 바구니 (D-178): 화면의 바구니가 셋을 넘지 않게, 새 바구니가 열리면 앞의 둘을 하나로.
  /// 합친 바구니 → (합쳐지는 바구니들, 이 바구니가 열려 있어야 합친다).
  /// 4 찻잎 · 별가루: 사과 상자(3)가 열리면. 나오는 것은 반반.
  static const Map<int, (List<int>, int)> basketMerges = {
    4: ([1, 2], 3),
    // 6 사과 · 떡: 떡이 열리면 바로 사과 상자와 합친다 (D-440). 떡(5)만 따로 보이는 일은 없다
    6: ([3, 5], 5),
  };

  /// 합친 바구니 그림이 들어왔는지 (Art.init 이 정한다). 없으면 합치지 않고 따로 둔다.
  static bool Function(int b) basketArtReady = (b) => false;

  /// 바구니가 열리는 구역 자리. 사과 상자(3)는 자리 대신 과수원(이야기 구역, 저장본마다 자리가 다름)에
  /// 닿았을 때 연다 ([basketAreaId]).
  static const List<int> basketArea = [0, 2, 3, 0, 0, 0, 0];
  static const List<String?> basketAreaId = [
    null,
    null,
    null,
    'orchard',
    null,
    'bamboo_garden',
    null,
  ];

  /// 구역 바구니(찻잎 · 별가루)는 충전식: 최대 횟수 · 1회 충전 초 (0 = 에너지만).
  /// 짧은 체인(Lv10 = 1단계 512개)이 하루 만에 끝나지 않게 (밸런스 시뮬레이션: 최고 단계 2~3주).
  /// D-031: 체인이 30단계가 되고 부탁이 바구니 등급을 따라가면서 충전식은 고단계 부탁을 막아 없앴다 (0 = 에너지만).
  static const List<int> basketCharges = [0, 0, 0, 0, 0, 0, 0];
  static const List<int> basketRechargeSec = [0, 360, 450, 0, 0, 0, 0];
  static const List<String> basketIcon = [
    'basket',
    'tea_basket',
    'star_jar',
    'apple_crate',
    'tea_star_basket',
    'apple_mochi_basket',
    'apple_mochi_basket',
  ];
}

// ------------------------------------------------------------------ 강화

enum UpgradeType {
  energyRegen,
  income,
  autoMerge,
  spawnLevel,
  offlineCap,
  flowerPower,
  snackPower,
  basketTier,
  teaPower,
  stardustPower,
  autoSpawn,
  // 체인별 반짝 강화 (D-151): 선물 · 무지개 확률, 선물 크기, 10단계마다 하루 상한 +1
  flowerSpark,
  snackSpark,
  teaSpark,
  stardustSpark,
  // 7장 사과 (D-170): 사과 상자가 열려야 보인다. 저장은 이름으로 하므로 끝에 붙인다
  fruitPower,
  fruitSpark,

  /// 부탁 별 (D-431).
  orderStars,

  /// 10장 떡 (D-440): 떡이 열려야 보인다.
  mochiPower,
  mochiSpark,
}

class UpgradeDef {
  final UpgradeType type;
  final String icon;
  final int _maxLevel;

  /// 반짝 줄은 쪼갠 만큼 단계가 늘어난다 (D-312).
  int get maxLevel => Upgrades.sparkLines.contains(type)
      ? _maxLevel * Tuning.sparkSplit
      : _maxLevel;
  final double baseCost;
  final double costGrowth;
  final Feature? feature; // 이 기능이 해금돼야 살 수 있음

  /// 처음 여는 비용 (0 = 없음). 새 강화 줄은 비싸게 열고, 그 뒤 단계는 작게 · 지수로 오른다.
  final double unlockCost;

  /// 단계마다 필요한 플레이어 레벨: 다음 단계 L(0부터) = gateStart + gateStep × L.
  final int gateStart;
  final double gateStep;

  /// 높은 단계에서 더 가파르게 (애드캡처럼 비싼 줄일수록 성장률이 다르다): [lateFrom] 단계부터 단계마다 ×[lateGrowth].
  final int lateFrom;
  final double lateGrowth;
  const UpgradeDef(
    this.type,
    this.icon,
    this._maxLevel,
    this.baseCost,
    this.costGrowth, {
    this.feature,
    this.unlockCost = 0,
    this.gateStart = 2,
    this.gateStep = 0,
    this.lateFrom = 1 << 30,
    this.lateGrowth = 1,
    this.endFrom = 1 << 30,
    this.endGrowth = 1,
    this.gateLateFrom = 1 << 30,
    this.gateLateStep = 0,
  });

  /// [gateLateFrom] 단계부터는 단계마다 필요한 레벨이 [gateLateStep] 씩 (D-177: 30단계 도달을 늦춘다).
  final int gateLateFrom;
  final double gateLateStep;

  /// 아주 높은 단계 (D-176 바구니 등급 25 ~): [endFrom] 단계부터는 단계마다 ×[endGrowth].
  final int endFrom;
  final double endGrowth;

  /// 재단장하면 사라지는 편의 강화 · 반짝: 그 단계를 살 레벨의 하루 수입 × 이만큼 (D-431). 0 = 해당 없음.
  double get dayShare => Upgrades.sparkLines.contains(type)
      ? Econ.sparkShare
      : switch (type) {
          UpgradeType.energyRegen => Econ.energyShare,
          UpgradeType.offlineCap => Econ.restShare,
          _ => 0,
        };

  /// [pace]: 같은 레벨의 보통 사람보다 몇 배로 버나 (D-443, [Econ.pace]). 하루 수입에 비례한 줄에만 곱한다.
  double costAt(int level, {double pace = 1}) {
    final old = _curveAt(level);
    if (dayShare <= 0) return old;
    final step = Upgrades.sparkLines.contains(type)
        ? Tuning.sparkGateStep / Tuning.sparkSplit
        : gateStep;
    final at =
        gateStart +
        step * min(level, gateLateFrom) +
        gateLateStep * max(0, level - gateLateFrom);
    return max(old, dayShare * pace * Econ.dayIncome(at) * Tuning.coinScale);
  }

  double _curveAt(int level) {
    if (Upgrades.powerLines.contains(type) &&
        (Tuning.powerSplit > 1 || Tuning.costSteep != 1)) {
      final k = Tuning.powerSplit;
      if (level == 0 && unlockCost > 0) return unlockCost * Tuning.coinScale;
      return baseCost /
          k *
          pow(costGrowth, level * Tuning.costSteep / k).toDouble() *
          Tuning.coinScale;
    }
    final k = Tuning.sparkSplit;
    if ((k > 1 || Tuning.costSteep != 1) &&
        Upgrades.sparkLines.contains(type)) {
      // 쪼갠 반짝: 단계당 가격 1/k, 성장률은 k제곱근 (k 단계 합이 예전 한 단계와 비슷)
      if (level == 0 && unlockCost > 0) return unlockCost * Tuning.coinScale;
      return baseCost /
          k *
          pow(costGrowth, level * Tuning.costSteep / k).toDouble() *
          Tuning.coinScale;
    }
    return _costAt(level);
  }

  double _costAt(int level) =>
      (level == 0 && unlockCost > 0
          ? unlockCost
          : baseCost *
                pow(costGrowth, level) *
                pow(
                  (type == UpgradeType.basketTier
                          ? Tuning.basketLateGrowth
                          : lateGrowth) /
                      costGrowth,
                  max(0, level - lateFrom),
                ) *
                pow(
                  endGrowth /
                      (type == UpgradeType.basketTier
                          ? Tuning.basketLateGrowth
                          : lateGrowth),
                  max(0, level - endFrom),
                )) *
      Tuning.coinScale;
  int levelFor(int nextLevel) {
    // 시뮬 조절 (D-312): 반짝 줄 · 바구니 늦은 계단
    final step = Upgrades.sparkLines.contains(type)
        ? Tuning.sparkGateStep / Tuning.sparkSplit
        : gateStep;
    final late = type == UpgradeType.basketTier
        ? Tuning.basketLateGateStep
        : gateLateStep;
    return gateStart +
        (step * min(nextLevel, gateLateFrom) +
                late * max(0, nextLevel - gateLateFrom))
            .floor();
  }

  String get key => 'upgrade.${type.name}';
}

/// 강화 (D-029, 방치 머지 구조): 단계를 많이 · 단계당 성장은 조금 · 가격은 지수로.
/// 뒤 단계일수록 가성비가 나빠지고(코인 소모처), 새 강화 줄은 비싸게 연다.
/// 수입은 아이템 가치(단계마다 ×2.2)로 불어나고, 가격도 지수로 따라 오른다 (총수입 ↔ 총지출).
class Upgrades {
  /// 바구니 등급 최고 단계 (D-176: 24 → 40). 25부터는 꽃 · 간식이 단계 대신 가치가 오른다
  /// ([Chains.spawnCap]), 사과(보정 17)는 40에서 24단계까지 나와 30단계에 닿는다.
  /// 나오는 단계는 52에서 멈추고([Chains.spawnTiers]) 그 뒤로는 값만 오른다 (D-432: 52에서 끝나면
  /// 회차 조건을 채울 성장이 없어 한 회차가 50일 넘게 늘어졌다).
  static const int basketTierMax = 70;
  static const List<UpgradeDef> all = [
    // 바구니 등급: 바구니에서 나오는 기본 단계 +1 (부탁 · 수입이 한 단계씩 올라간다). 단계마다 가격 ×2.75
    // (수입은 단계당 ×2.2 → 갈수록 오래 모아야 한다). Lv 3 · 6 · 9 … (최고 단계 도달 약 6~9개월, 1년 시뮬)
    UpgradeDef(
      UpgradeType.basketTier,
      'basket',
      basketTierMax,
      400,
      4.0,
      gateStart: 3,
      gateStep: 2,
      gateLateFrom: 12,
      gateLateStep: 5.0,
      lateFrom: 12,
      lateGrowth: 5.0,
      endFrom: 24,
      endGrowth: 3.0,
    ),
    // 체인별 생산력: 끝없음, 단계당 +5% · 25단계마다 ×2, 가격 ×1.22 (D-180)
    UpgradeDef(
      UpgradeType.flowerPower,
      'item:flower:6',
      Upgrades.endless,
      150,
      1.22,
    ),
    UpgradeDef(
      UpgradeType.snackPower,
      'item:snack:6',
      Upgrades.endless,
      200,
      1.22,
      feature: Feature.snack,
      gateStart: 3,
    ),
    UpgradeDef(
      UpgradeType.teaPower,
      'item:tea:6',
      Upgrades.endless,
      1000,
      1.22,
      unlockCost: 20000,
      gateStart: 10,
    ),
    UpgradeDef(
      UpgradeType.stardustPower,
      'item:stardust:6',
      Upgrades.endless,
      1500,
      1.22,
      unlockCost: 150000,
      gateStart: 15,
    ),
    // 전체 수익: 끝없음, 단계당 +3%, 가격 ×1.32
    UpgradeDef(
      UpgradeType.income,
      'coinbag',
      Upgrades.endless,
      500,
      1.32,
      gateStart: 3,
    ),
    // 부탁 별 (D-431): 골드가 별로 이어지는 줄. 재단장하면 처음부터
    UpgradeDef(
      UpgradeType.orderStars,
      'star',
      Upgrades.endless,
      30000,
      1.7,
      gateStart: 5,
    ),
    // 에너지 회복 (자동 줄, D-059): 150초 → 20단계 100초(단계당 −2.5초) → 60단계 70초(단계당 −0.75초)
    UpgradeDef(
      UpgradeType.energyRegen,
      'timer',
      Upgrades.autoMax,
      1500,
      1.3,
      unlockCost: 4000,
      gateStart: 6,
      gateStep: 0.75,
      lateFrom: 20,
      lateGrowth: 1.75,
      endFrom: Upgrades.autoSoft,
      endGrowth: 2.4,
    ),
    // 바구니 품질: 바구니 등급 계단으로 합쳐 더는 사지 않는다 (D-151). 예전에 산 단계 효과는 남는다
    UpgradeDef(
      UpgradeType.spawnLevel,
      'quality',
      0,
      1500,
      1.3,
      feature: Feature.spawnLevel,
      unlockCost: 8000,
      gateStart: 10,
      gateStep: 2,
    ),
    // 오프라인 한도 (D-151): 2시간 → 12시간을 15분씩 40단계 (예전 10단계 × 4), 8단계(2시간)마다 계단
    UpgradeDef(
      UpgradeType.offlineCap,
      'moon',
      Upgrades.offlineMax,
      500,
      1.0974,
      feature: Feature.offlineCap,
      unlockCost: 4000,
      gateStart: 8,
      gateStep: 0.75,
      lateFrom: 40,
      lateGrowth: 4.0,
      gateLateFrom: 40,
      gateLateStep: 2,
    ),
    // 자동 합치기 (자동 줄, D-059): 30초 → 60단계 약 6초, 합치는 상한 = 바구니 단계 + 2 + 단계/10
    UpgradeDef(
      UpgradeType.autoMerge,
      'auto',
      Upgrades.autoMax,
      5000,
      1.7,
      feature: Feature.autoMerge,
      unlockCost: 20000,
      gateStart: 6,
      gateStep: 0.75,
      lateFrom: Upgrades.autoSoft,
      lateGrowth: 2.4,
    ),
    // 자동 놓기 (자동 줄, D-059): 에너지로 바구니를 대신 누른다. 36초 → 60단계 약 7초
    UpgradeDef(
      UpgradeType.autoSpawn,
      'basket',
      Upgrades.autoMax,
      8000,
      1.7,
      feature: Feature.autoSpawn,
      unlockCost: 40000,
      gateStart: 9,
      gateStep: 0.75,
      lateFrom: Upgrades.autoSoft,
      lateGrowth: 2.4,
    ),
    // 체인별 반짝 (D-151): 50단계
    UpgradeDef(
      UpgradeType.flowerSpark,
      'item:flower:6',
      50,
      1500,
      1.45,
      gateStart: GameConfig.specialMinLevel,
      gateStep: 1.5,
    ),
    UpgradeDef(
      UpgradeType.snackSpark,
      'item:snack:6',
      50,
      2000,
      1.45,
      feature: Feature.snack,
      gateStart: GameConfig.specialMinLevel,
      gateStep: 1.5,
    ),
    UpgradeDef(
      UpgradeType.teaSpark,
      'item:tea:6',
      50,
      15000,
      1.45,
      unlockCost: 40000,
      gateStart: 12,
      gateStep: 1.5,
    ),
    UpgradeDef(
      UpgradeType.stardustSpark,
      'item:stardust:6',
      50,
      60000,
      1.45,
      unlockCost: 300000,
      gateStart: 17,
      gateStep: 1.5,
    ),
    // 7장 사과 (D-170): 사과 상자가 열린 뒤에만 보인다
    UpgradeDef(
      UpgradeType.fruitPower,
      'item:fruit:6',
      Upgrades.endless,
      2000,
      1.22,
      unlockCost: 1000000,
      gateStart: 30,
    ),
    UpgradeDef(
      UpgradeType.fruitSpark,
      'item:fruit:6',
      50,
      200000,
      1.45,
      unlockCost: 2000000,
      gateStart: 32,
      gateStep: 1.5,
    ),
    // 10장 떡 (D-440)
    UpgradeDef(
      UpgradeType.mochiPower,
      'item:mochi:8',
      Upgrades.endless,
      2500,
      1.22,
      unlockCost: 1000000,
      gateStart: 44,
    ),
    UpgradeDef(
      UpgradeType.mochiSpark,
      'item:mochi:8',
      50,
      200000,
      1.45,
      unlockCost: 2000000,
      gateStart: 46,
      gateStep: 1.5,
    ),
  ];

  /// 사과 상자가 열려야 보이는 강화 (D-170).
  static const Set<UpgradeType> sparkLines = {
    UpgradeType.flowerSpark,
    UpgradeType.snackSpark,
    UpgradeType.teaSpark,
    UpgradeType.stardustSpark,
    UpgradeType.fruitSpark,
    UpgradeType.mochiSpark,
  };

  /// 끝없는 생산력 · 수익 줄 (D-312 쪼개기).
  static const Set<UpgradeType> powerLines = {
    UpgradeType.flowerPower,
    UpgradeType.snackPower,
    UpgradeType.teaPower,
    UpgradeType.stardustPower,
    UpgradeType.fruitPower,
    UpgradeType.mochiPower,
    UpgradeType.income,
  };

  static const int endless = 9999;

  /// 끝없는 강화는 강화 단계 이만큼마다 바구니 등급 물가를 한 계단 따라간다 (D-160).
  static const int endlessPriceStep = 2;

  /// 바구니 등급 한 칸을 10계단으로 (D-151 다섯 → D-180 열): 계단마다 가격 몫. 합 1.25 (계단을 하나씩 살 수 있어
  /// 예전 한 번에 모으던 값 그대로면 등급이 너무 빨리 올랐다, 시뮬로 맞춤). 계단마다 레벨 문턱도 나눠 연다.
  static const List<double> tierStepShare = [
    0.05,
    0.06,
    0.07,
    0.09,
    0.10,
    0.12,
    0.14,
    0.16,
    0.20,
    0.26,
  ];

  /// 계단마다 바구니에서 한 단계 높게 나올 확률 (최대 10% = 예전 바구니 품질 줄 최대와 같다).
  static double get tierStepLucky => 0.10 / (tierSteps - 1);

  /// 등급 한 칸의 계단 수.
  static int get tierSteps => tierStepShare.length;

  static UpgradeType sparkOf(Chain c) => switch (c) {
    Chain.flower => UpgradeType.flowerSpark,
    Chain.snack => UpgradeType.snackSpark,
    Chain.tea => UpgradeType.teaSpark,
    Chain.stardust => UpgradeType.stardustSpark,
    Chain.fruit => UpgradeType.fruitSpark,
    Chain.mochi => UpgradeType.mochiSpark,
  };
  static double sparkGift(int lv) => 0.0004 * lv / Tuning.sparkSplit;
  static double sparkRainbow(int lv) => 0.0002 * lv / Tuning.sparkSplit;
  static double sparkSize(int lv) => 1 + 0.03 * lv / Tuning.sparkSplit;

  /// 자동 줄 (에너지 충전 · 자동 놓기 · 자동 합치기, D-059). 재단장하면 Lv.1 부터 (D-261),
  /// 회차 상한은 없앴다 (D-262): 플레이어 레벨 조건 · 값만으로 막는다.
  /// 자동 줄 최고 단계 (D-277: 60 → 100, 60 단계부터는 값이 아주 가파르게 · 효과는 조금씩).
  static const int autoMax = 100;
  static const int autoSoft = 60;
  static const List<UpgradeType> autoLines = [
    UpgradeType.energyRegen,
    UpgradeType.autoSpawn,
    UpgradeType.autoMerge,
  ];

  /// 자동 정원 보너스 (D-059, D-215 부터 늘 붙음): 자동 줄 단계 합(최대 180)에 따라
  /// 정원 수입 +0% → 최대 +180%. 처음엔 조금, 중반부터 확실히 (제곱근 1.5 곡선).
  static const Duration idleAfter = Duration(seconds: 60);
  static double autoIdleBonus(int levelSum) =>
      1.8 * pow(min(levelSum, 3 * autoMax) / (3 * autoMax), 1.5).toDouble();

  /// 회차별 바구니 등급 상한 (D-178): 1회차 13(꽃 14단계) · 회차마다 +[Tuning.runCapStep].
  static int basketTierCap(int run) => min<int>(
    basketTierMax,
    // 회차마다 꼭 1 이상 (D-181: 0.75 로 시험했더니 상한이 그대로인 회차가 생겨 재단장 직후 또 막혔다)
    // 6회차부터는 회차마다 +2 (D-431): 상한에 닿아 회차 내내 멈춰 있지 않게
    Tuning.runCapBase +
        Tuning.runCapStep * max<int>(0, run - 1) +
        max<int>(0, run - 5),
  );

  /// 재단장 뒤 자동 줄이 시작하는 단계 (D-434: 씨앗 12개짜리 강화이던 것을 모두에게).
  static const int autoStart = 8;

  static UpgradeDef of(UpgradeType t) => all.firstWhere((u) => u.type == t);

  /// 계단 간격 (D-151): 계단마다 큰 보너스 + 축하. 생산력 · 수익 · 반짝 10단계, 오프라인 8단계(2시간).
  static int? milestoneEvery(UpgradeType t) => switch (t) {
    UpgradeType.flowerPower ||
    UpgradeType.snackPower ||
    UpgradeType.teaPower ||
    UpgradeType.stardustPower ||
    UpgradeType.fruitPower ||
    UpgradeType.mochiPower => 10,
    // 반짝은 쪼갠 만큼 계단 간격도 (D-312)
    UpgradeType.flowerSpark ||
    UpgradeType.snackSpark ||
    UpgradeType.teaSpark ||
    UpgradeType.stardustSpark ||
    UpgradeType.fruitSpark ||
    UpgradeType.mochiSpark => 10 * Tuning.sparkSplit,
    UpgradeType.offlineCap => 8,
    _ => null,
  };

  /// 체인별 생산력 (D-151): 단계당 +4%, 10단계마다 ×1.26. 예전(+5% · 25단계마다 ×2)보다 계단이 자주 오지만
  /// 중반(30~60단계) 값은 비슷하게 (10단계 ×1.32 는 시뮬에서 재단장이 30% 빨라졌다).
  static double chainPower(int lv) =>
      (1 + 0.04 * lv / Tuning.powerSplit) *
      pow(Tuning.powerMilestone, lv ~/ 10).toDouble();

  static UpgradeType powerOf(Chain c) => switch (c) {
    Chain.flower => UpgradeType.flowerPower,
    Chain.snack => UpgradeType.snackPower,
    Chain.tea => UpgradeType.teaPower,
    Chain.stardust => UpgradeType.stardustPower,
    Chain.fruit => UpgradeType.fruitPower,
    Chain.mochi => UpgradeType.mochiPower,
  };

  static double energyRegenSeconds(int lv) {
    final early = max(
      min(100.0, Tuning.energyRegenSeconds),
      Tuning.energyRegenSeconds - 2.5 * min(lv, 20),
    );
    if (lv <= 20) return early;
    final mid = max(70.0, early - 0.75 * (min(lv, autoSoft) - 20));
    // 60 단계 뒤 (D-277): 단계마다 −0.25초, 60초까지
    return max(60.0, mid - 0.25 * max(0, lv - autoSoft));
  }

  /// 전체 수익 배율: 단계당 +3%.
  static double incomeMultiplier(int lv) => 1 + 0.03 * lv / Tuning.powerSplit;

  /// 자동 합치기 간격: 30초에서 단계마다 조금씩 (60단계 약 6초).
  static double? autoMergeInterval(int lv) =>
      lv <= 0 ? null : 4 + 26 * pow(0.955, min(lv, autoMax) - 1).toDouble();

  /// 자동 놓기 간격: 합치기보다 조금 느리고 비율이 딱 떨어지지 않아 둘이 계속 엇갈린다 (36초 → 약 7초).
  static double? autoSpawnInterval(int lv) =>
      lv <= 0 ? null : 5 + 31 * pow(0.955, min(lv, autoMax) - 1).toDouble();

  /// 예전 자동 합치기 단계(10단계, 30 → 8초)를 같은 간격 이하가 되는 새 단계로 (1.0.11).
  static int migrateAutoMerge(int oldLv) {
    if (oldLv <= 0) return 0;
    const old = [30.0, 27, 24, 21, 18, 16, 14, 12, 10, 8];
    final want = old[min(oldLv, 10) - 1];
    for (var n = 1; n <= autoMax; n++) {
      if (autoMergeInterval(n)! <= want) return n;
    }
    return autoMax;
  }

  /// 바구니 품질: 한 단계 높게 나올 확률 추가 (+0.5% / 단계).
  static double qualityChance(int lv) => 0.005 * lv;

  /// 오프라인 수익 최대 시간: 2시간 + 15분씩 (40단계 = 12시간, D-151).
  static Duration offlineCap(int lv) =>
      Duration(minutes: 120 + 15 * min(lv, offlineMax));

  /// 오프라인 한도 최고 단계 (D-277: 40 → 56, 12시간 → 16시간. 40 뒤로는 값이 아주 가파르게).
  static const int offlineMax = 56;
}

// ------------------------------------------------------------------ 정원 재단장 (환생, D-031)

enum SeedPerk {
  startBasket,
  energyJar,
  moonRest,
  starWish,

  /// 장식 별 할인 (D-178): 단계마다 −5%, 최대 −40%.
  decorDiscount,

  /// 씨앗 나무 (D-181) — 벽 넘기: 등급 12 뒤 바구니 등급 레벨 문턱 −4%씩, 끝없음.
  mastery,

  /// 배움: 경험치 +10%, 끝없음.
  learning,

  /// 정원 기억: 재단장해도 앞 구역 장식이 남는다 (단계 = 남는 구역 수, 최대 6).
  gardenMemory,

  /// 바구니 미리 열기 (해금): 1 = 찻잎 · 별가루 바구니, 2 = 한 번 연 사과 상자까지 1구역부터 (D-434 에서 합침).
  basketPreopen,

  /// 자동 강화 (해금): 가장 싼 강화를 알아서 산다 (켜고 끄기).
  autoBuy,

  /// 강화 도우미가 친구 레벨도 올린다 (D-434).
  helperFriends,

  /// 부탁 수첩 (D-230): 하루 별 부탁 총량 +2, 끝없음. 저장 순서 때문에 맨 뒤에.
  orderBook,

  /// 코인 수입 (D-431): 단계마다 ×[Renewal.incomePerk].
  incomeUp,
}

/// 씨앗 강화 한 줄 (D-181 씨앗 나무).
/// 비용: [costs] 가 있으면 그 표, [growth] > 0 이면 base × growth^단계, 아니면 base × (단계 + 1).
class SeedPerkDef {
  final SeedPerk perk;
  final String icon;
  final int maxLevel; // [Renewal.endless] = 끝없음
  final int baseCost;
  final double growth;
  final List<int> costs;

  /// 이 회차(1부터)가 되어야 열린다.
  final int needRun;
  final SeedBranch branch;
  const SeedPerkDef(
    this.perk,
    this.icon,
    this.maxLevel,
    this.baseCost, {
    this.growth = 0,
    this.costs = const [],
    this.needRun = 1,
    this.branch = SeedBranch.start,
  });
  int costAt(int lv) {
    if (costs.isNotEmpty) return costs[lv.clamp(0, costs.length - 1)];
    if (growth > 0) return (baseCost * pow(growth, lv)).round();
    return baseCost * (lv + 1);
  }
}

/// 씨앗 나무 세 갈래: 출발 · 벽 넘기 · 정원과 자동.
enum SeedBranch { start, wall, garden }

/// 정원 재단장: 바구니 등급 Lv.11 이상이면 (D-252: 10 → 11, 코인 조건과 비슷한 날 차도록) 판 · 코인 · 바구니 등급 · 생산력/수익 강화를 처음부터 다시 하고
/// 황금 씨앗을 받는다. 씨앗은 모은 만큼 영구 수입 +10%, 쓰면 영구 강화(씨앗을 써도 수입 배율은 그대로).
enum KeepsakeKind { outfit, souvenir, landmark, background }

/// 회차 기념품 하나 (D-265).
class Keepsake {
  const Keepsake(this.done, this.kind, this.id, {this.friend = ''});

  /// 재단장 횟수 (1 = 첫 졸업).
  final int done;
  final KeepsakeKind kind;

  /// 옷 id · 기념품 그림 이름 (`souvenirs/<id>`) · 배경 이름 (`areas/<id>_bg`).
  final String id;

  /// 옷이면 그 옷을 입는 친구.
  final String friend;

  String get key => 'k$done';
  String get nameKey => 'keep.$id';

  /// 졸업 정원 조각 키 (기념품 소품).
  String get piece => 'souv:$id';

  /// 졸업 정원 랜드마크 자리 번호 (기념품 랜드마크는 음수, 구역 랜드마크와 겹치지 않게).
  int get landmarkCode => -done;
}

class Renewal {
  static const int needBasketTier = 11;

  /// 첫 재단장은 한 등급 낮게 (D-432): 하루 한 번 하는 사람은 11등급 앞에서 두 주를 멈춰 있었다.
  static int needTierAt(int run) =>
      run == 1 ? needBasketTier - 1 : needBasketTier;

  /// 재단장에 필요한 정원 구역 (0부터, D-264 사용자 결정): 회차마다 한 구역씩 멀리.
  /// 1회차 4구역 · 2회차 5구역 · … 최대 [needAreaMax]+1 구역. 예전엔 회차마다 4구역 근처에서 다시 했다.
  static const int needAreaBase = 3;
  static const int needAreaMax = 9;

  /// 앞 회차에 놓아 본 장식을 다시 놓을 때 별 배율 (D-264 완성한 구역만 → D-351 놓아 본 장식 모두).
  static const double revisitDecorCost = 0.5;

  /// [fadeRun]회차부터는 앞쪽 정원일수록 싸게 (D-432): 한 정원 앞마다 ×0.85, 싸도 [revisitLeast] 배까지.
  /// 다시 꾸밀 정원이 열 곳을 넘으면 별의 절반이 반복에 들어가고, 새 정원이 열린 날 막 재단장한 사람이
  /// 덜 하는 사람보다 늦었다. 2 ~ 5회차는 다시 꾸밀 곳이 적어 그대로 절반.
  /// 지난번에 멈춘 정원([behind] 0)은 이어서 꾸미듯 가장 싸다([resumeCost]): 새 정원을 꾸미다 재단장하면
  /// 한 달까지 늦어졌다.
  static const int fadeRun = 6;
  static const double revisitFade = 0.85, revisitLeast = 0.25;
  static const double resumeCost = 0.1;
  static double revisitCost(int behind, int run) => run < fadeRun
      ? revisitDecorCost
      : behind <= 0
      ? resumeCost
      : max(revisitLeast, revisitDecorCost * pow(revisitFade, behind));

  /// 앞 회차에 이미 올려 본 강화 단계의 값 (D-404). 재단장 직후 수입을 앞 회차 수입으로 잘못 재던 탓에
  /// 업적 코인이 수천 배로 들어와 초반을 건너뛰던 것을 고치면, 그만큼 느려진 회차를 고르게 돌려준다.
  /// D-431: 0.2 → 0.25.
  static const double reclimbCost = 0.25;

  /// 8회차에 열 곳, 11회차에 열한 곳, 14회차에 열두 곳 (D-431: 아홉에서 멈춰 있어 회차가 며칠로 짧아졌다).
  static int needAreaBefore(int run) =>
      min(needAreaMax, needAreaBase + run - 1);
  static int needArea(int run) =>
      needAreaBefore(run) + [8, 11, 14].where((r) => run >= r).length;

  /// 재단장해도 남는 코인 강화 (D-259, 사용자 결정): 없음 — 편의 줄까지 모두 처음 단계로.
  /// (랜드마크 · 친구 레벨 · 다이아로 연 보관 칸은 강화가 아니라 남는다)
  static const Set<UpgradeType> keepUpgrades = {};

  /// 재단장 뒤 Lv.1 로 주는 편의 강화 (D-261, 사용자 결정): 자동 줄이 꺼진 채 시작하지 않게.
  static const Set<UpgradeType> startAtOne = {
    UpgradeType.income,
    UpgradeType.energyRegen,
    UpgradeType.offlineCap,
    UpgradeType.autoMerge,
    UpgradeType.autoSpawn,
  };
  static const int endless = 1 << 30;

  /// 첫 재단장에 필요한 씨앗 (D-160: 씨앗 2개에 판 전체를 버리는 손해를 막는다). D-432: 15 → 8.
  static const int minSeeds = 8;

  /// D-431 까지의 값: 업데이트하던 회차는 예전 조건으로 끝낸다 (할 수 있던 재단장이 막히지 않게).
  static const int minSeedsBefore = 15, lateRunBefore = 6;

  /// 졸업 조건 (D-278): [lateRun] 회차부터는 받을 씨앗이 가진 씨앗의 [lateShare] 배는 돼야 한다.
  /// D-432: 6회차부터이던 것을 2회차부터. 2 ~ 5회차는 늘 15개라 재단장해도 수입이 세 배밖에 안 늘었다
  /// → 어느 회차든 씨앗이 갑절이 넘어, 재단장할 때마다 확실히 세진다.
  static const int lateRun = 2;
  static const double lateShare = 1.0;
  static int minSeedsFor(int run, int seedsTotal) =>
      run < lateRun ? minSeeds : max(minSeeds, (seedsTotal * lateShare).ceil());

  /// 씨앗 단위 (D-268): 예전 씨앗 1개 = 지금 5개. 값을 잘게 나눠 싼 강화도 값을 매길 수 있게.
  static const int seedScale = 5;

  /// 숙련 1단계마다 바구니 등급 값 × 이만큼 (D-269, 최대 10단계 → 약 35%).
  static const double masteryCostCut = 0.9;

  /// 코인 수입 씨앗 (D-431): 단계마다 모든 코인 수입 ×1.3. 2~5회차 재단장이 수입을 20~27% 밖에 못 올리던 것을
  /// 채운다 (6회차부터는 씨앗만으로 2~3배다).
  /// 세 단계에서 끝난다: 여덟 단계면 뒤 회차가 일주일로 짧아지고 열두 번째 정원이 40일 빨라졌다 (시뮬).
  static const double incomePerk = 1.3;
  static double get seedIncome => Tuning.seedIncome;
  static double get coinsPerSeedBase => Tuning.seedCoinBase;
  static const double adBonus = 1.5;

  /// 남은 코인 씨앗 (D-277): 재단장할 때 손에 남은 코인 ÷ 이번 회차에 번 코인 × 이 비율만큼 씨앗을 더 준다,
  /// 많아야 받을 씨앗의 [savingsCap] 까지. 쓸 곳이 없어 쌓인 코인이 헛되지 않게.
  static const double savingsShare = 0.3;
  static const double savingsCap = 0.25;
  static int savingsSeeds(int base, double coins, double runCoins) => min(
    base * savingsCap,
    base * savingsShare * (coins / max(1.0, runCoins)).clamp(0.0, 1.0),
  ).floor();

  /// 졸업 선물 (D-252): 매 재단장 다이아 · 에너지 · 무작위 부스트, 첫 재단장만 다이아 더.
  static const int giftGems = 10;
  static const int firstGiftGems = 30;
  static const int giftEnergy = 100;
  static const Duration giftBoost = Duration(minutes: 30);

  /// 졸업 배지 단계: 재단장 횟수가 이 숫자에 닿으면 새 배지 (새싹 · 잎 · 꽃 · 열매 · 나무 · 숲 · 무지개 · 황금).
  static const List<int> badgeSteps = [1, 2, 3, 5, 10, 20, 30, 50];

  /// 재단장을 [done]번 했을 때 배지 단계 (0 = 아직 없음, 1..8).
  static int badgeTier(int done) => badgeSteps.where((s) => done >= s).length;

  /// 회차 기념품 (D-265, 사용자 결정): 재단장을 [Keepsake.done]번 하면 받는다. 상점에서 팔지 않는다.
  /// 이미 그 회차를 지난 기존 유저는 다음 실행 때 한 번에 받고 쪽지로 알린다.
  static const List<Keepsake> keepsakes = [
    Keepsake(1, KeepsakeKind.outfit, 'sprout', friend: 'bori'),
    Keepsake(2, KeepsakeKind.outfit, 'bee', friend: 'dubu'),
    Keepsake(3, KeepsakeKind.landmark, 'renew_fountain'),
    Keepsake(5, KeepsakeKind.background, 'renew_studio'),
    Keepsake(7, KeepsakeKind.souvenir, 'renew_statue'),
    Keepsake(10, KeepsakeKind.outfit, 'golden', friend: 'bori'),
    // D-278: 늦은 회차 기념품
    Keepsake(13, KeepsakeKind.outfit, 'stargazer', friend: 'nabi'),
    Keepsake(16, KeepsakeKind.landmark, 'renew_clocktower'),
    Keepsake(20, KeepsakeKind.background, 'renew_meadow'),
    Keepsake(25, KeepsakeKind.souvenir, 'renew_lantern'),
    Keepsake(30, KeepsakeKind.outfit, 'royal', friend: 'kwak'),
  ];

  /// 졸업 정원 랜드마크 번호 → 기념품 랜드마크 (구역 랜드마크면 null).
  static Keepsake? keepsakeLandmark(int code) => keepsakes
      .where((k) => k.kind == KeepsakeKind.landmark && k.landmarkCode == code)
      .firstOrNull;
  static Keepsake? keepsakeAt(int done) =>
      keepsakes.where((k) => k.done == done).firstOrNull;

  /// 이 옷이 회차 기념품이면 그 기념품.
  static Keepsake? keepsakeOutfit(String friend, String outfit) => keepsakes
      .where(
        (k) =>
            k.kind == KeepsakeKind.outfit &&
            k.friend == friend &&
            k.id == outfit,
      )
      .firstOrNull;

  /// 지금까지 번 모든 코인으로 정해지는 씨앗 몫: ⌊(누적 코인 ÷ 기준)^(1/3)⌋ (D-038).
  /// 재단장 때는 이 몫에서 이미 받은 만큼을 뺀 것만 받는다 → 씨앗이 씨앗을 부르는 눈덩이가 없다.
  static int seedsFor(double coins) => coins <= 0
      ? 0
      : (seedScale * pow(coins / coinsPerSeedBase, Tuning.seedPower) + 1e-9)
            .floor();

  /// 씨앗 몫이 n 이 되는 누적 코인.
  static double coinsForSeeds(int n) =>
      coinsPerSeedBase * pow(n / seedScale, 1 / Tuning.seedPower);

  /// 출발 바구니는 다음 회차 상한보다 이만큼 낮게까지 (D-181).
  static const int startBasketGap = 3;

  static const List<SeedPerkDef> perks = [
    // 출발: 다음 회차를 빠르게
    SeedPerkDef(SeedPerk.startBasket, 'seed_basket', endless, 10, growth: 1.7),
    SeedPerkDef(
      SeedPerk.basketPreopen,
      'basket',
      2,
      120,
      costs: [120, 600],
      needRun: 4,
    ),
    // 벽 넘기: 영구 성장
    SeedPerkDef(
      SeedPerk.incomeUp,
      'seed_coin',
      3,
      6,
      costs: [6, 9, 13],
      branch: SeedBranch.wall,
    ),
    SeedPerkDef(
      SeedPerk.mastery,
      'book',
      10,
      25,
      growth: 1.6,
      needRun: 2,
      branch: SeedBranch.wall,
    ),
    SeedPerkDef(
      SeedPerk.learning,
      'seed_map',
      20,
      20,
      growth: 1.6,
      needRun: 2,
      branch: SeedBranch.wall,
    ),
    SeedPerkDef(
      SeedPerk.starWish,
      'star',
      20,
      10,
      growth: 1.5,
      branch: SeedBranch.wall,
    ),
    SeedPerkDef(
      SeedPerk.orderBook,
      'order_book',
      10,
      12,
      growth: 1.5,
      needRun: 2,
      branch: SeedBranch.wall,
    ),
    SeedPerkDef(
      SeedPerk.energyJar,
      'energy_jar',
      20,
      8,
      growth: 1.5,
      branch: SeedBranch.wall,
    ),
    // 정원과 자동: 덜 처음부터, 더 편하게
    SeedPerkDef(
      SeedPerk.gardenMemory,
      'garden_album',
      6,
      40,
      costs: [40, 100, 240, 560, 1200, 2400],
      needRun: 3,
      branch: SeedBranch.garden,
    ),
    SeedPerkDef(
      SeedPerk.decorDiscount,
      'decorate',
      8,
      6,
      branch: SeedBranch.garden,
    ),
    SeedPerkDef(
      SeedPerk.autoBuy,
      'auto',
      1,
      60, // D-432: 150 · 6회차 → 60 · 4회차 (다시 누르는 강화가 많아지는 때부터 맡길 수 있게)
      needRun: 4,
      branch: SeedBranch.garden,
    ),
    SeedPerkDef(
      SeedPerk.helperFriends,
      'friends',
      1,
      40000,
      needRun: 10,
      branch: SeedBranch.garden,
    ),
    SeedPerkDef(SeedPerk.moonRest, 'moon', 5, 4, branch: SeedBranch.garden),
  ];
  static SeedPerkDef of(SeedPerk p) => perks.firstWhere((d) => d.perk == p);
}

// ------------------------------------------------------------------ 친구

enum FriendBuff {
  energyRegen,
  income,
  orderCoins,
  lucky,
  offline,
  starBonus,
  autoMerge,
}

class FriendDef {
  final String id;
  final String emoji;
  final FriendBuff buff;
  final double perLevel; // 호감도 1당 효과
  const FriendDef(this.id, this.emoji, this.buff, this.perLevel);

  /// 문구 키: friend.bori.name / .species / .line
  String key(String field) => 'friend.$id.$field';
}

class Friends {
  /// 존댓말로 말하는 친구 (personas.md): 캐모마일 · 타임 · 레몬밤.
  static const Set<String> polite = {'monggeul', 'bangul', 'porong'};

  /// 친구 레벨 (D-029): 최대 30, 단계당 효과는 작게, 가격은 지수(600 × 1.3^L).
  /// 하트(호감도)가 그 레벨 이상이어야 한다. 레벨 20: 그 친구 별 부탁 하루 +1, 40: 효과 ×1.25, 60: ×1.5.
  /// (D-312) 한도 30 → 60. 60레벨 효과가 예전 30레벨 효과와 같다 (단계를 촘촘히, 친구 강화는 조금 하향).
  static const int starMilestone = 20;
  static const int boostMilestone = 40;
  static const int maxMilestone = 60;

  static double effectiveLevel(int lv) =>
      lv /
      2 *
      (lv >= maxMilestone
          ? 1.5
          : lv >= boostMilestone
          ? 1.25
          : 1.0);

  static double levelCost(int current) =>
      600 * pow(Tuning.friendCostGrowth, current).toDouble() * Tuning.coinScale;

  static const List<FriendDef> all = [
    // 친구 레벨 1당 효과 (D-029: 최대 30 · 하트만큼, 단계당 작게)
    FriendDef('bori', '🐰', FriendBuff.energyRegen, 0.004),
    FriendDef('dubu', '🐻', FriendBuff.income, 0.01),
    FriendDef('kwak', '🦆', FriendBuff.orderCoins, 0.01),
    FriendDef('nabi', '🐱', FriendBuff.lucky, 0.002),
    FriendDef('dotori', '🐿️', FriendBuff.offline, 0.01),
    FriendDef('mochi', '🐼', FriendBuff.income, 0.01),
    FriendDef('danpung', '🦊', FriendBuff.starBonus, 0.007),
    FriendDef('kongtteok', '🐹', FriendBuff.autoMerge, 0.01),
    // 5 · 6구역 친구 (그림이 들어오면 그 구역과 함께 열린다)
    FriendDef('bogeul', '🦦', FriendBuff.orderCoins, 0.01),
    FriendDef('pposong', '🐧', FriendBuff.energyRegen, 0.004),
    // 7장 과수원 (정원사 캐모마일)
    FriendDef('monggeul', '🐑', FriendBuff.starBonus, 0.007),
    // 8장 버섯 숲 (안개 숲 길잡이 타임)
    FriendDef('bangul', '🦌', FriendBuff.offline, 0.01),
    // 9장 구름 정원 (바람지기 레몬밤)
    FriendDef('porong', '🦉', FriendBuff.lucky, 0.002),
    // 10장 대나무 찻집 (찻집지기 진저) · 11장 과자 마을 (축제 대장 히비스커스) · 12장 온천 마을 (온천지기 루이보스)
    FriendDef('danbi', '🐾', FriendBuff.autoMerge, 0.01),
    FriendDef('malang', '🐷', FriendBuff.starBonus, 0.007),
    FriendDef('dalong', '🐵', FriendBuff.offline, 0.01),
  ];

  /// 처음부터 있던 친구 (그림 걱정 없이 도감에 보인다).
  static const int coreCount = 8;

  static FriendDef byId(String id) => all.firstWhere((f) => f.id == id);

  static const String starter = 'bori';
  static const int maxAffection = 60;

  /// 부탁 N번 들어줄 때마다 호감도 1.
  static const int deliveriesPerAffection = 4;

  static const String visitorEmoji = '🦔';
}

// ------------------------------------------------------------------ 정원

class DecorDef {
  final String id; // 문구 키: decor.<id>
  final String emoji;
  final double x; // 정원 씬 안의 상대 위치 (0~1)
  final double y;
  final String? bringsFriend; // 설치하면 놀러 오는 친구

  /// 졸업 정원에서 고른 크기 (D-386). 바닥 자리는 그대로 두고 위로 커진다.
  final double scale;
  const DecorDef(
    this.id,
    this.emoji,
    this.x,
    this.y, {
    this.bringsFriend,
    this.scale = 1,
  });

  String get key => 'decor.$id';
}

/// 친구들이 걸어 다닐 수 있는 땅 (씬 대비 0~1 사각형). 배경 그림의 물·길을 피한다.
class WalkZone {
  final double x0, y0, x1, y1;
  const WalkZone(this.x0, this.y0, this.x1, this.y1);
}

/// 물 영역 (타원, 씬 대비 0~1). 친구가 들어가면 첨벙 효과와 함께 몸 아래가 잠겨 보인다.
class WaterZone {
  final double cx, cy, rx, ry;
  const WaterZone(this.cx, this.cy, this.rx, this.ry);
  bool contains(double x, double y) {
    final dx = (x - cx) / rx, dy = (y - cy) / ry;
    return dx * dx + dy * dy <= 1;
  }
}

class AreaDef {
  final String id; // 문구 키: area.<id>
  final String emoji;
  final int sky; // 배경 색 (아트 전 임시)
  final int ground;
  final List<DecorDef> decor;
  final int round; // 순환 회차 (1부터)
  final List<WalkZone> walk;
  final List<WaterZone> water;

  /// 랜드마크(D-048)가 서는 자리: 가운데 x · 바닥 y (씬 대비 0~1). 구역마다 조금씩 다르게.
  final double landmarkX, landmarkY;
  final double landmarkScale;
  const AreaDef(
    this.id,
    this.emoji,
    this.sky,
    this.ground,
    this.decor, {
    this.round = 1,
    this.walk = const [WalkZone(0.08, 0.42, 0.92, 0.92)],
    this.water = const [],
    this.landmarkX = 0.5,
    this.landmarkY = 0.62,
    this.landmarkScale = 1,
  });

  String get key => 'area.$id';
}

class Garden {
  static const int slotsPerArea = 8;

  static const List<AreaDef> areas = [
    AreaDef(
      'yard',
      '🏡',
      0xFFBFE6F7,
      0xFFA8D88E,
      [
        DecorDef('big_tree', '🌳', 0.10, 0.38),
        DecorDef('bench', '🪑', 0.23, 0.36),
        DecorDef('mailbox', '📮', 0.80, 0.38),
        DecorDef('veggie_patch', '🥕', 0.18, 0.62, bringsFriend: 'dubu'),
        DecorDef('lantern', '🏮', 0.63, 0.70),
        DecorDef('bird_feeder', '🐦', 0.32, 0.80),
        DecorDef('hut', '🛖', 0.69, 0.32),
        DecorDef('fountain', '⛲', 0.86, 0.58),
      ],
      landmarkX: 0.42,
      landmarkY: 0.66,
    ),
    AreaDef(
      'pond',
      '🦆',
      0xFFC6E2FA,
      0xFF9CD3B0,
      [
        DecorDef('stepping_stones', '🪨', 0.70, 0.48),
        DecorDef('water_lily', '🪷', 0.52, 0.52, bringsFriend: 'kwak'),
        DecorDef('fishing_spot', '🎣', 0.85, 0.36),
        DecorDef('rowboat', '🛶', 0.62, 0.68),
        DecorDef('reeds', '🌾', 0.09, 0.80),
        DecorDef('log_chair', '🪵', 0.54, 0.90, bringsFriend: 'nabi'),
        DecorDef('tent', '🏕️', 0.88, 0.80),
        DecorDef('wooden_bridge', '🌉', 0.30, 0.74),
      ],
      walk: [WalkZone(0.06, 0.44, 0.94, 0.94)],
      water: [WaterZone(0.52, 0.58, 0.46, 0.21)],
      landmarkX: 0.20,
      landmarkY: 0.47,
    ),
    AreaDef(
      'greenhouse',
      '🪴',
      0xFFF6E3F0,
      0xFFB9DFA0,
      [
        DecorDef('glasshouse', '🪟', 0.10, 0.32),
        DecorDef('cactus', '🌵', 0.27, 0.38),
        DecorDef('mushroom_bed', '🍄', 0.80, 0.58, bringsFriend: 'dotori'),
        DecorDef('watering_can', '🚿', 0.73, 0.38),
        DecorDef('sunflower_field', '🌻', 0.19, 0.58),
        DecorDef('tea_table', '🫖', 0.36, 0.84),
        DecorDef('bamboo', '🎋', 0.92, 0.40, bringsFriend: 'mochi'),
        DecorDef('wind_chime', '🎐', 0.66, 0.84),
      ],
      landmarkX: 0.5,
      landmarkY: 0.62,
    ),
    AreaDef(
      'starry_hill',
      '🌙',
      0xFF2E3A6B,
      0xFF6F9A6A,
      [
        DecorDef('telescope', '🔭', 0.13, 0.30),
        DecorDef('camp_tent', '⛺', 0.29, 0.40),
        DecorDef('campfire', '🔥', 0.38, 0.55, bringsFriend: 'danpung'),
        DecorDef('ferris_wheel', '🎡', 0.88, 0.33),
        DecorDef('carousel', '🎠', 0.82, 0.58),
        DecorDef('moon_statue', '🌙', 0.15, 0.64),
        DecorDef('little_castle', '🏰', 0.36, 0.82, bringsFriend: 'kongtteok'),
        DecorDef('fireworks', '🎆', 0.80, 0.82),
      ],
      landmarkX: 0.58,
      landmarkY: 0.55,
    ),
    // 5 · 6구역: 배경 · 장식 · 친구 그림이 모두 들어와야 열린다 (그 전에는 1~4구역 순환)
    AreaDef(
      'seaside',
      '🏖️',
      0xFFBDE8F5,
      0xFFF3E3B8,
      [
        DecorDef('beach_hut', '🛖', 0.10, 0.38),
        DecorDef('parasol', '⛱️', 0.29, 0.42),
        DecorDef('lighthouse', '🗼', 0.90, 0.28),
        DecorDef('sandcastle', '🏰', 0.36, 0.72, bringsFriend: 'bogeul'),
        DecorDef('deck_chair', '🪑', 0.18, 0.60),
        DecorDef('shell_fountain', '🐚', 0.14, 0.82),
        DecorDef('surf_rack', '🏄', 0.72, 0.40),
        DecorDef('seagull_post', '🪵', 0.62, 0.76),
      ],
      landmarkX: 0.52,
      landmarkY: 0.31,
    ),
    AreaDef(
      'snow_village',
      '❄️',
      0xFFDDE9F5,
      0xFFF4F7FA,
      [
        DecorDef('chimney_cottage', '🏠', 0.12, 0.36),
        DecorDef('winter_tree', '🎄', 0.29, 0.36),
        DecorDef('snowman', '⛄', 0.20, 0.62),
        DecorDef('igloo', '🛖', 0.89, 0.44),
        DecorDef('sled', '🛷', 0.58, 0.84),
        DecorDef('cocoa_stand', '☕', 0.36, 0.72),
        DecorDef('ice_rink', '⛸️', 0.73, 0.62, bringsFriend: 'pposong'),
        DecorDef('snow_lantern', '🏮', 0.88, 0.80),
      ],
      landmarkX: 0.5,
      landmarkY: 0.58,
    ),
    // 7장 사과 과수원 (D-128): 원격 area_orchard_open 으로 연다. 파이 식탁을 놓으면 캐모마일이 온다.
    AreaDef(
      'orchard',
      '🍎',
      0xFFBEE3F5,
      0xFFB5D98A,
      [
        DecorDef('pie_table', '🥧', 0.50, 0.56, bringsFriend: 'monggeul'),
        DecorDef('apple_crates', '🍎', 0.38, 0.44),
        DecorDef('beehive', '🐝', 0.18, 0.60),
        DecorDef('apple_tree', '🌳', 0.22, 0.40),
        DecorDef('cider_press', '🧃', 0.57, 0.42),
        DecorDef('scarecrow', '🧑‍🌾', 0.70, 0.56),
        DecorDef('wheelbarrow', '🛒', 0.60, 0.78),
        DecorDef('swing', '🪢', 0.26, 0.82),
      ],
      landmarkX: 0.42,
      landmarkY: 0.74,
    ),
    // 8장 버섯 숲 (D-280): 원격 area_mushroom_forest_open 으로 연다. 도토리 등불을 켜면 타임이 온다.
    AreaDef(
      'mushroom_forest',
      '🍄',
      0xFFB9E2D6,
      0xFF6FB592,
      [
        DecorDef('acorn_lamp', '🏮', 0.30, 0.60, bringsFriend: 'bangul'),
        DecorDef('mossy_log', '🪵', 0.70, 0.46),
        DecorDef('giant_mushroom', '🍄', 0.20, 0.42),
        DecorDef('stump_table', '🍵', 0.62, 0.64),
        DecorDef('fairy_ring', '✨', 0.48, 0.80),
        DecorDef('berry_bush', '🫐', 0.15, 0.78),
        DecorDef('leaf_well', '🪣', 0.82, 0.68),
        DecorDef('mushroom_stools', '🍄', 0.80, 0.88),
      ],
      landmarkX: 0.48,
      landmarkY: 0.48,
    ),
    // 9장 구름 정원 (D-282): 원격 area_cloud_garden_open 으로 연다. 풍향계를 세우면 레몬밤이 온다.
    AreaDef(
      'cloud_garden',
      '☁️',
      0xFFBFE3F7,
      0xFFFFF4E6,
      [
        DecorDef('weather_vane', '🐦', 0.24, 0.52, bringsFriend: 'porong'),
        DecorDef('cloud_bench', '☁️', 0.17, 0.80),
        DecorDef('cloud_sheep', '🐑', 0.36, 0.88),
        DecorDef('sundial', '🕰️', 0.68, 0.52),
        DecorDef('cloud_fountain', '⛲', 0.56, 0.74),
        DecorDef('kite_pole', '🪁', 0.88, 0.62),
        DecorDef('rainbow_arch', '🌈', 0.78, 0.40),
        DecorDef('balloon_cart', '🎈', 0.80, 0.88),
      ],
      landmarkX: 0.42,
      landmarkY: 0.56,
    ),
    // 10장 대나무 찻집 (D-333): 원격 area_bamboo_garden_open 으로 연다. 찻상을 놓으면 진저가 온다. 배경의 석등 · 다과상은 장식과 겹쳐도 된다 (사용자 결정).
    AreaDef(
      'bamboo_garden',
      '🎋',
      0xFFCDE9C9,
      0xFF9CCB72,
      [
        DecorDef('tea_set', '🍵', 0.62, 0.74, bringsFriend: 'danbi'),
        DecorDef('bamboo_bench', '🎋', 0.17, 0.80),
        DecorDef('bonsai', '🌲', 0.37, 0.88),
        DecorDef('tea_bushes', '🌿', 0.68, 0.50),
        DecorDef('bamboo_fountain', '⛲', 0.22, 0.57),
        DecorDef('rock_garden', '🪨', 0.80, 0.88),
        DecorDef('stone_lantern', '🏮', 0.88, 0.62),
        DecorDef('paper_lanterns', '🏮', 0.82, 0.40),
      ],
      landmarkX: 0.44,
      landmarkY: 0.55,
    ),
    // 11장 과자 마을 (D-333): 원격 area_candy_village_open 으로 연다. 컵케이크를 놓으면 히비스커스가 온다.
    AreaDef(
      'candy_village',
      '🍭',
      0xFFF9CFE6,
      0xFFBFEBC6,
      [
        DecorDef('cupcakes', '🧁', 0.16, 0.78, bringsFriend: 'malang'),
        DecorDef('lollipop', '🍭', 0.37, 0.86),
        DecorDef('candy_lamp', '🍬', 0.88, 0.62),
        DecorDef('donut_swing', '🍩', 0.67, 0.50),
        DecorDef('macaron_tower', '🍪', 0.83, 0.42),
        DecorDef('ice_cream_cart', '🍨', 0.80, 0.88),
        DecorDef('choco_fountain', '🍫', 0.59, 0.74),
        DecorDef('gingerbread_house', '🏠', 0.20, 0.53),
      ],
      landmarkX: 0.44,
      landmarkY: 0.55,
    ),
    // 12장 온천 마을 (D-333): 원격 area_hot_spring_open 으로 연다. 온천 등불을 켜면 루이보스가 온다.
    AreaDef(
      'hot_spring',
      '♨️',
      0xFFCFE4F2,
      0xFFF0D9B5,
      [
        DecorDef('onsen_lantern', '🏮', 0.20, 0.54, bringsFriend: 'dalong'),
        DecorDef('wash_buckets', '🪣', 0.37, 0.88),
        DecorDef('yuzu_basket', '🍊', 0.88, 0.63),
        DecorDef('parasols', '⛱️', 0.16, 0.79),
        DecorDef('steam_rocks', '♨️', 0.67, 0.51),
        DecorDef('milk_cart', '🥛', 0.80, 0.88),
        DecorDef('hot_spring_pool', '♨️', 0.60, 0.74),
        DecorDef('bathhouse_hut', '🛖', 0.83, 0.42),
      ],
      landmarkX: 0.44,
      landmarkY: 0.55,
    ),
  ];

  static const int coreAreas = 4;

  /// 구역 그림이 준비됐는지 (Art.init 이 바꿔 낀다). 기본: 1~4구역만.
  static bool Function(AreaDef a) ready = (a) => areas.indexOf(a) < coreAreas;

  /// 이 장식의 이 디자인 그림이 있는지 (Art.init 이 바꿔 낀다).
  static bool Function(DecorDef d, int style) styleReady = (_, _) => true;

  /// 원격 설정으로 여는 이야기 구역 (D-128). 열리기 전엔 순환에도 끼지 않는다.
  static const Set<String> storyAreas = {
    'orchard',
    'mushroom_forest',
    'cloud_garden',
    'bamboo_garden',
    'candy_village',
    'hot_spring',
  };
  static bool Function(AreaDef a) storyOpen = (a) => switch (a.id) {
    'orchard' => Tuning.orchardOpen,
    'mushroom_forest' => Tuning.forestOpen,
    'cloud_garden' => Tuning.cloudOpen,
    'bamboo_garden' => Tuning.bambooOpen,
    'candy_village' => Tuning.candyOpen,
    'hot_spring' => Tuning.springOpen,
    _ => true,
  };

  /// 아직 열지 않은 이야기 구역의 친구 (도감에서도 숨겨 둔다: 7장의 재회가 깜짝이 되게).
  static bool hiddenFriend(String id) => areas.any(
    (a) =>
        storyAreas.contains(a.id) &&
        !storyOpen(a) &&
        a.decor.any((d) => d.bringsFriend == id),
  );

  /// 지금 열 수 있는 구역들 (순환은 이 목록 기준).
  static List<AreaDef> get live => [
    for (final a in areas)
      if (ready(a) && storyOpen(a)) a,
  ];

  /// 지나온 구역 id (0 ~ 지금 구역). 저장본마다 고정해서, 새 이야기 구역이 열려도
  /// 이미 꾸민 구역이 다른 구역으로 바뀌지 않는다 (D-128). GameState 가 불러올 때 · 구역을 넘길 때 채운다.
  static List<String> visited = [];

  /// 0 ~ [upTo] 번째 구역 id. [visited] 다음은 '덜 가 본 구역 먼저, 같으면 목록 순서'
  /// (새 구역은 바로 다음에, 나머지는 예전처럼 순서대로 순환).
  static List<String> sequence(
    int upTo, {
    List<String>? from,
    List<AreaDef>? among,
  }) {
    final seq = [...(from ?? visited)];
    final l = among ?? live;
    while (seq.length <= upTo) {
      AreaDef? best;
      var bestN = 1 << 30;
      for (final a in l) {
        final n = seq.where((id) => id == a.id).length;
        if (n < bestN) {
          best = a;
          bestN = n;
        }
      }
      seq.add(best!.id);
    }
    return seq;
  }

  /// 예전 저장본(구역 순서 없음): 이야기 구역 없이 순환하던 그대로 다시 세운다.
  static List<String> legacySequence(int upTo) => sequence(
    upTo,
    from: const [],
    among: [
      for (final a in areas)
        if (ready(a) && !storyAreas.contains(a.id)) a,
    ],
  );

  /// [area] 앞에 있는 서로 다른 정원의 수 (D-430). 별값은 자리 번호가 아니라 이것으로 매긴다:
  /// 새 정원이 열리기 전에 옛 정원을 한 번 더 지난 저장도 다음 정원 값이 밀려 오르지 않는다.
  static int stepOf(int area) => area <= 0 || area >= EventGardens.viewBase
      ? area
      : sequence(area).take(area).toSet().length;

  /// [area] 다음에 갈 정원의 번호. 열린 정원을 다 지났으면 null (D-430): 옛 정원으로 되돌아가지 않고
  /// 거기서 멈춘다. 새 정원이 열리면 바로 이어진다. 예전 저장에 끼어 있는 두 번째 옛 정원은 건너뛴다.
  static int? nextArea(int area) {
    for (var i = area + 1; i < visited.length; i++) {
      if (!visited.take(i).contains(visited[i])) return i;
    }
    final seen = sequence(area).take(max(area + 1, visited.length)).toSet();
    if (live.every((a) => seen.contains(a.id))) return null;
    return max(area + 1, visited.length);
  }

  /// 0 ~ [upTo] 중 처음 가는 구역(순환 회차가 아닌)의 번호.
  static List<int> firstAreas(int upTo) => [
    for (var a = 0; a <= upTo; a++)
      if (areaAt(a).round == 1) a,
  ];

  static AreaDef byId(String id) =>
      areas.firstWhere((a) => a.id == id, orElse: () => areas.first);

  /// [area] 번째 정원이 이야기에서 몇 번째 정원인지 (정해진 값의 기준).
  static int orderOf(int area) {
    final id = areaAt(area).id;
    return max(0, areas.indexWhere((a) => a.id == id));
  }

  /// [index] 번째 구역. 두 번째로 오는 구역부터는 순환 회차(새 친구 없음).
  static AreaDef areaAt(int index) {
    // 졸업 정원 (D-265): 게임 상태가 놓은 조각으로 만든 모양
    if (index == FieldGarden.view) return FieldGarden.area();
    // 이벤트 정원 (D-240): 1000 + n
    if (EventGardens.isView(index)) {
      return EventGardens.byView(index)?.area ?? areas.first;
    }
    final seq = sequence(index);
    final id = seq[index];
    final base = byId(id);
    final round = seq.take(index + 1).where((x) => x == id).length;
    if (round == 1) return base;
    final decor = [
      for (final d in base.decor) DecorDef(d.id, d.emoji, d.x, d.y),
    ];
    return AreaDef(
      base.id,
      base.emoji,
      base.sky,
      base.ground,
      decor,
      round: round,
      walk: base.walk,
      water: base.water,
      landmarkX: base.landmarkX,
      landmarkY: base.landmarkY,
    );
  }

  /// 장식 별 비용: 구역 안에서 2 → 5, 구역마다 (1 + 구역) 배. 앞마당 28, 연못 56, 온실 84 …
  static int decorCost(int area, int slot) =>
      max(1, (areaStars(area) * (2 + slot ~/ 2) / 28).round());

  /// 구역 하나를 다 꾸미는 데 드는 별 (하루 에너지 약 480 → 별 약 120 기준).
  /// D-351: 4 ~ 6구역 1600 · 3900 · 8000 → 1000 · 2200 · 7000. 4 · 5구역에서 장식 하나에 이틀 넘게 걸려
  /// 지루해지던 것을 줄이고, 7구역은 그대로, 8구역부터는 조금 더 가파르게([_areaGrowth] 1.6 → 1.7).
  /// 원격 area_star_scale 이 여기에 곱해진다.
  static const List<int> _areaStars = [24, 160, 480, 1000, 2200, 7000, 12800];
  static const double _areaGrowth = 1.7;
  static int areaStars(int area) {
    final n = stepOf(area);
    return ((n < _areaStars.length
                ? _areaStars[n]
                : _areaStars.last *
                      pow(_areaGrowth, n - _areaStars.length + 1)) *
            Tuning.areaStarScale)
        .round();
  }

  /// 장식 디자인 (바이블 D-005): 0 기본(별) · 1 고급(코인, 별값 × 120 ≈ 하루 수입 0.5~1일치) · 2 특별(다이아).
  /// 디자인: 0 기본 · 1 고급(코인) · 2 특별(다이아) · 3~6 시즌(겨울 · 봄 · 여름 · 가을, 다이아).
  static const int styles = 7;
  static const Map<int, String> seasonStyles = {
    3: 'winter',
    4: 'spring',
    5: 'summer',
    6: 'autumn',
  };
  static bool isSeasonStyle(int s) => seasonStyles.containsKey(s);

  /// 화면에 보이는 계절 순서: 봄 · 여름 · 가을 · 겨울.
  static const List<int> seasonOrder = [4, 5, 6, 3];

  /// 시즌 디자인 → 계절 번호 (0 봄 · 1 여름 · 2 가을 · 3 겨울).
  static int seasonIndexOf(int style) => switch (style) {
    4 => 0,
    5 => 1,
    6 => 2,
    _ => 3,
  };

  /// 계절 세트(한 구역 8종) 완성마다 정원 매력 보너스 (D-046: 고과금 쏠림을 줄여 +5% → +2%).
  static const double seasonSetBonus = 0.02;

  /// 부분 효과 (D-063): 시즌 장식 하나마다 +0.1%, 8종을 다 모으면 나머지 +1.2% (합 +2%, 예전과 같음).
  static const double seasonPieceBonus = 0.001;
  static double get seasonCompleteBonus =>
      seasonSetBonus - 8 * seasonPieceBonus;

  /// 지금 달의 시즌 디자인 (그 시즌에만 살 수 있고, 산 것은 계속 쓴다).
  /// 앱에 실린 계절 키 기준 지금 계절 장식 번호 (D-103: 기기 날짜가 아니라 배포된 버전의 계절).
  static int get seasonStyleNow => switch (Season.key) {
    'winter' => 3,
    'spring' => 4,
    'summer' => 5,
    _ => 6,
  };

  static int seasonStyleFor(int month) => switch (month) {
    12 || 1 || 2 => 3,
    3 || 4 || 5 => 4,
    6 || 7 || 8 => 5,
    _ => 6,
  };

  /// 시즌 장식: 한 개 · 구역 8종 세트 (할인).
  static const int seasonGems = 40;
  static const int seasonSetGems = 250;
  static int styleCoins(int area, int slot) =>
      (decorCost(area, slot) * 120 * Tuning.coinScale).round();

  /// 큰 세트는 낱개 합보다 25% 싸게 (D-111: 큰 다이아 팩을 쓸 곳).
  static const double setDiscount = 0.75;

  /// 특별 디자인 한 자리 (D-046): 80 + 40 × 구역 (앞마당 80 ~ 눈꽃 마을 280, 6구역 전부 8,640).
  static int styleGems(int area) => 80 + 40 * min(area, DecorSets.areas - 1);

  /// 부탁 1건의 별 보상: 에너지 10 이하(≤4단계) 1, 30 이하(5단계) 2, 그 이상 3.
  static int orderStars(int level) => level <= 3
      ? 1
      : (pow(2, level - 1) / 4 * (1 + 0.05 * (level - 3))).round();
}

// ------------------------------------------------------------------ 정원 랜드마크 (D-048)

/// 구역마다 가운데 큰 조형물. 구역을 다 꾸미면 세울 수 있고, 코인으로 끝없이(최대 [maxLevel]) 키운다.
/// 가격은 고정이 아니라 '지금 시간당 수입 × 시간' (언제 사도 같은 노력). 재단장해도 남는다.
class Landmarks {
  /// 구역 순서대로 (그림: `assets/art/landmarks/<id>_<단계>.webp`).
  static const List<String> ids = [
    'windmill',
    'waterwheel',
    'flowerclock',
    'observatory',
    'sailship',
    'icepalace',
  ];

  /// 최고 레벨 (D-277: 50 → 100. 50 뒤로는 매력이 절반씩).
  static const int maxLevel = 100;
  static const int softLevel = 50;

  /// 구역 id → 랜드마크 (D-128: 구역 순서가 저장본마다 달라질 수 있어 id 로 찾는다).
  static const Map<String, String> byArea = {
    'yard': 'windmill',
    'pond': 'waterwheel',
    'greenhouse': 'flowerclock',
    'starry_hill': 'observatory',
    'seaside': 'sailship',
    'snow_village': 'icepalace',
    'orchard': 'barn',
    'mushroom_forest': 'mushroom_house',
    'cloud_garden': 'balloon',
    'bamboo_garden': 'pagoda',
    'candy_village': 'candy_castle',
    'hot_spring': 'bathhouse',
  };

  /// [area] 번째 구역의 랜드마크 (처음 가는 구역만, 순환 회차는 없음).
  static String? idOf(int area) {
    final a = Garden.areaAt(area);
    return a.round == 1 ? byArea[a.id] : null;
  }

  /// 그림 단계가 바뀌는 레벨 (1단계 · 2 · 3 · 4). D-352: 몇 달에 나눠 보게 20 · 30 → 25 · 50.
  static const List<int> stageAt = [1, 10, 25, 50];

  /// 1.2.5 까지의 단계 레벨: 예전 저장이 이미 본 모습을 지켜 줄 때만 쓴다.
  static const List<int> stageAtBefore = [1, 10, 20, 30];
  static int stageOf(int lv, [List<int> at = stageAt]) {
    var st = 1;
    for (var i = 0; i < at.length; i++) {
      if (lv >= at[i]) st = i + 1;
    }
    return st;
  }

  /// 정원 매력 (수입 배율에 더함): 레벨당 +0.4%, 10레벨마다 +3% 더 → Lv50 하나 +35%.
  static double charm(int lv) {
    final a = min(lv, softLevel);
    final b = max(0, lv - softLevel);
    return 0.004 * a + 0.03 * (a ~/ 10) + 0.002 * b + 0.015 * (b ~/ 10);
  }

  /// 세운 랜드마크 높이 (장식 크기 대비).
  static const double scale = 2.0;
}

// ------------------------------------------------------------------ 꾸밈 점수 · 세트 효과 (D-046)

/// 구역 세트 효과의 종류 (구역 순서대로).
enum SetEffect {
  energyCap,
  energyRegen,
  orderStars,
  offline,
  lucky,
  visitorCoins,
  // 7장 과수원 세트 (D-170): 반짝 아이템(선물 · 무지개) 확률
  sparkle,
  // 8장 버섯 숲 세트 (D-280): 친구 깜짝 선물 크기
  friendGift,
  // 9장 구름 정원 세트 (D-282): 랜드마크 강화 비용 할인
  landmarkCost,
  // 10장 대나무 찻집 세트 (D-333): 여행에서 가져오는 코인
  tripCoins,
  // 11장 과자 마을 세트 (D-333): 부탁 코인
  orderCoins,
  // 12장 온천 마을 세트 (D-333): 여행 뒤 쉬는 시간
  tripRest,
}

/// 꾸밈 효과: 무과금(고급 · 코인)으로 완성하면 과금(특별 · 다이아) 완성의 40%.
class DecorSets {
  /// 세트 · 점수를 세는 구역 수 (6구역. 그 뒤 순환 구역은 세지 않는다: 끝없이 쌓이지 않게).
  static const int areas = 6;

  /// 꾸밈 점수: 특별 디자인 1점 · 고급 0.4점, 1점마다 영구 수입 +0.25%.
  static const double specialPoint = 1.0;
  static const double premiumPoint = 0.4;
  static const double incomePerPoint = 0.0025;

  /// 고급 세트 효과 = 특별 세트의 이 비율.
  static const double premiumRatio = 0.4;

  /// 부분 효과 (D-063): 효과의 절반은 장식 하나하나에 나눠 붙고(특별 1/16 · 고급 0.4/16),
  /// 나머지 절반은 8자리를 다 모았을 때 세트 보너스로 켜진다. 다 모으면 예전과 같은 값.
  static const double pieceShare = 0.5;
  static double piece(SetEffect e, {bool special = true}) =>
      full[e]! * pieceShare / 8 * (special ? 1 : premiumRatio);
  static double setPart(SetEffect e, {bool special = true}) =>
      full[e]! * (1 - pieceShare) * (special ? 1 : premiumRatio);

  /// 구역 i 의 특별 세트 효과 (고급은 [premiumRatio] 배). 단위: 에너지 통 +칸 · 비율 · 분 · 확률.
  static const List<SetEffect> effects = [
    SetEffect.energyCap,
    SetEffect.energyRegen,
    SetEffect.orderStars,
    SetEffect.offline,
    SetEffect.lucky,
    SetEffect.visitorCoins,
  ];
  static const Map<SetEffect, double> full = {
    SetEffect.energyCap: 5,
    SetEffect.energyRegen: 0.05,
    SetEffect.orderStars: 0.05,
    SetEffect.offline: 60,
    SetEffect.lucky: 0.02,
    SetEffect.visitorCoins: 0.10,
    SetEffect.sparkle: 0.005,
    SetEffect.friendGift: 0.25,
    SetEffect.landmarkCost: 0.10,
    SetEffect.tripCoins: 0.20,
    SetEffect.orderCoins: 0.05,
    SetEffect.tripRest: 0.20,
  };

  /// 이야기 구역 세트 (D-170): 처음 간 자리에서만 센다 (자리가 저장본마다 달라서 id 로).
  static const Map<String, SetEffect> storyEffects = {
    'orchard': SetEffect.sparkle,
    'mushroom_forest': SetEffect.friendGift,
    'cloud_garden': SetEffect.landmarkCost,
    'bamboo_garden': SetEffect.tripCoins,
    'candy_village': SetEffect.orderCoins,
    'hot_spring': SetEffect.tripRest,
  };

  /// 이야기 구역 특별 디자인 가격의 구역 번호 (과수원 = 7번째 구역: 80 + 40 × 6 = 320).
  static const Map<String, int> storyPriceArea = {
    'orchard': 6,
    'mushroom_forest': 7,
    'cloud_garden': 8,
    'bamboo_garden': 9,
    'candy_village': 10,
    'hot_spring': 11,
  };
}

// ------------------------------------------------------------------ 다이아 (하드 통화)

/// 다이아 팩 (Play 인앱 상품, 소모형). 가격은 스토어 값이 우선, krw 는 스토어 연결 전 표시용.
class GemPack {
  final String id;
  final int gems;
  final int krw;
  const GemPack(this.id, this.gems, this.krw);

  /// 가장 작은 팩(100개 / ₩1,900) 대비 가치 배율 · 보너스 %.
  double get valueX => gems / (krw * 100 / 1900);
  int get bonusPct => (valueX * 100 - 100).round();
}

/// 바이블 §6: 무료 다이아는 하루 평균 5~10개, 에너지 100 = 다이아 40 (Travel Town 기준).
class Gems {
  static const List<GemPack> packs = [
    // 캐주얼 장르는 고가 팩을 거의 사지 않으므로, 위 단계로 갈수록 파격적으로 싸게 (가치 1 → 1.4 → 2 → 3 → 3.4배)
    GemPack('gems_100', 100, 1900),
    GemPack('gems_430', 430, 5900),
    GemPack('gems_900', 900, 9900),
    GemPack('gems_2000', 2000, 19000),
    GemPack('gems_6000', 6000, 38000),
    GemPack('gems_14000', 14000, 79000),
  ];

  /// 첫 결제용 작은 팩 (D-220): 아직 다이아 팩을 산 적 없을 때만 상점 맨 앞에 (첫 구매 2배 → 100개).
  /// 그동안 가장 큰 팩(14,000)은 자리를 내준다. Play 에 상품이 없으면 보이지 않는다.
  static const GemPack mini = GemPack('gems_50', 50, 1200);

  static GemPack? pack(String id) =>
      id == mini.id ? mini : packs.where((p) => p.id == id).firstOrNull;

  /// 레벨업마다 무료 다이아.
  static const int levelUp = 3;

  /// 첫 결제 다이아 배수: 다이아 팩 전체에서 한 번만 (Play 상품 · 가격은 그대로, 게임 안에서 더 준다).
  static const int firstBuyMultiplier = 2;

  /// 에너지 충전: 하루 안에 다시 살수록 비싸진다 (60 → 90 → 120 → 최대 150).
  static const int refillEnergy = 100;
  static int refillCost(int boughtToday) => min(
    Tuning.refillMax,
    Tuning.refillBase + Tuning.refillStep * boughtToday,
  );

  /// 코인 꾸러미 (다이아): 지금 시간당 수입의 1 · 3 · 8시간치, 최소값은 물가(바구니 등급)를 따른다.
  /// 머지 장르 관례대로 가성비는 일부러 애매하게 — 초반에 막혔을 때 넘기기용.
  static const List<(int gems, double hours, double floor)> coinPacks = [
    (20, 1, 800),
    (50, 3, 2500),
    (120, 8, 7000),
  ];

  /// 계절 정원 효과 따로 사기.
  static const int effectGems = 450;

  /// 깜짝 상자: 지금 판 · 보관함의 최고 단계보다 1~2단계 낮은 아이템 하나 (최소 바구니 +1).
  /// 값은 그 아이템을 바구니로 만드는 에너지(2^(단계-바구니)) × [surpriseGemPerEnergy],
  /// 에너지 100 충전(0.6개/에너지)보다 살짝 비싸게 — 시간을 사는 값.
  static const double surpriseGemPerEnergy = 0.7;
  static const int surpriseMinGems = 10;
  static const int surpriseMaxGems = 600;

  /// 추천 아이템은 바구니보다 최대 이만큼 높게 (재단장 직후 보관 칸의 높은 아이템 때문에 값만 상한에 걸린 지름길이 되지 않게).
  static const int featuredMaxAbove = 8;

  /// 오늘의 시장: 다이아 칸 가격 · 단계(바구니 +4), 광고 칸 단계(바구니 +3).
  static const int marketGemPrice = 12;
  static const int marketGemLevelUp = 4;
  static const int marketAdLevelUp = 3;

  /// 비눗방울 바로 열기: 남은 20초마다 1개, 최소 2개.
  static int bubbleCost(Duration left) => max(2, (left.inSeconds / 20).ceil());
}

// ------------------------------------------------------------------ 출석 · 오늘의 시장

/// 7일 출석: 빠진 날이 있어도 처음으로 돌아가지 않고 이어서 받는다 (힐링 장르 관례).
/// 한 주 무료 다이아 35개 = 하루 5개 (바이블 §6.1 목표 5~10).
/// 코인은 정원 수입을 따라간다 (D-126): 2일차 = 시간당 수입 1시간치, 5일차 = 3시간치.
/// 수입이 아주 적은 초반에는 예전 레벨식(2일차 40 + 20·레벨, 5일차 그 2배)이 바닥.
/// 도감 줄 보상 (D-158): 체인마다 5단계씩 6줄. 줄을 다 찾으면 다이아, 20 · 25 · 30줄은 그 체인 반짝 선물 확률도.
class BookRows {
  static const int per = 5;
  static const List<int> gems = [2, 3, 5, 8, 12, 20];
  static const int sparkFrom = 3; // 20단계 줄부터
  static const double spark = 0.005;
  static int get rows => gems.length;
}

class CheckIn {
  static const int days = 7;

  /// 출석 도장 (D-158): 하루 별 부탁 5번 = 도장 1개 (하루 최대 1). 한 주기(출석 7일) 안에
  /// 5개면 반짝 선물 3개(다음 바구니 3번) + 다이아 5, 7개면 그 주 친구 앨범 사진.
  static const int stampOrders = 5;
  static const int stampBonusAt = 5;
  static const int stampBonusSpecials = 3;
  static const int stampBonusGems = 5;
  static const int stampAlbumAt = 7;

  /// 장식을 [stampDryDays]일 넘게 못 놓았으면 도장과 함께 별 = 지금 정원 장식 평균 값 × [stampStarShare] (D-351).
  static const int stampDryDays = 2;
  static const double stampStarShare = 0.8;

  /// 앨범 사진 한 장마다 코인 보상 배율 (D-237).
  static const double albumCharm = 0.002;
  static int coins(int level, double incomePerHour, double hours, int mult) =>
      _nice(max((40 + 20 * level) * mult.toDouble(), incomePerHour * hours));

  /// 위에서 두 자리만 남겨 읽기 쉬운 수로 (1,234 → 1,200).
  static int _nice(double v) {
    if (v < 100) return (v / 10).round() * 10;
    var unit = 1;
    while (v / unit >= 100) {
      unit *= 10;
    }
    return (v / unit).round() * unit;
  }

  static Reward reward(int day, int level, [double incomePerHour = 0]) =>
      switch (day) {
        0 => const Reward(energy: 20),
        1 => Reward(coins: coins(level, incomePerHour, 1, 1)),
        2 => const Reward(gems: 5),
        3 => const Reward(energy: 40),
        4 => Reward(coins: coins(level, incomePerHour, 3, 2)),
        5 => const Reward(gems: 10),
        _ => const Reward(gems: 20, energy: 50),
      };
}

/// 오늘의 시장: 하루 4칸, 낮은 단계 아이템을 코인으로 (후반 코인 소모처 · 외부 보고서 채택).
class DailyShop {
  static const int unlockLevel = 4;
  static const int slots = 4;

  /// 가격: 아이템 에너지값 × (10 + 2·레벨) — 레벨이 오를수록 코인 가치 하락을 따라간다.
  static int price(Chain c, int itemLevel, int playerLevel, [int bonus = 0]) =>
      (GameConfig.valueOf(c, itemLevel, bonus) *
              (Tuning.marketPriceBase + 2 * playerLevel) /
              4)
          .round();
}

// ------------------------------------------------------------------ 친구 의상 (외형 전용, 바이블 D-008)

class OutfitDef {
  final String id;

  /// 다이아 가격. 음수 = 판매하지 않는 한정 의상 (패키지로만).
  final int gems;

  /// 파는 달 (계절 의상은 그 계절 3개월만, null = 늘). 산 옷은 계절이 지나도 입는다.
  final List<int>? months;
  const OutfitDef(this.id, this.gems, {this.months});
  String get key => 'outfit.$id';
  bool get limited => gems < 0;
  bool onSaleIn(int month) => months == null || months!.contains(month);
}

class Outfits {
  /// 옷 한 벌 값.
  static const int gems = 120;

  /// 그림이 들어온 의상만 옷장에 보인다 (Art.outfitsFor).
  static const List<OutfitDef> all = [
    OutfitDef('picnic', gems, months: [3, 4, 5]), // 봄
    OutfitDef('summer', gems, months: [6, 7, 8]),
    OutfitDef('autumn', gems, months: [9, 10, 11]),
    OutfitDef('winter', gems, months: [12, 1, 2]),
    // 옷 가게 상시 세트 (D-273): 늘 판다. 세트마다 입는 친구는 그림이 있는 친구.
    OutfitDef('pajama', gems),
    OutfitDef('chef', gems),
    OutfitDef('ocean', gems),
    OutfitDef('starlight', -1),
    // 월간 이벤트 패스 최종 보상 (D-112, 팔지 않음)
    OutfitDef('onsen', -1),
    OutfitDef('cocoa', -1),
    OutfitDef('bloom', -1),
    OutfitDef('rain', -1),
    OutfitDef('leafy', -1),
    OutfitDef('rainbow', -1),
    OutfitDef('beach', -1),
    OutfitDef('meteor', -1),
    OutfitDef('moon', -1),
    OutfitDef('harvest', -1),
    OutfitDef('camp', -1),
    OutfitDef('snowfest', -1),
    // 재단장 기념품 (D-265, 팔지 않음): 민트 새싹 · 황금 정원사, 세이지 꿀벌
    OutfitDef('sprout', -1),
    OutfitDef('bee', -1),
    OutfitDef('golden', -1),
    // 늦은 회차 기념품 (D-278): 라벤더 별빛 망토, 바질 정원의 왕
    OutfitDef('stargazer', -1),
    OutfitDef('royal', -1),
  ];
  static OutfitDef? byId(String id) => all.where((o) => o.id == id).firstOrNull;

  /// 옷 가게에 거는 상시 세트 (D-273). 계절 세트는 그 계절에 맨 앞에 붙는다.
  static const List<String> shopSets = ['pajama', 'chef', 'ocean'];

  /// 세트 할인: 계절 세트 25% (Garden.setDiscount), 상시 세트 20%.
  static const double setDiscount = 0.8;
  static double setDiscountOf(OutfitDef o) =>
      o.months != null ? Garden.setDiscount : setDiscount;
}

// ------------------------------------------------------------------ 새싹 정원 패키지 (첫 결제, D-019)

/// ₩2,900 계정당 1회. 체감 가치 ₩20,000 이상: 패스 30일 · 다이아 100 · 에너지 100 · 부스트 묶음 ·
/// 한정 정원 효과(계절마다 꽃잎 · 반딧불 · 낙엽 · 눈) · 민트 한정 의상(별빛 요정).
/// 결제 묶음 상품 (D-110). 모두 소모형 (여러 번 살 수 있고, 언제 살 수 있는지는 게임이 정한다).
class Offers {
  /// 다이아 저금통 깨기.
  static const String piggy = 'piggy_5900';

  /// 에너지가 떨어졌을 때 묶음 (하루 한 번).
  static const String energy = 'energy_3900';

  /// 새 구역 · 레벨 단계 묶음 (24시간 한정).
  static const String milestone = 'milestone_4900';

  /// 이달의 이벤트 패스 (D-112, 그달 이벤트에만).
  /// 상품 번호의 5900 은 처음 정한 값의 흔적이다. 지금 값은 4,900 (D-402).
  static const String eventPass = 'event_pass_5900';

  /// 정원 패스를 쓰는 동안의 이벤트 패스 값 (D-402). 주는 것은 [eventPass] 와 똑같다.
  static const String eventPassDuo = 'event_pass_2900';

  /// 이벤트 패스를 제값에 산 사람에게 한 번: 정원 패스 30일 (자동 결제 없음, D-402).
  static const String passMonth = 'garden_pass_30d_3900';
  static const Duration passMonthTime = Duration(days: 30);

  static bool isEventPass(String id) => id == eventPass || id == eventPassDuo;

  static const List<String> ids = [
    piggy,
    energy,
    milestone,
    eventPass,
    eventPassDuo,
    passMonth,
  ];
  static const Map<String, int> krw = {
    piggy: 5900,
    energy: 3900,
    milestone: 4900,
    eventPass: 4900,
    eventPassDuo: 2900,
    passMonth: 3900,
  };
}

/// 다이아 저금통 (D-110): 부탁을 끝낼 때마다 다이아가 쌓이고, 결제로 깨서 한 번에 받는다.
/// 같은 값(₩5,900) 다이아 팩 430개보다 가득 찼을 때 2배 넘게 (900).
class Piggy {
  static const int perOrder = 3;
  static const int cap = 900;

  /// 이만큼 모여야 깰 수 있다.
  static const int minBreak = 450;
}

/// 에너지 묶음 (D-110): 에너지가 떨어진 순간 하루 한 번.
class EnergyBundle {
  static const int energy = 300;
  static const int gems = 100;
  static const Duration boost = Duration(minutes: 60); // 에너지 절약 (보관)
}

/// 단계 묶음 (D-110): 새 구역에 들어설 때 · 레벨 10 · 20 · 30 · 40 · 50 에 24시간.
class MilestoneBundle {
  static const List<int> levels = [10, 20, 30, 40, 50];
  static const Duration window = Duration(hours: 24);
  static const int gems = 250;
  static const int energy = 200;

  /// 코인: 그때 시간당 수입의 이만큼 (진행도 비례).
  static const int coinHours = 8;
  static const Duration boost = Duration(minutes: 120); // 코인 2배 (보관)
}

class Starter {
  static const String productId = 'starter_2900';
  static const int krw = 2900;
  static const int gems = 100;
  static const int energy = 100;
  static const Duration pass = Duration(days: 7);

  /// 부스트 묶음 (보관 후 30분씩 꺼내 쓴다): 에너지 절약 4시간 · 행운 5시간 · 코인 2배 6시간 (D-350).
  static const Map<BoostKind, Duration> boosts = {
    BoostKind.energy: Duration(minutes: 240),
    BoostKind.lucky: Duration(minutes: 300),
    BoostKind.coins: Duration(minutes: 360),
  };

  /// 1.2.5 까지 산 묶음의 부스트: 환불 때 준 만큼만 거둔다.
  static const Map<BoostKind, Duration> boostsBefore = {
    BoostKind.energy: Duration(minutes: 120),
    BoostKind.lucky: Duration(minutes: 120),
    BoostKind.coins: Duration(minutes: 180),
  };

  /// 보관 부스트 한 번에 꺼내 쓰는 시간.
  static const Duration boostUse = Duration(minutes: 30);
  static const String effect = 'seasons';
  static const String outfitFriend = 'bori';
  static const String outfit = 'starlight';

  /// 처음 보여 준 뒤 7일 동안만 판다 (타이머가 끝나면 상점에서도 사라진다).
  static const Duration offerWindow = Duration(days: 7);
}

/// 계절 (D-103): 앱 버전에 실린 키(kSeasonKey)를 따른다. 기기 날짜로 바꾸지 않는다
/// (스토어 그래픽 · 홈 아이콘이 바뀌는 배포 시점과 정확히 맞추려고).
class Season {
  /// 미리보기 · 테스트용 덮어쓰기.
  static String? debug;
  static String get key => debug ?? kSeasonKey;

  /// 이 계절의 대표 달 (월별로 정해진 판매 기간 · 풍경 효과에 쓴다).
  static int get month => switch (key) {
    'spring' => 4,
    'summer' => 7,
    'winter' => 1,
    _ => 10,
  };
}

// ------------------------------------------------------------------ 졸업 정원 (D-265)

/// 졸업 정원: 첫 재단장 뒤 열리는 꾸미기 전용 정원. 한 번이라도 연 장식 · 랜드마크 · 기념품을
/// 마음대로 놓는다 (사용자 결정: 랜드마크 1개 + 장식 10개). 수입에는 영향 없음.
class FieldGarden {
  /// 정원 창 · 정원 씬이 쓰는 번호. 일반 구역 · 이벤트 정원(1000+n)과 겹치지 않는다.
  static const int view = 2000;
  static const int maxPieces = 10;

  /// 처음 놓는 자리들 (씬 0~1): 새 조각이 서로 겹치지 않게 차례로.
  static const List<(double, double)> spots = [
    (0.30, 0.70),
    (0.70, 0.70),
    (0.50, 0.86),
    (0.20, 0.86),
    (0.80, 0.86),
    (0.38, 0.56),
    (0.62, 0.56),
    (0.12, 0.66),
    (0.88, 0.66),
    (0.50, 0.70),
  ];

  /// 조각을 놓을 수 있는 땅 (씬 0~1).
  static const double minX = 0.08, maxX = 0.92, minY = 0.45, maxY = 0.93;

  /// 랜드마크 기본 자리.
  static const double landmarkX = 0.5, landmarkY = 0.62;

  /// 고를 수 있는 크기 (D-386). 랜드마크는 원래 커서 폭을 좁게.
  static const double minScale = 0.6, maxScale = 1.6;
  static const double lmMinScale = 0.7, lmMaxScale = 1.3;

  /// 정원 씬이 그리는 모양 (게임 상태가 바꿔 낀다: 놓은 조각 · 배경).
  static AreaDef Function() area = () =>
      const AreaDef('yard', '', 0xFFE9F2DA, 0xFFF4F8EA, []);
}
