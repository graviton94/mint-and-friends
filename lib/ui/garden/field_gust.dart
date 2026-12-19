import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../widgets/fit_line.dart';

/// 다음 정원으로 넘어갈 때 (D-276): 꽃잎 · 나뭇잎 · 나비가 화면을 왼쪽에서 오른쪽으로 쓸고 지나간다.
/// 가장 빽빽할 때 [onSwap] 으로 정원을 바꾸고, [title] 이 있으면 지나간 뒤 이름 카드를 잠깐 띄운다.
Future<void> playFieldGust(
  BuildContext context, {
  required VoidCallback onSwap,
  String? title,
  String? sub,
}) {
  final done = Completer<void>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (_) => _Gust(
      onSwap: onSwap,
      title: title,
      sub: sub,
      onDone: () {
        entry.remove();
        if (!done.isCompleted) done.complete();
      },
    ),
  );
  Overlay.of(context, rootOverlay: true).insert(entry);
  return done.future;
}

const _pieces = [
  'cherry_petal',
  'cherry_petal',
  'cherry_petal',
  'maple_leaf',
  'ginkgo_leaf',
  'butterfly_open',
];

class _Gust extends StatefulWidget {
  const _Gust({
    required this.onSwap,
    required this.onDone,
    this.title,
    this.sub,
  });
  final VoidCallback onSwap;
  final VoidCallback onDone;
  final String? title;
  final String? sub;

  @override
  State<_Gust> createState() => _GustState();
}

class _Piece {
  _Piece(Random r)
    : y = r.nextDouble(),
      start = 0.1 + r.nextDouble() * 1.3,
      size = 30 + r.nextDouble() * 42,
      spin = (r.nextDouble() - 0.5) * 8,
      wave = r.nextDouble() * 2 * pi,
      art = _pieces[r.nextInt(_pieces.length)];
  final double y, start, size, spin, wave;
  final String art;
}

class _GustState extends State<_Gust> with SingleTickerProviderStateMixin {
  static const _swapAt = 0.42;
  late final bool _named = widget.title != null;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _named ? 3600 : 2000),
  );
  final _list = List.generate(96, (i) => _Piece(Random(i * 31 + 7)));
  bool _swapped = false;

  @override
  void initState() {
    super.initState();
    _c.addListener(() {
      if (!_swapped && _gust >= _swapAt) {
        _swapped = true;
        widget.onSwap();
      }
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// 바람 부분 진행 (이름 카드가 있으면 앞 55% 만 바람).
  double get _gust => (_c.value / (_named ? 0.55 : 1)).clamp(0.0, 1.0);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final size = MediaQuery.sizeOf(context);
        final g = _gust;
        // 가장 빽빽할 때 따뜻한 흰빛
        final wash = (1 - ((g - _swapAt).abs() / 0.22)).clamp(0.0, 1.0);
        final card = _named
            ? ((_c.value - 0.45) / 0.1).clamp(0.0, 1.0) *
                  ((1 - _c.value) / 0.12).clamp(0.0, 1.0)
            : 0.0;
        return Stack(
          children: [
            Positioned.fill(
              child: ColoredBox(
                color: const Color(0xFFFFF6E0).withValues(alpha: 0.97 * wash),
              ),
            ),
            for (final p in _list)
              () {
                // 각 조각: 화면 왼쪽 바깥 여러 자리에서 출발해 한꺼번에 오른쪽으로 (가운데쯤 화면을 덮는다)
                final w = size.width;
                final x = -p.start * w - p.size + g * w * 2.6;
                if (x < -p.size || x > w) return const SizedBox.shrink();
                final t = g;
                final y =
                    p.y * (size.height + 60) -
                    30 +
                    sin(t * 3 * pi + p.wave) * 30;
                return Positioned(
                  left: x,
                  top: y,
                  child: Transform.rotate(
                    angle: p.spin * t,
                    child: Image.asset(
                      'assets/art/fx/${p.art}.webp',
                      width: p.size,
                      height: p.size,
                      gaplessPlayback: true,
                    ),
                  ),
                );
              }(),
            if (card > 0)
              Align(
                alignment: const Alignment(0, -0.15),
                child: Opacity(
                  opacity: card,
                  child: Transform.translate(
                    offset: Offset(0, 12 * (1 - card)),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 14),
                      decoration: BoxDecoration(
                        color: const Color(0xF2FFFBF0),
                        borderRadius: BorderRadius.circular(22),
                        border: Border.all(
                          color: const Color(0xFFF0D9A0),
                          width: 3,
                        ),
                        boxShadow: const [
                          BoxShadow(color: Color(0x44000000), blurRadius: 18),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (widget.sub != null)
                            FitLine.oneLine(
                              widget.sub!,
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF8A6A3A),
                              ),
                            ),
                          FitLine.oneLine(
                            widget.title!,
                            style: const TextStyle(
                              fontSize: 34,
                              height: 1.15,
                              color: Color(0xFF5A3B1E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}
