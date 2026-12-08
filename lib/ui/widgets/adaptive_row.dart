import 'package:material_ui/material_ui.dart';

/// 그림 · 글 · 버튼 한 줄. 칸이 좁으면(320 폰) 버튼을 아래 줄 오른쪽으로 내린다
/// (D-200: 버튼 폭 때문에 글 칸이 좁아져 이름이 한 낱말씩 세로로 쌓였다).
///
/// [fitText] 를 주면 폭만이 아니라 그 글이 버튼 옆 칸에 [fitLines] 줄 안에
/// 들어가는지도 본다 (긴 언어에서만 두 줄 배치가 되고, 짧은 이름은 한 줄 그대로).
class AdaptiveRow extends StatelessWidget {
  const AdaptiveRow({
    super.key,
    this.leading,
    required this.body,
    required this.trailing,
    this.breakAt = 290,
    this.gap = 10,
    this.fitText,
    this.fitStyle,
    this.fitLines = 2,
    this.leadingWidth = 46,
    this.trailingWidth = 108,
  });
  final Widget? leading;
  final Widget body;
  final Widget trailing;

  /// 이 폭보다 좁으면 두 줄로.
  final double breakAt;
  final double gap;

  /// 버튼 옆에 들어가야 하는 가장 긴 글 (아이콘 토큰은 글자 둘 폭으로 잰다).
  final String? fitText;
  final TextStyle? fitStyle;
  final int fitLines;
  final double leadingWidth;
  final double trailingWidth;

  bool _fits(BuildContext context, double width) {
    final text = fitText;
    if (text == null) return true;
    final st = DefaultTextStyle.of(context).style.merge(fitStyle);
    final tp = TextPainter(
      text: TextSpan(
        text: text.replaceAll(RegExp(r'\[\[[a-z_0-9:]+\]\]'), '■■'),
        style: st,
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: fitLines,
    )..layout(maxWidth: width * 0.92);
    return !tp.didExceedMaxLines;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final head = [
        if (leading != null) ...[leading!, SizedBox(width: gap)],
        Expanded(child: body),
      ];
      final bodyW =
          c.maxWidth -
          (leading != null ? leadingWidth + gap : 0) -
          8 -
          trailingWidth;
      if (c.maxWidth < breakAt || !_fits(context, bodyW)) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(children: head),
            const SizedBox(height: 6),
            Align(alignment: Alignment.centerRight, child: trailing),
          ],
        );
      }
      return Row(children: [...head, const SizedBox(width: 8), trailing]);
    },
  );
}
