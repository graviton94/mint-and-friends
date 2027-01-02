// 유형별 장면. B = 조작기(bot.js), b = 뒷단, ch(이름) = 타임코드 표시
const start = async (b, B, ch) => {
  ch('시작 화면'); await b.sleep(3000);
  for (let i = 0; i < 20; i++) { const u = await B.ui(); if (B.find(u, /게스트로 시작/).length) break; if (B.find(u, /화면을 눌러|Tap/i).length) await b.tap(196, 400); await b.sleep(2500); }
  await B.tapText(/^한국어$/, 1500); await B.tapText(/게스트로 시작/, 4000);
};
exports.trial = { save: 'event1', run: async (b, B, ch) => { await start(b, B, ch); ch('들어오기'); await B.settle(14); ch('플레이'); await B.play(60); } };
exports.start = start;
