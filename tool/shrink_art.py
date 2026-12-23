#!/usr/bin/env python3
"""앱에 들어가는 그림을 작게 (D-336). 크기(가로 · 세로)는 그대로, WebP 화질만 80 (작은 아이콘 · 창 테두리는 85).

  python3 tool/shrink_art.py            # assets/art 전체
  python3 tool/shrink_art.py assets/art/decor/new_*.webp

이미 줄인 그림은 건너뛴다 (다시 저장해도 10% 넘게 줄지 않으면 그대로 둔다). 원본은 git 기록에 있다.
"""
import glob
import io
import os
import sys
from multiprocessing import Pool

from PIL import Image

FINE = ('icons', 'ui', 'frames', 'badges', 'brand', 'fx')


def shrink(p):
    old = os.path.getsize(p)
    im = Image.open(p)
    if getattr(im, 'is_animated', False):
        return old, old
    fine = os.path.basename(os.path.dirname(p)) in FINE
    size = im.size
    im = im.convert('RGBA' if 'A' in im.getbands() or 'transparency' in im.info else 'RGB')
    b = io.BytesIO()
    im.save(b, 'WEBP', quality=85 if fine else 80, method=6, alpha_quality=90 if fine else 80)
    if b.tell() > old * .9:
        return old, old
    assert Image.open(b).size == size
    with open(p, 'wb') as f:
        f.write(b.getvalue())
    return old, b.tell()


if __name__ == '__main__':
    files = sys.argv[1:] or sorted(glob.glob('assets/art/**/*.webp', recursive=True))
    with Pool(os.cpu_count()) as pool:
        r = pool.map(shrink, files, chunksize=8)
    print(f'{len(files)}장, 줄인 것 {sum(a != b for a, b in r)}장: '
          f'{sum(a for a, _ in r) / 1e6:.1f}MB → {sum(b for _, b in r) / 1e6:.1f}MB')
