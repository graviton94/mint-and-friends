import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/services/invite_referrer.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 친구 초대 흐름 (실기기 검수 대신 실제 코드로): 공유 문구 · 링크 · 설치 추천인 · 수동 입력 · 다이아 지급.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('공유 문구 · Play 링크 · 추천인: 같은 8자리 대문자 코드 (6개 언어)', () async {
    SharedPreferences.setMockInitialValues({});
    await L10n.instance.init();
    for (var seed = 0; seed < 200; seed++) {
      final code = FriendCode.generate(Random(seed));
      expect(code, matches(RegExp(r'^[A-Z2-9]{8}$')));
      final link = Invite.link(code);
      for (final lang in [
        'ko',
        'en',
        'ja',
        'es',
        'id',
        'vi',
        if (L10n.reviewLangs) ...['de', 'tr'],
      ]) {
        await L10n.instance.setLanguage(lang);
        final text = tr('share.text', {'code': code, 'link': link});
        final card = tr('share.code', {'code': code});
        expect(text, contains(code));
        expect(text, contains(link));
        expect(card, contains(code));
        expect(card.contains('-'), isFalse, reason: '$lang 엽서 코드 줄에 하이픈');
      }
      // Play 는 referrer 값을 한 번 풀어서 준다: 'code=XXXX'. 풀지 않은 값도 받는다.
      final raw = Uri.parse(link).queryParameters['referrer']!;
      expect(InviteReferrer.parse(raw), code);
      expect(InviteReferrer.parse(Uri.encodeComponent(raw)), code);
      expect(InviteReferrer.parse('$raw&utm_source=x'), code);
      // 수동 입력: 기존 하이픈 형식 · 새 8자리 · 소문자 · 공백
      final hy = '${code.substring(0, 4)}-${code.substring(4)}';
      for (final s in [code, hy, code.toLowerCase(), ' $hy ']) {
        expect(FriendCode.normalize(s), code, reason: s);
      }
    }
    expect(InviteReferrer.parse(null), isNull);
    expect(
      InviteReferrer.parse('utm_source=google-play&utm_medium=organic'),
      isNull,
    );
  });

  test('B 환영 다이아: 우편함 → 받기로 잔액 +50, 다시 해도 한 번', () {
    final b = GameState(random: Random(2));
    final before = b.gems;
    expect(b.canBeInvited, isTrue);
    expect(b.acceptInvite('uidA', 'A'), isTrue);
    expect(b.gems, before, reason: '받기 전엔 잔액 그대로 (우편함)');
    expect(b.claimMail('invite-welcome')!.gems, Invite.welcomeGems);
    expect(b.gems, before + Invite.welcomeGems);
    // 재실행: 저장 → 불러오기 뒤 같은 코드가 다시 와도
    final b2 = GameState(random: Random(2))..loadJson(b.toJson());
    expect(b2.acceptInvite('uidA', 'A'), isFalse);
    expect(b2.acceptInvite('uidC', 'C'), isFalse);
    expect(b2.claimMail('invite-welcome'), isNull);
    expect(b2.gems, before + Invite.welcomeGems);
  });

  test('B 가 Lv11 이상이면 초대 받을 수 없음', () {
    final b = GameState(random: Random(3))
      ..level = Invite.newPlayerMaxLevel + 1;
    expect(b.acceptInvite('uidA', 'A'), isFalse);
  });

  test('A 초대 보상: 조건 채운 친구마다 +100 한 번, 5명까지', () {
    final a = GameState(random: Random(4));
    final before = a.gems;
    expect(a.grantInviteReward('uidB', 'B'), isTrue);
    expect(a.gems, before);
    expect(a.claimMail('invite-uidB')!.gems, Invite.rewardGems);
    expect(a.gems, before + Invite.rewardGems);
    final a2 = GameState(random: Random(4))..loadJson(a.toJson());
    expect(a2.grantInviteReward('uidB', 'B'), isFalse);
    for (var i = 0; i < 4; i++) {
      expect(a2.grantInviteReward('u$i', 'x'), isTrue);
    }
    expect(a2.grantInviteReward('u9', 'x'), isFalse);
  });

  test('A 보상 조건: 초대 뒤 7일 · 5일 접속 · Lv15', () {
    final t0 = DateTime(2026, 12, 1).millisecondsSinceEpoch;
    SocialProfile p(int days, int level, int afterMs) =>
        SocialProfile.fromMap('uidB', {
          'name': 'B',
          'invitedTs': DateTime.fromMillisecondsSinceEpoch(t0),
          'updatedAt': DateTime.fromMillisecondsSinceEpoch(t0 + afterMs),
          'days': days,
          'level': level,
        });
    const d7 = 7 * 24 * 3600 * 1000;
    expect(p(5, 15, d7).inviteDone(), isTrue);
    expect(p(5, 15, d7 - 1000).inviteDone(), isFalse);
    expect(p(4, 15, d7).inviteDone(), isFalse);
    expect(p(5, 14, d7).inviteDone(), isFalse);
    // 7일 동안 접속일을 부풀려 적은 경우 (서버 시각 사이에 불가능)
    expect(p(20, 15, d7).inviteDone(), isFalse);
  });
}
