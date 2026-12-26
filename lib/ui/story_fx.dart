import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../services/audio_service.dart';

/// 이야기 무대의 연출 재료: 이야기 영상(4 ~ 7편)에서 쓰던 것을 게임 안 장면에도.
/// 부드러운 그림자 · 불빛 · 김 · 입김 · 눈가루 · 앞쪽의 흐릿한 풀숲, 그리고 물건이 움직이는 길.

/// 물건이 닿는 모양: 부드럽게 · 떨어져 통통 · 포물선으로 · 구르다 멈춤.
enum StageEase { smooth, fall, arc, roll }

/// 물건이 지나가는 길의 한 점. [at] 은 줄이 시작된 뒤의 초, [dx] · [dy] 는 제자리에서 떨어진 만큼(그림 영역의 비율).
class StageKey {
  const StageKey(
    this.at,
    this.dx,
    this.dy, {
    this.turn = 0,
    this.size = 1,
    this.op = 1,
    this.ease = StageEase.smooth,
    this.high = .16,
  });
  final double at, dx, dy;

  /// 돌아간 바퀴 수 · 크기 · 보이는 정도.
  final double turn, size, op;

  /// 이 점까지 오는 모양.
  final StageEase ease;

  /// [StageEase.arc] 의 높이.
  final double high;
}

/// 길 위의 한 순간.
typedef StageSpot = ({
  double dx,
  double dy,
  double turn,
  double size,
  double op,
  double land, // 바닥에 닿은 뒤의 초 (아직이면 음수)
});

/// [t] 초의 자리. [loop] 가 있으면 마지막 [loop] 초를 되풀이한다.
StageSpot stageSpot(List<StageKey> keys, double t, [double loop = 0]) {
  final end = keys.last.at;
  if (loop > 0 && t > end) t = end - loop + (t - end) % loop;
  var land = -1.0;
  for (final k in keys) {
    if (t >= k.at && (k.ease == StageEase.fall || k.ease == StageEase.arc)) {
      land = t - k.at;
    }
  }
  StageSpot at(StageKey k) =>
      (dx: k.dx, dy: k.dy, turn: k.turn, size: k.size, op: k.op, land: land);
  if (t <= keys.first.at) return at(keys.first);
  for (var i = 1; i < keys.length; i++) {
    final a = keys[i - 1], b = keys[i];
    if (t >= b.at) continue;
    final q = ((t - a.at) / (b.at - a.at)).clamp(0.0, 1.0);
    final s = switch (b.ease) {
      StageEase.smooth => Curves.easeInOutCubic.transform(q),
      StageEase.roll => Curves.easeOutCubic.transform(q),
      _ => q,
    };
    double mix(double x, double y, [double? p]) => x + (y - x) * (p ?? s);
    return (
      dx: mix(a.dx, b.dx),
      dy: switch (b.ease) {
        StageEase.fall => mix(a.dy, b.dy, q * q),
        StageEase.arc => mix(a.dy, b.dy, q) - b.high * 4 * q * (1 - q),
        _ => mix(a.dy, b.dy),
      },
      turn: mix(a.turn, b.turn),
      size: mix(a.size, b.size),
      op: mix(a.op, b.op),
      land: land,
    );
  }
  return at(keys.last);
}

/// 떨어지거나 날아와 닿은 뒤의 작은 튐 (0 ~ 1, [since] 는 닿은 뒤의 초).
double stageBounce(double since) => since < 0 || since > .42
    ? 0
    : since < .26
    ? sin(since / .26 * pi)
    : .35 * sin((since - .26) / .16 * pi);

/// 배경 그림 속 불빛 하나 (자리는 배경 그림의 비율, [r] 은 그림 높이의 비율).
class StageLight {
  const StageLight(
    this.x,
    this.y,
    this.r, {
    this.color = const Color(0xFFFFB766),
    this.a = .34,
  });
  final double x, y, r, a;
  final Color color;
}

/// 배경 그림 속에서 오르는 김.
class StageSteam {
  const StageSteam(this.x, this.y, this.w);
  final double x, y, w;
}

/// 친구들 뒤에 줄이 바뀌어도 그대로 서 있는 장식 (자리는 무대의 비율).
class StagePiece {
  const StagePiece(
    this.id,
    this.x,
    this.y,
    this.w, {
    this.light,
    this.steam = 0,
  });
  final String id;
  final double x, y, w;

  /// 불빛의 높이 (장식 크기의 비율, 가운데가 0). 없으면 불빛 없음.
  final double? light;
  final double steam;
}

/// 장면 하나의 무대 장치. 없으면 정원마다 정해 둔 것([of]).
class StageSet {
  const StageSet({
    this.lights = const [],
    this.steam = const [],
    this.pieces = const [],
    this.front,
    this.dusk = const [0],
    this.dark = const Color(0xFF7480CE),
    this.zoom,
    this.motes = const [0],
    this.sun = false,
    this.frost = false,
    this.rain = const [0],
    this.meteors = const [0],
  });

  /// 줄마다 떨어지는 별똥별의 세기.
  final List<double> meteors;
  double meteorAt(int cut) => meteors[min(cut, meteors.length - 1)];

  /// 한밤의 빛깔.
  static const Color night = Color(0xFF5662B8);

  /// 노을 빛깔 · 저녁 숲의 빛깔.
  static const Color sunset = Color(0xFFFFB890);
  static const Color deep = Color(0xFF434A92);
  static const Color moonlight = Color(0xFFFFEDB0);

  /// 줄마다 내리는 비의 세기 (0 ~ 1). 모자라면 마지막 값.
  final List<double> rain;
  double rainAt(int cut) => rain[min(cut, rain.length - 1)];
  final List<StageLight> lights;
  final List<StageSteam> steam;
  final List<StagePiece> pieces;

  /// 맨 앞에 흐릿하게 걸리는 장식 (assets/art/decor).
  final String? front;

  /// 줄마다 저무는 정도 (0 ~ 1). 모자라면 마지막 값.
  final List<double> dusk;
  final Color dark;

  /// 줄마다 다가가는 크기. 없으면 말하는 친구에게 살짝.
  final List<double>? zoom;

  /// 줄마다 떠오르는 불빛 알갱이의 세기. 모자라면 마지막 값.
  final List<double> motes;

  /// 왼쪽 위에서 드는 햇살 · 추운 곳(눈가루, 입김).
  final bool sun, frost;

  double duskAt(int cut) => dusk[min(cut, dusk.length - 1)];
  double motesAt(int cut) => motes[min(cut, motes.length - 1)];

  static const List<StageLight> onsenLights = [
    StageLight(.7612, .245, .15),
    StageLight(.9335, .275, .15),
    StageLight(.081, .438, .12),
  ];
  static const StageSet onsen = StageSet(
    lights: onsenLights,
    steam: [StageSteam(.165, .35, .055), StageSteam(.225, .36, .05)],
    front: 'ev_onsen_camellia',
    frost: true,
  );

  static StageSet of(String area) => switch (area) {
    'ev_onsen' => onsen,
    'snow_village' ||
    'ev_cocoa' ||
    'hot_spring' => const StageSet(front: 'berry_bush_winter', frost: true),
    'yard' ||
    'pond' ||
    'greenhouse' ||
    'orchard' ||
    'ev_leafy' ||
    'ev_bloom' => const StageSet(front: 'berry_bush', sun: true),
    'ev_rain' => const StageSet(front: 'ev_rain_bells', sun: true),
    'ev_rainbow' => const StageSet(front: 'ev_rainbow_hydrangea'),
    'ev_beach' => const StageSet(front: 'ev_beach_hammock', sun: true),
    'ev_meteor' => const StageSet(front: 'ev_meteor_wishtree'),
    'ev_moon' => const StageSet(front: 'ev_moon_pampas'),
    'ev_harvest' => const StageSet(front: 'ev_harvest_hay', sun: true),
    'ev_camp' => const StageSet(front: 'ev_camp_leaves'),
    'ev_snowfest' => const StageSet(front: 'ev_snowfest_wreath', frost: true),
    'bamboo_garden' => const StageSet(front: 'tea_bushes', sun: true),
    'mushroom_forest' || 'starry_hill' => const StageSet(front: 'berry_bush'),
    _ => const StageSet(sun: true),
  };
}

/// 장면이 시작되고 [at] 초 뒤에 나는 소리.
typedef StageCue = (double, Sfx);

/// 붓: 가장자리가 부드러운 하얀 점 하나를 만들어 두고 색 · 크기만 바꿔 쓴다
/// (매 프레임 흐림 효과를 새로 계산하지 않아 낮은 사양에서도 가볍다).
abstract final class SoftDot {
  static ui.Image? _dot;
  static ui.Image get _image => _dot ??= _make();

  static ui.Image _make() {
    const n = 96.0;
    final rec = ui.PictureRecorder();
    Canvas(rec).drawRect(
      const Rect.fromLTWH(0, 0, n, n),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(n / 2, n / 2),
          n / 2,
          const [
            Color(0xFFFFFFFF),
            Color(0xC4FFFFFF),
            Color(0x66FFFFFF),
            Color(0x1FFFFFFF),
            Color(0x00FFFFFF),
          ],
          const [0, .25, .5, .75, 1],
        ),
    );
    final p = rec.endRecording();
    final img = p.toImageSync(n.toInt(), n.toInt());
    p.dispose();
    return img;
  }

  static void draw(
    Canvas c,
    Offset o,
    double rx,
    double ry,
    Color color,
    double a, {
    bool light = false,
  }) {
    if (a <= .004 || rx <= 0 || ry <= 0) return;
    c.drawImageRect(
      _image,
      const Rect.fromLTWH(0, 0, 96, 96),
      Rect.fromCenter(center: o, width: rx * 2, height: ry * 2),
      Paint()
        ..color = Color.fromRGBO(255, 255, 255, a.clamp(0, 1))
        ..colorFilter = ColorFilter.mode(color, BlendMode.modulate)
        ..blendMode = light ? BlendMode.plus : BlendMode.srcOver
        ..filterQuality = FilterQuality.low,
    );
  }
}

/// 늘 같은 자리에 같은 값을 주는 난수 (0 ~ 1).
double stageRnd(int i, int s) {
  final v = sin(i * 127.1 + s * 311.7) * 43758.5453;
  return v - v.floorToDouble();
}

/// 불빛이 살짝 일렁인다.
double flicker(double t) =>
    .92 + .05 * sin(t * 2.3) + .03 * sin(t * 5.1 + 1.3) + .02 * sin(t * 9.7);

/// 피어오르는 김: ([x], [y]) 에서 폭 [w] 로.
void paintSteam(Canvas c, double t, double x, double y, double w, double a) {
  for (var i = 0; i < 6; i++) {
    final life = 3.4 + 1.2 * stageRnd(i, 7);
    final u = (t / life + stageRnd(i, 3)) % 1;
    final r = w * (.3 + .5 * u);
    SoftDot.draw(
      c,
      Offset(
        x +
            (stageRnd(i, 5) - .5) * w * .9 +
            sin(t * .8 + i * 2 + u * 3) * w * .2,
        y - u * w * 1.7,
      ),
      r,
      r * .86,
      const Color(0xFFFFFFFF),
      a * sin(u * pi),
    );
  }
}

/// 발이 닿을 때 이는 눈가루 · 흙먼지. [since] 는 닿은 뒤의 초.
void paintPuff(
  Canvas c,
  double since,
  Offset foot,
  double size,
  bool frost,
  double power,
) {
  if (since < 0 || since > .6) return;
  final u = since / .6, e = 1 - pow(1 - u, 3).toDouble();
  for (var i = 0; i < 7; i++) {
    final way = (i - 3) / 3;
    final r = size * (.05 + .045 * stageRnd(i, 11)) * (.7 + e * .9);
    SoftDot.draw(
      c,
      foot +
          Offset(
            way * size * (.12 + .26 * e) * power,
            -size * (.03 + .1 * stageRnd(i, 13)) * sin(u * pi) * power,
          ),
      r,
      r * .8,
      frost ? const Color(0xFFFFFFFF) : const Color(0xFFFFF3D6),
      (1 - u) * (frost ? .95 : .42) * power,
    );
  }
}

/// 입김: 입([mouth])에서 [way] 쪽으로 천천히 퍼진다. [since] 는 내쉰 뒤의 초.
void paintBreath(
  Canvas c,
  double since,
  Offset mouth,
  double way,
  double size,
) {
  if (since < 0 || since > 1.5) return;
  for (var i = 0; i < 3; i++) {
    final u = ((since - i * .12) / 1.3).clamp(0.0, 1.0);
    if (u <= 0 || u >= 1) continue;
    final e = 1 - (1 - u) * (1 - u);
    final r = size * (.045 + .085 * e) * (1 - .14 * i);
    SoftDot.draw(
      c,
      mouth +
          Offset(
            way * size * (.05 + .25 * e) * (1 - .2 * i),
            -size * .1 * e * u,
          ),
      r,
      r * .82,
      const Color(0xFFFFFFFF),
      .62 * sin(u * pi),
    );
  }
}

/// 내리는 눈. [near] 는 앞쪽의 크고 흐린 눈, 아니면 뒤쪽의 작은 눈.
void paintSnow(Canvas c, double t, Size s, {required bool near}) {
  final n = near ? 16 : 34;
  for (var i = 0; i < n; i++) {
    final k = near ? 100 + i : i;
    final big = near && i < 5;
    final r = big
        ? 9 + 7 * stageRnd(k, 1)
        : near
        ? 2.6 + 2.2 * stageRnd(k, 1)
        : 1.5 + 1.3 * stageRnd(k, 1);
    final fall =
        (big
            ? 74
            : near
            ? 46
            : 25) *
        (.8 + .4 * stageRnd(k, 2));
    final h = s.height + 60;
    final y = (stageRnd(k, 3) * h + t * fall) % h - 30;
    final x =
        (stageRnd(k, 4) * (s.width + 60) +
                sin(t * .7 + i * 1.7) * (near ? 14 : 8) +
                t * (near ? 7 : 4)) %
            (s.width + 60) -
        30;
    SoftDot.draw(
      c,
      Offset(x, y),
      r,
      r,
      const Color(0xFFFFFFFF),
      big ? .3 : (near ? .95 : .8),
    );
  }
}

/// 장식 그림을 한 번만 흐리게 만들어 둔다 (맨 앞에 걸리는 층).
Future<ui.Image?> softened(String decor) async {
  final path = 'assets/art/decor/$decor.webp';
  if (!ArtRef(path, '').available) return null;
  final stream = AssetImage(path).resolve(ImageConfiguration.empty);
  final done = Completer<ui.Image?>();
  late final ImageStreamListener on;
  on = ImageStreamListener(
    (info, _) {
      const n = 176.0;
      final rec = ui.PictureRecorder();
      final src = info.image;
      Canvas(rec).drawImageRect(
        src,
        Rect.fromLTWH(0, 0, src.width.toDouble(), src.height.toDouble()),
        const Rect.fromLTWH(16, 16, n - 32, n - 32),
        Paint()
          ..filterQuality = FilterQuality.medium
          ..imageFilter = ui.ImageFilter.blur(sigmaX: 4.2, sigmaY: 4.2),
      );
      final p = rec.endRecording();
      final img = p.toImageSync(n.toInt(), n.toInt());
      p.dispose();
      info.dispose();
      stream.removeListener(on);
      if (!done.isCompleted) done.complete(img);
    },
    onError: (_, _) {
      stream.removeListener(on);
      if (!done.isCompleted) done.complete(null);
    },
  );
  stream.addListener(on);
  return done.future;
}

/// 매 프레임 그리는 층 하나.
class StagePaint extends CustomPainter {
  const StagePaint(this.draw);
  final void Function(Canvas c, Size s) draw;

  @override
  void paint(Canvas canvas, Size size) => draw(canvas, size);

  @override
  bool shouldRepaint(StagePaint oldDelegate) => true;

  @override
  bool? hitTest(Offset position) => false;
}

/// 내리는 비와 땅에 번지는 동그란 물결.
void paintRain(Canvas c, double t, Size s, double power) {
  final line = Paint()..strokeCap = StrokeCap.round;
  for (var i = 0; i < 96; i++) {
    if (stageRnd(i, 31) > power) continue;
    final near = i % 4 == 0;
    final len = near ? 20.0 : 12.0, speed = near ? 620.0 : 470.0;
    final h = s.height + 80;
    final y = (stageRnd(i, 32) * h + t * speed) % h - 40;
    final x =
        (stageRnd(i, 33) * (s.width + 90) - y * .10) % (s.width + 60) - 30;
    line
      ..strokeWidth = near ? 2.6 : 1.7
      ..color = Color.fromRGBO(214, 240, 255, near ? .8 : .55);
    c.drawLine(Offset(x, y), Offset(x - len * .10, y + len), line);
  }
  final ring = Paint()..style = PaintingStyle.stroke;
  for (var i = 0; i < 16; i++) {
    if (stageRnd(i, 34) > power) continue;
    final life = 1.1 + .5 * stageRnd(i, 35), q = t / life + stageRnd(i, 36);
    final n = q.floorToDouble().toInt(), u = q % 1;
    final o = Offset(
      s.width * stageRnd(i + n * 7, 37),
      s.height * (.62 + .34 * stageRnd(i + n * 5, 38)),
    );
    ring
      ..strokeWidth = 1.8
      ..color = Color.fromRGBO(255, 255, 255, .6 * (1 - u) * power);
    c.drawOval(
      Rect.fromCenter(center: o, width: 34 * u + 3, height: 13 * u + 1),
      ring,
    );
  }
}

/// 물방울 하나가 [o] 에 떨어져 빛나는 고리로 번진다. [since] 는 닿은 뒤의 초 (떨어지는 동안은 음수).
void paintDrop(Canvas c, double since, Offset o, double w) {
  if (since < -.45 || since > .9) return;
  if (since < 0) {
    final q = (since + .45) / .45, r = w * .018;
    final p = o - Offset(0, w * .62 * (1 - q * q));
    final path = Path()
      ..moveTo(p.dx, p.dy - r * 2.3)
      ..cubicTo(
        p.dx + r * .4,
        p.dy - r * 1.2,
        p.dx + r,
        p.dy - r * .6,
        p.dx + r,
        p.dy,
      )
      ..arcToPoint(Offset(p.dx - r, p.dy), radius: Radius.circular(r))
      ..cubicTo(
        p.dx - r,
        p.dy - r * .6,
        p.dx - r * .4,
        p.dy - r * 1.2,
        p.dx,
        p.dy - r * 2.3,
      );
    c.drawPath(path, Paint()..color = const Color(0xF2A6DEFA));
    return;
  }
  final u = since / .9, e = 1 - pow(1 - u, 3).toDouble();
  SoftDot.draw(
    c,
    o,
    w * .16,
    w * .16,
    const Color(0xFFFFF0B0),
    .8 * (1 - u),
    light: true,
  );
  final ring = Paint()..style = PaintingStyle.stroke;
  for (final k in const [1.0, .6]) {
    ring
      ..strokeWidth = w * .008 * (1 - u) + 1
      ..color = Color.fromRGBO(255, 255, 255, .95 * (1 - u));
    c.drawOval(
      Rect.fromCenter(
        center: o,
        width: w * .34 * e * k,
        height: w * .15 * e * k,
      ),
      ring,
    );
  }
  for (var i = 0; i < 5; i++) {
    final d = (i - 2) * w * .036 * (.4 + e);
    c.drawCircle(
      o +
          Offset(
            d,
            -w * .10 * sin(min(1, u * 1.5) * pi) * (1 - .18 * (i - 2).abs()),
          ),
      w * .009 * (1 - u) + .4,
      Paint()..color = Color.fromRGBO(190, 232, 255, 1 - u),
    );
  }
}

/// 황금빛 별똥별: 오른쪽 위에서 왼쪽 아래로 꼬리를 끌며 떨어진다. [power] 0 ~ 1.
void paintMeteors(
  Canvas c,
  double t,
  Size s,
  double power, {
  double band = .52,
}) {
  for (var i = 0; i < 16; i++) {
    if (i / 16 >= power) continue;
    final gap = 1.5 + 1.9 * stageRnd(i, 41), q = t / gap + stageRnd(i, 42);
    final n = q.floor(), go = (q - n) * gap / 1.05;
    if (go > 1) continue;
    final near = i % 3 == 0;
    final x0 = s.width * (.25 + 1.0 * stageRnd(i + n * 13, 43));
    final y0 = s.height * band * (-.10 + .62 * stageRnd(i + n * 7, 44));
    final far = s.width * (near ? .62 : .42);
    final head = Offset(x0 - far * go, y0 + far * .52 * go);
    final tail = s.width * (near ? .32 : .20) * sin(min(1, go * 1.6) * pi / 2);
    final a = (sin(go * pi) * 1.35).clamp(0.0, 1.0);
    final end = head + const Offset(.887, -.461) * tail;
    for (final (wide, color) in [
      (near ? 7.0 : 4.6, Color.fromRGBO(255, 168, 46, .55 * a)),
      (near ? 3.6 : 2.4, Color.fromRGBO(255, 222, 110, a)),
    ]) {
      c.drawLine(
        head,
        end,
        Paint()
          ..strokeCap = StrokeCap.round
          ..strokeWidth = wide
          ..shader = ui.Gradient.linear(head, end, [
            color,
            const Color(0x00FFB23E),
          ]),
      );
    }
    final r = near ? 15.0 : 10.0;
    SoftDot.draw(c, head, r, r, const Color(0xFFFFB636), .9 * a);
    SoftDot.draw(c, head, r * .42, r * .42, const Color(0xFFFFFBE0), a);
  }
}
