#!/usr/bin/env python3
"""눈꽃 온천 완성 영상에서 퀘스트 장면의 "정원에 3번 들르기" 를 "2번" 으로만 고친다 (D-352).

  python3 tool/promo/onsen/fix_visit.py <언어> <완성본.mp4> <새 파일.mp4>

그 줄만 다시 그려 원본 화면에 차이를 더한다. 다른 화면 · 길이는 그대로, 소리는 다시 만들지 않고 복사한다.
먼저 옛 글자(3번)를 그려 원본과 맞는지 확인하고, 다르면 만들지 않고 멈춘다.
옛 그림으로 그려야 맞는다: ONSEN_ASSETS=<git archive 7acda52 를 푼 폴더>, ONSEN_NOTO=<NotoSansCJK-Bold.ttc>.
"""
import subprocess as sp, sys
from pathlib import Path
import numpy as np
HERE = Path(__file__).resolve().parent
lan, src, out = sys.argv[1], Path(sys.argv[2]), Path(sys.argv[3])
if out.resolve() == src.resolve(): sys.exit('원본은 덮어쓰지 않는다')
sys.path.insert(0, str(HERE))
CODE = (HERE / 'render.py').read_text().split("if '--stills'")[0]
W, H, FPS = 1080, 1920, 30
# 그 줄의 자리 (720x1280 기준): 글자와 0/3
Y0, Y1, X0, X1 = 628, 686, 205, 585
r = lambda v: v * 3 // 2


def scene(n):
    sys.argv = ['render.py', lan, '--visit', str(n), '--quest-only']
    g = {'__file__': str(HERE / 'render.py'), '__name__': 'onsen'}
    exec(compile(CODE, 'render.py', 'exec'), g)
    return g


old, new = scene(3), scene(2)
B, D = old['B'], old['D']
from PIL import Image


def row(g, t):
    im = g['sample'](1, t).convert('RGB').resize((W, H), Image.Resampling.BICUBIC)
    return np.asarray(im)[r(Y0):r(Y1), r(X0):r(X1)].astype(np.int16)


# 확인 표시가 뜨기 전(0/3) · 뜬 뒤, 두 가지 차이면 된다. 표시는 두 판에서 같다.
def delta(t):
    return row(new, t) - row(old, t)


before, after = delta(.3), delta(3.)
dec = sp.Popen(['ffmpeg', '-v', 'error', '-i', str(src), '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-'], stdout=sp.PIPE)
tmp = out.with_suffix('.working.mp4')
enc = sp.Popen(['ffmpeg', '-y', '-v', 'error', '-f', 'rawvideo', '-pix_fmt', 'rgb24', '-s', f'{W}x{H}', '-framerate', str(FPS), '-i', '-',
                '-i', str(src), '-map', '0:v', '-map', '1:a', '-c:a', 'copy', '-c:v', 'libx264', '-preset', 'medium', '-crf', '17',
                '-pix_fmt', 'yuv420p', '-movflags', '+faststart', str(tmp)], stdin=sp.PIPE)
n = 0
ease = lambda f: f * f * (3 - 2 * f)
while True:
    b = dec.stdout.read(W * H * 3)
    if len(b) < W * H * 3: break
    t = n / FPS
    if B[1] <= t < B[2] + .24:
        a = np.frombuffer(b, np.uint8).reshape(H, W, 3).copy()
        k = ease(min(1, (t - B[1]) / .24)) if t < B[2] else 1 - ease((t - B[2]) / .24)
        local = t - B[1]
        part = a[r(Y0):r(Y1), r(X0):r(X1)]
        if n == round((B[1] + 3) * FPS):
            err = np.abs(part.astype(np.int16) - row(old, local)).mean()
            print(f'원본과 옛 글자의 차이 {err:.2f} (4 이하여야 한다)')
            if err > 4:
                enc.stdin.close(); enc.wait(); tmp.unlink(missing_ok=True)
                sys.exit('원본 그림과 맞지 않아 멈췄다')
        # 확인 표시가 뜨는 순간 0/3 이 사라진다
        a[r(Y0):r(Y1), r(X0):r(X1)] = np.clip(part + (before if local < 1.68 else after) * k, 0, 255).astype(np.uint8)
        b = a.tobytes()
    enc.stdin.write(b)
    n += 1
enc.stdin.close()
if enc.wait(): sys.exit(1)
tmp.replace(out)
print(out.name, n, '프레임', out.stat().st_size)
