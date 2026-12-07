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

Widget _label(String text) => IconText(text, style: _labelStyle, maxLines: 1);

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
  });
  final String text;
  final VoidCallback? onPressed;
  final SetKind kind;

  @override
  Widget build(BuildContext context) {
    final child = FittedBox(fit: BoxFit.scaleDown, child: _label(text));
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
