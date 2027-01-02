// node film_run.js 장면 출력폴더 [가로=1080] [최대 분] : 장면 하나를 끊지 않고 찍는다 (웹으로 만든 앱이 URL 에 떠 있어야 한다)
const fs = require('fs'), path = require('path');
(async () => {
  const [, , name, out, w = '1080', max = '20'] = process.argv; fs.mkdirSync(out, { recursive: true }); const all = require('./scenes'), sc = all[name] || all.feat(name); const began = Date.now();
  const b = await require('./film').open(sc.save ? fs.readFileSync(path.join(__dirname, 'saves', sc.save + '.json'), 'utf8') : null, out, sc.time || '2027-01-03T09:30:00+09:00', { width: +w, wait: !!sc.wait });
  const mm = s => `${String(s / 60 | 0).padStart(2, '0')}:${(s % 60).toFixed(1).padStart(4, '0')}`; class Stop extends Error { }
  const log = m => { const l = `${mm(b.sec())} ${m}`; fs.appendFileSync(out + '/log.txt', l + '\n'); if (b.sec() > max * 60) throw new Stop(); };
  const ch = m => { log('## ' + m); fs.appendFileSync(out + '/timecodes.txt', `${mm(b.sec())}\t${m}\n`); return b.shot(m.replace(/[^\w가-힣]+/g, '_')); };
  const B = require('./bot')(b, log); B._vnow = b.now; B.ch = ch; const T = m => Math.max(20, m * 60 - b.sec());
  // 앱 안의 시간(가상)으로 재므로 bot 의 Date.now() 도 그 시계를 쓴다
  const t0 = Date.now(); Date.now = () => t0 + b.clock() * 1000;
  try { await sc.run(b, B, ch, T); } catch (e) { if (!(e instanceof Stop)) log('ERR ' + e.stack); }
  await b.close(); fs.appendFileSync(out + '/log.txt', `END ${mm(b.sec())} 오류 ${JSON.stringify(b.errs.slice(0, 5))}\n`);
  process.exit(0);
})();
