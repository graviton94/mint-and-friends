// 정원의 선물 상자 (D-461): 첫날에는 '내일 열려요', 다음 날에는 깡충깡충 뛰며 열어 달라고 한다.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../i18n/l10n.dart';
import '../../services/audio_service.dart';
import '../widgets/fit_line.dart';

class GiftBox extends StatefulWidget {
  const GiftBox({
    super.key,
    required this.size,
    required this.ready,
    required this.onTap,
    this.side = false,
  });
  final double size;
  final bool ready;

  /// 이름표를 상자 오른쪽에 (위에 띄우면 옆 장식의 값 표를 가리는 자리).
  final bool side;

  /// 기다리는 상자는 바로, 열리는 상자는 뚜껑이 열린 뒤에 부른다.
  final VoidCallback onTap;

  /// 상자가 놓이는 바닥 자리 (정원 그림 대비 0~1). 장식 여덟 자리 · 랜드마크와 겹치지 않는 앞쪽.
  static (double, double) spotOf(String area) => switch (area) {
    'yard' => (0.44, 0.98),
    'pond' => (0.41, 0.98),
    'starry_hill' => (0.58, 0.98),
    'mushroom_forest' => (0.64, 0.98),
    'cloud_garden' ||
    'bamboo_garden' ||
    'candy_village' ||
    'hot_spring' => (0.60, 0.98),
    _ => (0.50, 0.98),
  };

  @override
  State<GiftBox> createState() => _GiftBoxState();
}

class _GiftBoxState extends State<GiftBox> with TickerProviderStateMixin {
  late final _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.ready) _hop.repeat();
  }

  @override
  void dispose() {
    _hop.dispose();
    _open.dispose();
    super.dispose();
  }

  Future<void> _tap() async {
    if (_open.isAnimating) return;
    if (widget.ready) {
      sfx(Sfx.unlock);
      await _open.forward(from: 0);
    }
    if (mounted) widget.onTap();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: _tap,
      child: AnimatedBuilder(
        animation: Listenable.merge([_hop, _open]),
        builder: (_, _) {
          final opening = _open.value > 0;
          // 1.8초마다 두 번 깡충
          final t = _hop.value * 3;
          final hop = opening || t > 2 ? 0.0 : sin((t % 1) * pi) * s * 0.16;
          final pop = Curves.elasticOut.transform(min(1, _open.value * 1.4));
          return Stack(
            alignment: Alignment.bottomCenter,
            clipBehavior: Clip.none,
            children: [
              Positioned(
                bottom: hop,
                child: Transform.scale(
                  scale: opening ? 0.9 + 0.45 * pop : 1,
                  alignment: Alignment.bottomCenter,
                  child: ArtImage(
                    Art.icon(opening ? 'renew_gift_open' : 'renew_gift_closed'),
                    size: s,
                  ),
                ),
              ),
              if (!opening)
                Positioned(
                  left: widget.side ? 60 + s * 0.55 : null,
                  bottom: widget.side ? s * 0.5 : s + 2 + hop,
                  child: _tag(widget.ready),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _tag(bool ready) => Container(
    constraints: const BoxConstraints(maxWidth: 120),
    padding: const EdgeInsets.fromLTRB(9, 2, 9, 3),
    decoration: BoxDecoration(
      color: ready ? const Color(0xFFFFE9A6) : const Color(0xF2FFFFFF),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: ready ? const Color(0xFFF2B33D) : const Color(0xFFBBA98A),
        width: 1.5,
      ),
    ),
    child: FitLine.oneLine(
      tr(ready ? 'giftBox.open' : 'giftBox.wait'),
      style: TextStyle(
        fontSize: 13,
        color: ready ? const Color(0xFF9A4B00) : const Color(0xFF5C4A33),
      ),
    ),
  );
}
