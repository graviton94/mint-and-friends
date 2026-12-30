import json,re
R='/tmp/mint/guest/'
V,Y,J,C='visitor','yuja','jasmine','clove'
gift='u:gift'; tea='i:tea_26'; cup='i:tea_17'
# (말하는 이, 글, 무대: [(id,x,w,pose,move)], 차분)
E=[
('visitor:0','pond','선물 배달 왔어!','다음엔 꼭 같이 마시자!',[
 ('kwak','꽥! 저기 봐, 민트!\n덤불이 걸어온다!',[('kwak',.27,.44,'wave','jump'),(V,.80,.38,'walk','hop')]),
 (V,'덤불 아니고 로즈힙이야!\n선물 배달 왔어!',[('kwak',.21,.38,'idle','still'),(V,.67,.50,'gift','jump')]),
 ('bori','우리한테 온 선물이야?\n누가 보낸 거야?',[('bori',.25,.44,'idle','hop'),(V,.72,.46,'gift','still')]),
 (V,'그건 나도 몰라!\n나는 배달만 하거든.',[('bori',.22,.40,'idle','still'),(gift,.44,.17),(V,.72,.47,'happy','laugh')]),
 (V,'그럼 나 금방 갈게!\n다음 집이 기다려!',[('bori',.22,.40,'idle','still'),(gift,.46,.17),(V,.76,.45,'walk','hop')]),
 ('bori','벌써 가 버렸네.\n차라도 한잔하고 가지…',[('bori',.36,.47,'idle','look'),(gift,.67,.19)],1)]),
('visitor:1','seaside','하나 남은 선물','천천히 마셔!',[
 ('','로즈힙이 선물 가방을 안고\n꾸벅꾸벅 졸고 있어요.',[(V,.54,.52,'sleep','sleepy')]),
 ('bori','로즈힙, 괜찮아?\n가방이 아직도 묵직해 보여.',[('bori',.25,.44,'idle','look'),(V,.72,.46,'sleep','sleepy')],1),
 (V,'앗, 졸았다! 금방 갈게!\n아직 선물이 하나 남았어.',[('bori',.23,.40,'idle','still'),(V,.69,.48,'gift','jump')],1),
 (V,'그런데 받는 이름이 없어서\n매일 들고만 다녀.',[('bori',.23,.40,'idle','still'),(V,.69,.48,'gift','sad')],1),
 ('bori','그럼 오늘은 쉬었다 가!\n따뜻한 차 한잔 줄게.',[('bori',.26,.46,'wave','hop'),(tea,.50,.19),(V,.75,.42,'idle','still')]),
 (V,'나, 차 받은 건 처음이야.\n오늘은… 금방 안 갈래.',[('bori',.20,.39,'happy','still'),(tea,.43,.19),(V,.70,.49,'happy','shy')])]),
('visitor:2','starry_hill','받는 사람','초대장을 쓰자!',[
 (V,'오늘 배달은 다 끝났어!\n이제 이 선물만 남았네.',[(V,.56,.52,'gift','proud')]),
 ('dubu','하암… 상자 밑에…\n작은 글씨가 있는데…',[('dubu',.27,.47,'idle','look'),(V,.73,.45,'gift','still')],1),
 ('bori','“늘 뛰어다니는 로즈힙에게.\n잠깐 쉬어 가요. 유자가.”',[('bori',.24,.44,'idle','look'),('k:letter',.49,.20),(V,.76,.43,'idle','still')],1),
 (V,'이거, 내 선물이었어?\n내가 여태 들고 다닌 거야?',[('bori',.20,.38,'happy','still'),(V,.65,.53,'gift','jump')],1),
 (V,'예쁜 찻잔이 두 개야!\n같이 마시라는 건가 봐.',[(cup,.17,.20),(cup,.38,.20),(V,.71,.49,'happy','laugh')]),
 ('bori','그럼 유자도 부르자!\n여기서 다 같이 마시게!',[('bori',.26,.46,'wave','hop'),(cup,.50,.17),(V,.76,.44,'happy','still')])]),
('yuja:0','seaside','지금 신난 거야','같이 열어 보자!',[
 (V,'초대장 전하고 왔어!\n이쪽이 유자야!',[(Y,.27,.46,'idle','still'),(V,.72,.48,'wave','jump')]),
 (Y,'안녕, 나 유자야.\n지금 엄청 신났어.',[(Y,.54,.56,'idle','still')],1),
 ('bori','정말? 와, 다행이다!\n말해 줘서 바로 알았어.',[('bori',.25,.44,'happy','hop'),(Y,.72,.47,'idle','still')]),
 (Y,'표정이 잘 안 바뀌거든.\n그래서 말로 알려 줘.',[('bori',.22,.39,'idle','still'),(Y,.68,.51,'idle','nod')],1),
 (Y,'선물은 잔뜩 쌌는데\n여는 얼굴은 못 봤어.',[('bori',.22,.39,'idle','still'),(Y,.68,.51,'gift','look')],1),
 ('bori','그럼 여기서 보고 가!\n지금 하나 열어 볼게!',[('bori',.27,.47,'wave','jump'),(Y,.72,.46,'gift','still')])]),
('yuja:1','greenhouse','두 번 묶은 리본','세 번 묶어도 돼!',[
 (Y,'지난번 그 얼굴이\n또 보고 싶어서 왔어.',[('bori',.22,.39,'wave','still'),(Y,.68,.51,'gift','still')],1),
 ('nabi','유자, 지금 신났구나.\n리본을 두 번 묶었다냥.',[('nabi',.27,.46,'idle','look'),(Y,.72,.47,'gift','still')]),
 (Y,'…어떻게 알았어?\n아직 말 안 했는데.',[('nabi',.22,.39,'idle','still'),(Y,.68,.52,'gift','jump')],1),
 ('bori','진짜다! 기쁜 날에는\n리본도 두 번이네!',[('bori',.26,.46,'happy','hop'),(Y,.72,.47,'gift','still')]),
 ('nabi','얼굴에 안 보이면\n손을 보면 된다냥.',[('nabi',.27,.47,'happy','proud'),(Y,.72,.46,'idle','still')]),
 (Y,'그렇구나.\n나, 지금 세 번 묶고 싶어.',[('nabi',.22,.39,'happy','still'),(Y,.68,.52,'happy','sway')])]),
('yuja:2','snow_village','보낸 마음의 색','재스민을 만나 보자!',[
 ('bori','유자, 그동안 온 선물은\n다 네가 보낸 거야?',[('bori',.26,.45,'idle','look'),(gift,.49,.17),(Y,.75,.44,'idle','still')]),
 (Y,'아니, 나는 싸기만 해.\n아침마다 문 앞에 있거든.',[('bori',.22,.39,'idle','still'),(Y,.68,.51,'gift','nod')],1),
 (V,'나도 들고 뛰기만 하지!\n이름은 어디에도 없었어.',[(Y,.24,.41,'idle','still'),(V,.70,.50,'gift','jump')]),
 (Y,'대신 리본 색이 달라.\n보낸 마음마다 다르대.',[(Y,.32,.50,'idle','still'),(gift,.60,.17),(V,.82,.38,'idle','still')],1),
 ('bori','리본에 답이 있었네!\n그 리본은 누가 만들어?',[('bori',.27,.47,'happy','jump'),(gift,.50,.17),(Y,.75,.44,'idle','still')]),
 (Y,'재스민이 짜.\n나보다 훨씬 잘 알 거야.',[('bori',.22,.39,'idle','still'),(Y,.68,.52,'wave','nod')],1)]),
('jasmine:0','pond','아침 이슬 색','같이 찾아보자!',[
 (Y,'재스민을 데려왔어.\n나 지금 자랑하는 중이야.',[(Y,.30,.48,'wave','proud'),(J,.73,.46,'idle','still')],1),
 (J,'안녕하세요, 재스민이에요.\n와, 여긴 아침 이슬 색이네요!',[(J,.55,.54,'wave','hop')]),
 ('bori','아침 이슬 색이라니!\n그럼 나는 무슨 색이야?',[('bori',.27,.46,'happy','jump'),(J,.73,.47,'idle','still')]),
 (J,'민트는 방금 물 준\n새싹 색이에요.',[('bori',.22,.39,'happy','still'),(J,.68,.51,'gift','nod')]),
 ('bori','히히, 마음에 들어!\n재스민은 무슨 색이야?',[('bori',.27,.46,'happy','hop'),(J,.73,.47,'gift','still')]),
 (J,'다른 색은 잘 보이는데\n제 색은 아직 모르겠어요.',[('bori',.22,.39,'idle','still'),(J,.68,.51,'idle','shy')],1)]),
('jasmine:1','greenhouse','들켜 버린 색','다들 고마워!',[
 (J,'선물에 남아 있던 색으로\n리본을 짰어요.',[(J,.55,.54,'gift','still')]),
 (J,'이건 물결에 젖은\n파란 스카프 색이에요.',[('kwak',.24,.41,'idle','still'),(J,.70,.50,'gift','look')]),
 ('kwak','꽥! 그, 그거 나야!\n부탁 들어준 게 고마워서!',[('kwak',.29,.50,'wave','jump'),(J,.75,.44,'idle','still')]),
 (J,'이건 나뭇잎 밑에 숨긴\n도토리 색이고요.',[('dotori',.24,.41,'idle','still'),(J,.70,.50,'gift','nod')]),
 ('dotori','쉿! 비밀이야!\n앗, 말해 버렸다!',[('dotori',.29,.50,'idle','jump'),(J,.75,.44,'happy','still')]),
 (J,'모두 이 정원에서\n도움받은 친구들이었네요.',[('kwak',.18,.36,'happy','still'),('dotori',.43,.34,'happy','still'),(J,.76,.46,'happy','sway')])]),
('jasmine:2','snow_village','하나 남은 색','정말 잘 어울려!',[
 (J,'이제 새싹 색만 남았어요.\n민트도 선물을 보냈어요?',[('bori',.24,.41,'idle','still'),(J,.70,.50,'gift','look')]),
 ('bori','응, 첫 꽃이 핀 날에!\n그런데 아직 안 왔어.',[('bori',.28,.47,'idle','sad'),(J,.74,.45,'idle','still')],1),
 ('bori','지나가던 배달부한테\n맡겼는데, 아주 느렸거든.',[('bori',.28,.47,'idle','look'),(J,.74,.45,'idle','still')],1),
 (J,'그럼 리본을 짜 둘게요.\n도착하면 바로 묶게요.',[('bori',.22,.39,'idle','still'),(J,.68,.51,'gift','nod')]),
 ('bori','고마워! 아, 알았다!\n재스민은 저녁 창문 색이야!',[('bori',.27,.47,'wave','jump'),(J,.73,.46,'idle','still')]),
 (J,'저녁 창문 색…\n처음 생긴 제 색이에요.',[('bori',.22,.39,'happy','still'),(J,.68,.52,'happy','shy')])]),
('clove:0','seaside','제일 느린 배달부','먼 길 고생했어!',[
 (C,'배달 왔다네.\n조금 늦었지?',[(C,.55,.54,'gift','still')]),
 (V,'조금? 이 상자,\n끈까지 다 낡았는데!',[(V,.29,.50,'idle','jump'),(C,.75,.46,'gift','still')]),
 (C,'오는 길에 말이지,\n꽃이 지고 또 피었다네.',[(V,.22,.42,'idle','still'),(C,.69,.51,'gift','nod')]),
 ('bori','드디어 왔다!\n못 오는 줄 알았어!',[('bori',.27,.47,'happy','jump'),(C,.73,.47,'gift','still')]),
 (C,'너무 늦어서 아무도\n안 기다릴까 걱정했다네.',[('bori',.22,.39,'idle','still'),(C,.69,.51,'idle','shy')],1),
 ('bori','매일매일 기다렸어!\n차부터 같이 마시자!',[('bori',.26,.46,'wave','hop'),(tea,.49,.18),(C,.75,.45,'happy','still')])]),
('clove:1','pond','느린 길, 빠른 길','또 같이 걷자!',[
 (V,'클로브, 나는 그 길을\n하루면 다녀와!',[(V,.32,.52,'wave','jump'),(C,.77,.43,'idle','still')]),
 (C,'그럼 그 길에 핀\n종소리 나는 꽃도 봤는가?',[(V,.24,.44,'idle','still'),(C,.71,.50,'idle','look')]),
 (V,'꽃? 무슨 꽃?\n뛰느라 하나도 못 봤어.',[(V,.32,.52,'idle','look'),(C,.77,.43,'idle','still')],1),
 (C,'그럼 저 앞까지만\n같이 걸어 보겠나?',[(V,.24,.44,'idle','still'),(C,.71,.50,'wave','nod')]),
 (V,'어? 여기 꽃이 있어!\n매일 지났는데 처음 봐!',[('i:flower_06',.15,.18),(V,.45,.50,'happy','jump'),(C,.82,.40,'walk','still')]),
 (C,'나도 덕분에 오늘은\n조금 빨리 걸었다네.',[(V,.25,.43,'walk','hop'),(C,.71,.51,'walk','hop')])]),
('clove:2','yard','첫 꽃이 핀 날','찻잔을 들자!',[
 (J,'새싹 색 리본도 가져왔어요.\n이제 열어 봐요!',[(J,.29,.48,'gift','hop'),(C,.74,.47,'gift','still')]),
 (C,'받는 이는 이렇다네.\n“첫 꽃을 피운 사람에게.”',[(C,.55,.54,'gift','nod')]),
 ('bori','그거, 너야!\n내가 첫날에 보냈어!',[('bori',.29,.49,'wave','jump'),(C,.75,.45,'gift','still')]),
 ('','상자 안에는 곱게 간직한\n첫 꽃이 들어 있어요.',[('i:flower_06',.5,.34)]),
 ('bori','우리가 처음 만난 날을\n오래 기억하고 싶었거든.',[('bori',.40,.49,'happy','shy'),('i:flower_06',.69,.19)]),
 (Y,'여는 얼굴, 잘 봤어.\n나 지금 제일 크게 웃는 중.',[(Y,.32,.50,'happy','sway'),(J,.78,.42,'happy','still')],1),
 (V,'다들 차 마시고 가자!\n나도 오늘은 금방 안 가!',[(Y,.14,.32,'happy','still'),(V,.40,.40,'happy','jump'),(C,.67,.34,'happy','still'),(J,.88,.32,'happy','still')])]),
]
out="import 'story_talk.dart';\n\nconst String _g = TalkScene.garden;\nfinal List<TalkScene> guestScenes = [\n"; T={}
for key,area,t,go,ls in E:
    pre='guest.'+key.replace(':','.'); T[pre+'.t']=t; T[pre+'.go']=go
    calm=[i for i,l in enumerate(ls) if len(l)>3]
    out+=f"  const TalkScene(key: 'guest:{key}', prefix: '{pre}', goKey: '{pre}.go', picture: _g, area: '{area}', focus: {{}},\n    speakers: {[l[0] for l in ls]}, camera: {[.40]*len(ls)}, calm: {{{', '.join(map(str,calm))}}},\n    stage: [\n"
    for i,l in enumerate(ls):
        T[f'{pre}.{i}']=l[1]; out+='      ['
        for it in l[2]:
            if ':' in it[0]: out+=f"StageItem('{it[0]}', {it[1]}, .75, {it[2]}), "
            else: out+=f"StageItem('{it[0]}', {it[1]}, .73, {it[2]}, pose: '{it[3]}', move: StageMove.{it[4]}), "
        out+='],\n'
    out+='    ],\n  ),\n'
out+='];\n'; open(R+'lib/ui/guest_scenes.dart','w').write(out)
T.update({'friend.visitor.name':'로즈힙','friend.yuja.name':'유자','friend.jasmine.name':'재스민','friend.clove.name':'클로브',
 'guest.gift':'{name}의 선물','guest.say.visitor':'금방 갈게!\n이건 네 거야!','guest.say.yuja':'리본, 두 번 묶었어.\n무슨 뜻인지 알지?','guest.say.jasmine':'오늘 선물은 노을에 구운\n복숭아 색이에요.','guest.say.clove':'오는 길에 말이지,\n이게 딱 어울리겠더군.','guest.bye.visitor':'잘 받았지?\n그럼 나 금방 갈게!','guest.bye.yuja':'여는 얼굴, 잘 봤어.\n나 지금 웃는 중이야.','guest.bye.jasmine':'웃는 얼굴이\n아침 햇살 색이에요.','guest.bye.clove':'마음에 든다니 다행일세.\n또 천천히 오겠네.','guest.open.visitor':'이번엔 제대로 줄게!\n천천히 열어 봐!','guest.open.jasmine':'제일 잘 어울리는\n리본으로 묶었어요.','guest.open.clove':'기다려 준 덕분에\n무사히 왔다네.','guest.open.yuja':'천천히 열어 줘.\n나, 다 보고 있을게.'})
for l in 'ko en ja es id vi de tr'.split():
    p=R+f'assets/i18n/{l}.json'; d=json.load(open(p)); d={k:v for k,v in d.items() if not k.startswith('guest.')}; d.update(T); json.dump(d,open(p,'w'),ensure_ascii=False,indent=1)
L=[(k,x) for k,v in T.items() if k.startswith('guest.') for x in v.split('\n')]
print('긴 줄',[(k,x,len(x)) for k,x in L if len(x)>18]); print(len(E),sum(len(e[4]) for e in E))
json.dump([(e[0],e[2],e[3],[(l[0],l[1]) for l in e[4]]) for e in E],open('/tmp/mint/guest_script.json','w'),ensure_ascii=False)
