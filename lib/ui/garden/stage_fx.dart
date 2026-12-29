// 정원 배경 효과: 정원마다 하나. 계절 효과보다 옅고 적게. 먼 것은 장식 뒤, 가까운 것은 앞.
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../story_fx.dart' show SoftDot;

class StageFxPainter extends CustomPainter {
  StageFxPainter(Listenable clock, this.now, this.area, {required this.front})
    : super(repaint: clock);
  final double Function() now;
  final String area;
  final bool front;

  static double _r(int i, int k) {
    final v = sin(i * 127.1 + k * 311.7) * 43758.5453;
    return v - v.floorToDouble();
  }

  /// 가까운 것 = 셋에 하나.
  bool _mine(int i) => (i % 3 == 0) == front;

  @override
  void paint(Canvas c, Size s) {
    final t = now(), u = s.width / 60;
    switch (area) {
      case 'yard':
        _butterflies(c, s, u, t);
      case 'pond':
        if (!front) {
          _koi(c, s, u, t);
          _ripples(c, s, u, t);
        }
        if (!front) _skips(c, s, u, t);
      case 'greenhouse':
        if (!front) _shafts(c, s, u, t);
        _fluff(c, s, u, t);
      case 'seaside':
        if (!front)
          _twinkle(c, s, u, t, 24, .262, .345, .95, const [
            Color(0xFFFFFFFF),
            Color(0xFFFFF3C4),
            Color(0xFFD9F7FF),
          ]);
        _bubbles(c, s, u, t);
      case 'starry_hill':
        if (!front) {
          _sky(c, s, .185, .262, () {
            _meteors(c, s, u, t);
            _twinkle(c, s, u, t, 18, .02, .24, .85, const [
              Color(0xFFFFF6D0),
              Color(0xFFD8DEFF),
              Color(0xFFFFDDF0),
            ]);
          });
        }
        _starBits(c, s, u, t);
      case 'snow_village':
        if (!front) _sky(c, s, .17, .27, () => _aurora(c, s, u, t));
        _iceDust(c, s, u, t);
      case 'orchard':
        _ginkgo(c, s, u, t);
      case 'mushroom_forest':
        if (!front) _shrooms(c, s, u, t);
      case 'cloud_garden':
        _clouds(c, s, u, t);
      case 'bamboo_garden':
        _bamboo(c, s, u, t);
      case 'candy_village':
        _candy(c, s, u, t);
      case 'hot_spring':
        _steam(c, s, u, t);
    }
  }

  /// 배경 효과라 모두 조금 비친다.
  static const _see = .74;
  static Paint _p(Color c, [double a = 1]) =>
      Paint()..color = c.withValues(alpha: c.a * a * _see);

  /// 하늘에만: [y0] 아래로 옅어져 [y1](땅이 시작되는 곳)에서 사라진다.
  void _sky(Canvas c, Size s, double y0, double y1, void Function() draw) {
    final r = Rect.fromLTWH(0, 0, s.width, s.height * y1);
    c.saveLayer(r, Paint());
    c.clipRect(r);
    draw();
    c.drawRect(
      r,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: const [
            Color(0xFFFFFFFF),
            Color(0xFFFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0, y0 / y1, 1],
        ).createShader(r),
    );
    c.restore();
  }

  /// 네 갈래 반짝임 (부드러운 단색)
  void _glint(Canvas c, Offset o, double r, Color col, double a) {
    final q = Path()..moveTo(o.dx, o.dy - r);
    for (final (x, y) in const [
      (1.0, 0.0),
      (0.0, 1.0),
      (-1.0, 0.0),
      (0.0, -1.0),
    ]) {
      q.quadraticBezierTo(o.dx, o.dy, o.dx + x * r, o.dy + y * r);
    }
    SoftDot.draw(c, o, r * 1.1, r * 1.1, col, .45 * a);
    c.drawPath(q, _p(col, a));
  }

  void _twinkle(
    Canvas c,
    Size s,
    double u,
    double t,
    int n,
    double y0,
    double y1,
    double k,
    List<Color> cols,
  ) {
    for (var i = 0; i < n; i++) {
      final life = 2.8 + 2.4 * _r(i, 11),
          q = t / life + _r(i, 12),
          m = q.floor(),
          p = q - m;
      final a = pow(sin(p * pi), 1.5).toDouble();
      final o = Offset(
        _r(i + m * 13, 13) * s.width,
        (y0 + (y1 - y0) * _r(i + m * 7, 14)) * s.height,
      );
      _glint(
        c,
        o,
        u * .72 * k * (.55 + .7 * _r(i, 15)) * (.6 + .4 * a),
        cols[i % cols.length],
        a,
      );
    }
  }

  // 1 나비: 두 가지 색뿐인 날개로 8자를 그린다
  static const _wings = [
    (Color(0xFFFFC4D8), Color(0xFFFFE3EC)),
    (Color(0xFFB9DDFB), Color(0xFFE0F1FF)),
    (Color(0xFFFFE09A), Color(0xFFFFF3CF)),
  ];
  void _butterflies(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 7; i++) {
      if (!_mine(i)) continue;
      final a = t * (.16 + .05 * _r(i, 1)) + i * 2.1;
      final x =
          (.5 + (.08 + .30 * _r(i, 2)) * sin(a) + (_r(i, 3) - .5) * .35) *
          s.width;
      final y =
          (.60 + .16 * sin(a * 2.3 + i) + .02 * sin(t * 2.2 + i)) * s.height;
      final glide = sin(t * .7 + i * 1.9) > .6;
      final w = glide ? .95 : .25 + .75 * cos(t * 8 + i).abs();
      final dir = cos(a) > 0 ? 1.0 : -1.0, k = u * (front ? .66 : .54);
      final (deep, pale) = _wings[i % 3];
      SoftDot.draw(
        c,
        Offset(x, y + k * 3.4),
        k * .9 * w,
        k * .28,
        const Color(0xFF2E4A20),
        .20,
      );
      c.save();
      c.translate(x, y);
      c.rotate(dir * (.30 + .10 * sin(t * 1.4 + i)));
      for (final side in const [-1.0, 1.0]) {
        c.save();
        c.scale(side * w, 1);
        c.drawOval(
          Rect.fromCenter(
            center: Offset(k * .52, k * .52),
            width: k * .92,
            height: k * 1.0,
          ),
          _p(pale),
        );
        c.save();
        c.translate(k * .70, -k * .42);
        c.rotate(.65);
        c.drawOval(
          Rect.fromCenter(
            center: Offset.zero,
            width: k * 1.18,
            height: k * 1.55,
          ),
          _p(deep),
        );
        c.restore();
        c.restore();
      }
      c.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(0, k * .10),
            width: k * .24,
            height: k * 1.15,
          ),
          Radius.circular(k),
        ),
        _p(const Color(0xFFC9A58E)),
      );
      c.restore();
    }
  }

  // 2 연못: 물속을 도는 파스텔 잉어 + 물동그라미 + 잠자리
  Offset _pondAt(Size s, double ang, double far) => Offset(
    (.49 + .30 * far * cos(ang)) * s.width,
    (.61 + .125 * far * sin(ang)) * s.height,
  );

  /// 물 안에서만 도는 길 (연못 그림의 물 모양에 맞춰 잰 점)
  static const _swim = [
    [
      (.20, .56),
      (.33, .50),
      (.45, .53),
      (.40, .62),
      (.52, .70),
      (.36, .72),
      (.25, .65),
    ],
    [(.62, .50), (.72, .52), (.78, .57), (.68, .60), (.60, .68), (.54, .58)],
    [(.30, .53), (.50, .48), (.66, .54), (.58, .62), (.44, .58), (.34, .65)],
    [(.34, .72), (.48, .66), (.61, .70), (.69, .65), (.58, .74), (.45, .75)],
    [(.17, .63), (.28, .60), (.38, .67), (.31, .72), (.22, .67)],
    [(.76, .55), (.66, .64), (.50, .56), (.41, .51), (.56, .52), (.68, .50)],
    [(.27, .56), (.40, .57), (.55, .64), (.67, .69), (.50, .73), (.36, .66)],
  ];

  static Offset _along(List<(double, double)> p, double v) {
    final n = p.length, i = v.floor(), t = v - i;
    final (ax, ay) = p[(i - 1) % n];
    final (bx, by) = p[i % n];
    final (cx, cy) = p[(i + 1) % n];
    final (dx, dy) = p[(i + 2) % n];
    double f(double a, double b, double c, double d) =>
        .5 *
        (2 * b +
            (c - a) * t +
            (2 * a - 5 * b + 4 * c - d) * t * t +
            (3 * b - a - 3 * c + d) * t * t * t);
    return Offset(f(ax, bx, cx, dx), f(ay, by, cy, dy));
  }

  void _koi(Canvas c, Size s, double u, double t) {
    const cols = [
      (Color(0xFFFFA98F), Color(0xFFFFF4EC)),
      (Color(0xFFFFF6E6), Color(0xFFFFC2A8)),
      (Color(0xFFFFE2A0), Color(0xFFFFFAEA)),
      (Color(0xFFF6C6DC), Color(0xFFFFF2F8)),
      (Color(0xFFFFF6E6), Color(0xFFFFD98F)),
      (Color(0xFFFFA98F), Color(0xFFFFF4EC)),
    ];
    for (var i = 0; i < _swim.length; i++) {
      final path = _swim[i],
          sp = .10 + .05 * _r(i, 1),
          turn = i.isEven ? 1.0 : -1.0;
      // 빨라졌다 느려졌다 하며 간다
      Offset at(double tt) {
        final e = _along(
          path,
          turn * (tt * sp + .30 * sin(tt * .31 + i * 2)) +
              i * 1.7 +
              100 * path.length,
        );
        return Offset(e.dx * s.width, e.dy * s.height);
      }

      final o = at(t),
          n = at(t + .2),
          ang = atan2((n.dy - o.dy) / .8, n.dx - o.dx);
      final k = u * (.66 + .20 * _r(i, 3)), wag = sin(t * 3.2 + i * 1.8);
      final (body, spot) = cols[i % 6];
      c.save();
      c.translate(o.dx + u * .2, o.dy + u * .5);
      c.scale(1, .80);
      c.rotate(ang);
      c.drawOval(
        Rect.fromCenter(center: Offset.zero, width: k * 3.9, height: k * 1.5),
        _p(const Color(0xFF2F8FC4), .22),
      );
      c.restore();
      c.save();
      c.translate(o.dx, o.dy);
      c.scale(1, .80);
      c.rotate(ang);
      // 꼬리와 지느러미
      c.save();
      c.translate(-k * 1.6, 0);
      c.rotate(wag * .42);
      c.drawPath(
        Path()
          ..moveTo(k * .3, 0)
          ..quadraticBezierTo(-k * .7, -k * 1.0, -k * 1.45, -k * .72)
          ..quadraticBezierTo(-k * .95, 0, -k * 1.45, k * .72)
          ..quadraticBezierTo(-k * .7, k * 1.0, k * .3, 0),
        _p(body, .72),
      );
      c.restore();
      for (final side in const [-1.0, 1.0]) {
        c.save();
        c.translate(k * .45, side * k * .55);
        c.rotate(side * (2.35 + .22 * wag));
        c.drawOval(Rect.fromLTWH(0, -k * .24, k * .95, k * .48), _p(body, .72));
        c.restore();
      }
      c.drawPath(
        Path()
          ..moveTo(k * 1.75, 0)
          ..cubicTo(
            k * 1.65,
            -k * .85,
            k * .2,
            -k * .95,
            -k * 1.75,
            -k * .08 + wag * k * .10,
          )
          ..cubicTo(k * .2, k * .95, k * 1.65, k * .85, k * 1.75, 0),
        _p(body, 1.18),
      );
      c.drawOval(
        Rect.fromCenter(
          center: Offset(k * .62, -k * .14),
          width: k * .95,
          height: k * .62,
        ),
        _p(spot, 1.1),
      );
      c.drawOval(
        Rect.fromCenter(
          center: Offset(-k * .50, k * .08),
          width: k * .78,
          height: k * .46,
        ),
        _p(spot, 1.1),
      );
      c.restore();
    }
  }

  void _ripples(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 6; i++) {
      final life = 4.6 + 2 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final o = _pondAt(
        s,
        _r(i + n * 17, 3) * 2 * pi,
        .92 * sqrt(_r(i + n * 11, 4)),
      );
      for (final d in const [0.0, .30]) {
        final v = (p * 1.35 - d).clamp(0.0, 1.0);
        if (v <= 0 || v >= 1) continue;
        final r = u * (.5 + 2.3 * v);
        c.drawOval(
          Rect.fromCenter(center: o, width: r * 2, height: r * .82),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = u * .24 * (1.15 - v)
            ..color = const Color(0xFFE9FAFF)
                .withValues(alpha: .62 * sin(v * pi)),
        );
      }
    }
  }

  // 물수제비: 물방울이 통, 통, 통 튀고 닿은 자리에 동그라미가 번진다
  void _skips(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 4; i++) {
      final life = 5.2 + 1.6 * _r(i, 21),
          q = t / life + _r(i, 22),
          n = q.floor(),
          z = (q - n) * life;
      final dir = _r(i + n * 3, 23) > .5 ? 1.0 : -1.0;
      final from = _pondAt(
        s,
        (dir > 0 ? pi : 0) + (_r(i + n * 7, 24) - .5) * 1.6,
        .85,
      );
      var x = from.dx, at = 0.0;
      for (var h = 0; h < 5; h++) {
        final hop = .52 - .06 * h,
            far = u * (5.6 - .8 * h),
            y = from.dy + (h.isEven ? 0 : u * .25);
        final v = z - at;
        // 닿은 자리의 동그라미
        if (v > 0 && v < 1.7) {
          final w = v / 1.7, r = u * (.3 + (1.9 - .2 * h) * w);
          c.drawOval(
            Rect.fromCenter(center: Offset(x, y), width: r * 2, height: r * .8),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = u * .20 * (1.1 - w)
              ..color = Colors.white.withValues(alpha: .85 * (1 - w)),
          );
        }
        if (h < 4 && v >= 0 && v < hop) {
          final w = v / hop, up = sin(w * pi) * u * (1.9 - .35 * h);
          c.drawCircle(
            Offset(x + dir * far * w, y - up),
            u * .24,
            _p(Colors.white, .95),
          );
        }
        at += hop;
        x += dir * far;
      }
    }
  }

  // 3 비스듬한 햇살 + 홀씨
  void _shafts(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 4; i++) {
      final a = .30 + .10 * sin(t * .35 + i * 1.7);
      final x = (.10 + .24 * i + .015 * sin(t * .2 + i)) * s.width,
          w = u * (5 + 4 * _r(i, 5));
      final path = Path()
        ..moveTo(x, 0)
        ..lineTo(x + w, 0)
        ..lineTo(x + w * 2.6 - u * 17, s.height)
        ..lineTo(x - u * 17, s.height)
        ..close();
      c.drawPath(
        path,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * .9)
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.fromRGBO(255, 250, 214, a * 1.7),
              Color.fromRGBO(255, 246, 196, a),
              const Color(0x00FFF4B8),
            ],
            stops: const [0, .55, 1],
          ).createShader(Offset.zero & s),
      );
    }
  }

  void _fluff(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 20; i++) {
      if (!_mine(i)) continue;
      final p = (t * (.018 + .012 * _r(i, 1)) + _r(i, 2)) % 1.0;
      final o = Offset(
        (p * 1.2 - .1) * s.width,
        (.30 + .55 * _r(i, 3) + .05 * sin(t * .6 + i * 2)) * s.height,
      );
      final r = u * (front ? .72 : .56);
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(.35 + .25 * sin(t * .8 + i));
      SoftDot.draw(c, Offset.zero, r * 1.5, r * 1.5, Colors.white, .5);
      final ray = Paint()
        ..strokeCap = StrokeCap.round
        ..strokeWidth = r * .13
        ..color = Colors.white;
      for (var k = 0; k < 7; k++) {
        final a = pi * (1.08 + .14 * k), e = Offset(cos(a), sin(a)) * r * 1.15;
        c.drawLine(Offset.zero, e, ray);
        c.drawCircle(e, r * .17, _p(Colors.white));
      }
      c.drawLine(
        Offset.zero,
        Offset(0, r * 1.15),
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = r * .16
          ..color = const Color(0xFFFFF3D6),
      );
      c.drawOval(
        Rect.fromCenter(
          center: Offset(0, r * 1.3),
          width: r * .30,
          height: r * .50,
        ),
        _p(const Color(0xFFD9B98F)),
      );
      c.restore();
    }
  }

  // 4 별똥별: 하늘에서만. 땅에 닿기 전에 사라진다
  void _meteors(Canvas c, Size s, double u, double t) {
    const cols = [Color(0xFFFFF1C2), Color(0xFFD9E2FF), Color(0xFFFFDCEB)];
    for (var i = 0; i < 4; i++) {
      final life = 3.4 + 1.8 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = (q - n) / .42;
      if (p >= 1) continue;
      final e = Curves.easeOut.transform(p), a = sin(p * pi);
      final from = Offset(
        (.18 + .86 * _r(i + n * 9, 3)) * s.width,
        (.01 + .07 * _r(i + n * 5, 4)) * s.height,
      );
      const d = Offset(-.88, .475);
      final head = from + d * (u * 21 * e),
          tail = head - d * (u * 7 * sin(p * pi * .9 + .2));
      c.drawLine(
        tail,
        head,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = u * .24
          ..shader = ui.Gradient.linear(tail, head, [
            cols[i % 3].withValues(alpha: 0),
            cols[i % 3].withValues(alpha: .9 * a),
          ]),
      );
      SoftDot.draw(c, head, u * .7, u * .7, cols[i % 3], .7 * a);
      _star(c, head, u * .42, cols[i % 3], a, p * 2);
    }
  }

  /// 모서리가 둥근 별
  void _star(Canvas c, Offset o, double r, Color col, double a, double rot) {
    final q = Path();
    for (var k = 0; k <= 50; k++) {
      final g = k / 50 * 2 * pi,
          m = r * (.80 + .22 * cos(g * 5) + .03 * cos(g * 10));
      k == 0 ? q.moveTo(m, 0) : q.lineTo(cos(g) * m, sin(g) * m);
    }
    c.save();
    c.translate(o.dx, o.dy);
    c.rotate(rot - pi / 2);
    c.drawPath(q..close(), _p(col, a));
    c.restore();
  }

  // 땅에서 천천히 떠오르는 별 조각
  void _starBits(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFEFB5),
      Color(0xFFCFDCFF),
      Color(0xFFFFD3E6),
      Color(0xFFDCCBFF),
    ];
    for (var i = 0; i < 18; i++) {
      if (!_mine(i)) continue;
      final life = 9 + 5 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final o = Offset(
        _r(i + n * 13, 3) * s.width + sin(t * .6 + i) * u * 1.2,
        (.40 + .56 * _r(i + n * 7, 4) - .08 * p) * s.height,
      );
      _star(
        c,
        o,
        u * (.32 + .24 * _r(i, 5)) * (front ? 1.15 : 1),
        cols[i % 4],
        .88 * sin(p * pi),
        t * .25 * (i.isEven ? 1 : -1) + i,
      );
    }
  }

  // 5 비눗방울: 테두리 없이 옅은 그러데이션
  void _bubbles(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFFFFF),
      Color(0xFFFFE0EE),
      Color(0xFFD6F3FF),
      Color(0xFFE8DEFF),
    ];
    for (var i = 0; i < 14; i++) {
      if (!_mine(i)) continue;
      final life = 9 + 4 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final r = u * (.34 + .50 * _r(i, 3)) * min(1, p * 5);
      final o = Offset(
        _r(i + n * 19, 4) * s.width + sin(t * .9 + i * 1.7) * u * 1.2,
        s.height * (.98 - .60 * p),
      );
      final a = p > .85 ? (1 - p) / .15 : 1.0,
          col = cols[i % 4],
          rect = Rect.fromCircle(center: o, radius: r);
      c.drawCircle(
        o,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              col.withValues(alpha: .20 * a),
              col.withValues(alpha: .42 * a),
              col.withValues(alpha: .92 * a),
            ],
            stops: const [0, .62, 1],
          ).createShader(rect),
      );
      c.drawOval(
        Rect.fromCenter(
          center: o + Offset(-r * .36, -r * .40),
          width: r * .48,
          height: r * .32,
        ),
        _p(Colors.white, a),
      );
    }
  }

  // 6 오로라 + 얼음 가루
  void _aurora(Canvas c, Size s, double u, double t) {
    const cols = [Color(0xFF93F0D0), Color(0xFFCDB0FF), Color(0xFFFFB8DB)];
    for (var i = 0; i < 3; i++) {
      final q = Path(),
          base = (.085 + .050 * i) * s.height,
          h = s.height * (.105 + .014 * sin(t * .3 + i));
      double y(double x) =>
          base +
          u * 2.4 * sin(x * 5.2 + t * .22 + i * 1.9) +
          u * 1.2 * sin(x * 11 - t * .17 + i);
      // 위아래 가장자리가 같은 물결이라 한 번만 셈한다
      final ys = [for (var k = 0; k <= 40; k++) y(k / 40)];
      q.moveTo(0, ys[0]);
      for (var k = 1; k <= 40; k++) {
        q.lineTo(k / 40 * s.width, ys[k]);
      }
      for (var k = 40; k >= 0; k--) {
        q.lineTo(k / 40 * s.width, ys[k] - h);
      }
      c.drawPath(
        q..close(),
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, u * 1.1)
          ..shader =
              LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  cols[i].withValues(alpha: 0),
                  cols[i].withValues(alpha: .70 + .10 * sin(t * .5 + i * 2)),
                  cols[i].withValues(alpha: .15),
                ],
                stops: const [0, .72, 1],
              ).createShader(
                Rect.fromLTRB(0, base - h - u * 2, s.width, base + u * 3),
              ),
      );
    }
  }

  void _iceDust(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFFFFF),
      Color(0xFFBFE6FF),
      Color(0xFFE2D4FF),
      Color(0xFFFFD9EA),
    ];
    for (var i = 0; i < 24; i++) {
      if (!_mine(i)) continue;
      final life = 3.4 + 2.6 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final o = Offset(
        _r(i + n * 13, 3) * s.width,
        (.32 + .64 * _r(i + n * 7, 4)) * s.height + p * u * 1.4,
      );
      _glint(
        c,
        o,
        u * (.45 + .40 * _r(i, 5)) * (front ? 1.15 : 1),
        cols[i % 4],
        pow(sin(p * pi), 1.3).toDouble(),
      );
    }
  }

  // 7 은행잎: 바람을 타고 부채꼴 잎이 날린다
  void _ginkgo(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFE28A),
      Color(0xFFFFEDB0),
      Color(0xFFFFD987),
      Color(0xFFEDEB9C),
    ];
    for (var i = 0; i < 26; i++) {
      if (!_mine(i)) continue;
      final p = (t * (.024 + .014 * _r(i, 1)) + _r(i, 2)) % 1.0,
          sway = sin(p * 12 + i * 1.4);
      final o = Offset(
        (_r(i, 3) * 1.2 - .25 + .28 * p + .025 * sway) * s.width,
        (p * 1.1 - .05) * s.height,
      );
      final k = u * (front ? .82 : .66) * (.85 + .3 * _r(i, 4));
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(sway * .9 + i * 1.7 + p * 3);
      c.scale(.55 + .45 * cos(p * 15 + i).abs(), 1);
      c.drawPath(
        Path()
          ..moveTo(0, k * .55)
          ..quadraticBezierTo(-k * .35, k * .02, -k * 1.02, -k * .22)
          ..cubicTo(-k * .98, -k * .72, -k * .42, -k * 1.02, -k * .10, -k * .84)
          ..lineTo(0, -k * .48)
          ..lineTo(k * .10, -k * .84)
          ..cubicTo(k * .42, -k * 1.02, k * .98, -k * .72, k * 1.02, -k * .22)
          ..quadraticBezierTo(k * .35, k * .02, 0, k * .55),
        _p(cols[i % 4], 1.24),
      );
      c.drawPath(
        Path()
          ..moveTo(0, k * .45)
          ..quadraticBezierTo(k * .04, k * .85, k * .22, k * 1.12),
        _p(cols[i % 4], 1.24)
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = k * .13,
      );
      c.restore();
    }
  }

  // 8 빛나는 버섯: 땅에서 쏙 솟아 은은하게 빛나다가 사라진다
  void _shrooms(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFBFF5E2),
      Color(0xFFDCCFFF),
      Color(0xFFFFD0DE),
      Color(0xFFFFEDBF),
    ];
    for (var i = 0; i < 13; i++) {
      final life = 6.5 + 3 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final spot = Offset(
        (.04 + .92 * _r(i + n * 13, 3)) * s.width,
        (.47 + .47 * _r(i + n * 7, 4)) * s.height,
      );
      final col = cols[(i + n) % 4], many = 2 + (_r(i + n * 3, 5) * 2).floor();
      for (var k = 0; k < many; k++) {
        final v = ((p - .05 * k) / (1 - .05 * k)).clamp(0.0, 1.0);
        final grow = v < .16 ? Curves.easeOutBack.transform(v / .16) : 1.0;
        final a = (v < .06 ? v / .06 : 1.0) * (v > .74 ? (1 - v) / .26 : 1.0);
        if (a <= 0) continue;
        final z = u * const [.82, .56, .48][k],
            o =
                spot +
                Offset(
                  const [0.0, 1.25, -1.15][k] * u,
                  const [0.0, .28, .36][k] * u,
                );
        final glow = .75 + .25 * sin(t * 1.6 + i + k);
        SoftDot.draw(
          c,
          o + Offset(0, z * .25),
          z * 1.5,
          z * .5,
          col,
          .50 * a * glow,
          light: true,
        );
        SoftDot.draw(
          c,
          o - Offset(0, z * .8),
          z * 2.3,
          z * 2.0,
          col,
          .42 * a * glow,
          light: true,
        );
        c.save();
        c.translate(o.dx, o.dy);
        c.rotate(const [0.0, .16, -.18][k]);
        c.scale(grow * (1 + .10 * (1 - grow)), grow);
        c.drawPath(
          Path()
            ..moveTo(-z * .17, -z * .80)
            ..quadraticBezierTo(-z * .13, -z * .30, -z * .24, 0)
            ..quadraticBezierTo(0, z * .13, z * .24, 0)
            ..quadraticBezierTo(z * .13, -z * .30, z * .17, -z * .80)
            ..close(),
          _p(const Color(0xFFFFFBEF), a),
        );
        final cap = Path()
          ..moveTo(-z * .82, -z * .72)
          ..cubicTo(-z * .80, -z * 1.72, z * .80, -z * 1.72, z * .82, -z * .72)
          ..quadraticBezierTo(z * .80, -z * .58, z * .55, -z * .60)
          ..quadraticBezierTo(0, -z * .74, -z * .55, -z * .60)
          ..quadraticBezierTo(-z * .80, -z * .58, -z * .82, -z * .72);
        c.drawPath(
          cap,
          Paint()
            ..shader = ui.Gradient.radial(Offset(0, -z * .72), z * 1.05, [
              Colors.white.withValues(alpha: .92 * a),
              col.withValues(alpha: .86 * a),
            ]),
        );
        c.restore();
      }
    }
  }

  // 9 조각구름: 분홍 · 하늘 · 보라 단색
  void _clouds(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFD9E8),
      Color(0xFFCDE6FF),
      Color(0xFFE3D8FF),
      Color(0xFFFFFFFF),
    ];
    for (var i = 0; i < 12; i++) {
      if (!_mine(i)) continue;
      final p = (t * (.010 + .007 * _r(i, 1)) + _r(i, 2)) % 1.0;
      final o = Offset(
        (p * 1.24 - .12) * s.width,
        (.44 + .50 * _r(i, 3) + .008 * sin(t * .8 + i)) * s.height,
      );
      final r = u * (front ? .95 : .78) * (.85 + .35 * _r(i, 4));
      final path = Path()
        ..addOval(
          Rect.fromCircle(
            center: o + Offset(-r * 1.0, r * .12),
            radius: r * .62,
          ),
        )
        ..addOval(
          Rect.fromCircle(center: o + Offset(0, -r * .28), radius: r * .88),
        )
        ..addOval(
          Rect.fromCircle(
            center: o + Offset(r * 1.02, r * .08),
            radius: r * .66,
          ),
        )
        ..addRRect(
          RRect.fromLTRBR(
            o.dx - r * 1.55,
            o.dy + r * .05,
            o.dx + r * 1.62,
            o.dy + r * .74,
            Radius.circular(r * .4),
          ),
        );
      c.drawPath(path, _p(cols[i % 4], .92));
    }
  }

  // 10 댓잎: 잎맥도 테두리도 없는 연두 잎
  void _bamboo(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFD9F2A8),
      Color(0xFFBFE8A6),
      Color(0xFFF3F0B4),
      Color(0xFFCDEFC6),
    ];
    for (var i = 0; i < 26; i++) {
      if (!_mine(i)) continue;
      final p = (t * (.026 + .016 * _r(i, 1)) + _r(i, 2)) % 1.0,
          sway = sin(p * 11 + i * 1.3);
      final o = Offset(
        (_r(i, 3) + .05 * sway + .10 * p) * s.width,
        (p * 1.1 - .05) * s.height,
      );
      final len = u * (front ? 1.75 : 1.45),
          w = len * .25 * (.65 + .35 * cos(p * 13 + i).abs());
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(.5 + sway * .75 + i);
      c.drawPath(
        Path()
          ..moveTo(-len / 2, 0)
          ..cubicTo(-len * .30, -w, len * .10, -w * .95, len / 2, 0)
          ..cubicTo(len * .10, w * .95, -len * .30, w, -len / 2, 0),
        _p(cols[i % 4], .95),
      );
      c.restore();
    }
  }

  // 11 별사탕: 단색 파스텔
  void _candy(Canvas c, Size s, double u, double t) {
    const cols = [
      Color(0xFFFFC6DA),
      Color(0xFFFFEBB0),
      Color(0xFFC4E9FA),
      Color(0xFFDDCBF9),
      Color(0xFFFFFFFF),
    ];
    for (var i = 0; i < 22; i++) {
      if (!_mine(i)) continue;
      final p = (t * (.022 + .014 * _r(i, 1)) + _r(i, 2)) % 1.0;
      final o = Offset(
        (_r(i, 3) + .02 * sin(t * .7 + i)) * s.width,
        (p * 1.1 - .05) * s.height,
      );
      final r = u * (front ? .48 : .38) * (.85 + .3 * _r(i, 4));
      final path = Path();
      for (var k = 0; k <= 60; k++) {
        final a = k / 60 * 2 * pi, q = r * (1 + .15 * cos(a * 7));
        k == 0 ? path.moveTo(q, 0) : path.lineTo(cos(a) * q, sin(a) * q);
      }
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(t * (.4 + .5 * _r(i, 6)) + i);
      c.drawPath(path..close(), _p(cols[i % 5], .96));
      c.restore();
    }
  }

  // 12 온천 김: 땅에서 가늘게 올라와 넓어지며 흩어진다
  void _steam(Canvas c, Size s, double u, double t) {
    for (var i = 0; i < 18; i++) {
      if (!_mine(i)) continue;
      final life = 11 + 5 * _r(i, 1),
          q = t / life + _r(i, 2),
          n = q.floor(),
          p = q - n;
      final o = Offset(
        _r(i + n * 13, 3) * s.width + (p - .5) * u * 9,
        (.52 + .46 * _r(i + n * 7, 4)) * s.height,
      );
      SoftDot.draw(
        c,
        o,
        u * (7 + 3 * p),
        u * (2.0 + p),
        Colors.white,
        (front ? .24 : .40) * sin(p * pi),
      );
    }
    // 한 줄기 = 겹친 부드러운 점들. 올라갈수록 크고 옅고 바람 쪽으로 기운다
    for (var i = 0; i < 13; i++) {
      if (!_mine(i)) continue;
      final turn = 13 + 5 * _r(i, 6),
          q = t / turn + _r(i, 7),
          n = q.floor(),
          z = q - n;
      final on = (sin(z * pi) * 1.7).clamp(0.0, 1.0);
      final foot = Offset(
        (.04 + .92 * _r(i + n * 13, 8)) * s.width,
        (.56 + .42 * _r(i + n * 7, 9)) * s.height,
      );
      final tall = u * (7.5 + 4 * _r(i, 10)), k = front ? 1.0 : .88;
      for (var m = 0; m < 16; m++) {
        final v = (m / 16 + t * .085 + _r(i, 11)) % 1.0;
        final curl =
            sin(v * 5.2 - t * .55 + i * 2) * u * 1.25 * v + v * v * u * 2.2;
        final a = pow(sin(pow(v, .62).toDouble() * pi), 1.25).toDouble() * on;
        final r = u * k * (.55 + 1.75 * v);
        SoftDot.draw(
          c,
          foot + Offset(curl, -tall * v),
          r * 1.05,
          r * 1.35,
          Colors.white,
          .46 * a,
        );
      }
    }
  }

  @override
  bool shouldRepaint(StageFxPainter o) => o.area != area || o.front != front;
}
