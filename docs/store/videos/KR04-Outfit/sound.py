"""4편 소리: 잔잔한 음악 + 작은 효과음 + 바람 · 모닥불. 사용: python3 sound.py <길이초> <out.wav>"""
import os, subprocess, sys
import numpy as np
R = os.path.abspath(os.path.join(os.path.dirname(__file__), '../../../..')) + '/assets/audio/'
D, SR = float(sys.argv[1]), 48000
N = int(D * SR)
rng = np.random.default_rng(4)

def load(n, rate=1.0):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', f'{R}{n}.ogg', '-af', f'asetrate={int(48000 * rate)},aresample=48000' if rate != 1 else 'anull', '-f', 'f32le', '-ac', '2', '-ar', '48000', '-'], capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).reshape(-1, 2)

def noise(cut):  # 낮은 바람 소리
    f = np.fft.rfft(rng.standard_normal(N)); hz = np.fft.rfftfreq(N, 1 / SR)
    x = np.fft.irfft(f / (1 + (hz / cut) ** 2) * (hz > 60), N); return x / np.abs(x).max()

t = np.arange(N) / SR
bgm = load('bgm_garden'); mix = np.tile(bgm, (N // len(bgm) + 1, 1))[:N] * .62
mix += (noise(420) * .05 * (.6 + .4 * np.sin(t * .7)))[:, None]
fire = noise(1500) * .035
for at in rng.uniform(16, D, 90):
    i = int(at * SR); k = min(400, N - i); fire[i:i + k] += rng.standard_normal(k) * np.exp(-np.arange(k) / 60) * rng.uniform(.03, .1)
mix += (fire * np.clip((t - 16) / 1.5, 0, 1))[:, None]
S = [(4.6 + k * .476, 'place', .16, 1.3) for k in range(7)] + [(8.25, 'bubble', .35, 1), (10.7, 'merge_t3', .4, .9), (11.75, 'merge_t6', .6, 1), (12.95, 'spawn_2', .5, 1), (13.5, 'spawn_3', .4, 1), (17.4, 'unlock', .4, .9)] \
    + [(16.2 + k * .476, 'place', .1, 1.4) for k in range(8)] + [(20.8, 'levelup', .4, 1)]
for at, n, v, r in S:
    a = load(n, r); i = int(at * SR); mix[i:i + len(a)] += a[:N - i] * v
mix *= (np.clip(t / .8, 0, 1) * np.clip((D - t) / 1.8, 0, 1))[:, None]
mix = np.tanh(mix * 1.5) * .8
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', '-', sys.argv[2]], input=mix.astype(np.float32).tobytes(), check=True)
