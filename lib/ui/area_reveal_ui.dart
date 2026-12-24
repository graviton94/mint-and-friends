// 새 정원 공개 (D-276 → D-359).
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'story_talk.dart' show friendTagColor;
import 'widgets/fit_line.dart';
import 'widgets/rich_dialog.dart';

/// 정원 그림 한 장: 안개 너머로 흐릿하던 것이 [clear] 만큼 또렷해진다.
/// 앞의 '다음 정원' 창(흐릿한 채)과 공개 창(또렷해짐)이 같은 그림이라 이어져 보인다.
class GardenView extends StatelessWidget {
  const GardenView(this.def, {super.key, this.clear});
  final AreaDef def;

  /// 비우면 흐릿한 채로 둔다.
  final Animation<double>? clear;

  @override
  Widget build(BuildContext context) {
    final bg = Art.areaBackground(def);
    if (!bg.available) return ColoredBox(color: Color(def.ground));
    final picture = Image.asset(
      bg.path,
      fit: BoxFit.cover,
      alignment: const Alignment(0, 0.2),
      filterQuality: FilterQuality.medium,
    );
    final mist = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: picture,
          ),
          const ColoredBox(color: Color(0x40FFFFFF)),
        ],
      ),
    );
    final c = clear;
    if (c == null) return mist;
    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        AnimatedBuilder(
          animation: c,
          child: mist,
          builder: (_, child) => c.value >= 1
              ? const SizedBox.shrink()
              : Opacity(opacity: 1 - c.value, child: child),
        ),
      ],
    );
  }
}

/// 새 정원 공개 (D-359): 흐릿하던 그림이 한 걸음 물러나며 또렷해지고, 위 가운데 정원 메달이 반짝,
/// 새 친구가 하나씩 종이 뒤에서 튀어올라 내려앉으면 발밑에 이름표가 붙는다.
/// 한 번에 하나씩만 움직인다 (문 · 카메라 · 피어나는 장식 · 말풍선을 함께 내던 시안은 정신없다는 의견으로 뺐다).
class AreaReveal extends StatefulWidget {
  const AreaReveal({
    super.key,
    required this.def,
    required this.cast,
    this.more = false,
    this.again = false,
  });
  final AreaDef def;

  /// 그림 앞에 서는 친구와 입은 옷 (둘까지). 하나면 가운데에 크게.
  final List<(String, String?)> cast;

  /// 뒤에 바구니 장이 더 있음 (버튼이 '다음').
  final bool more;

  /// 다시 찾은 정원 (n회차): 꼬리표만 다르다.
  final bool again;

  @override
  State<AreaReveal> createState() => _AreaRevealState();
}

class _AreaRevealState extends State<AreaReveal> with TickerProviderStateMixin {
  // 장면 시계 (밀리초). 메달 → 친구 하나 → 친구 하나.
  static const double _ms = 2800;
  static const double _medalAt = 520;
  static const double _friendAt = 1080, _friendGap = 460;
  static const double _hopLen = 640, _tagLen = 280;

  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _ms.round()),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );
  late final _clear = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.06, 0.36, curve: Curves.easeInOut),
  );

  double get _t => _c.value * _ms;
  static double _seg(double t, double from, double len) =>
      ((t - from) / len).clamp(0.0, 1.0);

  /// 아직 안 낸 소리: 메달이 반짝일 때 · 친구가 튀어오를 때.
  late final List<(double, Sfx)> _cues = [
    (_medalAt, Sfx.cardShine),
    for (var i = 0; i < widget.cast.length; i++)
      (_friendAt + _friendGap * i, Sfx.spawn),
  ];

  @override
  void initState() {
    super.initState();
    sfx(Sfx.area);
    haptic(Haptic.tap);
    _c.addListener(() {
      while (_cues.isNotEmpty && _t >= _cues.first.$1) {
        sfx(_cues.removeAt(0).$2);
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _cues.clear();
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _clear.dispose();
    _idle.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = 'area.tag.${widget.def.id}';
    final small = MediaQuery.sizeOf(context).height < 700;
    final medal = small ? 76.0 : 92.0, rise = medal * 0.46;
    return RichDialog(
      closable: false,
      bandRatio: small ? 1.4 : 1.06,
      fadeFrom: 0.78,
      crestRise: rise,
      crest: AreaMedal(
        def: widget.def,
        size: medal,
        clock: Listenable.merge([_c, _idle]),
        pop: () => _seg(_t, _medalAt, 420),
        shine: () => _seg(_t, _medalAt + 260, 620),
        idle: () => _idle.value,
      ),
      // 카메라가 한 걸음 물러나듯
      band: ClipRect(
        child: AnimatedBuilder(
          animation: _c,
          builder: (_, child) => Transform.scale(
            scale:
                1.14 - 0.14 * Curves.easeOutCubic.transform(_seg(_t, 0, 1700)),
            child: child,
          ),
          child: GardenView(widget.def, clear: _clear),
        ),
      ),
      front: LayoutBuilder(
        builder: (_, c) {
          final w = c.maxWidth, h = c.maxHeight;
          return ClipRect(
            child: AnimatedBuilder(
              animation: Listenable.merge([_c, _idle]),
              builder: (_, _) => Stack(
                children: [
                  _frame,
                  _spot(w, h),
                  for (var i = 0; i < widget.cast.length; i++)
                    ..._friend(i, w, h),
                  _label(w, medal - rise + 6),
                ],
              ),
            ),
          );
        },
      ),
      title: areaName(widget.def),
      titleSize: 28,
      subtitle: L10n.instance.has(tag) ? tr(tag) : null,
      body: const [SizedBox(height: 4)],
      cta: tr(widget.more ? 'area.next' : 'area.newGo'),
      onCta: () {
        sfx(Sfx.tap);
        Navigator.pop(context);
      },
    );
  }

  /// 그림 가장자리의 옅은 그늘: 그림은 창 안쪽 깊이, 친구는 그 앞에 서 보인다.
  static const _frame = Positioned.fill(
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

  /// 친구들이 서는 자리에 번지는 빛 (그림에서 친구를 떼어 놓는다).
  Widget _spot(double w, double h) => Positioned(
    left: 0,
    right: 0,
    bottom: -h * 0.12,
    height: h * 0.8,
    child: Opacity(
      opacity: Curves.easeOut.transform(_seg(_t, _friendAt - 200, 700)),
      child: const DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            radius: 0.62,
            colors: [Color(0xA6FFFDEB), Color(0x00FFFDEB)],
          ),
        ),
      ),
    ),
  );

  /// 메달 아래 꼬리표 ('새 정원이 열렸어요!').
  Widget _label(double w, double top) {
    final p = _seg(_t, _medalAt + 180, 300);
    return Positioned(
      top: top,
      left: 12,
      right: 12,
      child: Opacity(
        opacity: p,
        child: Transform.scale(
          scale: 0.7 + 0.3 * Curves.easeOutBack.transform(p),
          child: Center(
            child: _capsule(
              tr(widget.again ? 'area.again' : 'area.reveal'),
              const Color(0xFF5E9E45),
              14,
              w * 0.8,
            ),
          ),
        ),
      ),
    );
  }

  /// 이야기 장면의 이름표와 같은 모양.
  Widget _capsule(String text, Color color, double size, double max) =>
      Container(
        constraints: BoxConstraints(maxWidth: max),
        padding: const EdgeInsets.fromLTRB(12, 2, 12, 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(color: Color(0x40000000), offset: Offset(0, 2)),
          ],
        ),
        child: FitLine.oneLine(
          text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: size, color: Colors.white),
        ),
      );

  /// 튀어오르기 한 번: (키에 대한 높이, 가로, 세로). [top] = 가장 높이 떴을 때.
  /// 종이 뒤에서 쑥 올라와 한 번 떴다가, 내려앉으며 납작해졌다 펴진다.
  static (double, double, double) _hop(double p, double top) {
    if (p <= 0) return (-1.5, 1, 1);
    if (p >= 1) return (0, 1, 1);
    if (p < 0.4) {
      final q = Curves.easeOutCubic.transform(p / 0.4);
      return (-1.5 + (1.5 + top) * q, 0.93 + 0.07 * q, 1.1 - 0.1 * q);
    }
    if (p < 0.64) {
      final q = Curves.easeInQuad.transform((p - 0.4) / 0.24);
      return (top * (1 - q), 1 - 0.03 * q, 1 + 0.05 * q);
    }
    final q = (p - 0.64) / 0.36;
    final k = sin(q * pi * 1.6) * (1 - q);
    return (0, 1 + 0.15 * k, 1 - 0.2 * k);
  }

  List<Widget> _friend(int i, double w, double h) {
    final (id, outfit) = widget.cast[i];
    final two = widget.cast.length > 1;
    final size = min(h * (two ? 0.47 : 0.52), w * (two ? 0.43 : 0.5));
    final x = w * (two ? (i == 0 ? 0.29 : 0.71) : 0.5);
    final foot = h * 0.135;
    final at = _friendAt + _friendGap * i;
    final p = _seg(_t, at, _hopLen);
    final (up, sx, sy) = _hop(p, two ? 0.26 : 0.18);
    // 다 내려앉은 뒤에는 숨 쉬듯 조금씩 (둘이 엇갈리게)
    final calm = _seg(_t, at + _hopLen, 500);
    final breath = sin((_idle.value + i * 0.5) * 2 * pi) * 0.012 * calm;
    final puff = _seg(_t, at + _hopLen * 0.62, 420);
    final name = _seg(_t, at + _hopLen * 0.72, _tagLen);
    final f = Friends.byId(id);
    return [
      // 발밑 그림자: 떠 있는 만큼 옅고 작게
      if (up > -0.05)
        Positioned(
          left: x - size * 0.34 * (1 - up),
          width: size * 0.68 * (1 - up),
          bottom: foot - size * 0.035,
          height: size * 0.13,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const OvalBorder(),
              color: const Color(0xFF3A2A10)
                  .withValues(alpha: 0.24 * (1 - up * 2).clamp(0.0, 1.0)),
            ),
          ),
        ),
      // 내려앉으며 번지는 먼지
      if (puff > 0 && puff < 1)
        Positioned(
          left: x - size * (0.3 + 0.32 * puff),
          width: size * (0.6 + 0.64 * puff),
          bottom: foot - size * 0.05,
          height: size * (0.12 + 0.05 * puff),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const OvalBorder(),
              color: Colors.white.withValues(alpha: 0.6 * (1 - puff)),
            ),
          ),
        ),
      if (p > 0)
        Positioned(
          left: x - size / 2,
          width: size,
          height: size,
          bottom: foot,
          child: Transform.translate(
            offset: Offset(0, -up * size),
            child: Transform.scale(
              alignment: Alignment.bottomCenter,
              scaleX: sx - breath,
              scaleY: sy + breath,
              child: ArtImage(
                Art.friendPose(f, 'wave', outfit: outfit) ??
                    Art.friend(f, happy: true, outfit: outfit),
                size: size,
                flipX: i == 0 && two,
              ),
            ),
          ),
        ),
      if (name > 0)
        Positioned(
          left: x - w * 0.23,
          width: w * 0.46,
          bottom: h * 0.012,
          child: Opacity(
            opacity: min(1, name * 2),
            child: Transform.scale(
              scale: 0.5 + 0.5 * Curves.easeOutBack.transform(name),
              child: Center(
                child: _capsule(
                  friendName(id),
                  friendTagColor(id),
                  16,
                  w * 0.44,
                ),
              ),
            ),
          ),
        ),
    ];
  }
}

/// 정원 메달: 이야기 장면의 얼굴 동그라미와 같은 틀에 정원 아이콘. 톡 튀어나오며 빛이 한 번 훑고 지나간다.
class AreaMedal extends StatelessWidget {
  const AreaMedal({
    super.key,
    required this.def,
    required this.size,
    required this.clock,
    required this.pop,
    required this.shine,
    required this.idle,
  });
  final AreaDef def;
  final double size;
  final Listenable clock;

  /// 튀어나온 만큼 · 빛이 훑고 지나간 만큼 · 쉬는 동안의 박자 (0~1).
  final double Function() pop, shine, idle;

  static const _ring = Color(0xFFE9B949), _edge = Color(0xFF7A5530);

  @override
  Widget build(BuildContext context) {
    final icon = ArtImage(Art.areaIcon(def), size: size * 0.74);
    return AnimatedBuilder(
      animation: clock,
      builder: (_, _) {
        final p = pop(), s = shine();
        if (p <= 0) return SizedBox(width: size, height: size);
        final burst = Curves.easeOutCubic.transform(s);
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // 뒤에서 번지는 빛
              if (s > 0 && s < 1)
                Transform.scale(
                  scale: 1 + 1.1 * burst,
                  child: Opacity(
                    opacity: 1 - s,
                    child: DecoratedBox(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            Color(0xFFFFF3B8),
                            Color(0xCCFFE27A),
                            Color(0x00FFE27A),
                          ],
                          stops: [0, 0.55, 1],
                        ),
                      ),
                      child: SizedBox(width: size, height: size),
                    ),
                  ),
                ),
              Transform.rotate(
                angle: -0.22 * (1 - Curves.easeOut.transform(p)),
                child: Transform.scale(
                  scale: Curves.easeOutBack.transform(p),
                  child: Container(
                    width: size,
                    height: size,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: const RadialGradient(
                        center: Alignment(0, -0.3),
                        colors: [Color(0xFFFFFDF5), Color(0xFFFFE7B3)],
                      ),
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(color: _ring, spreadRadius: 3),
                        BoxShadow(
                          color: _edge,
                          spreadRadius: 3,
                          offset: Offset(0, 4),
                        ),
                        BoxShadow(
                          color: Color(0x40000000),
                          blurRadius: 12,
                          offset: Offset(0, 8),
                        ),
                      ],
                    ),
                    child: ClipOval(
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          icon,
                          if (s > 0 && s < 1)
                            Transform.translate(
                              offset: Offset(size * (-1 + 2 * s), 0),
                              child: Transform.rotate(
                                angle: 0.5,
                                child: OverflowBox(
                                  maxHeight: size * 2,
                                  child: Container(
                                    width: size * 0.34,
                                    height: size * 1.8,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Color(0x00FFFFFF),
                                          Color(0xE6FFFFFF),
                                          Color(0x00FFFFFF),
                                        ],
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
                ),
              ),
              for (final (i, (a, d, k)) in _stars.indexed) _star(i, a, d, k, s),
            ],
          ),
        );
      },
    );
  }

  /// 메달 둘레의 반짝이: (각도, 거리, 크기). 앞의 둘은 쉬는 동안에도 번갈아 반짝인다.
  static const _stars = [
    (-0.62, 0.66, 0.3),
    (-2.55, 0.68, 0.24),
    (0.15, 0.74, 0.2),
    (-3.3, 0.76, 0.18),
    (-1.75, 0.7, 0.18),
  ];

  Widget _star(int i, double angle, double far, double scale, double s) {
    final own = ((s - i * 0.08) / 0.6).clamp(0.0, 1.0);
    var v = sin(own * pi);
    if (s >= 1 && i < 2) {
      final beat = (idle() + i * 0.5) % 1;
      v = beat < 0.3 ? sin(beat / 0.3 * pi) * 0.85 : 0;
    }
    if (v <= 0.01) return const SizedBox.shrink();
    return Transform.translate(
      offset: Offset.fromDirection(angle, size * (far + 0.06 * own)),
      child: Transform.scale(
        scale: v,
        child: ArtImage(Art.icon('sparkle'), size: size * scale),
      ),
    );
  }
}
