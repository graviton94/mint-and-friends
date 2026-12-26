// 정원 시간대 · 날씨 연출 (D-274). 규칙은 game/sky.dart.
// 정원 그림(배경 · 장식 · 친구) 안에서만 쓰고, 누르는 것(빈 자리 표시 · 말풍선 · 부탁 ·
// 이름표 · 바구니)은 모두 이 효과 위에 둔다.
// - [SkyGround]: 배경 바로 위. 색 입히기(곱하기) · 해/달빛(스크린) · 별 · 빗방울 파문 · 쌓인 눈
// - [skyTint]: 장식 · 친구에 같은 색을 곱한다 (배경만 바뀌면 친구가 붕 떠 보인다)
// - [SkyAir]: 장식 · 친구 위, 누르는 것들 아래. 비 · 눈 · 반딧불 · 꽃잎 · 금빛 먼지
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../game/sky.dart';

/// 장식 · 친구에 곱하는 색 (배경 색 입히기의 가운데 값).
Color? skyTint(Sky s) => switch (s) {
  Sky.day => null,
  Sky.evening => const Color(0xFFFFE9D6),
  Sky.night => const Color(0xFFC9CDEE),
  Sky.rain => const Color(0xFFE6EBF2),
  Sky.snow => const Color(0xFFEFF3FA),
};

/// 흐린 빛은 한 번 구워 두고 그림으로 찍는다 (블러를 매 프레임 다시 계산하지 않게, D-403).
ui.Image _bake(double half, void Function(Canvas c) draw) {
  const k = 3.0;
  final rec = ui.PictureRecorder();
  final c = Canvas(rec)
    ..scale(k)
    ..translate(half, half);
  draw(c);
  final pic = rec.endRecording();
  final im = pic.toImageSync((half * 2 * k).round(), (half * 2 * k).round());
  pic.dispose();
  return im;
}

final ui.Image _fireflyGlow = _bake(
  27,
  (c) => c.drawCircle(
    Offset.zero,
    9,
    Paint()
      ..color = const Color.fromRGBO(255, 214, 90, 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
  ),
);

final ui.Image _bigFlake = _bake(
  11,
  (c) => c.drawCircle(
    Offset.zero,
    4.5,
    Paint()
      ..color = const Color.fromRGBO(255, 255, 255, 0.85)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2),
  ),
);

class SkyGround extends CustomPainter {
  /// [clock] 이 있으면 움직이는 것이 있을 때만 그 시계에 맞춰 다시 그린다 (D-403).
  SkyGround(this.sky, this.time, {this.nightArt = false, Listenable? clock})
    : super(
        repaint: sky == Sky.rain || (sky == Sky.night && !nightArt)
            ? clock
            : null,
      );
  final Sky sky;

  /// 그림부터 밤인 정원 (별빛 언덕): 시간대 색 · 빛은 입히지 않는다.
  final bool nightArt;

  /// 0~1 을 도는 시간
  final double Function() time;

  late Rect _r;

  // 불투명한 배경 위에서는 modulate 가 multiply 와 똑같은 색을 낸다. multiply · screen 은
  // 화면을 되읽어야 하는 섞기라 느린 폰에서 비싸다 (D-403)
  void _grade(Canvas c, List<Color> colors) => c.drawRect(
    _r,
    Paint()
      ..blendMode = BlendMode.modulate
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: colors,
      ).createShader(_r),
  );

  /// 빛 (screen): 바탕 × (1 - 빛) + 빛. 두 번에 나눠 같은 색을 싸게 낸다.
  void _glow(Canvas c, Alignment at, double radius, Color color) {
    final keep = Color.from(
      alpha: 1,
      red: 1 - color.r * color.a,
      green: 1 - color.g * color.a,
      blue: 1 - color.b * color.a,
    );
    void pass(BlendMode mode, List<Color> colors) => c.drawRect(
      _r,
      Paint()
        ..blendMode = mode
        ..shader = RadialGradient(
          center: at,
          radius: radius,
          colors: colors,
        ).createShader(_r),
    );
    pass(BlendMode.modulate, [keep, const Color(0xFFFFFFFF)]);
    pass(BlendMode.plus, [color, color.withValues(alpha: 0)]);
  }

  @override
  void paint(Canvas c, Size s) {
    _r = Offset.zero & s;
    final t = time();
    final rng = Random(11);
    if (nightArt && sky != Sky.rain && sky != Sky.snow) return;
    switch (sky) {
      case Sky.day:
        _glow(c, const Alignment(1.0, -1.1), 0.6, const Color(0x44FFF2B8));
      case Sky.evening:
        _grade(c, const [
          Color(0xFFFCD9D2),
          Color(0xFFFFE6CC),
          Color(0xFFFFF2E4),
        ]);
        _glow(c, const Alignment(-1.05, -0.35), 0.7, const Color(0x55FFB35A));
      case Sky.night:
        _grade(c, const [
          Color(0xFFA9B0E0),
          Color(0xFFC3C8EC),
          Color(0xFFD3D7F2),
        ]);
        _glow(c, const Alignment(0.85, -1.05), 0.5, const Color(0x55FFF0C8));
        // 하늘 쪽 별 (친구 · 장식보다 뒤)
        for (var i = 0; i < 12; i++) {
          final o = Offset(
            rng.nextDouble() * s.width,
            rng.nextDouble() * s.height * 0.3,
          );
          final tw = (sin((t * 3 + rng.nextDouble()) * pi * 2) + 1) / 2;
          if (i % 3 == 0) {
            _sparkle(
              c,
              o,
              2.5 + 2.5 * tw,
              Color.fromRGBO(255, 248, 220, 0.5 + 0.5 * tw),
            );
          } else {
            c.drawCircle(
              o,
              1.1,
              Paint()..color = Color.fromRGBO(255, 255, 255, 0.3 + 0.5 * tw),
            );
          }
        }
      case Sky.rain:
        _grade(c, const [
          Color(0xFFDCE3EC),
          Color(0xFFE6EBF2),
          Color(0xFFEEF1F6),
        ]);
        // 땅에 떨어지는 빗방울 파문
        for (var i = 0; i < 5; i++) {
          final ph = rng.nextDouble();
          final k = (t * 6 + ph) % 1;
          final o = Offset(
            rng.nextDouble() * s.width,
            s.height * (0.5 + rng.nextDouble() * 0.45),
          );
          c.drawOval(
            Rect.fromCenter(center: o, width: 4 + k * 22, height: 1.5 + k * 7),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..color = Color.fromRGBO(255, 255, 255, 0.7 * (1 - k)),
          );
        }
      case Sky.snow:
        _grade(c, const [
          Color(0xFFE6ECF7),
          Color(0xFFEFF3FA),
          Color(0xFFF7F9FC),
        ]);
        _glow(c, const Alignment(0, -1.2), 0.6, const Color(0x33FFFFFF));
    }
  }

  @override
  bool shouldRepaint(SkyGround o) => o.sky != sky || o.nightArt != nightArt;
}

class SkyAir extends CustomPainter {
  SkyAir(
    this.sky,
    this.time, {
    this.nightArt = false,
    this.season,
    Listenable? clock,
  }) : super(repaint: clock);
  final Sky sky;
  final double Function() time;
  final bool nightArt;

  /// 계절 효과가 보이는 중이면 그 계절: 같은 것을 두 번 그리지 않는다
  /// (계절 꽃잎 · 낙엽이 있으면 낮 꽃잎을 빼고, 여름 반딧불이 있으면 밤 반딧불을 빼고,
  /// 겨울 눈송이가 있으면 눈은 계절 쪽이 그린다).
  final int? season;

  @override
  void paint(Canvas c, Size s) {
    final t = time();
    final rng = Random(23);
    switch (sky) {
      case Sky.day:
        if (nightArt || season != null) return;
        // 날리는 꽃잎
        for (var i = 0; i < 5; i++) {
          final ph = rng.nextDouble();
          final x = ((ph + t * 0.8) % 1.2 - 0.1) * s.width;
          final y =
              rng.nextDouble() * s.height * 0.8 +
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
      case Sky.evening:
        if (nightArt) return;
        // 천천히 떠오르는 금빛 먼지
        for (var i = 0; i < 10; i++) {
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
      case Sky.night:
        if (season == 1) return;
        // 반딧불
        for (var i = 0; i < 8; i++) {
          final bx = rng.nextDouble();
          final by = 0.4 + rng.nextDouble() * 0.55;
          final ph = rng.nextDouble();
          final o = Offset(
            (bx + sin((t + ph) * pi * 2) * 0.03) * s.width,
            (by + cos((t * 1.3 + ph) * pi * 2) * 0.03) * s.height,
          );
          final a = (sin((t * 4 + ph) * pi * 2) + 1) / 2;
          final glow = _fireflyGlow;
          c.drawImageRect(
            glow,
            Offset.zero & Size(glow.width * 1.0, glow.height * 1.0),
            Rect.fromCircle(center: o, radius: 27),
            Paint()
              ..blendMode = BlendMode.plus
              ..filterQuality = FilterQuality.low
              ..color = Color.fromRGBO(255, 255, 255, a),
          );
          c.drawCircle(
            o,
            1.8,
            Paint()..color = Color.fromRGBO(255, 246, 190, 0.4 + 0.6 * a),
          );
        }
      case Sky.rain:
        // 먼 비(가늘게) + 가까운 비(굵게)
        for (var layer = 0; layer < 2; layer++) {
          final n = layer == 0 ? 30 : 12;
          final len = layer == 0 ? 9.0 : 18.0;
          final speed = layer == 0 ? 5.0 : 8.0;
          final p = Paint()
            ..color = layer == 0
                ? const Color(0x40E6EEFA)
                : const Color(0x66F2F7FF)
            ..strokeWidth = layer == 0 ? 1 : 1.6
            ..strokeCap = StrokeCap.round;
          for (var i = 0; i < n; i++) {
            final x = rng.nextDouble() * (s.width + 60);
            final y =
                ((rng.nextDouble() + t * speed) % 1) * (s.height + 40) - 20;
            c.drawLine(Offset(x, y), Offset(x - len * 0.3, y + len), p);
          }
        }
      case Sky.snow:
        if (season == 3) return;
        // 먼 눈(작게) · 가까운 눈(크고 흐릿하게)
        for (var layer = 0; layer < 3; layer++) {
          final n = const [22, 10, 3][layer];
          final rad = const [1.4, 2.6, 4.5][layer];
          final speed = const [0.6, 1.0, 1.5][layer];
          for (var i = 0; i < n; i++) {
            final ph = rng.nextDouble();
            final x =
                rng.nextDouble() * s.width +
                sin((t * 2 + ph) * pi * 2) * (6 + layer * 4);
            final y = ((ph + t * speed) % 1) * (s.height + 20) - 10;
            if (layer == 2) {
              final im = _bigFlake;
              c.drawImageRect(
                im,
                Offset.zero & Size(im.width * 1.0, im.height * 1.0),
                Rect.fromCircle(center: Offset(x, y), radius: 11),
                Paint()..filterQuality = FilterQuality.low,
              );
              continue;
            }
            c.drawCircle(
              Offset(x, y),
              rad,
              Paint()
                ..color = Color.fromRGBO(255, 255, 255, layer == 0 ? 0.7 : 0.9),
            );
          }
        }
    }
  }

  @override
  bool shouldRepaint(SkyAir o) =>
      o.sky != sky || o.nightArt != nightArt || o.season != season;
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
