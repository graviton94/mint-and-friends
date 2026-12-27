"""기본 정원 곡 셋(물가 · 신비한 밤 · 동화 마을)과 물가 · 동화 마을의 밤 편곡.
첫 가락(5 1 3 5 3 5 / 6 5 3 1)은 처음 정원 곡에서 가져온다. 만들기는 make.py."""
from songs import *
# 물가의 화음과 가락
def water_():
    A=P('Bbadd9|Gm7|Ebmaj7|F7sus:3 F7:3|Bb6|Dm7|Ebmaj7|Cm7:3 F7:3',6); E=A[:6]+P('Cm7:3 F7:3|Bbadd9',6); B=P('Ebmaj7|F|Dm7|Gm7|Cm7|Dm7|Ebmaj7|F7sus:3 F7:3',6)
    a=MM('F4:1 Bb4:1 D5:1 F5:2 D5:1|G5:2 F5:1 D5:3|Eb5:1 D5:1 C5:1 Bb4:2 G4:1|C5:4 r:2|F4:1 Bb4:1 D5:1 F5:2 G5:1|A5:2 F5:1 D5:3|Bb4:1 C5:1 D5:1 G5:2 F5:1|Eb5:2 C5:1 A4:3')
    e=a[:6]+MM('Eb5:1 D5:1 C5:1 A4:2 C5:1|Bb4:4 r:2')
    b=MM('G5:3 Bb5:2 G5:1|A5:2 F5:1 C5:3|F5:3 A5:2 F5:1|D5:4 r:2|Eb5:1 G5:1 Bb5:1 G5:2 Eb5:1|F5:2 D5:1 A4:3|G4:1 Bb4:1 D5:1 G5:2 F5:1|Eb5:3 C5:3')
    return {'A':(A,a),'E':(E,e),'B':(B,b)}
def water():   # 물가: 흔들리는 물결 6/8. 마림바 + 하프, 가운데는 오카리나
    s,pr,ml,tg=song(194,6,'A E B E',water_(),hum=.008)
    s.bus('mar',.08,1.0,.45,5200); s.bus('kal',-.12,.55,.5,5000); s.bus('harp',-.32,.62,.45,4800); s.bus('oc',.05,.56,.55,4200); s.bus('bass',0,.80,.08,700); s.bus('drip',.42,.34,.9,6500); s.bus('shk',.35,.06,.15,9000)
    pent=[midi(x) for x in ('Bb5','C6','D6','F6','G6','Bb6')]
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.036,a=.9,r=1.8); s.put('bass',M.pluck_bass(hz(bassn(c)),.66,s.beat*2.6),i,x)
        if len(ch)==1: s.put('bass',M.pluck_bass(hz(bassn(ch[0][0])+7),.42,s.beat*2.2),i,3)
        for q in range(6):
            v=voic(at_ch(ch,q),58); v=v+[k+12 for k in v]; s.put('harp',harp(hz(v[(0,2,3,4,3,2)[q]%len(v)]),.34 if q%3==0 else .23,1.7),i,q)
        for b_,d,k in bars(m,6):
            v=s.r.uniform(.86,1)*(1 if b_ in (0,3) else .88)
            if tg[i]=='B': s.put('oc',ocarina(hz(k),d*s.beat*.95,.50),i,b_); s.put('kal',M.kalimba(hz(k),.30*v,1.4),i,b_)
            else:
                s.put('mar',M.marimba(hz(k),.72*v,1.2),i,b_); s.put('kal',M.kalimba(hz(k+12),.17*v,1.2),i,b_)
                if i>=24: s.put('oc',ocarina(hz(k),d*s.beat*.95,.22),i,b_)
        for q in range(6):
            if s.r.random()<.14: s.put('drip',drip(hz(int(s.r.choice(pent))),s.r.uniform(.16,.34)),i,q+.5*s.r.integers(0,2))
            if i>=8: s.put('shk',M.shaker((.5,.24,.32)[q%3]),i,q)
    return s.finish(2.7,.38,-17)
def starlight(): # 신비한 밤: 별빛 · 버섯 숲 · 구름. 비브라폰 + 하프, 가운데는 클라리넷
    A=P('Em7|Cmaj7|G|D/F#|Em7|Cmaj7|Am7|B7sus:2 B7:2'); E=A[:6]+P('Am7:2 D7:2|G'); B=P('Cmaj7|D|Bm7|Em7|Cmaj7|G/B|Am7|B7sus:2 B7:2')
    a=MM('B4:.5 E5:.5 G5:.5 B5:1.5 G5:1|C6:.5 B5:.5 G5:1 E5:2|D5:.5 G5:.5 B5:.5 D6:1.5 B5:1|A5:1.5 F#5:.5 D5:2|B4:.5 E5:.5 G5:.5 B5:1.5 D6:1|E6:1 B5:.5 G5:.5 E5:2|C5:.5 E5:.5 A5:1 G5:.5 E5:.5 C5:1|E5:1 F#5:1 D#5:2')
    e=a[:6]+MM('C5:.5 E5:.5 A5:1 F#5:.5 A5:.5 C6:1|B5:1.5 G5:.5 D5:2')
    b=MM('E6:1.5 D6:.5 B5:1 G5:1|F#5:1 A5:1 D6:2|D6:1.5 B5:.5 F#5:1 A5:1|G5:1 B5:1 E5:2|G5:.5 B5:.5 E6:1 D6:.5 B5:.5 G5:1|D6:1.5 B5:.5 G5:2|C6:1 A5:1 E5:1 G5:1|F#5:2 A5:1 D#5:1')
    s,pr,ml,tg=song(104,4,'A E B E',{'A':(A,a),'E':(E,e),'B':(B,b)},swing=.05,hum=.008)
    s.bus('vib',.1,.95,.5,6000); s.bus('mb',.32,.38,.75,7500); s.bus('cl',-.1,.52,.5,3400); s.bus('harp',-.35,.55,.5,4600); s.bus('piz',.25,1.0,.3,3000); s.bus('bass',0,.82,.08,700); s.bus('star',.5,.26,.95,9000); s.bus('shk',-.35,.06,.12,9000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.046,a=1.0,r=2.0); s.put('bass',M.pluck_bass(hz(bassn(c)),.68,s.beat*1.5),i,x)
        if len(ch)==1: s.put('bass',M.pluck_bass(hz(bassn(ch[0][0])+7),.40,s.beat*.7),i,2.5)
        for q in range(8):
            v=voic(at_ch(ch,q*.5),55); v=v+[k+12 for k in v]
            if tg[i]=='B' or q%2==0: s.put('harp',harp(hz(v[(0,2,1,3,2,4,3,1)[q]%len(v)]),.32 if q%4==0 else .22,1.8),i,q*.5)
            if i>=8: s.put('shk',M.shaker(.45 if q%2 else .28),i,q*.5)
        if tg[i]!='B':
            for b_ in (1.5,3.5): [s.put('piz',pizz(hz(k),.15,.4),i,b_) for k in voic(at_ch(ch,b_),59)[:3]]
        for b_,d,k in bars(m,4):
            v=s.r.uniform(.87,1)
            if tg[i]=='B': s.put('cl',clar(hz(k-12),d*s.beat*.95,.48),i,b_); s.put('vib',vibes(hz(k),.22*v,2.0),i,b_)
            else:
                s.put('vib',vibes(hz(k),.58*v,max(1.4,d*s.beat+1.0)),i,b_); s.put('mb',mbox(hz(k+12),.20*v,1.6),i,b_)
                if i>=24: s.put('cl',clar(hz(k-12),d*s.beat*.92,.18),i,b_)
        if i%8 in (3,7):
            ns=('A6','F#6','E6','D6') if i%8==3 else ('B6','A6','F#6','D#6') if tg[i]!='E' else ('D7','B6','G6','D6')
            [s.put('star',mbox(hz(midi(n)),.42-.05*q,1.6),i,2.5+q*.25) for q,n in enumerate(ns)]
    return s.finish(3.2,.44,-17.3,echo=(('mb','star'),.75,.20))
# 동화 마을의 화음과 가락
def village_():
    A=P('Eb|Cm7|Abmaj7|Bb7sus:2 Bb7:2|Eb/G|Cm7|Fm7|Bb7'); E=A[:6]+P('Fm7:2 Bb7:2|Eb'); B=P('Abmaj7|Bb|Gm7|Cm7|Fm7|Gm7|Abmaj7|Bb7sus:2 Bb7:2')
    a=MM('Bb4:.5 Eb5:.5 G5:.5 Bb5:1 G5:.5 Bb5:1|C6:.5 Bb5:.5 G5:1 Eb5:1.5 r:.5|Ab5:.5 G5:.5 F5:.5 Eb5:.5 C5:1 Eb5:1|F5:1.5 Eb5:.5 D5:1 r:1|Bb4:.5 Eb5:.5 G5:.5 Bb5:1 C6:.5 Bb5:1|Eb6:1 C6:.5 Bb5:.5 G5:1.5 r:.5|Ab5:.5 C6:.5 Ab5:.5 F5:.5 C5:1 F5:1|D5:.5 F5:.5 Ab5:.5 F5:.5 D5:1 F5:1')
    e=a[:6]+MM('Ab5:.5 C6:.5 Ab5:1 F5:.5 D5:.5 F5:1|G5:.5 Bb5:.5 Eb5:2 r:1')
    b=MM('C6:1.5 Bb5:.5 G5:1 Eb5:1|F5:1 Bb5:1 D6:2|D6:1.5 Bb5:.5 F5:1 G5:1|Eb5:1 G5:1 C6:2|Ab5:.5 C6:.5 Eb6:1 C6:1 Ab5:1|Bb5:1 G5:.5 Bb5:.5 D6:2|C6:.5 Bb5:.5 Ab5:1 G5:1 Eb5:1|F5:1 Ab5:1 D5:.5 F5:.5 Ab5:1')
    return {'A':(A,a),'E':(E,e),'B':(B,b)}
def village(): # 동화 마을: 눈꽃 · 과자 · 찻집. 장난감 상자 행진
    s,pr,ml,tg=song(122,4,'A E B E',village_(),swing=.06,hum=.006)
    s.bus('box',.15,.72,.5,7500); s.bus('mar',-.12,.85,.35,5200); s.bus('cl',.05,.56,.42,3600); s.bus('piz',-.3,1.15,.25,3600); s.bus('koto',.3,.55,.4,4200); s.bus('bass',0,.86,.05,800); s.bus('wd',.35,.13,.35,5000); s.bus('sl',-.35,.07,.2,11000); s.bus('kick',0,.32,.05,900)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch):
            s.pad('pad',i,x,n,c,g=.026,a=.5,r=1.0); r0=bassn(c)
            for b_,k,v in ((0,0,.78),(2,7,.55)):
                if b_<n: s.put('bass',M.pluck_bass(hz(r0+(k if k<12 else 0)),v,s.beat*.55),i,x+b_)
        for b_ in (1,3): [s.put('piz',pizz(hz(k),.24,.45),i,b_) for k in voic(at_ch(ch,b_),59)[:3]]
        if tg[i]=='B':
            for q in range(8): v=voic(at_ch(ch,q*.5),58); v=v+[k+12 for k in v]; s.put('koto',koto(hz(v[(0,1,2,3,4,3,2,1)[q]%len(v)]),.30 if q%4==0 else .20,1.2),i,q*.5)
        for b_,d,k in bars(m,4):
            v=s.r.uniform(.87,1)*(1 if b_ in (0,2) else .9)
            if tg[i]=='B': s.put('cl',clar(hz(k-12),d*s.beat*.93,.50),i,b_); s.put('box',mbox(hz(k),.34*v,1.6),i,b_)
            else:
                s.put('box',mbox(hz(k),.50*v,1.5),i,b_); s.put('mar',M.marimba(hz(k),.60*v,.9),i,b_)
                if i>=24: s.put('box',mbox(hz(k+12),.12*v,1.3),i,b_); s.put('cl',clar(hz(k-12),d*s.beat*.85,.18),i,b_)
        for b_ in ((.5,2.5) if i%2==0 else (.5,1.5,2.5)): s.put('wd',wood(.5,760 if b_%2<1 else 940),i,b_)
        if i>=8:
            for q in range(8): s.put('sl',sleigh(.5 if q%2==0 else .26),i,q*.5)
            [s.put('kick',M.soft_kick(.6),i,b_) for b_ in (0,2)]
    return s.finish(2.0,.30,-17)
def water_night():   # 물가의 밤: 잔물결만 남은 자장가. 칼림바 + 하프, 가운데는 멀리서 오카리나
    s,pr,ml,tg=song(150,6,'A B E',water_(),hum=.010)
    s.bus('kal',-.1,.85,.6,4200); s.bus('mb',.28,.42,.85,5600); s.bus('harp',-.32,.50,.55,3600); s.bus('oc',.08,.50,.8,3400); s.bus('bass',0,.70,.1,520); s.bus('drip',.45,.30,1.,5600)
    pent=[midi(x) for x in ('Bb5','C6','D6','F6','G6')]
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.050,a=1.3,r=2.4); s.put('bass',M.pluck_bass(hz(bassn(c)),.55,s.beat*4),i,x)
        for q in (0,2,3,5):
            v=voic(at_ch(ch,q),58); v=v+[k+12 for k in v]; s.put('harp',harp(hz(v[(0,0,2,3,0,1)[q]%len(v)]),.30 if q%3==0 else .18,2.2),i,q)
        for b_,d,k in bars(m,6):
            v=s.r.uniform(.86,1)*(1 if b_ in (0,3) else .86)
            if tg[i]=='B': s.put('oc',ocarina(hz(k),d*s.beat*.96,.42),i,b_); s.put('kal',M.kalimba(hz(k),.22*v,2.),i,b_)
            else: s.put('kal',M.kalimba(hz(k),.56*v,2.2),i,b_); s.put('mb',mbox(hz(k+12),.13*v,2.2),i,b_)
        if s.r.random()<.5: s.put('drip',drip(hz(int(s.r.choice(pent))),s.r.uniform(.14,.26)),i,int(s.r.integers(1,6)))
    return s.finish(3.6,.46,-19)
def village_night(): # 동화 마을의 밤: 잠든 장난감 상자. 느린 오르골 + 비브라폰
    s,pr,ml,tg=song(84,4,'A B E',village_(),swing=.05,hum=.010)
    s.bus('mb',.14,.80,.7,5600); s.bus('vib',-.14,.62,.6,4200); s.bus('harp',-.34,.50,.55,3600); s.bus('cl',.05,.44,.7,2800); s.bus('bass',0,.72,.1,520); s.bus('star',.48,.20,1.,7000)
    for i,(ch,m) in enumerate(zip(pr,ml)):
        for x,c,n in each(ch): s.pad('pad',i,x,n,c,g=.046,a=1.2,r=2.2); s.put('bass',M.pluck_bass(hz(bassn(c)),.55,s.beat*1.8),i,x)
        for q in range(0,8,2):
            v=voic(at_ch(ch,q*.5),56); v=v+[k+12 for k in v]; s.put('harp',harp(hz(v[(0,0,2,0,1,0,3,0)[q]%len(v)]),.28 if q==0 else .18,2.2),i,q*.5)
        for b_,d,k in bars(m,4):
            v=s.r.uniform(.86,1)*(1 if b_ in (0,2) else .88)
            if tg[i]=='B': s.put('cl',clar(hz(k-12),d*s.beat*.95,.38),i,b_); s.put('vib',vibes(hz(k),.26*v,2.4),i,b_)
            else: s.put('mb',mbox(hz(k),.46*v,2.4),i,b_); s.put('vib',vibes(hz(k-12),.24*v,2.2),i,b_)
        if i%8==7: [s.put('star',mbox(hz(midi(n)),.34-.05*q,2.),i,2+q*.5) for q,n in enumerate(('Bb6','F6','D6'))]
    return s.finish(3.6,.46,-19)
ALL_BASIC={'water':1,'starlight':1,'village':1,'water_night':1,'village_night':1}
