"""Jua 에 독일어 · 터키어 글자를 넣는다 (D-376). Jua 자신의 글리프를 줄이고 옮겨 만들고,
부품이 없는 ß 와 ğ 의 머리만 Jua 획 굵기의 둥근 선으로 긋는다.
python3 tool/font_de_tr.py <Jua.ttf (font_latin.py 를 거친 것)> <출력 .ttf>   (필요: fonttools, shapely)
Jua 는 SIL OFL 1.1 (예약 글꼴 이름 없음) — 수정본 배포 가능."""
import math
import sys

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
cmap = f.getBestCmap()
glyf, hmtx = f['glyf'], f['hmtx']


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


def moved(v, dx=0, dy=0, s=1.0, sx=None):
    out = DecomposingRecordingPen(None)
    t = TransformPen(out, (sx or s, 0, 0, s, dx, dy))
    for op, a in v:
        getattr(t, op)(*a)
    return out.value


def at(v, cx, cy, s=1.0):
    x0, y0, x1, y1 = bounds(v)
    return moved(v, cx - s * (x0 + x1) / 2, cy - s * (y0 + y1) / 2, s)


def bezier(points, n=24):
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
    """둥근 끝 선. 바깥 윤곽은 시계 방향 (트루타입)."""
    g = LineString(points).buffer(width / 2, quad_segs=12).simplify(0.8)
    g = orient(g, sign=-1)
    v = []
    for ring in (g.exterior, *g.interiors):
        pts = [(round(x), round(y)) for x, y in list(ring.coords)[:-1]]
        v.append(('moveTo', (pts[0],)))
        v += [('lineTo', (p,)) for p in pts[1:]]
        v.append(('closePath', ()))
    return v


def center(ch):
    x0, _, x1, _ = bounds(rec(ch))
    return (x0 + x1) / 2


def dotless(ch):
    cs = sorted(contours(rec(ch)), key=lambda c: bounds(c)[1])
    return [x for c in cs[:-1] for x in c]


def adv(ch):
    return hmtx[cmap[ord(ch)]][0]


def top(v):
    return bounds(v)[3]


DOT = rec('.')


def dieresis(ch):
    v, cx = rec(ch), center(ch)
    y = top(v) + (138 if ch.isupper() else 125)
    return v + at(DOT, cx - 72, y, 0.9) + at(DOT, cx + 72, y, 0.9)


def breve(ch):
    v, cx = rec(ch), center(ch)
    y = top(v) + (92 if ch.isupper() else 100)
    return v + stroke(bezier([(cx - 92, y + 62), ((cx - 78, y - 18), (cx + 78, y - 18), (cx + 92, y + 62))]), 78)


def cedilla(ch):
    v, cx = rec(ch), center(ch)
    b = bounds(v)[1]
    return v + stroke(bezier([(cx + 6, b + 30), ((cx + 4, b - 30), (cx + 70, b - 60), (cx + 40, b - 118)),
                              ((cx + 22, b - 150), (cx - 24, b - 150), (cx - 50, b - 138))]), 66)


def circumflex(ch, body=None):
    v, cx = body or rec(ch), center(ch)
    y = top(v) + 90
    return v + stroke([(cx - 88, y), (cx, y + 78), (cx + 88, y)], 70)


ESZETT = stroke(
    [(108, 62)]
    + bezier([(108, 470), ((108, 600), (180, 648), (276, 648)), ((376, 648), (438, 590), (430, 512)),
              ((424, 440), (366, 420), (318, 384)), ((440, 392), (516, 326), (512, 214)),
              ((508, 96), (404, 40), (286, 66))]),
    124)

quote = contours(rec('”'))
quote.sort(key=lambda c: bounds(c)[0])
one = quote[-1]                       # ” 의 오른쪽 하나 = ’
open_ = sorted(contours(rec('“')), key=lambda c: bounds(c)[0])[0]
qx0, qy0, qx1, qy1 = bounds(one)
low = bounds(rec(','))[1]
GAP = 150

new = {
    'ä': (dieresis('a'), adv('a')), 'ö': (dieresis('o'), adv('o')), 'ü': (dieresis('u'), adv('u')),
    'Ä': (dieresis('A'), adv('A')), 'Ö': (dieresis('O'), adv('O')), 'Ü': (dieresis('U'), adv('U')),
    'ß': (ESZETT, 610),
    'ğ': (breve('g'), adv('g')), 'Ğ': (breve('G'), adv('G')),
    'ş': (cedilla('s'), adv('s')), 'Ş': (cedilla('S'), adv('S')),
    'ç': (cedilla('c'), adv('c')), 'Ç': (cedilla('C'), adv('C')),
    'ı': (dotless('i'), adv('i')),
    'İ': (rec('I') + at(DOT, center('I'), top(rec('I')) + 118, 1.0), adv('I')),
    'î': (circumflex('i', dotless('i')), adv('i') + 60), 'û': (circumflex('u'), adv('u')),
    'Î': (circumflex('I'), adv('I')), 'Û': (circumflex('U'), adv('U')),
    '’': (moved(one, 48 - qx0), round(qx1 - qx0 + 96)),
    '‘': (moved(open_, 48 - bounds(open_)[0]), round(bounds(open_)[2] - bounds(open_)[0] + 96)),
    # Jua 의 “ ” 는 하나짜리라 둘로 늘린다
    '“': (moved(open_, 48 - bounds(open_)[0]) + moved(open_, 48 - bounds(open_)[0] + GAP), round(bounds(open_)[2] - bounds(open_)[0] + 96 + GAP)),
    '”': (moved(one, 48 - qx0) + moved(one, 48 - qx0 + GAP), round(qx1 - qx0 + 96 + GAP)),
    '„': (moved(one, 48 - qx0, low - qy0 - 30) + moved(one, 48 - qx0 + GAP, low - qy0 - 30), round(qx1 - qx0 + 96 + GAP)),
    '‚': (moved(one, 48 - qx0, low - qy0 - 30), round(qx1 - qx0 + 96)),
    '–': (stroke([(100, 402), (440, 402)], 120), 540),
}
new['î'] = (moved(new['î'][0], 30), new['î'][1])

for ch, (value, width) in new.items():
    name = cmap.get(ord(ch)) or f'uni{ord(ch):04X}'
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
            t.cmap[ord(ch)] = cmap.get(ord(ch)) or f'uni{ord(ch):04X}'
if 'post' in f and f['post'].formatType == 2.0:
    f['post'].extraNames = []
    f['post'].mapping = {}
f.save(dst)
print('glyphs', len(new), '→', dst)
