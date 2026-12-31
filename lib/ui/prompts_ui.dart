import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/notify_service.dart';
import '../services/prompt_service.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/top_toast.dart';

/// 알림 켜기 안내 (D-171): 알림이 꺼진 사람에게, 좋은 순간에, 2주에 한 번 · 모두 4번까지.
/// 창을 띄웠으면 true.
Future<bool> maybeAskNotify(BuildContext context, GameState game) async {
  if (!await Prompts.shouldAskNotify() || !context.mounted) return false;
  await Prompts.markNotifyAsked();
  if (!context.mounted) return false;
  final yes = await showNotifyAsk(context, reward: !game.notifyThanked);
  if (yes != true || !context.mounted) return true;
  await NotifyService.instance.setOn(true);
  if (await Prompts.notifyState() == 'ask') {
    await NotifyService.instance.requestPermission();
  } else if (await Prompts.notifyState() == 'blocked') {
    // 시스템 창을 더는 띄울 수 없다: 앱 알림 설정으로 (돌아오면 [checkNotifyThanks])
    if (context.mounted) TopToast.show(context, tr('notifyAsk.settings'));
    await Prompts.openNotifySettings();
    return true;
  }
  await checkNotifyThanks(game);
  return true;
}

/// 안내를 본 뒤 알림이 켜졌으면 고마움 선물 (계정당 한 번). 앱으로 돌아올 때도 부른다.
Future<bool> checkNotifyThanks(GameState game) async {
  if (game.notifyThanked || !await Prompts.notifyAskedEver()) return false;
  if (!await Prompts.notifyEnabled()) return false;
  return game.grantNotifyThanks(Prompts.notifyGems);
}

Future<bool?> showNotifyAsk(BuildContext context, {required bool reward}) =>
    popDialog<bool>(
      context: context,
      barrierColor: const Color(0xAA1E1A14),
      builder: (ctx) => RichDialog(
        band: RichBand.art(
          ArtImage(
            Art.hero('notify_hero') ?? Art.icon('alarm'),
            size: Art.hero('notify_hero') != null ? 150 : 96,
          ),
          const [Color(0xFFE3F6DA), Color(0xFFFFF3C9)],
        ),
        tag: reward ? tr('notifyAsk.reward', {'n': Prompts.notifyGems}) : null,
        tagColor: const Color(0xFFD9A21E),
        title: tr('notifyAsk.title'),
        subtitle: tr('notifyAsk.lead'),
        body: [
          const SizedBox(height: 10),
          RichTiles([
            for (final (icon, k) in const [
              ('gift', 'notifyAsk.tGift'),
              ('energy', 'notifyAsk.tEnergy'),
              ('letter', 'notifyAsk.tMail'),
            ])
              RichTile(art: IconText.resolve(icon), label: tr(k)),
          ]),
          const SizedBox(height: 8),
          IconText(
            tr('notifyAsk.quiet', NotifyService.hoursArgs),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Color(0xFF8A7660)),
          ),
        ],
        cta: tr('notifyAsk.on'),
        onCta: () => Navigator.pop(ctx, true),
        onClose: () => Navigator.pop(ctx, false),
        later: tr('notifyAsk.later'),
      ),
    );
