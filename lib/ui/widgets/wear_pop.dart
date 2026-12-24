import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';

/// 옷을 갈아입는 순간: 그림이 젤리처럼 출렁이고 반짝임이 퍼진다. [on] 이 켜질 때 한 번.
class WearPop extends StatefulWidget {
  const WearPop({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  State<WearPop> createState() => _WearPopState();
}

class _WearPopState extends State<WearPop> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
    value: 1,
  );

  @override
  void didUpdateWidget(WearPop old) {
    super.didUpdateWidget(old);
    if (widget.on && !old.on) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (_, child) {
      final t = _c.value;
      if (t >= 1) return child!;
      final d = exp(-4.2 * t) * cos(2 * pi * 2.6 * t);
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Transform(
            alignment: Alignment.bottomCenter,
            transform: Matrix4.diagonal3Values(1 + 0.2 * d, 1 - 0.26 * d, 1),
            child: child,
          ),
          for (var i = 0; i < 6; i++)
            Transform.translate(
              offset: Offset.fromDirection(
                -pi / 2 + i * pi / 3 + 0.3,
                26 + 30 * Curves.easeOut.transform(t),
              ),
              child: Opacity(
                opacity: (t < 0.2 ? t / 0.2 : (1 - t) / 0.8).clamp(0.0, 1.0),
                child: ArtImage(Art.icon('sparkle'), size: i.isEven ? 18 : 13),
              ),
            ),
        ],
      );
    },
  );
}
