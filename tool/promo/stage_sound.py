"""이야기 영상 소리 (stage.js 짝): 나레이션(Aoede) + 대사는 글자마다 톡톡 + 잔잔한 음악 + 작은 효과음.

영상 폴더의 sound.py 가 불러 쓴다. 음악 크기는 처음부터 끝까지 같다 (줄였다 키우지 않는다)."""
import hashlib, subprocess
import os
import numpy as np
ROOT, SR = os.path.abspath(os.path.join(os.path.dirname(__file__), '../..')), 48000


def read(f, af='anull'):
    return np.frombuffer(subprocess.run(['ffmpeg', '-v', 'error', '-i', f, '-af', af, '-f', 'f32le', '-ac', '2', '-ar', '48000', '-'], capture_output=True, check=True).stdout, np.float32).reshape(-1, 2)


class Track:
    def __init__(self, dur, lang, seed, bgm='bgm_garden'):
        self.D, self.N, self.lang, self.rng = dur, int(dur * SR), lang, np.random.default_rng(seed)
        self.t = np.arange(self.N) / SR; self.voice = np.zeros((self.N, 2), np.float32)
        b = self.load(bgm); self.mix = np.tile(b, (self.N // len(b) + 1, 1))[:self.N] * .4

    def load(self, n, rate=1.0):
        return read(f'{ROOT}/assets/audio/{n}.ogg', f'asetrate={int(48000 * rate)},aresample=48000' if rate != 1 else 'anull')

    def noise(self, cut):  # 낮은 바람 소리
        f = np.fft.rfft(self.rng.standard_normal(self.N)); hz = np.fft.rfftfreq(self.N, 1 / SR)
        x = np.fft.irfft(f / (1 + (hz / cut) ** 2) * (hz > 60), self.N); return x / np.abs(x).max()

    def sfx(self, items):  # (초, 이름, 크기, 빠르기)
        for at, n, v, r in items:
            a = self.load(n, r); i = int(at * SR); self.mix[i:i + len(a)] += a[:self.N - i] * v * .7

    def tok(self, hz):
        n = int(.085 * SR); x = np.arange(n) / SR; f = hz * (1 + .55 * np.exp(-x / .006))  # 톡: 살짝 높게 시작해 떨어진다
        w = np.sin(2 * np.pi * np.cumsum(f) / SR) + .28 * np.sin(4 * np.pi * np.cumsum(f) / SR)
        return w * np.exp(-x / .017) * np.clip(x / .0012, 0, 1) * np.clip((.085 - x) / .01, 0, 1)

    def talk(self, at, lines, hz):  # stage.js 의 talk 와 같은 빠르기. 높이는 친구마다 다르고 글자마다 조금씩 흔들린다
        count = len(''.join(lines).replace(' ', '')); step = min(.1, 2 / count); skip = 2 if step < .075 else 1  # 글자가 많은 언어는 두 자에 한 번
        for l in lines:
            for q, ch in enumerate(l.replace(' ', '')):
                if ch not in ',?!.…¿¡、。！？' and q % skip == 0:
                    a = self.tok(hz * 2 ** (self.rng.choice([-2, 0, 0, 2, 3]) / 12)) * .42; i = int(at * SR); self.mix[i:i + len(a)] += a[:, None]
                at += step
            at += .35

    def say(self, at, text, end):  # 나레이션. end 는 자막이 사라지는 시각
        f = f'{ROOT}/tool/promo/tts/Aoede/{self.lang}/{hashlib.sha1(text.encode()).hexdigest()[:10]}.ogg'
        def cut(tempo):
            a = read(f, f'atempo={tempo}'); on = np.where(np.abs(a[:, 0]) > .012)[0]; return a[max(0, on[0] - 1200):on[-1] + 6000]  # 앞뒤 빈 소리를 잘라 시각을 맞춘다
        a = cut(1); over = (len(a) / SR - .12) / (end - at)
        if over > 1: a = cut(min(1.15, over + .01))  # 자막이 사라지기 전에 끝나게 조금 빠르게
        a = a * (10 ** (-16.5 / 20) / np.sqrt(np.mean(a[:, 0] ** 2)))
        i = int(at * SR); self.voice[i:i + len(a)] += a[:self.N - i]; stop = at + len(a) / SR - .12
        print(f'{self.lang} {at:5.1f} ~ {stop:5.1f}  {text}' + (f'   !! {end}초를 넘음' if stop > end else ''))

    def write(self, out):
        self.mix *= (np.clip(self.t / .8, 0, 1) * np.clip((self.D - self.t) / 1.6, 0, 1))[:, None]
        b, v = (20 * np.log10(np.sqrt(np.mean(x ** 2))) for x in (self.mix, self.voice[np.abs(self.voice[:, 0]) > .01]))
        print(f'음악 · 효과음 {b:.1f} dB, 목소리 {v:.1f} dB')
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-f', 'f32le', '-ar', '48000', '-ac', '2', '-i', '-', '-af', 'alimiter=limit=0.8:level=false', out], input=(self.mix + self.voice).astype(np.float32).tobytes(), check=True)
