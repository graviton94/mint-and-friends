#!/usr/bin/env python3
"""월간 이벤트 이야기 장면의 소리 (나팔 · 물방울 · 방울 · 떡방아 … 와 빗소리 · 파도 같은 둘레 소리).

  python3 tool/make_story_sounds.py

외부 샘플 없이 numpy 로만 만든다 (시드 고정). 한 번 나는 소리 st_*.ogg, 이어지는 둘레 소리 air_*.ogg.
둘레 소리는 앞뒤를 겹쳐 붙여 되풀이해도 이음매가 들리지 않는다.
"""
import os
import subprocess

import numpy as np

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "audio")
rng = np.random.default_rng(20261226)
T = lambda d: np.arange(int(d * SR)) / SR


def env(x, a, d):
    return np.clip(x / a, 0, 1) * np.exp(-x / d)


def noise(n, lo, hi):
    f = np.fft.rfft(rng.standard_normal(n))
    hz = np.fft.rfftfreq(n, 1 / SR)
    f *= np.exp(-((lo / np.maximum(hz, 1)) ** 4)) / (1 + (hz / hi) ** 4)
    x = np.fft.irfft(f, n)
    return x / np.abs(x).max()


def sweep(f):
    return np.sin(2 * np.pi * np.cumsum(f) / SR)


def mix(d, *parts):
    y = np.zeros(int(d * SR))
    for at, x in parts:
        i = int(at * SR)
        m = min(len(x), len(y) - i)
        y[i : i + m] += x[:m]
    return y


def bar(f, d=0.45, dur=1.4):
    x = T(dur)
    return (
        np.sin(2 * np.pi * f * x)
        + 0.35 * np.sin(2 * np.pi * f * 3.93 * x) * np.exp(-x / 0.07)
        + 0.12 * np.sin(2 * np.pi * f * 9.2 * x) * np.exp(-x / 0.03)
    ) * env(x, 0.002, d)


def horn(f, dur, good=True):
    x = T(dur)
    if good:
        ff = f * (1 + 0.012 * np.sin(2 * np.pi * 6 * x) * (x > 0.12))
        h = [1, 0.62, 0.42, 0.25, 0.14, 0.08]
    else:
        ff = f * (1 + 0.34 * (x > 0.09) * (1 - 0.35 * np.clip((x - 0.09) / 0.2, 0, 1)))
        ff = ff * (1 + 0.05 * np.sin(2 * np.pi * 31 * x))
        h = [1, 0.25, 0.5, 0.18, 0.3, 0.1]
    ph = 2 * np.pi * np.cumsum(ff) / SR
    y = sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(h))
    return y * np.clip(x / 0.018, 0, 1) * np.clip((dur - x) / 0.05, 0, 1)


def bell():
    x = T(1.1)
    y = np.zeros(len(x))
    for o in (0, 0.13):
        z = np.clip(x - o, 0, 9)
        y += (x >= o) * np.exp(-z / 0.22) * (
            np.sin(2 * np.pi * 2217 * z) + 0.7 * np.sin(2 * np.pi * 3322 * z) + 0.3 * np.sin(2 * np.pi * 5587 * z)
        )
    return y


def pound():
    x = T(0.35)
    return sweep(92 * (1 + 0.8 * np.exp(-x / 0.02))) * np.exp(-x / 0.09) + 0.25 * noise(len(x), 300, 1800) * np.exp(-x / 0.015)


def drops():
    x = T(0.5)
    return sweep(196 * (1 + 0.9 * np.exp(-x / 0.018))) * env(x, 0.001, 0.10)


def drum():
    x = T(0.1)
    return noise(len(x), 200, 3000) * np.exp(-x / 0.02)


def hic():
    x = T(0.16)
    return sweep(620 + 900 * np.clip(x / 0.08, 0, 1)) * np.clip(x / 0.008, 0, 1) * np.clip((0.16 - x) / 0.05, 0, 1)


def clap(d=2.2):
    y = np.zeros(int(d * SR))
    m = int(0.03 * SR)
    for q in np.arange(0, d - 0.06, 0.028):
        a = int((q + 0.02 * rng.random()) * SR)
        k = min(m, len(y) - a)
        y[a : a + k] += (noise(m, 700, 3500) * np.exp(-np.arange(m) / SR / 0.006))[:k] * rng.uniform(0.3, 1)
    x = T(d)[: len(y)]
    return y * np.clip(x / 0.15, 0, 1) * np.clip((d - x) / 0.8, 0, 1)


def thunder():
    x = T(2.2)
    return noise(len(x), 30, 210) * np.clip(x / 0.03, 0, 1) * np.exp(-x / 0.6) * np.clip((2.2 - x) / 0.4, 0, 1)


def twinkle():
    x = T(0.9)
    return sweep(2600 - 1500 * x) * np.clip(x / 0.05, 0, 1) * np.exp(-x / 0.25)


def rustle():
    x = T(0.6)
    return noise(len(x), 1500, 7000) * np.sin(2 * np.pi * 7 * x) ** 2 * np.exp(-x / 0.25)


FAN = ((0, 392, 0.14), (0.17, 523, 0.34), (0.62, 392, 0.12), (0.76, 392, 0.12), (0.90, 523, 0.14), (1.06, 659, 0.55))
RUN = (523, 659, 784, 1047, 784, 1047, 1319)

# ---- 둘레 소리


def waves(d):
    x = T(d)
    return noise(len(x), 150, 1500) * (0.35 + 0.65 * np.sin(np.pi * x / (d / 2)) ** 2)


def crickets(d):
    x = T(d)
    y = np.zeros(len(x))
    for f, p, o in ((4150, 1.6, 0), (4700, 2.0, 0.8)):
        y += np.sin(2 * np.pi * f * x) * ((x + o) % p < 0.42) * np.clip(np.sin(2 * np.pi * 22 * x), 0, 1)
    return y


def simmer(d):
    y = noise(int(d * SR), 90, 480) * 0.25
    for q in np.arange(0, d - 0.3, 0.16):
        if rng.random() < 0.7:
            a = int((q + 0.12 * rng.random()) * SR)
            t = T(0.07)
            y[a : a + len(t)] += sweep(rng.uniform(260, 560) * (1 + 3 * t)) * np.sin(np.pi * t / 0.07) * rng.uniform(0.2, 0.7)
    return y


def fire(d):
    y = noise(int(d * SR), 120, 700) * 0.14
    m = int(0.02 * SR)
    for q in np.arange(0, d - 0.2, 0.11):
        if rng.random() < 0.45:
            a = int((q + 0.09 * rng.random()) * SR)
            y[a : a + m] += noise(m, 900, 6000) * np.exp(-np.arange(m) / SR / 0.004) * rng.uniform(0.25, 1)
    return y


def birds(d):
    y = np.zeros(int(d * SR))
    q = 0.4
    while q < d - 1.2:
        b = rng.uniform(2600, 3900)
        for i in range(int(rng.integers(2, 5))):
            a = int((q + i * 0.13) * SR)
            t = T(0.09)
            y[a : a + len(t)] += sweep(b * (1 + 0.35 * np.sin(np.pi * t / 0.09))) * np.sin(np.pi * t / 0.09) ** 2
        q += rng.uniform(1.4, 3.2)
    return y


def loop(make, d, over=0.8):
    """[d]초짜리 되풀이: 뒤쪽 [over]초를 앞에 겹친다."""
    y = make(d + over)
    n, m = int(d * SR), int(over * SR)
    k = np.linspace(0, np.pi / 2, m)
    out = y[:n].copy()
    out[:m] = out[:m] * np.sin(k) + y[n : n + m] * np.cos(k)
    return out


# 이름: (소리, 가장 큰 곳의 크기). 게임 효과음(bubble · place)과 견주어 맞췄다.
ONE = {
    "st_toot": (horn(610, 0.30, False), 0.2),
    "st_fanfare": (mix(1.7, *((o, horn(f, d)) for o, f, d in FAN)), 0.24),
    "st_drip": (drops(), 0.45),
    "st_ding": (bar(659), 0.34),
    "st_dong": (bar(523), 0.34),
    "st_dang": (bar(784), 0.34),
    "st_xylo": (mix(2.4, *((q * 0.17, bar(f, dur=1.3)) for q, f in enumerate(RUN))), 0.34),
    "st_bell": (bell(), 0.22),
    "st_thunder": (thunder(), 0.42),
    "st_twinkle": (twinkle(), 0.09),
    "st_pound": (pound(), 0.45),
    "st_rustle": (rustle(), 0.24),
    "st_drum": (mix(0.85, *((q * 0.12, drum()) for q in range(7))), 0.2),
    "st_hic": (hic(), 0.2),
    "st_clap": (clap(), 0.26),
}
AIR = {
    "air_rain": (loop(lambda d: noise(int(d * SR), 700, 5200), 6), 0.11),
    "air_waves": (loop(waves, 8), 0.1),
    "air_crickets": (loop(crickets, 8), 0.04),
    "air_simmer": (loop(simmer, 6), 0.085),
    "air_fire": (loop(fire, 6), 0.14),
    "air_birds": (loop(birds, 9), 0.045),
}

if __name__ == "__main__":
    for table, q in ((ONE, "2"), (AIR, "0")):
        for name, (y, peak) in table.items():
            y = y / np.abs(y).max() * peak
            path = os.path.join(OUT, name + ".ogg")
            subprocess.run(
                ["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", "1", "-i", "-",
                 "-ar", "32000" if q == "0" else str(SR), "-c:a", "libvorbis", "-q:a", q, path],
                input=y.astype(np.float32).tobytes(), check=True)
            print(name, os.path.getsize(path), "B", round(len(y) / SR, 2), "s")
