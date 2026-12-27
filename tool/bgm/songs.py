"""이벤트 정원 열두 곡 (1월 ~ 12월). 만들기는 make.py."""
import sys, os, numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from engine import *
P=lambda s,beats=4: [[(x.split(':')[0],float(x.split(':')[1])) if ':' in x else (x,beats) for x in b.split()] for b in s.split('|')]
MM=lambda s: [x.strip() for x in s.split('|')]
SONG={}
def song(bpm,beats,order,sec,**kw):
    prog=[];mel=[];tag=[]
    for o in order.split(): p,m=sec[o]; prog+=p; mel+=m; tag+=[o]*len(p)
    for o,(p,m) in sec.items(): assert len(p)==len(m),(o,len(p),len(m)); clash(kw.get('name',''),p,m,beats)
    s=Song(bpm,beats,len(prog),kw.get('swing',0),kw.get('hum',.005)); return s,prog,mel,tag
def at_ch(ch,b):
    x=0
    for c,n in ch:
        if b<x+n: return c
        x+=n
    return ch[-1][0]
def each(ch):
    x=0
    for c,n in ch: yield x,c,n; x+=n

def onsen():   # 1월: 눈 내리는 온천. 느린 오르골 + 고토, 5음계
    A=P('Fadd9|Dm7|Bbmaj7|C7sus|F/A|Dm7|Gm7|C7sus:2 C:2'); B=P('Bbmaj7|C|Am7|Dm7|Gm7|Am7|Bbmaj7|C7sus:2 C7:2')
    a=MM('C5:1 D5:.5 F5:.5 A5:2|G5:1 F5:.5 D5:.5 C5:2|D5:1 F5:.5 G5:.5 A5:1 C6:1|G5:3 r:1|C5:1 D5:.5 F5:.5 A5:1.5 C6:.5|D6:1 C6:.5 A5:.5 F5:2|G5:1 A5:.5 G5:.5 F5:1 D5:1|F5:1 G5:1 C5:2')
    b=MM('D6:1.5 C6:.5 A5:1 F5:1|G5:1 C6:1 G5:2|A5:1.5 G5:.5 E5:1 C5:1|D5:1 F5:1 A5:2|Bb5:1.5 A5:.5 G5:1 D5:1|C5:1 E5:1 A5:2|D5:.5 F5:.5 A5:1 C6:1 D6:1|C6:2 Bb5:1 G5:1')
    z=a[:4]+MM('A5:1 C6:1 D6:1 C6:1|A5:1.5 G5:.5 F5:2|G5:1 A5:.5 Bb5:.5 D6:1 C6:1|F5:1 G5:1 C5:2')
    s,pr,ml,tg=song(82,4,'A B Z',{'A':(A,a),'B':(B,b),'Z':(A,z)},hum=.009)
    s.bus('lead',.12,.95,.6,7000); s.bus('koto',-.35,1.0,.4,4200); s.bus('bell',.4,.5,.9,6500); s.bus('bass',0,.7,.08,600); s.bus('fl',-.1,.42,.6,4000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.040,a=1.1,r=2.0); s.put('bass',M.pluck_bass(hz(bassn(c)),.55,n*s.beat*.8),i,x)
        for b_,d,k in bars(m,4):
            s.put('lead',mbox(hz(k),.60*s.r.uniform(.88,1),2.6),i,b_)
            if tg[i]=='B': s.put('fl',flute(hz(k-12),d*s.beat*.92,.42),i,b_)
        o=[0,1,2,3,2,1]
        for q,b_ in enumerate((0,.5,1,2,2.5,3)): v=voic(at_ch(ch,b_),57); s.put('koto',koto(hz(v[o[q]%len(v)]),.40 if q%3==0 else .27,1.6),i,b_)
        if i%4==3: [s.put('bell',M.bell(hz(midi(n)),.30,2.8),i,3+q*.25) for q,n in enumerate(('G6','C7'))]
        if i%8==0: s.put('bell',M.bell(hz(midi('F5')),.34,3.4),i,0)
    return s.finish(3.4,.46,-18.5)

def cocoa():   # 2월: 코코아 냄새 나는 작은 카페. 살랑이는 스윙, 비브라폰
    A=P('Bbmaj7:2 G7:2|Cm7:2 F7:2|Dm7:2 G7:2|Cm7:2 F7:2|Bbmaj7:2 Bb7:2|Ebmaj7:2 Ebm6:2|Dm7:2 G7:2|Cm7:2 F7:2'); E=A[:6]+P('Cm7:2 F7:2|Bb6')
    B=P('Ebmaj7|Edim7|Bbmaj7|G7|Cm7|Cm7|C7|F7sus:2 F7:2')
    a=MM('F5:.5 D5:.5 r:.5 F5:.5 G5:1 D5:1|Eb5:.5 C5:.5 r:.5 Eb5:.5 F5:1 C5:1|D5:.5 F5:.5 A5:1 G5:.5 F5:.5 D5:1|Eb5:.5 G5:.5 F5:2 r:1|F5:.5 D5:.5 r:.5 F5:.5 Bb5:1 Ab5:1|G5:1 Bb5:1 Gb5:1 Eb5:1|F5:.5 A5:.5 F5:.5 D5:.5 B4:1 D5:1|C5:1 Eb5:.5 D5:.5 C5:1 r:1')
    e=a[:6]+MM('Eb5:.5 G5:.5 F5:.5 Eb5:.5 C5:1 A4:1|Bb4:2.5 r:1.5')
    b=MM('Bb5:1.5 G5:.5 Eb5:2|Bb5:1 G5:1 E5:2|F5:1.5 D5:.5 A5:2|G5:1 F5:1 D5:2|Eb5:.5 F5:.5 G5:1 C6:1 Bb5:1|G5:1.5 F5:.5 Eb5:2|E5:1 G5:1 Bb5:1 G5:1|F5:2 Eb5:1 C5:1')
    s,pr,ml,tg=song(112,4,'A E B E',{'A':(A,a),'E':(E,e),'B':(B,b)},swing=.16,hum=.007)
    s.bus('lead',.15,.95,.42,6000); s.bus('cl',-.15,.55,.45,3800); s.bus('gt',-.35,1.3,.25,3200); s.bus('bass',0,.95,.06,800); s.bus('br',.25,.20,.15,7000); s.bus('ck',.3,.10,.1,8000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        nx=pr[(i+1)%len(pr)][0][0]
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.030,a=.5,r=1.0)
            r0=bassn(c,34); iv=chord(c)[1]; walk=[r0,r0+iv[1],r0+iv[2],r0+iv[1]] if n==4 else [r0,r0+iv[2]]
            tgt=bassn(at_ch(ch,x+n) if x+n<4 else nx,34)
            if n==4: walk[3]=tgt+(1 if s.r.random()<.5 else -1)
            for q,k in enumerate(walk): s.put('bass',M.pluck_bass(hz(k),.72 if q%2==0 else .60,s.beat*.82),i,x+q)
            for b_ in ((x+.5,),(x+.5,x+2.5))[n==4]:
                for k in voic(c,58)[:4]: s.put('gt',pluck(hz(k),.16,.5,.3,.30,.4,1.4),i,b_+.0)
        for b_,d,k in bars(m,4):
            if tg[i]=='B': s.put('cl',clar(hz(k-12),d*s.beat*.94,.50),i,b_); s.put('lead',vibes(hz(k),.22,1.6),i,b_)
            else: s.put('lead',vibes(hz(k),.60*s.r.uniform(.86,1),max(1.0,d*s.beat+.7)),i,b_)
        for b_ in (1,3): s.put('br',M.brush(.6),i,b_)
        for b_,v in ((0,.5),(1,.42),(1.5,.30),(2,.5),(3,.42),(3.5,.30)): s.put('ck',M.shaker(v),i,b_)
    return s.finish(1.7,.26,-17.5)

def bloom():   # 3월: 도시락 들고 걷는 봄 소풍. 우쿨렐레 + 휘파람 같은 플루트
    A=P('G|D|Em|C|G|Em7|Am7|D7'); E=A[:6]+P('Am7:2 D7:2|G'); B=P('C|D|Bm7|Em|Am7|Bm7|C|D7sus:2 D7:2')
    a=MM('D5:.5 G5:.5 B5:.5 G5:.5 D6:1 B5:1|A5:.5 F#5:.5 A5:.5 D6:.5 A5:2|B5:.5 G5:.5 E5:.5 G5:.5 B5:1 G5:1|C6:.5 B5:.5 A5:.5 G5:.5 E5:2|D5:.5 G5:.5 B5:.5 G5:.5 D6:1 E6:1|D6:.5 B5:.5 G5:1 E5:1 G5:1|A5:.5 C6:.5 E6:1 D6:.5 C6:.5 A5:1|F#5:.5 A5:.5 D6:1 C6:.5 A5:.5 F#5:1')
    e=a[:6]+MM('C6:.5 B5:.5 A5:1 F#5:.5 A5:.5 C6:1|B5:.5 D6:.5 G5:2 r:1')
    b=MM('E6:1.5 D6:.5 C6:1 G5:1|F#5:1 A5:1 D6:2|D6:1.5 B5:.5 F#5:1 A5:1|G5:1 B5:1 E5:2|C6:1 A5:.5 C6:.5 E6:1 C6:1|D6:1 B5:.5 D6:.5 F#6:2|E6:.5 D6:.5 C6:1 G5:1 E5:1|G5:1 A5:1 F#5:.5 A5:.5 C6:1')
    s,pr,ml,tg=song(122,4,'A E B E',{'A':(A,a),'E':(E,e),'B':(B,b)},swing=.05)
    s.bus('lead',.1,.80,.42,5200); s.bus('xy',-.2,.55,.35,6000); s.bus('uke',-.3,.95,.22,4500); s.bus('bass',0,.85,.05,800); s.bus('shk',.35,.09,.1,9000); s.bus('kick',0,.40,.05,900); s.bus('clap',.15,.16,.3,5000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.032,a=.4,r=.9); r0=bassn(c)
            for b_,k in ((0,0),(1,7 if chord(c)[1][2]==7 else 6),(2,0),(3,7 if chord(c)[1][2]==7 else 6)):
                if b_<n: s.put('bass',M.pluck_bass(hz(r0+(k if b_%2 else 0)),.75 if b_%2==0 else .55,s.beat*.5),i,x+b_)
        for b_,v in ((.5,.8),(1.5,.9),(2,.5),(2.5,.8),(3.5,.9)):
            for q,k in enumerate(voic(at_ch(ch,b_),62)): s.put('uke',uke(hz(k),.21*v,.55),i,b_+q*.018)
        for b_,d,k in bars(m,4):
            g=min(d*s.beat*.86,d*s.beat-.03); v=.50*s.r.uniform(.88,1)
            if tg[i]=='A' and i<8: s.put('xy',M.marimba(hz(k),.70*v/.5,.9),i,b_); 
            else: s.put('lead',flute(hz(k),g,v),i,b_); s.put('xy',M.marimba(hz(k-12 if tg[i]=='B' else k),.34,.8),i,b_)
        for q in range(8): s.put('shk',M.shaker(.5 if q%2==0 else .33),i,q*.5)
        for b_ in (0,2): s.put('kick',M.soft_kick(.6),i,b_)
        if i>=8:
            for b_ in (1,3): s.put('clap',M.brush(.7),i,b_)
    return s.finish(1.9,.26,-17)

def rain():    # 4월: 나팔이 부르면 연못이 '통' 하고 대답
    A=P('C|C|Am7|Am7|F|F|G7sus|G7'); B=P('Fmaj7|Em7|Dm7|Cmaj7|Fmaj7|Em7:2 A7:2|Dm7|G7sus:2 G7:2')
    call={0:'G4:1 C5:.5 D5:.5 E5:1 r:1',2:'E5:1 D5:.5 C5:.5 A4:1 r:1',4:'F4:1 A4:.5 C5:.5 F5:1 r:1',6:'D5:1 C5:.5 D5:.5 G4:1 r:1'}
    ans={1:'r:.5 E6:.5 G6:.5 r:.5 C6:.5 r:.5 E6:.5 r:.5',3:'r:.5 C6:.5 E6:.5 r:.5 A5:.5 r:.5 C6:.5 r:.5',5:'r:.5 A5:.5 C6:.5 r:.5 F6:.5 r:.5 C6:.5 r:.5',7:'r:.5 D6:.5 B5:.5 r:.5 G5:.5 r:.5 B5:.5 r:.5'}
    a=[call.get(i) or ans[i] for i in range(8)]
    b=MM('A5:1 C6:.5 A5:.5 E5:2|G5:1 B5:.5 G5:.5 D5:2|F5:1 A5:.5 F5:.5 C5:2|E5:1 G5:1 C6:2|A5:1 C6:.5 A5:.5 E6:2|D6:1 B5:1 C#6:1 A5:1|F5:.5 A5:.5 D6:1 C6:1 A5:1|C6:1 D6:1 B5:1 G5:1')
    s,pr,ml,tg=song(110,4,'A A B A',{'A':(A,a),'B':(B,b)},swing=.03)
    s.bus('horn',-.15,.62,.4,2600); s.bus('drip',.25,1.0,.55,6500); s.bus('mar',.05,.95,.4,5200); s.bus('piz',-.3,1.15,.25,3500); s.bus('bass',0,.85,.05,800); s.bus('dr2',.45,.42,.8,6000); s.bus('shk',.3,.07,.1,9000); s.bus('kick',0,.32,.05,900)
    pent=[midi(x) for x in ('C6','D6','E6','G6','A6','C7')]
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.028,a=.7,r=1.2); r0=bassn(c)
            for b_,k,v in ((0,0,.75),(1.5,7,.45),(2,0,.6),(3,12,.42)):
                if b_<n: s.put('bass',M.pluck_bass(hz(r0+k),v,s.beat*.42),i,x+b_)
        for b_,d,k in bars(m,4):
            if tg[i]=='B': s.put('mar',M.marimba(hz(k),.72*s.r.uniform(.88,1),1.2),i,b_); s.put('horn',horn(hz(k-12),d*s.beat*.9,.20),i,b_)
            elif i%2==0: s.put('horn',horn(hz(k),d*s.beat*.82,.50),i,b_)
            else:
                s.put('drip',drip(hz(k),.72),i,b_); s.put('mar',M.marimba(hz(k),.38,.8),i,b_)
        for b_ in (.5,1.5,2.5,3.5):
            for k in voic(at_ch(ch,b_),60)[:3]: s.put('piz',pizz(hz(k),.17),i,b_)
        for q in range(8):
            if s.r.random()<(.22 if i<8 else .32): s.put('dr2',drip(hz(int(s.r.choice(pent))),s.r.uniform(.12,.30)),i,q*.5+.25*s.r.integers(0,2))
            if i>=8: s.put('shk',M.shaker(.5 if q%2 else .32),i,q*.5)
        if i>=8: [s.put('kick',M.soft_kick(.6),i,b_) for b_ in (0,2.5)]
    return s.finish(2.6,.36,-17.5)

def leafy():   # 5월: 밤 온실의 까치발 → 아침 햇살. 피치카토 + 클라리넷
    A=P('Bm7|Em7|A7|Dmaj7|Gmaj7|Em7|F#7|Bm7'.replace('F#7','F#7')); B=P('Dmaj7|A/C#|Bm7|F#m7|Gmaj7|D/F#|Em7|A7sus:2 A7:2')
    a=MM('B4:.5 r:.5 D5:.5 r:.5 F#5:.5 E5:.5 D5:1|E5:.5 r:.5 G5:.5 r:.5 B5:.5 A5:.5 G5:1|A5:.5 r:.5 G5:.5 r:.5 E5:.5 C#5:.5 E5:1|F#5:.5 r:.5 A5:.5 r:.5 D5:2|B5:.5 r:.5 D6:.5 r:.5 B5:.5 A5:.5 G5:1|G5:.5 r:.5 B5:.5 r:.5 G5:.5 F#5:.5 E5:1|F#5:.5 G5:.5 F#5:.5 E5:.5 C#5:.5 A#4:.5 C#5:1|B4:1 r:1 F#5:.5 r:.5 B4:1')
    b=MM('F#5:2 A5:1 D6:1|C#6:1.5 B5:.5 A5:2|B5:2 D6:1 B5:1|A5:1.5 F#5:.5 C#5:2|B4:1 D5:1 G5:1 B5:1|A5:2 F#5:1 D5:1|E5:1 G5:1 B5:1 G5:1|A5:2 G5:1 E5:1')
    s,pr,ml,tg=song(108,4,'A A B A',{'A':(A,a),'B':(B,b)},swing=.05)
    s.bus('piz',-.05,1.5,.42,5000); s.bus('cl',.15,.50,.45,3600); s.bus('low',-.3,1.1,.25,3000); s.bus('harp',.35,.42,.5,5000); s.bus('bass',0,.85,.06,800); s.bus('wd',.3,.16,.4,5000); s.bus('shk',-.35,.08,.1,9000); s.bus('gl',.4,.32,.8,7000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        day=tg[i]=='B'
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.032 if day else .018,a=.7,r=1.2); r0=bassn(c)
            for b_ in ((0,2) if n==4 else (0,)): s.put('bass',M.pluck_bass(hz(r0+(7 if b_==2 and not day else 0)),.72,s.beat*(.9 if day else .35)),i,x+b_)
        for b_,d,k in bars(m,4):
            if day: s.put('cl',clar(hz(k),d*s.beat*.95,.46),i,b_); s.put('piz',pizz(hz(k),.24,.6),i,b_)
            else: s.put('piz',pizz(hz(k),.80*s.r.uniform(.88,1),.55),i,b_); (8<=i<16 or i>=24) and s.put('cl',clar(hz(k-12),.12,.30),i,b_)
        if day:
            for q in range(8): v=voic(at_ch(ch,q*.5),57); v=v+[k+12 for k in v]; s.put('harp',harp(hz(v[[0,1,2,3,4,3,2,1][q]]),.34 if q%4==0 else .24,1.5),i,q*.5)
        else:
            for b_ in (1,3): [s.put('low',pizz(hz(k),.26,.4),i,b_) for k in voic(at_ch(ch,b_),57)[:3]]
            for b_ in ((.5,2.5) if i%2 else (0,.5,2,2.5)): s.put('wd',wood(.5,700 if b_%1 else 560),i,b_)
            if i%8==7: [s.put('gl',mbox(hz(midi(n)),.5,1.6),i,2.5+q*.25) for q,n in enumerate(('F#6','B6'))]
        if day: [s.put('shk',M.shaker(.45 if q%2 else .30),i,q*.5) for q in range(8)]
    return s.finish(2.0,.30,-17.5)

def rainbow(): # 6월: 구름 위 왈츠. 하프 + 첼레스타
    A=P('Amaj7|B/A|Amaj7|B/A|F#m7|C#m7|Dmaj7|E7sus',3); E=A[:4]+P('F#m7|C#m7|Dmaj7|E7',3); B=P('Dmaj7|E|C#m7|F#m7|Bm7|C#m7|Dmaj7|E7sus:2 E7:1',3)
    a=MM('E5:2 A5:1|B5:2 D#6:1|C#6:1 B5:1 G#5:1|F#5:3|A5:2 C#6:1|B5:1 G#5:1 E5:1|F#5:2 A5:1|B5:3'); e=a[:4]+MM('A5:1 C#6:1 F#6:1|E6:2 B5:1|C#6:1 A5:1 F#5:1|G#5:2 B5:1')
    b=MM('F#6:2 E6:1|B5:2 G#5:1|E6:2 C#6:1|A5:3|D6:2 C#6:1|B5:2 G#5:1|A5:1 F#5:1 A5:1|B5:2 G#5:1')
    s,pr,ml,tg=song(112,3,'A E B A E',{'A':(A,a),'E':(E,e),'B':(B,b)},hum=.007)
    s.bus('lead',.1,.85,.6,7000); s.bus('harp',-.25,.70,.5,5500); s.bus('fl',-.05,.55,.6,4500); s.bus('bass',0,.70,.1,700); s.bus('st',.4,.35,.9,7500); s.bus('tri',.4,.10,.6,10000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.042,a=.7,r=1.6)
        s.put('bass',M.pluck_bass(hz(bassn(ch[0][0])),.62,s.beat*1.8),i,0)
        v=voic(ch[0][0],57); v=v+[k+12 for k in v]
        for q,k in enumerate((0,2,4,5,4,2) if i%2==0 else (0,3,5,6,5,3)): s.put('harp',harp(hz(v[k] if k<len(v) else v[k-3]+12),.36 if q==0 else .25,1.7),i,q*.5)
        for b_,d,k in bars(m,3):
            if tg[i]=='B': s.put('fl',flute(hz(k-12),d*s.beat*.95,.48),i,b_); s.put('lead',mbox(hz(k),.26,1.8),i,b_)
            else: s.put('lead',M.bell(hz(k),.50*s.r.uniform(.88,1),2.0),i,b_); s.put('lead',mbox(hz(k),.20,1.8),i,b_)
        if i%8==7: # 무지개처럼 올라가는 하프
            g=[k for o in (0,12,24) for k in [x+o for x in voic('E7sus' if tg[i]!='E' else 'E7',64)]][:10]; [s.put('harp',harp(hz(k),.22+.012*q,1.5),i,1.5+q*.14) for q,k in enumerate(g)]
        if i%4==1: s.put('st',mbox(hz(midi('D#7')),.30,1.8),i,2)
    return s.finish(3.2,.44,-18)

def beach():   # 7월: 모래밭 칼립소. 스틸팬 + 우쿨렐레
    A=P('F|F|Bb|C7|F|Dm7|Gm7:2 C7:2|F'); B=P('Bb|C|Am7|Dm7|Gm7|C7|F:2 F7:2|Bb:2 C7:2')
    a=MM('C5:.5 F5:.5 A5:1 F5:.5 A5:1 C6:.5|A5:1.5 F5:.5 C5:1 r:1|D5:.5 F5:.5 Bb5:1 F5:.5 Bb5:1 D6:.5|C6:1.5 Bb5:.5 G5:1 E5:1|C5:.5 F5:.5 A5:1 C6:.5 A5:1 F5:.5|D5:.5 F5:.5 A5:1.5 F5:.5 D5:1|Bb5:.5 A5:.5 G5:1 E5:.5 G5:.5 Bb5:1|A5:1 F5:1.5 r:1.5')
    b=MM('D6:1.5 Bb5:1 F5:.5 Bb5:1|C6:1.5 G5:1 E5:.5 G5:1|A5:1.5 C6:1 A5:.5 E5:1|F5:1.5 A5:1 F5:.5 D5:1|G5:.5 Bb5:.5 D6:1 C6:.5 Bb5:.5 G5:1|E5:.5 G5:.5 C6:1 Bb5:.5 G5:.5 E5:1|F5:1 A5:1 C6:1 Eb6:1|D6:1 Bb5:1 G5:.5 Bb5:.5 C6:1')
    s,pr,ml,tg=song(114,4,'A A B A',{'A':(A,a),'B':(B,b)},hum=.006)
    s.bus('pan',.1,.95,.42,6500); s.bus('uke',-.3,.98,.22,4500); s.bus('bass',0,.95,.05,800); s.bus('shk',.35,.12,.1,9500); s.bus('wd',-.4,.15,.35,5000); s.bus('cg',.25,.34,.2,1500); s.bus('fl',-.1,.42,.5,4500)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.030,a=.5,r=1.)
        for b_,k,v in ((0,0,.85),(1.5,7,.6),(3,0,.7)):
            c=at_ch(ch,b_); s.put('bass',M.pluck_bass(hz(bassn(c)+(k if k!=7 or chord(c)[1][2]==7 else 5)),v,s.beat*(1.1 if b_<3 else .7)),i,b_)
        for b_,v in ((0,.55),(1,.7),(1.5,.9),(2.5,.9),(3,.6),(3.5,.8)):
            for q,k in enumerate(voic(at_ch(ch,b_),60)): s.put('uke',uke(hz(k),.20*v,.5),i,b_+q*.016)
        for b_,d,k in bars(m,4):
            s.put('pan',pan_(hz(k),.66*s.r.uniform(.86,1),1.2),i,b_)
            if tg[i]=='B': s.put('fl',flute(hz(k),d*s.beat*.9,.34),i,b_)
            elif i>=24: s.put('pan',pan_(hz(k+ (-3 if False else 12)),.12,.8),i,b_)
        for q in range(16): s.put('shk',M.shaker((.55,.22,.34,.22)[q%4]),i,q*.25)
        for b_ in ((0,1.5,3) if i%2==0 else (1,2)): s.put('wd',wood(.55,980),i,b_)
        for b_,f in ((1,210),(2.5,160),(3.5,210)): s.put('cg',drum(.5,f,.09),i,b_)
    return s.finish(1.6,.24,-17)

def meteor():  # 8월: 별 보는 언덕. 오카리나 + 글로켄 분산화음
    A=P('Eadd9|B/D#|C#m7|Amaj7|Eadd9|G#m7|Amaj7|B7sus:2 B:2'); B=P('Amaj7|B|G#m7|C#m7|F#m7|G#m7|Amaj7|B7sus:2 B7:2'); E=A[:7]+P('B')
    a=MM('B4:1 E5:1 G#5:2|F#5:1.5 E5:.5 D#5:2|E5:1 G#5:1 B5:2|A5:1 G#5:1 E5:2|B4:1 E5:1 G#5:1 B5:1|D#6:2 B5:1 G#5:1|C#6:1.5 B5:.5 A5:1 E5:1|F#5:3 r:1')
    b=MM('C#6:2 E6:2|D#6:1.5 C#6:.5 B5:2|B5:2 D#6:1 B5:1|G#5:3 r:1|A5:1 C#6:1 E6:1 C#6:1|B5:2 G#5:2|C#6:1 B5:1 A5:1 G#5:1|F#5:2 A5:1 F#5:1'); e=a[:6]+MM('A5:1 C#6:1 E6:2|D#6:1 B5:1 F#5:2')
    s,pr,ml,tg=song(84,4,'A B E',{'A':(A,a),'B':(B,b),'E':(E,e)},hum=.010)
    s.bus('oc',-.08,.72,.6,4200); s.bus('gl',.3,.48,.7,7500); s.bus('harp',-.35,.55,.5,4500); s.bus('bass',0,.70,.1,600); s.bus('star',.5,.32,.95,9000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.056,a=1.3,r=2.4); s.put('bass',M.pluck_bass(hz(bassn(c)),.58,n*s.beat*.85),i,x)
        for q in range(8):
            v=voic(at_ch(ch,q*.5),64); s.put('gl',mbox(hz(v[[0,2,1,3,2,1,3,2][q]%len(v)]),.30 if q%4==0 else .20,1.8),i,q*.5)
            if q%2==0: w=voic(at_ch(ch,q*.5),52); s.put('harp',harp(hz(w[[0,2,3,1][q//2]%len(w)]),.34,2.2),i,q*.5)
        for b_,d,k in bars(m,4):
            s.put('oc',ocarina(hz(k),d*s.beat*.96,.50),i,b_)
            if tg[i]=='E': s.put('gl',mbox(hz(k+12),.16,2.0),i,b_)
        if i%4==3: # 별똥별
            g=[midi(n) for n in ('B7','G#7','F#7','E7','C#7','B6','G#6','F#6')]; [s.put('star',mbox(hz(k),.34-.032*q,1.2),i,2.6+q*.10) for q,k in enumerate(g)]
    return s.finish(3.8,.52,-18.5,echo=(('gl','star'),.75,.22))

def moon():    # 9월: 달밤 찻집. 가야금 같은 뜯는 소리 + 대금 같은 플루트, 멀리 떡방아
    A=P('Gadd9|D5|Em7|Cmaj7|Gadd9|Bm7|Am7|D7sus'); B=P('Em7|Bm7|Cmaj7|Gadd9|Am7|Em7|Cmaj7|D7sus')
    a=MM('D5:1.5 E5:.5 G5:2|A5:1 G5:.5 E5:.5 D5:2|E5:1 G5:1 A5:1 B5:1|B5:1 A5:.5 G5:.5 E5:2|D5:1.5 E5:.5 G5:1 B5:1|D6:2 B5:1 A5:1|G5:1 E5:1 A5:1 G5:1|A5:2 D5:2')
    b=MM('B5:2 D6:1 B5:1|A5:1 B5:1 D5:2|E5:1 G5:1 B5:2|D6:1.5 B5:.5 G5:2|A5:1.5 G5:.5 E5:2|G5:1 A5:1 B5:2|E6:1.5 D6:.5 B5:1 G5:1|A5:3 r:1'); z=a[:6]+MM('G5:1 E5:1 D5:1 E5:1|G5:2 r:2')
    s,pr,ml,tg=song(80,4,'A B Z',{'A':(A,a),'B':(B,b),'Z':(A,z)},hum=.012)
    s.bus('ko',-.12,1.15,.5,4200); s.bus('fl',.15,.50,.65,4200); s.bus('lo',-.35,.95,.4,2800); s.bus('bass',0,.55,.1,500); s.bus('pd',.3,.30,.8,900); s.bus('bl',.45,.34,.95,6000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.034,a=1.4,r=2.4); s.put('bass',M.pluck_bass(hz(bassn(c)),.5,n*s.beat*.7),i,x)
        for b_,d,k in bars(m,4):
            if tg[i]=='B': s.put('fl',flute(hz(k),d*s.beat*.97,.46),i,b_); s.put('ko',koto(hz(k-12),.28,1.6),i,b_)
            else:
                s.put('ko',koto(hz(k-2),.10,.10),i,max(0,b_-.07),hum=False) if d>=2 and b_>0 else None   # 꾸밈음
                s.put('ko',koto(hz(k),.66*s.r.uniform(.86,1),2.4),i,b_)
                if tg[i]=='Z': s.put('fl',flute(hz(k),d*s.beat*.95,.22),i,b_)
        v=voic(ch[0][0],50)
        for b_,q,g in ((0,0,.42),(1,2,.26),(2.5,1,.26),(3,2,.22)): s.put('lo',koto(hz(v[q%len(v)]),g,2.2),i,b_)
        if i%2==1: s.put('pd',drum(.55,88,.12),i,2); s.put('pd',drum(.32,88,.10),i,3)
        if i%8==0: s.put('bl',M.bell(hz(midi('G5')),.42,4.0),i,0)
        if i%8==4: s.put('bl',M.bell(hz(midi('D6')),.26,3.2),i,0)
    return s.finish(3.6,.46,-18.5)

def harvest(): # 10월: 수확 잔치 6/8 춤곡. 아코디언 + 기타 + 발구르기
    A=P('G|G|C|D|G|Em|Am:3 D:3|G',6); B=P('Em|Em|C|G|Am|Em|C|D',6)
    a=MM('D5:1 G5:1 B5:1 D6:2 B5:1|A5:1 B5:1 A5:1 G5:2 D5:1|E5:1 G5:1 C6:1 E6:2 C6:1|D6:1 C6:1 B5:1 A5:3|D5:1 G5:1 B5:1 D6:2 B5:1|E6:1 D6:1 B5:1 G5:2 E5:1|C6:1 B5:1 A5:1 F#5:1 G5:1 A5:1|G5:4 r:2')
    b=MM('B5:2 G5:1 B5:2 G5:1|E6:1 D6:1 B5:1 G5:3|C6:2 G5:1 C6:2 E6:1|D6:1 B5:1 G5:1 D5:3|A5:2 E5:1 A5:2 C6:1|B5:1 A5:1 G5:1 E5:3|E5:1 G5:1 C6:1 B5:1 A5:1 G5:1|F#5:1 A5:1 D6:1 A5:3')
    s,pr,ml,tg=song(306,6,'A A B B A A',{'A':(A,a),'B':(B,b)},hum=.006)
    s.bus('acc',.12,.60,.32,3400); s.bus('fid',-.15,.95,.32,5200); s.bus('gt',-.3,.80,.22,4200); s.bus('bass',0,.90,.05,800); s.bus('tb',.35,.10,.15,9500); s.bus('st',0,.42,.2,1200); s.bus('wh',.05,.42,.45,4600)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for b_ in (0,3):
            c=at_ch(ch,b_); r0=bassn(c); s.put('bass',M.pluck_bass(hz(r0+(7 if b_==3 and len(ch)==1 else 0)),.85,s.beat*1.6),i,b_); s.put('st',drum(.6 if b_==0 else .42,74,.10),i,b_)
            for x,v in ((b_+1,.6),(b_+2,.85)):
                for q,k in enumerate(voic(c,55)): s.put('gt',guitar(hz(k),.24*v,.45),i,x+q*.03)
        for b_,d,k in bars(m,6):
            v=s.r.uniform(.86,1)*(1 if b_ in (0,3) else .86)
            if i<8: s.put('fid',M.marimba(hz(k),.70*v,.8),i,b_); s.put('fid',pluck(hz(k),.30*v,.8,.18,.5,.25,1.1),i,b_)
            elif i<16 or i>=40: s.put('acc',reed(hz(k),d*s.beat*.88,.46*v),i,b_); s.put('fid',M.marimba(hz(k),.34*v,.7),i,b_)
            elif i<32: s.put('wh',flute(hz(k),d*s.beat*.88,.50*v),i,b_); i>=24 and s.put('acc',reed(hz(k-12),d*s.beat*.9,.26*v),i,b_)
            else: s.put('acc',reed(hz(k),d*s.beat*.88,.44*v),i,b_)
        for q in range(6): s.put('tb',tamb((.62,.26,.36)[q%3]*(1 if i>=8 else .6)),i,q)
        if i>=16 or i%2: [s.put('tb',tamb(.75),i,b_) for b_ in (3,)]
    return s.finish(1.5,.22,-17)

def camp():    # 11월: 난로 앞. 손가락으로 뜯는 기타 + 하모니카
    A=P('C|G/B|Am7|Fmaj7|C|Em7|Dm7|G7sus:2 G:2'); B=P('F|C/E|Dm7|Am|F|C|D7|G7sus:2 G7:2'); Z=A[:6]+P('Dm7:2 G7:2|C')
    a=MM('E5:1.5 D5:.5 C5:1 G4:1|B4:1 D5:1 G5:2|E5:1.5 D5:.5 C5:1 A4:1|A4:1 C5:1 E5:2|G5:1.5 E5:.5 C5:1 E5:1|D5:1 E5:1 B4:2|F5:1 E5:.5 D5:.5 A4:1 C5:1|D5:3 r:1')
    b=MM('A5:1.5 G5:.5 F5:1 C5:1|E5:1 G5:1 C5:2|F5:1 A5:1 D5:1 F5:1|E5:3 r:1|A5:1 G5:.5 A5:.5 C6:2|G5:1.5 E5:.5 C5:2|F#5:1 A5:1 D5:1 F#5:1|G5:2 F5:1 D5:1'); z=a[:6]+MM('F5:1 D5:1 B4:1 D5:1|C5:3 r:1')
    s,pr,ml,tg=song(90,4,'A B Z',{'A':(A,a),'B':(B,b),'Z':(Z,z)},swing=.06,hum=.008)
    s.bus('gt',-.18,.95,.28,4600); s.bus('ha',.15,.52,.42,2800); s.bus('ld',.12,.85,.36,4200); s.bus('bass',0,.62,.05,700); s.bus('br',.3,.10,.2,5000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.022,a=1.,r=1.8); s.put('bass',M.pluck_bass(hz(bassn(c)),.6,n*s.beat*.8),i,x)
        for q in range(8):
            c=at_ch(ch,q*.5); v=voic(c,52); k=[bassn(c,43),v[1],v[2],v[-1],bassn(c,43)+(7 if chord(c)[1][2]==7 else 5),v[1],v[-1],v[2]][q]
            s.put('gt',guitar(hz(k),(.52 if q%4==0 else .32)*s.r.uniform(.86,1),1.7),i,q*.5)
        for b_,d,k in bars(m,4):
            if tg[i]=='A': s.put('ld',guitar(hz(k),.70*s.r.uniform(.88,1),2.0),i,b_)
            else: s.put('ha',reed(hz(k),d*s.beat*.94,.50,4),i,b_); tg[i]=='Z' and s.put('ld',guitar(hz(k-12),.26,1.6),i,b_)
        if i>=8: [s.put('br',M.brush(.55),i,b_) for b_ in (1,3)]
    return s.finish(1.9,.28,-18)

def snowfest():# 12월: 눈 축제와 시상식. 썰매 방울 + 글로켄 + 부드러운 금관
    A=P('D|A/C#|Bm7|G|D|Bm7|Em7|A7'); E=A[:6]+P('Em7:2 A7:2|D'); B=P('G|A|F#m7|Bm7|G|D|E7|A7sus:2 A7:2')
    a=MM('F#5:1 A5:.5 F#5:.5 D5:1 A5:1|E5:.5 F#5:.5 E5:1 C#5:2|D5:1 F#5:.5 D5:.5 B4:1 F#5:1|G5:.5 A5:.5 B5:1 G5:2|A5:1 D6:.5 A5:.5 F#5:1 A5:1|B5:.5 A5:.5 F#5:1 D5:2|E5:1 G5:.5 B5:.5 A5:1 G5:1|E5:.5 G5:.5 C#6:1 A5:2')
    e=a[:6]+MM('G5:.5 B5:.5 E6:1 C#6:.5 A5:.5 G5:1|F#5:1 D5:1 D6:2')
    b=MM('D6:1.5 B5:.5 G5:1 B5:1|C#6:1.5 A5:.5 E5:1 A5:1|A5:1 C#6:1 F#5:2|D6:1 B5:.5 D6:.5 F#6:2|G5:.5 B5:.5 D6:1 B5:1 G5:1|A5:1 F#5:1 D5:2|G#5:1 B5:1 E6:1 D6:1|D6:1 A5:1 C#6:1 E6:1')
    s,pr,ml,tg=song(118,4,'A E B E',{'A':(A,a),'E':(E,e),'B':(B,b)},swing=.04)
    s.bus('gl',.15,.80,.5,8000); s.bus('mar',-.15,.62,.35,5000); s.bus('br',-.05,.60,.42,2400); s.bus('piz',-.35,1.1,.25,3600); s.bus('bass',0,.88,.05,800); s.bus('sl',.35,.13,.25,11000); s.bus('kick',0,.36,.05,900)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.028,a=.5,r=1.); r0=bassn(c)
            for b_ in range(0,int(n),1): s.put('bass',M.pluck_bass(hz(r0+(7 if b_%2 and chord(c)[1][2]==7 else 0)),.75 if b_%2==0 else .5,s.beat*.5),i,x+b_)
            if tg[i]=='B' or (i>=24): [s.put('br',brass(hz(k),n*s.beat*.9,.15),i,x) for k in voic(c,52)[:3]]
        for b_ in (.5,1.5,2.5,3.5): [s.put('piz',pizz(hz(k),.20),i,b_) for k in voic(at_ch(ch,b_),60)[:3]]
        for b_,d,k in bars(m,4):
            v=s.r.uniform(.88,1); s.put('gl',mbox(hz(k),(.56 if tg[i]!='B' else .30)*v,1.7),i,b_); s.put('mar',M.marimba(hz(k),.46*v,.9),i,b_)
            if tg[i]=='B': s.put('br',brass(hz(k-12),d*s.beat*.92,.42),i,b_)
            elif i>=24: s.put('gl',mbox(hz(k+12),.14*v,1.4),i,b_)
        for q in range(8): s.put('sl',sleigh((.62 if q%2==0 else .34)),i,q*.5)
        if i>=8: [s.put('kick',M.soft_kick(.6),i,b_) for b_ in (0,2)]
    return s.finish(2.2,.32,-17)
ALL=['onsen','cocoa','bloom','rain','leafy','rainbow','beach','meteor','moon','harvest','camp','snowfest']
