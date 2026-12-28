# 끝나는 날의 겹침(7일 안)과 역전(더 하는 유형이 3일 넘게 늦음) (D-432).
# 쓰는 법: 유형마다 결과 파일을 out_<이름>_<M|L|A|F|B>.txt 로 두고 그 폴더에서 python3 ends.py <이름>
import re,sys
O='MLAFB'
def load(n,p):
    t=open(f'out_{n}_{p}.txt').read()
    d={(k,w):float(x) for x,k,w in re.findall(r'^NV (\S+) R\d+ (\S+) (\S+)',t,re.M)}
    def nth(k,n):
        v=sorted(x for (kk,w),x in d.items() if kk==k); return v[n-1] if len(v)>=n else 999
    e={'여행시간':d.get(('여행강화끝','시간'),999),'여행선물':d.get(('여행강화끝','선물'),999),'씨앗강화':nth('씨앗강화끝',9),'정원12':nth('정원완성',12),'디자인12':nth('고급세트',12),'친구16':nth('친구Lv60',16),'랜드12':nth('랜드마크만렙',12),'첫30':nth('단계30',1),'친구첫만렙':nth('친구Lv60',1),'랜드첫만렙':nth('랜드마크만렙',1)}
    return d,e
for n in sys.argv[1:]:
    L={}
    for p in O:
        try: L[p]=load(n,p)
        except FileNotFoundError: pass
    print('##',n); ps=[p for p in O if p in L]
    ks={k for p in ps for k in L[p][0] if k[0] in('정원완성','고급세트','친구Lv60','랜드마크만렙','단계25','단계30','바구니등급','여행강화끝','씨앗강화끝','친구')}
    bad=[]
    for a,b in zip(ps,ps[1:]):
        for k in ks:
            x,y=L[a][0].get(k,999),L[b][0].get(k,999)
            if y>x+3: bad.append((round(y-x),f'{b}>{a}',k[0]+' '+k[1],round(x),round(y)))
    print(' 역전',len(bad),sorted(bad,reverse=True)[:14])
    for p in ps:
        e={k:v for k,v in L[p][1].items() if v<999}; s=sorted(e.items(),key=lambda x:x[1])
        ov=[f'{a[0]}~{b[0]}({b[1]-a[1]:.0f})' for a,b in zip(s,s[1:]) if b[1]-a[1]<7]
        print(' ',p,' '.join(f'{k}{v:.0f}' for k,v in s),'| 겹침',ov)
