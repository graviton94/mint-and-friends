"""온천 영상의 퀘스트 창 · 보상 줄 (docs/store/videos/Onsen/source/nativeui.py 에서 옮김)."""
from PIL import Image,ImageDraw
from pathlib import Path
import math,json
def ease(x):
 t=max(0,min(x,1)); return t*t*(3-2*t)
def pulse(x):
 return math.sin(math.pi*max(0,min(1,x)))**2
def nine(raw,target,edge):
 l,t,r,b=edge; x,y=target; sw,sh=raw.size
 ox=[0,l,x-r,x];oy=[0,t,y-b,y];sx=[0,l,sw-r,sw];sy=[0,t,sh-b,sh]
 dest=Image.new('RGBA',target)
 for a in range(3):
  for k in range(3):
   u=raw.crop((sx[a],sy[k],sx[a+1],sy[k+1]))
   n=(ox[a+1]-ox[a],oy[k+1]-oy[k])
   if u.size!=n: u=u.resize(n,Image.Resampling.LANCZOS)
   dest.alpha_composite(u,(ox[a],oy[k]))
 return dest
def scenes(I,FACTS,font,text,put,art,trim):
 A=lambda p:trim(art(p+'.webp'))
 c0=art('frames/card.webp').resize((192,180),Image.Resampling.LANCZOS)
 # This is the original cream card at half-scale edge weight, not a stretched art frame.
 panel=nine(c0,(554,530),(44,40,44,40))
 smallrow=nine(c0,(353,110),(44,40,44,40))
 large=nine(c0,(368,116),(44,40,44,40))
 divider=A('frames/divider')
 popup=A('frames/capsule_winter')
 energy=A('icons/energy');check=A('icons/check');ink=A('icons/stamp')
 step=A('frames/event_step');active=A('frames/event_step_on')
 track_width=39; track_x=124
 markers=[372,512,652,792]
 track_y=markers[0]; track_h=markers[-1]-track_y
 raw_track=A('frames/event_track').rotate(90,expand=True)
 natural_h=round(raw_track.height*track_width/raw_track.width)
 raw_track=raw_track.resize((track_width,natural_h),Image.Resampling.LANCZOS)
 cap=track_width//2
 bridge=Image.new('RGBA',(track_width,track_h))
 bridge.alpha_composite(raw_track.crop((0,0,track_width,cap)),(0,0))
 stem=raw_track.crop((0,cap,track_width,natural_h-cap))
 bridge.alpha_composite(stem.resize((track_width,track_h-2*cap),Image.Resampling.LANCZOS),(0,cap))
 bridge.alpha_composite(raw_track.crop((0,natural_h-cap,track_width,natural_h)),(0,track_h-cap))
 highlight=Image.new('RGBA',(track_width,track_h))
 hd=ImageDraw.Draw(highlight)
 # A thin progress fill on the same axis as steps 1 and 20.
 hd.rounded_rectangle((15,0,23,track_h-1),4,fill='#9ac45e')
 reward=[energy,A('icons/coins_m'),A('ui/star'),A('souvenirs/onsen')]
 qart=[A(p) for p in ('ui/basket','icons/sparkle','icons/alarm','icons/ad')]
 label=[I['event.quest.'+k].replace('{n}',str(n)) for k,n in [('basket',30),('merge',30),('visit',FACTS['visit']),('ad',1)]]
 # Reserve visual hierarchy for completion; display the exact localized
 # quest labels without reproducing a cropped phone camera or screenshot.
 def left(s,x,y,d,sz,width,fill):
  f=font(sz,s)
  if FACTS.get('wrap') and d.textlength(s,font=font(24,s))>width and ' ' in s:
   # 길어서 24 보다 작아지면 두 줄로
   w=s.split(' ');k=min(range(1,len(w)),key=lambda k:max(len(' '.join(w[:k])),len(' '.join(w[k:]))))
   for t,dy in ((' '.join(w[:k]),-15),(' '.join(w[k:]),15)):d.text((x,y+dy),t,font=font(26,t),anchor='lm',fill=fill)
   return
  while d.textlength(s,font=f)>width and sz>18:sz-=1;f=font(sz,s)
  d.text((x,y),s,font=f,anchor='lm',fill=fill)
 def quest(im,t):
  count=1+int(t>=.84)+int(t>=1.68)
  top=327
  im.alpha_composite(panel,(83,top));d=ImageDraw.Draw(im)
  labeltxt=I['event.questsTitle'].replace('{done}',str(count)).replace('{need}','3')
  text(d,labeltxt,360,top+81,36,limit=458,fill='#523a33')
  for k,y in enumerate([491,574,657,740]):
   if k>0:put(im,divider,(360,y-42),(365,10))
   put(im,qart[k],(172,y),(53,53))
   d=ImageDraw.Draw(im)
   left(label[k],219,y,d,34,286 if FACTS.get('wrap') else 300,'#4d413c')
   if k<count:
    show=(t-[0,.84,1.68][k])/.36
    size=40+10*pulse(show)
    put(im,check,(547,y),(round(size),round(size)))
   else:
    text(d,['0/30','0/30',f"0/{FACTS['visit']}",'0/1'][k],547,y,25,limit=62,fill='#917e72')
  hint=I['event.todayDone' if count==3 else 'event.todayHint'].replace('[[check]] ','')
  text(ImageDraw.Draw(im),hint,360,818,29,limit=463,fill='#49764e' if count==3 else '#79665b')
 def ladder(im,t):
  # Native art assets are fitted proportionally; the event track and reward
  # cards stay anchored. Stamp lands on the claimed first free reward.
  im.alpha_composite(bridge,(round(track_x-track_width/2),track_y))
  d=ImageDraw.Draw(im)
  for k,cy in enumerate(markers):
   y=cy
   im.alpha_composite(large if k==0 else smallrow,(170,y-57))
   event_art=active if (k==0 and t>=.77) else step
   put(im,event_art,(track_x,y),(73,73))
   text(d,str([1,2,3,20][k]),track_x,y,35,limit=56,fill='#244320' if (k==0 and t>=.77) else '#574138')
   put(im,reward[k],(228,y),(80,80))
   if k!=3:
    text(d,['+20','+500',f"+{FACTS['stars']}"][k],318,y,43,limit=110,fill='#543c34')
   else:
    left(I['event.free.onsen'],282,y,d,29,198,'#543c34')
  u=ease((t-.53)/.24)
  if u>0:
   r=round(100+85*(1-u)**2-10*pulse((t-.77)/.29))
   y=round(370-60*(1-u)**2+7*pulse((t-.77)/.29))
   a=ink.rotate(-13+6*(1-u),Image.Resampling.BICUBIC,expand=True)
   put(im,a,(462,y),(r,r))
  for y in (715,726,737):text(ImageDraw.Draw(im),'.',track_x,y,28,limit=38,fill='#71574f')
 def go(im,j,t):
  if j==1:quest(im,t)
  else:ladder(im,t)
 return go
