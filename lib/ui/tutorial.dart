import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import '../i18n/names.dart';
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart' show framedButton;
import 'widgets/icon_text.dart';
import 'widgets/prose_text.dart';

/// 튜토리얼 한 단계를 그리는 덮개.
///
/// - 화면을 어둡게 하고 [hole] 만 (있으면 [lit] 도) 뚫어 보여 준다 (둥근 사각형 + 맥박 고리).
/// - [action] 단계: 구멍 안만 누를 수 있고 바깥 터치는 막는다 (구멍 안의 버튼 · 보드를 직접 조작).
/// - 설명 단계: 어디를 눌러도 막고, 말풍선의 버튼으로 넘어간다.
/// - 말풍선은 구멍이 화면 위쪽이면 아래에, 아래쪽이면 위에 놓아 구멍을 가리지 않는다.
class CoachOverlay extends StatefulWidget {
  const CoachOverlay({
    super.key,
    required this.text,
    this.title,
    this.hole,
    this.lit,
    this.action = false,
    this.buttonLabel,
    this.onNext,
    this.onSkip,
    this.skipLabel,
    this.pointAt,
    this.dragTo,
    this.onHole,
    this.pose,
  });

  /// 민트 자세 (null = 가만히, 'wave', 'happy'). 말의 분위기에 맞춘다 (D-326).
  final String? pose;

  /// 설명 단계에서 밝은 곳을 직접 누르면 (밑의 진짜 버튼도 함께 눌린다).
  final VoidCallback? onHole;

  /// 손장갑이 가리킬 곳 (덮개 좌표). [dragTo] 가 있으면 그쪽으로 끌어 가는 모습을 되풀이한다.
  final Offset? pointAt;
  final Offset? dragTo;

  final String text;

  /// 굵은 제목 줄 (새 기능 안내). 없으면 본문만.
  final String? title;
  final Rect? hole;

  /// 누르지는 못하지만 함께 밝게 두는 곳 (바구니를 누르는 동안 씨앗이 나오는 판, D-389).
  final Rect? lit;
  final bool action;
  final String? buttonLabel;
  final VoidCallback? onNext;
  final VoidCallback? onSkip;
  final String? skipLabel;

  /// 홍보 영상 렌더 전용: 덮개를 그리지 않고 설명 단계는 바로 넘긴다.
  static bool promo = false;

  @override
  State<CoachOverlay> createState() => _CoachOverlayState();
}

class _CoachOverlayState extends State<CoachOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  bool _promoSkipped = false;

  @override
  Widget build(BuildContext context) {
    if (CoachOverlay.promo) {
      if (!widget.action && !_promoSkipped) {
        _promoSkipped = true;
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => (widget.onNext ?? widget.onSkip)?.call(),
        );
      }
      return const SizedBox.shrink();
    }
    return LayoutBuilder(
      builder: (context, c) {
        final size = Size(c.maxWidth, c.maxHeight);
        final hole = widget.hole?.inflate(6);
        final children = <Widget>[
          Positioned.fill(
            child: IgnorePointer(
              child: CustomPaint(
                painter: _DimPainter(hole, widget.lit?.inflate(2)),
              ),
            ),
          ),
        ];
        // 터치 막기: 구멍이 있는 행동 단계면 구멍 바깥 네 조각만, 아니면 전체.
        if (hole != null && (widget.action || widget.onHole != null)) {
          children.addAll([
            _block(0, 0, size.width, max(0, hole.top)),
            _block(
              0,
              hole.bottom,
              size.width,
              max(0, size.height - hole.bottom),
            ),
            _block(0, hole.top, max(0, hole.left), hole.height),
            _block(
              hole.right,
              hole.top,
              max(0, size.width - hole.right),
              hole.height,
            ),
          ]);
          if (widget.onHole case final f?) {
            children.add(
              Positioned.fromRect(
                rect: hole,
                child: Listener(
                  behavior: HitTestBehavior.translucent,
                  onPointerUp: (_) => f(),
                ),
              ),
            );
          }
        } else {
          children.add(_block(0, 0, size.width, size.height));
        }
        if (hole != null) {
          children.add(
            Positioned.fromRect(
              rect: hole.inflate(10),
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) =>
                      CustomPaint(painter: _RingPainter(_pulse.value)),
                ),
              ),
            ),
          );
        }
        // 손장갑: 누르기(톡톡) 또는 끌기(가리킨 곳 → dragTo)
        if (widget.pointAt != null) {
          children.add(
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) {
                    // 화면 아래 끝 근처면 손을 뒤집어 위에서 가리킨다 (손이 화면 밖으로 잘리지 않게)
                    final flip =
                        widget.pointAt!.dy >
                        size.height - _GloveLayout.size - 8;
                    return CustomSingleChildLayout(
                      delegate: _GloveLayout(
                        widget.pointAt!,
                        widget.dragTo,
                        _pulse.value,
                        flip: flip,
                      ),
                      child: CoachGlove(
                        down: flip,
                        pressed: widget.dragTo == null
                            ? _pulse.value > 0.5
                            : _pulse.value > 0.15 && _pulse.value < 0.85,
                      ),
                    );
                  },
                ),
              ),
            ),
          );
        }
        // 말풍선 위치
        final below = hole == null || hole.center.dy < size.height * 0.5;
        final bubble = _Bubble(
          pose: widget.pose,
          title: widget.title,
          text: widget.text,
          buttonLabel: widget.buttonLabel,
          onNext: widget.onNext,
          onSkip: widget.onSkip,
          skipLabel: widget.skipLabel,
        );
        if (hole == null) {
          children.add(
            Positioned(
              left: 16,
              right: 16,
              top: size.height * 0.3,
              child: bubble,
            ),
          );
        } else if (below) {
          children.add(
            Positioned(
              left: 12,
              right: 12,
              top: min(hole.bottom + 16, size.height - 200),
              child: bubble,
            ),
          );
        } else {
          children.add(
            Positioned(
              left: 12,
              right: 12,
              bottom: min(size.height - hole.top + 16, size.height - 200),
              child: bubble,
            ),
          );
        }
        return Stack(children: children);
      },
    );
  }

  Widget _block(double l, double t, double w, double h) => Positioned(
    left: l,
    top: t,
    width: w,
    height: h,
    child: const AbsorbPointer(child: SizedBox.expand()),
  );
}

class _Bubble extends StatelessWidget {
  const _Bubble({
    required this.text,
    this.title,
    this.buttonLabel,
    this.onNext,
    this.onSkip,
    this.skipLabel,
    this.pose,
  });
  final String text;
  final String? title;
  final String? buttonLabel;
  final VoidCallback? onNext;
  final VoidCallback? onSkip;
  final String? skipLabel;
  final String? pose;

  /// 문장마다 줄을 바꾼다 ("요. " → 줄바꿈). 이미 줄바꿈이 있으면 그대로.
  static String _lines(String s) => s.contains('\n')
      ? s
      : s.replaceAllMapped(RegExp(r'([.!?])\s+'), (m) => '${m[1]}\n');

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // 안내 캐릭터: 민트 (첫 친구)
        ArtImage(
          pose == null
              ? Art.friend(Friends.byId(Friends.starter))
              : Art.mint(pose!, fallbackPose: pose!),
          size: 84,
        ),
        const SizedBox(width: 4),
        // 말풍선은 내용만큼만 (너무 넓으면 빈 곳이 많아 보인다)
        Flexible(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 270),
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBF0),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFF7A5230), width: 3),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x44000000),
                    blurRadius: 10,
                    offset: Offset(0, 4),
                  ),
                ],
              ),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[
                    IconText(
                      title!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, color: Palette.text),
                    ),
                    const SizedBox(height: 4),
                  ],
                  ProseText(
                    _lines(text),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.45,
                      color: Palette.text,
                    ),
                  ),
                  if (buttonLabel != null || onSkip != null) ...[
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (onSkip != null)
                          TextButton(
                            onPressed: onSkip,
                            child: Text(
                              skipLabel ?? '',
                              style: const TextStyle(
                                fontSize: 13,
                                color: Colors.black45,
                              ),
                            ),
                          ),
                        if (onSkip != null) const Spacer(),
                        if (buttonLabel != null)
                          FilledButton(
                            style: framedButton(
                              FilledButton.styleFrom(
                                minimumSize: const Size(80, 38),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                              ),
                              'button_green',
                            ),
                            onPressed: onNext,
                            child: Text(
                              buttonLabel!,
                              style: const TextStyle(fontSize: 15),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// 민트의 한마디 (D-327): 놀이를 막지 않고 잠깐 떴다 사라진다.
class CoachSay extends StatelessWidget {
  const CoachSay({super.key, required this.text, this.pose = 'happy'});
  final String text;
  final String pose;

  @override
  Widget build(BuildContext context) => CoachOverlay.promo
      ? const SizedBox.shrink()
      : IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.scale(
                scale: 0.85 + 0.15 * v,
                alignment: Alignment.bottomLeft,
                child: child,
              ),
            ),
            child: _Bubble(text: text, pose: pose),
          ),
        );
}

/// 멈춘 초보에게 다음에 누를 곳을 짚어 주는 손과 민트의 한마디 (D-389).
/// [target] 이 짚을 곳 · 기다릴 초 · 말(없으면 손만)을 준다.
/// 만지면 바로 사라지고 처음부터 다시 센다. 놀이는 막지 않는다.
class IdleHand extends StatefulWidget {
  const IdleHand({super.key, required this.target, required this.child});
  final (GlobalKey, int, String?)? Function() target;
  final Widget child;

  @override
  State<IdleHand> createState() => _IdleHandState();
}

class _IdleHandState extends State<IdleHand> {
  int _sec = 0;
  Offset? _at;
  String? _text;
  double _h = 0;
  late final Timer _t = Timer.periodic(const Duration(seconds: 1), _tick);

  @override
  void initState() {
    super.initState();
    _t.isActive;
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  void _tick(Timer _) {
    if (!mounted) return;
    final t = widget.target();
    if (t == null ||
        CoachOverlay.promo ||
        !AudioService.instance.mergeHintOn ||
        ModalRoute.of(context)?.isCurrent == false) {
      return _clear();
    }
    if (++_sec < t.$2) return;
    final box = t.$1.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || me is! RenderBox) return _clear();
    final at = MatrixUtils.transformPoint(
      box.getTransformTo(me),
      box.size.center(Offset.zero),
    );
    // 밀어서 화면 밖에 있으면 짚지 않는다
    if (!(Offset.zero & me.size).deflate(12).contains(at)) return _clear();
    if (_at != at || _text != t.$3) {
      setState(() {
        _at = at;
        _text = t.$3;
        _h = me.size.height;
      });
    }
  }

  void _clear([PointerEvent? _]) {
    _sec = 0;
    if (_at != null) setState(() => _at = null);
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: _clear,
    onPointerUp: _clear,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (_at case final at?) ...[
          // 말은 짚는 곳을 가리지 않게: 아래쪽을 짚으면 그 위에, 위쪽이면 손 아래에
          if (_text case final text?)
            at.dy > _h * 0.55
                ? Positioned(
                    left: 12,
                    right: 12,
                    bottom: _h - at.dy + (CoachHand.flips(at, _h) ? 96 : 56),
                    child: CoachSay(text: tr(text)),
                  )
                : Positioned(
                    left: 12,
                    right: 12,
                    top: at.dy + 88,
                    child: CoachSay(text: tr(text)),
                  ),
          Positioned.fill(child: CoachHand(from: at)),
        ],
      ],
    ),
  );
}

/// 첫 장식 고르기 (D-327): 등급이 아니라 서로 다른 장식 셋. 값이 같고, 안 고른 것도 나중에 놓는다.
class FirstDecorPick extends StatelessWidget {
  const FirstDecorPick({
    super.key,
    required this.decors,
    required this.cost,
    required this.onPick,
  });
  final List<DecorDef> decors;
  final int cost;
  final void Function(int slot) onPick;
  static final _hand = GlobalKey();

  @override
  Widget build(BuildContext context) =>
      IdleHand(target: () => (_hand, 5, null), child: _body(context));

  Widget _body(BuildContext context) => ColoredBox(
    color: const Color(0xA6000000),
    child: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 민트가 카드 뒤에서 손을 흔든다
            Align(
              heightFactor: 0.88,
              alignment: Alignment.topCenter,
              child: ArtImage(
                Art.mint('wave', fallbackPose: 'wave'),
                size: 124,
              ),
            ),
            Container(
              width: double.infinity,
              constraints: const BoxConstraints(maxWidth: 380),
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 14),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBF0),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: const Color(0xFF7A5230), width: 3),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ProseText(
                    tr('pick.title'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 18,
                      height: 1.4,
                      color: Palette.text,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final (i, d) in decors.indexed) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(child: _tile(i, d)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _tile(int i, DecorDef d) => Material(
    key: ValueKey('pick-$i'),
    color: Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: Color(0xFFE3D4B6), width: 2),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: () => onPick(i),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 10, 2, 10),
        child: Column(
          children: [
            ArtImage(Art.decor(d), key: i == 1 ? _hand : null, size: 72),
            const SizedBox(height: 6),
            FitLine.oneLine(
              decorName(d),
              style: const TextStyle(fontSize: 13, color: Palette.text),
            ),
            const SizedBox(height: 2),
            IconText(
              '[[star]] $cost',
              style: const TextStyle(fontSize: 13, color: Palette.text),
            ),
          ],
        ),
      ),
    ),
  );
}

/// 강화 창 위의 안내 (D-327): 첫 강화 버튼을 손으로 가리킨다. 한 단계 올리면 스스로 끝난다.
class SheetCoach extends StatefulWidget {
  const SheetCoach({
    super.key,
    required this.target,
    required this.done,
    required this.onDone,
    required this.onSkip,
  });
  final GlobalKey target;
  final bool Function() done;
  final VoidCallback onDone, onSkip;

  @override
  State<SheetCoach> createState() => _SheetCoachState();
}

class _SheetCoachState extends State<SheetCoach> {
  // 창이 올라오고 줄이 자리 잡을 때까지 위치를 다시 잰다
  late final Timer _t = Timer.periodic(const Duration(milliseconds: 150), (_) {
    if (!mounted) return;
    if (widget.done()) {
      _t.cancel();
      widget.onDone();
      return;
    }
    final box = widget.target.currentContext?.findRenderObject();
    final me = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize || me is! RenderBox) return;
    final r = MatrixUtils.transformRect(
      box.getTransformTo(me),
      Offset.zero & box.size,
    );
    if (r != _rect) {
      _still = false;
      setState(() => _rect = r);
    } else if (!_still) {
      setState(() => _still = true);
    }
  });
  Rect? _rect;
  bool _still = false;

  @override
  void initState() {
    super.initState();
    _t.isActive;
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = _rect;
    if (r == null || !_still) {
      return const AbsorbPointer(child: SizedBox.expand());
    }
    return Material(
      type: MaterialType.transparency,
      child: CoachOverlay(
        text: tr('guide.upBuy'),
        hole: r,
        pointAt: r.center,
        action: true,
        onSkip: widget.onSkip,
        skipLabel: tr('tut.skip'),
      ),
    );
  }
}

class _DimPainter extends CustomPainter {
  _DimPainter(this.hole, this.lit);
  final Rect? hole;
  final Rect? lit;

  @override
  void paint(Canvas canvas, Size size) {
    // 구멍은 짝홀 채우기로 (D-323): 도형 빼기(Path.combine)는 그리는 기계에 따라 구멍이 안 뚫렸다
    final path = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size);
    for (final r in [hole, lit].nonNulls) {
      path.addRRect(
        RRect.fromRectAndRadius(
          r.intersect(Offset.zero & size),
          const Radius.circular(16),
        ),
      );
    }
    canvas.drawPath(path, Paint()..color = const Color(0xA6000000));
  }

  @override
  bool shouldRepaint(_DimPainter old) => old.hole != hole || old.lit != lit;
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(10 * (1 - t)),
      const Radius.circular(20),
    );
    canvas.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = const Color(0xFFFFE066).withValues(alpha: 1 - t),
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.t != t;
}

/// 손장갑 위치: 손가락 끝이 목표에 오도록. 누르기는 위아래로 톡톡, 끌기는 목표 사이를 오간다.
class _GloveLayout extends SingleChildLayoutDelegate {
  _GloveLayout(this.from, this.to, this.t, {this.flip = false});
  final Offset from;
  final Offset? to;
  final double t;
  final bool flip;

  static const double size = 72;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints c) =>
      BoxConstraints.tight(const Size(size, size));

  @override
  Offset getPositionForChild(Size area, Size child) {
    Offset tip;
    if (to == null) {
      final bob = 10 * (1 - (2 * t - 1).abs());
      tip = from + Offset(0, flip ? -bob : bob);
    } else {
      // 0~0.15 집기, 0.15~0.75 끌기, 0.75~1 놓고 잠깐 쉼
      final m = ((t - 0.15) / 0.6).clamp(0.0, 1.0);
      final e = Curves.easeInOut.transform(m);
      tip = Offset.lerp(from, to!, e)!;
    }
    // 손가락 끝: 위를 가리키는 손(hand_point)은 그림 위쪽, 아래로 누르는 손(hand_press)은 아래쪽.
    final f = CoachGlove.tip(flip);
    return Offset(tip.dx - size * f.dx, tip.dy - size * f.dy);
  }

  @override
  bool shouldRelayout(_GloveLayout o) =>
      o.t != t || o.from != from || o.to != to || o.flip != flip;
}

/// 흰 손장갑. 목표 아래에서는 위를 가리키는 손(hand_point), 화면 아래 끝이라 위에서
/// 가리켜야 하면 아래로 누르는 손(hand_press)을 쓴다. 누르는 순간은 살짝 작아진다.
class CoachGlove extends StatelessWidget {
  const CoachGlove({super.key, required this.pressed, this.down = false});
  final bool pressed;
  final bool down;

  static const double size = _GloveLayout.size;

  /// 그림 안 손가락 끝의 비율 위치 (그림 크기 대비).
  static Offset tip(bool down) {
    final art = Art.icon(down ? 'hand_press' : 'hand_point');
    if (!art.available)
      return down ? const Offset(0.32, 0.96) : const Offset(0.32, 0.04);
    return down ? const Offset(0.34, 0.80) : const Offset(0.38, 0.20);
  }

  @override
  Widget build(BuildContext context) {
    final art = Art.icon(down ? 'hand_press' : 'hand_point');
    final scale = pressed ? 0.9 : 1.0;
    final origin = Alignment(tip(down).dx * 2 - 1, tip(down).dy * 2 - 1);
    if (art.available) {
      return Transform.scale(
        scale: scale,
        alignment: origin,
        child: ArtImage(art, size: _GloveLayout.size),
      );
    }
    return Transform.flip(
      flipY: down,
      child: Transform.scale(
        scale: scale,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Icon(
              Icons.touch_app_rounded,
              size: _GloveLayout.size,
              color: const Color(0xFF5A3A1E),
            ),
            Icon(
              Icons.touch_app_rounded,
              size: _GloveLayout.size - 8,
              color: Colors.white,
            ),
          ],
        ),
      ),
    );
  }
}

/// 덮개 없이 손장갑만: 두 칸을 끌어 합치는 모습을 되풀이한다 (칸이 가득 찼을 때 · 만들러 가기).
class CoachHand extends StatefulWidget {
  const CoachHand({super.key, required this.from, this.to});
  final Offset from;

  /// 없으면 [from] 을 톡톡 누르는 모습.
  final Offset? to;

  /// 화면 아래 끝이라 위에서 누르는 손인지.
  static bool flips(Offset at, double h) => at.dy > h - _GloveLayout.size - 8;
  @override
  State<CoachHand> createState() => _CoachHandState();
}

class _CoachHandState extends State<CoachHand>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: AnimatedBuilder(
      animation: _c,
      builder: (_, _) => LayoutBuilder(
        builder: (_, box) {
          // 화면 아래 끝이면 위에서 누르는 손으로
          final flip = CoachHand.flips(widget.from, box.maxHeight);
          return CustomSingleChildLayout(
            delegate: _GloveLayout(
              widget.from,
              widget.to,
              _c.value,
              flip: flip,
            ),
            child: CoachGlove(
              down: flip,
              pressed: widget.to == null
                  ? _c.value > 0.5
                  : _c.value > 0.15 && _c.value < 0.85,
            ),
          );
        },
      ),
    ),
  );
}
