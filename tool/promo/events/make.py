"""달마다 영상 한 편: 제목 카드 → 네 장면 (사이에 '장식 3개' 카드) + 소리"""
import sys,json,os,subprocess,glob
import numpy as np
from PIL import Image,ImageDraw,ImageFont
H=os.path.dirname(os.path.abspath(__file__))+'/'; sys.path.insert(0,H+'..')
import stage_sound as SS
D=os.environ.get('MINT_TMP','/tmp/mint')+'/events/'; SR=48000; FPS=30; W,HH=864,1536
A=H+'../../../assets/'
times=json.load(open(H+'time.json')); ev=sys.argv[1]
FT=lambda n:ImageFont.truetype(A+'fonts/Jua.ttf',n)
M={'onsen':('1월','눈꽃 온천 다과회','아무것도 안 적힌 편지가 왔어요','#F1F0FB','#6D6BB0'),'cocoa':('2월','달콤 코코아 공방','마시면 속마음이 튀어나와요','#FBEDE6','#A8573F'),'bloom':('3월','첫 꽃봉오리 소풍','마지막 보물 쪽지가 안 보여요','#FFF6DC','#C0556F'),'beach':('7월','반짝이는 여름 바닷가','해적 이야기의 주인공은 누구일까요','#EAF7FB','#2F92B8'),'meteor':('8월','여름밤 유성우 관측','책에 없는 별이 매일 밤 켜져요','#EFEFFB','#5A5FB4'),'moon':('9월','보름달 대나무 찻집','밤마다 누가 송편을 두고 가요','#FBF5E2','#8A7A35'),'harvest':('10월','황금 사과 수확 축제','황금 사과가 감쪽같이 사라졌어요','#FEF3E2','#C1702A'),'camp':('11월','포근한 버섯 숲 캠핑','세어 보면 꼭 하나가 남아요','#FAF0E2','#B4592F'),'snowfest':('12월','별빛 눈꽃 겨울 축제','이름 없는 상은 누구 거예요?','#EEF5FC','#C24A55')}[ev]
WHEN={'0':'이벤트 시작','1a':'장식 3개','1':'장식 5개','2':'장식 8개'}
def card(lines,size=(W,HH)):
    im=Image.new('RGB',size,M[3]); d=ImageDraw.Draw(im)
    tot=sum(f+g for _,f,_,g in lines); y=(HH-tot)/2-40
    for t,f,c,g in lines:
        w=d.textlength(t,font=FT(f)); d.text(((W-w)/2,y),t,font=FT(f),fill=c); y+=f+g
    return np.asarray(im)
INK='#4A3426'
segs=[('card',card([(M[0],92,M[4],26),(M[1],74,INK,34),(M[2],44,'#8A7360',0)]),2.4)]
for a in ('0','1a','1','2'):
    k=ev+a
    if a!='0': segs.append(('card',card([(WHEN[a],46,M[4],22),(times[k]['title'],64,INK,0)]),1.5))
    segs.append(('shot',k,times[k]['dur']))
XF=.35 # 겹쳐 넘어가는 시간
starts=[];t=0
for s in segs: starts.append(t); t+=s[2]-XF
total=t+XF; print(ev,round(total,1),'s')
NF=int(total*FPS)
def frame(seg,q):
    if seg[0]=='card': return seg[1]
    i=min(int(q*FPS),int(round(seg[2]*FPS))-1); return np.asarray(Image.open(f'{D}ko/{seg[1]}/f{i:04d}.jpg').convert('RGB'))
def ff():
    p=subprocess.Popen(['ffmpeg','-y','-v','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{HH}','-r',str(FPS),'-i','-','-c:v','libx264','-preset','medium','-crf','21','-pix_fmt','yuv420p',f'{D}{ev}_v.mp4'],stdin=subprocess.PIPE)
    for f in range(NF):
        t=f/FPS; on=[i for i,s in enumerate(segs) if starts[i]<=t<starts[i]+s[2]]
        a=frame(segs[on[0]],t-starts[on[0]])
        if len(on)>1:
            q=(t-starts[on[1]])/XF; b=frame(segs[on[1]],t-starts[on[1]]); a=(a*(1-q)+b*q).astype(np.uint8)
        p.stdin.write(a.tobytes())
    p.stdin.close(); p.wait()
# ---- 소리
T=SS.Track(total,'ko',7,bgm='bgm_night' if ev in ('meteor','moon','camp') else 'bgm_story')
def put(at,x,v=1.):
    i=int(at*SR); x=x if x.ndim==2 else np.repeat(x[:,None],2,1); n=max(0,min(len(x),T.N-i)); T.mix[i:i+n]+=(x[:n]*v).astype(np.float32)
def env(n,a,d): x=np.arange(n)/SR; return np.clip(x/a,0,1)*np.exp(-x/d)
def bar(f,d=.45): n=int(1.4*SR); x=np.arange(n)/SR; return (np.sin(2*np.pi*f*x)+.35*np.sin(2*np.pi*f*3.93*x)*np.exp(-x/.07)+.12*np.sin(2*np.pi*f*9.2*x)*np.exp(-x/.03))*env(n,.002,d)*.34
def tong(): n=int(.5*SR); x=np.arange(n)/SR; f=196*(1+.9*np.exp(-x/.018)); return np.sin(2*np.pi*np.cumsum(f)/SR)*env(n,.001,.10)*.6
def horn(f,dur,good=True):
    n=int(dur*SR); x=np.arange(n)/SR
    ff=f*(1+.012*np.sin(2*np.pi*6*x)*(x>.12)) if good else f*(1+.34*(x>.09)*(1-.35*np.clip((x-.09)/.2,0,1)))*(1+.05*np.sin(2*np.pi*31*x))
    ph=2*np.pi*np.cumsum(ff)/SR; h=[1,.62,.42,.25,.14,.08] if good else [1,.25,.5,.18,.3,.1]
    y=sum(a*np.sin(ph*(i+1)) for i,a in enumerate(h)); return y*np.clip(x/.018,0,1)*np.clip((dur-x)/.05,0,1)*.12
def bell():
    n=int(1.1*SR); x=np.arange(n)/SR; y=np.zeros(n)
    for o in (0,.13):
        z=np.clip(x-o,0,9); y+=(x>=o)*(np.sin(2*np.pi*2217*z)+.7*np.sin(2*np.pi*3322*z)+.3*np.sin(2*np.pi*5587*z))*np.exp(-z/.22)*.10
    return y
def fan(at):
    for o,f,d in ((0,392,.14),(.17,523,.34),(.62,392,.12),(.76,392,.12),(.90,523,.14),(1.06,659,.55)): put(at+o,horn(f,d))
def noise(n,lo,hi):
    x=T.rng.standard_normal(n); f=np.fft.rfft(x); hz=np.fft.rfftfreq(n,1/SR); f*=np.exp(-(lo/np.maximum(hz,1))**4)/(1+(hz/hi)**4); x=np.fft.irfft(f,n); return x/np.abs(x).max()
def ends(n,a=.8,b=.8): t=np.arange(n)/SR; return np.clip(t/a,0,1)*np.clip((n/SR-t)/b,0,1)
def wave(d,v): n=int(d*SR); t=np.arange(n)/SR; return noise(n,150,1500)*(.35+.65*np.sin(np.pi*t/4.6)**2)*ends(n)*v*2
def rain(d): n=int(d*SR); return noise(n,700,5200)*ends(n,.7,1.)*.17
def thunder(): n=int(2.2*SR); t=np.arange(n)/SR; return noise(n,30,210)*np.clip(t/.03,0,1)*np.exp(-t/.6)*.42
def crickets(d,v):
    n=int(d*SR); t=np.arange(n)/SR; y=np.zeros(n)
    for f,p,o in ((4150,1.7,0),(4700,2.3,.8)): g=((t+o)%p<.42)*np.clip(np.sin(2*np.pi*22*t),0,1); y+=np.sin(2*np.pi*f*t)*g
    return y*ends(n)*v
def simmer(d,v):
    n=int(d*SR); y=noise(n,90,480)*.25
    for q in np.arange(0,d-.2,.16):
        if T.rng.random()<.7:
            a=int((q+.12*T.rng.random())*SR); m=min(n-a,int(.07*SR)); t=np.arange(m)/SR; f=T.rng.uniform(260,560)*(1+3*t); y[a:a+m]+=np.sin(2*np.pi*np.cumsum(f)/SR)*np.sin(np.pi*t/.07)*T.rng.uniform(.2,.7)
    return y*ends(n)*v
def birds(d,v):
    n=int(d*SR); y=np.zeros(n); q=.4
    while q<d-1:
        b=T.rng.uniform(2600,3900)
        for i in range(int(T.rng.integers(2,5))):
            a=int((q+i*.13)*SR); m=min(n-a,int(.09*SR)); t=np.arange(m)/SR; f=b*(1+.35*np.sin(np.pi*t/.09)); y[a:a+m]+=np.sin(2*np.pi*np.cumsum(f)/SR)*np.sin(np.pi*t/.09)**2
        q+=T.rng.uniform(1.4,3.2)
    return y*ends(n)*v
def twinkle(): n=int(.9*SR); t=np.arange(n)/SR; f=2600-1500*t; return np.sin(2*np.pi*np.cumsum(f)/SR)*np.clip(t/.05,0,1)*np.exp(-t/.25)*.07
def pound(): n=int(.35*SR); t=np.arange(n)/SR; f=92*(1+.8*np.exp(-t/.02)); return (np.sin(2*np.pi*np.cumsum(f)/SR)*np.exp(-t/.09)+.25*noise(n,300,1800)*np.exp(-t/.015))*.5
def fire(d):
    n=int(d*SR); y=noise(n,120,700)*.03
    for q in np.arange(0,d-.1,.11):
        if T.rng.random()<.45: a=int((q+.09*T.rng.random())*SR); m=int(.02*SR); y[a:a+m]+=(noise(m,900,6000)*np.exp(-np.arange(m)/SR/.004)*T.rng.uniform(.05,.22))[:max(0,n-a)]
    return y*ends(n)
def rustle(): n=int(.5*SR); t=np.arange(n)/SR; return noise(n,1500,7000)*(np.sin(2*np.pi*7*t)**2)*np.exp(-t/.25)*.22
def drum(): n=int(.1*SR); t=np.arange(n)/SR; return noise(n,200,3000)*np.exp(-t/.02)*.22
def hic(): n=int(.16*SR); t=np.arange(n)/SR; f=620+900*np.clip(t/.08,0,1); return np.sin(2*np.pi*np.cumsum(f)/SR)*np.clip(t/.008,0,1)*np.clip((.16-t)/.05,0,1)*.3
def clap(d):
    n=int(d*SR); y=np.zeros(n)
    for q in np.arange(0,d-.05,.028): a=int((q+.02*T.rng.random())*SR); m=min(n-a,int(.03*SR)); y[a:a+m]+=noise(int(.03*SR),700,3500)[:m]*np.exp(-np.arange(m)/SR/.006)*T.rng.uniform(.05,.16)
    return y*ends(n,.15,.8)
SQ={x['ev']+x['act']:x for x in json.load(open(H+'seq.json'))}
HZ={'bogeul':400,'porong':720,'mochi':330,'kongtteok':700,'pposong':610,'bori':520,'dubu':300,'kwak':420,'nabi':560,'dotori':640,'bangul':680,'danpung':480}
G=lambda n,at,v=.8,r=1.: T.sfx([(at,n,v,r)])
for i,s in enumerate(segs):
    if s[0]=='card': continue
    z=starts[i]; k=s[1]; G('unlock',z+.1,.55)
    L=times[k]['lines']
    for j,l in enumerate(L):
        at=z+l['at']
        if j: G('tap',at-.02,.5)
        if not l['who']: continue
        ch=[c for c in l['text'] if c not in ' \n….!?‘’,']; step=l['typ']/max(1,len(ch)); sk=2 if step<.062 else 1
        for q in range(0,len(ch),sk): put(at+.05+q*step,T.tok(HZ[l['who']]*2**(T.rng.choice([-2,0,0,2,3])/12)),.30)
    at=lambda j,d=0: z+L[j]['at']+d
    end=lambda j: at(j)+L[j]['typ']
    for q,v in (SQ[k].get('cues') or {}).items():
        for d,n in v: G({'merge2':'merge_t2','merge3':'merge_t3','merge4':'merge_t4','merge5':'merge_t5','cardShine':'card_shine','spawn':'spawn_1'}.get(n,n),at(int(q),d),.8)
    if ev=='onsen': put(z,simmer(times[k]['dur'],.05 if k in('onsen1a','onsen2') else .02),1)
    if ev=='cocoa': put(z,simmer(times[k]['dur'],.055 if k=='cocoa1' else .035),1)
    if k in('bloom0','bloom1a','bloom2'): put(z,birds(times[k]['dur'],.035),1)
    if k=='bloom1': put(z,crickets(times[k]['dur'],.02),1)
    if k=='beach0': put(at(1),wave(L[2]['at']-L[1]['at']+6,.05),1)
    if k in('beach0','beach1','beach2'): put(z,wave(times[k]['dur'],.045),1)
    if k=='beach1a': put(at(1),rain(L[4]['at']-L[1]['at']),1); [put(at(1,d),thunder(),v) for d,v in ((.15,1.),(5.4,.6))]; put(z,wave(times[k]['dur'],.05),1)
    if k in('meteor0','meteor1a','meteor1','meteor2','moon0','moon1a','moon1','moon2'): put(z,crickets(times[k]['dur'],.03 if ev=='meteor' else .022),1)
    if k=='meteor2':
        for d in (.8,1.9,2.6,3.6,6.8,7.9,9.0,12,14.5,21,22): put(z+d,twinkle(),.7)
    if k=='moon1':
        for d in (.55,1.95,3.35): put(at(0,d),pound(),1.2)
        for q in (1,2,3):
            for d in (.6,2.0,3.4): put(at(q,d),pound(),.55)
    if k=='moon1a': [put(at(4,d),pound(),.5) for d in (.2,1.0,2.4)]
    if k in('camp0','camp1','camp2'): put(z,fire(times[k]['dur']),.9 if k=='camp1' else .5)
    if k=='camp1a': put(at(2,.5),rustle(),1.4); put(at(2,1.7),rustle(),1.4)
    if k=='camp2':
        n0=int((at(6)-z)*SR)
    if k=='snowfest0': [put(at(2,d),drum(),.8) for d in (0,.12,.24,.36,.48,.6,.72)]
    if k=='snowfest1a': [put(at(q,d),hic(),1.) for q,d in ((0,1.55),(5,2.3))]
    if k=='snowfest2': put(at(1,1.0),clap(1.6),.8); put(at(4,2.0),clap(2.0),1.); put(at(5,.6),clap(3.0),1.2); [put(at(6,.3+q*.16),bar(f),.7) for q,f in enumerate((523,659,784,1047,784,1047,1319))]
T.voice[0]=.02
b=T.mix; T.mix=b*(np.clip(T.t/.6,0,1)*np.clip((T.D-T.t)/1.2,0,1))[:,None]
subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar','48000','-ac','2','-i','-','-af','alimiter=limit=0.8:level=false',f'{D}{ev}.wav'],input=T.mix.astype(np.float32).tobytes(),check=True)
if '--sound' not in sys.argv: ff()
subprocess.run(['ffmpeg','-y','-v','error','-i',f'{D}{ev}_v.mp4','-i',f'{D}{ev}.wav','-c:v','copy','-c:a','aac','-b:a','160k','-shortest','-movflags','+faststart',f'{D}{ev}.mp4'],check=True)
print(os.path.getsize(f'{D}{ev}.mp4')//1024,'KB')
