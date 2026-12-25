"""민트앤프렌즈 Cloud Functions (Blaze 요금제, Python). 배포: .github/workflows/functions.yml

- login(provider, token): 카카오 액세스 토큰을 카카오 서버에서 확인하고 Firebase 커스텀 토큰을 돌려준다.
    uid = "kakao:<카카오 회원번호>". KAKAO_APP_ID 가 설정돼 있으면 다른 카카오 앱이 받은 토큰은 거부한다.
- deleteAccount(): 로그인한 사용자의 게임 저장(users/{uid}) · 친구 데이터 · 보낸 문의 글과 Firebase 계정을 지운다
    (Play 정책: 앱 안 계정 삭제).
- verifyPurchase(product, token): 소모형 결제가 진짜인지 Play 에 물어본다 (D-324). ok · invalid · unknown.
- sendGift(to, day): 친구에게 하루 한 번 선물 (에너지 20). 친구 관계 · 쌍마다 하루 한 번 · 보내는 사람 하루 3개 ·
    받는 사람 하루 10개를 트랜잭션으로 확인하고 받는 사람의 inbox/{to}/items 에 넣는다.
    받는 사람이 신고한 사람(reports/{to}_{from})의 선물은 넣지 않는다.
    '하루'는 서버 시계로 센 한국 날짜다 (자정 기준). day(보내는 기기의 날짜 'YYYY-MM-DD')는 형식 · 서버 날짜 ±1일만 확인하고 친구 목록 표시(lastGiftSentDay)에만 쓴다.
"""
import datetime
import json
import os
import re
import urllib.error
import urllib.parse
import urllib.request

from firebase_admin import auth, firestore, initialize_app
from firebase_functions import https_fn
from google.cloud.firestore_v1.base_query import FieldFilter

initialize_app()

REGION = 'us-central1'

# 우리 카카오 앱의 숫자 ID (카카오 디벨로퍼스 → 앱 → 앱 ID). functions/.env 로 들어온다.
KAKAO_APP_ID = (os.environ.get('KAKAO_APP_ID') or '').strip()
if KAKAO_APP_ID and not KAKAO_APP_ID.isdigit():
    print('KAKAO_APP_ID is not numeric: ignoring it')
    KAKAO_APP_ID = ''

_PROFILE_URLS = {'kakao': 'https://kapi.kakao.com/v2/user/me'}


class _NotOurToken(Exception):
    pass


def _get(url: str, token: str) -> dict:
    req = urllib.request.Request(url, headers={'Authorization': f'Bearer {token}'})
    with urllib.request.urlopen(req, timeout=8) as r:
        return json.load(r)


def _kakao_is_ours(token: str) -> None:
    if not KAKAO_APP_ID:
        return
    info = _get('https://kapi.kakao.com/v1/user/access_token_info', token)
    if str(info.get('app_id')) != KAKAO_APP_ID:
        raise _NotOurToken()


def _profile(provider: str, token: str) -> tuple[str, str | None, str | None]:
    """(제공자 회원 id, 닉네임, 사진 URL). 토큰이 틀리면 예외."""
    if provider == 'kakao':
        _kakao_is_ours(token)
    body = _get(_PROFILE_URLS[provider], token)
    profile = (body.get('kakao_account') or {}).get('profile') or {}
    props = body.get('properties') or {}
    return (str(body['id']), profile.get('nickname') or props.get('nickname'),
            profile.get('profile_image_url') or props.get('profile_image'))


@https_fn.on_call(region=REGION, max_instances=10)
def login(req: https_fn.CallableRequest) -> dict:
    data = req.data if isinstance(req.data, dict) else {}
    provider, token = data.get('provider'), data.get('token')
    if provider not in _PROFILE_URLS or not isinstance(token, str) or not token or len(token) > 4096:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'provider and token required')
    try:
        pid, name, photo = _profile(provider, token)
    except _NotOurToken as e:
        print('login: a kakao token made for another app')
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, 'token not accepted') from e
    except urllib.error.HTTPError as e:
        print(f'login: {provider} refused the token ({e.code})')
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, 'token not accepted') from e
    except Exception as e:
        print(f'login: {provider} check failed: {type(e).__name__}')
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAVAILABLE, 'could not check the token') from e

    uid = f'{provider}:{pid}'[:128]
    fields = {'display_name': (name or '')[:100] or None}
    if photo and photo.startswith('http://'):
        photo = 'https://' + photo[len('http://'):]
    if photo and photo.startswith('https://'):
        fields['photo_url'] = photo
    try:
        auth.update_user(uid, **fields)
    except auth.UserNotFoundError:
        auth.create_user(uid=uid, **fields)
    return {'token': auth.create_custom_token(uid, {'provider': provider}).decode()}


@https_fn.on_call(region=REGION, max_instances=10)
def deleteAccount(req: https_fn.CallableRequest) -> dict:  # noqa: N802 (앱에서 부르는 이름)
    if req.auth is None:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, 'login required')
    uid = req.auth.uid
    db = firestore.client()
    try:
        _delete_social(db, uid)
    except Exception as e:  # 친구 데이터 정리가 실패해도 계정 삭제는 진행한다
        print(f'deleteAccount: social cleanup failed: {type(e).__name__}')
    # 재단장 백업 (D-260)도 진행 데이터다: 문서를 지워도 하위 컬렉션은 남아서 따로 지운다 (D-324).
    # 여기서 실패하면 계정을 지우지 않고 오류를 돌려준다 (다시 누르면 이어서 지운다).
    _delete_backups(db, uid)
    _delete_feedback(db, uid)
    db.collection('users').document(uid).delete()
    auth.delete_user(uid)
    return {'ok': True}


def _delete_backups(db, uid: str) -> None:
    for doc in db.collection('users').document(uid).collection('backups').list_documents(page_size=100):
        doc.delete()


def _delete_feedback(db, uid: str) -> None:
    """'문제 알리기'로 보낸 글 (feedback, from == uid): 본인이 쓴 글 + 기기 진단이라 계정과 함께 지운다.

    문서 이름은 예전 앱이 임의 20글자라 이름이 아니라 from 으로 찾는다. 한 번에 200개씩, 없을 때까지.
    """
    while True:
        docs = list(db.collection('feedback').where(filter=FieldFilter('from', '==', uid)).limit(200).stream())
        for doc in docs:
            doc.reference.delete()
        if len(docs) < 200:
            return


def _delete_social(db, uid: str) -> None:
    """공개 프로필 · 친구 코드 · 친구 목록 · 받은 선물함을 지운다."""
    profile = db.collection('profiles').document(uid)
    snap = profile.get()
    code = (snap.to_dict() or {}).get('code') if snap.exists else None
    if isinstance(code, str) and code:
        code_ref = db.collection('codes').document(code)
        code_snap = code_ref.get()
        if code_snap.exists and (code_snap.to_dict() or {}).get('uid') == uid:
            code_ref.delete()
    profile.delete()
    for col in (db.collection('users').document(uid).collection('friends'),
                db.collection('inbox').document(uid).collection('items')):
        for doc in col.list_documents(page_size=200):
            doc.delete()
    db.collection('inbox').document(uid).delete()  # 선물함 표지 (D-172)


# ---------------------------------------------------------------- 친구 선물

GIFT_REWARD = {'e': 20}  # 앱 SocialConfig.giftEnergy 와 같게 (받는 앱의 상한도 20)
GIFT_DAILY_MAX = 3  # 한 사람이 하루에 보낼 수 있는 선물 수 (앱 SocialConfig.giftsPerDay 와 같게)
GIFT_RECV_DAILY_MAX = 10  # 한 사람이 하루에 받을 수 있는 선물 수 (부계정으로 몰아 주기 방지)
_DAY = re.compile(r'^\d{4}-\d{2}-\d{2}$')


def _check_day(day) -> str:
    """기기 날짜를 쓰되 서버 UTC 날짜와 하루 넘게 차이 나면 거부 (시간대 ±14시간 허용)."""
    if not isinstance(day, str) or not _DAY.match(day):
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'day must be YYYY-MM-DD')
    try:
        d = datetime.date.fromisoformat(day)
    except ValueError as e:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'bad day') from e
    today = datetime.datetime.now(datetime.timezone.utc).date()
    if abs((d - today).days) > 1:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'day out of range')
    return day


# 하루가 바뀌는 시각: 한국 자정 (플레이어 대부분 · 기기 화면의 '내일 다시'와 맞춘다)
_DAY_TZ = datetime.timezone(datetime.timedelta(hours=9))


def _server_day() -> str:
    """하루 제한의 기준: 서버 시계로 센 한국 날짜. 기기 날짜(어제 · 오늘 · 내일)로 키를 만들면 하루에 세 번 쓸 수 있었다."""
    return datetime.datetime.now(_DAY_TZ).date().isoformat()


@firestore.transactional
def _gift_txn(txn, db, sender: str, to: str, day: str, sday: str, from_name: str) -> None:
    gift_ref = db.collection('gifts').document(f'{sender}_{to}_{sday}')
    count_ref = db.collection('giftCounts').document(f'{sender}_{sday}')
    # 받는 쪽 하루 상한 (giftCounts 에 두어 같은 TTL 정책으로 지워진다)
    recv_ref = db.collection('giftCounts').document(f'{to}_{sday}_in')
    friend_ref = db.collection('users').document(sender).collection('friends').document(to)
    # 신고 기록 (규칙의 reports/{신고자}_{대상}): 받는 사람이 보내는 사람을 신고했으면 있다
    report_ref = db.collection('reports').document(f'{to}_{sender}')
    # 트랜잭션에서는 읽기를 모두 먼저
    gift = gift_ref.get(transaction=txn)
    count = count_ref.get(transaction=txn)
    friend = friend_ref.get(transaction=txn)
    recv = recv_ref.get(transaction=txn)
    reported = report_ref.get(transaction=txn).exists
    if not friend.exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.FAILED_PRECONDITION, 'not a friend')
    if reported:
        # 신고했다는 사실이 상대에게 드러나지 않게, 받는 사람의 하루 상한과 똑같은 말로 거절한다.
        # 이름 · 선물이 신고한 사람의 선물함에 다시 뜨지 않는다. 보내는 사람의 하루 개수는 줄지 않는다
        print('sendGift: refused, the receiver reported the sender')
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED, 'receiver daily limit',
                                  {'reason': 'receiver'})
    if gift.exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.ALREADY_EXISTS, 'already sent today')
    n = int((count.to_dict() or {}).get('n', 0)) if count.exists else 0
    # 운영자 계정(ops/{uid}, 콘솔 · 운영 도구로만 만든다)은 보내는 하루 개수 제한 없음 (D-238).
    # 평소엔 읽지 않고, 상한에 닿았을 때만 한 번 확인한다 (읽기 비용 0).
    if n >= GIFT_DAILY_MAX and not db.collection('ops').document(sender).get(transaction=txn).exists:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED, 'daily gift limit')
    got = int((recv.to_dict() or {}).get('n', 0)) if recv.exists else 0
    if got >= GIFT_RECV_DAILY_MAX:
        # 예전 앱은 details 를 모르고 'resource-exhausted' 만 보고 '오늘 선물 다 보냄'으로 보여 준다
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.RESOURCE_EXHAUSTED, 'receiver daily limit',
                                  {'reason': 'receiver'})
    # 기록은 며칠 뒤 필요 없다: Firestore TTL 정책(expireAt)을 켜 두면 자동으로 지워진다
    expire = datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=3)
    txn.set(gift_ref, {'from': sender, 'to': to, 'day': sday, 'clientDay': day,
                       'at': firestore.SERVER_TIMESTAMP, 'expireAt': expire})
    txn.set(count_ref, {'n': n + 1, 'expireAt': expire})
    txn.set(recv_ref, {'n': got + 1, 'expireAt': expire})
    # 받은 선물함 표지 (D-172): 앱이 꺼져 있을 때 기기는 이 문서 하나만 읽고, 바뀌었을 때만 선물 목록을 읽는다
    txn.set(db.collection('inbox').document(to), {'last': firestore.SERVER_TIMESTAMP}, merge=True)
    txn.set(db.collection('inbox').document(to).collection('items').document(), {
        'kind': 'gift',
        'fromUid': sender,
        'fromName': from_name,
        'reward': GIFT_REWARD,
        'at': firestore.SERVER_TIMESTAMP,
        # 오래 안 들어온 사람의 선물함이 끝없이 쌓이지 않게 30일 뒤 자동 삭제 (TTL, D-172)
        'expireAt': datetime.datetime.now(datetime.timezone.utc) + datetime.timedelta(days=30),
    })
    # 앱의 '오늘 보냄' 표시는 기기 날짜로 비교하므로 기기 날짜를 적는다 (제한과는 무관)
    txn.set(friend_ref, {'lastGiftSentDay': day}, merge=True)


@https_fn.on_call(region=REGION, max_instances=10)
def sendGift(req: https_fn.CallableRequest) -> dict:  # noqa: N802 (앱에서 부르는 이름)
    if req.auth is None:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, 'login required')
    sender = req.auth.uid
    data = req.data if isinstance(req.data, dict) else {}
    to = data.get('to')
    if not isinstance(to, str) or not to or len(to) > 128 or '/' in to or to == sender:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'bad recipient')
    day = _check_day(data.get('day'))
    db = firestore.client()
    # 받는 사람 확인은 트랜잭션의 친구 관계(users/{sender}/friends/{to})로 충분하다 (읽기 1번 줄임, D-172).
    # 계정을 지운 친구는 앱이 친구 목록을 불러올 때 관계를 지운다.
    me = db.collection('profiles').document(sender).get()
    from_name = str((me.to_dict() or {}).get('name') or '')[:24] if me.exists else ''
    sday = _server_day()
    _gift_txn(db.transaction(), db, sender, to, day, sday, from_name)
    return {'ok': True, 'day': day, 'serverDay': sday, 'reward': GIFT_REWARD}


# ---------------------------------------------------------------- 결제 확인 (D-324)

PACKAGE = 'io.github.graviton94.mintandfriends'
_PRODUCT = re.compile(r'^[a-z0-9_.]{1,64}$')
_play_session = None


def _play_get(product: str, token: str):
    """Play 의 소모형 결제 상태. (HTTP 상태, 본문) — 함수가 도는 서비스 계정에 Play Console 권한이 있어야 한다."""
    global _play_session
    if _play_session is None:
        import google.auth
        from google.auth.transport.requests import AuthorizedSession
        cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
        _play_session = AuthorizedSession(cred)
    url = (f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PACKAGE}'
           f'/purchases/products/{product}/tokens/{urllib.parse.quote(token, safe="")}')
    r = _play_session.get(url, timeout=6)
    try:
        return r.status_code, r.json()
    except ValueError:
        return r.status_code, {}


def judge_purchase(status: int, body: dict) -> str:
    """'ok' 지급 · 'invalid' 진짜 결제가 아님 · 'unknown' 확인 못 함 (앱은 산 사람이 손해 보지 않게 지급한다).

    invalid 는 Play 가 분명히 아니라고 한 것만: 없는 토큰(400 · 404 · 410), 취소된 결제, 이미 쓴 결제.
    권한이 없거나(401 · 403) Play 가 잠깐 안 될 때(5xx)는 unknown.
    """
    if status == 200:
        if body.get('purchaseState', 0) == 1 or body.get('consumptionState', 0) == 1:
            return 'invalid'
        # 2 = 결제 대기: 돈이 아직 안 들어왔다. 앱은 끝난 결제만 물어보므로 보통 오지 않는다
        return 'ok' if body.get('purchaseState', 0) == 0 else 'unknown'
    if status in (400, 404, 410):
        return 'invalid'
    return 'unknown'


@https_fn.on_call(region=REGION, max_instances=5)
def verifyPurchase(req: https_fn.CallableRequest) -> dict:  # noqa: N802 (앱에서 부르는 이름)
    if req.auth is None:
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.UNAUTHENTICATED, 'login required')
    data = req.data if isinstance(req.data, dict) else {}
    product, token = data.get('product'), data.get('token')
    if (not isinstance(product, str) or not _PRODUCT.match(product)
            or not isinstance(token, str) or not token or len(token) > 2048):
        raise https_fn.HttpsError(https_fn.FunctionsErrorCode.INVALID_ARGUMENT, 'product and token required')
    try:
        status, body = _play_get(product, token)
    except Exception as e:
        print(f'verifyPurchase: play check failed: {type(e).__name__}')
        return {'result': 'unknown'}
    result = judge_purchase(status, body)
    # 토큰 · 주문번호 · uid 는 찍지 않는다
    print(f'verifyPurchase: {product} play={status} -> {result}')
    return {'result': result}
