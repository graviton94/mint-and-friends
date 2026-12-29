import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// 축하 꽃가루 (D-097 · D-133): 그림 대신 코드로 그려 어떤 크기에서도 가장자리가 깨끗하다.
/// 폭죽처럼 아래 가운데에서 화면 넓게 터진 뒤(두 번), 공기 저항으로 멈칫하고
/// 종이처럼 팔랑이며(뒤집힘 · 좌우 흔들림) 하늘하늘 내려온다. 한 번 놀고 사라진다.
/// 위젯 크기 밖으로도 그린다 (부모가 자르지 않는 곳에 둔다).
///
/// 렉 (D-403): 조각 모양은 처음에 한 장([_Sheet])으로 구워 두고 매 프레임 붙이기만 한다. 창이 떠오르는 동안은
/// 쉬었다가 터지고, 창 뒤의 첫 화면은 멈춰 있다.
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

  /// 지금 흩날리는 꽃가루 수. 그동안 창 뒤의 화면은 다시 만들지 않는다 (D-453).
  static final ValueNotifier<int> falling = ValueNotifier(0);

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  /// 창이 다 떠오른 뒤에 터진다 (초). 이어지는 축하([ConfettiBurst.brisk])는 바로.
  late final double _lead = widget.brisk ? 0 : 0.26;
  static const double _total = 7.2;
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: ((_total + _lead) * 1000).round()),
  );
  late final List<_Piece> _pieces = _layout(
    widget.seed,
    widget.count,
    widget.brisk ? 0.42 : 1,
  );
  _Sheet? _sheet;

  @override
  void initState() {
    super.initState();
    _c.addListener(_checkEnd);
    ConfettiBurst.falling.value++;
    _c.forward();
  }

  late final double _end = _pieces.fold(
    0.0,
    (m, p) => max(m, p.delay + p.life),
  );

  void _checkEnd() {
    // 다 내려왔으면 시계를 멈춘다 (빈 화면을 계속 다시 그리지 않게)
    if (_c.value * (_total + _lead) - _lead <= _end) return;
    _c.stop();
    _landed();
  }

  bool _down = false;
  void _landed() {
    if (_down) return;
    _down = true;
    // 창이 사라지는 도중(트리를 고치는 중)에 알리지 않게
    scheduleMicrotask(() => ConfettiBurst.falling.value--);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final screen = MediaQuery.sizeOf(context);
    final k = _ConfettiPainter.scaleOf(screen);
    final px = min(MediaQuery.devicePixelRatioOf(context), 3.0);
    if (_sheet?.scale == k && _sheet?.px == px) return;
    _sheet?.dispose();
    _sheet = _Sheet(_pieces, k, px);
  }

  @override
  void dispose() {
    _landed();
    _c.dispose();
    _sheet?.dispose();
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
      // 뒤의 그림까지 다시 그리지 않게 따로 두고, 위젯은 다시 만들지 않는다
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ConfettiPainter(
            _pieces,
            _sheet!,
            _c,
            _total + _lead,
            _lead,
            screen,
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

/// 조각 그림 한 장: 모양 · 색마다 한 칸. 테두리 · 광택 계산은 여기서 한 번만 한다.
class _Sheet {
  _Sheet(List<_Piece> pieces, this.scale, this.px) {
    for (final p in pieces) {
      _cells.putIfAbsent((p.kind, p.color), () => _cells.length);
    }
    final side = (cell * px).ceilToDouble();
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    _cells.forEach((key, i) {
      final (kind, color) = key;
      c.save();
      c.translate((i % _cols + 0.5) * side, (i ~/ _cols + 0.5) * side);
      c.scale(side / cell);
      _draw(c, kind, color, unit);
      c.restore();
    });
    final pic = rec.endRecording();
    image = pic.toImageSync(
      (side * _cols).round(),
      (side * ((_cells.length + _cols - 1) ~/ _cols)).round(),
    );
    pic.dispose();
    _side = side;
  }

  final double scale, px;
  late final ui.Image image;
  late final double _side;
  final Map<(_Kind, Color), int> _cells = {};
  static const _cols = 5;

  /// 한 칸에 그려 둔 조각의 크기와 칸 한 변 (테두리 · 리본까지 들어간다).
  double get unit => 16 * scale;
  double get cell => unit * 2.4;

  Rect of(_Piece p) {
    final i = _cells[(p.kind, p.color)]!;
    return Rect.fromLTWH(i % _cols * _side, i ~/ _cols * _side, _side, _side);
  }

  void dispose() => image.dispose();

  static Color _dark(Color c) => Color.lerp(c, const Color(0xFF6B3A22), 0.55)!;

  static void _draw(Canvas c, _Kind kind, Color color, double s) {
    final fill = Paint()..color = color;
    final line = Paint()
      ..color = _dark(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = max(1.6, s * 0.11)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    final shine = Paint()..color = Colors.white.withValues(alpha: 0.55);
    switch (kind) {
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
            ..color = _dark(color)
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
            ..color = color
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
            ..color = Colors.white.withValues(alpha: 0.5)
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
          Paint()..color = const Color(0xFFFFD34D),
        );
        c.drawCircle(Offset(-s * 0.05, -s * 0.05), s * 0.06, shine);
    }
  }
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(
    this.pieces,
    this.sheet,
    this.clock,
    this.total,
    this.lead,
    this.screen,
  ) : super(repaint: clock);
  final List<_Piece> pieces;
  final _Sheet sheet;
  final Animation<double> clock;
  final double total, lead; // 초
  final Size screen;

  static double scaleOf(Size screen) => (screen.width / 400).clamp(0.8, 1.6);

  @override
  void paint(Canvas canvas, Size size) {
    final sw = screen.width, sh = screen.height;
    final scale = scaleOf(screen);
    final t = clock.value * total - lead;
    if (t <= 0) return;
    final ink = Paint()..filterQuality = FilterQuality.low;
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
      // 구워 둔 그림을 붙이기만 (D-403). 흐려지는 것도 saveLayer 대신 물감 자체를 옅게 (D-393)
      final side = sheet.cell * s / sheet.unit;
      canvas.drawImageRect(
        sheet.image,
        sheet.of(p),
        Rect.fromCenter(center: Offset.zero, width: side, height: side),
        ink..color = Color.fromRGBO(255, 255, 255, fade),
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) =>
      old.sheet != sheet || old.screen != screen;
}
