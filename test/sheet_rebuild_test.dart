import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/game_state.dart';
import 'package:mint_and_friends/ui/sheets.dart';

/// 창은 0.1초 틱마다 다시 그리지 않는다 (스크롤 끊김, D-157). 틱은 1초에 한 번, 다른 알림은 바로.
void main() {
  testWidgets('틱은 1초에 한 번만 다시 그리고 구매 알림은 바로', (tester) async {
    final g = GameState();
    var builds = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SheetRebuilder(
          listen: g,
          build: () {
            builds++;
            return const SizedBox();
          },
        ),
      ),
    );
    g.tick(0.1); // 앱을 켠 뒤 첫 틱은 바로 알린다
    await tester.pump();
    builds = 1;
    for (var i = 0; i < 5; i++) {
      g.tick(0.1);
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(builds, 1, reason: '1초 안의 틱은 다시 그리지 않는다');
    g.notifyListeners(); // 구매 등
    await tester.pump();
    expect(builds, 2, reason: '틱이 아닌 알림은 바로');
  });
}
