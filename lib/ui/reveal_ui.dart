// 여행 가방 열기 · 사진 카드 뒤집기 (D-338). 결과는 이미 정해져 있고(확률 없음), 여는 맛만 더한다.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/photo_cards.dart';
import '../game/trips.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'cards_ui.dart';
import 'trip_ui.dart';
import 'widgets/confetti.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';

const _ink = Color(0xFF5A3D1C);
const _outline = Color(0xFF5A3A1E);

/// 등급마다 새어 나오는 빛 (일반 · 반짝 · 황금 · 무지개).
const List<Color> gradeGlow = [
  Color(0xFFFFF0C2),
  Color(0xFF9FD4FF),
  Color(0xFFFFD34D),
  Color(0xFFFFA6D8),
];

const List<Color> _rainbow = [
  Color(0xFFFF9AA2),
  Color(0xFFFFD59A),
  Color(0xFFFFF59A),
  Color(0xFFA8E6A1),
  Color(0xFF9AD0FF),
  Color(0xFFC9A7F5),
];

double _seg(double t, double a, double b, [Curve c = Curves.linear]) =>
    c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

Future<T?> _openStage<T>(BuildContext context, Widget child) =>
    showGeneralDialog<T>(
      context: context,
      barrierDismissible: false,
      barrierColor: const Color(0xE61E1A14),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (ctx, _, _) =>
          Material(type: MaterialType.transparency, child: child),
      transitionBuilder: (ctx, a, _, child) =>
          FadeTransition(opacity: a, child: child),
    );

/// 곧 나올 그림을 같은 크기로 미리 읽어 둔다 (나오는 순간 빈칸이 보이지 않게).
Widget _warm(List<(ArtRef, double)> arts, {List<Widget> more = const []}) =>
    Offstage(
      child: Stack(
        children: [
          for (final (a, s) in arts) ArtImage(a, size: s),
          FilledButton(onPressed: () {}, child: const SizedBox()),
          ...more,
        ],
      ),
    );

/// 뒤가 비치지 않는 무대 (정원 완성, D-393): 무대가 다 켜지면 뒤의 홈 화면은 그리지도 움직이지도 않는다.
/// 비치는 무대에서는 가려진 홈까지 매 프레임 그려 느린 폰이 버벅였다.
Future<T?> openSolidStage<T>(BuildContext context, Widget child) =>
    Navigator.of(context, rootNavigator: true).push<T>(
      PageRouteBuilder<T>(
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 260),
        pageBuilder: (_, _, _) =>
            Material(color: const Color(0xFF2B271F), child: child),
        transitionsBuilder: (_, a, _, child) =>
            FadeTransition(opacity: a, child: child),
      ),
    );

/// 무대 뒤에서 도는 빛살.
class StageRays extends StatelessWidget {
  const StageRays({super.key, required this.color, required this.size});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => _Rays(color: color, size: size);
}

/// 뒤에서 도는 빛살.
class _Rays extends StatefulWidget {
  const _Rays({required this.color, required this.size, this.rainbow = false});
  final Color color;
  final double size;
  final bool rainbow;
  @override
  State<_Rays> createState() => _RaysState();
}

class _RaysState extends State<_Rays> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 24),
  )..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // 바깥도 따로: 빛이 돌 때 무대의 다른 것까지 다시 그리지 않게 (D-403)
    child: RepaintBoundary(
      child: RotationTransition(
        turns: _c,
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: _RaysPainter(widget.color, widget.rainbow),
          ),
        ),
      ),
    ),
  );
}

class _RaysPainter extends CustomPainter {
  _RaysPainter(this.color, this.rainbow);
  final Color color;
  final bool rainbow;
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero), r = size.width / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
      c,
      r * 0.8,
      Paint()
        ..shader = RadialGradient(
          colors: [
            color.withValues(alpha: 0.55),
            color.withValues(alpha: 0.18),
            color.withValues(alpha: 0),
          ],
          stops: const [0, 0.55, 1],
        ).createShader(Rect.fromCircle(center: c, radius: r * 0.8)),
    );
    const n = 12;
    for (var i = 0; i < n; i++) {
      final a = i / n * 2 * pi;
      final k = i.isEven ? 0.12 : 0.07;
      final col = rainbow ? _rainbow[i % _rainbow.length] : color;
      canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy)
          ..lineTo(c.dx + r * cos(a - k), c.dy + r * sin(a - k))
          ..lineTo(c.dx + r * cos(a + k), c.dy + r * sin(a + k))
          ..close(),
        Paint()
          ..shader = RadialGradient(
            colors: [col.withValues(alpha: 0.5), col.withValues(alpha: 0)],
          ).createShader(rect),
      );
    }
  }

  @override
  bool shouldRepaint(_RaysPainter old) =>
      old.color != color || old.rainbow != rainbow;
}

/// 어두운 바탕 위 한 줄 안내 (숨 쉬듯 깜빡).
class _Hint extends StatefulWidget {
  const _Hint(this.text);
  final String text;
  @override
  State<_Hint> createState() => _HintState();
}

class _HintState extends State<_Hint> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: FadeTransition(
      opacity: Tween(begin: 0.55, end: 1.0).animate(_c),
      child: FitLine.oneLine(
        widget.text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 19,
          color: Colors.white,
          shadows: [
            Shadow(
              color: Color(0xAA000000),
              blurRadius: 4,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
    ),
  );
}

// ------------------------------------------------------------------ 여행 가방

/// 여행에서 돌아온 친구가 가방을 내려놓는다. 톡 누르면 선물이 튀어나오고, 엽서는 칸에 붙는다.
/// [more] 면 '받고 다른 친구 보내기' 를 함께 두고, 그걸 누르면 true (D-405).
Future<bool> showTripReturn(
  BuildContext context,
  TripResult r,
  List<Postcard> postcards, {
  bool more = false,
}) async =>
    await _openStage<bool>(
      context,
      TripReturnStage(result: r, postcards: postcards, more: more),
    ) ??
    false;

class TripReturnStage extends StatefulWidget {
  const TripReturnStage({
    super.key,
    required this.result,
    required this.postcards,
    this.more = false,
  });
  final TripResult result;
  final bool more;

  /// 이 여행지에 모인 엽서 (방금 받은 것까지). 카드가 되었으면 그 4장.
  final List<Postcard> postcards;
  @override
  State<TripReturnStage> createState() => _TripReturnStageState();
}

class _Loot {
  const _Loot(this.icon, this.label, {this.count = 0, this.format});
  final String icon;
  final String label;
  final double count;
  final String Function(double v)? format;
  String at(double t) => format == null ? label : format!(count * t);
}

class _TripReturnStageState extends State<TripReturnStage>
    with TickerProviderStateMixin {
  TripResult get r => widget.result;
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  )..forward();
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  )..repeat();
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 620),
  );
  late final _loot = AnimationController(vsync: this);
  late final _card = AnimationController(vsync: this);
  int _phase = 0; // 0 들어옴 · 1 누르기를 기다림 · 2 열리는 중 · 3 끝
  final _heard = <int>{};

  late final List<_Loot> _items = [
    if (r.got.coins > 0)
      _Loot('coin', '', count: r.got.coins, format: (v) => fmt(v)),
    if (r.got.stars > 0)
      _Loot(
        'star',
        '',
        count: r.got.stars + 0.0,
        format: (v) => '+${v.round()}',
      ),
    if (r.got.energy > 0)
      _Loot(
        'energy',
        '',
        count: r.got.energy + 0.0,
        format: (v) => '+${v.round()}',
      ),
    if (r.got.gems > 0)
      _Loot(
        'diamond',
        '',
        count: r.got.gems + 0.0,
        format: (v) => '+${v.round()}',
      ),
    if (r.got.xp > 0)
      _Loot('xp', '', count: r.got.xp + 0.0, format: (v) => '+${v.round()}'),
    if (!r.recalled) _Loot('heart', '+${Trips.hearts}'),
    if (r.firstRecorded) _Loot(tripBookIcon, tr('trip.bookPlus')),
  ];
  int get _fresh => min(r.got.postcards, widget.postcards.length);

  // 선물 하나에 260ms 씩 차례로, 엽서 한 장에 1300ms
  static const _step = 260.0, _fly = 620.0, _pc = 1300.0;
  double get _lootMs => _step * max(0, _items.length - 1) + _fly;

  @override
  void initState() {
    super.initState();
    _loot.duration = Duration(milliseconds: _lootMs.round());
    _card.duration = Duration(milliseconds: (_pc * max(1, _fresh)).round());
    _in.addStatusListener((s) {
      if (s == AnimationStatus.completed && _phase == 0) {
        setState(() => _phase = 1);
      }
    });
    _loot.addListener(_lootSounds);
    _card.addListener(_cardSounds);
    _loot.addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      if (_fresh > 0) {
        sfx(Sfx.open);
        _card.forward();
      } else {
        setState(() => _phase = 3);
      }
    });
    _card.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _phase = 3);
    });
  }

  @override
  void dispose() {
    for (final c in [_in, _idle, _shake, _loot, _card]) {
      c.dispose();
    }
    super.dispose();
  }

  void _lootSounds() {
    final ms = _loot.value * _lootMs;
    for (var i = 0; i < _items.length; i++) {
      if (ms >= i * _step + _fly * 0.8 && _heard.add(i)) {
        sfx(_items[i].icon == 'coin' ? Sfx.coin : Sfx.deliver);
        haptic(Haptic.tap);
      }
    }
  }

  void _cardSounds() {
    for (var i = 0; i < _fresh; i++) {
      if (_card.value * _pc * _fresh >= i * _pc + _pc * 0.9 &&
          _heard.add(100 + i)) {
        sfx(Sfx.place);
        haptic(Haptic.big);
      }
    }
  }

  Future<void> _tap() async {
    switch (_phase) {
      case 0:
        _in.value = 1;
        setState(() => _phase = 1);
      case 1:
        setState(() => _phase = 2);
        sfx(Sfx.tap);
        haptic(Haptic.tap);
        for (var i = 1; i < 3; i++) {
          Future.delayed(Duration(milliseconds: 190 * i), () {
            if (mounted) haptic(Haptic.tap);
          });
        }
        await _shake.forward();
        if (!mounted) return;
        sfx(r.recalled ? Sfx.open : Sfx.unlock);
        haptic(Haptic.double);
        _loot.forward();
      case 2:
        // 서두르는 사람은 한 번 더 누르면 바로 끝까지
        if (_loot.isAnimating) {
          _loot.value = 1;
        } else if (_card.isAnimating) {
          _card.value = 1;
        }
    }
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: _tap,
    child: SafeArea(
      child: LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth, h = box.maxHeight;
          final small = h < 700;
          final friend = small ? 150.0 : 180.0;
          final bag = small ? 118.0 : 140.0;
          final cards =
              _fresh > 0 || widget.postcards.isNotEmpty && r.got.postcards > 0;
          // 리본 · 말풍선 · 친구 · 선물 · 버튼을 한 덩어리로 화면 가운데에.
          // 버튼은 다른 창처럼 내용 바로 아래 (바닥에 따로 떨어지지 않게)
          final above = _ribbonH + _bubbleH + friend;
          final gap = small ? 12.0 : 22.0;
          final below = gap + _tileH + (cards ? 68 : 0) + gap + _buttonH;
          final ground = max(0.0, (h - above - below) / 2) + above;
          final shelf = ground + gap;
          final buttonTop = ground + below - _buttonH;
          return AnimatedBuilder(
            animation: Listenable.merge([_in, _idle, _shake, _loot, _card]),
            builder: (context, _) {
              // 친구: 왼쪽에서 폴짝폴짝 들어온다
              final a = _seg(_in.value, 0, 0.75, Curves.easeOut);
              final hop = (sin(a * pi * 3)).abs() * 26 * (1 - a * 0.4);
              final fx = -friend + (w * 0.33 + friend / 2) * a - 0;
              final bagX = w * 0.70;
              final bagIn = _seg(_in.value, 0.55, 1, Curves.bounceOut);
              final open = _phase >= 2 && _loot.value > 0 || _phase == 3;
              final sh = _shake.isAnimating
                  ? sin(_shake.value * pi * 10) * 0.13 * (0.4 + _shake.value)
                  : 0.0;
              final breathe = _phase == 1 ? sin(_idle.value * 2 * pi) : 0.0;
              final pop = open
                  ? sin(_seg(_loot.value * _lootMs, 0, 320) * pi) * 0.25
                  : 0.0;
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  _warm(
                    [
                      (
                        tripFriendArt(
                          r.trip.friend,
                          r.trip.look,
                          pose: 'happy',
                        ),
                        friend,
                      ),
                      for (final it in _items) (Art.icon(it.icon), 42),
                      (Art.icon('sparkle'), 18),
                    ],
                    more: [
                      for (final p in widget.postcards)
                        _MiniPostcard(
                          card: p,
                          dest: r.trip.dest,
                          width: 66,
                          height: 52,
                        ),
                    ],
                  ),
                  if (open)
                    Positioned(
                      left: bagX - w * 0.6,
                      top: ground - bag * 0.6 - w * 0.6,
                      child: Opacity(
                        opacity: _seg(_loot.value * _lootMs, 0, 260),
                        child: _Rays(color: gradeGlow[2], size: w * 1.2),
                      ),
                    ),
                  Positioned(
                    left: 0,
                    right: 0,
                    top: ground - above,
                    child: Center(
                      child: GameRibbon(
                        gold: true,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            tr(
                              r.recalled
                                  ? 'trip.recalledTitle'
                                  : 'trip.backTitle',
                            ),
                            maxLines: 1,
                          ),
                        ),
                      ),
                    ),
                  ),
                  // 말풍선: 친구가 여행 이야기를 한 줄
                  Positioned(
                    left: 24,
                    right: 24,
                    bottom: h - ground + friend * 0.98 + 10,
                    child: Opacity(
                      opacity: _seg(_in.value, 0.7, 1),
                      child: _Bubble(
                        tail: w * 0.33 - 24,
                        child: ProseText(
                          tripDiary(r),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 17,
                            height: 1.35,
                            color: _ink,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Positioned(
                    left: fx,
                    top: ground - friend - hop,
                    child: ArtImage(
                      tripFriendArt(
                        r.trip.friend,
                        r.trip.look,
                        pose: open ? 'happy' : 'wave',
                      ),
                      size: friend,
                    ),
                  ),
                  Positioned(
                    left: bagX - bag / 2,
                    top:
                        ground -
                        bag -
                        (1 - bagIn) * 160 -
                        breathe * 2 -
                        (open ? 0 : 0),
                    child: Opacity(
                      opacity: _seg(_in.value, 0.5, 0.6),
                      child: Transform.rotate(
                        angle: sh,
                        alignment: Alignment.bottomCenter,
                        child: Transform.scale(
                          scaleX: 1 + pop * 0.8 + breathe * 0.015,
                          scaleY: 1 - pop * 0.5 - breathe * 0.015,
                          alignment: Alignment.bottomCenter,
                          child: ArtImage(Art.icon(tripIcon), size: bag),
                        ),
                      ),
                    ),
                  ),
                  if (_phase == 1)
                    Positioned(
                      left: 20,
                      right: 20,
                      top: shelf + 10,
                      child: _Hint(tr('trip.openBag')),
                    ),
                  if (open) ...[
                    ..._burst(Offset(bagX, ground - bag * 0.75)),
                    ..._lootTiles(w, shelf, Offset(bagX, ground - bag * 0.75)),
                    if (cards)
                      ..._postcardRow(
                        w,
                        shelf + _tileH + 16,
                        Offset(bagX, ground - bag * 0.75),
                        ground - friend * 0.5,
                      ),
                  ],
                  if (_phase == 3)
                    Positioned(
                      left: 24,
                      right: 24,
                      top: buttonTop,
                      child: _RiseIn(
                        // 엽서로 카드를 만드는 날에는 카드가 먼저 (D-405)
                        child: !widget.more || r.card != null
                            ? _MainButton(
                                label: tr(
                                  r.card != null ? 'card.make' : 'trip.take',
                                ),
                                onTap: () => Navigator.pop(context),
                              )
                            : Row(
                                children: [
                                  SizedBox(
                                    width: 104,
                                    height: _buttonH,
                                    child: OutlinedButton(
                                      style: framedButton(
                                        OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                          ),
                                        ),
                                        'button_white',
                                      ),
                                      onPressed: () => Navigator.pop(context),
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: IconText(
                                          tr('trip.take'),
                                          maxLines: 1,
                                          style: const TextStyle(
                                            fontSize: 18,
                                            color: _outline,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: SizedBox(
                                      height: _buttonH,
                                      child: FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(context, true),
                                        child: FittedBox(
                                          fit: BoxFit.scaleDown,
                                          child: IconText(
                                            tr('trip.takeMore'),
                                            maxLines: 1,
                                            style: const TextStyle(
                                              fontSize: 18,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                ],
              );
            },
          );
        },
      ),
    ),
  );

  /// 가방에서 튀는 작은 반짝이 · 코인.
  List<Widget> _burst(Offset from) {
    final ms = _loot.value * _lootMs;
    final t = ms / 900;
    if (t >= 1 || _phase == 3) return const [];
    final rng = Random(5);
    final icon = _items.isEmpty ? 'sparkle' : _items.first.icon;
    return [
      for (var i = 0; i < 16; i++)
        () {
          final a = -pi / 2 + (rng.nextDouble() - 0.5) * 2.1;
          final v = 210 + rng.nextDouble() * 170;
          final x = from.dx + cos(a) * v * t;
          final y = from.dy + sin(a) * v * t + 330 * t * t;
          final s = i.isEven ? 24.0 : 18.0;
          return Positioned(
            left: x - s / 2,
            top: y - s / 2,
            child: IgnorePointer(
              child: Opacity(
                opacity: (1 - _seg(t, 0.6, 1)).clamp(0, 1),
                child: Transform.rotate(
                  angle: t * 6 * (i.isEven ? 1 : -1),
                  child: ArtImage(
                    Art.icon(i.isEven ? icon : 'sparkle'),
                    size: s,
                  ),
                ),
              ),
            ),
          );
        }(),
    ];
  }

  List<Widget> _lootTiles(double w, double top, Offset from) {
    const gap = 10.0, th = _tileH;
    final n = _items.length;
    // 네 칸이면 좁은 화면에서도 버튼 폭 안에 들어오게
    final tw = min(82.0, (w - 48 - (n - 1) * gap) / max(1, n));
    final x0 = (w - n * tw - (n - 1) * gap) / 2;
    final ms = _loot.value * _lootMs;
    return [
      for (var i = 0; i < n; i++)
        () {
          final t = _phase == 3 ? 1.0 : _seg(ms, i * _step, i * _step + _fly);
          if (t <= 0) return const SizedBox.shrink();
          final m = Curves.easeInOut.transform(t);
          final to = Offset(x0 + i * (tw + gap) + tw / 2, top + th / 2);
          final p = Offset.lerp(from, to, m)! - Offset(0, sin(m * pi) * 90);
          final land = _seg(t, 0.8, 1);
          final s = 0.25 + 0.75 * m + sin(land * pi) * 0.14;
          return Positioned(
            left: p.dx - tw / 2,
            top: p.dy - th / 2,
            width: tw,
            height: th,
            child: Transform.scale(
              scale: s,
              child: Transform.rotate(
                angle: (1 - m) * (i.isEven ? -1.4 : 1.4),
                child: _LootTile(_items[i], land),
              ),
            ),
          );
        }(),
    ];
  }

  /// 엽서 칸 4개. 새 엽서는 크게 보였다가 자기 칸에 쿵 붙는다.
  List<Widget> _postcardRow(double w, double top, Offset from, double cy) {
    final slots = Trips.postcardsPerCard;
    const sw = 66.0, sh = 52.0, gap = 9.0;
    final x0 = (w - slots * sw - (slots - 1) * gap) / 2;
    final have = widget.postcards;
    final old = have.length - _fresh;
    final ms = _card.value * _pc * max(1, _fresh);
    final show = _seg(_loot.value, 0.7, 1);
    Offset at(int i) => Offset(x0 + i * (sw + gap) + sw / 2, top + sh / 2);
    return [
      for (var i = 0; i < slots; i++)
        Positioned(
          left: at(i).dx - sw / 2,
          top: at(i).dy - sh / 2,
          child: Opacity(
            opacity: show,
            child: _MiniPostcard(
              card: i < old ? have[i] : null,
              dest: r.trip.dest,
              width: sw,
              height: sh,
            ),
          ),
        ),
      for (var k = 0; k < _fresh; k++)
        () {
          final t = _phase == 3 ? 1.0 : _seg(ms, k * _pc, (k + 1) * _pc);
          if (t <= 0) return const SizedBox.shrink();
          final out = _seg(t, 0, 0.32, Curves.easeOutBack);
          final back = _seg(t, 0.68, 0.92, Curves.easeInCubic);
          final hit = _seg(t, 0.92, 1);
          final mid = Offset(w / 2, cy);
          final p = back > 0
              ? Offset.lerp(mid, at(old + k), back)!
              : Offset.lerp(from, mid, out)!;
          final big = 0.2 + 2.9 * out;
          final s = back > 0 ? 3.1 + (1 - 3.1) * back : big;
          return Positioned(
            left: p.dx - sw / 2,
            top: p.dy - sh / 2,
            child: IgnorePointer(
              child: Transform.scale(
                scale: s + sin(hit * pi) * 0.22,
                child: Transform.rotate(
                  angle: (1 - out) * 3 - 0.06 * (1 - back),
                  child: _MiniPostcard(
                    card: have[old + k],
                    dest: r.trip.dest,
                    width: sw,
                    height: sh,
                  ),
                ),
              ),
            ),
          );
        }(),
    ];
  }
}

/// 두 장면이 같이 쓰는 높이: 버튼은 새 구역 창 · 레벨업 창과 같은 56 (D-338).
const _ribbonH = 62.0, _bubbleH = 112.0, _tileH = 88.0;
const _infoH = 104.0, _buttonH = 56.0;

/// 장면 아래 큰 버튼 하나 (다른 창과 같은 크기).
class _MainButton extends StatelessWidget {
  const _MainButton({required this.label, required this.onTap});
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    height: _buttonH,
    child: FilledButton(
      onPressed: onTap,
      child: IconText(label, style: const TextStyle(fontSize: 19)),
    ),
  );
}

class _LootTile extends StatelessWidget {
  const _LootTile(this.item, this.t);
  final _Loot item;
  final double t;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(5, 8, 5, 6),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF9EA),
      borderRadius: BorderRadius.circular(18),
      border: Border.all(color: _outline, width: 2.5),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        ArtImage(Art.icon(item.icon), size: 42),
        FitLine.oneLine(
          item.at(t),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 17, color: _ink, height: 1.1),
        ),
      ],
    ),
  );
}

/// 작은 엽서 한 장 (여행지 배경 + 친구 + 우표). [card] 가 없으면 빈 칸.
class _MiniPostcard extends StatelessWidget {
  const _MiniPostcard({
    required this.card,
    required this.dest,
    required this.width,
    required this.height,
  });
  final Postcard? card;
  final String dest;
  final double width, height;
  @override
  Widget build(BuildContext context) {
    final c = card;
    if (c == null) {
      return Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: const Color(0x22FFFFFF),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: const Color(0x66FFFFFF), width: 1.5),
        ),
      );
    }
    final bg = Art.areaBackground(Garden.byId(dest));
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(3),
        boxShadow: const [
          BoxShadow(
            color: Color(0x55000000),
            blurRadius: 4,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (bg.available)
              Image.asset(
                bg.path,
                fit: BoxFit.cover,
                alignment: const Alignment(0, 0.4),
                cacheWidth: 480,
              ),
            Align(
              alignment: const Alignment(-0.2, 1.4),
              child: ArtImage(
                tripFriendArt(c.friend, c.look, pose: 'wave'),
                size: height * 0.86,
              ),
            ),
            Positioned(
              right: 1,
              top: 1,
              child: ArtImage(Art.icon('stamp'), size: height * 0.3),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  const _Bubble({required this.child, required this.tail});
  final Widget child;
  final double tail;
  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: _BubblePainter(tail),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      child: child,
    ),
  );
}

class _BubblePainter extends CustomPainter {
  _BubblePainter(this.tail);
  final double tail;
  @override
  void paint(Canvas canvas, Size s) {
    final b = s.height - 12;
    final body = Path()
      ..addRRect(RRect.fromLTRBR(0, 0, s.width, b, const Radius.circular(18)));
    final t = Path()
      ..moveTo(tail - 9, b - 2)
      ..lineTo(tail + 9, b - 2)
      ..lineTo(tail - 1, s.height)
      ..close();
    final p = Path.combine(PathOperation.union, body, t);
    canvas.drawPath(p, Paint()..color = const Color(0xFFFFF9EA));
    canvas.drawPath(
      p,
      Paint()
        ..color = _outline
        ..style = PaintingStyle.stroke
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = 2.5,
    );
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.tail != tail;
}

/// 아래에서 살짝 올라오며 나타난다.
class _RiseIn extends StatelessWidget {
  const _RiseIn({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 320),
    curve: Curves.easeOutBack,
    child: child,
    builder: (_, t, c) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.translate(offset: Offset(0, 30 * (1 - t)), child: c),
    ),
  );
}

// ------------------------------------------------------------------ 사진 카드

/// ? 카드를 눌러 뒤집는다. 등급은 뒤에서 새는 빛으로만 살짝 보인다.
/// [used] 가 있으면(여행 엽서 4장) 먼저 추억 점수를 하나씩 세며 카드로 모인다.
Future<void> showCardOpening(
  BuildContext context,
  PhotoCard card, {
  int count = 1,
  required Map<String, int> owned,
  String? source,
  List<Postcard> used = const [],
  String? dest,
  VoidCallback? onAlbum,
  List<Widget> Function(BuildContext ctx)? extraActions,
}) => _openStage<void>(
  context,
  CardOpeningStage(
    card: card,
    count: count,
    owned: owned,
    source: source,
    used: used,
    dest: dest,
    onAlbum: onAlbum,
    extraActions: extraActions,
  ),
);

enum _Step { gather, rise, back, flip, done }

class CardOpeningStage extends StatefulWidget {
  const CardOpeningStage({
    super.key,
    required this.card,
    this.count = 1,
    required this.owned,
    this.source,
    this.used = const [],
    this.dest,
    this.onAlbum,
    this.extraActions,
  });
  final PhotoCard card;
  final int count;
  final Map<String, int> owned;
  final String? source;
  final List<Postcard> used;
  final String? dest;
  final VoidCallback? onAlbum;
  final List<Widget> Function(BuildContext ctx)? extraActions;
  @override
  State<CardOpeningStage> createState() => _CardOpeningStageState();
}

class _CardOpeningStageState extends State<CardOpeningStage>
    with TickerProviderStateMixin {
  late _Step _step = widget.used.isEmpty ? _Step.rise : _Step.gather;
  int get g => widget.card.grade.index;
  Color get glow => gradeGlow[g];

  static const _gatherMs = 2900.0;
  late final _gather = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _gatherMs.round()),
  );
  late final _rise = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 520),
  );
  late final _flip = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: const [900, 1200, 1500, 1800][g]),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1700),
  )..repeat();
  late final _tilt = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  Offset _lean = Offset.zero, _leanFrom = Offset.zero;
  final _heard = <int>{};

  // 추억 점수 세 줄 (친구 · 옷 · 인기 주간)
  late final List<(String, int)> _lines = () {
    final u = widget.used;
    final fr = {for (final p in u) p.friend}.length;
    final lk = {for (final p in u) p.look}.length;
    final pop = u.where((p) => p.popular).length;
    return [
      (tr('trip.score.friends', {'n': fr}), fr - 1),
      (tr('trip.score.looks', {'n': lk}), lk - 1),
      (tr('trip.score.popular', {'n': pop}), pop),
    ];
  }();

  @override
  void initState() {
    super.initState();
    _gather.addListener(_gatherSounds);
    _gather.addStatusListener((s) {
      if (s != AnimationStatus.completed) return;
      setState(() => _step = _Step.rise);
      _rise.forward();
    });
    _rise.addStatusListener((s) {
      if (s == AnimationStatus.completed) setState(() => _step = _Step.back);
    });
    _flip.addStatusListener((s) {
      if (s == AnimationStatus.completed) _landed();
    });
    _tilt.addListener(
      () => setState(
        () => _lean = Offset.lerp(
          _leanFrom,
          Offset.zero,
          Curves.easeOutBack.transform(_tilt.value),
        )!,
      ),
    );
    _step == _Step.gather ? _gather.forward() : _rise.forward();
  }

  @override
  void dispose() {
    for (final c in [_gather, _rise, _flip, _idle, _tilt]) {
      c.dispose();
    }
    super.dispose();
  }

  void _gatherSounds() {
    final ms = _gather.value * _gatherMs;
    const tones = [Sfx.merge3, Sfx.merge4, Sfx.merge5];
    for (var i = 0; i < 3; i++) {
      if (ms >= 560 + i * 430 && _heard.add(i)) {
        sfx(tones[i]);
        haptic(Haptic.tap);
      }
    }
    if (ms >= 2480 && _heard.add(9)) {
      sfx(Sfx.open);
      haptic(Haptic.big);
    }
  }

  void _turn() {
    if (_step != _Step.back) return;
    sfx(Sfx.tap);
    haptic(Haptic.tap);
    setState(() => _step = _Step.flip);
    _flip.forward();
  }

  void _landed() {
    sfx(g >= 1 ? Sfx.cardShine : Sfx.unlock);
    haptic(g >= 2 ? Haptic.double : Haptic.big);
    setState(() => _step = _Step.done);
  }

  void _tapAll() {
    switch (_step) {
      case _Step.gather:
        _gather.value = 1;
      case _Step.back:
        _turn();
      case _Step.rise || _Step.flip || _Step.done:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final pad = MediaQuery.paddingOf(context);
      final small = h < 700;
      final cardW = min(210.0, h * 0.27);
      // 리본 · 카드 · 설명 · 버튼을 한 덩어리로 가운데에
      final cardH = cardW * 1.2;
      final gap = small ? 12.0 : 20.0;
      final links =
          (widget.onAlbum != null ? 44.0 : 0) +
          (widget.extraActions != null ? 44.0 : 0);
      final all = _ribbonH + gap + cardH + gap + _infoH + 12 + _buttonH + links;
      final cy =
          pad.top +
          max(4.0, (h - pad.vertical - all) / 2) +
          _ribbonH +
          gap +
          cardH / 2;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tapAll,
        child: AnimatedBuilder(
          animation: Listenable.merge([_gather, _rise, _flip, _idle]),
          builder: (context, _) => Stack(
            clipBehavior: Clip.none,
            children: [
              _warm(
                const [],
                more: [
                  PhotoCardView(
                    card: widget.card,
                    count: widget.count,
                    width: cardW,
                  ),
                  GameRibbon(gold: g >= 2, child: const SizedBox()),
                ],
              ),
              ..._light(w, cy, cardW),
              if (_step == _Step.gather) ..._gatherView(w, h, cy, cardW),
              if (_step != _Step.gather) _cardView(w, cy, cardW),
              if (_step == _Step.back)
                Positioned(
                  left: 20,
                  right: 20,
                  top: cy + cardW * 0.98,
                  child: _Hint(tr('card.flip')),
                ),
              if (_step == _Step.done)
                ..._doneView(w, cy - cardH / 2, cy + cardH / 2, gap),
            ],
          ),
        ),
      );
    },
  );

  /// 카드 뒤 빛: 봉투가 뜯길수록 · 카드가 나올수록 세진다.
  List<Widget> _light(double w, double cy, double cw) {
    final k = switch (_step) {
      _Step.gather => 0.0,
      _Step.rise => 0.6 * _rise.value,
      _Step.back => 0.6 + 0.1 * sin(_idle.value * 2 * pi),
      _Step.flip => 0.7 * (1 - _flip.value) + _flip.value,
      _Step.done => 1.0,
    };
    if (k <= 0) return const [];
    final s = w * (g >= 2 ? 1.9 : 1.6) * (0.7 + 0.3 * k);
    return [
      Positioned(
        left: w / 2 - s / 2,
        top: cy - s / 2,
        child: Opacity(
          opacity: k.clamp(0, 1),
          child: _Rays(color: glow, size: s, rainbow: g == 3),
        ),
      ),
    ];
  }

  List<Widget> _gatherView(double w, double h, double cy, double cw) {
    final ms = _gather.value * _gatherMs;
    final u = widget.used;
    final shown = [
      for (var i = 0; i < 3; i++) _seg(ms, 500 + i * 430, 740 + i * 430),
    ];
    var pts = 0.0;
    for (var i = 0; i < 3; i++) {
      pts += _lines[i].$2 * shown[i];
    }
    final suck = _seg(ms, 2200, 2650, Curves.easeInCubic);
    final flash = sin(_seg(ms, 2450, 2900) * pi);
    const pw = 128.0, ph = 100.0;
    return [
      Positioned(
        left: 12,
        right: 12,
        top: cy - ph * 1.75 - 44,
        child: Opacity(
          opacity: 1 - suck,
          child: FitLine.oneLine(
            tr('card.src.trip'),
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 21, color: Colors.white),
          ),
        ),
      ),
      for (var i = 0; i < u.length; i++)
        () {
          final a = _seg(ms, i * 90.0, i * 90.0 + 420, Curves.easeOutBack);
          final col = i % 2 == 0 ? -1 : 1, row = i < 2 ? -1 : 1;
          final home = Offset(
            w / 2 + col * (pw / 2 + 7),
            cy + row * (ph / 2 + 7) - 14,
          );
          // 회오리처럼 가운데로
          final d = home - Offset(w / 2, cy);
          final ang = suck * 3.4;
          final rr = (1 - suck);
          final p =
              Offset(w / 2, cy) +
              Offset(
                (d.dx * cos(ang) - d.dy * sin(ang)) * rr,
                (d.dx * sin(ang) + d.dy * cos(ang)) * rr,
              );
          return Positioned(
            left: p.dx - pw / 2,
            top: p.dy - ph / 2,
            child: Transform.scale(
              scale: (a * (1 - suck * 0.75)).clamp(0.0, 2.0),
              child: Transform.rotate(
                angle: col * row * 0.05 + ang,
                child: _MiniPostcard(
                  card: u[i],
                  dest: widget.dest ?? 'yard',
                  width: pw,
                  height: ph,
                ),
              ),
            ),
          );
        }(),
      Positioned(
        left: 26,
        right: 26,
        top: cy + ph + 12,
        child: Opacity(
          opacity: _seg(ms, 300, 600) * (1 - suck),
          child: _ScorePanel(lines: _lines, shown: shown, points: pts),
        ),
      ),
      if (flash > 0)
        Positioned(
          left: w / 2 - 130,
          top: cy - 130,
          child: IgnorePointer(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white.withValues(alpha: 0.95 * flash),
                    Colors.white.withValues(alpha: 0),
                  ],
                ),
              ),
            ),
          ),
        ),
    ];
  }

  Widget _cardView(double w, double cy, double cw) {
    final f = Curves.easeInOutCubic.transform(_flip.value);
    // 뒷면(pi)에서 시작해 등급이 높을수록 몇 바퀴 더 돌고 앞면(0)에 멈춘다
    final still = _step == _Step.back || _step == _Step.rise;
    final spins = still ? 0 : const [0, 1, 1, 2][g];
    final a = _step == _Step.done ? 0.0 : (pi + 2 * pi * spins) * (1 - f);
    final front = cos(a) > 0;
    final jump = _step == _Step.flip ? sin(f * pi) * 0.18 : 0.0;
    final bob = _step == _Step.back ? sin(_idle.value * 2 * pi) * 4 : 0.0;
    final land = _step == _Step.done;
    // ? 카드가 통 하고 나타난다
    final show = _seg(_rise.value, 0, 1, Curves.easeOutBack);
    return Positioned(
      left: w / 2 - cw / 2,
      top: cy - cw * 0.6 + bob,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _step == _Step.back ? _turn : null,
        onPanUpdate: land
            ? (d) {
                _tilt.stop();
                setState(
                  () => _lean = Offset(
                    (_lean.dx + d.delta.dx / 160).clamp(-0.6, 0.6),
                    (_lean.dy + d.delta.dy / 160).clamp(-0.5, 0.5),
                  ),
                );
              }
            : null,
        onPanEnd: land
            ? (_) {
                _leanFrom = _lean;
                _tilt.forward(from: 0);
              }
            : null,
        child: _LandPop(
          on: land,
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.identity()
              ..setEntry(3, 2, 0.0013)
              ..rotateX(-_lean.dy)
              ..rotateY(front ? a + _lean.dx : a - pi)
              ..scaleByDouble(show * (1 + jump), show * (1 + jump), 1, 1),
            child: Stack(
              children: [
                if (front)
                  PhotoCardView(
                    card: widget.card,
                    count: widget.count,
                    width: cw,
                  )
                else
                  CardBack(width: cw),
                if (land && g > 0)
                  Positioned.fill(
                    child: IgnorePointer(
                      child: _Holo(
                        lean: _lean.dx + _lean.dy * 0.4,
                        phase: _idle.value,
                        grade: g,
                        radius: cw * 0.08,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _doneView(double w, double top, double bottom, double gap) {
    final c = widget.card;
    final total = PhotoCards.totals(widget.owned)[c.effect] ?? 0;
    return [
      Positioned(
        left: 0,
        right: 0,
        top: top - gap - _ribbonH,
        child: _Stamp(
          child: Center(
            child: GameRibbon(
              gold: g >= 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.count > 1
                      ? tr('card.dup', {'n': widget.count})
                      : tr('card.new.${c.grade.name}'),
                  maxLines: 1,
                ),
              ),
            ),
          ),
        ),
      ),
      if (g >= 1)
        Positioned.fill(
          child: IgnorePointer(
            child: Center(
              child: ConfettiBurst(width: min(w, 360), seed: 7 + g),
            ),
          ),
        ),
      Positioned(
        left: 24,
        right: 24,
        top: bottom + gap,
        child: _RiseIn(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF9EA),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _outline, width: 2.5),
                ),
                child: Column(
                  children: [
                    FitLine.oneLine(
                      '${friendName(c.friend)} · ${cardLookName(c)} · ${cardBgName(c.bg)}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        color: Color(0xFF8A6A3A),
                      ),
                    ),
                    const SizedBox(height: 5),
                    FitLine.oneLine(
                      cardFxLong(c.effect, c.value),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 21, color: _ink),
                    ),
                    const SizedBox(height: 2),
                    FitLine.oneLine(
                      tr('card.total', {'v': cardFxValue(c.effect, total)}),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Color(0xFF8A6A3A),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              _MainButton(
                label: tr('trip.take'),
                onTap: () => Navigator.pop(context),
              ),
              TextButtonTheme(
                data: TextButtonThemeData(
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.white,
                    minimumSize: const Size(120, 44),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.onAlbum != null)
                      TextButton(
                        onPressed: () {
                          Navigator.pop(context);
                          widget.onAlbum!();
                        },
                        child: Text(tr('card.open')),
                      ),
                    ...?widget.extraActions?.call(context),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ];
  }
}

/// 추억 점수: 세 줄이 하나씩 켜지고 막대가 차오른다 (5 = 반짝, 7 = 황금).
class _ScorePanel extends StatelessWidget {
  const _ScorePanel({
    required this.lines,
    required this.shown,
    required this.points,
  });
  final List<(String, int)> lines;
  final List<double> shown;
  final double points;
  @override
  Widget build(BuildContext context) {
    final grade = Postcard.gradeIndex(points.floor());
    const full = 10.0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF9EA),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _outline, width: 2.5),
      ),
      child: Column(
        children: [
          for (var i = 0; i < lines.length; i++)
            Opacity(
              opacity: 0.35 + 0.65 * shown[i],
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 1.5),
                child: Row(
                  children: [
                    Expanded(
                      child: FitLine.oneLine(
                        lines[i].$1,
                        style: const TextStyle(fontSize: 15, color: _ink),
                      ),
                    ),
                    Transform.scale(
                      scale: 1 + sin(shown[i] * pi) * 0.5,
                      child: Text(
                        '+${(lines[i].$2 * shown[i]).round()}',
                        style: const TextStyle(
                          fontSize: 17,
                          color: Color(0xFF5AA52A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 7),
          LayoutBuilder(
            builder: (context, c) {
              final bw = c.maxWidth;
              Widget mark(int score, String g) => Positioned(
                left: bw * score / full - 30,
                width: 60,
                top: 20,
                child: FitLine.oneLine(
                  tr('card.grade.$g'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: points >= score
                        ? const Color(0xFFC77D00)
                        : const Color(0xFFB59C76),
                  ),
                ),
              );
              return SizedBox(
                height: 38,
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      height: 17,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEADBBD),
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    Container(
                      height: 17,
                      width: max(17, bw * min(points, full) / full),
                      decoration: BoxDecoration(
                        color: const [
                          Color(0xFF9CCB7E),
                          Color(0xFF6DB3EE),
                          Color(0xFFF2B92E),
                        ][grade],
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                    for (final s in [Trips.shinyScore, Trips.goldScore])
                      Positioned(
                        left: bw * s / full - 1,
                        top: 0,
                        child: Container(
                          width: 2,
                          height: 17,
                          color: const Color(0x885A3A1E),
                        ),
                      ),
                    mark(Trips.shinyScore, 'shiny'),
                    mark(Trips.goldScore, 'gold'),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// 반짝 이상 카드 위로 지나가는 빛 (기울이면 따라 움직인다).
class _Holo extends StatelessWidget {
  const _Holo({
    required this.lean,
    required this.phase,
    required this.grade,
    required this.radius,
  });
  final double lean, phase, radius;
  final int grade;
  @override
  Widget build(BuildContext context) {
    final x = lean.abs() > 0.02 ? lean * 3 : -1.8 + 3.6 * phase;
    final a = const [0.0, 0.34, 0.42, 0.24][grade];
    final colors = grade == 3
        ? [
            _rainbow[0].withValues(alpha: 0),
            for (final c in _rainbow) c.withValues(alpha: a),
            _rainbow.last.withValues(alpha: 0),
          ]
        : [
            Colors.white.withValues(alpha: 0),
            Colors.white.withValues(alpha: a),
            Colors.white.withValues(alpha: 0),
          ];
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment(x - 0.55, -1),
          end: Alignment(x + 0.55, 1),
          colors: colors,
        ),
      ),
    );
  }
}

/// 앞면이 나온 순간 쿵 커졌다 돌아온다 + 하얀 번쩍임.
class _LandPop extends StatelessWidget {
  const _LandPop({required this.on, required this.child});
  final bool on;
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: on ? 1 : 0),
    duration: Duration(milliseconds: on ? 460 : 1),
    child: child,
    builder: (_, t, c) => Transform.scale(
      scale: 1 + (on ? sin(t * pi) * 0.13 : 0),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          c!,
          if (on && t < 1)
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.85 * (1 - t)),
                    borderRadius: BorderRadius.circular(18),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// 위에서 도장처럼 쾅 찍히는 제목.
class _Stamp extends StatelessWidget {
  const _Stamp({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: 0, end: 1),
    duration: const Duration(milliseconds: 380),
    curve: Curves.easeOutBack,
    child: child,
    builder: (_, t, c) => Opacity(
      opacity: t.clamp(0, 1),
      child: Transform.scale(scale: 1.8 - 0.8 * t, child: c),
    ),
  );
}
