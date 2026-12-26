// 정원 시간대 · 날씨 (D-274): 이스터에그. 화면에는 숫자로 안 보여 주고, 로딩 팁의 '소문'으로만 흘린다.
// - 시간대는 기기 시계: 낮 7~17시 · 저녁 17~20시 · 밤 20~7시
// - 비 · 눈은 날짜로 정해져 모든 사람이 같은 시간에 본다: 사흘에 하루쯤, 낮 · 저녁 중 2~3시간 한두 번
// - 그 정원이 겨울로 보이면 눈, 아니면 비 (눈 · 비가 같이 오지 않는다)
// - 수입: 그때 어울리는 아이템 종류의 방치 수익 +2%, 대표 정원까지 어울리면 +3% 더 (최대 5%)
import 'config.dart';

enum DayPart { day, evening, night }

enum Sky { day, evening, night, rain, snow }

class SkyClock {
  static DayPart partOf(DateTime t) {
    final h = t.hour;
    if (h >= 7 && h < 17) return DayPart.day;
    if (h >= 17 && h < 20) return DayPart.evening;
    return DayPart.night;
  }

  /// 날짜만으로 정하는 작은 난수 (플랫폼 · 버전과 무관하게 같은 값).
  static int _hash(int x) {
    var h = x * 0x9E3779B1 & 0xFFFFFFFF;
    h ^= h >> 15;
    h = h * 0x85EBCA77 & 0xFFFFFFFF;
    h ^= h >> 13;
    h = h * 0xC2B2AE3D & 0xFFFFFFFF;
    h ^= h >> 16;
    return h;
  }

  /// 그날 비 · 눈이 오는 시간 (분, [시작, 끝)). 없으면 빈 목록.
  static List<(int, int)> wetWindows(DateTime day) {
    final seed = day.year * 10000 + day.month * 100 + day.day;
    int roll(int k, int n) => _hash(seed * 31 + k) % n;
    if (roll(0, 100) >= 35) return const [];
    final count = roll(1, 100) < 70 ? 1 : 2;
    final out = <(int, int)>[];
    for (var i = 0; i < count; i++) {
      final start = 8 * 60 + roll(10 + i, 10 * 60); // 8시 ~ 18시 사이에 시작
      final len = 120 + roll(20 + i, 61); // 2~3시간
      final end = (start + len).clamp(0, 20 * 60); // 저녁(20시)까지만
      if (out.any((w) => start < w.$2 + 30 && end > w.$1 - 30)) continue;
      out.add((start, end));
    }
    return out;
  }

  static bool wetAt(DateTime t) {
    final m = t.hour * 60 + t.minute;
    return wetWindows(t).any((w) => m >= w.$1 && m < w.$2);
  }

  /// 그림부터 눈 덮인 정원.
  static const snowyAreas = {
    'snow_village',
    'ev_onsen',
    'ev_cocoa',
    'ev_snowfest',
  };

  /// 바닷가: 겨울에도 눈 대신 비 (모래사장에 눈은 어색하다).
  static const rainyAreas = {'seaside', 'ev_beach'};

  /// 그림부터 밤인 정원: 시간대 색은 입히지 않는다.
  static const nightAreas = {
    'starry_hill',
    'ev_meteor',
    'ev_moon',
    'ev_snowfest',
  };

  /// 정원이 겨울로 보이는지: 눈 덮인 그림 · 겨울 세트 풍경 · (풍경이 없으면) 지금 계절.
  /// [landscape] 는 그 정원에 켜진 계절 세트 (Garden.seasonIndexOf 기준 0봄 1여름 2가을 3겨울).
  static bool winterLook(String areaId, int? landscape) {
    if (snowyAreas.contains(areaId)) return true;
    if (rainyAreas.contains(areaId)) return false;
    if (landscape != null) return landscape == 3;
    return Season.key == 'winter';
  }

  static Sky skyOf(DateTime t, String areaId, int? landscape) {
    if (wetAt(t)) return winterLook(areaId, landscape) ? Sky.snow : Sky.rain;
    return switch (partOf(t)) {
      DayPart.day => Sky.day,
      DayPart.evening => Sky.evening,
      DayPart.night => Sky.night,
    };
  }

  /// 대표 정원과 어울리는 때: 그때 그 정원의 아이템이 +3% 더.
  static const Map<String, Sky> homeMatch = {
    'starry_hill': Sky.night,
    'pond': Sky.rain,
    'snow_village': Sky.snow,
    'greenhouse': Sky.day,
    'seaside': Sky.evening,
  };

  static const double base = 0.02;
  static const double homeExtra = 0.03;
  static const double cap = 0.05;

  /// 아이템 종류별 방치 수익 보너스 (0 ~ 0.05).
  static Map<Chain, double> bonus(
    DateTime t,
    String homeAreaId,
    int? homeLandscape,
  ) {
    final out = <Chain, double>{};
    void add(Chain c, Sky when) {
      var v = base;
      if (homeMatch[homeAreaId] == when) v += homeExtra;
      out[c] = ((out[c] ?? 0) + v).clamp(0.0, cap);
    }

    switch (partOf(t)) {
      case DayPart.day:
        add(Chain.fruit, Sky.day);
      case DayPart.evening:
        add(Chain.snack, Sky.evening);
      case DayPart.night:
        add(Chain.stardust, Sky.night);
    }
    if (wetAt(t)) {
      if (winterLook(homeAreaId, homeLandscape)) {
        add(Chain.tea, Sky.snow);
      } else {
        add(Chain.flower, Sky.rain);
      }
    }
    return out;
  }
}
