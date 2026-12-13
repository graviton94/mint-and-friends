// 이벤트 정원 (D-240): 그달 이벤트에만 꾸미는 정원. 별로 장식 8개를 놓고, 놓은 장식은 계속 남는다.
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import 'widgets/fit_line.dart';

/// 이벤트 정원 열기 (D-240): 따로 창을 띄우지 않고 메인 화면 정원 창을 그 정원으로 넘긴다.
void openEventGarden(BuildContext context, GameState game, String event) =>
    game.showEventGarden(event);

/// 도감 줄 · 이벤트 창에서 쓰는 정원 칸: 아이콘 · 이름 · 놓은 수.
class EventGardenTile extends StatelessWidget {
  const EventGardenTile({super.key, required this.game, required this.garden});
  final GameState game;
  final EventGardenDef garden;
  @override
  Widget build(BuildContext context) {
    final n = game.eventPlaced(garden.event).length;
    return GestureDetector(
      onTap: () => openEventGarden(context, game, garden.event),
      child: Container(
        width: 120,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            ArtImage(Art.icon('area_${garden.id}'), size: 40),
            const SizedBox(height: 4),
            FitLine.oneLine(
              tr('event.${garden.event}.garden'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13),
            ),
            Text(
              '$n/${garden.decor.length}',
              style: const TextStyle(fontSize: 12, color: Color(0xFF5E6B5E)),
            ),
          ],
        ),
      ),
    );
  }
}

/// 지금 갈 수 있는 이벤트 정원 (이달 이벤트 정원 + 한 번이라도 꾸민 지난 정원).
List<EventGardenDef> visibleEventGardens(GameState game) =>
    game.eventGardensVisible;
