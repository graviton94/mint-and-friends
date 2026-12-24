# 시즌 표지(store_cover_season.py)가 쓰는 계절 재료: 배경 · 친구 · 장식 · 문구.
# 상단 배너(그래픽 이미지)는 tool/promo/store/banner.js 가 만든다 (D-332).
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import store_feature as sf

A = sf.A
SEASON = {
    # 배경, 색 보정(채도, 밝기, 덧칠 RGBA), 의상, 뒤 장식(왼쪽 · 오른쪽), 떨어지는 효과
    'spring': dict(bg='yard_bg', tone=(1.1, 1.03, (255, 225, 235, 30)), outfit='picnic',
                   props=[('big_tree_spring', 230, 540, 120), ('lantern_spring', 120, 1000, 250)],
                   fx=[('cherry_petal', 22, 34), ('butterfly_open', 3, 34)]),
    'summer': dict(bg='seaside_bg', tone=(1.12, 1.04, (255, 240, 200, 18)), outfit='summer',
                   props=[('parasol_summer', 190, 545, 150), ('sandcastle_summer', 110, 1000, 270)],
                   fx=[('sun_sparkle', 9, 30)]),
    # 가을은 다음 업데이트 구역(사과 과수원) 그림을 미리 쓴다
    'autumn': dict(bg='@orchard_bg', tone=(1.1, 1.0, (255, 170, 80, 40)), outfit='autumn',
                   props=[('@apple_tree_autumn', 230, 540, 120), ('@scarecrow_autumn', 130, 1000, 245)],
                   fx=[('maple_leaf', 22, 34), ('ginkgo_leaf', 12, 30)]),
    'winter': dict(bg='snow_village_bg', tone=(1.0, 0.95, (120, 140, 210, 35)), outfit='winter',
                   props=[('big_tree_winter', 230, 540, 120), ('snowman', 120, 1000, 255)],
                   fx=[('snowflake', 30, 26)]),
}


ORCHARD = 'assets/art/'

# 친구는 최대 5명: 가운데 민트(bori)는 늘 고정, 나머지 4명과 자세는 시즌마다 바꾼다
# 자리: 뒤 왼쪽 · 앞 왼쪽 · (가운데 민트) · 앞 오른쪽 · 뒤 오른쪽
SLOTS = [(590, 222, 160), (668, 268, 182), (782, 238, 220), (892, 268, 182), (952, 222, 150)]
LINEUP = {
    'spring': [('nabi', 'wave'), ('dubu', 'happy'), ('bori', 'happy'), ('kongtteok', 'idle'), ('danpung', 'wave')],
    'summer': [('pposong', 'happy'), ('bogeul', 'wave'), ('bori', 'wave'), ('kwak', 'happy'), ('dotori', 'idle')],
    'autumn': [('mochi', 'idle'), ('dotori', 'happy'), ('bori', 'idle'), ('danpung', 'happy'), ('nabi', 'wave')],
    'winter': [('kwak', 'wave'), ('pposong', 'idle'), ('bori', 'happy'), ('dubu', 'wave'), ('bogeul', 'happy')],
}


def art(path):
    # '@이름' = 비축 콘텐츠(사과 과수원) 그림
    if '/@' in path:
        d, n = path.split('/@')
        return ORCHARD + d.split('/')[-1] + '/' + n
    return A + path


J, I = sf.JUA, sf.IPA
TAG = {
    'spring': {'ko': ('벚꽃 정원에 봄이 왔어요!', J), 'en': ('Spring blooms in your garden!', J), 'ja': ('桜の庭に春が来たよ!', I), 'es': ('¡La primavera florece!', J),
               'tr': ('Bahçende bahar çiçek açtı!', J), 'de': ('Frühling in deinem Garten!', J)},
    'summer': {'ko': ('바닷가 정원의 여름 휴가!', J), 'en': ('Summer by the seaside!', J), 'ja': ('海辺の庭で夏休み!', I), 'es': ('¡Verano junto al mar!', J),
               'tr': ('Sahilde yaz tatili!', J), 'de': ('Sommer am Meer!', J)},
    'autumn': {'ko': ('단풍 가득 가을 정원!', J), 'en': ('A cozy autumn garden!', J), 'ja': ('紅葉いっぱいの秋の庭!', I), 'es': ('¡Un jardín de otoño!', J),
               'tr': ('Sıcacık bir sonbahar bahçesi!', J), 'de': ('Ein gemütlicher Herbstgarten!', J)},
    'winter': {'ko': ('눈 내리는 겨울 정원!', J), 'en': ('A snowy winter garden!', J), 'ja': ('雪ふる冬の庭!', I), 'es': ('¡Un jardín nevado!', J),
               'tr': ('Karla kaplı kış bahçesi!', J), 'de': ('Ein verschneiter Wintergarten!', J)},
}
