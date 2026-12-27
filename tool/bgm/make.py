"""배경음을 만들어 assets/audio/bgm_<이름>.ogg 로 넣는다 (D-415).

  python3 tool/bgm/make.py                  모두
  python3 tool/bgm/make.py water_night      이 곡만
처음 정원 곡 · 앞마당의 밤 · 이야기 오르골은 tool/make_audio.py.
"""
import os, subprocess, sys, tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from scipy.io import wavfile
import basics
from engine import SR
from songs import ALL

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
Q = {**{n: 0 for n in ALL}, **basics.ALL_BASIC}  # ogg 품질
for n in sys.argv[1:] or Q:
    x = getattr(basics, n)()
    with tempfile.TemporaryDirectory() as d:
        w = os.path.join(d, 'x.wav')
        wavfile.write(w, SR, x.T.astype(np.float32))
        if 'WAV' in os.environ:
            wavfile.write(os.path.join(os.environ['WAV'], n + '.wav'), SR, x.T.astype(np.float32))
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', w, '-c:a', 'libvorbis', '-q:a', str(Q[n]),
                        '-map_metadata', '-1', os.path.join(ROOT, 'assets', 'audio', f'bgm_{n}.ogg')], check=True)
    print(n, round(x.shape[1] / SR, 1), 's', flush=True)
