"""실제 유저의 진도를 경제 모델(시뮬레이션)과 나란히 본다 (D-444, CI 전용, 읽기만).
사용: python3 tool/bq_econ.py [일수=60]   → python3 tool/insights_private.py 60 econ 으로 본다
기기 번호 · 날짜 · 나라는 찍지 않는다. 묶음마다 합친 숫자만 낸다.
진도(정원 · 레벨)는 예전 버전의 기록으로도 나오고, 수입 · 강화는 하루 기록 econ_day 가 있는 버전부터 나온다.
"""
import json, os, statistics as st, sys, time
from collections import defaultdict

HERE = os.path.dirname(os.path.abspath(__file__))
UP = ('energyRegen income autoMerge spawnLevel offlineCap flowerPower snackPower basketTier teaPower stardustPower '
      'autoSpawn flowerSpark snackSpark teaSpark stardustSpark fruitPower fruitSpark orderStars mochiPower mochiSpark').split()
NAME = {'energyRegen': '에너지 회복', 'offlineCap': '쉬는 동안', 'autoMerge': '자동 합치기', 'autoSpawn': '자동 놓기',
        'flowerSpark': '꽃 반짝', 'snackSpark': '간식 반짝', 'teaSpark': '찻잎 반짝', 'stardustSpark': '별가루 반짝',
        'fruitSpark': '사과 반짝', 'mochiSpark': '떡 반짝', 'orderStars': '부탁 별', 'basketTier': '바구니 등급', 'income': '전체 수입',
        'flowerPower': '꽃 생산', 'snackPower': '간식 생산', 'teaPower': '찻잎 생산', 'stardustPower': '별가루 생산',
        'fruitPower': '사과 생산', 'mochiPower': '떡 생산'}
TYPES = [('M', '하루 1번', 0, 1.5), ('L', '하루 2~3번', 1.5, 3.5), ('A', '하루 4~5번', 3.5, 5.5), ('F', '하루 6번~', 5.5, 1e9)]
# 여섯째 정원 뒤는 여는 날이 달력으로 정해져 있어 빠르기를 견주지 않는다
FREE_GARDENS = 7
MIN_DAYS = 3  # 이만큼은 놀아야 하루에 몇 번 켜는 사람인지 알 수 있다
MIN_N = 5  # 이보다 적은 사람 · 날의 묶음으로는 판단하지 않는다

SQL = """
WITH ev AS (
  SELECT user_pseudo_id u, event_date d, event_name e, event_timestamp t, event_params p,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') sid,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') eng
  FROM `{ds}.events_*`
  WHERE _TABLE_SUFFIX >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {days} DAY))
),
-- 첫 접속부터 이 기간 안에 있는 진짜 사람만 (심사 로봇 · 중간부터 보이는 사람은 며칠째인지 모른다)
real AS (SELECT DISTINCT u FROM ev WHERE e = 'funnel_login_view'),
g AS (
  SELECT u, d, COUNT(DISTINCT IF(eng > 0, sid, NULL)) ses, SUM(IFNULL(eng, 0)) / 60000 mins,
    MAX(IF(e = 'daily_snapshot', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'area'), NULL)) area,
    MAX(IF(e = 'daily_snapshot', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'level'), NULL)) level,
    MAX(IF(e = 'daily_snapshot', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'renew'), NULL)) renew,
    MAX(IF(e = 'path_built', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'area'), NULL)) path,
    MAX(IF(e = 'econ_day', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'rev'), NULL)) rev,
    MAX(IF(e = 'econ_day', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'inc_e'), NULL)) inc,
    MAX(IF(e = 'econ_day', (SELECT value.int_value FROM UNNEST(p) WHERE key = 'bloom'), NULL)) bloom,
    MAX(IF(e = 'econ_day', (SELECT value.string_value FROM UNNEST(p) WHERE key = 'up'), NULL)) up,
    MAX(IF(e = 'econ_day', (SELECT value.string_value FROM UNNEST(p) WHERE key = 'st'), NULL)) st
  FROM ev JOIN real USING (u) GROUP BY u, d
)
SELECT DENSE_RANK() OVER (ORDER BY u) k, ROW_NUMBER() OVER (PARTITION BY u ORDER BY d) n,
  ses, mins, area, level, renew, path, rev, inc, bloom, up, st
FROM g WHERE ses > 0 ORDER BY 1, 2
"""
KEYS = 'k n ses mins area level renew path rev inc bloom up st'.split()


def med(v):
    return st.median(v) if v else None


def num(v, f='{:.0f}'):
    return '-' if v is None else f.format(v)


def report(rows, ref, out=print):
    """rows: KEYS 를 가진 사전(하루 하나). 자료를 받지 않고도 시험할 수 있게 나눠 둔다."""
    by = defaultdict(list)
    for r in rows:
        by[r['k']].append(r)
    all_n = len(by)
    by = {k: v for k, v in by.items() if len(v) >= MIN_DAYS}
    rows = [r for v in by.values() for r in v]
    out(f'처음 온 사람 {all_n}명 가운데 {MIN_DAYS}일 이상 논 {len(by)}명만 견준다 (나머지는 진도가 아니라 첫날의 문제라 여기서는 뺀다)\n')
    kind, tips = {}, []
    for k, v in by.items():
        s = med([r['ses'] for r in v])
        kind[k] = next(t for t, _, a, b in TYPES if a <= s < b)
        top = 0
        for r in v:  # 재단장하면 area 가 1 로 돌아가므로 지금까지 가장 멀리 간 곳
            top = max(top, r['area'] or 0, (r['path'] or 0) + 1)  # path_built 의 area 는 0부터 센다
            r['top'] = top

    out('[유형] 하루에 켜는 횟수의 가운데 값으로 나눈다. day = 실제로 논 날의 순서')
    out('유형 | 사람 | 논 날(가운데) | 하루 분(가운데)')
    for t, name, _, _ in TYPES:
        g = [v for k, v in by.items() if kind[k] == t]
        out(f"{name} | {len(g)} | {num(med([len(v) for v in g]))} | {num(med([r['mins'] for v in g for r in v]))}")

    out('\n[정원에 처음 닿은 날] 실제 가운데 값 (사람 수) / 모델')
    for t, name, _, _ in TYPES:
        cells = []
        for i, want in enumerate(ref[t]['garden'][:FREE_GARDENS - 1]):
            got = [next(r['n'] for r in v if r['top'] >= i + 2) for k, v in by.items()
                   if kind[k] == t and v[-1]['top'] >= i + 2]
            # 아직 못 간 사람이 더 많으면 빨리 간 사람만 세는 셈이라 판단하지 않는다
            late = sum(kind[k] == t and v[-1]['top'] < i + 2 and v[-1]['n'] >= want for k, v in by.items())
            m = med(got)
            cells.append(f"{i + 2}번째 {num(m)}({len(got)})/{want}" + (f' 못 감 {late}' if late else ''))
            if m and len(got) >= MIN_N and want >= 5:
                if m > want * 1.3 or late > len(got):
                    tips.append(f'{name}: {i + 2}번째 정원이 모델보다 느림 ({m:.0f}일 / {want}일) → area_star_scale 낮추기 · star_step_first 높이기')
                elif m < want * 0.75:
                    tips.append(f'{name}: {i + 2}번째 정원이 모델보다 빠름 ({m:.0f}일 / {want}일) → area_star_scale 높이기')
        out(f"{name} | " + ' | '.join(cells))

    out('\n[레벨] 그날의 실제 가운데 값 (사람 수) / 모델')
    for t, name, _, _ in TYPES:
        cells = []
        for d in (3, 7, 14, 30, 60, 90, 180):
            got = [r['level'] for k, v in by.items() if kind[k] == t for r in v if r['n'] == d and r['level']]
            if got:
                cells.append(f"{d}일 {num(med(got))}({len(got)})/{ref[t]['level'][d - 1]}")
        out(f"{name} | " + (' | '.join(cells) or '아직 없음'))

    econ = [r for r in rows if r['up'] and r['st']]
    if not econ:
        out('\n[수입 · 강화] econ_day 기록이 아직 없다 (이 기록이 들어간 버전을 받은 뒤부터)')
    else:
        inc_ref = defaultdict(list)
        for t in ref.values():
            for lv, v in t['inc'].items():
                inc_ref[int(lv) // 5 * 5].append(v)
        out('\n[하루 수입] 레벨 묶음마다 10의 몇 제곱: 실제 가운데 값 (날 수) / 모델')
        for b in sorted({r['level'] // 5 * 5 for r in econ if r['inc'] and r['level']}):
            got = [r['inc'] / 100 for r in econ if r['inc'] and r['level'] and r['level'] // 5 * 5 == b]
            want = med(inc_ref.get(b, []))
            out(f"Lv{b}~{b + 4} | {num(med(got), '{:.1f}')} ({len(got)}) / {num(want, '{:.1f}')}")

        out('\n[강화] 레벨에 막힘 G · 코인 모으는 중 C · 살 수 있음 A · 만렙 M 의 비율, 단계는 실제 / 모델(같은 레벨)')
        up_ref = defaultdict(list)
        for t in ref.values():
            for lv, u in t['up'].items():
                for q, x in u.items():
                    up_ref[int(lv), q].append(x)
        for i, q in enumerate(UP):
            s = [r['st'][i] for r in econ if len(r['st']) > i and r['st'][i] != '-']
            if not s or q == 'spawnLevel':
                continue
            pct = {c: 100 * s.count(c) / len(s) for c in 'GCAM'}
            gap = []
            for r in econ:
                want = med(up_ref.get(((r['level'] or 0) // 5 * 5, q), []))
                if want and r['st'][i] != '-':
                    gap.append(int(r['up'].split('.')[i]) / want)
            out(f"{NAME.get(q, q)} | n{len(s)} | G {pct['G']:.0f}% C {pct['C']:.0f}% A {pct['A']:.0f}% M {pct['M']:.0f}% | "
                f"모델의 {num(100 * med(gap) if gap else None)}%")
            if len(s) >= MIN_N * 4 and q not in ('basketTier', 'income') and not q.endswith('Power'):
                if pct['G'] >= 30:
                    tips.append(f'{NAME.get(q, q)}: 코인이 남는데 레벨에 막힌 날이 {pct["G"]:.0f}% → 너무 쌈. up_growth_{q} 높이기')
                elif gap and med(gap) < 0.7 and pct['C'] >= 60:
                    tips.append(f'{NAME.get(q, q)}: 모델의 {100 * med(gap):.0f}%만 올림 → 비쌈. up_growth_{q} 낮추기')

        revs = sorted({r['rev'] or 0 for r in econ})
        if len(revs) > 1:
            out('\n[값을 바꾸기 전과 뒤] econ_rev 마다: 모델 레벨 대비 실제 레벨 (사람 · 날)')
            for v in revs:
                g = [r for r in econ if (r['rev'] or 0) == v and r['level'] and r['n'] <= 365]
                x = [r['level'] / ref[kind[r['k']]]['level'][r['n'] - 1] for r in g]
                out(f"rev {v} | {num(100 * med(x) if x else None)}% ({len({r['k'] for r in g})} · {len(g)})")

    out('\n[신호] 바꾸기 전에 SIM_RC 로 시뮬레이션하고, 한 번에 한두 개만, 폭은 5~10%')
    for x in tips or [f'없음 (사람 {MIN_N}명 · 기록 {MIN_N * 4}날이 안 되는 묶음은 판단하지 않는다)']:
        out('- ' + x)
    return tips


def fetch(days):
    import google.auth
    from google.auth.transport.requests import AuthorizedSession
    cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform',
                                                'https://www.googleapis.com/auth/analytics.readonly'])
    s = AuthorizedSession(cred)
    project = os.environ.get('PROJECT') or project
    r = s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails')
    if not r.ok:
        sys.exit(f'analyticsDetails {r.status_code} {r.text[:300]}')
    ds = f"{project}.analytics_{r.json()['analyticsProperty']['id']}"
    q = f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries'
    r = s.post(q, json={'query': SQL.format(ds=ds, days=days), 'useLegacySql': False, 'timeoutMs': 60000, 'maxResults': 50000})
    if not r.ok:
        sys.exit(f'query {r.status_code} {r.text[:600]}')
    j, rows, page = r.json(), [], None
    ref = j['jobReference']
    while True:
        if j.get('jobComplete'):
            rows += j.get('rows', [])
            page = j.get('pageToken')
            if not page:
                break
        else:
            time.sleep(2)
        r = s.get(f"{q}/{ref['jobId']}", params={'location': ref.get('location'), 'maxResults': 50000,
                                                 **({'pageToken': page} if page else {})})
        if not r.ok:
            sys.exit(f'query page {r.status_code} {r.text[:300]}')
        j = r.json()
    out = []
    for x in rows:
        d = dict(zip(KEYS, (c['v'] for c in x['f'])))
        for k in KEYS:
            if k not in ('up', 'st') and d[k] is not None:
                d[k] = float(d[k]) if k == 'mins' else int(d[k])
        out.append(d)
    return out


if __name__ == '__main__':
    n = int(sys.argv[1]) if len(sys.argv) > 1 else 60
    with open(f'{HERE}/balance/model_ref.json') as f:
        model = json.load(f)
    print(f'최근 {n}일에 처음 온 사람')
    report(fetch(n), model)
