"""회차 · 정원마다 실제로 하루에 장식을 몇 개 놓는지, 며칠 머무는지 (CI 전용, 읽기만).
사용: python3 tool/bq_growth.py [일수=60]
기기 id 는 찍지 않는다. 묶음마다 합친 숫자만 낸다. (별 값: config.dart Garden, 재단장: Renewal)
"""
import os, statistics as st, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 60
cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform',
                                            'https://www.googleapis.com/auth/analytics.readonly'])
s = AuthorizedSession(cred)
project = os.environ.get('PROJECT') or project
r = s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails')
if not r.ok:
    print('analyticsDetails', r.status_code, r.text[:300]); sys.exit(1)
DS = f"{project}.analytics_{r.json()['analyticsProperty']['id']}"
SQL = f"""
WITH ev AS (
  SELECT user_pseudo_id u, event_date d, event_name e, event_timestamp t, event_params p,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') sid,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') eng
  FROM `{DS}.events_*`
  WHERE _TABLE_SUFFIX >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
),
real AS (SELECT DISTINCT u FROM ev WHERE e = 'funnel_login_view'),
snap AS (
  SELECT u, d,
    ARRAY_AGG(STRUCT(
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'renew') AS renew,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'area') AS area,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'level') AS level,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'stars') AS stars,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'orders') AS orders,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'spawns') AS spawns,
      (SELECT value.int_value FROM UNNEST(p) WHERE key = 'payer') AS payer) ORDER BY t LIMIT 1)[OFFSET(0)] s
  FROM ev WHERE e = 'daily_snapshot' GROUP BY u, d
),
day AS (
  SELECT u, d, COUNT(DISTINCT sid) ses, SUM(IFNULL(eng, 0)) / 60000 mins,
    COUNTIF(e = 'area_complete') done, COUNTIF(e = 'path_built') path, COUNTIF(e = 'friend_joined') fr,
    COUNTIF(e = 'discover') disc, COUNTIF(e = 'renew') ren, COUNTIF(e = 'ad_reward') ads,
    STRING_AGG(IF(e = 'decor_place', CONCAT(
      (SELECT CAST(value.int_value AS STRING) FROM UNNEST(p) WHERE key = 'area'), ':',
      (SELECT CAST(value.int_value AS STRING) FROM UNNEST(p) WHERE key = 'slot')), NULL), ',') decor
  FROM ev JOIN real USING (u) GROUP BY u, d
)
SELECT DENSE_RANK() OVER (ORDER BY day.u) k, ROW_NUMBER() OVER (PARTITION BY day.u ORDER BY day.d) n, day.d,
  s.renew, s.area, s.level, s.stars, s.orders, s.spawns, s.payer, ses, mins, done, path, fr, disc, ren, ads, decor
FROM day JOIN snap USING (u, d) ORDER BY 1, 2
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
rows = [[c['v'] for c in x['f']] for x in j.get('rows', [])]
KEYS = 'k n d renew area level stars orders spawns payer ses mins done path fr disc ren ads decor'.split()
R = []
for a in rows:
    x = dict(zip(KEYS, a))
    for q in KEYS:
        if q not in ('d', 'decor'):
            x[q] = float(x[q] or 0)
    x['dec'] = [tuple(map(int, z.split(':'))) for z in (x['decor'] or '').split(',') if z]
    R.append(x)
AREA = [24, 160, 480, 1600, 3900, 8000]
SCALE = 1.6


def cost(area, slot, renew):
    """장식 별 값 (area 1부터). 앞 회차에 완성한 정원은 절반."""
    i = area - 1
    if i > 90:
        return 0
    s = (AREA[i] if i < 6 else AREA[-1] * 1.6 ** (i - 5)) * SCALE
    return max(1, round(s * (2 + slot // 2) / 28)) * (0.5 if renew > 1 and i < renew + 1 else 1)


by = {}
for x in R:
    by.setdefault(x['k'], []).append(x)
for v in by.values():
    for a, b in zip(v, v[1:]):
        gap = (time.mktime(time.strptime(b['d'], '%Y%m%d')) - time.mktime(time.strptime(a['d'], '%Y%m%d'))) / 86400
        if gap == 1 and a['renew'] == b['renew']:
            a['do'] = b['orders'] - a['orders']
            a['ds'] = b['spawns'] - a['spawns']
            spent = sum(cost(p, q, a['renew']) for p, q in a['dec'])
            if a['path']:
                spent += cost(int(a['area']) + 1, 0, a['renew']) * 0.5
            a['earn'] = b['stars'] - a['stars'] + spent
med = lambda v: f'{st.median(v):.0f}' if v else '-'
p90 = lambda v: f'{sorted(v)[int(len(v) * .9)]:.0f}' if v else '-'


def line(lab, g):
    ea = [x['earn'] for x in g if 'earn' in x]
    print(f"{lab:>12} | {len({x['k'] for x in g}):4} | {len(g):5} | {sum(len(x['dec']) for x in g) / len(g):4.1f} | "
          f"{100 * sum(not x['dec'] for x in g) / len(g):3.0f}% | {med(ea):>5} ({p90(ea)}) n{len(ea)} | "
          f"{med([x['do'] for x in g if 'do' in x]):>3} | {med([x['ds'] for x in g if 'ds' in x]):>4} | "
          f"{med([x['mins'] for x in g]):>3} | {med([x['ses'] for x in g])} | {med([x['level'] for x in g])} | {med([x['ads'] for x in g])}")


HEAD = 'players | days | decor/day | days with 0 | stars earned/day median (p90) | orders | spawns | min | ses | level | ads'
print(f'last {DAYS} days, devices {len(by)}, device-days {len(R)}')
print('\n[renew round x garden now]', HEAD)
for rn in range(1, 12):
    for ar in range(1, 14):
        g = [x for x in R if x['renew'] == rn and x['area'] == ar]
        if g:
            line(f'R{rn} garden{ar}', g)
print('\n[renew round]', HEAD)
for rn in range(1, 12):
    g = [x for x in R if x['renew'] == rn]
    if g:
        line(f'R{rn}', g)
print('\n[play day]', HEAD)
for lab, lo, hi in [(str(i), i, i) for i in range(1, 8)] + [('8-14', 8, 14), ('15-21', 15, 21), ('22-30', 22, 30), ('31+', 31, 999)]:
    g = [x for x in R if lo <= x['n'] <= hi]
    if g:
        line(lab, g)
print('\n[days with nothing new: no decor, garden, friend, discovery, renewal] by play day')
for lab, lo, hi in [('1-3', 1, 3), ('4-7', 4, 7), ('8-14', 8, 14), ('15-21', 15, 21), ('22-30', 22, 30), ('31+', 31, 999)]:
    g = [x for x in R if lo <= x['n'] <= hi]
    if g:
        no = sum(not (x['dec'] or x['done'] or x['fr'] or x['disc'] or x['ren']) for x in g)
        print(f'{lab:>6} | {len(g):4} days | {100 * no / len(g):3.0f}%')
print('\n[days until renewal, players who renewed] round -> play days in the round')
for rn in range(1, 10):
    c = [sum(x['renew'] == rn for x in v) for v in by.values() if any(x['renew'] == rn for x in v) and any(x['renew'] == rn + 1 for x in v)]
    if c:
        print(f'R{rn}: n{len(c)} median {med(c)} min {min(c)} max {max(c)}')
