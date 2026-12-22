"""Jua (OFL, 예약 글꼴 이름 없음) 에 없는 글자 '쌰' 를 '싸' 의 ㅆ 과 '샤' 의 ㅑ 로 만들어 넣는다 (D-318).
페퍼의 "으쌰!" 한 글자만 다른 글꼴로 보이던 것을 고친다. 이미 있으면 아무것도 안 한다."""
import copy
from fontTools.ttLib import TTFont
from fontTools.ttLib.tables._g_l_y_f import GlyphCoordinates
from fontTools.ttLib.tables import ttProgram

P = 'assets/fonts/Jua.ttf'
f = TTFont(P)
cmap = f.getBestCmap()
if 0xC330 in cmap:
    raise SystemExit('이미 있음')
glyf = f['glyf']


def contour(ch, i, dx):
    g = glyf[cmap[ord(ch)]]
    xy, ends, flags = g.getCoordinates(glyf)
    s = ends[i - 1] + 1 if i else 0
    return [(x + dx, y) for x, y in xy[s:ends[i] + 1]], list(flags[s:ends[i] + 1])


a, af = contour('싸', 0, 0)
b, bf = contour('샤', 0, 40)
g = copy.deepcopy(glyf[cmap[ord('싸')]])
g.coordinates = GlyphCoordinates(a + b)
g.flags = bytearray(af + bf)
g.endPtsOfContours = [len(a) - 1, len(a) + len(b) - 1]
g.numberOfContours = 2
g.program = ttProgram.Program()
g.program.fromBytecode(b'')
name = 'uniC330'
f.setGlyphOrder(f.getGlyphOrder() + [name])
glyf.glyphs[name] = g
g.recalcBounds(glyf)
f['hmtx'][name] = (850, g.xMin)
for t in f['cmap'].tables:
    if t.isUnicode():
        t.cmap[0xC330] = name
f['maxp'].numGlyphs = len(f.getGlyphOrder())
if 'DSIG' in f:
    del f['DSIG']  # 고친 글꼴에는 예전 서명이 맞지 않는다
f.save(P)
print('쌰 추가')
