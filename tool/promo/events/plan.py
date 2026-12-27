"""장면마다 누르는 때 · 소리 나는 때를 정한다: seq.json (대사) → ep.json (녹화), time.json (소리)"""
import json,os
D=os.path.dirname(os.path.abspath(__file__))+'/'
seq=json.load(open(D+'seq.json'))
def beat(ch):
    return 5 if ch=='\n' else .6 if ch in ' \u00a0' else 1.6 if ch in '….!?' else 1
def typ(t): return min(1.7,max(.32,sum(map(beat,t))*.042))
shots=[];times={}
for s in seq:
    t=.0; acts=[{'t':0,'js':'window.__talk()'}]; st=[]; t=.35
    n=len(s['rows'])
    for i,(w,x) in enumerate(s['rows']):
        if s['choice'] and i==n-1: x=s['choice'][2][1]
        st.append(dict(at=round(t,2),who=w,text=x,typ=round(typ(x),2)))
        L=len(x.replace('\n',''))
        d=max(3.0,typ(x)+1.15+.036*L)
        if w=='': d=max(3.9,d)
        if s['act']=='2' and s['ev']=='rain' and i==4: d=3.3
        if i==n-1: d+=.6
        if s['choice'] and i==s['choice'][0]: d+=.9
        t+=d
        if i<n-1:
            ch=s['choice'] and i==s['choice'][0]
            acts.append({'t':round(t,2),'tap':[310,708] if ch else [216,300]})
    k=f"{s['ev']}{s['act']}"
    shots.append(dict(id=k,url=f"s=press&p=talk&hold=1&k=ev:{s['ev']}:{s['act']}",dur=round(t,2),actions=acts))
    times[k]=dict(dur=round(t,2),lines=st,title=s['title'])
json.dump({'record':shots},open(D+'ep.json','w'),ensure_ascii=False,indent=1)
json.dump(times,open(D+'time.json','w'),ensure_ascii=False,indent=1)
print({k:v['dur'] for k,v in times.items()}, sum(v['dur'] for v in times.values()))
