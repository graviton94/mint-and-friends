import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'icon_text.dart';
import 'prose_text.dart';

/// 한 줄 글 (D-139): 칸에 들어가면 한 줄, 조금 넘치면 [minScale] 까지만 줄이고,
/// 그보다 더 줄여야 하면 줄이지 않고 낱말 단위로 두 줄 이상으로 나눈다.
/// (FittedBox 로 무조건 줄이면 좁은 폰 · 긴 언어에서 글씨가 읽을 수 없을 만큼 작아졌다)
class FitLine extends StatelessWidget {
  const FitLine(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.minScale = 0.8,
    this.maxLines,
    this.iconScale,
  }) : single = false;

  /// 늘 한 줄 (높이가 정해진 작은 칸: 상품 칸 이름 등). 줄여서라도 한 줄에.
  const FitLine.oneLine(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.iconScale,
  }) : minScale = 0,
       maxLines = 1,
       single = true;
  final bool single;
  final String text;
  final TextStyle style;
  final TextAlign textAlign;
  final double minScale;

  /// 나눌 때 최대 줄 수 (null = 제한 없음).
  final int? maxLines;
  final double? iconScale;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      // 그리는 글꼴과 똑같이 잰다 (IconText 는 DefaultTextStyle 에 style 을 덧씌워 그린다)
      final st = DefaultTextStyle.of(context).style.merge(style);
      final tp = TextPainter(
        // 아이콘 토큰은 글자 둘 폭으로 잰다
        text: TextSpan(
          text: text.replaceAll(RegExp(r'\[\[[a-z_0-9:]+\]\]'), '■■'),
          style: st,
        ),
        textDirection: TextDirection.ltr,
        textScaler: MediaQuery.textScalerOf(context),
        maxLines: 1,
      )..layout();
      final w = tp.width;
      // 낱말 하나가 칸보다 길면 나눠도 낱말 가운데서 끊긴다 → 그때는 한 줄로 줄인다
      final longest =
          _unbreakable(text.replaceAll(RegExp(r'\[\[[a-z_0-9:]+\]\]'), '■■'))
              .map(
                (word) => (TextPainter(
                  text: TextSpan(text: word, style: st),
                  textDirection: TextDirection.ltr,
                  textScaler: MediaQuery.textScalerOf(context),
                )..layout()).width,
              )
              .fold(0.0, (a, b) => a > b ? a : b);
      // 짧은 일본어 이름(띄어쓰기 없는 말 덩어리 두세 개)은 나누면 한 글자만 넘어가기 쉬워 줄여서 한 줄로
      final plainJa = text.replaceAll('\u2060', '');
      final shortJa =
          plainJa.runes.any((r) => r >= 0x3040 && r <= 0x9FFF) &&
          !plainJa.contains('\n') &&
          // 줄여도 읽을 수 있을 때만 (9.5px 이상), 아니면 말 덩어리 사이에서 나눈다
          (c.maxWidth.isFinite &&
              (st.fontSize ?? 14) * min(1.0, c.maxWidth / max(1.0, w)) >= 10);
      // 낱말 하나가 칸보다 길면(긴 가타카나 낱말 등): 그 낱말이 들어가는 크기로 줄인 뒤 나눈다
      // (한 줄 전체를 줄이는 것보다 훨씬 크게 보인다)
      // 재는 글꼴과 그리는 글꼴이 조금 달라 5% 여유를 둔다
      // 일본어(말 덩어리를 묶은 글)는 글꼴 차이가 더 커서 15% 여유
      final room = c.maxWidth * (text.contains('\u2060') ? 0.85 : 0.95);
      if (!single &&
          !shortJa &&
          c.maxWidth.isFinite &&
          w * minScale > c.maxWidth &&
          longest > room &&
          maxLines != 1) {
        final k = room / longest;
        final small = style.copyWith(
          fontSize: (style.fontSize ?? st.fontSize ?? 14) * k,
        );
        return IconText(
          text,
          style: small,
          textAlign: textAlign,
          maxLines: maxLines,
          iconScale: iconScale ?? 1.25,
          prose: false,
        );
      }
      if (single ||
          !c.maxWidth.isFinite ||
          shortJa ||
          w * minScale <= c.maxWidth ||
          longest > room) {
        final align = switch (textAlign) {
          TextAlign.center => Alignment.center,
          TextAlign.right || TextAlign.end => Alignment.centerRight,
          _ => Alignment.centerLeft,
        };
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: align,
          child: IconText(
            text,
            maxLines: 1,
            style: style,
            iconScale: iconScale ?? 1.25,
          ),
        );
      }
      // 나눌 때도 글 줄바꿈 규칙대로 (고른 줄 · 외톨이 낱말 방지), 줄 수는 늘리지 않게
      return IconText(
        proseLayout(
          text,
          st,
          c.maxWidth,
          MediaQuery.textScalerOf(context),
          compact: true,
          margin: 0.9,
        ),
        style: style,
        textAlign: textAlign,
        maxLines: maxLines,
        iconScale: iconScale ?? 1.25,
        prose: false,
      );
    },
  );
}

/// 줄을 바꿀 수 없는 덩어리들: 띄어쓰기 사이 낱말. 일본어처럼 말 덩어리를 U+2060 으로 묶은 글은
/// 묶이지 않은 글자 사이에서도 바꿀 수 있다.
List<String> _unbreakable(String t) {
  final out = <String>[];
  for (final word in t.split(RegExp(r'\s+'))) {
    if (!word.contains('\u2060')) {
      out.add(word);
      continue;
    }
    final b = StringBuffer();
    final r = word.runes.toList();
    for (var i = 0; i < r.length; i++) {
      if (i > 0 && r[i] != 0x2060 && r[i - 1] != 0x2060 && b.isNotEmpty) {
        out.add(b.toString());
        b.clear();
      }
      if (r[i] != 0x2060) b.writeCharCode(r[i]);
    }
    if (b.isNotEmpty) out.add(b.toString());
  }
  return out;
}
