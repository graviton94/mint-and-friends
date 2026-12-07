import 'dart:io' show Platform;
import 'dart:ui' show DartPluginRegistrant;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';

import '../i18n/l10n.dart';
import 'app_config.dart';
import 'notify_service.dart';

/// 친구 선물 알림 (D-166): 서버 푸시 없이, 앱이 꺼져 있을 때 30분쯤마다 기기가 쪽지함(inbox)을 살펴
/// 새 친구 선물이 있으면 '○○ 님이 선물을 보냈어요' 를 띄운다.
/// - 다른 알림처럼 09~21시에만. 밤에 온 선물은 아침 첫 확인 때 알린다 (쪽지함에 그대로 남아 있으니).
/// - 앱이 켜져 있는 동안은 울리지 않는다 (앱이 바로 쪽지로 옮긴다).
/// - 한 선물은 한 번만 (알린 번호를 기억).
/// - 글은 앱을 내릴 때 그 언어로 만들어 저장해 두고 쓴다 (배경에서는 번역 파일을 읽지 않는다).
/// - 서버 비용 (D-172): 평소에는 표지 문서(inbox/{uid}, 마지막 선물 시각) 하나만 읽고,
///   바뀌었을 때만 선물 목록을 읽는다. 친구가 없으면 걸지 않고, 7일 넘게 앱을 안 열면 멈춘다.
class GiftWatch {
  static const task = 'friendGiftCheck';
  static const _fgKey = 'gift_watch_fg';
  static const _seenKey = 'gift_watch_seen';
  static const _fgAtKey = 'gift_watch_fg_at';
  static const _lastKey = 'gift_watch_last';

  /// 이만큼 앱을 안 열면 확인을 멈춘다 (다시 열면 다시 건다).
  static const idleStop = Duration(days: 7);
  static const _titleKey = 'gift_watch_title';
  static const _titleManyKey = 'gift_watch_title_many';
  static const _bodyKey = 'gift_watch_body';
  static const _onKey = 'notify_on'; // NotifyService 와 같은 켜기 · 끄기
  static const _name = '\u0001';
  static const _count = '\u0002';

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  /// 로그인한 채로 앱을 내릴 때: 글을 저장하고 주기 확인을 건다 (이미 걸려 있으면 그대로).
  /// 친구가 없거나 알림을 껐으면 걸지 않고, 걸려 있던 것도 멈춘다.
  static Future<void> arm({
    required bool hasFriends,
    bool notifyOn = true,
  }) async {
    if (!_supported) return;
    if (!hasFriends || !notifyOn) return stop();
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_fgKey, false);
      await p.setString(
        _titleKey,
        trPlain('notify.friendGift.title', {'name': _name}),
      );
      await p.setString(
        _titleManyKey,
        trPlain('notify.friendGift.many', {'n': _count}),
      );
      await p.setString(_bodyKey, trPlain('notify.friendGift.body'));
      await Workmanager().initialize(giftWatchDispatcher);
      await Workmanager().registerPeriodicTask(
        task,
        task,
        frequency: const Duration(minutes: 30),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (e) {
      debugPrint('gift watch arm failed: $e');
    }
  }

  /// 앱이 앞에 있을 때: 확인해도 울리지 않게. 마지막으로 연 때를 기억한다.
  static Future<void> foreground() async {
    if (!_supported) return;
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_fgKey, true);
      await p.setInt(_fgAtKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}
  }

  /// 주기 확인 멈추기 (친구 없음 · 알림 끔 · 로그아웃 · 오래 안 엶).
  static Future<void> stop() async {
    if (!_supported) return;
    try {
      await Workmanager().cancelByUniqueName(task);
    } catch (e) {
      debugPrint('gift watch stop failed: $e');
    }
  }

  /// 오래 안 열었는지 (순수 함수, 테스트용).
  static bool idle(DateTime now, int? lastForegroundMs) =>
      lastForegroundMs != null &&
      now.difference(DateTime.fromMillisecondsSinceEpoch(lastForegroundMs)) >
          idleStop;

  /// 표지가 바뀌었는지 (순수 함수): 새 선물 시각이 기억한 것보다 뒤일 때만 목록을 읽는다.
  static bool changed(int? lastGiftMs, int? seenMs) =>
      lastGiftMs != null && (seenMs == null || lastGiftMs > seenMs);

  /// 새로 알릴 선물 고르기 (순수 함수, 테스트용): 알린 적 없는 친구 선물만.
  static List<(String, String)> fresh(
    List<(String id, String kind, String from)> items,
    Set<String> seen,
  ) => [
    for (final it in items)
      if (it.$2 == 'gift' && !seen.contains(it.$1)) (it.$1, it.$3),
  ];

  /// 알림 제목: 한 명이면 이름, 여럿이면 몇 명.
  static String title(List<String> names, String one, String many) {
    final u = names.toSet();
    if (u.length == 1) {
      final n = u.first.trim();
      if (n.isNotEmpty) return one.replaceAll(_name, n);
    }
    return many.replaceAll(_count, '${u.length}');
  }

  static bool inDay(DateTime t) => NotifyService.inDay(t); // 다른 알림과 같은 시간

  /// 배경에서 한 번 확인.
  static Future<void> check() async {
    final p = await SharedPreferences.getInstance();
    await p.reload();
    if (!(p.getBool(_onKey) ?? true)) return;
    if (p.getBool(_fgKey) ?? false) return;
    final now = DateTime.now();
    if (idle(now, p.getInt(_fgAtKey))) {
      await Workmanager().cancelByUniqueName(task);
      return;
    }
    if (!inDay(now)) return;
    final one = p.getString(_titleKey), many = p.getString(_titleManyKey);
    if (one == null || many == null) return;
    try {
      await Firebase.initializeApp(options: AppConfig.firebaseOptions);
    } on FirebaseException catch (e) {
      if (e.code != 'duplicate-app') rethrow;
      await Firebase.initializeApp();
    }
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final box = FirebaseFirestore.instance.collection('inbox').doc(uid);
    // 표지 문서 하나만 먼저 (선물이 없으면 여기서 끝, 읽기 1번)
    final mark = await box.get();
    final at = mark.data()?['last'];
    final lastMs = at is Timestamp ? at.millisecondsSinceEpoch : null;
    if (!changed(lastMs, p.getInt(_lastKey))) return;
    await p.setInt(_lastKey, lastMs!);
    final q = await box.collection('items').limit(20).get();
    final seen = (p.getStringList(_seenKey) ?? const <String>[]).toSet();
    final items = [
      for (final d in q.docs)
        (d.id, '${d.data()['kind'] ?? ''}', '${d.data()['fromName'] ?? ''}'),
    ];
    final got = fresh(items, seen);
    if (got.isEmpty) return;
    final plugin = FlutterLocalNotificationsPlugin();
    await plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_stat_notify'),
      ),
    );
    await plugin.show(
      id: 1900,
      title: title([for (final g in got) g.$2], one, many),
      body: p.getString(_bodyKey) ?? '',
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'garden_alerts',
          'Garden',
          channelDescription: 'Energy, gifts and friends',
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_notify',
          color: Color(0xFF5FA05A),
          visibility: NotificationVisibility.public,
          ticker: 'Mint & Friends',
        ),
      ),
    );
    // 쪽지함에 있는 것만 남긴다 (앱이 받아 가면 서버에서 지워지니 목록이 계속 커지지 않게)
    final ids = {for (final it in items) it.$1};
    await p.setStringList(_seenKey, [
      ...seen.where(ids.contains),
      for (final g in got) g.$1,
    ]);
  }
}

@pragma('vm:entry-point')
void giftWatchDispatcher() {
  Workmanager().executeTask((task, _) async {
    DartPluginRegistrant.ensureInitialized();
    try {
      await GiftWatch.check();
    } catch (e) {
      debugPrint('gift watch failed: $e');
    }
    return true; // 실패해도 다시 시도하지 않는다 (30분 뒤 다음 확인)
  });
}
