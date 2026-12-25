"""Jua 에 베트남어 글자를 넣는다 (D-400). 다른 언어와 같은 글씨로 보이게 Jua 자신의 글리프와
Jua 획 굵기의 둥근 선으로만 만든다. 이름에 쓸 수 있게 베트남어 글자 134자 가운데 없는 것을 모두 채운다.
python3 tool/font_vi.py <Jua.ttf (font_de_tr.py 를 거친 것)> <출력 .ttf>   (필요: fonttools, shapely)
차례: font_latin → font_jua_ssya → font_de_tr → font_vi.
Jua 는 SIL OFL 1.1 (예약 글꼴 이름 없음) — 수정본 배포 가능."""
import math
import sys
import unicodedata

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.recordingPen import DecomposingRecordingPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.ttLib import TTFont
from shapely.geometry import LineString
from shapely.geometry.polygon import orient

src, dst = sys.argv[1], sys.argv[2]
f = TTFont(src)
gs = f.getGlyphSet()
cmap = dict(f.getBestCmap())
glyf, hmtx = f['glyf'], f['hmtx']

GRAVE, ACUTE, CIRC, TILDE, BREVE = '\u0300', '\u0301', '\u0302', '\u0303', '\u0306'
HOOK, HORN, DOT = '\u0309', '\u031b', '\u0323'


def rec(ch):
    p = DecomposingRecordingPen(gs)
    gs[cmap[ord(ch)]].draw(p)
    return p.value


def bounds(v):
    p = BoundsPen(None)
    for op, a in v:
        getattr(p, op)(*a)
    return p.bounds


def contours(v):
    out, cur = [], []
    for op, a in v:
        cur.append((op, a))
        if op in ('closePath', 'endPath'):
            out.append(cur)
            cur = []
    return out


def placed(v, cx, cy, s=1.0, deg=0.0):
    x0, y0, x1, y1 = bounds(v)
    mx, my, a = (x0 + x1) / 2, (y0 + y1) / 2, math.radians(deg)
    m = (s * math.cos(a), s * math.sin(a), -s * math.sin(a), s * math.cos(a))
    out = DecomposingRecordingPen(None)
    t = TransformPen(out, (*m, cx - m[0] * mx - m[2] * my, cy - m[1] * mx - m[3] * my))
    for op, args in v:
        getattr(t, op)(*args)
    return out.value


def curve(points, n=20):
    """[시작, (제어1, 제어2, 끝), ...] 3차 곡선을 점들로."""
    out = [points[0]]
    for c1, c2, e in points[1:]:
        s = out[-1]
        for i in range(1, n + 1):
            t = i / n
            u = 1 - t
            out.append(tuple(
                u**3 * s[k] + 3 * u * u * t * c1[k] + 3 * u * t * t * c2[k] + t**3 * e[k]
                for k in (0, 1)))
    return out


def stroke(points, width):
    g = LineString(points).buffer(width / 2, quad_segs=10).simplify(0.8)
    g = orient(g, sign=-1)
    v = []
    for ring in (g.exterior, *g.interiors):
        pts = [(round(x), round(y)) for x, y in list(ring.coords)[:-1]]
        v.append(('moveTo', (pts[0],)))
        v += [('lineTo', (p,)) for p in pts[1:]]
        v.append(('closePath', ()))
    return v


QUOTE, WAVE, PERIOD = rec("'"), rec('~'), rec('.')

# 부호 하나. (cx, y) 는 부호 가운데, k 는 크기.
MARK = {
    ACUTE: lambda cx, y, k: placed(QUOTE, cx, y, 0.6 * k, -38),
    GRAVE: lambda cx, y, k: placed(QUOTE, cx, y, 0.6 * k, 38),
    TILDE: lambda cx, y, k: placed(WAVE, cx, y, 0.55 * k),
    HOOK: lambda cx, y, k: stroke(curve([
        (cx - 44 * k, y + 40 * k),
        ((cx - 34 * k, y + 78 * k), (cx + 48 * k, y + 78 * k), (cx + 44 * k, y + 30 * k)),
        ((cx + 40 * k, y - 4 * k), (cx + 2 * k, y - 6 * k), (cx + 2 * k, y - 52 * k)),
    ]), 58 * k),
    CIRC: lambda cx, y, k: stroke(
        [(cx - 84 * k, y - 34 * k), (cx, y + 38 * k), (cx + 84 * k, y - 34 * k)], 64 * k),
    BREVE: lambda cx, y, k: stroke(curve([
        (cx - 84 * k, y + 36 * k),
        ((cx - 70 * k, y - 48 * k), (cx + 70 * k, y - 48 * k), (cx + 84 * k, y + 36 * k)),
    ]), 64 * k),
}


def make(ch):
    base, *marks = unicodedata.normalize('NFD', ch)
    if ch in 'đĐ':
        return bar(ch)
    up = base.isupper()
    v = rec(base)
    x0, y0, x1, y1 = bounds(v)
    cx, width = (x0 + x1) / 2, hmtx[cmap[ord(base)]][0]
    over = [m for m in marks if m in MARK]
    if base == 'i' and over:  # 위 부호가 있으면 i 의 점을 뗀다
        cs = sorted(contours(v), key=lambda c: bounds(c)[1])
        v = [x for c in cs[:-1] for x in c]
        x0, y0, x1, y1 = bounds(v)
        cx = (x0 + x1) / 2
    if HORN in marks:
        hx, hy = (x1 - 52, y1 - 62) if base in 'uU' else (x1 - 78, y1 - 78)
        v += stroke(curve([
            (hx, hy), ((hx + 62, hy + 4), (hx + 112, hy + 34), (hx + 104, hy + 112))]), 66)
        width += 62
        cx -= 26  # 성조가 뿔에 닿지 않게
    if len(over) == 1:
        v += MARK[over[0]](cx, y1 + (145 if up else 125), 1.0)
    elif over:
        # 모자 · 반달 위의 성조: 물결은 위에, 나머지는 옆 위에 (줄 높이를 넘지 않게)
        hat, tone = sorted(over, key=lambda m: m not in (CIRC, BREVE))
        gap = 106 if up else 102
        if tone == TILDE:
            v += MARK[hat](cx, y1 + gap - 8, 0.86) + MARK[TILDE](cx, y1 + gap + 104, 0.8)
        elif hat == BREVE:
            v += MARK[hat](cx, y1 + gap - 2, 0.92) + MARK[tone](cx, y1 + gap + 104, 0.74)
        else:
            side = -1 if tone == GRAVE else 1  # 왼쪽으로 기운 성조는 왼쪽에
            v += MARK[hat](cx - 30 * side, y1 + gap, 0.92)
            v += MARK[tone](cx + 108 * side, y1 + gap + 72, 0.8)
    if DOT in marks:
        # y 는 꼬리가 왼쪽 아래로 내려가므로 점을 그 오른쪽에
        mid = (x0 + x1) / 2
        v += placed(PERIOD, x1 - 70, -78, 0.92) if base == 'y' else placed(PERIOD, mid, y0 - 92, 0.92)
    return shift(v, width)


def bar(ch):
    v = rec('d' if ch == 'đ' else 'D')
    x0, y0, x1, y1 = bounds(v)
    width = hmtx[cmap[ord('d' if ch == 'đ' else 'D')]][0]
    if ch == 'đ':
        v += stroke([(x1 - 205, y1 - 128), (x1 + 48, y1 - 128)], 66)
    else:
        v += stroke([(x0 - 34, (y0 + y1) / 2), (x0 + 250, (y0 + y1) / 2)], 80)
    return shift(v, width + (18 if ch == 'đ' else 34))


def shift(v, width):
    """왼쪽으로 삐져나온 만큼 밀고, 오른쪽도 닿지 않게 폭을 맞춘다."""
    x0, _, x1, _ = bounds(v)
    dx = max(0, round(16 - x0))
    out = DecomposingRecordingPen(None)
    t = TransformPen(out, (1, 0, 0, 1, dx, 0))
    for op, a in v:
        getattr(t, op)(*a)
    return out.value, max(width + dx, round(x1 + dx + 14))


letters = [unicodedata.normalize('NFC', b + h + t)
           for bases, hats in (('aA', ['', CIRC, BREVE]), ('eE', ['', CIRC]), ('oO', ['', CIRC, HORN]),
                               ('uU', ['', HORN]), ('iIyY', ['']))
           for b in bases for h in hats for t in ('', GRAVE, ACUTE, HOOK, TILDE, DOT)] + list('đĐ')
new = {ch: make(ch) for ch in letters if len(ch) == 1 and ord(ch) > 127 and (ord(ch) not in cmap)}
for ch, (value, width) in new.items():
    name = f'uni{ord(ch):04X}'
    pen = TTGlyphPen(None)
    for op, a in value:
        getattr(pen, op)(*a)
    glyf[name] = pen.glyph()
    glyf[name].recalcBounds(glyf)
    hmtx[name] = (width, glyf[name].xMin)
f.setGlyphOrder(list(glyf.glyphOrder))
for t in f['cmap'].tables:
    if t.isUnicode():
        for ch in new:
            t.cmap[ord(ch)] = f'uni{ord(ch):04X}'
if 'post' in f and f['post'].formatType == 2.0:
    f['post'].extraNames = []
    f['post'].mapping = {}
f.save(dst)
print('glyphs', len(new), ''.join(new), '→', dst)
