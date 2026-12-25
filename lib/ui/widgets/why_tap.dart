import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../services/audio_service.dart';
import 'icon_text.dart';
import 'top_toast.dart';

/// 지금 못 누르는 버튼을 눌렀을 때 이유를 알려 준다 (D-322: 회색 버튼은 눌러도 아무 말이 없었다).
/// [why] 가 null 이면 [child] 그대로.
class WhyTap extends StatelessWidget {
  const WhyTap({super.key, required this.why, required this.child});
  final String? why;
  final Widget child;

  static void say(BuildContext context, String why) {
    sfx(Sfx.error);
    TopToast.show(context, why);
  }

  @override
  Widget build(BuildContext context) => why == null
      ? child
      : GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => say(context, why!),
          child: AbsorbPointer(child: child),
        );
}

/// 물음표 하나. 말 옆에는 작게, 창 제목 옆에는 크게 (D-395).
class AskDot extends StatelessWidget {
  const AskDot({super.key, this.size = 20});
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3D0),
      shape: BoxShape.circle,
      border: Border.all(color: const Color(0xFFB98A4E), width: 1.5),
    ),
    child: Text(
      '?',
      textScaler: TextScaler.noScaling,
      style: TextStyle(
        fontSize: size * .68,
        height: 1.1,
        color: const Color(0xFF7A5230),
      ),
    ),
  );
}

/// 설명이 필요한 말 옆의 작은 물음표 (D-325). 누르면 그 자리에 말풍선이 뜨고,
/// 다 읽고 아무 데나 누를 때까지 남는다 (D-395: 위에서 잠깐 내려오는 알림은 읽기 전에 사라졌다).
class HintLabel extends StatefulWidget {
  const HintLabel({super.key, required this.hint, required this.child});
  final String hint;
  final Widget child;
  @override
  State<HintLabel> createState() => _HintLabelState();
}

class _HintLabelState extends State<HintLabel> {
  final _dot = GlobalKey();

  void _open() {
    sfx(Sfx.tap);
    final nav = Navigator.of(context, rootNavigator: true);
    final box = _dot.currentContext?.findRenderObject() as RenderBox?;
    final root = nav.overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || root == null) return;
    final at = box.localToGlobal(box.size.center(Offset.zero), ancestor: root);
    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: '',
      barrierColor: const Color(0x33000000),
      transitionDuration: const Duration(milliseconds: 130),
      transitionBuilder: (_, a, _, child) =>
          FadeTransition(opacity: a, child: child),
      pageBuilder: (c, _, _) => _HintBubble(text: widget.hint, at: at),
    );
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: widget.hint.replaceAll(RegExp(r'\[\[[^\]]*\]\] ?'), ''),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _open,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: widget.child),
          const SizedBox(width: 5),
          AskDot(key: _dot),
        ],
      ),
    ),
  );
}

/// 물음표를 가리키는 말풍선. 화면 아래쪽 물음표면 위로 뜬다.
class _HintBubble extends StatelessWidget {
  const _HintBubble({required this.text, required this.at});
  final String text;
  final Offset at;
  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final below = at.dy < size.height * .62;
    const side = 20.0;
    return Material(
      type: MaterialType.transparency,
      child: Stack(
        children: [
          Positioned(
            left: side,
            right: side,
            top: below ? at.dy + 14 : null,
            bottom: below ? null : size.height - at.dy + 14,
            // 풍선을 눌러도 닫힌다
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: CustomPaint(
                painter: _BubblePainter(at.dx - side, below),
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    16,
                    below ? 25 : 14,
                    16,
                    below ? 14 : 25,
                  ),
                  child: IconText(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.4,
                      color: Color(0xFF4E3B29),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BubblePainter extends CustomPainter {
  const _BubblePainter(this.x, this.below);
  final double x;
  final bool below;
  @override
  void paint(Canvas c, Size s) {
    const t = 11.0;
    final body = Path()
      ..addRRect(
        RRect.fromLTRBR(
          0,
          below ? t : 0,
          s.width,
          below ? s.height : s.height - t,
          const Radius.circular(18),
        ),
      );
    final cx = x.clamp(28.0, s.width - 28.0);
    final base = below ? t + 3 : s.height - t - 3;
    final tail = Path()
      ..moveTo(cx - 11, base)
      ..lineTo(cx, below ? 0 : s.height)
      ..lineTo(cx + 11, base)
      ..close();
    final p = Path.combine(PathOperation.union, body, tail);
    c.drawShadow(p, const Color(0x88000000), 5, false);
    c.drawPath(p, Paint()..color = const Color(0xFFFFFBF0));
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFF7A5230),
    );
  }

  @override
  bool shouldRepaint(_BubblePainter o) => o.x != x || o.below != below;
}

/// 창 · 시트 · 안내의 닫기 버튼은 모두 이것 하나 (D-322: 갈색 X 와 흰 동그라미 X 가 섞여 있었다).
/// 누르는 자리는 그림보다 넓은 [tap].
class CloseX extends StatelessWidget {
  const CloseX({super.key, required this.onTap, this.size = 36, this.tap = 44});
  final VoidCallback onTap;
  final double size;
  final double tap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: MaterialLocalizations.of(context).closeButtonLabel,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox.square(
        dimension: tap,
        child: Center(
          child: Art.icon('close').available
              ? ArtImage(Art.icon('close'), size: size)
              : Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBF0),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF7A5230),
                      width: 2.5,
                    ),
                  ),
                  child: Icon(
                    Icons.close_rounded,
                    size: size * 0.6,
                    color: const Color(0xFF7A5230),
                  ),
                ),
        ),
      ),
    ),
  );
}
