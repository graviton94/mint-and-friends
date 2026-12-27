import 'package:shared_preferences/shared_preferences.dart';

import '../game/config.dart';

/// 전면 광고를 하루 몇 번 띄웠는지 (D-416). 기기에만 적는다.
class RestAdCount {
  static const String _key = 'rest_ads';

  static String _day(DateTime t) => '${t.year}-${t.month}-${t.day}';

  static int _of(SharedPreferences p, DateTime now) {
    final v = p.getString(_key)?.split(':');
    return v != null && v.length == 2 && v.first == _day(now)
        ? int.tryParse(v.last) ?? 0
        : 0;
  }

  /// 오늘 더 띄워도 되는지.
  static Future<bool> left(DateTime now) async =>
      _of(await SharedPreferences.getInstance(), now) <
      GameConfig.interstitialPerDay;

  static Future<void> add(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_key, '${_day(now)}:${_of(p, now) + 1}');
  }
}
