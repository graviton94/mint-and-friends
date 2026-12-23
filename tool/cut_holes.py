#!/usr/bin/env python3
"""그림 안쪽 구멍(손잡이 · 그네 · 물레 뒤처럼 막힌 곳)에 남은 흰 바탕을 투명하게 (D-335).

slice_sheet.py 는 바깥에서 이어진 흰색만 지운다. 안쪽 구멍은 꽃잎 · 눈과 색이 같아 자동으로 가릴 수 없으니,
눈으로 고른 점(x,y, 384 기준)을 준다.

  python3 tool/cut_holes.py <그림.webp> x,y [x,y ...] [--glow]

--glow: 바깥에 남은 크림색 빛 얼룩(등불 둘레)을 서서히 사라지게 한다.
"""
import sys

import numpy as np
from PIL import Image
from scipy import ndimage as nd


def cut(path, seeds, glow=False):
    im = Image.open(path).convert('RGBA')
    a = np.array(im).astype(float)
    k = im.width / 384
    rgb, al = a[..., :3], a[..., 3]
    lo, hi = rgb.min(2), rgb.max(2)
    white = (al > 60) & (lo >= 232) & (hi - lo <= 16)
    lab, _ = nd.label(white)
    hole = np.zeros(lo.shape, bool)
    for x, y in seeds:
        i = lab[int(y * k), int(x * k)]
        if i:
            hole |= lab == i
        else:
            print('흰 점이 아님', path, x, y)
    new = al.copy()
    out = rgb.copy()
    # 가장자리: 흰 바탕과 외곽선이 섞인 화소를 풀어 준다 (C = a·F + (1-a)·흰색)
    edge = nd.binary_dilation(hole, iterations=max(2, round(2 * k))) & ~hole & (al > 0)
    ink = nd.minimum_filter(lo, size=round(7 * k) | 1)
    warm = (rgb[..., 0] >= 240) & (rgb[..., 0] - rgb[..., 2] > 16)
    t = np.clip((255 - lo) / np.maximum(255 - ink, 60), 0, 1)
    ys, xs = np.where(edge & ~warm)
    for y, x in zip(ys, xs):
        v = t[y, x]
        if v < .97:
            new[y, x] = min(new[y, x], 255 * v)
            out[y, x] = np.clip((rgb[y, x] - (1 - v) * 255) / max(v, .15), 0, 255)
    new[hole] = 0
    # 빛 번짐: 투명한 곳과 이어진 크림색은 파란 값이 옅을수록 진하게 (흰색 → 투명)
    cream = (al > 0) & (rgb[..., 0] >= 246) & (rgb[..., 1] >= 222) & (rgb[..., 2] >= 120)
    if glow:
        cream &= rgb[..., 0] - rgb[..., 2] >= 5  # 눈(푸른 흰색)은 남긴다
    start = nd.binary_dilation(hole if not glow else (new < 8), iterations=2) & cream
    reach = nd.binary_propagation(start, mask=cream) if start.any() else start
    near = nd.distance_transform_edt(~(new < 8)) <= 16 * k
    g = reach & near & ~hole
    v = np.clip((255 - rgb[..., 2]) / 110, 0, 1)
    new[g] = np.minimum(new[g], 255 * v[g])
    un = np.clip((rgb - (1 - v[..., None]) * 255) / np.maximum(v[..., None], .2), 0, 255)
    out[g] = un[g]
    # 바닥 그림자: 바깥과 이어진 옅은 회색(아래쪽) → 검은색 반투명
    grey = (new > 60) & (hi - lo <= 12) & (lo >= 165)
    grey[: int(im.height * .55)] = False
    gs = nd.binary_dilation(new < 8, iterations=2) & grey
    if gs.any():
        sh = nd.binary_propagation(gs, mask=grey)
        sh &= nd.binary_opening(sh, iterations=1) | nd.binary_dilation(new < 8, iterations=1)
        out[sh] = (60, 40, 30)
        new[sh] = np.clip((255 - lo[sh]) * 1.15, 0, 90)
    res = np.dstack([out, new]).round().clip(0, 255).astype('uint8')
    Image.fromarray(res, 'RGBA').save(path, quality=94, method=6, alpha_quality=100)


if __name__ == '__main__':
    args = [x for x in sys.argv[1:] if x != '--glow']
    cut(args[0], [tuple(map(float, x.split(','))) for x in args[1:]], '--glow' in sys.argv)
