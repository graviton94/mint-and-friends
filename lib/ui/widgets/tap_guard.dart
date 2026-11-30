import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// 창이 막 떴을 때 잠깐 누름을 받지 않는다 (D-143).
/// 바구니를 연달아 누르다 에너지 창이 뜨면, 이어진 누름이 창 안의 버튼(다이아 · 결제)에 들어가는 일을 막는다.
class TapGuard extends StatefulWidget {
  const TapGuard({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 600),
  });
  final Widget child;
  final Duration duration;

  @override
  State<TapGuard> createState() => _TapGuardState();
}

class _TapGuardState extends State<TapGuard> {
  bool _armed = true;
  Timer? _t;

  @override
  void initState() {
    super.initState();
    _t = Timer(widget.duration, () {
      if (mounted) setState(() => _armed = false);
    });
  }

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AbsorbPointer(absorbing: _armed, child: widget.child);
}
