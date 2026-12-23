#!/usr/bin/env python3
"""효과음 크기 맞추기 (D-206 · D-342).

사용: python3 tool/audio_level.py [--dry]
폰 스피커는 낮은 소리를 거의 못 낸다. 그래서 500Hz 아래를 깎고 가장 큰 0.2초를 재서,
역할마다 정한 크기에 맞춘다: 자주 나는 소리는 작게, 큰 순간일수록 크게 (꼭짓점은 -3dB 아래로).
make_audio.py 로 다시 만든 뒤에도 한 번 돌린다. 배경 음악은 건드리지 않는다.
"""
import glob, os, subprocess, sys

import numpy as np
from scipy.signal import butter, sosfilt

SR = 44100
PEAK_MAX = -3.0
TARGET = {
    # 자주 나는 소리
    'tap': -29.5, 'open': -29.5, 'bubble': -28.5, 'spend': -27.5, 'spawn': -28.5,
    # 보통
    'coin': -25.5, 'sell': -25.5, 'error': -25.0, 'place': -26.0, 'deliver': -23.5, 'upgrade': -24.5,
    'unlock': -23.0, 'splash': -23.0,
    # 합치기: 단계가 오를수록 조금씩 크게
    'merge': -26.3, 'merge_t2': -25.0, 'merge_t3': -24.0, 'merge_t4': -23.0, 'merge_t5': -22.0, 'merge_t6': -21.0,
    # 큰 순간
    'merge_big': -19.0, 'card_shine': -18.5, 'levelup': -18.5, 'area': -17.0,
}
HP = butter(2, 500, 'hp', fs=SR, output='sos')


def db(x):
    return 20 * np.log10(max(float(x), 1e-9))


def measure(path):
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-f', 'f32le', '-ac', '1', '-ar', str(SR), '-'],
                         check=True, capture_output=True).stdout
    x = np.frombuffer(raw, dtype=np.float32)
    y = sosfilt(HP, x)
    w = min(int(0.2 * SR), len(y) - 1)
    c = np.cumsum(np.concatenate([[0.0], y.astype(np.float64) ** 2]))
    return db(np.sqrt(((c[w:] - c[:-w]) / w).max())), db(np.abs(x).max())


def target(name):
    if name in TARGET:
        return TARGET[name]
    base = name.rsplit('_', 1)[0]  # spawn_1 → spawn
    return TARGET[base]


def main():
    dry = '--dry' in sys.argv
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for f in sorted(glob.glob(f'{root}/assets/audio/*.ogg')):
        name = os.path.basename(f)[:-4]
        if name.startswith('bgm'):
            continue
        loud, peak = measure(f)
        gain = min(target(name) - loud, PEAK_MAX - peak)
        if abs(gain) < 0.6:
            print(f'{name:10s}   ok     폰 {loud:6.1f} 꼭짓점 {peak:6.1f}')
            continue
        print(f'{name:10s} {gain:+5.1f}dB 폰 {loud:6.1f} 꼭짓점 {peak:6.1f}')
        if dry:
            continue
        tmp = f + '.tmp.ogg'
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', f, '-af', f'volume={gain}dB', '-c:a', 'libvorbis', '-q:a', '6', tmp],
                       check=True)
        os.replace(tmp, f)


if __name__ == '__main__':
    main()
