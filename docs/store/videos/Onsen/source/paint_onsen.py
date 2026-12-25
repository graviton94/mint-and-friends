from pathlib import Path
from PIL import Image,ImageDraw,ImageFilter,ImageFont,ImageOps
from functools import lru_cache
import json,math
import numpy as np
from scipy.ndimage import maximum_filter
P=Path(__file__).resolve().parent; M=P/'game-map'; W,H=720,1280
@lru_cache(maxsize=36)
def asset(name):
 i=Image.open(M/(name+'.webp')).convert('RGBA');return i.crop(i.getchannel('A').getbbox())
def put(im,a,x,y,width,feet=False):
 if isinstance(a,str):a=asset(a)
 a=a.resize((round(width),round(a.height*width/a.width)),Image.Resampling.LANCZOS)
 im.alpha_composite(a,(round(x-a.width/2),round(y-a.height if feet else y-a.height/2)))
def sh(im,x,y,ww,hh,alpha):
 a=Image.new('RGBA',(ww+40,hh+40));d=ImageDraw.Draw(a)
 d.ellipse((20,20,ww+20,hh+20),fill=(78,58,49,alpha))
 im.alpha_composite(a.filter(ImageFilter.GaussianBlur(10)),(round(x-a.width/2),round(y-a.height/2)))
def hot_world():
 b=Image.open(M/'hot_spring_bg.webp').convert('RGBA')
 a=b.resize((1536,1024),Image.Resampling.LANCZOS)
 # Build one staged location using the queued map artwork. All placements use
 # a common landscape coordinate system and keep their depth from cut to cut.
 fixtures=[
  ('bathhouse_3',537,531,341,75),
  ('steam_rocks',1115,617,211,56),
  ('hot_spring_pool',965,686,324,75),
  ('onsen_lantern',712,730,122,66),
  ('wash_buckets',659,776,124,58),
  ('yuzu_basket',816,805,141,58),
 ]
 for n,x,y,w,o in sorted(fixtures,key=lambda q:q[2]):
  sh(a,x,y-9,round(w*.79),max(12,round(w*.11)),o)
  put(a,n,x,y,w,feet=True)
 return a
def frame_world(world,j):
 # Crop a 1040:1024 slice of the same path, then transform it uniformly.
 x,top,span,ww={0:(185,230,724,1019),3:(314,223,752,980),5:(236,212,726,1018)}[j]
 hh=round(ww*span/720)
 offset_y=max(0,1024-hh)
 patch=world.crop((x,offset_y,x+ww,offset_y+hh)).resize((720,span),Image.Resampling.LANCZOS)
 # Feather to matched colored headroom and caption area; keep map foreground sharp.
 sky=(190,221,239)
 ground=(246,224,192)
 last=(248,235,223)
 matte=Image.new('RGB',(1,1280))
 for yy in range(1280):
  u=min(1.,max(0.,(yy-235)/670));v=max(0.,(yy-945)/335)
  c=tuple(round((x+(y-x)*u)*(1-v)+z*v) for x,y,z in zip(sky,ground,last))
  matte.putpixel((0,yy),c)
 out=matte.resize((720,1280),Image.Resampling.BICUBIC).convert('RGBA')
 alpha=Image.new('L',(1,span));d=ImageDraw.Draw(alpha)
 for yy in range(span):
  q=min(1,yy/85,(span-yy)/72);q=q*q*(3-2*q)
  d.point((0,yy),fill=round(q*255))
 out.paste(patch,(0,top),alpha.resize(patch.size))
 return out
def make_logo(lines,font,lan):
 if lan=='ja':lines=['雪の温泉','お茶会']
 if lan=='vi':lines=['Tiệc trà','suối nước nóng','mùa tuyết']
 if lan=='id':lines=['Pesta Teh Onsen','Bersalju']
 if lan=='es':lines=['Té en las termas','nevadas']
 board=Image.new('RGBA',(900,490))
 # Preserve exact glyphs; arrange them on a very light arc without stretching.
 yloc=([153,298] if len(lines)==2 else [105,224,343])
 d0=ImageDraw.Draw(board)
 for k,(line,y) in enumerate(zip(lines,yloc)):
  sz=123 if len(lines)==2 else 103
  # Enforce optically even widths and clear room for the accent art.
  f=font(sz,line)
  while d0.textlength(line,font=f)>680:
   sz-=1;f=font(sz,line)
  mask=Image.new('L',board.size);a=ImageDraw.Draw(mask)
  widths=[a.textlength(c,font=f) for c in line]; full=sum(widths)
  x=(900-full)/2
  for c,w in zip(line,widths):
   xx=x+w/2;v=(xx-450)/max(200.,full/2)
   yy=y+12*v*v
   a.text((xx,yy),c,font=f,anchor='mm',fill=255)
   x+=w
  arr=np.asarray(mask)
  def shape(radius):
   return Image.fromarray(maximum_filter(arr,size=radius,mode='constant'))
  def fill(m,color,off=(0,0)):
   im=Image.new('RGBA',board.size,color);im.putalpha(m)
   board.alpha_composite(im,off)
  # Outline/extrusion with honey highlights, keyed to the studio logo.
  fill(shape(41),'#ffe1ab')
  fill(shape(33),'#4b2a22',(0,9))
  fill(shape(25),'#5d3328',(0,5))
  fill(shape(17),'#ad662f')
  fill(shape(9),'#ffdf80')
  pix=Image.new('RGB',(1,490))
  for yy in range(490):
   t=min(1,max(0,(yy-y+sz*.48)/(sz*.88)))
   hi=(255,250,198) if k==0 else (255,246,172)
   lo=(255,192,79) if k==0 else (247,150,54)
   pix.putpixel((0,yy),tuple(round(i+(j-i)*t) for i,j in zip(hi,lo)))
  pix=pix.resize(board.size).convert('RGBA');pix.putalpha(mask);board.alpha_composite(pix)
  highlight=Image.new('L',board.size);hd=ImageDraw.Draw(highlight)
  hd.rectangle((0,round(y-sz*.57),899,round(y-sz*.29)),fill=130)
  from PIL import ImageChops
  fill(ImageChops.multiply(mask,highlight),'#fffdf0')
 # Native village accents nest within inboard corners to read as part of the mark.
 al,at,ar,ab=board.getchannel('A').getbbox()
 put(board,'yuzu_basket',max(58,al-38),min(422,ab-18),116)
 put(board,'onsen_lantern',min(848,ar+29),max(70,at+43),93)
 dr=ImageDraw.Draw(board)
 for x,y,r in [(max(48,al-38),max(26,at-15),8),(min(855,ar+26),min(440,ab-12),10)]:
  dr.polygon([(x,y-r),(x+r*.29,y-r*.27),(x+r,y),(x+r*.29,y+r*.27),(x,y+r),(x-r*.29,y+r*.27),(x-r,y),(x-r*.29,y-r*.27)],fill='#fff4b8',outline='#b77b4d')
 return board.crop(board.getchannel('A').getbbox())
