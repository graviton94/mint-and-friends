import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../art/art.dart';
import '../../game/config.dart';
import 'prose_text.dart';

/// 문구 속 아이콘 토큰을 그림으로 바꿔 그리는 Text.
///
/// 토큰: `[[coin]]` `[[star]]` `[[energy]]` … (Art.icon), `[[item:flower:3]]`, `[[friend:bori]]`, `[[decor:bench]]`.
/// 다국어 문구(assets/i18n/*.json)에는 이모지 대신 이 토큰을 쓴다. 아트가 없으면 Art 가 이모지로 대신 그린다.
class IconText extends StatelessWidget {
  const IconText(
    this.text, {
    super.key,
    this.style,
    this.textAlign,
    this.maxLines,
    this.iconScale = 1.25,
    this.glue = true,
    this.prose = true,
  });

  /// 여러 줄이 될 수 있는 글(maxLines 없음)은 글 줄바꿈 규칙으로 미리 나눈다 (D-139):
  /// 문장마다 줄바꿈 · 고른 줄 길이 · 마지막 줄 외톨이 낱말 · 꾸미는 말로 끝나는 줄 방지.
  /// 이미 나눈 글(ProseText)은 끈다.
  final bool prose;

  /// 한국어 낱말 묶기(줄바꿈 금지 문자). 줄을 미리 계산해 둔 글(ProseText)은 끈다.
  final bool glue;

  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;
  final int? maxLines;
  final double iconScale;

  static final RegExp _token = RegExp(r'\[\[([a-z_0-9:]+)\]\]');

  static ArtRef resolve(String token) {
    final p = token.split(':');
    switch (p.first) {
      case 'item':
        if (p.length == 3) {
          final c = Chain.values.asNameMap()[p[1]];
          if (c != null) return Art.item(c, int.tryParse(p[2]) ?? 1);
        }
      case 'friend':
        if (p.length == 2) {
          if (p[1] == 'visitor') return Art.visitor();
          final f = Friends.all.where((f) => f.id == p[1]).firstOrNull;
          if (f != null) return Art.friend(f);
        }
      case 'landmark':
        if (p.length == 3) {
          return Art.landmark(int.parse(p[1]), int.parse(p[2]));
        }
      case 'decor':
        if (p.length == 2) {
          for (final a in Garden.areas) {
            for (final d in a.decor) {
              if (d.id == p[1]) return Art.decor(d);
            }
          }
        }
    }
    return Art.icon(token);
  }

  /// 한국어는 낱말 사이(띄어쓰기)에서만 줄을 바꾼다: 붙어 있는 글자 사이에
  /// 줄바꿈 금지 문자(U+2060)를 넣는다. 한글이 섞인 낱말에만 적용 (영어 · 일본어는 그대로).
  static String keepWords(String s) {
    // U+00A0(줄바꿈 없는 빈칸, 여행 대사 낱말 묶음 D-303)도 빈칸으로 본다: 옆에 U+2060 을 붙이지 않는다
    bool space(int x) => x == 0x20 || x == 0x0A || x == 0x2060 || x == 0xA0;
    bool hangul(int c) =>
        (c >= 0xAC00 && c <= 0xD7A3) || (c >= 0x3131 && c <= 0x318E);
    final b = StringBuffer();
    final runes = s.runes.toList();
    for (var i = 0; i < runes.length; i++) {
      final c = runes[i];
      // " · " 로 묶인 말(레벨업 · 출석 · 업적): 가운뎃점이 줄 맨 앞에 오지 않게 앞 낱말에 붙인다.
      // 점 뒤에서는 줄을 바꿀 수 있다 (D-108: 양쪽을 다 묶으면 좁은 칸에서 낱말 중간이 잘렸다)
      if (c == 0x20 && i + 1 < runes.length && runes[i + 1] == 0xB7) {
        b.write('\u00A0');
        continue;
      }
      // 짧은 꼬리(×5 · 3–5 · 10%)가 혼자 다음 줄로 넘어가지 않게 앞 낱말에 붙인다 (D-106)
      if (c == 0x20) {
        var j = i + 1;
        while (j < runes.length && runes[j] != 0x20 && runes[j] != 0x0A) {
          j++;
        }
        final tail = String.fromCharCodes(runes.sublist(i + 1, j));
        final end = j >= runes.length || runes[j] == 0x0A;
        if (tail.isNotEmpty &&
            tail.runes.length <= 3 &&
            (RegExp(r'^[×x+\-–~#%\d.,!?！？]+[%!?！？]?$').hasMatch(tail) ||
                // 문장 끝 한 글자 낱말('번!', '것.')도 앞 낱말과 함께 (D-108)
                (end && RegExp(r'^[가-힣][.!?！？]*$').hasMatch(tail)))) {
          // 꼬리 안('×'·'5', '3'·'–'·'5')에서도 줄이 바뀌지 않게
          b.write('\u00A0');
          b.write(tail.split('').join('\u2060'));
          i = j - 1;
          continue;
        }
      }
      b.writeCharCode(c);
      if (i + 1 < runes.length) {
        final n = runes[i + 1];
        if (!space(c) && !space(n) && (hangul(c) || hangul(n)))
          b.write('\u2060');
      }
    }
    return b.toString();
  }

  /// 토큰을 지운 순수 글자 (접근성 라벨, 길이 계산용).
  static String plain(String s) => s.replaceAll(_token, '').trim();

  @override
  Widget build(BuildContext context) {
    if (prose && maxLines == null && text.contains(' ') && text.length > 8) {
      return LayoutBuilder(
        builder: (context, c) {
          if (!c.maxWidth.isFinite) return _build(context, text);
          // 그리는 글꼴과 똑같이 잰다 (Text.rich 는 DefaultTextStyle 에 style 을 덧씌워 그린다)
          final st = DefaultTextStyle.of(context).style.merge(style);
          final scaler = MediaQuery.textScalerOf(context);
          // 보통 줄바꿈으로 몇 줄이 되는지: 그보다 줄이 늘면 칸이 넘칠 수 있어 줄 수는 그대로 두고 고르게만
          final natural = (TextPainter(
            text: TextSpan(
              text: keepWords(text.replaceAll(_token, '■■')),
              style: st,
            ),
            textDirection: TextDirection.ltr,
            textScaler: scaler,
          )..layout(maxWidth: c.maxWidth)).computeLineMetrics().length;
          var laid = proseLayout(text, st, c.maxWidth, scaler, margin: 0.9);
          if ('\n'.allMatches(laid).length + 1 > natural) {
            laid = proseLayout(
              text,
              st,
              c.maxWidth,
              scaler,
              compact: true,
              margin: 0.9,
            );
            if ('\n'.allMatches(laid).length + 1 > natural) laid = text;
          }
          return _build(context, laid);
        },
      );
    }
    return _build(context, text);
  }

  Widget _build(BuildContext context, String text) {
    final base = DefaultTextStyle.of(context).style.merge(style);
    final size = (base.fontSize ?? 14) * iconScale;
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in _token.allMatches(text)) {
      if (m.start > last) {
        var before = glue
            ? keepWords(text.substring(last, m.start))
            : text.substring(last, m.start);
        // 아이콘이 문장 끝('no [[energy]]!')이면 앞 낱말과 붙여 아이콘만 다음 줄로 가지 않게
        final after = m.end < text.length ? text[m.end] : '';
        if (before.endsWith(' ') &&
            (after.isEmpty || '!?！？.,。、'.contains(after))) {
          before = '${before.substring(0, before.length - 1)}\u00A0\u2060';
        }
        spans.add(TextSpan(text: before));
      }
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 1),
            child: ArtImage(resolve(m.group(1)!), size: size),
          ),
        ),
      );
      last = m.end;
    }
    if (last < text.length) {
      var rest = glue ? keepWords(text.substring(last)) : text.substring(last);
      // 아이콘 바로 뒤 문장부호('￼!')가 혼자 다음 줄로 가지 않게
      if (last > 0 && rest.isNotEmpty && '!?！？.,。、)）'.contains(rest[0])) {
        rest = '\u2060$rest';
      }
      spans.add(TextSpan(text: rest));
    }
    // 버튼 안에서 어두운 색을 직접 정한 글자는 버튼의 흰 글자용 테두리를 물려받지 않는다 (D-326)
    final smudge =
        style?.shadows == null &&
        (base.shadows?.isNotEmpty ?? false) &&
        (base.color ?? Colors.black).computeLuminance() < 0.45;
    return Text.rich(
      TextSpan(children: spans),
      style: smudge
          ? (style ?? const TextStyle()).copyWith(shadows: [])
          : style,
      textAlign: textAlign,
      maxLines: maxLines,
      semanticsLabel: plain(text),
    );
  }
}

/// 문구 자리표시자에 넣을 아이콘 토큰.
String itemToken(Chain c, int level) => '[[item:${c.name}:$level]]';
String friendToken(String id) => '[[friend:$id]]';
String decorToken(DecorDef d) => '[[decor:${d.id}]]';

/// 꾸미지 않은 장식 자리 표시. 프레임 그림(ui_frames: slot)이 오면 그 그림을 쓴다.
class SlotMarker extends StatelessWidget {
  const SlotMarker({
    super.key,
    required this.size,
    required this.locked,
    required this.affordable,
    required this.cost,
  });
  final double size;
  final bool locked;
  final bool affordable;
  final int cost;

  @override
  Widget build(BuildContext context) {
    final frame = Art.frame('slot');
    return Container(
      width: size,
      height: size,
      decoration: frame.available
          ? BoxDecoration(
              image: DecorationImage(
                image: AssetImage(frame.path),
                fit: BoxFit.contain,
              ),
            )
          : BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withValues(alpha: affordable ? 0.75 : 0.35),
              border: Border.all(color: Colors.white, width: 2),
            ),
      alignment: Alignment.center,
      child: locked
          ? ArtImage(Art.lock, size: size * 0.4)
          : Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ArtImage(
                  Art.icon(affordable ? 'sparkle' : 'decorate'),
                  size: size * 0.3,
                ),
                IconText(
                  '[[star]]$cost',
                  style: TextStyle(
                    fontSize: size * 0.2,
                    color: const Color(0xFF4A5A3A),
                  ),
                ),
              ],
            ),
    );
  }
}

/// 메뉴 · 버튼 오른쪽 위의 빨간 알림 점 (숫자가 있으면 숫자).
/// 알림 점: 빨간 동그라미가 2.4초마다 한 번 살짝 밝아지며 커진다 (D-080).
/// 빨간 점 · 판촉 딱지가 함께 쓰는 박자 (D-086): 모두 같은 시계에 맞춰 한꺼번에 움직인다.
class Pulse {
  static const int periodMs = 2400;

  /// 지금 시각 기준 주기 안 위치 (0~1). 새로 생긴 점도 다른 점과 박자가 같다.
  static double phase() =>
      (DateTime.now().millisecondsSinceEpoch % periodMs) / periodMs;

  /// 모든 점 · 딱지 · 빛줄기가 함께 듣는 시계 하나 (D-297).
  /// 전에는 하나하나가 자기 타이머로 매 프레임 다시 그려, 딱지가 많은 상점 스크롤이 버벅였다.
  /// 움직이는 때(주기 끝 25%)에만 알리고, 나머지 75% 동안은 조용하다.
  static final PulseClock clock = PulseClock();

  /// 창에 가려진 화면의 점 · 딱지는 쉰다 (D-403).
  static Listenable of(BuildContext context) =>
      TickerMode.valuesOf(context).enabled ? clock : kAlwaysDismissedAnimation;

  /// 콩닥 (두 번 짧게): 주기 끝 25% 안에서 0→1→0 두 번.
  static double beat(double v) {
    double bump(double a, double b) =>
        v < a || v > b ? 0 : sin((v - a) / (b - a) * pi);
    return max(bump(0.75, 0.84), 0.7 * bump(0.86, 0.95));
  }

  /// 판촉 딱지 빛줄기: 콩닥과 같은 때 (주기 끝 25%) 지나간다. 0~1, 그 밖은 -1.
  static double sweep(double v) => v < 0.75 ? -1 : (v - 0.75) / 0.25;
}

/// 천천히 숨 쉬는 것들이 함께 듣는 시계 하나 (D-403): 1.4초에 밝아지고 1.4초에 어두워진다.
class Breath extends ChangeNotifier {
  Breath._();
  static final Breath clock = Breath._();
  static const int _half = 1400;
  Ticker? _ticker;

  double get value {
    final k = DateTime.now().millisecondsSinceEpoch % (_half * 2) / _half;
    return k < 1 ? k : 2 - k;
  }

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    _ticker ??= Ticker((_) => notifyListeners(), debugLabel: 'Breath');
    if (!_ticker!.isActive) _ticker!.start();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _ticker?.stop();
  }
}

class PulseClock extends ChangeNotifier {
  Ticker? _ticker;
  double value = Pulse.phase();
  bool _resting = false;

  @override
  void addListener(VoidCallback listener) {
    super.addListener(listener);
    if (_ticker?.isActive ?? false) return;
    _ticker ??= Ticker(_tick, debugLabel: 'Pulse');
    _ticker!.start();
  }

  @override
  void removeListener(VoidCallback listener) {
    super.removeListener(listener);
    if (!hasListeners) _ticker?.stop();
  }

  void _tick(Duration _) {
    final v = Pulse.phase();
    if (v >= 0.75) {
      value = v;
      _resting = false;
      notifyListeners();
    } else if (!_resting) {
      // 쉬는 구간으로 들어갈 때 한 번만 (원래 모양으로 돌려놓기)
      value = v;
      _resting = true;
      notifyListeners();
    }
  }
}

class RedDot extends StatefulWidget {
  const RedDot({super.key, this.count});
  final int? count;

  /// 모든 빨간 점의 높이 (숫자가 있어도 없어도 같은 크기).
  static const double size = 20;

  @override
  State<RedDot> createState() => _RedDotState();
}

class _RedDotState extends State<RedDot> {
  @override
  Widget build(BuildContext context) {
    final n = widget.count;
    final text = n == null || n <= 0 ? null : (n > 99 ? '99+' : '$n');
    // 따로 그린다: 점이 콩닥여도 둘레(상점 카드 · 목록)는 다시 그리지 않는다
    return RepaintBoundary(
      child: ListenableBuilder(
        listenable: Pulse.of(context),
        builder: (_, _) {
          // 잘게 콩닥: 작게 (최대 +7%) 두 번
          final t = Pulse.beat(Pulse.clock.value);
          return Transform.scale(
            scale: 1 + 0.07 * t,
            child: Container(
              height: RedDot.size,
              constraints: const BoxConstraints(minWidth: RedDot.size),
              padding: EdgeInsets.symmetric(
                horizontal: text == null || text.length < 2 ? 0 : 4,
              ),
              decoration: BoxDecoration(
                color: Color.lerp(
                  const Color(0xFFE84A3C),
                  const Color(0xFFFF7A62),
                  t,
                ),
                borderRadius: BorderRadius.circular(RedDot.size / 2),
                border: Border.all(color: Colors.white, width: 2),
                boxShadow: const [
                  BoxShadow(
                    color: Color(0x44000000),
                    blurRadius: 2,
                    offset: Offset(0, 1),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: text == null
                  ? null
                  : Text(
                      text,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        height: 1,
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// 판촉 딱지 반짝임: 주기마다 흰 빛줄기가 한 번 지나간다 (D-080).
class Shine extends StatefulWidget {
  const Shine({super.key, required this.child});
  final Widget child;

  @override
  State<Shine> createState() => _ShineState();
}

class _ShineState extends State<Shine> {
  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: _ShineSweep(
      clock: Pulse.of(context),
      // 카드 내용은 한 번 그려 두고 빛줄기만 위에 얹는다
      child: RepaintBoundary(child: widget.child),
    ),
  );
}

/// 빨간 점이 콩닥일 때 같이 왼쪽 → 오른쪽으로 지나가는 빛줄기 (D-086).
/// 지나가는 때(25%)에만 덮개 층을 쓰고, 쉬는 동안에는 내용만 그린다 (D-403: 상점의 딱지 · 버튼마다
/// 쉬는 동안에도 층이 하나씩 있어 스크롤할 때마다 모두 다시 합쳤다). 내용은 새로 만들지 않는다 (D-297).
class _ShineSweep extends SingleChildRenderObjectWidget {
  const _ShineSweep({required this.clock, required super.child});
  final Listenable clock;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderShineSweep(clock);

  @override
  void updateRenderObject(BuildContext context, _RenderShineSweep r) =>
      r.clock = clock;
}

class _RenderShineSweep extends RenderProxyBox {
  _RenderShineSweep(this._clock);
  Listenable _clock;
  set clock(Listenable v) {
    if (identical(v, _clock)) return;
    if (attached) _clock.removeListener(markNeedsPaint);
    _clock = v;
    if (attached) _clock.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _clock.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _clock.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  bool get alwaysNeedsCompositing => child != null;

  @override
  ShaderMaskLayer? get layer => super.layer as ShaderMaskLayer?;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    final p = identical(_clock, Pulse.clock)
        ? Pulse.sweep(Pulse.clock.value)
        : -1.0;
    if (p < 0) {
      layer = null;
      context.paintChild(child!, offset);
      return;
    }
    final x = -1.5 + 3 * p;
    layer ??= ShaderMaskLayer();
    layer!
      ..shader = LinearGradient(
        begin: Alignment(x - 0.5, -0.3),
        end: Alignment(x + 0.5, 0.3),
        colors: const [Color(0x00FFFFFF), Color(0x99FFFFFF), Color(0x00FFFFFF)],
      ).createShader(Offset.zero & size)
      ..maskRect = offset & size
      ..blendMode = BlendMode.srcATop;
    context.pushLayer(layer!, super.paint, offset);
  }
}
