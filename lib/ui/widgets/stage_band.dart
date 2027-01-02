import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import 'frame_box.dart';
import 'round_frame.dart';

/// 창 위의 작은 무대 (D-387): 내 정원 앞에 주인공 그림이 크게 선다. 햇살이 뒤에서 천천히 돈다.
/// 보상 창과 일반 창이 함께 쓴다 (흰 종이에 그림만 얹은 창을 없앤다).
class StageBand extends StatefulWidget {
  const StageBand({
    super.key,
    this.child,
    this.bg = here,
    this.fill = 0.74,
    this.pop = true,
    this.still = false,
    this.floor = true,
  });

  /// 한가운데 발밑 그림자. 주인공이 한쪽에 서서 제 그림자를 그리면 끈다.
  final bool floor;

  /// 목록 안에 늘 놓여 있는 무대: 햇살을 돌리지 않는다 (배터리).
  final bool still;

  /// 주인공. 없으면 정원 풍경만 (글이 주인공인 창의 얇은 띠).
  final Widget? child;

  /// 배경 그림 (`assets/art/areas/` 의 이름). 창마다 내용에 어울리는 곳을 고른다:
  /// 모두 지금 정원이면 연못을 꾸미는 동안 온 창이 연못이었다. [here] = 지금 정원.
  final String bg;
  static const here = 'here';

  /// 주인공의 키 (무대 높이에 대한 비율).
  final double fill;

  /// 주인공이 톡 튀어나온다. 스스로 움직이는 그림이면 끈다.
  final bool pop;

  /// 지금 정원의 모습. 홈 화면이 정한다 (없으면 햇살 앞마당 배경).
  static Widget Function(double w, double h)? yard;

  @override
  State<StageBand> createState() => _StageBandState();
}

class _StageBandState extends State<StageBand> with TickerProviderStateMixin {
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final _spin = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _in.value = 1;
    } else if (_in.value == 0) {
      _in.forward();
      if (!widget.still) _spin.repeat();
    }
  }

  @override
  void dispose() {
    _in.dispose();
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, c) {
      final w = c.maxWidth, h = c.maxHeight, foot = h * 0.1;
      final rays = Art.frame('rays');
      final halo = min(w * 0.8, h * 1.35);
      final tall = h * widget.fill;
      final full = max(h, w * 0.58);
      final night = widget.bg == 'starry_hill';
      // 무대가 이미 빛을 낸다: 그림에 딸린 햇살은 벗긴다
      final child = widget.child;
      final art = child is GlowHalo ? child.child : child;
      return Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          Positioned.fill(
            // 얇은 띠에서는 하늘이나 땅만 나오지 않게, 넉넉한 높이로 그려 지평선 둘레를 보인다
            child: OverflowBox(
              alignment: const Alignment(0, -0.45),
              maxHeight: full,
              child: SizedBox(
                width: w,
                height: full,
                child:
                    (widget.bg == StageBand.here
                        ? StageBand.yard?.call(w, full)
                        : null) ??
                    Image.asset(
                      'assets/art/areas/${widget.bg == StageBand.here ? 'yard' : widget.bg}_bg.webp',
                      fit: BoxFit.cover,
                      filterQuality: FilterQuality.medium,
                      // 처음 여는 그림은 푸는 데 한두 프레임이 걸린다: 받침색 위로 스르르
                      frameBuilder: (_, child, frame, sync) => ColoredBox(
                        color: night
                            ? const Color(0xFF3B4C86)
                            : const Color(0xFFDDEFC8),
                        child: sync
                            ? child
                            : AnimatedOpacity(
                                opacity: frame == null ? 0 : 1,
                                duration: const Duration(milliseconds: 140),
                                child: child,
                              ),
                      ),
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: Color(0xFFCFE8B4)),
                    ),
              ),
            ),
          ),
          const StageShade(),
          if (art != null) ...[
            // 주인공을 배경에서 떼어 놓는 빛
            Positioned(
              left: 0,
              right: 0,
              bottom: -h * 0.1,
              height: h * 1.05,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    radius: 0.66,
                    colors: night
                        ? const [Color(0x80FFF1B8), Color(0x00FFF1B8)]
                        : const [Color(0xB3FFFDEB), Color(0x00FFFDEB)],
                  ),
                ),
              ),
            ),
            if (rays.available)
              Positioned(
                left: w / 2 - halo / 2,
                bottom: foot + tall * 0.5 - halo / 2,
                // 도는 빛만 따로 그린다 (D-403)
                child: RepaintBoundary(
                  child: RotationTransition(
                    turns: _spin,
                    child: Image.asset(
                      rays.path,
                      width: halo,
                      height: halo,
                      filterQuality: FilterQuality.medium,
                      opacity: _in.drive(
                        Tween(begin: 0, end: night ? 0.45 : 0.75),
                      ),
                    ),
                  ),
                ),
              ),
            // 발밑 그림자
            if (widget.floor)
              Positioned(
                left: w / 2 - tall * 0.36,
                width: tall * 0.72,
                bottom: foot - tall * 0.03,
                height: tall * 0.13,
                child: const DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: OvalBorder(),
                    color: Color(0x2E3A2A10),
                  ),
                ),
              ),
            Positioned(
              left: 12,
              right: 12,
              bottom: foot,
              height: tall,
              child: AnimatedBuilder(
                animation: _in,
                builder: (_, child) => Transform.scale(
                  alignment: Alignment.bottomCenter,
                  scale: widget.pop
                      ? 0.5 + 0.5 * Curves.elasticOut.transform(_in.value)
                      : 1,
                  child: child,
                ),
                child: FittedBox(alignment: Alignment.bottomCenter, child: art),
              ),
            ),
          ],
        ],
      );
    },
  );
}
