"""가장 앞선 기기 몇 대의 날짜별 진행과, 재단장한 뒤 얼마나 빨리 따라잡는지 (CI 전용, 읽기만, 이벤트 기록만).
사용: python3 tool/bq_front.py [일수=60]
기기 id · 날짜 · 나라는 찍지 않는다. 순서는 회차 → 레벨.
"""
import os, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 60
TOP = 3
cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform',
                                            'https://www.googleapis.com/auth/analytics.readonly'])
s = AuthorizedSession(cred)
project = os.environ.get('PROJECT') or project
r = s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails')
if not r.ok:
    print('analyticsDetails', r.status_code, r.text[:300]); sys.exit(1)
DS = f"{project}.analytics_{r.json()['analyticsProperty']['id']}"
P = lambda k: f"(SELECT value.int_value FROM UNNEST(event_params) WHERE key = '{k}')"
SQL = f"""
WITH ev AS (
  SELECT user_pseudo_id u, event_name e, event_timestamp t, {P('level')} level, {P('renew')} renew, {P('area')} area,
    {P('stars')} stars, {P('coins_e')} coins_e, {P('orders')} orders, {P('spawns')} spawns, {P('gems')} gems,
    {P('payer')} payer, {P('round')} round, {P('seeds')} seeds, {P('slot')} slot, {P('lv')} lv, {P('engagement_time_msec')} eng
  FROM `{DS}.events_*`
  WHERE _TABLE_SUFFIX >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
),
top AS (SELECT u, ROW_NUMBER() OVER (ORDER BY MAX(renew) DESC, MAX(level) DESC) k
  FROM ev WHERE e = 'daily_snapshot' GROUP BY u QUALIFY k <= {TOP})
SELECT k, e, t, level, renew, area, stars, coins_e, orders, spawns, gems, payer, round, seeds, slot, lv, eng
FROM ev JOIN top USING (u)
WHERE e IN ('daily_snapshot', 'renew', 'area_complete', 'path_built', 'decor_place', 'landmark', 'ad_reward', 'orders_done')
  OR eng > 0
ORDER BY k, t
"""
r = s.post(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries',
           json={'query': SQL, 'useLegacySql': False, 'timeoutMs': 60000, 'maxResults': 50000})
if not r.ok:
    print('query', r.status_code, r.text[:600]); sys.exit(1)
j = r.json()
while not j.get('jobComplete'):
    time.sleep(2)
    j = s.get(f"https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries/{j['jobReference']['jobId']}",
              params={'location': j['jobReference'].get('location'), 'maxResults': 50000}).json()
KEYS = 'k e t level renew area stars coins_e orders spawns gems payer round seeds slot lv eng'.split()
by = {}
for x in j.get('rows', []):
    d = {q: (c['v'] if q == 'e' else None if c['v'] is None else int(c['v'])) for q, c in zip(KEYS, x['f'])}
    by.setdefault(d['k'], []).append(d)
if j.get('pageToken'):
    print('!! more rows than one page: cut')
for k, v in by.items():
    print(f'\n===== rank {k}')
    t0 = v[0]['t']
    day = lambda t: (t - t0) / 86400e6 + 1
    print('[day by day] day | round garden level | stars held | wallet 10^n | orders total | spawns total | gems | payer')
    for x in v:
        if x['e'] == 'daily_snapshot':
            print(f"{day(x['t']):5.1f} | R{x['renew']} g{x['area']} L{x['level']} | {x['stars']} | e{x['coins_e']} | "
                  f"{x['orders']} | {x['spawns']} | {x['gems']} | {x['payer']}")
    starts = [(1, v[0]['t'], None, v[0]['level'])] + [(x['round'], x['t'], x['seeds'], x['level']) for x in v if x['e'] == 'renew']
    print('[each round] since the round began: calendar days (minutes in the app) when things were done')
    for i, (rn, a, seeds, lvl) in enumerate(starts):
        b = starts[i + 1][1] if i + 1 < len(starts) else v[-1]['t'] + 1
        g = [x for x in v if a <= x['t'] < b]
        mins = lambda t: sum(x['eng'] or 0 for x in g if x['t'] <= t) / 60000
        print(f"R{rn}: began day {day(a):.1f} level {lvl} seeds +{seeds} | length {(b - a) / 86400e6:.1f} d, {mins(b):.0f} min | "
              f"ads {sum(x['e'] == 'ad_reward' for x in g)} | decor {sum(x['e'] == 'decor_place' for x in g)}")
        for x in g:
            if x['e'] in ('area_complete', 'path_built'):
                print(f"   {x['e']} g{x['area']} L{x['level']}: {(x['t'] - a) / 3600e6:.1f} h ({mins(x['t']):.0f} min)")
