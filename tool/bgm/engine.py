"""이벤트 정원 배경음 엔진: make_audio.py 의 악기 · 울림을 쓰고, 달마다 다른 악기를 더한다."""
import os, sys, re, numpy as np
sys.path.insert(0,os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import make_audio as M
from make_audio import SR, midi, hz, tvec, fade, lowpass, highpass, bandpass, pan2
rng=np.random.default_rng(1212); VERB=True
Q={'':[0,4,7],'m':[0,3,7],'7':[0,4,7,10],'maj7':[0,4,7,11],'m7':[0,3,7,10],'add9':[0,4,7,14],'6':[0,4,7,9],'m6':[0,3,7,9],
   'sus':[0,5,7],'7sus':[0,5,7,10],'dim7':[0,3,6,9],'5':[0,7,14]}
def chord(n):
    base=None
    if '/' in n: n,b=n.split('/'); base=midi(b+'0')%12
    m=re.match(r'([A-G][b#]?)(.*)',n); r=midi(m[1]+'0')%12
    return r,Q[m[2]],r if base is None else base
def voic(n,lo=55): r,iv,_=chord(n); return sorted({lo+((r+i-lo)%12) for i in iv})
def bassn(n,lo=36): return lo+((chord(n)[2]-lo)%12)
def bars(s,beats):
    out,b=[],0.
    for tok in s.split():
        n,d=tok.split(':'); d=float(d)
        if n!='r': out.append((b,d,midi(n)))
        b+=d
    assert abs(b-beats)<1e-6,(s,b); return out
# ---- 악기 (모두 배음을 더해 만든 부드러운 소리)
def harm(f,t,amps,taus=None,det=0.):
    y=np.zeros_like(t)
    for k,a in enumerate(amps,1):
        if f*k>SR*.42 or a==0: continue
        w=a*np.sin(2*np.pi*f*k*t+k*.7)
        y+=w*np.exp(-t/taus[k-1]) if taus is not None else w
    return y
def pluck(f,vel=.7,dur=1.6,pos=.22,tau=.95,damp=.30,br=1.25,K=22,body=.05):
    t=tvec(dur); T=tau*(330/f)**.42; y=np.zeros_like(t)
    for k in range(1,K+1):
        fk=f*k*np.sqrt(1+.00012*k*k)
        if fk>9000: break
        y+=np.sin(np.pi*k*pos)/k**br*np.sin(2*np.pi*fk*t)*np.exp(-t*(1+damp*(k-1))/T)
    y+=body*lowpass(rng.standard_normal(len(t)),1800)*np.exp(-t/.006)
    return fade(y*np.clip(t/.0025,0,1)*vel,0,.06)
def guitar(f,v=.7,d=1.8): return pluck(f,v,d,.24,1.15,.26,1.25)
def uke(f,v=.7,d=.9): return pluck(f,v,d,.30,.42,.34,1.15,body=.08)
def harp(f,v=.6,d=2.2): return pluck(f,v,d,.38,1.3,.42,1.55,body=.02)
def koto(f,v=.7,d=2.0): 
    return pluck(f,v,d,.17,.95,.36,1.38,body=.05)
def pizz(f,v=.8,d=.5): return pluck(f,v,d,.32,.20,.55,1.35,body=.10)
def env(n,a,r):
    t=np.arange(n)/SR; D=n/SR; return np.clip(t/a,0,1)**1.3*np.clip((D-t)/r,0,1)**1.2
def vib(f,n,rate=5.2,depth=.0055,delay=.18):
    t=np.arange(n)/SR; return 2*np.pi*np.cumsum(f*(1+depth*np.clip((t-delay)/.25,0,1)*np.sin(2*np.pi*rate*t)))/SR
def blow(f,dur,v,amps,a=.045,r=.09,breath=.02,**kw):
    n=int((dur+r)*SR); ph=vib(f,n,**kw); y=sum(q*np.sin(ph*k+k*.6) for k,q in enumerate(amps,1) if q and f*k<SR*.42)
    if breath: y=y+breath*bandpass(rng.standard_normal(n),min(1200,f*1.2),min(9000,f*5))
    return y*env(n,a,r)*v
def flute(f,d,v=.5): return blow(f,d,v,[1,.28,.11,.04],.055,.10,.035)
def ocarina(f,d,v=.5): return blow(f,d,v,[1,.10,.07],.06,.14,.018,depth=.0045)
def clar(f,d,v=.5): return blow(f,d,v,[1,.05,.36,.04,.16,.03,.07],.035,.08,.008,depth=.003)
def horn(f,d,v=.5): return blow(f,d,v,[1,.62,.40,.22,.12,.06],.028,.07,.004,depth=.004)
def brass(f,d,v=.5): return lowpass(blow(f,d,v,[1,.75,.55,.35,.2,.12,.07],.03,.10,.004,depth=.003),2600)
def reed(f,d,v=.5,spread=6):
    n=int((d+.07)*SR); y=0
    for c in (-spread,spread):
        ph=vib(f*2**(c/1200),n,5.4,.003,.2); y=y+sum(np.sin(ph*k+k*c)/k**1.05*(1.25 if 2<=k<=4 else 1) for k in range(1,12) if f*k<SR*.42)
    return lowpass(y*.5*env(n,.03,.07)*v,3000)
def vibes(f,v=.6,d=1.8):
    t=tvec(d); T=.95*(440/f)**.3; y=np.sin(2*np.pi*f*t)*np.exp(-t/T)+.16*np.sin(2*np.pi*4*f*t)*np.exp(-t/(T*.18))+.05*np.sin(2*np.pi*10*f*t)*np.exp(-t/.02)*(f*10<SR*.42)
    return fade(y*(1+.16*np.sin(2*np.pi*5.1*t))*np.clip(t/.003,0,1)*v,0,.08)
def pan_(f,v=.6,d=1.1):
    t=tvec(d); fr=f*(1+.012*np.exp(-t/.02)); ph=2*np.pi*np.cumsum(fr)/SR
    y=np.sin(ph)*np.exp(-t/.42)+.55*np.sin(2*ph+.4)*np.exp(-t/.30)+.22*np.sin(3*ph)*np.exp(-t/.16)+.12*np.sin(4.02*ph)*np.exp(-t/.08)
    return fade(y*(1+.10*np.sin(2*np.pi*6*t))*np.clip(t/.004,0,1)*v*.75,0,.06)
def mbox(f,v=.6,d=2.2):
    t=tvec(d); T=.85*(700/f)**.4; y=np.sin(2*np.pi*f*t)*np.exp(-t/T)+.22*np.sin(2*np.pi*2.01*f*t)*np.exp(-t/(T*.4))
    for r,a,q in ((5.42,.16,.10),(9.1,.05,.03)):
        if f*r<SR*.42: y+=a*np.sin(2*np.pi*f*r*t)*np.exp(-t/q)
    return fade(y*np.clip(t/.002,0,1)*v*.85,0,.08)
def drip(f,v=.6,d=.45):
    t=tvec(d); fr=f*(1-.30*np.exp(-t/.018)); y=np.sin(2*np.pi*np.cumsum(fr)/SR)*np.exp(-t/.10)+.18*np.sin(2*np.pi*np.cumsum(fr*2)/SR)*np.exp(-t/.05)
    return fade(y*np.clip(t/.002,0,1)*v,0,.05)
def sleigh(v=.5):
    t=tvec(.16); y=highpass(rng.standard_normal(len(t)),6000)*.35
    for f in (4180,5230,6120,7340,8210): y+=np.sin(2*np.pi*f*rng.uniform(.995,1.005)*t+rng.uniform(0,6))*.16
    return fade(y*np.clip(t/.006,0,1)*(np.exp(-t/.035)+.35*np.exp(-np.abs(t-.055)/.02))*v,0,.02)
def wood(v=.5,f=820):
    t=tvec(.14); y=np.sin(2*np.pi*f*t)*np.exp(-t/.022)+.5*np.sin(2*np.pi*f*1.62*t)*np.exp(-t/.012); return fade(y*np.clip(t/.0015,0,1)*v,0,.02)
def drum(v=.6,f=78,tau=.20):
    t=tvec(.7); fr=f*(1+.45*np.exp(-t/.03)); y=np.sin(2*np.pi*np.cumsum(fr)/SR)*np.exp(-t/tau)+.06*lowpass(rng.standard_normal(len(t)),900)*np.exp(-t/.02); return fade(y*np.clip(t/.003,0,1)*v,0,.05)
def tamb(v=.5):
    t=tvec(.14); y=highpass(rng.standard_normal(len(t)),5200)*np.exp(-t/.03); return fade(y*np.clip(t/.004,0,1)*v,0,.02)
# ---- 곡 하나
class Song:
    def __init__(s,bpm,beats,n_bars,swing=0.,hum=.005,seed=5):
        s.beat=60/bpm; s.beats=beats; s.bar=beats*s.beat; s.L=int(round(n_bars*s.bar*SR)); s.N=s.L+10*SR; s.swing=swing*s.beat; s.h=hum; s.b={}; s.r=np.random.default_rng(seed); s.n_bars=n_bars
    def bus(s,k,pan=0.,gain=1.,send=.35,lp=6000): s.b[k]=[np.zeros(s.N),pan,gain,send,lp]
    def at(s,bar,b,unit=1.): return bar*s.bar+b*s.beat+(s.swing if s.swing and abs(b%1-.5)<1e-6 else 0)
    def put(s,k,y,bar,b,g=1.,hum=True): M.mix_into(s.b[k][0],y,max(0,s.at(bar,b)+(s.r.normal(0,s.h) if hum else 0)),g)
    def pad(s,k,bar,b,n,ch,lo=55,g=.045,a=.8,r=1.6):
        if k not in s.b: s.b[k]=[np.zeros((2,s.N)),0,1.,.4,1500]
        for m in voic(ch,lo):
            for det,p in ((-6,-.6),(6,.6)):
                y=M.pad_voice(hz(m),n*s.beat,attack=a,release=r,detune_cents=det+s.r.normal(0,1))*g; i=int(s.at(bar,b)*SR); q=pan2(y,p); j=min(s.N,i+q.shape[1]); s.b[k][0][:,i:j]+=q[:,:j-i]
    def finish(s,room=2.6,wet=.36,lufs=-17.,echo=None):
        dry=np.zeros((2,s.N)); snd=np.zeros((2,s.N)); lev={}
        for k,(x,p,g,q,lp) in s.b.items():
            y=lowpass(x,lp)*g; y=y if y.ndim==2 else pan2(y,p); y=highpass(y,120) if x.ndim==2 else y; dry+=y; snd+=y*q; lev[k]=round(M.loudness(highpass(y[:,:s.L:],300)),0)
        if VERB: print('   ',' '.join(f'{k}{int(v)}' for k,v in sorted(lev.items(),key=lambda z:-z[1])))
        w=M.apply_reverb(snd,M.reverb_ir(room)); n=max(s.N,w.shape[1]); mx=np.zeros((2,n)); mx[:,:s.N]+=dry; mx[:,:w.shape[1]]+=w*wet
        if echo:
            e=M.pingpong(sum((pan2(lowpass(s.b[k][0],4000)*s.b[k][2],0) for k in echo[0])),echo[1]*s.beat,fb=.32,taps=4); n2=max(n,e.shape[1]); m2=np.zeros((2,n2)); m2[:,:n]=mx; m2[:,:e.shape[1]]+=e*echo[2]; mx=m2
        lp=mx[:,:s.L].copy(); tail=mx[:,s.L:]
        for k in range(0,tail.shape[1],s.L): q=tail[:,k:k+s.L]; lp[:,:q.shape[1]]+=q
        tri=M.compress(highpass(np.concatenate([lp]*3,axis=1),40),thresh_db=-23,ratio=1.9)
        return M.normalize(tri[:,s.L:2*s.L],lufs,peak_db=-2)
# ---- 화음과 가락이 부딪히는지 보기
def clash(name,prog,mel,beats):
    for i,(ch,ml) in enumerate(zip(prog,mel)):
        for b,d,m in bars(ml,beats):
            x=0
            for c,n in ch:
                if x<=b<x+n or (b<x<b+d and b+d-x>=1):
                    r,iv,_=chord(c); pcs={(r+q)%12 for q in iv}; pc=m%12
                    if pc not in pcs and d>=1 and (((pc-1)%12) in pcs or (((pc+1)%12) in pcs and (pc-r)%12 not in (2,9,5))): print('  부딪힘?',name,'마디',i+1,'박',b,c,M.NOTE_PC and ['C','C#','D','D#','E','F','F#','G','G#','A','A#','B'][pc],d)
                x+=n
        assert abs(sum(n for _,n in ch)-beats)<1e-6,(name,i)
