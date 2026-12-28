global.Cook=require('./cook.js');const W=require('./world.js');
const ids=['board','bowl','plate','pot','pan','steam','top'];let V;
const vs=[['board',100,100],['bowl',330,100],['plate',560,100],['pot',100,360],['pan',330,360],['steam',560,360]].map(([id,x,y])=>({id,x,y}));
const reset=()=>{V={};W.all=[];for(const k of ids)V[k]=Cook.mk(k)};
function sim(t,cook){for(let i=0;i<t*120;i++){if(cook&&i%2==0)for(const k of ids)Cook.step(V[k],cook/60);for(const k of ids){const L=W.prep(V[k]);if(!L.length)continue;const r=W.solve(V[k],L,1/120,{vs,w:660,h:470,stove:0,boil:V[k].T>96&&V[k].water>15?V[k].heat:0});
 const seen=new Set();for(const[p,to,x,y]of r.ev){if(seen.has(p))continue;seen.add(p);const c=vs.find(c=>c.id===(to==='top'?k:to));W.xfer(V,[p],to,p=>{if(to==='top'){p.x=c.x+x;p.y=c.y+y;p.z+=W.SP[k].b}else{p.x=x;p.y=y}})}}}}
const put=(k,to,x,y,n=1)=>{const q=Cook.ING[k].u*n,l=Cook.add(V[to],k,n);if(l)W.spawn(V[to],l,q,x,y)};
const ok=(n,c,x='')=>console.log(c?'ok  ':'FAIL',n,x);
reset();put('potato','pot',-40,30);sim(1.5);let p=W.all[0];ok('potato near drop',Math.hypot(p.x+40,p.y-30)<14,[p.x,p.y,p.z].map(x=>x.toFixed(1))+'');const a=[p.x,p.y];sim(2);ok('stays put',Math.hypot(p.x-a[0],p.y-a[1])<.05);
reset();put('tomato','pan',0,0);sim(.6);put('tomato','pan',3,0);sim(2);let[q,s]=W.all;ok('two tomatoes do not overlap',Math.hypot(q.x-s.x,q.y-s.y,q.z-s.z)>36.5,Math.hypot(q.x-s.x,q.y-s.y,q.z-s.z).toFixed(1));
reset();put('rice','board',-20,0);sim(2);let c=W.all.reduce((t,p)=>t+Math.hypot(p.x+20,p.y),0)/60;ok('rice lands in a heap where dropped',c<24&&W.all.every(p=>p.v==='board'),c.toFixed(1)+' max z '+Math.max(...W.all.map(p=>p.z)).toFixed(1));
let b0=W.all.map(p=>[p.x,p.y]);sim(2);ok('rice stops moving',W.all.every((p,i)=>Math.hypot(p.x-b0[i][0],p.y-b0[i][1])<.6),Math.max(...W.all.map((p,i)=>Math.hypot(p.x-b0[i][0],p.y-b0[i][1]))).toFixed(2));
reset();Cook.add(V.pot,'water',40);put('potato','pot',-30,0);put('onion','pot',30,0);sim(4);ok('potato sinks, onion floats',W.all[0].z<22&&W.all[1].z>25,W.all.map(p=>p.z.toFixed(1))+' level '+W.level(V.pot).toFixed(1));
reset();V.pot.heat=3;put('rice','pot',0,0);Cook.add(V.pot,'water',8);sim(20,1);ok('boil keeps rice in pot',W.all.every(p=>p.v==='pot'&&Math.hypot(p.x,p.y)<72),W.all.filter(p=>p.v!=='pot').length+' out '+Cook.judge(V.pot)?.name);
reset();put('potato','plate',0,0,1);for(let i=0;i<14;i++)put('potato','plate',i%5*8-16,i%3*8);sim(4);ok('overfull plate spills to counter',W.at('top').length>0&&Math.abs(Cook.g(V.plate,'potato')+Cook.g(V.top,'potato')-1200)<.01,W.at('top').length+' on counter');
reset();put('onion','board',0,0);let was=W.sizes(V.board);for(let i=0;i<3;i++){was=W.sizes(V.board);Cook.cut(V.board);W.cut(V.board,was);sim(1)}ok('cut makes 18 pieces',W.all.length===18,W.all.length+' of which on board '+W.at('board').length);
W.xfer(V,W.at('board').slice(0,5),'pan',p=>{p.x=20;p.y=20;p.z=40});sim(2);ok('taking pieces moves their weight',Math.abs(Cook.g(V.pan,'onion')-60*5/18)<.01,Cook.g(V.pan,'onion').toFixed(1)+'g');
// fuzz
let bad=0;const K=Object.keys(Cook.ING);const t0=Date.now();for(let n=0;n<60;n++){reset();const tot={};for(let i=0;i<14;i++){const r=Math.random(),k=K[Math.random()*K.length|0],to=ids[Math.random()*6|0];
 if(r<.55){put(k,to,Math.random()*140-70,Math.random()*140-70);if(!['water','milk','oil'].includes(k))tot[k]=(tot[k]||0)+Cook.ING[k].u}else if(r<.65)Cook.stir(V[to]);else if(r<.75){const w=W.sizes(V[to]);Cook.cut(V[to]);W.cut(V[to],w)}else if(r<.85){const o=ids[Math.random()*6|0];if(o!==to)W.pour(V,to,o)}else{const f=ids[Math.random()*7|0],L=W.prep(V[f]).filter(o=>o.s.grab);if(L.length&&f!==to)W.xfer(V,L.some(o=>o.s.all)?W.at(f):[L[0].p],to,p=>{p.x=p.y=0;p.z=50})}
 for(const h of['pot','pan','steam'])V[h].heat=Math.random()*4|0;sim(.4,3);}
 for(const k in tot){const g=ids.reduce((t,i)=>t+Cook.g(V[i],k),0);if(Math.abs(g-tot[k])>.01)bad++,console.log('LOST',k,g,tot[k])}
 if(W.all.some(p=>!isFinite(p.x+p.y+p.z)||!W.lot(V[p.v],p.id)))bad++,console.log('ORPHAN');for(const i of ids)for(const l of V[i].items)if(!W.at(i).some(p=>p.id===l.id))bad++,console.log('NOPIECE',i,l.k);for(const i of ids)Cook.judge(V[i])}
console.log({bad,ms:Date.now()-t0});
