import 'package:material_ui/material_ui.dart';

import '../../game/game_state.dart';
import 'confetti.dart';

/// 위에 다른 창이 떠 있는 동안 뒤의 창을 쉬게 한다 (D-453). 선물을 보내면 꽃가루가 날리는 도중에 서버 답이 와서
/// 뒤의 친구 목록을 통째로 다시 만드느라 꽃가루가 뚝뚝 끊겼다.
/// [resting] 이면 다시 만들기를 미루고, [awake] 가 울리면 밀린 것을 한 번에 한다.
class RestBehind extends StatefulWidget {
  const RestBehind({super.key, required this.child});
  final Widget child;

  static RestBehindState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<RestBehindState>();

  @override
  State<RestBehind> createState() => RestBehindState();
}

class RestBehindState extends State<RestBehind> {
  /// 위에 다른 창이 떠 있다.
  bool get covered => _covered;
  bool _covered = false;

  /// 뒤에 있고, 시간만 흘렀거나 꽃가루가 흩날리는 중.
  bool get resting =>
      _covered && (GameState.ticking || ConfettiBurst.falling.value > 0);

  /// 다시 앞으로 나왔거나 꽃가루가 다 졌다.
  final awake = _Bell();

  @override
  void initState() {
    super.initState();
    ConfettiBurst.falling.addListener(_calm);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final now = !(ModalRoute.isCurrentOf(context) ?? true);
    if (now == _covered) return;
    _covered = now;
    if (now) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) awake.ring();
    });
  }

  @override
  void dispose() {
    ConfettiBurst.falling.removeListener(_calm);
    awake.dispose();
    super.dispose();
  }

  void _calm() {
    if (_covered && ConfettiBurst.falling.value == 0) awake.ring();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Bell extends ChangeNotifier {
  void ring() => notifyListeners();
}
