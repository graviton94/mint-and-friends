// 내일 또 만나자 (D-396): 1 · 2일째에 내일 받을 선물과 곧 만날 친구를 미리 보여 준다.
import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/stage_band.dart';

const _ink = Color(0xFF4E3B29);
const _soft = Color(0xFF8A6A45);

String tomorrowGiftText(Reward r) => [
  if (r.energy > 0) '[[energy]]${r.energy}',
  if (r.gems > 0) '[[diamond]]${r.gems}',
].join('  ');

/// [from]: 'back'(나가려 할 때) · 'energy'(첫날 에너지를 다 썼을 때) · 'box'(정원 선물 상자).
/// 헤어지는 창이면 '내일 봐!'를 눌렀을 때 true.
Future<bool> showTomorrow(
  BuildContext context,
  GameState game,
  String from,
) async {
  final gift = game.tomorrowGift;
  if (gift == null) return false;
  Analytics.instance.log('tomorrow_view', {'from': from});
  final friend = game.nextFriendDue;
  final leaving = from != 'box';
  final bye = await popDialog<bool>(
    context: context,
    barrierColor: const Color(0xAA1E1A14),
    builder: (c) => RichDialog(
      band: StageBand(
        child: ArtImage(
          Art.friendPose(
                Friends.byId('bori'),
                'wave',
                outfit: game.outfitOf('bori'),
              ) ??
              Art.friend(Friends.byId('bori'), happy: true),
          size: 150,
        ),
      ),
      title: tr('tomorrow.title'),
      subtitle: tr('tomorrow.sub'),
      body: [
        const SizedBox(height: 10),
        SizedBox(
          height: PairCard.height(c),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: PairCard(
                  label: tr('tomorrow.gift'),
                  art: Art.icon('renew_gift_closed'),
                  text: tomorrowGiftText(gift),
                ),
              ),
              if (friend != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: PairCard(
                    label: tr('tomorrow.friend'),
                    art: Art.friend(friend, happy: true),
                    text: friendName(friend.id),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
      ],
      cta: leaving ? '' : tr('ex.ok'),
      onCta: leaving ? null : () => Navigator.pop(c, false),
      actions: !leaving
          ? null
          : [
              Row(
                children: [
                  for (final (i, k) in const ['stay', 'bye'].indexed) ...[
                    if (i > 0) const SizedBox(width: 10),
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: FilledButton(
                          style: framedButton(
                            FilledButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            i == 0 ? 'button_white' : 'button_green',
                          ),
                          onPressed: () => Navigator.pop(c, i == 1),
                          child: FitLine.oneLine(
                            tr('tomorrow.$k'),
                            style: TextStyle(
                              fontSize: 18,
                              color: i == 0 ? _ink : Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
      onClose: () => Navigator.pop(c, false),
    ),
  );
  return bye ?? false;
}

/// 나란히 놓는 두 칸: 이름 · 그림 · 받는 것 (내일 인사 · 친구 선물).
class PairCard extends StatelessWidget {
  const PairCard({
    super.key,
    required this.label,
    required this.art,
    required this.text,
  });
  final String label;
  final ArtRef art;
  final String text;

  static double height(BuildContext c) =>
      MediaQuery.textScalerOf(c).scale(31) + 128;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(8, 10, 8, 11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        FitLine.oneLine(
          label,
          style: const TextStyle(fontSize: 14, color: _soft),
        ),
        const SizedBox(height: 6),
        ArtImage(art, size: 72),
        const SizedBox(height: 6),
        FitLine.oneLine(
          text,
          style: const TextStyle(fontSize: 17, color: _ink),
        ),
      ],
    ),
  );
}
