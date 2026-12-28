# 회차마다 별 · 코인이 어디로 갔나 (D-432). 쓰는 법: SIM_DIAG=1 로 tool/dev/sim.sh 를 돌린 결과 파일을 준다: python3 tool/balance/ledger.py /tmp/mint/sim_a.txt
import re,sys
def load(f):
    R={}
    for l in open(f):
        m=re.match(r'LED([CS]) R(\d+) d(\d+)~(\d+) in=(\S+) left=(\S+) ?(.*)',l)
        if m: R.setdefault(m[1],[]).append((int(m[2]),int(m[3]),int(m[4]),float(m[5]),float(m[6]),{k:float(v) for k,v in (x.split('=') for x in m[7].split())}))
    return R
CG=[('등급',['up:basketTier']),('생산력',['up:flowerPower','up:snackPower','up:teaPower','up:stardustPower','up:fruitPower']),('수입',['up:income']),('편의',['up:autoMerge','up:autoSpawn','up:offlineCap','up:energyRegen','up:orderStars','up:flowerSpark','up:snackSpark','up:teaSpark','up:stardustSpark','up:fruitSpark']),('친구',['friend']),('랜드',['landmark']),('여행',['tripup']),('디자인',['style'])]
SG=[('새장식',['decorNew']),('새랜드길',['landmarkNew','pathNew']),('다시장식',['decorRep']),('다시랜드길',['landmarkRep','pathRep']),('이벤트',['event']),('화단',['bed'])]
def show(f,B=((1,30),(31,90),(91,180),(181,365))):
    R=load(f)
    for k,G,t in (('S',SG,'별'),('C',CG,'코인')):
        for a,b in B:
            rs=[r for r in R[k] if a<=(r[1]+r[2])/2<=b]
            if not rs: continue
            if k=='S':
                T=sum(r[3] for r in rs); g={n:sum(r[5].get(c,0) for r in rs for c in cs)/T for n,cs in G}; g['재단장때사라짐/남음']=sum(r[4] for r in rs)/T
            else:
                g={n:sum(sum(r[5].get(c,0) for c in cs)/max(r[3],1) for r in rs)/len(rs) for n,cs in G}; g['재단장때사라짐']=sum(r[4]/r[3] for r in rs)/len(rs); g['시장등']=1-sum(g.values())
            print(f'  {t} {a:3}~{b:3}일 ({len(rs)}회차)',' '.join(f'{n} {100*v:.0f}' for n,v in g.items()))
if __name__=='__main__':
    for f in sys.argv[1:]: print('##',f); show(f)
