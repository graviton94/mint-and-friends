import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mint_and_friends/game/meta.dart';
import 'package:mint_and_friends/ui/widgets/reward_popup.dart';
import 'package:mint_and_friends/ui/widgets/top_toast.dart';

/// 앱 맨 위 내비게이터 context 로 띄워도 보상 창 · 알림이 보여야 한다 (D-142).
/// (방치 보상 · 결제 보상은 이 context 로 띄운다)
void main() {
  testWidgets('내비게이터 context 로 보상 창 · 알림이 뜬다', (tester) async {
    final key = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: const Scaffold(body: SizedBox()),
      ),
    );
    RewardPopup.show(
      key.currentContext!,
      const Reward(coins: 1234),
      title: 'popup-title',
    );
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('popup-title'), findsOneWidget);
    TopToast.show(key.currentContext!, 'toast-text');
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('toast-text', findRichText: true), findsWidgets);
    await tester.pump(const Duration(seconds: 6));
  });
}
