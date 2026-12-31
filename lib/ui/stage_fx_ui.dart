// 정원 배경 효과 사기 (D-435) · 다 꾸민 정원 미리 보기 (기다리는 창도 쓴다).
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/finale.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart' show areaName;
import '../services/audio_service.dart';
import 'garden/garden_scene.dart' show GardenScene;
import 'garden/stage_fx.dart';
import 'widgets/prose_text.dart';
import 'widgets/rich_dialog.dart';

/// 장식과 랜드마크를 모두 놓은 모습 (내가 놓았는지와 상관없이).
class GardenPreview extends StatelessWidget {
  const GardenPreview({
    super.key,
    required this.area,
    required this.w,
    required this.h,
  });
  final AreaDef area;
  final double w, h;

  @override
  Widget build(BuildContext context) {
    final cw = max(w, h * 1.5), ch = cw / 1.5;
    final left = (w - cw) / 2, top = h - ch;
    final sz = cw * GardenScene.decorK;
    Widget at(ArtRef a, double x, double y, double z, [double up = .5]) =>
        Positioned(
          left: left + x * cw - z / 2,
          top: top + y * ch - z * up,
          child: ArtImage(a, size: z),
        );
    final items = <(double, Widget)>[
      for (final d in area.decor) (d.y, at(Art.decor(d), d.x, d.y, sz)),
      if (Landmarks.byArea[area.id] case final lm?)
        (
          area.landmarkY,
          at(
            ArtRef('assets/art/landmarks/${lm}_2.webp', ''),
            area.landmarkX,
            area.landmarkY,
            sz * Landmarks.scale * area.landmarkScale,
            1,
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    return Stack(
      clipBehavior: Clip.hardEdge,
      children: [
        Positioned(
          left: left,
          top: top,
          width: cw,
          height: ch,
          child: Image.asset(
            Art.areaBackground(area).path,
            fit: BoxFit.fill,
            filterQuality: FilterQuality.medium,
          ),
        ),
        for (final e in items) e.$2,
      ],
    );
  }
}

/// 위에서 효과가 돌아가는 것을 보고 산다. 샀으면 true.
Future<bool> showStageFxBuy(
  BuildContext context,
  GameState game,
  int area,
) async {
  sfx(Sfx.open);
  return await popDialog<bool>(
        context: context,
        barrierColor: const Color(0xAA1E1A14),
        builder: (_) => StageFxDialog(game: game, area: area),
      ) ??
      false;
}

class StageFxDialog extends StatefulWidget {
  const StageFxDialog({super.key, required this.game, required this.area});
  final GameState game;
  final int area;
  @override
  State<StageFxDialog> createState() => _StageFxDialogState();
}

class _StageFxDialogState extends State<StageFxDialog>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 10),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final def = Garden.areaAt(widget.area);
    final cost = StageFx.price(widget.area);
    return RichDialog(
      bandRatio: MediaQuery.sizeOf(context).height < 700 ? 1.5 : 1.15,
      fadeFrom: .93,
      band: LayoutBuilder(
        builder: (_, b) {
          final w = b.maxWidth, h = b.maxHeight;
          final cw = max(w, h * 1.5), ch = cw / 1.5;
          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              GardenPreview(area: def, w: w, h: h),
              for (final f in const [false, true])
                Positioned(
                  left: (w - cw) / 2,
                  top: h - ch,
                  width: cw,
                  height: ch,
                  child: RepaintBoundary(
                    child: CustomPaint(
                      painter: StageFxPainter(
                        _c,
                        () => 40 + _c.value * 600,
                        def.id,
                        front: f,
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      title: tr('stageFx.${def.id}'),
      titleSize: 26,
      subtitle: tr('stageFx.sub', {'name': areaName(def)}),
      body: [
        const SizedBox(height: 12),
        ProseText(
          tr('stageFx.keep'),
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            height: 1.4,
            color: Color(0xFF4A2F1B),
          ),
        ),
        const SizedBox(height: 14),
      ],
      cta: tr('stageFx.buy'),
      ctaSub: widget.game.stars >= cost
          ? '[[star]] ${fmt(cost.toDouble())}'
          : '[[star]] ${fmt(widget.game.stars.toDouble())}/${fmt(cost.toDouble())}',
      onCta: widget.game.stars >= cost
          ? () => Navigator.pop(context, true)
          : null,
      later: tr('renew.startLater'),
    );
  }
}
