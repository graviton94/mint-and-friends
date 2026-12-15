"""재단장 되돌리기 (D-259, 사용자 본인 요청). 이름 · uid 는 찍지 않는다.
CI (remote-config.yml) 에서 ACCESS_TOKEN · PROJECT 로 실행.
  values=restore:probe            재단장한 저장(회차 2 이상)의 과거 판(시점별)을 읽어 숫자만 비교 (읽기만)
  values=restore:apply:<UTC 시각>  그 시점 저장으로 되돌린다 (재단장한 저장이 정확히 1개일 때만)
과거 판은 Firestore 시점 복구(PITR)가 켜져 있어야 7일까지, 꺼져 있으면 최근 1시간만 읽힌다."""
import json, os, sys, time, urllib.request, urllib.error

P, T = os.environ['PROJECT'], os.environ['ACCESS_TOKEN']
H = {'Authorization': f'Bearer {T}', 'x-goog-user-project': P, 'Content-Type': 'application/json'}
BASE = f'https://firestore.googleapis.com/v1/projects/{P}/databases/(default)'


def call(url, body=None, method=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode() if body is not None else None,
                                 headers=H, method=method or ('POST' if body is not None else 'GET'))
    with urllib.request.urlopen(req) as r:
        return json.load(r)


try:
    db = call(f'https://firestore.googleapis.com/v1/projects/{P}/databases/(default)')
    print('PITR:', db.get('pointInTimeRecoveryEnablement'), ' 보관 기간:', db.get('versionRetentionPeriod'),
          ' 가장 이른 시점:', db.get('earliestVersionTime'))
except urllib.error.HTTPError as e:
    print('데이터베이스 정보 읽기 실패', e.code)

docs, tok = [], ''
while True:
    r = call(f'{BASE}/documents/users?pageSize=300' + (f'&pageToken={tok}' if tok else ''))
    docs += r.get('documents', [])
    tok = r.get('nextPageToken')
    if not tok:
        break
mine = []
for d in docs:
    raw = d.get('fields', {}).get('data', {}).get('stringValue')
    if raw and (json.loads(raw).get('renew') or 1) >= 2:
        mine.append(d['name'])
print('재단장한 저장', len(mine), '개')
if len(mine) != 1:
    print('정확히 1개가 아니라 멈춘다')
    sys.exit(0)
name = mine[0]


def summary(j):
    up = j.get('up') or {}
    return (f"회차 {j.get('renew')} Lv {j.get('level')} 구역 {j.get('area')}/{j.get('areaBest')} 장식 {len(j.get('placed') or [])} "
            f"별 {j.get('stars')} 코인 {j.get('coins'):.3g} 다이아 {j.get('gems')} 바구니 {up.get('basketTier')} "
            f"꽃강화 {up.get('flowerPower')} 씨앗 {j.get('seeds')}/{j.get('seedsT')} 부탁별누적 {(j.get('stats') or {}).get('orderStars')} 저장시각 {j.get('savedAt')}")


def at(ts):
    try:
        d = call(f'https://firestore.googleapis.com/v1/{name}?readTime={ts}')
        return json.loads(d['fields']['data']['stringValue']), d
    except urllib.error.HTTPError as e:
        return None, e.read().decode()[:200]


mode = sys.argv[1] if len(sys.argv) > 1 else 'probe'
if mode == 'probe':
    now = time.time()
    for h in [0, 0.5, 1, 2, 3, 4, 6, 8, 10, 12, 16, 24, 36, 48]:
        ts = time.strftime('%Y-%m-%dT%H:%M:00Z', time.gmtime(now - h * 3600))
        j, d = at(ts)
        print(ts, '|', summary(j) if j else f'읽기 실패 {d}')
elif mode.startswith('apply:'):
    ts = mode[len('apply:'):]
    j, d = at(ts)
    if not j:
        print('그 시점을 읽지 못함', d)
        sys.exit(1)
    if (j.get('renew') or 1) >= 2:
        print('그 시점도 이미 재단장한 뒤라 멈춘다:', summary(j))
        sys.exit(1)
    cur = call(f'https://firestore.googleapis.com/v1/{name}')
    curj = json.loads(cur['fields']['data']['stringValue'])
    # 기기 저장이 덮어쓰지 않게 저장 시각을 지금으로 (기기는 더 새 클라우드 저장을 받는다)
    j['savedAt'] = int(time.time() * 1000)
    fields = dict(cur['fields'])
    fields['data'] = {'stringValue': json.dumps(j, separators=(',', ':'))}
    # stamp 를 바꿔 두면 켜져 있던 기기는 '다른 곳에서 바뀜'으로 알아채고, 새로 켜면 더 새 클라우드를 받는다
    fields['stamp'] = {'stringValue': f'{int(time.time() * 1e6)}-restore'}
    fields['level'] = {'integerValue': str(j.get('level') or 1)}
    fields['area'] = {'integerValue': str(j.get('area') or 0)}
    mask = '&'.join(f'updateMask.fieldPaths={k}' for k in ('data', 'stamp', 'level', 'area'))
    call(f'https://firestore.googleapis.com/v1/{name}?{mask}', {'fields': fields}, method='PATCH')
    print('되돌림 완료:', summary(curj), '→', summary(j))
