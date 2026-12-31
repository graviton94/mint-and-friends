import 'dart:math';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/meta.dart';
import '../../services/audio_service.dart';

/// 받은 재화가 위쪽 칸으로 날아가 숫자가 오른다 (D-467). 보상 창이 닫힐 때 어디서나 같이 쓴다.
/// 홈 화면이 칸의 자리([target])와 잠시 숫자를 붙들어 두는 법([hold])을 알려 준다.
class RewardFly {
  static Rect? Function(ArtRef art)? target;

  /// sign = 1 이면 아직 안 온 것으로 치고, -1 이면 도착.
  static void Function(Reward r, int sign)? hold;

  /// 날아가는 중: 다음 창이 그 위를 덮지 않게 기다린다.
  static int _active = 0;
  static bool _starting = false;
  static bool get flying => _active > 0 || _starting;

  static ArtRef artOf(Reward r) => r.gems > 0
      ? Art.icon('diamond')
      : r.stars > 0
      ? Art.star
      : r.energy > 0
      ? Art.icon('energy')
      : Art.coin;

  /// 재화 하나씩으로 나눈다.
  static List<Reward> split(Reward r) => [
    if (r.coins > 0) Reward(coins: r.coins),
    if (r.energy > 0) Reward(energy: r.energy),
    if (r.stars > 0) Reward(stars: r.stars),
    if (r.gems > 0) Reward(gems: r.gems),
  ];

  static void keep(Reward r, int sign) {
    final f = hold;
    if (f == null || r.isEmpty) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) => f(r, sign));
    } else {
      f(r, sign);
    }
  }

  /// [from] 의 자리에서 저마다의 칸으로. 붙들어 둔 숫자는 닿을 때 놓는다.
  static void go(OverlayState? overlay, List<(Reward, Rect)> from) {
    final list = <(Reward, Rect, Rect)>[];
    for (final (r, a) in from) {
      final to = target?.call(artOf(r));
      if (overlay == null || !overlay.mounted || to == null) {
        keep(r, -1);
      } else {
        list.add((r, a, to));
      }
    }
    if (list.isEmpty) return;
    late OverlayEntry e;
    e = OverlayEntry(
      builder: (_) => IgnorePointer(
        child: _FlyView(
          list,
          onEnd: () {
            if (e.mounted) e.remove();
          },
        ),
      ),
    );
    // 첫 프레임이 그려지기 전에도 날아가는 중으로 친다 (그 틈에 다음 창이 뜨지 않게)
    _starting = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => _starting = false)
      ..scheduleFrame();
    overlay!.insert(e);
  }
}

class _FlyView extends StatefulWidget {
  const _FlyView(this.list, {required this.onEnd});
  final List<(Reward, Rect, Rect)> list;
  final VoidCallback onEnd;

  @override
  State<_FlyView> createState() => _FlyViewState();
}

class _FlyViewState extends State<_FlyView>
    with SingleTickerProviderStateMixin {
  static const _n = 6, _gap = 55.0, _next = 130.0, _fly = 620.0, _glow = 320.0;
  late final double _ms =
      _next * (widget.list.length - 1) + _gap * (_n - 1) + _fly + _glow;
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _ms.round()),
  );
  final _landed = <int>{};

  @override
  void initState() {
    super.initState();
    RewardFly._active++;
    _c
      ..addListener(_land)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) widget.onEnd();
      })
      ..forward();
  }

  void _land() {
    final t = _c.value * _ms;
    for (var i = 0; i < widget.list.length; i++) {
      if (t >= i * _next + _fly && _landed.add(i)) {
        sfx(Sfx.coin);
        haptic(Haptic.tap);
        RewardFly.keep(widget.list[i].$1, -1);
      }
    }
  }

  @override
  void dispose() {
    RewardFly._active--;
    // 날아가는 중에 화면이 사라져도 숫자는 놓아준다
    for (var i = 0; i < widget.list.length; i++) {
      if (_landed.add(i)) RewardFly.keep(widget.list[i].$1, -1);
    }
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) {
      final t = _c.value * _ms;
      final out = <Widget>[];
      for (final (i, (r, a, b)) in widget.list.indexed) {
        final art = RewardFly.artOf(r);
        final t0 = i * _next;
        // 닿은 칸이 반짝
        final g = (t - t0 - _fly) / (_glow + _gap * (_n - 1));
        if (g > 0 && g < 1) {
          final s = b.height * (1.1 + 1.5 * g);
          out.add(
            Positioned(
              left: b.center.dx - s / 2,
              top: b.center.dy - s / 2,
              width: s,
              height: s,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [
                      const Color(0xFFFFF3A8).withValues(alpha: 0.9 * (1 - g)),
                      const Color(0x00FFF3A8),
                    ],
                  ),
                ),
              ),
            ),
          );
        }
        for (var k = 0; k < _n; k++) {
          final x = (t - t0 - k * _gap) / _fly;
          if (x <= 0 || x >= 1) continue;
          // 먼저 둘레로 흩어졌다가 칸으로 빨려 든다
          final ang = 2 * pi * (k + 0.5) / _n;
          final burst = Curves.easeOut.transform(min(1, x / 0.35));
          final pull = Curves.easeInCubic.transform(
            ((x - 0.25) / 0.75).clamp(0.0, 1.0),
          );
          final start =
              a.center +
              Offset(cos(ang), sin(ang)) * (a.shortestSide * 0.55 * burst);
          final p = Offset.lerp(start, b.center, pull)!;
          final s = 34.0 * (1 - 0.3 * pull);
          out.add(
            Positioned(
              left: p.dx - s / 2,
              top: p.dy - s / 2,
              child: ArtImage(art, size: s),
            ),
          );
        }
      }
      return Stack(children: out);
    },
  );
}
