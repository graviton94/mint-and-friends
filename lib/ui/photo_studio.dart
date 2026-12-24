import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/analytics_service.dart';
import '../services/audio_service.dart';
import 'field_ui.dart' show fieldBgName;
import 'share_card.dart';
import 'share_flow.dart';
import 'sheets.dart' show showOutfitSheet;
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';

/// 친구 사진관 (1.3.0): 정원을 배경으로 친구 셋까지 세워 옷과 자세를 고르고 사진을 찍는다.
/// 고르는 것은 한 번에 하나 (배경 · 친구 · 옷 · 자세). 사진 위에서는 끌어서 옮기고 손잡이로 키운다.
/// 배경은 가 본 정원, 옷은 가진 옷. 안 가진 옷은 입혀만 보고 옷장으로 이어진다 (사진은 못 찍는다).
Future<void> showPhotoStudio(
  BuildContext context,
  GameState game, {
  int? area,
  PhotoShot? shot,
  StudioStep step = StudioStep.bg,
}) {
  sfx(Sfx.open);
  Analytics.instance.log('studio_open', {
    'from': area == null ? 'wardrobe' : 'garden',
  });
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          PhotoStudio(game: game, area: area, shot: shot, step: step),
    ),
  );
}

/// 사진관에서 고를 수 있는 배경: (배경 그림 이름, 장식을 함께 보여 줄 정원 번호).
/// 이번 회차에 꾸민 정원은 장식까지, 지난 회차에 가 본 정원과 기념품 배경은 풍경만.
List<(String, int?)> studioBackgrounds(GameState game) => [
  for (var a = min(game.currentArea, game.areaTop); a >= 0; a--)
    (Garden.areaAt(a).id, a),
  if (game.showcaseAllowed(FieldGarden.view) && game.field.isNotEmpty)
    (game.fieldBgNow, FieldGarden.view),
  // 이달 이벤트 정원과 한 번이라도 꾸민 지난 이벤트 정원
  for (final g in game.eventGardensVisible) (g.id, g.view),
  for (final id in game.fieldBgs)
    if (!EventGardens.all.any((g) => g.id == id) &&
        !_reached(game).contains(id))
      (id, null),
];

Set<String> _reached(GameState game) => {
  for (var a = 0; a <= min(game.currentArea, game.areaTop); a++)
    Garden.areaAt(a).id,
};

/// 처음 여는 사진: 보던 정원에 민트와 아끼는 친구 둘이 지금 입은 옷으로 선다.
PhotoShot firstShot(GameState game, {int? area}) {
  final bgs = studioBackgrounds(game);
  final at = area ?? game.homeArea;
  final bg = bgs.where((b) => b.$2 == at).firstOrNull ?? bgs.first;
  double rank(String id) => id == 'bori' ? 1e6 : game.friendBond(id);
  final ids = game.friends.toList()..sort((a, b) => rank(b).compareTo(rank(a)));
  if (ids.isEmpty) ids.add('bori');
  const spots = [
    (0.5, 0.95, 0.47, 'happy'),
    (0.2, 0.88, 0.41, 'wave'),
    (0.8, 0.88, 0.41, 'idle'),
  ];
  return PhotoShot(
    bg.$1,
    area: bg.$2,
    friends: [
      for (final (i, id) in ids.take(PhotoShot.maxFriends).indexed)
        PhotoFriend(
          id,
          outfit: game.outfitOf(id),
          pose: PhotoFriend.posesOf(id, game.outfitOf(id)).contains(spots[i].$4)
              ? spots[i].$4
              : 'idle',
          x: spots[i].$1,
          y: spots[i].$2,
          size: spots[i].$3,
        ),
    ],
  );
}

/// 이 옷을 입고 사진을 찍을 수 있는지 (기본 옷 · 가진 옷).
bool studioOwns(GameState game, PhotoFriend f) =>
    f.outfit == null || game.ownsOutfit(f.id, f.outfit!);

/// 사진 한 장을 그대로 그린다 (사진관 화면 · 옷장 위 입구). 자리 계산은 [ShareCard.renderPhoto] 와 같다.
class PhotoShotView extends StatelessWidget {
  const PhotoShotView({
    super.key,
    required this.shot,
    required this.game,
    required this.size,
    this.selected,
  });
  final PhotoShot shot;
  final GameState game;
  final Size size;

  /// 발밑에 금빛 고리를 보여 줄 친구.
  final PhotoFriend? selected;

  @override
  Widget build(BuildContext context) {
    final sel = selected?.rectIn(size);
    return SizedBox(
      width: size.width,
      height: size.height,
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fromRect(
              rect: shot.sceneIn(size),
              child: Image.asset(
                shot.bgPath,
                fit: BoxFit.cover,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) =>
                    const ColoredBox(color: Color(0xFFE9F2DA)),
              ),
            ),
            for (final (i, (art, r)) in shot.decorIn(size, game).indexed)
              Positioned.fromRect(
                key: ValueKey('studio-decor-$i-${art.path}'),
                rect: r,
                child: Image.asset(
                  art.path,
                  fit: BoxFit.contain,
                  alignment: Alignment.bottomCenter,
                  gaplessPlayback: true,
                  errorBuilder: (_, _, _) => const SizedBox.shrink(),
                ),
              ),
            if (sel != null)
              Positioned(
                left: sel.center.dx - sel.width * 0.36,
                top: selected!.y * size.height - sel.width * 0.075,
                width: sel.width * 0.72,
                height: sel.width * 0.13,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.all(
                      Radius.elliptical(sel.width * 0.36, sel.width * 0.065),
                    ),
                    color: const Color(0x99FFD866),
                    border: Border.all(
                      color: const Color(0xFFE0A21E),
                      width: 2.5,
                    ),
                  ),
                ),
              ),
            for (final f in shot.ordered)
              Positioned.fromRect(
                key: ValueKey('studio-${f.id}'),
                rect: f.rectIn(size),
                child: Transform.flip(
                  flipX: f.flip,
                  child: Image.asset(
                    f.art.path,
                    fit: BoxFit.contain,
                    alignment: Alignment.bottomCenter,
                    gaplessPlayback: true,
                    filterQuality: FilterQuality.medium,
                    errorBuilder: (_, _, _) => const SizedBox.shrink(),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class PhotoStudio extends StatefulWidget {
  const PhotoStudio({
    super.key,
    required this.game,
    this.area,
    this.shot,
    this.step = StudioStep.bg,
  });
  final GameState game;

  /// 배경으로 열 정원 (없으면 지금 보는 정원).
  final int? area;

  /// 이 사진에서 시작한다 (없으면 [firstShot]).
  final PhotoShot? shot;
  final StudioStep step;

  @override
  State<PhotoStudio> createState() => PhotoStudioState();
}

enum StudioStep { bg, friends, outfit, pose }

class PhotoStudioState extends State<PhotoStudio> {
  GameState get game => widget.game;
  late final PhotoShot shot = widget.shot ?? firstShot(game, area: widget.area);
  late StudioStep step = widget.step;

  /// 고른 배경 (그림을 읽는 동안에도 칸은 바로 켜진다).
  late (String, int?) _bg = (shot.bg, shot.area);

  /// 옷 · 자세를 고르는 친구. 빈 곳을 누르면 고리만 숨긴다.
  late PhotoFriend? _sel = shot.friends.firstOrNull;
  bool _ring = true;

  /// 한 번 옮겨 봤으면 안내를 거둔다.
  bool _moved = false;
  bool _flash = false;
  PhotoFriend? _grab;
  double _grabSize = 0;
  late Object _seen;

  /// 옷장에서 옷을 사거나 입고 돌아오면 다시 그린다 (게임 틱마다 그리지 않는다).
  Object _mark() => (
    game.ownedOutfits.length,
    game.friends.length,
    game.shareRewardReady,
    L10n.instance.lang,
  );
  void _onGame() {
    final now = _mark();
    if (now != _seen) setState(() => _seen = now);
  }

  @override
  void initState() {
    super.initState();
    _seen = _mark(); // 여는 때의 값 (늦게 잡으면 첫 구매를 놓친다)
    game.addListener(_onGame);
    L10n.instance.addListener(_onGame);
  }

  @override
  void dispose() {
    game.removeListener(_onGame);
    L10n.instance.removeListener(_onGame);
    super.dispose();
  }

  /// 입어보는 중인 (아직 없는 옷을 입은) 친구.
  PhotoFriend? get trying =>
      shot.friends.where((f) => !studioOwns(game, f)).firstOrNull;

  // ---------------------------------------------------------------- 고르기

  /// 새 정원 그림을 먼저 읽고 바꾼다: 앞 정원의 장식이 새 배경 위에 잠깐 남지 않게. 늦으면 그냥 바꾼다.
  Future<void> _setBg((String, int?) to) async {
    setState(() => _bg = to);
    final next = PhotoShot(to.$1, area: to.$2);
    await Future.any([
      Future.wait([
        for (final path in [
          next.bgPath,
          for (final (art, _) in next.decorIn(const Size(100, 107), game))
            art.path,
        ])
          precacheImage(AssetImage(path), context, onError: (_, _) {}),
      ]),
      Future<void>.delayed(const Duration(milliseconds: 500)),
    ]);
    if (!mounted || _bg != to) return;
    setState(() {
      shot
        ..bg = to.$1
        ..area = to.$2
        ..pan = 0;
    });
  }

  void _toggleFriend(String id) {
    setState(() {
      final on = shot.friends.where((f) => f.id == id).firstOrNull;
      if (on != null) {
        shot.friends.remove(on);
        if (_sel == on) _sel = shot.friends.lastOrNull;
        return;
      }
      final next = PhotoFriend(id, outfit: game.outfitOf(id), pose: 'happy');
      if (shot.friends.length >= PhotoShot.maxFriends) {
        // 셋이 다 찼으면 고른 친구와 자리를 바꾼다
        final out = _sel ?? shot.friends.first;
        next
          ..size = out.size
          ..moveTo(out.x, out.y)
          ..faceRight = out.faceRight;
        shot.friends[shot.friends.indexOf(out)] = next;
      } else {
        // 가장 넓은 빈 자리에
        const spots = [0.5, 0.2, 0.8];
        double room(double x) =>
            shot.friends.fold(9.0, (m, f) => min(m, (f.x - x).abs()));
        final x = spots.reduce((a, b) => room(b) > room(a) + 0.01 ? b : a);
        next.moveTo(x, x == 0.5 ? 0.95 : 0.88);
        shot.friends.add(next);
      }
      _sel = next;
      _ring = true;
    });
  }

  void _wear(PhotoFriend f, String? outfit) {
    setState(() => f.wear(outfit));
    if (outfit != null && !studioOwns(game, f)) {
      Analytics.instance.log('studio_try', {'friend': f.id, 'outfit': outfit});
    }
  }

  void _backToOwn() {
    sfx(Sfx.tap);
    setState(() {
      for (final f in shot.friends) {
        if (!studioOwns(game, f)) f.wear(game.outfitOf(f.id));
      }
    });
  }

  Future<void> _shoot() async {
    sfx(Sfx.place);
    haptic(Haptic.big);
    setState(() => _flash = true);
    Analytics.instance.log('studio_shot', {
      'bg': shot.bg,
      'friends': shot.friends.length,
      'outfits': shot.friends.where((f) => f.outfit != null).length,
    });
    final png = ShareCard.renderPhoto(
      shot: shot,
      game: game,
      code: ShareInfo.code(),
    )..ignore(); // 못 그리면 사진 창이 알려 준다
    await Future<void>.delayed(const Duration(milliseconds: 160));
    if (!mounted) return;
    setState(() => _flash = false);
    await showShareDialog(context, game, ShareKind.photo, image: png);
  }

  // ---------------------------------------------------------------- 사진 위

  PhotoFriend? _friendAt(Offset p, Size s) {
    for (final f in shot.ordered.reversed) {
      final r = f.rectIn(s);
      // 그림 칸 양옆은 비어 있다: 몸통 근처만
      if (Rect.fromLTRB(
        r.left + r.width * 0.14,
        r.top,
        r.right - r.width * 0.14,
        r.bottom,
      ).contains(p)) {
        return f;
      }
    }
    return null;
  }

  Widget _stage(Size s) {
    final sel = _ring ? _sel : null;
    final box = sel?.rectIn(s);
    return SizedBox(
      width: s.width,
      height: s.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: GestureDetector(
              key: const ValueKey('studio-stage'),
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                final f = _friendAt(d.localPosition, s);
                if (f != null) sfx(Sfx.tap);
                setState(() {
                  _ring = f != null;
                  if (f != null) _sel = f;
                });
              },
              onScaleStart: (d) {
                final hit = _friendAt(d.localFocalPoint, s);
                _grab = d.pointerCount > 1 ? (_sel ?? hit) : hit;
                final g = _grab;
                if (g == null) return;
                _grabSize = g.size;
                setState(() {
                  _sel = g;
                  _ring = true;
                });
              },
              onScaleUpdate: (d) => setState(() {
                final g = _grab;
                if (g == null) {
                  // 빈 곳을 끌면 정원이 옆으로 움직인다
                  final extra = shot.sceneIn(s).width - s.width;
                  if (extra > 1) {
                    shot.pan = (shot.pan - d.focalPointDelta.dx * 2 / extra)
                        .clamp(-1.0, 1.0);
                  }
                  return;
                }
                _moved = true;
                if (d.pointerCount > 1) g.resize(_grabSize * d.scale);
                g.moveTo(
                  g.x + d.focalPointDelta.dx / s.width,
                  g.y + d.focalPointDelta.dy / s.height,
                );
              }),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: PhotoShotView(
                  shot: shot,
                  game: game,
                  size: s,
                  selected: sel,
                ),
              ),
            ),
          ),
          // 테두리: 자랑 카드와 같은 갈색 선 + 안쪽 흰 선
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: const Color(0xFF7A5230),
                    width: 3.5,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.8),
                      width: 1.5,
                    ),
                  ),
                ),
              ),
            ),
          ),
          // 크기 손잡이: 발밑 고리의 오른쪽 끝 (얼굴을 가리지 않게)
          if (box != null)
            Positioned(
              left: (box.center.dx + box.width * 0.36 - 24).clamp(
                2.0,
                s.width - 50,
              ),
              top: (sel!.y * s.height - box.width * 0.01 - 24).clamp(
                2.0,
                s.height - 50,
              ),
              child: GestureDetector(
                key: const ValueKey('studio-size'),
                behavior: HitTestBehavior.opaque,
                onPanUpdate: (d) => setState(() {
                  _moved = true;
                  sel.resize(
                    sel.size + (d.delta.dx + d.delta.dy) * 1.6 / s.height,
                  );
                }),
                child: SizedBox.square(
                  dimension: 48,
                  child: Center(
                    child: Container(
                      width: 36,
                      height: 36,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: const Color(0xFFE0A21E),
                          width: 2.5,
                        ),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x33000000),
                            blurRadius: 4,
                            offset: Offset(0, 2),
                          ),
                        ],
                      ),
                      child: ArtImage(Art.icon('expand'), size: 22),
                    ),
                  ),
                ),
              ),
            ),
          // 찰칵: 하얗게 번쩍
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedOpacity(
                opacity: _flash ? 1 : 0,
                duration: Duration(milliseconds: _flash ? 60 : 320),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 화면

  /// 고르기 칸 줄 높이 (남는 자리가 있으면 조금 더 크게).
  static const double _rowMin = 116, _rowMax = 146;

  /// 사진과 고르기 줄을 뺀 나머지 높이: 위 줄 + 아래 판.
  static const double _fixed = 54 + 3 + 34 + 44 + 8 + 10 + 56 + 12;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: Palette.bgTop,
    body: Stack(
      children: [
        // 바탕: 고른 배경을 흐리게 (정원 크게 보기와 같이)
        Positioned.fill(
          child: RepaintBoundary(
            child: ImageFiltered(
              imageFilter: ui.ImageFilter.blur(
                sigmaX: 18,
                sigmaY: 18,
                tileMode: TileMode.mirror,
              ),
              child: Image.asset(
                shot.bgPath,
                fit: BoxFit.cover,
                cacheWidth: 480,
                gaplessPlayback: true,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
        const Positioned.fill(child: ColoredBox(color: Color(0x40FFFFFF))),
        SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, c) {
              final k = ShareCard.photoWin.width / ShareCard.photoWin.height;
              final bottom = MediaQuery.paddingOf(context).bottom;
              final spare =
                  c.maxHeight - bottom - _fixed - (c.maxWidth - 20) / k - 16;
              final row = spare.clamp(_rowMin, _rowMax);
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _topBar(),
                  // 사진은 남는 자리를 꽉 채운다 (짧은 화면이면 그만큼 작게)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(10, 4, 10, 8),
                      child: LayoutBuilder(
                        builder: (context, c) {
                          final w = min(c.maxWidth, c.maxHeight * k);
                          return Center(child: _stage(Size(w, w / k)));
                        },
                      ),
                    ),
                  ),
                  _panel(row, bottom),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );

  /// 아래 크림색 판: 한 줄 안내 · 네 가지 탭 · 고르기 줄 · 찰칵.
  Widget _panel(double row, double bottom) => Container(
    padding: const EdgeInsets.only(top: 3),
    decoration: const BoxDecoration(
      color: Color(0xFF7A5230),
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    child: Container(
      padding: EdgeInsets.only(bottom: bottom),
      decoration: const BoxDecoration(
        color: Color(0xFFFFF8E8),
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 34, child: Center(child: _line())),
          _tabs(),
          const SizedBox(height: 8),
          SizedBox(height: row, child: _choices()),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: SizedBox(height: 56, child: _bottom()),
          ),
        ],
      ),
    ),
  );

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 8, 0),
    child: Row(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            sfx(Sfx.tap);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: ArtImage(Art.icon('back'), size: 40),
          ),
        ),
        Expanded(
          child: Center(
            child: FrameBox(
              frame: 'capsule',
              fallback: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(22),
              ),
              corner: 14,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: FitLine.oneLine(
                tr('studio.title'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 19, color: Color(0xFF5A3E12)),
              ),
            ),
          ),
        ),
        const SizedBox(width: 48),
      ],
    ),
  );

  /// 사진 아래 한 줄: 입어보는 옷 이름, 아니면 옮기는 법 (한 번 옮기고 나면 비운다).
  Widget _line() {
    final t = trying;
    final text = t != null
        ? tr('studio.trying', {'name': tr(Outfits.byId(t.outfit!)!.key)})
        : _moved || shot.friends.isEmpty
        ? ''
        : tr('studio.hint');
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: FitLine.oneLine(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(fontSize: 14.5, color: Color(0xFF6B5A44)),
      ),
    );
  }

  Widget _tabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    child: Row(
      children: [
        for (final t in StudioStep.values) ...[
          if (t != StudioStep.values.first) const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              key: ValueKey('studio-tab-${t.name}'),
              onTap: () {
                sfx(Sfx.tap);
                setState(() {
                  step = t;
                  // 옷 · 자세는 고른 친구에게 입힌다: 누구인지 보이게
                  if (t == StudioStep.outfit || t == StudioStep.pose) {
                    _sel ??= shot.friends.firstOrNull;
                    _ring = true;
                  }
                });
              },
              child: Container(
                height: 44,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: step == t ? const Color(0xFFFFE9AE) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: step == t
                        ? const Color(0xFFE0A21E)
                        : const Color(0xFFE2D3B5),
                    width: step == t ? 2.5 : 1.5,
                  ),
                ),
                child: FitLine.oneLine(
                  tr('studio.${t.name}'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF5A3E12),
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  Widget _bottom() {
    final t = trying;
    if (t == null) {
      return FilledButton(
        key: const ValueKey('studio-shoot'),
        style: framedButton(
          FilledButton.styleFrom(
            minimumSize: const Size(double.infinity, 56),
            backgroundColor: Palette.primary,
            foregroundColor: Colors.white,
          ),
          'button_green',
        ),
        onPressed: _flash ? null : _shoot,
        child: FitLine.oneLine(
          tr('studio.shoot'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 21),
        ),
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: FilledButton(
            key: const ValueKey('studio-own'),
            style: cancelButton(),
            onPressed: _backToOwn,
            child: FitLine.oneLine(
              tr('studio.own'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton(
            key: const ValueKey('studio-wardrobe'),
            style: framedButton(
              FilledButton.styleFrom(foregroundColor: Colors.white),
              'button_green',
            ),
            onPressed: () => showOutfitSheet(context, game, Friends.byId(t.id)),
            child: FitLine.oneLine(
              tr('studio.wardrobe'),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ),
      ],
    );
  }

  /// 지금 고르는 것 한 줄.
  Widget _choices() {
    final f = _sel;
    if (f == null && (step == StudioStep.outfit || step == StudioStep.pose)) {
      return Center(
        child: IconText(
          tr('studio.pick'),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Color(0xFF6B5A44)),
        ),
      );
    }
    switch (step) {
      case StudioStep.bg:
        final bgs = studioBackgrounds(game);
        return _PickRow(
          key: const ValueKey('studio-row-bg'),
          photo: true,
          picks: [
            for (final b in bgs)
              (
                key: 'studio-bg-${b.$1}-${b.$2}',
                art: 'assets/art/areas/${b.$1}_bg.webp',
                label: b.$2 == FieldGarden.view
                    ? tr('field.title')
                    : fieldBgName(b.$1),
                on: b == _bg,
                tryOn: false,
              ),
          ],
          reveal: bgs.indexOf(_bg),
          onTap: (i) => _setBg(bgs[i]),
        );
      case StudioStep.friends:
        final all = [
          for (final d in Friends.all)
            if (game.friends.contains(d.id)) d,
        ];
        return _PickRow(
          key: const ValueKey('studio-row-friends'),
          picks: [
            for (final d in all)
              (
                key: 'studio-friend-${d.id}',
                art: Art.friend(d, outfit: game.outfitOf(d.id)).path,
                label: friendName(d.id),
                on: shot.friends.any((x) => x.id == d.id),
                tryOn: false,
              ),
          ],
          reveal: all.indexWhere((d) => d.id == f?.id),
          onTap: (i) => _toggleFriend(all[i].id),
        );
      case StudioStep.outfit:
        final all = _outfits(f!);
        return _PickRow(
          key: ValueKey('studio-row-outfit-${f.id}'),
          picks: [
            for (final o in all)
              (
                key: 'studio-outfit-${o?.id ?? 'basic'}',
                art: PhotoFriend.artOf(f.id, o?.id, 'idle').path,
                label: o == null ? tr('outfit.basic') : tr(o.key),
                on: f.outfit == o?.id,
                tryOn: o != null && !game.ownsOutfit(f.id, o.id),
              ),
          ],
          reveal: all.indexWhere((o) => o?.id == f.outfit),
          onTap: (i) => _wear(f, all[i]?.id),
        );
      case StudioStep.pose:
        final all = PhotoFriend.posesOf(f!.id, f.outfit);
        return _PickRow(
          key: ValueKey('studio-row-pose-${f.id}'),
          picks: [
            for (final p in all)
              (
                key: 'studio-pose-$p',
                art: PhotoFriend.artOf(f.id, f.outfit, p).path,
                label: null,
                on: f.pose == p,
                tryOn: false,
              ),
          ],
          reveal: all.indexOf(f.pose),
          onTap: (i) => setState(() => f.pose = all[i]),
        );
    }
  }

  /// 기본 옷 → 가진 옷 → 지금 파는 옷 → 나머지.
  List<OutfitDef?> _outfits(PhotoFriend f) {
    int rank(OutfitDef o) => game.ownsOutfit(f.id, o.id)
        ? 0
        : !o.limited && o.onSaleIn(Season.month)
        ? 1
        : 2;
    final all = Art.outfitsFor(Friends.byId(f.id));
    return [
      null,
      for (var r = 0; r < 3; r++)
        for (final o in all)
          if (rank(o) == r) o,
    ];
  }
}

typedef _Pick = ({String key, String art, String? label, bool on, bool tryOn});

/// 옆으로 미는 고르기 줄. 보이는 칸만 만들고 그림도 칸 크기로 읽는다 (옷 · 배경이 많아도 메모리가 튀지 않게).
/// 칸 폭은 셋(배경은 둘)이 통째로 들어오고 다음 칸이 살짝 보이게 잡는다. 열 때는 고른 칸부터 보인다.
class _PickRow extends StatefulWidget {
  const _PickRow({
    super.key,
    required this.picks,
    required this.reveal,
    required this.onTap,
    this.photo = false,
  });
  final List<_Pick> picks;

  /// 열 때 보여 줄 칸 (없으면 -1).
  final int reveal;
  final ValueChanged<int> onTap;

  /// 배경 사진 칸 (넓은 칸에 꽉 채운 그림).
  final bool photo;

  @override
  State<_PickRow> createState() => _PickRowState();
}

class _PickRowState extends State<_PickRow> {
  static const double _gap = 8, _pad = 12, _peek = 24;
  ScrollController? _c;
  double _w = 0, _lead = _pad;

  @override
  void didUpdateWidget(_PickRow old) {
    super.didUpdateWidget(old);
    // 옷장에서 옷을 사고 오면 순서가 바뀐다: 고른 칸을 다시 보여 준다
    if (listEquals(
      [for (final p in old.picks) p.key],
      [for (final p in widget.picks) p.key],
    )) {
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.reveal >= 0) _show(widget.reveal);
    });
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  /// [i] 번째 칸이 통째로, 양옆 칸이 조금 보이는 자리 ([from] 에서 가장 덜 움직여서).
  double _offsetFor(int i, double from, double view) {
    final n = widget.picks.length;
    final left = _lead + i * (_w + _gap), right = left + _w;
    final end = _lead * 2 + n * (_w + _gap) - _gap;
    var o = from;
    if (right + _gap + _peek > o + view) o = right + _gap + _peek - view;
    if (left - _gap - _peek < o) o = left - _gap - _peek;
    return o.clamp(0.0, max(0.0, end - view));
  }

  void _show(int i) {
    final c = _c;
    if (c == null || !c.hasClients) return;
    final to = _offsetFor(i, c.offset, c.position.viewportDimension);
    if ((to - c.offset).abs() < 1) return;
    unawaited(
      c.animateTo(
        to,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, b) {
      final view = b.maxWidth, n = widget.picks.length;
      final per = widget.photo
          ? max(2, (view - _pad - _peek) ~/ 172)
          : max(3, (view - _pad - _peek) ~/ 118);
      _w = (view - _pad - _peek - _gap * per) / per;
      // 몇 개 안 되면 가운데로
      _lead = max(_pad, (view - n * (_w + _gap) + _gap) / 2);
      final c = _c ??= ScrollController(
        initialScrollOffset: widget.reveal < 0
            ? 0
            : _offsetFor(widget.reveal, 0, view),
      );
      return ListView.builder(
        controller: c,
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.only(left: _lead, right: _lead - _gap),
        itemExtent: _w + _gap,
        itemCount: n,
        itemBuilder: (_, i) => Padding(
          padding: const EdgeInsets.only(right: _gap),
          child: _PickTile(
            key: ValueKey(widget.picks[i].key),
            pick: widget.picks[i],
            photo: widget.photo,
            onTap: () {
              sfx(Sfx.tap);
              widget.onTap(i);
              _show(i);
            },
          ),
        ),
      );
    },
  );
}

/// 고르기 칸: 큰 그림 + 이름. 고른 칸은 초록 테두리와 체크, 안 가진 옷은 작은 옷장 그림.
class _PickTile extends StatelessWidget {
  const _PickTile({
    super.key,
    required this.pick,
    required this.photo,
    required this.onTap,
  });
  final _Pick pick;
  final bool photo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final art = Image.asset(
      pick.art,
      fit: photo ? BoxFit.cover : BoxFit.contain,
      width: double.infinity,
      height: double.infinity,
      cacheWidth: photo ? 480 : 320,
      gaplessPlayback: true,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    final label = pick.label;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          color: pick.on ? const Color(0xFFE6F2DC) : Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: pick.on ? Palette.primary : const Color(0xFFE2D3B5),
            width: pick.on ? 2.5 : 1.5,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Column(
              children: [
                Expanded(
                  child: photo
                      ? ClipRRect(
                          // 바깥 14 - 안쪽 여백 5 - 테두리
                          borderRadius: BorderRadius.circular(
                            pick.on ? 6.5 : 7.5,
                          ),
                          child: art,
                        )
                      : art,
                ),
                if (label != null)
                  // 긴 옷 이름은 작게 줄이지 않고 두 줄로
                  SizedBox(
                    height: 30,
                    child: Center(
                      child: FitLine(
                        label,
                        maxLines: 2,
                        minScale: 0.86,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          // 일본어와 NunitoVi 를 쓰는 언어는 글자가 넓어 조금 작게
                          fontSize:
                              const {'ja', 'vi'}.contains(L10n.instance.lang)
                              ? 12
                              : 13.5,
                          height: 1.08,
                          color: const Color(0xFF6B5638),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (pick.on || pick.tryOn)
              Positioned(
                right: 0,
                top: 0,
                child: ArtImage(
                  Art.icon(pick.on ? 'check' : 'outfit'),
                  size: 22,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// 옷장 맨 위 입구: 작은 사진 한 장 + 이름.
class PhotoStudioBanner extends StatelessWidget {
  const PhotoStudioBanner({super.key, required this.game});
  final GameState game;

  @override
  Widget build(BuildContext context) {
    // 작은 사진이라 친구를 더 크게 당겨 보여 준다
    final shot = firstShot(game);
    for (final (i, f) in shot.friends.indexed) {
      f
        ..resize(f.size * 1.55)
        ..moveTo(f.x, i == 0 ? 1.02 : 0.96);
    }
    return _frame(context, shot);
  }

  Widget _frame(BuildContext context, PhotoShot shot) => GestureDetector(
    key: const ValueKey('studio-entry'),
    behavior: HitTestBehavior.opaque,
    onTap: () => showPhotoStudio(context, game),
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2D3B5), width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFF7A5230), width: 2.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(9.5),
              child: PhotoShotView(
                shot: shot,
                game: game,
                size: const Size(116, 88),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine(
                  tr('studio.title'),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.1,
                    color: Color(0xFF5A3E12),
                  ),
                ),
                const SizedBox(height: 4),
                FitLine(
                  tr('studio.entrySub'),
                  maxLines: 2,
                  style: const TextStyle(
                    fontSize: 14,
                    height: 1.15,
                    color: Color(0xFF8A6A4C),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          ArtImage(Art.icon('share'), size: 44),
        ],
      ),
    ),
  );
}
