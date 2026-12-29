#!/usr/bin/env python3
"""1.4.0 개발일지 만들기. 글은 text.json 한 곳에만 있다.

  python3 build.py                      site/ (구역 HTML · 목차 줄) 과 review/ (번역 대조표) 를 다시 만든다
  python3 build.py --apply <사이트폴더>   graviton94.github.io 를 받은 폴더에 사진을 넣고 8개 언어 페이지에 글과 목차를 끼운다
여러 번 돌려도 글은 한 번만 들어간다 (있으면 새 글로 바꾼다). 커밋과 올리기는 하지 않는다.
"""
import html, json, re, shutil, sys
from pathlib import Path

D = Path(__file__).parent
T = json.loads((D / 'text.json').read_text())
ID, CAMP = 'v1-4-0', 'mint_coins_stay_140'
IMG = ['01-coin-flow', '02-one-year', '03-landmark-distance', '04-upgrade-helper', '05-golden-seeds', '06-shooting-stars', '07-next-garden']
GL = {'ko': 'KR', 'ja': 'JP', 'id': 'ID', 'vi': 'VN', 'de': 'DE', 'tr': 'TR'}
ON = 'style="background:#e2eed8;font-weight:700;border-color:#8db29a"'
# 글이 나오는 차례: h 소제목, p 문단, 숫자 묶음은 사진
FLOW = ['p0', 'p1', 'h0', 'p2', (0,), 'p3', 'p4', (1,), 'h1', 'p5', (2,), 'p6', 'p7', 'h2', 'p8', (3, 4), 'h3', 'p9', 'p10', 'p11', (5, 6), 'h4', 'p12', 'p13']
E = lambda s: html.escape(s, quote=True)


def src(l, i):
    """사이트에서의 사진 주소. 손그림(0~2)은 언어마다, 게임 화면(3~6)은 한국어 것을 같이 쓴다."""
    return f"/mintandfriends/{l if i < 3 else 'ko'}/devlog/img/1.4.0/{IMG[i]}.webp"


def local(l, i):
    return D / 'img' / (l if i < 3 and l != 'ko' else '') / f'{IMG[i]}.webp'


def fig(l, i):
    t, u = T[l], src(l, i)
    w, h = (1200, 900) if i < 3 else (810, 1440)
    f, m = (' style="max-width:none"', ' style="aspect-ratio:4/3;width:100%;max-height:none"') if i < 3 else ('', '')
    return (f'<figure id="{ID}-image-{i+1:02}"{f}><a href="{u}" class="shot-open"><img src="{u}" alt="{E(t["alt"][i])}" width="{w}" height="{h}"'
            f' loading="lazy" decoding="async"{m}></a><figcaption>[{t["img"]} {i+1:02}] {E(t["cap"][i])}</figcaption></figure>')


def section(l):
    t, o = T[l], []
    for x in FLOW:
        if isinstance(x, tuple):
            c = 'gallery' if len(x) > 1 else 'gallery release-single'
            s = ' style="grid-template-columns:minmax(0,600px)"' if x[0] < 3 else ''
            o.append(f'<div class="{c}"{s}>' + ''.join(fig(l, i) for i in x) + '</div>')
        else:
            tag = 'h3' if x[0] == 'h' else 'p'
            o.append(f'<{tag}>{E(t[x[0]][int(x[1:])])}</{tag}>')
    utm = f'utm_source=studio_site&utm_medium=devlog&utm_campaign={CAMP}_{l}'
    ref = utm.replace('=', '%3D').replace('&', '%26')
    gl = f'&gl={GL[l]}' if l in GL else ''
    play = E(f'https://play.google.com/store/apps/details?id=io.github.graviton94.mintandfriends&hl={l}{gl}&referrer={ref}&{utm}')
    ja = ' style="word-break:normal;line-break:strict"' if l == 'ja' else ''  # 사이트의 keep-all 은 일본어 줄을 쉼표마다 끊는다
    return (f'<section id="{ID}"{ja} class="sheet release-entry" aria-labelledby="{ID}-title"><div class="mark">{E(t["mark"])}</div><h2 id="{ID}-title">{E(t["title"])}</h2>'
            + ''.join(o) + f'<p class="asset-note">{E(t["note"])}</p><p class="release-summary">{E(t["sum"])}</p><p class="release-meta">{E(t["meta"])}</p>'
            f'<a class="play" href="{play}">{E(t["btn"])}</a></section>')


def nav(l):
    return f'<a href="#{ID}" {ON}>{E(T[l]["nav"])}</a>'


def review(l):
    t, k, r = T[l], T['ko'], []
    add = lambda n, a, b: r.append(f'| {n} | {a} | {b} |')
    for n, key in (('표시', 'mark'), ('목차', 'nav'), ('제목', 'title')): add(n, k[key], t[key])
    for x in FLOW:
        if isinstance(x, tuple):
            for i in x:
                add(f'사진 {i+1:02} 설명', k['cap'][i], t['cap'][i]); add(f'사진 {i+1:02} 대체 글', k['alt'][i], t['alt'][i])
        else:
            i = int(x[1:]); add('소제목' if x[0] == 'h' else f'문단 {i+1}', k[x[0]][i], t[x[0]][i])
    for n, key in (('화면 안내', 'note'), ('요약', 'sum'), ('마지막 줄', 'meta'), ('버튼', 'btn')): add(n, k[key], t[key])
    for key, v in t['g'].items():
        a = k['g'][key]; add('그림 속 글', ' / '.join(a) if isinstance(a, list) else a, ' / '.join(v) if isinstance(v, list) else v)
    return f'# 1.4.0 개발일지 번역 대조표: {l}\n\n고칠 곳은 `../text.json` 의 `{l}` 에서 고치고 `python3 build.py` 를 돌린다. 이 표는 저절로 만든 것이라 직접 고치지 않는다.\n\n| 자리 | 한국어 | {l} |\n|---|---|---|\n' + '\n'.join(r) + '\n'



def latest_first(s):
    """Keep the chapter/archive order, but show versioned release entries newest first."""
    m = re.search(r'<main\b[^>]*>(.*?)</main>', s, re.S)
    assert m, 'main not found'
    body = m.group(1)
    entry = re.compile(r'(?:<!-- Update entry: [^>]* -->)?<section\b[^>]*\bid="([^"]+)"[^>]*>.*?</section>', re.S)
    matches = list(entry.finditer(body))
    assert matches, 'sections not found'
    for prev, nxt in zip(matches, matches[1:]):
        assert not body[prev.end():nxt.start()].strip(), 'unexpected content between sections'
    releases = [x for x in matches if re.fullmatch(r'v\d+(?:-\d+)+', x.group(1))]
    chapters = [x for x in matches if x not in releases]
    releases.sort(key=lambda x: tuple(map(int, x.group(1)[1:].split('-'))), reverse=True)
    new = body[:matches[0].start()] + ''.join(x.group(0) for x in releases + chapters) + body[matches[-1].end():]
    return s[:m.start(1)] + new + s[m.end(1):]


def apply(site):
    for l in T:
        p = site / f'mintandfriends/{l}/devlog/index.html'
        s = p.read_text()
        s = re.sub(rf'<section id="{ID}".*?</section>', '', s, flags=re.S)
        s = re.sub(rf'<a href="#{ID}"[^>]*>.*?</a>', '', s)
        m = re.search(r'<nav[^>]*class="section-nav"[^>]*>(?=<a href="#v1-3-3")', s)
        assert m, f'{l}: 1.3.3 이 맨 앞인 목차를 못 찾았다'
        s = s[:m.end()] + nav(l) + s[m.end():].replace(f'<a href="#v1-3-3" {ON}>', '<a href="#v1-3-3">', 1)
        assert s.count('</main>') == 1, l
        s = s.replace('</main>', section(l) + '</main>')
        s = latest_first(s)
        p.write_text(s)
        for i in range(7):
            q = site / src(l, i).lstrip('/')
            q.parent.mkdir(parents=True, exist_ok=True); shutil.copyfile(local(l, i), q)
        print(l, '넣음')


if len(sys.argv) == 3 and sys.argv[1] == '--apply':
    apply(Path(sys.argv[2]))
else:
    for d in ('site', 'review'): (D / d).mkdir(exist_ok=True)
    for l in T:
        (D / f'site/section-{l}.html').write_text(section(l) + '\n'); (D / f'site/nav-{l}.html').write_text(nav(l) + '\n')
        if l != 'ko': (D / f'review/{l}.md').write_text(review(l))
    print('site/ · review/ 만듦')
