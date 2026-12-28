const C=require('./cook.js');
function run(id,adds,plan){const V={};for(const k of['board','bowl','pot','pan','steam'])V[k]=C.mk(k);let v=V[id];
 for(const s of plan){const[o,a,b]=s;
  if(o=='add')for(const[k,n]of Object.entries(b))C.add(V[a],k,k=='water'?n*2:n);
  if(o=='heat')V[a].heat=b; if(o=='t')for(let i=0;i<a*10;i++)for(const x in V)C.step(V[x],.1);
  if(o=='stirt')for(let i=0;i<a*10;i++){for(const x in V)C.step(V[x],.1);if(i%6==0)C.stir(V[b])}
  if(o=='stir')C.stir(V[a]);if(o=='cut')C.cut(V[a]);if(o=='flat')C.flatten(V[a]);if(o=='pour')C.pour(V[a],V[b]);}
 return C.judge(v);}
const T=[
['Kanji','pot',[['add','pot',{rice:1,water:6,salt:1}],['heat','pot',2],['t',28]]],
['Plain rice','pot',[['add','pot',{rice:1,water:2}],['heat','pot',2],['t',19],['heat','pot',0]]],
['Plain rice','pot',[['add','pot',{rice:2,water:3}],['heat','pot',2],['t',19],['heat','pot',0]]],
['Egg fried rice','pan',[['add','pot',{rice:1,water:2}],['heat','pot',2],['t',19],['heat','pot',0],['add','pan',{oil:1}],['heat','pan',3],['t',1],['add','pan',{egg:1}],['stirt',1,'pan'],['pour','pot','pan'],['stirt',3,'pan']]],
['Fried egg','pan',[['add','pan',{oil:1}],['heat','pan',2],['t',2],['add','pan',{egg:1}],['t',2.5]]],
['Scrambled egg','pan',[['add','pan',{oil:1}],['heat','pan',2],['t',1],['add','pan',{egg:2}],['stirt',3,'pan']]],
['Omelette','pan',[['add','bowl',{egg:2}],['stir','bowl'],['add','pan',{oil:1}],['heat','pan',2],['t',2],['pour','bowl','pan'],['t',3]]],
['Roti','pan',[['add','bowl',{flour:1,water:.6}],['stir','bowl'],['flat','bowl'],['heat','pan',2],['t',3],['pour','bowl','pan'],['t',2]]],
['Custard','steam',[['add','bowl',{egg:1,milk:2,sugar:2}],['stir','bowl'],['pour','bowl','steam'],['heat','steam',1],['t',16]]],
['Burnt','pan',[['add','pan',{oil:1,egg:1}],['heat','pan',3],['t',12]]],
['porridge','pot',[['add','pot',{fish:1,choc:2,rice:1,water:5}],['heat','pot',2],['t',25]]],
['Boiled egg','pot',[['add','pot',{egg:2,water:4}],['heat','pot',3],['t',13]]],
['Chips','pan',[['add','board',{potato:1}],['cut','board'],['cut','board'],['add','pan',{oil:6}],['heat','pan',2],['t',2],['pour','board','pan'],['t',7]]],
['Fish curry','pot',[['add','board',{fish:1,onion:1,tomato:2}],['cut','board'],['cut','board'],['pour','board','pot'],['add','pot',{water:1,chilli:1,salt:1,oil:1}],['heat','pot',2],['t',14]]],
['Hot chocolate','pot',[['add','pot',{milk:2,choc:1}],['heat','pot',1],['t',6]]],
['Rice payasam','pot',[['add','pot',{rice:1,milk:5,sugar:3}],['heat','pot',2],['t',22]]],
['Pancake','pan',[['add','bowl',{flour:1,milk:1.5,egg:1,sugar:1}],['stir','bowl'],['add','pan',{oil:1}],['heat','pan',2],['t',2],['pour','bowl','pan'],['t',6]]],
['Onion tomato salad','board',[['add','board',{onion:1,tomato:1,salt:1}],['cut','board'],['cut','board']]],
['Mashed potato','pot',[['add','board',{potato:2}],['cut','board'],['cut','board'],['pour','board','pot'],['add','pot',{water:1.5}],['heat','pot',2],['t',22],['stir','pot'],['stir','pot'],['stir','pot'],['stir','pot']]],
['Egg bhurji','pan',[['add','board',{onion:1,tomato:1}],['cut','board'],['cut','board'],['add','pan',{oil:1,salt:1,chilli:1}],['heat','pan',2],['pour','board','pan'],['t',5],['add','pan',{egg:2}],['stirt',5,'pan']]],
['Charcoal','pot',[['add','pot',{rice:1,water:2}],['heat','pot',3],['t',60]]],
['aw','pan',[['add','bowl',{flour:1,water:.6}],['stir','bowl'],['heat','pan',3],['t',3],['pour','bowl','pan'],['t',2]]],
];
let f=0;for(const[w,id,p]of T){const j=run(id,0,p),ok=j&&j.name.includes(w);if(!ok)f++;console.log(ok?'ok  ':'FAIL',w.padEnd(18),'->',j&&j.name,'|',j&&[j.taste,j.fill,j.gentle,j.safe].join('/'),'| br',j&&j.r.brown.toFixed(2),'free',j&&j.r.free.toFixed(2),'ck',j&&j.r.cooked.toFixed(2),j&&j.why.join(' '))}
const K=Object.keys(C.ING);let bad=0,kn=0,s=[];
for(let n=0;n<4000;n++){const p=[],A=['pot','pan','steam','bowl','board'];const id=A[n%3];
 for(let i=0;i<7;i++){const r=Math.random(),x=A[Math.random()*5|0];p.push(r<.45?['add',id,{[K[Math.random()*K.length|0]]:1+Math.random()*4|0}]:r<.6?['stir',x]:r<.7?['pour',A[3+(Math.random()*2|0)],id]:r<.8?['cut',x]:['add',x,{[K[Math.random()*K.length|0]]:1}])}
 p.push(['heat',id,1+Math.random()*3|0],['t',Math.random()*20|0]);
 try{const j=run(id,0,p);if(j){if([j.taste,j.fill,j.gentle,j.safe].some(x=>!isFinite(x))||/undefined|NaN|  /.test(j.name+j.why))bad++,console.log('BAD',j.name);kn+=j.known;if(n%250==0)s.push(j.name)}}catch(e){bad++;console.log(e.stack.slice(0,200))}}
console.log({f,bad,kn});console.log(s.join('\n'));
