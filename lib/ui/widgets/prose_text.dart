import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../theme.dart';
import 'icon_text.dart';

/// 이야기 · 편지 · 공지 본문 (D-125, 사용자 규칙):
/// ① 문장이 끝나면(. ! ? … 。 ！ ？) 줄을 바꾼다.
/// ② 한 문장이 한 줄을 넘으면 낱말 단위로 줄 길이를 고르게 나눈다 (마지막 줄에 '거야.' 한 낱말만 넘어가지 않게).
/// 빈칸이 없는 일본어 문장은 ①만 (낱말 묶음 줄바꿈은 L10n 이 이미 한다).
/// 계산이 빗나가 한 줄을 넘어도 한국어 낱말 가운데서 끊기지 않게 낱말 묶음(glue)은 켜 둔다.
class ProseText extends StatelessWidget {
  const ProseText(
    this.text, {
    super.key,
    required this.style,
    this.textAlign = TextAlign.start,
    this.compact = false,
  });
  final String text;
  final TextStyle style;
  final TextAlign textAlign;

  /// 문장마다 줄을 바꾸지 않는다: 넘칠 때만 고르게 나눈다 (짧은 한마디 말풍선, D-369).
  final bool compact;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final scaler = MediaQuery.textScalerOf(context);
      // 잰 글꼴과 그리는 글꼴이 같아야 계산한 줄이 그대로 나온다
      final st = appFontStyle(DefaultTextStyle.of(context).style.merge(style));
      final laid = c.maxWidth.isFinite
          ? proseLayout(text, st, c.maxWidth, scaler, compact: compact)
          : compact
          ? text
          : splitSentences(text);
      return IconText(laid, style: st, textAlign: textAlign, prose: false);
    },
  );
}

/// ① 문장 끝 뒤 빈칸을 줄바꿈으로. 'Lv.3' · '2.5' 처럼 빈칸 없는 점은 그대로.
/// 다음 말이 소문자 · 숫자로 이어지면('is… next', 'Lv. 3', '¡pop! al') 한 문장으로 본다.
/// 일본어(。！？)는 빈칸이 없어도 문장 끝에서 바꾼다. 「…。」と 처럼 따옴표 안 끝은 그대로.
String splitSentences(String s) => s
    .replaceAllMapped(
      RegExp(r'([.!?…]+["”’」』)）]?)[ \t]+(?=[^\s\p{Ll}\d])', unicode: true),
      (m) => '${m[1]}\n',
    )
    .replaceAllMapped(
      RegExp(r'([。！？]+)[ \t]*(?=[^\s」』）。！？])'),
      (m) => '${m[1]}\n',
    )
    .replaceAll(RegExp(r'\n{3,}'), '\n\n');

/// ①을 한 뒤 각 줄을 폭 [maxWidth] 안에서 고르게 나눈다.
String proseLayout(
  String s,
  TextStyle style,
  double maxWidth,
  TextScaler scaler, {
  bool compact = false,
  double margin = 0.96,
}) {
  final limit = maxWidth * margin; // 글자 계산 오차 여유
  double width(String t) {
    final tp = TextPainter(
      text: TextSpan(
        // 아이콘 토큰은 넉넉하게 글자 둘 폭으로 잰다 (실제 그림은 글자 하나 반쯤)
        text: t.replaceAll(RegExp(r'\[\[[a-z_0-9:]+\]\]'), '■■'),
        style: style,
      ),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    return tp.width;
  }

  final out = <String>[];
  // compact: 줄 수를 늘리지 않는다 (높이가 정해진 칸 · 짧은 안내). 문장 나누기 · 한 줄 더 쓰기를 하지 않는다
  for (final line in (compact ? s : splitSentences(s)).split('\n')) {
    final words = line.split(' ').where((w) => w.isNotEmpty).toList();
    if (words.length < 3 || width(line) <= limit) {
      out.add(line);
      continue;
    }
    out.add(_balance(words, width, limit, compact: compact).join('\n'));
  }
  return out.join('\n');
}

/// 뒷말을 꾸미는 말로 줄이 끝나면 어색하다: 한 글자 꾸밈말(잘 못 해서 · 꼭 같이 · 한 번 · 빈 지도 · 알 수)과
/// '…의'(모두의 꽃 · 정원사의 일기). '심던 날 · 잃었을 때'처럼 앞말에 붙는 한 글자는 해당하지 않는다.
const _modifiers = {
  '잘',
  '못',
  '안',
  '꼭',
  '더',
  '또',
  '좀',
  '참',
  '한',
  '두',
  '세',
  '네',
  '새',
  '첫',
  '각',
  '매',
  '이',
  '그',
  '저',
  '온',
  '딱',
  '푹',
  '쭉',
  '확',
  '늘',
  '곧',
  '막',
  '다',
  '빈',
  '큰',
  '알',
  '할',
  '볼',
  '갈',
  '될',
  '올',
  '줄',
  '쓸',
  '살',
  '먹',
  '찾을',
  '피울',
  '덜',
  '가장',
  '제일',
  '가꿀',
  '심을',
  '만날',
};
bool _dangles(String w) =>
    _modifiers.contains(w) || (w.length >= 2 && w.endsWith('의'));

/// 위에서부터 [cap] 폭까지 채우는 나눔.
List<String> _greedy(
  List<String> words,
  List<double> w,
  double space,
  double cap,
) {
  final g = <String>[];
  var cur = <String>[];
  var cw = 0.0;
  for (var k = 0; k < words.length; k++) {
    final add = cur.isEmpty ? w[k] : cw + space + w[k];
    if (cur.isNotEmpty && add > cap) {
      g.add(cur.join(' '));
      cur = [];
      cw = w[k];
    } else {
      cw = add;
    }
    cur.add(words[k]);
  }
  g.add(cur.join(' '));
  return g;
}

/// 낱말들을 폭 [limit] 안의 가장 적은 줄 수로, 줄 길이가 고르게 나눈다 (동적 계획법).
/// 마지막 줄에 낱말 하나만 남는 나눔은 피한다.
/// 낱말이 아주 많거나(긴 공지) 한 낱말이 폭보다 넓으면 그냥 위에서부터 채운다.
List<String> _balance(
  List<String> words,
  double Function(String) width,
  double limit, {
  bool compact = false,
}) {
  final n = words.length;
  final space = width('a b') - width('ab');
  final w = [for (final x in words) width(x)];
  if (n > 60 || w.any((x) => x > limit)) {
    return _greedy(words, w, space, limit);
  }
  final pre = List<double>.filled(n + 1, 0);
  for (var k = 0; k < n; k++) {
    pre[k + 1] = pre[k] + w[k];
  }
  double span(int i, int j) => pre[j] - pre[i] + space * (j - i - 1);

  // 줄 수 = 위에서부터 채울 때의 줄 수 (가장 적은 줄 수). 그 줄 수로 꾸미는 말이 줄 끝에 남거나
  // 마지막 줄이 낱말 하나뿐이면 한 줄 더 써서 다시 나눈다 (D-138: '당신은 이 / 정원을').
  // 줄바꿈 없는 빈칸(U+00A0)으로 묶은 말('챙겨 올게!')은 낱말 둘로 본다
  bool bad(List<String> ls) =>
      (n > 2 && !ls.last.contains(RegExp('[ \u00a0]'))) ||
      ls.take(ls.length - 1).any((l) => _dangles(l.split(' ').last));
  final lines = _greedy(words, w, space, limit).length;
  final first = _solve(words, w, space, limit, lines, span);
  if (first == null) return _greedy(words, w, space, limit);
  if (!compact && bad(first) && lines < n) {
    final more = _solve(words, w, space, limit, lines + 1, span);
    if (more != null && !bad(more)) return more;
  }
  return first;
}

List<String>? _solve(
  List<String> words,
  List<double> w,
  double space,
  double limit,
  int lines,
  double Function(int, int) span,
) {
  final n = words.length;
  const inf = double.infinity;
  final best = List.generate(lines + 1, (_) => List.filled(n + 1, inf));
  final cut = List.generate(lines + 1, (_) => List.filled(n + 1, -1));
  best[0][0] = 0;
  for (var k = 1; k <= lines; k++) {
    for (var i = 1; i <= n; i++) {
      for (var j = i - 1; j >= k - 1; j--) {
        final sw = span(j, i);
        if (sw > limit) break;
        if (best[k - 1][j] == inf) continue;
        // 마지막 줄이 낱말 하나면 크게 손해 (다른 나눔이 있으면 그쪽)
        final orphan = k == lines && i == n && i - j == 1 && n > 2;
        // 줄이 '잘 · 꼭 · 한' 같은 꾸미는 말로 끝나면 뒷말과 떨어져 어색하다
        final dangle = i < n && _dangles(words[i - 1]);
        final cost =
            max(best[k - 1][j], sw) +
            (orphan ? limit : 0) +
            (dangle ? limit * 0.2 : 0);
        if (cost < best[k][i]) {
          best[k][i] = cost;
          cut[k][i] = j;
        }
      }
    }
  }
  if (best[lines][n] == inf) return null;
  // 고르게 나눈 결과의 가장 긴 줄보다 조금 넉넉하게 위에서부터 채워 본다:
  // 같은 줄 수이고 마지막 줄이 낱말 하나가 아니면, 윗줄이 긴 쪽이 읽기 자연스럽다.
  if (lines > 1) {
    final g = _greedy(words, w, space, min(limit, best[lines][n] * 1.12));
    if (g.length == lines &&
        (n <= 2 || g.last.contains(' ')) &&
        !g.take(g.length - 1).any((l) => _dangles(l.split(' ').last))) {
      return g;
    }
  }
  final out = <String>[];
  var i = n;
  for (var k = lines; k >= 1; k--) {
    final j = cut[k][i];
    out.insert(0, words.sublist(j, i).join(' '));
    i = j;
  }
  return out;
}
