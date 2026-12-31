import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/dress.dart';
import 'dress_ui.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import '../services/social_service.dart';
import 'garden/garden_scene.dart';
import 'music_place.dart';
import 'photo_studio.dart' show PhotoShotView;
import 'share_card.dart';
import 'share_flow.dart';
import 'sheets.dart';
import 'theme.dart';
import 'tomorrow_ui.dart' show PairCard;
import 'tutorial.dart' show CoachSay;
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/lazy_rows.dart';
import 'widgets/offer_parts.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';
import 'widgets/sprout_scrollbar.dart';
import 'widgets/stage_band.dart';
import 'widgets/top_toast.dart';

/// 친구 화면: 내 코드 · 닉네임, 코드로 친구 추가, 친구 목록 (선물 · 구경).
Future<void> showFriendsSheet(
  BuildContext context,
  SocialService social,
  GameState game, {
  void Function(BuildContext context)? openSettings,
}) {
  final home = context;
  sfx(Sfx.open);
  return showGameSheet(
    context,
    Listenable.merge([social, game]),
    () => Builder(
      builder: (context) => Padding(
        // 코드 입력 중 키보드가 시트를 가리지 않게
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SheetFrame(
          title: tr('social.title'),
          child: _FriendsBody(
            social: social,
            game: game,
            // 계정이 없으면 여기서 바로 설정으로
            onSettings: openSettings == null
                ? null
                : () {
                    Navigator.pop(context);
                    openSettings(home);
                  },
          ),
        ),
      ),
    ),
  );
}

String socialErrorText(String code) => tr('social.err.$code', {
  'max': SocialConfig.maxFriends,
  'n': code == 'addLimit' ? SocialConfig.addsPerDay : SocialConfig.giftsPerDay,
});

const _sub = TextStyle(fontSize: 13, color: Color(0xFF5E6B5E));

BoxDecoration _card([Color color = Colors.white]) => BoxDecoration(
  color: color,
  borderRadius: BorderRadius.circular(14),
  border: Border.all(color: const Color(0xFFE5DCC8), width: 1.5),
);

class _FriendsBody extends StatefulWidget {
  const _FriendsBody({
    required this.social,
    required this.game,
    this.onSettings,
  });
  final SocialService social;
  final GameState game;
  final VoidCallback? onSettings;

  @override
  State<_FriendsBody> createState() => _FriendsBodyState();
}

class _FriendsBodyState extends State<_FriendsBody> {
  final _code = TextEditingController();
  String? _note;
  bool _noteBad = false;
  Timer? _noteTimer;
  bool _starting = true;
  String? _startError;
  int _tab = 0; // 0 친구 목록 · 1 추가 · 초대

  SocialService get social => widget.social;
  GameState get game => widget.game;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _noteTimer?.cancel();
    _code.dispose();
    super.dispose();
  }

  Future<void> _start() async {
    if (!social.canUse) {
      setState(() => _starting = false);
      return;
    }
    setState(() {
      _starting = true;
      _startError = null;
    });
    try {
      await social.ensureProfile(game);
      await social.loadFriends();
      final n = await social.pullInbox(game);
      if (n > 0) _show(tr('social.giftsArrived', {'n': n}));
    } on SocialException catch (e) {
      _startError = e.code;
    }
    if (mounted) setState(() => _starting = false);
  }

  void _show(String text, {bool bad = false}) {
    if (!mounted) return;
    _noteTimer?.cancel();
    setState(() {
      _note = text;
      _noteBad = bad;
    });
    _noteTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _note = null);
    });
  }

  /// 친구 추가 · 선물 · 초대: 다른 축하처럼 위에 카드 (친구 얼굴 + 한 줄). 오류만 아래 글줄로.
  void _celebrate(String? avatar, String title, String sub) {
    if (!mounted) return;
    TopToast.celebrate(
      context,
      art: _Avatar(id: safeAvatar(avatar ?? Friends.starter), size: 56),
      title: title,
      sub: sub,
    );
  }

  Future<void> _guard(Future<void> Function() f) async {
    try {
      await f();
    } on SocialException catch (e) {
      sfx(Sfx.error);
      _show(socialErrorText(e.code), bad: true);
    }
  }

  Future<void> _add() => _guard(() async {
    FocusScope.of(context).unfocus();
    final code = FriendCode.normalize(_code.text);
    if (code == null) throw SocialException('invalidCode');
    // 막 시작한 계정이 친구 코드를 넣으면 초대로 쳐서 환영 선물 (D-045)
    if (game.canBeInvited) {
      final before = social.friends.length;
      if (await social.applyInvite(code, game)) {
        _code.clear();
        sfx(Sfx.unlock);
        Analytics.instance.inviteApplied('manual');
        final name = social.friends.length > before
            ? social.friends.last.profile.name
            : '';
        _celebrate(
          social.friends.isEmpty ? null : social.friends.last.profile.avatar,
          tr('invite.accepted', {'name': name, 'n': Invite.welcomeGems}),
          '[[diamond]] +${Invite.welcomeGems}',
        );
        return;
      }
    }
    final f = await social.addFriendByCode(code);
    _code.clear();
    sfx(Sfx.unlock);
    _celebrate(
      f.profile.avatar,
      tr('social.added', {'name': f.profile.name}),
      '',
    );
  });

  Future<void> _gift(SocialFriend f) =>
      _guard(() => _sendGift(context, social, game, f));

  Future<void> _addRec(SocialProfile p) => _guard(() async {
    final f = await social.addRecommended(p);
    sfx(Sfx.unlock);
    _celebrate(
      f.profile.avatar,
      tr('social.added', {'name': f.profile.name}),
      '',
    );
  });

  Future<void> _rename() async {
    final name = await popDialog<String>(
      context: context,
      builder: (_) => _RenameDialog(initial: social.me?.name ?? ''),
    );
    if (name == null) return;
    await _guard(() => social.rename(name));
  }

  /// 내 아이콘 고르기: 가진 친구 + 가진 의상 (친구 목록에서 친구들에게 보인다).
  /// 고른 것이 바뀔 때만 공개 프로필에 한 번 쓴다 (친구는 다음에 목록을 읽을 때 본다).
  Future<void> _pickAvatar() async {
    final me = social.me;
    if (me == null) return;
    sfx(Sfx.tap);
    final picked = await popDialog<String>(
      context: context,
      builder: (_) => AvatarPicker(
        options: avatarOptions(game),
        selected: safeAvatar(me.avatar),
        // 테두리 (D-446): 첫 테두리를 받은 뒤부터
        onRing: Dress.of(DressKind.ring).any(game.hasDress)
            ? () => showDressSheet(
                context,
                game,
                rings: true,
                face: safeAvatar(me.avatar),
                onRing: () => social.syncProfile(game, force: true),
              )
            : null,
      ),
    );
    if (picked == null || !mounted) return;
    await _guard(() => social.setAvatar(picked));
  }

  Future<void> _remove(SocialFriend f) async {
    final ok = await popDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        bg: 'yard',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _Avatar(
              id: safeAvatar(f.profile.avatar),
              size: 64,
              ring: f.profile.ring,
            ),
            const SizedBox(height: 10),
            IconText(
              tr('social.removeConfirm', {'name': f.profile.name}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: dangerButton(),
            onPressed: () => Navigator.pop(ctx, true),
            child: IconText(tr('social.removeYes')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: IconText(tr('common.cancel')),
          ),
        ],
      ),
    );
    if (ok == true) await _guard(() => social.removeFriend(f.uid));
  }

  @override
  Widget build(BuildContext context) {
    if (!social.canUse) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Message(
            icon: Art.friend(Friends.byId(Friends.starter)),
            text: tr('social.needSignIn'),
          ),
          if (widget.onSettings != null)
            Center(
              child: FilledButton(
                style: framedButton(FilledButton.styleFrom(), 'button_green'),
                onPressed: widget.onSettings,
                child: IconText(tr('menu.settings')),
              ),
            ),
        ],
      );
    }
    final me = social.me;
    if (me == null) {
      if (_starting) return const _Loading();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Message(
            icon: Art.friend(Friends.byId(Friends.starter)),
            text: socialErrorText(_startError ?? 'failed'),
          ),
          Center(
            child: FilledButton(
              style: framedButton(FilledButton.styleFrom(), 'button_green'),
              onPressed: _start,
              child: IconText(tr('social.retry')),
            ),
          ),
        ],
      );
    }
    final note = AnimatedSize(
      duration: const Duration(milliseconds: 180),
      child: _note == null
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: const EdgeInsets.only(top: 8),
              child: IconText(
                _note!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: _noteBad ? const Color(0xFFB0640A) : Palette.primary,
                ),
              ),
            ),
    );
    final left = social.giftsLeft;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTabs(
          index: _tab,
          labels: [
            tr('social.tabFriends', {
              'n': social.friends.length,
              'max': SocialConfig.maxFriends,
            }),
            tr('social.tabAdd'),
          ],
          // 초대 코드를 넣을 곳을 알려 주는 점: 한 번 열어 보면 꺼진다
          dots: [
            false,
            game.canBeInvited && !game.tipsSeen.contains('invite:tab'),
          ],
          onTap: (i) {
            if (i == _tab) return;
            sfx(Sfx.tap);
            FocusScope.of(context).unfocus();
            setState(() => _tab = i);
            if (i == 1) {
              social.loadRecommended();
              game.markTip('invite:tab');
            }
          },
        ),
        _TabPanel(
          child: _tab == 0
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _GiftPanel(
                      left: left,
                      empty: social.friends.isEmpty,
                      loading: social.loading,
                    ),
                    note,
                    const SizedBox(height: 10),
                    if (social.friends.isEmpty)
                      social.friendsLoaded
                          ? Column(
                              children: [
                                _Message(
                                  icon: Art.friend(Friends.byId('bori')),
                                  text: tr('social.empty'),
                                  small: true,
                                ),
                                FilledButton(
                                  style: framedButton(
                                    FilledButton.styleFrom(
                                      minimumSize: const Size(180, 46),
                                    ),
                                    'button_green',
                                  ),
                                  onPressed: () {
                                    setState(() => _tab = 1);
                                    social.loadRecommended();
                                  },
                                  child: IconText(tr('social.goAdd')),
                                ),
                                const SizedBox(height: 8),
                              ],
                            )
                          : const _Loading()
                    else
                      _rows([
                        for (final f in _sorted())
                          _FriendRow(
                            key: ValueKey(f.uid),
                            friend: f,
                            sent: social.giftSentToday(f),
                            outOfGifts: left <= 0,
                            sending:
                                social.isSending(f) && !social.giftSentToday(f),
                            onGift: () => _gift(f),
                            onVisit: () =>
                                showVisitSheet(context, social, game, f),
                            onRemove: () => _remove(f),
                          ),
                      ]),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _MyCard(
                      me: me,
                      onCopy: () {
                        Clipboard.setData(ClipboardData(text: me.code));
                        sfx(Sfx.tap);
                        _show(tr('social.copied'));
                      },
                      onRename: _rename,
                      onAvatar: _pickAvatar,
                    ),
                    const _VineDivider(),
                    IconText(
                      tr('social.addTitle'),
                      style: const TextStyle(fontSize: 17),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _code,
                            textCapitalization: TextCapitalization.characters,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            // 이전 엽서의 하이픈이나 붙여넣은 공백 때문에 코드가 잘리지 않게 한다.
                            // 8자리 검사는 구분 기호를 제거한 뒤 _add에서 한다.
                            onSubmitted: (_) => _add(),
                            decoration: InputDecoration(
                              isDense: true,
                              filled: true,
                              fillColor: Colors.white,
                              hintText: tr('social.codeHint'),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                                borderSide: const BorderSide(
                                  color: Color(0xFFD9C9A8),
                                  width: 1.5,
                                ),
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          style: framedButton(
                            FilledButton.styleFrom(
                              minimumSize: const Size(64, 44),
                            ),
                            'button_green',
                          ),
                          onPressed: social.busy ? null : _add,
                          child: IconText(tr('social.add')),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: IconText(
                        tr('social.addLeft', {
                          'n': social.addsLeft,
                          'max': SocialConfig.addsPerDay,
                        }),
                        style: _sub,
                      ),
                    ),
                    note,
                    const _VineDivider(),
                    IconText(
                      tr('social.recTitle'),
                      style: const TextStyle(fontSize: 17),
                    ),
                    IconText(tr('social.recNote'), style: _sub),
                    const SizedBox(height: 6),
                    if (social.recommended.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: IconText(
                          tr('social.recEmpty'),
                          textAlign: TextAlign.center,
                          style: _sub,
                        ),
                      )
                    else
                      // 세 명이면 한 줄에 셋 (둘 + 하나로 빈자리가 남지 않게)
                      for (final row in _recRows(social.recommended))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              for (final (k, r) in row.indexed) ...[
                                if (k > 0) const SizedBox(width: 8),
                                Expanded(
                                  child: _RecCard(
                                    profile: r,
                                    narrow: row.length > 2,
                                    enabled:
                                        !social.busy && social.addsLeft > 0,
                                    onAdd: () => _addRec(r),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                    const _VineDivider(),
                    _InviteCard(
                      social: social,
                      game: game,
                      onInvite: () =>
                          showShareDialog(context, game, ShareKind.garden),
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// 친구가 많아도 보이는 줄만 만든다 (D-453).
  Widget _rows(List<_FriendRow> rows) => LazyRows(
    count: rows.length,
    extent: _FriendRow.extent,
    builder: (_, i) => rows[i],
  );

  /// 아직 선물 안 보낸 친구 먼저, 그다음 레벨 높은 순.
  List<SocialFriend> _sorted() {
    final l = [...social.friends];
    l.sort((a, b) {
      final sa = social.giftSentToday(a) ? 1 : 0;
      final sb = social.giftSentToday(b) ? 1 : 0;
      if (sa != sb) return sa - sb;
      return b.profile.level - a.profile.level;
    });
    return l;
  }
}

/// 잎 탭 두 개 (tab_body · tab_sprout · tab_idle). 고른 탭은 초록 + 새싹, 아래 판과 이어진다.
class SheetTabs extends StatelessWidget {
  const SheetTabs({
    super.key,
    required this.index,
    required this.labels,
    required this.onTap,
    this.dots = const [],
  });
  final int index;
  final List<String> labels;
  final List<bool> dots;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 58,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: _Tab(
                  label: labels[i],
                  on: i == index,
                  dot: i < dots.length && dots[i],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({required this.label, required this.on, this.dot = false});
  final String label;
  final bool on;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final body = Art.frame(on ? 'tab_body' : 'tab_idle');
    final h = on ? 46.0 : 38.0;
    // 원본 → 화면 배율: 탭 몸통 높이 기준
    final k = h / (on ? 162 : 136);
    final text = IconText(
      label,
      maxLines: 1,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: on ? 17 : 15,
        color: on ? Colors.white : const Color(0xFF7A6A58),
        shadows: on
            ? const [Shadow(color: Color(0x88316B1C), offset: Offset(0, 1.5))]
            : null,
      ),
    );
    return Stack(
      clipBehavior: Clip.none,
      alignment: Alignment.bottomCenter,
      children: [
        SizedBox(
          height: h,
          child: body.available
              ? LayoutBuilder(
                  builder: (context, b) => FittedBox(
                    fit: BoxFit.fill,
                    child: Image.asset(
                      body.path,
                      width: (b.maxWidth / k).clamp(
                        on ? 260 : 200,
                        double.infinity,
                      ),
                      height: on ? 162 : 136,
                      centerSlice: on
                          ? const Rect.fromLTRB(70, 70, 190, 130)
                          : const Rect.fromLTRB(50, 50, 150, 100),
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                )
              : Container(
                  decoration: BoxDecoration(
                    color: on ? Palette.primary : const Color(0xFFF0E2D2),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                ),
        ),
        // 둥근 모서리 · 빨간 점과 겹치지 않게 양옆을 넉넉히 (D-200: 'Añadir · Invitar' 끝이 가려졌다)
        Positioned(
          left: 16,
          right: 16,
          bottom: on ? 10 : 8,
          child: FittedBox(fit: BoxFit.scaleDown, child: text),
        ),
        if (on && Art.frame('tab_sprout').available)
          Positioned(
            bottom: h - 12 * k,
            child: Image.asset(
              Art.frame('tab_sprout').path,
              width: 112 * k,
              height: 60 * k,
            ),
          ),
        if (dot)
          Positioned(
            // 탭 오른쪽 위 모서리에 걸친다
            top: -3,
            right: 3,
            child: Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: const Color(0xFFE5533B),
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// 탭 아래 판: 크림색 카드, 위 테두리는 고른 탭과 이어지는 초록 줄.
class _TabPanel extends StatelessWidget {
  const _TabPanel({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Container(
        height: 4,
        decoration: BoxDecoration(
          color: const Color(0xFF6DBB3A),
          borderRadius: BorderRadius.circular(2),
        ),
      ),
      Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFFBF0),
          borderRadius: const BorderRadius.vertical(
            bottom: Radius.circular(18),
          ),
          border: Border.all(color: const Color(0xFFE5DCC8), width: 1.5),
        ),
        child: child,
      ),
    ],
  );
}

/// 덩굴 구분선 (divider).
class _VineDivider extends StatelessWidget {
  const _VineDivider();
  @override
  Widget build(BuildContext context) {
    final d = Art.frame('divider');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: d.available
          ? Image.asset(d.path, height: 22, fit: BoxFit.contain)
          : const Divider(),
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.all(24),
    child: Center(child: CircularProgressIndicator()),
  );
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.small = false});
  final ArtRef icon;
  final String text;
  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: small ? 10 : 20, horizontal: 8),
    child: Column(
      children: [
        ArtImage(icon, size: small ? 48 : 72),
        const SizedBox(height: 10),
        IconText(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: small ? 15 : 17),
        ),
      ],
    ),
  );
}

class _MyCard extends StatelessWidget {
  const _MyCard({
    required this.me,
    required this.onCopy,
    required this.onRename,
    required this.onAvatar,
  });
  final SocialProfile me;
  final VoidCallback onCopy;
  final VoidCallback onRename;
  final VoidCallback onAvatar;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: _card(const Color(0xFFF3FAEF)),
      child: Column(
        children: [
          Row(
            children: [
              // 눌러서 아이콘을 고른다 (연필 표시)
              GestureDetector(
                onTap: onAvatar,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    _Avatar(id: safeAvatar(me.avatar), size: 60, ring: me.ring),
                    Positioned(
                      right: -4,
                      bottom: -4,
                      child: Container(
                        width: 26,
                        height: 26,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFB9DDA4),
                            width: 1.5,
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Art.icon('edit').available
                            ? ArtImage(Art.icon('edit'), size: 18)
                            : const Icon(Icons.edit_rounded, size: 14),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: FitLine.oneLine(
                            me.name,
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(6),
                          tooltip: tr('social.rename'),
                          icon: Art.icon('edit').available
                              ? ArtImage(Art.icon('edit'), size: 22)
                              : const Icon(Icons.edit_rounded, size: 18),
                          onPressed: onRename,
                        ),
                      ],
                    ),
                    IconText(tr('social.myCode'), style: _sub),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          // 코드는 카드 전체 너비로 한 줄 (좁은 칸에서 두 줄로 잘리던 것)
          Row(
            children: [
              Expanded(
                child: _Plaque(
                  child: FitLine.oneLine(
                    me.code,
                    style: const TextStyle(
                      fontSize: 22,
                      letterSpacing: 2,
                      color: Color(0xFF5C402C),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    minimumSize: const Size(72, 44),
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                  ),
                  'button_green',
                ),
                onPressed: onCopy,
                child: IconText(tr('social.copy')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _gardenName(int v) =>
    v == FieldGarden.view ? tr('field.title') : areaName(Garden.areaAt(v));

/// 친구의 대표 정원 한 장: 놓은 장식 · 랜드마크 그대로, 앞에 대표 친구 (움직이지 않는 그림이라 목록이 길어도 가볍다).
class _FriendGarden extends StatelessWidget {
  const _FriendGarden({required this.profile});
  final SocialProfile profile;

  static final _games = Expando<GameState>();
  static GameState _game(SocialProfile p) => _games[p] ??= p.toVisitGame();

  /// 고른 대표 정원, 없으면 구경 창이 맨 먼저 보여 주는 정원.
  static int viewOf(SocialProfile p) => _game(p).showcaseArea ?? p.showcaseArea;

  @override
  Widget build(BuildContext context) {
    final g = _game(profile);
    final v = viewOf(profile);
    final shot = PhotoShot(
      v == FieldGarden.view ? g.fieldBgNow : Garden.areaAt(v).id,
      area: v,
      friends: [
        // 옷을 입은 아이콘('kwak:winter')은 친구와 옷을 나눠서 (통째로 넣어 카드가 비던 것)
        PhotoFriend(
          avatarFriend(profile.avatar),
          outfit: avatarOutfit(profile.avatar),
          pose: 'wave',
          x: 0.84,
          y: 0.9,
          size: 0.46,
        ),
      ],
    );
    return LayoutBuilder(
      builder: (_, c) {
        final size = Size(c.maxWidth, c.maxWidth / GardenScene.aspect);
        return ClipRect(
          child: OverflowBox(
            alignment: const Alignment(0, 0.75),
            minHeight: size.height,
            maxHeight: size.height,
            child: RepaintBoundary(
              child: PhotoShotView(shot: shot, game: g, size: size),
            ),
          ),
        );
      },
    );
  }
}

class _FriendRow extends StatelessWidget {
  const _FriendRow({
    super.key,
    required this.friend,
    required this.sent,
    this.outOfGifts = false,
    required this.sending,
    required this.onGift,
    required this.onVisit,
    required this.onRemove,
  });
  final SocialFriend friend;
  final bool sent;
  final bool outOfGifts;
  final bool sending;
  final VoidCallback onGift;
  final VoidCallback onVisit;
  final VoidCallback onRemove;

  /// 한 줄의 높이 (그림 122 + 단추 60 + 테두리 4 + 틈 10).
  static const double extent = 196;

  @override
  Widget build(BuildContext context) {
    final p = friend.profile;
    return Container(
      height: extent,
      padding: const EdgeInsets.only(bottom: 10),
      // 구를 때 다른 줄까지 다시 그리지 않게
      child: RepaintBoundary(
        child: RoundFrame(
          radius: 16,
          width: 2,
          line: const Color(0xFFE2D3B5),
          color: Colors.white,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // 친구의 대표 정원(놓은 장식 그대로)에 그 친구가 서 있고, 왼쪽 아래에 이름표 (D-402)
              SizedBox(
                height: 122,
                child: Stack(
                  children: [
                    Positioned.fill(child: _FriendGarden(profile: p)),
                    // 친구에서 빼기 (D-414: 길게 누르기는 알아채는 사람이 없었다).
                    // 이름표와 겹치지 않게 그 위 빈자리에 작게, 왼쪽 줄을 이름표와 맞춘다
                    Positioned(
                      left: 0,
                      top: 0,
                      child: Semantics(
                        button: true,
                        label: tr('social.removeYes'),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: onRemove,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(8, 3, 8, 9),
                            child: Container(
                              width: 28,
                              height: 28,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: const Color(0xF2FFFBF0),
                                shape: BoxShape.circle,
                                border: Border.all(
                                  color: const Color(0xFFE2D3B5),
                                  width: 1.5,
                                ),
                              ),
                              child: const Icon(
                                Icons.more_horiz_rounded,
                                size: 20,
                                color: Color(0xFF7A5230),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      left: 8,
                      right: 104,
                      bottom: 8,
                      child: Align(
                        alignment: Alignment.bottomLeft,
                        child: Container(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 5),
                          decoration: BoxDecoration(
                            color: const Color(0xF2FFFBF0),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: const Color(0xFFE2D3B5),
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // 테두리를 두른 친구는 이름 앞에 그 아이콘을 (D-446)
                              if (p.ring != null)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    2,
                                    4,
                                    12,
                                    4,
                                  ),
                                  child: _Avatar(
                                    id: safeAvatar(p.avatar),
                                    size: 36,
                                    ring: p.ring,
                                  ),
                                ),
                              Flexible(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    FitLine.oneLine(
                                      p.name,
                                      style: const TextStyle(
                                        fontSize: 17,
                                        color: Color(0xFF4E3B29),
                                      ),
                                    ),
                                    FitLine.oneLine(
                                      tr('social.levelArea', {
                                        'n': p.level,
                                        'area': _gardenName(
                                          _FriendGarden.viewOf(p),
                                        ),
                                      }),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: Color(0xFF7A6242),
                                      ),
                                    ),
                                    if (p.score > 0)
                                      FitLine.oneLine(
                                        tr('social.scoreLine', {
                                          'score': (p.score / 10)
                                              .toStringAsFixed(1),
                                        }),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF9A7A3A),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(8),
                child: Row(
                  children: [
                    Expanded(
                      child: _RowButton(
                        text: '[[visit]] ${tr('social.visitShort')}',
                        frame: 'button_white',
                        onTap: onVisit,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: sent || outOfGifts
                          ? _GiftDone(
                              text: sent
                                  ? '[[check]] ${tr('social.sentShort')}'
                                  : '[[gift]] ${tr('social.tomorrow')}',
                            )
                          : _RowButton(
                              text: tr('social.giftBtn', _giftArgs),
                              frame: 'button_green',
                              onTap: sending ? null : onGift,
                            ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

const _giftArgs = {
  'e': SocialConfig.giftEnergy,
  'm': SocialConfig.giftBackEnergy,
};

/// 친구에게 선물 보내기. 바로 '보냄' 창을 보여 주고 서버 응답은 뒤에서 기다린다.
/// 서버가 거절하면 창을 닫고 오류를 던진다 (D-215).
Future<void> _sendGift(
  BuildContext context,
  SocialService social,
  GameState game,
  SocialFriend f,
) async {
  final sending = social.sendGift(f, game);
  final nav = Navigator.of(context, rootNavigator: true);
  DialogRoute<void>? done;
  if (social.giftSentToday(f)) {
    sfx(Sfx.coin);
    done = DialogRoute<void>(
      context: context,
      barrierColor: const Color(0xAA1E1A14),
      builder: (_) => _GiftSentWindow(me: social.me, to: f.profile),
    );
    unawaited(nav.push(done));
  }
  try {
    await sending;
  } catch (_) {
    // 맨 위 창이 아니라 바로 그 창만 닫는다
    if (done != null && done.isActive && nav.mounted) nav.removeRoute(done);
    rethrow;
  }
}

/// 선물을 보낸 뒤: 두 친구 사이에 선물, 아래에 서로 받는 에너지 (D-398).
class _GiftSentWindow extends StatelessWidget {
  const _GiftSentWindow({required this.me, required this.to});
  final SocialProfile? me;
  final SocialProfile to;

  @override
  Widget build(BuildContext context) {
    final mine = safeAvatar(me?.avatar ?? Friends.starter);
    final theirs = safeAvatar(to.avatar);
    void close() => Navigator.pop(context);
    return RichDialog(
      party: true,
      band: StageBand(
        bg: Garden.areaAt(to.area).id,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ArtImage(_happyArt(mine), size: 116),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ArtImage(Art.icon('gift'), size: 58),
            ),
            ArtImage(_happyArt(theirs), size: 116),
          ],
        ),
      ),
      title: tr('social.giftSent', {'name': to.name}),
      titleLines: 2,
      body: [
        const SizedBox(height: 10),
        SizedBox(
          height: PairCard.height(context),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PairCard(
                  label: to.name,
                  art: avatarArt(theirs),
                  text: '[[energy]]${SocialConfig.giftEnergy}',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PairCard(
                  label: tr('social.me'),
                  art: avatarArt(mine),
                  text: '[[energy]]${SocialConfig.giftBackEnergy}',
                ),
              ),
            ],
          ),
        ),
      ],
      cta: tr('ex.ok'),
      onCta: close,
      onClose: close,
    );
  }
}

ArtRef _happyArt(String avatar) => Art.friend(
  Friends.byId(avatarFriend(avatar)),
  outfit: avatarOutfit(avatar),
  happy: true,
);

/// 목록 맨 위: 오늘 보낼 선물 상자들과 서로 받는 에너지.
class _GiftPanel extends StatelessWidget {
  const _GiftPanel({
    required this.left,
    required this.empty,
    required this.loading,
  });
  final int left;
  final bool empty, loading;

  @override
  Widget build(BuildContext context) {
    const max = SocialConfig.giftsPerDay;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3CF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9B23C), width: 2),
      ),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < max; i++)
                Container(
                  width: 46,
                  height: 46,
                  margin: const EdgeInsets.symmetric(horizontal: 5),
                  decoration: BoxDecoration(
                    color: i < left ? Colors.white : const Color(0xFFF3E6C4),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFFE2C98F),
                      width: 1.5,
                    ),
                  ),
                  alignment: Alignment.center,
                  child: ArtImage(
                    Art.icon(i < left ? 'gift' : 'check'),
                    size: i < left ? 36 : 26,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 7),
          IconText(
            empty
                ? tr('social.giftHint')
                : left > 0
                ? tr('social.giftLeft', {'n': left, 'max': max})
                : tr('social.giftAllSent', {'max': max}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF7A6242)),
          ),
          if (empty || left > 0) ...[
            const SizedBox(height: 2),
            IconText(
              tr('social.giftMine', _giftArgs),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: Color(0xFF4E3B29)),
            ),
          ],
          if (loading)
            const Padding(
              padding: EdgeInsets.only(top: 6),
              child: SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
        ],
      ),
    );
  }
}

class _RowButton extends StatelessWidget {
  const _RowButton({
    required this.text,
    required this.frame,
    required this.onTap,
    this.height = 44,
    this.size = 16,
  });
  final String text, frame;
  final VoidCallback? onTap;
  final double height, size;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: height,
    child: FilledButton(
      style: framedButton(
        FilledButton.styleFrom(
          padding: const EdgeInsets.symmetric(horizontal: 10),
        ),
        frame,
      ),
      onPressed: onTap,
      child: FitLine.oneLine(
        text,
        style: TextStyle(
          fontSize: size,
          color: frame == 'button_white'
              ? const Color(0xFF4E3B29)
              : Colors.white,
        ),
      ),
    ),
  );
}

/// 오늘 이미 보냈거나 다 쓴 자리: 버튼이 아니라 글로.
class _GiftDone extends StatelessWidget {
  const _GiftDone({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 44,
    child: Center(
      child: FitLine.oneLine(
        text,
        style: const TextStyle(fontSize: 15, color: Color(0xFF8A7458)),
      ),
    ),
  );
}

/// 추천 친구 한 줄: 얼굴 · Lv · 이름 · 구역 · 추가.
/// 추천 친구를 빈자리 없이 줄로: 홀수면 앞줄에 셋, 나머지는 둘씩.
List<List<SocialProfile>> _recRows(List<SocialProfile> all) {
  final rows = <List<SocialProfile>>[];
  var i = 0;
  if (all.length.isOdd && all.length >= 3) {
    rows.add(all.sublist(0, 3));
    i = 3;
  }
  for (; i < all.length; i += 2) {
    rows.add(all.sublist(i, min(i + 2, all.length)));
  }
  return rows;
}

/// 추천 친구 한 장: 가꾸는 정원 앞에 선 얼굴 + 이름 + 추가.
class _RecCard extends StatelessWidget {
  const _RecCard({
    required this.profile,
    required this.enabled,
    required this.onAdd,
    this.narrow = false,
  });

  /// 셋이 한 줄이면 좁아서 정원 이름은 배경 그림에 맡기고 레벨만 쓴다.
  final bool narrow;
  final SocialProfile profile;
  final bool enabled;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final area = Garden.areaAt(profile.area);
    final bg = Art.areaBackground(area);
    return RoundFrame(
      radius: 16,
      width: 2,
      line: const Color(0xFFE2D3B5),
      color: Colors.white,
      child: Column(
        children: [
          SizedBox(
            height: 74,
            child: Stack(
              fit: StackFit.expand,
              children: [
                bg.available
                    ? Image.asset(
                        bg.path,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, -.1),
                        cacheWidth: 500,
                      )
                    : ColoredBox(color: Color(area.ground)),
                Center(
                  child: _VisitFace(
                    avatar: safeAvatar(profile.avatar),
                    size: 54,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 6, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FitLine.oneLine(
                  profile.name,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF4E3B29),
                  ),
                ),
                FitLine.oneLine(
                  narrow
                      ? lvText(profile.level)
                      : tr('social.levelArea', {
                          'n': profile.level,
                          'area': areaName(area),
                        }),
                  textAlign: TextAlign.center,
                  style: _sub,
                ),
                const SizedBox(height: 6),
                _RowButton(
                  text: tr('social.add'),
                  frame: 'button_green',
                  onTap: enabled ? onAdd : null,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 친구 얼굴: 민트 동그라미 위에.
/// 나무 이름판 (title_plaque): 꽃 장식 · 테두리는 그대로, 가운데만 늘린다.
class _Plaque extends StatelessWidget {
  const _Plaque({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final img = Art.frame('title_plaque');
    const h = 48.0, k = h / 189;
    return SizedBox(
      height: h,
      child: Stack(
        children: [
          if (img.available)
            Positioned.fill(
              child: LayoutBuilder(
                builder: (context, b) => FittedBox(
                  fit: BoxFit.fill,
                  child: Image.asset(
                    img.path,
                    width: (b.maxWidth / k).clamp(450, double.infinity),
                    height: 189,
                    centerSlice: const Rect.fromLTRB(110, 60, 340, 130),
                    filterQuality: FilterQuality.medium,
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(32, 6, 32, 8),
            child: Center(child: child),
          ),
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.id, required this.size, this.ring});
  final String? ring;
  final String id;
  final double size;
  @override
  Widget build(BuildContext context) => RingOver(
    ring: ring,
    size: size,
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFFE3F4DA),
        shape: BoxShape.circle,
        border: Border.all(color: const Color(0xFFB9DDA4), width: 2),
      ),
      alignment: Alignment.center,
      child: ArtImage(avatarArt(id), size: size * 0.86),
    ),
  );
}

/// 프로필 아이콘 그림 (의상을 입었으면 그 의상).
ArtRef avatarArt(String? id) =>
    Art.friend(Friends.byId(avatarFriend(id)), outfit: avatarOutfit(id));

/// 고를 수 있는 아이콘: 가진 친구마다 기본 모습 + 가진 의상 (그림이 있는 것만).
List<String> avatarOptions(GameState game) => [
  for (final f in Friends.all)
    if (game.friends.contains(f.id)) ...[
      f.id,
      for (final o in Art.outfitsFor(f))
        if (game.ownsOutfit(f.id, o.id)) '${f.id}:${o.id}',
    ],
];

/// 내 아이콘 고르기 창.
class AvatarPicker extends StatefulWidget {
  const AvatarPicker({
    super.key,
    required this.options,
    required this.selected,
    this.onRing,
  });

  /// 테두리 고르는 창 열기 (없으면 버튼을 숨긴다).
  final VoidCallback? onRing;
  final List<String> options;
  final String selected;

  @override
  State<AvatarPicker> createState() => _AvatarPickerState();
}

class _AvatarPickerState extends State<AvatarPicker> {
  // SproutScrollbar 가 만든 컨트롤러 (고른 줄로 옮길 때 쓴다)
  ScrollController? _scroll;

  @override
  void initState() {
    super.initState();
    // 고른 아이콘이 아래쪽이면 그 줄이 보이게
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final sc = _scroll;
      if (sc == null || !sc.hasClients) return;
      final i = widget.options.indexOf(widget.selected);
      if (i < 0) return;
      final row = i ~/ _w;
      sc.jumpTo(min(sc.position.maxScrollExtent, max(0.0, (row - 1) * _row)));
    });
  }

  int _w = 3;
  static const double _tile = 66, _gap = 8, _row = _tile + _gap;

  @override
  Widget build(BuildContext context) {
    final h = MediaQuery.sizeOf(context).height;
    // 칸이 반쯤 잘려 보이지 않게, 보이는 높이는 늘 줄 단위 (넘치면 스크롤 막대가 늘 보인다)
    final rows = max(2, ((h * 0.45 + _gap) / _row).floor());
    return GameDialog(
      bg: 'renew_meadow',
      title: IconText(tr('social.avatarTitle'), textAlign: TextAlign.center),
      onClose: () => Navigator.pop(context),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconText(
            tr('social.avatarSub'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Color(0xFF5A4A36)),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (_, c) {
              // 새싹 손잡이 자리(18)를 빼고 한 줄에 들어가는 수
              _w = max(1, ((c.maxWidth - 18 + _gap) / (_tile + _gap)).floor());
              final total = (widget.options.length / _w).ceil();
              final scrolls = total > rows;
              return SizedBox(
                height: min(total, rows) * _row - _gap,
                child: SproutScrollbar(
                  builder: (sc) => SingleChildScrollView(
                    controller: _scroll = sc,
                    padding: EdgeInsets.only(right: scrolls ? 18 : 0),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: _gap,
                      runSpacing: _gap,
                      children: [
                        for (final id in widget.options)
                          _AvatarChoice(
                            id: id,
                            selected: id == widget.selected,
                            onTap: () {
                              sfx(Sfx.tap);
                              Navigator.pop(context, id);
                            },
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          if (widget.onRing != null) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                style: framedButton(
                  FilledButton.styleFrom(
                    minimumSize: const Size(0, 46),
                    foregroundColor: const Color(0xFF5A3A22),
                  ),
                  'button_white',
                ),
                onPressed: () {
                  Navigator.pop(context);
                  widget.onRing!();
                },
                child: FitLine.oneLine(
                  tr('dress.pickRing'),
                  style: const TextStyle(fontSize: 17),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AvatarChoice extends StatelessWidget {
  const _AvatarChoice({
    required this.id,
    required this.selected,
    required this.onTap,
  });
  final String id;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    child: GestureDetector(
      onTap: onTap,
      child: Container(
        width: 66,
        height: 66,
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1C9) : const Color(0xFFE3F4DA),
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? const Color(0xFFE9B528) : const Color(0xFFB9DDA4),
            width: selected ? 3.5 : 2,
          ),
        ),
        alignment: Alignment.center,
        child: ArtImage(avatarArt(id), size: 56),
      ),
    ),
  );
}

/// 동그란 아이콘 버튼 + 아래 작은 글자 (구경 · 선물 · 보냄).
// ---------------------------------------------------------------- 친구 정원 구경

/// 친구의 공개 프로필로 만든 읽기 전용 정원 (누를 수 없음) + 선물 보내기.
/// 하루 한 번 답례(에너지 3)는 선물이 나에게도 에너지를 주면서 없앴다 (D-397).
/// 친구가 고른 대표 정원부터 보이고, 다른 정원은 아래 작은 그림으로 바꿔 본다 (D-387).
Future<void> showVisitSheet(
  BuildContext context,
  SocialService social,
  GameState game,
  SocialFriend friend,
) {
  sfx(Sfx.open);
  return popDialog<void>(
    context: context,
    barrierColor: const Color(0x991E1A14),
    builder: (_) => _VisitWindow(social: social, game: game, friend: friend),
  );
}

class _VisitWindow extends StatefulWidget {
  const _VisitWindow({
    required this.social,
    required this.game,
    required this.friend,
  });
  final SocialService social;
  final GameState game;
  final SocialFriend friend;

  @override
  State<_VisitWindow> createState() => _VisitWindowState();
}

class _VisitWindowState extends State<_VisitWindow> {
  SocialProfile get p => widget.friend.profile;

  /// 창이 열려 있는 동안만 쓰는 일회용 정원.
  late final GameState visit = p.toVisitGame();

  /// 대표 정원 → 지금 꾸미는 정원 → 졸업 정원.
  late final List<int> views = {
    ?visit.showcaseArea,
    p.showcaseArea,
    if (visit.field.isNotEmpty || visit.fieldLandmark != null) FieldGarden.view,
  }.toList();
  late int at = views.first;

  Future<void> _gift() async {
    try {
      await _sendGift(context, widget.social, widget.game, widget.friend);
    } on SocialException catch (e) {
      sfx(Sfx.error);
      if (mounted) TopToast.show(context, socialErrorText(e.code));
    }
  }

  String _name(int v) => _gardenName(v);

  String _bg(int v) => v == FieldGarden.view
      ? 'assets/art/areas/${visit.fieldBgNow}_bg.webp'
      : Art.areaBackground(Garden.areaAt(v)).path;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.social,
    builder: (context, _) {
      final canGift =
          widget.social.canGift(widget.friend) &&
          !widget.social.isSending(widget.friend);
      return MusicPlace(
        id: visit.areaIdOf(at),
        child: RichDialog(
          bandRatio: GardenScene.aspect,
          fadeFrom: 0.93,
          crestRise: 34,
          crest: RingOver(
            ring: p.ring,
            size: 74,
            child: _VisitFace(avatar: p.avatar, size: 74),
          ),
          band: IgnorePointer(
            child: GardenScene(
              key: ValueKey('visit-$at'),
              game: visit,
              area: at,
              radius: 0,
              showEmptySlots: false,
              onSlotTap: (_) {},
              onVisitorTap: () {},
            ),
          ),
          title: tr('social.visitTitle', {'name': p.name}),
          titleSize: 24,
          subtitle: tr(
            p.score > 0 ? 'social.levelAreaScore' : 'social.levelArea',
            {
              'n': p.level,
              'area': _name(at),
              'score': (p.score / 10).toStringAsFixed(1),
            },
          ),
          body: [
            const SizedBox(height: 8),
            CoachSay(text: tr('social.visitSay')),
            if (views.length > 1) ...[
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final (i, v) in views.indexed) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: _VisitCard(
                        label: _name(v),
                        bg: _bg(v),
                        home: v == visit.showcaseArea,
                        on: at == v,
                        onTap: () {
                          if (at == v) return;
                          sfx(Sfx.tap);
                          setState(() => at = v);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 4),
          ],
          actions: [
            if (canGift)
              _RowButton(
                height: 54,
                size: 19,
                frame: 'button_green',
                text: tr('social.giftBtn', _giftArgs),
                onTap: _gift,
              )
            else
              _GiftDone(
                text: widget.social.giftSentToday(widget.friend)
                    ? '[[check]] ${tr('social.sentShort')}'
                    : '[[gift]] ${tr('social.tomorrow')}',
              ),
            // 신고: 정원 이름이 불쾌하거나 괴롭힘 · 사칭이면 (Play 사용자 제작 콘텐츠 정책)
            Center(
              child: TextButton(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.black45,
                  minimumSize: const Size(64, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                ),
                onPressed: () => _report(context, widget.social, widget.friend),
                child: IconText(
                  tr('social.report'),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
}

/// 창 위에 걸친 친구 얼굴 (정원 메달과 같은 틀).
class _VisitFace extends StatelessWidget {
  const _VisitFace({required this.avatar, required this.size});
  final String avatar;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      gradient: const RadialGradient(
        center: Alignment(0, -0.3),
        colors: [Color(0xFFFFFDF5), Color(0xFFFFE7B3)],
      ),
      border: Border.all(color: Colors.white, width: 4),
      boxShadow: const [
        BoxShadow(color: Color(0xFFE9B949), spreadRadius: 3),
        BoxShadow(
          color: Color(0xFF7A5530),
          spreadRadius: 3,
          offset: Offset(0, 4),
        ),
      ],
    ),
    child: Center(child: ArtImage(avatarArt(avatar), size: size * 0.74)),
  );
}

/// 정원 고르기: 그 정원의 작은 그림 + 이름. 대표 정원에는 하트.
class _VisitCard extends StatelessWidget {
  const _VisitCard({
    required this.label,
    required this.bg,
    required this.home,
    required this.on,
    required this.onTap,
  });
  final String label, bg;
  final bool home, on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: on,
    child: GestureDetector(
      onTap: onTap,
      child: RoundFrame(
        radius: 14,
        width: on ? 3 : 2,
        line: on ? const Color(0xFFE9A92B) : const Color(0xFFEADDBE),
        color: on ? const Color(0xFFFFF0C2) : Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 46,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  Image.asset(
                    bg,
                    fit: BoxFit.cover,
                    cacheWidth: 480,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFFDDEBC2)),
                  ),
                  if (home)
                    Positioned(
                      left: 5,
                      top: 5,
                      child: ArtImage(Art.icon('heart'), size: 20),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 3, 6, 5),
              child: FitLine.oneLine(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: Color(0xFF5A3E12)),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> _report(
  BuildContext context,
  SocialService social,
  SocialFriend friend,
) async {
  final pick = await popDialog<(String, bool)>(
    context: context,
    builder: (_) => _ReportDialog(name: friend.profile.name),
  );
  if (pick == null || !context.mounted) return;
  try {
    await social.reportFriend(friend, pick.$1, alsoRemove: pick.$2);
    if (!context.mounted) return;
    TopToast.show(context, tr('social.reportDone'));
    if (pick.$2) Navigator.of(context).maybePop();
  } catch (_) {
    if (context.mounted) TopToast.show(context, tr('social.reportFail'));
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.name});
  final String name;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  String _reason = SocialService.reportReasons.first;
  bool _remove = true;

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      title: IconText(tr('social.report'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          IconText(
            tr('social.reportAbout', {'name': widget.name}),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 6),
          RadioGroup<String>(
            groupValue: _reason,
            onChanged: (v) => setState(() => _reason = v ?? _reason),
            child: Column(
              children: [
                for (final r in SocialService.reportReasons)
                  RadioListTile<String>(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: r,
                    title: IconText(tr('social.reportReason.$r')),
                  ),
              ],
            ),
          ),
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            value: _remove,
            onChanged: (v) => setState(() => _remove = v ?? true),
            title: IconText(tr('social.reportRemove')),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: IconText(tr('common.cancel')),
        ),
        FilledButton(
          style: plainButton(
            FilledButton.styleFrom(backgroundColor: Colors.redAccent),
          ),
          onPressed: () => Navigator.pop(context, (_reason, _remove)),
          child: IconText(tr('social.reportSend')),
        ),
      ],
    );
  }
}

class _RenameDialog extends StatefulWidget {
  const _RenameDialog({required this.initial});
  final String initial;

  @override
  State<_RenameDialog> createState() => _RenameDialogState();
}

class _RenameDialogState extends State<_RenameDialog> {
  late final _c = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final name = cleanName(_c.text);
    if (name.isEmpty) return;
    Navigator.pop(context, name);
  }

  @override
  Widget build(BuildContext context) {
    return GameDialog(
      bg: 'renew_meadow',
      title: IconText(tr('social.rename'), textAlign: TextAlign.center),
      content: TextField(
        controller: _c,
        autofocus: true,
        maxLength: SocialConfig.nameMax,
        onSubmitted: (_) => _ok(),
        decoration: InputDecoration(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: IconText(tr('common.cancel')),
        ),
        FilledButton(
          style: framedButton(FilledButton.styleFrom(), 'button_green'),
          onPressed: _ok,
          child: IconText(tr('common.ok')),
        ),
      ],
    );
  }
}

/// 친구 초대 칸 (D-045): 초대하기 버튼 + 받은 보상 n/5 + 초대한 친구들의 진행 (Lv · 접속한 날 · 남은 날).
class _InviteCard extends StatelessWidget {
  const _InviteCard({
    required this.social,
    required this.game,
    required this.onInvite,
  });
  final SocialService social;
  final GameState game;
  final VoidCallback onInvite;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return RoundFrame(
      radius: 18,
      width: 2.5,
      line: const Color(0xFFE6BD62),
      color: const Color(0xFFFFFBF0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 104,
            child: StageBand(
              bg: 'renew_meadow',
              still: true,
              child: ArtImage(Art.icon('invite'), size: 92),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FitLine.oneLine(
                  tr('invite.title'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 19,
                    color: Color(0xFF4E3B29),
                  ),
                ),
                const SizedBox(height: 8),
                RewardTiles([
                  RewardTile(
                    art: ArtImage(Art.icon('dia_3'), size: 50),
                    size: 50,
                    value: '+${Invite.rewardGems}',
                    label: tr('invite.me'),
                  ),
                  RewardTile(
                    art: ArtImage(Art.icon('dia_2'), size: 50),
                    size: 50,
                    value: '+${Invite.welcomeGems}',
                    label: tr('invite.friend'),
                  ),
                ]),
                const SizedBox(height: 8),
                MeterCard(
                  art: Art.icon('friends'),
                  label: tr('invite.count'),
                  n: game.inviteRewarded.length,
                  max: Invite.maxRewards,
                ),
                const SizedBox(height: 8),
                OfferNote(tr('invite.when')),
                const SizedBox(height: 8),
                SizedBox(
                  height: 50,
                  child: FilledButton(
                    style: framedButton(
                      FilledButton.styleFrom(),
                      'button_green',
                    ),
                    onPressed: onInvite,
                    child: FitLine.oneLine(
                      tr('invite.button'),
                      style: const TextStyle(fontSize: 18, color: Colors.white),
                    ),
                  ),
                ),
                for (final f in social.invitees)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Row(
                      children: [
                        ArtImage(avatarArt(f.profile.avatar), size: 30),
                        const SizedBox(width: 8),
                        Expanded(
                          child: FitLine.oneLine(
                            f.profile.name,
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                        IconText(
                          game.inviteRewarded.contains(f.uid)
                              ? tr('invite.rewarded')
                              : tr('invite.progress', {
                                  'lv': f.profile.level,
                                  'needLv': Invite.needLevel,
                                  'days': f.profile.days,
                                  'needDays': Invite.needDays,
                                  'left': f.profile.inviteDaysLeft(now),
                                }),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Color(0xFF7A6248),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
