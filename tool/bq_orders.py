"""하루 별 부탁 한도에 실제로 닿는지 (CI 전용, 읽기만): 새 기기가 노는 날 N일째마다
그날 부탁을 다 쓴 사람 수 · 다 쓰기까지 걸린 시간 · 다 쓴 뒤 같은 날 다시 켠 사람 수를 센다.
사용: python3 tool/bq_orders.py [일수=45]
기기 id 는 찍지 않는다. 나라는 한국 / 그 외로만 나눈다. (한도: tuning.dart orderQuotaCap, D-230)
"""
import os, statistics as st, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 45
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
  SELECT user_pseudo_id u, geo.country = 'South Korea' kr, event_date d, event_name e, event_timestamp t,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'ga_session_id') sid,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') eng,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'orders') orders
  FROM `{DS}.events_*`
  WHERE _TABLE_SUFFIX >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
),
real AS (SELECT DISTINCT u FROM ev WHERE e = 'funnel_login_view'),
day AS (
  SELECT u, d, LOGICAL_OR(kr) kr, MIN(IF(e = 'orders_done', t, NULL)) td, MAX(orders) orders,
    COUNT(DISTINCT sid) ses, SUM(IFNULL(eng, 0)) / 60000 mins
  FROM ev JOIN real USING (u) GROUP BY u, d HAVING mins > 0.5
),
aft AS (
  SELECT ev.u, ev.d, SUM(IF(ev.t <= day.td, IFNULL(eng, 0), 0)) / 60000 before_min,
    SUM(IF(ev.t > day.td, IFNULL(eng, 0), 0)) / 60000 after_min
  FROM ev JOIN day ON ev.u = day.u AND ev.d = day.d WHERE day.td IS NOT NULL GROUP BY 1, 2
),
again AS (
  SELECT u, d, COUNTIF(t0 > td) n FROM (
    SELECT ev.u, ev.d, ev.sid, MIN(ev.t) t0, ANY_VALUE(day.td) td
    FROM ev JOIN day ON ev.u = day.u AND ev.d = day.d WHERE day.td IS NOT NULL GROUP BY 1, 2, 3) GROUP BY 1, 2
)
SELECT ROW_NUMBER() OVER (PARTITION BY day.u ORDER BY day.d) n, day.kr, day.td IS NOT NULL done, day.orders, day.ses,
  day.mins, aft.before_min, aft.after_min, again.n again
FROM day LEFT JOIN aft USING (u, d) LEFT JOIN again USING (u, d)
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
num = lambda v: None if v is None else float(v)
rows = [[c['v'] for c in x['f']] for x in j.get('rows', [])]
R = [dict(n=int(a[0]), kr=a[1] == 'true', done=a[2] == 'true', orders=num(a[3]), ses=int(a[4]), mins=num(a[5]),
          before=num(a[6]), after=num(a[7]), again=int(a[8] or 0)) for a in rows]
med = lambda v: f'{st.median(v):.0f}' if v else '-'
print(f'last {DAYS} days, device-days {len(R)}, devices {sum(x["n"] == 1 for x in R)}')
for name, f in (('all', lambda x: True), ('KR', lambda x: x['kr']), ('other', lambda x: not x['kr'])):
    print(f'\n[{name}] day | players | done | done% | median min to done | min after done | reopened after done | orders')
    for lab, lo, hi in [(str(i), i, i) for i in range(1, 8)] + [('8-14', 8, 14), ('15+', 15, 999)]:
        g = [x for x in R if f(x) and lo <= x['n'] <= hi]
        dn = [x for x in g if x['done']]
        if g:
            print(f"{lab:>5} | {len(g):4} | {len(dn):4} | {100 * len(dn) / len(g):3.0f}% | {med([x['before'] for x in dn]):>4} | "
                  f"{med([x['after'] for x in dn]):>4} | {sum(x['again'] > 0 for x in dn):3} | {med([x['orders'] for x in dn if x['orders']])} "
                  f"| all min {med([x['mins'] for x in g])} ses {med([x['ses'] for x in g])}")
