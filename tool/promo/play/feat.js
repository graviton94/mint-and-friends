// 기능별 장면 (한 편에 기능 하나). go(글자, 기다림) = 글자를 누르고 보기, 못 찾으면 기록만 남기고 넘어간다.
const kit = (b, B, ch) => {
  const K = {
    see: async (name, ms = 2600) => { ch(name); await b.sleep(ms); },
    go: async (re, name, ms = 2600, last) => { const ok = await B.tapText(re, 2200, last); if (ok && name) await K.see(name, ms); return ok; },
    menu: async (re, name, ms = 2600) => { await B.close(); const ok = await B.menu(re, 2600); if (ok) await K.see(name, ms); return ok; },
    inbox: async (re, name, ms = 2600) => { await B.close(); await b.tap(314, B.g.ty); await b.sleep(2000); const ok = await B.tapText(re, 2600); if (ok) await K.see(name, ms); return ok; },
    // 가게 · 강화처럼 긴 창을 천천히 내려 본다
    roll: async (n, dy = 330, ms = 1500) => { for (let i = 0; i < n; i++) { await B.scroll(dy); await b.sleep(ms); } },
    x: async () => { const c = B.find(await B.ui(), /^닫기$/, true).pop(); if (c) await B.tapOn(c, 'x'); else await B.back(); await b.sleep(1500); },
    big: async (name, ms = 3500) => { await B.close(); await b.tap(353, B.g.gy - 3); await b.sleep(1500); await K.see(name, ms); },
    // 창이 이어 뜨면 차례로 읽고 누른다
    follow: async (n, re) => { for (let i = 0; i < n; i++) { const g = B.find(await B.ui(), re, true)[0]; if (!g) return i; await b.sleep(1400); await B.tapOn(g, 'follow'); await b.sleep(2600); } },
    shop: async (tab, name, ms = 2600) => { await B.close(); await b.tap(312, 653); await b.sleep(2400); if (tab) await B.tapText(tab, 2400); await K.see(name, ms); },
    // 설정에서 말 바꾸기 (메뉴 글자가 나라마다 달라서 자리로 누른다)
    lang: async name => { await b.tap(362, B.g.ty); await b.sleep(1800); const m = (await B.ui()).filter(e => e.b && e.t && e.h > 80 && e.w < 130).pop(); if (!m) return; await B.tapOn(m, 'settings'); await b.sleep(2200);
      await b.drag(196, 560, 196, 330, 500); await b.sleep(900); const at = async () => B.find(await B.ui(), new RegExp('^' + name + '$'), true)[0]; let l = await at(); for (let i = 0; i < 3 && l && l.cy > 620; i++) { await b.drag(196, 560, 196, 400, 400); await b.sleep(900); l = await at(); } if (l) await B.tapOn(l, 'lang'); await b.sleep(1800); await b.tap(359, 123); await b.sleep(1500); },
  };
  return K;
};
const road = (B) => u => { const p = B.find(u, /^길 놓기$/, true)[0], st = B.find(u, /여기 조금 더/, true)[0]; if (!p || !st) return; const q = u.map(e => e.t.match(/^(\d+)\/(\d+)$/)).find(Boolean); return q && +q[1] >= +q[2] ? p : st; };
const S = {};
S.merge = ['daily', async (b, B, ch, K) => { await B.own(); ch('합치기'); await B.play(70, { decor: false }); ch('칸을 눌러 보기'); await b.tap(77, 385); await b.sleep(3200); await b.tap(196, 690); await b.sleep(900);
  ch('이어서 합치기'); await B.play(70, { decor: false }); }];
S.swap = ['daily', async (b, B, ch) => { await B.own(); ch('부탁 들어주기'); await B.play(35, { decor: false }); ch('더 쉽게!'); await B.swap(/^더 쉽게!/, 'max'); ch('바뀐 부탁 들어주기'); await B.play(50, { decor: false });
  ch('더 많이!'); await B.swap(/^더 많이!/, 'max'); ch('더 많은 별 받기'); await B.play(70, { decor: false }); }];
S.decor = ['finish', async (b, B, ch, K) => { B.prefer = road(B); await B.own(); await K.big('꾸미기 전 정원'); await B.close(); ch('꾸미기 창'); await b.tap(80, 653); await b.sleep(3000); if (await K.go(/^디자인/, '디자인 고르기', 3200)) { await K.roll(1, 300); await K.x(); }
  await B.close(); ch('랜드마크 세우기'); await b.tap(80, 653); await b.sleep(2800); await K.roll(3, 380, 500); { const c = (await B.ui()).filter(e => e.b && /^\d+$/.test(e.t) && e.cy > 200 && e.cy < 690).pop(); if (c) await B.tapOn(c, 'landmark'); } await b.sleep(3000); ch('정원 완성'); await B.settle(30); await B.play(60); await B.close(); await K.big('완성한 정원 크게 보기'); await B.close(); }, '2027-01-04T21:00:00+09:00'];
S.garden2 = ['finish2', async (b, B, ch, K) => { B.prefer = road(B); await B.own(); await K.big('지금 정원'); await B.close(); ch('새 정원으로 길 놓기'); await b.tap(80, 653); await b.sleep(3500); await K.go(/^길 놓기/, '새 정원 열기', 3000); await B.settle(40); ch('새 정원 꾸미기'); await B.play(110); await K.big('새 정원 크게 보기'); await B.close(); }, '2027-01-04T21:00:00+09:00'];
S.upgrade = ['daily', async (b, B, ch, K) => { await B.own(); await K.menu(/^강화/, '강화 창'); for (let i = 0; i < 5; i++) { const s = await b.state(); const c = (await B.ui()).filter(e => e.b && e.cx > 280 && e.w < 120 && e.h < 60 && e.cy > 230 && e.cy < 670 && B.num(e.t.split('/').pop()) <= s.coins * .5)[i % 3]; if (c) { await B.tapOn(c, 'up'); await b.sleep(1300); } }
  await K.roll(3, 330, 1700); await B.close(); ch('강화한 뒤'); await B.play(25, { decor: false }); }];
S.landmark = ['long', async (b, B, ch, K) => { await K.menu(/^강화/, '강화: 오래 키운 정원'); await K.roll(3, 420, 900); ch('정원 랜드마크 강화'); const c = (await B.ui()).filter(e => e.b && e.cx > 280 && e.w < 120 && e.h < 60 && e.cy > 180 && e.cy < 680); for (const e of c.slice(0, 3)) { await B.tapOn(e, 'lm'); await b.sleep(2600); await B.follow?.(1); } await K.roll(1, 300); await B.close(); await B.settle(8); }];
S.renew = ['renew', async (b, B, ch, K) => { await B.own(); await K.big('재단장 전 정원'); await B.close(); ch('정원을 다 가꿨을 때'); await b.tap(80, 653); await b.sleep(4200);
  await K.go(/^재단장하기$/, '정원 재단장 창', 4500); await K.go(/^재단장하기/, '재단장 확인', 3500, true); await K.go(/^재단장하기$/, '졸업 파티', 6500); await K.go(/^카드 열어 보기/, '졸업 선물 카드', 2500); await b.tap(196, 350); await b.sleep(4500); await K.go(/^받기$/, '2번째 정원', 4500);
  await K.go(/심으러 가기/, '황금 씨앗 강화', 3500); await B.scroll(180); await b.sleep(800); for (const n of ['6', '4']) { const c = B.find(await B.ui(), new RegExp('^' + n + '$'), true).filter(e => e.cx > 280 && e.cy > 200 && e.cy < 670)[0]; if (c) { await B.tapOn(c, 'seed'); await b.sleep(3000); } if (n === '6') await K.roll(3, 360, 700); }
  await B.close(); await B.settle(20); ch('다시 가꾸기'); await B.play(80); }, '2027-01-05T08:20:00+09:00'];
S.friends = ['long', async (b, B, ch, K) => { await K.menu(/^도감/, '도감'); await K.go(/^친구들/, '친구들 열한 마리', 3000); await K.roll(1, 260); await B.scroll(-300); if (await K.go(/^민트/, '민트 옷장 · 친구 화면', 3000)) await K.x(); await B.close();
  await b.tap(47, B.g.gy); await b.sleep(2500); ch('정원의 친구 눌러 보기'); for (const [x, y] of [[90, 235], [196, 225], [300, 235], [130, 205], [260, 205]]) { await b.tap(x, y); await b.sleep(2400); } await B.close(); }];
S.wardrobe = ['long', async (b, B, ch, K) => { await K.menu(/^옷장/, '옷장'); await K.go(/^민트$/, '민트의 옷', 2600); if (await K.go(/^입히기$/, '옷 갈아입기', 2600)) await B.scroll(200); await K.x(); await K.go(/^바질$/, '바질의 옷', 2400); await K.go(/^입히기$/, '옷 갈아입기', 2200); await K.x(); await K.go(/^친구 사진관/, '친구 사진관', 3000); await K.go(/^친구$/, '친구 고르기', 2000); await K.go(/^옷$/, '옷 고르기', 2000); await K.go(/^자세$/, '자세 고르기', 2000); await K.go(/^배경$/, '배경 고르기', 2000); await K.go(/^찰칵/, '찰칵!', 7000); await B.close(); ch('갈아입은 친구들'); await b.sleep(6000); }];
S.theme = ['long', async (b, B, ch, K) => { for (const i of [0, 1, 2]) { await K.menu(/^화면 꾸미기/, '화면 꾸미기: 배경 · 보드', 1800); const c = B.find(await B.ui(), /^쓰기$/, true).filter(e => e.cy > 230 && e.cy < 660); if (c[i]) { await B.tapOn(c[i], 'theme'); await b.sleep(1600); } await B.close(); ch('바뀐 화면'); await B.play(16, { decor: false }); }
  await K.menu(/^화면 꾸미기/, '화면 꾸미기', 1500); await K.go(/^아이콘 테두리/, '아이콘 테두리', 2200); await K.go(/^쓰기$/, '테두리 바꾸기', 2200); await B.close(); ch('바뀐 테두리'); await B.play(15, { decor: false }); }];
S.diary = ['long', async (b, B, ch, K) => { await K.menu(/^정원사의 일기/, '정원사의 일기', 2600); await K.go(/^2\//, '일기 읽기', 6000); await K.follow(2, /^(다음|확인)$/); await K.x(); await B.close(); await K.menu(/^정원사의 일기/, '정원사의 일기', 1500); await K.go(/^유자의 이야기/, '깜짝 손님 이야기 다시 보기', 2500); await B.settle(30); await B.close(); }];
S.energy = ['daily', async (b, B, ch) => { await B.own(); ch('에너지가 없을 때'); await b.tap(196, 653); await b.sleep(1200); await b.tap(196, 653); await b.sleep(3500); await B.close(); ch('다이아로 채우고 이어 하기'); await B.play(70, { decor: false }); }, '2026-12-30T21:14:00+09:00'];
S.cards = ['long', async (b, B, ch, K) => { await K.menu(/^도감/, '도감', 2600); await K.go(/사진 카드/, '사진 카드', 2600); await b.tap(72, 438); await b.sleep(2600); ch('카드 크게 보기'); await b.sleep(3000); await K.x(); await K.go(/^무지개$/, '무지개 카드', 2400); await K.go(/^황금$/, '황금 카드', 2400); await K.go(/^전체$/, '전체 카드', 1500); await K.roll(2, 360, 1000); await B.close();
  await K.menu(/^도감/, '도감', 1500); await K.roll(1, 330); await K.go(/^꽃\//, '꽃 도감', 3000); await K.roll(1, 300); await K.x(); await B.scroll(-500); await K.go(/^계절 장식/, '계절 장식', 2800); await B.close(); }];
S.boost = ['daily', async (b, B, ch, K) => { await B.own(); await K.menu(/^부스트/, '부스트 창', 3200); const c = B.find(await B.ui(), /30분 켜기$/); if (c[0]) { await B.tapOn(c[0], 'boost'); await b.sleep(2200); await B.gem(); } await B.close(); ch('코인 2배로 플레이'); await B.play(45, { decor: false }); }];
S.shop = ['daily', async (b, B, ch, K) => { await K.shop(null, '상점: 추천 (유료 상품)', 3000); await K.roll(3, 380, 1500); await K.go(/^시장$/, '오늘의 시장 (무료 · 코인 · 다이아)', 3000); await K.go(/^받기$/, '무료 물건 받기', 2600); await K.go(/^다이아$/, '다이아 (유료)', 2600); await K.go(/^옷$/, '옷 가게', 3000); await K.go(/^아이템$/, '아이템', 2600); await K.roll(1, 300); await B.close(); }];
S.gifts = ['daily', async (b, B, ch, K) => { await K.inbox(/^쪽지/, '쪽지', 2200); await K.go(/^모두 받기/, '선물 모두 받기', 3000); await K.follow(2, /^(확인|좋아.*|받기)$/); await B.close(); await K.inbox(/^출석/, '출석 선물', 3000); await K.go(/^부탁 도장/, '부탁 도장', 2600); await K.x(); await B.close(); await K.inbox(/^업적/, '업적', 2200); await K.go(/^모두 받기|^받기$/, '업적 보상 받기', 3000); await K.follow(2, /^(확인|좋아.*)$/); for (const t of ['합치기', '친구', '정원', '추억']) await K.go(new RegExp('^' + t + '$'), '업적: ' + t, 1900); await B.close(); }];
S.event = ['event1', async (b, B, ch, K) => { await K.inbox(/^이벤트 보상/, '이벤트 창', 2400); await K.go(/^오늘$/, '오늘 할 일', 3000); await K.follow(1, /^받기$/); await K.follow(1, /^(확인|좋아.*)$/); await K.go(/^보상$/, '무료 보상과 패스 보상', 2800); await K.go(/더 보기/, '남은 보상', 2000); await K.roll(2, 330, 1400); await K.go(/^패스$/, '이벤트 패스 (유료)', 3200); await B.close(); ch('온천 정원'); await B.play(60); await K.big('온천 정원 크게 보기'); await B.close(); }];
S.trip = ['long', async (b, B, ch, K) => { await K.menu(/^친구 여행/, '친구 여행', 2600); await K.go(/^좋아!$/, '친구 여행 창', 2600);
  for (let i = 0; i < 3; i++) { if (!await K.go(/돌아왔어요!$/, '돌아온 친구', 2400)) break; await b.tap(196, 430); await b.sleep(3200); ch('가방 속 선물'); await b.sleep(1800);
    if (i === 2) { await K.go(/^받고 다른 친구/, '여행 보낼 친구 고르기', 3200); await K.follow(4, /^(.*보내기|출발.*|잘 다녀와.*|확인|좋아.*)$/); } else await K.follow(3, /^(받기|확인|좋아.*|고마워!?)$/); }
  ch('여행 창'); await b.sleep(2500); await K.go(/여행 수첩/, '여행 수첩', 3200); await K.roll(1, 300); await B.close(); }];
S.guest = ['guest', async (b, B, ch, K) => { await B.own(); let v;
  for (let i = 0; i < 45 && !v; i++) { await B.play(10, { decor: false }); v = (await B.visitor())[0]; } if (!v) return ch('손님이 안 옴');
  await B.close(); if (b.begin) await b.begin(); ch('깜짝 손님이 왔어요'); await b.sleep(4500); for (let i = 0; i < 6; i++) { v = (await B.visitor())[0]; if (!v) break; await B.tapOn(v, 'guest'); await b.sleep(2600); if (!B.home(await B.ui())) break; }
  ch('손님의 이야기와 선물'); await B.settle(30); ch('손님이 다녀간 뒤'); await B.play(25, { decor: false }); }, '2027-01-05T09:30:00+09:00', true];
S.lang = ['daily', async (b, B, ch, K) => { await B.own(); for (const [l, n] of [['English', '영어'], ['日本語', '일본어'], ['Español', '스페인어'], ['Bahasa Indonesia', '인도네시아어'], ['Tiếng Việt', '베트남어'], ['Deutsch', '독일어'], ['Türkçe', '터키어'], ['한국어', '한국어']]) { await K.lang(l); ch('언어: ' + n); await b.sleep(4200); } }];
S.comeback = ['daily', async (b, B, ch, K) => { ch('오랜만에 돌아온 유저'); await B.settle(45); ch('다시 플레이'); await B.play(60); }, '2027-01-08T19:30:00+09:00'];
S.gardens = ['long', async (b, B, ch, K) => { await B.close(); for (let i = 0; i < 8; i++) { await b.tap(47, B.g.gy); await b.sleep(700); } const n = ['햇살 텃밭', '반짝 연못', '유리 온실', '별빛 언덕', '바닷가 정원', '눈꽃 마을', '과수원']; for (let i = 0; i < 7; i++) { await K.big('정원 크게 보기 ' + (i + 1), 8000); await B.close(); await b.tap(214, B.g.gy); await b.sleep(1800); } }];
S.graduate = ['long', async (b, B, ch, K) => { await K.menu(/^졸업 정원/, '졸업 정원', 3000); for (const t of ['등불', '캠핑 텐트', '등대']) { await K.go(new RegExp('^' + t + '$'), '장식 고르기: ' + t, 1200); await b.tap(130 + 50 * (t.length % 3), 200); await b.sleep(1800); } await K.go(/^랜드마크$/, '랜드마크 고르기', 2000); await K.go(/^배경$/, '배경 고르기', 2500); await B.close(); await K.big('졸업 정원 크게 보기'); await B.close(); }];
S.starter = [null, async (b, B, ch, K) => { ch('첫 안내'); await B.play(170); }];
module.exports = { S, kit };
