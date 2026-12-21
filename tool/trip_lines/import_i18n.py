# 번역된 여행 대사를 assets/i18n/<lang>.json 에 넣는다: python3 tool/trip_lines/import_i18n.py [lang...]
# 기존 trip.d/s/o 키는 지우고, 마지막 trip.* 키 뒤에 ko.json 순서대로 넣는다.
import json,os,sys,collections
H=os.path.dirname(os.path.abspath(__file__))
R=os.path.join(H,'..','..')
order=list(json.load(open(os.path.join(H,'ko.json'))).keys())
langs=sys.argv[1:] or ['ko','en','ja','es','vi','id']
for l in langs:
    src=json.load(open(os.path.join(H,f'{l}.json')))
    if l=='ko':  # 한국어는 붙어야 할 낱말 사이를 줄바꿈 없는 빈칸으로 (glue_ko.py)
        sys.path.insert(0,H); from glue_ko import glue
        src={k:glue(v) for k,v in src.items()}
    assert list(src.keys())==order,(l,'키가 ko.json 과 다름')
    for k in order:
        assert ('{place}' in src[k])==('{place}' in json.load(open(os.path.join(H,'ko.json')))[k]),(l,k)
        assert '\n' not in src[k],(l,k)
    p=os.path.join(R,'assets','i18n',f'{l}.json')
    d=json.load(open(p),object_pairs_hook=collections.OrderedDict)
    items=[(k,v) for k,v in d.items() if not k.startswith(('trip.d.','trip.s.','trip.o.'))]
    last=max(i for i,(k,_) in enumerate(items) if k.startswith('trip.'))
    new=items[:last+1]+[(k,src[k]) for k in order]+items[last+1:]
    open(p,'w').write(json.dumps(collections.OrderedDict(new),ensure_ascii=False,indent=2)+'\n')
    print(l,len(order))
