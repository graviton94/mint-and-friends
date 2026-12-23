import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../services/audio_service.dart';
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

/// 설명이 필요한 말 옆의 작은 물음표 (D-325). 말이나 물음표를 누르면 위에 한 줄로 알려 준다.
/// 설명은 모두 이 모양 하나로 (화면에 글을 늘리지 않는다).
class HintLabel extends StatelessWidget {
  const HintLabel({super.key, required this.hint, required this.child});
  final String hint;
  final Widget child;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    hint: hint.replaceAll(RegExp(r'\[\[[^\]]*\]\] ?'), ''),
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        sfx(Sfx.tap);
        TopToast.show(context, hint);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(child: child),
          const SizedBox(width: 5),
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3D0),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFFB98A4E), width: 1.5),
            ),
            child: const Text(
              '?',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                fontSize: 12,
                height: 1.1,
                color: Color(0xFF7A5230),
              ),
            ),
          ),
        ],
      ),
    ),
  );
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
