#!/usr/bin/env python3
"""눈꽃 온천 다과회 영상 (31.6초, 1080x1920, 30fps): 언어마다 같은 그림 · 움직임 · 길이로 만든다.

  python3 tool/promo/onsen/render.py de                 # docs/store/videos/Onsen/Snowy-Onsen-de.mp4
  python3 tool/promo/onsen/render.py ko --out /tmp/ko.mp4 --voice ko.wav   # 기준본 대조
  python3 tool/promo/onsen/render.py tr --stills /tmp/x # 장면마다 한 장씩

docs/store/videos/Onsen/source/render.py (2026-12-12 원본)에서 그림 · 배치 · 움직임을 그대로 옮기고
경로 · 글 · 로고 · 소리만 바꿨다. 글은 tool/promo/episodes/onsen.json, 게임 문구는 assets/i18n,
나레이션은 tool/promo/tts/Aoede/<언어>/. 최종 자막 크기 36 · 줄 간격 40 은 최종 MP4 에서 잰 값.
소리: 게임 배경음 0.228 + 효과음 + 나레이션 → loudnorm (최종 MP4 의 음악 크기 곡선에서 잰 값).
ONSEN_ASSETS=<폴더> 를 주면 그 폴더의 assets/ 로 그린다 (옛 기준본 대조: git archive 7acda52).
"""
import sys, os, math, random, json, hashlib, subprocess as sp
from pathlib import Path
from functools import lru_cache
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter
ROOT=Path(__file__).resolve().parents[3]
ONSEN=ROOT/'docs/store/videos/Onsen'
SRC=ONSEN/'source'
BASE=Path(os.environ.get('ONSEN_ASSETS',ROOT))
AS=BASE/'assets/art'
FON=BASE/'assets/fonts'
NOTO=os.environ.get('ONSEN_NOTO','/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc') # apt: fonts-noto-cjk (de · tr 는 안 쓴다)
arg=lambda k,d=None:sys.argv[sys.argv.index(k)+1] if k in sys.argv else d
lan=sys.argv[1]
EP=json.loads((ROOT/'tool/promo/episodes/onsen.json').read_text())
SH=EP['shots']
if lan not in EP['final']:print(f'주의: {lan} 자막은 옛 초안이다. 최종 MP4 와 먼저 맞출 것',file=sys.stderr)
L=dict(kicker=EP['kicker'][lan],heads=[s['head'][lan] for s in SH],sub=[s['sub'][lan] for s in SH])
I18N=json.loads((BASE/'assets/i18n'/f'{lan}.json').read_text())
# 화면 속 숫자. 원본(여섯 언어)의 들르기 3번은 옛 값, 지금 게임은 2번 (lib/game/event_pass.dart). 별은 다음 장식 값의 10%, 최소 5라 5 · 10 모두 예시로 맞다
FACTS=dict(visit=3,stars=5) if lan not in ('de','tr') else dict(visit=2,stars=10,wrap=True)
if arg('--visit'):FACTS['visit']=int(arg('--visit')) # fix_visit.py 가 쓴다
DOT=lan in ('de','tr')
if DOT:I18N={k:v.replace('×','x') for k,v in I18N.items() if isinstance(v,str)} # '×' 는 게임 글꼴에 없다
if lan=='vi' and FACTS['visit']==2:I18N['event.quest.visit']=I18N['event.quest.visit'].replace('mỗi lần cách','cách') # 길어서 확인 표시에 가렸다
if DOT:I18N['event.quest.visit']=I18N['event.quest.visit'].split(' (')[0] # 괄호 속 간격까지 넣으면 글이 너무 작아진다
W,H,FPS=720,1280,30
D=[s['dur'] for s in SH]
B=np.cumsum([0]+D)
T=sum(D)
font_path=FON/{'ja':'MochiyPopOne-ja.ttf','vi':'Nunito-Vietnamese.ttf'}.get(lan,'Jua.ttf')
chars=TTFont(font_path).getBestCmap()
@lru_cache(maxsize=256)
def font(n,s):
 own=all(ord(c) in chars or (DOT and c=='·') for c in s)
 f=ImageFont.truetype(str(font_path) if own else NOTO,size=n)
 if own and lan=='vi':f.set_variation_by_axes([810])
 return f

art=lambda p: Image.open(AS/p).convert('RGBA')
def trim(im):
 return im.crop(im.getchannel('A').getbbox())
def thumb(im,size):
 return ImageOps.contain(im,size,Image.Resampling.LANCZOS)
def box(d,rect,r,fill,stroke=None,width=2):
 d.rounded_rectangle(rect,r,fill=fill,outline=stroke,width=width)
def text(d,s,x,y,sz,fill='#39273e',limit=580,stroke=0,sc='#fffaf2'):
 if DOT and '·' in s: return dotted(d,s,x,y,sz,fill,limit)
 f=font(sz,s)
 while d.textlength(s,font=f)>limit:
  sz-=1;f=font(sz,s)
 d.text((x,y),s,fill=fill,font=f,anchor='mm',stroke_width=stroke,stroke_fill=sc)
def dotted(d,s,x,y,sz,fill,limit):
 # 가운뎃점이 글꼴에 없다: 앞뒤 글은 게임 글꼴로 쓰고 점만 그린다
 a,b=[p.strip() for p in s.split('·')]
 w=lambda:(d.textlength(a,font=font(sz,a)),d.textlength(b,font=font(sz,b)),sz*.75)
 while sum(w())>limit:sz-=1
 p,q,g=w();x0=x-(p+q+g)/2;r=sz*.075
 d.text((x0,y),a,fill=fill,font=font(sz,a),anchor='lm');d.text((x0+p+g,y),b,fill=fill,font=font(sz,b),anchor='lm')
 cx=x0+p+g/2;d.ellipse((cx-r,y-r,cx+r,y+r),fill=fill)
def layer(im,xy,wh):
 a=thumb(im,wh)
 dest=(int(xy[0]-a.width/2),int(xy[1]-a.height/2));return a,dest
def put(im,spr,xy,wh):
 a,pos=layer(spr,xy,wh)
 im.alpha_composite(a,pos)
def panel(im,screen,crop,rect):
 x,y,w,h=rect; rd=ImageDraw.Draw(im)
 box(rd,(x-9,y-9,x+w+9,y+h+12),33,'#665878')
 box(rd,(x-7,y-7,x+w+7,y+h+7),31,'#fff6e7','#9d7abb',3)
 src=screen.crop(crop);src=ImageOps.fit(src,(w,h),Image.Resampling.LANCZOS)
 mask=Image.new('L',(w,h));ImageDraw.Draw(mask).rounded_rectangle((0,0,w-1,h-1),23,fill=255)
 im.paste(src,(x,y),mask)
def allassets(names):return [trim(art(n)) for n in names]
wave,idle,happy,foot,tea,lamp,bamboo=allassets(['friends/bori_onsen_wave.webp','friends/bori_onsen_idle.webp','friends/bori_onsen_happy.webp','souvenirs/onsen.webp','decor/tea_table_winter.webp','decor/snow_lantern_winter.webp','decor/bamboo_winter.webp'])
logo=trim(art(f'title/logo_{lan}.webp'))
winter=ImageOps.fit(art('title/bg_winter.webp'),(W,H))
onsen=art('events/onsen_banner.webp')
basebg=Image.blend(winter,Image.new('RGBA',(W,H),'#f3ddeb'),.36)
cols=['#7d538d','#6f5798','#6f5798','#4e7466','#885978','#74567e']
@lru_cache(maxsize=36)
def village_asset(name): return trim(Image.open(SRC/'game-map'/(name+'.webp')).convert('RGBA'))
def event_background(j):
 # Actual Snowy Hot Spring Tea Party artwork. Keep the pavilion, pool, the painted
 # tea table and shoreline together. Keep source aspect ratio and only pan slightly.
 top,h,cam={0:(307,590,.76),3:(272,633,.85),5:(258,630,.91)}[j]
 src=ImageOps.fit(onsen,(720,h),Image.Resampling.LANCZOS,centering=(cam,.50))
 # Continue the original mauve sky and snowy foreground; no slab behind the artwork.
 points=[(0,(233,206,231)),(.29,(223,184,219)),(.53,(240,204,216)),(.72,(239,213,224)),(1,(245,232,240))]
 matte=Image.new('RGB',(1,1280))
 for y in range(1280):
  q=y/1279
  for (a,c),(b,d) in zip(points,points[1:]):
   if a<=q<=b:
    v=(q-a)/(b-a)
    matte.putpixel((0,y),tuple(round(c0+(c1-c0)*v) for c0,c1 in zip(c,d)));break
 im=matte.resize((720,1280),Image.Resampling.BICUBIC).convert('RGBA')
 mask=Image.new('L',(1,h));d=ImageDraw.Draw(mask)
 for y in range(h):
  v=max(0.,min(1.,(y-1)/76.,(h-y-2)/107.));v=v*v*(3-2*v)
  d.point((0,y),fill=round(255*v))
 im.paste(src,(0,top),mask.resize((720,h)))
 return im
scene_maps={k:event_background(k) for k in (0,3,5)}
gen=next((p for p in (SRC/'illustrated-title'/f'{lan}.png',ONSEN/'title'/f'{lan}.png') if p.is_file()),SRC/'none')
if not gen.is_file() and '--quest-only' not in sys.argv:sys.exit(f'제목 그림이 없다: {lan} (title.py 로 만들거나 최종본의 그림을 title/{lan}.png 로)')
event_logo=trim(Image.open(gen).convert('RGBA')) if gen.is_file() else Image.new('RGBA',(8,8)) # 퀘스트 장면만 쓸 때
def anchored_shadow(im,x,y,w=122):
 f=Image.new('RGBA',(w+42,50));d=ImageDraw.Draw(f)
 d.ellipse((21,16,w+21,37),fill=(110,70,97,84))
 im.alpha_composite(f.filter(ImageFilter.GaussianBlur(7)),(round(x-f.width/2),round(y-30)))
base=[]; movers=[]; captions=[]
for j in range(6):
 im=basebg.copy()
 if j in [0,3,5]:
  im=scene_maps[j].copy()
 else:
  soft=Image.new('RGBA',(W,H),(250,234,248,105)); im.alpha_composite(soft)
 dr=ImageDraw.Draw(im)
 if j in [0,5]:
  text(dr,L['kicker'],360,86,27,fill='#79546e',limit=460)
 names=L['heads'][j]
 if j==0:
  put(im,event_logo,(360,221),(610,287))
  for k,v in enumerate(names): text(dr,v,360,897+k*51,41,limit=590,stroke=3)
  # An actual village yuzu basket at the edge of the little foreground path.
  # Existing painted lanterns and tea table stay in the unaltered illustration.
  anchored_shadow(im,138,797,69)
  put(im,village_asset('yuzu_basket'),(138,755),(104,91))
  anchored_shadow(im,261,851,118)
  movers.append((wave,(261,721),(242,242)))
 elif j in [1,2]:
  for k,v in enumerate(names):text(dr,v,360,172+k*63,55,limit=600,stroke=4)
  # The quest and reward UI are assembled later from native artwork.
  # No screen capture is loaded or cropped in any frame.
  if j==1: movers.append(None)
  else: movers.append((wave,(562,694),(167,167)))
 elif j==3:
  dr=ImageDraw.Draw(im)
  for k,v in enumerate(names):text(dr,v,360,155+k*69,57,limit=597,stroke=4)
  anchored_shadow(im,540,838,92)
  put(im,village_asset('wash_buckets'),(540,786),(127,112))
  anchored_shadow(im,356,864,210)
  movers.append((foot,(356,699),(365,365)))
 elif j==4:
  scene=ImageOps.fit(winter,(720,755),centering=(.52,.58))
  scene=Image.blend(scene,Image.new('RGBA',scene.size,'#f1d6ed'),.13)
  mask=Image.new('L',scene.size);md=ImageDraw.Draw(mask)
  for yy in range(755):
   v=min(1.,yy/83.,(755-yy)/119.);v=v*v*(3-2*v)
   md.line((0,yy,720,yy),fill=round(255*v))
  im.paste(scene,(0,275),mask)
  # Empty breathing room for the costume; warm lantern behind left,
  # towels at ground level to the right, no duplicate souvenir competing.
  anchored_shadow(im,146,825,68)
  put(im,village_asset('onsen_lantern'),(146,731),(124,176))
  anchored_shadow(im,550,882,81)
  put(im,village_asset('wash_buckets'),(550,834),(128,104))
  anchored_shadow(im,354,855,207)
  dr=ImageDraw.Draw(im)
  for k,v in enumerate(names):text(dr,v,360,167+k*68,57,limit=596,stroke=4)
  movers.append((happy,(354,650),(405,405)))
 else:
  put(im,logo,*(((360,195),(558,176)) if DOT else ((360,185),(558,194)))) # 부제가 붙은 로고는 키가 커서 위 글과 닿는다
  dr=ImageDraw.Draw(im)
  for k,v in enumerate(names):text(dr,v,360,893+k*60,54,limit=585,stroke=4)
  anchored_shadow(im,492,812,76)
  put(im,village_asset('onsen_lantern'),(492,738),(111,150))
  anchored_shadow(im,284,865,124)
  movers.append((wave,(284,736),(246,246)))
 cap=Image.new('RGBA',(W,H)); dr=ImageDraw.Draw(cap)
 box(dr,(41,1022,679,1133),26,'#3d2a4f','#fdf1ff',3)
 subs=L['sub'][j]
 for k,v in enumerate(subs):text(dr,v,360,1077+(k-(len(subs)-1)/2)*40,36,'#fff9f0',limit=587)
 captions.append(cap)
 base.append(im)
from nativeui import scenes
scene_ui=scenes(I18N,FACTS,font,text,put,art,trim)
rng=random.Random(143);snow=[(rng.random()*720,rng.random()*1280,rng.uniform(9,32),rng.choice([2,2,3,4])) for _ in range(33)]
def sample(j,t):
 im=base[j].copy()
 if j in (1,2):scene_ui(im,j,t)
 if movers[j] is not None:
  spr,(x,y),wh=movers[j]
  putscale=1+.014*math.sin(t*2.8)
  put(im,spr,(x+2.4*math.sin(t*2.4),y+7.5*math.sin(t*2.8)),tuple(int(a*putscale) for a in wh))
 d=ImageDraw.Draw(im,'RGBA')
 for x,y,v,r in snow:
  yy=(y+t*v)%1280;xx=x+8*math.sin(y+t*1.3)
  if (j in (0,3,4,5) and 370<yy<802) or yy<62 or yy>1160:
   d.ellipse((xx-r,yy-r,xx+r,yy+r), fill=(255,255,255,192))
 return im
if '--stills' in sys.argv:
 o=Path(arg('--stills'));o.mkdir(parents=True,exist_ok=True)
 for j,local in enumerate([.8,3.8,3.5,.8,.8,1.4]):
  still=sample(j,local);still.alpha_composite(captions[j]);still.convert('RGB').save(o/f'{lan}_{j}.png')
 sys.exit()
SR=48000
def load(p):
 r=sp.run(['ffmpeg','-v','error','-i',str(p),'-f','f32le','-ac','2','-ar',str(SR),'-'],check=True,capture_output=True).stdout
 return np.frombuffer(r,np.float32).reshape(-1,2).astype(np.float64)
def voices():
 """나레이션: 줄마다 앞뒤 빈 소리를 빼고 장면 시작 0.55초 뒤에. 한 언어 전체를 같은 비율로 키운다."""
 out=[]
 for s in SH:
  t=s['vo'][lan];p=ROOT/'tool/promo/tts/Aoede'/lan/(hashlib.sha1(t.encode()).hexdigest()[:10]+'.ogg')
  if not p.exists():sys.exit(f'나레이션이 없다: {p} (promo-tts.yml 을 {lan} 로 돌린다)')
  v=load(p);e=np.sqrt(np.convolve(v.mean(1)**2,np.ones(960)/960,'same'));on=np.where(e>e.max()*.04)[0]
  out.append(v[max(0,on[0]-960):on[-1]+4800])
 k=.082/np.mean([np.sqrt((v.mean(1)**2).mean()) for v in out])
 return [v*k for v in out]
def sound(wav):
 N=round(T*SR);t=np.arange(N)/SR
 bg=load(BASE/'assets/audio/bgm_garden.ogg')[:N]*.228
 mix=bg*(np.clip(t/.7,0,1)*np.clip((T-t)/.95,0,1))[:,None]
 def add(x,at,v=1):
  i=round(at*SR);x=x[:max(0,N-i)];mix[i:i+len(x)]+=x*v
 for at,k,v in [(B[1]+.84,'tap',.12),(B[1]+1.68,'tap',.14),(B[2]+.77,'merge_big',.24)]:add(load(SRC/'audio'/(k+'.ogg')),at,v)
 if arg('--voice'):add(load(arg('--voice')),0)
 else:
  for j,v in enumerate(voices()):
   at=B[j]+.55;end=at+len(v)/SR
   print(f"  {SH[j]['id']:6} {at:5.2f} ~ {end:5.2f}  (장면 끝 {B[j+1]:.2f})",'넘침!' if end>B[j+1] else '')
   add(v,at)
 sp.run(['ffmpeg','-y','-v','error','-f','f32le','-ar',str(SR),'-ac','2','-i','-','-af','loudnorm=I=-17:LRA=7:TP=-1.5,aresample=48000','-t',str(T),str(wav)],input=mix.astype(np.float32).tobytes(),check=True)
output=Path(arg('--out',ONSEN/f'Snowy-Onsen-{lan}.mp4'))
wav=output.with_suffix('.tmp.wav');sound(wav)
if '--sound' in sys.argv:sys.exit()
tmp=output.with_suffix('.working.mp4')
command=['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-framerate',str(FPS),'-i','-','-i',str(wav),'-map','0:v','-map','1:a','-vf','scale=1080:1920:flags=bicubic','-filter_threads','1','-c:v','libx264','-threads','2','-preset','veryfast','-crf','20','-pix_fmt','yuv420p','-c:a','aac','-b:a','160k','-movflags','+faststart',str(tmp)]
r=sp.Popen(command,stdin=sp.PIPE)
for n in range(round(T*FPS)):
 t=n/FPS;j=max(0,np.searchsorted(B,t,side='right')-1);local=t-B[j]
 im=sample(j,local)
 if j and local<.24:
  f=local/.24; f=f*f*(3-2*f)
  im=Image.blend(sample(j-1,D[j-1]+local),im,f)
 im.alpha_composite(captions[j])
 r.stdin.write(im.convert('RGB').tobytes())
r.stdin.close()
if r.wait()!=0:raise SystemExit(1)
tmp.replace(output);wav.unlink()
print(output.name,output.stat().st_size,flush=True)
