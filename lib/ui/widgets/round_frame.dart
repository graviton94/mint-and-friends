import 'package:material_ui/material_ui.dart';

/// 둥근 테두리 틀 (D-366): 꽉 찬 그림을 테두리와 같은 곡선으로 자르고, 테두리를 그 위에 그린다.
///
/// `Container(border + borderRadius, clipBehavior)` 는 테두리의 바깥 곡선으로 자르기 때문에
/// 그림이 모서리에서 테두리를 먹는다. 그림이 가장자리까지 닿는 칸은 이 틀을 쓴다.
class RoundFrame extends StatelessWidget {
  const RoundFrame({
    super.key,
    required this.radius,
    required this.line,
    required this.child,
    this.width = 3,
    this.color = const Color(0xFFFFFBF0),
    this.shadow = const [],
  });

  /// 바깥 모서리 반지름.
  final double radius;

  /// 테두리 색과 두께.
  final Color line;
  final double width;

  final Color color;
  final List<BoxShadow> shadow;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final r = BorderRadius.circular(radius);
    // 그림은 테두리 두께의 절반까지 테두리 밑으로 들어간다 (사이에 실금이 보이지 않게)
    final half = EdgeInsets.all(width / 2);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: r,
        boxShadow: shadow,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: r,
          border: Border.all(color: line, width: width),
        ),
        child: Padding(
          padding: half,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(radius - width / 2),
            child: Padding(padding: half, child: child),
          ),
        ),
      ),
    );
  }
}

/// 그림 아래쪽을 종이색으로 번지게 덮는다 ([Stack] 안, `clipBehavior: Clip.none`).
///
/// 끝은 온전한 종이색이고 그림보다 1px 더 내려간다. 창 높이가 화면 점에 딱 떨어지지 않으면
/// 그림의 마지막 줄이 반만 덮여 실선 한 줄로 비치기 때문이다 (D-366).
class PaperFade extends StatelessWidget {
  const PaperFade({super.key, this.from = 0.65});

  /// 번지기 시작하는 높이 (0 ~ 1).
  final double from;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    top: 0,
    bottom: -1,
    child: IgnorePointer(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: const [
              Color(0x00FFFBF0),
              Color(0x00FFFBF0),
              Color(0xFFFFFBF0),
              Color(0xFFFFFBF0),
            ],
            stops: [0, from, 0.985, 1],
          ),
        ),
      ),
    ),
  );
}

/// 그림 띠 가장자리의 옅은 그늘 ([Stack] 안): 그림은 창 안쪽 깊이, 친구는 그 앞에 서 보인다.
class StageShade extends StatelessWidget {
  const StageShade({super.key});

  @override
  Widget build(BuildContext context) => const Positioned.fill(
    child: Stack(
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          height: 34,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0x473A2A10), Color(0x003A2A10)],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          left: 0,
          width: 14,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0x293A2A10), Color(0x003A2A10)],
              ),
            ),
          ),
        ),
        Positioned(
          top: 0,
          bottom: 0,
          right: 0,
          width: 14,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerRight,
                end: Alignment.centerLeft,
                colors: [Color(0x293A2A10), Color(0x003A2A10)],
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
