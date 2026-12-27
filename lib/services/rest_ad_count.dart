import 'package:shared_preferences/shared_preferences.dart';

import '../game/config.dart';

/// 전면 광고를 하루 몇 번, 마지막으로 언제 띄웠는지 (D-416, D-420). 기기에만 적는다.
class RestAdCount {
  static const String _key = 'rest_ads';
  static const String _atKey = 'rest_ad_at';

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

  /// 마지막 광고(보상형 포함)에서 충분히 지났는지. 앱을 껐다 켜도 이어서 센다 (D-420).
  /// 시계를 뒤로 돌려 마지막 때가 한참 앞날이 되었으면 막지 않는다 (하루 횟수는 그대로 센다).
  static Future<bool> rested(DateTime now) async {
    final at = (await SharedPreferences.getInstance()).getInt(_atKey);
    return at == null ||
        now.difference(DateTime.fromMillisecondsSinceEpoch(at)).abs() >=
            GameConfig.interstitialGap;
  }

  /// 광고를 봤다: 다음 전면 광고는 여기서부터 센다.
  static Future<void> seen(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_atKey, now.millisecondsSinceEpoch);
  }

  static Future<void> add(DateTime now) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_atKey, now.millisecondsSinceEpoch);
    await p.setString(_key, '${_day(now)}:${_of(p, now) + 1}');
  }
}
