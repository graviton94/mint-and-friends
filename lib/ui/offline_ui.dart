import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/offer_parts.dart';

/// 돌아온 인사: 한 줄짜리 여럿 중 하나. 바로 앞에 한 말은 되풀이하지 않는다 (D-399).
const offlineHellos = 10;
int _lastHello = -1;
int nextHello([Random? r]) {
  var i = (r ?? Random()).nextInt(offlineHellos - (_lastHello < 0 ? 0 : 1));
  if (_lastHello >= 0 && i >= _lastHello) i++;
  return _lastHello = i;
}

/// 쉬는 동안 모인 코인: 창은 하나만. 닫히면 코인이 위 코인 칸으로 날아간다.
/// 광고로 두 배를 받았으면 true.
Future<bool?> showOfflineWelcome(
  BuildContext context, {
  required OfflineReward reward,
  required bool adFree,

  /// 설치한 날에는 두 배 광고를 권하지 않는다 (D-389).
  bool offerAd = true,
  required Future<void> Function(BuildContext) onAd,
  void Function(BuildContext)? onOpen,
}) {
  // 창이 다시 그려져도 인사가 바뀌지 않게 먼저 고른다
  final hello = tr('offline.hello.${nextHello()}');
  return showDialog<bool>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) {
      onOpen?.call(ctx);
      return GameDialog(
        bg: 'starry_hill',
        banner: 'gold',
        title: IconText(hello, textAlign: TextAlign.center),
        stage: ArtImage(
          Art.friendPose(Friends.byId(Friends.starter), 'sleep') ??
              Art.friend(Friends.byId(Friends.starter)),
          size: 116,
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MeterCard(
              art: Art.icon('moon'),
              label: tr('offline.gather'),
              value: '${fmtDuration(reward.away)} / ${fmtDuration(reward.cap)}',
              n: reward.away.inMinutes,
              max: reward.cap.inMinutes,
            ),
            if (reward.full) ...[
              const SizedBox(height: 6),
              OfferNote(tr('offline.fullTip')),
            ],
            const SizedBox(height: 10),
            if (offerAd)
              OfferPair(
                plain: OfferChoice(
                  title: tr('offer.plain'),
                  items: [(Art.icon('coins_m'), fmt(reward.coins))],
                  button: tr('offline.take'),
                  onTap: () => Navigator.pop(ctx, false),
                ),
                big: OfferChoice(
                  title: tr('offer.times', {'n': 2}),
                  items: [(Art.icon('coins_l'), fmt(reward.coins * 2))],
                  button: tr('offer.watch'),
                  best: true,
                  ad: !adFree,
                  onTap: () => onAd(ctx),
                ),
              )
            else
              RewardTiles([
                RewardTile(
                  art: ArtImage(Art.icon('coins_l'), size: 64),
                  value: fmt(reward.coins),
                ),
              ]),
          ],
        ),
        actions: [
          if (!offerAd)
            SizedBox(
              height: 54,
              child: FilledButton(
                style: framedButton(FilledButton.styleFrom(), 'button_green'),
                onPressed: () => Navigator.pop(ctx, false),
                child: IconText(
                  tr('offline.take'),
                  style: const TextStyle(fontSize: 19),
                ),
              ),
            ),
        ],
      );
    },
  );
}
