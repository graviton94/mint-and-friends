import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';

/// 새싹 스크롤 손잡이 (scroll_thumb): 내용이 넘칠 때만 오른쪽에 보이고, 끌어서 움직일 수도 있다.
/// [builder] 는 받은 컨트롤러를 스크롤 뷰에 붙여 돌려준다.
class SproutScrollbar extends StatefulWidget {
  const SproutScrollbar({
    super.key,
    required this.builder,
    this.width = 16,
    this.inset = 2,
  });
  final Widget Function(ScrollController controller) builder;
  final double width;
  final double inset;

  @override
  State<SproutScrollbar> createState() => _SproutScrollbarState();
}

class _SproutScrollbarState extends State<SproutScrollbar> {
  final _c = ScrollController();

  /// 내용 길이 · 창 높이가 바뀌었다.
  final _size = ValueNotifier<int>(0);

  @override
  void initState() {
    super.initState();
    _bump();
  }

  void _bump() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) _size.value++;
  });

  @override
  void dispose() {
    _c.dispose();
    _size.dispose();
    super.dispose();
  }

  // 스크롤하는 동안 손잡이만 움직인다 (D-403: 전에는 매 프레임 스크롤 창을 통째로 다시 만들고 쟀다)
  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (_) {
          _bump();
          return false;
        },
        child: Stack(
          fit: StackFit.passthrough,
          children: [
            widget.builder(_c),
            Positioned(
              right: 0,
              top: 0,
              bottom: 0,
              width: widget.width + 8,
              child: RepaintBoundary(
                child: ListenableBuilder(
                  listenable: Listenable.merge([_c, _size]),
                  builder: (_, _) => Stack(children: [?_bar()]),
                ),
              ),
            ),
          ],
        ),
      );

  Widget? _thumb;
  double _thumbH = 0;

  Widget? _bar() {
    if (!_c.hasClients || !_c.position.hasContentDimensions) return null;
    final p = _c.position;
    final max = p.maxScrollExtent;
    if (max <= 0) return null;
    final track = p.viewportDimension - widget.inset * 2;
    final thumb = (track * p.viewportDimension / (max + p.viewportDimension))
        .clamp(widget.width * 3.2, track)
        .toDouble();
    if (_thumb == null || _thumbH != thumb) {
      _thumbH = thumb;
      _thumb = Align(
        alignment: Alignment.centerRight,
        child: _Thumb(width: widget.width, height: thumb),
      );
    }
    return Positioned(
      right: 0,
      top: widget.inset + (track - thumb) * (p.pixels / max).clamp(0.0, 1.0),
      width: widget.width + 8,
      height: thumb,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onVerticalDragUpdate: (d) {
          final per = max / (track - thumb).clamp(1.0, double.infinity);
          _c.jumpTo((p.pixels + d.delta.dy * per).clamp(0.0, max));
        },
        child: _thumb,
      ),
    );
  }
}

/// 잎은 그대로, 줄기만 늘린다: 원본 크기로 9조각 늘이기를 한 뒤 줄여서 그린다.
class _Thumb extends StatelessWidget {
  const _Thumb({required this.width, required this.height});
  final double width, height;
  static const _w = 179.0, _h = 509.0;

  @override
  Widget build(BuildContext context) {
    final ref = Art.frame('scroll_thumb');
    if (!ref.available) {
      return Container(
        width: width * 0.6,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0xFF9BD46A),
          borderRadius: BorderRadius.circular(width),
        ),
      );
    }
    final k = _w / width;
    return SizedBox(
      width: width,
      height: height,
      child: FittedBox(
        fit: BoxFit.fill,
        child: Image.asset(
          ref.path,
          width: _w,
          height: (height * k).clamp(_h, double.infinity),
          centerSlice: const Rect.fromLTRB(40, 175, 130, 450),
          filterQuality: FilterQuality.medium,
        ),
      ),
    );
  }
}
