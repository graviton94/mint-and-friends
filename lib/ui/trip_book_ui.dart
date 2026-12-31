// 여행 수첩 (D-395): 여행지마다 다녀온 친구 얼굴이 남고, 3 · 6 · 10명이면 다이아.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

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
import 'widgets/prose_text.dart';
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

  void _claim(BuildContext context) {
    final n = game.claimTripBook(area.id);
    if (n <= 0) return;
    sfx(Sfx.coin);
    RewardPopup.show(context, Reward(gems: n), title: tr('trip.book'));
  }

  @override
  Widget build(BuildContext context) {
    final been = game.tripBeen(area.id);
    final ready = game.tripBookReady(area.id);
    // 마지막에 다녀온 친구 셋만 크게 (D-451): 배경이 보이게
    final last = game.tripLatest(area.id).take(3);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: RoundFrame(
        radius: 16,
        width: 2,
        line: ready ? _gold : _edge,
        color: Colors.white,
        child: Column(
          children: [
            GestureDetector(
              onTap: () {
                sfx(Sfx.tap);
                showTripPage(context, game, area);
              },
              child: SizedBox(
                height: 132,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    if (Art.areaBackground(area).available)
                      Image.asset(
                        Art.areaBackground(area).path,
                        fit: BoxFit.cover,
                        alignment: const Alignment(0, .1),
                      )
                    else
                      ColoredBox(color: Color(area.ground)),
                    for (final (i, f) in last.indexed)
                      Align(
                        alignment: Alignment(
                          const [0.0, -.62, .62][i],
                          const [1.0, .72, .72][i],
                        ),
                        child: ArtImage(
                          Art.friend(Friends.byId(f), happy: true),
                          size: i == 0 ? 88 : 76,
                        ),
                      ),
                    Align(
                      alignment: AlignmentDirectional.topStart,
                      child: Container(
                        margin: const EdgeInsets.all(8),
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
                    Align(
                      alignment: AlignmentDirectional.topEnd,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: ArtImage(Art.icon('chevron'), size: 26),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 9),
              child: Column(
                children: [
                  // 몇 명이면 무엇을 받는지 세 칸을 늘 보여 준다 (D-449)
                  Row(
                    children: [
                      for (final (i, m) in Trips.bookMarks.indexed) ...[
                        if (i > 0) const SizedBox(width: 6),
                        Expanded(
                          child: _Mark(
                            been: been.length,
                            mark: m,
                            taken: game.tripBookTaken.contains(
                              '${area.id}|${m.$1}',
                            ),
                            onTake: ready && game.tripBookNext(area.id) == m
                                ? () => _claim(context)
                                : null,
                          ),
                        ),
                      ],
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

/// 수첩 보상 한 칸: 'n명' 과 다이아. 받을 수 있으면 초록 버튼, 받았으면 체크.
class _Mark extends StatelessWidget {
  const _Mark({
    required this.been,
    required this.mark,
    required this.taken,
    this.onTake,
  });
  final int been;
  final (int, int) mark;
  final bool taken;
  final VoidCallback? onTake;

  @override
  Widget build(BuildContext context) {
    if (onTake != null) {
      return SizedBox(
        height: 46,
        child: FilledButton(
          style: framedButton(
            FilledButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 6),
            ),
            'button_green',
          ),
          onPressed: onTake,
          child: FitLine.oneLine(
            tr('trip.bookTake', {'n': mark.$2}),
            style: const TextStyle(fontSize: 15, color: Colors.white),
          ),
        ),
      );
    }
    return Container(
      height: 46,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: taken ? const Color(0xFFE3F2D8) : const Color(0xFFF7F0E0),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          // 다녀온 만큼 왼쪽부터 차오른다
          if (!taken)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: (been / mark.$1).clamp(0.0, 1.0),
                heightFactor: 1,
                child: const ColoredBox(color: Color(0xFFFFE3A0)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FitLine.oneLine(
                  tr('trip.bookN', {'n': min(been, mark.$1), 'm': mark.$1}),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: _soft),
                ),
                IconText(
                  taken ? '[[check]]' : '[[diamond]]${mark.$2}',
                  style: const TextStyle(fontSize: 15, color: _ink),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// 한 여행지: 큰 그림 속 친구 한 명과 그 친구의 이야기. 아래 줄에서 친구를 바꾼다.
Future<void> showTripPage(BuildContext context, GameState game, AreaDef area) {
  final been = game.tripBeen(area.id);
  final fs = [
    for (final f in Friends.all)
      if (been.contains(f.id)) f,
    for (final f in Friends.all)
      if (game.friends.contains(f.id) && !been.contains(f.id)) f,
  ];
  var cur = Friends.byId(game.tripLatest(area.id).firstOrNull ?? fs.first.id);
  int tales(FriendDef f) => game.tripTale(f.id, area.id);
  // 고른 친구가 줄에서 보이게
  final strip = ScrollController(
    initialScrollOffset: max(0, fs.indexOf(cur) - 1) * 72.0,
  );
  return popDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) {
        final n = tales(cur);
        return GameDialog(
          bg: area.id,
          onClose: () => Navigator.pop(ctx),
          stage: Opacity(
            opacity: n > 0 ? 1 : .35,
            child: ArtImage(Art.friend(cur, happy: true), size: 132),
          ),
          title: Text(friendName(cur.id), textAlign: TextAlign.center),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < 2; i++)
                Container(
                  constraints: const BoxConstraints(minHeight: 66),
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: i < n
                        ? const Color(0xFFFFF3D0)
                        : const Color(0xFFF1EADB),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Center(
                    heightFactor: 1,
                    child: i < n
                        ? ProseText(
                            tr('trip.d.${cur.id}.${area.id}.$i'),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 16,
                              height: 1.35,
                              color: _ink,
                            ),
                          )
                        : IconText(
                            '[[lock]] ${tr(i == 0 ? 'trip.taleGo' : 'trip.taleMore')}',
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            style: const TextStyle(fontSize: 15, color: _soft),
                          ),
                  ),
                ),
              SizedBox(
                height: 76,
                child: ListView(
                  controller: strip,
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (final f in fs)
                      GestureDetector(
                        onTap: () {
                          sfx(Sfx.tap);
                          setState(() => cur = f);
                        },
                        child: Container(
                          width: 66,
                          margin: const EdgeInsets.only(right: 6),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: f.id == cur.id
                                ? const Color(0xFFFFE9B5)
                                : const Color(0xFFF7F0E0),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: f.id == cur.id
                                  ? _gold
                                  : Colors.transparent,
                              width: 2.5,
                            ),
                          ),
                          child: Opacity(
                            opacity: tales(f) > 0 ? 1 : .3,
                            child: ArtImage(
                              Art.friend(f, happy: true),
                              size: 58,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}
