"""Google Analytics(Firebase) 지표 요약 (CI 전용, 서비스 계정 = GA 속성 뷰어).
사용: python3 tool/ga_report.py [일수=7]"""
import datetime, os, sys
import google.auth
from google.auth.transport.requests import AuthorizedSession

DAYS = int(sys.argv[1]) if len(sys.argv) > 1 else 7
cred, project = google.auth.default(scopes=['https://www.googleapis.com/auth/analytics.readonly',
                                            'https://www.googleapis.com/auth/cloud-platform'])
s = AuthorizedSession(cred)
project = os.environ.get('PROJECT') or project
r = s.get(f'https://firebase.googleapis.com/v1beta1/projects/{project}/analyticsDetails')
if not r.ok:
    print('analyticsDetails', r.status_code, r.text[:300]); sys.exit(1)
prop = r.json()['analyticsProperty']['id']
print(f'GA property {prop}, last {DAYS} days')
st = s.get(f'https://analyticsadmin.googleapis.com/v1beta/properties/{prop}/dataStreams')
print('data streams:', [(x.get('type'), x.get('displayName'), (x.get('androidAppStreamData') or {}).get('packageName')) for x in st.json().get('dataStreams', [])] if st.ok else (st.status_code, st.text[:200]))
rt = s.post(f'https://analyticsdata.googleapis.com/v1beta/properties/{prop}:runRealtimeReport',
            json={'dimensions': [{'name': 'eventName'}], 'metrics': [{'name': 'eventCount'}], 'limit': 20})
print('realtime (30 min):', [(x['dimensionValues'][0]['value'], x['metricValues'][0]['value']) for x in rt.json().get('rows', [])] if rt.ok else (rt.status_code, rt.text[:200]))
URL = f'https://analyticsdata.googleapis.com/v1beta/properties/{prop}:runReport'
RANGE = [{'startDate': f'{DAYS}daysAgo', 'endDate': 'today'}]


def report(title, dims, mets, limit=40, order=None, filt=None):
    body = {'dateRanges': RANGE, 'dimensions': [{'name': d} for d in dims],
            'metrics': [{'name': m} for m in mets], 'limit': limit}
    if 'purchaseRevenue' in mets:
        body['currencyCode'] = 'KRW'  # 속성 기본 통화(달러)가 아니라 원화로
    if order:
        body['orderBys'] = [order]
    if filt:
        body['dimensionFilter'] = filt
    r = s.post(URL, json=body)
    print(f'\n== {title}')
    if not r.ok:
        print('  error', r.status_code, r.text[:300]); return
    print('  ' + ' | '.join(dims + mets))
    rows = [([v['value'] for v in row.get('dimensionValues', [])], [v['value'] for v in row['metricValues']])
            for row in r.json().get('rows', [])]
    if 'country' in dims:  # 나라는 한국 / 그 외로만 남긴다 (보고에 그대로 옮긴다)
        i, sums = dims.index('country'), {}
        for d, m in rows:
            k = tuple('한국' if j == i and x == 'South Korea' else '그 외' if j == i else x for j, x in enumerate(d))
            sums[k] = [a + int(b) for a, b in zip(sums.get(k, [0] * len(m)), m)]
        rows = [(list(k), [str(x) for x in v]) for k, v in sums.items()]
    for d, m in rows:
        print('  ' + ' | '.join(d + m))


# ---------------------------------------------------------------- 봇 제외 (D-248)
# Play 출시 전 보고서 · Test Lab 기기는 앱이 자체 이벤트를 끄지만(D-068) first_open · session_start 같은
# 자동 이벤트는 Dart 가 뜨기 전에 남아 위 숫자를 부풀린다. 앱이 켜질 때마다 남기는 update_check(자체 이벤트)를
# 남긴 사람 = 진짜 사람, 처음 로그인 화면을 본 기기(funnel_login_view) = 진짜 새 사용자로 따로 센다.
REAL = {'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'update_check'}}}
NEW = {'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'funnel_login_view'}}}
report('[봇 제외] 날짜별 진짜 사용자 (앱을 켠 사람)', ['date'], ['totalUsers'], filt=REAL,
       order={'dimension': {'dimensionName': 'date'}})
report('[봇 제외] 날짜별 진짜 새 기기 (로그인 화면 처음 본 기기)', ['date'], ['totalUsers'], filt=NEW,
       order={'dimension': {'dimensionName': 'date'}})
report('[봇 제외] 나라별 진짜 사용자', ['country'], ['totalUsers'], limit=250, filt=REAL,
       order={'metric': {'metricName': 'totalUsers'}, 'desc': True})
report('[봇 제외] 앱 버전별 진짜 사용자 (보안 2단계 판단, D-222)', ['appVersion'], ['totalUsers'], filt=REAL,
       order={'metric': {'metricName': 'totalUsers'}, 'desc': True})
report('[봇 제외] 부스트 (D-246)', ['eventName', 'customEvent:kind'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': ['boost_trial', 'boost_end', 'boost_reup']}}})


report('날짜별 사용자', ['date'], ['activeUsers', 'newUsers', 'sessions', 'averageSessionDuration'],
       order={'dimension': {'dimensionName': 'date'}})
report('앱 버전별 사용자', ['appVersion'], ['activeUsers'])
# Play 의 오류 기록은 이틀쯤 늦다. 강제 종료는 여기서 먼저 보인다 (날짜 · 버전별, 없으면 줄이 없다)
report('강제 종료 (app_exception)', ['date', 'appVersion'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'app_exception'}}})
report('이벤트 (많은 순)', ['eventName'], ['eventCount', 'totalUsers'], limit=60,
       order={'metric': {'metricName': 'eventCount'}, 'desc': True})
report('튜토리얼 · 첫 진행 깔때기', ['eventName'], ['totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'first_open', 'tutorial_begin', 'tutorial_step', 'tutorial_complete', 'level_up', 'area_complete', 'orders_done']}}})
# 첫 실행 깔때기 (D-192): 기기마다 한 번씩 남는 funnel_* 를 순서대로, 한국 / 그 외로 나눠 (그 외는 심사 기기가 많다)
FUNNEL = (['funnel_login_view', 'funnel_login_tap', 'funnel_login_ok', 'funnel_home_view']
          + [f'funnel_tut_{i}' for i in (1, 2, 3, 4, 5, 99)]
          + ['funnel_first_spawn', 'funnel_first_merge', 'funnel_first_order',
             'funnel_upguide_start', 'funnel_upguide_sheet', 'funnel_upguide_done']  # 첫 강화 따라 하기 (D-327)
          + [f'funnel_play_{m}m' for m in (1, 3, 5, 10, 20, 30, 60)])
r = s.post(URL, json={'dateRanges': RANGE, 'dimensions': [{'name': 'eventName'}, {'name': 'country'}],
                      'metrics': [{'name': 'totalUsers'}], 'limit': 1000,
                      'dimensionFilter': {'filter': {'fieldName': 'eventName', 'inListFilter': {'values': FUNNEL}}}})
print('\n== 첫 실행 깔때기 (기기마다 한 번 · 한국 | 그 외)')
if r.ok:
    kr, other = {}, {}
    for row in r.json().get('rows', []):
        ev, c = row['dimensionValues'][0]['value'], row['dimensionValues'][1]['value']
        n = int(row['metricValues'][0]['value'])
        d = kr if c == 'South Korea' else other
        d[ev] = d.get(ev, 0) + n
    for ev in FUNNEL:
        print(f"  {ev[7:]:<14} {kr.get(ev, 0):>5} | {other.get(ev, 0):>5}")
else:
    print('  error', r.status_code, r.text[:300])
report('나라별 사용자', ['country'], ['activeUsers'], limit=250,
       order={'metric': {'metricName': 'activeUsers'}, 'desc': True})
# 재방문: 첫 접속일 묶음별 1일 · 7일 뒤
body = {'dimensions': [{'name': 'cohort'}, {'name': 'cohortNthDay'}], 'metrics': [{'name': 'cohortActiveUsers'}],
        'cohortSpec': {'cohorts': [{'name': 'all', 'dimension': 'firstSessionDate',
                                    # 코호트 기간은 YYYY-MM-DD 만 받는다 ('NdaysAgo' 는 400)
                                    'dateRange': {'startDate': (datetime.date.today() - datetime.timedelta(days=max(DAYS, 8))).isoformat(),
                                                  'endDate': (datetime.date.today() - datetime.timedelta(days=1)).isoformat()}}],
                       'cohortsRange': {'granularity': 'DAILY', 'startOffset': 0, 'endOffset': 7}}}
r = s.post(URL, json=body)
print('\n== 재방문 (첫 접속 이후 N일째 활성 사용자)')
if r.ok:
    rows = sorted(((int(x['dimensionValues'][1]['value']), x['metricValues'][0]['value']) for x in r.json().get('rows', [])))
    print('  ' + '  '.join(f'D{d}:{v}' for d, v in rows))
else:
    print('  error', r.status_code, r.text[:300])

# ---------------------------------------------------------------- 매출 · 결제 (D-118 이후 수집)
report('매출 · 결제 (원화, 광고는 AdMob 추정)', [], ['activeUsers', 'totalPurchasers', 'firstTimePurchasers',
                                         'purchaseRevenue', 'totalAdRevenue', 'totalRevenue'])
report('결제 상품별', ['customEvent:product'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'iap_purchase'}}})
report('결제 시도 · 취소 · 오류 (상품별)', ['eventName', 'customEvent:product'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': ['iap_begin', 'iap_cancel', 'iap_error']}}})
report('결제를 눌러 본 사람 (한국 | 그 외)', ['eventName', 'country'], ['totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'shop_open', 'starter_view', 'offer_view', 'iap_begin', 'iap_cancel', 'iap_purchase']}}})
report('다이아를 어디에 쓰나', ['customEvent:what'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'gems_spend'}}},
       order={'metric': {'metricName': 'eventCount'}, 'desc': True})
report('결제 깔때기 (상점 → 노출 → 시도 → 성공)', ['eventName'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'shop_open', 'offer_view', 'starter_view', 'iap_begin', 'iap_cancel', 'iap_error', 'iap_purchase']}}})
report('묶음 노출 (어디서 · 무엇)', ['customEvent:id', 'customEvent:from'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'offer_view'}}})
report('로그인 성공 방식 (기기마다 첫 성공)', ['method', 'country'], ['totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'funnel_login_ok'}}})
report('로그인 실패 이유 (취소 포함)', ['customEvent:via', 'customEvent:code'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'login_fail'}}})
report('튜토리얼 단계별 도달', ['customEvent:step'], ['totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'tutorial_step'}}})
report('광고 자리별 시청', ['customEvent:kind'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'stringFilter': {'value': 'ad_reward'}}},
       order={'metric': {'metricName': 'eventCount'}, 'desc': True})
report('월간 이벤트', ['eventName'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'event_open', 'event_quest', 'event_step', 'event_claim', 'event_pass']}}})
report('이야기 · 저금통 · 묶음', ['eventName'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'diary_page', 'friend_letter', 'piggy_ready', 'piggy_full', 'piggy_break', 'energy_bundle',
           'milestone_open', 'milestone_bundle', 'special_set', 'outfit_set', 'outfit_buy']}}})
report('막히는 순간', ['eventName'], ['eventCount', 'totalUsers'],
       filt={'filter': {'fieldName': 'eventName', 'inListFilter': {'values': [
           'energy_empty', 'orders_done', 'ad_unavailable']}}})
report('사용자 레벨 분포 (마지막 상태)', ['customUser:player_level'], ['activeUsers'], limit=60,
       order={'dimension': {'dimensionName': 'customUser:player_level', 'orderType': 'NUMERIC'}})
report('결제자 · 패스 구분', ['customUser:payer', 'customUser:pass'], ['activeUsers'])
