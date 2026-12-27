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
M={'rain':('4월','비 온 뒤 연못 음악회','연못이 자꾸 대답을 해요','#E9F5FA','#3E8DB2','ev_rain'),'leafy':('5월','초록빛 온실 정원사','화분이 밤마다 걸어 다녀요','#F0F7E6','#5C963E','ev_leafy'),'rainbow':('6월','구름 위 무지개 산책','무지개 끝에 요정이 산대요','#F6F0FC','#9A6CC8','ev_rainbow')}[ev]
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
T=SS.Track(total,'ko',7,bgm='bgm_story')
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
HZ={'bori':520,'dubu':300,'kwak':420,'nabi':560,'dotori':640,'bangul':680,'danpung':480}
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
    if k=='rain0': put(at(2,1.72),horn(610,.30,False),1.3); put(at(4,1.72),horn(610,.30,False),1.1); put(at(5,.55),tong(),1.2)
    if k=='rain1a':
        put(at(3,.12),horn(610,.26,False),1.0)
        for d,f in ((.75,659),(1.15,523),(1.55,784)): put(at(3,d),bar(f),1.1)
        G('bubble',at(5),.7)
    if k=='rain1': G('open',at(2,1.75),.8); G('splash',at(2,2.5),.5)
    if k=='rain2':
        n=int((L[-1]['at']+5)*SR); x=T.rng.standard_normal(n); f=np.fft.rfft(x); hz=np.fft.rfftfreq(n,1/SR); x=np.fft.irfft(f*(hz>700)/(1+(hz/5200)**2),n); x=x/np.abs(x).max()*.16; e=np.minimum(np.arange(n)/SR/1.2,1)*np.clip((n-np.arange(n))/SR/1.,0,1); put(z,x*e)
        for d,f in ((.6,659),(1.2,523),(1.8,784)): put(at(2,d),bar(f),1.2)
        put(at(2,2.4),tong(),1.3); put(at(4,1.3),tong(),1.5); G('bubble',at(3),.7)
        fan(at(5,1.3))
        for q,f in enumerate((523,659,784,1047,784,1047,1319)): put(at(6,1.7+q*.17),bar(f),.8)
        fan(at(6,2.6))
    if k=='leafy0': G('bubble',at(3,1.3),.8); G('bubble',at(5),.8); G('place',at(2,.5),.6)
    if k=='leafy1a': G('place',at(3,1.0),1.); G('bubble',at(4),.8)
    if k=='leafy1': G('open',at(0,.4),.6); G('bubble',at(5),.8); G('place',at(4,.9),.5); G('place',at(5,.9),.5)
    if k=='leafy2': G('merge_t4',at(4,1.7),.8); G('place',at(5,.4),.8); G('merge_t5',at(5,1.7),.9); G('levelup',at(6,1.0),.5)
    if k=='rainbow0': G('bubble',at(0,.9),.9); G('place',at(3,.4),.8); G('merge_t3',at(3,.8),.7)
    if k=='rainbow1a': G('splash',at(0,.8),.5); G('bubble',at(4),.8); put(at(4,1.8),bell(),1.2)
    if k=='rainbow1': put(at(2,.35),bell(),1.3); put(at(2,1.5),bell(),.7); G('place',at(3,1.2),.5); G('merge_t3',at(4,1.2),.7)
    if k=='rainbow2': G('merge_t3',at(1,.3),.7); G('bubble',at(2,.8),.9); put(at(5,1.5),bell(),.6); G('merge_t5',at(6,1.8),.8)
T.voice[0]=.02
b=T.mix; T.mix=b*(np.clip(T.t/.6,0,1)*np.clip((T.D-T.t)/1.2,0,1))[:,None]
subprocess.run(['ffmpeg','-y','-v','error','-f','f32le','-ar','48000','-ac','2','-i','-','-af','alimiter=limit=0.8:level=false',f'{D}{ev}.wav'],input=T.mix.astype(np.float32).tobytes(),check=True)
if '--sound' not in sys.argv: ff()
subprocess.run(['ffmpeg','-y','-v','error','-i',f'{D}{ev}_v.mp4','-i',f'{D}{ev}.wav','-c:v','copy','-c:a','aac','-b:a','160k','-shortest','-movflags','+faststart',f'{D}{ev}.mp4'],check=True)
print(os.path.getsize(f'{D}{ev}.mp4')//1024,'KB')
