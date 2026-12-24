import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// 대사가 말하듯 한 글자씩 나온다 (이야기 영상과 같은 모양).
/// 글은 처음부터 제자리에 다 놓여 있고 아직 말하지 않은 글자만 가린다: 줄바꿈 · 칸 크기가 바뀌지 않는다.
class TypedText extends StatelessWidget {
  const TypedText({super.key, required this.text, required this.child});
  final String text;

  /// [text] 를 그리는 위젯.
  final Widget child;

  /// 글자 하나를 말하는 데 드는 길이. 줄이 바뀌면 한 숨 쉰다.
  static double _beat(int c) => switch (c) {
    0x2060 || 0xFEFF => 0,
    0x0A => 5,
    0x20 || 0xA0 => .6,
    0x2026 || 0x2E || 0x21 || 0x3F || 0x3002 || 0xFF01 || 0xFF1F => 1.6,
    _ => 1,
  };

  static double _beats(String s) =>
      s.codeUnits.fold(0.0, (sum, c) => sum + _beat(c));

  /// 말하는 시간: 짧은 말은 짧게, 아무리 길어도 1.7초.
  static Duration time(String s) =>
      Duration(milliseconds: (_beats(s) * 42).round().clamp(320, 1700));

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: time(text),
      builder: (_, v, child) => _Typed(shown: v, child: child),
      child: child,
    );
  }
}

class _Typed extends SingleChildRenderObjectWidget {
  const _Typed({required this.shown, super.child});
  final double shown;

  @override
  _RenderTyped createRenderObject(BuildContext context) => _RenderTyped(shown);

  @override
  void updateRenderObject(BuildContext context, _RenderTyped renderObject) =>
      renderObject.shown = shown;
}

class _RenderTyped extends RenderProxyBox {
  _RenderTyped(this._shown);
  double _shown;
  set shown(double v) {
    if (v == _shown) return;
    _shown = v;
    markNeedsPaint();
  }

  static RenderParagraph? _find(RenderObject o) {
    if (o is RenderParagraph) return o;
    RenderParagraph? found;
    o.visitChildren((c) => found ??= _find(c));
    return found;
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final p = _shown >= 1 || child == null ? null : _find(child!);
    if (p == null) return super.paint(context, offset);
    final s = p.text.toPlainText();
    var left = TypedText._beats(s) * _shown;
    var n = 0;
    while (n < s.length && left > 0) {
      left -= TypedText._beat(s.codeUnitAt(n));
      n++;
    }
    final at = p.localToGlobal(Offset.zero, ancestor: this);
    final path = Path();
    for (final b in p.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: n),
    )) {
      // 오른쪽으로는 넓히지 않는다: 다음 글자의 획이 미리 비치지 않게
      path.addRect(
        Rect.fromLTRB(b.left - 2, b.top - 3, b.right, b.bottom + 3).shift(at),
      );
    }
    context.pushClipPath(
      needsCompositing,
      offset,
      Offset.zero & size,
      path,
      super.paint,
    );
  }
}
