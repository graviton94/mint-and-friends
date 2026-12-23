"""4편 소리: 나레이션(Aoede) + 대사는 글자마다 톡톡 소리 + 잔잔한 음악 + 작은 효과음 + 바람 · 모닥불.

사용: python3 sound.py <길이초> <out.wav> <언어>. 문장은 text.json. 음악 크기는 처음부터 끝까지 같다 (줄였다 키우지 않는다)."""
import hashlib, json, os, subprocess, sys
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
bgm = load('bgm_garden'); mix = np.tile(bgm, (N // len(bgm) + 1, 1))[:N] * .4
mix += (noise(420) * .05 * (.6 + .4 * np.sin(t * .7)))[:, None]
fire = noise(1500) * .035
for at in rng.uniform(16, D, 90):
    i = int(at * SR); k = min(400, N - i); fire[i:i + k] += rng.standard_normal(k) * np.exp(-np.arange(k) / 60) * rng.uniform(.03, .1)
mix += (fire * np.clip((t - 16) / 1.5, 0, 1))[:, None]
S = [(4.6 + k * .476, 'place', .16, 1.3) for k in range(7)] + [(10.7, 'merge_t3', .4, .9), (11.75, 'merge_t6', .6, 1), (17.4, 'unlock', .4, .9)] \
    + [(16.2 + k * .476, 'place', .1, 1.4) for k in range(8)] + [(20.8, 'levelup', .4, 1)]
for at, n, v, r in S:
    a = load(n, r); i = int(at * SR); mix[i:i + len(a)] += a[:N - i] * v * .7
LANG = sys.argv[3] if len(sys.argv) > 3 else 'ko'
T = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'text.json')))[LANG]
VO = [(at, T['say'][k], end) for k, at, end in (('snow', .5, 4.5), ('visit', 5.8, 8.2), ('friends', 16.7, 20.6), ('end', 21.5, 25.0))]
# 대사: 글자마다 '톡' (scene.js 의 talk 와 같은 빠르기). 높이는 친구마다 다르고 글자마다 조금씩 흔들린다
TALK = [(8.5, T['mint'], 760), (13.05, T['basil'], 520)]
def tok(hz):
    n = int(.085 * SR); x = np.arange(n) / SR; f = hz * (1 + .55 * np.exp(-x / .006))  # 톡: 살짝 높게 시작해 떨어진다
    w = np.sin(2 * np.pi * np.cumsum(f) / SR) + .28 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    return w * np.exp(-x / .017) * np.clip(x / .0012, 0, 1) * np.clip((.085 - x) / .01, 0, 1)
for at, lines, hz in TALK:
    count = len(''.join(lines).replace(' ', '')); step = min(.1, 2 / count); skip = 2 if step < .075 else 1  # 글자가 많은 언어는 두 자에 한 번
    for l in lines:
        for q, ch in enumerate(l.replace(' ', '')):
            if ch not in ',?!.¿¡、。！？' and q % skip == 0:
                a = tok(hz * 2 ** (rng.choice([-2, 0, 0, 2, 3]) / 12)) * .42; i = int(at * SR); mix[i:i + len(a)] += a[:, None]
            at += step
        at += .35
voice = np.zeros((N, 2), np.float32)
for at, text, end in VO:
    f = f'{R}../../tool/promo/tts/Aoede/{LANG}/{hashlib.sha1(text.encode()).hexdigest()[:10]}.ogg'
    def read(tempo):
        a = np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-af', f'atempo={tempo}', '-f', 'f32le', '-ac', '2', '-ar', '48000', '-'], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2)
        on = np.where(np.abs(a[:, 0]) > .012)[0]; return a[max(0, on[0] - 1200):on[-1] + 6000]  # 앞뒤 빈 소리를 잘라 시각을 맞춘다
    a = read(1)
    over = (len(a) / SR - .12) / (end - at)
    if over > 1: a = read(min(1.15, over + .01))  # 자막이 사라지기 전에 끝나게 조금 빠르게
    a = a * (10 ** (-16.5 / 20) / np.sqrt(np.mean(a[:, 0] ** 2)))
    i = int(at * SR); voice[i:i + len(a)] += a[:N - i]; stop = at + len(a) / SR - .12; print(f'{LANG} {at:5.1f} ~ {stop:5.1f}  {text}' + (f'   !! {end}초를 넘음' if stop > end else ''))
mix *= (np.clip(t / .8, 0, 1) * np.clip((D - t) / 1.6, 0, 1))[:, None]
b, v = (20 * np.log10(np.sqrt(np.mean(x ** 2))) for x in (mix, voice[np.abs(voice[:, 0]) > .01]))
print(f'음악 · 효과음 {b:.1f} dB, 목소리 {v:.1f} dB')
mix = mix + voice
subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', '-', '-af', 'alimiter=limit=0.8:level=false', sys.argv[2]], input=mix.astype(np.float32).tobytes(), check=True)
