import 'dart:async';
import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/deal.dart';
import '../../i18n/l10n.dart';
import '../cards_ui.dart';
import 'fit_line.dart';
import 'icon_text.dart';

const _ink = Color(0xFF5A3A22);
const _red = Color(0xFFD8392A);

/// 할인 도장: 쾅 찍힌다.
class SaleStamp extends StatelessWidget {
  const SaleStamp(this.pct, {super.key, this.size = 78, this.delay = 500})
    : small = null,
      big = null;

  /// 할인이 아닌 도장: '최대' 위에, '4배' 아래에 크게 (정원 패스).
  const SaleStamp.text(
    String this.small,
    String this.big, {
    super.key,
    this.size = 78,
    this.delay = 500,
  }) : pct = 0;
  final String? small, big;
  final int pct;
  final double size;
  final int delay;

  @override
  Widget build(BuildContext context) => _Once(
    delay: delay,
    ms: 420,
    builder: (t) {
      final z = t < 0.45
          ? 2.6 - 1.7 * Curves.easeIn.transform(t / 0.45)
          : 1 - 0.1 * cos((t - 0.45) / 0.55 * pi * 2.5) * (1 - t);
      return Opacity(
        opacity: (t / 0.2).clamp(0.0, 1.0),
        child: Transform.rotate(
          angle: 0.16,
          child: Transform.scale(
            scale: z,
            child: Container(
              width: size,
              height: size,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                image: DecorationImage(
                  image: AssetImage(Art.frame('sale_badge').path),
                  fit: BoxFit.contain,
                ),
              ),
              padding: EdgeInsets.only(top: size * 0.09, left: size * 0.05),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (small != null)
                    Text(
                      small!,
                      textScaler: TextScaler.noScaling, // 도장 그림 크기가 정해져 있다
                      style: TextStyle(
                        fontSize: max(10, size * 0.175),
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                  SizedBox(
                    width: size * 0.66,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        big ?? '$pct%',
                        textScaler: TextScaler.noScaling,
                        style: TextStyle(
                          fontSize: size * 0.32,
                          height: 1.05,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  if (big == null)
                    Text(
                      tr('starter.off'),
                      textScaler: TextScaler.noScaling,
                      style: TextStyle(
                        fontSize: max(10, size * 0.175),
                        height: 1.1,
                        color: Colors.white,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

/// 줄이 스윽 그어지는 원래 값.
class StrikePrice extends StatelessWidget {
  const StrikePrice(
    this.text, {
    super.key,
    this.size = 17,
    this.color = const Color(0xFF8A6A4A),
    this.delay = 850,
  });
  final String text;
  final double size;
  final Color color;
  final int delay;

  @override
  Widget build(BuildContext context) => _Once(
    delay: delay,
    ms: 300,
    builder: (t) => CustomPaint(
      foregroundPainter: _Line(t),
      child: IconText(
        text,
        style: TextStyle(fontSize: size, height: 1.15, color: color),
      ),
    ),
  );
}

class _Line extends CustomPainter {
  _Line(this.t);
  final double t;
  @override
  void paint(Canvas c, Size s) {
    if (t <= 0) return;
    final y = s.height * 0.52;
    c.drawLine(
      Offset(-3, y + 1.5),
      Offset(-3 + (s.width + 6) * t, y + 1.5 - 3 * t),
      Paint()
        ..color = _red
        ..strokeWidth = 2.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_Line o) => o.t != t;
}

/// 한 번만 도는 짧은 연출 (0 → 1).
class _Once extends StatefulWidget {
  const _Once({required this.delay, required this.ms, required this.builder});
  final int delay;
  final int ms;
  final Widget Function(double t) builder;
  @override
  State<_Once> createState() => _OnceState();
}

class _OnceState extends State<_Once> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.delay + widget.ms),
  )..forward();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    builder: (_, _) {
      final all = widget.delay + widget.ms;
      return widget.builder(
        ((_c.value * all - widget.delay) / widget.ms).clamp(0.0, 1.0),
      );
    },
  );
}

/// 남은 시간판: 숫자 칸이 초마다 넘어간다.
class TimeBoard extends StatefulWidget {
  const TimeBoard(this.left, {super.key});
  final Duration Function() left;
  @override
  State<TimeBoard> createState() => _TimeBoardState();
}

class _TimeBoardState extends State<TimeBoard> {
  late final Timer _t = Timer.periodic(
    const Duration(seconds: 1),
    (_) => setState(() {}),
  );
  @override
  void initState() {
    super.initState();
    _t.isActive;
  }

  @override
  void dispose() {
    _t.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.left();
    const f = 16.0;
    String two(int n) => n.toString().padLeft(2, '0');
    Widget box(String s) => Container(
      width: f * 1.75,
      height: f * 1.5,
      alignment: Alignment.center,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF0),
        borderRadius: BorderRadius.circular(7),
        boxShadow: const [
          BoxShadow(color: Color(0x55801A10), offset: Offset(0, 2)),
        ],
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        transitionBuilder: (c, a) => SlideTransition(
          position: Tween(
            begin: const Offset(0, -0.7),
            end: Offset.zero,
          ).animate(a),
          child: FadeTransition(opacity: a, child: c),
        ),
        child: Text(
          s,
          key: ValueKey(s),
          style: TextStyle(
            fontSize: f,
            height: 1.1,
            color: const Color(0xFFB02A1C),
          ),
        ),
      ),
    );
    final colon = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Text(
        ':',
        style: TextStyle(fontSize: f, height: 1.1, color: Colors.white),
      ),
    );
    return Container(
      height: f * 2.15,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFF26B4F), Color(0xFFD8392A)],
        ),
        borderRadius: BorderRadius.circular(f * 1.1),
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x44B0301F),
            blurRadius: 5,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Flexible(
            child: FitLine.oneLine(
              '[[alarm]] ${tr('deal.left')}',
              style: TextStyle(fontSize: f * 0.8, color: Colors.white),
            ),
          ),
          const SizedBox(width: 8),
          if (d.inDays > 0) ...[
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 74),
              child: FitLine.oneLine(
                tr('unit.day', {'n': d.inDays}),
                style: TextStyle(
                  fontSize: f * 0.95,
                  height: 1.1,
                  color: Colors.white,
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],
          box(two(d.inHours % 24)),
          colon,
          box(two(d.inMinutes % 60)),
          colon,
          box(two(d.inSeconds % 60)),
        ],
      ),
    );
  }
}

/// 영수증: 무엇이 얼마인지 한 줄씩, 합계에 줄이 그어지고 도장이 찍힌다 (D-350).
/// [money] 가 없으면(스토어 값을 아직 못 받음) 받는 것만 적는다: 다른 나라 유저에게 원화를 보이지 않게.
class Receipt extends StatelessWidget {
  const Receipt({
    super.key,
    required this.lines,
    required this.price,
    required this.money,
    this.owned = const {},
  });
  final List<DealLine> lines;

  /// 가진 사진 카드 (카드 크게 보기).
  final Map<String, int> owned;

  /// 지금 파는 값 (숫자).
  final double price;
  final Money? money;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    // 창 안의 작은 카드(에너지 창)에서는 글씨를 통일해 한 치수 작게:
    // 이름만 줄어 들쭉날쭉해지지 않는다
    builder: (context, c) => _build(context, c.maxWidth < 272),
  );

  Widget _build(BuildContext context, bool small) {
    final m = money;
    final icon = small ? 23.0 : 26.0;
    final pad = small ? 11.0 : 14.0;
    final total = m == null ? 0.0 : Deal.total(lines, m);
    final pct = m == null ? 0 : Deal.pct(price, total);
    final t = TextStyle(
      fontSize: small ? 13.5 : 15.5,
      height: 1.2,
      color: _ink,
    );
    // 값 칸 폭: 자릿수가 긴 나라에서도 넘치지 않게 잰다
    final style = DefaultTextStyle.of(context).style.merge(t);
    final scale = MediaQuery.textScalerOf(context);
    double wide(String s) {
      final p = TextPainter(
        text: TextSpan(text: s, style: style),
        textDirection: TextDirection.ltr,
        textScaler: scale,
      )..layout();
      final w = p.width;
      p.dispose();
      return w;
    }

    double valueW(DealLine l) => l.gift
        ? wide(tr('deal.gift')) + 20
        : m == null
        ? 18
        : wide(m.label(m.of(l)));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        CustomPaint(
          painter: _Paper(),
          child: Padding(
            padding: EdgeInsets.fromLTRB(pad, 14, pad, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final l in lines)
                  GestureDetector(
                    // 사진 카드 줄을 누르면 어떤 카드인지 크게 (D-239)
                    onTap: l.card == null
                        ? null
                        : () => showCardDetail(
                            context,
                            l.card!,
                            owned[l.card!.key] ?? 1,
                            owned,
                          ),
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2.5),
                      child: LayoutBuilder(
                        builder: (context, c) => Row(
                          children: [
                            if (l.card != null)
                              SizedBox(
                                width: icon,
                                child: Center(
                                  child: PhotoCardView(
                                    card: l.card!,
                                    width: icon * 0.8,
                                  ),
                                ),
                              )
                            else
                              ArtImage(Art.icon(l.icon), size: icon),
                            SizedBox(width: small ? 6 : 8),
                            ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: max(
                                  40,
                                  c.maxWidth -
                                      valueW(l) -
                                      icon -
                                      (small ? 16 : 22),
                                ),
                              ),
                              child: FitLine(
                                l.label,
                                maxLines: 2,
                                minScale: 0.85,
                                style: t.copyWith(height: 1.12),
                              ),
                            ),
                            const SizedBox(width: 5),
                            const Expanded(child: _Dots()),
                            const SizedBox(width: 5),
                            if (l.gift)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 9,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFF4E9E5B),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  tr('deal.gift'),
                                  style: TextStyle(
                                    fontSize: small ? 12.5 : 13.5,
                                    height: 1.2,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            else if (m != null)
                              ConstrainedBox(
                                constraints: BoxConstraints(
                                  maxWidth: max(
                                    40,
                                    c.maxWidth - 40 - icon - (small ? 16 : 22),
                                  ),
                                ),
                                child: FitLine.oneLine(
                                  m.label(m.of(l)),
                                  style: t,
                                ),
                              )
                            else
                              ArtImage(Art.icon('check'), size: 18),
                          ],
                        ),
                      ),
                    ),
                  ),
                if (m != null && pct > 0) ...[
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 6),
                    child: _Dots(),
                  ),
                  // 도장 자리를 비우고 두 줄로: 말이 길거나 값이 긴 나라에서도 겹치지 않게
                  Padding(
                    padding: const EdgeInsets.only(right: 78),
                    child: SizedBox(
                      height: 48,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FitLine.oneLine(
                            tr('deal.apart'),
                            style: t.copyWith(
                              fontSize: 14,
                              color: const Color(0xFF8A6A4A),
                            ),
                          ),
                          // 값이 아주 긴 나라에서도 한 줄
                          Flexible(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: StrikePrice(
                                m.label(total),
                                size: 20,
                                color: _ink,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        if (pct > 0)
          Positioned(right: 8, bottom: 0, child: SaleStamp(pct, size: 72)),
      ],
    );
  }
}

/// 구독 혜택 종이 (D-357): 영수증과 같은 종이에 혜택을 한 줄씩, 끝에 확인 표시.
/// [value] 가 있으면 아래에 한 달 값어치와 도장 (정원 패스).
class PerkPaper extends StatelessWidget {
  const PerkPaper(this.perks, {super.key, this.value, this.was});

  /// 깎기 전의 우리 값과 할인율 (D-402): 줄 그은 값 + 할인 도장.
  final (String, int)? was;

  /// (그림 이름, 혜택).
  final List<(String, String)> perks;

  /// (작은 줄, 큰 줄, 도장 위 글자, 도장 큰 글자).
  final (String, String, String, String)? value;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final small = c.maxWidth < 272;
      final t = TextStyle(
        fontSize: small ? 13.5 : 15.5,
        height: 1.15,
        color: _ink,
      );
      final v = value;
      return Stack(
        clipBehavior: Clip.none,
        children: [
          CustomPaint(
            painter: _Paper(),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                small ? 11 : 14,
                13,
                small ? 11 : 14,
                15,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (icon, label) in perks)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          ArtImage(Art.icon(icon), size: small ? 22 : 25),
                          SizedBox(width: small ? 7 : 9),
                          Expanded(
                            child: FitLine(
                              label,
                              maxLines: 2,
                              minScale: 0.85,
                              style: t,
                            ),
                          ),
                          const SizedBox(width: 6),
                          ArtImage(Art.icon('check'), size: 18),
                        ],
                      ),
                    ),
                  if (was case final w? when w.$2 > 0) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: _Dots(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 78),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 46),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FitLine.oneLine(
                              tr('deal.regular'),
                              style: t.copyWith(
                                fontSize: 14,
                                color: const Color(0xFF8A6A4A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              child: StrikePrice(w.$1, size: 20),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (v != null) ...[
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 6),
                      child: _Dots(),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(right: 78),
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(minHeight: 46),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FitLine.oneLine(
                              v.$1,
                              style: t.copyWith(
                                fontSize: 14,
                                color: const Color(0xFF8A6A4A),
                              ),
                            ),
                            const SizedBox(height: 2),
                            FitLine.oneLine(
                              v.$2,
                              style: t.copyWith(fontSize: 18),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          if (v != null)
            Positioned(
              right: 8,
              bottom: 0,
              child: SaleStamp.text(v.$3, v.$4, size: 72),
            ),
          if (was case final w? when w.$2 > 0)
            Positioned(right: 8, bottom: 0, child: SaleStamp(w.$2, size: 72)),
        ],
      );
    },
  );
}

/// 채워지는 막대: 위 왼쪽에 안내, 오른쪽에 숫자 (저금통 막대와 같은 모양).
class FillBar extends StatelessWidget {
  const FillBar({
    super.key,
    required this.value,
    required this.note,
    required this.label,
  });
  final double value;
  final String note, label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: FitLine.oneLine(
              note,
              style: const TextStyle(fontSize: 14.5, color: Color(0xFF6B5638)),
            ),
          ),
          const SizedBox(width: 8),
          IconText(
            label,
            maxLines: 1,
            style: const TextStyle(fontSize: 19, height: 1.2, color: _ink),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Container(
        height: 22,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          color: const Color(0xFFF3E4C8),
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: const Color(0xFF5A3A22), width: 2),
        ),
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: value.clamp(0.0, 1.0),
          heightFactor: 1,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFFFD873), Color(0xFFF2A93B)],
              ),
              borderRadius: BorderRadius.circular(9),
            ),
          ),
        ),
      ),
    ],
  );
}

class _Dots extends StatelessWidget {
  const _Dots();
  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _DotLine(), size: const Size(double.infinity, 2));
}

class _DotLine extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Paint()..color = const Color(0xFFCDB792);
    for (var x = 1.0; x < s.width; x += 6) {
      c.drawCircle(Offset(x, s.height / 2), 1.1, p);
    }
  }

  @override
  bool shouldRepaint(_DotLine o) => false;
}

class _Paper extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    const w = 11.0, h = 6.0;
    final n = (s.width / w).round();
    final step = s.width / n;
    final p = Path()..moveTo(0, h);
    for (var i = 0; i < n; i++) {
      p
        ..lineTo(step * (i + 0.5), 0)
        ..lineTo(step * (i + 1), h);
    }
    p.lineTo(s.width, s.height - h);
    for (var i = n; i > 0; i--) {
      p
        ..lineTo(step * (i - 0.5), s.height)
        ..lineTo(step * (i - 1), s.height - h);
    }
    p.close();
    c.drawShadow(p, const Color(0xFF7A5230), 3, false);
    c.drawPath(p, Paint()..color = const Color(0xFFFFFDF5));
    c.drawPath(
      p,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFE2CFA6),
    );
  }

  @override
  bool shouldRepaint(_Paper o) => false;
}
