import 'dart:async';
import 'dart:io' show Platform;
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../game/config.dart';
import '../game/event_pass.dart';
import '../game/game_state.dart';
import '../game/trips.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'prompt_service.dart';

/// 게임 밖 알림 (기기 안에서 예약, 서버 없음).
/// 앱을 내릴 때 예약하고, 다시 켜면 모두 지운다. 09~21시에만 울린다 (규칙은 [arrange]).
/// - 아침 알림 (매일 09시, 들어오지 않으면 사흘까지): 출석 선물 · 친구가 보고 싶대요 · 친구들이 기다려요
/// - 소식 알림 (그 시각에): 에너지 가득 · 수입 주머니 가득 · 친구 선물 · 안 읽은 편지
class NotifyService extends ChangeNotifier {
  NotifyService._();
  static final NotifyService instance = NotifyService._();

  static const _key = 'notify_on';
  static const _askedKey = 'notify_asked';

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;
  bool _on = true;
  bool get on => _on;

  /// 기기(안드로이드) 알림 허용 상태 (D-211). 앱 안 스위치는 둘 다 켜져야 '켜짐'으로 보인다.
  bool _osOn = true;
  bool get osOn => _osOn;
  bool get shownOn => _on && _osOn;
  AppLifecycleListener? _life;

  /// 기기 알림 허용을 다시 읽는다 (시작 · 설정에서 돌아올 때).
  Future<void> refreshOs() async {
    final v = await Prompts.notifyEnabled();
    if (v != _osOn) {
      _osOn = v;
      notifyListeners();
    }
  }

  static bool get _supported => !kIsWeb && Platform.isAndroid;

  Future<void> init() async {
    if (!_supported) return;
    try {
      tzdata.initializeTimeZones();
      final p = await SharedPreferences.getInstance();
      _on = p.getBool(_key) ?? true;
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_stat_notify'),
        ),
      );
      _ready = true;
      _life ??= AppLifecycleListener(onResume: refreshOs);
      await refreshOs();
    } catch (e) {
      debugPrint('notify init failed: $e');
    }
  }

  /// 안드로이드 13+ 알림 권한: 처음 한 번만 묻는다.
  Future<void> askOnce() async {
    if (!_ready) return;
    final p = await SharedPreferences.getInstance();
    if (p.getBool(_askedKey) ?? false) return;
    await p.setBool(_askedKey, true);
    try {
      await _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >()
          ?.requestNotificationsPermission();
    } catch (_) {}
  }

  /// 시스템 알림 허용 창 (알림 켜기 안내에서, D-171). 허용하면 true.
  Future<bool> requestPermission() async {
    if (!_ready) return false;
    (await SharedPreferences.getInstance()).setBool(_askedKey, true);
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestNotificationsPermission() ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// 설정 스위치 (D-211): 켤 때 기기 알림이 막혀 있으면 허용 창을, 그래도 막혔으면
  /// 앱 알림 설정 화면을 연다 (스위치 하나로 끝, 따로 '허용' 버튼 없음).
  Future<void> setOn(bool v) async {
    _on = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool(_key, v);
    if (!v) return cancel();
    if (!_supported) return;
    final st = await Prompts.notifyState();
    if (st == 'ask') await requestPermission();
    if (st == 'blocked') await Prompts.openNotifySettings();
    await refreshOs();
  }

  /// 정시 알림을 걸 수 있는지 (안드로이드 12+ '알람 및 리마인더' 허용, D-204).
  Future<bool> exactAllowed() async {
    if (!_ready) return true;
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.canScheduleExactNotifications() ??
          true;
    } catch (_) {
      return true;
    }
  }

  /// '알람 및 리마인더' 허용 화면을 연다 (설정의 '알림이 늦게 와요').
  Future<bool> requestExact() async {
    if (!_ready) return false;
    try {
      return await _plugin
              .resolvePlatformSpecificImplementation<
                AndroidFlutterLocalNotificationsPlugin
              >()
              ?.requestExactAlarmsPermission() ??
          false;
    } catch (_) {
      return false;
    }
  }

  /// 알림 본문 끝 줄에 수신거부 방법 (D-204).
  static String withOptOut(String body) => '$body\n${trPlain('notify.optOut')}';

  /// 펼치면 둘째 줄(수신거부)까지 보이게.
  static NotificationDetails detailsFor(String body) => NotificationDetails(
    android: AndroidNotificationDetails(
      'garden_alerts',
      'Garden',
      channelDescription: 'Energy, gifts and friends',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_notify',
      color: const Color(0xFF5FA05A),
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      ticker: 'Mint & Friends',
      styleInformation: BigTextStyleInformation(body),
    ),
  );

  /// 알림 채널: 화면 위로 잠깐 내려오는 중요도(높음). 채널 중요도는 만든 뒤 바꿀 수 없어
  /// 예전 'garden'(기본 중요도, 알림창에 조용히 쌓여 잘 안 보였음) 대신 새 채널을 쓴다 (1.0.9).
  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'garden_alerts',
      'Garden',
      channelDescription: 'Energy, gifts and friends',
      importance: Importance.high,
      priority: Priority.high,
      icon: 'ic_stat_notify',
      color: Color(0xFF5FA05A),
      // 잠금화면에도 내용까지 보이게 (기본은 '비공개'라 기기에 따라 아이콘만 남는다, D-069)
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      ticker: 'Mint & Friends',
    ),
  );

  /// 설정의 '알림 테스트': 지금 바로 하나 띄운다. 기기에서 알림이 막혀 있으면 false.
  Future<bool> sendTest(String title, String body, {String? lockBody}) async {
    if (!_ready) return false;
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      var on = await android?.areNotificationsEnabled() ?? true;
      if (!on) on = await android?.requestNotificationsPermission() ?? false;
      if (!on) return false;
      await _plugin.show(
        id: 99,
        title: title,
        body: body,
        notificationDetails: _details,
      );
      // 잠금화면 확인용: 10초 뒤 한 번 더 (그사이 화면을 끄면 잠금화면에서 보인다)
      Timer(const Duration(seconds: 10), () {
        _plugin
            .show(
              id: 98,
              title: title,
              body: lockBody ?? body,
              notificationDetails: _details,
            )
            .catchError((Object _) {});
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 예약 세대: 예약 도중 앱이 다시 켜져 cancel 되면 남은 예약을 버린다.
  int _gen = 0;

  Future<void> cancel() async {
    _gen++;
    await _cancelAll();
  }

  /// 아직 안 울린 예약만 지운다 (D-070). 예전에는 cancelAll 이라 이미 도착해 알림창에 있던 알림까지
  /// 앱을 열 때 지워 버려, 아이콘 배지만 보고 들어오면 알림창에는 아무것도 남지 않았다.
  Future<void> _cancelAll() async {
    if (!_ready) return;
    try {
      final pending = await _plugin.pendingNotificationRequests();
      for (final p in pending) {
        await _plugin.cancel(id: p.id);
      }
    } catch (_) {}
  }

  /// 예약 번호: 예약할 때마다 다른 번호대를 써서, 이미 떠 있는 알림과 겹쳐 지워지지 않게.
  Future<int> _nextBase() async {
    final p = await SharedPreferences.getInstance();
    final n = ((p.getInt('notify_base') ?? 0) + 1) % 40;
    await p.setInt('notify_base', n);
    return 1000 + n * 20;
  }

  /// 알림이 울리는 시간: 09시부터 21시 전까지.
  static const int dayStart = 9;
  static const int dayEnd = 21;

  /// 느슨한 예약일 때 소식 알림의 마지막 시각 (밀려도 밤 · 아침에 울리지 않게, D-211).
  static const int looseEnd = 18;

  /// 알림 사이 최소 간격 · 하루에 울리는 소식 알림(아침 알림 빼고) 최대 개수.
  static const minGap = Duration(minutes: 90);
  static const maxEventsPerDay = 3;

  /// 아침 알림을 며칠치 예약하는지 (하루 · 이틀 · 사흘 동안 안 들어오면).
  static const morningDays = 3;

  /// 첫 아침 알림 날: 오늘 09시가 3시간 넘게 남았으면 오늘(새벽에 잠깐 들어온 경우), 아니면 내일.
  static DateTime firstMorning(DateTime now) {
    final today = DateTime(now.year, now.month, now.day, dayStart);
    if (!now.add(const Duration(hours: 3)).isAfter(today)) return today;
    final d = now.add(const Duration(days: 1));
    return DateTime(d.year, d.month, d.day, dayStart);
  }

  static bool inDay(DateTime t) => t.hour >= dayStart && t.hour < dayEnd;

  /// 알림 시간 문구에 넣는 값 (설정 · 알림 안내 창): 문구가 실제 시간과 어긋나지 않게 여기서만 정한다.
  static Map<String, Object> get hoursArgs => {
    'start': dayStart,
    'end': dayEnd,
    'end12': dayEnd > 12 ? dayEnd - 12 : dayEnd,
  };

  /// 알림 일정 정하기 (순수 함수, 테스트용).
  /// - 아침 알림: 접속이 없으면 매일 09시(+0~14분)에 하나 (morning 의 순서대로 하루씩).
  /// - 소식 알림(에너지 · 수입 · 선물 · 편지): 그 시각이 09~21시일 때만. 밤에 생긴 것은 미루지 않고 버린다
  ///   (아침에 몰아서 울리지 않게, 다음 날은 아침 알림부터 다시).
  /// - 어떤 두 알림도 90분 안에 붙지 않고, 소식 알림은 하루 3개까지.
  static List<(DateTime, String, String)> arrange(
    DateTime now,
    List<(DateTime, String, String)> events,
    List<(String, String)> morning, [
    Random? rng,
    bool exact = true,
  ]) {
    final kept = <(DateTime, String, String)>[];
    final m0 = firstMorning(now);
    for (var i = 0; i < morning.length; i++) {
      final d = m0.add(Duration(days: i));
      final t = DateTime(
        d.year,
        d.month,
        d.day,
        dayStart,
        rng?.nextInt(15) ?? 0,
      );
      kept.add((t, morning[i].$1, morning[i].$2));
    }
    final perDay = <int, int>{};
    int day(DateTime t) => t.year * 10000 + t.month * 100 + t.day;
    final sorted = [...events]..sort((x, y) => x.$1.compareTo(y.$1));
    for (final e in sorted) {
      final t = e.$1;
      if (t.isBefore(now.add(const Duration(minutes: 5)))) continue;
      if (!inDay(t)) continue; // 밤 · 새벽 소식은 버린다
      // 느슨한 예약(정시 알림 허용 없음)은 절전 중에 몇 시간씩 밀려 다음 날 아침 8시대에 울렸다 (D-211).
      // 그런 기기에서는 소식 알림을 저녁 6시 전 것만 건다.
      if (!exact && t.hour >= looseEnd) continue;
      if ((perDay[day(t)] ?? 0) >= maxEventsPerDay) continue;
      if (kept.any((k) => k.$1.difference(t).abs() < minGap)) continue;
      kept.add(e);
      perDay[day(t)] = (perDay[day(t)] ?? 0) + 1;
    }
    kept.sort((x, y) => x.$1.compareTo(y.$1));
    return kept;
  }

  /// 여행 복귀 알림 (D-301). 먼저 돌아오는 여행부터 90분 안에 돌아오는 것끼리 묶어
  /// 마지막 친구가 돌아오는 때에 하나만 울린다 (알림 사이 최소 간격 때문에 따로 걸면 뒤엣것이 버려진다).
  static List<(DateTime, String, String)> tripEvents(List<Trip> trips) {
    final ts = [...trips]..sort((a, b) => a.end.compareTo(b.end));
    final out = <(DateTime, String, String)>[];
    var i = 0;
    while (i < ts.length) {
      final first = ts[i];
      var j = i + 1;
      while (j < ts.length && ts[j].end.difference(first.end) < minGap) {
        j++;
      }
      final group = ts.sublist(i, j);
      final last = group.last;
      final name = friendName(last.friend);
      out.add((
        last.end,
        group.length > 1
            ? trPlain('notify.tripMany.title', {'n': group.length})
            : trPlain('notify.trip.title', {'name': name}),
        trPlain('notify.trip.body', {
          'name': name,
          'place': areaName(Garden.byId(last.dest)),
        }),
      ));
      i = j;
    }
    return out;
  }

  /// 앱을 내릴 때: 지금 상태로 다음 알림들을 예약한다.
  Future<void> schedule(GameState g) async {
    if (!_ready) return;
    // 세대는 기다리기 전에 잡는다: 지우는 사이 앱이 다시 켜지면(cancel) 예약하지 않게
    final gen = ++_gen;
    await _cancelAll();
    if (gen != _gen || !_on) return;
    final now = DateTime.now();
    final rng = Random();
    final events = <(DateTime, String, String)>[];
    String friend() {
      final fs = g.friends.toList();
      return fs.isEmpty
          ? friendName('bori')
          : friendName(fs[rng.nextInt(fs.length)]);
    }

    // 1) 에너지 가득
    if (g.energy < g.energyCap) {
      final left =
          g.energyNextIn +
          Duration(
            seconds: ((g.energyCap - g.energy - 1) * g.energyRegenSeconds)
                .round(),
          );
      events.add((
        now.add(left),
        trPlain('notify.energy.title'),
        trPlain('notify.energy.body', {'n': g.energyCap}),
      ));
    }
    // 2) 정원 수입 주머니 가득 (오프라인 한도)
    if (g.baseIncomePerSec > 0) {
      events.add((
        now.add(g.offlineCap),
        trPlain('notify.offline.title'),
        trPlain('notify.offline.body'),
      ));
    }
    // 3) 친구 선물
    final gift = g.nextFriendGiftAt;
    if (gift != null && g.friendGiftWillArrive && gift.isAfter(now)) {
      events.add((
        gift,
        trPlain('notify.gift.title'),
        // 실제로 두고 갈 친구 이름 (D-262)
        trPlain('notify.gift.body', {'name': friendName(g.nextGiftFriend)}),
      ));
    }
    // 3-1) 친구 여행 복귀 (D-301): 90분 안에 돌아오는 여행은 한 알림으로 묶는다
    events.addAll(tripEvents(g.tripSlotsList.whereType<Trip>().toList()));
    // 4) 안 읽은 편지 (3시간 뒤): 친구 편지면 그 친구 이름으로, 여럿이면 개수로
    final unread = g.inbox.where((m) => !m.claimed).toList();
    if (unread.isNotEmpty) {
      final fromFriend = unread
          .where((m) => Friends.all.any((f) => f.id == m.from))
          .firstOrNull;
      final v = rng.nextInt(2);
      events.add((
        now.add(const Duration(hours: 3)),
        unread.length > 1
            ? trPlain('notify.mailMany.title', {'n': unread.length})
            : fromFriend != null
            ? trPlain('notify.mailFrom.title', {
                'name': friendName(fromFriend.from),
              })
            : trPlain('notify.mail.title'),
        trPlain('notify.mail.body.$v'),
      ));
    }
    // 5) 다음 달 이벤트 시작 (D-237): 그달 1일 11시 (아침 알림과 90분 넘게 떨어지게)
    final nm = DateTime(now.year, now.month + 1);
    final next = EventPass.at(nm.year, nm.month);
    if (next != null && EventPass.ready(next) && g.level >= 3 && g.seasonOpen) {
      events.add((
        DateTime(nm.year, nm.month, 1, 11),
        trPlain('notify.event.title', {
          'name': trPlain('event.name.${next.id}'),
        }),
        trPlain('notify.event.body', {'name': friendName(next.friend)}),
      ));
    }
    // 아침 알림: 첫날은 출석 선물(Lv3+) 또는 아침 인사, 이튿날은 친구가 보고 싶대요, 사흗날은 친구들이 기다려요
    final n1 = friend();
    // 첫날 · 둘째 날: 다음 날 환영 선물이 있으면 첫 아침 알림은 선물 안내 (D-314)
    final begin = g.beginnerGiftTomorrow;
    final morning = <(String, String)>[
      begin
          ? (trPlain('notify.beginner.title'), trPlain('notify.beginner.body'))
          : g.level >= 3
          ? (trPlain('notify.checkIn.title'), trPlain('notify.checkIn.body'))
          : (trPlain('notify.morning.title'), trPlain('notify.morning.body')),
      (
        trPlain('notify.miss.title', {'name': n1}),
        trPlain('notify.miss.body', {'name': n1}),
      ),
      (trPlain('notify.miss3.title'), trPlain('notify.miss3.body')),
    ].take(morningDays).toList();

    // 정시로 걸 수 있으면 정시 (느슨한 예약은 절전 기기에서 몇 시간씩 밀렸다, D-204)
    final exact = await exactAllowed();
    final kept = arrange(now, events, morning, rng, exact);
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final base = await _nextBase();
    if (gen != _gen) return;
    for (var i = 0; i < kept.length && i < 20; i++) {
      if (gen != _gen) return; // 그사이 앱이 다시 켜졌다
      final (t, title, body) = kept[i];
      try {
        await _plugin.zonedSchedule(
          id: base + i,
          scheduledDate: tz.TZDateTime.from(t.toUtc(), tz.UTC),
          notificationDetails: detailsFor(withOptOut(body)),
          androidScheduleMode: mode,
          title: title,
          body: withOptOut(body),
        );
      } catch (e) {
        debugPrint('notify schedule failed: $e');
      }
    }
  }

  /// 진단 (빌드 옵션 NOTIFY_PROBE, notify-probe.yml): 단계별 결과를 'NOTIFYPROBE' 로그로.
  Future<void> probe(GameState g) async {
    void log(String m) => debugPrint('NOTIFYPROBE $m');
    log('ready=$_ready on=$_on');
    final android = _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
    try {
      log('enabled=${await android?.areNotificationsEnabled()}');
      log('exactAllowed=${await android?.canScheduleExactNotifications()}');
    } catch (e) {
      log('status error $e');
    }
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        'garden',
        'Garden',
        channelDescription: 'Energy, gifts and friends',
        icon: 'ic_stat_notify',
      ),
    );
    try {
      await _plugin.show(
        id: 900,
        title: 'probe now',
        body: 'immediate',
        notificationDetails: details,
      );
      log('show ok');
    } catch (e) {
      log('show error $e');
    }
    try {
      await schedule(g);
      final pending = await _plugin.pendingNotificationRequests();
      log(
        'after schedule pending=${pending.length} ids=${pending.map((p) => p.id).toList()}',
      );
    } catch (e) {
      log('schedule error $e');
    }
    try {
      await _plugin.zonedSchedule(
        id: 901,
        scheduledDate: tz.TZDateTime.now(tz.UTC)
            .add(const Duration(seconds: 90)),
        notificationDetails: _details, // 실제 게임 알림과 같은 채널 · 설정
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        title: 'probe scheduled',
        body: '90s',
      );
      log('zonedSchedule ok');
    } catch (e) {
      log('zonedSchedule error $e');
    }
  }
}
