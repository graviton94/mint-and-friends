import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../game/config.dart';
import '../game/game_state.dart';
import 'crash_service.dart';
import 'paid_journal.dart';

/// 저장 데이터 요약 (충돌 시 사용자에게 보여줌).
class SaveSummary {
  final int level;
  final int area;
  final double progress;
  final DateTime? savedAt;

  /// 결제 · 다이아 (막 시작했어도 결제했으면 덮어쓰면 안 된다, D-140).
  final int purchases;
  final int gems;

  /// 재단장한 횟수 (고르는 창에 보인다).
  final int renews;
  const SaveSummary(
    this.level,
    this.area,
    this.progress,
    this.savedAt, {
    this.purchases = 0,
    this.gems = 0,
    this.renews = 0,
  });

  static SaveSummary of(Map<String, dynamic> j) {
    final level = (j['level'] as num?)?.toInt() ?? 1;
    final run = (j['area'] as num?)?.toInt() ?? 0;
    // 재단장하면 이번 회차 구역은 처음부터 (D-178): 보여 주는 구역은 닿은 가장 먼 곳
    final area = max(run, (j['areaBest'] as num?)?.toInt() ?? 0);
    final placed = (j['placed'] as List?)?.length ?? 0;
    final renews = (j['renew'] as num?)?.toInt() ?? 1;
    final saved = (j['savedAt'] as num?)?.toInt();
    return SaveSummary(
      level,
      area,
      GameState.progressOf(level, renews, run * 8 + placed, 0),
      saved == null ? null : DateTime.fromMillisecondsSinceEpoch(saved),
      purchases: (j['buys'] as num?)?.toInt() ?? 0,
      gems: (j['gems'] as num?)?.toInt() ?? 0,
      renews: max(0, renews - 1),
    );
  }

  /// 막 시작한 게임인지 (덮어써도 아깝지 않은지). 결제했으면 아님 (그때는 묻는다).
  bool get isFresh =>
      level <= 1 &&
      area == 0 &&
      progress < GameState.progressOf(1, 1, 1, 0) &&
      purchases == 0;
}

enum SyncDecision { uploadLocal, useCloud, ask }

/// 로그인 직후 기기 데이터와 클라우드 데이터 중 무엇을 쓸지 정한다 (순수 함수, 테스트 대상).
SyncDecision decideSync({
  required SaveSummary? local,
  required String? localOwner,
  required SaveSummary? cloud,
  required String uid,
}) {
  if (cloud == null) return SyncDecision.uploadLocal;
  if (local == null || local.isFresh) return SyncDecision.useCloud;
  if (localOwner == uid) {
    final l = local.savedAt, c = cloud.savedAt;
    if (l == null || c == null)
      return local.progress >= cloud.progress
          ? SyncDecision.uploadLocal
          : SyncDecision.useCloud;
    return l.isBefore(c) ? SyncDecision.useCloud : SyncDecision.uploadLocal;
  }
  // 다른 계정(또는 게스트)으로 쌓은 기기 데이터 + 클라우드에도 진행도 → 사용자에게 묻는다
  return SyncDecision.ask;
}

enum SyncStatus { local, syncing, synced, error }

/// 클라우드가 우리가 마지막으로 읽거나 쓴 뒤 다른 기기에서 바뀌었다 (D-140).
class ForeignWrite implements Exception {
  ForeignWrite(this.raw, this.stamp);
  final String? raw;
  final String? stamp;
}

/// 클라우드 읽기 (테스트에서 바꿔 끼운다).
typedef CloudFetch = Future<Map<String, dynamic>?> Function(String uid);

/// 클라우드 쓰기 (테스트에서 바꿔 끼운다).
typedef CloudWrite = Future<void> Function(
  String uid,
  String json,
  GameState game,
);

/// 클라우드 문서 하나 읽기 · 조건부 쓰기 (테스트에서 가짜로 바꿔 끼운다).
abstract class CloudStore {
  /// 문서 전체 (data · stamp …). 없으면 null.
  Future<Map<String, dynamic>?> read(String id);

  /// 지금 문서의 stamp 가 [expect] 와 같을 때만(문서가 없으면 그냥) 쓴다.
  /// 다르면 쓰지 않고 지금 문서를 [ForeignWrite] 로 돌려준다.
  Future<ForeignWrite?> write(
    String id,
    Map<String, dynamic> doc, {
    required String? expect,
  });
}

/// 실제 Firestore users/{uid}.
class FirestoreCloudStore implements CloudStore {
  DocumentReference<Map<String, dynamic>> _doc(String id) =>
      FirebaseFirestore.instance.collection('users').doc(id);

  @override
  Future<Map<String, dynamic>?> read(String id) async {
    // 연결이 막히면 Firestore 는 오래 기다린다: 제한 시간 뒤에는 실패로 보고 나중에 다시.
    // 서버에서만 읽는다 (오프라인 캐시는 이 기기가 예전에 올린 것이라 더 새 진행을 덮어쓸 수 있다)
    final snap = await _doc(id)
        .get(const GetOptions(source: Source.server))
        .timeout(const Duration(seconds: 12));
    return snap.data();
  }

  @override
  Future<ForeignWrite?> write(
    String id,
    Map<String, dynamic> doc, {
    required String? expect,
  }) {
    // 트랜잭션 안에서는 예외를 던지지 않고 결과로 돌려받는다 (플랫폼마다 예외 전달이 달라서)
    return FirebaseFirestore.instance
        .runTransaction<ForeignWrite?>((tx) async {
          final snap = await tx.get(_doc(id));
          final cur = snap.data()?['stamp'] as String?;
          if (snap.exists && cur != expect) {
            return ForeignWrite(snap.data()?['data'] as String?, cur);
          }
          tx.set(_doc(id), {...doc, 'updatedAt': FieldValue.serverTimestamp()});
          return null;
        })
        .timeout(const Duration(seconds: 20));
  }
}

/// 기기 저장(SharedPreferences, Google 백업 대상) + 클라우드 저장(Firestore users/{uid}).
class SaveService extends ChangeNotifier {
  static const _key = 'save_v3';
  static const _ownerKey = 'save_owner';

  /// 주기 업로드 간격 (서버 비용, D-172): 레벨업 · 구역 완성 · 앱을 내릴 때(앱이 꺼지기 전에 늘 온다)는
  /// 바로 올리므로, 주기 업로드는 앱이 갑자기 죽을 때를 위한 안전망 — 15분이면 충분.
  /// 기기 저장은 5초마다라 앱이 죽어도 진행은 기기에 남는다.
  static const Duration cloudInterval = Duration(minutes: 15);

  /// 장식 놓기처럼 자주 일어나는 순간은 이 간격 안이면 다음 주기에 맡긴다.
  static const Duration soonGap = Duration(seconds: 30);

  SaveService(
    this._prefs, {
    CloudFetch? fetch,
    CloudWrite? write,
    CloudStore? store,
  }) : _fetchOverride = fetch,
       _writeOverride = write,
       // ignore: prefer_initializing_formals
       _store = store {
    _bootSavedAt = localSavedAt;
  }
  final CloudStore? _store;
  static final CloudStore _firestore = FirestoreCloudStore();
  final SharedPreferences _prefs;
  SharedPreferences get prefs => _prefs;
  late final PaidJournal _paid = PaidJournal(_prefs);

  /// 방금 지급한 결제를 기기 기록에 (D-341).
  void recordPaid(GameState game, String id, String product) => _paid.add(
    PaidEntry(
      id: id,
      product: product,
      gems: game.lastPurchaseGems,
      event: Offers.isEventPass(product) && game.lastPurchaseGems == 0
          ? game.eventId
          : null,
      at: game.now,
      count: game.purchaseCount,
      owner: uid ?? _pendingUid ?? localOwner,
    ),
  );

  /// 클라우드 저장으로 바꿔 불러온 뒤: 이 기기에서 산 것이 빠져 있으면 다시 준다.
  bool _restorePaid(GameState game, String id) {
    final n = _paid.restore(game, id);
    if (n > 0) CrashService.issue('purchase_regrant', {'count': '$n'});
    return n > 0;
  }

  final CloudFetch? _fetchOverride;
  final CloudWrite? _writeOverride;

  String? uid; // 클라우드 저장 대상 (null 이면 기기에만 저장)
  SyncStatus status = SyncStatus.local;
  DateTime? lastCloudSave;
  Timer? _timer;

  /// 마지막으로 올린 내용 (저장 시각 빼고): 그대로면 주기 업로드를 건너뛴다.
  String? _lastSent;
  bool _paused = false;
  GameState? _game;

  /// 재단장 직전 사본 (D-260): 기기에 마지막 1개, 계정이 붙어 있으면 클라우드
  /// users/{uid}/backups/renew{회차} 에도 (한 번 만들면 바꿀 수 없다). 실패해도 재단장은 그대로.
  static const backupKey = 'renew_backup';
  void backupBeforeRenew(GameState g) {
    final data = jsonEncode(g.toJson());
    _prefs.setString(backupKey, data);
    final id = uid;
    if (id == null || _store != null || _writeOverride != null) return;
    FirebaseFirestore.instance
        .collection('users')
        .doc(id)
        .collection('backups')
        .doc('renew${g.renewCount}')
        .set({'data': data, 'createdAt': FieldValue.serverTimestamp()})
        .timeout(const Duration(seconds: 20))
        .catchError((Object e) {
          CrashService.issue('renew_backup', {'error': '$e'});
        });
  }

  static String _fingerprint(GameState g) =>
      jsonEncode(g.toJson()..remove('savedAt'));

  void _arm(GameState game) {
    _game = game;
    _timer?.cancel();
    _timer = _paused
        ? null
        : Timer.periodic(cloudInterval, (_) {
            if (_fingerprint(game) != _lastSent) upload(game);
          });
  }

  /// 앱을 내렸다: 주기 업로드를 멈춘다 (내릴 때 한 번은 따로 올린다).
  void pauseTimer() {
    _paused = true;
    _timer?.cancel();
    _timer = null;
  }

  /// 앱으로 돌아왔다: 계정이 붙어 있으면 주기 업로드를 다시.
  void resumeTimer() {
    _paused = false;
    final g = _game;
    if (uid != null && g != null) _arm(g);
  }

  /// 자주 일어나는 순간: 방금 올렸으면 다음 주기에 맡긴다.
  Future<bool> uploadSoon(GameState game) {
    final t = lastCloudSave;
    if (t != null && DateTime.now().difference(t) < soonGap) {
      return Future.value(false);
    }
    return upload(game);
  }

  Future<bool>? _inflight;

  /// 연결 중인 계정 (결정이 끝나기 전에는 uid 로 붙이지 않는다).
  String? _pendingUid;
  bool get attaching => _pendingUid != null;

  /// 클라우드 문서의 쓰기 표 (우리가 마지막으로 읽거나 쓴 것). 다르면 다른 기기가 쓴 것.
  String? _stamp;

  /// 마지막 동기화 때의 진행 · 결제 수 (그 뒤 이 기기에서 실제로 한 것이 있는지 보려고).
  double _syncedProgress = 0;
  int _syncedPurchases = 0;
  DateTime? _syncedAt;
  Future<bool> Function(SaveSummary local, SaveSummary cloud)? _ask;

  // 앱을 껐다 켜도 남는 마지막 동기화 기록 (D-339): 쓰기 표 · 그때 진행 · 결제 수.
  // 저장 시각은 업데이트 쪽지 · 5초 자동 저장으로도 '지금' 이 되어, 그것만 비교하면
  // 뒤처진 기기가 다른 기기의 새 진행을 말없이 덮어쓴다.
  static const _syncKey = 'save_sync';

  /// 앱을 켤 때 기기에 있던 저장 시각 (켠 뒤의 자동 저장이 바꾸기 전 값).
  DateTime? _bootSavedAt;
  double? _bootProgress;
  int _bootPurchases = 0;
  DateTime? _bootAt;

  /// 이만큼 놀았거나 장식 · 레벨이 늘었으면 '여기서도 진행했다' 로 보고 묻는다.
  /// (쌓인 코인 · 켜자마자의 자동 저장만으로는 묻지 않는다)
  static const _playedGap = Duration(minutes: 2);
  static const _playedProgress = 100.0;

  /// 다른 기기의 진행으로 바꿔 불러왔을 때 (방치 보상 다시 계산 등).
  VoidCallback? onCloudLoaded;

  void _markSynced(GameState game) {
    _syncedProgress = game.progressScore.toDouble();
    _syncedPurchases = game.purchaseCount;
    _syncedAt = game.now;
    final id = uid;
    if (id != null) _noteSync(id);
  }

  void _noteSync(String id, {String? pending}) => _prefs.setString(
    _syncKey,
    jsonEncode({
      'uid': id,
      'stamp': _stamp,
      'pending': ?pending,
      'progress': _syncedProgress,
      'purchases': _syncedPurchases,
      'at': ?_syncedAt?.millisecondsSinceEpoch,
    }),
  );

  /// 같은 계정 기기 저장과 클라우드 가운데 무엇을 쓸지 (D-339).
  /// 마지막으로 맞춘 표가 서버와 같으면 그 뒤 쓴 기기는 이 기기뿐 → 올린다.
  /// 다르면 다른 기기가 썼다: 여기서 한 것이 없으면 클라우드, 있으면 묻는다.
  /// 기록이 없으면(예전 버전) 앱을 켤 때의 저장 시각으로 보되, 켠 뒤 한 것이 있으면 묻는다.
  SyncDecision _decideSameOwner(
    String id,
    GameState game,
    SaveSummary cloud,
    SyncDecision byTime,
  ) {
    Map<String, dynamic>? rec;
    try {
      final raw = _prefs.getString(_syncKey);
      final j = raw == null ? null : jsonDecode(raw);
      if (j is Map<String, dynamic> && j['uid'] == id) rec = j;
    } catch (_) {}
    final session =
        _bootAt != null && game.now.difference(_bootAt!) > _playedGap;
    bool grew(double p0, int n0) =>
        game.progressScore - p0 >= _playedProgress || game.purchaseCount > n0;
    if (rec != null && rec['stamp'] != null && _stamp != null) {
      if (rec['stamp'] == _stamp || rec['pending'] == _stamp) {
        return SyncDecision.uploadLocal;
      }
      final at = (rec['at'] as num?)?.toInt() ?? 0;
      final boot = _bootSavedAt?.millisecondsSinceEpoch ?? 0;
      final played =
          session ||
          boot - at > _playedGap.inMilliseconds ||
          grew(
            (rec['progress'] as num?)?.toDouble() ?? 0,
            (rec['purchases'] as num?)?.toInt() ?? 0,
          );
      return played ? SyncDecision.ask : SyncDecision.useCloud;
    }
    if (byTime != SyncDecision.useCloud) return byTime;
    final p0 = _bootProgress;
    return p0 != null && (session || grew(p0, _bootPurchases))
        ? SyncDecision.ask
        : SyncDecision.useCloud;
  }

  String? get localOwner => _prefs.getString(_ownerKey);

  /// 마지막으로 기기에 저장된 시각 (저장된 값 그대로. toJson 은 지금 시각을 찍으므로 쓰지 않는다).
  DateTime? get localSavedAt {
    final raw = _prefs.getString(_key);
    if (raw == null) return null;
    try {
      final j = jsonDecode(raw);
      final t = j is Map ? (j['savedAt'] as num?)?.toInt() : null;
      return t == null ? null : DateTime.fromMillisecondsSinceEpoch(t);
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------- 기기

  /// 기기 저장을 불러온다. 없거나 버전이 다르면 false.
  bool loadLocal(GameState game) {
    final raw = _prefs.getString(_key);
    if (raw == null) return false;
    if (_preLaunch(raw)) {
      // 정식 출시 리셋 (D-179): 비공개 테스트 저장은 따로 남겨 두고 새로 시작
      _prefs.setString('${_key}_prelaunch', raw);
      _prefs.remove(_key);
      return false;
    }
    var ok = false;
    try {
      ok = game.load(raw);
    } catch (_) {}
    if (!ok) {
      // 읽지 못한 저장은 새 게임이 덮어쓰기 전에 따로 남기고 알린다 (D-140: 문의 때 되살릴 수 있게)
      _prefs.setString('${_key}_bad', raw);
      CrashService.issue('save_unreadable', {'len': '${raw.length}'});
    } else {
      _bootProgress = game.progressScore.toDouble();
      _bootPurchases = game.purchaseCount;
      _bootAt = game.now;
    }
    return ok;
  }

  void saveLocal(GameState game) {
    _prefs.setString(_key, game.encode());
    // 계정 연결 중에는 주인을 바꾸지 않는다 (충돌 질문을 건너뛰지 않게)
    if (uid != null && _pendingUid == null) _prefs.setString(_ownerKey, uid!);
  }

  Future<void> clearLocal() async {
    await _prefs.remove(_key);
    await _prefs.remove(_ownerKey);
    await _prefs.remove(_syncKey);
    _bootSavedAt = null;
    _bootProgress = null;
  }

  // ---------------------------------------------------------------- 클라우드

  Future<Map<String, dynamic>?> _fetchCloud(String id) async {
    final f = _fetchOverride;
    if (f != null) {
      final j = await f(id);
      return j == null || GameState.isPreLaunch(j) ? null : j;
    }
    final data = await (_store ?? _firestore).read(id);
    _stamp = data?['stamp'] as String?;
    final raw = data?['data'] as String?;
    if (raw == null) return null;
    final j = jsonDecode(raw) as Map<String, dynamic>;
    // 정식 출시 리셋 (D-179): 비공개 테스트 클라우드 저장은 없는 것으로 (새 게임이 덮어쓴다)
    return GameState.isPreLaunch(j) ? null : j;
  }

  static bool _preLaunch(String raw) {
    try {
      final j = jsonDecode(raw);
      return j is Map && GameState.isPreLaunch(j);
    } catch (_) {
      return false;
    }
  }

  Future<void> _writeCloud(String id, String json, GameState game) async {
    final w = _writeOverride;
    if (w != null) return w(id, json, game);
    // 쓰기 전에 서버 문서를 다시 읽어, 그 사이 다른 기기가 썼으면 덮어쓰지 않는다 (D-140).
    // 트랜잭션은 오프라인이면 실패한다 → 기기에만 저장하고 연결되면 다시.
    final stamp =
        '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    // 쓰자마자 앱이 죽거나 응답이 늦어도 내가 쓴 것임을 알아보게 먼저 적어 둔다
    _noteSync(id, pending: stamp);
    final foreign = await (_store ?? _firestore).write(id, {
      'data': json,
      'level': game.level,
      'area': game.currentArea,
      'progress': game.progressScore,
      'schema': GameState.saveVersion,
      'stamp': stamp,
    }, expect: _stamp);
    if (foreign != null) throw foreign;
    _stamp = stamp;
  }

  /// 다른 기기가 클라우드를 바꿨다: 이 기기에서 그 뒤 한 것이 없으면 조용히 클라우드를,
  /// 있으면 어느 쪽을 쓸지 묻는다. 고른 쪽을 클라우드 · 기기에 맞춘다.
  Future<void> _resolveForeign(
    String id,
    GameState game,
    ForeignWrite f,
  ) async {
    final raw = f.raw;
    if (raw == null || _preLaunch(raw)) {
      _stamp = f.stamp;
      await _writeCloud(id, game.encode(), game);
      return;
    }
    final cloudJson = jsonDecode(raw) as Map<String, dynamic>;
    final local = SaveSummary.of(game.toJson());
    final cloud = SaveSummary.of(cloudJson);
    final changedHere =
        game.progressScore > _syncedProgress ||
        game.purchaseCount > _syncedPurchases;
    final ask = _ask;
    final useCloud = !changedHere || ask == null || await ask(local, cloud);
    if (uid != id) return; // 묻는 동안 로그아웃 등
    _stamp = f.stamp;
    if (useCloud) {
      final beds = {...game.beds};
      if (!game.loadJson(cloudJson)) {
        throw StateError('cloud save could not be loaded');
      }
      final paid = _restorePaid(game, id);
      // 화단을 모르는 옛 버전(1.3.5까지)이 올린 저장에는 화단이 빠져 있다 (D-421)
      final grown = game.mergeBeds(beds);
      _prefs.setString(_key, game.encode());
      _prefs.setString(_ownerKey, id);
      onCloudLoaded?.call();
      if (paid || grown) await _writeCloud(id, game.encode(), game);
    } else {
      await _writeCloud(id, game.encode(), game);
    }
  }

  /// 로그인 직후 호출. 충돌이면 [askUser] 로 물어본다 (true = 클라우드 사용).
  /// 클라우드를 읽지 못하면 false (uid 를 붙이지 않는다: 읽지 못한 클라우드를 기기 진행으로 덮어쓰지 않게).
  Future<bool> attach(
    String newUid,
    GameState game, {
    required Future<bool> Function(SaveSummary local, SaveSummary cloud)
    askUser,
  }) async {
    // 무엇보다 먼저: 기기 저장의 주인과 저장 시각을 잡아 두고, 주기 업로드를 멈춘다.
    // (가져오는 동안 자동 저장이 주인 · 시각을 바꾸면 충돌 질문 없이 덮어쓴다)
    final owner = localOwner;
    // 켠 뒤 자동 저장된 시각이 아니라, 켤 때 있던 저장의 시각 (D-339)
    final savedAt = _bootSavedAt ?? localSavedAt;
    _timer?.cancel();
    _timer = null;
    _pendingUid = newUid;
    _ask = askUser;
    uid = null; // 결정 전에는 어디에도 올리지 않는다
    status = SyncStatus.syncing;
    notifyListeners();
    try {
      final cloudJson = await _fetchCloud(newUid);
      final l = SaveSummary.of(game.toJson());
      final local = SaveSummary(
        l.level,
        l.area,
        l.progress,
        savedAt,
        purchases: l.purchases,
        gems: l.gems,
      );
      final cloud = cloudJson == null ? null : SaveSummary.of(cloudJson);
      var decision = decideSync(
        local: local,
        localOwner: owner,
        cloud: cloud,
        uid: newUid,
      );
      if (owner == newUid && cloud != null && !local.isFresh) {
        decision = _decideSameOwner(newUid, game, cloud, decision);
      }
      if (decision == SyncDecision.ask) {
        decision = await askUser(local, cloud!)
            ? SyncDecision.useCloud
            : SyncDecision.uploadLocal;
      }
      if (decision == SyncDecision.useCloud && cloudJson != null) {
        // 이 기기의 화단은 같은 계정 것일 때만 잇는다 (D-421)
        final beds = owner == newUid ? {...game.beds} : const <String, int>{};
        // 불러오지 못한 클라우드 저장(버전 · 손상)은 오류: 올리지도, 동기화됐다고 하지도 않는다
        if (!game.loadJson(cloudJson)) {
          throw StateError('cloud save could not be loaded');
        }
        _pendingUid = null;
        uid = newUid;
        final paid = _restorePaid(game, newUid);
        final grown = game.mergeBeds(beds);
        saveLocal(game);
        status = SyncStatus.synced;
        lastCloudSave = DateTime.now();
        _markSynced(game);
        onCloudLoaded?.call();
        if (paid || grown) unawaited(upload(game));
      } else {
        _pendingUid = null;
        uid = newUid;
        saveLocal(game);
        await upload(game);
      }
      _paid.adopt(newUid);
      // 붙은 뒤에는 이 기기 저장이 기준: 다시 붙을 때는 동기화 기록 · 지금 저장 시각으로 본다
      _bootSavedAt = null;
    } catch (e) {
      debugPrint('cloud attach failed: $e');
      _pendingUid = null;
      uid = null;
      status = SyncStatus.error;
      notifyListeners();
      return false;
    }
    _arm(game);
    notifyListeners();
    return true;
  }

  void detach() {
    _stamp = null;
    _timer?.cancel();
    _timer = null;
    _pendingUid = null;
    uid = null;
    status = SyncStatus.local;
    notifyListeners();
  }

  /// 클라우드에 올린다. 실제로 올라갔으면 true.
  /// 이미 올리는 중이면 그 업로드가 끝난 뒤 지금 상태로 한 번 더 올린다.
  Future<bool> upload(GameState game) async {
    while (_inflight != null) {
      await _inflight;
    }
    final id = uid;
    if (id == null) return false;
    final f = _upload(id, game);
    _inflight = f;
    try {
      return await f;
    } finally {
      if (identical(_inflight, f)) _inflight = null;
    }
  }

  Future<bool> _upload(String id, GameState game) async {
    status = SyncStatus.syncing;
    notifyListeners();
    try {
      final json = game.encode();
      final fp = _fingerprint(game);
      _prefs.setString(_key, json);
      _prefs.setString(_ownerKey, id);
      try {
        await _writeCloud(id, json, game);
      } on ForeignWrite catch (f) {
        await _resolveForeign(id, game, f);
      }
      _markSynced(game);
      _lastSent = fp;
      lastCloudSave = DateTime.now();
      status = SyncStatus.synced;
      return true;
    } catch (e) {
      debugPrint('cloud upload failed: $e');
      CrashService.log('cloud upload failed: $e');
      status = SyncStatus.error;
      return false;
    } finally {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}

/// 테스트에서 저장 요약을 쉽게 만들기 위한 헬퍼.
@visibleForTesting
SaveSummary summaryOf(GameState g) => SaveSummary.of(g.toJson());
