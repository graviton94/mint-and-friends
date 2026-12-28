// 평균장 모형: 실제 비용식 + 싼 것부터 사는 규칙. 입력 = 이름=값, 출력 = 이정표
#include <bits/stdc++.h>
using namespace std; typedef double D; typedef map<string,vector<D>> P;
struct Out{map<string,D> m; vector<array<D,8>> day;};
static D lerpT(const vector<D>&x,const vector<D>&y,D v){ if(v<=x[0])return y[0]; for(size_t i=1;i<x.size();i++) if(v<=x[i]){D t=(v-x[i-1])/(x[i]-x[i-1]);return y[i-1]*(1-t)+y[i]*t;} return y.back();}
static D xpNext(int L){return 13+6.5*pow(L-1,1.6)+max(0,30-3*(L-1));}
const vector<pair<int,D>> DI={{3,2e4},{6,1e5},{10,8e5},{13,8e6},{15,4e7},{17,1.6e8},{19,4e8},{21,1.5e9},{24,5e9},{27,7e9},{30,2e10},{36,1e11},{40,2.5e11},{45,3e12},{53,3e13},{60,1.5e14},{66,4e14},{72,8e15},{80,1e17},{90,1.5e18},{100,1.5e19},{110,6e19},{120,1e21},{130,1e23},{150,1e27}};
static D dayInc(D l){ if(l<=3)return 2e4; for(size_t i=1;i<DI.size();i++){ if(l>DI[i].first)continue; D t=(l-DI[i-1].first)/(DI[i].first-DI[i-1].first); return exp(log(DI[i-1].second)*(1-t)+log(DI[i].second)*t);} return 1e27;}
static D charm(int lv){int a=min(lv,50),b=max(0,lv-50);return .004*a+.03*(a/10)+.002*b+.015*(b/10);}
static D eff(int lv){return lv/2.0*(lv>=60?1.5:lv>=40?1.25:1);} // 이정표 30·60 은 아래에서 맞춤
Out run(P p,int days){
 auto g=[&](const char*k,D d){auto i=p.find(k);return i==p.end()?d:i->second[0];};
 auto gv=[&](const char*k,vector<D> d){auto i=p.find(k);return i==p.end()?d:i->second;};
 // ---- 유형 계수
 D K=g("K",1),Kl=g("Kl",0),lag=g("lag",.3); vector<D> xL=gv("xL",{1,100}),xV=gv("xV",{1000,4000}),oT=gv("oT",{0,365}),oV=gv("oV",{60,120}); D S=g("S",1); int ses=g("ses",4);
 // ---- 설계 계수
 vector<D> F=gv("F",{1e7,5e7,5e8,1e9,7e9,5e10,5e12,5e13,7e14,1e16,1e17,5e17}); auto Fd=[&](D s){int i=max(0,(int)floor(s));return i<12?F[i]:F[11]*pow(5,i-11);};
 D lmA=g("lmA",.02),lmG=g("lmG",1.5),frA=g("frA",.01),frS=g("frS",.7),frE=g("frE",1.25),frG=g("frG",2.1),frK=g("frK",25),frT=g("frT",0),frTf=g("frTf",12);
 D tfA=g("tfA",4e7),tfG=g("tfG",3),tgA=g("tgA",2e7),tgG=g("tgG",1.9); vector<D> sty=gv("sty",{4e7,2.5e8,1e9,7e9,4e11,2e13,1e15,6e16,3e18,1.2e20,7e21,4e23});
 D osA=g("osA",2000),osG=g("osG",1.7); D recl=g("recl",.25),rprice=g("rprice",1.15);
 vector<D> NT=gv("NT",{11}),NS=gv("NS",{15}); int lateRun=g("lateRun",6); D gA=g("gA",60),gB=g("gB",5),gMin=g("gMin",16); int gateFrom=g("gateFrom",6);
 vector<D> needX=gv("needX",{8,11,14}); int capBase=g("capBase",13),capMax=g("capMax",52),cap2=g("cap2",5); D incP=g("incP",1.3); int incN=g("incN",3);
 D revisit=g("revisit",.5),revLag=g("revLag",1),revMin=g("revMin",.5),keepStar=g("keepStar",0),evf=g("evf",.8),ev1=g("ev1",1),ev6=g("ev6",1),evSav=g("evSav",0),runD=g("runD",0),areaG=g("areaG",1.7); int rvFrom=g("rvFrom",0); D frontier=g("frontier",.5); int styAny=g("styAny",0); vector<D> aS=gv("aS",{24,160,480,1000,2200,7000,12800});
 vector<D> open=gv("open",{1,1,1,1,1,1,18,49,77,114,151,151}); // 설치일 12-28 기준 열리는 날
 D jarG=g("jarG",1.5),mastG=g("mastG",1.6); int rec=g("rec",0); int autoRun=g("autoRun",6); D autoCost=g("autoCost",150);
 vector<D> chv=gv("chv",{1.8,1.8,2.2,2.9,2.9});
 D pBase[5]={150,200,1000,1500,2000},pUn[5]={0,0,20000,150000,1e6}; int pGate[5]={2,3,10,15,30};
 // 친구: 도착하는 (정원 차례) 와 효과
 int frGar[16]={0,0,0,1,1,2,3,3,4,5,6,7,8,9,10,11}; D frDel[16]={0,0,0,.4,1,1.5,.2,4,.3,.1,.5,.8,.2,.2,.2,.8};
 int frB[16]={0,1,2,3,4,1,5,6,2,0,5,4,3,6,5,4}; // 0에너지 1수입 2부탁코인 3행운 4쉬는동안 5별 6자동
 Out o; auto mark=[&](const string&k,D t){ if(!o.m.count(k)) o.m[k]=t+1; };
 vector<D> frAt(16,1e9); vector<int> fr(16,0),lm(12,0),st(12,0); int tf=0,tg=0; D seedsTot=0,seeds=0,claimed=0; int runN=1;
 map<string,int> pk; vector<int> pw(5,0),pwB(5,0),spk(5,0),spkB(5,0); int inc=1,incB=0,osl=0,osB=0,T=0,TB=0,stp=0,en=0,enB=0,of=0,ofB=0,am=0,amB=0,as=0,asB=0; int cells=0;
 D coins=0,life=0,runLife=0,prevRun=0,stars=0; int L=1; D xp=0; int area=0,placed=0,areaBest=0; bool pathDone=false; set<int> seen; vector<int> bestPlaced(13,0); D evLeft=0,evStarted=-1; int evMonth=-1; D Te=1; D dinc=0; D starAvg=0; int redN=-1; long buys=0,rep=0; int dt_n=ses*6; D dt=1.0/dt_n; int lastDay=-1; D runStart0=0,runStart=0,recT=-1,peak=0,peakPrev=0; D dayE=0; D hiInc=0,hiAt=0;
 deque<D> win; int nOpen=0; D uE=0,uN=0,uR=0; vector<D> frDeliv(16,0);
 auto areaStars=[&](int n){return (n<(int)aS.size()?aS[n]:aS.back()*pow(areaG,n-(int)aS.size()+1))*1.6;};
 auto capT=[&](int r){return min(capMax,capBase+(r-1)+max(0,r-cap2));};
 auto needA=[&](int r){int n=min(9,3+r-1); for(D x:needX) if(r>=x)n++; return n;};
 auto rv=[&](int a){ if(runN<rvFrom) return revisit; D f=revisit; int back=areaBest-a; for(int i=0;i<back;i++) f*=revLag; return max(min(revMin,revisit),f); };
 auto decCost=[&](int a,int s){ D c=max(1.0,areaStars(a)*(2+s/2)/28.0*(1-.05*pk["decor"])); if(runN>1&&(a<areaBest||s<bestPlaced[a])) c*=(a==areaBest&&runN>=rvFrom?frontier:rv(a)); return c; };
 auto lvlFor=[&](int t){ D m=t<=12?3+2*t:3+24+5.0*(t-12); return m; };
 for(long k=0;k<(long)days*dt_n;k++){ D t=k*dt; nOpen=0; for(D x:open) if(t+1>=x) nOpen++;
  // ---- 수입
  int nb=2+(area>=1&&t>1?1:0)+(area>=3?1:0)+(area>=6?1:0); if(runN>1&&pk["preopen"]) nb=max(nb,4); if(pk["apple"]) nb=5;
  D fi=0,fo=0,fs=0; for(int i=0;i<16;i++) if(frAt[i]<=t){ D e=fr[i]/2.0*(fr[i]>=60?1.5:fr[i]>=40?1.25:1); if(frB[i]==1)fi+=.01*e; if(frB[i]==2)fo+=.01*e; if(frB[i]==5)fs+=.007*e; }
  D lmc=0; for(int l:lm) lmc+=charm(l); int stN=0; for(int s:st) stN+=s;
  D gm=1+.02*(area*8+placed)+.10*area+lmc+.0025*stN; D v=0; for(int c=0;c<nb;c++) v+=chv[c]*(1+.02*pw[c])*pow(1.12,pw[c]/10); v/=nb;
  D seedM=(1+.02*seedsTot)*pow(incP,pk["inc"]); D ai=1+.35*1.8*pow(min(en+am+as,180)/180.0,1.5);
  Te+=(T+.1*stp*.35+1-Te)*(1-exp(-dt/lag)); if(Te>T+1.3)Te=T+1;
  D I=K*exp(Kl*min(L,150)/100.0)*pow(2.2,Te)*v*(1+.015*inc)*(1+fi)*(1+fi)*(1+.7*fo)*gm*seedM*ai*(1-exp(-(t+.3)*3))*1.0;
  D e=I*dt; coins+=e; life+=e; runLife+=e; dinc+=e;
  // ---- 경험치 · 별
  xp+=lerpT(xL,xV,L)*dt; while(xp>=xpNext(L)){xp-=xpNext(L);L++;}
  D osb=.015*min(osl,30)+.004*max(0,osl-30); D sr=S*lerpT(oT,oV,t+1)*(1+.5*min(8,runN-1))*(1+osb)*(1+.5*min(1.0,.05*pk["wish"]+fs)); sr*=min(1.0,.35+L*.0325); starAvg=starAvg?starAvg+(sr-starAvg)*dt/4:sr; stars+=sr*dt;
  // ---- 싼 것부터
  for(int guard=0;guard<4000;guard++){ D best=coins; int id=-1; auto C=[&](int i,D c){ if(c<=best){best=c;id=i;} }; D rp=pow(rprice,runN-1);
   int need=0; {D pr=T==0?0:lvlFor(T-1); D nd=lvlFor(T); need=pr+ceil((nd-pr)*(stp+1)/10.0); if(need>27&&pk["mast"]) need=27+ceil((need-27)*pow(.96,min(10,pk["mast"])));}
   if(T<capT(runN)&&T<capMax&&L>=need){ static const D sh[10]={.05,.06,.07,.09,.10,.12,.14,.16,.20,.26}; D c=400*pow(4,T)*pow(6.0/4,max(0,T-12))*pow(3.0/6,max(0,T-24)); C(0,c*sh[stp]*(T<TB?recl:1)*rp*pow(.9,min(10,pk["mast"]))); }
   for(int c=0;c<nb;c++) if(L>=pGate[c]){ int l=pw[c]; D q=(l==0&&pUn[c]>0)?pUn[c]:pBase[c]/2*pow(1.22,l/2.0); C(1+c,q*pow(2.2,min(T,l/4))*(l<pwB[c]?recl:1)*rp); }
   if(L>=3) C(6,500/2.0*pow(1.32,inc/2.0)*pow(2.2,min(T,inc/4))*(inc<incB?recl:1)*rp);
   if(L>=5) C(7,osA*pow(osG,osl)*(osl<osB?recl:1)*rp);
   for(int c=0;c<nb;c++){ static const int sg[5]={5,5,12,17,32}; static const D sb[5]={1500,2000,15000,60000,200000}; D at=sg[c]+.75*spk[c]; if(spk[c]<100&&L>=at) C(8+c,max(sb[c]/2*pow(1.45,spk[c]/2.0),.01*dayInc(at))*(spk[c]<spkB[c]?recl:1)); }
   {D at=6+.75*en; if(en<100&&L>=at){D c=en==0?4000:1500*pow(1.3,en)*pow(1.75/1.3,max(0,en-20)); C(13,max(c,.02*dayInc(at))*(en<enB?recl:1));}}
   {D at=8+.75*min(of,40)+2*max(0,of-40); if(of<48&&L>=at) C(14,max(500*pow(1.0974,of),.01*dayInc(at))*(of<ofB?recl:1));}
   {D at=6+.75*am; if(am<100&&L>=at) C(15,5000*pow(1.7,am)*pow(2.4/1.7,max(0,am-60))*(am<amB?recl:1)*rp);}
   {D at=9+.75*as; if(as<100&&L>=at) C(16,8000*pow(1.7,as)*pow(2.4/1.7,max(0,as-60))*(as<asB?recl:1)*rp);}
   for(int i=0;i<16;i++) if(frAt[i]<=t&&fr[i]<60&&fr[i]<frDeliv[i]){ int l=fr[i]; C(20+i,Fd(i*frS+max(0.0,i-frTf)*frT)*frA*pow(frE,min(l,(int)frK))*pow(frG,max(0,l-(int)frK))*pow(10,min(0,l-10)/6.0)); }
   for(int i=0;i<12;i++) if(lm[i]>0&&lm[i]<100&&lm[i]<L-5) C(40+i,Fd(i)*lmA*pow(lmG,lm[i]));
   if(t>.5){ if(tf<30)C(52,tfA*pow(tfG,tf)); if(tg<50)C(53,tgA*pow(tgG,tg)); }
   for(int i=0;i<12;i++) if(st[i]<8&&(i<(styAny?areaBest:area)||(i==area&&placed>st[i])||(styAny&&i==areaBest&&bestPlaced[i]>st[i]))) C(60+i,sty[i]*(1+st[i]/2.0));
   if(id<0)break; coins-=best; buys++;
   if(id==0){ if(++stp==10){stp=0;T++; if(T>TB){TB=T; mark("T"+to_string(T),t);} } } else if(id<6){pw[id-1]++;} else if(id==6)inc++; else if(id==7)osl++; else if(id<13)spk[id-8]++; else if(id==13)en++; else if(id==14)of++; else if(id==15)am++; else if(id==16)as++;
   else if(id<36){ if(++fr[id-20]==60) mark("fr"+to_string(id-20),t);} else if(id<52){ if(++lm[id-40]==100) mark("lm"+to_string(id-40),t);} else if(id==52){if(++tf==30)mark("tf",t);} else if(id==53){if(++tg==50)mark("tg",t);} else { if(++st[id-60]==8) mark("sty"+to_string(id-60),t);} }
  // ---- 접속할 때: 꾸미기 · 재단장
  if(k%6==5){
   for(int i=0;i<16;i++) if(frAt[i]<=t) frDeliv[i]+=lerpT(oT,oV,t+1)/ses/4.0/max(3.0,(D)count_if(frAt.begin(),frAt.end(),[&](D x){return x<=t;}));
   int mo=(int)((t+3)/30.4); if(mo!=evMonth&&L>=3){evMonth=mo;evLeft=8;} D evC=max(60.0,starAvg*evf*(runN==1?ev1:runN>=6?ev6:1)+stars*evSav); 
   for(int guard=0;guard<200;guard++){ if(evLeft>0&&stars>=evC&&t>.6){stars-=evC;uE+=evC;evLeft--; if(evLeft==0)mark("ev"+to_string(evMonth),t); continue;}
    D hold=evLeft>0&&area>=1?evC:0; static const int al[5]={1,4,10,15,20}; int needL=area<5?al[area]:20+(area-4)*4;
    if(placed<8){ D c=decCost(area,placed); if(L>=needL&&stars>=c+hold){stars-=c;(runN>1&&area<areaBest?uR:uN)+=c;placed++; if(placed>bestPlaced[area]||area<areaBest){} if(placed==8) mark("done"+to_string(area+1),t); continue;} break; }
    if(lm[area]==0){ D c=areaStars(area)*(area==0?2:5)/28.0*((runN>1&&area<areaBest)?rv(area):1); if(stars>=c+hold){stars-=c;(runN>1&&area<areaBest?uR:uN)+=c;lm[area]=1;continue;} break; }
    if(area+1<nOpen){ D c=max(1.0,areaStars(area+1)*2/28.0*.5*((runN>1&&area<areaBest)?rv(area+1):1)); if(stars>=c+hold){stars-=c;(runN>1&&area<areaBest?uR:uN)+=c;area++;placed=0; for(int s=0;s<0;s++){} mark("in"+to_string(area+1),t); if(area>areaBest)areaBest=area; if(redN>=0&&area>=redN){o.m["red"+to_string(runN)]=t-runStart;redN=-1;} continue;} break; }
    break; }
   for(int i=0;i<16;i++) if(frAt[i]>1e8&&areaBest>=frGar[i]) frAt[i]=t+frDel[i];
   for(int s=placed;s<0;s++){} bestPlaced[area]=max(bestPlaced[area],placed);
   // 재단장
   int r=runN; auto at=[&](vector<D>&v,int i){return v[min((int)v.size()-1,i)];}; D ent=floor(5*cbrt(life/6e8)); D got=max(0.0,ent-claimed); D minS=r<lateRun?at(NS,r-1):max(at(NS,r-1),seedsTot); int gd=area+(placed==8&&lm[area]>0?1:0);
   if(T>=at(NT,r-1)&&gd>=1&&!o.m.count("gT"+to_string(r)))o.m["gT"+to_string(r)]=t-runStart; if(got>=minS&&runLife>=(r<gateFrom?0:max(gMin,gA-gB*(r-gateFrom)))*prevRun&&!o.m.count("gC"+to_string(r)))o.m["gC"+to_string(r)]=t-runStart; if(gd>=min(needA(r)+rec,nOpen)&&!o.m.count("gG"+to_string(r)))o.m["gG"+to_string(r)]=t-runStart;
   if(T>=at(NT,r-1)&&gd>=min(needA(r)+rec,nOpen)&&got>=minS&&runLife>=(r<gateFrom?0:max(gMin,gA-gB*(r-gateFrom)))*prevRun){
    mark("R"+to_string(r+1),t); o.m["len"+to_string(r)]=t-runStart; o.m["rec"+to_string(r)]=recT<0?-1:(recT-runStart)/(t-runStart); o.m["mul"+to_string(r)]=peakPrev>0?peak/peakPrev:0; runStart=t; peakPrev=peak; peak=0; recT=-1;
    claimed+=got; D gg=round(got*1.5); seedsTot+=gg; seeds+=gg; runN++; prevRun=runLife*(runD>0?min(1.0,runD/max(1.0,t-runStart0)):1); runStart0=t; runLife=0; coins=0; 
    D need=0; if(keepStar>0){ for(int a=0;a<=areaBest;a++){ D f=1; int back=areaBest-a; f=revisit; for(int i=0;i<back;i++) f*=revLag; need+=areaStars(a)*f*(1+5/28.0); } } stars=min(stars,need*keepStar);
    for(int c=0;c<5;c++){pwB[c]=max(pwB[c],pw[c]);pw[c]=0;spkB[c]=max(spkB[c],spk[c]);spk[c]=0;} incB=max(incB,inc);inc=1;osB=max(osB,osl);osl=0;enB=max(enB,en);ofB=max(ofB,of);amB=max(amB,am);asB=max(asB,as); int a0=1;
    struct PK{const char*n;D b,g;int mx,nr;}; const PK pks[]={{"start",10,1.7,99,0},{"preopen",120,1,1,4},{"apple",600,1,1,8},{"inc",0,0,3,0},{"mast",25,mastG,10,2},{"learn",20,1.6,99,2},{"wish",10,1.5,60,0},{"book",12,1.5,99,2},{"jar",8,jarG,20,0},{"mem",0,0,6,3},{"decor",6,0,8,0},{"auto",0,0,1,0},{"amem",12,1,1,0},{"moon",4,1.5,5,0}};
    for(int gu=0;gu<80;gu++){ D b=seeds+.5; const char*w=0; for(auto&q:pks){ int l=pk[q.n]; int mx=q.mx; D c=q.g>0?q.b*pow(q.g,l):q.b*(l+1); int nr=q.nr; if(string(q.n)=="inc"){mx=incN; static const D ic[8]={6,9,13,20,30,45,70,100}; c=ic[min(7,l)];} if(string(q.n)=="mem"){static const D mc[6]={40,100,240,560,1200,2400}; c=mc[min(5,l)];} if(string(q.n)=="auto"){c=autoCost;nr=autoRun;} if(string(q.n)=="start")mx=max(0,capT(runN+1)-3); if(l<mx&&runN>=nr&&c<b){b=c;w=q.n;} } if(!w)break; seeds-=b; pk[w]++; { static const map<string,int> fin={{"inc",3},{"mast",10},{"jar",20},{"mem",6},{"decor",8},{"auto",1},{"amem",1},{"moon",5}}; bool all=true; for(auto&q:fin) if(pk[q.first]<(q.first=="inc"?incN:q.second)) all=false; if(all)mark("seedEnd",t);}  if(string(w)=="auto")mark("auto",t); }
    a0=1+3*pk["amem"]; en=a0;of=1;am=a0;as=a0; for(int*q:{&en,&am,&as}) *q=a0; T=min(pk["start"],max(0,capT(runN)-3)); stp=0; Te=T+1; area=min(pk["mem"],areaBest); placed=0; redN=areaBest; } }
  if((int)t!=lastDay){ lastDay=(int)t; }
  if(k%dt_n==dt_n-1){ if(t-runStart>=.95&&dinc>peak)peak=dinc; if(recT<0&&t-runStart>=.95&&dinc>=peakPrev)recT=t; if(dinc>hiInc){ o.m["flat"]=max(o.m["flat"],t-hiAt); if(t-hiAt==o.m["flat"])o.m["flatAt"]=t; hiInc=dinc;hiAt=t;} o.day.push_back({t+1,log10(max(1.0,dinc)),(D)runN,(D)L,(D)T,area+placed/8.0,sr,stars}); { string q=to_string((int)((t)/90)); o.m["uE"+q]+=uE;o.m["uN"+q]+=uN;o.m["uR"+q]+=uR;o.m["uI"+q]+=sr; uE=uN=uR=0; } dinc=0; } }
 o.m["buys"]=buys; return o; }
int main(int c,char**v){ // 표준입력: 줄마다 한 유형 (이름=값,값 ...)
 string line; int days=365; bool dump=c>1; vector<P> ps; while(getline(cin,line)){ P p; stringstream ss(line); string w; while(ss>>w){auto q=w.find('='); vector<D> x; stringstream s2(w.substr(q+1)); string y; while(getline(s2,y,','))x.push_back(stod(y)); p[w.substr(0,q)]=x;} ps.push_back(p);} 
 for(auto&p:ps){ Out o=run(p,p.count("days")?(int)p["days"][0]:days); for(auto&e:o.m) printf("%s=%.3f ",e.first.c_str(),e.second); if(1){ printf("| "); for(auto&d:o.day) printf("%.3f,%.0f,%.0f,%.0f,%.2f,%.0f;",d[1],d[2],d[3],d[4],d[5],d[6]); } puts(""); } }
