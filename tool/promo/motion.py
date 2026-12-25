#!/usr/bin/env python3
"""홍보 영상 합성 v2: 장면(배경) + 에셋 레이어 애니메이션 + 나레이션 + 자막 하나.

사용:
  python3 tool/promo/motion.py <episode.json> <lang> <recDir> <ttsDir> <out.mp4>
  python3 tool/promo/motion.py <episode.json> <lang> <recDir> <ttsDir> <board.jpg> --board   (장면마다 한 컷 스토리보드)
  --sound : 그림 없이 소리만 <out.wav> 로 (크기를 잴 때. 다른 옵션과 같은 믹스)
  --clean : 자막 · 글자 · 로고 · 나레이션 없이 게임 화면 + 게임 효과음 + BGM 만 (다른 언어 편집용 클린본)

규칙 (사용자 피드백):
  - 장면 전환 = 대사 전환. 장면 길이는 나레이션 길이에 맞춘다 (vo 시작 pre + 길이 + post, 최소 min).
  - 자막은 한 가지 모양, 언제나 같은 자리 (SUB_Y).
  - 배경음악은 볼륨을 바꾸지 않는다 (덕킹 없음).
  - 게임 화면은 배경으로 쓰고, 에셋(친구 · 아이템 · 일러스트 · 효과)을 적극적으로 얹는다.

에피소드 JSON:
  shot: {id, vo:{ko,en,ja,es, at?}, min?, post?, trans?:'fade'|'cut', bg:{...}, layers:[...], sfx:[[t,name]], seq?:{...}, endcard?:true|'simple'}
  에피소드: sub_w? (자막 폭, 쇼츠 오른쪽 버튼을 피할 때 좁게), sub_y?
  bg:   {img:path, kb:[[cx,cy,zoom],[cx,cy,zoom]], fx?:'sepia_in'|'dim'|'blur'} | {rec:shotId, ep?:ep, kb:[[x,y,w],[x,y,w]], from?:sec, fx?} | {color:'#rrggbb'}
  layer: {src, x, y, w, t0?, t1?, in?:'pop'|'fade'|'up'|'down'|'left'|'right'|'drop', out?:'fade'|'pop',
          loop?:'float'|'spin'|'pulse'|'twinkle'|'wiggle', to?:[x,y], move?:[t0,t1], rot?, op?, tint?:'#000000', text?:{key|ko..,size,color}}
  콩트용 (KR04~, 없으면 예전과 똑같다):
    layer: in:'slam' (크게 나타나 쾅), loop:'hop'|'breathe', flip:true, label:{ko..,size,color,dx,dy,maxw} (그림 위 글자, 함께 움직인다), fall:[t0,t1,각도]
    shot:  shake:[[초,세기]], flash:[초], cam:[[초,cx,cy,배율],...], mute:true (그 장면만 음악 멈춤), sfx 항목 [초,이름,크기?,빠르기?]
    에피소드: bgm_tempo (1.2 = 빠르게), vo_db:{tr:-8} (그 언어 나레이션만 크기를 바꾼다, dB)
  좌표는 1080x1920 픽셀, x,y 는 가운데. t1 이 음수면 장면 끝에서부터.
"""
import hashlib, json, math, os, re, subprocess, sys
from functools import lru_cache

import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter, ImageFont, ImageOps

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
W, H, FPS, SR = 1080, 1920, 30, 48000
SUB_Y = 1480  # 자막 가운데 (언제나 같은 자리)
INK = (47, 79, 107)
BGM_VOL, VO_VOL, SFX_VOL = 0.30, 1.0, 0.6
END = {  # 끝 카드 둘째 줄 (첫 줄은 Google Play)
    'ko': '프로필에서 설치',
    'en': 'Link in profile',
    'ja': 'プロフィールからインストール',
    'es': 'Enlace en el perfil',
    'id': 'Tautan di profil',
    'vi': 'Liên kết trong hồ sơ',
    'de': 'Link im Profil',
    'tr': 'Bağlantı profilde',
}


# ---------- 글자 ----------
def font(lang, size):
    if lang == 'ja':
        full = os.environ.get('PROMO_JA_FONT')
        path = full if full and os.path.exists(full) else f'{ROOT}/assets/fonts/MochiyPopOne-ja.ttf'
    elif lang == 'vi':  # Jua 에는 베트남어 성조 글자가 없다
        path = f'{ROOT}/assets/fonts/Nunito-Vietnamese.ttf'
    else:
        path = f'{ROOT}/assets/fonts/Jua.ttf'
    return ImageFont.truetype(path, size)


def wrap(text, f, maxw, lang):
    if lang == 'ja':
        parts = [p for p in re.findall(r'[^、。！？]*[、。！？]?', text) if p]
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
    if len(lines) == 2 and lang != 'ja':  # 두 줄 균형
        words, best = text.split(' '), None
        for i in range(1, len(words)):
            a, b = ' '.join(words[:i]), ' '.join(words[i:])
            if f.getlength(a) <= maxw and f.getlength(b) <= maxw:
                d = abs(f.getlength(a) - f.getlength(b))
                if best is None or d < best[0]:
                    best = (d, [a, b])
        if best:
            lines = best[1]
    return lines


_MISSING = set()


def check_glyphs(text, f):
    from fontTools.ttLib import TTFont
    cmap = _cmap(f.path)
    miss = {c for c in text if c.strip() and ord(c) not in cmap}
    if miss - _MISSING:
        print('warn: font lacks', ''.join(sorted(miss)), 'in', repr(text))
        _MISSING.update(miss)


@lru_cache(maxsize=4)
def _cmap(path):
    from fontTools.ttLib import TTFont
    return TTFont(path).getBestCmap()


def text_img(lines, f, fill, stroke=0, stroke_fill=None, gap=1.2):
    for l in lines:
        check_glyphs(l, f)
    lh = int(f.size * gap)
    w = int(max(f.getlength(l) for l in lines)) + stroke * 2 + 4
    h = lh * len(lines) + stroke * 2 + int(f.size * 0.25)
    im = Image.new('RGBA', (w, h))
    d = ImageDraw.Draw(im)
    for i, l in enumerate(lines):
        d.text(((w - f.getlength(l)) / 2, stroke + i * lh), l, font=f, fill=fill, stroke_width=stroke, stroke_fill=stroke_fill)
    return im


def subtitle_img(text, lang, maxw=940):
    """자막 한 가지: 크림 글자 + 남색 테두리 + 부드러운 그림자."""
    f = font(lang, 64 if lang != 'ja' else 58)
    t = text_img([l for part in text.split('\n') for l in wrap(part, f, maxw, lang)], f, (255, 251, 238), stroke=9, stroke_fill=INK)
    sh = Image.new('RGBA', t.size)
    sh.paste((0, 0, 0, 110), mask=t.split()[3])
    out = Image.new('RGBA', (t.width + 24, t.height + 24))
    out.alpha_composite(sh.filter(ImageFilter.GaussianBlur(7)), (12, 16))
    out.alpha_composite(t, (6, 4))
    return out


# ---------- 그림 ----------
@lru_cache(maxsize=256)
def sprite(src, w, tint=None):
    im = Image.open(f'{ROOT}/assets/art/{src}.webp' if '.' not in os.path.basename(src) else f'{ROOT}/{src}').convert('RGBA')
    h = max(1, int(im.height * w / im.width))
    im = im.resize((int(w), h), Image.LANCZOS)
    if tint:
        c = tuple(int(tint[i:i + 2], 16) for i in (1, 3, 5))
        solid = Image.new('RGBA', im.size, c + (255,))
        solid.putalpha(im.split()[3])
        im = solid
    return im


@lru_cache(maxsize=16)
def bg_image(path):
    return Image.open(f'{ROOT}/{path}').convert('RGB')


def ease_out_back(k, s=1.70158):
    k -= 1
    return k * k * ((s + 1) * k + s) + 1


def smooth(k):
    k = max(0.0, min(1.0, k))
    return k * k * (3 - 2 * k)


def lerp(a, b, k):
    return a + (b - a) * k


def kb_img(src, kb, k, fx):
    """정지 그림에서 9:16 창을 잘라 천천히 다가간다. kb = [[cx,cy,zoom],[cx,cy,zoom]] (cx,cy 는 0~1)."""
    (cx0, cy0, z0), (cx1, cy1, z1) = kb or [[0.5, 0.5, 1], [0.5, 0.5, 1.08]]
    e = smooth(k)
    cx, cy, z = lerp(cx0, cx1, e), lerp(cy0, cy1, e), lerp(z0, z1, e)
    ar = W / H
    ch = src.height / z
    cw = ch * ar
    if cw > src.width / z:  # 가로가 좁은 그림
        cw = src.width / z
        ch = cw / ar
    x = min(max(cx * src.width - cw / 2, 0), src.width - cw)
    y = min(max(cy * src.height - ch / 2, 0), src.height - ch)
    im = src.crop((int(x), int(y), int(x + cw), int(y + ch))).resize((W, H), Image.LANCZOS)
    return post_fx(im, fx, k)


def post_fx(im, fx, k):
    if not fx:
        return im
    if 'blur' in fx:
        im = im.filter(ImageFilter.GaussianBlur(10))
    if 'dim' in fx:
        im = ImageEnhance.Brightness(im).enhance(0.72)
    if 'soft' in fx:
        im = Image.blend(im, Image.new('RGB', im.size, (255, 248, 232)), 0.28)
    if 'sepia_in' in fx:
        sep = ImageOps.colorize(ImageOps.grayscale(im), (60, 40, 20), (250, 230, 190))
        im = Image.blend(sep, im, smooth((k - 0.2) / 0.6))
    return im


def rec_frame(rec_dir, lang, bg, i, n):
    d = os.path.join(rec_dir, bg.get('ep', ''), lang, bg['rec'])
    files = sorted(os.listdir(d))
    j = min(len(files) - 1, int(bg.get('from', 0) * FPS) + i)
    im = Image.open(os.path.join(d, files[j])).convert('RGB')
    kb = bg.get('kb')
    if kb:
        e = smooth(i / max(1, n - 1))
        x, y, w = [lerp(a, b, e) for a, b in zip(kb[0], kb[1])]
        sc = im.width / 432
        im = im.crop((int(x * sc), int(y * sc), int((x + w) * sc), int((y + w * 16 / 9) * sc)))
    return post_fx(im.resize((W, H), Image.LANCZOS), bg.get('fx'), i / max(1, n - 1))


# ---------- 레이어 ----------
def layer_state(L, t, dur):
    t0 = L.get('t0', 0)
    t1 = L.get('t1', dur)
    if t1 < 0:
        t1 = dur + t1
    if t < t0 or t > t1:
        return None
    x, y, w = L['x'], L['y'], L['w']
    op, rot, sc, sy = L.get('op', 1.0), L.get('rot', 0), 1.0, 1.0
    a = t - t0
    ind = L.get('ind', 0.45)
    kind = L.get('in', 'pop')
    k = min(1.0, a / ind)
    if kind == 'pop':
        sc *= max(0.01, ease_out_back(k, 2.2)) if k < 1 else 1
        op *= min(1, k * 3)
    elif kind == 'slam':
        sc *= 1 + 1.6 * (1 - k) ** 2
        op *= min(1, k * 4)
    elif kind == 'fade':
        op *= k
    elif kind in ('up', 'down', 'left', 'right', 'drop'):
        e = ease_out_back(k, 1.4) if k < 1 else 1
        dx, dy = {'up': (0, 520), 'down': (0, -520), 'left': (700, 0), 'right': (-700, 0), 'drop': (0, -900)}[kind]
        x += dx * (1 - e)
        y += dy * (1 - e)
        op *= min(1, k * 2.5)
    if 'to' in L:
        m0, m1 = L.get('move', [t0, t1])
        e = smooth((t - m0) / max(0.01, m1 - m0))
        x, y = lerp(x, L['to'][0], e), lerp(y, L['to'][1], e)
        if 'to_w' in L:
            w = lerp(w, L['to_w'], e)
    out = L.get('out')
    if out:
        k2 = (t1 - t) / 0.3
        if k2 < 1:
            op *= max(0, k2)
            if out == 'pop':
                sc *= 0.6 + 0.4 * k2
    loop = L.get('loop')
    ph = L.get('phase', 0)
    if loop == 'float':
        y += math.sin((t + ph) * 2.4) * 14
    elif loop == 'bob':
        y += abs(math.sin((t + ph) * 5)) * -22
    elif loop == 'spin':
        rot += (t + ph) * L.get('speed', 20)
    elif loop == 'pulse':
        sc *= 1 + 0.05 * math.sin((t + ph) * 5)
    elif loop == 'twinkle':
        op *= 0.35 + 0.65 * abs(math.sin((t + ph) * 3.2))
        sc *= 0.85 + 0.15 * abs(math.sin((t + ph) * 3.2))
    elif loop == 'wiggle':
        rot += math.sin((t + ph) * 7) * 6
    elif loop == 'shake':
        x += math.sin(t * 60) * 6 * min(1, a)
    elif loop == 'hop':  # 통통 걷기: 뛰고, 기울고, 바닥에서 납작
        h = abs(math.sin((t + ph) * L.get('speed', 9)))
        y -= h * 46
        rot += math.sin((t + ph) * L.get('speed', 9)) * 4
        sy *= 0.94 + 0.09 * h
    elif loop == 'breathe':
        sy *= 1 + 0.018 * math.sin((t + ph) * 5)
    if 'fall' in L:  # 뒤로 꽈당
        f0, f1, deg = L['fall']
        e = max(0.0, min(1.0, (t - f0) / (f1 - f0))) ** 2
        rot += deg * e
        y += w * 0.2 * e
    return x, y, w * sc, rot, op, sy


def draw_layer(frame, L, st, lang, strings):
    x, y, w, rot, op, sy = st
    if w < 2 or op <= 0.01:
        return
    if 'text' in L:
        tx = L['text']
        s = strings.get(tx['key'], tx['key']) if 'key' in tx else tx[lang]
        f = font(lang, int(tx.get('size', 60) * w / L['w']))
        lines = [l for part in s.split('\n') for l in wrap(part, f, tx.get('maxw', 900), lang)]
        im = text_img(lines, f, tuple(tx.get('color', [255, 251, 238])), stroke=tx.get('stroke', 8), stroke_fill=INK)
    else:
        im = sprite(L['src'], int(w), L.get('tint'))
        if L.get('flip'):
            im = ImageOps.mirror(im)
        if 'label' in L:
            tx, k = L['label'], w / L['w']
            f = font(lang, max(8, int(tx.get('size', 60) * k)))
            lines = [l for part in tx[lang].split('\n') for l in wrap(part, f, tx.get('maxw', 900) * k, lang)]
            ti = text_img(lines, f, tuple(tx.get('color', [74, 46, 28])))
            im = im.copy()
            im.alpha_composite(ti, (max(0, int((im.width - ti.width) / 2 + tx.get('dx', 0) * k)), max(0, int((im.height - ti.height) / 2 + tx.get('dy', 0) * k))))
    if sy != 1:  # 발은 바닥에 붙인 채 늘고 준다
        h0 = im.height
        im = im.resize((im.width, max(1, int(h0 * sy))), Image.BICUBIC)
        y += (h0 - im.height) / 2
    if rot:
        im = im.rotate(-rot, resample=Image.BICUBIC, expand=True)
    if op < 1:
        im = im.copy()
        im.putalpha(im.split()[3].point(lambda v: int(v * op)))
    frame.alpha_composite(im, (int(x - im.width / 2), int(y - im.height / 2)))


def cam_fx(fr, s, t):
    """화면 전체: 확대 · 흔들림 · 번쩍."""
    cx, cy, z = W / 2, H / 2, 1.0
    cam = s.get('cam')
    if cam:
        a = b = cam[0]
        for c in cam:
            if c[0] <= t:
                a = c
            b = c
            if c[0] > t:
                break
        e = smooth((t - a[0]) / (b[0] - a[0])) if b[0] > a[0] else 1
        cx, cy, z = (lerp(a[i], b[i], e) for i in (1, 2, 3))
    dx = dy = 0
    for at, amp in s.get('shake', []):
        q = t - at
        if 0 <= q < 0.4:
            z = max(z, 1.04)
            dx += math.sin(q * 95) * amp * (1 - q / 0.4)
            dy += math.cos(q * 80) * amp * (1 - q / 0.4)
    if z > 1:
        cw, ch = W / z, H / z
        x = min(max(cx - cw / 2 + dx, 0), W - cw)
        y = min(max(cy - ch / 2 + dy, 0), H - ch)
        fr = fr.resize((W, H), Image.BICUBIC, box=(x, y, x + cw, y + ch))
    for at in s.get('flash', []):
        q = t - at
        if 0 <= q < 0.25:
            fr = Image.blend(fr, Image.new('RGBA', (W, H), (255, 255, 255, 255)), 0.85 * (1 - q / 0.25))
    return fr


def seq_layers(seq, dur):
    """아이템 단계 행진: 한 자리에서 차례로 바뀐다 (빠른 컷 + 큰 변화는 오래)."""
    out, t = [], seq.get('t0', 0.2)
    for i, lv in enumerate(seq['levels']):
        hold = seq['hold'].get(str(lv), seq['step'])
        t1 = t + hold
        last = i == len(seq['levels']) - 1
        # 빛 원은 아이템 뒤에 (아이템을 가리지 않게)
        out.append({'src': 'frames/share_halo', 'x': seq['x'], 'y': seq['y'], 'w': seq['w'] * 1.45, 't0': t, 't1': t + 0.4, 'in': 'pop', 'ind': 0.2, 'out': 'fade', 'op': 0.85})
        out.append({'src': seq['src'] % lv, 'x': seq['x'], 'y': seq['y'], 'w': seq['w'], 't0': t, 't1': dur if last else t1,
                    'in': 'pop', 'ind': 0.22, 'loop': 'pulse' if hold > seq['step'] else None})
        out.append({'text': {'ko': f'Lv.{lv}', 'en': f'Lv.{lv}', 'ja': f'Lv.{lv}', 'es': f'Nv.{lv}', 'de': f'Lv.{lv}', 'tr': f'Sv. {lv}', 'size': 72}, 'x': seq['x'], 'y': seq['y'] + seq['w'] * 0.62, 'w': 200,
                    't0': t, 't1': dur if last else t1, 'in': 'fade', 'ind': 0.1})
        t = t1
    return out


# ---------- 끝 카드 ----------
def end_layers(lang, dur):
    # 앱 타이틀처럼 옹기종기 (겹쳐도 된다): 뒷줄 → 가운뎃줄 → 앞줄, 민트는 맨 앞 가운데
    rows = [
        [('pposong', 170, 905, 250), ('monggeul', 375, 880, 250), ('bogeul', 705, 880, 250), ('dotori', 910, 905, 250)],
        [('nabi', 150, 1040, 300), ('kongtteok', 380, 1010, 290), ('danpung', 700, 1010, 290), ('mochi', 930, 1040, 300)],
        [('dubu', 280, 1150, 370), ('kwak', 800, 1150, 360), ('bori', 540, 1140, 450)],
    ]
    L = [{'src': 'frames/rays', 'x': 540, 'y': 1020, 'w': 1500, 'loop': 'spin', 'speed': 12, 'op': 0.55, 'in': 'fade'}]
    for n in range(2):  # 색종이는 친구들 뒤에
        L.append({'src': 'frames/confetti', 'x': 300 + n * 480, 'y': 640, 'w': 460, 't0': 0.6 + n * 0.25, 'in': 'fade', 'to': [300 + n * 480, 1250], 'move': [0.6 + n * 0.25, dur], 'loop': 'wiggle', 'op': 0.8})
    n = 0
    for row in rows:
        for fid, x, y, w in row:
            L.append({'src': f'friends/{fid}_wave', 'x': x, 'y': y, 'w': w, 't0': 0.15 + n * 0.1, 'in': 'pop', 'loop': 'bob', 'phase': n * 0.37})
            n += 1
    logo = f'title/logo_{lang}'
    L.append({'src': logo, 'x': 540, 'y': 470, 'w': 900, 't0': 0.0, 'in': 'drop', 'ind': 0.6})
    L.append({'src': 'assets/art/brand/google_g.png', 'x': 340, 'y': 1690, 'w': 70, 't0': 0.4, 'in': 'fade'})
    L.append({'text': {'ko': 'Google Play', 'en': 'Google Play', 'ja': 'Google Play', 'es': 'Google Play', 'de': 'Google Play', 'tr': 'Google Play', 'size': 64, 'color': [255, 255, 255]}, 'x': 575, 'y': 1688, 'w': 360, 't0': 0.4, 'in': 'fade'})
    L.append({'text': {**END, 'size': 50, 'color': [255, 255, 255]}, 'x': 540, 'y': 1775, 'w': 900, 't0': 0.5, 'in': 'fade'})
    return L


def end_simple(lang, end):
    """끝 카드 (3편~): 완성 정원 위에 로고 + Google Play 한 줄만."""
    logo = f'title/logo_{lang}'
    line = end.get(lang, END[lang])
    f = font(lang, 60)
    tw = f.getlength(line)
    gx = 540 - (tw + 90) / 2 + 35
    return [
        {'src': logo, 'x': 540, 'y': 760, 'w': 860, 't0': 0.0, 'in': 'drop', 'ind': 0.6},
        {'src': 'assets/art/brand/google_g.png', 'x': gx, 'y': 1080, 'w': 70, 't0': 0.4, 'in': 'fade'},
        {'text': {lang: line, 'size': 60, 'color': [255, 255, 255]}, 'x': gx + 55 + tw / 2, 'y': 1078, 'w': 900, 't0': 0.4, 'in': 'fade'},
    ]


# ---------- 시간표 ----------
def tts_path(tts_dir, lang, text):
    return os.path.join(tts_dir, lang, hashlib.sha1(text.encode()).hexdigest()[:10] + '.ogg')


def load_audio(path, tempo=None):
    fx = ['-af', f'atempo={tempo}'] if tempo else []
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, *fx, '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2).copy()


def plan(ep, lang, tts_dir):
    """장면 길이 = 나레이션에 맞춘다."""
    out, t = [], 0.0
    for s in ep['shots']:
        vo = s.get('vo')
        vlen, vpath = 0.0, None
        if vo:
            vpath = tts_path(tts_dir, lang, vo[lang])
            if os.path.exists(vpath):
                vlen = float(subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'format=duration', '-of', 'csv=p=0', vpath], capture_output=True, text=True).stdout)
            else:
                vlen = max(1.6, len(vo[lang]) * (0.075 if lang in ('ko', 'ja') else 0.055))
                vpath = None
        at = (vo or {}).get('at', 0.25)
        dur = max(s.get('min', 0), at + vlen + s.get('post', 0.45))
        out.append({'shot': s, 't0': t, 'dur': dur, 'vo_at': at, 'vo_len': vlen, 'vo_path': vpath})
        t += dur
    return out, t


def main():
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    ep_path, lang, rec_dir, tts_dir, out = a
    board = '--board' in sys.argv
    clean = '--clean' in sys.argv
    ep = json.load(open(ep_path))
    strings = json.load(open(f'{ROOT}/assets/i18n/{lang}.json'))
    P, total = plan(ep, lang, tts_dir)
    sub_y = ep.get('sub_y', SUB_Y)
    for p in P:
        s = p['shot']
        p['layers'] = list(s.get('layers', []))
        if s.get('seq'):
            p['layers'] += seq_layers(s['seq'], p['dur'])
        if s.get('endcard') == 'simple':
            p['layers'] += end_simple(lang, ep.get('end', {}))
        elif s.get('endcard'):
            p['layers'] += end_layers(lang, p['dur'])
        if s.get('vo') and not s.get('nosub'):
            p['sub'] = subtitle_img(s['vo'].get('sub', {}).get(lang, s['vo'][lang]), lang, ep.get('sub_w', 940))
        if clean:  # 클린본: 글자 · 로고 · 나레이션 없이 (길이는 그대로)
            p['layers'] = [L for L in p['layers'] if not L.get('brand') and 'text' not in L and not L.get('src', '').startswith(('title/', 'assets/art/brand'))]
            p.pop('sub', None)
            p['vo_path'] = None
        print(f'{s["id"]:10s} {p["t0"]:5.1f}s +{p["dur"]:.1f}s  vo {p["vo_len"]:.1f}s')
    print('total', round(total, 1))

    def render(p, i, n):
        s, bg = p['shot'], p['shot'].get('bg', {})
        k = i / max(1, n - 1)
        if 'img' in bg:
            fr = kb_img(bg_image(bg['img']), bg.get('kb'), k, bg.get('fx'))
        elif 'rec' in bg:
            fr = rec_frame(rec_dir, lang, bg, i, n)
        else:
            c = bg.get('color', '#fff8e8')
            fr = Image.new('RGB', (W, H), tuple(int(c[j:j + 2], 16) for j in (1, 3, 5)))
        fr = fr.convert('RGBA')
        t = i / FPS
        for L in p['layers']:
            st = layer_state(L, t, p['dur'])
            if st:
                draw_layer(fr, L, st, lang, strings)
        fr = cam_fx(fr, s, t)
        if 'sub' in p:
            a0 = p['vo_at']
            a1 = a0 + p['vo_len'] + 0.2
            al = max(0.0, min(1.0, (t - a0 + 0.05) / 0.15, (a1 - t) / 0.15)) if a0 - 0.05 <= t <= a1 else 0
            if al > 0:
                o = p['sub']
                if al < 1:
                    o = o.copy()
                    o.putalpha(o.split()[3].point(lambda v: int(v * al)))
                fr.alpha_composite(o, ((W - o.width) // 2, sub_y - o.height // 2))
        return fr.convert('RGB')

    if board:
        cells = []
        for p in P:
            n = int(round(p['dur'] * FPS))
            i = int(n * p['shot'].get('board_at', 0.7))
            cells.append(render(p, i, n).resize((360, 640), Image.LANCZOS))
        cols = min(6, len(cells))
        rows = math.ceil(len(cells) / cols)
        sheet = Image.new('RGB', (cols * 370 + 10, rows * 650 + 10), (40, 40, 40))
        for j, c in enumerate(cells):
            sheet.paste(c, (10 + (j % cols) * 370, 10 + (j // cols) * 650))
        sheet.save(out, quality=88)
        print('board', out)
        return

    # 소리: BGM 은 일정한 볼륨, 나레이션 · 효과음은 그 위에
    mix = np.zeros((int(total * SR) + SR, 2), np.float32)
    vo_gain = 10 ** (ep.get('vo_db', {}).get(lang, 0) / 20)
    for p in P:
        if p['vo_path']:
            v = load_audio(p['vo_path'])
            i = int((p['t0'] + p['vo_at']) * SR)
            mix[i:i + len(v)] += v[:len(mix) - i] * VO_VOL * vo_gain
        for at, name, *opt in p['shot'].get('sfx', []):
            sp = f'{ROOT}/assets/audio/{name}.ogg'
            if os.path.exists(sp):
                v = load_audio(sp)
                if len(opt) > 1:  # 빠르기 (높낮이도 함께)
                    q = np.arange(0, len(v) - 1, opt[1])
                    v = np.stack([np.interp(q, np.arange(len(v)), v[:, c]) for c in (0, 1)], 1).astype(np.float32)
                i = int((p['t0'] + at) * SR)
                mix[i:i + len(v)] += v[:len(mix) - i] * SFX_VOL * (opt[0] if opt else 1)
    bgm = load_audio(f'{ROOT}/assets/audio/bgm_garden.ogg', ep.get('bgm_tempo'))
    bgm = np.tile(bgm, (int(np.ceil(len(mix) / len(bgm))), 1))[:len(mix)] * BGM_VOL
    for p in P:  # 웃긴 정적: 그 장면만 음악을 끈다
        if p['shot'].get('mute'):
            i0, i1, r = int(p['t0'] * SR), int((p['t0'] + p['dur']) * SR), int(SR * 0.03)
            g = np.zeros(i1 - i0, np.float32)
            g[:r] = np.linspace(1, 0, r)
            bgm[i0:i1] *= g[:len(bgm) - i0, None]
    mix += bgm
    mix = mix[:int(total * SR)]
    fn = int(SR * 0.8)
    mix[-fn:] *= np.linspace(1, 0, fn)[:, None]
    peak = np.abs(mix).max()
    if peak > 0.98:
        mix *= 0.98 / peak
    wav = out + '.f32'
    mix.astype(np.float32).tofile(wav)
    if '--sound' in sys.argv:
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', wav, out], check=True)
        os.remove(wav)
        return

    ff = subprocess.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-r', str(FPS), '-i', '-',
                           '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', wav, '-c:v', 'libx264', '-preset', 'medium', '-crf', '19',
                           '-pix_fmt', 'yuv420p', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', '-shortest', out], stdin=subprocess.PIPE)
    prev_last = None
    for p in P:
        n = int(round(p['dur'] * FPS))
        trans = p['shot'].get('trans', 'fade')
        for i in range(n):
            fr = render(p, i, n)
            if prev_last is not None and trans == 'fade' and i < 8:  # 0.27초 겹쳐 바뀜
                fr = Image.blend(prev_last, fr, (i + 1) / 9)
            ff.stdin.write(fr.tobytes())
            last = fr
        prev_last = last
    ff.stdin.close()
    ff.wait()
    os.remove(wav)
    print('wrote', out, round(total, 1), 's')


if __name__ == '__main__':
    main()
