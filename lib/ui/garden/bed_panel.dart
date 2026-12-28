import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/beds.dart';
import '../../game/config.dart';
import '../../game/format.dart';
import '../../game/game_state.dart';
import '../../i18n/l10n.dart';
import '../theme.dart';
import '../widgets/fit_line.dart';
import '../widgets/frame_box.dart';
import '../widgets/icon_text.dart';
import '../widgets/why_tap.dart';
import 'bed_ring.dart';

/// 다 꾸민 정원의 화단 가꾸기 (D-414): 장식 판과 같은 자리 · 같은 높이.
class BedPanel extends StatelessWidget {
  const BedPanel({
    super.key,
    required this.game,
    required this.area,
    required this.onGrow,
  });
  final GameState game;
  final int area;
  final void Function(int slot) onGrow;

  @override
  Widget build(BuildContext context) {
    final steps = game.bedSteps(area);
    final decor = Garden.areaAt(area).decor;
    return Container(
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      decoration: FrameBox.decorationFor(
        'panel',
        BoxDecoration(
          color: const Color(0xF2FFF8E8),
          borderRadius: BorderRadius.circular(18),
        ),
        corner: 18,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 30,
            child: LayoutBuilder(
              builder: (context, c) => Row(
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: c.maxWidth * 0.55),
                    child: HintLabel(
                      hint: tr('hint.bed'),
                      child: FitLine.oneLine(
                        tr('bed.title'),
                        style: const TextStyle(
                          fontSize: 17,
                          color: Color(0xFF5A3A1E),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEFE4CB),
                        borderRadius: BorderRadius.circular(7),
                        border: Border.all(
                          color: const Color(0xFF8A6A44),
                          width: 1.5,
                        ),
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(5.5),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: FractionallySizedBox(
                            heightFactor: 1,
                            widthFactor: steps / FlowerBeds.perArea,
                            child: const ColoredBox(color: Color(0xFFF2B93A)),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '$steps/${FlowerBeds.perArea}',
                    style: const TextStyle(
                      fontSize: 15,
                      color: Color(0xFF5A3A1E),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (steps == 0)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: FitLine.oneLine(
                tr('bed.lead'),
                style: const TextStyle(fontSize: 14, color: Color(0xFF8A5A1E)),
              ),
            ),
          SizedBox(height: steps == 0 ? 6 : 10),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 0.82,
            children: [
              for (var i = 0; i < decor.length; i++)
                _BedCard(
                  game: game,
                  area: area,
                  slot: i,
                  onTap: () => onGrow(i),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _BedCard extends StatelessWidget {
  const _BedCard({
    required this.game,
    required this.area,
    required this.slot,
    required this.onTap,
  });
  final GameState game;
  final int area;
  final int slot;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final stage = game.bedOf(area, slot);
    final cost = game.bedCost(area, slot);
    final gold = cost == null;
    final can = cost != null && game.stars >= cost;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: gold ? const Color(0xFFFFF0BE) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: gold
                ? const Color(0xFFE0A93A)
                : can
                ? Palette.accent
                : const Color(0xFFE5DCC8),
            width: can || gold ? 2.5 : 1.5,
          ),
        ),
        child: Column(
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (_, c) {
                  final w = c.maxWidth * 0.92;
                  return BedRing(
                    stage: stage,
                    width: w,
                    left: (c.maxWidth - w) / 2,
                    top: c.maxHeight - w / 2,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: (c.maxHeight * 0.2 - w * 0.13).clamp(0, 40),
                        ),
                        child: ArtImage(
                          Art.decor(
                            Garden.areaAt(area).decor[slot],
                            style: game.styleOf(area, slot),
                          ),
                          size: c.maxHeight * 0.8,
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Container(
              height: 24,
              margin: const EdgeInsets.fromLTRB(5, 3, 5, 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: gold
                    ? const Color(0xFFF2B93A)
                    : can
                    ? const Color(0xFFFFD36B)
                    : const Color(0xFFF1EBDD),
                borderRadius: BorderRadius.circular(10),
              ),
              child: FittedBox(
                child: gold
                    ? const Icon(
                        Icons.check_rounded,
                        color: Colors.white,
                        size: 20,
                      )
                    : IconText(
                        '[[star]]${fmt(cost.toDouble())}',
                        style: TextStyle(
                          fontSize: 15,
                          color: can
                              ? const Color(0xFF6A3E08)
                              : const Color(0xFF8A7E6A),
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
