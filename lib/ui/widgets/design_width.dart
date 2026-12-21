import 'package:flutter/widgets.dart';

/// 게임 화면 기준 폭 (D-311): 폰 폭이 [min] 보다 좁으면 [min] 폭으로 그린 뒤 화면에 맞게 줄인다.
/// 그래서 320 폭 폰도 360 폭 폰과 배치가 같다 (글씨 · 그림만 그만큼 작게).
class DesignWidth extends StatelessWidget {
  const DesignWidth({super.key, required this.child, this.min = 360});
  final Widget child;
  final double min;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final w = mq.size.width;
    if (w <= 0 || w >= min) return child;
    final k = w / min;
    final size = Size(min, mq.size.height / k);
    EdgeInsets s(EdgeInsets e) => e / k;
    return ClipRect(
      child: OverflowBox(
        alignment: Alignment.topLeft,
        minWidth: 0,
        minHeight: 0,
        maxWidth: double.infinity,
        maxHeight: double.infinity,
        child: Transform.scale(
          scale: k,
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: size.width,
            height: size.height,
            child: MediaQuery(
              data: mq.copyWith(
                size: size,
                devicePixelRatio: mq.devicePixelRatio * k,
                padding: s(mq.padding),
                viewPadding: s(mq.viewPadding),
                viewInsets: s(mq.viewInsets),
                systemGestureInsets: s(mq.systemGestureInsets),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
