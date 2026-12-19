import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../theme.dart';
import 'fit_line.dart';
import 'frame_box.dart';
import 'icon_text.dart';

/// 판촉 · 안내 큰 창 (D-276): 위는 그림 띠(배너 그림 또는 색 바탕 + 큰 그림), 빨간 꼬리표,
/// 큰 제목, 칸 묶음, 두 줄 버튼(이름 + 가격), 아래 '다음에'. 정원 패스 끝 알림과 같은 틀.
class RichDialog extends StatelessWidget {
  const RichDialog({
    super.key,
    required this.band,
    required this.title,
    required this.body,
    required this.cta,
    this.tag,
    this.tagColor = const Color(0xFFD8392A),
    this.subtitle,
    this.subtitleRed = false,
    this.ctaSub,
    this.ctaFrame = 'button_green',
    this.onCta,
    this.later,
    this.onClose,
    this.footer,
  });

  /// 위 그림 띠 ([RichBand.image] · [RichBand.art]).
  final Widget band;
  final String title;
  final String? subtitle;
  final bool subtitleRed;
  final List<Widget> body;
  final String? tag;
  final Color tagColor;
  final String cta;
  final String? ctaSub;
  final String ctaFrame;

  /// null 이면 버튼이 꺼진다.
  final VoidCallback? onCta;
  final String? later;
  final VoidCallback? onClose;

  /// 버튼 아래 작은 줄 (청약철회 안내 등).
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final close = onClose ?? () => Navigator.pop(context);
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(
        horizontal: size.width < 360 ? 12 : 20,
        vertical: 16,
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBF0),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFF0D9A0), width: 3),
            boxShadow: const [
              BoxShadow(color: Color(0x55000000), blurRadius: 24),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Stack(
                  children: [
                    AspectRatio(
                      aspectRatio: size.height < 700 ? 2.6 : 2.1,
                      child: band,
                    ),
                    // 아래로 갈수록 종이색으로 번지게
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                const Color(0x00FFFBF0),
                                const Color(0x00FFFBF0),
                                const Color(0xFFFFFBF0).withValues(alpha: 0.95),
                              ],
                              stops: const [0, 0.65, 1],
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (tag != null)
                      Positioned(
                        left: 12,
                        top: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: tagColor,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: IconText(
                            tag!,
                            style: const TextStyle(
                              fontSize: 13,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    Positioned(
                      right: 6,
                      top: 6,
                      child: IconButton(
                        onPressed: close,
                        icon: Container(
                          padding: const EdgeInsets.all(4),
                          decoration: const BoxDecoration(
                            color: Color(0xCCFFFFFF),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.close_rounded, size: 20),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FitLine.oneLine(
                        title,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 22,
                          color: Color(0xFF5A3B1E),
                        ),
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 2),
                        IconText(
                          subtitle!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: subtitleRed ? 16 : 14,
                            color: subtitleRed
                                ? const Color(0xFFD8392A)
                                : const Color(0xFF8A6A3A),
                          ),
                        ),
                      ],
                      ...body,
                      const SizedBox(height: 12),
                      SizedBox(
                        height: ctaSub == null ? 54 : 60,
                        child: FilledButton(
                          style: framedButton(
                            FilledButton.styleFrom(
                              backgroundColor: ctaFrame == 'button_purple'
                                  ? Palette.ad
                                  : null,
                            ),
                            ctaFrame,
                          ),
                          onPressed: onCta,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: IconText(
                                  cta,
                                  maxLines: 1,
                                  style: const TextStyle(
                                    fontSize: 20,
                                    height: 1.1,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              if (ctaSub != null)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: IconText(
                                    ctaSub!,
                                    maxLines: 1,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.1,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      ?footer,
                      if (later != null)
                        TextButton(
                          onPressed: close,
                          child: Text(
                            later!,
                            style: const TextStyle(
                              fontSize: 15,
                              color: Color(0xFF8A6A3A),
                            ),
                          ),
                        )
                      else
                        const SizedBox(height: 6),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 위 그림 띠.
class RichBand {
  /// 배너 그림 한 장 (없으면 [fallback]).
  static Widget image(String path, {required Widget fallback}) =>
      ArtRef(path, '').available
      ? Image.asset(path, fit: BoxFit.cover)
      : fallback;

  /// 색 바탕 + 가운데 큰 그림 (빛 번짐).
  static Widget art(Widget art, List<Color> colors) => DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: colors,
      ),
    ),
    child: Stack(
      fit: StackFit.expand,
      children: [
        // 가운데 빛
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 0.7,
              colors: [
                Colors.white.withValues(alpha: 0.75),
                Colors.white.withValues(alpha: 0),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 14, 12, 18),
          child: FittedBox(child: art),
        ),
      ],
    ),
  );
}

/// 칸 하나: 그림 + (큰 숫자) + 이름.
class RichTile extends StatelessWidget {
  const RichTile({
    super.key,
    required this.art,
    required this.label,
    this.value,
  });
  final ArtRef art;
  final String label;
  final String? value;

  @override
  Widget build(BuildContext context) {
    final short = MediaQuery.sizeOf(context).height < 700;
    return Container(
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFF0D9A0)),
      ),
      child: Column(
        children: [
          ArtImage(art, size: short ? 28 : 34),
          if (value != null)
            FitLine.oneLine(
              value!,
              style: const TextStyle(
                fontSize: 19,
                height: 1.2,
                color: Color(0xFF3E8E4E),
              ),
            ),
          const SizedBox(height: 2),
          SizedBox(
            height: 30,
            child: Center(
              child: FitLine(
                label,
                maxLines: 2,
                minScale: 0.85,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 12, height: 1.15),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 칸 줄: 3칸씩 끊어 여러 줄로.
class RichTiles extends StatelessWidget {
  const RichTiles(this.tiles, {super.key, this.perRow = 3});
  final List<Widget> tiles;
  final int perRow;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < tiles.length; r += perRow)
        Padding(
          padding: EdgeInsets.only(top: r == 0 ? 0 : 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var k = r; k < r + perRow; k++) ...[
                if (k > r) const SizedBox(width: 6),
                Expanded(child: k < tiles.length ? tiles[k] : const SizedBox()),
              ],
            ],
          ),
        ),
    ],
  );
}

/// 칸 묶음 위 작은 제목.
Widget richLabel(String s) => Padding(
  padding: const EdgeInsets.only(top: 10, bottom: 4),
  child: IconText(
    s,
    textAlign: TextAlign.center,
    style: const TextStyle(fontSize: 14, color: Color(0xFF8A6A3A)),
  ),
);
