import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../game/game_state.dart';

/// 이 기기에서 지급한 결제 하나.
class PaidEntry {
  final String id;
  final String product;
  final int gems;

  /// 이벤트 패스면 어느 이벤트 것인지.
  final String? event;
  final DateTime at;

  /// 지급한 뒤의 결제 수 (결제 목록이 없는 예전 버전 저장과 견줄 때).
  final int count;

  /// 어느 계정 저장에 지급했나 (null = 로그인 전).
  final String? owner;
  const PaidEntry({
    required this.id,
    required this.product,
    required this.gems,
    required this.at,
    required this.count,
    this.event,
    this.owner,
  });

  PaidEntry ownedBy(String uid) => PaidEntry(
    id: id,
    product: product,
    gems: gems,
    at: at,
    count: count,
    event: event,
    owner: uid,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'p': product,
    'g': gems,
    't': at.millisecondsSinceEpoch,
    'n': count,
    'e': ?event,
    'o': ?owner,
  };

  static PaidEntry? fromJson(Object? o) {
    if (o is! Map || o['id'] is! String || o['p'] is! String) return null;
    return PaidEntry(
      id: o['id'] as String,
      product: o['p'] as String,
      gems: (o['g'] as num?)?.toInt() ?? 0,
      at: DateTime.fromMillisecondsSinceEpoch((o['t'] as num?)?.toInt() ?? 0),
      count: (o['n'] as num?)?.toInt() ?? 0,
      event: o['e'] as String?,
      owner: o['o'] as String?,
    );
  }
}

/// 결제 지급 기록 (D-341). 결제 직후 다른 기기 · 서버의 저장으로 바꿔 불러오면 산 것이 저장에서
/// 통째로 사라졌다. 이 기기에서 지급한 결제를 따로 적어 두고, 불러온 저장에 없으면 다시 준다.
class PaidJournal {
  PaidJournal(this._prefs);
  final SharedPreferences _prefs;
  static const _key = 'paid_journal';
  static const _keep = Duration(days: 60);
  static const _max = 40;

  List<PaidEntry> get entries {
    try {
      final j = jsonDecode(_prefs.getString(_key) ?? '[]');
      return [for (final x in (j as List)) ?PaidEntry.fromJson(x)];
    } catch (_) {
      return [];
    }
  }

  void _write(List<PaidEntry> l) => _prefs.setString(
    _key,
    jsonEncode([
      for (final e in l.skip(l.length > _max ? l.length - _max : 0)) e.toJson(),
    ]),
  );

  void add(PaidEntry e) => _write([
    for (final x in entries)
      if (x.id != e.id && e.at.difference(x.at) < _keep) x,
    e,
  ]);

  /// 로그인 전에 산 것을 이 계정 것으로 (다른 계정에 또 주지 않게).
  void adopt(String uid) {
    final l = entries;
    if (l.any((e) => e.owner == null)) {
      _write([for (final e in l) e.owner == null ? e.ownedBy(uid) : e]);
    }
  }

  /// 방금 불러온 저장에 없는 결제를 다시 준다. 준 개수.
  int restore(GameState game, String uid) {
    var n = 0;
    // 다시 주면 결제 수가 늘어나므로, 견줄 값은 불러온 그대로 잡아 둔다
    final loaded = game.purchaseCount;
    for (final e in entries) {
      if (e.owner != null && e.owner != uid) continue;
      if (game.paidIds.contains(e.id)) continue;
      // 결제 목록을 모르는 예전 버전이 저장한 것: 결제 수가 모자랄 때만 빠진 것으로 본다
      if (!game.paidKnown && loaded >= e.count) continue;
      if (game.now.difference(e.at) > _keep) continue;
      game.regrantPaid(e.id, e.product, gems: e.gems, event: e.event);
      n++;
    }
    return n;
  }
}
