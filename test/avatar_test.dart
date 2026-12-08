import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/services/social_service.dart';
import 'package:mint_and_friends/ui/social_ui.dart';

/// 친구 창 내 아이콘: 친구 또는 '친구:의상' (D-208).
void main() {
  final other = Friends.all.firstWhere((f) => f.id != Friends.starter).id;
  final outfit = Outfits.all.first.id;

  test('친구 · 친구:의상은 그대로, 모르는 값은 기본으로', () {
    expect(safeAvatar(other), other);
    expect(safeAvatar('$other:$outfit'), '$other:$outfit');
    expect(avatarFriend('$other:$outfit'), other);
    expect(avatarOutfit('$other:$outfit'), outfit);
    expect(avatarOutfit(other), isNull);
    // 모르는 의상은 의상만 뺀다 (예전 앱 · 없어진 의상)
    expect(safeAvatar('$other:nope'), other);
    // 모르는 친구 · 빈 값 · null 은 시작 친구
    expect(safeAvatar('nobody'), Friends.starter);
    expect(safeAvatar(''), Friends.starter);
    expect(safeAvatar(null), Friends.starter);
    // 서버 규칙(avatar ≤ 24자)에 들어간다
    for (final f in Friends.all) {
      for (final o in Outfits.all) {
        expect('${f.id}:${o.id}'.length, lessThanOrEqualTo(24));
      }
    }
  });

  test('공개 프로필 저장 · 읽기에서 의상 아이콘이 남는다', () {
    final p = SocialProfile.fromMap('u1', {
      'name': 'a',
      'code': 'ABCDEF',
      'avatar': '$other:$outfit',
    });
    expect(p.avatar, '$other:$outfit');
    expect(SocialProfile.fromMap('u1', p.toMap()).avatar, '$other:$outfit');
    final bad = SocialProfile.fromMap('u1', {'avatar': 'x:y'});
    expect(bad.avatar, Friends.starter);
  });

  test('고를 수 있는 아이콘은 가진 친구(와 그 친구의 가진 의상)만', () {
    final g = GameState(random: Random(1), clock: () => DateTime(2026, 12, 10));
    final opts = avatarOptions(g);
    expect(opts, contains(Friends.starter));
    for (final o in opts) {
      expect(g.friends.contains(avatarFriend(o)), isTrue);
    }
  });
}
