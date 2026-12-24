#!/usr/bin/env python3
"""자기 말 로고가 없는 언어의 로고 = 영어 로고 + 그 아래 그 나라 말 제목 한 줄 (D-377).

사용: python3 tool/native_logo.py   → assets/art/title/logo_<언어>.webp
게임 · 자랑 카드 · 스토어 그림 · 홍보 영상이 모두 logo_<언어>.webp 를 먼저 찾아 쓴다.
아래 줄은 영어 로고와 같은 색 · 윤기 · 외곽선으로 만들고, 양끝 꽃과 새싹은 영어 로고에서 떼어 온다.
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

R = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')
TITLE = {
    'es': 'Mint y sus amigos',
    'id': 'Mint & Teman-Teman',
    'vi': 'Mint và Các Bạn',
    'de': 'Mint & Freunde',
    'tr': 'Mint ve Arkadaşları',
}
BROWN = (94, 28, 2)
YELLOW, SHADE, LIGHT = (255, 227, 102), (250, 200, 62), (255, 241, 172)
K = 3            # 크게 그려 줄이는 배수
SIZE = 112       # 글자 크기 (1200 폭 기준)
FAT = 2.4        # 글자를 통통하게
EDGE = 17        # 외곽선 두께
MAX_W = 1186     # 꽃 · 새싹까지 넣은 줄이 이보다 넓으면 줄인다
TOP, EXTRA = 394, 142  # 글자 줄 위치 · 그림 아래로 늘리는 높이


def disk(mask, r):
    return nd.distance_transform_edt(~mask) <= r


def letter_mask(ch, font, fat):
    """글자 하나의 통통한 모양 (ạ 는 a 아래에 점)."""
    base = {'ạ': 'a'}.get(ch, ch)
    s = font.size * 2
    im = Image.new('L', (s, s), 0)
    d = ImageDraw.Draw(im)
    at = (s // 4, int(s * 0.62))
    d.text(at, base, font=font, fill=255, anchor='ls', stroke_width=fat, stroke_fill=255)
    # e · a 같은 글자의 구멍은 메우지 않는다
    thin = Image.new('L', (s, s), 0)
    ImageDraw.Draw(thin).text(at, base, font=font, fill=255, anchor='ls')
    ink = np.asarray(thin) > 127
    hole = nd.binary_fill_holes(ink) & ~ink
    im.paste(0, (0, 0), Image.fromarray((hole * 255).astype('uint8')))
    if ch == 'ạ':
        r = int(font.size * 0.085)
        cx, cy = s // 4 + font.getlength('a') / 2, int(s * 0.62) + font.size * 0.17
        d.ellipse((cx - r, cy - r, cx + r, cy + r), fill=255)
    return im


def gloss(mask, size):
    """획의 윗끝마다 왼쪽 위에 흰 윤기 (로고와 같은 자리)."""
    out = Image.new('L', mask.shape[::-1], 0)
    d = ImageDraw.Draw(out)
    dist = nd.distance_transform_edt(mask)
    cols = np.where(mask.any(0))[0]
    top = np.full(mask.shape[1], mask.shape[0])
    top[cols] = mask[:, cols].argmax(0)
    r = size * 0.075
    done = []
    for x in cols:
        w = top[max(0, x - int(r * 2)): x + int(r * 2) + 1]
        if top[x] == w.min() and all(abs(x - o) > r * 3 for o in done):
            same = np.where(w == top[x])[0]
            done.append(x + (same[-1] - same[0]) // 2)
    for x in done:
        y = top[min(x, len(top) - 1)] + r * 0.95
        a, b = r * 0.85, r * 0.42
        el = Image.new('L', (int(a * 4), int(a * 4)), 0)
        ImageDraw.Draw(el).ellipse((a * 2 - a, a * 2 - b, a * 2 + a, a * 2 + b), fill=255)
        el = el.rotate(42, resample=Image.BICUBIC)
        out.paste(255, (int(x - r * 0.45 - a * 2), int(y - a * 2)), el)
        s = r * 0.2
        d.ellipse((x - r * 1.25 - s, y + r * 1.05 - s, x - r * 1.25 + s, y + r * 1.05 + s), fill=255)
    a = np.asarray(out).astype(float) / 255
    return a * np.clip((dist - 2 * K) / K, 0, 1)


def ornament(logo, box, keep, scale, flip=False, angle=0):
    """영어 로고에서 꽃 · 새싹만 색으로 떼고 같은 갈색 외곽선을 두른다."""
    im = logo.crop(box)
    a = np.asarray(im).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    m = keep(r, g, b) & (a[..., 3] > 200)
    lab, n = nd.label(nd.binary_closing(m, iterations=2))
    size = nd.sum(m, lab, range(1, n + 1))
    m = np.isin(lab, [i + 1 for i, v in enumerate(size) if v > 300])
    m = nd.binary_fill_holes(m)
    im.putalpha(Image.fromarray((m * 255).astype('uint8')))
    pad = 40
    big = Image.new('RGBA', (im.width + pad * 2, im.height + pad * 2), (0, 0, 0, 0))
    big.paste(im, (pad, pad))
    big = big.crop([c + s * 24 for c, s in zip(big.getbbox(), (-1, -1, 1, 1))])
    big = big.resize((int(big.width * scale), int(big.height * scale)), Image.LANCZOS)
    if flip:
        big = big.transpose(Image.FLIP_LEFT_RIGHT)
    return big.rotate(angle, expand=True, resample=Image.BICUBIC)


def main():
    base = Image.open(f'{R}/assets/art/title/logo_en.webp').convert('RGBA')
    W, H = base.size
    pink = lambda r, g, b: ((r > 225) & (b > 120) & (g < 215) & (r - g > 35)) | ((g > 130) & (g - b > 60) & (g > r + 5)) | ((r > 225) & (g > 140) & (g < 200) & (b < 130))
    green = lambda r, g, b: (g > 120) & (g - b > 60) & (g > r + 5)
    flower = ornament(base, (950, 285, 1200, 416), pink, 0.66 * K, flip=True)
    sprout = ornament(base, (100, 0, 320, 128), green, 0.5 * K, angle=-14)
    side_l, side_r = flower.width - 13 * K, sprout.width - 9 * K
    for lang, text in TITLE.items():
        size = SIZE
        while True:
            f = ImageFont.truetype(f'{R}/assets/fonts/Jua.ttf', size * K)
            gap = 5 * K
            adv = [f.getlength({'ạ': 'a'}.get(c, c)) + (gap if c != ' ' else -4 * K) for c in text]
            if sum(adv) + side_l + side_r <= MAX_W * K:
                break
            size -= 1
        cw, ch = W * K, (H + EXTRA) * K
        fill = np.zeros((ch, cw), bool)
        col = np.zeros((ch, cw, 3), float)
        x = (cw - sum(adv) - side_l - side_r) / 2 + side_l
        first, last = x, x + sum(adv)
        base_y = TOP * K + int(size * K * 0.80)
        for i, c in enumerate(text):
            if c == ' ':
                x += adv[i]
                continue
            im = letter_mask(c, f, int(FAT * K)).rotate([2.5, -2, 1.5, -2.5][i % 4], resample=Image.BICUBIC)
            m = np.asarray(im) > 127
            dist = nd.distance_transform_edt(m)
            low = np.clip((np.roll(~m, -9 * K, 0) * 1.0), 0, 1)
            low = nd.gaussian_filter(low, 3 * K)[..., None]
            up = nd.gaussian_filter(np.roll(~m, 6 * K, 0) * 1.0, 2 * K)[..., None]
            rgb = np.array(YELLOW) * (1 - low) + np.array(SHADE) * low
            rgb = rgb * (1 - up * 0.7) + np.array(LIGHT) * up * 0.7
            g = gloss(m, size * K)[..., None]
            rgb = rgb * (1 - g) + 255 * g
            s = m.shape[0]
            ox = int(x - s // 4)
            oy = int(base_y - s * 0.62 + [0, -3, 2, -2][i % 4] * K)
            reg = (slice(oy, oy + s), slice(ox, ox + s))
            h, w = fill[reg].shape
            m, rgb = m[:h, :w], rgb[:h, :w]
            # 글자끼리 붙지 않게 사이를 갈색으로
            fill[reg] &= ~disk(m, 3 * K)
            fill[reg] |= m
            col[reg][m] = rgb[m]
            x += adv[i]
        layer = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
        orn = Image.new('RGBA', (cw, ch), (0, 0, 0, 0))
        orn.alpha_composite(flower, (int(first - side_l), int(base_y - flower.height * 0.72)))
        orn.alpha_composite(sprout, (int(last - 9 * K), int(base_y - sprout.height * 0.86)))
        om = np.asarray(orn)[..., 3] > 127
        edge = disk(fill, EDGE * K) | disk(om, 11 * K)
        rgba = np.zeros((ch, cw, 4), 'uint8')
        rgba[edge] = (*BROWN, 255)
        rgba[fill, :3] = np.clip(col[fill], 0, 255)
        layer = Image.fromarray(rgba)
        ring = np.zeros((ch, cw, 4), 'uint8')
        ring[disk(om, 6 * K) & edge] = (*BROWN, 255)
        layer.alpha_composite(Image.fromarray(ring))
        layer.alpha_composite(orn)
        layer = layer.resize((W, H + EXTRA), Image.LANCZOS)
        layer.alpha_composite(base)
        layer.save(f'{R}/assets/art/title/logo_{lang}.webp', quality=82, method=6)
        print(lang, layer.size, layer.getbbox(), size)


main()
