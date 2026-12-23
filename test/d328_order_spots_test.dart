import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/game/config.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/garden/garden_scene.dart';

/// D-328: 정원을 막 열었거나 넘겼을 때 부탁 말풍선이 서로 가리지 않는다 (친구가 처음부터 제자리에).
void main() {
  for (final seed in [1, 2, 3, 4, 5]) {
    testWidgets('정원을 넘기자마자 부탁 말풍선 셋이 떨어져 있다 ($seed)', (t) async {
      final g = GameState(random: Random(seed));
      g.tutorial = 99;
      g.level = 12;
      g.currentArea = 1;
      g.friends.addAll(['bori', 'dubu', 'kwak']);
      g.orders = [
        Order(1, 'bori', Chain.flower, 5, 1),
        Order(2, 'dubu', Chain.snack, 4, 1),
        Order(3, 'kwak', Chain.tea, 3, 1),
      ];
      Widget scene(int area) => MaterialApp(
        home: Center(
          child: SizedBox(
            width: 340,
            height: 220,
            child: GardenScene(
              game: g,
              area: area,
              onSlotTap: (_) {},
              onVisitorTap: () {},
              onOrderTap: (_) {},
            ),
          ),
        ),
      );
      void apart() {
        final x = [
          for (var i = 0; i < 3; i++)
            t.getCenter(find.byKey(ValueKey('order-$i'))).dx,
        ];
        expect(x[1] - x[0], greaterThan(80), reason: '$x');
        expect(x[2] - x[1], greaterThan(80), reason: '$x');
      }

      await t.pumpWidget(scene(1));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 50));
      apart();
      await t.pumpWidget(scene(0));
      await t.pump(const Duration(milliseconds: 50));
      await t.pump(const Duration(milliseconds: 50));
      apart();
      await t.pumpWidget(const SizedBox());
      g.dispose();
    });
  }
}
