import 'package:mint_and_friends/game/game_state.dart';
import 'dart:async';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/game/config.dart';
class FakeBackend implements SocialBackend {
  @override
  Future<bool> isOperator(String uid) async => false;
  bool online = true;
  bool hang = false;

  /// 선물 서버 응답이 걸리는 시간 (ms).
  int lag = 0;
  final profiles = <String, Map<String, dynamic>>{};
  final codes = <String, String>{};
  final links =
      <String, Map<String, String?>>{}; // uid → friendUid → lastGiftSentDay
  final inboxes = <String, List<InboxItem>>{};
  final gifts = <String>{};
  final noticeList = <Notice>[];
  int profileWrites = 0;
  int deleteCalls = 0;

  Future<T> _go<T>(T Function() f) async {
    if (hang) await Completer<void>().future;
    if (!online) throw SocialException('offline');
    return f();
  }

  @override
  bool get available => true;
  @override
  Future<Map<String, dynamic>?> getProfile(String uid) =>
      _go(() => profiles[uid]);

  /// 서버 시각 (실제로는 FieldValue.serverTimestamp).
  DateTime Function() clock = DateTime.now;
  @override
  Future<void> putProfile(
    String uid,
    Map<String, dynamic> data, {
    bool stampInvite = false,
    bool stampName = false,
  }) => _go(() {
    profileWrites++;
    profiles[uid] = {
      ...?profiles[uid],
      ...data,
      'updatedAt': clock(),
      if (stampInvite) 'invitedTs': clock(),
    };
  });
  @override
  Future<bool> reserveCode(String code, String uid) => _go(() {
    final owner = codes[code];
    if (owner != null) return owner == uid;
    codes[code] = uid;
    return true;
  });
  @override
  Future<String?> lookupCode(String code) => _go(() => codes[code]);
  @override
  Future<List<FriendLink>> friendLinks(String uid) => _go(
    () => [
      for (final e in (links[uid] ?? {}).entries)
        FriendLink(e.key, lastGiftSentDay: e.value),
    ],
  );
  @override
  Future<void> addFriendLink(String uid, String friendUid) =>
      _go(() => (links[uid] ??= {})[friendUid] = null);
  final List<Map<String, dynamic>> reports = [];
  @override
  Future<void> report(Map<String, dynamic> data) =>
      _go(() => reports.add(data));
  @override
  Future<void> removeFriendLink(String uid, String friendUid) =>
      _go(() => links[uid]?.remove(friendUid));
  @override
  Future<Map<String, Map<String, dynamic>>> invitees(String uid) => _go(
    () => {
      for (final e in profiles.entries)
        if (e.value['invitedBy'] == uid) e.key: e.value,
    },
  );
  @override
  Future<Map<String, Map<String, dynamic>>> recentProfiles(int n) =>
      _go(() => Map.fromEntries(profiles.entries.take(n)));
  @override
  Future<Map<String, Map<String, dynamic>>> getProfiles(List<String> uids) =>
      _go(
        () => {
          for (final u in uids)
            if (profiles[u] != null) u: profiles[u]!,
        },
      );
  @override
  Future<List<InboxItem>> inbox(String uid) => _go(() => [...?inboxes[uid]]);
  @override
  Future<void> deleteInbox(String uid, List<String> ids) => _go(() {
    deleteCalls++;
    inboxes[uid]?.removeWhere((i) => ids.contains(i.id));
  });
  @override
  Future<List<Notice>> notices(DateTime now) => _go(() => noticeList);

  String? sender;
  @override
  Future<void> sendGift(String to, String day) async {
    if (lag > 0) await Future<void>.delayed(Duration(milliseconds: lag));
    await _gift(to, day);
  }

  Future<void> _gift(String to, String day) => _go(() {
    final from = sender!;
    if (!(links[from]?.containsKey(to) ?? false)) {
      throw SocialException('notFriend');
    }
    if (!gifts.add('${from}_${to}_$day')) throw SocialException('already');
    links[from]![to] = day;
    (inboxes[to] ??= []).add(
      InboxItem(
        id: 'g${gifts.length}',
        kind: 'gift',
        fromUid: from,
        fromName: profiles[from]?['name'] as String? ?? '',
        reward: const Reward(energy: 5),
        at: DateTime(2026, 1, 1),
      ),
    );
  });
}
