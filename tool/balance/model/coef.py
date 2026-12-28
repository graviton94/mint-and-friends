# 계수표: 값을 1% 올리면 끝나는 날이 몇 % 움직이나 (D-432). 쓰는 법은 run.sh
# four_a_day.json = 하루 네 번 하는 가상 유형 (시뮬레이션에 맞춘 값, 실제 유저 자료가 아니다)
import json, re, subprocess, numpy as np
def fmt(d): return ' '.join(f'{k}=' + (','.join('%.6g' % q for q in v) if isinstance(v, list) else v if isinstance(v, str) else '%.8g' % v) for k, v in d.items())
def model(ds):
    r = subprocess.run(['./model'], input='\n'.join(map(fmt, ds)) + '\n', capture_output=True, text=True).stdout.strip().split('\n'); out = []
    for l in r:
        m = {k: float(v) for k, v in (x.split('=') for x in l.split('|')[0].split())}
        fr = sorted(v for k, v in m.items() if re.fullmatch(r'fr\d+', k)); lm = sorted(v for k, v in m.items() if re.fullmatch(r'lm\d+', k))
        if fr: m['frFirst'] = fr[0]
        if len(fr) == 16: m['frAll'] = fr[-1]
        if lm: m['lmFirst'] = lm[0]
        if len(lm) == 12: m['lmAll'] = lm[-1]
        out.append(m)
    return out
T=json.load(open('four_a_day.json')); PAR={}
fs=np.linspace(.88,1.12,25)
rows=['len1','done12','seedEnd','frFirst','lmFirst','tf','tg','sty11','frAll','lmAll']
base=[{**T,'K':T['K']*f,'S':T['S']*f} for f in fs]
G=lambda k,d:T.get(k,PAR.get(k,d))
def mk(k,f):
    if k=='NS': return {k:[8*f,1]}
    if k in('tfG','tgG','lmG','frG','areaG','rprice'):
        b=PAR.get(k,{'frG':2.1,'areaG':1.7,'rprice':1.15}.get(k)); return {k:1+(b-1)*f}
    if k=='gA': return {'gA':60*f,'gMin':16*f,'gB':5*f}
    if k=='runD': return {k:18*f}
    return {k:G(k,None)*f}
b=model([T])[0]; print('끝나는 날', {q: round(b[q]) for q in rows if q in b}); print('       ', ' '.join('%11s' % q for q in rows))
ks=[('S','별 수입'),('K','에너지'),('gA','재단장 수입 조건'),('runD','수입 조건에 치는 날수'),('rprice','회차마다 강화 값'),('NS','첫 재단장 씨앗'),('ev6','이벤트가 붙잡는 별'),('areaG','정원 별값 배율'),('tfG','여행 시간 값 배율'),('tgG','여행 선물 값 배율'),('frG','친구 값 배율'),('lmG','랜드마크 값 배율')]
out=[]
for k,n in ks:
    r={q:[] for q in rows}
    for h in (.05,.1):
        U=model([{**b,**({k:b[k]*(1+h)} if k in 'SK' else mk(k,1+h))} for b in base]); D=model([{**b,**({k:b[k]*(1-h)} if k in 'SK' else mk(k,1-h))} for b in base])
        for u,d in zip(U,D):
            for q in rows:
                if q in u and q in d: r[q].append(np.log(u[q]/d[q])/(np.log(1+h)-np.log(1-h)))
    m=[np.mean(r[q]) if len(r[q])>20 else np.nan for q in rows]; se=[np.std(r[q])/len(r[q])**.5 if r[q] else 0 for q in rows]
    out.append((n,m)); print('%-6s'%k,' '.join('%5.2f(%.2f)'%x for x in zip(m,se)),flush=True)
