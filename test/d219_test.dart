import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/board/board_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-219: 하나를 누르고 같은 그림을 누르면 합쳐진다 (끌기를 못 하는 사람용).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('눌러서 합치기: 같은 그림만, 다른 그림은 고르기만 바뀐다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await L10n.instance.init();
      await Art.init();
    });
    final g = GameState(random: Random(1));
    g.board.fillRange(0, g.board.length, null);
    final open = GameConfig.startCells.toList()..sort();
    g.board[open[0]] = Item(9001, Chain.flower, 2);
    g.board[open[1]] = Item(9002, Chain.flower, 2);
    g.board[open[2]] = Item(9003, Chain.flower, 3);
    int? sel;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 360,
            child: StatefulBuilder(
              builder: (_, set) => ListenableBuilder(
                listenable: g,
                builder: (_, _) => BoardView(
                  game: g,
                  selected: sel,
                  onSelect: (c) => set(() => sel = c),
                  onLockedTap: (_) {},
                  onBubbleTap: (_) {},
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    Finder tile(int id) =>
        find.byWidgetPredicate((w) => w is ItemTile && w.item.id == id);

    // 다른 단계를 누르면 합쳐지지 않고 고른 칸만 바뀐다
    await tester.tap(warnIfMissed: false, tile(9001));
    await tester.pump(const Duration(milliseconds: 300));
    expect(sel, open[0]);
    await tester.tap(warnIfMissed: false, tile(9003));
    await tester.pump(const Duration(milliseconds: 300));
    expect(sel, open[2]);
    expect(g.board[open[0]]?.level, 2);

    // 같은 그림: 합쳐진다
    await tester.tap(warnIfMissed: false, tile(9001));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(warnIfMissed: false, tile(9002));
    await tester.pump(const Duration(milliseconds: 600));
    expect(g.board[open[0]], isNull);
    expect(g.board[open[1]]?.level, 3);
    expect(sel, isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
