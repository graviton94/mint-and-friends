// 유형별 장면. B = 조작기(bot.js), b = 뒷단, ch(이름) = 타임코드 표시, T(분) = 처음부터 그 분까지 남은 초
const start = async (b, B, ch) => {
  ch('시작 화면'); await b.sleep(3000);
  for (let i = 0; i < 20; i++) { const u = await B.ui(); if (B.find(u, /게스트로 시작/).length) break; if (u.some(e => e.h > 560)) await b.tap(196, 400); await b.sleep(2500); }
  await B.tapText(/^한국어$/, 1500); await B.tapText(/게스트로 시작/, 4000);
};
const look = async (b, B, ch, n) => { ch(n); await b.sleep(3200); };
exports.trial = { save: 'event1', run: async (b, B, ch) => { await start(b, B, ch); ch('들어오기'); await B.settle(14); ch('플레이'); await B.play(150); } };

exports.first = { run: async (b, B, ch, T) => {
  await start(b, B, ch); await B.settle(12); ch('처음 안내와 첫 정원');
  await B.play(T(7)); await B.upgrade(3); ch('이어서 플레이'); await B.play(T(11)); await B.upgrade(4);
  await B.inbox(/^업적/, '업적 보상'); ch('이어서 플레이'); await B.play(T(16)); await B.close();
  await b.tap(353, B.g.gy - 3); await look(b, B, ch, '정원 크게 보기'); await B.close();
} };

exports.daily = { save: 'daily', run: async (b, B, ch, T) => {
  await start(b, B, ch); ch('모아 둔 코인 · 출석 · 새해 선물'); await B.settle(25);
  await B.inbox(/^쪽지/, '쪽지 선물'); await B.inbox(/^업적/, '업적 보상');
  await B.own(); ch('합치기와 부탁'); await B.play(T(5), { decor: false });
  ch('부탁 바꾸기: 더 쉽게!'); await B.swap(/^더 쉽게!/, 'max'); ch('바뀐 부탁 들어주기'); await B.play(T(8));
  ch('부탁 바꾸기: 더 많이!'); await B.swap(/^더 많이!/, 'max'); ch('더 많은 별 받기'); await B.play(T(12));
  await B.upgrade(4); ch('이어서 플레이'); await B.play(T(14)); await B.close();
  await b.tap(353, B.g.gy - 3); await look(b, B, ch, '정원 크게 보기'); if (await B.tapText(/^자랑하기/, 4000)) await look(b, B, ch, '자랑하기 창'); await B.close();
} };

const eventSheet = async (b, B, ch) => {
  await B.close(); await b.tap(314, B.g.ty); await b.sleep(2200); if (!await B.tapText(/^이벤트 보상/, 3200)) return B.close();
  if (await B.tapText(/^오늘$/, 1500)) await look(b, B, ch, '이벤트 창: 오늘 할 일');
  for (let i = 0; i < 2; i++) { const c = B.find(await B.ui(), /^받기$/, true).filter(e => e.cy > 230 && e.cy < 680)[0]; if (!c) break; await B.tapOn(c, 'claim'); await b.sleep(3000); const g = B.find(await B.ui(), /^(확인|좋아.*)$/, true)[0]; if (g) { await B.tapOn(g); await b.sleep(1500); } }
  if (await B.tapText(/^보상$/, 1500)) { await look(b, B, ch, '이벤트 창: 무료 · 패스 보상'); await B.scroll(260); await b.sleep(1500); }
  if (await B.tapText(/^패스$/, 1500)) await look(b, B, ch, '이벤트 창: 패스(유료)');
  await B.close();
};
exports.event1 = { save: 'event1', run: async (b, B, ch, T) => {
  await start(b, B, ch); ch('모아 둔 코인 · 출석'); await B.settle(40); ch('온천 정원 첫 화면');
  await B.play(T(6)); await eventSheet(b, B, ch); ch('온천 정원 꾸미기'); await B.play(T(11)); await B.upgrade(4);
  ch('온천 정원 꾸미기'); await B.play(T(16)); await eventSheet(b, B, ch); await b.tap(353, B.g.gy - 3); await look(b, B, ch, '온천 정원 크게 보기'); await B.close();
} };
exports.event2 = { save: 'event2', time: '2027-01-04T09:30:00+09:00', run: async (b, B, ch, T) => {
  await start(b, B, ch); ch('모아 둔 코인 · 출석'); await B.settle(25); await B.inbox(/^업적/, '업적 보상'); ch('온천 정원 마무리 꾸미기');
  await B.play(T(5)); await eventSheet(b, B, ch); ch('온천 정원 마무리 꾸미기'); await B.play(T(9));
  await eventSheet(b, B, ch); await b.tap(353, B.g.gy - 3); await look(b, B, ch, '온천 정원 크게 보기'); await B.close();
} };

exports.long = { save: 'long', run: async (b, B, ch, T) => {
  await start(b, B, ch); ch('모아 둔 코인 · 출석'); await B.settle(30); await B.close();
  ch('정원 둘러보기'); for (let i = 0; i < 6; i++) { await b.tap(47, B.g.gy); await b.sleep(3600); } for (let i = 0; i < 6; i++) { await b.tap(214, B.g.gy); await b.sleep(900); }
  await B.own(); ch('높은 단계 합치기와 부탁'); await B.play(T(6), { decor: false });
  if (await B.menu(/^친구 여행/)) { await b.sleep(1500); await B.tapText(/^좋아!$/, 2500); await look(b, B, ch, '친구 여행: 돌아온 친구'); for (let i = 0; i < 3; i++) { if (!await B.tapText(/돌아왔어요/, 3500)) break; for (let k = 0; k < 6; k++) { const g = B.find(await B.ui(), /^(확인|받기|좋아.*|고마워!?|선물 받기)$/, true)[0]; if (!g) break; await b.sleep(1500); await B.tapOn(g, 'ok'); await b.sleep(2200); } } if (await B.tapText(/^여행 수첩/, 3000)) await look(b, B, ch, '여행 수첩'); await B.close(); }
  if (await B.menu(/^도감/)) { await look(b, B, ch, '도감'); if (await B.tapText(/사진 카드/, 3000)) { await look(b, B, ch, '사진 카드'); await B.scroll(300); } await B.close(); }
  if (await B.menu(/^화면 꾸미기/)) { await look(b, B, ch, '화면 꾸미기: 배경 · 보드'); if (await B.tapText(/^쓰기$/, 3500)) await b.sleep(1500); if (await B.tapText(/^아이콘 테두리/, 2500)) { await look(b, B, ch, '화면 꾸미기: 테두리'); await B.tapText(/^쓰기$/, 3000); } await B.close(); await look(b, B, ch, '바뀐 화면'); }
  if (await B.menu(/^옷장/)) { await look(b, B, ch, '옷장'); if (await B.tapText(/^친구 사진관/, 3500)) { await look(b, B, ch, '친구 사진관'); if (await B.tapText(/^찰칵/, 4500)) await look(b, B, ch, '사진 찍기'); } await B.close(); }
  if (await B.menu(/^정원사의 일기/)) { await look(b, B, ch, '정원사의 일기'); await B.close(); }
  ch('이어서 플레이'); await B.play(T(13), { decor: false });
  if (await B.menu(/^강화/)) { await look(b, B, ch, '강화'); if (await B.tapText(/^정원 재단장/, 3500)) await look(b, B, ch, '정원 재단장 창'); await B.close(); }
  ch('이어서 플레이'); await B.play(T(16), { decor: false }); await B.close(); await b.tap(353, B.g.gy - 3); await look(b, B, ch, '정원 크게 보기'); if (await B.tapText(/^자랑하기/, 4000)) await look(b, B, ch, '자랑하기 창'); await B.close();
} };

// 기능별(feat.js): 홈 화면까지는 찍지 않고 들어간 다음부터 찍는다
exports.feat = name => { const F = require('./feat'), [save, run, time, self] = F.S[name]; return { save, time, wait: true, run: async (b, B, ch) => {
  const quiet = () => { }; if (save) { await start(b, B, quiet); const c = B.ch; B.ch = quiet; await B.settle(30); await b.sleep(3500); await B.settle(20); await B.close(); B.ch = c; B.seen = new Set(['첫 합치기', '첫 장식 고르기', '졸업 정원 꾸미기']); }
  if (!self && b.begin) await b.begin(); await run(b, B, ch, F.kit(b, B, ch)); await b.sleep(1200); } }; };
