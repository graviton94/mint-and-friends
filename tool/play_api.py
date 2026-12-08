"""Google Play Developer API (CI 전용). 서비스 계정: GOOGLE_APPLICATION_CREDENTIALS.
사용: play_api.py check | upload <aab> <track> <versionName> [status] [fraction]
      | feature <season> [--apply]  (docs/store/season/<season>/<lang>.png 를 언어별 그래픽 이미지로, --apply 없으면 확인만)
출시 노트는 assets/i18n/<lang>.json 의 patch.<versionName> 에서 가져온다."""
import json, sys, time
import google.auth
from google.auth.transport.requests import AuthorizedSession

PKG = 'io.github.graviton94.mintandfriends'
API = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'
UP = f'https://androidpublisher.googleapis.com/upload/androidpublisher/v3/applications/{PKG}'
cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
s = AuthorizedSession(cred)


def ok(r):
    if r.status_code >= 300:
        print('HTTP', r.status_code, r.text[:800])
        sys.exit(1)
    return r.json() if r.content else {}


def check():
    e = ok(s.post(f'{API}/edits'))
    tracks = ok(s.get(f'{API}/edits/{e["id"]}/tracks'))
    for t in tracks.get('tracks', []):
        rel = [(r.get('status'), r.get('versionCodes'), r.get('userFraction')) for r in t.get('releases', [])]
        print('track', t['track'], rel)
    s.delete(f'{API}/edits/{e["id"]}')
    rv = s.get(f'{API}/reviews', params={'maxResults': 5})
    print('reviews', rv.status_code, len(rv.json().get('reviews', [])) if rv.ok else rv.text[:200])
    print('access ok')


NOTE_LANG = {'ko': 'ko-KR', 'en': 'en-US', 'ja': 'ja-JP', 'es': 'es-419'}


def notes(version):
    out = []
    for l, code in NOTE_LANG.items():
        try:
            t = json.load(open(f'assets/i18n/{l}.json')).get(f'patch.{version}')
        except Exception:
            t = None
        if t:
            t = t.split('\n\n')[0]  # 선물 안내 문단은 빼고
            while len(t) > 500 and '\n' in t:  # Play 한도 500자: 줄 단위로 줄인다
                t = t.rsplit('\n', 1)[0]
            out.append({'language': code, 'text': t[:500]})
    return out


def upload(aab, track, version, status='completed', fraction=None):
    e = ok(s.post(f'{API}/edits'))['id']
    with open(aab, 'rb') as f:
        b = ok(s.post(f'{UP}/edits/{e}/bundles', params={'uploadType': 'media'},
                      data=f, headers={'Content-Type': 'application/octet-stream'}, timeout=900))
    code = b['versionCode']
    rel = {'versionCodes': [str(code)], 'status': status, 'name': f'{version} ({code})',
           'releaseNotes': notes(version)}
    if fraction:
        rel['userFraction'] = float(fraction)
    ok(s.put(f'{API}/edits/{e}/tracks/{track}', json={'track': track, 'releases': [rel]}))
    ok(s.post(f'{API}/edits/{e}:commit'))
    print(f'released {version} ({code}) to {track} status={status}')
    open('/tmp/play_code', 'w').write(str(code))


# 앱 언어 → Play 등록정보 언어 (등록돼 있는 것만 바꾼다)
FEATURE_LANG = {'ko': ['ko-KR'], 'en': ['en-US', 'en-GB'], 'ja': ['ja-JP'], 'es': ['es-419', 'es-ES', 'es-US']}


def feature(season, apply=False):
    import os
    e = ok(s.post(f'{API}/edits'))['id']
    have = {l['language'] for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
    print('listings:', sorted(have))
    todo = []
    for lang, codes in FEATURE_LANG.items():
        f = f'docs/store/season/{season}/{lang}.png'
        if not os.path.exists(f):
            print('missing', f); sys.exit(1)
        todo += [(c, f) for c in codes if c in have]
    for code, f in todo:
        print(('upload ' if apply else 'would upload ') + f'{f} -> {code}')
        if apply:
            ok(s.delete(f'{API}/edits/{e}/listings/{code}/featureGraphic'))
            with open(f, 'rb') as fh:
                ok(s.post(f'{UP}/edits/{e}/listings/{code}/featureGraphic', params={'uploadType': 'media'},
                          data=fh, headers={'Content-Type': 'image/png'}, timeout=300))
    # 스토어 아이콘(512): 시즌판 (홈 화면 아이콘은 앱 업데이트로, tool/launcher_icon.py)
    icon = f'docs/store/season/{season}/icon_512.png'
    if os.path.exists(icon):
        for lang, codes in FEATURE_LANG.items():
            for code in codes:
                if code not in have:
                    continue
                print(('replace ' if apply else 'would replace ') + f'icon {code}: {icon}')
                if apply:
                    ok(s.delete(f'{API}/edits/{e}/listings/{code}/icon'))
                    with open(icon, 'rb') as fh:
                        ok(s.post(f'{UP}/edits/{e}/listings/{code}/icon', params={'uploadType': 'media'},
                                  data=fh, headers={'Content-Type': 'image/png'}, timeout=300))
    # 휴대전화 스크린샷: [시즌 표지] + 기존 1~7 (8번은 뺀다)
    for lang, codes in FEATURE_LANG.items():
        # 시즌판 2~8번(docs/store/season/<시즌>/<언어>_<n>.jpg)이 있으면 그것, 없으면 기본 스크린샷 1~7
        rest = [f'docs/store/season/{season}/{lang}_{i}.jpg' for i in range(1, 8)]
        if not all(os.path.exists(f) for f in rest):
            rest = [f'docs/store/screenshots/{lang}/{i}.jpg' for i in range(1, 8)]
        shots = [f'docs/store/season/{season}/shot_{lang}.jpg'] + rest
        for f in shots:
            if not os.path.exists(f):
                print('missing', f); sys.exit(1)
        for code in codes:
            if code not in have:
                continue
            print(('replace ' if apply else 'would replace ') + f'phoneScreenshots {code}: ' + ', '.join(x.split('/')[-1] for x in shots))
            if apply:
                ok(s.delete(f'{API}/edits/{e}/listings/{code}/phoneScreenshots'))
                for f in shots:
                    with open(f, 'rb') as fh:
                        ok(s.post(f'{UP}/edits/{e}/listings/{code}/phoneScreenshots', params={'uploadType': 'media'},
                                  data=fh, headers={'Content-Type': 'image/jpeg'}, timeout=300))
    if apply:
        ok(s.post(f'{API}/edits/{e}:commit'))
        print(f'feature graphics and screenshots for {season} committed ({len(todo)} listings)')
    else:
        s.delete(f'{API}/edits/{e}')
        print('dry run: nothing changed')


def listing(apply=False):
    """docs/store/store.json 의 제목 · 짧은 설명 · 자세한 설명을 스토어 등록정보에 맞춘다 (--apply 없으면 확인만)."""
    store = json.load(open('docs/store/store.json'))
    e = ok(s.post(f'{API}/edits'))['id']
    cur = {l['language']: l for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
    print('listings:', sorted(cur))
    changed = 0
    for L in store['langs']:
        base = L['code'].split('-')[0]
        codes = [c for c in FEATURE_LANG.get(base, [L['code']]) if c in cur] or [L['code']]
        want = {'title': L['title'], 'shortDescription': L['short'], 'fullDescription': L['full']}
        for code in codes:
            have = cur.get(code, {})
            diff = [k for k, v in want.items() if have.get(k) != v]
            if not diff:
                print(f'{code}: same')
                continue
            changed += 1
            print(f'{code}: {"update" if apply else "would update"} {diff}')
            for k in diff:
                old, new = have.get(k) or '', want[k]
                if k != 'fullDescription':
                    print(f'   {k}: {old!r} -> {new!r}')
                else:
                    import difflib
                    for d in difflib.unified_diff(old.splitlines(), new.splitlines(), lineterm='', n=0):
                        if d.startswith(('+', '-')) and not d.startswith(('+++', '---')):
                            print('   ' + d[:200])
            if apply:
                ok(s.patch(f'{API}/edits/{e}/listings/{code}', json=want))
    if apply and changed:
        ok(s.post(f'{API}/edits/{e}:commit'))
        print(f'committed {changed} listings')
    else:
        s.delete(f'{API}/edits/{e}')
        print('nothing committed' if apply else 'dry run: nothing changed')


LISTING_LANG = {'en': 'en-US', 'ko': 'ko-KR', 'ja': 'ja-JP', 'es': 'es-419'}


def products(apply=False):
    """docs/store/store.json 의 관리형 제품(productText.oneTime) 중 Play 에 없는 것을 만든다 (D-116).
    새 게시 API (oneTimeProducts). 이미 있는 제품은 건드리지 않는다. --apply 없으면 확인만."""
    store = json.load(open('docs/store/store.json'))
    price = {p['id']: int(p['price'].replace('₩', '').replace(',', '')) for p in store['products']}
    have = {}
    token = None
    while True:
        r = s.get(f'{API}/oneTimeProducts', params={'pageSize': 100, **({'pageToken': token} if token else {})})
        if r.status_code >= 300:
            print('list failed', r.status_code, r.text[:800])
            sys.exit(1)
        j = r.json()
        for p in j.get('oneTimeProducts', []):
            have[p['productId']] = p
        token = j.get('nextPageToken')
        if not token:
            break
    print('have', sorted(have))
    if have:
        sample = have.get('gems_430') or next(iter(have.values()))
        po = (sample.get('purchaseOptions') or [{}])[0]
        cfgs = po.get('regionalPricingAndAvailabilityConfigs', [])
        print('sample', sample['productId'], 'options', [o.get('purchaseOptionId') for o in sample.get('purchaseOptions', [])],
              'state', po.get('state'), 'buy', po.get('buyOption'), 'regions', len(cfgs),
              'new', po.get('newRegionsConfig'), 'tax', sample.get('taxAndComplianceSettings'),
              'first', cfgs[:2])
    def activate(sku):
        body = {'requests': [{'activatePurchaseOptionRequest': {
            'packageName': PKG, 'productId': sku, 'purchaseOptionId': 'buy'}}]}
        for path in (f'{API}/oneTimeProducts/{sku}/purchaseOptions:batchUpdateStates',
                     f'{API}/onetimeproducts/{sku}/purchaseOptions:batchUpdateStates'):
            r = s.post(path, json=body)
            print('  activate', r.status_code, r.text[:300])
            if r.status_code < 300:
                return
        sys.exit(1)

    for sku, text in store['productText']['oneTime'].items():
        if sku in have:
            states = [o.get('state') for o in have[sku].get('purchaseOptions', [])]
            if 'ACTIVE' not in states:
                print('activate only', sku, states)
                if apply:
                    activate(sku)
            continue
        print('create', sku, price[sku])
        if not apply:
            continue
        conv = ok(s.post(f'{API}/pricing:convertRegionPrices',
                         json={'price': {'currencyCode': 'KRW', 'units': str(price[sku])}}))
        regions = [
            {'regionCode': rc, 'price': v['price'], 'availability': 'AVAILABLE'}
            for rc, v in conv.get('convertedRegionPrices', {}).items()
        ]
        other = conv.get('convertedOtherRegionsPrice', {})
        rv = (conv.get('regionVersion') or {}).get('version')
        print('  regions', len(regions), 'version', rv, 'keys', list(conv.keys()))
        body = {
            'packageName': PKG,
            'productId': sku,
            'listings': [
                {'languageCode': LISTING_LANG[l], 'title': t[0][:55], 'description': t[1][:200]}
                for l, t in text.items()
            ],
            'purchaseOptions': [{
                'purchaseOptionId': 'buy',
                'buyOption': {'legacyCompatible': True},
                'regionalPricingAndAvailabilityConfigs': regions,
                **({'newRegionsConfig': {
                    'usdPrice': other['usdPrice'], 'eurPrice': other['eurPrice'], 'availability': 'AVAILABLE',
                }} if other.get('usdPrice') else {}),
            }],
        }
        r = s.patch(f'{API}/onetimeproducts/{sku}', params={
            'allowMissing': 'true', 'regionsVersion.version': rv or '2025/03',
            'updateMask': 'listings,purchaseOptions',
        }, json=body)
        print('  patch', r.status_code, r.text[:500])
        if r.status_code >= 300:
            sys.exit(1)
        activate(sku)
    print('done' if apply else 'dry run: nothing changed')


def audit():
    """프로덕션 전 스토어 점검 (D-193). 읽기만 한다. 이메일 · 전화 값은 찍지 않고 있는지만."""
    store = json.load(open('docs/store/store.json'))
    e = ok(s.post(f'{API}/edits'))['id']
    try:
        d = ok(s.get(f'{API}/edits/{e}/details'))
        print('== details')
        print('  defaultLanguage', d.get('defaultLanguage'), '| website', d.get('contactWebsite'),
              '| email set', bool(d.get('contactEmail')), '| phone set', bool(d.get('contactPhone')))
        cur = {l['language']: l for l in ok(s.get(f'{API}/edits/{e}/listings')).get('listings', [])}
        print('== listings', sorted(cur))
        want = {L['code']: L for L in store['langs']}
        for code, l in sorted(cur.items()):
            base = code.split('-')[0]
            src = next((L for L in store['langs'] if L['code'].split('-')[0] == base), None)
            same = src and l.get('title') == src['title'] and l.get('shortDescription') == src['short'] \
                and l.get('fullDescription') == src['full']
            print(f"  {code}: title {len(l.get('title',''))}/30 {l.get('title')!r} | short {len(l.get('shortDescription',''))}/80"
                  f" | full {len(l.get('fullDescription',''))}/4000 | video {bool(l.get('video'))} | matches store.json {bool(same)}")
            print(f"     short: {l.get('shortDescription')!r}")
            imgs = []
            for t in ('icon', 'featureGraphic', 'phoneScreenshots', 'sevenInchScreenshots', 'tenInchScreenshots'):
                r = s.get(f'{API}/edits/{e}/listings/{code}/{t}')
                imgs.append(f"{t} {len(r.json().get('images', [])) if r.ok else r.status_code}")
            print('     images: ' + ', '.join(imgs))
        for code in want:
            if code not in cur:
                print('  MISSING listing', code)
        print('== tracks')
        for t in ok(s.get(f'{API}/edits/{e}/tracks')).get('tracks', []):
            rel = [(r.get('name'), r.get('status'), r.get('versionCodes'), r.get('userFraction')) for r in t.get('releases', [])]
            print('  ', t['track'], rel)
        r = s.get(f'{API}/edits/{e}/countryAvailability/production')
        if r.ok and r.content:
            j = r.json()
            print('== production countries', len(j.get('countries', [])), 'restOfWorld', j.get('restOfWorld'),
                  [c.get('countryCode') for c in j.get('countries', [])][:30])
        else:
            print('== production countries', r.status_code, r.text[:200])
        if not (r.ok and r.content):
            print('   (empty: 프로덕션 출시 전에는 비어 있음)')
    finally:
        s.delete(f'{API}/edits/{e}')
    print('== one-time products')
    have = {}
    token = None
    while True:
        r = s.get(f'{API}/oneTimeProducts', params={'pageSize': 100, **({'pageToken': token} if token else {})})
        if not r.ok:
            print('  list failed', r.status_code, r.text[:300]); break
        j = r.json()
        for p in j.get('oneTimeProducts', []):
            have[p['productId']] = p
        token = j.get('nextPageToken')
        if not token:
            break
    for sku, p in sorted(have.items()):
        po = (p.get('purchaseOptions') or [{}])[0]
        kr = next((c['price'] for c in po.get('regionalPricingAndAvailabilityConfigs', []) if c.get('regionCode') == 'KR'), None)
        print(f"  {sku}: state {[o.get('state') for o in p.get('purchaseOptions', [])]} | langs {sorted(x['languageCode'] for x in p.get('listings', []))}"
              f" | KR {kr and (kr.get('units'), kr.get('currencyCode'))} | regions {len(po.get('regionalPricingAndAvailabilityConfigs', []))}")
    print('== subscriptions')
    r = s.get(f'{API}/subscriptions')
    subs = r.json().get('subscriptions', []) if r.ok else []
    if not r.ok:
        print('  list failed', r.status_code, r.text[:300])
    for p in subs:
        print(f"  {p['productId']}: langs {sorted(x['languageCode'] for x in p.get('listings', []))}",
              [(b.get('basePlanId'), b.get('state'),
                next(((c['price'].get('units'), c['price'].get('currencyCode')) for c in b.get('regionalConfigs', []) if c.get('regionCode') == 'KR'), None),
                len(b.get('regionalConfigs', []))) for b in p.get('basePlans', [])])
    code_ids = {p['id'] for p in store['products']}
    play_ids = set(have) | {p['productId'] for p in subs}
    print('== store.json vs Play: missing on Play', sorted(code_ids - play_ids), '| extra on Play', sorted(play_ids - code_ids))
    rv = s.get(f'{API}/reviews', params={'maxResults': 20})
    if rv.ok:
        rs = rv.json().get('reviews', [])
        print('== recent reviews', len(rs))
        for x in rs:
            c = (x.get('comments') or [{}])[0].get('userComment', {})
            print('  ', c.get('starRating'), c.get('reviewerLanguage'), (c.get('text') or '').strip()[:120].replace('\n', ' '))


def promote(src, dst):
    """src 트랙의 최신 출시(버전 코드 · 이름 · 출시 노트)를 dst 트랙에도 그대로 올린다 (D-205).
    정식과 비공개 테스트를 같은 빌드로 맞출 때. 커밋하면 Google 검토에 함께 들어간다."""
    e = ok(s.post(f'{API}/edits'))['id']
    rels = ok(s.get(f'{API}/edits/{e}/tracks/{src}')).get('releases', [])
    if not rels:
        raise SystemExit(f'{src} has no release')
    r = rels[0]
    rel = {'versionCodes': r['versionCodes'], 'status': 'completed', 'name': r.get('name', ''),
           'releaseNotes': r.get('releaseNotes', [])}
    ok(s.put(f'{API}/edits/{e}/tracks/{dst}', json={'track': dst, 'releases': [rel]}))
    ok(s.post(f'{API}/edits/{e}:commit'))
    print(f'promoted {rel["name"]} {rel["versionCodes"]} from {src} to {dst}')


if __name__ == '__main__':
    if sys.argv[1] == 'audit':
        audit()
    elif sys.argv[1] == 'check':
        check()
    elif sys.argv[1] == 'listing':
        listing('--apply' in sys.argv)
    elif sys.argv[1] == 'products':
        products('--apply' in sys.argv)
    elif sys.argv[1] == 'promote':
        promote(sys.argv[2], sys.argv[3])
    elif sys.argv[1] == 'feature':
        feature(sys.argv[2], '--apply' in sys.argv)
    else:
        upload(*sys.argv[2:])
