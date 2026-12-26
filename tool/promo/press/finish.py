#!/usr/bin/env python3
"""찍은 원본을 저장소 폴더로 옮기고 확인용 모음(contact_sheet.jpg)을 만든다.

사용: python3 tool/promo/press/finish.py <촬영 폴더> <저장할 폴더>
  - PNG 는 화질 그대로 파일 크기만 줄인다 (pip install pyoxipng, 없으면 그대로 복사).
  - 이미 있는 파일은 덮어쓰지 않고 멈춘다.
"""
import os, sys
from concurrent.futures import ProcessPoolExecutor
from PIL import Image, ImageDraw, ImageFont

SRC, DST = sys.argv[1:3]
R = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..'))


def put(a):
    s, d = a
    Image.open(s).verify()
    raw = open(s, 'rb').read()
    try:
        import oxipng
        raw = oxipng.optimize_from_memory(raw, level=2, strip=oxipng.StripChunks.safe())
    except ImportError:
        pass
    open(d, 'wb').write(raw)
    return len(raw)


def contact(d):
    """한 폴더를 한눈에: 세로 화면은 한 줄에 7장, 가로 그림은 4장. 파일 이름을 아래에 적는다."""
    f = ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf', 15)
    fs = sorted(x for x in os.listdir(d) if x.endswith('.png'))
    rows = []
    for wide in (True, False):
        g = [x for x in fs if (lambda s: s[0] > s[1])(Image.open(f'{d}/{x}').size) == wide]
        n, w = (4, 490) if wide else (7, 278)
        for i in range(0, len(g), n):
            row = [(x, Image.open(f'{d}/{x}').convert('RGB')) for x in g[i:i + n]]
            rows.append([(x, im.resize((w, round(im.height * w / im.width)), Image.LANCZOS)) for x, im in row])
    H = sum(max(im.height for _, im in r) + 34 for r in rows)
    o = Image.new('RGB', (2006, H + 10), '#fbf6ea'); dr = ImageDraw.Draw(o); y = 10
    for r in rows:
        x = 10
        for name, im in r:
            o.paste(im, (x, y)); dr.text((x + 2, y + im.height + 5), name[:-4], fill='#4d3a24', font=f); x += im.width + 7
        y += max(im.height for _, im in r) + 34
    o.save(f'{d}/contact_sheet.jpg', quality=86)


if __name__ == '__main__':
    jobs = []
    for l in sorted(os.listdir(SRC)):
        if l.startswith('_') or not os.path.isdir(f'{SRC}/{l}'):
            continue
        os.makedirs(f'{DST}/{l}', exist_ok=True)
        for x in sorted(os.listdir(f'{SRC}/{l}')):
            if x.endswith('.png') and not x.startswith('_'):
                if os.path.exists(f'{DST}/{l}/{x}'):
                    sys.exit(f'이미 있다: {DST}/{l}/{x}')
                jobs.append((f'{SRC}/{l}/{x}', f'{DST}/{l}/{x}'))
    before = sum(os.path.getsize(a) for a, _ in jobs)
    with ProcessPoolExecutor(4) as ex:
        after = sum(ex.map(put, jobs))
        list(ex.map(contact, sorted({os.path.dirname(b) for _, b in jobs})))
    print(f'{len(jobs)}장 {before / 1e6:.0f}MB → {after / 1e6:.0f}MB')
