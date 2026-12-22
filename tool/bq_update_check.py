"""업데이트 안내 점검 (CI 전용, 읽기만): 앱이 남긴 update_check 를 버전 · Play 응답별로 센다.
사용: python3 tool/bq_update_check.py [일수=7]   기기 id 는 찍지 않는다.
- Play 확인이 실패(err)한 기기만 원격 설정 latest_version_code 로 안내받는다 (lib/services/update_service.dart).
"""
import os, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 7
cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/cloud-platform',
                                            'https://www.googleapis.com/auth/analytics.readonly'])
s = AuthorizedSession(cred)
project = os.environ.get('PROJECT') or project


def ok(r):
    if not r.ok:
        sys.exit(f'HTTP {r.status_code} {r.text[:400]}')
    return r.json()


prop = ok(s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails'))['analyticsProperty']['id']
P = "(SELECT value.{t} FROM UNNEST(event_params) WHERE key = '{k}')"
SQL = f"""
WITH c AS (
  SELECT user_pseudo_id u, event_timestamp t, {P.format(t='int_value', k='mine')} mine,
    {P.format(t='int_value', k='play')} play, {P.format(t='int_value', k='latest')} latest,
    {P.format(t='string_value', k='err')} err
  FROM `{project}.analytics_{prop}.events_*`
  WHERE event_name = 'update_check'
    AND REGEXP_EXTRACT(_TABLE_SUFFIX, r'[0-9]+$') >= FORMAT_DATE('%Y%m%d', DATE_SUB(CURRENT_DATE(), INTERVAL {DAYS} DAY))
)
SELECT mine, IF(err IS NOT NULL, 'play failed', IF(play > 0, 'play has update', 'play says none')) r,
  latest, COUNT(DISTINCT u) devices, COUNT(*) checks, FORMAT_TIMESTAMP('%m-%d %H:%M', TIMESTAMP_MICROS(MAX(t))) last_utc,
  MAX(play) play_max
FROM c GROUP BY 1, 2, 3 ORDER BY 1 DESC, 2, 3
"""
j = ok(s.post(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries',
              json={'query': SQL, 'useLegacySql': False, 'timeoutMs': 60000, 'maxResults': 2000}))
ref = j['jobReference']
while not j.get('jobComplete'):
    time.sleep(2)
    j = ok(s.get(f'https://bigquery.googleapis.com/bigquery/v2/projects/{project}/queries/{ref["jobId"]}',
                 params={'location': ref.get('location'), 'maxResults': 2000}))
print(f'update_check, last {DAYS} days: mine | result | remote latest | devices | checks | last(UTC) | play max')
for r in j.get('rows', []):
    print(' | '.join(str(c['v']) for c in r['f']))
