/// 이달의 등불 (D-414): 정원 패스를 쓰는 동안 정원 앞자락에 달마다 다른 등불이 켜진다. 능력치는 없다.
class PassLamp {
  static String art(int month) =>
      'assets/art/decor/pass_lamp_${'$month'.padLeft(2, '0')}.webp';

  /// 정원마다 장식 · 길을 가리지 않는 자리 (가로, 바닥 높이).
  static const Map<String, (double, double)> _spots = {
    'yard': (0.50, 0.96),
    'pond': (0.42, 0.97),
    'greenhouse': (0.51, 0.96),
    'starry_hill': (0.58, 0.96),
    'seaside': (0.48, 0.96),
    'snow_village': (0.43, 0.97),
    'orchard': (0.47, 0.97),
    'mushroom_forest': (0.31, 0.97),
    'cloud_garden': (0.50, 0.97),
    'bamboo_garden': (0.53, 0.97),
    'candy_village': (0.51, 0.97),
    'hot_spring': (0.52, 0.97),
  };

  /// 표에 없으면 이벤트 정원.
  static (double, double) spot(String area) => _spots[area] ?? (0.61, 0.97);
}
