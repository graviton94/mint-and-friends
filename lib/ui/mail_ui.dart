// 쪽지함 · 쪽지 창 (D-369).
import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import '../services/story_voice.dart';
import 'garden/garden_scene.dart';
import 'meta_ui.dart' show rewardText;
import 'sheets.dart';
import 'tomorrow_ui.dart';
import 'story_talk.dart' show friendTagColor;
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/reward_popup.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';
import 'widgets/settings_kit.dart';
import 'widgets/sprout_scrollbar.dart';
import 'widgets/top_toast.dart';

const _ink = Color(0xFF4A2F1B);
const _brown = Color(0xFF8A6A3A);
const _line = Color(0xFFF0D9A0);

// ---------------------------------------------------------------- 글

/// 보낸 이 이름. 다른 유저의 선물은 이름 그대로 ('team' 같은 이름이 운영팀으로 보이지 않게, D-339).
String mailFrom(Mail m) => m.kind == MailKind.social
    ? m.from
    : Friends.all.any((f) => f.id == m.from)
    ? friendName(m.from)
    : m.from == 'team'
    ? tr('mail.from.team')
    : m.from == 'gardener'
    ? tr('mail.from.gardener')
    : m.from;

/// 쪽지가 온 때: 방금 · n분 전 · n시간 전 · 어제 · n일 전.
String mailAgo(DateTime at, DateTime now) {
  final d = now.difference(at);
  if (d.inMinutes < 1) return tr('time.now');
  if (d.inMinutes < 60) return tr('time.min', {'n': d.inMinutes});
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(at.year, at.month, at.day);
  final days = today.difference(day).inDays;
  if (days == 0) return tr('time.hour', {'n': d.inHours});
  if (days == 1) return tr('time.yesterday');
  return tr('time.day', {'n': days});
}

/// 제목 (번역 키 또는 원격 글). 깜짝 선물은 그 친구의 말투로 (personas.md).
String mailTitle(Mail m) {
  if (m.kind == MailKind.friendGift) {
    final k = 'mail.gift.${m.from}.${m.titleKey.split('.').last}';
    if (L10n.instance.has(k)) return tr(k);
  }
  return m.text ?? tr(m.titleKey, {...m.args, 'name': mailFrom(m)});
}

String? mailBody(Mail m) {
  if (m.body != null && m.body!.trim().isNotEmpty) return m.body;
  final k = m.bodyKey;
  if (k == null) return null;
  // 회차 기념품 쪽지 (D-265): 받은 것 이름을 지금 언어로 한 줄씩
  final keeps = m.args['keeps'];
  final args = keeps == null
      ? m.args
      : {
          ...m.args,
          'list': [for (final x in keeps.split(',')) '• ${tr(x)}'].join('\n'),
        };
  return L10n.instance.has(k) ? tr(k, args) : tr('mail.updateBody');
}

/// 정원 패스 하루 다이아 쪽지 (D-249): 공지가 아니라 패스 혜택 모양으로.
bool isPassMail(Mail m) => m.id.startsWith('pass-');

/// 보낸 이 · 언제 왔는지 (D-125). 위에 보이는 글([shown], 없으면 제목)에 이미 이름이 있으면 때만.
String _senderLine(GameState game, Mail m, [String? shown]) {
  final from = m.id.startsWith('notice-') ? tr('mail.tagNotice') : mailFrom(m);
  final ago = mailAgo(m.at, game.now);
  // 일본어는 글자 사이에 보이지 않는 이음 글자가 있어 빼고 견준다
  String bare(String s) => s.replaceAll('\u2060', '');
  return bare(shown ?? mailTitle(m)).contains(bare(from))
      ? ago
      : '$from · $ago';
}

/// 창의 모습: 친구 · 공지 · 업데이트 · 정원 패스 · 그 밖의 선물.
enum _Look { friend, notice, update, pass, gift }

_Look _lookOf(GameState game, Mail m) {
  if (isPassMail(m)) return _Look.pass;
  if (m.id.startsWith('update-')) return _Look.update;
  if (_friendOf(game, m) != null) return _Look.friend;
  if (m.kind == MailKind.notice &&
      m.from == 'team' &&
      (m.id.startsWith('notice-') || mailBody(m) != null || !m.hasReward)) {
    return _Look.notice;
  }
  return _Look.gift;
}

/// 쪽지를 보낸 동물 친구 (없으면 null). 정원사의 편지는 다시 만난 뒤부터 캐모마일의 얼굴로.
String? _friendOf(GameState game, Mail m) {
  if (m.kind == MailKind.social) return null;
  if (m.from == 'gardener') {
    return game.friends.contains('monggeul') ? 'monggeul' : null;
  }
  return Friends.all.any((f) => f.id == m.from) ? m.from : null;
}

/// 그 친구가 사는 정원 (민트는 앞마당).
AreaDef _homeOf(String friend) => Garden.areas.firstWhere(
  (a) => a.decor.any((d) => d.bringsFriend == friend),
  orElse: () => Garden.areas.first,
);

/// 내 앞마당 우체통: 고른 디자인 그대로, 기본 디자인이면 이 계절 모습.
ArtRef _mailbox(GameState game) {
  final decor = Garden.areas.first.decor;
  final i = decor.indexWhere((d) => d.id == 'mailbox');
  final style = game.styleOf(0, i);
  if (style != 0) return Art.decor(decor[i], style: style);
  final now = ArtRef('assets/art/decor/mailbox_${Season.key}.webp', '');
  return now.available ? now : Art.decor(decor[i]);
}

ArtRef _iconOf(Mail m) => Art.icon(
  isPassMail(m)
      ? 'garden_pass'
      : m.kind == MailKind.social
      ? 'gift'
      : m.id.startsWith('update-')
      ? 'party'
      : m.from == 'gardener'
      ? 'diary'
      : m.id.startsWith('notice-') || mailBody(m) != null
      ? 'notice'
      : 'letter',
);

// ---------------------------------------------------------------- 쪽지함

Future<void> showMailSheet(BuildContext context, GameState game) {
  game.seenTomorrowMail();
  return showGameSheet(context, game, () => MailBox(game: game));
}

/// 쪽지함: 우체통 앞에 쪽지를 보낸 친구들이 와 있고, 새 쪽지와 지난 쪽지를 나눠 보여 준다.
/// 누르면 쪽지 창 · 모두 받기 · 골라 지우기 · 읽은 쪽지는 14일 뒤 자동으로 지워진다.
class MailBox extends StatefulWidget {
  const MailBox({super.key, required this.game});
  final GameState game;
  @override
  State<MailBox> createState() => _MailBoxState();
}

class _MailBoxState extends State<MailBox> with SingleTickerProviderStateMixin {
  bool _select = false;
  final Set<String> _picked = {};

  /// 이번에 창을 연 뒤로 새 쪽지였던 것. 받아도 자리를 지키고 도장만 찍힌다.
  final Set<String> _fresh = {};

  /// '모두 받기' 로 도장이 찍히는 차례.
  final List<String> _sealing = [];
  late final _seal = AnimationController(vsync: this);

  /// 도장이 다 찍힐 때까지 위 그림 · 버튼을 그대로 둔다 (줄이 밀려 올라가지 않게).
  List<Mail>? _hold;

  GameState get game => widget.game;

  @override
  void dispose() {
    _seal.dispose();
    super.dispose();
  }

  void _claimAll(List<Mail> fresh) {
    if (_hold != null) return;
    _hold = fresh.where((m) => !m.claimed).toList();
    sfx(Sfx.coin);
    haptic(Haptic.tap);
    _sealing
      ..clear()
      ..addAll([
        for (final m in fresh)
          if (!m.claimed && m.hasReward) m.id,
      ]);
    final r = game.claimAllMail();
    setState(() {});
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    // 위에서부터 톡톡톡 (많아도 1초 안에)
    _seal.duration = Duration(milliseconds: 380 + 90 * min(_sealing.length, 6));
    void show() {
      if (!mounted) return;
      setState(() => _hold = null);
      if (rewardText(r).isEmpty) return;
      RewardPopup.show(context, r, title: tr('reward.mail'));
    }

    if (still) {
      _seal.value = 1;
      show();
    } else {
      _seal.forward(from: 0).whenComplete(show);
    }
  }

  void _delete() {
    final d = game.deleteMail(_picked);
    setState(() {
      _picked.clear();
      _select = false;
    });
    if (rewardText(d.reward).isNotEmpty) {
      // 안 받은 선물은 받고 지웠다
      sfx(Sfx.coin);
      RewardPopup.show(context, d.reward, title: tr('mail.deletedClaimed'));
    } else {
      sfx(Sfx.tap);
      if (d.count > 0) {
        TopToast.show(context, tr('mail.deleted', {'n': d.count}));
      }
    }
  }

  Animation<double>? _sealOf(String id) {
    final i = _sealing.indexOf(id);
    if (i < 0) return null;
    final all = _seal.duration!.inMilliseconds, from = 90 * min(i, 6);
    return CurvedAnimation(
      parent: _seal,
      curve: Interval(from / all, min(1, (from + 380) / all)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // 새 쪽지가 위로: 받은 시각 순서 (D-202)
    final mails = [...game.mail]..sort((x, y) => y.at.compareTo(x.at));
    for (final m in mails) {
      if (!m.claimed) _fresh.add(m.id);
    }
    final fresh = [
      for (final m in mails)
        if (_fresh.contains(m.id)) m,
    ];
    final past = [
      for (final m in mails)
        if (!_fresh.contains(m.id)) m,
    ];
    final unread = _hold ?? fresh.where((m) => !m.claimed).toList();
    return SheetFrame(
      title: tr('mail.title'),
      pinned: _select ? _tools(mails) : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!_select) ...[
            _MailYard(game: game, unread: unread),
            // 하나뿐이면 그 쪽지를 눌러 받는다
            if (unread.where((m) => m.hasReward).length > 1) ...[
              const SizedBox(height: 10),
              SizedBox(
                height: 54,
                child: FilledButton(
                  style: framedButton(FilledButton.styleFrom(), 'button_green'),
                  onPressed: () => _claimAll(fresh),
                  child: FitLine.oneLine(
                    tr('ach.claimAll', {
                      'n': unread.where((m) => m.hasReward).length,
                    }),
                    style: const TextStyle(fontSize: 19, color: Colors.white),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
          ],
          if (!_select && game.tomorrowGift != null) _TomorrowRow(game: game),
          for (final m in fresh) _row(m, fresh: true),
          if (past.isNotEmpty) _pastTitle(),
          for (final m in past) _row(m, fresh: false),
          if (mails.isNotEmpty) ...[
            const SizedBox(height: 4),
            IconText(
              tr('mail.autoDelete', {'d': MailConfig.keepRead.inDays}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: _brown),
            ),
          ],
        ],
      ),
    );
  }

  Widget _row(Mail m, {required bool fresh}) => _MailRow(
    key: ValueKey(m.id),
    game: game,
    mail: m,
    fresh: fresh,
    seal: _sealOf(m.id),
    picked: _select ? _picked.contains(m.id) : null,
    onTap: _select
        ? () => setState(() {
            if (!_picked.remove(m.id)) _picked.add(m.id);
          })
        : () => showMailDetail(context, game, m),
  );

  /// '지난 쪽지' 와 골라 지우기.
  Widget _pastTitle() => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Row(
      children: [
        Expanded(
          child: FitLine.oneLine(
            tr('mail.past'),
            style: const TextStyle(fontSize: 16, color: _brown),
          ),
        ),
        if (!_select)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              sfx(Sfx.tap);
              setState(() => _select = true);
            },
            // 보이는 크기는 그대로, 누르는 곳만 44
            child: Container(
              constraints: const BoxConstraints(minHeight: 34, minWidth: 64),
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(17),
                border: Border.all(color: _line, width: 2),
              ),
              child: Text(
                tr('mail.select'),
                style: const TextStyle(fontSize: 14, color: _ink),
              ),
            ),
          ),
      ],
    ),
  );

  /// 고르는 동안 제목 아래에 붙박는 줄.
  Widget _tools(List<Mail> mails) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Row(
      children: [
        Expanded(
          child: SetButton(
            tr('mail.pickAll'),
            onPressed: () => setState(() {
              _picked
                ..clear()
                ..addAll([for (final m in mails) m.id]);
            }),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: SetButton(
            tr('mail.deleteN', {'n': _picked.length}),
            kind: SetKind.danger,
            onPressed: _picked.isEmpty ? null : _delete,
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: SetButton(
            tr('common.cancel'),
            onPressed: () => setState(() {
              _select = false;
              _picked.clear();
            }),
          ),
        ),
      ],
    ),
  );
}

/// 쪽지함 위 그림: 내 우체통과, 새 쪽지를 보낸 친구들 (셋까지). 새 쪽지가 없으면 민트가 지키고 있다.
class _MailYard extends StatelessWidget {
  const _MailYard({required this.game, required this.unread});
  final GameState game;
  final List<Mail> unread;

  @override
  Widget build(BuildContext context) {
    final cast = {for (final m in unread) ?_friendOf(game, m)}.take(3).toList();
    final quiet = unread.isEmpty;
    if (cast.isEmpty) cast.add('bori');
    final bg = Art.areaBackground(Garden.areas.first);
    return RoundFrame(
      radius: 18,
      line: _line,
      child: AspectRatio(
        aspectRatio: quiet ? 2.05 : 2.5,
        child: LayoutBuilder(
          builder: (_, c) {
            final w = c.maxWidth, h = c.maxHeight;
            // 우체통은 왼쪽, 친구들은 그 옆으로 나란히
            final xs = switch (cast.length) {
              1 => const [0.62],
              2 => const [0.53, 0.79],
              _ => const [0.44, 0.66, 0.88],
            };
            final size =
                h *
                (quiet
                    ? 0.62
                    : cast.length == 1
                    ? 0.76
                    : 0.65);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: bg.available
                      ? Image.asset(
                          bg.path,
                          fit: BoxFit.cover,
                          alignment: const Alignment(0, -0.2),
                          filterQuality: FilterQuality.medium,
                        )
                      : ColoredBox(color: Color(Garden.areas.first.ground)),
                ),
                _stand(
                  _mailbox(game),
                  w * 0.17,
                  h * 0.03,
                  h * (quiet ? 0.62 : 0.88),
                ),
                for (final (i, id) in cast.indexed)
                  _friendArt(game, id, w * xs[i], h * 0.03, size, wave: i == 0),
                if (quiet)
                  Positioned(
                    left: w * 0.1,
                    right: w * 0.04,
                    bottom: h * 0.03 + size * 0.95,
                    child: GardenBubble(
                      text: tr('mail.none'),
                      tailX: w * (xs[0] - 0.1),
                      oneLine: true,
                      size: 16,
                    ),
                  )
                else
                  Positioned(
                    top: 7,
                    right: 9,
                    child: MailTag(
                      tr('mail.newN', {'n': unread.length}),
                      color: const Color(0xFFD8543A),
                      max: w * 0.6,
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// 그림 위의 작은 이름표 (정원 공개 창의 이름표와 같은 모양).
class MailTag extends StatelessWidget {
  const MailTag(
    this.text, {
    super.key,
    required this.color,
    required this.max,
    this.size = 14,
  });
  final String text;
  final Color color;
  final double max, size;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(maxWidth: max),
    padding: const EdgeInsets.fromLTRB(12, 2, 12, 3),
    decoration: BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: Colors.white, width: 2),
      boxShadow: const [
        BoxShadow(color: Color(0x40000000), offset: Offset(0, 2)),
      ],
    ),
    child: FitLine.oneLine(
      text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: size, color: Colors.white),
    ),
  );
}

/// 땅에 서 있는 그림 (발밑 그늘 포함). [x] = 가운데, [bottom] = 발 높이.
Widget _stand(
  ArtRef art,
  double x,
  double bottom,
  double size, {
  double shade = 0.2,
  bool flip = false,
}) => Positioned(
  left: x - size / 2,
  bottom: bottom,
  width: size,
  height: size,
  child: Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        left: size * shade,
        right: size * shade,
        bottom: 0,
        height: size * 0.12,
        child: const DecoratedBox(
          decoration: ShapeDecoration(
            shape: OvalBorder(),
            color: Color(0x2E3A2A10),
          ),
        ),
      ),
      Positioned.fill(
        child: ArtImage(art, size: size, flipX: flip),
      ),
    ],
  ),
);

Widget _friendArt(
  GameState game,
  String id,
  double x,
  double bottom,
  double size, {
  bool wave = false,
}) {
  final f = Friends.byId(id), outfit = game.outfitOf(id);
  final pose = wave ? Art.friendPose(f, 'wave', outfit: outfit) : null;
  return _stand(
    pose ?? Art.friend(f, happy: true, outfit: outfit),
    x,
    bottom,
    size,
  );
}

/// 받은 보상을 그림과 수로 하나씩.
List<(ArtRef, String)> _rewards(Reward r) => [
  if (r.gems > 0) (Art.icon('diamond'), '${r.gems}'),
  if (r.stars > 0) (Art.icon('star'), fmt(r.stars.toDouble())),
  if (r.coins > 0) (Art.icon('coin'), fmt(r.coins.toDouble())),
  if (r.energy > 0) (Art.icon('energy'), '${r.energy}'),
];

/// 받았다는 꽃 도장. [t] 0 → 1: 크게 떠 있다가 쿵 내려찍힌다.
class MailSeal extends StatelessWidget {
  const MailSeal({super.key, required this.size, this.t});
  final double size;

  /// 비우면 이미 찍힌 도장.
  final Animation<double>? t;

  @override
  Widget build(BuildContext context) {
    final mark = Semantics(
      label: tr('mail.claimed'),
      child: Transform.rotate(
        angle: -0.2,
        child: ArtImage(Art.icon('stamp'), size: size),
      ),
    );
    final a = t;
    if (a == null) return mark;
    return AnimatedBuilder(
      animation: a,
      child: mark,
      builder: (_, child) {
        final v = a.value;
        if (v <= 0) return SizedBox.square(dimension: size);
        // 앞 절반은 내려오기, 뒤 절반은 살짝 눌렸다 펴지기
        final down = Curves.easeInCubic.transform((v / 0.5).clamp(0.0, 1.0));
        final rest = ((v - 0.5) / 0.5).clamp(0.0, 1.0);
        return Opacity(
          opacity: (v / 0.25).clamp(0.0, 1.0),
          child: Transform.scale(
            scale: 2.2 - 1.2 * down - sin(rest * pi) * 0.1,
            child: child,
          ),
        );
      },
    );
  }
}

/// 보낸 이의 얼굴: 친구마다 다른 색 동그라미. 운영 쪽지는 그림.
class _MailFace extends StatelessWidget {
  const _MailFace({required this.game, required this.mail, required this.size});
  final GameState game;
  final Mail mail;
  final double size;

  @override
  Widget build(BuildContext context) {
    final who = _friendOf(game, mail);
    final tint = who != null
        ? friendTagColor(who)
        : switch (_lookOf(game, mail)) {
            _Look.pass => const Color(0xFF8A5CC0),
            _Look.update => const Color(0xFF5BAE6A),
            _Look.notice => const Color(0xFFE5793B),
            _ => const Color(0xFFE08A9A),
          };
    final art = size * 1.3;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Color.lerp(Colors.white, tint, 0.24),
        border: Border.all(
          color: Color.lerp(Colors.white, tint, 0.62)!,
          width: 2,
        ),
      ),
      child: ClipOval(
        child: who == null
            ? Center(child: ArtImage(_iconOf(mail), size: size * 0.64))
            : OverflowBox(
                maxWidth: art,
                maxHeight: art,
                alignment: const Alignment(0, -0.5),
                child: ArtImage(
                  Art.friend(
                    Friends.byId(who),
                    happy: true,
                    outfit: game.outfitOf(who),
                  ),
                  size: art,
                ),
              ),
      ),
    );
  }
}

/// 쪽지 한 줄: 얼굴 · 한마디 · 보낸 이와 때. 오른쪽은 들어 있는 선물, 받았으면 도장.
/// 내일 열리는 편지 (D-396): 1 · 2일째에 쪽지함 맨 위. 누르면 무엇이 오는지 보여 준다.
class _TomorrowRow extends StatelessWidget {
  const _TomorrowRow({required this.game});
  final GameState game;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.open);
        showTomorrow(context, game, 'mail');
      },
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF6DC),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE9B23C), width: 2),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 52,
              height: 52,
              child: Center(child: ArtImage(Art.icon('letter'), size: 46)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FitLine(
                    tr('tomorrow.mail'),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 17, color: _ink),
                  ),
                  const SizedBox(height: 3),
                  FitLine(
                    tr('tomorrow.mailSub'),
                    maxLines: 2,
                    style: const TextStyle(fontSize: 14, color: _brown),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            ArtImage(Art.ui('lock', ''), size: 30),
          ],
        ),
      ),
    ),
  );
}

class _MailRow extends StatelessWidget {
  const _MailRow({
    super.key,
    required this.game,
    required this.mail,
    required this.fresh,
    required this.onTap,
    this.seal,
    this.picked,
  });
  final GameState game;
  final Mail mail;
  final bool fresh;
  final VoidCallback onTap;
  final Animation<double>? seal;

  /// 골라 지우는 동안: 골랐는지 (null 이면 고르는 중이 아님).
  final bool? picked;

  @override
  Widget build(BuildContext context) {
    final on = picked ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.fromLTRB(10, fresh ? 10 : 7, 12, fresh ? 10 : 7),
          decoration: BoxDecoration(
            color: on
                ? const Color(0xFFFFF1C9)
                : fresh
                ? Colors.white
                : const Color(0xFFF8ECD2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on
                  ? const Color(0xFFF2B33D)
                  : fresh
                  ? _line
                  : const Color(0x00F8ECD2),
              width: 2,
            ),
          ),
          child: Row(
            children: [
              if (picked != null) ...[
                _PickBox(on: on),
                const SizedBox(width: 10),
              ],
              _MailFace(game: game, mail: mail, size: fresh ? 52 : 42),
              const SizedBox(width: 12),
              Expanded(
                child: _RowText(game: game, mail: mail, fresh: fresh),
              ),
              ?_side(),
            ],
          ),
        ),
      ),
    );
  }

  /// 들어 있는 선물. 받으면 그 위에 도장이 찍힌다 (칸 너비는 그대로라 글줄이 움직이지 않는다).
  Widget? _side() {
    if (!mail.hasReward) {
      if (mail.claimed) return null;
      return Container(
        width: 10,
        height: 10,
        margin: const EdgeInsets.only(left: 10),
        decoration: const BoxDecoration(
          color: Color(0xFFE5533B),
          shape: BoxShape.circle,
        ),
      );
    }
    final stamp = MailSeal(size: fresh ? 46 : 34, t: seal);
    if (!fresh) {
      return Padding(padding: const EdgeInsets.only(left: 10), child: stamp);
    }
    final gifts = _gifts();
    return Padding(
      padding: const EdgeInsets.only(left: 10),
      child: !mail.claimed
          ? gifts
          : Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                FadeTransition(
                  opacity:
                      seal?.drive(Tween(begin: 1, end: 0.4)) ??
                      const AlwaysStoppedAnimation(0.4),
                  child: gifts,
                ),
                stamp,
              ],
            ),
    );
  }

  Widget _gifts() => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (i, (art, n)) in _rewards(mail.reward).indexed)
        Container(
          margin: EdgeInsets.only(top: i == 0 ? 0 : 4),
          constraints: const BoxConstraints(minWidth: 62),
          padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3CF),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ArtImage(art, size: 20),
              const SizedBox(width: 4),
              Text(n, style: const TextStyle(fontSize: 16, color: _ink)),
            ],
          ),
        ),
    ],
  );
}

/// 쪽지 한 줄의 글: 한마디 + 보낸 이와 때.
/// 한마디는 글씨를 1만 줄여 한 줄이 되면 한 줄로, 아니면 두 줄 안에 (14 까지).
/// 그래도 길면 뒤 문장부터 뺀다 (다 읽는 것은 창에서).
class _RowText extends StatelessWidget {
  const _RowText({required this.game, required this.mail, required this.fresh});
  final GameState game;
  final Mail mail;
  final bool fresh;

  TextStyle _style(double size) => TextStyle(
    fontSize: size,
    height: 1.25,
    color: fresh ? _ink : const Color(0xFF75593A),
  );

  /// 보일 글과 글씨 크기. 크기 null = 말 덩어리 하나가 칸보다 길다 (줄여서 넣는다).
  (String, double?) _pick(BuildContext context, double width) {
    final scaler = MediaQuery.textScalerOf(context);
    final base = DefaultTextStyle.of(context).style;
    TextPainter lay(String t, double size, {bool wrap = false}) {
      final st = appFontStyle(base.merge(_style(size)));
      return TextPainter(
        text: TextSpan(
          text: wrap ? proseLayout(t, st, width, scaler, compact: true) : t,
          style: st,
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout(maxWidth: wrap ? width : double.infinity);
    }

    int lines(String t, double size) {
      final tp = lay(t, size, wrap: true);
      final n = tp.computeLineMetrics().length;
      tp.dispose();
      return n;
    }

    // 말 덩어리(낱말)가 모두 칸에 들어가야 그 가운데가 끊기지 않는다
    bool whole(String t, double size) => unbreakable(t).every((w) {
      final tp = lay(w, size);
      final ok = tp.width <= width * 0.98;
      tp.dispose();
      return ok;
    });

    final all = mailTitle(mail);
    final sizes = fresh ? const [16.0, 15.0, 14.0] : const [15.0, 14.0];
    final parts = splitSentences(all).split('\n');
    for (var n = parts.length; n > 0; n--) {
      final t = n == parts.length ? all : parts.take(n).join(' ');
      final size =
          sizes.take(2).where((s) => lines(t, s) == 1).firstOrNull ??
          sizes.where((s) => whole(t, s) && lines(t, s) <= 2).firstOrNull;
      if (size != null) return (t, size);
    }
    final t = parts.first;
    return (t, sizes.where((s) => whole(t, s)).firstOrNull);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final (text, size) = _pick(context, c.maxWidth);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          size == null
              ? FitLine(text, minScale: 0.85, style: _style(fresh ? 16 : 15))
              : ProseText(text, compact: true, style: _style(size)),
          const SizedBox(height: 2),
          FitLine(
            _senderLine(game, mail, text),
            minScale: 0.9,
            style: const TextStyle(fontSize: 13, color: _brown),
          ),
        ],
      );
    },
  );
}

/// 선택 상자 (체크 표시).
class _PickBox extends StatelessWidget {
  const _PickBox({required this.on});
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
    width: 26,
    height: 26,
    decoration: BoxDecoration(
      color: on ? const Color(0xFF6CC58A) : const Color(0xFFFFFBF0),
      borderRadius: BorderRadius.circular(7),
      border: Border.all(color: const Color(0xFF7A5230), width: 2),
    ),
    child: on
        ? const Icon(Icons.check_rounded, size: 18, color: Colors.white)
        : null,
  );
}

// ---------------------------------------------------------------- 쪽지 창

/// 쪽지 한 통을 펼친다. 선물이 없는 쪽지는 닫으면 읽은 것이 된다.
/// 선물을 받았으면 창이 닫히면서 무엇을 받았는지 축하 창으로 보여 준다 ('모두 받기' 와 같게, D-374).
Future<void> showMailDetail(
  BuildContext context,
  GameState game,
  Mail m,
) async {
  final root = Navigator.of(context, rootNavigator: true);
  final claimable = m.hasReward && !m.claimed;
  await showDialog<void>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (_) => MailWindow(game: game, mail: m),
  );
  game.readMail(m.id);
  if (!claimable || !m.claimed || !root.mounted) return;
  RewardPopup.show(root.context, m.reward, title: tr('reward.mail'));
}

/// 쪽지 창: 보낸 친구가 자기 정원에서 손을 흔들고, 짧은 말은 말풍선으로 · 긴 글은 편지지로.
/// 받기를 누르면 선물 칸에 꽃 도장이 쿵 찍히고 창이 스스로 닫힌다.
class MailWindow extends StatefulWidget {
  const MailWindow({super.key, required this.game, required this.mail});
  final GameState game;
  final Mail mail;
  @override
  State<MailWindow> createState() => _MailWindowState();
}

class _MailWindowState extends State<MailWindow> with TickerProviderStateMixin {
  /// 친구가 한 걸음 나와 말한다.
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 760),
  );

  /// 받은 도장.
  late final _seal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Timer? _leave;
  bool _spoke = false, _hit = false, _taken = false;

  static const double _bubbleSize = 17;

  GameState get game => widget.game;
  Mail get m => widget.mail;
  late final _Look look = _lookOf(game, m);
  late final String? who = _friendOf(game, m);
  late final String? body = mailBody(m);

  /// 받기 전에 연 창인지 (버튼 글은 닫힐 때까지 그대로).
  late final bool _claimable = m.hasReward && !m.claimed;

  /// 한마디만 적힌 친구의 쪽지: 말풍선으로 말한다.
  bool get _says => who != null && body == null;

  @override
  void initState() {
    super.initState();
    if (m.claimed && m.hasReward) _seal.value = 1;
    _in.addListener(() {
      if (_spoke || !_says || _in.value < 0.5) return;
      _spoke = true;
      StoryVoice.instance.say(who!, const Duration(milliseconds: 800));
    });
    _seal.addListener(() {
      if (_hit || !_taken || _seal.value < 0.5) return;
      _hit = true;
      sfx(Sfx.place);
      haptic(Haptic.double);
    });
    sfx(Sfx.open);
  }

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_still) {
      _in.value = 1;
    } else if (_in.value == 0) {
      _in.forward();
    }
  }

  @override
  void dispose() {
    _leave?.cancel();
    if (_spoke) StoryVoice.instance.stop();
    _in.dispose();
    _seal.dispose();
    super.dispose();
  }

  void _close() {
    if (mounted && (ModalRoute.of(context)?.isCurrent ?? false)) {
      Navigator.pop(context);
    }
  }

  void _press() {
    if (!_claimable || _taken) {
      sfx(Sfx.tap);
      return _close();
    }
    if (game.claimMail(m.id) == null) return _close();
    sfx(Sfx.tap); // 동전 소리는 뒤이어 뜨는 축하 창에서
    haptic(Haptic.tap);
    setState(() => _taken = true);
    if (_still) {
      _seal.value = 1;
    } else {
      _seal.forward();
    }
    _leave = Timer(const Duration(milliseconds: 750), _close);
  }

  double _t(double a, double b, [Curve curve = Curves.easeOutCubic]) =>
      curve.transform(((_in.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final short = size.height < 700;
    final ratio = body != null
        ? (short ? 2.3 : 1.85)
        : look == _Look.pass
        ? 1.75
        : (short ? 1.75 : 1.32);
    final ago = mailAgo(m.at, game.now);
    final (title, sub) = switch (look) {
      _Look.friend when body == null => (
        tr('back.giftOf', {'name': mailFrom(m)}),
        ago,
      ),
      _Look.pass => (tr('mail.passDaily'), tr('mail.passNote')),
      _Look.gift when body == null => (tr('reward.mail'), ago),
      _Look.friend || _Look.gift => (mailTitle(m), _senderLine(game, m)),
      _ => (mailTitle(m), ago),
    };
    return RichDialog(
      bandRatio: ratio,
      fadeFrom: 0.8,
      band: _band(),
      front: LayoutBuilder(
        builder: (_, c) => AnimatedBuilder(
          animation: Listenable.merge([_in, _seal]),
          builder: (inner, _) => Stack(
            clipBehavior: Clip.none,
            children: _people(inner, c.maxWidth, c.maxHeight),
          ),
        ),
      ),
      tag: switch (look) {
        _Look.notice => tr('mail.tagNotice'),
        _Look.update => tr('mail.tagUpdate'),
        _Look.pass => tr('notice.gpTag'),
        _ => null,
      },
      tagColor: switch (look) {
        _Look.notice => const Color(0xFFD9662A),
        _Look.pass => const Color(0xFF8A5CC0),
        _ => const Color(0xFF4C8F3C),
      },
      title: title,
      titleLines: 2,
      titleSize: 23,
      subtitle: sub,
      onClose: _close,
      body: [
        if (body != null) ...[
          const SizedBox(height: 10),
          _LetterPaper(
            body: body!,
            sign: look == _Look.friend ? mailFrom(m) : null,
            max: _paperMax(size, ratio),
          ),
        ] else if (look == _Look.gift || look == _Look.notice) ...[
          const SizedBox(height: 6),
          ProseText(
            mailTitle(m),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16.5, height: 1.4, color: _ink),
          ),
        ],
      ],
      // 선물 칸은 버튼과 함께 아래에 붙박는다: 글이 길어도 가려지지 않게 (D-374)
      actions: [
        if (m.hasReward)
          Padding(padding: const EdgeInsets.only(bottom: 4), child: _gifts()),
        SizedBox(
          height: 56,
          child: FilledButton(
            style: framedButton(FilledButton.styleFrom(), 'button_green'),
            onPressed: _press,
            child: FitLine.oneLine(
              tr(_claimable ? 'mail.claim' : 'common.ok'),
              style: const TextStyle(fontSize: 20, color: Colors.white),
            ),
          ),
        ),
      ],
    );
  }

  /// 편지지가 쓸 수 있는 높이: 화면에서 그림 · 제목 · 선물 · 버튼을 뺀 나머지.
  double _paperMax(Size size, double ratio) {
    final w = min(size.width - (size.width < 360 ? 24 : 40), 460.0);
    // 창 안에서는 상태 줄 · 내비게이션 막대 여백이 이미 0 으로 보인다. 화면에서 바로 잰다
    final pad = MediaQueryData.fromView(View.of(context)).padding;
    final rest =
        size.height -
        pad.vertical -
        32 -
        w / ratio -
        74 -
        (m.hasReward ? (_rewards(m.reward).length == 4 ? 152 : 82) : 0) -
        100;
    return rest.clamp(140.0, 420.0);
  }

  // ------------------------------------------------ 그림 띠

  Widget _band() {
    if (look == _Look.pass) {
      return RichBand.image(
        'assets/art/events/garden_pass_banner.webp',
        fallback: RichBand.art(ArtImage(Art.icon('garden_pass'), size: 96), [
          const Color(0xFFE4F3D2),
          const Color(0xFFC8E6B0),
        ]),
      );
    }
    final def = who == null ? Garden.areas.first : _homeOf(who!);
    final bg = Art.areaBackground(def);
    return bg.available
        ? Image.asset(
            bg.path,
            fit: BoxFit.cover,
            alignment: const Alignment(0, 0.1),
            filterQuality: FilterQuality.medium,
          )
        : ColoredBox(color: Color(def.ground));
  }

  List<Widget> _people(BuildContext inner, double w, double h) {
    switch (look) {
      case _Look.pass:
        return const [];
      case _Look.notice || _Look.update:
        final art = Art.frame(
          look == _Look.update ? 'mail_update' : 'mail_notice',
        );
        final p = _t(0, 0.55, Curves.easeOutBack);
        final size = h * 0.94;
        return [
          Positioned(
            left: (w - size) / 2,
            bottom: h * 0.01,
            child: Transform.scale(
              scale: 0.9 + 0.1 * p,
              alignment: Alignment.bottomCenter,
              child: ArtImage(art, size: size),
            ),
          ),
        ];
      case _Look.friend:
        return _friendScene(inner, w, h);
      case _Look.gift:
        return _giftScene(w, h);
    }
  }

  /// 우체통 옆에서 손을 흔드는 친구.
  List<Widget> _friendScene(BuildContext inner, double w, double h) {
    final box = min(w * 0.38, h * (_says ? 0.56 : 0.84));
    final size = min(w * 0.46, h * (_says ? 0.62 : 0.88));
    final foot = h * 0.04, x = w * (_says ? 0.38 : 0.36);
    final step = _t(0, 0.5, Curves.easeOutBack);
    return [
      _stand(_mailbox(game), w * 0.79, foot, box),
      Positioned.fill(
        child: Opacity(
          opacity: _t(0, 0.2),
          child: Transform.translate(
            offset: Offset(0, size * 0.22 * (1 - step)),
            child: Stack(
              clipBehavior: Clip.none,
              children: [_friendArt(game, who!, x, foot, size, wave: true)],
            ),
          ),
        ),
      ),
      if (_says) _bubble(inner, w, x, foot + size * 0.95),
    ];
  }

  /// 우체통 앞에 놓인 선물 상자. 받으면 뚜껑이 열린다. 글만 있는 편지는 봉투가 놓인다.
  List<Widget> _giftScene(double w, double h) {
    final box = min(w * 0.44, h * 0.82), size = min(w * 0.34, h * 0.52);
    final foot = h * 0.04;
    final open = _taken || (m.hasReward && m.claimed);
    final pop = _taken ? sin(_seal.value * pi) * 0.12 : 0.0;
    final step = _t(0, 0.5, Curves.easeOutBack);
    return [
      _stand(_mailbox(game), w * 0.36, foot, box),
      Positioned(
        left: w * 0.68 - size / 2,
        bottom: foot,
        child: Transform.scale(
          scale: 0.8 + 0.2 * step + pop,
          alignment: Alignment.bottomCenter,
          child: ArtImage(
            Art.icon(
              body != null
                  ? 'letter'
                  : open
                  ? 'renew_gift_open'
                  : 'renew_gift_closed',
            ),
            size: size,
          ),
        ),
      ),
    ];
  }

  /// [inner] = 창 안의 글꼴을 아는 자리.
  Widget _bubble(BuildContext inner, double w, double x, double bottom) {
    final t = _t(0.42, 0.8);
    if (t <= 0) return const SizedBox.shrink();
    final line = mailTitle(m);
    // 짧은 말은 말풍선도 짧게 (그리는 글꼴과 똑같이 잰다). 좌우 여백 28
    final scaler = MediaQuery.textScalerOf(inner);
    final style = appFontStyle(
      DefaultTextStyle.of(inner).style.copyWith(fontSize: _bubbleSize),
    );
    final most = w * 0.78;
    final tp = TextPainter(
      text: TextSpan(
        text: proseLayout(line, style, most - 28, scaler, compact: true),
        style: style,
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final bw = min(most, tp.width / 0.95 + 30);
    tp.dispose();
    final left = (x - bw * 0.5).clamp(w * 0.04, w * 0.96 - bw);
    return Positioned(
      left: left,
      width: bw,
      bottom: bottom,
      child: Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - t)),
          child: GardenBubble(
            text: line,
            tailX: x - left,
            compact: true,
            size: _bubbleSize,
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------ 선물 칸

  Widget _gifts() {
    final list = _rewards(m.reward);
    // 넷이면 두 칸씩 두 줄
    final cols = list.length == 4 ? 2 : list.length;
    return LayoutBuilder(
      builder: (_, c) {
        final tile = min(152.0, (c.maxWidth - 8 * (cols - 1)) / cols);
        return Center(
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              SizedBox(
                width: tile * cols + 8 * (cols - 1),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [for (final (art, n) in list) _gift(art, n, tile)],
                ),
              ),
              if (_taken || m.claimed)
                Positioned(
                  right: cols == 1 ? -20 : -8,
                  top: -12,
                  child: MailSeal(size: 58, t: _seal),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _gift(ArtRef art, String n, double width) => Container(
    width: width,
    height: 62,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _line, width: 2),
    ),
    child: FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        children: [
          ArtImage(art, size: 34),
          const SizedBox(width: 6),
          Text('+$n', style: const TextStyle(fontSize: 24, color: _ink)),
        ],
      ),
    ),
  );
}

/// 편지지: 친구의 편지는 줄이 쳐져 있고 끝에 이름을 적는다. 넘치면 새싹 손잡이로 스크롤.
class _LetterPaper extends StatelessWidget {
  const _LetterPaper({required this.body, required this.max, this.sign});
  final String body;
  final double max;

  /// 보낸 친구 이름 (없으면 줄 없는 안내문).
  final String? sign;

  static const _style = TextStyle(
    fontSize: 16,
    height: 1.55,
    color: Color(0xFF5C402C),
  );

  @override
  Widget build(BuildContext context) {
    final letter = sign != null;
    final text = Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _bulleted(body),
          if (letter)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                sign!,
                textAlign: TextAlign.end,
                style: _style.copyWith(color: _brown),
              ),
            ),
        ],
      ),
    );
    return RoundFrame(
      radius: 16,
      line: _line,
      width: 2,
      color: Colors.white,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: max),
        child: SproutScrollbar(
          builder: (c) => SingleChildScrollView(
            controller: c,
            child: letter
                ? CustomPaint(
                    painter: _RulePainter(
                      MediaQuery.textScalerOf(context).scale(16) * 1.55,
                    ),
                    child: text,
                  )
                : text,
          ),
        ),
      ),
    );
  }

  /// '• ' 줄은 글머리표 뒤로 줄바꿈이 들여 쓰이게 (D-202: 둘째 줄이 글머리표 아래로 붙었다).
  static Widget _bulleted(String body) {
    final lines = body.split('\n');
    if (!lines.any((l) => l.startsWith('• '))) {
      return ProseText(body, style: _style);
    }
    final out = <Widget>[];
    final plain = <String>[];
    void flush() {
      if (plain.isEmpty) return;
      final t = plain.join('\n').trim();
      plain.clear();
      if (t.isEmpty) return;
      out.add(
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: ProseText(t, style: _style),
        ),
      );
    }

    for (final l in lines) {
      if (!l.startsWith('• ')) {
        plain.add(l);
        continue;
      }
      flush();
      out.add(
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('•  ', style: _style),
              Expanded(child: ProseText(l.substring(2), style: _style)),
            ],
          ),
        ),
      );
    }
    flush();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }
}

/// 편지지의 옅은 줄.
class _RulePainter extends CustomPainter {
  const _RulePainter(this.step);
  final double step;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFFF3E4C2)
      ..strokeWidth = 1.2;
    for (var y = 10 + step - 1; y < size.height - 6; y += step) {
      canvas.drawLine(Offset(14, y), Offset(size.width - 14, y), p);
    }
  }

  @override
  bool shouldRepaint(_RulePainter old) => old.step != step;
}
