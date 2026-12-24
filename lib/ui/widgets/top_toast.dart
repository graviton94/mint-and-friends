import 'package:material_ui/material_ui.dart';

import 'frame_box.dart';
import 'icon_text.dart';

/// 화면 위에서 내려오는 알림 (창 · 시트 위에도 보인다). 보상 받기 · 안내 문구 공용.
class TopToast {
  static final List<OverlayEntry> _live = [];
  static final Set<String> _texts = {};

  static void show(BuildContext context, String text) {
    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        // 앱 맨 위 내비게이터의 context 로 부르면 그 안의 오버레이를 찾지 못한다 (D-142: 결제 · 방치 보상 창이 안 떴다)
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;
    // 같은 말이 이미 떠 있으면 한 번만 (D-322: 못 누르는 버튼을 거듭 누를 때 쌓이지 않게)
    if (!_texts.add(text)) return;
    late OverlayEntry e;
    final slot = _live.length;
    e = OverlayEntry(
      builder: (ctx) => Positioned(
        left: 20,
        right: 20,
        top: MediaQuery.paddingOf(ctx).top + 62 + slot * 52,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            builder: (_, v, child) => Opacity(
              opacity: v.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, (1 - v) * -28),
                child: child,
              ),
            ),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xF7FFF8EA),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF7A5230),
                    width: 2.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x33000000),
                      blurRadius: 8,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: IconText(
                    text,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF3A2E22),
                      fontSize: 15,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    _live.add(e);
    overlay.insert(e);
    // 긴 설명(D-325)은 읽을 시간을 더 준다
    final ms = (1200 + 60 * text.length).clamp(2400, 5000);
    Future.delayed(Duration(milliseconds: ms), () {
      e.remove();
      _live.remove(e);
      _texts.remove(text);
    });
  }

  /// 새 아이템 발견처럼 축하할 일: 그림 + 제목 + 설명이 든 큰 카드가 위에서 내려온다.
  static void celebrate(
    BuildContext context, {
    required Widget art,
    required String title,
    required String sub,
    String? note,
    String? group,
    // 새 기능 안내 (D-323): 설명이 두 줄이라 글씨는 보통, 읽을 시간은 넉넉히
    bool tip = false,
    // 자주 뜨는 카드(새 단계 발견): 부탁 말풍선을 오래 가리지 않게 짧게
    bool brief = false,
    // 읽을 글이 두세 줄인 카드(친구 이야기 토막): 글씨는 조금 작게, 끝까지 읽을 시간 (D-365)
    bool slow = false,
  }) {
    final overlay =
        Overlay.maybeOf(context, rootOverlay: true) ??
        // 앱 맨 위 내비게이터의 context 로 부르면 그 안의 오버레이를 찾지 못한다 (D-142: 결제 · 방치 보상 창이 안 떴다)
        Navigator.maybeOf(context, rootNavigator: true)?.overlay;
    if (overlay == null) return;
    // 한꺼번에 여러 장(부탁 전달 → 도장 · 앨범 · 부탁 횟수 보상 …)이면 겹치지 않게 차례로
    // 같은 묶음(group)은 마지막 한 장만: 강화를 연달아 사면 카드가 뒤늦게 하나씩 100장 뜨던 문제 (D-186)
    if (group != null) {
      _cardQueue.removeWhere((c) => c.$1 == group);
      if (_showingGroup == group) _finishNow?.call();
    }
    _cardQueue.add((
      group,
      () => _celebrateNow(
        overlay,
        art,
        title,
        sub,
        note,
        group,
        tip,
        brief,
        slow,
      ),
    ));
    if (!celebrating.value) _nextCard();
  }

  static String? _showingGroup;
  static VoidCallback? _finishNow;

  /// 큰 창이 뜰 때 지금 카드는 바로 치운다 (D-323: 발견 카드가 레벨업 숫자를 가렸다).
  static void finishCard() => _finishNow?.call();

  /// 축하 카드가 떠 있는 동안 true (홈 화면의 한 줄 알림이 카드 아래로 비켜선다).
  static final ValueNotifier<bool> celebrating = ValueNotifier(false);
  static final List<(String?, VoidCallback)> _cardQueue = [];

  static void _nextCard() {
    if (_cardQueue.isEmpty) {
      celebrating.value = false;
      return;
    }
    celebrating.value = true;
    _cardQueue.removeAt(0).$2();
  }

  static void _celebrateNow(
    OverlayState overlay,
    Widget art,
    String title,
    String sub,
    String? note,
    String? group,
    bool tip,
    bool brief,
    bool slow,
  ) {
    if (!overlay.mounted) {
      _nextCard();
      return;
    }
    late OverlayEntry e;
    e = OverlayEntry(
      // 좁은 폰(320)에서는 여백 · 그림을 줄여 글 칸을 넓힌다 (D-200: 일본어 설명이 세 줄로 쌓였다)
      builder: (ctx) => Positioned(
        left: MediaQuery.sizeOf(ctx).width < 360 ? 12 : 24,
        right: MediaQuery.sizeOf(ctx).width < 360 ? 12 : 24,
        top: MediaQuery.paddingOf(ctx).top + 70,
        child: IgnorePointer(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 420),
            curve: Curves.elasticOut,
            builder: (_, v, child) => Transform.translate(
              offset: Offset(0, (1 - v) * -60),
              child: Opacity(opacity: v.clamp(0.0, 1.0), child: child),
            ),
            child: Center(
              child: Container(
                padding: EdgeInsets.fromLTRB(10, 8, slow ? 14 : 20, 8),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [Color(0xFFFFF9E6), Color(0xFFFFEBB8)],
                  ),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFD9A441), width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44000000),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      GlowHalo(
                        size: slow || MediaQuery.sizeOf(ctx).width < 360
                            ? 68
                            : 84,
                        child: art,
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IconText(
                              title,
                              style: TextStyle(
                                fontSize: tip ? 17 : 14,
                                color: const Color(0xFFB07A1C),
                              ),
                            ),
                            IconText(
                              sub,
                              style: TextStyle(
                                fontSize: tip
                                    ? 14
                                    : slow
                                    ? 16
                                    : 19,
                                height: tip || slow ? 1.3 : null,
                                color: const Color(0xFF3A2E22),
                              ),
                            ),
                            // 셋째 줄: 짧은 보충 (반짝 아이템 설명 등)
                            if (note != null)
                              IconText(
                                note,
                                style: TextStyle(
                                  fontSize: slow ? 14 : 15,
                                  color: const Color(0xFF7A5230),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(e);
    var done = false;
    void finish() {
      if (done) return;
      done = true;
      if (_finishNow == finish) {
        _finishNow = null;
        _showingGroup = null;
      }
      e.remove();
      Future.delayed(const Duration(milliseconds: 120), _nextCard);
    }

    _showingGroup = group;
    _finishNow = finish;
    // 기다리는 카드가 있으면 조금 짧게
    final ms = tip || slow
        ? 4200
        : brief
        ? 1600
        : (_cardQueue.isEmpty ? 2800 : 1900);
    Future.delayed(Duration(milliseconds: ms), finish);
  }
}
