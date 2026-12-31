import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../services/audio_service.dart';
import 'confetti.dart';
import 'fit_line.dart';
import 'frame_box.dart';
import 'icon_text.dart';
import 'prose_text.dart';
import 'reward_fly.dart';
import 'reward_popup.dart';

/// 선물을 여는 장면 (D-467): 상자가 떨어져 통 튀고 → 들썩이다가 → 펑 열리며 받은 것이 하나씩 튀어 오른다.
/// 숫자는 0 부터 오르고, 받기를 누르면 위쪽 칸으로 날아간다. 기다리기 싫으면 아무 데나 눌러 바로 다 본다.
/// 산 것 · 큰 보상 · 이벤트 · 선물 상자가 모두 이 장면을 쓴다.
class GiftStage extends StatefulWidget {
  const GiftStage({
    super.key,
    required this.title,
    required this.goods,
    required this.ok,
    required this.onClose,
    this.sub,
    this.gold = false,
  });
  final String title;
  final List<Goods> goods;
  final String ok;
  final String? sub;
  final bool gold;
  final VoidCallback onClose;

  @override
  State<GiftStage> createState() => _GiftStageState();
}

class _GiftStageState extends State<GiftStage> with TickerProviderStateMixin {
  // 떨어지기 → 들썩이기 → 열리기 (ms)
  static const _land = 380.0, _rock = 560.0, _open = 1120.0;
  static const _toss = 560.0, _count = 480.0;

  /// 같은 것은 한 칸에 모은다 (코인 꾸러미 60분 ×2).
  late final List<(Goods, int)> _items = () {
    final out = <(Goods, int)>[];
    for (final g in widget.goods) {
      final i = out.indexWhere(
        (e) => e.$1.art.path == g.art.path && e.$1.label == g.label,
      );
      if (i < 0 || g.count != null) {
        out.add((g, 1));
      } else {
        out[i] = (out[i].$1, out[i].$2 + 1);
      }
    }
    return out;
  }();

  late final double _step = _items.length <= 4 ? 170 : 620 / _items.length;
  double _at(int i) => _open + 40 + i * _step;
  late final double _end = _at(_items.length - 1) + _toss + _count;

  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _end.round()),
  );
  late final _loop = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  );
  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
  );
  final _heard = <String>{};
  bool _done = false, _burst = false;

  /// 이름표: 두 줄 안에 들어가는 가장 큰 글자 크기와 줄 나눔 (낱말이 끊기거나 혼자 남지 않게).
  final _fits = <String, (String, double)>{};
  (String, double) _fit(String text, double w, double from) =>
      _fits.putIfAbsent('$text|${w.round()}|$from', () {
        // 그리는 글꼴 그대로 (Material 안쪽의 기본 글꼴)
        final base = Theme.of(context).textTheme.bodyMedium!;
        final scaler = MediaQuery.textScalerOf(context);
        // 띄어쓰기 없는 짧은 일본어 이름은 나누지 않고 한 줄로 줄인다 (11px 까지)
        final one =
            !text.contains(' ') &&
            (TextPainter(
                  text: TextSpan(
                    text: text,
                    style: base.merge(const TextStyle(fontSize: 11)),
                  ),
                  textDirection: TextDirection.ltr,
                  textScaler: scaler,
                )..layout()).width <=
                w * 0.92;
        for (var s = from; ; s -= 0.5) {
          final st = base.merge(TextStyle(fontSize: s, height: 1.12));
          final lines = proseLayout(text, st, w, scaler, compact: true);
          TextPainter lay(String t, double max) => TextPainter(
            text: TextSpan(text: t, style: st),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout(maxWidth: max);
          final p = lay(lines, w * 0.96);
          if (s <= 10 ||
              (p.computeLineMetrics().length <=
                      // 아주 좁은 칸의 긴 이름은 작은 글자 세 줄까지
                      (one
                          ? 1
                          : s <= 11.5
                          ? 3
                          : 2) &&
                  p.height <= 40 &&
                  unbreakable(
                    text,
                  ).every((u) => lay(u, double.infinity).width <= w * 0.96))) {
            return (lines, s);
          }
        }
      });
  List<Rect> _slots = const [];

  double get _t => _c.value * _end;

  @override
  void initState() {
    super.initState();
    sfx(Sfx.open);
    _c
      ..addListener(_cues)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) setState(() => _done = true);
      })
      ..forward();
    _loop.repeat();
    _out.addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onClose();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 열리는 순간 빈칸이 보이지 않게
    GameRibbon.warm(context, gold: true);
    precacheImage(
      AssetImage(Art.icon('renew_gift_open').path),
      context,
      onError: (_, _) {},
    );
  }

  @override
  void dispose() {
    _c.dispose();
    _loop.dispose();
    _out.dispose();
    super.dispose();
  }

  void _cues() {
    final t = _t;
    void at(double ms, String key, VoidCallback f) {
      if (t >= ms && _heard.add(key)) f();
    }

    at(_land, 'land', () {
      sfx(Sfx.place);
      haptic(Haptic.tap);
    });
    for (final (i, ms) in [640.0, 810.0, 980.0].indexed) {
      at(ms, 'rock$i', () => haptic(Haptic.tap));
    }
    at(_open, 'open', () {
      sfx(Sfx.cardShine);
      haptic(Haptic.big);
      setState(() => _burst = true);
    });
    for (var i = 0; i < _items.length; i++) {
      at(_at(i) + _toss * 0.75, 'item$i', () => sfx(Sfx.deliver));
    }
  }

  void _tap() {
    if (_out.isAnimating || _out.isCompleted) return;
    if (!_done) {
      // 바로 다 보기: 남은 소리가 한꺼번에 나지 않게
      for (var i = 0; i < _items.length; i++) {
        _heard.add('item$i');
      }
      _heard.addAll(['land', 'rock0', 'rock1', 'rock2']);
      _c.value = 1;
      return;
    }
    sfx(Sfx.tap);
    RewardFly.go(Overlay.maybeOf(context, rootOverlay: true), [
      for (final (i, (g, _)) in _items.indexed)
        if (!g.pay.isEmpty) (g.pay, i < _slots.length ? _slots[i] : Rect.zero),
    ]);
    _out.forward();
  }

  static double _seg(double t, double a, double b, [Curve c = Curves.linear]) =>
      c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final pad = MediaQuery.paddingOf(context);
    final n = _items.length;
    final cols = n <= 3
        ? n
        : n == 4
        ? 2
        : n <= 12
        ? 3
        : 4;
    final rows = (n / cols).ceil();
    final wide = min(size.width - 32, 400.0);
    final cellW = min(wide / cols, n <= 2 ? 170.0 : 132.0);
    final box = size.height < 700 ? 104.0 : 152.0;
    final sub = widget.sub == null ? 0.0 : 50.0;
    const label = 40.0;
    final rest = 62 + 12 + box + 12 + sub + 10 + 54;
    final room = size.height - pad.vertical - 28 - rest;
    final art = min(switch (n) {
      1 => 176.0,
      2 => 138.0,
      3 || 4 => 104.0,
      5 || 6 => 78.0,
      _ => 62.0,
    }, room / rows - label - 8).clamp(34.0, 176.0);
    final cellH = art + label + 8;
    final top =
        pad.top + (size.height - pad.vertical - rest - rows * cellH) / 2;
    final grid = top + 62 + 12;
    final boxAt = Offset(size.width / 2, grid + rows * cellH + box / 2);
    final slots = [
      for (var i = 0; i < n; i++)
        () {
          final row = i ~/ cols;
          final inRow = min(cols, n - row * cols);
          final x = size.width / 2 + (i % cols - (inRow - 1) / 2) * cellW;
          return Rect.fromCenter(
            center: Offset(x, grid + row * cellH + art / 2),
            width: art,
            height: art,
          );
        }(),
    ];
    _slots = slots;

    return PopScope(
      canPop: false,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: Material(
          type: MaterialType.transparency,
          child: AnimatedBuilder(
            animation: Listenable.merge([_c, _loop, _out]),
            builder: (_, _) {
              final t = _t;
              final opened = t >= _open;
              final glow = _seg(t, _open, _open + 260, Curves.easeOut);
              final idle = _loop.value * 2 * pi;
              return Opacity(
                opacity: 1 - _out.value,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: ColoredBox(
                        color: Color.fromRGBO(
                          30,
                          26,
                          20,
                          0.86 * _seg(t, 0, 220),
                        ),
                      ),
                    ),
                    // 열리면 뒤에서 빛이 퍼진다
                    if (glow > 0)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _RaysPainter(
                              idle,
                              glow,
                              Offset(boxAt.dx, (boxAt.dy + grid) / 2),
                            ),
                          ),
                        ),
                      ),
                    // 상자 둘레의 따뜻한 빛
                    if (glow > 0)
                      Positioned.fill(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: RadialGradient(
                              radius: 0.75,
                              colors: [
                                Color.fromRGBO(255, 214, 110, 0.42 * glow),
                                const Color(0x00FFD66E),
                              ],
                            ),
                          ),
                        ),
                      ),
                    if (_burst)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: Center(
                            child: ConfettiBurst(
                              width: min(size.width, 360),
                              brisk: true,
                            ),
                          ),
                        ),
                      ),
                    _box(t, boxAt, box, opened, size),
                    if (opened)
                      Positioned.fill(
                        child: IgnorePointer(
                          child: CustomPaint(
                            painter: _BurstPainter(
                              _seg(t, _open, _open + 620),
                              boxAt - Offset(0, box * 0.2),
                              box,
                            ),
                          ),
                        ),
                      ),
                    for (var i = 0; i < n; i++)
                      if (t > _at(i))
                        ..._item(i, t, slots[i], boxAt, box, cellW, idle),
                    // 제목 띠
                    if (opened)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: top,
                        height: 62,
                        child: Center(
                          child: Transform.scale(
                            scale: _seg(
                              t,
                              _open + 60,
                              _open + 460,
                              Curves.easeOutBack,
                            ),
                            child: GameRibbon(
                              gold: true,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Text(widget.title, maxLines: 1),
                              ),
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      left: (size.width - wide) / 2,
                      width: wide,
                      top: boxAt.dy + box / 2 + 12,
                      child: IgnorePointer(
                        ignoring: !_done,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (widget.sub case final s?)
                              SizedBox(
                                height: sub,
                                child: Opacity(
                                  opacity: _seg(t, _end - 300, _end),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    child: SizedBox(
                                      width: wide,
                                      child: IconText(
                                        s,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 16,
                                          color: Color(0xFFFFF0C8),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(height: 10),
                            _button(t),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _button(double t) {
    final v = _seg(t, _end - 260, _end, Curves.easeOutBack);
    // 다 나오면 눌러 달라고 천천히 숨 쉰다
    final breath = _done ? 1 + 0.018 * sin(_loop.value * 2 * pi * 8) : 1.0;
    return Opacity(
      opacity: v.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: (0.7 + 0.3 * v) * breath,
        child: SizedBox(
          height: 54,
          child: FilledButton(
            style: framedButton(
              FilledButton.styleFrom(),
              widget.gold ? 'button_gold' : 'button_green',
            ),
            onPressed: _tap,
            child: FitLine.oneLine(
              widget.ok,
              style: const TextStyle(fontSize: 20),
            ),
          ),
        ),
      ),
    );
  }

  Widget _box(double t, Offset at, double size, bool opened, Size screen) {
    // 위에서 떨어져 바닥에서 눌렸다가 통 튄다
    final fall = _seg(t, 0, _land, Curves.easeInQuad);
    final squash = sin(_seg(t, _land, _rock) * pi) * 0.2;
    final hop = sin(_seg(t, _land + 70, _rock) * pi) * 16;
    // 점점 세게 세 번 들썩
    final r = _seg(t, _rock, _open);
    final rock = opened ? 0.0 : sin(r * pi * 7) * 0.13 * r;
    final swell = opened
        ? 0.22 * (1 - _seg(t, _open, _open + 420, Curves.elasticOut))
        : 0.1 * r;
    final y = at.dy - (1 - fall) * (at.dy + size) - hop;
    return Positioned(
      left: at.dx - size / 2,
      top: y - size / 2,
      child: Transform(
        alignment: Alignment.bottomCenter,
        transform: Matrix4.rotationZ(rock)
          ..scaleByDouble(1 + squash + swell, 1 - squash + swell, 1, 1),
        child: ArtImage(
          Art.icon(opened ? 'renew_gift_open' : 'renew_gift_closed'),
          size: size,
        ),
      ),
    );
  }

  List<Widget> _item(
    int i,
    double t,
    Rect slot,
    Offset boxAt,
    double box,
    double cellW,
    double idle,
  ) {
    final (g, many) = _items[i];
    final x = _seg(t, _at(i), _at(i) + _toss);
    final landed = _seg(t, _at(i) + _toss * 0.7, _at(i) + _toss + 160);
    final from = boxAt - Offset(0, box * 0.25);
    final move = Curves.easeOutCubic.transform(x);
    final lift = sin(x * pi) * 46;
    final bob = x >= 1 ? sin(idle * 5 + i * 1.3) * 2.5 : 0.0;
    final p =
        Offset.lerp(from, slot.center, move)! -
        Offset(0, lift) +
        Offset(0, bob);
    final scale = 0.25 + 0.75 * Curves.easeOutBack.transform(x);
    final num = _seg(
      t,
      _at(i) + _toss * 0.7,
      _at(i) + _toss * 0.7 + _count,
      Curves.easeOut,
    );
    final text = g.count != null && g.of != null && num < 1
        ? g.of!((g.count! * num).round())
        : g.label;
    final s = slot.width;
    // 숫자가 오르는 동안에도 크기는 다 오른 글 그대로
    final (lines, labelSize) = _fit(g.label, cellW - 6, switch (_items.length) {
      <= 2 => 25,
      <= 4 => 19,
      _ => 15,
    });
    return [
      // 물건 뒤의 빛무리
      Positioned(
        left: p.dx - s * 0.8,
        top: p.dy - s * 0.8,
        width: s * 1.6,
        height: s * 1.6,
        child: Opacity(
          opacity: landed,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [Color(0x99FFF1A8), Color(0x00FFF1A8)],
              ),
            ),
          ),
        ),
      ),
      Positioned(
        left: p.dx - s / 2,
        top: p.dy - s / 2,
        child: Transform.rotate(
          angle: (1 - x) * (i.isEven ? -0.9 : 0.9),
          child: Transform.scale(
            scale: scale,
            child: ArtImage(g.art, size: s),
          ),
        ),
      ),
      if (many > 1)
        Positioned(
          left: p.dx + s * 0.18,
          top: p.dy - s * 0.5,
          child: Opacity(
            opacity: landed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
              decoration: BoxDecoration(
                color: const Color(0xFFD8392A),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: Colors.white, width: 1.5),
              ),
              child: Text(
                '×$many',
                style: const TextStyle(fontSize: 14, color: Colors.white),
              ),
            ),
          ),
        ),
      Positioned(
        left: slot.center.dx - cellW / 2 + 3,
        width: cellW - 6,
        top: slot.bottom + 4,
        height: 40,
        child: Opacity(
          opacity: landed,
          child: Transform.scale(
            // 숫자가 다 오르는 순간 한 번 커진다
            scale: 1 + 0.16 * sin(_seg(num, 0.75, 1) * pi),
            child: Center(
              child: Text(
                text == g.label ? lines : text,
                maxLines: 3,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: labelSize,
                  height: 1.12,
                  color: g.count == null
                      ? Colors.white
                      : const Color(0xFFFFE88A),
                  shadows: const [
                    Shadow(color: Color(0xCC3A2410), blurRadius: 5),
                    Shadow(color: Color(0xCC3A2410), offset: Offset(0, 1.5)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ];
  }
}

/// 뒤에서 천천히 도는 따뜻한 빛살.
class _RaysPainter extends CustomPainter {
  _RaysPainter(this.turn, this.glow, this.at);
  final double turn, glow;
  final Offset at;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.longestSide * 0.78 * (0.4 + 0.6 * glow);
    final paint = Paint()
      ..blendMode = BlendMode.plus
      ..shader = RadialGradient(
        colors: [
          Color.fromRGBO(255, 190, 92, 0.42 * glow),
          Color.fromRGBO(255, 160, 80, 0.2 * glow),
          const Color(0x00FF9A50),
        ],
        stops: const [0, 0.5, 1],
      ).createShader(Rect.fromCircle(center: at, radius: r));
    const n = 12;
    final p = Path();
    for (var i = 0; i < n; i++) {
      final a = turn + i * 2 * pi / n, w = (i.isEven ? 0.17 : 0.1);
      p
        ..moveTo(at.dx, at.dy)
        ..lineTo(at.dx + cos(a - w) * r, at.dy + sin(a - w) * r)
        ..lineTo(at.dx + cos(a + w) * r, at.dy + sin(a + w) * r)
        ..close();
    }
    canvas.drawPath(p, paint);
  }

  @override
  bool shouldRepaint(_RaysPainter o) => o.turn != turn || o.glow != glow;
}

/// 열리는 순간: 번쩍, 퍼지는 고리, 사방으로 튀는 작은 별.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.v, this.at, this.size0);
  final double v, size0;
  final Offset at;

  @override
  void paint(Canvas canvas, Size size) {
    if (v <= 0 || v >= 1) return;
    final fade = 1 - v;
    final e = Curves.easeOutCubic.transform(v);
    canvas.drawCircle(
      at,
      size0 * (0.5 + 1.9 * e),
      Paint()
        ..shader =
            RadialGradient(
              colors: [
                const Color(0xFFFFFDE8).withValues(alpha: 0.95 * fade * fade),
                const Color(0x00FFF3A8),
              ],
            ).createShader(
              Rect.fromCircle(center: at, radius: size0 * (0.5 + 1.9 * e)),
            ),
    );
    canvas.drawCircle(
      at,
      size0 * (0.4 + 1.7 * e),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7 * fade
        ..color = const Color(0xFFFFF1A8).withValues(alpha: 0.8 * fade),
    );
    final star = Paint()
      ..color = const Color(0xFFFFE27A).withValues(alpha: min(1, fade * 2));
    for (var i = 0; i < 16; i++) {
      final a = i * 2 * pi / 16 + (i.isEven ? 0.12 : -0.1);
      final d = size0 * (0.5 + (i % 3 * 0.35 + 1.1) * e);
      final c = at + Offset(cos(a), sin(a) * 0.9) * d;
      final r = (i % 3 + 4.0) * (0.5 + fade);
      final p = Path();
      for (var k = 0; k < 8; k++) {
        final q = k * pi / 4 + v * 2;
        final rr = k.isEven ? r : r * 0.38;
        final o = c + Offset(cos(q), sin(q)) * rr;
        k == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(p..close(), star);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter o) => o.v != v || o.at != at;
}
