// 여행 수첩 (D-395): 여행지마다 다녀온 친구 얼굴이 남고, 3 · 6 · 10명이면 다이아.
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/game_state.dart';
import '../game/trips.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'sheets.dart';
import 'trip_ui.dart';
import 'widgets/round_frame.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/reward_popup.dart';

const _ink = Color(0xFF4E3B29);
const _soft = Color(0xFF8A6A45);
const _edge = Color(0xFFE2D3B5);
const _gold = Color(0xFFE9B23C);

/// 여행 창 안의 수첩 버튼.
class TripBookButton extends StatelessWidget {
  const TripBookButton({super.key, required this.game});
  final GameState game;
  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () {
      sfx(Sfx.open);
      showTripBook(context, game);
    },
    child: Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.fromLTRB(12, 9, 10, 9),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D0),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _gold, width: 2),
      ),
      child: Row(
        children: [
          ArtImage(Art.icon(tripBookIcon), size: 40),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine.oneLine(
                  tr('trip.book'),
                  style: const TextStyle(fontSize: 17, color: _ink),
                ),
                const SizedBox(height: 2),
                FitLine.oneLine(
                  tr('trip.bookSub'),
                  style: const TextStyle(fontSize: 14, color: _soft),
                ),
              ],
            ),
          ),
          if (game.tripBookDot)
            Container(
              width: 12,
              height: 12,
              margin: const EdgeInsets.only(left: 8),
              decoration: const BoxDecoration(
                color: Color(0xFFE5483B),
                shape: BoxShape.circle,
              ),
            ),
          const SizedBox(width: 8),
          ArtImage(Art.icon('chevron'), size: 20),
        ],
      ),
    ),
  );
}

Future<void> showTripBook(BuildContext context, GameState game) {
  // 열 때 받을 것이 있는 곳부터 (받는 동안 줄이 옮겨 다니지 않게 순서는 그대로 둔다)
  final dests = [
    ...game.tripDests.where((a) => game.tripBookReady(a.id)),
    ...game.tripDests.where((a) => !game.tripBookReady(a.id)),
  ];
  return showGameSheet(
    context,
    game,
    () => SheetFrame(
      title: tr('trip.book'),
      icon: tripBookIcon,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              tr('trip.bookNote'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: _soft),
            ),
          ),
          for (final a in dests) _Page(game: game, area: a),
        ],
      ),
    ),
  );
}

class _Page extends StatelessWidget {
  const _Page({required this.game, required this.area});
  final GameState game;
  final AreaDef area;

  static const _faces = 6;

  void _claim(BuildContext context) {
    final n = game.claimTripBook(area.id);
    if (n <= 0) return;
    sfx(Sfx.coin);
    RewardPopup.show(context, Reward(gems: n), title: tr('trip.book'));
  }

  @override
  Widget build(BuildContext context) {
    final been = game.tripBeen(area.id);
    final next = game.tripBookNext(area.id);
    final ready = game.tripBookReady(area.id);
    final went = [
      for (final f in Friends.all)
        if (been.contains(f.id)) f,
    ];
    final not = [
      for (final f in Friends.all)
        if (game.friends.contains(f.id) && !been.contains(f.id)) f,
    ];
    // 여섯 자리: 다녀온 친구 먼저. 넘치면 마지막 자리는 '+몇'
    final over = went.length > _faces ? went.length - (_faces - 1) : 0;
    final show = [
      ...went.take(over > 0 ? _faces - 1 : _faces),
      ...not,
    ].take(over > 0 ? _faces - 1 : _faces);
    final goal = next?.$1 ?? Trips.bookMarks.last.$1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RoundFrame(
        radius: 16,
        width: 2,
        line: ready ? _gold : _edge,
        color: Colors.white,
        child: Column(
          children: [
            SizedBox(
              height: 40,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (Art.areaBackground(area).available)
                    Image.asset(
                      Art.areaBackground(area).path,
                      fit: BoxFit.cover,
                      alignment: const Alignment(0, -.2),
                    )
                  else
                    ColoredBox(color: Color(area.ground)),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Container(
                      margin: const EdgeInsetsDirectional.only(start: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFBF0),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        areaName(area),
                        style: const TextStyle(fontSize: 15, color: _ink),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
              child: Column(
                children: [
                  Row(
                    children: [
                      for (final f in show)
                        Expanded(
                          child: Center(
                            child: _Face(f, on: been.contains(f.id)),
                          ),
                        ),
                      if (over > 0)
                        Expanded(
                          child: Center(
                            child: Text(
                              '+$over',
                              style: const TextStyle(
                                fontSize: 17,
                                color: _soft,
                              ),
                            ),
                          ),
                        ),
                      // 친구가 적을 때도 얼굴 크기 · 간격이 같게
                      for (
                        var i = show.length + (over > 0 ? 1 : 0);
                        i < _faces;
                        i++
                      )
                        const Expanded(child: SizedBox(height: 44)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  Row(
                    children: [
                      Expanded(
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            minHeight: 9,
                            value: (been.length / goal).clamp(0.0, 1.0),
                            color: _gold,
                            backgroundColor: const Color(0xFFEFE5D0),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        tr('trip.bookN', {'n': been.length, 'm': goal}),
                        style: const TextStyle(fontSize: 14, color: _ink),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 92,
                        height: 36,
                        child: next == null
                            ? Center(
                                child: ArtImage(Art.icon('check'), size: 26),
                              )
                            : ready
                            ? FilledButton(
                                style: framedButton(
                                  FilledButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                    ),
                                  ),
                                  'button_green',
                                ),
                                onPressed: () => _claim(context),
                                child: FitLine.oneLine(
                                  tr('trip.bookTake', {'n': next.$2}),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            : Center(
                                child: IconText(
                                  '[[diamond]]${next.$2}',
                                  style: const TextStyle(
                                    fontSize: 16,
                                    color: _ink,
                                  ),
                                ),
                              ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Face extends StatelessWidget {
  const _Face(this.f, {required this.on});
  final FriendDef f;
  final bool on;
  @override
  Widget build(BuildContext context) => Container(
    width: 44,
    height: 44,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: on ? const Color(0xFFE3F2D8) : const Color(0xFFF4EEDF),
      shape: BoxShape.circle,
      border: Border.all(
        color: on ? const Color(0xFF5FA85B) : const Color(0xFFDCCDAF),
        width: 2,
      ),
    ),
    child: Opacity(
      opacity: on ? 1 : .22,
      child: ArtImage(Art.friend(f, happy: true), size: 34),
    ),
  );
}
