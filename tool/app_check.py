#!/usr/bin/env python3
"""App Check 상태 보기 · Firestore 강제 켜기/끄기 (D-288). CI 의 remote-config.yml 이 부른다.

사용: ACCESS_TOKEN=... PROJECT=... python3 tool/app_check.py show|enforce|off
- show: 안드로이드 앱 · 등록된 SHA 지문 수 · Play Integrity 설정 · 서비스별 강제 상태 · 최근 검증 지표(있으면). 읽기만.
- enforce: Play Integrity 가 등록돼 있고 SHA 지문이 있을 때만 Firestore 를 ENFORCED 로. 아니면 아무것도 안 바꾼다.
- off: Firestore 를 UNENFORCED 로 되돌린다.
"""
import json
import os
import sys
import time
import urllib.error
import urllib.parse
import urllib.request

token, project = os.environ['ACCESS_TOKEN'], os.environ['PROJECT']
mode = (sys.argv[1:] or ['show'])[0]


def call(method, url, body=None):
    req = urllib.request.Request(url, method=method, data=None if body is None else json.dumps(body).encode())
    req.add_header('Authorization', f'Bearer {token}')
    req.add_header('Content-Type', 'application/json')
    req.add_header('x-goog-user-project', project)
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b'{}')
    except urllib.error.HTTPError as e:
        return e.code, {'error': e.read().decode()[:400]}


FB = f'https://firebase.googleapis.com/v1beta1/projects/{project}'
AC = f'https://firebaseappcheck.googleapis.com/v1/projects/{project}'

code, apps = call('GET', f'{FB}/androidApps')
print('== androidApps', code)
ready = False
for a in apps.get('apps', []):
    app_id = a['appId']
    c1, sha = call('GET', f'{FB}/androidApps/{app_id}/sha')
    kinds = [s.get('certType') for s in sha.get('certificates', [])]
    c2, pi = call('GET', f'{AC}/apps/{app_id}/playIntegrityConfig')
    print(f"- {a.get('packageName')}: SHA {len(kinds)}개 {kinds} | playIntegrity HTTP {c2} {pi if c2 != 200 else 'tokenTtl=' + str(pi.get('tokenTtl'))}")
    if c2 == 200 and any(k == 'SHA_256' for k in kinds):
        ready = True

for svc in ['firestore.googleapis.com', 'cloudfunctions.googleapis.com', 'firebasestorage.googleapis.com']:
    c, s = call('GET', f'{AC}/services/{svc}')
    print(f'== service {svc} HTTP {c} enforcementMode={s.get("enforcementMode", s.get("error", "?"))}')

# 최근 3일 App Check 검증 지표 (Cloud Monitoring, 있으면)
end = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime())
start = time.strftime('%Y-%m-%dT%H:%M:%SZ', time.gmtime(time.time() - 3 * 86400))
c, d = call('GET', f'https://monitoring.googleapis.com/v3/projects/{project}/metricDescriptors?'
            + urllib.parse.urlencode({'filter': 'metric.type = starts_with("firebaseappcheck.googleapis.com/")'}))
print('== metricDescriptors HTTP', c, [m.get('type') for m in d.get('metricDescriptors', [])][:10])
for m in d.get('metricDescriptors', [])[:6]:
    q = urllib.parse.urlencode({
        'filter': f'metric.type = "{m["type"]}"',
        'interval.startTime': start, 'interval.endTime': end,
        'aggregation.alignmentPeriod': f'{3 * 86400}s',
        'aggregation.perSeriesAligner': 'ALIGN_SUM',
    })
    c, ts = call('GET', f'https://monitoring.googleapis.com/v3/projects/{project}/timeSeries?{q}')
    for t in ts.get('timeSeries', [])[:20]:
        labels = {**t.get('metric', {}).get('labels', {}), **t.get('resource', {}).get('labels', {})}
        labels.pop('project_id', None)
        v = t['points'][0]['value'] if t.get('points') else {}
        print(f'  {m["type"].split("/")[-1]} {labels} {v}')

if mode == 'enforce':
    if not ready:
        print('::error::Play Integrity 설정이나 SHA-256 지문이 없어 강제를 켜지 않았다 (그대로 두면 모두 막힌다)')
        sys.exit(1)
    c, s = call('PATCH', f'{AC}/services/firestore.googleapis.com?updateMask=enforcementMode', {'enforcementMode': 'ENFORCED'})
    print('== Firestore 강제 켜기 HTTP', c, s.get('enforcementMode', s))
elif mode == 'off':
    c, s = call('PATCH', f'{AC}/services/firestore.googleapis.com?updateMask=enforcementMode', {'enforcementMode': 'UNENFORCED'})
    print('== Firestore 강제 끄기 HTTP', c, s.get('enforcementMode', s))
