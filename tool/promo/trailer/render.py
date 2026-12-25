#!/usr/bin/env python3
"""공식 트레일러 (30초, 1920x1080, 30fps): 최종 한국어 영상에서 글과 로고만 지우고 다른 언어로 다시 쓴다.

  python3 tool/promo/trailer/render.py de                    # docs/store/videos/Trailer/Official-Trailer-de.mp4
  python3 tool/promo/trailer/render.py en --out /tmp/en.mp4  # 대조: 원본 영어판과 비교
  python3 tool/promo/trailer/render.py tr --stills /tmp/x    # 장면마다 한 장씩

편집 원본이 없어도 되는 까닭: 한국어판과 영어판은 왼쪽 글 · 로고 · 아래 자막 말고는 900 프레임이 같고,
글은 움직이지 않으며 뒤 배경은 멈춘 그림이다. 그래서 같은 배경을 쓰는 다른 장면(또는 글자 둘레)에서
글 뒤의 그림을 되찾는다. 게임 화면 · 움직임 · 전환은 원본 프레임 그대로, 소리는 Trailer-original-audio.m4a 그대로.
"""
import json, os, subprocess as sp, sys
from functools import lru_cache
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '../../..')
DIR = f'{ROOT}/docs/store/videos/Trailer'
TEXT = json.load(open(f'{HERE}/text.json'))
W, H, FPS, N = 1920, 1080, 30, 900
CUT = [0, 92, 330, 516, 577, 638, 699, 762, 900]        # 글이 바뀌는 프레임
# 장면마다: 알약의 위쪽, 알약 색, 큰 글의 가운데 높이(첫 줄, 간격)와 크기, 배경이 멈춰 있는 대표 프레임, 배경 이름
CHIPY = [117, 155, 155, 203, 203, 203, 203]
CHIPC = [(188, 112, 122)] * 4 + [(38, 98, 148), (150, 84, 58), (58, 104, 148)]
HEADY = [(529, 86, 75), (371, 86, 75), (371, 86, 70)] + [(391, 0, 82)] * 4
REST = [45, 200, 420, 545, 610, 670, 730, 840]
SEASON = ['sp', 'sp', 'sp', 'sp', 'su', 'au', 'wi', 'sp']
INK = (44, 74, 60)
CREAM, CAPFILL = (255, 247, 226), (255, 248, 234)


@lru_cache(None)
def font(lang, size):
    if lang == 'ko':
        return ImageFont.truetype(f'{ROOT}/assets/fonts/Jua.ttf', size)
    f = ImageFont.truetype(f'{HERE}/fonts/Nunito-wght.ttf', size)
    f.set_variation_by_axes([680])
    return f


def fit(lang, lines, size, width):
    while max(font(lang, size).getlength(t) for t in lines) > width: size -= 1
    return font(lang, size)


@lru_cache(None)
def logo(lang):
    i = Image.open(f'{ROOT}/assets/art/title/logo_{lang}.webp').convert('RGBA')
    return i.crop(i.getchannel('A').getbbox())


def pill(d, x0, y0, x1, y1, line, fill):
    d.rounded_rectangle((x0, y0, x1, y1), 36, fill=fill, outline=line, width=2)


def place_logo(im, lang, k):
    """로고 자리: 원본의 로고 상자(가로 690 · 708)에 맞추고, 부제가 붙어 키가 큰 로고는 위아래가 넘치지 않게 줄인다."""
    a = logo(lang); w, cx, cy, top, bot = [(690, 450, 303, 172, 470), (708, 453, 337, 200, 545)][k]
    if a.height * w / a.width > 262 and k == 0: top, bot = 187, 450  # 부제가 붙은 로고: 새싹이 알약에, 부제가 큰 글에 붙지 않게
    h = a.height * w / a.width
    if h > bot - top: w = w * (bot - top) / h; h = bot - top
    a = a.resize((round(w), round(h)), Image.LANCZOS)
    x = round(cx - 690 / 2) if a.height > 262 else round(cx - w / 2)
    y = min(max(round(cy - h / 2), top), bot - round(h))
    im.alpha_composite(a, (x, y))


def draw(lang, k):
    """장면 k 의 글 · 알약 · 로고 (투명 바탕)."""
    s = TEXT[lang]['scenes'][k]
    im = Image.new('RGBA', (W, H)); d = ImageDraw.Draw(im)
    if k in (0, 7): place_logo(im, lang, k // 7)
    if 'chip' in s:
        f = font(lang, 30); y = CHIPY[k]; w = f.getlength(s['chip'])
        pill(d, 99, y, 99 + w + 46, y + 73, CHIPC[k], CREAM)
        d.text((122, y + 37), s['chip'], font=f, fill=CHIPC[k], anchor='lm')
    if 'head' in s:
        y, gap, size = HEADY[k]
        if gap:
            f = fit(lang, s['head'], size, 675)
            for i, t in enumerate(s['head']): d.text((109, y + i * gap), t, font=f, fill=INK, anchor='lm')
        else:
            d.text((108, y), s['head'][0], font=font(lang, size), fill=INK, anchor='lm')
            d.text((108, 479), s['small'], font=fit(lang, [s['small']], 47, 610), fill=INK, anchor='lm')
    if 'tag' in s:
        f = font(lang, 44); w = f.getlength(s['tag'])
        pill(d, 108, 572, 108 + w + 46, 645, (45, 100, 76), CREAM)
        d.text((131, 608), s['tag'], font=f, fill=(45, 100, 76), anchor='lm')
    d.text((960, 999), s['cap'], font=fit(lang, [s['cap']], 40, 1640), fill=INK, anchor='mm')
    return im


def video(lang):
    return sp.Popen(['ffmpeg', '-v', 'error', '-threads', '2', '-i', f'{DIR}/Official-Trailer-{lang}.mp4',
                     '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=sp.PIPE, bufsize=W * H * 3)


def frame(p):
    b = p.stdout.read(W * H * 3)
    return np.frombuffer(b, np.uint8).reshape(H, W, 3) if len(b) == W * H * 3 else None


def mask(lang, k, r=9):
    """원본에 글이 있는 자리 (번짐까지 넉넉히)."""
    a = np.asarray(draw(lang, k))[..., 3] > 8
    return nd.distance_transform_edt(~a) <= r


def harmonic(img, hole):
    """구멍을 둘레의 색으로 매끈하게 메운다."""
    ys, xs = np.where(hole); p = 40
    y0, y1, x0, x1 = max(0, ys.min() - p), min(H, ys.max() + p), max(0, xs.min() - p), min(W, xs.max() + p)
    a, m = img[y0:y1, x0:x1].astype(np.float32), hole[y0:y1, x0:x1]
    i = nd.distance_transform_edt(m, return_distances=False, return_indices=True)
    f = a[i[0], i[1]]
    for sg in (24, 12, 6, 3, 1.5):
        for _ in range(12):
            g = np.dstack([nd.gaussian_filter(f[..., c], sg) for c in range(3)]); f = np.where(m[..., None], g, a)
    out = img.astype(np.float32).copy(); out[y0:y1, x0:x1] = f
    return out


def backgrounds():
    """글 뒤의 멈춘 배경: 같은 계절의 여러 장면 · 두 언어에서 글이 없는 화소의 가운데값."""
    got = {l: {} for l in ('ko', 'en')}
    for l in got:
        p = video(l); n = 0
        while (f := frame(p)) is not None:
            if n in REST: got[l][REST.index(n)] = f.copy()
            n += 1
    res = {}
    for s in dict.fromkeys(SEASON):
        st, ok = [], []
        for k in [k for k in range(8) if SEASON[k] == s]:
            for l in got: st.append(got[l][k][:940, :860].astype(np.float32)); ok.append(~mask(l, k)[:940, :860])
        st, ok = np.stack(st), np.stack(ok)
        st[~ok] = np.nan
        with np.errstate(all='ignore'):
            import warnings; warnings.simplefilter('ignore'); med = np.nanmedian(st, 0)
        full = np.zeros((H, W, 3), np.float32); full[:940, :860] = np.nan_to_num(med)
        hole = np.zeros((H, W), bool); hole[:940, :860] = ~ok.any(0)
        if hole.any(): full = harmonic(full, hole)
        res[s] = full; print(s, '다른 장면에서도 못 찾아 메운 화소', int(hole.sum()))
    return res


def plates(bg):
    """한국어 원본에서 글을 지운 프레임을 차례로."""
    M = [mask('ko', k) for k in range(8)]
    ring = []
    for m in M:
        r = (nd.distance_transform_edt(~m) <= 26) & ~m; r[940:] = False; r[:, 830:] = False; ring.append(r)
    p = video('ko')
    for n in range(N):
        f = frame(p).copy(); k = int(np.searchsorted(CUT, n, 'right') - 1); m = M[k].copy()
        a, b = bg[SEASON[k - 1]] if k else bg['sp'], bg[SEASON[k]]
        # 배경이 바뀌는 동안(약 7프레임)은 두 배경을 섞은 정도를 글 둘레에서 잰다
        t = 1.0
        if SEASON[k - 1] != SEASON[k] and k and n - CUT[k] < 12:
            d = (b - a)[ring[k]].ravel(); t = float(np.clip(((f[ring[k]] - a[ring[k]]).ravel() @ d) / (d @ d), 0, 1))
        clean = a + (b - a) * t
        cap = m[940:]; f[940:][cap] = CAPFILL; m[940:] = False
        # 압축 때문에 생긴 옅은 색 차이를 둘레에 맞춘다
        off = np.median(f[ring[k]].astype(np.float32) - clean[ring[k]], 0)
        f[m] = np.clip(clean[m] + off, 0, 255)
        yield n, k, f


def main():
    lang = sys.argv[1]; arg = lambda k, d=None: sys.argv[sys.argv.index(k) + 1] if k in sys.argv else d
    lay = [np.asarray(draw(lang, k)).astype(np.float32) for k in range(8)]
    lay = [(a[..., :3], a[..., 3:] / 255) for a in lay]
    stills = arg('--stills'); out = arg('--out', f'{DIR}/Official-Trailer-{lang}.mp4')
    if stills: os.makedirs(stills, exist_ok=True)
    else:
        tmp = out.replace('.mp4', '.working.mp4')
        enc = sp.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-framerate', str(FPS), '-i', '-',
                        '-i', f'{DIR}/Trailer-original-audio.m4a', '-map', '0:v', '-map', '1:a', '-c:v', 'libx264', '-threads', '2', '-preset', 'medium',
                        '-crf', '17', '-pix_fmt', 'yuv420p', '-c:a', 'copy', '-movflags', '+faststart', tmp], stdin=sp.PIPE)
    for n, k, f in plates(backgrounds()):
        if stills and n not in REST: continue
        c, a = lay[k]; f = (f * (1 - a) + c * a + .5).astype(np.uint8)
        if stills: Image.fromarray(f).save(f'{stills}/{lang}_{k}.png')
        else: enc.stdin.write(f.tobytes())
    if not stills:
        enc.stdin.close(); assert enc.wait() == 0
        os.replace(tmp, out); print(out, os.path.getsize(out))


if __name__ == '__main__': main()
