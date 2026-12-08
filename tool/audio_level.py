#!/usr/bin/env python3
"""효과음 크기 맞추기 (D-206): 파일마다 평균 크기를 목표에 맞추고 꼭짓점은 -3dB 아래로.

사용: python3 tool/audio_level.py [--dry]
make_audio.py 로 다시 만든 뒤에도 한 번 돌린다. 배경 음악은 건드리지 않는다.
"""
import glob, os, re, subprocess, sys

TARGET = -26.0  # 평균 (dB)
SOFT = {'tap': -29.0, 'open': -28.0, 'spend': -29.0, 'coin': -27.0}  # 자주 나는 UI 소리는 조금 작게
PEAK_MAX = -3.0


def measure(path):
    out = subprocess.run(['ffmpeg', '-v', 'info', '-i', path, '-af', 'volumedetect', '-f', 'null', '-'], capture_output=True, text=True).stderr
    mean = float(re.search(r'mean_volume: (-?[\d.]+)', out).group(1))
    peak = float(re.search(r'max_volume: (-?[\d.]+)', out).group(1))
    return mean, peak


def main():
    dry = '--dry' in sys.argv
    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    for f in sorted(glob.glob(f'{root}/assets/audio/*.ogg')):
        name = os.path.basename(f)[:-4]
        if name.startswith('bgm'):
            continue
        mean, peak = measure(f)
        gain = min(SOFT.get(name, TARGET) - mean, PEAK_MAX - peak)
        if abs(gain) < 0.5:
            print(f'{name:10s} ok   mean {mean:6.1f} peak {peak:6.1f}')
            continue
        print(f'{name:10s} {gain:+5.1f}dB mean {mean:6.1f} peak {peak:6.1f}')
        if dry:
            continue
        tmp = f + '.tmp.ogg'
        subprocess.run(['ffmpeg', '-y', '-v', 'error', '-i', f, '-af', f'volume={gain}dB', '-c:a', 'libvorbis', '-q:a', '6', tmp], check=True)
        os.replace(tmp, f)


if __name__ == '__main__':
    main()
