#!/usr/bin/env python3
"""시뮬레이션 결과에서 '모델이 그리는 진도'를 뽑아 tool/balance/model_ref.json 을 만든다 (D-444).
tool/bq_econ.py 가 실제 유저와 견줄 때 쓴다. 유저 자료는 하나도 들어가지 않는다.
보통은 tool/dev/sim_econ.sh 가 부른다. M · L · A · F = 하루 1 · 2 · 4 · 6번.
사용: python3 tool/balance/model_ref.py [--save] M=<파일> L=<파일> A=<파일> F=<파일>
기본은 지금 기준표와 견주기만 하고, --save 를 붙이면 기준표를 새로 쓴다 (365일 결과만)."""
import json, math, os, re, sys

UP = ('energyRegen income autoMerge spawnLevel offlineCap flowerPower snackPower basketTier teaPower stardustPower '
      'autoSpawn flowerSpark snackSpark teaSpark stardustSpark fruitPower fruitSpark orderStars mochiPower mochiSpark').split()
ROW = re.compile(r'^D(\d+) R(\d+)\s.*?Lv(\d+)\s.*?earned (\S+).*?upg\[([\d/]+)\]', re.M)


def read(path):
    t = open(path).read()
    level, inc, up, was = {}, {}, {}, 0.0
    for m in ROW.finditer(t):
        d, lv, life = int(m[1]), int(m[3]), float(m[4])
        level[d] = lv
        if life > was:
            inc.setdefault(lv, []).append(math.log10(life - was))
        was = life
        for k, v in zip(UP, m[5].split('/')):
            up.setdefault(lv, {}).setdefault(k, []).append(int(v))
    mid = lambda v: sorted(v)[len(v) // 2]
    end = re.search(r'^NV ([\d.]+) R\d+ 모두의꽃 12', t, re.M)
    return {
        'garden': [int(float(x)) for x in re.search(r'areaEnter\(2\.\.\): \[([^\]]*)\]', t)[1].split(',')],
        'renew': [int(x) for x in re.findall(r' D(\d+):\+', re.search(r'renews\(\d+\):.*', t)[0])],
        'end': int(float(end[1])) if end else None,
        'level': [level[d] for d in sorted(level)],
        'inc': {str(k): round(mid(v), 2) for k, v in sorted(inc.items())},
        'up': {str(k): {u: mid(x) for u, x in v.items() if u != 'spawnLevel'} for k, v in sorted(up.items()) if k % 5 == 0},
    }


if __name__ == '__main__':
    out = {k: read(p) for k, p in (a.split('=', 1) for a in sys.argv[1:] if '=' in a)}
    dst = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'model_ref.json')
    was = json.load(open(dst)) if os.path.exists(dst) else {}
    name = {'M': '하루 1번', 'L': '하루 2번', 'A': '하루 4번', 'F': '하루 6번'}
    for k, v in out.items():
        w, n = was.get(k), len(v['level'])
        print(f"[{name.get(k, k)}] {n}일")
        for what, now, old in (('정원에 닿은 날', v['garden'], w and [d for d in w['garden'] if d <= n]),
                               ('재단장한 날', v['renew'], w and [d for d in w['renew'] if d <= n]),
                               ('엔딩', v['end'], w and (w['end'] if (w['end'] or 999) <= n else None)),
                               (f'{n}일째 레벨', v['level'][-1], w and w['level'][n - 1])):
            print(f'  {what}: {old} -> {now}' if w and old != now else f'  {what}: {now}' + (' (그대로)' if w else ''))
    if '--save' in sys.argv:
        if set(out) != set('MLAF') or any(len(v['level']) < 365 for v in out.values()):
            sys.exit('기준표는 네 유형의 365일 결과로만 만든다')
        with open(dst, 'w') as f:
            json.dump(out, f, separators=(',', ':'))
            f.write('\n')
        print('기준표를 새로 썼다:', dst)
