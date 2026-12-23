"""4편 소리: 나레이션 + 대사 톡톡 + 음악 + 바람 · 모닥불. 사용: python3 sound.py <길이초> <out.wav> <언어>. 문장은 text.json."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../../../tool/promo')
from stage_sound import SR, Track
LANG = sys.argv[3] if len(sys.argv) > 3 else 'ko'
T = json.load(open(HERE + '/text.json'))[LANG]
k = Track(float(sys.argv[1]), LANG, 4); t, rng, N, D = k.t, k.rng, k.N, k.D
k.mix += (k.noise(420) * .05 * (.6 + .4 * np.sin(t * .7)))[:, None]
fire = k.noise(1500) * .035
for at in rng.uniform(16, D, 90):
    i = int(at * SR); n = min(400, N - i); fire[i:i + n] += rng.standard_normal(n) * np.exp(-np.arange(n) / 60) * rng.uniform(.03, .1)
k.mix += (fire * np.clip((t - 16) / 1.5, 0, 1))[:, None]
k.sfx([(4.6 + i * .476, 'place', .16, 1.3) for i in range(7)] + [(10.7, 'merge_t3', .4, .9), (11.75, 'merge_t6', .6, 1), (17.4, 'unlock', .4, .9)]
      + [(16.2 + i * .476, 'place', .1, 1.4) for i in range(8)] + [(20.8, 'levelup', .4, 1)])
k.talk(8.5, T['mint'], 760); k.talk(13.05, T['basil'], 520)
for s, at, end in (('snow', .5, 4.5), ('visit', 5.8, 8.2), ('friends', 16.7, 20.6), ('end', 21.5, 25.0)): k.say(at, T['say'][s], end)
k.write(sys.argv[2])
