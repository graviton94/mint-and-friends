"""5편 소리: 나레이션 + 대사 톡톡 + 음악 + 밤바람 · 풀벌레. 사용: python3 sound.py <길이초> <out.wav> <언어>. 문장은 text.json."""
import json, os, sys
import numpy as np
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../../../../tool/promo')
from stage_sound import SR, Track
LANG = sys.argv[3] if len(sys.argv) > 3 else 'ko'
T = json.load(open(HERE + '/text.json'))[LANG]
LONG = LANG != 'ko'; BOO, L1, L2 = (19.5, .7, 1.5) if LONG else (19.6, 0, 0)  # 글자가 긴 언어는 뒤가 늦어진다 (scene.js 와 같은 값, 길이 32초)
k = Track(float(sys.argv[1]), LANG, 5); t = k.t
k.mix += (k.noise(420) * .035 * (.6 + .4 * np.sin(t * .6)))[:, None]
# 풀벌레: 멀리서 작게 '또르르'. 하늘을 지날 때는 조용해진다
hush = 1 - np.interp(t, [12.3, 13.6, 15.8, 17.3], [0, 1, 1, 0])
for hz, every, pan in ((3900, 1.7, .7), (4300, 2.3, .3)):
    x = np.sin(2 * np.pi * hz * t) * np.clip(np.sin(2 * np.pi * 17 * t), 0, 1) ** 2 * np.clip(np.sin(2 * np.pi * t / every) - .35, 0, 1) * .011 * hush
    k.mix += np.stack([x * pan, x * (1 - pan)], 1)
n = [len(l.replace(' ', '')) for l in T['boo']]; boo = BOO + n[0] * min(.1, 2 / sum(n)) + .35  # 왁! (scene.js 와 같은 계산)
k.sfx([(.2 + i * .476, 'place', .13, 1.3) for i in range(10)] + [(5.95, 'merge_t4', .4, 1), (14.0, 'merge_t3', .22, 1.1)]
      + [(17.9 + i * .38, 'place', .06, 1.6) for i in range(4)] + [(boo, 'bubble', .5, 1), (boo + .25, 'merge_t3', .35, 1)] + [(24.65 + L2, 'merge_t4', .35, 1), (25.9 + L2, 'levelup', .4, 1)])
k.talk(8.9 if LONG else 9, T['wish'], 620); k.talk(BOO, T['boo'], 620); k.talk(22.7 + L1, T['mint'], 760)
for s, at, end in (('go', .5, 4.7), ('star', 6.3, 8.6), ('home', 15.9, 19.2), ('end', 26.6 + L2, 29.9 + L2)): k.say(at, T['say'][s], end)
k.write(sys.argv[2])
