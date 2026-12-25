import 'dart:math';

import 'package:material_ui/material_ui.dart';

/// 축하 꽃가루 (D-097 · D-133): 그림 대신 코드로 그려 어떤 크기에서도 가장자리가 깨끗하다.
/// 폭죽처럼 아래 가운데에서 화면 넓게 터진 뒤(두 번), 공기 저항으로 멈칫하고
/// 종이처럼 팔랑이며(뒤집힘 · 좌우 흔들림) 하늘하늘 내려온다. 한 번 놀고 사라진다.
/// 위젯 크기 밖으로도 그린다 (부모가 자르지 않는 곳에 둔다).
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({
    super.key,
    this.width = 230,
    this.seed = 7,
    this.count = 72,
    this.brisk = false,
  });
  final double width;
  final int seed;
  final int count;

  /// 짧게 터지고 사라진다 (뒤에 버튼 · 이야기가 이어지는 축하, D-393).
  final bool brisk;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  static const double _total = 7.0; // 초
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 7000),
  )..forward();
  late final List<_Piece> _pieces = _layout(
    widget.seed,
    widget.count,
    widget.brisk ? 0.42 : 1,
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static List<_Piece> _layout(int seed, int n, double last) {
    final rng = Random(seed);
    const kinds = [
      _Kind.square,
      _Kind.flower,
      _Kind.ribbon,
      _Kind.square,
      _Kind.leaf,
      _Kind.pill,
      _Kind.square,
      _Kind.ribbon,
    ];
    const colors = [
      Color(0xFFF59BC0),
      Color(0xFFFFD34D),
      Color(0xFFB79BF2),
      Color(0xFF9DD84F),
      Color(0xFF7FD0F2),
      Color(0xFFF4A0B0),
    ];
    final out = <_Piece>[];
    for (var i = 0; i < n; i++) {
      final k = kinds[i % kinds.length];
      // 두 번 터진다: 처음 60% 는 가운데에서 바로, 나머지는 조금 뒤 양옆에서
      final second = i >= n * 0.6;
      final side = second ? (i.isEven ? -1.0 : 1.0) : 0.0;
      // 위쪽 부채꼴 (양옆 폭죽은 바깥쪽으로 조금 기운다)
      final ang =
          -pi / 2 +
          (rng.nextDouble() - 0.5) * pi * (second ? 0.8 : 0.95) +
          side * 0.35;
      out.add(
        _Piece(
          kind: k,
          color: k == _Kind.leaf
              ? const Color(0xFF9DD84F)
              : k == _Kind.flower
              ? const Color(0xFFF59BC0)
              : colors[rng.nextInt(colors.length)],
          ang: ang,
          speed: 0.55 + rng.nextDouble() * 0.75,
          size:
              switch (k) {
                _Kind.flower => 15,
                _Kind.ribbon => 13,
                _Kind.leaf => 13,
                _Kind.pill => 10,
                _Kind.square => 8,
              } *
              (0.8 + rng.nextDouble() * 0.45),
          rot: rng.nextDouble() * pi * 2,
          spin: (rng.nextDouble() - 0.5) * 5,
          flip: 3 + rng.nextDouble() * 5,
          delay: second
              ? 0.28 + rng.nextDouble() * 0.08
              : rng.nextDouble() * 0.05,
          side: side,
          phase: rng.nextDouble() * pi * 2,
          life: (4.6 + rng.nextDouble() * 2.2) * last,
        ),
      );
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final w = widget.width;
    final screen = MediaQuery.sizeOf(context);
    return SizedBox(
      width: w,
      height: w * 0.62,
      child: AnimatedBuilder(
        animation: _c,
        // 뒤의 그림까지 다시 그리지 않게 따로 둔다
        builder: (_, _) => RepaintBoundary(
          child: CustomPaint(
            painter: _ConfettiPainter(_pieces, _c.value * _total, screen),
          ),
        ),
      ),
    );
  }
}

enum _Kind { flower, ribbon, square, leaf, pill }

class _Piece {
  const _Piece({
    required this.kind,
    required this.color,
    required this.ang,
    required this.speed,
    required this.size,
    required this.rot,
    required this.spin,
    required this.flip,
    required this.delay,
    required this.side,
    required this.phase,
    required this.life,
  });
  final _Kind kind;
  final Color color;
  final double ang, speed, size, rot, spin, flip, delay, side, phase, life;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.pieces, this.t, this.screen);
  final List<_Piece> pieces;
  final double t; // 초
  final Size screen;

  static Color _dark(Color c) => Color.lerp(c, const Color(0xFF6B3A22), 0.55)!;

  @override
  void paint(Canvas canvas, Size size) {
    final sw = screen.width, sh = screen.height;
    final scale = (sw / 400).clamp(0.8, 1.6);
    // 공기 저항 k, 중력 g: 처음엔 빠르게 퍼지고, 곧 g/k 속도로 천천히 내려온다
    const k = 2.6;
    final g = sh * 0.3; // 끝 속도 g/k ≈ 화면 높이 11%/초: 하늘하늘
    for (final p in pieces) {
      final tt = t - p.delay;
      if (tt <= 0 || tt >= p.life) continue;
      final v0 = sw * 1.7 * p.speed;
      final vx = cos(p.ang) * v0, vy = sin(p.ang) * v0;
      final e = 1 - exp(-k * tt);
      final x = vx / k * e;
      final y = g / k * tt + (vy - g / k) / k * e;
      // 퍼진 뒤부터 좌우로 하늘하늘
      final drift = ((tt - 0.35) * 1.8).clamp(0.0, 1.0);
      final sway = sin(tt * 2.0 + p.phase) * 26 * scale * drift;
      final origin = Offset(
        size.width / 2 + p.side * sw * 0.22,
        size.height * 0.9,
      );
      final pos = origin + Offset(x + sway, y);
      if (pos.dy > sh + 40) continue;
      // 처음 0.15초 동안 톡 커지고, 마지막 0.7초 동안 사라진다
      final grow = Curves.easeOut.transform((tt / 0.15).clamp(0.0, 1.0));
      final fade = ((p.life - tt) / 1.2).clamp(0.0, 1.0);
      final s = p.size * scale * (0.5 + 0.5 * grow);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.rot + p.spin * tt);
      // 종이가 뒤집히듯: 한쪽 폭이 줄었다 늘었다
      canvas.scale(0.35 + 0.65 * cos(tt * p.flip + p.phase).abs(), 1);
      // 조각마다 saveLayer 로 흐리게 하면 느린 폰에서 버벅였다 (D-393): 물감 자체를 옅게
      _draw(canvas, p, s, fade);
      canvas.restore();
    }
  }

  void _draw(Canvas c, _Piece p, double s, double fade) {
    Color dim(Color x) => fade >= 1 ? x : x.withValues(alpha: x.a * fade);
    final fill = Paint()..color = dim(p.color);
    final line = Paint()
      ..color = dim(_dark(p.color))
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.6, s * 0.11)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final shine = Paint()..color = dim(Colors.white.withValues(alpha: 0.55));
    switch (p.kind) {
      case _Kind.square:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s, height: s),
          Radius.circular(s * 0.22),
        );
        c.drawRRect(r, fill);
      case _Kind.pill:
        final r = RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: s * 1.8, height: s * 0.7),
          Radius.circular(s),
        );
        c.drawRRect(r, fill);
        c.drawRRect(r, line..strokeWidth = max(1.4, s * 0.12));
      case _Kind.ribbon:
        // 두꺼운 호: 진한 테두리 호 위에 색 호, 위쪽에 가는 광택
        final rect = Rect.fromCircle(
          center: Offset(0, s * 0.6),
          radius: s * 0.75,
        );
        c.drawArc(
          rect,
          -pi * 0.78,
          pi * 0.56,
          false,
          Paint()
            ..color = dim(_dark(p.color))
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.34
            ..strokeCap = StrokeCap.round,
        );
        c.drawArc(
          rect,
          -pi * 0.78,
          pi * 0.56,
          false,
          Paint()
            ..color = dim(p.color)
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.22
            ..strokeCap = StrokeCap.round,
        );
        c.drawArc(
          rect.deflate(s * 0.06),
          -pi * 0.78,
          pi * 0.5,
          false,
          Paint()
            ..color = dim(Colors.white.withValues(alpha: 0.5))
            ..style = PaintingStyle.stroke
            ..strokeWidth = s * 0.06
            ..strokeCap = StrokeCap.round,
        );
      case _Kind.leaf:
        final path = Path()
          ..moveTo(-s * 0.55, 0)
          ..quadraticBezierTo(0, -s * 0.55, s * 0.55, 0)
          ..quadraticBezierTo(0, s * 0.55, -s * 0.55, 0)
          ..close();
        c.drawPath(path, fill);
        c.drawPath(path, line);
        c.drawLine(
          Offset(-s * 0.35, 0),
          Offset(s * 0.3, -s * 0.05),
          line..strokeWidth = max(1.2, s * 0.06),
        );
      case _Kind.flower:
        final petals = Path();
        for (var i = 0; i < 5; i++) {
          final a = -pi / 2 + i * 2 * pi / 5;
          petals.addOval(
            Rect.fromCircle(
              center: Offset(cos(a), sin(a)) * s * 0.3,
              radius: s * 0.24,
            ),
          );
        }
        c.drawPath(petals, line..strokeWidth = max(2.4, s * 0.2));
        c.drawPath(petals, fill);
        c.drawCircle(
          Offset.zero,
          s * 0.16,
          Paint()..color = dim(const Color(0xFFFFD34D)),
        );
        c.drawCircle(Offset(-s * 0.05, -s * 0.05), s * 0.06, shine);
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.t != t;
}
