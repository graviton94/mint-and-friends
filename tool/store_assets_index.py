"""언어별 홍보 · 스토어 자료 목록을 만들고 빠진 것을 찾는다 → docs/store/ASSETS.md
python3 tool/store_assets_index.py [영상 목록 json]
영상 목록 json 은 깃허브 릴리스 promo-assets 의 첨부 파일 이름 배열 (없으면 README 의 영상 칸은 '?').
빠진 자료가 있으면 끝에 적고 종료 코드 1."""
import json
import os
import sys

LANGS = [('ko', '한국어', 'ko-KR'), ('en', '영어', 'en-US'), ('ja', '일본어', 'ja-JP'),
         ('es', '스페인어', 'es-419'), ('id', '인도네시아어', 'id'), ('vi', '베트남어', 'vi')]
SEASONS = ['spring', 'summer', 'autumn', 'winter']
SHOTS = 8
VIDEOS = ['First-Decoration']  # 영상 이름 (파일: <이름>-<언어>.mp4)
REL = 'https://github.com/graviton94/mint-and-friends/releases/tag/promo-assets'
ROOT = 'docs/store/'

store = json.load(open(ROOT + 'store.json'))
listing = {L['code']: L for L in store['langs']}
videos = set(json.load(open(sys.argv[1]))) if len(sys.argv) > 1 else None
missing = []


def have(path):
    return os.path.exists(ROOT + path)


rows = []
for code, name, play in LANGS:
    L = listing.get(play)
    lst = f"[[ok]] {L['title']}" if L else '[[x]]'
    if not L:
        missing.append(f'{code}: 스토어 글')
    season = []
    for s in SEASONS:
        # 1번 자리는 계절 표지(shot_<언어>.jpg), 2~8번은 <언어>_1~7.jpg
        n = have(f'season/{s}/shot_{code}.jpg') + sum(have(f'season/{s}/{code}_{i}.jpg') for i in range(1, SHOTS))
        g = have(f'season/{s}/{code}.png')
        season.append(f"{s[:2]} {n}/{SHOTS}{'' if g else ' 그래픽X'}")
        if n < SHOTS or not g:
            missing.append(f'{code}: {s} 스크린샷 {n}/{SHOTS}' + ('' if g else ' · 그래픽'))
    vids = []
    for v in VIDEOS:
        f = f'{v}-{code}.mp4'
        if videos is None:
            vids.append('?')
        elif f in videos:
            vids.append('[[ok]]')
        else:
            vids.append('[[x]]')
            missing.append(f'{code}: 영상 {f}')
    rows.append((name, code, lst, ' · '.join(season), ' · '.join(vids)))

ok = lambda t: t.replace('[[ok]]', '있음').replace('[[x]]', '없음')
out = ['# 언어별 홍보 · 스토어 자료', '',
       '`python3 tool/store_assets_index.py` 가 만든다. 손으로 고치지 말 것.', '',
       '## 어디에 있나', '',
       '| 자료 | 자리 | 이름 규칙 |', '|---|---|---|',
       '| 스토어 글(제목 · 짧은 · 자세한 설명) | `docs/store/store.json` → `langs` | Play 언어 코드. 스토어에서 받아 올 때: Actions → Store listing (apply=dump) |',
       '| 스토어 스크린샷 · 그래픽 (계절별, 지금 쓰는 것) | `docs/store/season/<계절>/` | 1번 표지 `shot_<언어>.jpg`, 2~8번 `<언어>_<1~7>.jpg`, 그래픽 `<언어>.png` |',
       '| 출시 때 스크린샷 · 그래픽 (보관용, 4개 언어) | `docs/store/screenshots/<언어>/`, `docs/store/feature/` | |',
       '| 인앱 상품 그림 | `docs/store/products/` | 상품 id |',
       f'| 홍보 영상 | 깃허브 릴리스 [promo-assets]({REL}) | `<영상 이름>-<언어>.mp4` (저장소에는 넣지 않는다) |',
       '| 영상 촬영 대본 · 도구 | `tool/promo/episodes/`, `tool/promo/README.md` | |', '',
       '## 언어별 현황', '',
       '| 언어 | 코드 | 스토어 글 | 계절 스크린샷 (봄 · 여름 · 가을 · 겨울) | 영상: ' + ', '.join(VIDEOS) + ' |',
       '|---|---|---|---|---|']
out += [f'| {a} | {b} | {ok(c)} | {d} | {ok(e)} |' for a, b, c, d, e in rows]
out += ['', '## 빠진 자료', '']
out += [f'- {m}' for m in missing] or ['- 없음']
open(ROOT + 'ASSETS.md', 'w').write('\n'.join(out) + '\n')
print('\n'.join(missing) or 'complete')
sys.exit(1 if missing else 0)
