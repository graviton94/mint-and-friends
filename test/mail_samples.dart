import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/meta_ui.dart';
import 'package:material_ui/material_ui.dart';

/// 쪽지함 · 쪽지 창 (D-369) 점검용 쪽지들: 화면 시험들이 같이 쓴다.
Mail giftFrom(
  String friend,
  int n, {
  Reward reward = const Reward(energy: 15),
  DateTime? at,
  bool claimed = false,
}) => Mail(
  id: 'fg-$friend$n',
  kind: MailKind.friendGift,
  from: friend,
  titleKey: 'mail.friendGift.$n',
  reward: reward,
  at: at ?? DateTime(2026, 1, 1),
  claimed: claimed,
);

Mail letterFrom(String friend, int lv, {DateTime? at, bool claimed = false}) =>
    Mail(
      id: 'story-$friend-$lv',
      kind: MailKind.notice,
      from: friend,
      titleKey: 'story.letterTitle',
      bodyKey: 'story.$friend.$lv',
      reward: const Reward(energy: 20),
      at: at ?? DateTime(2026, 1, 1),
      claimed: claimed,
    );

/// 다른 유저 · 운영팀 · 정원사가 보내는 쪽지.
Map<String, Mail> otherMails() => {
  'social': Mail(
    id: 'gift-1',
    kind: MailKind.social,
    from: 'Alexandria Moore',
    titleKey: 'social.mail.gift',
    reward: const Reward(energy: 5),
    at: DateTime(2026, 1, 1),
  ),
  'invite': Mail(
    id: 'invite-1',
    kind: MailKind.social,
    from: 'Alexandria Moore',
    titleKey: 'mail.inviteReward',
    reward: const Reward(gems: 100),
    at: DateTime(2026, 1, 1),
  ),
  'welcome': Mail(
    id: 'welcome',
    kind: MailKind.notice,
    from: 'team',
    titleKey: 'mail.welcome',
    reward: const Reward(energy: 30, gems: 20, stars: 5, coins: 128000),
    at: DateTime(2026, 1, 1),
  ),
  'teaser': Mail(
    id: 'story-teaser',
    kind: MailKind.notice,
    from: 'gardener',
    titleKey: 'story.teaserTitle',
    bodyKey: 'story.teaser',
    reward: const Reward(energy: 50),
    at: DateTime(2026, 1, 1),
  ),
  'pass': Mail(
    id: 'pass-20260101',
    kind: MailKind.notice,
    from: 'team',
    titleKey: 'mail.passDaily',
    reward: const Reward(gems: 10),
    at: DateTime(2026, 1, 1),
  ),
  'update': Mail(
    id: 'update-1113',
    kind: MailKind.notice,
    from: 'team',
    titleKey: 'mail.updateTitle',
    args: const {'version': '1.3.0'},
    bodyKey: 'patch.1.3.0',
    reward: const Reward(energy: 30),
    at: DateTime(2026, 1, 1),
  ),
  'comp': Mail(
    id: 'comp-312',
    kind: MailKind.notice,
    from: 'team',
    titleKey: 'mail.comp312Title',
    bodyKey: 'mail.comp312',
    reward: const Reward(gems: 100),
    at: DateTime(2026, 1, 1),
  ),
  'beginner': Mail(
    id: 'beginner-2',
    kind: MailKind.notice,
    from: 'bori',
    titleKey: 'mail.beginner2',
    bodyKey: 'mail.beginner2Body',
    reward: const Reward(energy: 30, gems: 20),
    at: DateTime(2026, 1, 1),
  ),
};

/// 이 언어에서 그 친구의 가장 긴 한마디.
int longestGift(String friend) {
  var best = 0;
  for (var n = 1; n < 4; n++) {
    if (tr('mail.gift.$friend.$n').length >
        tr('mail.gift.$friend.$best').length) {
      best = n;
    }
  }
  return best;
}

/// 여러 쪽지가 섞인 쪽지함.
void fillMailbox(GameState g, {bool read = false}) {
  final t = g.now;
  g.mail
    ..clear()
    ..addAll([
      for (final (i, f) in ['danpung', 'mochi', 'bori', 'dotori'].indexed)
        giftFrom(
          f,
          longestGift(f),
          reward: i == 0
              ? const Reward(coins: 128000000)
              : const Reward(energy: 15),
          at: t.subtract(Duration(hours: 1 + i * 3)),
          claimed: read,
        ),
      letterFrom(
        'kwak',
        5,
        at: t.subtract(const Duration(hours: 20)),
        claimed: read,
      ),
      for (final m in otherMails().values)
        Mail(
          id: m.id,
          kind: m.kind,
          from: m.from,
          titleKey: m.titleKey,
          bodyKey: m.bodyKey,
          args: m.args,
          reward: m.reward,
          at: t.subtract(const Duration(days: 2)),
          claimed: read,
        ),
      giftFrom(
        'nabi',
        3,
        at: t.subtract(const Duration(days: 3)),
        claimed: true,
      ),
      letterFrom(
        'mochi',
        3,
        at: t.subtract(const Duration(days: 4)),
        claimed: true,
      ),
    ]);
}

/// 화면 점검에 넣는 쪽지 화면들. [friends] = 선물 창을 볼 친구.
Map<String, void Function(BuildContext, GameState)> mailScreens(
  Iterable<String> friends,
) => {
  'mailbox': (c, g) {
    fillMailbox(g);
    showMailSheet(c, g);
  },
  'mailbox read': (c, g) {
    fillMailbox(g, read: true);
    showMailSheet(c, g);
  },
  'mailbox empty': (c, g) {
    g.mail.clear();
    showMailSheet(c, g);
  },
  for (final f in friends)
    'mail gift $f': (c, g) {
      g.friends.add(f);
      showMailDetail(c, g, giftFrom(f, longestGift(f)));
    },
  'mail letter': (c, g) => showMailDetail(c, g, letterFrom('kwak', 5)),
  for (final k in otherMails().keys)
    'mail $k': (c, g) => showMailDetail(c, g, otherMails()[k]!),
};

/// 모든 친구.
Iterable<String> get allFriendIds => Friends.all.map((f) => f.id);
