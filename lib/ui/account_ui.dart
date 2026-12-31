import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart' show areaName;
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import '../services/auth_service.dart';
import '../services/crash_service.dart';
import '../services/save_service.dart';
import 'mail_ui.dart' show mailAgo;
import 'start_screens.dart' show TitleLogo;
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/frame_box.dart';
import 'widgets/settings_kit.dart';

/// 첫 실행 로그인 화면: 카카오 / Google / 게스트.
///
/// 버튼은 각 회사의 공식 가이드를 따른다:
/// - 카카오: 배경 #FEE500, 검은 말풍선 심볼, 글자 85% 검정, 둥근 모서리 12 (카카오 로그인 디자인 가이드)
/// - Google: 흰 배경, #747775 테두리, 공식 G 로고, 글자 #1F1F1F (Google 로그인 브랜딩 가이드)
/// 실패하면 화면 안에 이유를 짧게 보여 준다 (어느 쪽이 거절했고 코드가 무엇인지).
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.auth, required this.onError});
  final AuthService auth;
  final void Function(String code) onError;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  String? _pending; // 누른 버튼 (그 버튼에만 로딩 표시)
  String? _error;
  String? _detail;
  String? _diag; // 로그인 실패 때 원인 찾기용 (서명 해시 · 키 일부)
  bool _copied = false;

  AuthService get auth => widget.auth;

  @override
  void initState() {
    super.initState();
    unawaited(Analytics.instance.funnel('login_view'));
  }

  Future<void> _go(String which, Future<void> Function() f) async {
    unawaited(Analytics.instance.funnel('login_tap', {'method': which}));
    sfx(Sfx.tap);
    setState(() {
      _pending = which;
      _error = null;
      _detail = null;
      _diag = null;
      _copied = false;
    });
    try {
      await f();
      unawaited(Analytics.instance.funnel('login_ok', {'method': which}));
    } on AuthException catch (e) {
      // 누르고 성공하지 못한 이유 (취소 포함, D-142: 주간 지표에서 7명이 멈춘 까닭을 보려고)
      Analytics.instance.log('login_fail', {'via': which, 'code': e.code});
      if (e.code != 'cancelled' && mounted) {
        sfx(Sfx.error);
        setState(() {
          _error = tr(e.code == 'timeout' ? 'login.timeout' : 'login.failed');
          _detail = e.detail.isEmpty ? null : e.detail;
        });
        final d = await widget.auth.diagnostics();
        if (mounted) setState(() => _diag = d);
        if (mounted) await showLoginFailed(context, widget.auth, which, e);
      }
    } finally {
      if (mounted) setState(() => _pending = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = Art.titleBg();
    final fg = Art.titleFg();
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([auth, L10n.instance]),
        builder: (context, _) => LayoutBuilder(
          builder: (context, c) => Stack(
            fit: StackFit.expand,
            children: [
              // 타이틀 화면과 같은 그림: 배경 · 앞 덤불 (로그인도 게임의 첫인상)
              Image.asset(
                bg.available ? bg.path : 'assets/art/areas/yard_bg.webp',
                fit: BoxFit.cover,
              ),
              if (fg.available)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Image.asset(fg.path, fit: BoxFit.fitWidth),
                ),
              SafeArea(
                child: SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: c.maxHeight - 60),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SizedBox(height: c.maxHeight * 0.05),
                          Center(
                            child: TitleLogo(
                              width: min(340, c.maxWidth * 0.82),
                            ),
                          ),
                          const SizedBox(height: 6),
                          // 친구들: 민트가 가운데 앞, 셋이 뒤에서 둘러싼 무대 (발이 패널 위에 걸친다)
                          SizedBox(
                            height: 150,
                            child: Center(
                              child: SizedBox(
                                width: 330,
                                height: 150,
                                child: Stack(
                                  clipBehavior: Clip.none,
                                  children: [
                                    // 첫 화면에서 아직 못 만난 친구 다섯: 손 흔들기 · 기뻐하기, 모두 발목까지 패널에 가려진다
                                    for (final (id, pose, left, size) in const [
                                      ('bogeul', 'wave', 0.0, 90.0),
                                      ('pposong', 'wave', 240.0, 90.0),
                                      ('dotori', 'happy', 46.0, 100.0),
                                      ('kongtteok', 'happy', 184.0, 100.0),
                                      ('danpung', 'wave', 107.0, 116.0),
                                    ])
                                      Positioned(
                                        left: left,
                                        bottom: -20,
                                        child: ArtImage(
                                          _friendPose(id, pose),
                                          size: size,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          // 로그인 패널: 크림색 카드 + 갈색 테두리 (게임 창과 같은 모양)
                          Container(
                            padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                            decoration: BoxDecoration(
                              color: const Color(0xF2FFF8EA),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: const Color(0xFF7A5230),
                                width: 3,
                              ),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x33000000),
                                  blurRadius: 14,
                                  offset: Offset(0, 6),
                                ),
                              ],
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                IconText(
                                  tr('login.subtitle'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Color(0xFF6B5A44),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                if (auth.kakaoOffered) ...[
                                  _BrandButton(
                                    label: tr('login.kakao'),
                                    background: const Color(0xFFFEE500),
                                    foreground: const Color(0xD9000000),
                                    logo: 'assets/art/brand/kakao_symbol.png',
                                    busy: _pending == 'kakao',
                                    onTap: _pending != null
                                        ? null
                                        : () => _go('kakao', auth.signInKakao),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                if (auth.googleEnabled) ...[
                                  _BrandButton(
                                    label: tr('login.google'),
                                    background: Colors.white,
                                    foreground: const Color(0xFF1F1F1F),
                                    border: const Color(0xFF747775),
                                    logo: 'assets/art/brand/google_g.png',
                                    busy: _pending == 'google',
                                    onTap: _pending != null
                                        ? null
                                        : () =>
                                              _go('google', auth.signInGoogle),
                                  ),
                                  const SizedBox(height: 10),
                                ],
                                SizedBox(
                                  height: 52,
                                  child: FilledButton(
                                    style: framedButton(
                                      FilledButton.styleFrom(
                                        backgroundColor: Palette.primary,
                                        foregroundColor: Colors.white,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                        ),
                                      ),
                                      'button_green',
                                    ),
                                    // 다른 로그인이 멈춰 있어도 게스트로는 언제든 들어갈 수 있다
                                    onPressed: _pending == 'guest'
                                        ? null
                                        : () => _go('guest', auth.signInGuest),
                                    child: _pending == 'guest'
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 3,
                                              color: Colors.white,
                                            ),
                                          )
                                        : Text(
                                            tr('login.guest'),
                                            style: const TextStyle(
                                              fontSize: 18,
                                            ),
                                          ),
                                  ),
                                ),
                                if (_error != null) ...[
                                  const SizedBox(height: 12),
                                  Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFFFEDE6),
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: const Color(0xFFE07A5F),
                                      ),
                                    ),
                                    child: Column(
                                      children: [
                                        IconText(
                                          _error!,
                                          textAlign: TextAlign.center,
                                          style: const TextStyle(
                                            fontSize: 14,
                                            color: Color(0xFF9A3B22),
                                          ),
                                        ),
                                        if (_detail != null)
                                          SelectableText(
                                            _detail!,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Colors.black45,
                                            ),
                                          ),
                                        if (_diag != null) ...[
                                          const SizedBox(height: 6),
                                          SelectableText(
                                            _diag!,
                                            textAlign: TextAlign.center,
                                            style: const TextStyle(
                                              fontSize: 10,
                                              color: Colors.black38,
                                            ),
                                          ),
                                          TextButton(
                                            onPressed: () {
                                              Clipboard.setData(
                                                ClipboardData(
                                                  text:
                                                      '${_detail ?? ''}\n$_diag',
                                                ),
                                              );
                                              setState(() => _copied = true);
                                            },
                                            child: Text(
                                              tr(
                                                _copied
                                                    ? 'login.copied'
                                                    : 'login.copyDiag',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ],
                                const SizedBox(height: 12),
                                IconText(
                                  tr('login.guestNote'),
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    color: Colors.black54,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                // 가로 공간이 부족하면 줄을 나눠 글자 크기를 유지한다.
                                Wrap(
                                  alignment: WrapAlignment.center,
                                  spacing: 8,
                                  runSpacing: 0,
                                  children: [
                                    for (final (i, e)
                                        in L10n.supported.entries.indexed) ...[
                                      // 여덟 언어면 마지막 줄에 하나만 남지 않게
                                      if (i == 6)
                                        const SizedBox(width: double.infinity),
                                      TextButton(
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 6,
                                          ),
                                          minimumSize: const Size(0, 40),
                                        ),
                                        onPressed: () =>
                                            L10n.instance.setLanguage(e.key),
                                        child: Text(
                                          e.value,
                                          style: TextStyle(
                                            // 언어 이름은 어느 언어에서나 같은 폭으로 (일본어 글꼴 라틴이 넓다)
                                            fontFamily: 'Jua',
                                            fontFamilyFallback: const [
                                              'MochiyPop',
                                              'NunitoVi',
                                            ],
                                            fontSize: 14,
                                            color: L10n.instance.lang == e.key
                                                ? Palette.primary
                                                : Colors.black54,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 로그인 무대용 친구 그림: 포즈 그림이 없으면 기본 그림.
ArtRef _friendPose(String id, String pose) {
  final r = ArtRef('assets/art/friends/${id}_$pose.webp', '');
  return r.available ? r : Art.friend(Friends.byId(id));
}

/// 공식 가이드 모양의 로그인 버튼 (로고 왼쪽 고정, 글자 가운데).
class _BrandButton extends StatelessWidget {
  const _BrandButton({
    required this.label,
    required this.background,
    required this.foreground,
    required this.logo,
    required this.busy,
    required this.onTap,
    this.border,
  });
  final String label;
  final Color background;
  final Color foreground;
  final Color? border;
  final String logo;
  final bool busy;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: border == null ? BorderSide.none : BorderSide(color: border!),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                left: 18,
                child: Image.asset(
                  logo,
                  width: 22,
                  height: 22,
                  filterQuality: FilterQuality.medium,
                ),
              ),
              busy
                  ? SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(
                        strokeWidth: 3,
                        color: foreground,
                      ),
                    )
                  // 로고 자리(왼쪽 18+22)를 비워 두고 가운데에 맞춘다 — 긴 언어는 줄여서 한 줄
                  // (D-200: 스페인어 'Iniciar sesión con Kakao' 가 로고에 겹쳤다)
                  : Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          label,
                          maxLines: 1,
                          style: TextStyle(
                            fontSize: 17,
                            color: foreground,
                            fontFamily: 'Roboto',
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }
}

class AccountSection extends StatelessWidget {
  const AccountSection({
    super.key,
    required this.auth,
    required this.save,
    required this.onLinkGoogle,
    required this.onLinkKakao,
    required this.onSignOut,
    required this.onDelete,
  });
  final AuthService auth;
  final SaveService save;
  final VoidCallback onLinkGoogle;
  final VoidCallback onLinkKakao;
  final VoidCallback onSignOut;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([auth, save]),
      builder: (context, _) {
        final p = auth.provider;
        // 로그인했는데 이번 실행에서 아직 클라우드에 안 올렸으면 '오프라인'이 아니라 '곧 저장' (D-211)
        final cloud = p != LoginProvider.guest || save.uid != null;
        final status = switch (save.status) {
          SyncStatus.local when cloud => tr('account.cloudSoon'),
          SyncStatus.error when cloud => tr('account.cloudError'),
          SyncStatus.local => tr('account.offline'),
          SyncStatus.syncing => tr('account.syncing'),
          SyncStatus.synced => tr('account.synced', {
            'time': _hm(save.lastCloudSave),
          }),
          SyncStatus.error => tr('account.offline'),
        };
        // 설정의 계정 영역 (패널은 설정이 감싼다, D-175): 버튼은 모두 settings_kit
        return SetColumn(
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p == LoginProvider.guest
                        ? tr('account.guest')
                        : tr('account.signedIn', {
                            'provider': tr('account.provider.${p.name}'),
                          }),
                    style: const TextStyle(fontSize: 17),
                  ),
                  Text(
                    status,
                    style: const TextStyle(fontSize: 13, color: Colors.black45),
                  ),
                  if (p == LoginProvider.guest &&
                      (auth.googleEnabled || auth.kakaoOffered)) ...[
                    const SizedBox(height: 6),
                    IconText(
                      tr('account.linkHint'),
                      style: const TextStyle(fontSize: 14),
                    ),
                  ],
                ],
              ),
            ),
            if (p == LoginProvider.guest && auth.kakaoOffered)
              SetButton(
                '[[kakao]] ${tr('account.linkKakao')}',
                onPressed: auth.busy ? null : onLinkKakao,
              ),
            if (p == LoginProvider.guest && auth.googleEnabled)
              SetButton(
                '[[google]] ${tr('account.linkGoogle')}',
                onPressed: auth.busy ? null : onLinkGoogle,
              ),
            SetButton(
              tr('account.logout'),
              onPressed: auth.busy ? null : onSignOut,
            ),
            SetButton(
              tr('account.delete'),
              kind: SetKind.danger,
              onPressed: auth.busy ? null : onDelete,
            ),
          ],
        );
      },
    );
  }

  static String _hm(DateTime? t) => t == null
      ? ''
      : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

/// 기기/클라우드 저장이 다를 때 고르는 창. true = 클라우드.
Future<bool> askSaveConflict(
  BuildContext context,
  SaveSummary local,
  SaveSummary cloud,
) async {
  // 뒤로 가기로 닫히면 고를 때까지 다시 묻는다 (D-140: 예전에는 클라우드로 정해져 기기 진행이 사라졌다)
  bool? r;
  while (r == null && context.mounted) {
    r = await showSaveConflict(context, local, cloud);
  }
  return r ?? true;
}

Future<bool?> showSaveConflict(
  BuildContext context,
  SaveSummary local,
  SaveSummary cloud,
) {
  return popDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => GameDialog(
      title: IconText(tr('conflict.title'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (Art.hero('save_choice_hero') case final h?) ArtImage(h, size: 96),
          const SizedBox(height: 6),
          IconText(
            tr('conflict.body'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 14, color: Color(0xFF7A6242)),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _SaveCard(
                  name: tr('conflict.local'),
                  save: local,
                  onTap: () => Navigator.pop(ctx, false),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _SaveCard(
                  name: tr('conflict.cloud'),
                  save: cloud,
                  onTap: () => Navigator.pop(ctx, true),
                ),
              ),
            ],
          ),
        ],
      ),
      actions: const [],
    ),
  );
}

/// 저장 하나 (D-414): 언제 · 레벨 · 정원 · 재단장. 고르는 버튼은 카드 안에.
class _SaveCard extends StatelessWidget {
  const _SaveCard({
    required this.name,
    required this.save,
    required this.onTap,
  });
  final String name;
  final SaveSummary save;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const soft = TextStyle(fontSize: 14, color: Color(0xFF6B5638));
    final at = save.savedAt;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 12, 10, 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: Column(
        children: [
          FitLine.oneLine(
            name,
            style: const TextStyle(fontSize: 16, color: Color(0xFF4E3B29)),
          ),
          FitLine.oneLine(
            at == null ? '-' : mailAgo(at, DateTime.now()),
            style: const TextStyle(fontSize: 13, color: Color(0xFF9A7A3A)),
          ),
          const SizedBox(height: 8),
          FitLine.oneLine(
            lvText(save.level),
            style: const TextStyle(
              fontSize: 26,
              height: 1.1,
              color: Color(0xFF3F8F4F),
            ),
          ),
          FitLine.oneLine(areaName(Garden.areaAt(save.area)), style: soft),
          FitLine.oneLine(
            save.renews > 0
                ? tr('conflict.renew', {'n': save.renews})
                : tr('conflict.noRenew'),
            style: soft,
          ),
          const SizedBox(height: 10),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: framedButton(
                FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                'button_green',
              ),
              onPressed: onTap,
              child: FitLine.oneLine(
                tr('conflict.go'),
                style: const TextStyle(fontSize: 16, color: Colors.white),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 로그인 실패: 짧은 안내 창 + 우리에게 기록 (어느 로그인 · 어떤 오류 · 진단). 확인을 누른 것도 남긴다.
Future<void> showLoginFailed(
  BuildContext context,
  AuthService auth,
  String which,
  AuthException e,
) async {
  final diag = await auth.diagnostics();
  unawaited(
    CrashService.issue('login_failed', {
      'provider': which,
      'code': e.code,
      'detail': e.detail,
      'diag': diag.replaceAll('\n', ' | '),
    }),
  );
  if (!context.mounted) return;
  await popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      title: IconText(tr('login.failTitle'), textAlign: TextAlign.center),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ArtImage(Art.mint('sorry', fallbackPose: 'sleep'), size: 84),
          const SizedBox(height: 8),
          IconText(
            tr(e.code == 'timeout' ? 'login.timeout' : 'login.failBody'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16),
          ),
        ],
      ),
      actionsAlignment: MainAxisAlignment.center,
      onClose: () => Navigator.pop(ctx),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(minimumSize: const Size(120, 48)),
            'button_green',
          ),
          onPressed: () => Navigator.pop(ctx),
          child: IconText(
            tr('common.ok'),
            style: const TextStyle(fontSize: 18),
          ),
        ),
      ],
    ),
  );
  unawaited(
    CrashService.issue('login_failed_ack', {'provider': which, 'code': e.code}),
  );
}
