#!/usr/bin/env python3
"""그림 가장자리의 흰 테 · 점선 노이즈를 푼다 (D-371). 그림 내용은 그대로, 바깥 4픽셀 안쪽만 만진다.

흰 바탕에서 오려 낸 그림은 외곽선이 흰색과 섞인 1~2픽셀이 불투명하게 남아, 어두운 정원 위에서 옅은 점선으로 보인다.
섞인 색 C = t·외곽선 + (1-t)·흰색 에서 t 를 되찾아 투명도로 바꾸고 색은 외곽선 색으로 되돌린다.
외곽선이 어두운 곳만 고친다. 외곽선이 없는 빛 · 눈 · 구름은 건드리지 않는다 (불티 · 김처럼 바탕이 비치면 --glow).

  python3 tool/defringe.py [--from <커밋>] [--glow] [--specks] <그림.webp ...>     # --from: 압축 전 그림이 그 커밋 앞에 있으면 거기서 다시 만든다
"""
import io
import os
import subprocess
import sys
from multiprocessing import Pool

import numpy as np
from PIL import Image
from scipy import ndimage as nd

INK = 110  # 이보다 어두우면 외곽선
FINE = ('icons', 'badges')


def defringe(im: Image.Image) -> Image.Image:
    a = np.array(im.convert('RGBA')).astype(np.float32)
    rgb, al = a[..., :3], a[..., 3]
    out = al < 8
    if out.mean() < .02:
        return im
    k = im.width / 512
    band = max(3.0, 4 * k)
    reach = max(4.0, 5 * k)
    # 그림 밖(캔버스 끝)도 바깥으로 친다
    d = nd.distance_transform_edt(np.pad(~out, 1))[1:-1, 1:-1]
    ink = (al > 200) & (rgb.max(-1) < INK + 40) & (rgb.mean(-1) < INK)
    di, idx = nd.distance_transform_edt(~ink, return_indices=True)
    f = rgb[idx[0], idx[1]]
    # 외곽선 안쪽에서 가장 진한 색: 가장자리 외곽선 화소는 이미 조금 섞여 있다
    dark = nd.minimum_filter(np.where(ink, rgb.mean(-1), 999), size=2 * int(round(2 * k + 1)) + 1)
    f = f * np.clip(dark[idx[0], idx[1]] / np.maximum(f.mean(-1), 1), .3, 1)[..., None]
    w = 255 - f
    t = ((255 - rgb) * w).sum(-1) / np.maximum((w * w).sum(-1), 1)
    off = np.abs(rgb - (255 - t[..., None] * w)).max(-1)  # 흰색-외곽선 사이 색이 아니면 그림의 색
    hit = (~out) & (d <= band) & (di <= reach) & (d < d[idx[0], idx[1]] + .01) & (off < 38) & (t < .98)
    t = np.clip(t, 0, 1)
    new = al.copy()
    new[hit] = al[hit] * t[hit]
    col = rgb.copy()
    col[hit] = f[hit]
    new[new < 6] = 0
    # 떨어진 흰 점
    lab, n = nd.label(new > 0, np.ones((3, 3)))
    if n > 1:
        size = nd.sum(new > 0, lab, range(1, n + 1))
        lum = nd.mean(col.min(-1), lab, range(1, n + 1))
        bad = np.zeros(n + 1, bool)
        bad[1:] = (size < 24 * k * k) & (lum > 190)
        new[bad[lab]] = 0
    # 투명한 곳의 색도 옆 색으로: 압축할 때 흰색이 다시 번지지 않게
    solid = new > 0
    _, j = nd.distance_transform_edt(~solid, return_indices=True)
    col = np.where(solid[..., None], col, col[j[0], j[1]])
    return Image.fromarray(np.dstack([col, new]).round().clip(0, 255).astype(np.uint8), 'RGBA')


def glow(im: Image.Image) -> Image.Image:
    """외곽선 없는 빛 · 김 · 바닥 (--glow): 바깥과 이어진 흰 테를 서서히 사라지게. 색이 진한 곳은 그대로."""
    a = np.array(im.convert('RGBA')).astype(np.float32)
    rgb, al = a[..., :3], a[..., 3]
    k = im.width / 384
    out = al < 8
    light = ~out & (rgb.max(-1) >= 205) & (rgb.min(-1) >= 120)
    near = nd.distance_transform_edt(np.pad(~out, 1))[1:-1, 1:-1]
    reach = nd.binary_propagation(light & (near <= 2.5), mask=light) & (near <= 26 * k)
    f = nd.gaussian_filter(rgb.min(-1) * al, 1.0) / np.maximum(nd.gaussian_filter(al, 1.0), 1)
    v = np.clip((250 - f) / 95, 0, 1)
    x = np.clip((near - 1) / (13 * k), 0, 1)
    t = np.maximum(v * np.clip((near - .4) / 1.6, 0, 1), x * x * (3 - 2 * x))
    new, col = al.copy(), rgb.copy()
    new[reach] = al[reach] * t[reach]
    u = np.clip((rgb - (1 - v[..., None]) * 255) / np.maximum(v[..., None], .25), 0, 255)
    m = np.where(v > x, 1.0, 0.0)[..., None]
    col[reach] = (u * m + rgb * (1 - m))[reach]
    new[new < 6] = 0
    return Image.fromarray(np.dstack([col, new]).round().clip(0, 255).astype(np.uint8), 'RGBA')


def specks(im: Image.Image) -> Image.Image:
    """외곽선에 박힌 한두 화소짜리 흰 점 (--specks): 바깥 가까이, 둘레가 거의 외곽선인 점만 옆 외곽선처럼."""
    a = np.array(im.convert('RGBA')).astype(np.float32)
    al = a[..., 3]
    k = (im.width / 384) ** 2
    lab, n = nd.label((al > 40) & (a[..., :3].min(-1) > 120), np.ones((3, 3)))
    out = nd.binary_dilation(al < 40, iterations=5)
    for i, sl in enumerate(nd.find_objects(lab), 1):
        if (lab[sl] == i).sum() > 20 * k:
            continue
        box = tuple(slice(max(0, q.start - 4), q.stop + 4) for q in sl)
        z, p = lab[box] == i, a[box]
        ring = nd.binary_dilation(z, iterations=2) & ~z
        ink = ring & (p[..., :3].mean(-1) < INK) & (p[..., 3] > 40)
        if not (out[box] & z).any() or not ink.any() or (ink | ring & (p[..., 3] < 40)).sum() < .8 * ring.sum():
            continue
        z = nd.binary_dilation(z) & (p[..., :3].mean(-1) >= 70)
        p[z] = np.append(p[ink][:, :3].mean(0), 255 * ink.sum() / ring.sum())
    return Image.fromarray(a.round().clip(0, 255).astype(np.uint8), 'RGBA')


def source(p, base):
    """압축하기 전 그림 (그 뒤로 바뀌지 않았을 때만)."""
    if base:
        def blob(rev):
            r = subprocess.run(['git', 'rev-parse', f'{rev}:{p}'], capture_output=True, text=True)
            return r.stdout.strip() if r.returncode == 0 else None
        old, was = blob(base + '^'), blob(base)
        if old and was and old != was and was == blob('HEAD'):
            im = Image.open(io.BytesIO(subprocess.run(['git', 'cat-file', 'blob', old], capture_output=True).stdout))
            if im.size == Image.open(p).size:
                return im
    return Image.open(p)


def run(arg):
    p, base, dst, soft, dots = arg
    before = os.path.getsize(p)
    im = source(p, base)
    if 'A' not in im.getbands() and 'transparency' not in im.info:
        return before, before
    fine = os.path.basename(os.path.dirname(p)) in FINE
    b = io.BytesIO()
    im = defringe(im)
    if soft:
        im = glow(im)
    if dots:
        im = specks(im)
    im.save(b, 'WEBP', quality=85 if fine else 80, method=6, alpha_quality=90)
    q = os.path.join(dst, p) if dst else p
    os.makedirs(os.path.dirname(q), exist_ok=True)
    with open(q, 'wb') as f:
        f.write(b.getvalue())
    return before, b.tell()


if __name__ == '__main__':
    args, base, dst, soft = [x for x in sys.argv[1:] if x not in ('--glow', '--specks')], None, None, '--glow' in sys.argv
    while args and args[0].startswith('--'):
        if args[0] == '--from':
            base = args[1]
        elif args[0] == '--out':
            dst = args[1]
        args = args[2:]
    with Pool(3) as pool:
        r = pool.map(run, [(p, base, dst, soft, '--specks' in sys.argv) for p in args], chunksize=8)
    print(f'{len(args)}장 {sum(a for a, _ in r) / 1e6:.2f}MB → {sum(b for _, b in r) / 1e6:.2f}MB')
