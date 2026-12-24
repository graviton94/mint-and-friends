import 'package:material_ui/material_ui.dart';

import 'frame_box.dart';
import 'icon_text.dart';

/// 설정 화면 공통 모양 (D-175). 설정 안의 모든 영역 · 버튼은 이것만 쓴다.
/// - 영역: 제목(18) + 같은 크림색 패널 하나.
/// - 버튼: 높이 [kSetButtonH] 하나 · 폭은 영역 전체 (언어만 2 × 2). 주 버튼은 연두 캡슐,
///   보조는 흰 캡슐, 위험은 빨간 캡슐. 글자 크기도 하나 ([_label]).
const double kSetButtonH = 52;
const double kSetGap = 8;

const _labelStyle = TextStyle(fontSize: 17);

Widget _label(String text, [double? size]) => IconText(
  text,
  style: size == null ? _labelStyle : _labelStyle.copyWith(fontSize: size),
  maxLines: 1,
);

/// 버튼 여럿의 글자를 한 크기로 (D-201: 언어 버튼이 저마다 다르게 줄어 크기가 제각각이었다).
/// 가장 긴 글이 [width] 안에 들어가는 크기 (17 이하).
double setUniformSize(BuildContext context, List<String> labels, double width) {
  var widest = 0.0;
  for (final t in labels) {
    final tp = TextPainter(
      text: TextSpan(
        text: t,
        style: DefaultTextStyle.of(context).style.merge(_labelStyle),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    if (tp.width > widest) widest = tp.width;
  }
  final k = widest <= 0 ? 1.0 : (width / widest).clamp(0.0, 1.0);
  return _labelStyle.fontSize! * k;
}

/// 켜기 · 끄기 (게임 토글 그림: 위 = 켜짐, 아래 = 꺼짐). 그림이 없으면 기본 스위치.
class GameToggle extends StatelessWidget {
  const GameToggle({
    super.key,
    required this.value,
    required this.onChanged,
    this.width = 58,
  });
  final bool value;
  final ValueChanged<bool>? onChanged;
  final double width;

  static const _on = 'assets/art/frames/toggle_on.webp';
  static const _off = 'assets/art/frames/toggle_off.webp';

  @override
  Widget build(BuildContext context) {
    // 켜짐·꺼짐 그림이 따로 (412 × 210, 같은 높이). 잘리지 않게 통째로 그린다.
    final h = width * 210 / 412;
    return Semantics(
      toggled: value,
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: Opacity(
          opacity: onChanged == null ? 0.5 : 1,
          child: SizedBox(
            width: width,
            height: h,
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 140),
              child: Image.asset(
                value ? _on : _off,
                key: ValueKey(value),
                width: width,
                height: h,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                errorBuilder: (_, _, _) =>
                    Switch(value: value, onChanged: onChanged),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 크기 막대 (소리): 토글과 같은 초록 · 갈색 테두리. 왼쪽 끝이 꺼짐.
class GameSlider extends StatelessWidget {
  const GameSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.onEnd,
    this.label,
  });
  final double value;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onEnd;

  /// 화면 읽기 도구에 들려줄 이름.
  final String? label;

  @override
  Widget build(BuildContext context) => SliderTheme(
    data: const SliderThemeData(
      trackHeight: 14,
      trackShape: _BarTrack(),
      thumbShape: _BarThumb(),
      overlayShape: RoundSliderOverlayShape(overlayRadius: 14),
      overlayColor: Color(0x226CC58A),
      tickMarkShape: RoundSliderTickMarkShape(tickMarkRadius: 0),
      showValueIndicator: ShowValueIndicator.never,
    ),
    child: Semantics(
      label: label,
      child: Slider(
        value: value,
        divisions: 20,
        onChanged: onChanged,
        onChangeEnd: onEnd,
      ),
    ),
  );
}

const _barInk = Color(0xFF7A5230);

class _BarTrack extends SliderTrackShape with BaseSliderTrackShape {
  const _BarTrack();

  @override
  void paint(
    PaintingContext context,
    Offset offset, {
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required Animation<double> enableAnimation,
    required TextDirection textDirection,
    required Offset thumbCenter,
    Offset? secondaryOffset,
    bool isDiscrete = false,
    bool isEnabled = false,
  }) {
    final r = getPreferredRect(
      parentBox: parentBox,
      offset: offset,
      sliderTheme: sliderTheme,
    ).inflate(1);
    final all = RRect.fromRectAndRadius(r, Radius.circular(r.height / 2));
    context.canvas
      ..drawRRect(all, Paint()..color = const Color(0xFFE6D8BC))
      ..save()
      ..clipRRect(all)
      ..drawRect(
        Rect.fromLTRB(r.left, r.top, thumbCenter.dx, r.bottom),
        Paint()..color = const Color(0xFF6CC58A),
      )
      ..restore()
      ..drawRRect(
        all,
        Paint()
          ..color = _barInk
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
  }
}

class _BarThumb extends SliderComponentShape {
  const _BarThumb();
  static const double _r = 12;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_r);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    required bool isDiscrete,
    required TextPainter labelPainter,
    required RenderBox parentBox,
    required SliderThemeData sliderTheme,
    required TextDirection textDirection,
    required double value,
    required double textScaleFactor,
    required Size sizeWithOverflow,
  }) => context.canvas
    ..drawCircle(center, _r, Paint()..color = const Color(0xFFFFFBF0))
    ..drawCircle(
      center,
      _r - 1,
      Paint()
        ..color = _barInk
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
}

/// 영역: 제목 + 패널.
class SetSection extends StatelessWidget {
  const SetSection({super.key, required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 6),
          child: IconText(title, style: const TextStyle(fontSize: 18)),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF0),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFE6D8BC), width: 1.5),
          ),
          // 스위치 줄(ListTile)의 눌림 표시가 패널 위에 보이게
          child: Material(type: MaterialType.transparency, child: child),
        ),
      ],
    ),
  );
}

ButtonStyle _primary() => framedButton(
  FilledButton.styleFrom(
    minimumSize: const Size(double.infinity, kSetButtonH),
    padding: const EdgeInsets.symmetric(horizontal: 8),
  ),
  'button_green',
);

ButtonStyle _danger() => dangerButton().copyWith(
  padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 8)),
);

/// 버튼 종류.
enum SetKind { primary, secondary, danger }

/// 설정 버튼 하나 (모든 설정 버튼은 이것).
class SetButton extends StatelessWidget {
  const SetButton(
    this.text, {
    super.key,
    required this.onPressed,
    this.kind = SetKind.secondary,
    this.fontSize,
  });
  final String text;
  final VoidCallback? onPressed;
  final SetKind kind;

  /// 여러 버튼 글자를 한 크기로 맞출 때 ([setUniformSize]).
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final child = FittedBox(
      fit: BoxFit.scaleDown,
      child: _label(text, fontSize),
    );
    final b = switch (kind) {
      SetKind.primary => FilledButton(
        style: _primary(),
        onPressed: onPressed,
        child: child,
      ),
      SetKind.danger => FilledButton(
        style: _danger(),
        onPressed: onPressed,
        child: child,
      ),
      SetKind.secondary => TextButton(
        style: cancelButton(),
        onPressed: onPressed,
        child: child,
      ),
    };
    return SizedBox(height: kSetButtonH, child: b);
  }
}

/// 2개씩 줄 (언어 고르기): 모두 같은 폭 · 같은 높이.
class SetGrid extends StatelessWidget {
  const SetGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SetColumn(
    children: [
      for (var i = 0; i < children.length; i += 2)
        SetRow(
          children: [
            children[i],
            if (i + 1 < children.length) children[i + 1] else const SizedBox(),
          ],
        ),
    ],
  );
}

/// 같은 높이 · 같은 폭으로 나란히 (2개).
class SetRow extends StatelessWidget {
  const SetRow({super.key, required this.children, this.gap = kSetGap});
  final List<Widget> children;
  final double gap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) SizedBox(width: gap),
        Expanded(child: c),
      ],
    ],
  );
}

/// 버튼 · 줄 사이를 같은 간격으로 세로로.
class SetColumn extends StatelessWidget {
  const SetColumn({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (i, c) in children.indexed) ...[
        if (i > 0) const SizedBox(height: kSetGap),
        c,
      ],
    ],
  );
}
