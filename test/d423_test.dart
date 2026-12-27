// 이벤트 안내 창의 보상 이름이 잘리지 않는다 (D-423): 8개 언어 × 12달 × 화면 둘.
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mint_and_friends/art/art.dart';
import 'package:mint_and_friends/game/event_pass.dart';
import 'package:mint_and_friends/i18n/l10n.dart';
import 'package:mint_and_friends/i18n/names.dart';
import 'package:mint_and_friends/game/event_garden.dart';
import 'package:mint_and_friends/ui/notice_ui.dart';
import 'package:mint_and_friends/ui/theme.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  String bare(String s) => s.replaceAll(RegExp('[\u2060\u00A0\u200B ]'), '');

  for (final lang in ['ko', 'en', 'ja', 'es', 'id', 'vi', 'de', 'tr']) {
    testWidgets('이벤트 안내의 보상 이름: $lang', (tester) async {
      await tester.runAsync(() async {
        for (final (family, file) in [
          ('Jua', 'assets/fonts/Jua.ttf'),
          ('MochiyPop', 'assets/fonts/MochiyPopOne-ja.ttf'),
          ('NunitoVi', 'assets/fonts/Nunito-Vietnamese.ttf'),
        ]) {
          await (FontLoader(family)..addFont(rootBundle.load(file))).load();
        }
        await L10n.instance.init();
        await L10n.instance.setLanguage(lang);
        await Art.init();
      });
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      final bad = <String>[];
      for (final size in const [Size(360, 800), Size(412, 915)]) {
        tester.view.physicalSize = size * 3;
        for (final def in EventPass.events) {
          late BuildContext ctx;
          await tester.pumpWidget(
            MaterialApp(
              key: UniqueKey(),
              theme: buildTheme(),
              home: Builder(
                builder: (c) {
                  ctx = c;
                  return const Scaffold();
                },
              ),
            ),
          );
          showEventNotice(ctx, def);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          final garden = EventGardens.of(def.id);
          for (final name in [
            tr('notice.rwCard'),
            tr('event.outfit.${def.id}'),
            if (garden != null && EventGardens.ready(garden))
              areaName(garden.area),
          ]) {
            final found = find.byWidgetPredicate(
              (w) => w is RichText && bare(w.text.toPlainText()) == bare(name),
            );
            expect(found, findsWidgets, reason: '$lang $name');
            final ro = tester.renderObject<RenderParagraph>(found.last);
            final px =
                ro.text.style!.fontSize! *
                // 화면 배율(3)은 빼고, 칸에 맞추려고 줄인 만큼만 본다
                ro
                    .getTransformTo(tester.renderObject(find.byType(Dialog)))
                    .storage[0];
            final at = '${size.width.toInt()} ${def.id} «${bare(name)}»';
            if (ro.didExceedMaxLines) bad.add('잘림 $at');
            // 한 글자만 다음 줄로 넘어가지 않는다
            final lines = ro
                .getBoxesForSelection(
                  TextSelection(
                    baseOffset: 0,
                    extentOffset: ro.text.toPlainText().length,
                  ),
                )
                .map((b) => b.top.round())
                .toSet()
                .length;
            if (lines > 3) bad.add('줄 $lines $at');
            if (px < 9.95) bad.add('작음 ${px.toStringAsFixed(1)} $at');
          }
        }
      }
      expect(tester.takeException(), isNull);
      expect(bad, isEmpty, reason: bad.join('\n'));
    });
  }
}
