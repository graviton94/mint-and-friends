import 'dart:async';
import 'dart:io';

/// 믿을 수 있는 시각 (D-262: 휴대폰 시계 조작 막기).
///
/// - 인터넷이 되면 서버 시각(HTTP Date 머리글)을 기준점으로 잡고, 그 뒤는 앱이 켜진 동안의
///   실제 흐른 시간(Stopwatch, 기기 시계를 바꿔도 영향 없음)으로 센다.
/// - 기기 시계가 기준보다 [slack] 넘게 앞서거나 뒤처지면 기기 시계 대신 기준 시각을 쓴다.
///   시계를 앞으로 돌려 방치 수익 · 하루 보상을 당겨 받거나, 뒤로 돌려 부스트 · 패스 시간을
///   멈추던 것을 막는다.
/// - 인터넷이 없으면 기기 시계 (게임 쪽 규칙: 뒤로 가지 않음 · 하루 초기화는 날짜가 되돌아가지 않음).
class TimeGuard {
  TimeGuard._();

  static final Stopwatch _sw = Stopwatch()..start();
  static int? _anchorMs;
  static int _anchorSw = 0;

  /// 기기 시계를 그대로 믿는 오차 (시계가 조금 틀린 폰까지 막지 않게).
  static const Duration slack = Duration(minutes: 10);

  /// 이번 실행에서 서버 시각을 받았다.
  static bool get trusted => _anchorMs != null;

  /// 기기 시계가 서버 시각과 [slack] 넘게 달랐다 (지표 · 문의 대응용).
  static bool skewed = false;

  /// 기준점에서 지금까지 흐른 실제 시간으로 센 시각 (기준이 없으면 null).
  static DateTime? get trustedNow {
    final a = _anchorMs;
    if (a == null) return null;
    return DateTime.fromMillisecondsSinceEpoch(
      a + _sw.elapsedMilliseconds - _anchorSw,
    );
  }

  /// 게임이 쓰는 시각.
  static DateTime now() {
    final dev = DateTime.now();
    final t = trustedNow;
    if (t == null) return dev;
    final diff = dev.difference(t).abs();
    if (diff <= slack) return dev;
    skewed = true;
    return t;
  }

  /// 서버 시각을 받아 기준점으로 (앱 시작 · 돌아올 때). 실패하면 그대로.
  static Future<bool> sync() async {
    final c = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final sent = _sw.elapsedMilliseconds;
      final req = await c
          .headUrl(Uri.parse('https://www.google.com/generate_204'))
          .timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      final d = res.headers.value(HttpHeaders.dateHeader);
      if (d == null) return false;
      final server = HttpDate.parse(d);
      final got = _sw.elapsedMilliseconds;
      // 오간 시간의 가운데를 서버가 답한 때로 본다 (Date 는 초 단위라 오차 ±1초 정도)
      anchor(server, at: sent + (got - sent) ~/ 2);
      return true;
    } catch (_) {
      return false;
    } finally {
      c.close(force: true);
    }
  }

  /// 테스트 · 다른 출처(서버 저장 시각)용.
  static void anchor(DateTime server, {int? at}) {
    _anchorMs = server.millisecondsSinceEpoch;
    _anchorSw = at ?? _sw.elapsedMilliseconds;
  }

  /// 앱이 뒤로 갔다: 쉬는 동안(기기 절전) Stopwatch 가 멈출 수 있어 기준을 버린다.
  static void forget() => _anchorMs = null;

  static void resetForTest() {
    _anchorMs = null;
    skewed = false;
  }
}
