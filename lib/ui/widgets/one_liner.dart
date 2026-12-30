import 'dart:math';

import '../../game/config.dart';
import '../../i18n/l10n.dart';

/// 짧은 한마디 여럿 중 하나: 바로 앞에 한 말은 되풀이하지 않는다 (D-399 인사, D-401 손님 · 돌아온 창).
/// 창을 열 때 한 번 고른다 (다시 그릴 때마다 바뀌지 않게).
class OneLiner {
  OneLiner(this.key, this.count);

  /// 번역 키 앞부분: `key.0` … `key.(count-1)`.
  final String key;
  final int count;
  int _last = -1;

  int next([Random? r]) {
    var i = (r ?? Random()).nextInt(count - (_last < 0 ? 0 : 1));
    if (_last >= 0 && i >= _last) i++;
    return _last = i;
  }

  String say() => tr('$key.${next()}');

  static final offline = OneLiner('offline.hello', 10);

  /// 손님마다 자기 말투로 건네는 한마디 (D-455): 선물을 내밀 때 · 떠날 때.
  static final guestSay = {
    for (final f in Friends.guests) f.id: OneLiner('guest.say.${f.id}', 3),
  };
  static final guestBye = {
    for (final f in Friends.guests) f.id: OneLiner('guest.bye.${f.id}', 2),
  };
  static final back = OneLiner('back.say', 6);
}
