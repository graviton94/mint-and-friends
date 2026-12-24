import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';

/// 쉬는 동안 모인 코인: 창은 하나만. 닫히면 코인이 위 코인 칸으로 날아간다.
/// 광고로 두 배를 받았으면 true.
Future<bool?> showOfflineWelcome(
  BuildContext context, {
  required OfflineReward reward,
  required bool adFree,
  required Future<void> Function(BuildContext) onAd,
  void Function(BuildContext)? onOpen,
}) => showDialog<bool>(
  context: context,
  barrierDismissible: false,
  builder: (ctx) {
    onOpen?.call(ctx);
    return GameDialog(
      banner: 'gold',
      title: IconText(
        tr('offline.hello.${Random().nextInt(3)}'),
        textAlign: TextAlign.center,
      ),
      content: PopupHero(
        art: GlowHalo(child: ArtImage(Art.icon('moon'), size: 84)),
        big: '[[coin]]${fmt(reward.coins)}',
        note: reward.full
            ? tr('offline.full', {'time': fmtDuration(reward.cap)})
            : tr('offline.timeOf', {
                'time': fmtDuration(reward.away),
                'max': fmtDuration(reward.cap),
              }),
      ),
      actions: [
        DialogAdButton(
          label: tr('reward.times', {'n': 2}),
          sub: '[[coin]]${fmt(reward.coins * 2)}',
          adFree: adFree,
          onTap: () => onAd(ctx),
        ),
        DialogPlainButton(
          label: '${tr('offline.take')}  [[coin]]${fmt(reward.coins)}',
          onTap: () => Navigator.pop(ctx, false),
        ),
      ],
    );
  },
);
