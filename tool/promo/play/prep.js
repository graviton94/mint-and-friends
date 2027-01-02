// 시험 저장 준비: 시뮬레이터가 플레이해 만든 저장에, 이미 지나온 안내 · 이야기를 '본 것'으로 표시한다 (진행 · 재화는 그대로).
// node prep.js 입력.json 출력.json 지금정원까지 [남길 키,…]
const fs = require('fs'); const [, , i, o, keep = ''] = process.argv;
const j = JSON.parse(fs.readFileSync(i)); const K = new Set(keep.split(',').filter(Boolean));
const areas = ['yard', 'pond', 'greenhouse', 'starry_hill', 'seaside', 'snow_village', 'orchard'];
const meet = { pond: 'meet:2', greenhouse: 'meet:3', starry_hill: 'meet:4', seaside: 'meet:5', snow_village: 'meet:6', orchard: 'reunion:7' };
const s = new Set(j.evStory || []); ['meet:0', 'meet:1', 'scrap', 'newyear:2027', 'trip:notice', 'trip:open', 'onsen:notice', 'onsen:sheet', 'onsen:0', 'onsen:1a', 'onsen:1', 'onsen:2'].forEach(k => s.add(k));
for (const a of areas.slice(0, Math.max(j.area, j.areaBest || 0) + 1)) { if (meet[a]) s.add(meet[a]); const here = areas.indexOf(a) === j.area; const n = here ? j.placed.length : 8; if (a !== 'yard') { if (n >= 3) s.add(`mid:${a}:1`); if (n >= 5) s.add(`mid:${a}:2`); if (n >= 8) s.add(`end:${a}`); } }
for (const k of [...s]) if (K.has(k) || [...K].some(q => q.endsWith('*') && k.startsWith(q.slice(0, -1)))) s.delete(k);
j.evStory = [...s]; j.storyIntro = true;
j.tips = [...new Set([...(j.tips || []), 'energyAd', 'upgrades', 'boost', 'snack', 'coinBag', 'autoMerge', 'visitor', 'autoSpawn', 'spawnLevel', 'offlineCap', 'gems', 'checkIn', 'market', 'basket', 'design', 'wardrobe', 'dress', 'friends', 'beds', 'upGuide', 'holdBuy', 'vaultLock', 'trip'])];
j.ppPromo = undefined; j.bTrial = true; j.seenHi = { ...j.hi }; j.diary = [...Array(j.area).keys()];
fs.writeFileSync(o, JSON.stringify(j)); console.log(o, j.evStory.length, j.area);
