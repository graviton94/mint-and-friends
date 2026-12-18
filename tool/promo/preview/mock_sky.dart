// 시안: 정원 시간대 · 날씨 (미리보기 전용, 게임 코드에는 아직 없음)
// ?s=sky&k=day|evening|night|rain|snow
// 화면을 그냥 어둡게 덮지 않는다: 곱하기(multiply)로 색을 입히고, 빛은 스크린(screen)으로 더한다.
import 'dart:math';

import 'package:flutter/material.dart';

import 'ui/garden/garden_scene.dart';

/// 로딩 팁 · 아이템 설명에 가끔 섞는 소문 (보너스는 1~5%, 칩 · 숫자로는 안 보여 준다)
const skyRumors = {
  'day': '한낮의 햇살을 받으면\n사과가 더 빨갛게 익는다는 소문이 있어요',
  'evening': '노을 질 무렵엔 간식 냄새가\n더 멀리 퍼진다는 소문이 있어요',
  'night': '별빛 언덕의 밤에는 별가루가\n유난히 많이 모인다는 소문이 있어요',
  'rain': '비 오는 날에는 꽃이 더 잘 자란다는\n소문이 있어요',
  'snow': '눈 오는 날 마시는 차는\n더 따뜻하다는 소문이 있어요',
};

/// 홈 화면의 정원 자리를 찾아 그 위에만 하늘을 얹는다.
void mockSky(BuildContext ctx, String kind) {
  Rect? rect;
  void visit(Element e) {
    if (rect != null) return;
    if (e.widget is GardenScene) {
      final box = e.renderObject as RenderBox;
      rect = box.localToGlobal(Offset.zero) & box.size;
      return;
    }
    e.visitChildElements(visit);
  }

  (ctx as Element).visitChildElements(visit);
  if (rect == null) return;
  Overlay.of(ctx).insert(
    OverlayEntry(
      builder: (_) => Positioned.fromRect(
        rect: rect!,
        child: IgnorePointer(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: _Sky(kind: kind),
          ),
        ),
      ),
    ),
  );
}

class _Sky extends StatefulWidget {
  const _Sky({required this.kind});
  final String kind;
  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) => CustomPaint(
      painter: _SkyPainter(widget.kind, _c.value),
      size: Size.infinite,
    ),
  );
}

class _SkyPainter extends CustomPainter {
  _SkyPainter(this.kind, this.t);
  final String kind;
  final double t;

  late Size s;
  late Rect r;

  void _grade(Canvas c, List<Color> colors, [List<double>? stops]) {
    c.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.multiply
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: colors,
          stops: stops,
        ).createShader(r),
    );
  }

  void _glow(Canvas c, Alignment at, double radius, Color color) {
    c.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.screen
        ..shader = RadialGradient(
          center: at,
          radius: radius,
          colors: [color, color.withValues(alpha: 0)],
        ).createShader(r),
    );
  }

  void _vignette(Canvas c, Color edge) {
    c.drawRect(
      r,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: [edge.withValues(alpha: 0), edge],
          stops: const [0.55, 1],
        ).createShader(r),
    );
  }

  /// 해 · 달에서 퍼지는 빛줄기
  void _rays(Canvas c, Offset from, Color color, int n, double spread,
      double dir, double wobble) {
    final len = s.longestSide * 1.6;
    for (var i = 0; i < n; i++) {
      final a = dir + (i - (n - 1) / 2) * spread + sin(t * pi * 2 + i) * wobble;
      final w = 0.035 + 0.02 * ((i * 37) % 5) / 5;
      final p = Path()
        ..moveTo(from.dx, from.dy)
        ..lineTo(from.dx + cos(a - w) * len, from.dy + sin(a - w) * len)
        ..lineTo(from.dx + cos(a + w) * len, from.dy + sin(a + w) * len)
        ..close();
      c.drawPath(
        p,
        Paint()
          ..blendMode = BlendMode.screen
          ..shader = RadialGradient(
            center: Alignment(
              from.dx / s.width * 2 - 1,
              from.dy / s.height * 2 - 1,
            ),
            radius: 1.3,
            colors: [color, color.withValues(alpha: 0)],
          ).createShader(r),
      );
    }
  }

  void _sparkle(Canvas c, Offset o, double size, Color color) {
    final p = Path()
      ..moveTo(o.dx, o.dy - size)
      ..quadraticBezierTo(o.dx, o.dy, o.dx + size, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + size)
      ..quadraticBezierTo(o.dx, o.dy, o.dx - size, o.dy)
      ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - size)
      ..close();
    c.drawPath(p, Paint()..color = color);
  }

  @override
  void paint(Canvas c, Size size) {
    s = size;
    r = Offset.zero & size;
    final rng = Random(11);
    switch (kind) {
      case 'night':
        // 푸른 밤: 색은 살리고 톤만 내린다
        _grade(c, const [Color(0xFF3E4A9A), Color(0xFF6670B8), Color(0xFF8189C9)],
            const [0, 0.5, 1]);
        // 달빛 · 달에서 내려오는 빛기둥
        _glow(c, const Alignment(0.85, -1.05), 0.75, const Color(0x99FFF0C8));
        _rays(c, Offset(s.width * 0.92, -10), const Color(0x26DDE6FF), 4,
            0.16, pi * 0.68, 0.01);
        // 별: 위쪽 하늘에 반짝
        for (var i = 0; i < 26; i++) {
          final o = Offset(rng.nextDouble() * s.width,
              rng.nextDouble() * s.height * 0.32);
          final tw = (sin((t * 3 + rng.nextDouble()) * pi * 2) + 1) / 2;
          if (i % 3 == 0) {
            _sparkle(c, o, 2.5 + 2.5 * tw,
                Color.fromRGBO(255, 248, 220, 0.5 + 0.5 * tw));
          } else {
            c.drawCircle(o, 1.1,
                Paint()..color = Color.fromRGBO(255, 255, 255, 0.3 + 0.5 * tw));
          }
        }
        // 가장자리는 짙은 남색으로 감싸 가운데가 은은히 밝게
        _vignette(c, const Color(0x7A10143A));
        // 반딧불: 노란 빛망울 (더하기)
        for (var i = 0; i < 22; i++) {
          final bx = rng.nextDouble();
          final by = 0.4 + rng.nextDouble() * 0.55;
          final ph = rng.nextDouble();
          final o = Offset(
            (bx + sin((t + ph) * pi * 2) * 0.03) * s.width,
            (by + cos((t * 1.3 + ph) * pi * 2) * 0.03) * s.height,
          );
          final a = (sin((t * 4 + ph) * pi * 2) + 1) / 2;
          c.drawCircle(
            o,
            9,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = Color.fromRGBO(255, 214, 90, 0.35 * a)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
          );
          c.drawCircle(o, 1.8,
              Paint()..color = Color.fromRGBO(255, 246, 190, 0.4 + 0.6 * a));
        }
      case 'evening':
        // 노을: 분홍빛 하늘 → 금빛 땅
        _grade(c, const [Color(0xFFF7A9A0), Color(0xFFFFC796), Color(0xFFFFE2C2)],
            const [0, 0.45, 1]);
        _glow(c, const Alignment(-1.05, -0.35), 1.1, const Color(0xAAFFB35A));
        _rays(c, Offset(-20, s.height * 0.25), const Color(0x33FFE2A8), 6, 0.13,
            0.12, 0.02);
        // 금빛 먼지가 천천히 떠오른다
        for (var i = 0; i < 30; i++) {
          final ph = rng.nextDouble();
          final x = rng.nextDouble() * s.width + sin((t + ph) * pi * 4) * 6;
          final y = (1 - ((ph + t * 0.6) % 1)) * s.height;
          c.drawCircle(
            Offset(x, y),
            1.6 + rng.nextDouble() * 1.4,
            Paint()
              ..blendMode = BlendMode.plus
              ..color = const Color(0x88FFD27A),
          );
        }
        // 둥지로 돌아가는 새
        for (var i = 0; i < 3; i++) {
          final x = ((t * 0.9 + i * 0.07) % 1.2 - 0.1) * s.width;
          final y = s.height * (0.12 + i * 0.05) + sin(t * pi * 8 + i) * 2;
          final f = sin(t * pi * 30 + i) * 3;
          final p = Path()
            ..moveTo(x - 7, y - 2 + f)
            ..quadraticBezierTo(x - 3, y - 3, x, y)
            ..quadraticBezierTo(x + 3, y - 3, x + 7, y - 2 + f);
          c.drawPath(
            p,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8
              ..strokeCap = StrokeCap.round
              ..color = const Color(0xAA5A3240),
          );
        }
        _vignette(c, const Color(0x44803A5A));
      case 'rain':
        // 흐린 오후: 살짝 차분한 푸른 회색
        _grade(c, const [Color(0xFFAFBCD0), Color(0xFFC9D3E2), Color(0xFFD6DEEA)],
            const [0, 0.4, 1]);
        // 흘러가는 구름 그림자
        for (var i = 0; i < 3; i++) {
          final x = ((t * 0.5 + i / 3) % 1.4 - 0.2) * s.width;
          c.drawOval(
            Rect.fromCenter(
              center: Offset(x, s.height * (0.35 + i * 0.22)),
              width: s.width * 0.7,
              height: s.height * 0.35,
            ),
            Paint()
              ..color = const Color(0x2A1E2A40)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
          );
        }
        // 빗줄기: 먼 비(가늘게) + 가까운 비(굵게)
        for (var layer = 0; layer < 2; layer++) {
          final n = layer == 0 ? 90 : 40;
          final len = layer == 0 ? 9.0 : 18.0;
          final speed = layer == 0 ? 5.0 : 8.0;
          final p = Paint()
            ..color = layer == 0 ? const Color(0x66E6EEFA) : const Color(0xAAF2F7FF)
            ..strokeWidth = layer == 0 ? 1 : 1.6
            ..strokeCap = StrokeCap.round;
          for (var i = 0; i < n; i++) {
            final x = rng.nextDouble() * (s.width + 60);
            final y = ((rng.nextDouble() + t * speed) % 1) * (s.height + 40) - 20;
            c.drawLine(Offset(x, y), Offset(x - len * 0.3, y + len), p);
          }
        }
        // 땅에 떨어지는 빗방울 파문
        for (var i = 0; i < 14; i++) {
          final ph = rng.nextDouble();
          final k = (t * 6 + ph) % 1;
          final o = Offset(rng.nextDouble() * s.width,
              s.height * (0.5 + rng.nextDouble() * 0.45));
          c.drawOval(
            Rect.fromCenter(center: o, width: 4 + k * 22, height: 1.5 + k * 7),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = Color.fromRGBO(255, 255, 255, 0.7 * (1 - k)),
          );
        }
        // 바닥 물안개
        c.drawRect(
          r,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x00FFFFFF), Color(0x00FFFFFF), Color(0x40EEF3FA)],
              stops: [0, 0.6, 1],
            ).createShader(r),
        );
      case 'snow':
        // 눈 오는 오후: 맑고 차가운 빛
        _grade(c, const [Color(0xFFC9D6EE), Color(0xFFDDE6F5), Color(0xFFEDF2FA)],
            const [0, 0.45, 1]);
        _glow(c, const Alignment(0, -1.2), 1.0, const Color(0x66FFFFFF));
        // 먼 눈(작게) · 가까운 눈(크고 흐릿하게)
        for (var layer = 0; layer < 3; layer++) {
          final n = [60, 30, 10][layer];
          final rad = [1.4, 2.6, 4.5][layer];
          final speed = [0.6, 1.0, 1.5][layer];
          for (var i = 0; i < n; i++) {
            final ph = rng.nextDouble();
            final x = rng.nextDouble() * s.width +
                sin((t * 2 + ph) * pi * 2) * (6 + layer * 4);
            final y = ((ph + t * speed) % 1) * (s.height + 20) - 10;
            c.drawCircle(
              Offset(x, y),
              rad,
              Paint()
                ..color = Color.fromRGBO(255, 255, 255, [0.7, 0.9, 0.85][layer])
                ..maskFilter = layer == 2
                    ? const MaskFilter.blur(BlurStyle.normal, 2)
                    : null,
            );
          }
        }
        // 반짝이는 눈 결정
        for (var i = 0; i < 8; i++) {
          final tw = (sin((t * 5 + i * 0.37) * pi * 2) + 1) / 2;
          _sparkle(
            c,
            Offset(rng.nextDouble() * s.width,
                s.height * (0.45 + rng.nextDouble() * 0.5)),
            1 + 4 * tw,
            Color.fromRGBO(255, 255, 255, tw),
          );
        }
        // 아래쪽에 소복이 쌓인 눈
        final p = Path()..moveTo(0, s.height);
        for (var x = 0.0; x <= s.width; x += 6) {
          p.lineTo(x, s.height - 9 - sin(x / 23) * 3 - sin(x / 9) * 1.5);
        }
        p
          ..lineTo(s.width, s.height)
          ..close();
        c.drawPath(
          p.shift(const Offset(0, 2)),
          Paint()
            ..color = const Color(0x338090B0)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        c.drawPath(p, Paint()..color = const Color(0xF2FFFFFF));
      default:
        // 낮: 오른쪽 위 햇살 + 꽃잎
        _glow(c, const Alignment(1.0, -1.1), 0.9, const Color(0x77FFF2B8));
        _rays(c, Offset(s.width + 10, -10), const Color(0x30FFF6CC), 5, 0.14,
            pi * 0.72, 0.015);
        for (var i = 0; i < 14; i++) {
          final ph = rng.nextDouble();
          final x = ((ph + t * 0.8) % 1.2 - 0.1) * s.width;
          final y = rng.nextDouble() * s.height * 0.8 +
              sin((t * 3 + ph) * pi * 2) * 10;
          c.save();
          c.translate(x, y);
          c.rotate((t * 4 + ph) * pi * 2);
          c.drawOval(
            const Rect.fromLTWH(-3.5, -2, 7, 4),
            Paint()..color = const Color(0xDDFFC4D6),
          );
          c.restore();
        }
    }
  }

  @override
  bool shouldRepaint(_SkyPainter o) => o.t != t;
}
