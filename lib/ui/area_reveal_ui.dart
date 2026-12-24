// 새 정원 공개 (D-276 → D-359).
import 'dart:ui' show ImageFilter;

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'widgets/rich_dialog.dart';

/// 정원 그림 한 장: 안개 너머로 흐릿하던 것이 [clear] 만큼 또렷해진다.
/// 앞의 '다음 정원' 창(흐릿한 채)과 공개 창(또렷해짐)이 같은 그림이라 이어져 보인다.
class GardenView extends StatelessWidget {
  const GardenView(this.def, {super.key, this.clear});
  final AreaDef def;

  /// 비우면 흐릿한 채로 둔다.
  final Animation<double>? clear;

  @override
  Widget build(BuildContext context) {
    final bg = Art.areaBackground(def);
    if (!bg.available) return ColoredBox(color: Color(def.ground));
    final picture = Image.asset(
      bg.path,
      fit: BoxFit.cover,
      alignment: const Alignment(0, 0.2),
      filterQuality: FilterQuality.medium,
    );
    final mist = RepaintBoundary(
      child: Stack(
        fit: StackFit.expand,
        children: [
          ImageFiltered(
            imageFilter: ImageFilter.blur(sigmaX: 5, sigmaY: 5),
            child: picture,
          ),
          const ColoredBox(color: Color(0x40FFFFFF)),
        ],
      ),
    );
    final c = clear;
    if (c == null) return mist;
    return Stack(
      fit: StackFit.expand,
      children: [
        picture,
        AnimatedBuilder(
          animation: c,
          child: mist,
          builder: (_, child) => c.value >= 1
              ? const SizedBox.shrink()
              : Opacity(opacity: 1 - c.value, child: child),
        ),
      ],
    );
  }
}

/// '다음 정원' 창과 같은 카드에서 흐릿하던 그림이 천천히 또렷해지고, 친구가 조용히 모습을 보인다.
/// 움직이는 것은 그 둘뿐 (문 · 카메라 · 피어나는 장식 · 말풍선을 함께 내던 시안은 정신없다는 의견으로 뺐다).
class AreaReveal extends StatefulWidget {
  const AreaReveal({
    super.key,
    required this.def,
    required this.cast,
    this.more = false,
    this.again = false,
  });
  final AreaDef def;

  /// 그림 앞에 서는 친구와 입은 옷 (둘까지).
  final List<(String, String?)> cast;

  /// 뒤에 바구니 장이 더 있음 (버튼이 '다음').
  final bool more;

  /// 다시 찾은 정원 (n회차): 꼬리표만 다르다.
  final bool again;

  @override
  State<AreaReveal> createState() => _AreaRevealState();
}

class _AreaRevealState extends State<AreaReveal>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );
  late final _clear = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.14, 0.72, curve: Curves.easeInOut),
  );
  late final _meet = CurvedAnimation(
    parent: _c,
    curve: const Interval(0.62, 1, curve: Curves.easeOut),
  );

  @override
  void initState() {
    super.initState();
    sfx(Sfx.area);
    haptic(Haptic.tap);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _clear.dispose();
    _meet.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tag = 'area.tag.${widget.def.id}';
    return RichDialog(
      closable: false,
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.5 : 1.12,
      band: GardenView(widget.def, clear: _clear),
      front: LayoutBuilder(
        builder: (_, c) => Stack(
          children: [
            for (final (i, who) in widget.cast.indexed)
              _friend(who, i, c.maxWidth, c.maxHeight),
          ],
        ),
      ),
      tag: tr(widget.again ? 'area.again' : 'area.reveal'),
      tagColor: const Color(0xFF5E9E45),
      title: areaName(widget.def),
      titleSize: 26,
      subtitle: L10n.instance.has(tag) ? tr(tag) : null,
      body: const [SizedBox(height: 4)],
      cta: tr(widget.more ? 'area.next' : 'area.newGo'),
      onCta: () {
        sfx(Sfx.tap);
        Navigator.pop(context);
      },
    );
  }

  Widget _friend((String, String?) who, int i, double w, double h) {
    final (id, outfit) = who;
    final two = widget.cast.length > 1;
    final size = (h * 0.47).clamp(0.0, w * 0.42);
    final x = w * (two ? (i == 0 ? 0.31 : 0.69) : 0.5);
    final f = Friends.byId(id);
    return Positioned(
      left: x - size / 2,
      bottom: h * 0.02,
      width: size,
      height: size,
      child: AnimatedBuilder(
        animation: _meet,
        builder: (_, child) => Opacity(
          opacity: _meet.value,
          child: Transform.translate(
            offset: Offset(0, 8 * (1 - _meet.value)),
            child: child,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: size * 0.19,
              right: size * 0.19,
              bottom: 0,
              height: size * 0.12,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  shape: OvalBorder(),
                  color: Color(0x2E3A2A10),
                ),
              ),
            ),
            ArtImage(
              Art.friendPose(f, 'wave', outfit: outfit) ??
                  Art.friend(f, happy: true, outfit: outfit),
              size: size,
              flipX: i == 0 && two,
            ),
          ],
        ),
      ),
    );
  }
}
