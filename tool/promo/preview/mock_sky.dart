// 시안: 정원 시간대 · 날씨 (미리보기 전용, 게임 코드에는 아직 없음)
// ?s=sky&k=day|evening|night|rain|snow
import 'dart:math';

import 'package:flutter/material.dart';

import 'art/art.dart';
import 'game/config.dart';
import 'ui/garden/garden_scene.dart';
import 'ui/theme.dart';

class SkyLook {
  const SkyLook(this.tint, this.chain, this.level, this.label, this.toast);
  final Color tint;
  final Chain chain;
  final int level;
  final String label;
  final String toast;
}

const skyLooks = {
  'day': SkyLook(Color(0x00000000), Chain.fruit, 5, '사과 +15%', '해가 쨍쨍! 사과가 잘 익어요'),
  'evening': SkyLook(Color(0x40FF7A3C), Chain.snack, 5, '간식 +15%', '노을 질 무렵, 간식이 맛있어져요'),
  'night': SkyLook(Color(0x8812183C), Chain.stardust, 5, '별가루 +15%', '밤하늘의 별가루가 잘 모여요'),
  'rain': SkyLook(Color(0x404A5E78), Chain.flower, 5, '꽃 +15%', '비가 와서 꽃이 쑥쑥 자라요'),
  'snow': SkyLook(Color(0x30C8DCF5), Chain.tea, 5, '차 +15%', '눈 오는 날엔 따뜻한 차가 잘 우러나요'),
};

/// 홈 화면의 정원 자리를 찾아 그 위에만 하늘을 얹는다.
void mockSky(BuildContext ctx, String kind) {
  final look = skyLooks[kind] ?? skyLooks['night']!;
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
            child: _Sky(kind: kind, look: look),
          ),
        ),
      ),
    ),
  );
}

class _Sky extends StatefulWidget {
  const _Sky({required this.kind, required this.look});
  final String kind;
  final SkyLook look;
  @override
  State<_Sky> createState() => _SkyState();
}

class _SkyState extends State<_Sky> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.look;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: l.tint)),
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (_, _) =>
                CustomPaint(painter: _Fx(widget.kind, _c.value)),
          ),
        ),
        Positioned(left: 10, top: 46, child: _chip(l)),
      ],
    );
  }

  Widget _chip(SkyLook l) => Container(
    padding: const EdgeInsets.fromLTRB(4, 3, 10, 3),
    decoration: BoxDecoration(
      color: Colors.white.withValues(alpha: 0.92),
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: const Color(0x592F3B2F)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ArtImage(Art.item(l.chain, l.level), size: 24),
        const SizedBox(width: 4),
        Text(
          l.label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: Palette.text,
          ),
        ),
      ],
    ),
  );
}

class _Fx extends CustomPainter {
  _Fx(this.kind, this.t);
  final String kind;
  final double t;

  @override
  void paint(Canvas canvas, Size s) {
    final rng = Random(7);
    switch (kind) {
      case 'rain':
        final p = Paint()
          ..color = const Color(0x99DCEBFF)
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round;
        for (var i = 0; i < 70; i++) {
          final x = rng.nextDouble() * (s.width + 40);
          final y0 = rng.nextDouble();
          final y = ((y0 + t * 3) % 1) * (s.height + 30) - 15;
          canvas.drawLine(Offset(x, y), Offset(x - 4, y + 14), p);
        }
      case 'snow':
        final p = Paint()..color = const Color(0xEEFFFFFF);
        for (var i = 0; i < 55; i++) {
          final x0 = rng.nextDouble() * s.width;
          final y0 = rng.nextDouble();
          final r = 1.5 + rng.nextDouble() * 2.2;
          final y = ((y0 + t) % 1) * (s.height + 10) - 5;
          final x = x0 + sin((t * 2 + y0) * pi * 2) * 6;
          canvas.drawCircle(Offset(x, y), r, p);
        }
      case 'night':
        // 반딧불: 노랗게 깜빡이는 작은 빛
        for (var i = 0; i < 16; i++) {
          final x = rng.nextDouble() * s.width;
          final y = s.height * (0.35 + rng.nextDouble() * 0.6);
          final a = (sin((t + rng.nextDouble()) * pi * 4) + 1) / 2;
          canvas.drawCircle(
            Offset(x + sin(t * pi * 2 + i) * 5, y),
            6,
            Paint()
              ..color = Color.fromRGBO(255, 230, 120, 0.25 * a)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
          );
          canvas.drawCircle(
            Offset(x + sin(t * pi * 2 + i) * 5, y),
            2,
            Paint()..color = Color.fromRGBO(255, 240, 160, 0.5 + 0.5 * a),
          );
        }
      case 'evening':
        // 위쪽은 노을빛, 아래로 옅어진다
        canvas.drawRect(
          Offset.zero & s,
          Paint()
            ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0x55FF9A5C), Color(0x00FF9A5C)],
            ).createShader(Offset.zero & s),
        );
      default:
        // 낮: 햇살 한 줄기
        canvas.drawRect(
          Offset.zero & s,
          Paint()
            ..shader = const RadialGradient(
              center: Alignment(0.9, -1),
              radius: 1.1,
              colors: [Color(0x40FFF4C0), Color(0x00FFF4C0)],
            ).createShader(Offset.zero & s),
        );
    }
  }

  @override
  bool shouldRepaint(_Fx o) => o.t != t;
}
