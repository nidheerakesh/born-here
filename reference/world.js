// Every piece of food as a real object: position, height, speed, weight, bounce, friction, buoyancy.
// 1 cm = 7.4 units, a vessel is 200 units wide, x and y are measured from its centre, z is up.
const World = (() => {
  const G=3000, LV=.0236;
  const SP={pot:{W:72,H:46,b:26,O:84},pan:{W:76,H:20,b:26,O:82},steam:{W:72,H:46,b:26,O:84},bowl:{W:68,H:40,c:24,b:4,O:78},plate:{W:80,H:9,c:6,b:3,O:92},board:{box:[-87,-77,87,77],W:60,H:0,b:12},top:{W:80,H:0,b:0}};
  const RHO={potato:1.08,onion:.96,tomato:.97,fish:1.05,egg:1.04,rice:1.35,choc:1.3,flour:1.2};
  const RAD={potato:20,onion:18,tomato:19,fish:17,choc:13};
  let PC=[];
  const rn=(a,b)=>a+Math.random()*(b-a), hy=Math.hypot;
  const at=id=>PC.filter(p=>p.v===id);
  const lot=(v,id)=>v.items.find(i=>i.id===id);
  const level=v=>(v.water+v.oil+(v.water>20?Cook.solids(v)*.9:0))*LV;

  function clampIn(id,x,y,r=0){
    const s=SP[id]; if(s.box) return [Math.max(s.box[0]+r,Math.min(50-r*.5,x)),Math.max(s.box[1]+r,Math.min(s.box[3]-r,y))];
    if(id==='top') return [x,y];
    const d=hy(x,y), m=Math.max(0,s.W-r-1); return d>m?[x/d*m,y/d*m]:[x,y];
  }
  const mkp=(v,id,x,y,z,o={})=>({v,id,x,y,z,vx:0,vy:0,vz:0,a:rn(0,6.28),q:Math.random(),...o});
  function spawn(v,l,q,x,y){
    const d=Cook.ING[l.k]; let n=l.k==='rice'?60:l.k==='salt'?14:l.k==='chilli'?22:l.k==='sugar'?30:l.k==='flour'?1:Math.max(1,Math.round(q/d.u));
    const have=PC.filter(p=>p.id===l.id&&p.v===v.id).length; if(have) n=Math.min(n,Math.max(0,240-have));
    const w=l.k==='rice'?13:d.seas?15:n>1?16:0, [X,Y]=clampIn(v.id,x,y,w+(d.seas||l.k==='rice'?3:RAD[l.k]||15));
    for(let i=0;i<n;i++){ const a=rn(0,6.28), t=Math.sqrt(Math.random())*w; PC.push(mkp(v.id,l.id,X+Math.cos(a)*t,Y+Math.sin(a)*t,60+(l.k==='rice'?i*1.1:d.seas?i*1.5:i*30),{a:d.seas||l.k==='rice'?rn(0,6.28):rn(-.5,.5)})); }
  }
  function sizes(v){ const m={}; for(const i of v.items) m[i.id]=i.size; return m; }
  function cut(v,was){
    for(const l of v.items){ if(!(l.id in was)||was[l.id]===l.size) continue;
      const m=l.size===.5?2:3, r=l.size===.5?14:l.size===.25?9:5; let n=at(v.id).filter(p=>p.id===l.id).length;
      for(const p of at(v.id)) if(p.id===l.id&&n<150){ const a=rn(0,6.28); for(let i=1;i<m;i++){ const b=a+i*6.28/m; PC.push(mkp(v.id,l.id,p.x+Math.cos(b)*r*.8,p.y+Math.sin(b)*r*.8,p.z,{vx:Math.cos(b)*70,vy:Math.sin(b)*70})); n++; } p.x+=Math.cos(a)*r*.8; p.y+=Math.sin(a)*r*.8; p.a=rn(0,6.28); }
    }
  }

  // What each piece looks like and how it behaves right now.
  function prep(v){
    const db=Cook.dough(v), set=v.items.some(i=>i.k==='egg'&&i.beat&&i.cook>.6&&i.scr<.4)&&v.milk>20, W=SP[v.id].W, out=[], cnt={}, one={};
    for(const p of at(v.id)){ const l=lot(v,p.id); if(l&&l.k==='egg'&&!l.shell&&l.scr>.25&&!p.cu&&!db&&!set){ const R=l.beat>.5?Math.min(W*.7,Math.sqrt(l.g)*5):24; for(let i=0;i<14;i++){ const a=rn(0,6.28),t=Math.sqrt(Math.random())*R; PC.push(mkp(v.id,l.id,p.x+Math.cos(a)*t,p.y+Math.sin(a)*t,5,{cu:1})); } p.dead=1; } }
    if(PC.some(p=>p.dead)) PC=PC.filter(p=>!p.dead);
    const ps=at(v.id); for(const p of ps) cnt[p.id]=(cnt[p.id]||0)+1;
    for(const p of ps){ const l=lot(v,p.id); if(!l) continue; const k=l.k; let s=null;
      const solo=()=>one[k]?null:(one[k]=1);
      if(k==='rice') s={t:'rice',r:2.1+Math.min(l.hyd,3)*.45,grab:1,mu:.55,e:.1};
      else if(k==='flour'){ const g=Cook.g(v,'flour')+(db?Cook.g(v,'egg')*.6:0);
        if(solo()){ if(db){ if(db===2||l.hyd>.95) s={t:'batter',r:Math.min(W*.9,Math.sqrt(g)*6.2),flat:1,grab:l.cook>.5,all:1};
            else if(v.flat) s={t:'disc',r:Math.min(W*.88,Math.sqrt(g)*5.8),flat:1,grab:1,all:1}; else s={t:'ball',r:Math.cbrt(g*1.7)*4.2,grab:1,all:1,mu:.5,e:.05}; }
          else if(v.water<g*.3) s={t:'heap',r:Math.sqrt(g)*3.9,flat:1}; } }
      else if(k==='egg'){
        if(l.shell) s={t:'shell',r:15,grab:1,mu:.1,e:.12};
        else if(db||set) s=null;
        else if(p.cu) s={t:'curd',r:4.6,grab:1,mu:.6,e:.05};
        else if(l.beat>.5){ if(v.water<l.g&&solo()) s={t:'sheet',r:Math.min(W*.88,Math.sqrt(Cook.g(v,'egg'))*6.2),flat:1,grab:l.cook>.6,all:1}; }
        else s={t:'fried',r:27,rc:12+10*Math.min(1,l.cook),flat:1,grab:l.cook>.55}; }
      else if(k==='choc'&&l.cook>.6){ if(v.water<=8&&!db) s={t:'melt',r:Math.sqrt(l.g/cnt[p.id])*4.6,rc:3,flat:1}; }
      else if(Cook.ING[k].seas){ if(k==='sugar'&&l.brown>.1&&v.water<4){ if(solo()) s={t:'melt',r:Math.sqrt(l.g)*6,rc:3,flat:1}; } else if(v.water<=8&&!db) s={t:'dot',r:1,dot:1,mu:2}; }
      else if(!(db&&l.size<.3&&l.mush>.3)) s={t:'bit',r:l.size>.9?RAD[k]:l.size>.4?14:l.size>.2?9:5,grab:1,whole:l.size>.9,mu:l.size>.9&&k!=='fish'&&k!=='choc'?.22:.55,e:k==='tomato'?.28:.18};
      if(s){ s.m=s.r**3*(RHO[k]||1); s.rho=RHO[k]||1.1; out.push({p,l,s}); }
    }
    return out;
  }

  function solve(v,L,dt,env){
    const S=SP[v.id], zL=level(v), top=v.id==='top', ev=[], wet=v.water>15, boil=env.boil;
    for(const o of L){ const {p,s}=o; o.px=p.x;o.py=p.y;o.pz=p.z;o.hit=0;o.iz=p.vz;
      const low=s.flat?1:s.r, sub=wet&&!s.flat&&!s.dot?Math.max(0,Math.min(1,(zL-(p.z-low))/(2*low))):0;
      p.vz-=G*dt*(1-sub/s.rho); if(sub){ const k=Math.exp(-dt*7*sub); p.vx*=k;p.vy*=k;p.vz*=Math.exp(-dt*14*sub);
        if(boil){ const d=hy(p.x,p.y)||1, u=zL<16?-.12:p.z>zL*.5?1:-1, f=boil*(s.r<7?420:170)*Math.min(1,.45+zL/20); p.vx+=(rn(-1,1)*2+u*p.x/d*.5)*f*dt*3; p.vy+=(rn(-1,1)*2+u*p.y/d*.5)*f*dt*3; if(Math.random()<dt*5) p.vz=Math.min(230,p.vz+boil*rn(30,s.r<7?90:50)); } }
      p.x+=p.vx*dt;p.y+=p.vy*dt;p.z+=p.vz*dt; }
    for(let it=0;it<3;it++){
      for(let i=0;i<L.length;i++){ const A=L[i],a=A.p,sa=A.s; if(sa.dot) continue;
        for(let j=i+1;j<L.length;j++){ const B=L[j],b=B.p,sb=B.s; if(sb.dot||!sa.flat!==!sb.flat) continue;
          const R=(sa.rc||sa.r)+(sb.rc||sb.r), dx=b.x-a.x; if(dx>R||dx<-R) continue; const dy=b.y-a.y; if(dy>R||dy<-R) continue;
          const dz=sa.flat?0:b.z-a.z, d2=dx*dx+dy*dy+dz*dz; if(d2>=R*R) continue;
          const d=Math.sqrt(d2)||.01, h=(R-d)/d*.5, w=sb.m/(sa.m+sb.m); let nx=dx*h*2, ny=dy*h*2, nz=dz*h*2; if(d<.02) nx=rn(-1,1),ny=rn(-1,1);
          a.x-=nx*w;a.y-=ny*w;a.z-=nz*w; b.x+=nx*(1-w);b.y+=ny*(1-w);b.z+=nz*(1-w); if(!it&&dz){ if(dz>0)B.hit=B.hit||.5; else A.hit=A.hit||.5; } } }
      if(env.spoon) for(const o of L){ if(o.s.dot) continue; const {p,s}=o,dx=p.x-env.spoon.x,dy=p.y-env.spoon.y,R=(s.rc||s.r)+11,d=hy(dx,dy)||.01; if(d<R&&(s.flat||p.z-s.r<30)){ p.x+=dx/d*(R-d);p.y+=dy/d*(R-d);o.push=1; } }
      for(const o of L){ const {p,s}=o, r=s.flat?0:s.r, d=hy(p.x,p.y);
        if(top){ for(const c of env.vs){ const q=SP[c.id], dx=p.x-c.x, dy=p.y-c.y;
              if(q.box){ if(dx>q.box[0]&&dx<q.box[2]&&dy>q.box[1]&&dy<q.box[3]) ev.push([p,c.id,dx,dy]); }
              else { const e=hy(dx,dy)||.01, O=q.O+(s.rc||s.r); if(p.z>q.H+q.b&&e<q.W-4) ev.push([p,c.id,dx,dy]); else if(e<O&&p.z-r<q.H+q.b){ p.x+=dx/e*(O-e);p.y+=dy/e*(O-e); } } }
          p.x=Math.max(8,Math.min(env.w-8,p.x));p.y=Math.max(8,Math.min(env.h-8,p.y)); }
        else if(S.box){ if(p.x<S.box[0]||p.x>S.box[2]||p.y<S.box[1]||p.y>S.box[3]) ev.push([p,'top',p.x,p.y]); }
        else { const m=S.W-Math.min(S.W-1,s.flat&&s.rc?s.rc+6:s.r); if(d>m){ if(p.z-r<S.H+(boil?30:4)){ p.x*=m/d;p.y*=m/d; } else if(d>S.W+8) ev.push([p,'top',p.x,p.y]); } }
        const fz=(S.c?S.c*(d/S.W)**2:0)+(s.dot?0:r)+(top&&p.y<env.stove?10:0); if(p.z<fz){ p.z=fz; o.hit=1; } }
    }
    let mx=0;
    for(const o of L){ const {p,s}=o; let vx=(p.x-o.px)/dt, vy=(p.y-o.py)/dt, vz=(p.z-o.pz)/dt; const sp=hy(vx,vy,vz), old=hy(p.vx,p.vy), h=hy(vx,vy), hm=o.push?260:Math.max(old,70);
      if(h>hm){ vx*=hm/h; vy*=hm/h; } if(vz>0) vz=Math.min(vz,Math.max(p.vz,40));
      if(o.hit===1){ if(o.iz<-160) vz=-o.iz*(s.e||0); else if(vz>0) vz=Math.min(vz,60);
        if(S.c){ const k=G*2*S.c/S.W**2*dt; vx-=p.x*k; vy-=p.y*k; } }
      if(o.hit&&!o.push){ const v0=hy(vx,vy), f=(s.mu||.6)*(v.oil>5&&!wet?.35:1)*(boil&&s.r<7?.12:1)*G*dt*(o.hit===1?1:.6), v1=Math.max(0,v0-f); if(v1===0){ vx=vy=0; if(v0<f){p.x=o.px+(p.x-o.px)*(S.c||v0>f*.5?1:0);p.y=o.py+(p.y-o.py)*(S.c||v0>f*.5?1:0)} } else { vx*=v1/v0; vy*=v1/v0; } }
      p.vx=vx;p.vy=vy;p.vz=vz; if(s.whole||s.t==='shell'||s.t==='ball') p.a+=(vx-vy)*dt/s.r*.35; else if(sp>40) p.a+=vx*dt*.02;
      o.push=0; mx=Math.max(mx,hy(vx,vy,o.hit?0:vz)); }
    return {ev,mx};
  }

  // Take pieces out of one place and put them in another, moving the same share of the food in the cooking rules.
  function xfer(V,ps,to,place){
    if(!ps.length||ps[0].v===to) return; const a=V[ps[0].v], b=V[to], tot={}, mv={}; for(const p of at(a.id)) tot[p.id]=(tot[p.id]||0)+1; for(const p of ps) mv[p.id]=(mv[p.id]||0)+1;
    const map=Cook.give(a,b,Object.keys(mv).map(i=>[lot(a,+i),mv[i]/tot[i]]).filter(q=>q[0]),false);
    ps.forEach((p,i)=>{ p.v=to; p.id=map[p.id]; place&&place(p,i); });
  }
  function pour(V,a,b,x=0,y=0){
    const ps=at(a), map=Cook.pour(V[a],V[b]), W=SP[b].W, [X,Y]=clampIn(b,x,y,W*.45); let n=0;
    for(const p of ps){ const l=lot(V[b],map[p.id]), big=!l||p.cu||l.k==='rice'||Cook.ING[l.k].seas?0:l.size>.9?1:.3; p.v=b;p.id=map[p.id]; const t=rn(0,6.28),q=Math.sqrt(Math.random())*W*.42; [p.x,p.y]=clampIn(b,X+Math.cos(t)*q,Y+Math.sin(t)*q,6); p.z=50+n; n+=big===1?34:big?8:1.2; p.vx=p.vy=0;p.vz=-100; if(ps.length===1||l&&l.k==='flour'){p.x=X;p.y=Y} }
  }
  const drop=(id)=>{ PC=PC.filter(p=>p.v!==id); };
  return {SP,spawn,sizes,cut,prep,solve,xfer,pour,drop,at,lot,level,clampIn,get all(){return PC},set all(x){PC=x}};
})();
if(typeof module!=='undefined') module.exports=World;
