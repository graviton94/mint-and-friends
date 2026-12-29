import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// 높이가 모두 같은 긴 목록 (D-453): 구르는 창 안에서 보이는 줄과 그 둘레만 만들고 나머지는 빈 높이로 둔다.
/// 친구가 많을 때 줄 하나만 바뀌어도 모든 줄의 정원 그림을 다시 만들던 것을 막는다.
class LazyRows extends StatefulWidget {
  const LazyRows({
    super.key,
    required this.count,
    required this.extent,
    required this.builder,
  });
  final int count;

  /// 한 줄의 높이 (아래 틈까지).
  final double extent;
  final IndexedWidgetBuilder builder;

  /// 화면 밖으로 더 만들어 두는 줄 수 (위 · 아래 저마다).
  static const spare = 2;

  @override
  State<LazyRows> createState() => _LazyRowsState();
}

class _LazyRowsState extends State<LazyRows> {
  ScrollPosition? _pos;
  int _from = 0;
  int? _to;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final p = Scrollable.maybeOf(context)?.position;
    if (p != _pos) {
      _pos?.removeListener(_look);
      _pos = p?..addListener(_look);
    }
    // 아직 자리를 모르는 첫 프레임에는 한 화면만큼
    _to ??=
        (MediaQuery.sizeOf(context).height / widget.extent).ceil() +
        LazyRows.spare;
  }

  @override
  void dispose() {
    _pos?.removeListener(_look);
    super.dispose();
  }

  void _look() {
    final p = _pos, box = context.findRenderObject();
    if (!mounted || p == null || !p.hasPixels || !p.hasViewportDimension) {
      return;
    }
    if (box is! RenderBox || !box.hasSize) return;
    final view = RenderAbstractViewport.maybeOf(box);
    if (view == null) return;
    final top = p.pixels - view.getOffsetToReveal(box, 0).offset;
    final from = (top / widget.extent).floor() - LazyRows.spare;
    final to =
        ((top + p.viewportDimension) / widget.extent).ceil() + LazyRows.spare;
    if (from == _from && to == _to) return;
    setState(() {
      _from = from;
      _to = to;
    });
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.count;
    // 구르는 창 밖에서는 모두 만든다
    final all = _pos == null;
    final from = all ? 0 : _from.clamp(0, n),
        to = all ? n : _to!.clamp(from, n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: from * widget.extent),
        for (var i = from; i < to; i++) widget.builder(context, i),
        SizedBox(height: (n - to) * widget.extent),
      ],
    );
  }
}
