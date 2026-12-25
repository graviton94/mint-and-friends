import sys, math, random, json, subprocess as sp
from pathlib import Path
from functools import lru_cache
import numpy as np
from fontTools.ttLib import TTFont
from PIL import Image, ImageDraw, ImageFont, ImageOps, ImageFilter
OUT=Path(__file__).resolve().parent
P=OUT.parent
AS=P.parent/'src/assets/art'
FON=P.parent/'src/assets/fonts'
W,H,FPS=720,1280,30
D=[4.55,5.62,5.07,5.27,5.32,5.77]
B=np.cumsum([0]+D)
T=sum(D)
langs=json.loads((OUT/'copy.json').read_text())
lan=sys.argv[1]; L=langs[lan]
font_path=FON/('MochiyPopOne-ja.ttf' if lan=='ja' else 'Jua.ttf')
chars=TTFont(font_path).getBestCmap()
if lan=='vi':
 font_path=P.parent.parent/'mint-vi-work/assets/fonts/Nunito-Vietnamese.ttf';chars=TTFont(font_path).getBestCmap()
@lru_cache(maxsize=256)
def font(n,s):
 own=all(ord(c) in chars for c in s)
 f=ImageFont.truetype(str(font_path) if own else '/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc',size=n)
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
 f=font(sz,s)
 while d.textlength(s,font=f)>limit:
  sz-=1;f=font(sz,s)
 d.text((x,y),s,fill=fill,font=f,anchor='mm',stroke_width=stroke,stroke_fill=sc)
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
logo=trim(art('title/logo_'+(lan if lan in ['ko','ja'] else 'en')+'.webp'))
winter=ImageOps.fit(art('title/bg_winter.webp'),(W,H))
onsen=art('events/onsen_banner.webp')
basebg=Image.blend(winter,Image.new('RGBA',(W,H),'#f3ddeb'),.36)
cols=['#7d538d','#6f5798','#6f5798','#4e7466','#885978','#74567e']
from paint_onsen import asset as village_asset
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
gen=OUT/'illustrated-title'/f'{lan}.png'
if not gen.is_file():sys.exit(f'Missing generated design for {lan}')
event_logo=trim(Image.open(gen).convert('RGBA'))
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
  put(im,logo,(360,185),(558,194))
  dr=ImageDraw.Draw(im)
  for k,v in enumerate(names):text(dr,v,360,893+k*60,54,limit=585,stroke=4)
  anchored_shadow(im,492,812,76)
  put(im,village_asset('onsen_lantern'),(492,738),(111,150))
  anchored_shadow(im,284,865,124)
  movers.append((wave,(284,736),(246,246)))
 cap=Image.new('RGBA',(W,H)); dr=ImageDraw.Draw(cap)
 box(dr,(41,1022,679,1133),26,'#3d2a4f','#fdf1ff',3)
 subs=L['sub'][j]
 for k,v in enumerate(subs):text(dr,v,360,1077+(k-(len(subs)-1)/2)*40,37,'#fff9f0',limit=587)
 captions.append(cap)
 base.append(im)
from nativeui import scenes
scene_ui=scenes(P,AS,lan,L,font,text,put,art,trim)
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
def run(cmd,**kw):return sp.run(cmd,check=True,**kw)
if '--stills' in sys.argv:
 for j,local in enumerate([.8,3.8,3.5,.8,.8,1.4]):
  still=sample(j,local);still.alpha_composite(captions[j]);still.convert('RGB').resize((240,426)).save(OUT/f'{lan}_{j}.jpg',quality=95)
 sys.exit()
mixed=OUT/f'.Audio_TeaParty_{lan}.m4a'
output=OUT/f'Onsen_Snowy_Tea_Party_Generated_Title_{lan.upper()}.mp4'
root=P.parent/'src/assets/audio'
orig=P/f'Mint_and_Friends_Onsen_January_V2_{lan.upper()}.mp4'
if not orig.exists():sys.exit('A verified original audio track is required')
import hashlib
ep=json.loads((P.parent/'src/tool/promo/episodes/ep2.json').read_text())
outro=[x['vo'][lan] for x in ep['shots'] if x.get('vo')][-1]
cap=Image.new('RGBA',(W,H));dr=ImageDraw.Draw(cap)
box(dr,(41,1022,679,1133),26,'#3d2a4f','#fdf1ff',3)
text(dr,outro,360,1077,37,'#fff9f0',limit=587)
captions[5]=cap
fx=[(B[1]+.84,'tap',.12),(B[1]+1.68,'tap',.14),(B[2]+.77,'merge_big',.24)]
cmd=['ffmpeg','-y','-loglevel','error','-i',str(orig)]
parts=[]; names=['[0:a]']
for i,(t,k,v) in enumerate(fx,1):
 cmd+=['-i',str(root/(k+'.ogg'))]
 parts.append(f'[{i}:a]aformat=sample_rates=48000:channel_layouts=stereo,volume={v},adelay={int(t*1000)}:all=1[s{i}]')
 names.append(f'[s{i}]')
parts.append(''.join(names)+f'amix=inputs={len(names)}:duration=first:normalize=0,alimiter=limit=0.95[out]')
run(cmd+['-filter_complex',';'.join(parts),'-map','[out]','-c:a','aac','-b:a','160k',str(mixed)])
tmp=output.with_suffix('.working.mp4')
command=['ffmpeg','-y','-loglevel','error','-f','rawvideo','-pix_fmt','rgb24','-s',f'{W}x{H}','-framerate',str(FPS),'-i','-','-i',str(mixed),'-map','0:v','-map','1:a','-vf','scale=1080:1920:flags=bicubic','-filter_threads','1','-c:v','libx264','-threads','2','-preset','veryfast','-crf','20','-pix_fmt','yuv420p','-c:a','copy','-movflags','+faststart',str(tmp)]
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
tmp.replace(output)
print(output.name,output.stat().st_size,flush=True)
