import 'event_garden.dart';

/// 정원 등불 (D-414): 정원 패스를 쓰는 동안 정원마다 어울리는 작은 등불이 켜진다. 능력치는 없다.
/// 그림 열두 개가 기본 정원 열둘, 이벤트 정원 열두 달과 하나씩 짝이다.
/// (처음에는 이달의 등불 하나를 모든 정원 가운데에 크게 세웠는데 정원 분위기를 해쳐서 바꿨다)
class PassLamp {
  static String art(int n) =>
      'assets/art/decor/pass_lamp_${'$n'.padLeft(2, '0')}.webp';

  /// 정원 → (등불 번호, 가로, 바닥 높이). 주인공은 장식이라 한가운데를 비우고 길가 · 물가 · 장식 옆에 둔다.
  /// 휴대폰 첫 화면에 보이게 가로 0.31 ~ 0.70 안에서, 화단 고리와 랜드마크를 피한 자리.
  static const Map<String, (int, double, double)> _spots = {
    'yard': (3, 0.70, 0.64), // 벚꽃: 분수 가는 길가
    'pond': (4, 0.70, 0.94), // 연잎: 텐트 옆 물가
    'greenhouse': (5, 0.57, 0.81), // 새싹 종: 밭 사이 길가
    'starry_hill': (8, 0.68, 0.74), // 별똥별: 천문대 옆
    'seaside': (7, 0.655, 0.69), // 소라: 나무길 옆 모래밭
    'snow_village': (12, 0.61, 0.73), // 눈꽃: 성 옆 눈길
    'orchard': (10, 0.70, 0.82), // 사과: 과수원 길가
    'mushroom_forest': (11, 0.64, 0.92), // 버섯: 버섯 고리 옆
    'cloud_garden': (6, 0.33, 0.755), // 무지개: 열기구 아래
    'bamboo_garden': (9, 0.325, 0.74), // 청사초롱: 탑 앞 풀밭
    'candy_village': (2, 0.315, 0.72), // 코코아: 과자 집 옆
    'hot_spring': (1, 0.325, 0.73), // 유자: 여관 앞마당
  };

  /// [area] 정원의 등불. 이벤트 정원은 그달의 등불을 앞쪽 장식 사이에.
  static (int, double, double) of(String area) =>
      _spots[area] ??
      (
        EventGardens.all.indexWhere((e) => e.id == area).clamp(0, 11) + 1,
        0.615,
        0.97,
      );
}
