// Made by scripts/copy-rules.mjs from reference/cook.js. Do not edit.
// Cooking rules. No drawing in here, so it can be tested alone and ported to Godot later.
// Units: grams, millilitres, degrees C, in-game minutes.
const Cook = (() => {
  const ING = {
    rice:   {n:'Rice',     u:50,  col:[250,247,236], kcal:3.6, mins:0,  t:80, br:.05, starch:1},
    water:  {n:'Water',    u:50, liq:1},
    egg:    {n:'Egg',      u:50,  col:[250,205,70],  kcal:1.5, mins:4,  t:62, br:.08, prot:1},
    flour:  {n:'Flour',    u:100,  col:[240,226,196], kcal:3.6, mins:5,  t:62, br:.1,  starch:1},
    potato: {n:'Potato',   u:80,  col:[238,208,120], kcal:.8,  mins:18, t:75, br:.09, starch:1},
    onion:  {n:'Onion',    u:60,  col:[226,176,200], kcal:.4,  mins:9,  t:70, br:.1,  wet:.35},
    tomato: {n:'Tomato',   u:70,  col:[214,58,40],   kcal:.2,  mins:7,  t:65, br:.06, wet:.6},
    fish:   {n:'Fish',     u:100, col:[222,206,200], kcal:1.2, mins:9,  t:60, br:.08, prot:1, wet:.1},
    milk:   {n:'Milk',     u:100, liq:1, kcal:.6},
    oil:    {n:'Oil',      u:15,  kcal:9},
    sugar:  {n:'Sugar',    u:10,  col:[255,255,255], kcal:4,   mins:2, t:100, br:.12, seas:1},
    salt:   {n:'Salt',     u:1,   col:[255,255,255], kcal:0,   seas:1},
    chilli: {n:'Chilli powder', u:2, col:[196,44,20], kcal:0,  br:.12, seas:1},
    choc:   {n:'Chocolate',u:25,  col:[82,44,26],    kcal:5.4, mins:1, t:32, br:.12}
  };
  const cl = (x,a=0,b=1) => Math.max(a,Math.min(b,x));
  let uid=1;
  const HOB = {pot:1,pan:1,steam:1};
  const mk = id => ({id, items:[], water:0, milk:0, oil:0, T:28, heat:0, mixed:0, flat:0, fry:0, boil:0, stm:0, df:0, ol:0, age:0});
  const get = (v,k) => v.items.filter(i=>i.k===k);
  const g = (v,k) => get(v,k).reduce((s,i)=>s+i.g,0);
  const avg = (v,k,p) => { const t=g(v,k); return t ? get(v,k).reduce((s,i)=>s+i.g*i[p],0)/t : 0; };
  const solids = v => v.items.reduce((s,i)=>s+i.g*(1+i.hyd),0);
  const mass = v => solids(v)+v.water+v.oil;
  const empty = v => !v.items.length && v.water<1 && v.oil<1;

  function add(v,k,n=1){
    const d=ING[k], q=d.u*n;
    if(k==='water') v.water+=q, v.T-= (v.T-28)*q/(mass(v)+80);
    else if(k==='milk'){ v.water+=q*.87; v.milk+=q; v.T-=(v.T-28)*q/(mass(v)+80); }
    else if(k==='oil') v.oil+=q;
    else {
      const i={id:uid++,k,g:q,size:1,cook:0,brown:0,hyd:0,mush:0,scr:0,beat:0,shell:0,s:Math.random()*1e6|0};
      if(k==='egg' && v.id!=='pan' && v.id!=='bowl' && !v.milk) i.shell=1;
      v.T-=(v.T-28)*q/(mass(v)+200);
      const same=v.items.find(o=>o.k===k && o.size===i.size && o.shell===i.shell && o.cook<.03 && o.brown<.03 && o.hyd<.05 && !o.beat);
      if(!d.seas && v.items.length>1) v.mixed*=.5;
      if(same){ same.g+=q; return same; }
      v.items.push(i); return i;
    }
  }
  function cut(v){ let ok=0; for(const i of v.items){ if(i.shell){i.shell=0;ok=1;continue}
    if(ING[i.k].seas||i.k==='flour'||i.k==='rice'||i.k==='egg') continue;
    if(i.size>.1){ i.size=i.size>.9?.5:i.size>.4?.25:.1; ok=1; } } return ok; }
  const crack = v => { let ok=0; for(const i of v.items) if(i.shell){i.shell=0;ok=1} return ok; };

  function dough(v){
    const f=g(v,'flour'); if(f<10) return 0;
    const h=avg(v,'flour','hyd'), big=v.items.filter(i=>!ING[i.k].seas&&i.k!=='flour').reduce((s,i)=>s+i.g,0);
    if(!v.mixed||h<.33) return 0;
    if(big>f*1.6) return 0;
    const fr=(v.water+(g(v,'egg')&&avg(v,'egg','cook')<.3?g(v,'egg')*.7:0))/f;
    return fr<.24&&h<.95 ? 1 : fr<4 ? 2 : 0;
  }
  function stir(v){
    v.mixed=1; v.flat=0;
    for(const i of v.items){
      if(i.shell) continue;
      if(i.k==='egg'){ if(i.cook<.06) i.beat=1; else if(i.cook<.97) i.scr=cl(i.scr+.4); else i.scr=cl(i.scr+.12); }
      if(i.k==='flour'){ const w=Math.min(v.water,Math.max(0,.8-i.hyd)*i.g); v.water-=w; i.hyd+=w/i.g; }
      if((i.k==='potato'||i.k==='tomato'||i.k==='fish')&&i.cook>.85) i.mush=cl(i.mush+(i.k==='potato'?.14:.08));
    }
    v.stirAt=v.age;
  }
  const flatten = v => { if(dough(v)===1){v.flat=1;return 1} return 0; };

  // Move parts of some lots from a to b. parts = [[lot, fraction]]. Returns {old lot id: new lot id}.
  function give(a,b,parts,liquid){
    const dz=dough(a)||dough(b), wasEmpty=!b.items.length&&b.water<2, mb=mass(b), th=HOB[b.id]?120:0, map={};
    const mv=parts.reduce((t,[i,f])=>t+i.g*f*(1+i.hyd),0), ma=liquid?mass(a):mv;
    b.T=(b.T*(mb+th)+a.T*ma)/(ma+mb+th||1);
    for(const [i,f] of parts){
      let n=i; if(f<.999){ n={...i,id:uid++,g:i.g*f}; i.g-=n.g; } else a.items.splice(a.items.indexOf(i),1);
      if(n.shell&&(b.id==='pan'||b.id==='bowl')) n.shell=0;
      const near=(p,e)=>o=>Math.abs((o[p]||0)-(n[p]||0))<e;
      const s=b.items.find(o=>o.k===n.k&&o.size===n.size&&!!o.shell===!!n.shell&&near('cook',.08)(o)&&near('brown',.08)(o)&&near('hyd',.12)(o)&&near('scr',.3)(o)&&near('beat',.1)(o)&&near('mush',.15)(o));
      if(s){ const t=s.g+n.g; for(const q of ['cook','brown','hyd','mush','scr','beat','out']) if(s[q]!==undefined||n[q]!==undefined) s[q]=((s[q]||0)*s.g+(n[q]||0)*n.g)/t; s.g=t; map[i.id]=s.id; }
      else { b.items.push(n); map[i.id]=n.id; }
    }
    if(liquid){ b.water+=a.water; b.milk+=a.milk; b.oil+=a.oil; a.water=a.milk=a.oil=0; }
    else if(a.oil>1&&a.fry>.3){ const o=Math.min(a.oil,mv*.08); a.oil-=o; b.oil+=o; }
    b.mixed=wasEmpty||dz?Math.max(a.mixed,wasEmpty?0:b.mixed):Math.min(a.mixed,b.mixed); if(wasEmpty) b.flat=a.flat;
    for(const q of ['fry','boil','df','ol']) b[q]=wasEmpty?a[q]:Math.max(a[q],b[q]);
    b.stm=wasEmpty?a.stm:Math.min(a.stm,b.stm);
    if(!a.items.length){ const {heat,T,water,milk,oil}=a; Object.assign(a,mk(a.id),{heat,T:HOB[a.id]||water>1?T:28,water,milk,oil}); }
    return map;
  }
  const pour = (a,b) => give(a,b,a.items.map(i=>[i,1]),true);

  function step(v,dt){
    v.age+=dt;
    const m=mass(v), hob=HOB[v.id], h=hob?v.heat:0, st=v.id==='steam';
    const wet=v.water>Math.max(3,solids(v)*.03);
    if(h){
      const eq=[28,135,190,265][h], r=.55/(1+m/300);
      v.T+=(eq-v.T)*(1-Math.exp(-r*dt));
      if(st) v.T=Math.min(v.T,h===1?92:100);
      else if(wet) v.T=Math.min(v.T,h===1?93:100);
    } else v.T+=(28-v.T)*(1-Math.exp(-.035*dt));
    if(empty(v)) return;
    const hot=v.T;
    if(!st&&hot>70&&v.water>0){
      const ev=(hot>96?[0,2,5,12][h]:hot>85?1.6:.4)*(v.id==='pan'?1.7:1)*dt;
      v.milk*=1; v.water=Math.max(0,v.water-ev);
    }
    if(hob&&hot>80){ if(st) v.stm+=dt; else if(wet) v.boil+=dt; else if(hot>115){ v.fry+=dt; if(v.oil>4) v.ol=1; if(v.oil>40&&v.oil>solids(v)*.55) v.df+=dt; } }
    const lazy=v.age-(v.stirAt??-99)>1.2, db=dough(v);
    for(const i of v.items){
      const d=ING[i.k], sz=i.k==='flour'&&db===1?(v.flat?.0:1.6):i.size, sf=1/(.3+.7*sz);
      if(i.k==='rice'){
        if(hot>70&&(v.water>0||st)){
          const cap=i.hyd<2?2:4.2, rate=(i.hyd<2?.15:.045)*cl((hot-70)/28);
          let w=Math.min(rate*dt*i.g,(cap-i.hyd)*i.g); if(!st||v.water>0) w=Math.min(w,v.water); else w*=.35;
          if(v.water>0) v.water-=w; i.hyd+=Math.max(0,w)/i.g;
        }
        i.cook=Math.max(i.cook,cl(i.hyd/1.85));
        if(i.cook>=1&&wet&&hot>85) i.mush=cl(i.mush+dt/28);
      } else if(i.k==='flour'){
        const wetf=i.hyd>.3||v.water>0;
        if(hot>64&&v.water>0&&i.hyd<2.4){ const w=Math.min(v.water,.5*dt*i.g,(2.4-i.hyd)*i.g); v.water-=w; i.hyd+=w/i.g; }
        if(wetf&&hot>d.t) i.cook=cl(i.cook+dt/d.mins*sf*.75*cl((hot-d.t)/38,0,1.6),0,1.5);
      } else if(d.mins){
        const thin=(i.k==='egg'&&!i.shell)?.25:sz, f=1/(.3+.7*thin), sh=i.shell?.42:1;
        const need=i.k==='potato'&&!wet&&!st&&v.oil<3?.6:1;
        const thick=i.k==='egg'&&v.water>i.g*.8&&i.beat?.3:1;
        i.cook=cl(i.cook+dt/d.mins*f*sh*need*thick*cl((hot-d.t)/(100-d.t),0,1.7),0,1.5);
        if(d.wet&&!i.out) i.out=0;
        if(d.wet&&i.cook>.2&&i.out<d.wet){ const w=Math.min(d.wet-i.out,dt*.12)*i.g; i.out+=w/i.g; v.water+=w*.55; }
      }
      if((i.k==='potato'||i.k==='tomato')&&i.cook>1.2&&wet) i.mush=cl(i.mush+dt/40);
      if(d.br&&!st&&!wet&&hot>115&&!i.shell){
        const flat=v.flat&&i.k==='flour'?1.9:1, fine=i.size<.2?1.5:1;
        i.brown+=dt*d.br*cl((hot-112)/68,0,2.3)*(v.oil>2?1:.85)*(lazy?1:.6)*flat*fine;
        if(i.k==='rice'&&i.cook<.5) i.brown+=dt*.03;
      }
    }
  }

  // ---- What did I make? ----
  const NAMES={rice:'rice',egg:'egg',flour:'flour',potato:'potato',onion:'onion',tomato:'tomato',fish:'fish',choc:'chocolate',sugar:'sugar',salt:'salt',chilli:'chilli'};
  const join=a=>a.length<2?a.join(''):a.slice(0,-1).join(', ')+' and '+a.at(-1);
  function read(v){
    const m=Math.max(1,mass(v)), mains=v.items.filter(i=>!ING[i.k].seas), M=mains.reduce((s,i)=>s+i.g,0);
    const ks=[...new Set(mains.map(i=>i.k))].sort((a,b)=>g(v,b)-g(v,a));
    const w=(p,l=mains)=>{const t=l.reduce((s,i)=>s+i.g,0);return t?l.reduce((s,i)=>s+i.g*i[p],0)/t:0};
    const raws=mains.filter(i=>i.cook<.8);
    const brown=mains.length?Math.max(w('brown'),...mains.filter(i=>i.g>M*.45).map(i=>i.brown)):w('brown',v.items);
    return {m,mains,M,ks,raws,brown,
      free:v.water/Math.max(1,M), oilR:v.oil/Math.max(1,solids(v)+v.water), deep:v.water<5&&(v.df>.5||v.oil>solids(v)*.55&&v.oil>40),
      milky:v.milk>v.water*.5&&v.milk>30||v.milk>60&&v.milk>M*.6,
      sweet:(g(v,'sugar')+g(v,'choc')*.5+v.milk*.05)/m*100, salt:g(v,'salt')/m*100, spice:g(v,'chilli')/m*100,
      cooked:w('cook'), scr:avg(v,'egg','scr'), beat:avg(v,'egg','beat')};
  }
  function dish(v,r){
    const {ks,free,oilR,deep,milky,M}=r, has=k=>ks.includes(k), only=(...a)=>ks.every(k=>a.includes(k)), n=ks.length;
    const c=k=>avg(v,k,'cook'), done=k=>c(k)>=.75, sug=g(v,'sugar')>4, hot=v.T>45, dry=v.fry>.5, oily=v.oil>4||v.ol>0, spicy=g(v,'chilli')>0;
    const db=dough(v), shell=get(v,'egg').some(i=>i.shell), veg=['onion','tomato','potato'].filter(has);
    if(!n){
      if(v.water<1&&v.oil>0) return hot?'Hot oil':'A spoon of oil';
      if(g(v,'sugar')>4&&v.water<g(v,'sugar')*.3) return avg(v,'sugar','brown')>.2?'Caramel':'A pile of sugar';
      if(milky) return (hot?'Warm':'Cold')+(sug?' sweet milk':' milk')+(spicy?' with chilli':'');
      if(v.water>1) return sug?'Sugar syrup':g(v,'salt')?'Salt water':spicy?'Chilli water':hot?'Hot water':'Water';
      return v.items.length?join([...new Set(v.items.map(i=>NAMES[i.k]))]).replace(/^./,x=>x.toUpperCase()):null;
    }
    if(shell&&only('egg')) return c('egg')>=.95?'Boiled egg':c('egg')>=.45?'Soft boiled egg':'Raw egg in its shell';
    if(shell) return null;
    if(has('rice')&&c('rice')<.8) return only('rice')&&free>.5?(hot?'Undercooked rice in water':'Rice soaking in water'):null;
    if(has('rice')&&g(v,'rice')>M*.3){
      const wetr=free*M/g(v,'rice');
      if(only('rice','choc')&&milky) return has('choc')?'Chocolate rice pudding':sug?'Rice pudding':'Milk rice';
      if(only('rice')){
        if(sug&&g(v,'sugar')>8) return wetr>1.2?'Sweet rice porridge':'Sweet rice';
        if(wetr>1.6) return 'Rice porridge';
        if(oily&&dry) return 'Fried rice';
        if(wetr>.35) return 'Soggy rice';
        return avg(v,'rice','mush')>.55?'Mushy rice':'Plain rice';
      }
      if(only('rice','egg','onion','tomato','potato','fish')&&!milky&&!sug){
        const w=ks.filter(k=>k!=='rice');
        if(wetr<.5&&(oily||dry)&&w.every(done)){
          if(has('egg')) return 'Egg fried rice'+(w.length>1?' with '+join(w.filter(k=>k!=='egg')):'');
          if(has('tomato')) return 'Tomato rice'; if(has('fish')) return 'Fish fried rice';
          return 'Fried rice with '+join(w);
        }
        if(wetr>1.6&&w.every(done)) return 'Rice porridge with '+join(w);
        if(w.every(done)) return 'Rice with '+join(w);
      }
      return null;
    }
    if(has('egg')&&(milky||v.milk>25&&!db)&&only('egg','choc')&&v.water>g(v,'egg')*.35){
      if(done('egg')&&r.beat>.5&&r.scr<.5&&v.stm>1) return has('choc')?'Chocolate custard':sug?'Custard':'Plain egg custard';
      if(done('egg')) return r.scr>.3||!r.beat?'Curdled egg in milk':'Runny custard';
      return hot?'Warm eggnog, egg still raw':null;
    }
    if(has('flour')&&db){
      const fc=c('flour'), wh=ks.filter(k=>k!=='flour');
      if(only('flour','egg','choc','onion','potato')){
        if(v.stm>1&&fc>.7) return sug||has('choc')?(has('choc')?'Steamed chocolate cake':'Steamed cake'):'Steamed dumpling';
        if(v.boil>2&&v.id!=='pan'&&!dry&&fc>.6) return free<1?'Boiled dumplings':'Flour porridge';
        if(dry&&fc>.25){
          if(v.flat) return deep?'Puri':oilR>.06?'Paratha':has('potato')?'Potato roti':'Flatbread';
          if(avg(v,'flour','hyd')>1) return has('onion')||has('potato')?'Savoury pancake with '+join(wh.filter(k=>k!=='egg')):has('choc')?'Chocolate pancake':has('egg')||v.milk>10||sug?'Pancake':'Flour dosa';
          return deep?'Fried dough balls':'Thick pan bread';
        }
        if(fc<.3) return n===1?(avg(v,'flour','hyd')<.9&&v.water<g(v,'flour')*.22?(v.flat?'Raw flat dough':'Raw dough'):'Raw batter'):null;
      }
      if(fc>.7&&v.water>5&&only('flour')) return milky?'White sauce':'Flour porridge';
      return null;
    }
    if(has('flour')&&n===1) return v.water<2?(avg(v,'flour','brown')>.15?'Roasted flour':'Dry flour'):avg(v,'flour','cook')>.6?(milky?'White sauce':sug?'Sweet flour porridge':'Flour porridge'):'Lumpy flour water';
    if(only('egg')){
      if(!done('egg')) return hot&&c('egg')>.3?'Runny egg':(r.beat?'Beaten raw egg':'Raw egg');
      if(v.water>g(v,'egg')) return r.scr>.2||r.beat?'Egg drop soup':'Poached egg';
      if(v.stm>1) return 'Steamed egg';
      if(r.scr>.3) return 'Scrambled egg';
      return r.beat>.5?'Omelette':'Fried egg';
    }
    if(has('egg')&&only('egg','onion','tomato','potato')&&!milky&&ks.every(done)&&!sug){
      if(free>.45) return 'Egg curry';
      if(r.scr>.25) return only('egg','potato')?'Scrambled egg with potato':'Spiced scrambled egg';
      if(r.beat>.4) return cap(join(ks.filter(k=>k!=='egg')))+' omelette';
      return 'Egg roast with '+join(ks.filter(k=>k!=='egg'));
    }
    if(has('choc')&&n===1){ if(milky) return hot?'Hot chocolate':'Chocolate in cold milk'; if(v.water>20) return 'Thin chocolate water'; return c('choc')>.5?'Melted chocolate':'Chocolate'; }
    if(only('potato')&&!milky&&!sug){
      if(!done('potato')) return null;
      if(avg(v,'potato','mush')>.4) return free>.7?'Potato soup':'Mashed potato';
      const sz=avg(v,'potato','size'); if(dry&&deep) return sz<.6?'Chips':'Whole fried potato'; if(dry&&oily) return 'Potato fry';
      return v.stm>1?'Steamed potato':v.boil>1?'Boiled potato':'Dry roasted potato';
    }
    if(only('fish')&&!milky&&!sug){
      if(!done('fish')) return c('fish')<.15?'Raw fish':null;
      if(v.stm>1&&!dry) return 'Steamed fish'; if(dry) return oily?'Fish fry':'Dry roasted fish';
      return free>.6?(spicy?'Thin fish curry':'Fish soup'):'Boiled fish';
    }
    if(only('onion','tomato','potato','fish')&&!milky&&!sug){
      if(r.cooked<.12&&!has('fish')&&!has('potato')) return n===2?'Onion tomato salad':has('onion')?(avg(v,'onion','size')<1?'Chopped raw onion':'Raw onion'):(avg(v,'tomato','size')<1?'Chopped tomato':'Tomato');
      if(!ks.every(k=>c(k)>=.7)) return null;
      if(has('fish')) return free>.15||has('tomato')?'Fish curry':'Fish fry with '+join(veg);
      if(only('onion')) return dry||oily?'Fried onions':free>1?'Onion soup':'Boiled onion';
      if(only('tomato')) return free>.75&&v.boil>1?'Tomato soup':'Tomato chutney';
      if(has('potato')) return free>.2?'Potato curry':'Potato fry with '+join(veg.filter(k=>k!=='potato'));
      return free>1.2?'Tomato onion soup':'Tomato onion curry';
    }
    return null;
  }
  const cap=s=>s.replace(/^./,x=>x.toUpperCase());
  function honest(v,r){
    const nm=r.ks.map(k=>NAMES[k]).slice(0,4);
    const st=g(v,'rice')*avg(v,'rice','cook')+g(v,'flour')+g(v,'potato')*avg(v,'potato','mush');
    const cold=r.cooked<.12&&v.fry<.3;
    const form=r.free>2.2?(st>r.M*.3?'porridge':cold?'water':'soup'):r.free>.5?(st>r.M*.2?(cold?'slop':'porridge'):cold?'mix in liquid':'stew'):
      v.fry>.5?(r.deep?'deep fry':r.scr>.3||v.mixed?'stir fry':'fry'):v.stm>1?'steamed mix':cold?'mix':'mash';
    return cap([r.sweet>5?'sugary':'',r.milky?'milky':'',join(nm),form].filter(Boolean).join(' '));
  }
  function judge(v){
    if(empty(v)) return null;
    const r=read(v), known=dish(v,r); let name=known||honest(v,r); const why=[], pre=[];
    const b=r.brown;
    if(b>1.7) name='Charcoal that used to be '+(known?name.toLowerCase():join(r.ks.map(k=>NAMES[k]))||'something');
    else { if(b>.95) pre.push('burnt'); else if(b>.7) pre.push('very dark');
      if((!known||(r.ks.includes('flour')&&avg(v,'flour','cook')<.7&&!/^Raw|^Dry|^Lumpy/.test(known)))&&r.raws.length&&r.cooked>.12) pre.push('half raw');
      if(r.salt>2.6) pre.push('very salty'); if(r.spice>1.4) pre.push('fiery');
      if(pre.length) name=cap(pre.join(', ')+' '+name.replace(/^./,x=>x.toLowerCase())); }
    let taste=known?66:48;
    if(/^(Raw|Dry flour|Lumpy|Under|A spoon|Hot oil|A pile)/.test(known||'')) taste=14;
    const savoury=r.ks.some(k=>['fish','onion','egg','potato','tomato','rice'].includes(k)), sweetish=r.sweet>4, s=r.salt;
    if(savoury&&!sweetish){ if(s<.15){taste-=12;why.push('It needs salt.')} else if(s<=1.6){taste+=12;why.push('The salt is right.')} }
    if(s>1.6){taste-=(s-1.6)*22;why.push('Too much salt.')}
    if(sweetish&&!r.ks.some(k=>['fish','onion'].includes(k))) taste+=8;
    if(r.sweet>28){taste-=12;why.push('Painfully sweet.')}
    if(r.spice>0&&!sweetish){ if(r.spice<=.9)taste+=7; else {taste-=(r.spice-.9)*14;why.push('Your mouth is on fire.')} }
    if(v.fry>.5&&b>.12&&b<.6){taste+=11;why.push('Nicely browned.')}
    if(b>.7){taste-=(b-.7)*70;why.push(b>.95?'It tastes of smoke and ash.':'A little bitter from the heat.')}
    const clash=[['fish','choc'],['onion','choc'],['fish','sugar'],['tomato','choc'],['onion','sugar']].filter(([x,y])=>g(v,x)&&g(v,y)>(y==='sugar'?9:0));
    if(r.ks.includes('fish')&&v.milk>40) clash.push(['fish','milk']);
    if(clash.length){taste-=26*clash.length;why.push(cap(NAMES[clash[0][0]]||clash[0][0])+' and '+(NAMES[clash[0][1]]||clash[0][1])+' fight each other.')}
    const raw=r.raws.filter(i=>!(['onion','tomato','choc'].includes(i.k)));
    for(const k of new Set(raw.map(i=>i.k))){ const c=avg(v,k,'cook'); why.push(cap(NAMES[k])+(c<.12?' is raw.':c<.5?' is mostly raw.':' is not quite done.')); taste-=c<.5?24:10; }
    if(r.oilR>.22&&!r.deep){taste-=12;why.push('Greasy.')}
    const rm=avg(v,'rice','mush'); if(rm>.4&&r.free>1) why.push('The grains have gone soft and broken.');
    taste=Math.round(cl(taste,0,100));
    const risky=v.items.filter(i=>(i.k==='egg'||i.k==='fish')&&i.cook<.8).reduce((a,i)=>a+(1-i.cook)*(i.k==='fish'?60:45),0)
      + (r.raws.some(i=>i.k==='flour')?14:0) + (b>1?18:0);
    const safe=Math.round(cl(100-risky,0,100));
    const kcal=v.items.reduce((a,i)=>a+i.g*(ING[i.k].kcal||0),0)+v.milk*.6+(r.deep?r.m*.08*9:v.oil*9);
    const fill=Math.round(cl(kcal/450*100,0,100));
    let gentle=72+(r.free>1?20:0)-r.oilR*160-r.spice*38-(b>.6?25:0)-Math.max(0,s-1.4)*18-(100-safe)*.8-(r.ks.includes('onion')?6:0)-clash.length*15-(r.deep?40:0);
    if(!savoury&&!r.M&&!v.milk) gentle=Math.min(gentle,60);
    if(raw.length) gentle-=18;
    gentle=Math.round(cl(gentle,0,100));
    if(!why.length) why.push('Nothing wrong with it, nothing special either.');
    return {name,known:!!known,taste,fill,gentle,safe,kcal:Math.round(kcal),why:why.slice(0,4),r};
  }
  function status(v){
    if(empty(v)) return v.T>120?'Empty and very hot':v.T>45?'Empty, hot':'Empty';
    const r=read(v), a=[];
    if(HOB[v.id]){ const T=Math.round(v.T); a.push(T+'°C'); if(v.id==='steam'&&T>90) a.push('steaming'); else if(v.water>3&&T>96) a.push('boiling'); else if(v.water>3&&T>80) a.push('simmering'); else if(v.heat&&v.water<=3&&v.fry>.2) a.push('frying'); }
    if(v.water>=3) a.push(Math.round(v.water/5)*5+' ml liquid');
    return a.join(', ')||(dough(v)===1?(v.flat?'Flat dough':'Dough'):dough(v)===2?'Batter':'');
  }
  return {ING,mk,add,cut,crack,stir,flatten,pour,step,judge,status,dough,read,give,mass,solids,empty,avg,g,get,HOB};
})();
export default Cook;
