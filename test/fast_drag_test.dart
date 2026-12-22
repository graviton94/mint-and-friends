import 'dart:math';

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/ui/board/board_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// D-323: 어디를 잡고 얼마나 빨리 끌어도 손가락이 처음 닿은 칸의 아이템을 집는다.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('빠르게 끌어도 처음 닿은 칸을 집어 합쳐진다', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.runAsync(() async {
      await L10n.instance.init();
      await Art.init();
    });
    final g = GameState(random: Random(1));
    final open = GameConfig.startCells.toList()..sort();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 340,
            child: ListenableBuilder(
              listenable: g,
              builder: (_, _) => BoardView(
                game: g,
                selected: null,
                onSelect: (_) {},
                onLockedTap: (_) {},
                onBubbleTap: (_) {},
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));
    final cell = tester.getSize(find.byType(BoardView)).width / GameConfig.cols;
    final from = open[0], to = open[1];
    Offset at(int i) =>
        tester.getTopLeft(find.byType(BoardView)) +
        Offset(
          (i % GameConfig.cols + 0.5) * cell,
          (i ~/ GameConfig.cols + 0.5) * cell,
        );
    var ok = 0, all = 0;
    // 잡는 자리(가운데 · 오른쪽 · 왼쪽 끝)와 빠르기(한 신호에 6 ~ 60)
    for (final grab in [-0.35, 0.0, 0.35]) {
      for (final step in [6.0, 14.0, 24.0, 40.0, 60.0]) {
        g.board.fillRange(0, g.board.length, null);
        g.board[from] = Item(9001 + all * 2, Chain.flower, 2);
        g.board[to] = Item(9002 + all * 2, Chain.flower, 2);
        g.notifyListeners();
        await tester.pump(const Duration(milliseconds: 700));
        final a = at(from) + Offset(grab * cell, 0), b = at(to);
        final f = await tester.startGesture(a, kind: PointerDeviceKind.touch);
        final n = max(1, ((b - a).distance / step).ceil());
        for (var i = 1; i <= n; i++) {
          await f.moveTo(Offset.lerp(a, b, i / n)!);
          await tester.pump(const Duration(milliseconds: 8));
        }
        await f.up();
        await tester.pump(const Duration(milliseconds: 300));
        all++;
        if (g.board[to]?.level == 3) ok++;
      }
    }
    expect(ok, all, reason: '$all 번 중 $ok 번만 합쳐졌다');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 5));
  });
}
