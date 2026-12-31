// 장식을 산 날의 축하 창 · 살 수 있는 장식 안내 창 (D-386, D-387).
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'area_reveal_ui.dart' show AreaMedal;
import 'garden/garden_scene.dart';
import 'widgets/confetti.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';
import 'widgets/round_frame.dart';

const _ink = Color(0xFF5A3B1E), _soft = Color(0xFF8A6A3A);

/// 축하 창: 산 장식이 내 정원에 톡 내려앉고 친구들이 폴짝 뛴다. 아래 여덟 칸에 새 장식이 찬다.
/// [slots] 는 [area] 에 방금 놓은 자리들, [back] 은 다시 놀러 온 친구들.
Future<void> showDecorThanks(
  BuildContext context,
  GameState game, {
  required int area,
  required List<int> slots,
  int paid = 0,
  List<String> back = const [],
}) => popDialog<void>(
  context: context,
  barrierColor: const Color(0x991E1A14),
  builder: (_) =>
      DecorStage(game: game, area: area, slots: slots, paid: paid, back: back),
);

/// 졸업 정원에서 꾸미기를 눌렀을 때, 다른 정원에 살 수 있는 새 장식이 있으면 먼저 묻는다.
/// 이동하기 true, 졸업 정원 꾸미기 false, 닫기 null.
Future<bool?> askDecorReady(
  BuildContext context,
  GameState game,
  ({int area, int slot}) ready,
) => popDialog<bool>(
  context: context,
  barrierColor: const Color(0x991E1A14),
  builder: (_) =>
      DecorStage(game: game, area: ready.area, slots: [ready.slot], ask: true),
);

/// 별이 새 장식 값만큼 모였다 (D-403): 바로 놓기 true, 꾸미기에서 고르기 false, 닫기 null.
Future<bool?> askPlaceDecor(
  BuildContext context,
  GameState game,
  ({int area, int slot}) ready,
) => popDialog<bool>(
  context: context,
  barrierColor: const Color(0x991E1A14),
  builder: (_) => DecorStage(
    game: game,
    area: ready.area,
    slots: [ready.slot],
    ask: true,
    place: true,
  ),
);

/// 두 창의 한 틀: 그 정원(놓은 장식 그대로) 앞에 새 장식이 크게 서고, 양옆에 친구 둘.
class DecorStage extends StatefulWidget {
  const DecorStage({
    super.key,
    required this.game,
    required this.area,
    required this.slots,
    this.paid = 0,
    this.back = const [],
    this.ask = false,
    this.place = false,
  });
  final GameState game;
  final int area;
  final List<int> slots;

  /// 코인 보너스가 붙는 장식 수 (이벤트 정원은 0).
  final int paid;
  final List<String> back;

  /// 아직 안 산 장식을 보여 주며 묻는 창.
  final bool ask;

  /// [ask] 창에서 그 자리에 바로 놓는다.
  final bool place;

  @override
  State<DecorStage> createState() => _DecorStageState();
}

class _DecorStageState extends State<DecorStage> with TickerProviderStateMixin {
  // 한 번에 하나씩: 메달 → 장식이 내려앉음 → 친구들 폴짝 → 칸이 참 (밀리초)
  static const double _ms = 2000;
  static const double _dropAt = 380, _dropLen = 620, _dropGap = 130;
  static const double _fillLen = 420;

  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _ms.round()),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  GameState get game => widget.game;
  late final AreaDef def = Garden.areaAt(widget.area);

  /// 앞에 세울 장식: 여럿이면 둘 (친구를 가리지 않게, 나머지는 아래 칸에서 함께 반짝인다).
  late final List<int> _heroes = widget.slots.take(2).toList();

  /// 양옆의 친구: 민트와, 이 정원에 있는 가장 친한 친구.
  late final List<String> _cast = [
    Friends.starter,
    ...([
      for (final f in game.friends)
        if (f != Friends.starter) f,
    ]..sort((a, b) => game.friendBond(b).compareTo(game.friendBond(a)))).take(
      1,
    ),
  ];

  double get _landAt => _dropAt + _dropLen * 0.52;
  double get _fillAt => _dropAt + _dropLen + _dropGap * (_heroes.length - 1);
  double get _t => _c.value * _ms;
  static double _seg(double t, double from, double len) =>
      ((t - from) / len).clamp(0.0, 1.0);

  bool _burst = false;
  late final List<(double, VoidCallback)> _cues = [
    if (!widget.ask) ...[
      (
        _landAt,
        () {
          sfx(Sfx.levelup);
          haptic(Haptic.big);
          setState(() => _burst = true);
        },
      ),
      (_fillAt + 80, () => sfx(Sfx.cardShine)),
    ],
  ];

  @override
  void initState() {
    super.initState();
    if (widget.ask) sfx(Sfx.open);
    _c.addListener(() {
      while (_cues.isNotEmpty && _t >= _cues.first.$1) {
        _cues.removeAt(0).$2();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _cues.clear();
      _c.value = 1;
    } else if (_c.value == 0) {
      _c.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    _idle.dispose();
    super.dispose();
  }

  void _close([bool? v]) {
    sfx(Sfx.tap);
    Navigator.pop(context, v);
  }

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).height < 700;
    final medal = small ? 70.0 : 84.0, rise = medal * 0.46;
    final one = widget.slots.length == 1;
    final name = decorName(def.decor[widget.slots.first]);
    final cost = game.slotCost(widget.area, widget.slots.first);
    return RichDialog(
      closable: widget.ask,
      onClose: _close,
      bandRatio: small ? 1.5 : 1.12,
      fadeFrom: 0.8,
      crestRise: rise,
      party: _burst,
      crest: AreaMedal(
        def: def,
        size: medal,
        clock: Listenable.merge([_c, _idle]),
        pop: () => _seg(_t, 0, 320),
        shine: () => _seg(_t, 200, 520),
        idle: () => _idle.value,
      ),
      band: LayoutBuilder(
        builder: (_, c) => Stack(
          fit: StackFit.expand,
          children: [
            GardenShot(
              game: game,
              area: widget.area,
              focus: widget.slots.first,
              hide: {for (final i in widget.slots) i},
              width: c.maxWidth,
              height: c.maxHeight,
            ),
            const StageShade(),
          ],
        ),
      ),
      front: LayoutBuilder(
        builder: (_, c) => Stack(
          clipBehavior: Clip.none,
          children: [
            AnimatedBuilder(
              animation: Listenable.merge([_c, _idle]),
              builder: (_, _) => Stack(
                clipBehavior: Clip.none,
                children: _stage(c.maxWidth, c.maxHeight),
              ),
            ),
            if (_burst)
              Positioned(
                left: c.maxWidth / 2 - 115,
                top: c.maxHeight * 0.1,
                child: const IgnorePointer(child: ConfettiBurst(width: 230)),
              ),
          ],
        ),
      ),
      title: widget.place
          ? name
          : widget.ask
          ? tr('decor.readyNow', {'name': name})
          : one
          ? name
          : tr('decorBulk.title', {'n': widget.slots.length}),
      titleSize: widget.ask && !widget.place ? 22 : 27,
      titleLines: widget.ask ? 2 : 1,
      body: [
        if (widget.ask)
          Padding(
            padding: const EdgeInsets.only(top: 3),
            child: IconText(
              widget.place
                  ? tr('decor.placeSub')
                  : tr('decor.readyGo', {'area': areaName(def)}),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 16, color: _soft),
            ),
          )
        else ...[
          if (widget.paid > 0)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Center(
                child: _Chip(
                  '[[coin]] ${tr('decorBulk.bonus', {'n': (GameConfig.decorIncomeBonus * 100 * widget.paid).round()})}',
                ),
              ),
            ),
          if (widget.back.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: IconText(
                tr('decorBulk.back', {
                  'names': widget.back.map(friendName).join(' · '),
                }),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14, color: _soft),
              ),
            ),
        ],
        const SizedBox(height: 12),
        _slots(),
        const SizedBox(height: 4),
      ],
      actions: widget.ask
          ? [
              _button(
                '${tr(widget.place ? 'decor.placeYes' : 'decor.readyYes')}  [[star]] ${fmt(cost.toDouble())}',
                () => _close(true),
              ),
              DialogPlainButton(
                label: tr(widget.place ? 'decor.placeNo' : 'decor.readyNo'),
                onTap: () => _close(false),
              ),
            ]
          : [_button(tr('common.ok'), _close)],
    );
  }

  Widget _button(String label, VoidCallback onTap) => SizedBox(
    height: 58,
    child: FilledButton(
      style: framedButton(FilledButton.styleFrom(), 'button_green'),
      onPressed: onTap,
      child: FitLine.oneLine(
        label,
        style: const TextStyle(fontSize: 20, color: Colors.white),
      ),
    ),
  );

  // ---------------------------------------------------------------- 무대

  List<Widget> _stage(double w, double h) {
    final n = _heroes.length;
    final size = min(
      h * 0.6,
      w *
          (n == 1
              ? 0.52
              : n == 2
              ? 0.36
              : 0.3),
    );
    final foot = h * 0.1;
    final glow = widget.ask ? 1.0 : _seg(_t, _landAt, 380);
    final rays = Art.frame('rays');
    final halo = min(h * 1.05, w * 0.95);
    return [
      // 장식 뒤의 햇살: 내려앉은 다음에 번진다
      if (rays.available && glow > 0)
        Positioned(
          left: w / 2 - halo / 2,
          bottom: foot + size * 0.45 - halo / 2,
          child: Opacity(
            opacity: 0.75 * glow,
            child: Transform.rotate(
              angle: _idle.value * pi / 6,
              child: Transform.scale(
                scale: 0.6 + 0.4 * Curves.easeOutCubic.transform(glow),
                child: ArtImage(rays, size: halo),
              ),
            ),
          ),
        ),
      for (final (i, id) in _cast.indexed) _friend(i, id, w, h),
      for (var i = 0; i < n; i++)
        ..._hero(i, w * (n == 1 ? 0.5 : 0.36 + 0.28 * i), foot, size),
    ];
  }

  List<Widget> _hero(int i, double x, double foot, double size) {
    final d = def.decor[_heroes[i]];
    final style = widget.ask ? 0 : game.styleOf(widget.area, _heroes[i]);
    final p = widget.ask
        ? _seg(_t, 120, 420)
        : _seg(_t, _dropAt + _dropGap * i, _dropLen);
    if (p <= 0) return const [];
    var up = 0.0, sx = 1.0, sy = 1.0;
    if (widget.ask) {
      // 아직 내 것이 아니라 살짝 떠 있다
      up = 0.03 + 0.025 * sin(_idle.value * 2 * pi);
    } else if (p < 0.52) {
      final q = Curves.easeInQuad.transform(p / 0.52);
      up = 1.1 * (1 - q);
      sx = 0.96;
      sy = 1.05;
    } else {
      final q = (p - 0.52) / 0.48;
      final k = sin(q * pi * 2) * (1 - q);
      sx = 1 + 0.14 * k;
      sy = 1 - 0.18 * k;
    }
    final puff = widget.ask
        ? 0.0
        : _seg(_t, _dropAt + _dropGap * i + _dropLen * 0.52, 420);
    return [
      Positioned(
        left: x - size * 0.4,
        width: size * 0.8,
        bottom: foot - size * 0.01,
        height: size * 0.15,
        child: DecoratedBox(
          decoration: ShapeDecoration(
            shape: const OvalBorder(),
            color: const Color(0xFF3A2A10)
                .withValues(alpha: 0.24 * (1 - up).clamp(0.0, 1.0)),
          ),
        ),
      ),
      if (puff > 0 && puff < 1)
        Positioned(
          left: x - size * (0.42 + 0.3 * puff),
          width: size * (0.84 + 0.6 * puff),
          bottom: foot - size * 0.03,
          height: size * (0.16 + 0.05 * puff),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              shape: const OvalBorder(),
              color: Colors.white.withValues(alpha: 0.7 * (1 - puff)),
            ),
          ),
        ),
      Positioned(
        left: x - size / 2,
        width: size,
        height: size,
        bottom: foot + up * size,
        child: Opacity(
          opacity: widget.ask ? p : min(1, p * 6),
          child: Transform.scale(
            alignment: Alignment.bottomCenter,
            scaleX: sx,
            scaleY: sy,
            child: ArtImage(Art.decor(d, style: style), size: size),
          ),
        ),
      ),
    ];
  }

  Widget _friend(int i, String id, double w, double h) {
    final f = Friends.byId(id), outfit = game.outfitOf(id);
    final many = _heroes.length > 1;
    final size = min(h * 0.42, w * (many ? 0.3 : 0.34));
    final x = w * (i == 0 ? 0.15 : 0.85);
    final foot = h * (many ? 0.24 : 0.16);
    // 장식이 내려앉으면 엇갈려 폴짝 두 번
    final j = widget.ask ? 0.0 : _seg(_t, _landAt + 60 + i * 110, 760);
    final hop = j > 0 && j < 1 ? sin(j * 2 * pi).abs() * (1 - j * 0.45) : 0.0;
    final breath = sin((_idle.value + i * 0.5) * 2 * pi) * 0.012;
    return Positioned(
      left: x - size / 2,
      width: size,
      height: size,
      bottom: foot,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: size * 0.17,
            right: size * 0.17,
            bottom: -size * 0.02,
            height: size * 0.13,
            child: const DecoratedBox(
              decoration: ShapeDecoration(
                shape: OvalBorder(),
                color: Color(0x2E3A2A10),
              ),
            ),
          ),
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, -hop * size * 0.16),
              child: Transform.scale(
                alignment: Alignment.bottomCenter,
                scaleX: 1 - breath,
                scaleY: 1 + breath,
                child: ArtImage(
                  (i == 0 ? Art.friendPose(f, 'wave', outfit: outfit) : null) ??
                      Art.friend(f, happy: true, outfit: outfit),
                  size: size,
                  flipX: i == 0,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- 여덟 칸

  /// 이 정원의 장식 여덟: 놓은 것은 제 색, 남은 것은 옅은 그림자. 새 장식 칸이 마지막에 찬다.
  Widget _slots() {
    final n = def.decor.length;
    final done = [
      for (var i = 0; i < n; i++)
        if (game.isPlaced(widget.area, i)) i,
    ].length;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 10, 10),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3D6),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFF0D9A0), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: FitLine.oneLine(
                  areaName(def),
                  style: const TextStyle(fontSize: 16, color: _ink),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '$done/${game.areaTotal(widget.area)}',
                style: const TextStyle(fontSize: 17, color: Color(0xFF3E8E4E)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedBuilder(
            animation: Listenable.merge([_c, _idle]),
            builder: (_, _) => Row(
              children: [
                for (var i = 0; i < n; i++) ...[
                  if (i > 0) const SizedBox(width: 4),
                  Expanded(child: _slot(i)),
                ],
                if (game.areaTotal(widget.area) > n) ...[
                  const SizedBox(width: 4),
                  Expanded(child: _slot(n)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(int i) {
    final fresh = widget.slots.contains(i);
    final land = i >= def.decor.length;
    final placed = !land && game.isPlaced(widget.area, i);
    final p = fresh && !widget.ask ? _seg(_t, _fillAt, _fillLen) : 1.0;
    final lit = placed && p > 0;
    // 묻는 창에서는 살 수 있는 칸이 숨 쉬듯 깜빡인다
    final blink = fresh && widget.ask
        ? 0.5 + 0.5 * sin(_idle.value * 4 * pi)
        : 0.0;
    final gold = fresh && (widget.ask || p > 0);
    final art = ArtImage(
      land
          ? Art.landmark(widget.area, 1)
          : Art.decor(
              def.decor[i],
              style: placed ? game.styleOf(widget.area, i) : 0,
            ),
      size: 30,
    );
    return AspectRatio(
      aspectRatio: 0.92,
      child: Transform.scale(
        scale: fresh && !widget.ask
            ? 1 + 0.22 * sin(Curves.easeOut.transform(p) * pi)
            : 1,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: lit
                ? Colors.white
                : gold
                ? Color.lerp(Colors.white, const Color(0xFFFFE38A), blink)
                : const Color(0xFFF3E4C0),
            borderRadius: BorderRadius.circular(9),
            border: Border.all(
              color: gold ? const Color(0xFFE9A92B) : const Color(0xFFE8D3A0),
              width: gold ? 2 : 1,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: FittedBox(
              child: lit || gold
                  ? art
                  : Opacity(
                      opacity: 0.32,
                      child: ColorFiltered(
                        colorFilter: const ColorFilter.mode(
                          Color(0xFF9A7B4A),
                          BlendMode.srcIn,
                        ),
                        child: art,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(12, 3, 14, 4),
    decoration: BoxDecoration(
      color: const Color(0xFFE6F3D3),
      borderRadius: BorderRadius.circular(14),
    ),
    child: FitLine.oneLine(
      text,
      style: const TextStyle(fontSize: 16, color: Color(0xFF3E7A35)),
    ),
  );
}

/// 어느 정원의 지금 모습 한 장 (놓은 장식 그대로). [focus] 자리를 가운데로 당겨 본다.
class GardenShot extends StatelessWidget {
  const GardenShot({
    super.key,
    required this.game,
    required this.area,
    required this.width,
    required this.height,
    this.focus,
    this.hide = const {},
    this.zoom = 1.25,
    this.landmark = false,
    this.full = false,
  });
  final GameState game;
  final int area;

  /// 아직 안 놓은 자리까지 모두 그린다 (다 꾸민 모습 미리 보기, D-465).
  final bool full;
  final double width, height, zoom;
  final int? focus;

  /// 세운 랜드마크도 함께 (완성한 정원을 보여 줄 때).
  final bool landmark;

  /// 그리지 않을 자리 (앞에 크게 세우는 장식).
  final Set<int> hide;

  @override
  Widget build(BuildContext context) {
    final def = Garden.areaAt(area);
    final cw = max(width, height * GardenScene.aspect) * zoom;
    final ch = cw / GardenScene.aspect, sz = cw * GardenScene.decorK;
    final at = focus == null ? null : def.decor[focus!];
    final left = (width / 2 - (at?.x ?? 0.5) * cw).clamp(width - cw, 0.0);
    final top = (height * 0.6 - (at?.y ?? 0.6) * ch).clamp(height - ch, 0.0);
    final bg = Art.areaBackground(def);
    final order = [
      for (var i = 0; i < def.decor.length; i++)
        if ((full || game.isPlaced(area, i)) && !hide.contains(i)) i,
    ]..sort((a, b) => def.decor[a].y.compareTo(def.decor[b].y));
    final lv = landmark ? game.landmarkLook(area) : 0;
    final lm = lv > 0 ? Art.landmark(area, lv) : null;
    final ls = sz * Landmarks.scale * def.landmarkScale;
    return RepaintBoundary(
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: left,
              top: top,
              width: cw,
              height: ch,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: bg.available
                        ? Image.asset(
                            bg.path,
                            fit: BoxFit.fill,
                            filterQuality: FilterQuality.medium,
                          )
                        : ColoredBox(color: Color(def.ground)),
                  ),
                  for (final i in order)
                    Positioned(
                      left: def.decor[i].x * cw - sz / 2,
                      top: def.decor[i].y * ch - sz / 2,
                      child: ArtImage(
                        Art.decor(def.decor[i], style: game.styleOf(area, i)),
                        size: sz,
                      ),
                    ),
                  if (lm != null && lm.available)
                    Positioned(
                      left: def.landmarkX * cw - ls / 2,
                      top: def.landmarkY * ch - ls,
                      child: ArtImage(lm, size: ls),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
