#!/usr/bin/env python3
"""정식(production)에서 지금 모든 사용자가 받을 수 있는 버전 코드를 Play 에 물어본다 (CI 전용, 읽기만).

사용: python3 tool/live_version.py   → 로그에 근거를 찍고, GITHUB_OUTPUT 이 있으면 code=NNNN 을 남긴다.
- releases.list 의 PUBLISHED 만 본다 (심사 중 · 대기 · 거절 · 초안은 아직 받을 수 없는 버전).
- 트랙에서 단계 출시 중(inProgress) · 중단(halted) · 초안(draft)인 코드는 뺀다 (일부만 받는 버전).
- 못 찾으면 값을 남기지 않고 오류로 끝난다. 빈 값을 다음 단계로 넘기지 않는다.
"""
import os
import sys

PKG = 'io.github.graviton94.mintandfriends'
API = f'https://androidpublisher.googleapis.com/androidpublisher/v3/applications/{PKG}'
PUBLISHED = 'RELEASE_LIFECYCLE_STATE_PUBLISHED'


class NoLiveVersion(Exception):
    pass


def pick(summaries, track_releases):
    """공개됐고 전체에 나간 것 중 가장 큰 버전 코드."""
    published = {int(a['versionCode']) for r in summaries
                 if r.get('releaseLifecycleState') == PUBLISHED
                 for a in r.get('activeArtifacts', []) if a.get('versionCode')}
    if not published:
        seen = [(r.get('releaseName'), r.get('releaseLifecycleState')) for r in summaries]
        raise NoLiveVersion(f'정식 트랙에 공개된(PUBLISHED) 버전이 없습니다. Play 응답: {seen}')
    partial = {int(c) for r in track_releases if r.get('status') != 'completed' for c in r.get('versionCodes', [])}
    full = published - partial
    if not full:
        raise NoLiveVersion(f'공개된 버전 {sorted(published)} 이 모두 단계 출시 중이거나 중단됐습니다')
    return max(full)


def fetch():
    import google.auth
    from google.auth.transport.requests import AuthorizedSession
    cred, _ = google.auth.default(scopes=['https://www.googleapis.com/auth/androidpublisher'])
    s = AuthorizedSession(cred)

    def ok(r, what):
        if r.status_code != 200:
            raise NoLiveVersion(f'Play API {what} 실패: HTTP {r.status_code} {r.text[:300]}')
        return r.json()

    summaries = ok(s.get(f'{API}/tracks/production/releases'), 'releases.list').get('releases', [])
    edit = ok(s.post(f'{API}/edits'), 'edits.insert')['id']
    try:
        track = ok(s.get(f'{API}/edits/{edit}/tracks/production'), 'tracks.get').get('releases', [])
    finally:
        s.delete(f'{API}/edits/{edit}')  # 커밋하지 않고 버린다
    return summaries, track


def main():
    try:
        summaries, track = fetch()
        for r in summaries:
            print('release', r.get('releaseName'), r.get('releaseLifecycleState', '').replace('RELEASE_LIFECYCLE_STATE_', ''),
                  [a.get('versionCode') for a in r.get('activeArtifacts', [])])
        for r in track:
            print('track production', r.get('status'), r.get('versionCodes'), r.get('userFraction'))
        code = pick(summaries, track)
    except NoLiveVersion as e:
        print(f'::error::정식 버전 코드를 정하지 못했습니다. 원격 설정은 바꾸지 않습니다. {e}')
        return 1
    print('live production versionCode =', code)
    if os.environ.get('GITHUB_OUTPUT'):
        with open(os.environ['GITHUB_OUTPUT'], 'a') as f:
            f.write(f'code={code}\n')
    return 0


if __name__ == '__main__':
    sys.exit(main())
