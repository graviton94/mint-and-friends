import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'garden/garden_scene.dart';
import 'theme.dart';
import 'widgets/fit_line.dart';
import 'widgets/icon_text.dart';

/// 졸업 정원 꾸미기 (D-265): 한 번이라도 연 장식 · 랜드마크 · 기념품을 마음대로 놓는다.
/// 아래 목록을 누르면 놓이고, 정원에서 끌어 옮긴다. 놓인 것을 누르면 고르고 '빼기'.
Future<void> showFieldEditor(BuildContext context, GameState game) {
  sfx(Sfx.open);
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

  void _say(String t) {
    final id = ++_noteId;
    setState(() => _note = t);
    Future.delayed(const Duration(milliseconds: 2200), () {
      if (mounted && _noteId == id) setState(() => _note = null);
    });
  }

  List<FieldOption> get _options => [
    for (final o in game.fieldCatalog)
      if (Art.decor(o.def, style: o.style).available) o,
  ];

  List<int> get _landmarks => [
    for (final a in game.fieldLandmarks)
      if (Art.fieldLandmark(a, game.landmarkLevel(a)).available) a,
  ];

  List<String> get _bgs => [
    for (final b in game.fieldBgs)
      if (Art.has('assets/art/areas/${b}_bg.webp')) b,
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.bgTop,
      body: ListenableBuilder(
        listenable: Listenable.merge([game, L10n.instance]),
        builder: (context, _) => SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _topBar(),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 4, 10, 0),
                child: _canvas(),
              ),
              SizedBox(
                height: 30,
                child: Center(
                  child: FitLine.oneLine(
                    _note ?? tr('field.hint'),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13.5,
                      color: _note != null
                          ? const Color(0xFFB0402A)
                          : const Color(0xFF6B5A44),
                    ),
                  ),
                ),
              ),
              _tabs(),
              Expanded(child: _list()),
            ],
          ),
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
          child: FitLine.oneLine(
            tr('field.title'),
            style: const TextStyle(fontSize: 21, color: Color(0xFF5A3E12)),
          ),
        ),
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
      final lmH = sz * Landmarks.scale;
      final layers = <({double y, Widget child})>[];
      final lm = game.fieldLandmark;
      if (lm != null) {
        final x = game.fieldLandmarkX * w, y = game.fieldLandmarkY * h;
        layers.add((
          y: y,
          child: Positioned(
            key: const ValueKey('field-lm'),
            left: x - lmH * 0.6,
            top: y - lmH,
            width: lmH * 1.2,
            height: lmH,
            child: _drag(
              selected: _sel == -1,
              onSelect: () => setState(() => _sel = -1),
              onMove: (d) => game.fieldMoveLandmark(
                game.fieldLandmarkX + d.dx / w,
                game.fieldLandmarkY + d.dy / h,
              ),
              onRemove: () {
                game.setFieldLandmark(null);
                setState(() => _sel = null);
              },
              child: Image.asset(
                Art.fieldLandmark(lm, game.landmarkLevel(lm)).path,
                fit: BoxFit.contain,
                alignment: Alignment.bottomCenter,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ));
      }
      for (var i = 0; i < game.field.length; i++) {
        final p = game.field[i];
        final d = game.fieldDef(p.key);
        if (d == null) continue;
        final x = p.x * w, y = p.y * h;
        layers.add((
          y: y + sz * 0.44,
          child: Positioned(
            key: ValueKey('field-${p.key}'),
            left: x - sz * 0.6,
            top: y - sz * 0.6,
            width: sz * 1.2,
            height: sz * 1.2,
            child: _drag(
              selected: _sel == i,
              onSelect: () => setState(() => _sel = i),
              onMove: (dd) =>
                  game.fieldMove(i, p.x + dd.dx / w, p.y + dd.dy / h),
              onRemove: () {
                game.fieldRemove(i);
                setState(() => _sel = null);
              },
              child: Center(
                child: ArtImage(Art.decor(d, style: p.style), size: sz),
              ),
            ),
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
                  child: Image.asset(
                    'assets/art/areas/${game.fieldBgNow}_bg.webp',
                    fit: BoxFit.cover,
                    errorBuilder: (_, _, _) =>
                        const ColoredBox(color: Color(0xFFE9F2DA)),
                  ),
                ),
                for (final l in layers) l.child,
                if (game.field.isEmpty && lm == null)
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 14,
                    child: Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: IconText(
                          tr('field.empty'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF6B5A44),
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

  /// 끌어 옮기는 조각: 고르면 금빛 바닥 고리 + 오른쪽 위 빼기 단추.
  Widget _drag({
    required bool selected,
    required VoidCallback onSelect,
    required ValueChanged<Offset> onMove,
    required VoidCallback onRemove,
    required Widget child,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onSelect,
    onPanStart: (_) => onSelect(),
    onPanUpdate: (e) => onMove(e.delta),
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
        final opts = _options;
        if (opts.isEmpty) empty = tr('field.noDecor');
        for (final o in opts) {
          final on = game.fieldHas(o.key);
          tiles.add(
            _Tile(
              on: on,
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
                Art.fieldLandmark(a, game.landmarkLevel(a)),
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
              label: _bgName(b),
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
      builder: (context, c) {
        final cols = max(3, (c.maxWidth / 110).floor());
        final tw = (c.maxWidth - 20 - 8 * (cols - 1)) / cols;
        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 16),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final t in tiles) SizedBox(width: tw, child: t)],
          ),
        );
      },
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

  String _bgName(String id) {
    final k = Renewal.keepsakes.where((x) => x.id == id).firstOrNull;
    if (k != null) return tr(k.nameKey);
    final ev = EventGardens.all.where((g) => g.id == id).firstOrNull;
    if (ev != null) return tr('area.${ev.id}');
    return tr('area.$id');
  }
}

class _Tile extends StatelessWidget {
  const _Tile({
    required this.on,
    required this.label,
    required this.onTap,
    required this.child,
  });
  final bool on;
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
