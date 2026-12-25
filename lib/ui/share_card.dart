import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import 'theme.dart';
import '../i18n/names.dart';
import 'garden/garden_scene.dart' show GardenScene;

/// 자랑 카드 종류 (D-045). photo = 친구 사진관에서 찍은 사진 (1.3.0).
enum ShareKind { garden, area, renew, legendary, photo }

/// 사진 속 친구 하나 (친구 사진관). 자리와 크기는 사진 창 기준 0~1 이라 화면에서 놓은 그대로 그림이 나온다.
class PhotoFriend {
  PhotoFriend(
    this.id, {
    this.outfit,
    this.pose = 'idle',
    this.x = 0.5,
    this.y = 0.92,
    this.size = 0.44,
  }) : faceRight = x < 0.46;
  final String id;
  String? outfit;
  String pose;

  /// 발끝 자리 (가로 · 세로).
  double x, y;

  /// 그림 칸 한 변 ÷ 사진 높이.
  double size;

  /// 사진 가운데를 바라본다 (왼쪽에 서면 오른쪽을 본다).
  bool faceRight;

  static const double minSize = 0.2, maxSize = 0.95;

  void moveTo(double nx, double ny) {
    x = nx.clamp(0.02, 0.98);
    y = ny.clamp(0.3, 1.12);
    if (x < 0.46) faceRight = true;
    if (x > 0.54) faceRight = false;
  }

  void resize(double s) => size = s.clamp(minSize, maxSize);

  /// 지금 옷에 있는 자세들: 기본 · 기쁨 · 인사 · 낮잠, 기본 옷이면 카드용 특별 자세도.
  static List<String> posesOf(String id, String? outfit) {
    final f = Friends.byId(id);
    return [
      'idle',
      for (final p in ['happy', 'wave', 'sleep', ?ShareCard._special[id]])
        if (Art.friendPose(f, p, outfit: outfit) != null) p,
    ];
  }

  static ArtRef artOf(String id, String? outfit, String pose) {
    final f = Friends.byId(id);
    return (pose == 'idle' ? null : Art.friendPose(f, pose, outfit: outfit)) ??
        Art.friend(f, outfit: outfit);
  }

  ArtRef get art => artOf(id, outfit, pose);

  /// 그림을 좌우로 뒤집어야 [faceRight] 쪽을 보는지.
  bool get flip => faceRight != ShareCard.facesRight(art.path);

  /// 옷을 갈아입힌다. 새 옷에 없는 자세면 기본 자세로.
  void wear(String? o) {
    outfit = o;
    if (!posesOf(id, o).contains(pose)) pose = 'idle';
  }

  /// 친구 그림은 아래 6% 가 빈 칸이라 발끝을 [y] 에 맞춘다.
  static const double _foot = 482 / 512;
  Rect rectIn(Size s) {
    final k = size * s.height;
    return Rect.fromLTWH(x * s.width - k / 2, y * s.height - k * _foot, k, k);
  }
}

/// 친구 사진관의 사진 한 장: 배경 하나 + 친구 셋까지.
class PhotoShot {
  PhotoShot(this.bg, {this.area, List<PhotoFriend>? friends})
    : friends = friends ?? [];

  static const int maxFriends = 3;

  /// 배경 그림 이름 (`areas/<bg>_bg.webp`)과, 놓은 장식을 함께 보여 줄 정원 번호 (없으면 배경만).
  String bg;
  int? area;

  /// 가로로 긴 정원에서 사진에 담을 곳 (-1 왼쪽 끝 ~ 1 오른쪽 끝).
  double pan = 0;
  final List<PhotoFriend> friends;

  String get bgPath => 'assets/art/areas/${bg}_bg.webp';

  /// 앞에 선 친구가 위에 오게.
  List<PhotoFriend> get ordered =>
      [...friends]..sort((a, b) => a.y.compareTo(b.y));

  Rect sceneIn(Size s) {
    final sw = max(s.width, s.height * GardenScene.aspect);
    final sh = sw / GardenScene.aspect;
    return Rect.fromLTWH(
      -(sw - s.width) / 2 * (1 + pan),
      (s.height - sh) / 2,
      sw,
      sh,
    );
  }

  /// 그 정원에 놓은 장식 (고른 디자인 그대로)과 랜드마크, 뒤에서 앞으로. 자리 규칙은 정원 화면과 같다.
  List<(ArtRef, Rect)> decorIn(Size s, GameState g) {
    final n = area;
    if (n == null) return const [];
    // 졸업 정원은 그 게임(친구 것일 수도 있다)이 놓은 조각으로
    final a = n == FieldGarden.view ? g.fieldArea : Garden.areaAt(n);
    final sc = sceneIn(s);
    final unit = min(sc.width, sc.height * 1.6) * GardenScene.decorK;
    Offset at(double x, double y) =>
        Offset(sc.left + GardenScene.gx(x, sc.width), sc.top + y * sc.height);
    final out = <(double, ArtRef, Rect)>[];
    final lm = _landmark(n, g);
    if (lm != null) {
      final h = unit * Landmarks.scale * a.landmarkScale,
          p = at(a.landmarkX, a.landmarkY);
      out.add((p.dy, lm, Rect.fromLTWH(p.dx - h * 0.6, p.dy - h, h * 1.2, h)));
    }
    for (var i = 0; i < a.decor.length; i++) {
      if (!g.isPlaced(n, i)) continue;
      final k = a.decor[i].scale, sz = unit * decorScale * k;
      final p =
          at(a.decor[i].x, a.decor[i].y) -
          Offset(0, unit * decorScale * 0.44 * (k - 1));
      out.add((
        p.dy + sz * 0.44,
        Art.decor(a.decor[i], style: g.styleOf(n, i)),
        Rect.fromCenter(center: p, width: sz, height: sz),
      ));
    }
    out.sort((x, y) => x.$1.compareTo(y.$1));
    return [for (final (_, art, r) in out) (art, r)];
  }

  static ArtRef? _landmark(int n, GameState g) {
    final code = n == FieldGarden.view ? g.fieldLandmark : n;
    if (code == null) return null;
    final lv = code < 0 ? 1 : g.landmarkLook(code);
    if (lv <= 0 || code >= 0 && Landmarks.idOf(code) == null) return null;
    final art = Art.fieldLandmark(code, lv);
    return art.available ? art : null;
  }

  /// 사진에서는 장식을 조금 크게.
  static const double decorScale = 1.25;
}

/// 자랑 카드 (1080×1350, 4:5): 앱 안에서 그림으로 그려 휴대폰 공유창으로 보낸다.
/// 말풍선 · 리본 글자 · 쓸데없는 딱지 없이: 정원 카드는 장식과 친구를 모두 놓은 실제 정원,
/// 전설 아이템만 'LV.30!' 딱지, 아래 두 친구는 카드마다 다른 종류 · 포즈.
class ShareCard {
  static const double w = 1080, h = 1350;

  static final Map<String, ui.Image> _cache = {};

  static Future<ui.Image?> _img(String path) async {
    final c = _cache[path];
    if (c != null) return c;
    try {
      final data = await rootBundle.load(path);
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final img = (await codec.getNextFrame()).image;
      _cache[path] = img;
      return img;
    } catch (_) {
      return null;
    }
  }

  /// 그림 [img] 를 [dst] 안에 비율을 지켜 (contain) 아래 가운데로.
  static Rect _fit(Canvas c, ui.Image img, Rect dst, {bool flip = false}) {
    final s = min(dst.width / img.width, dst.height / img.height);
    final ww = img.width * s, hh = img.height * s;
    final r = Rect.fromLTWH(
      dst.left + (dst.width - ww) / 2,
      dst.bottom - hh,
      ww,
      hh,
    );
    final src = Rect.fromLTWH(
      0,
      0,
      img.width.toDouble(),
      img.height.toDouble(),
    );
    final p = Paint()..filterQuality = FilterQuality.high;
    if (flip) {
      c.save();
      c.translate(r.center.dx, 0);
      c.scale(-1, 1);
      c.translate(-r.center.dx, 0);
      c.drawImageRect(img, src, r, p);
      c.restore();
    } else {
      c.drawImageRect(img, src, r, p);
    }
    return r;
  }

  /// 그림을 [dst] 에 꽉 채워 (cover) 가운데를 자른다.
  static void _cover(Canvas c, ui.Image img, Rect dst) {
    final s = max(dst.width / img.width, dst.height / img.height);
    final sw = dst.width / s, sh = dst.height / s;
    final src = Rect.fromLTWH(
      (img.width - sw) / 2,
      (img.height - sh) / 2,
      sw,
      sh,
    );
    c.drawImageRect(img, src, dst, Paint()..filterQuality = FilterQuality.high);
  }

  static void _text(
    Canvas c,
    String s,
    Offset center,
    double size,
    Color color, {
    double maxW = 860,
    Color? stroke,
    bool singleLine = false,
  }) {
    final language = L10n.instance.lang;
    TextStyle st(Paint? fg) => TextStyle(
      fontFamily: languageFont(language),
      fontFamilyFallback: languageFontFallback(language),
      fontSize: size,
      color: fg == null ? color : null,
      foreground: fg,
      height: 1.15,
    );
    TextPainter tp(Paint? fg) => TextPainter(
      text: TextSpan(text: s, style: st(fg)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: singleLine ? 1 : 2,
      ellipsis: singleLine ? null : '…',
    )..layout(maxWidth: singleLine ? double.infinity : maxW);
    final t = tp(null);
    // 코드는 두 줄로 나누거나 일부를 생략하면 읽기 어렵다.
    // 긴 언어도 라벨과 코드가 함께 한 줄에 들어오도록 살짝 줄인다.
    final scale = singleLine && t.width > maxW ? maxW / t.width : 1.0;
    final o = Offset(-t.width / 2, -t.height / 2);
    c.save();
    c.translate(center.dx, center.dy);
    c.scale(scale);
    if (stroke != null) {
      final outline = tp(
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = size * 0.16
          ..strokeJoin = StrokeJoin.round
          ..color = stroke,
      );
      outline.paint(c, o);
      outline.dispose();
    }
    t.paint(c, o);
    c.restore();
    t.dispose();
  }

  /// 친구 그림 후보: 기본 · 기쁨 · 인사, 그리고 카드용 특별 자세가 있는 친구는 그 자세.
  static const Map<String, String> _special = {
    'bori': 'camera',
    'dubu': 'sign',
    'kwak': 'flag',
    'nabi': 'frame',
  };

  /// 오른쪽을 보고 있는 친구 그림 (나머지는 왼쪽을 본다): 몽글이 · 포롱이 인사는 옷마다 모두.
  static final RegExp _right = RegExp(
    r'/(bori_camera|(monggeul|porong)_(\w+_)?wave)\.webp$',
  );
  static bool facesRight(String path) => _right.hasMatch(path);

  static List<String> _cornerPaths(GameState g, Random rng) {
    final ids = g.friends.toList()..shuffle(rng);
    if (ids.length < 2) ids.addAll(['bori', 'dubu']);
    final out = <String>[];
    for (final id in ids) {
      if (out.length == 2) break;
      final f = Friends.byId(id);
      final poses = [
        Art.friend(f, happy: true).path,
        Art.friend(f).path,
        if (Art.friendPose(f, 'wave') != null) Art.friendPose(f, 'wave')!.path,
        if (_special[id] != null &&
            Art.friendPose(f, _special[id]!) != null) ...[
          Art.friendPose(f, _special[id]!)!.path,
          Art.friendPose(f, _special[id]!)!.path,
        ],
      ];
      out.add(poses[rng.nextInt(poses.length)]);
    }
    return out;
  }

  /// 정원 사진: 배경 + 놓은 장식(고른 디자인) + 친구들 (게임 화면과 같은 배치 규칙).
  static Future<void> _garden(
    Canvas c,
    Rect dst,
    GameState g,
    int area,
    Random rng,
  ) async {
    final a = Garden.areaAt(area);
    final bg = await _img(Art.areaBackground(a).path);
    // 장면 좌표 (가로 1.5:1) → 창을 꽉 채우게
    final sw = max(dst.width, dst.height * 1.5);
    final sh = sw / 1.5;
    final ox = dst.left + (dst.width - sw) / 2;
    final oy = dst.top + (dst.height - sh) / 2;
    c.save();
    c.clipRect(dst);
    if (bg != null) {
      _cover(c, bg, Rect.fromLTWH(ox, oy, sw, sh));
    } else {
      c.drawRect(dst, Paint()..color = Color(a.sky));
    }
    final unit = min(sw, sh * 1.6);
    final layers = <(double, ui.Image, Rect)>[];
    for (var i = 0; i < a.decor.length; i++) {
      if (!g.isPlaced(area, i)) continue;
      final d = a.decor[i];
      final img = await _img(Art.decor(d, style: g.styleOf(area, i)).path);
      if (img == null) continue;
      final sz = unit * GardenScene.decorK * 1.5; // 카드에서는 크게 (조금 겹쳐도 됨)
      final px = ox + d.x.clamp(0.08, 0.92) * sw, py = oy + d.y * sh;
      layers.add((
        py + sz * 0.44,
        img,
        Rect.fromCenter(
          center: Offset(px, py),
          width: sz * 1.02,
          height: sz * 1.02,
        ),
      ));
    }
    layers.sort((x, y) => x.$1.compareTo(y.$1));
    for (final (_, img, r) in layers) {
      _fit(c, img, r, flip: rng.nextInt(4) == 0);
    }
    // 단체 사진 (D-161): 친구 몇 명을 크게, 사진 아래쪽에 모아 세운다.
    // 뒷줄 둘은 조금 작게 앞줄 사이로, 앞줄 셋은 크게. 왼쪽 친구는 가운데를 보게 뒤집는다.
    final friends = g.friends.toList()..shuffle(rng);
    final n = min(5, friends.length);
    final back = n > 3 ? n - 3 : 0, front = n - back;
    final fs = dst.height * 0.42, bs = dst.height * 0.34;
    final spots = <(String, Offset, double)>[];
    for (var i = 0; i < back; i++) {
      final fx = dst.center.dx + (i - (back - 1) / 2) * fs * 0.72;
      spots.add((friends[front + i], Offset(fx, dst.bottom - fs * 0.42), bs));
    }
    for (var i = 0; i < front; i++) {
      final fx = dst.center.dx + (i - (front - 1) / 2) * fs * 0.78;
      spots.add((friends[i], Offset(fx, dst.bottom + fs * 0.02), fs));
    }
    for (final (id, foot, sz) in spots) {
      final img = await _img(
        Art.friend(
          Friends.byId(id),
          happy: rng.nextInt(3) > 0,
          outfit: g.outfitOf(id),
        ).path,
      );
      if (img == null) continue;
      _fit(
        c,
        img,
        Rect.fromLTWH(foot.dx - sz / 2, foot.dy - sz, sz, sz),
        flip: foot.dx < dst.center.dx - 1,
      );
    }
    c.restore();
  }

  /// 카드 바탕: 크림색에서 연두로.
  static void _paper(Canvas c) => c.drawRect(
    const Rect.fromLTWH(0, 0, w, h),
    Paint()
      ..shader = ui.Gradient.linear(Offset.zero, const Offset(0, h), const [
        Color(0xFFFFF7E6),
        Color(0xFFEAF6DC),
      ]),
  );

  /// 사진 테두리 (갈색 굵은 선 + 안쪽 흰 선).
  static void _border(Canvas c, RRect r) {
    c.drawRRect(
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 10
        ..color = const Color(0xFF7A5230),
    );
    c.drawRRect(
      r.deflate(9),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..color = Colors.white.withValues(alpha: 0.85),
    );
  }

  /// 로고: 사진 왼쪽 위 모서리에 스티커처럼.
  static Future<void> _logo(Canvas c, Rect at) async {
    final logo =
        await _img('assets/art/title/logo_${L10n.instance.lang}.webp') ??
        await _img('assets/art/title/logo_en.webp');
    if (logo != null) _fit(c, logo, at);
  }

  /// 친구 코드 알약 (초록).
  static void _codePill(Canvas c, String code, double y) {
    final pill = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(w / 2, y), width: 600, height: 92),
      const Radius.circular(46),
    );
    c.drawRRect(pill, Paint()..color = const Color(0xFF6BBF59));
    c.drawRRect(
      pill,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 6
        ..color = const Color(0xFF3F7F34),
    );
    _text(
      c,
      tr('share.code', {'code': code}),
      Offset(w / 2, y),
      44,
      Colors.white,
      maxW: 560,
      stroke: const Color(0xFF3F7F34),
      singleLine: true,
    );
  }

  /// 친구 사진관의 사진 창 (카드 안 자리).
  static const Rect photoWin = Rect.fromLTWH(40, 40, 1000, 1070);

  /// 친구 사진관에서 찍은 사진을 PNG 로: 화면에서 놓은 그대로 + 로고 · 친구 코드.
  static Future<Uint8List> renderPhoto({
    required PhotoShot shot,
    required GameState game,
    String? code,
  }) async {
    final size = photoWin.size;
    // 찍는 순간의 모습을 먼저 잡아 둔다 (그리는 동안 옮겨도 사진은 그대로)
    final scene = shot.sceneIn(size);
    final bgPath = shot.bgPath;
    final layers = [
      for (final (art, r) in shot.decorIn(size, game)) (art.path, r, false),
      for (final f in shot.ordered) (f.art.path, f.rectIn(size), f.flip),
    ];
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
    // 인화지: 따뜻한 흰색
    c.drawRect(
      const Rect.fromLTWH(0, 0, w, h),
      Paint()..color = const Color(0xFFFFFDF6),
    );
    final winR = RRect.fromRectAndRadius(photoWin, const Radius.circular(48));
    c.save();
    c.clipRRect(winR);
    c.translate(photoWin.left, photoWin.top);
    final bg = await _img(bgPath);
    if (bg != null) _cover(c, bg, scene);
    for (final (path, r, flip) in layers) {
      final img = await _img(path);
      if (img != null) _fit(c, img, r, flip: flip);
    }
    c.restore();
    _border(c, winR);
    await _logo(c, const Rect.fromLTWH(72, 72, 270, 100));
    final hasCode = code != null && code.isNotEmpty;
    if (hasCode) _codePill(c, code, 1194);
    _text(
      c,
      tr('share.store'),
      Offset(w / 2, hasCode ? 1290 : 1230),
      42,
      const Color(0xFF8A6A4C),
      maxW: 900,
    );
    final img = await rec.endRecording().toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    img.dispose();
    // 사진마다 배경 · 옷이 달라 큰 그림이 쌓이지 않게 놓아 준다
    _cache.remove(bgPath);
    for (final (path, _, _) in layers) {
      _cache.remove(path);
    }
    return png!.buffer.asUint8List();
  }

  /// 카드 한 장을 PNG 로.
  static Future<Uint8List> render({
    required ShareKind kind,
    required GameState game,
    int? area,
    Chain? chain,
    int seeds = 0,
    String? code,
    String? name,
    int? seed,
  }) async {
    final rng = Random(seed ?? DateTime.now().millisecondsSinceEpoch);
    final rec = ui.PictureRecorder();
    final c = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
    _paper(c);
    // 새 배치 (D-083): 위쪽은 정원 사진을 크게, 아래 크림 칸에 제목 · 숫자 칩 · 친구 코드
    const win = Rect.fromLTWH(40, 40, 1000, 820);
    final winR = RRect.fromRectAndRadius(win, const Radius.circular(48));

    // ① 사진 (프레임 아래 층). 창 밖으로 나간 부분은 ② 프레임이 덮는다.
    c.save();
    c.clipRRect(winR);
    final a = area ?? game.currentArea;
    var title = '', sub = '';
    int? legendLevel;
    switch (kind) {
      case ShareKind.garden:
      case ShareKind.area:
        await _garden(c, win, game, a, rng);
        final an = areaName(Garden.areaAt(a));
        title = kind == ShareKind.area
            ? tr('share.areaTitle', {'name': an})
            : tr('share.gardenTitle');
        sub = kind == ShareKind.area
            // 이벤트 정원 · 되풀이 구역에는 랜드마크가 없다 (D-394)
            ? tr(
                !EventGardens.isView(a) && game.landmarkLevel(a) > 0
                    ? 'share.areaSubLm'
                    : 'share.areaSub',
              )
            : tr('share.gardenSub', {
                'name': name == null || name.isEmpty ? an : name,
                'level': game.level,
              });
      case ShareKind.renew:
        c.drawRect(win, Paint()..color = const Color(0xFFDDF0CF));
        final halo = await _img(Art.frame('share_halo').path);
        if (halo != null) _fit(c, halo, win.deflate(10));
        final hero = await _img(Art.frame('renew_hero').path);
        if (hero != null) _fit(c, hero, win.deflate(30));
        title = tr('share.renewTitle', {'n': game.renewCount});
        sub = tr('share.renewSub', {'n': seeds});
      case ShareKind.legendary:
        final ch = chain ?? Chain.flower;
        final lv = Chains.maxLevel(ch);
        c.drawRect(win, Paint()..color = const Color(0xFFFFF0C9));
        final rays = await _img(Art.frame('rays').path);
        if (rays != null) _cover(c, rays, win);
        final halo = await _img(Art.frame('share_halo').path);
        if (halo != null) {
          _fit(
            c,
            halo,
            Rect.fromCenter(
              center: win.center,
              width: win.height * 1.05,
              height: win.height * 1.05,
            ),
          );
        }
        final item = await _img(Art.item(ch, lv).path);
        if (item != null) {
          _fit(
            c,
            item,
            Rect.fromCenter(
              center: win.center.translate(0, 10),
              width: win.height * 0.72,
              height: win.height * 0.72,
            ),
          );
        }
        legendLevel = lv;
        title = tr('share.legendTitle', {
          'name': itemName(Chains.item(ch, lv)),
        });
        sub = tr('share.legendSub', {'chain': chainName(ch), 'n': lv});
      case ShareKind.photo:
        break; // 사진은 [renderPhoto] 가 그린다
    }
    c.restore();

    // ② 사진 테두리
    _border(c, winR);

    // ③ 전설 아이템만: 창 오른쪽 위에 레벨 딱지 (프레임 위 맨 앞), 글자는 딱지 그림의 정가운데
    if (legendLevel != null) {
      final badge = await _img(Art.frame('share_level_badge').path);
      if (badge != null) {
        final br = _fit(
          c,
          badge,
          Rect.fromCenter(
            center: win.topRight.translate(-130, 124),
            width: 190,
            height: 190,
          ),
        );
        _text(
          c,
          'LV.$legendLevel!',
          br.center,
          46,
          Colors.white,
          maxW: br.width * 0.8,
          stroke: const Color(0xFFB8560E),
        );
      }
    }

    final lang = L10n.instance.lang;
    await _logo(c, const Rect.fromLTWH(76, 74, 340, 126)); // 테두리에서 띄워서

    // 제목
    _text(
      c,
      title,
      const Offset(w / 2, 945),
      72,
      const Color(0xFF5C402C),
      maxW: 960,
    );
    _text(
      c,
      sub,
      const Offset(w / 2, 1020),
      44,
      const Color(0xFF8A6A4C),
      maxW: 900,
    );

    // 숫자 칩: 레벨 · 놓은 장식 · 친구
    var placed = 0;
    for (final i in Garden.firstAreas(game.currentArea)) {
      for (var j = 0; j < Garden.areaAt(i).decor.length; j++) {
        if (game.isPlaced(i, j)) placed++;
      }
    }
    final chips = <(String?, String)>[
      (null, tr('share.lv', {'n': game.level})),
      (Art.icon('decorate').path, '$placed'),
      (Art.icon('friends').path, '${game.friends.length}'),
    ];
    const chipH = 76.0, gap = 18.0;
    final widths = <double>[];
    final painters = <TextPainter>[];
    for (final (icon, label) in chips) {
      final tp = TextPainter(
        text: TextSpan(
          text: label,
          style: TextStyle(
            fontFamily: languageFont(lang),
            fontFamilyFallback: languageFontFallback(lang),
            fontSize: 40,
            color: const Color(0xFF5C402C),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painters.add(tp);
      widths.add(tp.width + 56 + (icon == null ? 0 : 58));
    }
    var x =
        (w -
            widths.fold<double>(0, (a, b) => a + b) -
            gap * (chips.length - 1)) /
        2;
    const chipY = 1062.0;
    for (var i = 0; i < chips.length; i++) {
      final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(x, chipY, widths[i], chipH),
        const Radius.circular(chipH / 2),
      );
      c.drawRRect(r, Paint()..color = Colors.white);
      c.drawRRect(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFE2C48E),
      );
      var tx = x + 28;
      final icon = chips[i].$1;
      if (icon != null) {
        final im = await _img(icon);
        if (im != null) _fit(c, im, Rect.fromLTWH(tx, chipY + 12, 52, 52));
        tx += 58;
      }
      painters[i].paint(
        c,
        Offset(tx, chipY + (chipH - painters[i].height) / 2),
      );
      x += widths[i] + gap;
    }

    final hasCode = code != null && code.isNotEmpty;
    if (hasCode) _codePill(c, code, 1198);
    _text(
      c,
      tr('share.store'),
      Offset(w / 2, hasCode ? 1294 : 1230),
      42,
      const Color(0xFF8A6A4C),
      maxW: 620,
    );

    // 아래 양쪽 모서리에 친구 둘 (카드 안쪽을 바라본다)
    // 정원 카드는 사진 속 단체 사진이 있으니 모서리 친구는 뺀다 (같은 친구가 두 번 나오던 것)
    final photo = kind == ShareKind.garden || kind == ShareKind.area;
    final corners = _cornerPaths(game, rng);
    final l = photo ? null : await _img(corners[0]);
    final r = photo ? null : await _img(corners[1]);
    if (l != null) {
      _fit(
        c,
        l,
        const Rect.fromLTWH(-10, 1110, 230, 245),
        flip: !facesRight(corners[0]),
      );
    }
    if (r != null) {
      _fit(
        c,
        r,
        const Rect.fromLTWH(860, 1110, 230, 245),
        flip: facesRight(corners[1]),
      );
    }

    final pic = rec.endRecording();
    final img = await pic.toImage(w.toInt(), h.toInt());
    final png = await img.toByteData(format: ui.ImageByteFormat.png);
    return png!.buffer.asUint8List();
  }
}
