"""운영자 계정 표시 (D-238): 친구 코드 → uid → ops/{uid} 만들기 · 지우기 (CI, ACCESS_TOKEN · PROJECT).
사용: op_grant.py ABCD2345 (부여) · op_grant.py -ABCD2345 (해제). 계정 id 는 앞 6자리만 찍는다.
운영자는 하루 선물 · 친구 추가 횟수와 친구 수 제한만 풀린다 (보상 한도는 같다)."""
import json, os, re, sys, urllib.request
P, T = os.environ['PROJECT'], os.environ['ACCESS_TOKEN']
BASE = f'https://firestore.googleapis.com/v1/projects/{P}/databases/(default)/documents'


def call(method, path, body=None):
    req = urllib.request.Request(f'{BASE}/{path}', method=method,
                                 data=json.dumps(body).encode() if body is not None else None,
                                 headers={'Authorization': f'Bearer {T}', 'Content-Type': 'application/json'})
    try:
        with urllib.request.urlopen(req) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        if e.code == 404:
            return None
        raise


for arg in sys.argv[1:]:
    off = arg.startswith('-')
    code = arg.lstrip('-').upper()
    if not re.fullmatch(r'[A-HJKMNP-Z2-9]{8}', code):
        sys.exit(f'bad code: {code}')
    doc = call('GET', f'codes/{code}')
    uid = (doc or {}).get('fields', {}).get('uid', {}).get('stringValue')
    if not uid:
        sys.exit(f'{code}: no such code')
    if off:
        call('DELETE', f'ops/{uid}')
        print(f'{code} -> {uid[:6]}…: operator removed')
    else:
        call('PATCH', f'ops/{uid}', {'fields': {'code': {'stringValue': code}}})
        print(f'{code} -> {uid[:6]}…: operator granted')
