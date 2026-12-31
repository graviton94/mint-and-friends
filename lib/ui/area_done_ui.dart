import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'widgets/pop_dialog.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/event_garden.dart';
import '../game/format.dart';
import '../game/game_state.dart';
import '../i18n/l10n.dart';
import '../i18n/names.dart';
import '../services/audio_service.dart';
import 'area_reveal_ui.dart';
import 'garden/garden_scene.dart';
import 'meta_ui.dart' show rewardText;
import 'reveal_ui.dart';
import 'theme.dart';
import 'widgets/confetti.dart';
import 'widgets/deal_ui.dart' show FillBar;
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/icon_text.dart';
import 'widgets/rich_dialog.dart';

const _outline = Color(0xFF6B4527);
const _ink = Color(0xFF4A2F1B);

/// 정원 완성 축하 (D-344 → D-356): 다 꾸민 정원을 찰칵 찍어 일기장에 붙이는 사진 한 장.
/// 빈 정원에 장식이 놓은 순서대로 다시 피어나고 → 친구들이 달려오고 → 찰칵 → 리본 · 고개 내민 친구 · 도장 쿵.
/// 한 번에 하나씩 (D-393): 꽃가루가 가라앉은 뒤에 버튼이 나오고, 찍힌 사진은 멈춰 있다 (살아 있는 정원을 계속 그리면 버벅였다).
/// 좋아를 누르면 사진 속으로 들어가며 마무리 이야기로 이어진다.
/// true 를 돌려주면 자랑하기를 눌렀다.
Future<bool> showAreaDone(
  BuildContext context,
  GameState game,
  int area, {
  bool next = true,
}) async {
  return await openSolidStage<bool>(
        context,
        AreaDoneStage(game: game, area: area, next: next),
      ) ??
      false;
}

/// 마무리 이야기 다음 (D-358): 찾은 선물과 다음 정원 가는 길을 한 창에. 길을 놓으면 true.
/// 별이 모자라면 얼마나 모았는지 보여 주고 닫힌다 (그 정원에 머문다, D-223).
Future<bool> showNextGarden(
  BuildContext context,
  GameState game,
  Reward gift,
) async {
  final next = Garden.areaAt(game.nextArea ?? game.currentArea);
  final can = game.canBuildPath, need = game.pathStars;
  sfx(Sfx.open);
  return await popDialog<bool>(
        context: context,
        barrierColor: const Color(0xAA1E1A14),
        builder: (ctx) => RichDialog(
          // 안개 너머로 비치는 다음 정원 (또렷한 모습은 길을 놓은 뒤에)
          band: LayoutBuilder(
            builder: (_, c) => Stack(
              fit: StackFit.expand,
              children: [
                GardenView(next),
                Center(
                  child: ArtImage(Art.areaIcon(next), size: c.maxHeight * 0.66),
                ),
              ],
            ),
          ),
          title: tr('path.name', {'name': areaName(next)}),
          subtitle: can
              ? tr('path.note')
              : tr('path.need', {'n': fmt((need - game.stars).toDouble())}),
          body: [
            const SizedBox(height: 10),
            if (!can) ...[
              FillBar(
                value: need <= 0 ? 1 : game.stars / need,
                note: '',
                label:
                    '[[star]] ${fmt(game.stars.toDouble())} / ${fmt(need.toDouble())}',
              ),
              const SizedBox(height: 10),
            ],
            if (!gift.isEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 9,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFF0D9A0), width: 2),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: FitLine(
                        tr('diary.reward'),
                        style: const TextStyle(fontSize: 16, color: _ink),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconText(
                      rewardText(gift),
                      maxLines: 1,
                      style: const TextStyle(
                        fontSize: 19,
                        color: Color(0xFF3E8E4E),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          cta: can ? tr('path.ok') : tr('areaDone.ok'),
          ctaSub: can ? '[[star]] ${fmt(need.toDouble())}' : null,
          onCta: () => Navigator.pop(ctx, can),
          later: can ? tr('notifyAsk.later') : null,
        ),
      ) ??
      false;
}

class AreaDoneStage extends StatefulWidget {
  const AreaDoneStage({
    super.key,
    required this.game,
    required this.area,
    this.next = true,
  });
  final GameState game;
  final int area;

  /// 다음 정원 줄. 마무리 이야기가 이어지면 이야기 뒤로 미룬다 (D-358: 엔딩보다 먼저 나왔다).
  final bool next;
  @override
  State<AreaDoneStage> createState() => _AreaDoneStageState();
}

class _AreaDoneStageState extends State<AreaDoneStage>
    with TickerProviderStateMixin {
  static const _ms = 3300.0;
  late final _in = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: _ms.round()),
  );

  /// 되감기: 장식 하나에 0.26초, 마지막 뒤에 친구들이 달려올 틈.
  /// 랜드마크는 한 박자 쉬고 맨 마지막에 크게 (D-394).
  static const _step = 260, _gather = 900, _pause = 420;
  late final _decors = game.isPlaced(widget.area, 0) ? def.decor.length : 0;
  late final _landmark =
      _decors > 0 &&
      !EventGardens.isView(widget.area) &&
      game.landmarkLevel(widget.area) > 0;
  late final _count = _decors + (_landmark ? 1 : 0);
  late final _grow = AnimationController(
    vsync: this,
    duration: Duration(
      milliseconds: 420 + _step * _count + (_landmark ? _pause : 0) + _gather,
    ),
  );
  final _bloom = ValueNotifier<int>(0);

  /// 사진 속으로 들어가는 나가기.
  late final _out = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2600),
  )..repeat();
  bool _stamped = false;

  GameState get game => widget.game;
  late final AreaDef def = Garden.areaAt(widget.area);

  /// 고개를 내미는 셋: 아끼는 친구부터.
  late final List<FriendDef> _peek = [
    for (final id
        in ([
              ...game.friends,
            ]..sort((a, b) => game.friendBond(b).compareTo(game.friendBond(a))))
            .take(3))
      Friends.byId(id),
  ];

  @override
  void initState() {
    super.initState();
    _grow
      ..addListener(_onGrow)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) _snap();
      })
      ..forward();
    _in.addListener(() {
      if (_stamped || _in.value * _ms < 1130) return;
      _stamped = true;
      sfx(Sfx.place);
      haptic(Haptic.big);
    });
  }

  static const _tones = [
    Sfx.merge2,
    Sfx.merge2,
    Sfx.merge3,
    Sfx.merge3,
    Sfx.merge4,
    Sfx.merge4,
    Sfx.merge5,
    Sfx.merge6,
  ];
  void _onGrow() {
    final ms = _grow.value * _grow.duration!.inMilliseconds;
    var n = ((ms - 420) / _step).ceil().clamp(0, _decors);
    if (_landmark && ms >= 420 + _step * _decors + _pause) n = _count;
    if (n == _bloom.value) return;
    _bloom.value = n;
    if (_grow.value >= 1) return; // 건너뛰면 소리 없이 한꺼번에
    final last = _landmark && n == _count;
    sfx(last ? Sfx.place : _tones[(n - 1) % _tones.length]);
    haptic(last ? Haptic.big : Haptic.tap);
  }

  /// 찰칵.
  void _snap() {
    if (_in.value > 0) return;
    sfx(Sfx.area);
    haptic(Haptic.big);
    _in.forward();
  }

  Future<void> _leave(bool share) async {
    if (_out.value > 0) return;
    if (!share) await _out.forward();
    if (mounted) Navigator.pop(context, share);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // 버튼 · 리본 그림을 미리 읽어 둔다 (나오는 순간 글자만 보이지 않게)
    GameRibbon.warm(context, gold: true);
    for (final f in ['button_green', 'button_white']) {
      precacheImage(AssetImage(Art.frame(f).path), context);
    }
  }

  @override
  void dispose() {
    for (final c in [_in, _grow, _out]) {
      c.dispose();
    }
    _bloom.dispose();
    _idle.dispose();
    super.dispose();
  }

  /// 나갈 때 사진 말고 나머지는 먼저 사라진다.
  double get _rest => (1 - _out.value * 2.5).clamp(0.0, 1.0);

  double _at(double a, double b, [Curve c = Curves.easeOutCubic]) =>
      c.transform(((_in.value * _ms - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final w = box.maxWidth, h = box.maxHeight;
      final small = h < 720;
      final photoW = min(w - 40, min(340.0, h * (small ? 0.43 : 0.44)));
      final scene = GardenScene(
        game: game,
        area: widget.area,
        radius: 6,
        showEmptySlots: false,
        party: true,
        bloom: _bloom,
        onSlotTap: (_) {},
        onVisitorTap: () {},
      );
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          // 되감기 중에 누르면 바로 찰칵, 찰칵 뒤에 누르면 끝까지
          if (_grow.isAnimating) {
            _grow.value = 1;
          } else if (_in.isAnimating) {
            _in.value = 1;
          }
        },
        child: AnimatedBuilder(
          animation: Listenable.merge([_grow, _in, _idle, _out]),
          child: RepaintBoundary(child: scene),
          builder: (context, child) => Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Positioned(
                left: w / 2 - w * 0.95,
                top: h * 0.36 - w * 0.95,
                child: Opacity(
                  opacity: _at(300, 900),
                  child: StageRays(
                    color: const Color(0xFFFFE39A),
                    size: w * 1.9,
                  ),
                ),
              ),
              SafeArea(
                child: Center(
                  child: SingleChildScrollView(
                    physics: const ClampingScrollPhysics(),
                    clipBehavior: Clip.none,
                    child: SizedBox(
                      width: w,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _ribbon(),
                          SizedBox(height: small ? 2 : 6),
                          _photo(
                            photoW,
                            // 찰칵 뒤에는 멈춘 사진 한 장
                            TickerMode(
                              enabled: _in.value * _ms < 60,
                              child: child!,
                            ),
                          ),
                          SizedBox(height: small ? 12 : 18),
                          if (widget.next) ...[
                            _next(photoW),
                            SizedBox(height: small ? 12 : 18),
                          ],
                          _buttons(context, photoW),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              // 찰칵: 화면이 한 번 하얗게 번쩍인다
              if (_in.value > 0 && _in.value * _ms < 520)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: Colors.white.withValues(
                        alpha: 0.85 * (1 - _at(60, 520, Curves.easeIn)),
                      ),
                    ),
                  ),
                ),
              if (_in.value * _ms > 950)
                Positioned(
                  left: 0,
                  right: 0,
                  top: h * 0.3,
                  child: Center(
                    child: ConfettiBurst(
                      width: min(w, 420),
                      seed: 23,
                      count: 44,
                      brisk: true,
                    ),
                  ),
                ),
              // 사진 속으로: 끝에 이야기 장면과 같은 어두운 바탕으로 닫힌다
              if (_out.value > 0)
                Positioned.fill(
                  child: IgnorePointer(
                    child: ColoredBox(
                      color: const Color(
                        0xFF1E1A14,
                      ).withValues(alpha: Curves.easeIn.transform(_out.value)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _ribbon() {
    final t = _at(620, 980, Curves.easeOutBack);
    return Opacity(
      opacity: t.clamp(0.0, 1.0) * _rest,
      child: Transform.translate(
        offset: Offset(0, -26 * (1 - t)),
        child: GameRibbon(
          gold: true,
          child: IconText(
            tr('areaDone.title', {'name': areaName(def)}),
            textAlign: TextAlign.center,
          ),
        ),
      ),
    );
  }

  /// 일기장 사진: 뒤에서 친구 셋이 고개를 내밀고, 아래에 이름 · 효과, 오른쪽 아래에 도장.
  Widget _photo(double pw, Widget scene) {
    final drop = _at(60, 520, Curves.easeOutBack);
    final zoom = Curves.easeInCubic.transform(_out.value);
    final peek = pw * 0.30, up = peek * 0.70;
    final sway = sin(_idle.value * 2 * pi) * 0.004;
    return SizedBox(
      width: pw + 24,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (final (i, f) in _peek.indexed) _friend(f, i, pw, peek, up),
          Padding(
            padding: EdgeInsets.fromLTRB(12, up, 12, 0),
            child: Transform.rotate(
              // 찍기 전에는 반듯하고 조금 크게, 찰칵 하면 비스듬히 내려앉는다
              angle: (-0.022 + sway) * drop * (1 - zoom),
              child: Transform.scale(
                scale: 1.07 - 0.07 * drop + 0.75 * zoom,
                child: Opacity(
                  opacity: Curves.easeOut.transform(
                    (_grow.value * 8).clamp(0.0, 1.0),
                  ),
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      _paper(pw, scene),
                      Positioned(
                        left: -13,
                        top: 4,
                        child: Opacity(
                          opacity: _at(120, 260),
                          child: _tape(-0.72),
                        ),
                      ),
                      Positioned(
                        right: -13,
                        top: 4,
                        child: Opacity(
                          opacity: _at(120, 260),
                          child: _tape(0.72),
                        ),
                      ),
                      Positioned(right: 8, bottom: 6, child: _stamp(pw)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _friend(FriendDef f, int i, double pw, double size, double up) {
    final n = _peek.length;
    final t = _at(480 + i * 120, 860 + i * 120, Curves.easeOutBack);
    // 하나씩 번갈아 까딱
    final p = (_idle.value * n - i) % n;
    final hop = _in.isCompleted && p < 1 ? sin(p * pi) * 7 : 0.0;
    final x = n == 1 ? 0.5 : 0.2 + 0.6 * i / (n - 1);
    return Positioned(
      left: 12 + pw * x - size / 2,
      top: (i == 1 ? -4 : 4) + size * 1.05 * (1 - t) - hop,
      child: Opacity(
        opacity: t <= 0 ? 0 : _rest,
        child: Transform.rotate(
          angle: (i - (n - 1) / 2) * 0.09,
          child: ArtImage(
            Art.friend(f, happy: true, outfit: game.outfitOf(f.id)),
            size: size,
            flipX: i == 0 && n > 1,
          ),
        ),
      ),
    );
  }

  Widget _paper(double pw, Widget scene) {
    final event = EventGardens.isView(widget.area);
    final bonus = event
        ? EventGardens.charm * EventGardens.steps.length * 100
        : GameConfig.decorIncomeBonus * Garden.slotsPerArea * 100;
    return Container(
      width: pw,
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 0),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFCF3),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _outline, width: 2.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x73000000),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 1.36,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: const Color(0xFFD9C39A), width: 1.5),
              ),
              child: IgnorePointer(child: scene),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(6, 8, pw * 0.29, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FitLine.oneLine(
                  areaName(def),
                  style: const TextStyle(
                    fontSize: 19,
                    height: 1.15,
                    color: _ink,
                  ),
                ),
                const SizedBox(height: 2),
                FitLine.oneLine(
                  tr('decorBulk.bonus', {'n': _num(bonus)}),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 1.2,
                    color: Color(0xFF5E8A2E),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _num(double v) =>
      v == v.roundToDouble() ? '${v.round()}' : v.toStringAsFixed(1);

  /// 종이테이프 한 조각.
  Widget _tape(double angle) => Transform.rotate(
    angle: angle,
    child: CustomPaint(size: const Size(58, 20), painter: _TapePainter()),
  );

  /// 완성 도장: 위에서 쿵 내려찍힌다.
  Widget _stamp(double pw) {
    final t = _at(960, 1130, Curves.easeIn);
    final settle = _at(1130, 1420);
    if (t <= 0) return const SizedBox.shrink();
    final size = pw * 0.27;
    return Opacity(
      opacity: t.clamp(0.0, 1.0),
      child: Transform.rotate(
        angle: -0.21,
        child: Transform.scale(
          scale: (2.5 - 1.5 * t) + sin(settle * pi) * 0.06,
          child: CustomPaint(
            painter: _StampPainter(),
            child: SizedBox.square(
              dimension: size,
              child: Center(
                child: SizedBox(
                  width: size * 0.66,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      tr('showcase.done'),
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: size * 0.32,
                        height: 1.1,
                        color: _StampPainter.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 다음에 갈 정원: 이벤트 정원 뒤에는 꾸미던 본 정원, 본 정원 뒤에는 다음 정원.
  Widget _next(double pw) {
    final event = EventGardens.isView(widget.area);
    final next = game.areaFull && (event || widget.area == game.currentArea)
        // 열린 마지막 정원이면 다음 줄이 없다 (D-430)
        ? (game.atRoadEnd ? null : Garden.areaAt(game.nextArea!))
        : event
        ? Garden.areaAt(game.currentArea)
        : null;
    if (next == null) return const SizedBox.shrink();
    final t = _at(2400, 2800) * _rest;
    final path = game.areaFull;
    final need = path ? game.pathStars : game.areaTotal(game.currentArea);
    final have = path
        ? min(game.stars, need)
        : game.areaBuilt(game.currentArea);
    return Opacity(
      opacity: t,
      child: Transform.translate(
        offset: Offset(0, 24 * (1 - t)),
        child: Container(
          width: pw,
          padding: const EdgeInsets.fromLTRB(10, 9, 14, 10),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF9EA),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _outline, width: 2.5),
          ),
          child: Row(
            children: [
              Container(
                width: 62,
                height: 50,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(color: const Color(0xFFD9C39A), width: 2),
                  image: DecorationImage(
                    image: AssetImage(Art.areaBackground(next).path),
                    fit: BoxFit.cover,
                    alignment: const Alignment(0, 0.3),
                  ),
                ),
                alignment: Alignment.bottomRight,
                child: ArtImage(Art.areaIcon(next), size: 30),
              ),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FitLine.oneLine(
                      tr('areaDone.next', {'name': areaName(next)}),
                      style: const TextStyle(fontSize: 16, color: _ink),
                    ),
                    const SizedBox(height: 5),
                    Row(
                      children: [
                        Expanded(child: _bar(need <= 0 ? 0 : have / need)),
                        const SizedBox(width: 9),
                        IconText(
                          path
                              ? '[[star]] ${fmt(need.toDouble())}'
                              : '$have/$need',
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF7A5C3E),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(double v) => Container(
    height: 13,
    padding: const EdgeInsets.all(2),
    decoration: BoxDecoration(
      color: const Color(0xFFEADBBD),
      borderRadius: BorderRadius.circular(7),
    ),
    alignment: Alignment.centerLeft,
    child: FractionallySizedBox(
      widthFactor: v.clamp(0.0, 1.0),
      heightFactor: 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFF7DBB45),
          borderRadius: BorderRadius.circular(5),
        ),
      ),
    ),
  );

  /// 꽃가루가 가라앉은 뒤에 (D-393): 큰 버튼은 '좋아' 하나, 자랑하기는 그 옆의 작은 그림 버튼.
  Widget _buttons(BuildContext context, double pw) {
    final t = _at(2700, 3100);
    Widget button({
      required String frame,
      required Color color,
      required VoidCallback onPressed,
      required Widget child,
      double pad = 12,
    }) => FilledButton(
      style: framedButton(
        FilledButton.styleFrom(
          minimumSize: const Size(0, 58),
          padding: EdgeInsets.symmetric(horizontal: pad),
          backgroundColor: color,
          foregroundColor: frame == 'button_white' ? _ink : Colors.white,
        ),
        frame,
      ),
      onPressed: onPressed,
      child: child,
    );
    return IgnorePointer(
      ignoring: t < 0.6 || _out.value > 0,
      child: Opacity(
        opacity: t * _rest,
        child: SizedBox(
          width: pw,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Row(
                children: [
                  Semantics(
                    label: tr('share.button'),
                    child: SizedBox(
                      width: 78,
                      child: button(
                        frame: 'button_white',
                        color: Colors.white,
                        pad: 0,
                        onPressed: () => _leave(true),
                        child: ArtImage(Art.icon('share'), size: 36),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: button(
                      frame: 'button_green',
                      color: Palette.primary,
                      onPressed: () => _leave(false),
                      child: FitLine.oneLine(
                        tr('areaDone.ok'),
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20),
                      ),
                    ),
                  ),
                ],
              ),
              // 하루 첫 자랑의 선물: 버튼 어깨에
              if (game.shareRewardReady)
                Positioned(
                  left: -8,
                  top: -20,
                  child: IgnorePointer(
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(5, 2, 8, 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF3C4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: const Color(0xFFF2B33D),
                          width: 1.8,
                        ),
                      ),
                      child: IconText(
                        '[[energy]]+${Invite.shareEnergy}',
                        style: const TextStyle(fontSize: 13, color: _ink),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 노란 종이테이프: 양 끝이 톱니로 뜯겼고 뒤가 살짝 비친다.
class _TapePainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const teeth = 4;
    final p = Path()..moveTo(0, 0);
    p.lineTo(s.width, 0);
    for (var i = 0; i < teeth; i++) {
      p
        ..lineTo(s.width - 3, s.height * (i + 0.5) / teeth)
        ..lineTo(s.width, s.height * (i + 1) / teeth);
    }
    p.lineTo(0, s.height);
    for (var i = teeth - 1; i >= 0; i--) {
      p
        ..lineTo(3, s.height * (i + 0.5) / teeth)
        ..lineTo(0, s.height * i / teeth);
    }
    p.close();
    c.drawPath(p, Paint()..color = const Color(0xE6FFD978));
    c.save();
    c.clipPath(p);
    final line = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 4;
    for (var x = 4.0; x < s.width + s.height; x += 11) {
      c.drawLine(Offset(x, 0), Offset(x - s.height, s.height), line);
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_TapePainter old) => false;
}

/// 잉크 도장: 겹 동그라미, 위아래 작은 별.
class _StampPainter extends CustomPainter {
  static const ink = Color(0xFFD5432F);
  @override
  void paint(Canvas c, Size s) {
    final o = s.center(Offset.zero), r = s.width / 2;
    c.drawCircle(o, r * 0.98, Paint()..color = const Color(0xF2FFFCF3));
    final pen = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke;
    c.drawCircle(o, r * 0.93, pen..strokeWidth = r * 0.085);
    c.drawCircle(o, r * 0.78, pen..strokeWidth = r * 0.03);
    for (final sign in [-1, 1]) {
      for (final dx in [-0.3, 0.0, 0.3]) {
        _star(
          c,
          o + Offset(r * dx, sign * r * (dx == 0 ? 0.56 : 0.47)),
          r * (dx == 0 ? 0.13 : 0.09),
        );
      }
    }
  }

  void _star(Canvas c, Offset o, double r) {
    final p = Path();
    for (var i = 0; i < 10; i++) {
      final a = -pi / 2 + i * pi / 5, k = i.isEven ? r : r * 0.45;
      final q = o + Offset(cos(a) * k, sin(a) * k);
      i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
    }
    c.drawPath(p..close(), Paint()..color = ink);
  }

  @override
  bool shouldRepaint(_StampPainter old) => false;
}
