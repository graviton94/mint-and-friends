"""7편 소리: 나레이션 + 대사 톡톡 + 음악 + 낙엽 · 눈바람 · 봄 새소리. 사용: python3 sound.py <길이초> <out.wav> <언어>. 문장은 text.json."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../../../tool/promo')
from stage_sound import SR, Track
LANG = sys.argv[3] if len(sys.argv) > 3 else 'ko'
T = json.load(open(HERE + '/text.json'))[LANG]
k = Track(float(sys.argv[1]), LANG, 7); t = k.t
bump = lambda a, b: np.where((t > a) & (t < b), np.sin(np.pi * np.clip((t - a) / (b - a), 0, 1)) ** 2, 0)
# 바람: 늘 아주 작게, 계절이 바뀔 때 크게 지나간다
k.mix += (k.noise(420) * (.03 + .2 * bump(8.6, 11.4) + .16 * bump(19.3, 22.1)))[:, None]
# 낙엽 바스락: 도토리를 덮을 때
k.mix += (k.noise(5200) * .11 * bump(2.3, 5) * (np.sin(t * 41) * np.sin(t * 27.3) > .15))[:, None]
def chirp(at, hz, notes, pan):
    for j in range(notes):
        n = int(.11 * SR); x = np.arange(n) / SR; f = hz * (1 + .22 * np.sin(np.pi * x / .11) - .1 * j)
        a = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.sin(np.pi * x / .11) ** 2 * .035; i = int((at + j * .17) * SR); k.mix[i:i + n] += np.stack([a * pan, a * (1 - pan)], 1)
for at, hz, n, pan in ((23.7, 3400, 3, .3), (27, 3000, 2, .7), (30.3, 3500, 3, .4), (33.4, 3100, 2, .65)): chirp(at, hz, n, pan)
k.sfx([(1.3, 'spawn_1', .22, 1), (2.05, 'place', .3, .9), (4.1, 'place', .14, 1.3), (11.5, 'place', .1, 1.35), (12, 'place', .1, 1.25)] + [(12.9 + i * .476, 'place', .1, 1.35) for i in range(6)]
      + [(16.3, 'merge_t3', .22, 1), (22, 'bubble', .3, 1), (22.15, 'merge_t4', .34, 1), (24, 'merge_t5', .4, 1)] + [(27 + i * .476, 'place', .09, 1.3) for i in range(6)] + [(30.6, 'levelup', .4, 1)])
k.talk(5.3, T['secret'], 830); k.talk(12.7, T['lost'], 830); k.talk(16.3, T['mint'], 760); k.talk(24, T['wow'], 830)
for s, at, end in (('look', .5, 4.7), ('snow', 9.5, 12.2), ('spring', 20.5, 23.6), ('last', 27.3 if LANG in ('en', 'id') else 27.6, 30.3), ('end', 31.2, 34.5)): k.say(at, T['say'][s], end)
k.write(sys.argv[2])
