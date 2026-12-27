"""광고가 얼마나 자주 뜨는지 (CI 전용, 읽기만): 저절로 뜨는 전면 광고 · 골라 보는 보상 광고를
사람마다 하루 몇 번 봤는지, 장식을 놓을 때 얼마나 자주 떴는지, 뜬 뒤 1분 안에 그날 놀이를 끝냈는지 센다.
사용: python3 tool/bq_ads.py [일수=14]
기기 id 는 찍지 않는다. 나라는 한국 / 그 외로만 나눈다. (간격: config.dart interstitialGap · interstitialGrace)
"""
import os, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 14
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
    app_info.version v,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'ad_format') f,
    (SELECT COALESCE(value.double_value, value.float_value, value.int_value) FROM UNNEST(event_params) WHERE key = 'value') val,
    (SELECT value.string_value FROM UNNEST(event_params) WHERE key = 'currency') cur,
    (SELECT value.int_value FROM UNNEST(event_params) WHERE key = 'engagement_time_msec') eng
  FROM `{DS}.events_*`
  WHERE REPLACE(_TABLE_SUFFIX, 'intraday_', '') >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
),
real AS (SELECT DISTINCT u FROM ev WHERE e IN ('funnel_login_view', 'ad_impression', 'upgrade_buy')),
seq AS (
  SELECT ev.*, MAX(t) OVER (PARTITION BY u, d) last_t
  FROM ev JOIN real USING (u)
)
SELECT u2, kr, d, v, mins, inter, rew, other, deco, quit1, vi, vr, cur FROM (
  SELECT DENSE_RANK() OVER (ORDER BY u) u2, d, LOGICAL_OR(kr) kr, MAX(v) v, SUM(IFNULL(eng, 0)) / 60000 mins,
    COUNTIF(e = 'ad_impression' AND f = 'interstitial') inter, COUNTIF(e = 'ad_impression' AND f = 'rewarded') rew,
    COUNTIF(e = 'ad_impression' AND IFNULL(f, '') NOT IN ('interstitial', 'rewarded')) other,
    COUNTIF(e = 'decor_place') deco,
    COUNTIF(e = 'ad_impression' AND f = 'interstitial' AND last_t - t < 90 * 1000000) quit1,
    SUM(IF(e = 'ad_impression' AND f = 'interstitial', val, 0)) vi,
    SUM(IF(e = 'ad_impression' AND f = 'rewarded', val, 0)) vr, MAX(IF(e = 'ad_impression', cur, NULL)) cur
  FROM seq GROUP BY u, d)
WHERE mins > 0.5 OR inter + rew + other > 0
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
K = ['u', 'kr', 'd', 'v', 'mins', 'inter', 'rew', 'other', 'deco', 'quit1', 'vi', 'vr']
R = []
for a in rows:
    x = dict(zip(K, a)); x['cur'] = a[12]; x['kr'] = a[1] == 'true'
    for k in K[4:]:
        x[k] = num(x[k]) or 0
    R.append(x)
print(f"last {DAYS} days, device-days {len(R)}, devices {len({x['u'] for x in R})}, currency {sorted({x['cur'] for x in R if x['cur']})}")


def show(name, g):
    if not g:
        return
    t = lambda k: sum(x[k] for x in g)
    saw = [x for x in g if x['inter']]
    mins = t('mins') or 1
    print(f"{name:>14} | days {len(g):3} dev {len({x['u'] for x in g}):3} | min/day {mins / len(g):5.1f} | "
          f"inter {t('inter'):4.0f} ({t('inter') / len(g):.2f}/day, {60 * t('inter') / mins:.2f}/h, max {max(x['inter'] for x in g):.0f}) | "
          f"rewarded {t('rew'):4.0f} ({t('rew') / len(g):.2f}/day) | other {t('other'):3.0f} | "
          f"decor {t('deco'):4.0f} -> ad {100 * t('inter') / max(1, t('deco')):3.0f}% | "
          f"saw inter {len(saw)} days | left<90s {t('quit1'):.0f} | value inter {t('vi'):.0f} rew {t('vr'):.0f}")


for name, f in (('all', lambda x: True), ('KR', lambda x: x['kr']), ('other', lambda x: not x['kr'])):
    show(name, [x for x in R if f(x)])
print()
for lo, hi in ((0, 5), (5, 20), (20, 60), (60, 1e9)):
    show(f'{lo}-{hi if hi < 1e9 else ""}min', [x for x in R if lo <= x['mins'] < hi])
print()
for v in sorted({x['v'] or '-' for x in R}):
    show(v, [x for x in R if (x['v'] or '-') == v])
print('\ninterstitials per device-day:', {n: sum(x['inter'] == n for x in R) for n in sorted({int(x['inter']) for x in R})})
