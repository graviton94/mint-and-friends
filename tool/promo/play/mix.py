"""film.js 가 적어 둔 소리 기록(sound.json)대로 게임 소리를 그 시각 · 크기 · 빠르기로 놓아 영상에 붙인다.
새 음악 · 효과음은 넣지 않는다.  python3 mix.py 폴더 [완성파일]"""
import json, os, subprocess, sys
import numpy as np
D = sys.argv[1]; OUT = sys.argv[2] if len(sys.argv) > 2 else D + '/play.mp4'; SR = 48000
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../..')); j = json.load(open(D + '/sound.json'))
N = int(j['dur'] * SR); mix = np.zeros((N, 2), np.float32); cache = {}; files = {}


def load(n):
    if n not in files:
        for r, _, fs in os.walk(ROOT + '/assets/audio'):
            for f in fs: files.setdefault(f, os.path.join(r, f))
    if n not in cache:
        cache[n] = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', files[n], '-f', 'f32le', '-ac', '2', '-ar', str(SR), '-'], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2) if n in files else None
    return cache[n]


ev = {}
for t, i, k, n, v in j['log']: ev.setdefault(i, []).append(((t - j['zero']) / 1000, k, n, v))
count = {}; miss = set()
for i, es in ev.items():
    vol, rate, loop, pos, on = 1.0, 1.0, False, 0.0, None; es.append((j['dur'], 'end', '', None))
    for a, (t, k, n, v) in enumerate(es[:-1]):
        if k == 'volume': vol = v
        elif k == 'playbackRate': rate = v
        elif k == 'loop': loop = v
        elif k == 'currentTime': pos = v
        elif k == 'pause': on = None
        elif k == 'play': vol, rate, loop, pos = v[0], v[1], v[2], v[3]; on = n; count[n] = count.get(n, 0) + 1
        if not on: continue
        s = load(on)
        if s is None: miss.add(on); on = None; continue
        e = es[a + 1][0]
        if t < 0:  # 찍기 전에 켜진 소리: 그동안 흐른 만큼 건너뛴다
            pos += (min(e, 0) - t) * rate
            if loop: pos %= len(s) / SR
            elif pos * SR >= len(s): on, pos = None, 0.0; continue
        x0, x1 = max(0, int(t * SR)), min(N, int(es[a + 1][0] * SR)); L = x1 - x0
        if L <= 0: continue
        q = pos * SR + np.arange(L) * rate; 
        if loop: q %= len(s)
        ok = q < len(s) - 1; q0 = q[ok].astype(np.int64); mix[x0:x1][ok] += s[q0] * vol
        pos += L / SR * rate
        if loop: pos %= len(s) / SR
        elif pos * SR >= len(s): on, pos = None, 0.0
if miss: print('못 찾은 소리', miss)
pk = float(np.abs(mix).max() or 1); print('소리', dict(sorted(count.items(), key=lambda x: -x[1])[:12]), f'최대 {pk:.2f}')
subprocess.run(['ffmpeg', '-nostdin', '-v', 'error', '-y', '-i', D + '/video.mkv', '-f', 'f32le', '-ar', str(SR), '-ac', '2', '-i', '-', '-map', '0:v', '-map', '1:a', '-c:v', 'copy', '-af', 'alimiter=limit=0.95:level=false', '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', OUT], input=mix.tobytes(), check=True)
