import 'dart:math';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show DebugCreator;

/// 둥근 테두리 상자의 모서리 검사 (D-366): 안에 든 그림이나 색이 모서리에서 테두리를 덮거나(덮음),
/// 안쪽 곡선보다 더 깎여 틈이 보이면(틈) 적어 준다.
///
/// `Container(border + borderRadius, clipBehavior)` 는 테두리 바깥 곡선으로 자르기 때문에, 꽉 찬 그림을 넣으면
/// 모서리에서 그림이 테두리를 먹는다 (그런 칸은 `RoundFrame` 을 쓴다). 안에 넣는 둥근 그림의 반지름은
/// 바깥 반지름 - 사이 거리(테두리 + 여백)여야 두 곡선이 나란하다 (어긋남).
List<String> cornerFaults(WidgetTester t) {
  final out = <String>{};
  void walk(RenderObject o) {
    if (_hidden(o)) return;
    if (o is RenderDecoratedBox &&
        o.position == DecorationPosition.background) {
      _check(o, out);
    }
    o.visitChildren(walk);
  }

  walk(t.binding.rootElement!.renderObject!);
  return out.toList();
}

bool _hidden(RenderObject o) =>
    (o is RenderOffstage && o.offstage) ||
    (o is RenderOpacity && o.opacity == 0);

void _check(RenderDecoratedBox box, Set<String> out) {
  final d = box.decoration;
  if (d is! BoxDecoration || d.border is! Border || !box.hasSize) return;
  if (d.shape == BoxShape.circle || d.borderRadius == null) return;
  final b = d.border! as Border, side = b.top;
  if (!b.isUniform || side.style == BorderStyle.none || side.color.a < 0.2) {
    return;
  }
  final w = side.width, size = box.size;
  final rr = d.borderRadius!
      .resolve(TextDirection.ltr)
      .toRRect(Offset.zero & size)
      .scaleRadii();
  if (w < 1 || size.width < 24 || size.height < 14) return;
  for (final (name, r, sx, sy) in [
    ('왼쪽 위', rr.tlRadiusX, 1, 1),
    ('오른쪽 위', rr.trRadiusX, -1, 1),
    ('왼쪽 아래', rr.blRadiusX, 1, -1),
    ('오른쪽 아래', rr.brRadiusX, -1, -1),
  ]) {
    if (r < 5) continue;
    final ri = max(0.0, r - w), k = 1 - sqrt1_2;
    Offset at(double v) =>
        Offset(sx > 0 ? v : size.width - v, sy > 0 ? v : size.height - v);
    // 대각선에서 테두리 한가운데 · 안쪽 곡선 바로 안
    final band = at((r * k + w + ri * k) / 2), inner = at(w + ri * k + 1.3);
    final over = _painted(box, box, band);
    if (over != null) {
      out.add('모서리 덮음($name): ${_what(box, r, w)} ← $over');
      return;
    }
    final off = _askew(box, box, r, sx, sy);
    if (off != null) {
      out.add('모서리 어긋남($name): ${_what(box, r, w)} ← $off');
      return;
    }
    final gap = _gap(box, box, inner, size.width - w * 2);
    if (gap != null) {
      out.add('모서리 틈($name): ${_what(box, r, w)} ← $gap');
      return;
    }
  }
}

String _what(RenderBox b, double r, double w) =>
    '${b.size.width.round()}x${b.size.height.round()} 반지름 ${r.toStringAsFixed(1)} 테두리 ${w.toStringAsFixed(1)} '
    '${_owner(b)}';

String _owner(RenderObject o) {
  final c = o.debugCreator;
  if (c is! DebugCreator) return '';
  final names = <String>[];
  c.element.visitAncestorElements((e) {
    final n = '${e.widget.runtimeType}';
    if (!RegExp(
      r'^(Container|DecoratedBox|Padding|Stack|Positioned|Column|Row|Center|Align|SizedBox|ConstrainedBox|ClipPath|'
      r'ClipRRect|LayoutBuilder|AnimatedBuilder|ListenableBuilder|Builder|Semantics|GestureDetector|RawGestureDetector|'
      r'Listener|MouseRegion|IgnorePointer|Opacity|Transform|Expanded|Flexible|Wrap|_.*Scope|RepaintBoundary)$',
    ).hasMatch(n)) {
      names.add(n);
    }
    return names.length < 3;
  });
  return names.join(' < ');
}

/// [p] (상자 [box] 기준) 를 칠하는 자손이 있으면 그 이름.
String? _painted(RenderBox box, RenderObject from, Offset p) {
  String? hit;
  from.visitChildren((c) {
    if (hit != null || _hidden(c)) return;
    if (c is RenderBox) {
      if (!c.hasSize) return;
      final q = _local(c, box, p);
      if (!_clipHas(c, q)) return;
      if ((Offset.zero & c.size).contains(q) &&
          _paints(c, q) &&
          _covers(c, box)) {
        hit =
            '${c.runtimeType} ${c.size.width.round()}x${c.size.height.round()}';
        return;
      }
    }
    hit = _painted(box, c, p);
  });
  return hit;
}

/// 모서리에 일부러 걸친 딱지 · 배지가 아니라, 상자를 채우는 것인가 (가로나 세로로 80% 넘게).
bool _covers(RenderBox c, RenderBox box) {
  final r = MatrixUtils.transformRect(
    c.getTransformTo(box),
    Offset.zero & c.size,
  );
  return r.width > box.size.width * 0.8 || r.height > box.size.height * 0.8;
}

/// 모서리에 바짝 붙은(8px 안) 둥근 그림의 곡선이 바깥 곡선과 나란하지 않은 것.
String? _askew(RenderBox box, RenderObject from, double r, int sx, int sy) {
  String? hit;
  from.visitChildren((c) {
    if (hit != null || _hidden(c)) return;
    if (c is RenderClipRRect && c.hasSize && _picture(c)) {
      final at = MatrixUtils.transformRect(
        c.getTransformTo(box),
        Offset.zero & c.size,
      );
      final gx = sx > 0 ? at.left : box.size.width - at.right;
      final gy = sy > 0 ? at.top : box.size.height - at.bottom;
      final own = c.borderRadius.resolve(TextDirection.ltr).topLeft.x;
      if (own > 0 && (gx - gy).abs() <= 1 && gx >= 1 && gx <= 8) {
        final want = max(0.0, r - gx);
        if ((own - want).abs() > 1.6) {
          hit =
              '그림 ${at.width.round()}x${at.height.round()} 반지름 '
              '${own.toStringAsFixed(1)} (맞는 값 ${want.toStringAsFixed(1)})';
          return;
        }
      }
    }
    hit = _askew(box, c, r, sx, sy);
  });
  return hit;
}

bool _picture(RenderObject o) {
  var yes = false;
  void walk(RenderObject c) {
    if (yes || _hidden(c)) return;
    if (c is RenderImage && c.fit == BoxFit.cover) yes = true;
    c.visitChildren(walk);
  }

  o.visitChildren(walk);
  return yes;
}

/// 폭을 꽉 채운 그림인데 안쪽 곡선보다 더 깎인 것.
String? _gap(RenderBox box, RenderObject from, Offset p, double full) {
  String? hit;
  from.visitChildren((c) {
    if (hit != null || _hidden(c)) return;
    if (c is RenderBox) {
      if (!c.hasSize || c.size.width < full - 1) return;
      final q = _local(c, box, p), inside = (Offset.zero & c.size).contains(q);
      if (!inside) return;
      if (c is RenderClipRRect && !_clipHas(c, q) && _fills(c)) {
        hit = '${c.runtimeType} ${c.borderRadius}';
        return;
      }
      if (c is RenderDecoratedBox && _solid(c.decoration) && !_paints(c, q)) {
        hit =
            '${c.runtimeType} ${(c.decoration as BoxDecoration).borderRadius}';
        return;
      }
    }
    hit = _gap(box, c, p, full);
  });
  return hit;
}

/// 이 안에 넓게 칠한 것이 있는가 (글만 든 것은 모서리가 보이지 않는다).
bool _fills(RenderObject o) {
  var yes = false;
  void walk(RenderObject c) {
    if (yes || _hidden(c)) return;
    if (c is RenderBox && c.hasSize && _paints(c, c.size.center(Offset.zero))) {
      yes = true;
      return;
    }
    c.visitChildren(walk);
  }

  o.visitChildren(walk);
  return yes;
}

Offset _local(RenderBox c, RenderBox box, Offset p) =>
    MatrixUtils.transformPoint(
      Matrix4.tryInvert(c.getTransformTo(box)) ?? Matrix4.identity(),
      p,
    );

bool _solid(Decoration d) =>
    d is BoxDecoration &&
    ((d.color?.a ?? 0) > 0.15 || d.gradient != null || d.image != null);

bool _paints(RenderBox c, Offset q) {
  if (c is RenderImage) return c.fit == BoxFit.cover || c.fit == BoxFit.fill;
  if (c is RenderDecoratedBox) {
    final d = c.decoration;
    return _solid(d) &&
        d.getClipPath(Offset.zero & c.size, TextDirection.ltr).contains(q);
  }
  if (c is RenderPhysicalShape) {
    return c.color.a > 0.15 && (c.clipper?.getClip(c.size).contains(q) ?? true);
  }
  if (c is RenderPhysicalModel) return c.color.a > 0.15;
  if ('${c.runtimeType}' == '_RenderColoredBox') {
    return ((c as dynamic).color as Color).a > 0.15;
  }
  if (c is RenderCustomPaint) {
    return '${c.painter.runtimeType}'.contains('LinearProgress');
  }
  return false;
}

bool _clipHas(RenderBox c, Offset q) {
  final all = Offset.zero & c.size;
  if (c is RenderClipRRect) {
    return c.borderRadius.resolve(TextDirection.ltr).toRRect(all).contains(q);
  }
  if (c is RenderClipPath)
    return c.clipper?.getClip(c.size).contains(q) ?? true;
  if (c is RenderClipOval) return (Path()..addOval(all)).contains(q);
  if (c is RenderClipRect)
    return (c.clipper?.getClip(c.size) ?? all).contains(q);
  return true;
}
