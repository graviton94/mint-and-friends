# 한국어 대사 → 키 json (번역 · 반입용): python3 tool/trip_lines/export.py
import os,sys,json
sys.path.insert(0,os.path.dirname(__file__))
from lines_ko import *
out={}
for f,*_ in F:
    for i,a in enumerate(A):
        for j in (0,1): out[f'trip.d.{f}.{a}.{j}']=D[f][i][j]
    for s,t in zip(SIT,S[f]): out[f'trip.s.{f}.{s}']=t
    for o,t in O[f].items(): out[f'trip.o.{f}.{o}']=t
json.dump(out,open(os.path.join(os.path.dirname(__file__),'ko.json'),'w'),ensure_ascii=False,indent=1)
print(len(out))
