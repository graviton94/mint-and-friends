import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 알림 켜기 안내 · 리뷰 요청 (D-171).
///
/// 알림 켜기 안내: 기기 알림이 꺼진 사람에게만, 좋은 순간(친구 선물 · 에너지 바닥)에
/// 2주에 한 번, 모두 4번까지. 안드로이드는 시스템 허용 창을 두 번 거절하면 다시 띄우지 못하므로
/// 그때는 앱 알림 설정 화면을 연다. 안내를 본 뒤 알림이 켜지면 계정당 한 번 다이아 선물.
///
/// 리뷰 요청: 구글 인앱 리뷰 창 (모양은 구글 것, 띄워도 구글이 안 보여 줄 수 있음).
/// 좋은 순간(구역 완성 · 10레벨마다) 직후에만, 30일에 한 번, 모두 6번까지.
/// 정책상 미리 묻거나(재밌나요?) 답에 따라 거르거나 보상을 주지 않는다.
class Prompts {
  static const notifyGap = Duration(days: 14);
  static const notifyMax = 4;
  static const notifyGems = 20;
  static const reviewGap = Duration(days: 30);
  static const reviewMax = 6;

  /// 리뷰는 하루라도 놀아 본 사람에게 (D-221: 3일 → 1일. 리뷰 0건, 대부분 첫날 두 번째 구역까지 간다).
  static const reviewMinDays = 1;

  /// 결제 직후 · 오류가 난 판에는 리뷰를 묻지 않는다.
  static const reviewQuietAfterPurchase = Duration(hours: 1);

  static const _nCount = 'nask_n', _nAt = 'nask_at';
  static const _rCount = 'rask_n', _rAt = 'rask_at';

  static const _ch = MethodChannel('mint/prompt');
  static bool get supported => !kIsWeb && Platform.isAndroid;

  /// 이번 실행에서 마지막으로 결제한 때 / 오류가 났는지.
  static DateTime? lastPurchase;
  static bool hadError = false;

  /// 에너지 창에 결제 묶음을 함께 보여 주는 횟수: 하루 [energyOfferMax]번 (D-325).
  static const energyOfferMax = 2;
  static const _eoKey = 'energy_offer_seen';

  /// 오늘 아직 보여 줘도 되면 한 번 쓰고 true.
  static Future<bool> takeEnergyOffer(String day) async {
    final p = await SharedPreferences.getInstance();
    final v = (p.getString(_eoKey) ?? '').split('|');
    final n = v.length == 2 && v[0] == day ? int.tryParse(v[1]) ?? 0 : 0;
    if (n >= energyOfferMax) return false;
    await p.setString(_eoKey, '$day|${n + 1}');
    return true;
  }

  // ── 규칙 (순수 함수, 테스트용) ──

  static bool canAskNotify({
    required bool enabled,
    required int count,
    DateTime? last,
    required DateTime now,
  }) =>
      !enabled &&
      count < notifyMax &&
      (last == null || now.difference(last) >= notifyGap);

  static bool canAskReview({
    required int count,
    DateTime? last,
    required DateTime now,
    required int daysPlayed,
    DateTime? lastPurchase,
    bool hadError = false,
  }) =>
      count < reviewMax &&
      daysPlayed >= reviewMinDays &&
      !hadError &&
      (lastPurchase == null ||
          now.difference(lastPurchase) >= reviewQuietAfterPurchase) &&
      (last == null || now.difference(last) >= reviewGap);

  /// 리뷰를 물어볼 좋은 순간인 레벨.
  /// Lv10 은 바구니 · 강화 안내가 겹쳐 창이 너무 많아 (D-211) 12, 22, 32 … 로 옮겼다.
  static bool reviewLevel(int level) => level >= 12 && level % 10 == 2;

  // ── 기기 상태 ──

  /// 알림 상태: 'on' (켜짐) · 'ask' (시스템 허용 창을 띄울 수 있음) · 'blocked' (설정에서만 켤 수 있음).
  /// 안드로이드가 아니거나 알 수 없으면 'on' (묻지 않는다).
  static Future<String> notifyState() async {
    if (!supported) return 'on';
    try {
      final m = (await _ch.invokeMapMethod<String, Object?>('notifyState'))!;
      final enabled = m['enabled'] == true;
      final granted = m['granted'] == true;
      if (enabled && granted) return 'on';
      if (granted || m['runtime'] != true) return 'blocked';
      // 한 번 거절하면 '이유 설명' 이 참, 두 번 거절하면(또는 처음) 거짓.
      // 처음 묻는 창은 게임 시작 때 이미 띄웠으니 거짓이면 막힌 것으로 본다.
      if (m['rationale'] == true) return 'ask';
      final asked = (await SharedPreferences.getInstance()).getBool(
        'notify_asked',
      );
      return (asked ?? false) ? 'blocked' : 'ask';
    } catch (e) {
      debugPrint('notifyState failed: $e');
      return 'on';
    }
  }

  static Future<bool> notifyEnabled() async => await notifyState() == 'on';

  /// 앱 알림 설정 화면 열기.
  static Future<void> openNotifySettings() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod<void>('notifySettings');
    } catch (_) {}
  }

  /// 구글 인앱 리뷰 창 요청 (구글이 안 띄울 수도 있다).
  static Future<void> launchReview() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod<bool>('review');
    } catch (_) {}
  }

  /// 플레이 스토어 페이지 (설정의 '리뷰 쓰기').
  static Future<void> openStore() async {
    if (!supported) return;
    try {
      await _ch.invokeMethod<void>('store');
    } catch (_) {}
  }

  // ── 기록 ──

  static Future<bool> shouldAskNotify() async {
    if (!supported) return false;
    final p = await SharedPreferences.getInstance();
    final at = p.getInt(_nAt);
    if (!canAskNotify(
      enabled: false,
      count: p.getInt(_nCount) ?? 0,
      last: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
      now: DateTime.now(),
    )) {
      return false;
    }
    return !await notifyEnabled();
  }

  static Future<void> markNotifyAsked() async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_nCount, (p.getInt(_nCount) ?? 0) + 1);
    await p.setInt(_nAt, DateTime.now().millisecondsSinceEpoch);
  }

  /// 안내를 한 번이라도 봤는지 (보상 조건).
  static Future<bool> notifyAskedEver() async =>
      ((await SharedPreferences.getInstance()).getInt(_nCount) ?? 0) > 0;

  /// 조건이 맞으면 리뷰 창을 요청하고 기록한다.
  static Future<bool> maybeReview({required int daysPlayed}) async {
    if (!supported) return false;
    final p = await SharedPreferences.getInstance();
    final at = p.getInt(_rAt);
    final now = DateTime.now();
    if (!canAskReview(
      count: p.getInt(_rCount) ?? 0,
      last: at == null ? null : DateTime.fromMillisecondsSinceEpoch(at),
      now: now,
      daysPlayed: daysPlayed,
      lastPurchase: lastPurchase,
      hadError: hadError,
    )) {
      return false;
    }
    await p.setInt(_rCount, (p.getInt(_rCount) ?? 0) + 1);
    await p.setInt(_rAt, now.millisecondsSinceEpoch);
    await launchReview();
    return true;
  }
}
