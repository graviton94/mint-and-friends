"""6편 소리: 나레이션 + 대사 톡톡 + 음악 + 잔물결 · 아침 새소리. 사용: python3 sound.py <길이초> <out.wav> <언어>. 문장은 text.json."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../../../tool/promo')
from stage_sound import SR, Track
LANG = sys.argv[3] if len(sys.argv) > 3 else 'ko'
T = json.load(open(HERE + '/text.json'))[LANG]
L1 = 0 if LANG == 'ko' else 1  # 글자가 긴 언어는 마지막 대사 뒤가 1초 늦어진다 (scene.js 와 같은 값, 길이 33초)
k = Track(float(sys.argv[1]), LANG, 6); t = k.t
# 잔물결: 천천히 밀려왔다 빠진다
k.mix += (k.noise(700) * .045 * (.45 + .3 * np.sin(t * .9) + .25 * np.sin(t * 1.7 + 1)))[:, None]
# 새소리: 멀리서 작게 두세 마디 (말하는 때는 피한다)
def chirp(at, hz, notes, pan):
    for j in range(notes):
        n = int(.11 * SR); x = np.arange(n) / SR; f = hz * (1 + .22 * np.sin(np.pi * x / .11) - .1 * j)
        a = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * x / .11) ** 2 * .035; i = int((at + j * .17) * SR); k.mix[i:i + n] += np.stack([a * pan, a * (1 - pan)], 1)
for at, hz, n, pan in ((.1, 3300, 3, .3), (4.9, 2900, 2, .75), (8.9, 3500, 3, .6), (12.1, 3100, 2, .25), (16, 3400, 2, .7), (19.9, 3000, 3, .35), (23.3 + L1, 3500, 3, .6), (26.9 + L1, 3200, 3, .4)): chirp(at, hz, n, pan)
k.sfx([(1.2, 'splash', .1, 1.3), (3.4, 'splash', .07, 1.5)] + [(9.2 + i * .476, 'place', .13, 1.35) for i in range(6)]
      + [(12.4, 'merge_t3', .22, 1), (16.3, 'merge_t3', .22, 1.12), (20.2, 'merge_t5', .4, 1)]
      + [(21.6 + L1 + i * .476, 'place', .1, 1.3) for i in range(5)] + [(25 + L1, 'merge_t4', .35, 1), (27.3 + L1, 'levelup', .4, 1)])
k.talk(5.4, T['ask'], 690); k.talk(12.4, T['mint'], 760); k.talk(16.3, T['lav'], 600); k.talk(20.2, T['thanks'], 690)
for s, at, end in (('look', .5, 4.7), ('come', 9.3, 11.9), ('smile', 23.7 + L1, 26.8 + L1), ('end', 28 + L1, 31.4 + L1)): k.say(at, T['say'][s], end)
k.write(sys.argv[2])
