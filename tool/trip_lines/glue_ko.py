# 한국어 대사 낱말 묶기 (D-303): 줄이 좁을 때 '좋은 | 자리' · '별이랑 | 경험치' · '챙겨 | 올게' 처럼
# 붙어야 할 두 낱말 사이가 끊기지 않게 빈칸을 줄바꿈 없는 빈칸(U+00A0)으로 바꾼다.
import re
NB='\u00a0'
# 뒷말을 꾸미는 말 (관형형 · 수 · 지시)
ADN=set('''본 안 한 두 세 네 열 백 따뜻한 높은 큰 있는 멋진 반짝이는 터질 띄운 비친 마시는 떨어지는 따끈한 할 어두운 작은 오는
달콤한 만들 쏘는 좋아할 올라온 아끼던 동그란 피곤한 노는 싶은 뜨끈한 잠들려던 바른 맨 그런 하얀 …재미없었던 무서웠던 단 좋은
숨긴 둔 숨기던 숨길 놓치는 쌉쌀한 차가운 녹인 꿈꾸던 예쁠 같은 준 닿을 주려던 들려줄 녹을 걸어온 녹는 밟는 가꾸던 떠나던 덮인
내려다본 모이는 머지않은 다녀온 쉬던 모험하는 자란 찾는 빠른 숨은 모르는 맛있는 가는 찾던 흔들리는 올라가는 날릴 읽던 날리는
넣은 섞던 시원한 띄우는 빨간 만난 아는 떨던 최고일 새 첫 제일 가장 이 그 저 어느 처음 좋을 줄 될 갈 올 볼 먹을 있을'''.split())
# 한 글자 부사 · 소유 (뒷말에 붙임): 꼭 온천처럼, 귀가 축 처졌는데, 내 스카프, 제 방, 이번 주에
ADN|=set('꼭 축 딱 푹 꽉 막 더 또 안 못 잘 좀 참 쏙 톡 펑 확 쭉 곧 늘 다 깡충 퐁당 풍덩 깜짝 내 제 우리 네 이번 다음 지난 옛날'.split())
# 뒷말과 한 낱말처럼 읽히는 이름씨 (꿀 케이크, 낙엽 길, 인기 여행지, 보물 지도, 사탕 가로등)
NOUN=set('''과자 구름 꿀 낙엽 눈 대나무 도토리 등불 모래성 모양 물가 물받이 바다 바람 밤바다 보물 사탕 가로등 소금 수영 숲 스카프
씨앗 얼음 온천 요리사 유자 유리 인기 잎 정원 차 찻잎 탐험대 텃밭 파도 휴가 허수아비 축제 과수원 별 꽃 생강 사과 바닷가 수다 길
겨울 여름 가을 봄 나들이 햇살 새싹 꼬마 사과꽃 진저 시나몬 바질 루이보스 소풍 물 목표 생강차 꽃잎 마카롱 초콜릿 솜사탕 아이스크림
버섯 눈꽃 옛 과자 나무 대회 별가루 별사탕 고향 꽃꿀 온천욕 노천탕 종이 석등 분재 찻집 말차 여행지 새 수집함 오리 돌 모래 조개 별빛 밤 해바라기'''.split())
ADN|=NOUN
# 앞말에 붙는 보조 용언 · 의존 명사 (챙겨 올게, 놀래 줬어, 매달려 봤어, 숨겨 놨어, 녹아 버렸어)
AUX=re.compile(r'^(줄|주|줘|준|줬|주던|주려던|드릴|봤|보|볼|본|올|왔|와|갈|갔|가|놓|놨|두|둬|뒀|버렸|버려|있|싶)')
VEND=re.compile(r'(아|어|여|워|와|겨|려|해|쳐|켜|춰|줘|둬|봐|떠|고|서|러|내|래|채|져|녀|게)$')
NUM=set('하나 둘 셋 넷 다섯 여섯 일곱 여덟 아홉 열 스무 서른 백 아흔아홉 1호 몇'.split())
COUNTER=set('개 번 배 바퀴 장 잔 그루 가지 뼘 명 송이 입 마리 살 시간'.split())
DEP=re.compile(r'^(뻔|수$|거야|거|것|줄|적|때|님$|속$|중)')
PAIR=re.compile(r'(랑|이랑|하고|와|과)$')
def glue(s, cap=9):
    ws=s.split(' ')
    # 0 = 끊어도 됨, 2 = 꼭 붙임(꾸밈 · 수 · 보조 용언), 1 = 되도록 붙임(이름씨 묶음 · 랑)
    link=[]
    for a,b in zip(ws,ws[1:]):
        st=0
        if not re.search(r'[.!?…~,]$',a):
            if a in ADN-NOUN or a in NUM or (a.endswith('의') and len(a)>=2): st=2
            elif b.rstrip('.!?…~,') in COUNTER or DEP.match(b): st=2
            elif AUX.match(b) and VEND.search(a): st=2
            elif a in NOUN: st=1
            elif PAIR.search(a) and len(a)>=2: st=1
        link.append(st)
    def chunks():
        out=[];cur=[0]
        for i,st in enumerate(link):
            if st: cur.append(i+1)
            else: out.append(cur);cur=[i+1]
        out.append(cur);return out
    def clen(c): return sum(len(ws[i].replace('{place}','장소장소')) for i in c)+len(c)-1
    # 너무 긴 묶음은 약한 고리부터, 뒤에서부터 푼다
    for level in (1,2):
        changed=True
        while changed:
            changed=False
            for c in chunks():
                if clen(c)>cap:
                    for i in reversed(c[:-1]):
                        if link[i]==level: link[i]=0; changed=True; break
                if changed: break
    res=ws[0]
    for st,b in zip(link,ws[1:]): res+=(NB if st else ' ')+b
    return res
if __name__=='__main__':
    import json,os,sys
    d=json.load(open(os.path.join(os.path.dirname(__file__),'ko.json')))
    for k,v in list(d.items())[:: max(1,int(sys.argv[1]) if len(sys.argv)>1 else 7)]:
        print(glue(v).replace(NB,'_'))
