#!/usr/bin/env python3
"""홍보 영상 합성: 촬영 프레임 + 정지 그림(켄 번즈) + 큰 자막 + 나레이션 자막 + BGM/효과음/나레이션 → mp4.

사용: python3 tool/promo/compose.py <episode.json> <lang> <recDir> <ttsDir> <out.mp4> [--no-endcard]
  recDir: record.js 출력 (recDir/<lang>/<shot>/f0000.jpg ...)
  ttsDir: tts.py 출력 (ttsDir/<lang>/<hash>.ogg). 없으면 소리 없이 길이를 어림해 자막만.
규칙 (사용자 대본):
  - 큰 자막(cap)과 나레이션 줄이 겹치면 한 줄만 (cap 이 나레이션 안에 들어 있으면 나레이션 자막은 뺀다)
  - 끝 카드(endcard)는 공개 뒤에만: 기본 켬, --no-endcard 로 끔
  - 나레이션 동안 BGM 을 낮추고, shot.duck 이 있으면 그 장면 내내 낮춘다
"""
import hashlib, json, os, re, subprocess, sys

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H, FPS, SR = 1080, 1920, 30, 48000
INK = (47, 79, 107)
CREAM = (255, 250, 236)
END = {
    'ko': ('Google Play', '프로필에서 설치'),
    'en': ('Google Play', 'Link in profile'),
    'ja': ('Google Play', 'プロフィールからインストール'),
    'es': ('Google Play', 'Enlace en el perfil'),
}


def font(lang, size):
    if lang == 'ja':
        full = os.environ.get('PROMO_JA_FONT')
        path = full if full and os.path.exists(full) else f'{ROOT}/assets/fonts/MochiyPopOne-ja.ttf'
    else:
        path = f'{ROOT}/assets/fonts/Jua.ttf'
    return ImageFont.truetype(path, size)


def wrap(text, f, maxw, lang):
    """줄 나누기: 낱말(ko/en/es) 또는 구두점 뒤(ja)에서만 끊는다. 고아 한 글자 줄을 피한다."""
    if lang == 'ja':
        parts = re.findall(r'[^、。！？]*[、。！？]?', text)
        parts = [p for p in parts if p]
        # 구두점 단위가 너무 길면 글자 단위
        units = []
        for p in parts:
            units += [p] if f.getlength(p) <= maxw else list(p)
        sep = ''
    else:
        units, sep = text.split(' '), ' '
    lines, cur = [], ''
    for u in units:
        t = (cur + sep + u) if cur else u
        if f.getlength(t) <= maxw or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = u
    if cur:
        lines.append(cur)
    # 두 줄이면 균형 맞추기 (앞줄이 너무 길고 뒷줄이 짧을 때)
    if len(lines) == 2 and lang != 'ja':
        words = text.split(' ')
        best = None
        for i in range(1, len(words)):
            a, b = ' '.join(words[:i]), ' '.join(words[i:])
            if f.getlength(a) <= maxw and f.getlength(b) <= maxw:
                d = abs(f.getlength(a) - f.getlength(b))
                if best is None or d < best[0]:
                    best = (d, [a, b])
        if best:
            lines = best[1]
    return lines


def text_block(lines, f, fill, stroke=0, stroke_fill=None, gap=1.18):
    lh = int(f.size * gap)
    w = int(max(f.getlength(l) for l in lines)) + stroke * 2 + 4
    h = lh * len(lines) + stroke * 2 + int(f.size * 0.25)
    im = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(im)
    for i, l in enumerate(lines):
        x = (w - f.getlength(l)) / 2
        d.text((x, stroke + i * lh), l, font=f, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)
    return im


def caption_img(text, lang):
    f = font(lang, 92 if lang != 'ja' else 84)
    lines = wrap(text, f, 900, lang)
    t = text_block(lines, f, CREAM, stroke=10, stroke_fill=INK)
    sh = Image.new('RGBA', t.size)
    sh.paste((0, 0, 0, 90), mask=t.split()[3])
    out = Image.new('RGBA', (t.width + 20, t.height + 20))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(8)), (14, 16))
    out.alpha_composite(t, (4, 4))
    return out


def subtitle_img(text, lang):
    f = font(lang, 54 if lang != 'ja' else 50)
    lines = wrap(text, f, 900, lang)
    t = text_block(lines, f, (255, 255, 255), stroke=0)
    pad = 26
    box = Image.new('RGBA', (t.width + pad * 2, t.height + pad + 8))
    ImageDraw.Draw(box).rounded_rectangle((0, 0, box.width - 1, box.height - 1), 28, fill=(30, 40, 50, 165))
    box.alpha_composite(t, (pad, pad // 2 + 6))
    return box


def norm(s):
    return re.sub(r'[\s,.!?、。！？¿¡…]', '', s).lower()


def tts_path(tts_dir, lang, text):
    return os.path.join(tts_dir, lang, hashlib.sha1(text.encode()).hexdigest()[:10] + '.ogg')


def load_audio(path):
    """아무 소리 파일 → 48k 스테레오 float32."""
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()


def i18n(lang):
    return json.load(open(f'{ROOT}/assets/i18n/{lang}.json'))


def fade(t, a, b, d=0.25):
    """[a,b] 구간에 들어오고 나가는 알파 (앞뒤 d초 페이드)."""
    if t < a or t > b:
        return 0.0
    return max(0.0, min(1.0, (t - a) / d, (b - t) / d))


def still_frames(shot, n):
    src = Image.open(f'{ROOT}/{shot["still"]}').convert('RGB')
    sc = H / src.height * 1.12
    big = src.resize((int(src.width * sc), int(src.height * sc)), Image.LANCZOS)
    sepia = ImageOps.colorize(ImageOps.grayscale(big), (60, 40, 20), (250, 230, 190)).convert('RGB')
    sepia = ImageEnhance.Brightness(sepia).enhance(0.92)
    for i in range(n):
        k = i / max(1, n - 1)
        z = 1.0 + 0.10 * k  # 천천히 다가가기
        cw, ch = int(W / sc * sc / z), int(H / z)
        cx = big.width * (0.5 + 0.06 * k)
        cy = big.height * 0.5
        box = (int(cx - cw / 2), int(cy - ch / 2), int(cx + cw / 2), int(cy + ch / 2))
        im = big.crop(box).resize((W, H), Image.LANCZOS)
        if shot.get('fx') == 'sepia_in':
            s = sepia.crop(box).resize((W, H), Image.LANCZOS)
            a = min(1.0, max(0.0, (k - 0.15) / 0.6))
            im = Image.blend(s, im, a)
        yield im


def kb_frame(im, kb, k):
    """촬영 화면 위 천천히 다가가기: kb = [[x,y,w],[x,y,w]] (CSS px, 폭 432 기준, 세로는 9:16)."""
    if not kb:
        return im.resize((W, H), Image.LANCZOS)
    e = k * k * (3 - 2 * k)
    x, y, w = [a + (b - a) * e for a, b in zip(kb[0], kb[1])]
    sc = im.width / 432
    return im.crop((int(x * sc), int(y * sc), int((x + w) * sc), int((y + w * 16 / 9) * sc))).resize((W, H), Image.LANCZOS)


def end_overlay(lang, strings):
    ov = Image.new('RGBA', (W, H))
    grad = Image.linear_gradient('L').resize((W, 900))
    shade = Image.new('RGBA', (W, 900), (255, 250, 236, 0))
    shade.putalpha(grad.point(lambda v: int(min(255, v * 1.7) * 0.97)))
    ov.alpha_composite(shade, (0, H - 900))
    logo_lang = lang if lang in ('ko', 'ja') else 'en'
    logo = Image.open(f'{ROOT}/assets/art/title/logo_{logo_lang}.webp').convert('RGBA')
    logo = logo.resize((860, int(logo.height * 860 / logo.width)), Image.LANCZOS)
    y = H - 760
    ov.alpha_composite(logo, ((W - logo.width) // 2, y))
    y += logo.height + 10
    store, how = END[lang]
    f1, f2 = font(lang, 72), font(lang, 56)
    g = Image.open(f'{ROOT}/assets/art/brand/google_g.png').convert('RGBA').resize((70, 71), Image.LANCZOS)
    t1 = text_block([store], f1, INK)
    rowW = g.width + 20 + t1.width
    x = (W - rowW) // 2
    ov.alpha_composite(g, (x, y + 8))
    ov.alpha_composite(t1, (x + g.width + 20, y))
    y += t1.height + 14
    t2 = text_block([how], f2, (90, 110, 130))
    ov.alpha_composite(t2, ((W - t2.width) // 2, y))
    return ov


def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    ep_path, lang, rec_dir, tts_dir, out = a
    endcard = '--no-endcard' not in sys.argv
    ep = json.load(open(ep_path))
    strings = i18n(lang)
    shots = ep['shots']
    total = sum(s['dur'] for s in shots)
    n_total = int(round(total * FPS))

    # 소리 + 자막 시간표
    mix = np.zeros((int(total * SR) + SR, 2), np.float32)
    duck = np.ones(len(mix), np.float32)
    overlays = []  # (start, end, img, y)
    t0 = 0.0
    for s in shots:
        if s.get('endcard') and not endcard and s is shots[-1]:
            pass
        vo = s.get('vo')
        cap = s.get('cap')
        cap_text = None
        if cap:
            cap_text = strings.get(cap['key'], cap['key']) if 'key' in cap else cap[lang]
            ce = t0 + s['dur'] - 0.15
            overlays.append((t0 + cap['at'], ce, caption_img(cap_text, lang), 'cap'))
        if vo:
            text = vo[lang]
            p = tts_path(tts_dir, lang, text)
            st = t0 + vo['at']
            if os.path.exists(p):
                v = load_audio(p)
                i = int(st * SR)
                mix[i:i + len(v)] += v[:len(mix) - i] * 1.0
                dur = len(v) / SR
                duck[max(0, i - SR // 5):i + len(v) + SR // 4] = np.minimum(duck[max(0, i - SR // 5):i + len(v) + SR // 4], 0.32)
            else:
                dur = max(1.6, len(text) * (0.075 if lang in ('ko', 'ja') else 0.055))
            if dur + vo['at'] > s['dur'] + 0.4:
                print(f'warn {lang} {s["id"]}: vo {dur:.1f}s runs past shot ({s["dur"]}s)')
            if not (cap_text and norm(cap_text) in norm(text)):
                overlays.append((st, st + dur + 0.25, subtitle_img(text, lang), s.get('sub_y', 1420)))
        if s.get('duck'):
            i0, i1 = int(t0 * SR), int((t0 + s['dur']) * SR)
            duck[i0:i1] = np.minimum(duck[i0:i1], s['duck'])
        for at, name in s.get('sfx', []):
            sp = f'{ROOT}/assets/audio/{name}.ogg'
            if os.path.exists(sp):
                v = load_audio(sp)
                i = int((t0 + at) * SR)
                mix[i:i + len(v)] += v[:len(mix) - i] * 0.75
        t0 += s['dur']

    bgm = load_audio(f'{ROOT}/assets/audio/bgm_garden.ogg')
    reps = int(np.ceil(len(mix) / len(bgm)))
    bgm = np.tile(bgm, (reps, 1))[:len(mix)] * 0.42
    # 덕킹을 부드럽게 (0.15초)
    k = int(SR * 0.15)
    duck = np.convolve(duck, np.ones(k) / k, mode='same').astype(np.float32)
    mix += bgm * duck[:, None]
    fade_n = int(SR * 0.8)
    end_i = int(total * SR)
    mix = mix[:end_i]
    mix[-fade_n:] *= np.linspace(1, 0, fade_n)[:, None]
    peak = np.abs(mix).max()
    if peak > 0.98:
        mix *= 0.98 / peak
    wav = out + '.f32'
    mix.astype(np.float32).tofile(wav)

    # 영상
    ff = subprocess.Popen(['ffmpeg', '-y', '-v', 'error',
                           '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                           '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', wav,
                           '-c:v', 'libx264', '-preset', 'medium', '-crf', '19', '-pix_fmt', 'yuv420p',
                           '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-shortest', out],
                          stdin=subprocess.PIPE)
    end_ov = end_overlay(lang, strings) if endcard else None
    t0 = 0.0
    fi = 0
    for s in shots:
        n = int(round(s['dur'] * FPS))
        if 'still' in s:
            frames = still_frames(s, n)
        else:
            d = os.path.join(rec_dir, lang, s['id'])
            frames = (kb_frame(Image.open(os.path.join(d, f'f{i:04d}.jpg')).convert('RGB'), s.get('kb'), i / max(1, n - 1)) for i in range(n))
        for i, im in enumerate(frames):
            t = fi / FPS
            im = im.convert('RGBA')
            if fi < 6:  # 첫 장면은 바로, 아주 짧게만 밝아진다
                pass
            if s.get('endcard') and end_ov is not None:
                a = min(1.0, i / (0.5 * FPS))
                ov = end_ov.copy()
                ov.putalpha(ov.split()[3].point(lambda v: int(v * a)))
                im.alpha_composite(ov)
            for (a0, a1, img, kind) in overlays:
                al = fade(t, a0, a1)
                if al <= 0:
                    continue
                if s.get('endcard') and kind != 'cap' and end_ov is not None:
                    continue  # 끝 카드에는 로고가 곧 자막
                o = img
                if al < 1:
                    o = img.copy()
                    o.putalpha(o.split()[3].point(lambda v: int(v * al)))
                y = 300 if kind == 'cap' else kind
                # 큰 자막은 살짝 튀어 오르며 들어온다
                if kind == 'cap' and al < 1:
                    y += int((1 - al) * 30)
                im.alpha_composite(o, ((W - o.width) // 2, y - o.height // 2 if kind != 'cap' else y))
            ff.stdin.write(im.convert('RGB').tobytes())
            fi += 1
        t0 += s['dur']
    ff.stdin.close()
    ff.wait()
    os.remove(wav)
    print('wrote', out, f'{fi} frames', f'{total}s')


if __name__ == '__main__':
    main()
