// 오래 쉬다 온 날의 환영 창 (D-360).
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
import '../services/story_voice.dart';
import 'garden/garden_scene.dart';
import 'widgets/one_liner.dart';
import 'widgets/fit_line.dart';
import 'widgets/frame_box.dart';
import 'widgets/prose_text.dart';
import 'widgets/rich_dialog.dart';

const _ink = Color(0xFF4A2F1B);

/// 며칠 만에 돌아온 날. 광고로 두 배를 받았으면 true, 그냥 받았으면 false.
/// [onOpen] 은 창이 떴을 때 그 창의 context (광고가 끝나면 부른 쪽이 닫는다).
Future<bool?> showWelcomeBack(
  BuildContext context, {
  required GameState game,
  required String friend,
  required double coins,
  required int energy,
  required int stars,
  required bool adFree,
  required Future<void> Function(BuildContext context) onAd,
  void Function(BuildContext context)? onOpen,
}) => popDialog<bool>(
  context: context,
  barrierDismissible: false,
  barrierColor: const Color(0xAA1E1A14),
  builder: (_) => Builder(
    builder: (ctx) {
      onOpen?.call(ctx);
      return WelcomeBack(
        game: game,
        friend: friend,
        coins: coins,
        energy: energy,
        stars: stars,
        adFree: adFree,
        onAd: onAd,
      );
    },
  ),
);

/// 내가 꾸민 정원에 친구들이 나와 있다. 가장 친한 친구가 한마디 하고, 앞에 놓아 둔 선물 상자를 톡 누르면
/// 뚜껑이 열리며 그동안 모은 것이 나온다. 한 번에 한 가지만 움직인다.
class WelcomeBack extends StatefulWidget {
  const WelcomeBack({
    super.key,
    required this.game,
    required this.friend,
    required this.coins,
    required this.energy,
    required this.stars,
    required this.adFree,
    required this.onAd,
  });
  final GameState game;

  /// 가장 친한 친구.
  final String friend;

  /// 쉬는 동안 모인 코인. 아이템이 하나도 없던 유저는 0 (그때는 친구 선물만 보인다).
  final double coins;
  final int energy, stars;
  final bool adFree;

  /// 두 배로 받기. 광고가 끝나면 부른 쪽이 이 창을 닫는다.
  final Future<void> Function(BuildContext context) onAd;

  @override
  State<WelcomeBack> createState() => _WelcomeBackState();
}

class _WelcomeBackState extends State<WelcomeBack>
    with TickerProviderStateMixin {
  /// 인사: 친구가 한 걸음 나와 말한다.
  late final _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );

  /// 상자가 열리고 선물이 나온다.
  late final _open = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  );

  /// 숨쉬기 · 상자 들썩 (3초에 한 번).
  late final _idle = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3000),
  );

  GameState get game => widget.game;
  late final AreaDef def = Garden.areaAt(game.currentArea);

  /// 뒤에 나와 있는 친구들: 아끼는 순서로 셋까지.
  late final List<String> _crowd =
      ([...game.friends]
            ..remove(widget.friend)
            ..sort((a, b) => game.friendBond(b).compareTo(game.friendBond(a))))
          .take(3)
          .toList();

  bool _spoke = false, _opened = false, _popped = false;
  final _hello = OneLiner.back.say();

  bool get _hasCoins => widget.coins >= 1;

  @override
  void initState() {
    super.initState();
    _in.addListener(() {
      if (_spoke || _in.value < 0.45) return;
      _spoke = true;
      StoryVoice.instance.say(
        widget.friend,
        const Duration(milliseconds: 1000),
      );
    });
    _open.addListener(() {
      if (_popped || _open.value < _pop) return;
      _popped = true;
      sfx(Sfx.unlock);
      haptic(Haptic.double);
    });
    sfx(Sfx.open);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    for (final a in [
      Art.icon('renew_gift_open'),
      Art.frame('button_purple'),
      Art.frame('button_white'),
    ]) {
      if (a.available) precacheImage(AssetImage(a.path), context);
    }
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _in.value = 1;
    } else if (_in.value == 0) {
      _in.forward();
      _idle.repeat();
    }
  }

  @override
  void dispose() {
    StoryVoice.instance.stop();
    _in.dispose();
    _open.dispose();
    _idle.dispose();
    super.dispose();
  }

  void _unwrap() {
    if (_opened) return;
    sfx(Sfx.tap);
    haptic(Haptic.tap);
    _in.value = 1;
    setState(() => _opened = true);
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _open.value = 1;
    } else {
      _open.forward();
    }
  }

  /// 뚜껑이 열리는 때 (0~1).
  static const double _pop = 0.2;

  double _t(
    AnimationController c,
    double a,
    double b, [
    Curve curve = Curves.easeOutCubic,
  ]) => curve.transform(((c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final small = MediaQuery.sizeOf(context).height < 700;
    return RichDialog(
      closable: false,
      bandRatio: small ? 1.35 : 1.06,
      fadeFrom: 0.8,
      band: LayoutBuilder(builder: (_, c) => _garden(c.maxWidth, c.maxHeight)),
      front: LayoutBuilder(
        builder: (_, c) => AnimatedBuilder(
          animation: Listenable.merge([_in, _open, _idle]),
          builder: (_, _) => Stack(
            clipBehavior: Clip.none,
            children: _people(c.maxWidth, c.maxHeight),
          ),
        ),
      ),
      title: tr('back.title'),
      titleSize: 25,
      body: [
        // 상자를 열면 한 줄이 받은 것 두 칸으로 바뀐다
        AnimatedSize(
          duration: const Duration(milliseconds: 280),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: _opened
              ? Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 2),
                  child: AnimatedBuilder(
                    animation: _open,
                    builder: (_, _) => _gifts(),
                  ),
                )
              : Padding(
                  padding: const EdgeInsets.only(top: 3, bottom: 4),
                  child: ProseText(
                    _hello,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF8A6A3A),
                    ),
                  ),
                ),
        ),
      ],
      actions: [
        if (!_opened)
          _green(tr('back.open'), _unwrap)
        else
          AnimatedBuilder(
            animation: _open,
            builder: (_, child) =>
                Opacity(opacity: _t(_open, 0.55, 0.8), child: child),
            child: _buttons(),
          ),
      ],
    );
  }

  /// 왼쪽은 그대로 받기, 오른쪽은 코인 두 배 (정원 완성의 두 버튼과 같은 자리).
  Widget _green(String label, VoidCallback onTap) => SizedBox(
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

  Widget _buttons() {
    void take() => Navigator.pop(context, false);
    // 두 배로 받을 코인이 없으면 받기 하나만, 주 버튼 색으로
    if (!_hasCoins) return _green(tr('offline.take'), take);
    return Row(
      children: [
        Expanded(
          flex: 4,
          child: DialogPlainButton(label: tr('offline.take'), onTap: take),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 6,
          child: DialogAdButton(
            label: tr('reward.times', {'n': 2}),
            sub: '[[coin]]${fmt(widget.coins * 2)}',
            adFree: widget.adFree,
            onTap: () => widget.onAd(context),
          ),
        ),
      ],
    );
  }

  /// 지금 정원의 모습 (놓은 장식 그대로).
  Widget _garden(double w, double h) {
    final cw = max(w, h * GardenScene.aspect), ch = cw / GardenScene.aspect;
    final sz = cw * GardenScene.decorK;
    final bg = Art.areaBackground(def);
    final order = [for (var i = 0; i < def.decor.length; i++) i]
      ..sort((a, b) => def.decor[a].y.compareTo(def.decor[b].y));
    return RepaintBoundary(
      child: ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: (w - cw) / 2,
              top: (h - ch) * 0.8,
              width: cw,
              height: ch,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: bg.available
                        ? Image.asset(bg.path, fit: BoxFit.fill)
                        : ColoredBox(color: Color(def.ground)),
                  ),
                  // 앞줄 장식은 빼 둔다 (친구와 선물 상자가 서는 자리)
                  for (final i in order)
                    if (game.isPlaced(game.currentArea, i) &&
                        def.decor[i].y * ch + (h - ch) * 0.8 < h * 0.7)
                      Positioned(
                        left: def.decor[i].x * cw - sz / 2,
                        top: def.decor[i].y * ch - sz / 2,
                        child: ArtImage(
                          Art.decor(
                            def.decor[i],
                            style: game.styleOf(game.currentArea, i),
                          ),
                          size: sz,
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 뒤의 친구들 → 가장 친한 친구 → 선물 상자 → 말풍선 → 상자에서 나온 것.
  List<Widget> _people(double w, double h) {
    final lead = min(w * 0.42, h * 0.46);
    final back = lead * 0.62;
    // (가로, 발 높이) 는 그림에 대한 비율. 가운데 친구는 긴 말풍선에 가리지 않게 상자 뒤에서 내다본다
    const spots = [(0.125, 0.23), (0.68, 0.2), (0.89, 0.25)];
    final leadX = w * 0.37, foot = h * 0.03;
    final step = _t(_in, 0.12, 0.45);
    final beat = _idle.value;
    // 상자를 열면 다 같이 한 번 폴짝
    final cheer = _open.value > _pop && _open.value < 0.6
        ? sin((_open.value - _pop) / (0.6 - _pop) * pi)
        : 0.0;
    return [
      for (final (i, id) in _crowd.indexed)
        _friend(
          id,
          w * spots[i].$1,
          h * spots[i].$2 + cheer * 9,
          back,
          h * spots[i].$2,
          flip: i == 0,
        ),
      _friend(
        widget.friend,
        leadX,
        foot + (1 - step) * h * 0.09 + cheer * 12,
        lead * (0.86 + 0.14 * step),
        foot + (1 - step) * h * 0.09,
        wave: true,
      ),
      _box(w, h, beat),
      _bubble(w, h, leadX, foot + lead * 0.93),
      ..._flying(w, h),
    ];
  }

  Widget _friend(
    String id,
    double x,
    double foot,
    double size,
    double ground, {
    bool wave = false,
    bool flip = false,
  }) {
    final f = Friends.byId(id), outfit = game.outfitOf(id);
    final pose = wave ? Art.friendPose(f, 'wave', outfit: outfit) : null;
    return Positioned(
      left: x - size / 2,
      bottom: ground,
      width: size,
      height: size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: size * 0.19,
            right: size * 0.19,
            bottom: 0,
            height: size * 0.12,
            child: const DecoratedBox(
              decoration: ShapeDecoration(
                shape: OvalBorder(),
                color: Color(0x2E3A2A10),
              ),
            ),
          ),
          Positioned.fill(
            child: Transform.translate(
              offset: Offset(0, ground - foot),
              child: ArtImage(
                pose ?? Art.friend(f, happy: true, outfit: outfit),
                size: size,
                flipX: flip,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static const double _boxX = 0.74;

  Widget _box(double w, double h, double beat) {
    final size = min(w * 0.31, h * 0.33);
    final show = _t(_in, 0.5, 0.85);
    // 열기 전에는 3초에 한 번 들썩, 누르면 납작해졌다가 퐁
    final nudge = !_opened && beat > 0.86
        ? sin((beat - 0.86) / 0.14 * pi * 3) * 0.05
        : 0.0;
    final press = _open.value < _pop
        ? _t(_open, 0, _pop, Curves.easeOut)
        : 1 - _t(_open, _pop, _pop + 0.3, Curves.elasticOut);
    final open = _open.value >= _pop;
    return Positioned(
      left: w * _boxX - size / 2,
      bottom: h * 0.015,
      width: size,
      height: size,
      child: Opacity(
        opacity: show,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _unwrap,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: size * 0.14,
                right: size * 0.14,
                bottom: size * 0.05,
                height: size * 0.13,
                child: const DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: OvalBorder(),
                    color: Color(0x2E3A2A10),
                  ),
                ),
              ),
              Transform(
                alignment: const Alignment(0, 0.8),
                transform: Matrix4.identity()
                  ..rotateZ(nudge)
                  ..scaleByDouble(1 + 0.1 * press, 1 - 0.16 * press, 1, 1),
                child: ArtImage(
                  Art.icon(open ? 'renew_gift_open' : 'renew_gift_closed'),
                  size: size,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bubble(double w, double h, double x, double bottom) {
    final t = _t(_in, 0.4, 0.62);
    if (t <= 0) return const SizedBox.shrink();
    final line = tr('back.${widget.friend}');
    // 짧은 말은 말풍선도 짧게
    final text = TextPainter(
      text: TextSpan(
        text: line,
        style: DefaultTextStyle.of(context).style
            .merge(const TextStyle(fontSize: 16.5)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final bw = min(w * 0.86, text.width + 38);
    text.dispose();
    // 오른쪽 친구들을 가리지 않게 왼쪽으로 조금 비킨다
    final left = (x - bw * 0.56).clamp(w * 0.03, w * 0.97 - bw);
    return Positioned(
      left: left,
      width: bw,
      bottom: bottom - 4,
      child: Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, 6 * (1 - t)),
          child: GardenBubble(text: line, tailX: x - left, size: 16),
        ),
      ),
    );
  }

  /// 상자에서 떠오르는 에너지 · 별.
  List<Widget> _flying(double w, double h) {
    final t = _t(_open, _pop, 0.72, Curves.easeOut);
    if (t <= 0 || t >= 1) return const [];
    final size = w * 0.13;
    return [
      for (final (i, icon) in ['energy', 'star'].indexed)
        Positioned(
          left: w * _boxX - size / 2 + (i == 0 ? -1 : 1) * w * 0.085 * t,
          bottom: h * (0.2 + 0.3 * t),
          child: Opacity(
            opacity: t < 0.7 ? 1 : (1 - t) / 0.3,
            child: Transform.scale(
              scale: 0.5 + 0.5 * min(1, t * 2),
              child: ArtImage(Art.icon(icon), size: size),
            ),
          ),
        ),
    ];
  }

  /// 받은 것: 쉬는 동안 모인 코인 · 친구의 선물.
  Widget _gifts() {
    final t = _t(_open, 0.35, 0.6);
    final n = _t(_open, 0.4, 0.95);
    return Opacity(
      opacity: t,
      child: Row(
        children: [
          if (_hasCoins) ...[
            Expanded(
              flex: 5,
              child: _slip(
                tr('back.tileCoin'),
                '[[coin]]${fmt(widget.coins * n)}',
              ),
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            flex: 7,
            child: _slip(
              tr('back.giftOf', {'name': friendName(widget.friend)}),
              '[[energy]]+${(widget.energy * n).round()}  '
              '[[star]]+${fmtInt((widget.stars * n).round())}',
            ),
          ),
        ],
      ),
    );
  }

  /// 앞의 창들과 같은 흰 칸 (작은 이름 + 큰 숫자).
  static Widget _slip(String label, String value) => Container(
    height: 68,
    padding: const EdgeInsets.symmetric(horizontal: 8),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: const Color(0xFFF0D9A0), width: 2),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        FitLine.oneLine(
          label,
          style: const TextStyle(fontSize: 14, color: Color(0xFF8A6A3A)),
        ),
        const SizedBox(height: 3),
        FitLine.oneLine(
          value,
          style: const TextStyle(fontSize: 20, height: 1.1, color: _ink),
        ),
      ],
    ),
  );
}
