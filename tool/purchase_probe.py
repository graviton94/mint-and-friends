"""결제 확인 함수(verifyPurchase)가 Play 권한을 받았는지 본다 (D-324).

임시 QA 계정 하나를 만들어 있을 수 없는 영수증을 물어보고, 계정은 바로 지운다. 유저 데이터는 읽지도 쓰지도 않는다.
invalid = Play 가 '없는 결제'라고 답했다 (권한 있음) · unknown = Play 에 물어보지 못했다 (권한 없음).
토큰 · 키는 찍지 않는다.
"""
import json
import os
import sys
import uuid

import firebase_admin
import requests
from firebase_admin import auth, credentials

sa = json.loads(os.environ['SA'])
gs = json.loads(os.environ['GSJ'])
key = gs['client'][0]['api_key'][0]['current_key']
firebase_admin.initialize_app(credentials.Certificate(sa))
uid = f'qa-purchase-probe-{uuid.uuid4().hex[:8]}'
try:
    custom = auth.create_custom_token(uid).decode()
    r = requests.post(
        f'https://identitytoolkit.googleapis.com/v1/accounts:signInWithCustomToken?key={key}',
        json={'token': custom, 'returnSecureToken': True}, timeout=20)
    if r.status_code != 200:
        sys.exit(f'sign in failed: {r.status_code} {r.json().get("error", {}).get("status")}')
    r = requests.post(
        f'https://us-central1-{sa["project_id"]}.cloudfunctions.net/verifyPurchase',
        headers={'Authorization': f'Bearer {r.json()["idToken"]}'},
        json={'data': {'product': os.environ['PRODUCT'], 'token': 'qa-probe-not-a-real-purchase'}}, timeout=40)
    out = r.json().get('result', {}).get('result') if r.status_code == 200 else None
    print(f'verifyPurchase: http={r.status_code} result={out}')
finally:
    try:
        auth.delete_user(uid)
        print('qa account removed')
    except auth.UserNotFoundError:
        print('qa account was never created')
if out != 'invalid':
    sys.exit('Play permission is not working yet')
