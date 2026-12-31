import 'package:material_ui/material_ui.dart';

/// 게임의 모든 창이 쓰는 여는 법 (D-467): 아래에서 통 튀어 오르며 커지고, 닫힐 때는 살짝 줄며 사라진다.
/// 쓰는 법은 showDialog 와 같다. showDialog 를 바로 부르지 않는다 (제자리에서 서서히 나타나기만 한다).
Future<T?> popDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
}) {
  final nav = Navigator.of(context, rootNavigator: true);
  return nav.push<T>(
    PopDialogRoute<T>(
      context: context,
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor:
          barrierColor ??
          DialogTheme.of(context).barrierColor ??
          Theme.of(context).dialogTheme.barrierColor ??
          Colors.black54,
      themes: InheritedTheme.capture(from: context, to: nav.context),
    ),
  );
}

class PopDialogRoute<T> extends DialogRoute<T> {
  PopDialogRoute({
    required super.context,
    required super.builder,
    super.themes,
    super.barrierColor,
    super.barrierDismissible,
  }) : super(traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 150);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => PopMotion(animation: animation, child: child);
}

/// 튀어 오르는 움직임. 그림은 한 번만 그려 두고 크기와 자리만 바꾼다.
class PopMotion extends StatelessWidget {
  const PopMotion({super.key, required this.animation, required this.child});
  final Animation<double> animation;
  final Widget child;

  static final _spring = CurveTween(curve: const Cubic(0.2, 1.5, 0.35, 1));
  static final _fade = CurveTween(
    curve: const Interval(0, 0.45, curve: Curves.easeOut),
  );

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: animation,
    builder: (_, child) {
      final t = animation.value.clamp(0.0, 1.0);
      final out = animation.status == AnimationStatus.reverse;
      final v = out ? Curves.easeOut.transform(t) : _spring.transform(t);
      return Opacity(
        opacity: out ? t : _fade.transform(t),
        child: Transform.translate(
          offset: Offset(0, out ? 0 : 46 * (1 - v)),
          child: Transform.scale(
            scale: out ? 0.94 + 0.06 * v : 0.8 + 0.2 * v,
            child: child,
          ),
        ),
      );
    },
    child: RepaintBoundary(child: child),
  );
}
