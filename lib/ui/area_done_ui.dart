import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'garden/garden_scene.dart';

import 'theme.dart';
import 'widgets/confetti.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';

/// 정원 완성 축하 (D-344): 방금 다 꾸민 정원에서 장식이 차례로 반짝이고 친구들이 깡충 뛴다.
/// 자랑하기는 작은 버튼. true 를 돌려주면 자랑하기를 눌렀다.
Future<bool> showAreaDone(
  BuildContext context,
  GameState game,
  int area,
) async {
  sfx(Sfx.area);
  haptic(Haptic.big);
  final def = Garden.areaAt(area);
  final share = await showDialog<bool>(
    context: context,
    builder: (ctx) => GameDialog(
      banner: 'gold',
      stackActions: true,
      title: IconText(
        tr('areaDone.title', {'name': areaName(def)}),
        textAlign: TextAlign.center,
      ),
      content: _Stage(game: game, area: area),
      actions: [
        FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              minimumSize: const Size(double.infinity, 56),
              backgroundColor: Palette.primary,
              foregroundColor: Colors.white,
            ),
            'button_green',
          ),
          onPressed: () => Navigator.pop(ctx, false),
          child: FitLine.oneLine(
            tr('areaDone.ok'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 19),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(ctx, true),
          child: IconText(
            game.shareRewardReady
                ? '[[share]] ${tr('share.button')}  [[energy]]+${Invite.shareEnergy}'
                : '[[share]] ${tr('share.button')}',
          ),
        ),
      ],
    ),
  );
  return share ?? false;
}

class _Stage extends StatelessWidget {
  const _Stage({required this.game, required this.area});
  final GameState game;
  final int area;

  @override
  Widget build(BuildContext context) {
    final event = EventGardens.isView(area);
    // 이벤트 정원 뒤에는 꾸미던 본 정원을 보여 준다 (D-354)
    final next = game.areaFull && (event || area == game.currentArea)
        ? Garden.areaAt(game.currentArea + 1)
        : event
        ? Garden.areaAt(game.currentArea)
        : null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          clipBehavior: Clip.none,
          children: [
            AspectRatio(
              aspectRatio: 1.32,
              child: DecoratedBox(
                position: DecorationPosition.foreground,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFEAD9B5), width: 2),
                ),
                child: IgnorePointer(
                  child: GardenScene(
                    game: game,
                    area: area,
                    radius: 16,
                    showEmptySlots: false,
                    party: true,
                    onSlotTap: (_) {},
                    onVisitorTap: () {},
                  ),
                ),
              ),
            ),
            for (final left in [true, false])
              Positioned(
                left: left ? -12 : null,
                right: left ? null : -12,
                bottom: -12,
                child: _Popper(flip: !left, delay: left ? 0 : 90),
              ),
            const Positioned(
              left: 0,
              right: 0,
              bottom: 10,
              child: Center(child: ConfettiBurst(width: 280, seed: 23)),
            ),
          ],
        ),
        if (next != null) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3D0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFF2B33D), width: 1.5),
            ),
            child: Row(
              children: [
                ArtImage(Art.icon('area_${next.id}'), size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      FitLine.oneLine(
                        tr('areaDone.next', {'name': areaName(next)}),
                        style: const TextStyle(fontSize: 15),
                      ),
                      const SizedBox(height: 2),
                      ProseText(
                        game.areaFull
                            ? tr('areaDone.path', {'n': game.pathStars})
                            : tr('evg.progress', {
                                'n': game.placed.length,
                                'max': Garden.slotsPerArea,
                              }),
                        style: const TextStyle(
                          fontSize: 13,
                          color: Color(0xFF7A5C3E),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

/// 양쪽 폭죽: 펑 하고 튀어나온다 (레벨업 창과 같은 그림).
class _Popper extends StatelessWidget {
  const _Popper({required this.flip, required this.delay});
  final bool flip;
  final int delay;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: Duration(milliseconds: 900 + delay),
    builder: (_, t, child) => Transform.scale(
      scale: Curves.elasticOut.transform(
        ((t * (900 + delay) - delay) / 900).clamp(0.0, 1.0),
      ),
      child: child,
    ),
    child: ArtImage(Art.icon('party'), size: 56, flipX: flip),
  );
}
