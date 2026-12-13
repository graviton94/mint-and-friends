import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart' show Timestamp;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/ui/social_ui.dart';
import 'package:mint_and_friends/ui/widgets/fit_line.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/invite_referrer.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 메모리 안에서만 도는 가짜 서버 (sendGift 의 하루 한 번 규칙도 흉내 낸다).
class FakeBackend implements SocialBackend {
  bool online = true;
  bool hang = false;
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

  final ops = <String>{};

  @override
  bool get available => true;
  @override
  Future<bool> isOperator(String uid) => _go(() => ops.contains(uid));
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
  Future<void> sendGift(String to, String day) => _go(() {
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

void main() {
  late DateTime now;
  late FakeBackend server;
  late SharedPreferences prefs;

  setUp(() async {
    SocialConfig.writeGap = Duration.zero;
    now = DateTime(2026, 3, 1, 10);
    server = FakeBackend()..clock = () => now;
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
  });

  SocialService make(String? uid, {int seed = 1, String? name}) {
    server.sender = uid;
    return SocialService(
      backend: server,
      prefs: prefs,
      uid: () => uid,
      accountName: () => name,
      random: Random(seed),
      clock: () => now,
    );
  }

  GameState game() => GameState(random: Random(1), clock: () => now);

  group('친구 코드', () {
    test('생성: 8자리, 헷갈리는 글자 없음', () {
      final rng = Random(7);
      for (var i = 0; i < 200; i++) {
        final c = FriendCode.generate(rng);
        expect(c.length, 8);
        expect(c, isNot(matches(RegExp('[ILO01]'))));
        expect(FriendCode.isValid(c), isTrue);
      }
    });

    test('입력 정리 · 검사', () {
      expect(FriendCode.normalize('abcd-efgh'), 'ABCDEFGH');
      expect(FriendCode.normalize(' AB CD EF GH '), 'ABCDEFGH');
      expect(FriendCode.normalize('ABCDEFG'), isNull); // 7자리
      expect(FriendCode.normalize('ABCDEFGO'), isNull); // O 는 쓰지 않는다
      expect(FriendCode.normalize('ABCDEFG1'), isNull);
      expect(FriendCode.normalize(' abcd‑efgh '), 'ABCDEFGH');
      expect(FriendCode.normalize('ABCDEFGHJ'), isNull);
    });
  });

  test(
    '초대: 새 계정이 코드를 넣으면 친구 + 환영 선물 50, 초대한 사람은 7일 · 5일 · Lv15 뒤 100 (최대 5명)',
    () async {
      final a = make('A');
      final ga = game();
      await a.ensureProfile(ga);
      final codeA = a.me!.code;

      final b = make('B');
      final gb = game();
      expect(gb.canBeInvited, isTrue);
      expect(await b.applyInvite(codeA, gb), isTrue);
      expect(gb.invitedBy, 'A');
      expect(b.friends.map((f) => f.uid), contains('A'));
      final welcome = gb.mail.firstWhere((m) => m.id == 'invite-welcome');
      expect(welcome.reward.gems, Invite.welcomeGems);
      // 두 번은 안 된다
      expect(await b.applyInvite(codeA, gb), isFalse);
      expect(server.profiles['B']!['invitedBy'], 'A');
      // 초대 시각은 서버 시각으로 한 번 적힌다
      expect(server.profiles['B']!['invitedTs'], now);
      expect(b.me!.invitedTs, now.millisecondsSinceEpoch);

      // 아직 조건 전: 초대한 사람에게 보상 없음, 그래도 서로 친구가 된다
      server.sender = 'A';
      expect(await a.checkInvites(ga), 0);
      expect(a.friends.map((f) => f.uid), contains('B'));
      expect(a.invitees.single.uid, 'B');

      // 7일 · 5일 · Lv15: 내 시계만 7일 앞으로 돌려서는 안 된다 (초대 친구가 서버에 쓴 시각 기준)
      server.profiles['B'] = {
        ...server.profiles['B']!,
        'level': Invite.needLevel,
        'days': Invite.needDays,
      };
      now = now.add(Invite.wait);
      expect(await a.checkInvites(ga), 0);
      // 초대 친구가 7일 뒤에 프로필을 쓰면 (서버 updatedAt) 인정
      server.profiles['B'] = {...server.profiles['B']!, 'updatedAt': now};
      expect(await a.checkInvites(ga), 1);
      expect(
        ga.mail.firstWhere((m) => m.id == 'invite-B').reward.gems,
        Invite.rewardGems,
      );
      expect(await a.checkInvites(ga), 0); // 한 번만
      // 상한
      for (var i = 0; i < 10; i++) {
        ga.grantInviteReward('X$i', 'x');
      }
      expect(ga.inviteRewarded.length, Invite.maxRewards);
      // 레벨이 높은 계정은 초대 선물 대상이 아니다
      final gc = game()..level = Invite.newPlayerMaxLevel + 1;
      expect(await make('C').applyInvite(codeA, gc), isFalse);
      // 저장 · 불러오기
      final gb2 = game()..loadJson(gb.toJson());
      expect(gb2.invitedBy, 'A');
      expect(gb2.canBeInvited, isFalse);
    },
  );

  test('운영자 계정(D-238): ops 표시가 있으면 하루 선물 · 친구 추가 · 친구 수 제한 없음', () async {
    final a = make('A');
    await a.refresh(game(), force: true);
    expect(a.isOp, isFalse);
    expect(a.giftsLeft, SocialConfig.giftsPerDay);
    expect(a.friendCap, SocialConfig.maxFriends);
    server.ops.add('O');
    final o = make('O');
    await o.refresh(game(), force: true);
    expect(o.isOp, isTrue);
    expect(o.giftsLeft, greaterThan(SocialConfig.giftsPerDay));
    expect(o.addsLeft, greaterThan(SocialConfig.addsPerDay));
    expect(o.friendCap, SocialConfig.opMaxFriends);
  });

  test('설치 추천인: code=… 에서 코드만', () {
    expect(InviteReferrer.parse('code=ABCD2345&utm_source=x'), 'ABCD2345');
    expect(InviteReferrer.parse('code%3Dabcd2345'), 'ABCD2345');
    expect(InviteReferrer.parse('utm_source=google-play'), isNull);
    expect(InviteReferrer.parse(null), isNull);
    expect(Invite.link('ABCD2345'), contains('referrer=code%3DABCD2345'));
  });

  test('공유 보상: 하루 한 번 에너지', () {
    final g = game();
    final e = g.energy;
    expect(g.claimShareReward(), Invite.shareEnergy);
    expect(g.energy, e + Invite.shareEnergy);
    expect(g.claimShareReward(), 0);
    now = now.add(const Duration(days: 1));
    expect(g.claimShareReward(), Invite.shareEnergy);
  });

  test('닉네임 정리', () {
    expect(cleanName('  민트\n  친구 '), '민트 친구');
    expect(cleanName('a' * 40).length, SocialConfig.nameMax);
    expect(cleanName('\u202Eevil'), 'evil');
  });

  test('하루 한 번: 날짜 키와 판정', () {
    expect(socialDayKey(DateTime.utc(2026, 3, 1, 14, 59)), '2026-03-01');
    expect(socialDayKey(DateTime.utc(2026, 3, 1, 15, 1)), '2026-03-02');
    expect(canGiftToday(null, '2026-03-01'), isTrue);
    expect(canGiftToday('2026-03-01', '2026-03-01'), isFalse);
    expect(canGiftToday('2026-02-28', '2026-03-01'), isTrue);
  });

  test('받은 선물 → 쪽지 (id 는 서버 문서 id, 보상은 상한)', () {
    final m = inboxToMail(
      InboxItem(
        id: 'abc',
        kind: 'gift',
        fromUid: 'u2',
        fromName: ' 보리\n',
        reward: const Reward(energy: 999),
        at: DateTime(2026, 1, 1),
      ),
    )!;
    expect(m.id, 'gift-abc');
    expect(m.kind, MailKind.social);
    expect(m.from, '보리');
    expect(m.titleKey, 'social.mail.gift');
    expect(m.reward.energy, 20);
    final other = InboxItem(
      id: 'x',
      kind: 'weird',
      fromUid: '',
      fromName: '',
      reward: const Reward(),
      at: DateTime(2026),
    );
    expect(inboxToMail(other), isNull);
  });

  test('공지 → 쪽지: 언어별 제목, 기간 밖이면 없음', () {
    final n = Notice.fromMap('n1', {
      'title_ko': '점검 보상',
      'title_en': 'Maintenance gift',
      'reward': {'c': 100, 'e': 10},
      'startAt': DateTime(2026, 2, 1),
      'endAt': DateTime(2026, 4, 1),
    });
    final m = noticeToMail(n, 'en', now)!;
    expect(m.id, 'notice-n1');
    expect(m.kind, MailKind.notice);
    expect(m.from, 'team');
    expect(m.text, 'Maintenance gift');
    expect(m.reward.coins, 100);
    // 그 언어 글이 없으면 영어 (D-202), 영어도 없으면 한국어
    expect(noticeToMail(n, 'ja', now)!.text, 'Maintenance gift');
    expect(noticeToMail(n, 'ko', now)!.text, '점검 보상');
    final koOnly = Notice.fromMap('n2', {
      'title_ko': '점검 보상',
      'startAt': DateTime(2026, 2, 1),
      'endAt': DateTime(2026, 4, 1),
    });
    expect(noticeToMail(koOnly, 'es', now)!.text, '점검 보상');
    expect(noticeToMail(n, 'ko', DateTime(2026, 5, 1)), isNull);
    expect(noticeToMail(n, 'ko', DateTime(2026, 1, 1)), isNull);
  });

  test('구경용 정원: 공개 프로필 그대로, 모르는 친구 id 는 버린다', () {
    final p = SocialProfile.fromMap('u2', {
      'name': '친구',
      'code': 'ABCDEFGH',
      'level': 12,
      'area': 2,
      'placed': [0, 3, 99],
      'friends': ['dubu', 'hacker'],
      'avatar': 'nope',
    });
    expect(p.avatar, Friends.starter);
    expect(p.placed, {0, 3});
    final g = p.toVisitGame();
    expect(g.level, 12);
    expect(g.currentArea, 2);
    expect(g.isPlaced(2, 3), isTrue);
    expect(g.isPlaced(1, 7), isTrue);
    expect(g.friends, {Friends.starter, 'dubu'});
    expect(p.showcaseArea, 2);
    expect(
      SocialProfile.fromMap('u', {'area': 3, 'placed': []}).showcaseArea,
      2,
    );
  });

  group('서비스', () {
    test('로그인 안 함(기기 게스트)이면 쓸 수 없고 조용히 넘어간다', () async {
      final s = make(null);
      expect(s.canUse, isFalse);
      expect(s.badge, isFalse);
      await s.refresh(game());
      expect(server.profileWrites, 0);
      expect(
        () => s.addFriendByCode('ABCDEFGH'),
        throwsA(isA<SocialException>()),
      );
    });

    test('프로필 만들기: 코드 예약, 게임 닉네임(계정 이름 아님), 바뀐 게 없으면 다시 쓰지 않음', () async {
      final s = make('u1', name: '민트');
      final g = game();
      final me = await s.ensureProfile(g);
      expect(me.name, isNot('민트'));
      expect(me.name, isNotEmpty);
      expect(server.profiles['u1']!['name'], me.name);
      expect(FriendCode.isValid(me.code), isTrue);
      expect(server.codes[me.code], 'u1');
      expect(server.profileWrites, 1);
      await s.syncProfile(g);
      now = now.add(const Duration(minutes: 5));
      await s.syncProfile(g);
      expect(server.profileWrites, 1);
      g.level = 3;
      await s.syncProfile(g); // 바뀌었어도 10분 안이면 아직 (서버 비용, D-172)
      expect(server.profileWrites, 1);
      now = now.add(const Duration(minutes: 10));
      await s.syncProfile(g);
      expect(server.profileWrites, 2);
      expect(server.profiles['u1']!['level'], 3);
    });

    test('코드가 겹치면 다른 코드를 고른다', () async {
      final taken = FriendCode.generate(Random(1));
      server.codes[taken] = 'someone';
      final s = make('u1');
      final me = await s.ensureProfile(game());
      expect(me.code, isNot(taken));
      expect(server.codes[me.code], 'u1');
    });

    test('친구 추가: 코드 확인, 나 자신 · 중복 · 없는 코드', () async {
      final b = make('u2', seed: 2);
      final bMe = await b.ensureProfile(game());
      final a = make('u1');
      final aMe = await a.ensureProfile(game());
      Future<String> err(String code) async {
        try {
          await a.addFriendByCode(code);
          return 'ok';
        } on SocialException catch (e) {
          return e.code;
        }
      }

      expect(await err('12'), 'invalidCode');
      expect(await err(aMe.code), 'self');
      expect(await err('ZZZZZZZZ'), 'notFound');
      final oldCode = '${bMe.code.substring(0, 4)}-${bMe.code.substring(4)}';
      expect(await err(oldCode.toLowerCase()), 'ok');
      expect(a.friends.single.uid, 'u2');
      expect(await err(bMe.code), 'already');
      expect(server.links['u1']!.keys, ['u2']);
    });

    test('하루 제한: 친구 추가 3번 · 선물 3번, 다음 날 다시', () async {
      final a = make('u1');
      await a.ensureProfile(game());
      for (var i = 0; i < 5; i++) {
        server.codes['HHHHHHH${'JKMNP'[i]}'] = 'f$i';
        server.profiles['f$i'] = {
          'name': 'f$i',
          'code': 'HHHHHHH${'JKMNP'[i]}',
        };
      }
      for (var i = 0; i < SocialConfig.addsPerDay; i++) {
        await a.addFriendByCode('HHHHHHH${'JKMNP'[i]}');
      }
      expect(a.addsLeft, 0);
      expect(
        () => a.addFriendByCode('HHHHHHHP'),
        throwsA(
          isA<SocialException>().having((e) => e.code, 'code', 'addLimit'),
        ),
      );
      server.sender = 'u1';
      final g = game();
      for (final f in [...a.friends]) {
        await a.sendGift(f, g);
      }
      expect(a.giftsLeft, 0);
      expect(a.badge, isFalse);
      now = now.add(const Duration(days: 1));
      expect(a.addsLeft, SocialConfig.addsPerDay);
      expect(a.giftsLeft, SocialConfig.giftsPerDay);
    });

    test('추천 친구: 나 · 이미 친구 빼고 레벨 비슷한 순 3명, 추가하면 목록에서 빠진다', () async {
      final a = make('u1');
      await a.ensureProfile(game()); // 레벨 1
      for (var i = 0; i < 6; i++) {
        server.profiles['r$i'] = {
          'name': 'r$i',
          'code': 'RRRRRRR$i',
          'level': 1 + i * 5,
        };
      }
      server.links['u1'] = {'r0': null};
      await a.loadFriends(force: true);
      await a.loadRecommended(force: true);
      expect(a.recommended.map((p) => p.uid), ['r1', 'r2', 'r3']);
      await a.addRecommended(a.recommended.first);
      expect(a.friends.any((f) => f.uid == 'r1'), isTrue);
      expect(a.recommended.map((p) => p.uid), ['r2', 'r3']);
      expect(a.addsLeft, SocialConfig.addsPerDay - 1);
    });

    test('친구는 최대 50명', () async {
      final a = make('u1');
      await a.ensureProfile(game());
      for (var i = 0; i < SocialConfig.maxFriends; i++) {
        server.links['u1'] = {...?server.links['u1'], 'f$i': null};
        server.profiles['f$i'] = {'name': 'f$i', 'code': 'ABCDEFGH'};
      }
      await a.loadFriends(force: true);
      expect(a.friends.length, SocialConfig.maxFriends);
      server.codes['HHHHHHHH'] = 'x';
      server.profiles['x'] = {'name': 'x'};
      expect(
        () => a.addFriendByCode('HHHHHHHH'),
        throwsA(isA<SocialException>().having((e) => e.code, 'code', 'full')),
      );
    });

    test('신고: 이름 · 코드 · 이유를 남기고, 원하면 친구에서도 뺀다', () async {
      final b = make('u2', seed: 2);
      final bMe = await b.ensureProfile(game());
      final a = make('u1', name: '민트');
      await a.ensureProfile(game());
      final f = await a.addFriendByCode(bMe.code);
      await a.reportFriend(f, 'name');
      expect(server.reports.length, 1);
      expect(server.reports.first['from'], 'u1');
      expect(server.reports.first['target'], 'u2');
      expect(server.reports.first['code'], bMe.code);
      expect(server.reports.first['reason'], 'name');
      expect(a.friends.any((x) => x.uid == 'u2'), isFalse);
      // 신고한 사람은 추천에도 다시 나오지 않는다
      await a.loadRecommended(force: true);
      expect(a.recommended.any((p) => p.uid == 'u2'), isFalse);
    });

    test('하루 한 번 선물: 보내면 완료, 업적 기록, 받는 쪽 쪽지 (중복 없음)', () async {
      final b = make('u2', seed: 2);
      final bGame = game();
      final bMe = await b.ensureProfile(bGame);
      final a = make('u1');
      final aGame = game();
      await a.ensureProfile(aGame);
      await a.rename('민트');
      final f = await a.addFriendByCode(bMe.code);
      expect(a.badge, isTrue);

      await a.sendGift(f, aGame);
      expect(a.giftSentToday(f), isTrue);
      expect(a.badge, isFalse);
      expect(aGame.stat(Stat.giftsSent), 1);
      await a.sendGift(f, aGame); // 이미 보냄: 아무 일 없음
      expect(aGame.stat(Stat.giftsSent), 1);
      expect(server.inboxes['u2']!.length, 1);

      // 받는 쪽
      server.sender = 'u2';
      final before = bGame.mail.length;
      expect(await b.pullInbox(bGame), 1);
      expect(bGame.mail.length, before + 1);
      final m = bGame.mail.first;
      expect(m.kind, MailKind.social);
      expect(m.from, '민트');
      expect(m.reward.energy, 5);
      expect(server.inboxes['u2'], isEmpty);
      // 지우지 못한 같은 선물이 다시 와도 한 번만
      server.inboxes['u2'] = [
        InboxItem(
          id: m.id.substring(5),
          kind: 'gift',
          fromUid: 'u1',
          fromName: '민트',
          reward: const Reward(energy: 5),
          at: now,
        ),
      ];
      expect(await b.pullInbox(bGame), 0);
      expect(bGame.mail.length, before + 1);

      // 다음 날에는 다시 보낼 수 있다
      server.sender = 'u1';
      now = now.add(const Duration(days: 1));
      expect(a.giftSentToday(f), isFalse);
      await a.sendGift(f, aGame);
      expect(aGame.stat(Stat.giftsSent), 2);
    });

    test('선물은 누르자마자 보냄으로, 서버가 실패하면 되돌린다 (D-215)', () async {
      final b = make('u2', seed: 2);
      final bMe = await b.ensureProfile(game());
      final a = make('u1');
      final g = game();
      await a.ensureProfile(g);
      final f = await a.addFriendByCode(bMe.code);
      final left = a.giftsLeft;
      server.online = false;
      final sending = a.sendGift(f, g);
      // 서버 응답 전에 이미 보냄
      expect(a.giftSentToday(f), isTrue);
      expect(a.giftsLeft, left - 1);
      await expectLater(sending, throwsA(isA<SocialException>()));
      // 실패: 되돌림 · 기록 없음
      expect(a.giftSentToday(f), isFalse);
      expect(a.giftsLeft, left);
      expect(g.stat(Stat.giftsSent), 0);
      server.online = true;
      await a.sendGift(f, g);
      expect(a.giftSentToday(f), isTrue);
      expect(g.stat(Stat.giftsSent), 1);
    });

    test('서버가 이미 받았다고 하면 완료로만 표시 (기록은 늘리지 않음)', () async {
      final b = make('u2', seed: 2);
      final bMe = await b.ensureProfile(game());
      final a = make('u1');
      final g = game();
      await a.ensureProfile(g);
      final f = await a.addFriendByCode(bMe.code);
      server.gifts.add('u1_u2_${a.today}'); // 다른 기기에서 이미 보냄
      await a.sendGift(f, g);
      expect(a.giftSentToday(f), isTrue);
      expect(g.stat(Stat.giftsSent), 0);
    });

    test('공지는 한 번만 쪽지로', () async {
      final s = make('u1');
      final g = game();
      server.noticeList.add(
        Notice(
          id: 'n1',
          titles: const {'ko': '이벤트'},
          reward: const Reward(stars: 1),
          endAt: now.add(const Duration(days: 3)),
        ),
      );
      expect(await s.pullNotices(g, force: true), 1);
      expect(g.mail.first.id, 'notice-n1');
      g.mail.removeAt(0); // 쪽지함 정리로 지워져도
      expect(await s.pullNotices(g, force: true), 0);
    });

    test('구경 답례는 하루 한 번', () async {
      final s = make('u1');
      final g = game();
      final e0 = g.energy;
      expect(s.claimVisitThanks(g, '보리')!.energy, 3);
      expect(g.energy, e0 + 3);
      expect(s.claimVisitThanks(g, '보리'), isNull);
      now = now.add(const Duration(days: 1));
      expect(s.visitThanksReady, isTrue);
      expect(s.claimVisitThanks(g, '보리'), isNotNull);
    });

    test('오프라인: 예외로 알려 주고, refresh 는 조용히', () async {
      final s = make('u1');
      server.online = false;
      await s.refresh(game()); // 던지지 않는다
      expect(
        () => s.addFriendByCode('ABCDEFGH'),
        throwsA(isA<SocialException>()),
      );
    });

    testWidgets('응답이 없으면 10초 뒤 timeout (멈추지 않는다)', (tester) async {
      final s = make('u1');
      server.hang = true;
      Object? err;
      s
          .ensureProfile(game())
          .then(
            (_) {},
            onError: (Object e) {
              err = e;
            },
          );
      await tester.pump(const Duration(seconds: 9));
      expect(err, isNull);
      await tester.pump(const Duration(seconds: 2));
      expect(
        err,
        isA<SocialException>().having((e) => e.code, 'code', 'timeout'),
      );
    });
  });

  group('화면', () {
    Future<void> open(WidgetTester tester, SocialService s, GameState g) async {
      tester.view.physicalSize = const Size(1080, 2340); // 세로 폰
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => TextButton(
                onPressed: () => showFriendsSheet(ctx, s, g),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
    }

    testWidgets('기기 게스트에게는 로그인 안내만', (tester) async {
      await open(tester, make(null), game());
      expect(find.textContaining('social.needSignIn'), findsOneWidget);
    });

    for (final legacy in [false, true]) {
      testWidgets('추천인 입력: ${legacy ? '이전 엽서' : '8자리 코드'}', (tester) async {
        await tester.runAsync(L10n.instance.init);
        addTearDown(() => L10n.instance.debugSetTables('en', {}));
        final g = game();
        final inviter = make('inviter', seed: 2);
        final inviterCode = (await inviter.ensureProfile(game())).code;
        final invitee = make('invitee');
        final myCode = (await invitee.ensureProfile(g)).code;

        await open(tester, invitee, g);
        await tester.tap(
          find.byWidgetPredicate(
            (w) => w is IconText && w.text == tr('social.tabAdd'),
          ),
        );
        await tester.pumpAndSettle();
        expect(
          find.byWidgetPredicate((w) => w is FitLine && w.text == myCode),
          findsOneWidget,
        );

        final input = find.byType(TextField);
        final pastedCode = legacy
            ? ' ${inviterCode.substring(0, 4)}-'
                  '${inviterCode.substring(4).toLowerCase()} '
            : inviterCode;
        await tester.enterText(input, pastedCode);
        expect(tester.widget<TextField>(input).controller!.text, pastedCode);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        expect(g.invitedBy, 'inviter');
        final reward = g.mail.singleWhere((m) => m.id == 'invite-welcome');
        expect(reward.reward.gems, Invite.welcomeGems);
        expect(invitee.friends.single.uid, 'inviter');
        await tester.pump(const Duration(seconds: 6));
      });
    }

    testWidgets('친구 목록 · 선물 · 구경', (tester) async {
      final g = game();
      late SocialService a;
      await tester.runAsync(() async {
        final b = make('u2', seed: 2);
        final bMe = await b.ensureProfile(game());
        a = make('u1');
        await a.ensureProfile(g);
        await a.rename('민트');
        await a.addFriendByCode(bMe.code);
      });
      await open(tester, a, g);
      // 내 카드는 '추가 · 초대' 탭에
      await tester.tap(find.textContaining('social.tabAdd'));
      await tester.pumpAndSettle();
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is RichText &&
              w.text.toPlainText().replaceAll(RegExp('[\u200b\u2060]'), '') ==
                  '민트',
        ),
        findsOneWidget,
      );
      await tester.tap(find.textContaining('social.tabFriends'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.textContaining('social.giftShort'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('social.giftShort'));
      await tester.pumpAndSettle();
      expect(g.stat(Stat.giftsSent), 1);
      expect(find.textContaining('social.sentShort'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('social.visitShort'));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('social.visitShort'));
      for (var i = 0; i < 10; i++) {
        await tester.pump(
          const Duration(milliseconds: 50),
        ); // 정원은 계속 움직여서 settle 하지 않는다
      }
      expect(find.textContaining('social.visitTitle'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('social.visitThanks'));
      await tester.pump();
      await tester.tap(find.textContaining('social.visitThanks'));
      await tester.pump(const Duration(milliseconds: 100));
      expect(
        find.textContaining('social.visitThanked'),
        findsOneWidget,
      ); // 선물 축하 카드가 내려갈 때까지 (남은 타이머 없이 끝나게)
      await tester.pump(const Duration(seconds: 6));
    });
  });
  group('초대 보상 악용 막기', () {
    SocialProfile inv(Map<String, dynamic> m) => SocialProfile.fromMap('B', {
      'name': 'b',
      'code': 'ABCDEFGH',
      'invitedBy': 'A',
      'level': Invite.needLevel,
      'days': Invite.needDays,
      ...m,
    });
    final t0 = DateTime(2026, 3, 1, 10);

    test('기기 시각 invitedAt 만 있으면 (예전 앱 · 조작) 인정하지 않는다', () {
      final p = inv({'invitedAt': 1, 'updatedAt': t0});
      expect(p.invitedTs, 0);
      expect(p.inviteDone(), isFalse);
      expect(p.inviteDaysLeft(t0), Invite.wait.inDays);
      // 숫자로 적은 invitedTs · updatedAt 도 서버 시각이 아니다
      expect(inv({'invitedTs': 1, 'updatedAt': 9e12}).inviteDone(), isFalse);
    });

    test('서버 시각끼리 7일이 지나야 한다', () {
      expect(
        inv({
          'invitedTs': t0,
          'updatedAt': t0.add(const Duration(days: 6, hours: 23)),
        }).inviteDone(),
        isFalse,
      );
      expect(
        inv({'invitedTs': t0, 'updatedAt': t0.add(Invite.wait)}).inviteDone(),
        isTrue,
      );
      expect(
        inv({
          'invitedTs': Timestamp.fromDate(t0),
          'updatedAt': Timestamp.fromDate(t0.add(Invite.wait)),
        }).inviteDone(),
        isTrue,
      );
    });

    test('지난 날보다 많은 접속일 · 모자란 레벨은 인정하지 않는다', () {
      final at = t0.add(Invite.wait);
      expect(
        inv({'invitedTs': t0, 'updatedAt': at, 'days': 30}).inviteDone(),
        isFalse,
      );
      // 초대 전에 플레이한 날은 빼고 센다
      expect(
        inv({'invitedTs': t0, 'updatedAt': at, 'days': 30, 'invitedDays': 24})
            .inviteDone(),
        isTrue,
      );
      expect(
        inv({'invitedTs': t0, 'updatedAt': at, 'level': 14}).inviteDone(),
        isFalse,
      );
    });

    test('부계정이 invitedAt=1 로 프로필을 써도 초대한 사람은 보상을 못 받는다', () async {
      final a = make('A');
      final ga = game();
      await a.ensureProfile(ga);
      server.profiles['alt'] = {
        'name': 'alt',
        'code': 'ABCDEFGH',
        'invitedBy': 'A',
        'invitedAt': 1,
        'level': 15,
        'days': 5,
        'updatedAt': now,
      };
      expect(await a.checkInvites(ga), 0);
      expect(a.invitees.single.profile.inviteDaysLeft(now), Invite.wait.inDays);
    });

    test('예전 앱으로 초대받은 친구는 새 앱에서 처음 쓸 때 서버 시각을 적는다', () async {
      final g = game()
        ..invitedBy = 'A'
        ..invitedAt = DateTime(2020);
      final b = make('B');
      await b.ensureProfile(g);
      expect(server.profiles['B']!['invitedTs'], now);
      expect(server.profiles['B']!['invitedDays'], g.stat(Stat.daysPlayed));
      // 다음 쓰기부터는 다시 적지 않는다
      final writes = server.profileWrites;
      now = now.add(const Duration(minutes: 5));
      await b.syncProfile(g);
      expect(server.profileWrites, writes);
    });
  });

  group('닉네임 (계정 이름 비공개)', () {
    test('예전에 계정 이름으로 올라간 프로필은 게임 닉네임으로 바꾸고 기기에 기억', () async {
      server.profiles['u1'] = {
        'name': 'Kim Minji',
        'code': 'ABCDEFGH',
        'level': 3,
      };
      server.codes['ABCDEFGH'] = 'u1';
      final s = make('u1', name: 'Kim Minji');
      final me = await s.ensureProfile(game());
      expect(me.name, isNot('Kim Minji'));
      expect(me.code, 'ABCDEFGH');
      expect(server.profiles['u1']!['name'], me.name);
      // 다시 시작해도 같은 닉네임
      final again = make('u1', name: 'Kim Minji');
      expect((await again.ensureProfile(game())).name, me.name);
    });

    test('직접 고친 이름은 그대로 (계정 이름과 같아도 이 기기에서 고른 것이면)', () async {
      final s = make('u1', name: '민트');
      await s.ensureProfile(game());
      await s.rename('보리 농장');
      expect(
        (await make('u1', name: '민트').ensureProfile(game())).name,
        '보리 농장',
      );
      // 10분 안에 또 바꾸면 막힌다 (D-211)
      expect(
        () => s.rename('민트'),
        throwsA(
          isA<SocialException>().having((e) => e.code, 'code', 'renameWait'),
        ),
      );
      now = now.add(const Duration(minutes: 11));
      await s.rename('민트');
      expect((await make('u1', name: '민트').ensureProfile(game())).name, '민트');
    });

    test('계정 이름과 다른 서버 이름은 건드리지 않는다', () async {
      server.profiles['u1'] = {'name': '초록 정원', 'code': 'ABCDEFGH'};
      server.codes['ABCDEFGH'] = 'u1';
      final me = await make('u1', name: 'Kim').ensureProfile(game());
      expect(me.name, '초록 정원');
    });
  });
}
