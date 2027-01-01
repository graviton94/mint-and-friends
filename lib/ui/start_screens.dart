import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../art/art.dart';
import '../game/config.dart';
import '../game/season_key.dart';
import '../i18n/l10n.dart';
import '../services/audio_service.dart';
import 'theme.dart';
import 'widgets/frame_box.dart';
import 'widgets/prose_text.dart';

/// 켜기 → ① 스플래시(실제 로딩) → ② 타이틀(눌러서 시작) → ③ 짧은 전환 → 게임.
/// [boot] 는 무거운 준비(로그인 확인 · 저장 · 원격 설정 · 소리)를 하며 진행도를 알리고, 다 되면 게임 화면을 돌려준다.
class StartApp extends StatefulWidget {
  const StartApp({super.key, required this.boot, this.version = ''});
  final Future<Widget> Function(void Function(double progress) report) boot;
  final String version;

  @override
  State<StartApp> createState() => _StartAppState();
}

enum _Stage { splash, title, enter, game }

class _StartAppState extends State<StartApp> {
  _Stage _stage = _Stage.splash;
  double _progress = 0;
  Widget? _game;
  int _tip = 0;

  @override
  void initState() {
    super.initState();
    // 다섯 번에 한 번쯤은 정원 날씨 소문 (D-274 이스터에그)
    final r = Random();
    _tip = r.nextDouble() < 0.2
        ? _tipCount + r.nextInt(_rumorCount)
        : r.nextInt(_tipCount);
    _run();
  }

  Future<void> _run() async {
    final started = DateTime.now();
    final game = await widget.boot((p) {
      if (mounted) setState(() => _progress = p.clamp(0.0, 1.0));
    });
    // 너무 빨리 끝나도 로고는 잠깐 보이게 (깜빡 지나가지 않게)
    final shown = DateTime.now().difference(started);
    const minSplash = Duration(milliseconds: 1200);
    if (shown < minSplash) await Future.delayed(minSplash - shown);
    if (!mounted) return;
    setState(() {
      _game = game;
      _progress = 1;
      _stage = _Stage.title;
    });
  }

  void _start() {
    if (_stage != _Stage.title) return;
    sfx(Sfx.open);
    setState(() => _stage = _Stage.enter);
    Future.delayed(EnterView.duration, () {
      if (mounted) setState(() => _stage = _Stage.game);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _Stage.game && _game != null) return _game!;
    return ListenableBuilder(
      listenable: L10n.instance,
      builder: (context, _) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: AnimatedSwitcher(
          duration: const Duration(milliseconds: 380),
          child: switch (_stage) {
            _Stage.splash => SplashView(
              key: const ValueKey('splash'),
              progress: _progress,
            ),
            _Stage.title => TitleView(
              key: const ValueKey('title'),
              version: widget.version,
              onStart: _start,
            ),
            _ => EnterView(key: const ValueKey('enter'), tip: _tip),
          },
        ),
      ),
    );
  }
}

const int _tipCount = 6;

/// 소문 팁 (start.tip.6 ~): 시간대 · 날씨 · 대표 정원 이스터에그 (D-274).
const int _rumorCount = 5;

// ---------------------------------------------------------------- 로고

/// 타이틀 로고: 발주한 로고 그림(언어별)이 있으면 그것, 없으면 Jua 글꼴 + 갈색 외곽선 글자.
class TitleLogo extends StatelessWidget {
  const TitleLogo({super.key, this.width = 320});
  final double width;

  /// 로고 그림의 높이. es · id · vi · de · tr 은 영어 로고 아래에 그 나라 말 제목이
  /// 한 줄 더 있다 (tool/native_logo.py, D-377).
  static double heightOf(double width) =>
      width *
      (const {'ko', 'en', 'ja'}.contains(L10n.instance.lang) ? 0.35 : 0.455);

  @override
  Widget build(BuildContext context) {
    final lang = L10n.instance.lang;
    final art = ArtRef('assets/art/title/logo_$lang.webp', '');
    final ko = const ArtRef('assets/art/title/logo_ko.webp', '');
    // 로고 그림이 없는 언어(스페인어 등)는 영어 로고 "Mint & Friends"
    final en = const ArtRef('assets/art/title/logo_en.webp', '');
    final pick = art.available
        ? art
        : (lang == 'ko' && ko.available ? ko : (en.available ? en : null));
    if (pick != null) {
      return Image.asset(pick.path, width: width, fit: BoxFit.contain);
    }
    final name = tr('app.title');
    final size = width / max(5.5, name.length * 0.95);
    TextStyle s(Paint? fg, Color? c) => TextStyle(
      fontFamily: 'Jua',
      fontFamilyFallback: const ['MochiyPop'],
      fontSize: size,
      height: 1.1,
      foreground: fg,
      color: c,
    );
    return SizedBox(
      width: width,
      child: FittedBox(
        child: Stack(
          children: [
            Text(
              name,
              style: s(
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = size * 0.16
                  ..strokeJoin = StrokeJoin.round
                  ..color = const Color(0xFF5A3A1E),
                null,
              ),
            ),
            Text(name, style: s(null, const Color(0xFFFFE07A))),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ① 스플래시

class SplashView extends StatefulWidget {
  const SplashView({super.key, required this.progress});
  final double progress;

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bob = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..repeat();

  @override
  void dispose() {
    _bob.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFDDF2E6),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: _bob,
              builder: (_, child) => Transform.translate(
                offset: Offset(0, -10 * sin(_bob.value * pi)),
                child: child,
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(36),
                // 홈 화면 아이콘과 같은 계절판 (기본 아이콘이 남아 있던 것)
                child: Image.asset(
                  'assets/art/title/app_icon_$kSeasonKey.webp',
                  errorBuilder: (_, _, _) => Image.asset(
                    'assets/art/title/app_icon.webp',
                    width: 150,
                    height: 150,
                  ),
                  width: 150,
                  height: 150,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const TitleLogo(width: 260),
            const SizedBox(height: 36),
            Container(
              width: 220,
              height: 16,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFF7A5230), width: 3),
              ),
              alignment: Alignment.centerLeft,
              child: AnimatedFractionallySizedBox(
                duration: const Duration(milliseconds: 300),
                widthFactor: max(0.04, widget.progress),
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF7BC98F),
                    borderRadius: BorderRadius.circular(6),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              tr('start.loading'),
              style: const TextStyle(fontSize: 15, color: Color(0xFF6E7C62)),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- ② 타이틀

/// 요소가 차례로 통통 튀며 나온다: 배경 → 전경 덤불 → 로고 → 주인공(친구들) → "눌러서 시작".
class TitleView extends StatefulWidget {
  const TitleView({super.key, required this.onStart, this.version = ''});
  final VoidCallback onStart;
  final String version;

  @override
  State<TitleView> createState() => _TitleViewState();
}

class _TitleViewState extends State<TitleView> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();
  late final AnimationController _loop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _loop.dispose();
    super.dispose();
  }

  /// 구간 [a, b] (전체 0~1) 안에서 통통 튀는 0→1 값.
  double _pop(double a, double b) {
    final t = ((_intro.value - a) / (b - a)).clamp(0.0, 1.0);
    return Curves.elasticOut.transform(t);
  }

  double _fade(double a, double b) =>
      Curves.easeOut.transform(((_intro.value - a) / (b - a)).clamp(0.0, 1.0));

  void _tap() {
    // 연출 중에 누르면 먼저 연출을 끝까지 보여 준다
    if (_intro.value < 1) {
      _intro.value = 1;
      return;
    }
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final bg = Art.titleBg();
    final fg = Art.titleFg();
    final season = Art.titleSeason();
    return Scaffold(
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        child: LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth, h = c.maxHeight;
            return AnimatedBuilder(
              animation: Listenable.merge([_intro, _loop]),
              builder: (context, _) {
                final sway = sin(_loop.value * 2 * pi);
                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // 1. 배경 (천천히 밝아지며 살짝 확대 → 제자리)
                    Opacity(
                      opacity: _fade(0, 0.18),
                      child: Transform.scale(
                        scale: 1.08 - 0.08 * _fade(0, 0.35),
                        child: bg.available
                            ? Image.asset(bg.path, fit: BoxFit.cover)
                            : Image.asset(
                                'assets/art/areas/yard_bg.webp',
                                fit: BoxFit.cover,
                                alignment: const Alignment(0.15, 0),
                              ),
                      ),
                    ),
                    // 하늘 쪽을 조금 밝게 (로고가 잘 보이게)
                    const DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment(0, -0.1),
                          colors: [Color(0x99FFFFFF), Color(0x00FFFFFF)],
                        ),
                      ),
                    ),
                    // 2. 로고 (위에서 떨어져 통통)
                    Positioned(
                      top: h * 0.11 - (1 - _pop(0.15, 0.5)) * h * 0.3,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Transform.rotate(
                          angle: sway * 0.015,
                          child: TitleLogo(width: min(w * 0.86, 420)),
                        ),
                      ),
                    ),
                    // 2-1. 시즌 부제 (로고 아래, 로고가 떨어진 뒤 톡)
                    Positioned(
                      top: h * 0.11 + TitleLogo.heightOf(min(w * 0.86, 420)),
                      left: 0,
                      right: 0,
                      child: Center(
                        child: Transform.scale(
                          scale: _pop(0.45, 0.7),
                          child: _SeasonBadge(season: season),
                        ),
                      ),
                    ),
                    // 3. 친구들: 정해진 자리 · 정해진 앞뒤 순서(뒷줄 → 앞줄 → 가운데 민트)로 하나씩 통통
                    for (final m in _seasonCast[season]!)
                      Positioned(
                        left: w * m.x - _size(w, m) / 2,
                        bottom: h * m.bottom,
                        child: Transform.scale(
                          scale: _pop(m.at, m.at + 0.28),
                          alignment: Alignment.bottomCenter,
                          child: Transform.rotate(
                            angle: sway * m.swing,
                            alignment: Alignment.bottomCenter,
                            child: ArtImage(
                              Art.friendPose(
                                    Friends.byId(m.id),
                                    m.pose,
                                    outfit: _seasonOutfit[season],
                                  ) ??
                                  Art.friend(Friends.byId(m.id), happy: true),
                              size: _size(w, m),
                              flipX: m.flip,
                            ),
                          ),
                        ),
                      ),
                    // 4. 전경 꽃덤불 (아래에서 올라와 친구들 발치를 덮는다)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: -w * 0.36 * (1 - _fade(0.62, 0.8)),
                      child: fg.available
                          ? Image.asset(fg.path, fit: BoxFit.fitWidth)
                          : const SizedBox.shrink(),
                    ),
                    // 5. 눌러서 시작 (마지막에 톡, 그다음 숨쉬듯 깜빡)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: h * 0.05 + MediaQuery.of(context).padding.bottom,
                      child: Center(
                        child: Transform.scale(
                          scale:
                              _pop(0.75, 1.0) *
                              (_intro.value >= 1 ? 1 + 0.04 * sway : 1),
                          child: Opacity(
                            opacity: _intro.value >= 1
                                ? 0.75 + 0.25 * sway.abs()
                                : 1,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xD93A6B45),
                                borderRadius: BorderRadius.circular(28),
                                border: Border.all(
                                  color: Colors.white,
                                  width: 3,
                                ),
                              ),
                              child: Text(
                                tr('start.tap'),
                                style: const TextStyle(
                                  fontSize: 24,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (widget.version.isNotEmpty)
                      Positioned(
                        bottom: 4 + MediaQuery.of(context).padding.bottom,
                        left: 0,
                        right: 0,
                        child: Opacity(
                          opacity: _fade(0.8, 1),
                          child: Text(
                            'v${widget.version}',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.white,
                              shadows: [
                                Shadow(color: Color(0x88000000), blurRadius: 3),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                );
              },
            );
          },
        ),
      ),
    );
  }
}

/// 로고 아래 시즌 부제: 계절 색 알약(capsule_<계절>) + 앞머리 계절 그림 + 흰 글자 (D-079).
class _SeasonBadge extends StatelessWidget {
  const _SeasonBadge({required this.season});
  final String season;

  static const Map<String, (String, Color)> _style = {
    'spring': ('cherry_petal', Color(0xFFA8345E)),
    'summer': ('sun_sparkle', Color(0xFF1C6390)),
    'autumn': ('maple_leaf', Color(0xFF8C3A0E)),
    'winter': ('snowflake', Color(0xFF34548F)),
  };

  @override
  Widget build(BuildContext context) {
    final (fx, ink) = _style[season]!;
    const h = 44.0; // 알약 높이 (둥근 끝 = h/2)
    return SizedBox(
      height: h,
      child: FrameBox(
        frame: 'capsule_$season',
        fallback: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(h / 2),
        ),
        corner: h / 2,
        // 왼쪽은 머리 그림 자리만큼, 오른쪽은 둥근 끝만큼 (글과 그림 묶음이 알약 가운데에 오게)
        padding: const EdgeInsets.fromLTRB(8, 0, 20, 0),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // 말머리: 동그라미 계절 아이콘 (발주 그림, 크림 바탕 · 갈색 테두리 포함)
            ArtImage(ArtRef('assets/art/fx/${fx}_badge.webp', ''), size: 32),
            const SizedBox(width: 8),
            Text(
              tr('title.season.$season'),
              textHeightBehavior: const TextHeightBehavior(
                applyHeightToFirstAscent: false,
                applyHeightToLastDescent: false,
              ),
              style: TextStyle(
                fontSize: 19,
                height: 1.0,
                color: Colors.white,
                shadows: [
                  for (final o in const [
                    Offset(1.4, 0),
                    Offset(-1.4, 0),
                    Offset(0, 1.4),
                    Offset(0, -1.4),
                    Offset(1, 1),
                    Offset(-1, 1),
                  ])
                    Shadow(color: ink, offset: o),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 타이틀 친구 배치 (뒤 → 앞 순서가 곧 그리는 순서).
/// x: 화면 너비 비율(가운데), bottom: 화면 높이 비율(발 위치), scale: 화면 너비 대비 크기,
/// at: 나오는 시점(연출 0~1), swing: 살랑 흔들림 크기, flip: 좌우 반전(가운데를 보게).
class _Member {
  final String id;
  final double x, bottom, scale, at, swing;
  final bool flip;
  final String pose;
  const _Member(
    this.id,
    this.x,
    this.bottom,
    this.scale,
    this.at, {
    this.swing = 0.04,
    this.flip = false,
    this.pose = 'happy',
  });
}

/// 계절마다 다른 친구 · 자세 · 계절 의상 (D-079). 자리는 같고(뒷줄 2 · 앞줄 2 · 가운데 민트) 얼굴만 바뀐다.
const Map<String, String> _seasonOutfit = {
  'spring': 'picnic',
  'summer': 'summer',
  'autumn': 'autumn',
  'winter': 'winter',
};

const Map<String, List<_Member>> _seasonCast = {
  'spring': [
    _Member('kongtteok', 0.17, 0.205, 0.29, 0.36, flip: true, pose: 'wave'),
    _Member('nabi', 0.83, 0.205, 0.29, 0.42, pose: 'happy'),
    _Member('dubu', 0.3, 0.135, 0.32, 0.48, flip: true, pose: 'happy'),
    _Member('danpung', 0.7, 0.135, 0.32, 0.54, pose: 'wave'),
    _Member('bori', 0.5, 0.15, 0.4, 0.6, swing: 0.02, pose: 'happy'),
  ],
  'summer': [
    _Member('pposong', 0.17, 0.205, 0.29, 0.36, flip: true, pose: 'happy'),
    _Member('dotori', 0.83, 0.205, 0.29, 0.42, pose: 'wave'),
    _Member('bogeul', 0.3, 0.135, 0.32, 0.48, flip: true, pose: 'wave'),
    _Member('kwak', 0.7, 0.135, 0.32, 0.54, pose: 'happy'),
    _Member('bori', 0.5, 0.15, 0.4, 0.6, swing: 0.02, pose: 'wave'),
  ],
  'autumn': [
    _Member('dotori', 0.17, 0.205, 0.29, 0.36, flip: true, pose: 'happy'),
    _Member('nabi', 0.83, 0.205, 0.29, 0.42, pose: 'wave'),
    _Member('mochi', 0.3, 0.135, 0.32, 0.48, flip: true, pose: 'idle'),
    _Member('danpung', 0.7, 0.135, 0.32, 0.54, pose: 'happy'),
    _Member('bori', 0.5, 0.15, 0.4, 0.6, swing: 0.02, pose: 'happy'),
  ],
  'winter': [
    _Member('pposong', 0.17, 0.205, 0.29, 0.36, flip: true, pose: 'wave'),
    _Member('dubu', 0.83, 0.205, 0.29, 0.42, pose: 'happy'),
    _Member('kwak', 0.3, 0.135, 0.32, 0.48, flip: true, pose: 'happy'),
    _Member('bogeul', 0.7, 0.135, 0.32, 0.54, pose: 'idle'),
    _Member('bori', 0.5, 0.15, 0.4, 0.6, swing: 0.02, pose: 'wave'),
  ],
};

double _size(double w, _Member m) => min(w * m.scale, 220.0 * m.scale / 0.32);

// ---------------------------------------------------------------- ③ 정원으로 들어가기

class EnterView extends StatefulWidget {
  const EnterView({super.key, required this.tip});
  final int tip;

  /// 이 화면이 떠 있는 시간.
  static const Duration duration = Duration(milliseconds: 1700);

  @override
  State<EnterView> createState() => _EnterViewState();
}

class _EnterViewState extends State<EnterView>
    with SingleTickerProviderStateMixin {
  /// 화면이 떠 있는 동안 0 → 1 (친구들 행렬이 걸어가고 덩굴 진행바가 자란다).
  late final AnimationController _go = AnimationController(
    vsync: this,
    duration: EnterView.duration,
  )..forward();

  @override
  void dispose() {
    _go.dispose();
    super.dispose();
  }

  Widget _art(String id, {double? width, double? height, bool flip = false}) {
    final img = Image.asset(
      Art.frame(id).path,
      width: width,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, _, _) => const SizedBox.shrink(),
    );
    return flip
        ? Transform(
            alignment: Alignment.center,
            transform: Matrix4.diagonal3Values(-1, 1, 1),
            child: img,
          )
        : img;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, c) {
          final w = min(c.maxWidth, 520.0);
          return Stack(
            fit: StackFit.expand,
            children: [
              // 정원 배경을 옅게 (타이틀과 같은 세계)
              Image.asset('assets/art/areas/yard_bg.webp', fit: BoxFit.cover),
              Container(color: const Color(0xB3FFF8EA)),
              Positioned(
                left: 0,
                top: 0,
                child: _art('orn_corner_flowers', width: w * 0.36),
              ),
              Positioned(
                right: 0,
                top: 0,
                child: _art('orn_corner_flowers', width: w * 0.36, flip: true),
              ),
              Positioned(
                left: -w * 0.04,
                bottom: 0,
                child: _art('orn_bush', width: w * 0.42),
              ),
              Positioned(
                right: -w * 0.04,
                bottom: 0,
                child: _art('orn_bush', width: w * 0.42, flip: true),
              ),
              Center(
                child: SizedBox(
                  width: w * 0.9,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 나비는 제목 바로 위, 두 꽃 장식 사이에 (D-469: 화면 높이에 맞춰 두니
                      // 긴 폰에서 제목을 덮었다). 자리가 없는 짧은 화면에서는 뺀다
                      Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          Text(
                            tr('start.entering'),
                            style: const TextStyle(
                              fontSize: 28,
                              color: Color(0xFF5C402C),
                              shadows: [
                                Shadow(
                                  color: Colors.white,
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                          if (c.maxHeight > w * 1.7)
                            Positioned(
                              bottom: 46,
                              child: AnimatedBuilder(
                                animation: _go,
                                builder: (_, child) => Transform.translate(
                                  offset: Offset(
                                    0,
                                    sin(_go.value * pi * 3) * 5,
                                  ),
                                  child: child,
                                ),
                                child: _art('orn_butterflies', width: w * 0.2),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      // 친구들 행렬: 제자리에서 살짝 통통 (좌우로 미끄러지지 않게)
                      AnimatedBuilder(
                        animation: _go,
                        builder: (_, child) => Transform.translate(
                          offset: Offset(
                            0,
                            -(sin(_go.value * pi * 8).abs()) * 6,
                          ),
                          child: child,
                        ),
                        child: _art('loading_parade', width: w * 0.82),
                      ),
                      const SizedBox(height: 14),
                      _VineBar(progress: _go, width: w * 0.78),
                      const SizedBox(height: 18),
                      // 팁: 나무 팻말 카드
                      SizedBox(
                        width: w * 0.86,
                        child: AspectRatio(
                          aspectRatio: 652 / 519,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              _art('tip_card'),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  w * 0.115,
                                  w * 0.22,
                                  w * 0.115,
                                  w * 0.05,
                                ),
                                child: LayoutBuilder(
                                  builder: (context, constraints) {
                                    // Localized tips and large system fonts
                                    // may need more than the painted card's
                                    // text area. Keep the art and type size.
                                    return SingleChildScrollView(
                                      primary: false,
                                      child: ConstrainedBox(
                                        constraints: BoxConstraints(
                                          minHeight: constraints.maxHeight,
                                        ),
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            Text(
                                              tr('start.tipTitle'),
                                              textAlign: TextAlign.center,
                                              style: const TextStyle(
                                                fontSize: 15,
                                                color: Color(0xFF7A5230),
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            _TipText(
                                              tr('start.tip.${widget.tip}'),
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// 팻말의 팁: 적어 둔 두 줄이 폭에 들어가면 그대로, 넘치면 전체를 고르게 다시 나눈다.
/// (긴 언어에서 낱말 하나만 다음 줄로 떨어졌다, D-469)
class _TipText extends StatelessWidget {
  const _TipText(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final scaler = MediaQuery.textScalerOf(context);
      final st = appFontStyle(
        DefaultTextStyle.of(context).style.merge(
          const TextStyle(fontSize: 17, height: 1.45, color: Palette.text),
        ),
      );
      final p = TextPainter(
        text: TextSpan(text: text, style: st),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final fits = p.width <= c.maxWidth;
      p.dispose();
      Widget line(String t) => Text(t, textAlign: TextAlign.center, style: st);
      if (fits) return line(text);
      // 빈칸이 없는 일본어는 적어 둔 두 줄을 지키고 글자를 조금 줄인다
      if (!text.split('\n').first.contains(' ')) {
        return FittedBox(fit: BoxFit.scaleDown, child: line(text));
      }
      return line(
        proseLayout(
          text.replaceAll('\n', ' '),
          st,
          c.maxWidth,
          scaler,
          compact: true,
        ),
      );
    },
  );
}

/// 나무 틀 안에서 덩굴이 자라는 진행바 (덩굴 그림을 왼쪽부터 보여 준다).
class _VineBar extends StatelessWidget {
  const _VineBar({required this.progress, required this.width});
  final Animation<double> progress;
  final double width;

  @override
  Widget build(BuildContext context) {
    final h = width * 157 / 645;
    return SizedBox(
      width: width,
      height: h,
      child: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(Art.frame('loading_bar').path, fit: BoxFit.fill),
          ),
          Positioned(
            left: width * 0.06,
            right: width * 0.06,
            top: h * 0.05,
            bottom: h * 0.05,
            child: AnimatedBuilder(
              animation: progress,
              builder: (_, child) => Align(
                alignment: Alignment.centerLeft,
                child: ClipRect(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    widthFactor:
                        (0.08 + 0.92 * Curves.easeOut.transform(progress.value))
                            .clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              ),
              child: SizedBox(
                width: width * 0.88,
                height: h * 0.9,
                child: Image.asset(
                  Art.frame('loading_vine').path,
                  fit: BoxFit.fill,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
