import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../services/notify_service.dart';
import '../services/prompt_service.dart';
import 'widgets/frame_box.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';
import 'widgets/top_toast.dart';

/// 알림 켜기 안내 (D-171): 알림이 꺼진 사람에게, 좋은 순간에, 2주에 한 번 · 모두 4번까지.
Future<void> maybeAskNotify(BuildContext context, GameState game) async {
  if (!await Prompts.shouldAskNotify() || !context.mounted) return;
  await Prompts.markNotifyAsked();
  if (!context.mounted) return;
  final yes = await showNotifyAsk(context, reward: !game.notifyThanked);
  if (yes != true || !context.mounted) return;
  await NotifyService.instance.setOn(true);
  if (await Prompts.notifyState() == 'ask') {
    await NotifyService.instance.requestPermission();
  } else if (await Prompts.notifyState() == 'blocked') {
    // 시스템 창을 더는 띄울 수 없다: 앱 알림 설정으로 (돌아오면 [checkNotifyThanks])
    if (context.mounted) TopToast.show(context, tr('notifyAsk.settings'));
    await Prompts.openNotifySettings();
    return;
  }
  await checkNotifyThanks(game);
}

/// 안내를 본 뒤 알림이 켜졌으면 고마움 선물 (계정당 한 번). 앱으로 돌아올 때도 부른다.
Future<bool> checkNotifyThanks(GameState game) async {
  if (game.notifyThanked || !await Prompts.notifyAskedEver()) return false;
  if (!await Prompts.notifyEnabled()) return false;
  return game.grantNotifyThanks(Prompts.notifyGems);
}

Future<bool?> showNotifyAsk(BuildContext context, {required bool reward}) =>
    showDialog<bool>(
      context: context,
      builder: (ctx) => GameDialog(
        title: IconText(tr('notifyAsk.title'), textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ArtImage(
              Art.hero('notify_hero') ?? Art.icon('alarm'),
              size: Art.hero('notify_hero') != null ? 130 : 84,
            ),
            const SizedBox(height: 10),
            IconText(
              tr('notifyAsk.lead'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
              decoration: BoxDecoration(
                color: const Color(0xFFF3FAEF),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final (i, k) in const [
                    'notifyAsk.gift',
                    'notifyAsk.energy',
                    'notifyAsk.mail',
                  ].indexed) ...[
                    if (i > 0) const SizedBox(height: 6),
                    IconText(tr(k), style: const TextStyle(fontSize: 15)),
                  ],
                ],
              ),
            ),
            if (reward) ...[
              const SizedBox(height: 10),
              IconText(
                tr('notifyAsk.reward', {'n': Prompts.notifyGems}),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, color: Color(0xFF7A5A12)),
              ),
            ],
            const SizedBox(height: 8),
            IconText(
              tr('notifyAsk.quiet', NotifyService.hoursArgs),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF8A7660)),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: FitLine.oneLine(
              tr('notifyAsk.on'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: FitLine.oneLine(
              tr('notifyAsk.later'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 17),
            ),
          ),
        ],
      ),
    );
