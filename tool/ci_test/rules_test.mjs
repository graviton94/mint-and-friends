// 서버 규칙 테스트 (D-324). 빈 폴더에 firestore.rules 와 함께 두고:
// npm i @firebase/rules-unit-testing firebase firebase-tools@13 && npx firebase emulators:exec --only firestore --project demo-x "node rules_test.mjs" (포트 8085)
import {initializeTestEnvironment,assertFails,assertSucceeds} from '@firebase/rules-unit-testing';
import {doc,setDoc,getDoc,getDocs,deleteDoc,addDoc,collection,query,limit,serverTimestamp} from 'firebase/firestore';
import fs from 'fs';
const env=await initializeTestEnvironment({projectId:'demo-x',firestore:{host:'127.0.0.1',port:8085,rules:fs.readFileSync('firestore.rules','utf8')}});
await env.withSecurityRulesDisabled(async c=>{const d=c.firestore();await setDoc(doc(d,'codes/ABCD2345'),{uid:'b'});await setDoc(doc(d,'revocations/kakao:1/items/o1'),{product:'x'});await setDoc(doc(d,'profiles/b'),{name:'b'});});
const U='kakao:1',a=env.authenticatedContext(U).firestore(),n=env.authenticatedContext('nosave').firestore();
let ok=0,bad=0;const T=async(name,p)=>{try{await p;ok++;console.log('ok  ',name)}catch(e){bad++;console.log('FAIL',name,String(e).slice(0,160))}};
const save=()=>({data:'{}',level:1,updatedAt:serverTimestamp()});
await T('save',assertSucceeds(setDoc(doc(a,'users/'+U),save())));
const bk=()=>({data:'{}',createdAt:serverTimestamp()});
await T('backup renew1',assertSucceeds(setDoc(doc(a,`users/${U}/backups/renew1`),bk())));
await T('backup renew99',assertSucceeds(setDoc(doc(a,`users/${U}/backups/renew99`),bk())));
await T('backup renew100 denied',assertFails(setDoc(doc(a,`users/${U}/backups/renew100`),bk())));
await T('backup overwrite denied',assertFails(setDoc(doc(a,`users/${U}/backups/renew1`),bk())));
await T('backup without save denied',assertFails(setDoc(doc(n,`users/nosave/backups/renew1`),bk())));
await T('code get',assertSucceeds(getDoc(doc(a,'codes/ABCD2345'))));
await T('code missing get',assertSucceeds(getDoc(doc(a,'codes/ZZZZ2345'))));
await T('code list denied',assertFails(getDocs(query(collection(a,'codes'),limit(5)))));
await T('code create',assertSucceeds(setDoc(doc(a,'codes/QQQQ2345'),{uid:U,at:serverTimestamp()})));
const fb=()=>({from:U,text:'hi',diag:'v',at:serverTimestamp()});
const day=Math.floor(Date.now()/864e5);
await T('feedback old app',assertSucceeds(addDoc(collection(a,'feedback'),fb())));
for(const i of[0,2])await T('feedback slot '+i,assertSucceeds(setDoc(doc(a,`feedback/${U}_${day}_${i}`),fb())));
await T('feedback yesterday',assertSucceeds(setDoc(doc(a,`feedback/${U}_${day-1}_0`),fb())));
await T('feedback same slot denied',assertFails(setDoc(doc(a,`feedback/${U}_${day}_0`),fb())));
await T('feedback slot 3 denied',assertFails(setDoc(doc(a,`feedback/${U}_${day}_3`),fb())));
await T('feedback far day denied',assertFails(setDoc(doc(a,`feedback/${U}_${day+5}_0`),fb())));
await T('feedback other uid denied',assertFails(setDoc(doc(a,`feedback/b_${day}_0`),fb())));
await T('revocation read',assertSucceeds(getDocs(query(collection(a,`revocations/${U}/items`),limit(50)))));
await T('revocation delete denied',assertFails(deleteDoc(doc(a,`revocations/${U}/items/o1`))));
// 공개 프로필: 남이 읽는 이름 · 숫자 · 목록의 형식과 길이
await env.withSecurityRulesDisabled(async c=>{const d=c.firestore();await setDoc(doc(d,'codes/CCCC2345'),{uid:'old'});await setDoc(doc(d,'codes/DDDD2345'),{uid:'back'});
  await setDoc(doc(d,'profiles/back'),{name:'back',code:'DDDD2345',level:9,area:1,placed:[1],friends:['bori'],avatar:'bori',updatedAt:new Date(Date.now()-60000)});});
const all='bori dubu kwak nabi dotori mochi danpung kongtteok bogeul pposong monggeul bangul porong danbi malang dalong'.split(' ');
const prof=(o={})=>({name:'포근한 연못',nameAt:serverTimestamp(),code:'QQQQ2345',level:3,area:1,placed:[0,3,7],friends:['bori','kongtteok'],avatar:'bori',days:4,invitedBy:'',invitedAt:0,score:12,updatedAt:serverTimestamp(),...o});
const put=(o)=>setDoc(doc(a,'profiles/'+U),prof(o));
for(const[name,o]of Object.entries({
  'name number':{name:7},'name empty':{name:''},'name 33':{name:'a'.repeat(33)},'name list':{name:['a']},
  'level text':{level:'9'},'level 0':{level:0},'level 100000':{level:100000},'level 1.5':{level:1.5},
  'area -1':{area:-1},'area text':{area:'1'},'avatar 25':{avatar:'a'.repeat(25)},'avatar number':{avatar:1},
  'placed 9':{placed:[0,1,2,3,4,5,6,7,0]},'placed 8th slot':{placed:[8]},'placed long text':{placed:['x'.repeat(9000)]},'placed map':{placed:[{a:1}]},
  'friends 17':{friends:[...all,'bori']},'friends long id':{friends:['a'.repeat(201)]},'friends capital':{friends:['Bori']},'friends number':{friends:[1]},'friends map':{friends:[{a:'b'}]},
  'days text':{days:'4'},'days -1':{days:-1},'days 36501':{days:36501},'score 10001':{score:10001},'score text':{score:'1'},
  'field 701':{field:'a'.repeat(701)},'field list':{field:['a']},'field html':{field:'yard;<b>'},'field korean':{field:'정원'},
  'unknown field':{memo:'x'},'other code':{code:'ABCD2345'},
})){
  // 앞 경우가 (잘못) 통과해도 '10초에 한 번' 규칙이 다음 경우를 가리지 않게 비우고 시작한다
  await env.withSecurityRulesDisabled(c=>deleteDoc(doc(c.firestore(),'profiles/'+U)));
  await T('profile '+name+' denied',assertFails(put(o)));
}
await T('profile full',assertSucceeds(put({placed:[0,1,2,3,4,5,6,7],friends:all,days:900,area:11,level:240,field:'renew_studio;-16,1,500,620,130;souv:renew_lantern,0,300,700,160;e:onsen:3,0,700,700,60;d:11:7,3,120,860,100'})));
// 예전 앱: 날 수 · 초대 · 점수 없이 문서 전체를 덮어쓴다 / 새 앱: 합치기로 쓴다 / 막 시작한 유저: 빈 목록
await T('profile old app',assertSucceeds(setDoc(doc(env.authenticatedContext('old').firestore(),'profiles/old'),{name:'old',code:'CCCC2345',level:2,area:0,placed:[],friends:[],avatar:'bori',updatedAt:serverTimestamp()})));
await T('profile merge',assertSucceeds(setDoc(doc(env.authenticatedContext('back').firestore(),'profiles/back'),{name:'back',code:'DDDD2345',level:10,area:1,placed:[1,2],friends:['bori','dubu'],avatar:'dubu',days:5,invitedBy:'',invitedAt:0,score:3,updatedAt:serverTimestamp()},{merge:true})));
await T('profiles list 30',assertSucceeds(getDocs(query(collection(a,'profiles'),limit(30)))));
await T('profiles list 31 denied',assertFails(getDocs(query(collection(a,'profiles'),limit(31)))));
console.log({ok,bad});await env.cleanup();process.exit(bad?1:0);
