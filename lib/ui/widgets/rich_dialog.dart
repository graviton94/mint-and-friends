import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../theme.dart';
import 'fit_line.dart';
import 'confetti.dart';
import 'frame_box.dart';
import 'icon_text.dart';
import 'why_tap.dart';
import 'round_frame.dart';

/// 판촉 · 안내 큰 창 (D-276): 위는 그림 띠(배너 그림 또는 색 바탕 + 큰 그림), 빨간 꼬리표,
/// 큰 제목, 칸 묶음, 두 줄 버튼(이름 + 가격), 아래 '다음에'. 정원 패스 끝 알림과 같은 틀.
class RichDialog extends StatelessWidget {
  const RichDialog({
    super.key,
    required this.band,
    required this.title,
    required this.body,
    this.cta = '',
    this.actions,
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
    this.bandRatio,
    this.front,
    this.closable = true,
    this.titleSize = 22,
    this.titleLines = 1,
    this.fadeFrom = 0.65,
    this.crest,
    this.crestRise = 0,
    this.party = false,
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

  /// 버튼이 여럿인 창 (에너지): [cta] 대신 이 버튼들을 아래에 붙박아 둔다.
  final List<Widget>? actions;
  final String? later;
  final VoidCallback? onClose;

  /// 버튼 아래 작은 줄 (청약철회 안내 등).
  final Widget? footer;

  /// 그림 띠의 가로 ÷ 세로 (비우면 2.1, 낮은 화면은 2.6).
  final double? bandRatio;

  /// 그림 띠 앞에 서는 것 (친구 · 말풍선). 종이색으로 번지는 자리보다 앞이라 발밑까지 또렷하다.
  final Widget? front;

  /// 오른쪽 위 X. 버튼 하나로 이어지는 장면에서는 뺀다.
  final bool closable;
  final double titleSize;

  /// 제목이 길 때 나눌 수 있는 줄 수 (원격 공지처럼 길이를 모르는 글).
  final int titleLines;

  /// 그림 띠가 종이색으로 번지기 시작하는 높이 (0~1).
  final double fadeFrom;

  /// 위 가운데 테두리에 걸치는 메달. 창 밖으로 [crestRise] 만큼 올라간다.
  final Widget? crest;
  final double crestRise;

  /// 창 위쪽에서 꽃가루가 터져 창 둘레로 흩날린다 (창 뒤라 글자 · 버튼을 가리지 않는다, D-202).
  final bool party;

  // 꽃가루는 창에 붙여 둔다: 화면 맨 위에 두면 터지는 순간이 화면 밖이다 (D-388)
  Widget _crested(Widget card) => Stack(
    clipBehavior: Clip.none,
    children: [
      Positioned(
        top: -130,
        left: 0,
        right: 0,
        child: IgnorePointer(
          child: Center(
            child: party ? const ConfettiBurst(width: 230) : const SizedBox(),
          ),
        ),
      ),
      card,
      if (crest != null)
        Positioned(
          top: -crestRise,
          left: 0,
          right: 0,
          child: IgnorePointer(
            child: RepaintBoundary(child: Center(child: crest)),
          ),
        ),
    ],
  );

  /// 내용은 길면 구르고, [actions] 는 늘 아래에 보인다.
  Widget _pinned(Widget content) => actions == null
      ? SingleChildScrollView(child: RepaintBoundary(child: content))
      : Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: SingleChildScrollView(
                child: RepaintBoundary(child: content),
              ),
            ),
            if (actions!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, a) in actions!.indexed) ...[
                      if (i > 0) const SizedBox(height: 8),
                      a,
                    ],
                  ],
                ),
              ),
          ],
        );

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final close = onClose ?? () => Navigator.pop(context);
    final side = size.width < 360 ? 12.0 : 20.0;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.fromLTRB(side, 16 + crestRise, side, 16),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: _crested(
          RoundFrame(
            radius: 24,
            line: const Color(0xFFF0D9A0),
            shadow: const [BoxShadow(color: Color(0x55000000), blurRadius: 24)],
            // 띠 · 앞줄 · 글을 따로 그린다 (D-403): 띠가 움직일 때 글과 버튼까지 다시 그리지 않게
            child: _pinned(
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      AspectRatio(
                        aspectRatio:
                            bandRatio ?? (size.height < 700 ? 2.6 : 2.1),
                        child: ClipRect(child: RepaintBoundary(child: band)),
                      ),
                      // 아래로 갈수록 종이색으로 번지게
                      PaperFade(from: fadeFrom),
                      if (tag != null)
                        Positioned(
                          left: 12,
                          // 긴 언어도 닫기 단추 밑으로 들어가지 않게
                          right: closable ? 50 : 12,
                          top: 12,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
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
                          ),
                        ),
                      if (front != null)
                        Positioned.fill(child: RepaintBoundary(child: front!)),
                      if (closable)
                        Positioned(
                          right: 6,
                          top: 6,
                          child: CloseX(onTap: close),
                        ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (titleLines > 1)
                          FitLine(
                            title,
                            maxLines: titleLines,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: titleSize,
                              height: 1.2,
                              color: const Color(0xFF5A3B1E),
                            ),
                          )
                        else
                          FitLine.oneLine(
                            title,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: titleSize,
                              color: const Color(0xFF5A3B1E),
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
                        if (actions == null) const SizedBox(height: 12),
                        if (actions == null)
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
                        else if (actions == null)
                          const SizedBox(height: 6),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// 그림 띠 안에 놓는 물건. 크기 · 자리는 띠에 대한 비율이라 어느 폭에서나 같은 구도.
class BandProp {
  const BandProp(this.art, this.size, this.x, this.y);
  final ArtRef art;

  /// 띠 높이의 몇 배.
  final double size;

  /// 가운데 자리 (0 ~ 1).
  final double x, y;
}

/// 위 그림 띠.
class RichBand {
  /// 정원 배경 + 빛살 + 큰 그림 + 소품 (배너 그림이 따로 없는 상품, D-353).
  /// [bg] = `assets/art/areas/` 의 그림, 못 찾으면 [colors] 바탕.
  static Widget scene({
    required String bg,
    required BandProp hero,
    required List<Color> colors,
    List<BandProp> props = const [],
  }) {
    final back = ArtRef('assets/art/areas/${bg}_bg.webp', '');
    return LayoutBuilder(
      builder: (_, c) {
        final h = c.maxHeight, w = c.maxWidth;
        Widget put(Widget child, double size, double x, double y) => Positioned(
          left: w * x - h * size / 2,
          top: h * y - h * size / 2,
          child: child,
        );
        final rays = Art.frame('rays');
        return Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.hardEdge,
          children: [
            if (back.available)
              Image.asset(
                back.path,
                fit: BoxFit.cover,
                alignment: const Alignment(0, -0.85),
                filterQuality: FilterQuality.medium,
              )
            else
              DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(colors: colors),
                ),
              ),
            if (rays.available)
              put(
                Opacity(
                  opacity: 0.7,
                  child: ArtImage(rays, size: h * hero.size * 1.5),
                ),
                hero.size * 1.5,
                hero.x,
                hero.y,
              ),
            for (final p in [...props, hero])
              put(ArtImage(p.art, size: h * p.size), p.size, p.x, p.y),
          ],
        );
      },
    );
  }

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
            SizedBox(
              height: 24,
              child: Center(
                child: FitLine.oneLine(
                  value!,
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.2,
                    color: Color(0xFF3E8E4E),
                  ),
                ),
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
