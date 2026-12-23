import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/ui/theme.dart';
import 'package:mint_and_friends/ui/widgets/frame_box.dart';
import 'package:mint_and_friends/ui/widgets/icon_text.dart';

/// 버튼 글자 테두리 규칙 (D-326): 흰 글자용 초록 테두리는 연두 버튼의 밝은 글자에만.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<List<Shadow>> shadows(
    WidgetTester t, {
    ButtonStyle? style,
    TextStyle? text,
  }) async {
    await t.pumpWidget(
      MaterialApp(
        theme: buildTheme(),
        home: Center(
          child: FilledButton(
            style: style,
            onPressed: () {},
            child: IconText('강화', style: text),
          ),
        ),
      ),
    );
    await t.pumpAndSettle();
    return t
            .renderObject<RenderParagraph>(find.byType(RichText))
            .text
            .style!
            .shadows ??
        const [];
  }

  testWidgets('버튼 글자 테두리', (t) async {
    await t.runAsync(Art.init);
    expect(await shadows(t), isNotEmpty, reason: '연두 버튼 흰 글자');
    expect(
      await shadows(
        t,
        text: const TextStyle(fontSize: 14, color: Palette.text),
      ),
      isEmpty,
      reason: '연두 버튼 안의 어두운 글자',
    );
    for (final fg in [Colors.white, Palette.text]) {
      expect(
        await shadows(
          t,
          style: plainButton(
            FilledButton.styleFrom(
              backgroundColor: const Color(0xFFE07A5F),
              foregroundColor: fg,
            ),
          ),
        ),
        isEmpty,
        reason: '색을 직접 정한 버튼',
      );
    }
    expect(
      await shadows(
        t,
        style: framedButton(
          FilledButton.styleFrom(foregroundColor: Palette.text),
          'button_green',
        ),
      ),
      isEmpty,
      reason: '어두운 글자를 정한 연두 버튼',
    );
  });
}
