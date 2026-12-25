#!/usr/bin/env python3
"""온천 영상의 제목 그림 (독일어 · 터키어): 영어 제목 그림과 같은 모양 · 비율로 만든다.

  python3 tool/promo/onsen/title.py de tr

글자는 DynaPuff(OFL) 를 도톰하게 부풀려 노란 광택을 주고, 새싹 · 눈꽃 · 유자 · 벚꽃은
영어 그림(source/illustrated-title/en.png)에서 그대로 오려 쓴다. 결과: docs/store/videos/Onsen/title/<언어>.png
"""
import os, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from fontTools.ttLib import TTFont
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ONSEN = os.path.join(HERE, '../../../docs/store/videos/Onsen')
# 게임 속 이벤트 이름(event.name.onsen)을 두 줄로
LINES = {'de': ['Winter-Teefest', 'im Onsen'], 'tr': ['Karlı Kaplıca', 'Çay Partisi']}
BROWN = (86, 23, 4)
W, H = 1899, 828
TALL = 1.28
FILES = [os.path.join(HERE, 'fonts', f'DynaPuff-Bold-{k}.ttf') for k in ('latin', 'latin-ext')]
MAPS = [set(TTFont(f).getBestCmap()) for f in FILES]


def glyph(c, size):
    k = next(i for i, m in enumerate(MAPS) if ord(c) in m)
    return ImageFont.truetype(FILES[k], size)


def disk(r):
    y, x = np.ogrid[-r:r + 1, -r:r + 1]
    return x * x + y * y <= r * r


def grow(m, r):
    return nd.distance_transform_edt(~m) <= r


def ornaments():
    """영어 그림에서 갈색 바탕을 뺀 조각들."""
    a = np.asarray(Image.open(f'{ONSEN}/source/illustrated-title/en.png').convert('RGBA')).astype(int)
    rgb, al = a[..., :3], a[..., 3]
    lum = rgb.sum(2)
    brown = (np.abs(rgb - np.array(BROWN)).sum(2) < 60) | (al < 128)
    lab, n = nd.label(nd.binary_opening(~brown, disk(2)))
    box = nd.find_objects(lab)
    def take(x0, y0, x1, y1, ok):
        m = np.zeros(lab.shape, bool)
        for i, b in enumerate(box, 1):
            cy, cx = (b[0].start + b[0].stop) / 2, (b[1].start + b[1].stop) / 2
            if x0 < cx < x1 and y0 < cy < y1:
                p = rgb[lab == i].mean(0)
                if (lab == i).sum() > 60 and ok(p): m |= lab == i
        m = nd.binary_fill_holes(nd.binary_closing(np.pad(m, 40), disk(14)))[40:-40, 40:-40]
        ys, xs = np.where(grow(m, 2))
        y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
        out = a[y0:y1, x0:x1].astype('uint8').copy()
        soft = nd.gaussian_filter(grow(m, 1)[y0:y1, x0:x1].astype(float), .8)
        out[..., 3] = (np.clip(soft * 1.1, 0, 1) * 255).astype('uint8')
        return Image.fromarray(out)
    leaf = take(60, 0, 340, 250, lambda p: p[1] > p[0] and p[2] < 120)
    snow = take(300, 0, 520, 260, lambda p: p[2] > 190)
    yuzu = take(1480, 480, 1899, 828, lambda p: True)
    return leaf, snow, yuzu


def word(line, size, seed):
    """한 줄의 글자 그림자(마스크)들: 글자마다 크기 · 기울기 · 높이가 조금씩 다르다."""
    rng = np.random.RandomState(seed)
    x, out = 60, []
    for i, c in enumerate(line):
        if c == ' ':
            x += size * .17; continue
        s = int(size * (1.12 if i == 0 or line[i - 1] in ' -' else 1.0) * rng.uniform(.98, 1.04))
        f = glyph(c, s)
        im = Image.new('L', (s * 2, s * 2)); d = ImageDraw.Draw(im)
        d.text((s * .4, s * 1.4), c, font=f, fill=255, anchor='ls')
        im = im.rotate(rng.uniform(-4, 4), Image.BICUBIC, center=(s * .7, s))
        # 영어 그림처럼 길쭉하고 통통하게: 세로로 늘리고 획을 부풀린다
        im = im.resize((im.width, int(im.height * TALL)), Image.BICUBIC)
        m = grow(np.asarray(im) > 127, max(2, size // 28))
        xs = np.where(m.any(0))[0]
        out.append((m[:, xs.min():xs.max() + 1], x, int(-s * 1.4 * TALL + rng.uniform(-6, 6))))
        x += xs.max() - xs.min() + 1 + size * .04
    return out, int(x)


def puff(m):
    """도톰한 노란 글자: 아래쪽은 짙게, 왼쪽 위에 흰 광택 점."""
    h, w = m.shape
    dist = nd.distance_transform_edt(m)
    r = np.percentile(dist[m], 97)
    z = nd.gaussian_filter(np.sqrt(np.clip(1 - (1 - np.clip(dist / r, 0, 1)) ** 2, 0, 1)) * r, 2.5)
    gy, gx = np.gradient(z)
    light = np.clip(-(gx * -.45 + gy * -.9), -1.2, 1.2) * -1
    base = np.array([253, 218, 78.]); hi = np.array([255, 236, 132.]); lo = np.array([246, 190, 40.])
    t = light[..., None]
    col = base + (hi - base) * np.clip(t, 0, 1) + (lo - base) * np.clip(-t, 0, 1) * .45
    im = Image.fromarray(np.dstack([col, m * 255]).clip(0, 255).astype('uint8'), 'RGBA')
    # 광택: 획의 왼쪽 위 끝마다 길쭉한 점 하나와 작은 점 하나
    d = ImageDraw.Draw(im)
    gl = Image.new('RGBA', im.size); g = ImageDraw.Draw(gl)
    inner = dist > r * .42
    lab, n = nd.label(nd.binary_opening(inner, disk(3)))
    ys, xs = np.where(inner)
    if len(ys):
        spots = []
        for k in np.argsort(ys * 1.0 + xs * .35):
            y, x = ys[k], xs[k]
            if all(abs(x - q[0]) > r * 2.6 for q in spots): spots.append((x, y))
            if len(spots) == 2 or y > h * .45: break
        for (x, y) in spots:
            e = Image.new('L', (int(r * 2), int(r * 2))); ed = ImageDraw.Draw(e); c = r
            ed.ellipse((c - r * .42, c - r * .2, c + r * .42, c + r * .2), fill=245)
            e = e.rotate(38, Image.BICUBIC)
            gl.paste((255, 255, 255, 255), (int(x - r * .9), int(y - r * .75)), e)
            q = r * .13
            g.ellipse((x - r * .62 - q, y + r * .62 - q, x - r * .62 + q, y + r * .62 + q), fill=(255, 255, 255, 235))
    a = np.asarray(gl).copy(); a[..., 3] = np.minimum(a[..., 3], (nd.binary_erosion(m, disk(4)) * 255)).astype('uint8')
    im.alpha_composite(Image.fromarray(a))
    al = nd.gaussian_filter(m.astype(float), .9); o = np.asarray(im).copy(); o[..., 3] = (al * 255).astype('uint8')
    o[~m, :3] = (200, 150, 40)
    return Image.fromarray(o)


def make(lang):
    lines = LINES[lang]
    leaf, snow, yuzu = ornaments()
    size = [300, 300]
    for k in range(2):  # 폭에 맞춘다: 첫 줄은 넓게, 둘째 줄은 좁게 (영어 그림의 비율)
        lim = 1640 if k == 0 else 1150
        while word(lines[k], size[k], k)[1] - 60 > lim: size[k] -= 3
    size[1] = min(size[1], int(size[0] * 1.12))
    can = Image.new('RGBA', (2300, 1400)); solid = np.zeros((1400, 2300), bool)
    base = [560, 560 + int(size[1] * 1.27)]
    ends = []
    for k in range(2):
        gs, w = word(lines[k], size[k], k); x0 = 1150 - w // 2 - (60 if k else 0)
        for m, x, y in gs:
            p = puff(m); u = (x + m.shape[1] / 2 - w / 2) / (w / 2)
            px, py = int(x0 + x), int(base[k] + y + 16 * u * u)
            can.alpha_composite(p, (px, py)); solid[py:py + m.shape[0], px:px + m.shape[1]] |= m
        xs = np.where(solid[base[k] - size[k] // 2:base[k]].any(0))[0]; ends.append((xs.min(), xs.max()))
    def orn(im, x, y, wid):
        im = im.resize((wid, round(im.height * wid / im.width)), Image.LANCZOS)
        can.alpha_composite(im, (int(x), int(y))); m = np.asarray(im)[..., 3] > 127
        solid[int(y):int(y) + m.shape[0], int(x):int(x) + m.shape[1]] |= m
    first = np.where(solid[:, ends[0][0]:ends[0][0] + 420].any(1))[0].min()
    orn(leaf, ends[0][0] - 6, first - 150, 200)
    orn(snow, ends[0][0] + 222, first - 172, 160)
    xs = np.where(solid[base[1] - size[1]:base[1] + 60].any(0))[0]
    orn(yuzu, ends[1][1] + 6, base[1] - 170, 270)
    edge = grow(solid, 34); edge = nd.binary_closing(edge, disk(24)); edge = nd.binary_fill_holes(edge)
    al = nd.gaussian_filter(edge.astype(float), 1.0)
    back = np.zeros((1400, 2300, 4), 'uint8'); back[..., :3] = BROWN; back[..., 3] = (al * 255).astype('uint8')
    out = Image.fromarray(back); out.alpha_composite(can); out = out.crop(out.getchannel('A').getbbox())
    k = min(W / out.width, H / out.height)
    out = out.resize((round(out.width * k), round(out.height * k)), Image.LANCZOS)
    fin = Image.new('RGBA', (W, H)); fin.alpha_composite(out, ((W - out.width) // 2, (H - out.height) // 2))
    os.makedirs(f'{ONSEN}/title', exist_ok=True); fin.save(f'{ONSEN}/title/{lang}.png', optimize=True)
    print(lang, out.size, size)


if __name__ == '__main__':
    for l in sys.argv[1:] or LINES: make(l)
