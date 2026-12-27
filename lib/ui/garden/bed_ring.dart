import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';

/// 장식을 두른 화단 (D-414). 뒤쪽 반은 [child] 뒤, 앞쪽 반은 앞에 그려 장식이 꽃 안에 서 있게 보인다.
/// 단계가 오르면 퐁 하고 피어난다.
class BedRing extends StatelessWidget {
  const BedRing({
    super.key,
    required this.stage,
    required this.width,
    required this.left,
    required this.top,
    required this.child,
  });

  /// 0 이면 화단 없음 · 1 새싹 · 2 꽃 · 3 금빛.
  final int stage;
  final double width;
  final double left;
  final double top;
  final Widget child;

  Widget _half(BuildContext context, String side) => Positioned(
    left: left,
    top: top,
    width: width,
    height: width / 2,
    child: IgnorePointer(
      child: TweenAnimationBuilder<double>(
        key: ValueKey('bed-$stage-$side'),
        tween: Tween(begin: 0.6, end: 1),
        duration: const Duration(milliseconds: 520),
        curve: Curves.elasticOut,
        builder: (_, v, ch) => Transform.scale(scale: v, child: ch),
        child: Image.asset(
          'assets/art/ui/grow_ring_${stage}_$side.webp',
          fit: BoxFit.fill,
          color: ArtTint.of(context),
          colorBlendMode: BlendMode.modulate,
          errorBuilder: (_, _, _) => const SizedBox.shrink(),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => stage <= 0
      ? child
      : Stack(
          clipBehavior: Clip.none,
          fit: StackFit.expand,
          children: [_half(context, 'back'), child, _half(context, 'front')],
        );
}
