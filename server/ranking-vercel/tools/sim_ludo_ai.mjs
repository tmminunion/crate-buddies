// Simulasi drift LP AI Ludo (replika simulateLudoAi + ludoDelta). Jalankan: node tools/sim_ludo_ai.mjs
// Replika logika simulateLudoAi + ludoDelta dari server/ranking-vercel/api/_ludo_ai.js & _ludo_rank.js
const PLACE = {4:[30,12,-8,-18]};
const SPREAD=[[4,1900,2150],[10,1400,1899],[22,1000,1399],[36,700,999],[56,300,699],[16,150,299]];
const tier=r=>r>=1900?'Raja':r>=1400?'Berlian':r>=1000?'Emas':r>=700?'Perak':r>=300?'Perunggu':'Pemula';
const delta=(prev,idx,cap)=>{let d=PLACE[4][idx]+Math.min(4,Math.max(0,cap)); if(d<0&&prev<300) d=Math.ceil(d/2); return d;};
let rp=SPREAD.flatMap(([n,lo,hi])=>Array.from({length:n},(_,i)=>lo+Math.round((hi-lo)*i/n)));
const N=rp.length; const sum=a=>a.reduce((x,y)=>x+y,0);
function match(ids){
  const g=ids.map(id=>({id,perf:rp[id]*0.15+Math.random()*300})).sort((a,b)=>b.perf-a.perf);
  g.forEach((x,i)=>{const cap=Math.floor(Math.random()*(4-i)); rp[x.id]=Math.max(0,rp[x.id]+delta(rp[x.id],i,cap));});
}
function tick(matches=2){ const pool=[...Array(N).keys()].sort(()=>Math.random()-0.5); for(let m=0;m<matches;m++) match(pool.slice(m*4,m*4+4)); }
function report(label){
  const t={Raja:0,Berlian:0,Emas:0,Perak:0,Perunggu:0,Pemula:0}; rp.forEach(r=>t[tier(r)]++);
  const s=[...rp].sort((a,b)=>b-a);
  console.log(label.padEnd(10),'rata-rata',Math.round(sum(rp)/N).toString().padStart(5),'| min',s[N-1].toString().padStart(5),'maks',s[0].toString().padStart(5),'|',Object.entries(t).map(([k,v])=>k+':'+v).join(' '));
}
// 1 instance aktif terus: tiap 3 menit 2 match => 960 match/hari
let tickPerDay=480;
report('hari 0');
for(const day of [1,3,7,14,30]){
  const prev=day===1?0:[1,3,7,14,30][[1,3,7,14,30].indexOf(day)-1];
  for(let d=prev;d<day;d++) for(let k=0;k<tickPerDay;k++) tick(2);
  report('hari '+day);
}
// ekspektasi analitis per pemain per match
let tot=0; for(let i=0;i<4;i++){ const capAvg=[1.5,1.0,0.5,0][i]; tot+=PLACE[4][i]+capAvg; }
console.log('inflasi rata-rata per pemain per match: +'+(tot/4).toFixed(2)+' LP (total +'+tot.toFixed(1)+' per match 4 pemain)');
