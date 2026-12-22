import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:mint_and_friends/ui/widgets/why_tap.dart';

/// D-322: 꺼진 버튼은 눌렀을 때 이유를 알려 주고, 켜진 버튼은 하던 일을 한다.
void main() {
  Widget app(Widget w) => MaterialApp(
    home: Scaffold(body: Center(child: w)),
  );

  testWidgets('꺼진 버튼을 누르면 이유가 뜨고, 거듭 눌러도 하나만', (t) async {
    await t.pumpWidget(
      app(const CostButton(label: 'buy', onPressed: null, why: 'reason')),
    );
    await t.tap(find.byType(CostButton));
    await t.pump(const Duration(milliseconds: 300));
    await t.tap(find.byType(CostButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('reason', findRichText: true), findsOneWidget);
    await t.pump(const Duration(seconds: 3));
    expect(find.textContaining('reason', findRichText: true), findsNothing);
  });

  testWidgets('켜진 버튼은 이유 없이 눌린다', (t) async {
    var n = 0;
    await t.pumpWidget(
      app(CostButton(label: 'buy', onPressed: () => n++, why: 'reason')),
    );
    await t.tap(find.byType(CostButton));
    await t.pump(const Duration(milliseconds: 300));
    expect(n, 1);
    expect(find.textContaining('reason', findRichText: true), findsNothing);
  });

  testWidgets('닫기 버튼은 누르는 자리가 44 이상', (t) async {
    var n = 0;
    await t.pumpWidget(app(CloseX(onTap: () => n++)));
    expect(
      t.getSize(find.byType(CloseX)).shortestSide,
      greaterThanOrEqualTo(44),
    );
    await t.tapAt(t.getTopLeft(find.byType(CloseX)) + const Offset(2, 2));
    expect(n, 1);
  });
}
