import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, MethodChannel;
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import 'package:audioplayers/audioplayers.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import '../services/social_service.dart';
import 'share_card.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/top_toast.dart';

/// 공유에 쓰는 내 정보 (친구 기능이 있으면 main 이 채운다).
class ShareInfo {
  static String? Function() code = () => null;
  static String? Function() name = () => null;
}

/// 자랑 카드 그림.
Future<Uint8List> renderShareCard(
  GameState game,
  ShareKind kind, {
  int? area,
  Chain? chain,
  int seeds = 0,
}) => ShareCard.render(
  kind: kind,
  game: game,
  area: area,
  chain: chain,
  seeds: seeds,
  code: ShareInfo.code(),
  name: ShareInfo.name(),
);

/// 자랑 카드 미리보기 + '자랑하기' (휴대폰 공유창). 하루 한 번 에너지.
Future<void> showShareDialog(
  BuildContext context,
  GameState game,
  ShareKind kind, {
  int? area,
  Chain? chain,
  int seeds = 0,
  // 미리 그려 둔 그림 (D-323: 구역 완성 축하 동안 그려 둬 빈 창으로 기다리지 않게)
  Future<Uint8List>? image,
}) async {
  Analytics.instance.shareOpen(kind.name);
  final png =
      image ??
      renderShareCard(game, kind, area: area, chain: chain, seeds: seeds);
  // 친구 사진관에서 찍은 사진: 제목과 단추가 다르다 (저장 · 자랑하기)
  final photo = kind == ShareKind.photo;
  var busy = false;
  await popDialog<void>(
    context: context,
    builder: (ctx) => GameDialog(
      bg: 'renew_studio',
      stackActions: true,
      title: IconText(
        tr(photo ? 'studio.done' : 'share.dialogTitle'),
        textAlign: TextAlign.center,
      ),
      onClose: () => Navigator.pop(ctx),
      content: FutureBuilder<Uint8List>(
        future: png,
        builder: (_, snap) => AspectRatio(
          aspectRatio: ShareCard.w / ShareCard.h,
          child: snap.hasData
              ? Container(
                  // 인화한 사진처럼 살짝 떠 보이게
                  decoration: !photo
                      ? null
                      : BoxDecoration(
                          borderRadius: BorderRadius.circular(14),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000),
                              blurRadius: 8,
                              offset: Offset(0, 3),
                            ),
                          ],
                        ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.memory(snap.data!, fit: BoxFit.contain),
                  ),
                )
              // 그림을 못 그렸으면 빙글빙글 도는 빈 창 대신 알려 준다
              : Center(
                  child: snap.hasError
                      ? IconText(
                          tr('share.failed'),
                          textAlign: TextAlign.center,
                        )
                      : const CircularProgressIndicator(),
                ),
        ),
      ),
      actions: [
        // 그림이 준비되기 전에는 누를 수 없고, 한 번만 눌린다
        // (두 번 누르면 아래 화면까지 닫히고 두 번 공유됐다)
        FutureBuilder<Uint8List>(
          future: png,
          builder: (_, snap) => FilledButton(
            style: framedButton(
              FilledButton.styleFrom(
                minimumSize: const Size(double.infinity, 56),
                backgroundColor: Palette.primary,
                foregroundColor: Colors.white,
              ),
              'button_green',
            ),
            onPressed: !snap.hasData
                ? null
                : () async {
                    if (busy || !ctx.mounted) return;
                    busy = true;
                    Navigator.pop(ctx);
                    await _share(context, game, kind, snap.data!);
                  },
            child: FitLine.oneLine(
              game.shareRewardReady
                  ? '${tr('share.button')}  [[energy]]+${Invite.shareEnergy}'
                  : tr('share.button'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 19),
            ),
          ),
        ),
        // 사진관 사진은 갤러리에 남길 수 있다
        if (photo)
          FutureBuilder<Uint8List>(
            future: png,
            builder: (_, snap) => FilledButton(
              key: const ValueKey('studio-save'),
              style: cancelButton(),
              onPressed: !snap.hasData
                  ? null
                  : () async {
                      if (busy || !ctx.mounted) return;
                      busy = true;
                      Navigator.pop(ctx);
                      await savePhoto(context, game, snap.data!);
                    },
              child: FitLine.oneLine(
                tr('studio.save'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 18),
              ),
            ),
          ),
        // 그림 없이 초대 글과 링크만 (메신저에서 링크가 바로 눌리게)
        if (!photo)
          TextButton(
            onPressed: () async {
              if (busy || !ctx.mounted) return;
              busy = true;
              Navigator.pop(ctx);
              await _shareText(context, game, kind);
            },
            child: IconText(tr('share.linkOnly')),
          ),
      ],
    ),
  );
}

/// 사진을 휴대폰 갤러리에 남긴다 (Pictures/MintAndFriends, 권한은 묻지 않는다).
/// 못 남기는 기기 · 오류 · 답이 없을 때는 말없이 공유창으로 넘어간다 (거기서 저장할 수 있다).
Future<void> savePhoto(
  BuildContext context,
  GameState game,
  Uint8List png,
) async {
  sfx(Sfx.tap);
  var ok = false;
  try {
    ok =
        await const MethodChannel('mint/gallery')
            .invokeMethod<bool>('save', {
              'png': png,
              'name': 'mint_${game.now.millisecondsSinceEpoch}.png',
            })
            .timeout(const Duration(seconds: 8)) ??
        false;
  } catch (e) {
    debugPrint('photo not saved: $e');
  }
  Analytics.instance.log('photo_save', {'ok': ok ? 1 : 0});
  if (!context.mounted) return;
  if (ok) {
    sfx(Sfx.unlock);
    TopToast.show(context, tr('studio.saved'));
  } else {
    await _share(context, game, ShareKind.photo, png);
  }
}

Future<void> _share(
  BuildContext context,
  GameState game,
  ShareKind kind,
  Uint8List png,
) async {
  sfx(Sfx.tap);
  final code = ShareInfo.code();
  unawaited(SocialService.markInviteShared()); // 초대 확인을 한동안 켠다
  final text = trPlain(
    code == null || code.isEmpty ? 'share.textNoCode' : 'share.text',
    {'code': code ?? '', 'link': Invite.link(code)},
  );
  // 카카오톡 등은 그림을 붙이면 글을 버린다: 초대 글 · 링크를 미리 복사해 두고 알려 준다 (D-083)
  await Clipboard.setData(ClipboardData(text: text));
  if (context.mounted) TopToast.show(context, tr('share.copied'));
  try {
    final dir = await getTemporaryDirectory();
    final f = File('${dir.path}/mint_and_friends_${kind.name}.png');
    await f.writeAsBytes(png, flush: true);
    final r = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(f.path, mimeType: 'image/png')],
        text: text,
      ),
    );
    // 닫기만 하면 보상 없음. 보냈거나 (기기가 결과를 알려 주지 않는 경우 포함) 이면 하루 한 번 에너지.
    if (r.status == ShareResultStatus.dismissed) return;
    Analytics.instance.shareDone(kind.name, r.raw);
    final got = game.claimShareReward();
    if (got > 0 && context.mounted) {
      sfx(Sfx.coin);
      TopToast.show(context, tr('share.reward', {'n': got}));
    }
  } catch (e) {
    // 그림 첨부 공유가 안 되는 기기: 글과 링크만이라도 보낸다 (원인은 분석 · 화면에 남긴다)
    final why = '$e';
    debugPrint('share failed: $why');
    Analytics.instance.log('share_error', {
      'kind': kind.name,
      'why': why.length > 90 ? why.substring(0, 90) : why,
    });
    try {
      final r = await SharePlus.instance.share(ShareParams(text: text));
      if (r.status == ShareResultStatus.dismissed) return;
      Analytics.instance.shareDone(kind.name, 'text');
      final got = game.claimShareReward();
      if (got > 0 && context.mounted) {
        sfx(Sfx.coin);
        TopToast.show(context, tr('share.reward', {'n': got}));
      }
    } catch (e2) {
      if (context.mounted) {
        TopToast.show(
          context,
          '${tr('share.failed')}\n${'$e2'.length > 80 ? '$e2'.substring(0, 80) : e2}',
        );
      }
    }
  }
}

/// 정원 화면 등에 붙이는 작은 '자랑하기' 버튼 (카메라 아이콘).
class ShareButton extends StatelessWidget {
  const ShareButton({super.key, required this.onTap, this.size = 44});
  final VoidCallback onTap;
  final double size;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Semantics(
      button: true,
      label: tr('share.button'),
      child: ArtImage(Art.icon('share'), size: size),
    ),
  );
}

/// 진단용 (빌드 옵션 SHARE_PROBE): 화면 없이 자랑 카드를 그려 공유를 단계별로 실행하고 결과를 로그에 남긴다.
/// 에뮬레이터 워크플로(share-probe.yml)가 'SHAREPROBE' 줄을 모아 보여 준다.
Future<void> runShareProbe(GameState game) async {
  void log(String s) => print('SHAREPROBE $s'); // ignore: avoid_print
  try {
    // 같은 원인(JNI 플러그인)을 쓰는 저장 · 소리 캐시도 함께 확인
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('probe', 'ok');
      log('prefs ${prefs.getString('probe')}');
    } catch (e) {
      log('prefs ERROR $e');
    }
    try {
      final u = await AudioCache.instance.load('audio/bgm_garden.ogg');
      log('audio cache ok ${u.path.split('/').last}');
    } catch (e) {
      log('audio cache ERROR $e');
    }
    log('render start');
    final png = await ShareCard.render(kind: ShareKind.garden, game: game);
    log('render ok ${png.length} bytes');
    final dir = await getTemporaryDirectory();
    log('temp ${dir.path}');
    final f = File('${dir.path}/mint_and_friends_probe.png');
    await f.writeAsBytes(png, flush: true);
    log('file ok ${await f.length()}');
    try {
      final r = await SharePlus.instance
          .share(
            ShareParams(
              files: [XFile(f.path, mimeType: 'image/png')],
              text: 'probe text',
            ),
          )
          .timeout(const Duration(seconds: 6));
      log('share files result ${r.status} ${r.raw}');
    } catch (e, st) {
      log('share files ERROR $e');
      log('stack ${st.toString().split('\n').take(6).join(' | ')}');
    }
    try {
      final r = await SharePlus.instance
          .share(ShareParams(text: 'probe text only'))
          .timeout(const Duration(seconds: 6));
      log('share text result ${r.status} ${r.raw}');
    } catch (e) {
      log('share text ERROR $e');
    }
  } catch (e, st) {
    log('probe ERROR $e');
    log('stack ${st.toString().split('\n').take(6).join(' | ')}');
  }
  log('done');
}

/// 글과 링크만 공유 (그림 없이).
Future<void> _shareText(
  BuildContext context,
  GameState game,
  ShareKind kind,
) async {
  sfx(Sfx.tap);
  final code = ShareInfo.code();
  unawaited(SocialService.markInviteShared()); // 초대 확인을 한동안 켠다
  final text = trPlain(
    code == null || code.isEmpty ? 'share.textNoCode' : 'share.text',
    {'code': code ?? '', 'link': Invite.link(code)},
  );
  try {
    final r = await SharePlus.instance.share(ShareParams(text: text));
    if (r.status == ShareResultStatus.dismissed) return;
    Analytics.instance.shareDone(kind.name, 'text');
    final got = game.claimShareReward();
    if (got > 0 && context.mounted) {
      sfx(Sfx.coin);
      TopToast.show(context, tr('share.reward', {'n': got}));
    }
  } catch (_) {
    if (context.mounted) TopToast.show(context, tr('share.failed'));
  }
}
