// 1년의 끝까지 (D-433 ~ D-438): 정원 여는 날 · 정원 배경 효과 · 모두의 꽃.
import 'config.dart';
import 'photo_cards.dart';
import 'tuning.dart';

/// 이야기 정원이 열리는 날 (D-433). 달력 날짜와 시작한 날부터의 날 수를 둘 다 지나야 한다.
/// 여는 일 자체는 원격(area_(구역)_open)이 한다. 여기 날짜는 '며칠 뒤'를 보여 주는 데 쓴다.
class AreaCalendar {
  /// 시작한 지 이만큼 지나야 (정원 id → 날 수). 언제 들어온 사람이든 같은 1년을 보낸다.
  static const Map<String, int> needDays = {
    'mushroom_forest': 30,
    'cloud_garden': 75,
    'bamboo_garden': 140,
    'candy_village': 205,
    'hot_spring': 260,
  };

  /// 재단장 창에는 이 날 수 안에 열릴 때만 알린다.
  static const int soonDays = 7;

  static DateTime? dayOf(String id) {
    final v = Tuning.areaDays[id] ?? 0;
    return v < 20200101
        ? null
        : DateTime.utc(v ~/ 10000, v ~/ 100 % 100, v % 100);
  }
}

/// 정원 배경 효과 (D-435): 정원마다 하나씩 별로 산다. 재단장해도 남는다.
class StageFx {
  /// 값 = 그 정원을 처음 꾸밀 때 드는 별 × 이 몫.
  static const double share = 0.5;
  static int price(int area) => (Garden.areaStars(area) * share).round();
}

/// 모두의 꽃 (D-436): 마지막 정원을 다 꾸미면 열린다. 별로 열두 번 물을 주면 활짝 핀다.
class Bloom {
  static const int waters = 12;
  static int get price => Tuning.bloomStars;

  /// 이 번째 물에 [goldCard].
  static const int cardAt = 6;
  static const PhotoCard goldCard = PhotoCard(
    'bori',
    '',
    'yard',
    CardGrade.gold,
    CardEffect.orderStars,
  );

  /// 엔딩을 본 사람만 받는 카드 (엔딩 그림).
  static const String endBg = 'ending';
  static const PhotoCard endCard = PhotoCard(
    'bori',
    '',
    endBg,
    CardGrade.rainbow,
    CardEffect.coins,
  );

  /// n번째 물을 들고 오는 친구와, 처음 만난 날의 그림 (정원 순서대로).
  static const List<(String friend, String art)> guests = [
    ('bori', 'meet_1'),
    ('kwak', 'meet_2'),
    ('mochi', 'meet_3'),
    ('danpung', 'meet_4'),
    ('bogeul', 'meet_5'),
    ('pposong', 'meet_6'),
    ('monggeul', 'reunion_7'),
    ('bangul', 'meet_8'),
    ('porong', 'meet_9'),
    ('danbi', 'meet_10'),
    ('malang', 'meet_11'),
    ('dalong', 'meet_12'),
  ];
}
