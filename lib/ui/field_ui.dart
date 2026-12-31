import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/field_theme.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'garden/garden_scene.dart';
import 'explain_ui.dart';
import 'theme.dart';
import 'widgets/why_tap.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/reward_popup.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/settings_kit.dart';

/// 졸업 정원 꾸미기 (D-265): 한 번이라도 연 장식 · 랜드마크 · 기념품을 마음대로 놓는다.
/// 아래 목록을 누르면 놓이고, 정원에서 끌어 옮긴다. 놓인 것을 누르면 고르고 '빼기'.
/// 정원 바로 아래 한 줄이 '이번 주 주제' (밖에서는 새로 온 주에 화살표의 빨간 점 하나만).
Future<void> showFieldEditor(BuildContext context, GameState game) {
  sfx(Sfx.open);
  game.seeFieldTheme();
  return Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => FieldEditor(game: game)));
}

class FieldEditor extends StatefulWidget {
  const FieldEditor({super.key, required this.game});
  final GameState game;

  @override
  State<FieldEditor> createState() => _FieldEditorState();
}

enum _Tab { decor, landmark, bg }

class _FieldEditorState extends State<FieldEditor> {
  GameState get game => widget.game;
  _Tab _tab = _Tab.decor;

  /// 고른 조각 (-1 = 랜드마크, null = 없음).
  int? _sel;
  String? _note;
  int _noteId = 0;

  /// 끌거나 크기를 바꾸는 동안의 조각 (D-386). 손을 뗄 때 한 번만 게임에 적는다:
  /// 전에는 손가락이 움직일 때마다 뒤의 첫 화면과 아래 목록까지 다시 그려 버벅였다.
  final _live =
      ValueNotifier<({int i, double x, double y, double scale, bool drag})?>(
        null,
      );

  /// 이 화면에 보이는 것이 바뀔 때만 다시 그린다 (게임은 0.1초마다 '바뀌었다' 고 알린다).
  int _sig = 0;
  int get _sigNow => Object.hash(
    Object.hashAll([
      for (final p in game.field) ...[p.key, p.style, p.x, p.y, p.scale],
    ]),
    game.fieldLandmark,
    game.fieldLandmarkX,
    game.fieldLandmarkY,
    game.fieldLandmarkScale,
    game.fieldBgNow,
    game.fieldTheme?.id,
    game.fieldThemeClaimed,
  );
  void _onGame() {
    final s = _sigNow;
    if (s != _sig) setState(() => _sig = s);
  }

  void _onLang() => setState(() => _listKey = null);

  @override
  void initState() {
    super.initState();
    _sig = _sigNow;
    game.addListener(_onGame);
    L10n.instance.addListener(_onLang);
  }

  @override
  void dispose() {
    game.removeListener(_onGame);
    L10n.instance.removeListener(_onLang);
    _live.dispose();
    super.dispose();
  }

  /// 아래 목록은 놓은 것 · 갈래가 바뀔 때만 새로 만든다.
  Object? _listKey;
  Widget _listNow = const SizedBox.shrink();
  Widget _cachedList() {
    final key = Object.hash(
      _tab,
      Object.hashAll([for (final p in game.field) p.key]),
      game.fieldLandmark,
      game.fieldBgNow,
      _open?.id,
    );
    if (key != _listKey) {
      _listKey = key;
      _listNow = _list();
    }
    return _listNow;
  }

  void _say(String t) {
    final id = ++_noteId;
    setState(() => _note = t);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _noteId == id) setState(() => _note = null);
    });
  }

  /// 아직 선물을 안 받은 이번 주 주제 (목록에서 어울리는 장식을 앞에 · 반짝 표시).
  FieldTheme? get _open => game.fieldThemeClaimed ? null : game.fieldTheme;

  List<FieldOption> _options(FieldTheme? t) {
    final all = [
      for (final o in game.fieldCatalog)
        if (Art.decor(o.def, style: o.style).available) o,
    ];
    if (t == null) return all;
    return [
      ...all.where((o) => t.fits(o.def.id)),
      ...all.where((o) => !t.fits(o.def.id)),
    ];
  }

  /// 주제 줄: 완성했으면 바로 선물, 아니면 주제 카드.
  Future<void> _onTheme(FieldTheme t) async {
    final r = game.claimFieldTheme();
    if (r == null) {
      sfx(Sfx.open);
      await showFieldTheme(context, game, t);
      if (mounted) setState(() => _tab = _Tab.decor);
      return;
    }
    setState(() => _sel = null);
    await RewardPopup.showBig(
      context,
      r,
      title: tr('fieldTheme.done', {'name': tr(t.nameKey)}),
      sub: tr('fieldTheme.next'),
    );
  }

  List<int> get _landmarks => [
    for (final a in game.fieldLandmarks)
      if (Art.fieldLandmark(a, game.landmarkLook(a)).available) a,
  ];

  List<String> get _bgs => [
    for (final b in game.fieldBgs)
      if (Art.has('assets/art/areas/${b}_bg.webp')) b,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.bgTop,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _topBar(),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
              child: _canvas(),
            ),
            if (game.fieldTheme case final t?)
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
                child: _ThemeBar(
                  game: game,
                  theme: t,
                  onTap: () => _onTheme(t),
                ),
              )
            else
              const SizedBox(height: 10),
            _tabs(),
            Expanded(child: _cachedList()),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(8, 6, 12, 2),
    child: Row(
      children: [
        // 정원 크게 보기와 같은 뒤로 버튼 (D-322)
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            sfx(Sfx.tap);
            Navigator.pop(context);
          },
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
            child: ArtImage(Art.icon('back'), size: 40),
          ),
        ),
        ArtImage(Art.icon('party'), size: 28),
        const SizedBox(width: 6),
        Expanded(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              sfx(Sfx.tap);
              showExplain(context, Explain.field);
            },
            child: Row(
              children: [
                Flexible(
                  child: FitLine.oneLine(
                    tr('field.title'),
                    style: const TextStyle(
                      fontSize: 21,
                      color: Color(0xFF5A3E12),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const AskDot(size: 24),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFFE2D3B5)),
          ),
          child: Text(
            '${game.field.length}/${FieldGarden.maxPieces}',
            style: const TextStyle(fontSize: 15, color: Color(0xFF5A3E12)),
          ),
        ),
      ],
    ),
  );

  Widget _canvas() => LayoutBuilder(
    builder: (context, c) {
      final w = c.maxWidth;
      final h = w / GardenScene.aspect;
      final sz = w * GardenScene.decorK;
      final layers = <({double y, Widget child})>[];
      final lm = game.fieldLandmark;
      if (lm != null) {
        layers.add((
          y: game.fieldLandmarkY * h,
          child: _piece(
            -1,
            w,
            h,
            (x: game.fieldLandmarkX, y: game.fieldLandmarkY),
            game.fieldLandmarkScale,
            Image.asset(
              Art.fieldLandmark(lm, game.landmarkLook(lm)).path,
              fit: BoxFit.contain,
              alignment: Alignment.bottomCenter,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
          ),
        ));
      }
      for (var i = 0; i < game.field.length; i++) {
        final p = game.field[i];
        final d = game.fieldDef(p.key);
        if (d == null) continue;
        layers.add((
          y: p.y * h + sz * 0.44,
          child: _piece(
            i,
            w,
            h,
            (x: p.x, y: p.y),
            p.scale,
            FittedBox(child: ArtImage(Art.decor(d, style: p.style), size: 100)),
          ),
        ));
      }
      layers.sort((a, b) => a.y.compareTo(b.y));
      return Container(
        height: h + 6,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: const Color(0xFF7A5230), width: 3),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: GestureDetector(
            // 빈 땅을 누르면 고른 것을 놓아 준다
            onTap: () => setState(() => _sel = null),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: RepaintBoundary(
                    child: Image.asset(
                      'assets/art/areas/${game.fieldBgNow}_bg.webp',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) =>
                          const ColoredBox(color: Color(0xFFE9F2DA)),
                    ),
                  ),
                ),
                for (final l in layers) l.child,
                if (_sel case final i? when _has(i)) _sizeBar(i, w, h),
                // 짧은 안내: 비어 있으면 놓는 법, 꽉 찼으면 잠깐 알림
                if (_note != null || (game.field.isEmpty && lm == null))
                  Positioned(
                    left: 12,
                    right: 12,
                    bottom: 12,
                    child: IgnorePointer(
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: FitLine(
                            _note ?? tr('field.hint'),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: _note != null
                                  ? const Color(0xFFB0402A)
                                  : const Color(0xFF6B5A44),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    },
  );

  bool _has(int i) =>
      i == -1 ? game.fieldLandmark != null : i < game.field.length;

  /// 조각 [i] 가 차지하는 칸 (-1 = 랜드마크). 크기를 바꿔도 바닥 자리는 그대로.
  static Rect _box(int i, double w, double h, double x, double y, double k) {
    final base = w * GardenScene.decorK;
    if (i == -1) {
      final s = base * Landmarks.scale * k;
      return Rect.fromLTWH(x * w - s * 0.6, y * h - s, s * 1.2, s);
    }
    final s = base * k;
    return Rect.fromCenter(
      center: Offset(x * w, y * h - base * 0.44 * (k - 1)),
      width: s * 1.2,
      height: s * 1.2,
    );
  }

  Widget _piece(
    int i,
    double w,
    double h,
    ({double x, double y}) at,
    double scale,
    Widget art,
  ) {
    void put() {
      final l = _live.value;
      if (l == null || l.i != i) return;
      i == -1 ? game.fieldMoveLandmark(l.x, l.y) : game.fieldMove(i, l.x, l.y);
      _live.value = null;
    }

    return ValueListenableBuilder(
      key: ValueKey(i == -1 ? 'field-lm' : 'field-${game.field[i].key}'),
      valueListenable: _live,
      child: RepaintBoundary(child: art),
      builder: (_, live, art) {
        final l = live?.i == i ? live : null;
        final x = l?.x ?? at.x, y = l?.y ?? at.y, k = l?.scale ?? scale;
        return Positioned.fromRect(
          rect: _box(i, w, h, x, y, k),
          child: _drag(
            selected: _sel == i,
            onSelect: () {
              if (_sel != i) setState(() => _sel = i);
            },
            onMove: (d) {
              final c = i == -1
                  ? GameState.fieldLandmarkAt(x + d.dx / w, y + d.dy / h)
                  : GameState.fieldAt(x + d.dx / w, y + d.dy / h);
              _live.value = (i: i, x: c.$1, y: c.$2, scale: k, drag: true);
            },
            onDrop: put,
            onRemove: () {
              i == -1 ? game.setFieldLandmark(null) : game.fieldRemove(i);
              setState(() => _sel = null);
            },
            // 여백 1.2배 안에 그림
            child: i == -1
                ? art!
                : Center(
                    child: FractionallySizedBox(
                      widthFactor: 1 / 1.2,
                      heightFactor: 1 / 1.2,
                      child: art,
                    ),
                  ),
          ),
        );
      },
    );
  }

  /// 고른 조각의 크기 막대 (D-386): 하늘 쪽 빈 곳에. 조각이 거기까지 닿으면 아래쪽에.
  /// 끄는 동안에는 숨는다.
  Widget _sizeBar(int i, double w, double h) {
    final lm = i == -1;
    final min = lm ? FieldGarden.lmMinScale : FieldGarden.minScale;
    final max = lm ? FieldGarden.lmMaxScale : FieldGarden.maxScale;
    final p = lm ? null : game.field[i];
    final x = p?.x ?? game.fieldLandmarkX, y = p?.y ?? game.fieldLandmarkY;
    final scale = p?.scale ?? game.fieldLandmarkScale;
    final top = _box(i, w, h, x, y, max).top > 58;
    final art = lm
        ? Art.fieldLandmark(
            game.fieldLandmark!,
            game.landmarkLook(game.fieldLandmark!),
          )
        : Art.decor(game.fieldDef(p!.key)!, style: p.style);
    return Positioned(
      left: 0,
      right: 0,
      top: top ? 8 : null,
      bottom: top ? null : 8,
      child: ValueListenableBuilder(
        valueListenable: _live,
        builder: (_, live, _) {
          if (live?.drag ?? false) return const SizedBox.shrink();
          final now = live?.i == i ? live!.scale : scale;
          return Center(
            child: GestureDetector(
              onTap: () {}, // 막대 둘레를 눌러도 고른 것이 풀리지 않게
              child: Container(
                key: const ValueKey('field-size'),
                width: 226,
                height: 46,
                padding: const EdgeInsets.symmetric(horizontal: 9),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.94),
                  borderRadius: BorderRadius.circular(23),
                  border: Border.all(
                    color: const Color(0xFFE2D3B5),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  children: [
                    ArtImage(art, size: 17),
                    const SizedBox(width: 6),
                    Expanded(
                      child: GameSlider(
                        value: ((now - min) / (max - min)).clamp(0.0, 1.0),
                        label: tr('field.size'),
                        onChanged: (v) => _live.value = (
                          i: i,
                          x: x,
                          y: y,
                          scale: _round(min + v * (max - min)),
                          drag: false,
                        ),
                        onEnd: (v) {
                          game.fieldResize(i, _round(min + v * (max - min)));
                          _live.value = null;
                        },
                      ),
                    ),
                    const SizedBox(width: 5),
                    ArtImage(art, size: 31),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  static double _round(double v) => (v * 100).round() / 100;

  /// 끌어 옮기는 조각: 고르면 금빛 바닥 고리 + 오른쪽 위 빼기 단추.
  Widget _drag({
    required bool selected,
    required VoidCallback onSelect,
    required ValueChanged<Offset> onMove,
    required VoidCallback onDrop,
    required VoidCallback onRemove,
    required Widget child,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onSelect,
    onPanStart: (_) => onSelect(),
    onPanUpdate: (e) => onMove(e.delta),
    onPanEnd: (_) => onDrop(),
    onPanCancel: onDrop,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        if (selected)
          Positioned(
            left: 4,
            right: 4,
            bottom: 0,
            height: 16,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: const Color(0x55FFD866),
                border: Border.all(color: const Color(0xFFE0A21E), width: 2),
              ),
            ),
          ),
        Positioned.fill(child: child),
        if (selected)
          Positioned(
            right: -4,
            top: -4,
            child: GestureDetector(
              onTap: () {
                sfx(Sfx.tap);
                onRemove();
              },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFE07A5F),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white, width: 2),
                ),
                child: Text(
                  tr('field.remove'),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  Widget _tabs() => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 10),
    child: Row(
      children: [
        for (final t in _Tab.values) ...[
          if (t != _Tab.values.first) const SizedBox(width: 6),
          Expanded(
            child: GestureDetector(
              onTap: () {
                sfx(Sfx.tap);
                setState(() => _tab = t);
              },
              child: Container(
                height: 40,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  color: _tab == t ? const Color(0xFFFFE9AE) : Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _tab == t
                        ? const Color(0xFFE0A21E)
                        : const Color(0xFFE2D3B5),
                    width: _tab == t ? 2.5 : 1.5,
                  ),
                ),
                child: FitLine.oneLine(
                  switch (t) {
                    _Tab.decor => tr('field.tabDecor'),
                    _Tab.landmark => tr('field.tabLandmark'),
                    _Tab.bg => tr('field.tabBg'),
                  },
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 15,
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

  Widget _list() {
    final tiles = <Widget>[];
    String? empty;
    switch (_tab) {
      case _Tab.decor:
        final theme = _open; // 끌 때마다 다시 그리니 한 번만 센다
        final opts = _options(theme);
        if (opts.isEmpty) empty = tr('field.noDecor');
        for (final o in opts) {
          final on = game.fieldHas(o.key);
          tiles.add(
            _Tile(
              on: on,
              fits: theme?.fits(o.def.id) ?? false,
              label: _pieceName(o.def),
              onTap: () {
                sfx(Sfx.tap);
                if (on) {
                  final i = game.field.indexWhere((p) => p.key == o.key);
                  game.fieldRemove(i);
                  setState(() => _sel = null);
                } else if (!game.fieldAdd(o)) {
                  _say(tr('field.full', {'n': FieldGarden.maxPieces}));
                } else {
                  setState(() => _sel = game.field.length - 1);
                  // 방금 놓은 것으로 주제가 완성됐으면 (줄이 금빛 '선물 받기' 로 바뀐다)
                  if ((theme?.fits(o.def.id) ?? false) &&
                      game.fieldThemeReady) {
                    sfx(Sfx.levelup);
                    haptic(Haptic.big);
                  }
                }
              },
              child: ArtImage(Art.decor(o.def, style: o.style), size: 58),
            ),
          );
        }
      case _Tab.landmark:
        final lms = _landmarks;
        if (lms.isEmpty) empty = tr('field.noLandmark');
        for (final a in lms) {
          final on = game.fieldLandmark == a;
          tiles.add(
            _Tile(
              on: on,
              label: _landmarkName(a),
              onTap: () {
                sfx(Sfx.tap);
                game.setFieldLandmark(on ? null : a);
                setState(() => _sel = on ? null : -1);
              },
              child: ArtImage(
                Art.fieldLandmark(a, game.landmarkLook(a)),
                size: 58,
              ),
            ),
          );
        }
      case _Tab.bg:
        for (final b in _bgs) {
          final on = game.fieldBgNow == b;
          tiles.add(
            _Tile(
              on: on,
              label: fieldBgName(b),
              onTap: () {
                sfx(Sfx.tap);
                game.setFieldBg(b);
              },
              child: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.asset(
                  'assets/art/areas/${b}_bg.webp',
                  width: 72,
                  height: 48,
                  fit: BoxFit.cover,
                ),
              ),
            ),
          );
        }
    }
    if (empty != null) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        child: IconText(
          empty,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, color: Color(0xFF6B5A44)),
        ),
      );
    }
    return LayoutBuilder(
      builder: (context, c) => GridView.builder(
        padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: max(3, (c.maxWidth / 110).floor()),
          mainAxisExtent: 112,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
        ),
        itemCount: tiles.length,
        itemBuilder: (_, i) => tiles[i],
      ),
    );
  }

  /// 조각 이름: 기념품은 회차 기념품 이름 · 이벤트 이름, 장식은 장식 이름.
  String _pieceName(DecorDef d) {
    if (!d.id.startsWith('souv:')) return decorName(d);
    final id = d.id.substring(5);
    final k = Renewal.keepsakes.where((x) => x.id == id).firstOrNull;
    if (k != null) return tr(k.nameKey);
    return tr('field.souvenirOf', {'name': tr('event.name.$id')});
  }

  String _landmarkName(int a) {
    final k = Renewal.keepsakeLandmark(a);
    if (k != null) return tr(k.nameKey);
    return tr('landmark.${Landmarks.idOf(a)}');
  }
}

/// 정원 배경 이름: 회차 기념품 · 이벤트 정원 · 구역 (졸업 정원 꾸미기 · 친구 사진관).
String fieldBgName(String id) {
  final k = Renewal.keepsakes.where((x) => x.id == id).firstOrNull;
  return k != null ? tr(k.nameKey) : tr('area.$id');
}

/// 정원 아래 한 줄: 이번 주 주제 · 모은 수. 완성하면 금빛 '선물 받기', 받은 뒤엔 완성 표시.
class _ThemeBar extends StatelessWidget {
  const _ThemeBar({
    required this.game,
    required this.theme,
    required this.onTap,
  });
  final GameState game;
  final FieldTheme theme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final done = game.fieldThemeClaimed;
    final n = min(FieldThemes.need, game.fieldThemePieces(theme).length);
    final ready = !done && n >= FieldThemes.need;
    const ink = Color(0xFF5A3E12);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 260),
        height: 56,
        padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
        decoration: BoxDecoration(
          color: ready ? const Color(0xFFFFE9AE) : const Color(0xFFFFFBF0),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: ready ? const Color(0xFFE0A21E) : const Color(0xFFE2D3B5),
            width: ready ? 2.5 : 1.5,
          ),
        ),
        child: Row(
          children: [
            ArtImage(_themeArt(theme.hero), size: 42),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  HintLabel(
                    hint: tr('hint.theme', {
                      'n': FieldThemes.need,
                      'e': FieldThemes.reward.energy,
                    }),
                    child: FitLine.oneLine(
                      tr('fieldTheme.tag'),
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.15,
                        color: Color(0xFF8A6A3A),
                      ),
                    ),
                  ),
                  FitLine.oneLine(
                    tr(theme.nameKey),
                    style: const TextStyle(
                      fontSize: 17,
                      height: 1.2,
                      color: ink,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (ready)
              SizedBox(
                height: 42,
                child: FilledButton(
                  style: framedButton(
                    FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    'button_gold',
                  ),
                  onPressed: onTap,
                  child: IconText(
                    tr('fieldTheme.claim'),
                    maxLines: 1,
                    style: const TextStyle(fontSize: 15),
                  ),
                ),
              )
            else ...[
              if (done)
                ArtImage(Art.icon('check'), size: 26)
              else
                Text(
                  '$n/${FieldThemes.need}',
                  style: const TextStyle(fontSize: 18, color: ink),
                ),
              const SizedBox(width: 4),
              ArtImage(Art.icon('chevron'), size: 16),
            ],
          ],
        ),
      ),
    );
  }
}

ArtRef _themeArt(String decorId) => Art.decor(DecorDef(decorId, '', 0, 0));

/// 주제 카드: 그림 · 이름 · 놓은 장식 다섯 칸 · 선물. 버튼은 하나 (꾸미러 가기).
Future<void> showFieldTheme(
  BuildContext context,
  GameState game,
  FieldTheme t,
) => popDialog<void>(
  context: context,
  builder: (ctx) {
    final done = game.fieldThemeClaimed;
    final placed = [
      for (final p in game.fieldThemePieces(t))
        if (game.fieldDef(p.key) case final d?) Art.decor(d, style: p.style),
    ];
    // 빈 칸에는 아직 안 놓은 어울리는 장식을 흐리게 (무엇을 놓을지 바로 보이게)
    final more = [
      for (final o in game.fieldCatalog)
        if (t.fits(o.def.id) && !game.fieldHas(o.key))
          Art.decor(o.def, style: o.style),
    ];
    return RichDialog(
      band: RichBand.scene(
        bg: t.bg,
        hero: BandProp(_themeArt(t.hero), .86, .5, .47),
        colors: const [Color(0xFFBFE3F5), Color(0xFFE9F2DA)],
        props: [
          BandProp(_themeArt(t.mates[0]), .56, .19, .62),
          BandProp(_themeArt(t.mates[1]), .56, .81, .62),
        ],
      ),
      tag: tr('fieldTheme.tagShort'),
      tagColor: const Color(0xFF3E8E4E),
      title: tr(t.nameKey),
      subtitle: done
          ? tr('fieldTheme.next')
          : tr('fieldTheme.how', {'n': FieldThemes.need}),
      body: [
        const SizedBox(height: 10),
        Row(
          children: [
            for (var i = 0; i < FieldThemes.need; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _ThemeSlot(
                    art: i < placed.length
                        ? placed[i]
                        : i - placed.length < more.length
                        ? more[i - placed.length]
                        : null,
                    on: i < placed.length,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF3C4),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              Expanded(
                child: FitLine.oneLine(
                  tr('fieldTheme.gift'),
                  style: const TextStyle(
                    fontSize: 15,
                    color: Color(0xFF6B5638),
                  ),
                ),
              ),
              if (done)
                ArtImage(Art.icon('check'), size: 24)
              else
                IconText(
                  '[[energy]] ${FieldThemes.reward.energy}',
                  style: const TextStyle(
                    fontSize: 19,
                    color: Color(0xFF5A3E12),
                  ),
                ),
            ],
          ),
        ),
      ],
      cta: tr(done ? 'levelUp.ok' : 'fieldTheme.go'),
      onCta: () {
        sfx(Sfx.tap);
        Navigator.pop(ctx);
      },
    );
  },
);

class _ThemeSlot extends StatelessWidget {
  const _ThemeSlot({required this.art, required this.on});
  final ArtRef? art;
  final bool on;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: on ? const Color(0xFFE6F2DC) : Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(
        color: on ? Palette.primary : const Color(0xFFE2D3B5),
        width: on ? 2.5 : 1.5,
      ),
    ),
    child: Stack(
      children: [
        if (art != null)
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.all(5),
              child: Opacity(
                opacity: on ? 1 : .32,
                child: FittedBox(child: ArtImage(art!, size: 48)),
              ),
            ),
          ),
        if (on)
          Positioned(
            right: 1,
            top: 1,
            child: ArtImage(Art.icon('check'), size: 17),
          ),
      ],
    ),
  );
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.on,
    required this.label,
    required this.onTap,
    required this.child,
    this.fits = false,
  });
  final bool on;

  /// 이번 주 주제에 어울리는 장식 (왼쪽 위 반짝).
  final bool fits;
  final String label;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      height: 112,
      padding: const EdgeInsets.fromLTRB(4, 6, 4, 4),
      decoration: BoxDecoration(
        color: on ? const Color(0xFFE6F2DC) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: on ? Palette.primary : const Color(0xFFE2D3B5),
          width: on ? 2.5 : 1.5,
        ),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              SizedBox(height: 60, child: Center(child: child)),
              const SizedBox(height: 4),
              FitLine(
                label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.1,
                  color: Color(0xFF6B5638),
                ),
              ),
            ],
          ),
          if (fits)
            Positioned(
              left: 0,
              top: 0,
              child: ArtImage(Art.icon('sparkle'), size: 20),
            ),
          if (on)
            Positioned(
              right: 0,
              top: 0,
              child: ArtImage(Art.icon('check'), size: 20),
            ),
        ],
      ),
    ),
  );
}
