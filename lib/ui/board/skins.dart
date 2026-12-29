// 화면 꾸미기 세트 (D-446): 배경 + 보드 + 칸 색이 한 벌. 색은 여기, 붙이는 조각 그림은 assets/art/skins/.
// 장식은 보드 테 위 · 칸 아래에 그려서 칸과 아이템을 가리지 않는다.
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/config.dart';
import '../theme.dart';

const _ink = Color(0xFF5A3A22);

class Skin {
  const Skin(
    this.id, {
    required this.top,
    required this.bottom,
    required this.rim,
    required this.bed,
    required this.a,
    required this.b,
    required this.lock,
    required this.hint,
    required this.ready,
    required this.spawn,
    required this.merge,
    this.fade = 1,
    this.wave = false,
    this.corner = (55, 10),
    this.crest = (74, 29),
  });
  final String id;

  /// 배경 위 · 아래, 보드 테 · 바닥.
  final Color top, bottom, rim, bed;

  bool get dark => top.computeLuminance() < .3;

  /// 열린 칸 두 색 (번갈아), 잠긴 칸, 부탁 칸, 막 생긴 칸.
  final Color a, b, lock, hint, ready;

  /// 저절로 놓을 빈칸 · 저절로 합칠 두 칸에 차오르는 색.
  final Color spawn, merge;

  /// 배경 무늬의 진하기 · 물결 무늬(기울이지 않고 크게).
  final double fade;
  final bool wave;

  /// 위 모서리 장식 (크기, 밖으로 나온 만큼) · 위 가운데 장식 (폭, 높이). 보드 폭 392 기준.
  final (double, double) corner, crest;

  /// 빈칸 · 잠긴 칸은 두 색을 아주 옅게 번갈아 (체크무늬).
  Color open(bool even) => even ? a : b;
  Color locked(bool even) => even ? lock : Color.lerp(lock, Colors.white, .13)!;
  Color vault(bool even) => Color.lerp(locked(even), a, .3)!;
  Color cell({required bool open, required bool vault, required bool even}) =>
      vault
      ? this.vault(even)
      : open
      ? this.open(even)
      : locked(even);

  ArtRef piece(String n) => ArtRef('assets/art/skins/${id}_$n.webp', '');
}

class Skins {
  static const List<Skin> all = [
    Skin(
      'flower',
      top: Color(0xFFFFF2F2),
      bottom: Color(0xFFF9D5DC),
      rim: Color(0xFF86B957),
      bed: Color(0xFFCBE3AF),
      a: Color(0xFFFFFCF6),
      b: Color(0xFFFCEBEA),
      lock: Color(0xFFB3D292),
      hint: Color(0xFFF9D0DA),
      ready: Color(0xFFFFDC80),
      spawn: Color(0xFF7CBF4E),
      merge: Color(0xFFF07F9B),
      fade: .6,
    ),
    Skin(
      'wood',
      top: Color(0xFFF1F5DC),
      bottom: Color(0xFFD3E0A9),
      rim: Color(0xFFA4662F),
      bed: Color(0xFFD8A56C),
      a: Color(0xFFFFF5E0),
      b: Color(0xFFF8E3BE),
      lock: Color(0xFFC28E59),
      hint: Color(0xFFDCEBAC),
      ready: Color(0xFFFFC563),
      spawn: Color(0xFFF28C38),
      merge: Color(0xFF7FBA3C),
      fade: .85,
    ),
    Skin(
      'pond',
      top: Color(0xFFEEF9FA),
      bottom: Color(0xFFCBE7EE),
      rim: Color(0xFF3C9A95),
      bed: Color(0xFF98D6CE),
      a: Color(0xFFF8FFFD),
      b: Color(0xFFDDF4EF),
      lock: Color(0xFF7EC2BA),
      hint: Color(0xFFD2ECAE),
      ready: Color(0xFFFFDF8A),
      spawn: Color(0xFF3BB2CC),
      merge: Color(0xFFF27F98),
      wave: true,
      crest: (68, 34),
    ),
    Skin(
      'candy',
      top: Color(0xFFECFBF4),
      bottom: Color(0xFFBDEAD9),
      rim: Color(0xFFEE7BA3),
      bed: Color(0xFFFFCADA),
      a: Color(0xFFFFFFFF),
      b: Color(0xFFE5F8EF),
      lock: Color(0xFFF3AFC6),
      hint: Color(0xFFBDEFD9),
      ready: Color(0xFFFFE07E),
      spawn: Color(0xFFFF7AA6),
      merge: Color(0xFF4FC598),
      fade: .42,
      corner: (57, 6),
    ),
    Skin(
      'beach',
      top: Color(0xFFEAF9FE),
      bottom: Color(0xFFC4E9F7),
      rim: Color(0xFF3AA3D2),
      bed: Color(0xFFF3D79B),
      a: Color(0xFFFFFDF5),
      b: Color(0xFFFDF0D0),
      lock: Color(0xFFE0C080),
      hint: Color(0xFFBEE7F7),
      ready: Color(0xFFFFC98C),
      spawn: Color(0xFF35B0E4),
      merge: Color(0xFFFF8873),
      wave: true,
      crest: (68, 34),
    ),
    Skin(
      'night',
      top: Color(0xFF3D3F82),
      bottom: Color(0xFF6E65AF),
      rim: Color(0xFFE3B95A),
      bed: Color(0xFF53559B),
      a: Color(0xFFDEDFFB),
      b: Color(0xFFCBCCF3),
      lock: Color(0xFF6D6FB4),
      hint: Color(0xFFE8C9F6),
      ready: Color(0xFFFFD873),
      spawn: Color(0xFFFFC23A),
      merge: Color(0xFF9C64E0),
      fade: .8,
      corner: (58, 11),
    ),
    Skin(
      'autumn',
      top: Color(0xFFFFF7DF),
      bottom: Color(0xFFFAE0A3),
      rim: Color(0xFFB4582A),
      bed: Color(0xFFE8A465),
      a: Color(0xFFFFFAEE),
      b: Color(0xFFFFEACA),
      lock: Color(0xFFD48E52),
      hint: Color(0xFFE3E39E),
      ready: Color(0xFFFFC64F),
      spawn: Color(0xFFF5A31F),
      merge: Color(0xFFFF8442),
      fade: .34,
      corner: (58, 11),
      crest: (68, 34),
    ),
    Skin(
      'snow',
      top: Color(0xFFEDF6FE),
      bottom: Color(0xFFBDD8F2),
      rim: Color(0xFF6B9BD4),
      bed: Color(0xFFB2CEED),
      a: Color(0xFFFFFFFF),
      b: Color(0xFFE7F1FC),
      lock: Color(0xFF98BBE2),
      hint: Color(0xFFC0EEE6),
      ready: Color(0xFFFFD78E),
      spawn: Color(0xFF49A3EC),
      merge: Color(0xFFFF827C),
      fade: .85,
      crest: (62, 41),
    ),
  ];

  /// 쓰고 있는 세트 (null = 원래 초록 화면). 그림이 없으면 원래 모습으로.
  static Skin? of(String? id) => id == null
      ? null
      : all.where((s) => s.id == id && s.piece('tl').available).firstOrNull;
}

/// 화면 전체 배경: 두 색 + 옅은 무늬 조각. 세트가 없으면 원래 배경.
class SkinBack extends StatelessWidget {
  const SkinBack({super.key, required this.skin});
  final Skin? skin;

  @override
  Widget build(BuildContext context) {
    final s = skin;
    final back = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [s?.top ?? Palette.bgTop, s?.bottom ?? Palette.bgBottom],
        ),
      ),
    );
    if (s == null) return back;
    return RepaintBoundary(
      child: LayoutBuilder(
        builder: (_, b) {
          final r = Random(7);
          final fade = AlwaysStoppedAnimation(s.fade);
          Widget one() {
            final size = (s.wave ? 34 : 20) + r.nextDouble() * 6;
            return Transform.rotate(
              angle: s.wave ? 0 : r.nextDouble() * 1.2 - .6,
              child: Image.asset(
                s.piece('pat').path,
                width: size,
                height: size,
                opacity: fade,
              ),
            );
          }

          return Stack(
            clipBehavior: Clip.hardEdge,
            children: [
              Positioned.fill(child: back),
              for (var y = 0.0, k = 0; y < b.maxHeight; y += 62, k++)
                for (var x = k.isEven ? 6.0 : 50.0; x < b.maxWidth; x += 88)
                  Positioned(
                    left: x + r.nextDouble() * 10,
                    top: y + r.nextDouble() * 12,
                    child: one(),
                  ),
            ],
          );
        },
      ),
    );
  }
}

/// 보드 장식: 테 위에 얹되 칸 아래에 그린다. [zoom] 은 작은 미리보기에서 조금 크게.
class SkinOrn extends StatelessWidget {
  const SkinOrn({super.key, required this.skin, this.zoom = 1});
  final Skin skin;
  final double zoom;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, b) {
      final k = b.maxWidth / 392 * zoom;
      Widget im(String n, double w, double h) => Image.asset(
        skin.piece(n).path,
        width: w * k,
        height: h * k,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      );
      Widget flip(Widget w) => Transform.flip(flipX: true, child: w);
      final (cw, cy) = skin.corner;
      // 아주 좁은 화면에서는 위 가운데 장식이 정원 테에 닿지 않게 줄인다
      final tight = zoom == 1 && b.maxWidth < 330 ? .74 : 1.0;
      final (tw, th) = (skin.crest.$1 * tight, skin.crest.$2 * tight);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: -cy * .75 * k,
            top: -cy * k,
            child: im('tl', cw, cw),
          ),
          Positioned(
            right: -cy * .75 * k,
            top: -cy * k,
            child: flip(im('tl', cw, cw)),
          ),
          Positioned(
            top: (9 - th) * k,
            left: (b.maxWidth - tw * k) / 2,
            child: im('top', tw, th),
          ),
          Positioned(left: -8 * k, bottom: -9 * k, child: im('bl', 46, 46)),
          Positioned(
            right: -8 * k,
            bottom: -9 * k,
            child: flip(im('bl', 46, 46)),
          ),
        ],
      );
    },
  );
}

/// 보드판: 진한 외곽선 → 색 테 → 바닥. 칸은 전부 바닥 안쪽에 ([pad]).
class SkinBoard extends Decoration {
  const SkinBoard(this.skin);
  final Skin skin;
  static const double pad = 8.5;

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _BoardPainter(skin);
  @override
  bool operator ==(Object other) => other is SkinBoard && other.skin == skin;
  @override
  int get hashCode => skin.hashCode;
}

class _BoardPainter extends BoxPainter {
  _BoardPainter(this.s);
  final Skin s;

  @override
  void paint(Canvas c, Offset o, ImageConfiguration cfg) {
    final r = RRect.fromRectAndRadius(o & cfg.size!, const Radius.circular(22));
    c.drawRRect(
      r.shift(const Offset(0, 4)),
      Paint()
        ..color = const Color(0x22000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    c.drawRRect(r, Paint()..color = _ink);
    c.drawRRect(r.deflate(2.2), Paint()..color = s.rim);
    c.drawRRect(
      r.deflate(3.6),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = Colors.white.withValues(alpha: .45),
    );
    c.drawRRect(r.deflate(5.8), Paint()..color = Color.lerp(s.rim, _ink, .28)!);
    c.drawRRect(
      RRect.fromLTRBR(
        r.left + 5.8,
        r.top + 7.2,
        r.right - 5.8,
        r.bottom - 5.8,
        const Radius.circular(16),
      ),
      Paint()..color = s.bed,
    );
  }
}

/// 칸: 원래 칸 그림과 같은 깊이 (테 → 위 · 왼쪽 그늘 → 아래 · 오른쪽 빛 한 줄 → 평평한 바닥).
class SkinCell extends Decoration {
  const SkinCell(this.skin, this.color, this.radius);
  final Skin skin;
  final Color color;
  final double radius;

  /// 평평한 바닥까지의 여백 (칸 크기 55 기준 비율): 차오르는 색은 이 안에만.
  static EdgeInsets inset(double size) => EdgeInsets.fromLTRB(
    size * 3.6 / 55,
    size * 5 / 55,
    size * 3.8 / 55,
    size * 3.8 / 55,
  );
  static double floorRadius(double size, double radius) =>
      max(2, radius - 2.6 * size / 55);

  @override
  BoxPainter createBoxPainter([VoidCallback? onChanged]) => _CellPainter(this);
  @override
  bool operator ==(Object other) =>
      other is SkinCell &&
      other.skin == skin &&
      other.color == color &&
      other.radius == radius;
  @override
  int get hashCode => Object.hash(skin, color, radius);
}

class _CellPainter extends BoxPainter {
  _CellPainter(this.d);
  final SkinCell d;

  @override
  void paint(Canvas c, Offset o, ImageConfiguration cfg) {
    final box = o & cfg.size!, u = box.width / 55, col = d.color;
    final r = RRect.fromRectAndRadius(box, Radius.circular(d.radius));
    final rim = d.skin.rim;
    c.drawRRect(
      r,
      Paint()..color = Color.lerp(col, Color.lerp(rim, _ink, .15), .5)!,
    );
    final well = r.deflate(1.5 * u);
    c.drawRRect(well, Paint()..color = Color.lerp(col, Colors.white, .85)!);
    c.save();
    c.clipRRect(well);
    c.drawRRect(
      well.shift(Offset(-1.1 * u, -1.3 * u)),
      Paint()..color = Color.lerp(col, Color.lerp(rim, _ink, .35), .24)!,
    );
    c.restore();
    c.drawRRect(
      RRect.fromRectAndRadius(
        SkinCell.inset(box.width).deflateRect(box),
        Radius.circular(SkinCell.floorRadius(box.width, d.radius)),
      ),
      Paint()..color = col,
    );
  }
}

/// 작은 화면 미리보기: 배경 + 보드 + 칸이 한 벌. null = 원래 초록 화면.
class MiniSet extends StatelessWidget {
  const MiniSet(this.skin, {super.key, this.radius = 12});
  final Skin? skin;
  final double radius;

  static const _items = [
    (Chain.flower, 6),
    null,
    (Chain.snack, 7),
    null,
    (Chain.flower, 3),
    (Chain.tea, 5),
  ];

  @override
  Widget build(BuildContext context) {
    final s = skin;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: AspectRatio(
        aspectRatio: 1.28,
        child: LayoutBuilder(
          builder: (_, all) {
            // 폭 160 을 기준으로 통째로 줄이고 키운다
            final k = all.maxWidth / 160;
            const box = Size(130, 88), w = (130 - 24) / 3, h = (88 - 24) / 2;
            return Stack(
              fit: StackFit.expand,
              children: [
                SkinBack(skin: s),
                Align(
                  alignment: const Alignment(0, .3),
                  child: SizedBox(
                    width: box.width * k,
                    height: box.height * k,
                    child: FittedBox(
                      child: SizedBox.fromSize(
                        size: box,
                        child: DecoratedBox(
                          decoration: s != null
                              ? SkinBoard(s)
                              : BoxDecoration(
                                  color: Palette.board,
                                  borderRadius: BorderRadius.circular(16),
                                ),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              for (var i = 0; i < _items.length; i++)
                                Positioned(
                                  left: 12 + (i % 3) * w,
                                  top: 12 + (i ~/ 3) * h,
                                  width: w,
                                  height: h,
                                  child: _cell(s, i, h),
                                ),
                              if (s != null)
                                Positioned.fill(
                                  child: SkinOrn(skin: s, zoom: 1.75),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _cell(Skin? s, int i, double h) {
    final it = _items[i], even = i.isEven;
    return Container(
      margin: const EdgeInsets.all(1.5),
      alignment: Alignment.center,
      decoration: s != null
          ? SkinCell(s, it == null ? s.locked(even) : s.open(even), 7)
          : BoxDecoration(
              color: it == null
                  ? const Color(0xFFD9CFB8)
                  : even
                  ? Palette.cell
                  : Palette.cellAlt,
              borderRadius: BorderRadius.circular(7),
            ),
      child: it == null
          ? null
          : ArtImage(Art.item(it.$1, it.$2), size: h * .74),
    );
  }
}
