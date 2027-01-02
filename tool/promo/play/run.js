// node run.js 장면 출력폴더 : 에뮬레이터를 조작하며 처음부터 끝까지 끊지 않고 녹화한다.
const fs = require('fs'); const { spawn } = require('child_process'); const A = require('./adb');
(async () => {
  const [, , name, out] = process.argv; fs.mkdirSync(out + '/shots', { recursive: true });
  const sc = require('./scenes')[name]; const b = await A.open(out, +process.env.DENS / 160);
  let t0 = Date.now(); const mmss = () => { const s = (Date.now() - t0) / 1000; return `${String(s / 60 | 0).padStart(2, '0')}:${(s % 60).toFixed(1).padStart(4, '0')}`; };
  const log = m => { const l = `${mmss()} ${m}`; console.log(l); fs.appendFileSync(out + '/log.txt', l + '\n'); };
  const ch = m => { log('## ' + m); fs.appendFileSync(out + '/timecodes.txt', `${mmss()}\t${m}\n`); return b.shot(m.replace(/[^\w가-힣]+/g, '_')); };
  const B = require('./bot')(b, log); B._vnow = b.now;
  await A.sh('rm -f /sdcard/rec*.mp4');
  // 소리: 에뮬레이터가 내는 소리를 컴퓨터의 가상 스피커에서 그대로 받는다
  let au; if (process.env.SOUND === '1') { au = spawn('ffmpeg', ['-nostdin', '-v', 'error', '-y', '-f', 'pulse', '-i', 'cap.monitor', '-ac', '2', '-ar', '48000', out + '/sound.wav'], { stdio: 'inherit' }); fs.writeFileSync(out + '/t_sound', String(Date.now())); }
  const rec = spawn('adb', ['shell', `screenrecord --bit-rate ${process.env.RATE || 8000000} --time-limit 0 /sdcard/rec.mp4`], { stdio: 'inherit' });
  let dead = false; rec.on('exit', c => { dead = true; log('recorder exit ' + c); });
  await b.sleep(1500); t0 = Date.now(); fs.writeFileSync(out + '/t_video', String(t0 - 1500));
  await A.sh(`monkey -p ${A.PKG} -c android.intent.category.LAUNCHER 1`);
  const stop = setTimeout(() => { log('time limit'); finish(); }, (+process.env.LIMIT || 1500) * 1000);
  let done = false;
  const finish = async () => { if (done) return; done = true; clearTimeout(stop); ch('끝'); await b.sleep(1500); await A.sh('pkill -INT screenrecord').catch(() => { }); for (let i = 0; i < 40 && !dead; i++) await b.sleep(500); if (au) au.kill('SIGINT'); await b.sleep(1500); await A.run(['pull', '/sdcard/rec.mp4', out + '/raw.mp4'], { timeout: 600000 }).catch(e => log(String(e))); process.exit(0); };
  try { await sc.run(b, B, ch); } catch (e) { log('ERR ' + e.stack); }
  await finish();
})();
