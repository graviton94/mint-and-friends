"""지운 계정의 남은 재단장 백업 (D-324). 예전 deleteAccount 는 users/{uid}/backups 를 남겼다.

python3 tool/orphan_backups.py          세기만
python3 tool/orphan_backups.py apply    지우기 — 저장 문서도 없고 로그인 계정도 없는 것만
uid 는 찍지 않는다. CI 에서 ACCESS_TOKEN · PROJECT 로 (remote-config.yml values=orphans · orphans:apply)."""
import json
import os
import sys
import urllib.error
import urllib.parse
import urllib.request

P, T = os.environ['PROJECT'], os.environ['ACCESS_TOKEN']
H = {'Authorization': f'Bearer {T}', 'x-goog-user-project': P, 'Content-Type': 'application/json'}
ROOT = f'projects/{P}/databases/(default)/documents'
FS = 'https://firestore.googleapis.com/v1/'


def call(url, body=None, method=None):
    req = urllib.request.Request(url, headers=H, method=method,
                                 data=None if body is None else json.dumps(body).encode())
    with urllib.request.urlopen(req, timeout=60) as r:
        return json.loads(r.read() or b'{}')


def saved(uid):
    try:
        call(f'{FS}{ROOT}/users/{urllib.parse.quote(uid, safe="")}?mask.fieldPaths=level')
        return True
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return False
        raise


def account(uid):
    r = call(f'https://identitytoolkit.googleapis.com/v1/projects/{P}/accounts:lookup', {'localId': [uid]})
    return bool(r.get('users'))


rows = call(f'{FS}{ROOT}:runQuery', {'structuredQuery': {
    'select': {'fields': [{'fieldPath': 'createdAt'}]},
    'from': [{'collectionId': 'backups', 'allDescendants': True}]}})
by = {}
for r in rows:
    name = r.get('document', {}).get('name')
    if name:
        parts = name.split('/documents/')[1].split('/')
        if len(parts) == 4 and parts[0] == 'users':
            by.setdefault(parts[1], []).append(name)
gone = {u: n for u, n in by.items() if not saved(u) and not account(u)}
print(f'백업 있는 계정 {len(by)} · 백업 {sum(map(len, by.values()))}개')
print(f'지운 계정의 남은 백업: 계정 {len(gone)} · 백업 {sum(map(len, gone.values()))}개')
if sys.argv[1:] == ['apply']:
    n = 0
    for names in gone.values():
        for name in names:
            call(FS + urllib.parse.quote(name, safe='/()'), method='DELETE')
            n += 1
    print(f'지움: {n}개')
