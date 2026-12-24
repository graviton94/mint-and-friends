import 'package:material_ui/material_ui.dart';

import 'widgets/reward_popup.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'sheets.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';
import 'widgets/settings_kit.dart';
import 'widgets/sprout_scrollbar.dart';
import 'widgets/top_toast.dart';
import 'widgets/why_tap.dart';

/// 보상 한 칸을 아이콘 문구로: "[[coin]]50 [[energy]]10 [[star]]1".
String rewardText(Reward r) => [
  if (r.coins > 0) '[[coin]]${fmt(r.coins.toDouble())}',
  if (r.energy > 0) '[[energy]]${r.energy}',
  if (r.stars > 0) '[[star]]${fmt(r.stars.toDouble())}',
  if (r.gems > 0) '[[diamond]]${r.gems}',
].join(' ');

// ---------------------------------------------------------------- 업적

Future<void> showAchievementsSheet(BuildContext context, GameState game) =>
    showGameSheet(context, game, () {
      final defs = [...Achievements.all]
        // 받을 수 있는 것 → 진행 중 → 다 끝난 것
        ..sort((a, b) {
          int rank(AchievementDef d) => game.achievementClaimable(d)
              ? 0
              : (game.achievementClaimedTiers(d) >= d.tiers.length ? 2 : 1);
          // 같은 줄 안에서는 다음 목표까지 많이 온 것부터
          return rank(a).compareTo(rank(b));
        });
      return SheetFrame(
        title: tr('ach.title'),
        child: Column(
          children: [
            if (game.claimableAchievements > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton(
                  style: framedButton(
                    FilledButton.styleFrom(minimumSize: const Size(160, 46)),
                    'button_green',
                  ),
                  onPressed: () {
                    sfx(Sfx.coin);
                    final r = game.claimAllAchievements();
                    RewardPopup.show(
                      context,
                      r,
                      title: tr('reward.achievement'),
                    );
                  },
                  child: Text(
                    tr('ach.claimAll', {'n': game.claimableAchievements}),
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ),
            for (final d in defs) _AchRow(game: game, def: d),
          ],
        ),
      );
    });

class _AchRow extends StatelessWidget {
  const _AchRow({required this.game, required this.def});
  final GameState game;
  final AchievementDef def;

  @override
  Widget build(BuildContext context) {
    final claimed = game.achievementClaimedTiers(def);
    final done = claimed >= def.tiers.length;
    final claimable = game.achievementClaimable(def);
    final target = def.tiers[done ? def.tiers.length - 1 : claimed];
    final value = game.achievementValue(def);
    final reward = game.achievementReward(def, claimed);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: claimable ? const Color(0xFFFFF3C4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: claimable ? Palette.accent : const Color(0xFFE5DCC8),
          width: claimable ? 2.5 : 1.5,
        ),
      ),
      child: Row(
        children: [
          Opacity(
            opacity: done ? 0.6 : 1,
            child: ArtImage(IconText.resolve(def.icon), size: 40),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 업적 이름은 칸 전체를 쓴다 (단계 표시는 설명 줄 끝으로 옮김, D-139):
                // 좁은 폰 · 긴 언어에서 이름이 잘리거나 너무 작아지던 것
                FitLine(
                  tr('ach.${def.id}'),
                  maxLines: 2,
                  style: const TextStyle(fontSize: 16, height: 1.2),
                ),
                IconText(
                  tr('ach.${def.id}.desc', {'n': fmt(target.toDouble())}),
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF6B5A44),
                  ),
                ),
                const SizedBox(height: 4),
                // 단계는 막대 끝에 (D-200: 설명 줄에 붙이면 좁은 폰 일본어에서 세 줄로 쌓였다)
                Row(
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: done ? 1 : (value / target).clamp(0.0, 1.0),
                          minHeight: 6,
                          backgroundColor: const Color(0xFFEDE3CC),
                          color: claimable
                              ? const Color(0xFFF2B33D)
                              : Palette.primary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      def.endless
                          ? tr('ach.lv', {'n': claimed})
                          : tr('ach.tier', {
                              'a': claimed,
                              'b': def.tiers.length,
                            }),
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF6B5A44),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (done)
            IconText(tr('ach.done'), style: const TextStyle(fontSize: 14))
          else
            WhyTap(
              why: claimable ? null : tr('why.ach'),
              child: FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    minimumSize: const Size(78, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  'button_green',
                ),
                onPressed: claimable
                    ? () {
                        sfx(Sfx.coin);
                        {
                          final r = game.claimAchievement(def);
                          if (r != null && rewardText(r).isNotEmpty) {
                            RewardPopup.show(
                              context,
                              r,
                              title: tr('reward.achievement'),
                            );
                          }
                        }
                      }
                    : null,
                child: IconText(
                  rewardText(reward),
                  iconScale: 1.0,
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- 쪽지

Future<void> showMailSheet(BuildContext context, GameState game) =>
    showGameSheet(
      context,
      game,
      () => SheetFrame(
        title: tr('mail.title'),
        child: _MailBox(game: game),
      ),
    );

/// 보낸 이 이름 · 제목 · 본문 (번역 키 또는 원격 글).
/// 다른 유저의 선물은 이름 그대로 ('team' 같은 이름이 운영팀으로 보이지 않게, D-339).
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

String mailTitle(Mail m) =>
    m.text ?? tr(m.titleKey, {...m.args, 'name': mailFrom(m)});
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

ArtRef _mailIcon(Mail m) {
  if (isPassMail(m)) return Art.icon('garden_pass');
  if (Friends.all.any((f) => f.id == m.from)) {
    return Art.friend(Friends.byId(m.from));
  }
  if (m.from == 'gardener') {
    return Art.icon('diary').available ? Art.icon('diary') : Art.icon('letter');
  }
  return Art.icon(switch (m.kind) {
    MailKind.social => 'gift',
    MailKind.notice when m.id.startsWith('update-') => 'party',
    MailKind.notice when m.from == 'team' && m.id != 'welcome' => 'notice',
    _ => 'letter',
  });
}

/// 쪽지함: 모두 받기 · 선택 삭제 · 누르면 상세 · 읽은 쪽지는 14일 뒤 자동 삭제.
class _MailBox extends StatefulWidget {
  const _MailBox({required this.game});
  final GameState game;
  @override
  State<_MailBox> createState() => _MailBoxState();
}

class _MailBoxState extends State<_MailBox> {
  bool _select = false;
  final Set<String> _picked = {};

  GameState get game => widget.game;

  void _claimAll() {
    sfx(Sfx.coin);
    final r = game.claimAllMail();
    setState(() {});
    if (rewardText(r).isNotEmpty) {
      RewardPopup.show(context, r, title: tr('reward.mail'));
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

  @override
  Widget build(BuildContext context) {
    // 새 쪽지가 위로: 받은 시각 순서 (D-202)
    final mails = [...game.mail]..sort((x, y) => y.at.compareTo(x.at));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 위 도구 줄: 다른 창과 같은 게임 버튼 (D-202)
        Row(
          children: [
            if (_select) ...[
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
            ] else ...[
              // 받을 선물이 있는 쪽지를 한 번에 (업데이트 · 공지 · 친구 선물 모두)
              if (game.unreadMail > 0)
                Expanded(
                  flex: 2,
                  child: SetButton(
                    tr('mail.claimAllN', {'n': game.unreadMail}),
                    kind: SetKind.primary,
                    onPressed: _claimAll,
                  ),
                )
              else
                const Spacer(flex: 2),
              if (mails.isNotEmpty) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: SetButton(
                    tr('mail.select'),
                    onPressed: () => setState(() => _select = true),
                  ),
                ),
              ],
            ],
          ],
        ),
        const SizedBox(height: 8),
        if (mails.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              tr('mail.empty'),
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black45),
            ),
          ),
        for (final m in mails)
          _MailRow(
            game: game,
            mail: m,
            selecting: _select,
            picked: _picked.contains(m.id),
            onPick: () => setState(() {
              if (!_picked.remove(m.id)) _picked.add(m.id);
            }),
          ),
        const SizedBox(height: 6),
        IconText(
          tr('mail.autoDelete', {'d': MailConfig.keepRead.inDays}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, color: Colors.black45),
        ),
      ],
    );
  }
}

class _MailRow extends StatelessWidget {
  const _MailRow({
    required this.game,
    required this.mail,
    required this.selecting,
    required this.picked,
    required this.onPick,
  });
  final GameState game;
  final Mail mail;
  final bool selecting;
  final bool picked;
  final VoidCallback? onPick;

  @override
  Widget build(BuildContext context) {
    final isUpdate = mail.id.startsWith('update-');
    final isPass = isPassMail(mail);
    final isNotice =
        mail.kind == MailKind.notice &&
        mail.from == 'team' &&
        mail.id != 'welcome';
    return GestureDetector(
      onTap: selecting ? onPick : () => showMailDetail(context, game, mail),
      child: Opacity(
        opacity: mail.claimed ? 0.6 : 1,
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: picked ? const Color(0xFFFFF1C9) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: picked ? const Color(0xFFF2B33D) : const Color(0xFFE5DCC8),
              width: 1.5,
            ),
          ),
          child: Row(
            children: [
              if (selecting) ...[
                _PickBox(on: picked, enabled: onPick != null),
                const SizedBox(width: 8),
              ],
              ArtImage(_mailIcon(mail), size: 42),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        if (isNotice)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: isPass
                                  ? const Color(0xFF8A5CC0)
                                  : isUpdate
                                  ? const Color(0xFF5BAE6A)
                                  : const Color(0xFFE5793B),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              tr(
                                isPass
                                    ? 'notice.gpTag'
                                    : isUpdate
                                    ? 'mail.tagUpdate'
                                    : 'mail.tagNotice',
                              ),
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        Flexible(
                          child: FitLine.oneLine(
                            // 보낸 이 · 언제 왔는지 (D-125)
                            '${mailFrom(mail)} · ${mailAgo(mail.at, game.now)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.black45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    IconText(
                      mailTitle(mail),
                      maxLines: 2,
                      style: const TextStyle(fontSize: 15),
                    ),
                    if (mail.hasReward)
                      IconText(
                        rewardText(mail.reward),
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF7A5A12),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              if (!mail.claimed)
                Container(
                  width: 10,
                  height: 10,
                  decoration: const BoxDecoration(
                    color: Color(0xFFE5533B),
                    shape: BoxShape.circle,
                  ),
                )
              else
                Text(
                  tr(mail.hasReward ? 'mail.claimed' : 'mail.read'),
                  style: const TextStyle(fontSize: 12, color: Colors.black45),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 선택 상자 (체크 표시).
class _PickBox extends StatelessWidget {
  const _PickBox({required this.on, required this.enabled});
  final bool on;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Opacity(
    opacity: enabled ? 1 : 0.3,
    child: Container(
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
    ),
  );
}

/// 쪽지 상세: 보낸 이 · 날짜 · 제목 · 본문 · 보상 → 받기 / 확인.
Future<void> showMailDetail(BuildContext context, GameState game, Mail m) {
  final body = mailBody(m);
  final isUpdate = m.id.startsWith('update-');
  if (isPassMail(m)) return _passMailDetail(context, game, m);
  final isNotice =
      m.kind == MailKind.notice && m.from == 'team' && m.id != 'welcome';
  final d = m.at;
  final date =
      '${d.year}.${d.month.toString().padLeft(2, '0')}.${d.day.toString().padLeft(2, '0')}';
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      banner: isNotice ? 'gold' : 'green',
      title: IconText(
        isUpdate
            ? tr('mail.tagUpdate')
            : isNotice
            ? tr('mail.tagNotice')
            : tr('mail.letter'),
        textAlign: TextAlign.center,
      ),
      onClose: () {
        game.readMail(m.id);
        Navigator.pop(ctx);
      },
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 운영 쪽지는 큰 그림 (업데이트: 선물 상자 · 공지: 알림판), 나머지는 보낸 친구
          if (isNotice)
            Center(
              child: ArtImage(
                Art.frame(isUpdate ? 'mail_update' : 'mail_notice'),
                size: 132,
              ),
            ),
          Row(
            children: [
              if (!isNotice) ...[
                ArtImage(_mailIcon(m), size: 52),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: isNotice
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.start,
                  children: [
                    FitLine(
                      mailTitle(m),
                      maxLines: 2,
                      minScale: 0.8,
                      textAlign: isNotice ? TextAlign.center : TextAlign.start,
                      style: const TextStyle(fontSize: 18),
                    ),
                    Text(
                      '${mailFrom(m)} · $date',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (body != null) ...[
            const SizedBox(height: 8),
            _LetterPaper(body: body),
          ],
          if (m.hasReward) ...[
            const SizedBox(height: 10),
            IconText(
              rewardText(m.reward),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17, color: Color(0xFF7A5A12)),
            ),
          ],
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: Palette.primary,
              foregroundColor: Colors.white,
            ),
            'button_green',
          ),
          onPressed: () {
            Navigator.pop(ctx);
            if (m.hasReward && !m.claimed) {
              sfx(Sfx.coin);
              final r = game.claimMail(m.id);
              if (r != null && rewardText(r).isNotEmpty) {
                RewardPopup.show(context, r, title: tr('reward.mail'));
              }
            } else {
              sfx(Sfx.tap);
              game.readMail(m.id);
            }
          },
          child: IconText(
            tr(m.hasReward && !m.claimed ? 'mail.claim' : 'common.ok'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
}

/// 정원 패스 하루 다이아 (D-249): 꽃가루 · 알림판 대신 패스 그림 위로 다이아가 반짝이는 혜택 카드.
Future<void> _passMailDetail(BuildContext context, GameState game, Mail m) {
  final claimable = m.hasReward && !m.claimed;
  return showDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      title: IconText(
        '[[garden_pass]] ${tr('notice.gpTag')}',
        textAlign: TextAlign.center,
      ),
      onClose: () {
        game.readMail(m.id);
        Navigator.pop(ctx);
      },
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: SizedBox(
              width: 150,
              height: 132,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 128,
                    height: 128,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [Color(0xFFF1E4FF), Color(0x00F1E4FF)],
                      ),
                    ),
                  ),
                  ArtImage(Art.icon('garden_pass'), size: 96),
                  Positioned(
                    right: 6,
                    bottom: 4,
                    child: ArtImage(Art.icon('diamond'), size: 48),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 4),
          IconText(
            tr('mail.passDaily'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18),
          ),
          const SizedBox(height: 8),
          Center(
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 7),
              decoration: BoxDecoration(
                color: const Color(0xFFF4ECFB),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFCDB2E6), width: 1.5),
              ),
              child: IconText(
                '[[diamond]] ${m.reward.gems}',
                style: const TextStyle(fontSize: 24, color: Color(0xFF5A3D86)),
              ),
            ),
          ),
          const SizedBox(height: 8),
          IconText(
            tr('mail.passNote'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13.5, color: Colors.black54),
          ),
        ],
      ),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 52),
              backgroundColor: Palette.primary,
              foregroundColor: Colors.white,
            ),
            'button_green',
          ),
          onPressed: () {
            Navigator.pop(ctx);
            if (claimable) {
              sfx(Sfx.coin);
              final r = game.claimMail(m.id);
              if (r != null && rewardText(r).isNotEmpty) {
                RewardPopup.show(context, r, title: tr('notice.gpTag'));
              }
            } else {
              sfx(Sfx.tap);
              game.readMail(m.id);
            }
          },
          child: IconText(
            tr(claimable ? 'mail.claim' : 'common.ok'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
}

/// 쪽지 본문: 단순한 둥근 상자. 넘치면 새싹 손잡이로 스크롤.
class _LetterPaper extends StatelessWidget {
  const _LetterPaper({required this.body});
  final String body;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxHeight: 260),
    padding: const EdgeInsets.fromLTRB(12, 12, 6, 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFBF0),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFE5DCC8), width: 1.5),
    ),
    child: SproutScrollbar(
      builder: (c) => SingleChildScrollView(
        controller: c,
        padding: const EdgeInsets.only(right: 18),
        child: _bulleted(body),
      ),
    ),
  );

  static const _style = TextStyle(
    fontSize: 15,
    height: 1.5,
    color: Color(0xFF5C402C),
  );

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
          padding: const EdgeInsets.only(bottom: 2),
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

// ---------------------------------------------------------------- 메뉴

class MenuEntry {
  final String icon;
  final IconData? fallback;
  final String label;
  final int badge; // 0 = 없음, -1 = 점만
  final VoidCallback onTap;
  const MenuEntry(
    this.icon,
    this.label,
    this.onTap, {
    this.badge = 0,
    this.fallback,
  });
}

/// 메뉴: 업적 · 친구 · 쪽지 · 광고 제거 · 설정 (큰 타일).
Future<void> showMenuSheet(
  BuildContext context,
  Listenable listen,
  List<MenuEntry> Function() entries, {
  String? title,
  String? icon,
}) => showGameSheet(context, listen, () {
  final list = entries();
  // 7칸 이상이면 4칸씩 2줄 (D-201: 3칸씩이면 설정 하나만 아래 줄에 혼자 남았다)
  final cols = list.length > 6 ? 4 : 3;
  return SheetFrame(
    title: title ?? tr('menu.title'),
    icon: icon ?? 'menu',
    child: GridView.count(
      crossAxisCount: cols,
      childAspectRatio: cols == 4 ? 0.86 : 1,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: cols == 4 ? 8 : 10,
      children: [
        for (final e in list)
          GestureDetector(
            onTap: () {
              sfx(Sfx.tap);
              Navigator.of(context).pop();
              Analytics.instance.menuTap(e.icon);
              e.onTap();
            },
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: const Color(0xFF7A5230),
                      width: 2,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Art.icon(e.icon).available || e.fallback == null
                          ? ArtImage(Art.icon(e.icon), size: 44)
                          : Icon(
                              e.fallback,
                              size: 40,
                              color: const Color(0xFF7A5230),
                            ),
                      const SizedBox(height: 4),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: FitLine.oneLine(
                          e.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: cols == 4 ? 14 : 15),
                        ),
                      ),
                    ],
                  ),
                ),
                if (e.badge != 0)
                  Positioned(
                    right: -4,
                    top: -4,
                    child: RedDot(count: e.badge > 0 ? e.badge : null),
                  ),
              ],
            ),
          ),
      ],
    ),
  );
});

// ---------------------------------------------------------------- 출석

/// 7일 출석판: 받은 날 · 오늘 · 남은 날. 빠진 날이 있어도 이어서 받는다.
/// [stampAt]: 방금 받은 도장 칸 (D-267) — 판을 연 뒤 그 칸에 도장이 쾅 찍힌다.
Future<void> showCheckInSheet(
  BuildContext context,
  GameState game, {
  int? stampAt,
}) => showGameSheet(
  context,
  game,
  () => SheetFrame(
    title: tr('checkIn.title'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IconText(
          tr('checkIn.note'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 14, color: Colors.black54),
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, c) {
            final w = (c.maxWidth - 3 * 8) / 4;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                for (var d = 0; d < CheckIn.days; d++)
                  SizedBox(
                    width: d == CheckIn.days - 1 ? w * 2 + 8 : w,
                    child: _CheckInTile(game: game, day: d),
                  ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        _StampCard(game: game, stampAt: stampAt),
        const SizedBox(height: 14),
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(minimumSize: const Size(160, 52)),
            'button_green',
          ),
          onPressed: game.checkInReady
              ? () {
                  sfx(Sfx.coin);
                  {
                    final last = game.checkInToday == CheckIn.days - 1;
                    final r = game.claimCheckIn();
                    if (r != null && rewardText(r).isNotEmpty) {
                      if (last) {
                        RewardPopup.showBig(
                          context,
                          r,
                          title: tr('checkIn.week'),
                          sub: tr('checkIn.weekSub'),
                        );
                      } else {
                        RewardPopup.show(
                          context,
                          r,
                          title: tr('reward.checkIn'),
                        );
                      }
                      // 받으면 할 일이 끝났으니 창도 닫힌다 (D-323)
                      Navigator.of(context).pop();
                    }
                  }
                }
              : null,
          child: IconText(
            game.checkInReady ? tr('checkIn.claim') : tr('checkIn.done'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  ),
);

/// 출석 도장 (D-158): 하루 별 부탁 5번 = 도장, 5개 · 7개 보상.
class _StampCard extends StatelessWidget {
  const _StampCard({required this.game, this.stampAt});
  final GameState game;
  final int? stampAt;

  @override
  Widget build(BuildContext context) {
    final n = game.stamps;
    final left = game.stampOrdersLeft;
    final due = game.stampStarsDue;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconText(
            tr('stamp.title', {'n': n, 'max': CheckIn.days}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, color: Color(0xFF6B5638)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < CheckIn.days; i++)
                Expanded(
                  child: Center(
                    child: _StampDot(
                      on: i < n,
                      press: i == stampAt,
                      mark: i == CheckIn.stampBonusAt - 1
                          ? 'free_gift'
                          : i == CheckIn.stampAlbumAt - 1
                          ? (Art.icon('album').available ? 'album' : 'book')
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          // 방금 5번째 도장: 받은 보상을 한 줄로
          if (stampAt != null && stampAt! + 1 == CheckIn.stampBonusAt) ...[
            IconText(
              tr('stamp.bonus', {
                'n': CheckIn.stampBonusSpecials,
                'gems': CheckIn.stampBonusGems,
              }),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Color(0xFFB2452F)),
            ),
            const SizedBox(height: 4),
          ],
          IconText(
            // 장식을 이틀 못 놓았으면 도장에 별이 같이 온다 (D-351)
            left > 0
                ? due > 0
                      ? tr('stamp.leftStars', {
                          'n': left,
                          's': fmt(due.toDouble()),
                        })
                      : tr('stamp.left', {'n': left})
                : game.stampStars > 0
                ? tr('stamp.gotStars', {'s': fmt(game.stampStars.toDouble())})
                : tr('stamp.got'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14),
          ),
          const SizedBox(height: 2),
          IconText(
            tr('stamp.rule', {
              'a': CheckIn.stampBonusAt,
              'n': CheckIn.stampBonusSpecials,
              'gems': CheckIn.stampBonusGems,
              'b': CheckIn.stampAlbumAt,
            }),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 12.5, color: Colors.black54),
          ),
        ],
      ),
    );
  }
}

class _StampDot extends StatefulWidget {
  const _StampDot({required this.on, this.mark, this.press = false});
  final bool on;
  final String? mark;

  /// 방금 받은 도장: 판이 열린 뒤 위에서 쾅 찍힌다 (D-267).
  final bool press;

  @override
  State<_StampDot> createState() => _StampDotState();
}

class _StampDotState extends State<_StampDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
    value: widget.press ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.press) {
      Future.delayed(const Duration(milliseconds: 650), () async {
        if (!mounted) return;
        await _c.forward();
        if (!mounted) return;
        sfx(Sfx.place);
        haptic(Haptic.big);
      });
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final on = widget.on;
    final mark = widget.mark;
    const ink = Color(0xFFD8584A);
    final dot = Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: on ? const Color(0xFFFFE9E4) : const Color(0xFFF6F0E3),
        border: Border.all(
          color: on ? ink : const Color(0xFFD9CBB0),
          width: on ? 2.5 : 1.5,
        ),
      ),
      child: on
          ? AnimatedBuilder(
              animation: _c,
              // 크게 떠 있다가 기울며 내려와 찍힌다
              builder: (_, child) {
                final t = Curves.easeIn.transform(_c.value);
                return Opacity(
                  opacity: t.clamp(0.0, 1.0),
                  child: Transform.rotate(
                    angle: -0.35 * (1 - t),
                    child: Transform.scale(
                      scale: 1 + 1.8 * (1 - t),
                      child: child,
                    ),
                  ),
                );
              },
              child: ArtImage(
                Art.icon('stamp').available
                    ? Art.icon('stamp')
                    : Art.icon('check'),
                size: Art.icon('stamp').available ? 30 : 20,
              ),
            )
          : mark != null
          ? Opacity(opacity: 0.55, child: ArtImage(Art.icon(mark), size: 20))
          : null,
    );
    if (mark == null || !on) return dot;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        dot,
        Positioned(
          right: -6,
          top: -6,
          child: ArtImage(Art.icon(mark), size: 18),
        ),
      ],
    );
  }
}

class _CheckInTile extends StatelessWidget {
  const _CheckInTile({required this.game, required this.day});
  final GameState game;
  final int day;

  @override
  Widget build(BuildContext context) {
    final next = game.checkInToday; // 다음에 받을 칸
    // 오늘 7일째를 받아 한 바퀴를 돌았으면(next 0) 오늘은 모두 받은 것으로 보인다
    final claimed = game.checkInReady ? day < next : (next == 0 || day < next);
    final isToday = game.checkInReady && day == next;
    final r = game.checkInReward(day);
    return Container(
      height: 96,
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: isToday
            ? const Color(0xFFFFF3C4)
            : claimed
            ? const Color(0xFFE6F2E0)
            : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isToday ? const Color(0xFFE0A100) : const Color(0xFFE2D3B5),
          width: isToday ? 2.5 : 1.5,
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            tr('checkIn.day', {'n': day + 1}),
            style: const TextStyle(fontSize: 13, color: Color(0xFF6B5638)),
          ),
          const SizedBox(height: 4),
          Opacity(
            opacity: claimed ? 0.45 : 1,
            // 보상은 한 줄로: 길면 칸 너비에 맞춰 줄인다 (칸 높이는 모두 같게)
            child: FitLine.oneLine(
              rewardText(r),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15),
            ),
          ),
          if (claimed) ...[
            const SizedBox(height: 2),
            ArtImage(Art.icon('check'), size: 18),
          ],
        ],
      ),
    );
  }
}
