// Draws the kitchen in 3D. It only reads the food and never changes it.
const Scene = (() => {
  const T=THREE, C3=T.Color, V3=T.Vector3, S=T.SRGBColorSpace, SP=World.SP;
  const AT={board:[140,352],bowl:[370,352],plate:[600,352],pot:[140,118],pan:[370,118],steam:[600,118]}, MID=[370,235];
  const rnd=s=>()=>{s=Math.imul(s^s>>>15,1|s);s^=s+Math.imul(s^s>>>7,61|s);return((s^s>>>14)>>>0)/4294967296};
  const col=(r,g,b)=>new C3().setRGB(r/255,g/255,b/255,S), lerp=(a,b,t)=>a+(b-a)*Math.max(0,Math.min(1,t)), mx=(a,b,t)=>a.map((x,i)=>lerp(x,b[i],t));
  const tint=b=>b<.6?mx([255,255,255],[205,135,66],b/.6):b<1?mx([205,135,66],[88,48,28],(b-.6)/.4):mx([88,48,28],[20,17,16],(b-1)/.6);
  let R,scene,cam,cv,w=0,h=0,lift={},parts={},meshes=new Map(),liq={},fl={},knob={},inst={},steam=[],bub,spoon,ring;

  // ---- textures made in code ----
  function noise(n,seed){ const f=rnd(seed),g=new Float32Array(n*n).map(()=>f()); return (x,y)=>{ const X=Math.floor(x),Y=Math.floor(y),u=x-X,v=y-Y,a=u*u*(3-2*u),b=v*v*(3-2*v),q=(i,j)=>g[((j%n+n)%n)*n+(i%n+n)%n]; return lerp(lerp(q(X,Y),q(X+1,Y),a),lerp(q(X,Y+1),q(X+1,Y+1),a),b)} }
  const fbm=(n,x,y,o=4)=>{let s=0,a=.5,t=0;for(let i=0;i<o;i++){s+=a*n(x,y);t+=a;a*=.5;x*=2;y*=2}return s/t};
  const N=noise(64,7);
  function px(sz,fn,srgb=1,rep){ const c=document.createElement('canvas');c.width=c.height=sz;const x=c.getContext('2d'),d=x.createImageData(sz,sz);for(let j=0;j<sz;j++)for(let i=0;i<sz;i++){const p=fn(i/sz,j/sz),k=(j*sz+i)*4;d.data[k]=p[0];d.data[k+1]=p[1];d.data[k+2]=p[2];d.data[k+3]=255}x.putImageData(d,0,0);return tx(c,srgb,rep) }
  function tx(c,srgb=1,rep){const t=new T.CanvasTexture(c);if(srgb)t.colorSpace=S;t.wrapS=t.wrapT=T.RepeatWrapping;if(rep)t.repeat.set(...rep);t.anisotropy=8;return t}
  function dr(sz,fn,srgb=1){const c=document.createElement('canvas');c.width=c.height=sz;fn(c.getContext('2d'),sz,rnd(sz+3));return tx(c,srgb)}
  const TX={}, once=(k,f)=>TX[k]||(TX[k]=f()), GEO={}, geo=(k,f)=>GEO[k]||(GEO[k]=f());
  const std=o=>new T.MeshStandardMaterial(o), phy=o=>new T.MeshPhysicalMaterial(o);
  const grain=()=>once('grain',()=>px(256,(u,v)=>{const a=fbm(N,u*32,v*32,4)*255;return[a,a,a]},0));

  // ---- food shapes ----
  function rough(g,amp,fr,seed=0){ const p=g.attributes.position,v=new V3(); for(let i=0;i<p.count;i++){ v.fromBufferAttribute(p,i); const l=v.length()||1,n=v.clone().divideScalar(l), q=fbm(N,(n.x+n.z*.7)*fr+20+seed,(n.y+n.z*.4)*fr+20+seed,3)-.5; v.multiplyScalar(1+q*amp); p.setXYZ(i,v.x,v.y,v.z);} g.computeVertexNormals(); return g }
  const discG=(k,amp,dome,edge)=>geo('disc'+k,()=>{ // unit disc with an uneven outline
    const A=72,B=14,pos=[],uv=[],ix=[]; for(let j=0;j<=B;j++)for(let i=0;i<=A;i++){const a=i/A*6.28318,t=j/B,rr=1+(fbm(N,Math.cos(a)*1.6+30+k*5,Math.sin(a)*1.6+30,3)-.5)*amp*2, x=Math.cos(a)*t*rr,z=Math.sin(a)*t*rr, y=(1-t**edge)*dome*(1+(fbm(N,x*4+50+k,z*4+50,3)-.5)*.7);pos.push(x,y,z);uv.push(.5+x*.48,.5+z*.48);if(j&&i){const q=j*(A+1)+i;ix.push(q-A-2,q-1,q,q-A-2,q,q-A-1)}}
    const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('uv',new T.Float32BufferAttribute(uv,2));g.setIndex(ix.reduce((o,_,i)=>(i%3||o.push(ix[i],ix[i+2],ix[i+1]),o),[]));g.computeVertexNormals();return g});
  const skinT={
    potato:()=>px(256,(u,v)=>{const a=fbm(N,u*8,v*8,4),b=N(u*64,v*64),e=fbm(N,u*16+9,v*16,2)>.74?.62:1;return mx([176,128,72],[214,172,108],a*1.5-.3).map(x=>x*(.92+b*.12)*e)}),
    onion:()=>px(256,(u,v)=>{const a=fbm(N,u*64,v*2,3),e=Math.pow(Math.abs(v-.5)*2,5);return mx(mx([128,34,74],[190,92,128],a*1.5-.35),[196,150,96],e)}),
    tomato:()=>px(256,(u,v)=>{const a=fbm(N,u*8,v*4,3),e=Math.pow(v,9);return mx(mx([196,24,14],[226,52,24],a),[222,120,40],e*.9)}),
    fish:()=>px(512,(u,v)=>{const s=Math.sin(u*6.283),b=(s+1)/2,q=Math.sin((v*46+((u*70|0)%2)*.5)*6.28)*Math.sin(u*70*3.14159),st=b>.72?Math.max(0,Math.sin(v*70+Math.sin(u*40)*1.4)):0;let c=b>.62?mx([150,168,176],[34,62,78],(b-.62)*4):mx([238,240,238],[176,190,196],b*1.6);c=mx(c,[18,34,44],st*.7);return c.map(x=>x*(.94+q*.08))})
  };
  const faceT={
    potato:()=>px(256,(u,v)=>{const d=Math.hypot(u-.5,v-.5)*2,a=fbm(N,u*10,v*10,4);return d>.95?[196,154,92]:mx([244,222,146],[236,206,120],a+(d>.8?.3:0))}),
    onion:()=>dr(256,(x,n)=>{x.fillStyle='#f4e8ee';x.fillRect(0,0,n,n);for(let i=9;i>0;i--){x.beginPath();x.arc(n/2+(i%2)*2,n/2,i*n/18.4,0,7);x.fillStyle=i===9?'#a8437a':i%2?'#fbf3f6':'#f0dce7';x.fill();x.lineWidth=i===9?3:2.2;x.strokeStyle='rgba(160,70,120,.65)';x.stroke()}}),
    tomato:()=>dr(256,(x,n,f)=>{x.fillStyle='#d2301c';x.fillRect(0,0,n,n);x.translate(n/2,n/2);x.fillStyle='#e8604a';x.beginPath();x.arc(0,0,n*.46,0,7);x.fill();for(let i=0;i<6;i++){x.save();x.rotate(i*1.047+.5);x.fillStyle='#c8381c';x.beginPath();x.ellipse(0,-n*.27,n*.095,n*.135,0,0,7);x.fill();x.fillStyle='rgba(232,140,60,.6)';x.beginPath();x.ellipse(0,-n*.27,n*.075,n*.11,0,0,7);x.fill();for(let k=0;k<7;k++){x.fillStyle='#f3dc9a';x.beginPath();x.ellipse((f()-.5)*n*.12,-n*.27+(f()-.5)*n*.18,n*.013,n*.02,f()*3,0,7);x.fill()}x.restore()}x.fillStyle='#f0937c';x.beginPath();x.arc(0,0,n*.07,0,7);x.fill()}),
    fish:()=>px(256,(u,v)=>{const d=Math.hypot(u-.5,v-.5)*2,l=Math.sin((d*9+fbm(N,u*8,v*8,2)*2)*3.1);return d<.12?[226,214,196]:mx([236,196,184],[250,226,216],l*.5+.5)})
  };
  const flesh={potato:[240,214,134],onion:[244,226,236],tomato:[214,58,38],fish:[244,212,200],choc:[74,40,24]};
  function wedge(k,R0,phi){ const g=new T.Group(), sk=matS(k), fc=matF(k), sy=k==='tomato'?.86:k==='onion'?1.02:1.12;
    const a=new T.Mesh(geo('w'+k+phi.toFixed(2),()=>new T.SphereGeometry(1,Math.ceil(26*phi/6.28)+3,20,0,phi)),sk), hg=geo('half',()=>new T.CircleGeometry(1,24,-Math.PI/2,Math.PI));
    const f1=new T.Mesh(hg,fc), f2=new T.Mesh(hg,fc); f1.rotation.y=Math.PI; f2.rotation.y=-phi+Math.PI; g.add(a,f1,f2); const c=phi>3?.42:.6; const cx=-Math.cos(phi/2)*c, cz=Math.sin(phi/2)*c; for(const m of g.children) m.position.set(-cx,0,-cz);
    const o=new T.Group(); g.scale.set(R0,R0*sy,R0); g.rotation.x=-Math.PI/2; const t=new T.Group(); t.add(g); t.rotation.z=phi>3?0:0; o.add(t); o.userData.m=[sk,fc]; if(phi>3){ g.rotation.x=Math.PI/2 } else { g.rotation.set(Math.PI/2,0,0); t.rotation.z=Math.PI/2-phi/2; } return o }
  const matS=k=>phy({map:once('s'+k,skinT[k]),bumpMap:grain(),bumpScale:k==='potato'?.5:.08,roughness:{potato:.82,onion:.34,tomato:.2,fish:.3}[k],metalness:k==='fish'?.25:0,clearcoat:k==='tomato'?.8:k==='onion'?.35:k==='fish'?.6:0,clearcoatRoughness:.18});
  const matF=k=>phy({map:once('f'+k,faceT[k]),roughness:k==='potato'?.55:.28,clearcoat:.5,clearcoatRoughness:.3,side:T.DoubleSide});
  const box=(x,y,z,r)=>geo('b'+[x,y,z,r],()=>{const s=new T.Shape(),a=x/2-r,b=z/2-r;s.absarc(a,b,r,0,1.571);s.absarc(-a,b,r,1.571,3.142);s.absarc(-a,-b,r,3.142,4.712);s.absarc(a,-b,r,4.712,6.283);const g=new T.ExtrudeGeometry(s,{depth:y-2*r*.6,bevelThickness:r*.6,bevelSize:r*.6,bevelOffset:-r*.6,bevelSegments:3,curveSegments:5});g.rotateX(-Math.PI/2);g.translate(0,-(y/2)+r*.6,0);return g});
  function whole(k){ const g=new T.Group(),m=k==='choc'?null:matS(k); let a;
    if(k==='potato') a=new T.Mesh(geo('gp',()=>{const q=rough(new T.SphereGeometry(20,40,28),.34,1.5);q.scale(1.22,.94,.98);return q}),m);
    if(k==='onion'){ a=new T.Mesh(geo('go',()=>{const q=new T.SphereGeometry(18,40,30),p=q.attributes.position;for(let i=0;i<p.count;i++){const y=p.getY(i)/18,t=Math.pow(Math.max(0,y),7);p.setX(i,p.getX(i)*(1-t*.35)*1.05);p.setZ(i,p.getZ(i)*(1-t*.35)*1.05);p.setY(i,p.getY(i)*(1+t*.42))}q.computeVertexNormals();return q}),m); for(let i=0;i<9;i++){const r=new T.Mesh(geo('root',()=>new T.CylinderGeometry(.25,.1,6,4)),once('mr',()=>std({color:col(190,160,120),roughness:.9})));r.position.set(Math.cos(i*.7)*2,-19,Math.sin(i*.7)*2);r.rotation.set(Math.cos(i)*.7,0,Math.sin(i)*.7);g.add(r)} g.rotation.set(.5,0,1.15); }
    if(k==='tomato'){ a=new T.Mesh(geo('gt',()=>{const q=new T.SphereGeometry(19,48,32),p=q.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),y=p.getY(i),an=Math.atan2(z,x),d=Math.hypot(x,z)/19,l=1+Math.cos(an*5)*.022*d;p.setXYZ(i,x*l*1.06,y*.9-(y>0?Math.exp(-d*d*16)*4.5:0),z*l*1.06)}q.computeVertexNormals();return q}),m); const gr=once('mg',()=>std({color:col(64,112,40),roughness:.65,side:T.DoubleSide}));
      for(let i=0;i<5;i++){const s=new T.Mesh(geo('sep',()=>{const q=new T.PlaneGeometry(3.4,11,2,6),p=q.attributes.position;for(let j=0;j<p.count;j++){const y=(p.getY(j)+5.5)/11;p.setXYZ(j,p.getX(j)*(1-y*.92)*(1-y*.1),Math.sin(y*2.2)*1.6-y*y*1.4,y*11)}q.computeVertexNormals();return q}),gr);s.position.y=13.2;s.rotation.y=i*1.2566;g.add(s)} const st=new T.Mesh(geo('stem',()=>new T.CylinderGeometry(.9,1.2,6,7)),gr);st.position.set(0,16,0);st.rotation.z=.3;g.add(st); g.rotation.set(.35,0,.2); }
    if(k==='fish'){ a=new T.Mesh(geo('gf',()=>{const q=new T.SphereGeometry(1,40,48),p=q.attributes.position;for(let i=0;i<p.count;i++){const y=p.getY(i),t=(y+1)/2,w=Math.sqrt(Math.max(0,1-y*y))||0,f=Math.pow(Math.sin(Math.PI*Math.pow(t,.72)),.75)*(1-t*.0)+.12*t;const s=w>.001?1/w:0;p.setXYZ(i,p.getX(i)*s*Math.max(.2,f)*7.4*(w?1:0),y*38,p.getZ(i)*s*Math.max(.2,f)*12.5*(w?1:0))}q.computeVertexNormals();return q}),m);
      const fm=once('mfin',()=>phy({color:col(128,146,152),roughness:.45,metalness:.2,transparent:true,opacity:.9,side:T.DoubleSide})), tail=new T.Mesh(geo('tail',()=>{const s=new T.Shape();s.moveTo(-2.5,0);s.quadraticCurveTo(-5,8,-14,18);s.quadraticCurveTo(-4,14,0,10);s.quadraticCurveTo(4,14,14,18);s.quadraticCurveTo(5,8,2.5,0);return new T.ShapeGeometry(s,8)}),fm);tail.rotation.y=Math.PI/2;tail.position.y=34;
      const fin=new T.Mesh(geo('fin',()=>{const s=new T.Shape();s.moveTo(0,-8);s.quadraticCurveTo(7,-2,5,9);s.lineTo(0,7);return new T.ShapeGeometry(s,5)}),fm);fin.rotation.y=-Math.PI/2;fin.position.set(0,-2,11); const eg=geo('eye',()=>new T.SphereGeometry(2.1,14,10)); for(const q of[-1,1]){const e=new T.Mesh(eg,once('me',()=>phy({color:col(235,226,190),roughness:.1,clearcoat:1})));e.scale.x=.5;e.position.set(q*4.6,-29,1.6);const b=new T.Mesh(eg,once('mb',()=>phy({color:col(8,8,10),roughness:.05,clearcoat:1})));b.scale.set(.4,.55,.55);b.position.set(q*5.2,-29,1.6);g.add(e,b)} g.add(tail,fin);
      const o=new T.Group();g.add(a);g.rotation.z=Math.PI/2;g.position.y=-9.4;o.add(g);o.userData.m=[m];return o }
    if(k==='choc'){ const cm=phy({color:col(72,38,22),roughness:.36,clearcoat:.25,clearcoatRoughness:.5}); const b=new T.Mesh(box(30,4,21,1),cm);b.position.y=-10;g.add(b);for(let i=0;i<3;i++)for(let j=0;j<2;j++){const t=new T.Mesh(box(8.6,3.4,9,1),cm);t.position.set(-9.7+i*9.7,-7.4,-5+j*10);g.add(t)}g.userData.m=[cm];return g }
    g.add(a); const o=new T.Group();o.add(g);o.userData.m=[m];return o }
  function piece(k,sz){
    if(sz>.9) return whole(k);
    if(k==='fish'){ const H=sz>.4?17:9, sk=matS('fish'), fc=matF('fish'); sk.map=sk.map; const m=new T.Mesh(geo('steak'+H,()=>{const g=new T.CylinderGeometry(1,1,H,30,1);g.scale(sz>.4?15:10,1,sz>.4?10:7.5);return g}),[sk,fc,fc]); const o=new T.Group();o.add(m);o.userData.m=[sk,fc];return o }
    if(k==='choc'){ const cm=phy({color:col(72,38,22),roughness:.36,clearcoat:.25}),o=new T.Group(),n=sz>.4?2:1; for(let i=0;i<n;i++){const b=new T.Mesh(box(9,6,sz>.4?18:9,1.2),cm);b.position.x=(i-(n-1)/2)*9.3;o.add(b)} o.userData.m=[cm]; return o }
    return wedge(k,k==='potato'?20:k==='onion'?18:19,sz>.4?Math.PI:Math.PI/3) }
  const eggG=()=>geo('egg',()=>{const q=new T.SphereGeometry(15,36,28),p=q.attributes.position;for(let i=0;i<p.count;i++){const y=p.getY(i)/15,s=1-y*.13;p.setXYZ(i,p.getX(i)*s*.98,p.getY(i)*1.27,p.getZ(i)*s*.98)}q.computeVertexNormals();return q});
  function build(o){ const {l,s}=o,k=l.k; let g;
    if(s.t==='shell'){ g=new T.Group();const m=phy({map:once('shell',()=>px(256,(u,v)=>{const a=fbm(N,u*8,v*8,3),b=N(u*64+3,v*64);return mx([206,146,104],[226,174,134],a).map(x=>x*(b>.93?.86:1))})),bumpMap:grain(),bumpScale:.12,roughness:.55,clearcoat:.12});const e=new T.Mesh(eggG(),m);e.rotation.set(0,0,1.45);g.add(e);g.userData.m=[m] }
    else if(s.t==='fried'){ g=new T.Group();const w1=phy({color:0xffffff,roughness:.22,clearcoat:.7,clearcoatRoughness:.15,transparent:true,side:T.DoubleSide,map:fryT(0)}),y=phy({color:col(250,150,14),roughness:.12,clearcoat:1,clearcoatRoughness:.06});const a=new T.Mesh(discG(o.p.q*4|0,.16,.13,5),w1),b=new T.Mesh(geo('yolk',()=>{const q=new T.SphereGeometry(10.5,28,18,0,6.284,0,1.571);q.scale(1,.68,1);return q}),y);b.position.set(o.p.q*5-2,2.6,2-o.p.q*4);a.scale.set(s.r,s.r*.9,s.r);g.add(a,b);g.userData={m:[],w:w1,y,fried:1} }
    else if(s.flat){ g=new T.Group();const m=phy({roughness:.6,side:T.DoubleSide}),a=new T.Mesh(discG(s.t==='disc'?1:s.t==='heap'?2:3,s.t==='disc'?.035:.07,s.t==='heap'?.42:.05,s.t==='heap'?1.3:7),m);g.add(a);g.userData={m:[],d:m,a} }
    else if(s.t==='ball'){ g=new T.Group();const m=phy({color:col(240,222,184),roughness:.7,bumpMap:grain(),bumpScale:.25});g.add(new T.Mesh(geo('ball',()=>{const q=rough(new T.SphereGeometry(1,40,28),.12,1.7);q.scale(1.08,.9,1.05);return q}),m));g.userData={m:[m],ball:1} }
    else g=piece(k,l.size);
    g.traverse(q=>{if(q.isMesh){q.castShadow=q.receiveShadow=true}}); return g }
  const fryT=b=>once('fry'+b,()=>px(256,(u,v)=>{const d=Math.hypot(u-.5,v-.5)*2.1,n=fbm(N,u*12,v*12,4),e=Math.max(0,d-.72+n*.5-.2)*b*.5;return mx([255,253,246],[126,66,24],e)}));
  const rotiT=(b,base,yel)=>once('roti'+b+yel,()=>px(256,(u,v)=>{const a=fbm(N,u*9+3,v*9,3),n=N(u*50,v*50),spot=Math.max(0,fbm(N,u*13+7,v*13+2,3)-.52)*8,g=b/8;let c=mx(base,base.map(x=>x*.93),a);c=mx(c,[196,132,66],g*.55+a*.12*g);c=mx(c,[92,50,24],Math.min(1,spot*g*1.25));if(g>1)c=mx(c,[24,19,17],(g-1)*1.6);return c.map(x=>x*(.97+n*.05))}));
  const cookedTint={onion:[238,196,132],fish:[255,250,240],tomato:[232,180,160],potato:[250,238,206]};
  function dress(g,o,v){ const {l,s}=o,u=g.userData,t=tint(l.brown), wet=v.water>10||v.oil>4?1:0;
    if(u.fried){ const b=Math.min(9,Math.round(l.brown*9));u.w.map=fryT(b);u.w.opacity=lerp(.34,1,l.cook*1.5);u.w.roughness=lerp(.08,.36,l.cook);u.w.color.copy(l.brown>.9?col(...tint(l.brown)):col(255,255,255));u.y.color.copy(col(...mx(mx([246,140,10],[250,190,72],l.cook-.4),[60,34,18],l.brown-.7)));u.y.roughness=lerp(.08,.42,l.cook);return }
    if(u.d){ const m=u.d,h=s.t==='disc'?34:s.t==='batter'?22:s.t==='sheet'?30:s.t==='heap'?s.r:20;u.a.scale.set(s.r,h*(s.t==='disc'?1.5:s.t==='heap'?.8:2.4)*(s.t==='heap'?1:.8),s.r);
      if(s.t==='melt'){m.map=null;m.color.copy(l.k==='choc'?col(...mx([66,34,20],[20,16,14],l.brown-.3)):col(...mx([226,160,50],[70,30,12],l.brown)));m.roughness=.12;m.clearcoat=1;return}
      const egg=l.k==='egg',ch=Cook.g(v,'choc')>5&&!egg,yl=ch?2:egg?1:Cook.g(v,'egg')>5?3:0,base=[[238,220,182],[250,204,78],[96,56,36],[242,210,136]][yl];m.map=s.t==='heap'?null:rotiT(Math.min(14,Math.round(l.brown*8)),base,yl);m.color.copy(s.t==='heap'?col(...mx([246,238,220],[120,80,46],l.brown)):col(255,255,255));m.bumpMap=grain();m.bumpScale=s.t==='heap'?.5:.35;m.roughness=l.cook<.5&&s.t!=='heap'&&s.t!=='disc'?.16:.62;m.clearcoat=wet*.4;return }
    if(u.ball){ g.children[0].scale.setScalar(s.r);const b=Cook.g(v,'choc')>5?[104,64,42]:[240,222,184];u.m[0].color.copy(col(...b.map((x,i)=>x*t[i]/255)));return }
    const c=mx([255,255,255],cookedTint[l.k]||[255,255,255],l.cook*.9);
    for(const m of u.m){ if(l.k==='choc') m.color.copy(col(...[72,38,22].map((x,i)=>x*t[i]/255))); else m.color.copy(col(...c.map((x,i)=>x*t[i]/255))); if(l.k!=='choc'&&l.brown>.7) m.clearcoat=.05 }
    const sq=1-l.mush*.3; if(!s.t.startsWith('sh')) g.scale.set(1+l.mush*.12,sq,1+l.mush*.12) }

  // ---- the room ----
  function lathe(p,m,n=72){m.shadowSide=T.BackSide;const g=new T.Mesh(new T.LatheGeometry(p.map(q=>new T.Vector2(...q)),n),m);g.castShadow=g.receiveShadow=true;return g}
  function add(p,geoM,m,x=0,y=0,z=0){const a=new T.Mesh(geoM,m);a.position.set(x,y,z);a.castShadow=a.receiveShadow=true;p.add(a);return a}
  function room(){
    const e=new T.Scene(), q=(c,i,x,y,z,a,b,rx=0,ry=0)=>{const m=new T.Mesh(new T.PlaneGeometry(a,b),new T.MeshBasicMaterial({color:new C3(c).multiplyScalar(i),side:T.DoubleSide}));m.position.set(x,y,z);m.rotation.set(rx,ry,0);e.add(m)};
    e.background=new C3(.2,.19,.18); q(0xdfeeff,9,-10,5,-3,9,7,0,1.571); q(0xfff0d8,5,2,9,0,7,2,1.571); q(0xffe2bd,1.4,0,3,10,16,6); q(0x8c8a88,.7,0,-6,0,30,30,1.571); q(0x9fd0ca,.8,0,3,-10,18,9); q(0xffffff,2.5,10,4,2,2,7,0,1.571);
    const pm=new T.PMREMGenerator(R); scene.environment=pm.fromScene(e,.03).texture;
    scene.add(new T.HemisphereLight(0xeaf3ff,0x6b4a35,.35));
    const s=new T.DirectionalLight(0xfff1dc,2.5); s.position.set(-330,620,-150); s.castShadow=true; s.shadow.mapSize.set(2048,2048); Object.assign(s.shadow.camera,{left:-520,right:520,top:380,bottom:-380,near:100,far:1400}); s.shadow.bias=-.0004; s.shadow.normalBias=.8; s.shadow.radius=5; scene.add(s); scene.add(s.target);
    const gr=once('gran',()=>px(512,(u,v)=>{const a=fbm(N,u*8,v*8,4),b=N(u*256,v*256),c=N(u*190+11,v*190+5),d=fbm(N,u*48,v*48,2);let k=mx([128,124,120],[158,153,148],a*1.4-.2);k=mx(k,[98,94,92],Math.max(0,d-.52)*3);k=mx(k,[52,49,49],Math.max(0,b-.74)*3.2);k=mx(k,[206,202,197],Math.max(0,c-.76)*3);return k},1,[9,4]));
    add(scene,new T.PlaneGeometry(2600,1100),std({map:gr,roughness:.42,metalness:0,envMapIntensity:.7}),0,0,160).rotation.x=-1.571;
    const tl=once('tile',()=>dr(512,(x,n,f)=>{x.fillStyle='#d8d4cb';x.fillRect(0,0,n,n);for(let i=0;i<4;i++)for(let j=0;j<4;j++){const k=f()*16-8;x.fillStyle=`rgb(${30+k},${132+k},${124+k})`;x.beginPath();x.roundRect(i*128+3,j*128+3,122,122,6);x.fill()}})); tl.repeat.set(9,1.6);
    add(scene,new T.PlaneGeometry(2600,420),phy({map:tl,roughness:.18,clearcoat:.6}),0,210,-262).castShadow=false;
    // stove
    const st=std({color:col(26,26,29),roughness:.16,metalness:.35}), ir=std({color:col(30,30,32),roughness:.62,metalness:.6}), steel=std({color:col(214,217,219),roughness:.24,metalness:1,side:T.DoubleSide});
    add(scene,box(716,10,226,9),st,0,5,-119); add(scene,box(724,5,234,10),steel,0,2,-119);
    for(const k of['pot','pan','steam']){ const [x,z]=[AT[k][0]-MID[0],AT[k][1]-MID[1]]; add(scene,new T.CylinderGeometry(60,62,7,56),ir,x,12,z); add(scene,new T.CylinderGeometry(25,27,4,40),steel,x,17,z);
      for(let i=0;i<4;i++){const b=add(scene,box(70,4,5,1.4),ir,x+Math.cos(i*1.571+.785)*62,20,z+Math.sin(i*1.571+.785)*62);b.rotation.y=-(i*1.571+.785);const f=add(scene,box(5,12,5,1.2),ir,x+Math.cos(i*1.571+.785)*92,15,z+Math.sin(i*1.571+.785)*92)}
      const g=new T.Group();g.position.set(x,17,z);const fm=new T.MeshBasicMaterial({color:0x3f8cff,transparent:true,opacity:.95,blending:T.AdditiveBlending,depthWrite:false});for(let i=0;i<44;i++){const a=i/44*6.283,c=new T.Mesh(geo('flame',()=>{const q=new T.ConeGeometry(3.6,15,8,1,true);q.translate(0,7.5,0);return q}),fm);c.position.set(Math.cos(a)*63,0,Math.sin(a)*63);c.rotation.set(Math.sin(a)*1.1,0,-Math.cos(a)*1.1);g.add(c)}scene.add(g);fl[k]=g;
      const kn=new T.Group();add(kn,new T.CylinderGeometry(12,13.5,9,36),steel,0,5,0);add(kn,box(3.4,4,22,1),ir,0,11,0);kn.position.set(x,10,-22);scene.add(kn);knob[k]=kn }
    // vessels, each with its floor at y = 0
    const br=steel.clone();br.roughnessMap=once('brush',()=>px(256,(u,v)=>{const a=185+N(u*2,v*90)*40;return[a,a,a]},0));br.roughness=.42;
    const mk=(k,o)=>{const g=new T.Group();parts[k]=g;scene.add(g);if(o)g.add(o);return g};
    for(const k of['pot','steam']){ const g=mk(k,lathe([[0,-4],[68,-4],[76,0],[78,8],[78,44],[81,46],[80,48],[76,47],[74,44],[74,6],[70,0],[0,0]],br)); for(const q of[-1,1]){const t=add(g,new T.TorusGeometry(13,3.2,12,28,3.142),steel,q*77,34,0);t.rotation.set(1.571,0,q<0?1.571:-1.571,'YXZ');t.rotation.set(-1.571,0,-q*1.571)} }
    const holes=dr(512,(x,n)=>{x.fillStyle='#c9cccd';x.fillRect(0,0,n,n);for(let i=0;i<9;i++)for(let a=0;a<(i?i*6:1);a++){const t=a/(i*6||1)*6.283;const X=n/2+Math.cos(t)*i*26,Y=n/2+Math.sin(t)*i*26,g=x.createRadialGradient(X,Y,2,X,Y,9);g.addColorStop(0,'#08090a');g.addColorStop(.75,'#17191a');g.addColorStop(1,'#9a9d9e');x.fillStyle=g;x.beginPath();x.arc(X,Y,8,0,7);x.fill()}});
    const pl=add(parts.steam,new T.CircleGeometry(73.5,60),std({map:holes,metalness:.75,roughness:.34}),0,.3,0);pl.rotation.x=-1.571;pl.castShadow=false;
    const pn=mk('pan',lathe([[0,-4],[68,-4],[80,16],[82,21],[80,22],[77.5,19],[67,0],[0,0]],std({color:col(38,37,39),roughness:.62,metalness:.45,side:T.DoubleSide,bumpMap:grain(),bumpScale:.12}))); const hd=new T.Group();add(hd,box(82,7,15,3),std({color:col(34,30,28),roughness:.5}),120,16,0);add(hd,box(22,5,11,2),steel,84,14,0);hd.rotation.y=-.62;pn.add(hd);
    const cer=phy({color:col(238,232,220),roughness:.28,clearcoat:.8,clearcoatRoughness:.12}), bp=[]; for(let i=0;i<=12;i++){const d=i/12*68;bp.push([d,24*(d/68)**2])} bp.push([72,33],[74,40],[76.5,41.5],[78,40],[74,28],[58,6],[36,-3],[0,-3]); mk('bowl',lathe(bp.reverse(),cer));
    const pp=[]; for(let i=0;i<=8;i++){const d=i/8*62;pp.push([d,6*(d/80)**2])} pp.push([70,5],[80,9],[88,12],[89.6,12.4],[91,12.2],[91.8,11.2],[91.4,10],[90,9],[66,-1],[50,-3],[0,-3]); mk('plate',lathe(pp.reverse(),phy({color:col(250,250,248),roughness:.16,clearcoat:1,clearcoatRoughness:.05}),128));
    const wd=once('wood',()=>px(512,(u,v)=>{const w=fbm(N,u*3,v*14,3)*2.4,g=Math.sin((v*16+w*3)*3.1)*.5+.5,f=N(u*6,v*230);return mx([146,92,48],[198,142,86],g*.7+f*.35)}));
    const bd=mk('board');add(bd,box(178,12,158,8),std({map:wd,roughness:.58,bumpMap:wd,bumpScale:.25}),0,-6,0); wd.repeat.set(1/178,1/158);wd.offset.set(.5,.5);
    const kf=new T.Group(),bl=new T.Shape();bl.moveTo(0,0);bl.lineTo(0,82);bl.quadraticCurveTo(-17,60,-17,0);const bm=add(kf,new T.ExtrudeGeometry(bl,{depth:1.1,bevelThickness:.3,bevelSize:.3,bevelSegments:1}),steel);add(kf,box(10,6,48,2.4),std({color:col(44,30,24),roughness:.5}),-6,.5,0).rotation.x=0;kf.children[1].position.set(-7,0,0);kf.children[1].rotation.x=1.571;kf.children[1].position.y=-25;kf.rotation.x=-1.571;kf.position.set(80,1.5,18);bd.add(kf);
    // liquids
    const rip=once('rip',()=>{const H=(u,v)=>fbm(N,u*8,v*8,3);return px(256,(u,v)=>{const e=1/256,a=(H(u+e,v)-H(u-e,v))*14,b=(H(u,v+e)-H(u,v-e))*14;return[128+a*127,128+b*127,255]},0)});
    for(const k in parts){ const nm=rip.clone();nm.repeat.set(2,2);const g=new T.Group(),m=phy({transparent:true,roughness:.05,normalMap:nm,normalScale:new T.Vector2(.15,.15),envMapIntensity:1.25,depthWrite:false}),a=new T.Mesh(discG(5,.012,.012,9),m);a.receiveShadow=true;const om=phy({color:col(236,178,40),transparent:true,opacity:.5,roughness:.04,clearcoat:1,normalMap:nm,normalScale:new T.Vector2(.1,.1),depthWrite:false}),b=new T.Mesh(discG(6,.07,.03,9),om);b.receiveShadow=true;g.add(a,b);parts[k].add(g);liq[k]={g,a,m,nm,b,om,x:0,y:0} }
    // many small things
    const im=(k,g,m,n)=>{const a=new T.InstancedMesh(g,m,n);a.instanceColor=new T.InstancedBufferAttribute(new Float32Array(n*3).fill(1),3);a.castShadow=a.receiveShadow=true;a.frustumCulled=false;a.count=0;a.max=n;scene.add(a);inst[k]=a};
    im('rice',(()=>{const g=new T.SphereGeometry(1,10,8);g.scale(1,.36,.38);return g})(),phy({roughness:.42,clearcoat:.25}),1400);
    im('dot',new T.BoxGeometry(1.5,1.3,1.5),std({roughness:.35}),900); im('curd',rough(new T.IcosahedronGeometry(5.6,2),.7,2.2),phy({roughness:.42,clearcoat:.3}),400); im('dice',box(8,7,8,1.4),phy({roughness:.42,clearcoat:.4}),700);
    im('bub',new T.SphereGeometry(1,12,8,0,6.283,0,1.571),phy({color:0xffffff,transparent:true,opacity:.42,roughness:.02,clearcoat:1,depthWrite:false}),260); inst.bub.castShadow=false;
    const sm=dr(128,(x,n)=>{const g=x.createRadialGradient(64,64,0,64,64,64);g.addColorStop(0,'rgba(255,255,255,.8)');g.addColorStop(1,'rgba(255,255,255,0)');x.fillStyle=g;x.fillRect(0,0,n,n)}); for(let i=0;i<60;i++){const s=new T.Sprite(new T.SpriteMaterial({map:sm,transparent:true,opacity:0,depthWrite:false}));s.visible=false;s.userData.l=0;scene.add(s);steam.push(s)}
    spoon=new T.Group();add(spoon,new T.CylinderGeometry(2,2.4,120,12),std({map:wd.clone(),color:col(222,186,140),roughness:.6}),0,68,0);const sb=add(spoon,new T.SphereGeometry(11,24,14),std({color:col(206,160,108),roughness:.6}),0,6,0);sb.scale.set(1,.9,.4);spoon.visible=false;scene.add(spoon);
    ring=new T.Mesh(new T.RingGeometry(.96,1,80),new T.MeshBasicMaterial({color:0xffc233,transparent:true,opacity:.95}));ring.rotation.x=-1.571;scene.add(ring);
  }
  function init(c){ cv=c; R=new T.WebGLRenderer({canvas:c,antialias:true,powerPreference:'high-performance'}); R.outputColorSpace=S; R.toneMapping=T.ACESFilmicToneMapping; R.toneMappingExposure=.92; R.shadowMap.enabled=true; R.shadowMap.type=T.PCFSoftShadowMap; scene=new T.Scene(); cam=new T.PerspectiveCamera(22,2,100,5000); room(); }
  let pr=0; const setPR=v=>{pr=v;R.setPixelRatio(v);w=0};
  function fit(){ const W=cv.clientWidth,H=cv.clientHeight; if(W===w&&H===h||!W) return; if(!pr) R.setPixelRatio(pr=Math.min(1.75,devicePixelRatio||1)); w=W;h=H;R.setSize(W,H,false);const a=W/H;cam.aspect=a;const D=Math.max(750/(.3888*a),1160);cam.position.set(0,Math.sin(.99)*D,Math.cos(.99)*D+8);cam.lookAt(0,0,10);cam.updateProjectionMatrix() }
  const org=k=>{const l=lift[k]||[0,0,0];return k==='top'?[-MID[0],0,-MID[1]]:[AT[k][0]-MID[0]+l[0],SP[k].b+l[1],AT[k][1]-MID[1]+l[2]]};

  const M4=new T.Matrix4(),Q=new T.Quaternion(),P3=new V3(),S3=new V3(),EU=new T.Euler(),cc=new C3();
  function put(k,x,y,z,rx,ry,rz,s,c,sy=s,sz=s){const a=inst[k];if(a.count>=a.max)return;P3.set(x,y,z);Q.setFromEuler(EU.set(rx,ry,rz,'YXZ'));S3.set(s,sy,sz);a.setMatrixAt(a.count,M4.compose(P3,Q,S3));if(c)a.setColorAt(a.count,cc.setRGB(c[0]/255,c[1]/255,c[2]/255,S));a.count++}
  function liquid(k,v,t,sim){ const L=liq[k],W=k==='board'||k==='top'?60:SP[k].W, s=SP[k], ml=v.water; if(!L) return; L.a.visible=ml>1; L.b.visible=v.oil>1;
    const lv=Math.min(k==='plate'?7:(s.H||4)-3,World.level(v)); 
    if(ml>1){ let c=[150,186,196],a=Math.min(.62,.2+lv*.012); const q=ml+1, ad=(o,f,l)=>{c=mx(c,o,f);a=Math.min(.97,a+l)}, G=(n,f)=>Cook.get(v,n).reduce((r,i)=>r+i.g*f(i),0);
      const st=G('rice',i=>i.cook*.3+i.mush); ad([236,232,216],st/q*3,st/q*2); if(v.milk) ad([250,247,238],v.milk/q*1.3,v.milk/q); const f=Cook.g(v,'flour'); if(f) ad([236,222,190],f/q*2.5,f/q*2);
      const e=G('egg',i=>i.beat?1:0); if(e) ad([246,200,92],e/q*1.5,e/q*2); const m=G('tomato',i=>i.cook*.5+i.mush); if(m) ad([190,52,20],m/q*1.6,m/q); const o=G('choc',i=>Math.min(1,i.cook)); if(o) ad([74,38,22],o/q*9,o/q*6); const p=Cook.g(v,'chilli'); if(p) ad([184,48,16],p/q*14,p/q*14); const su=G('sugar',i=>i.brown); if(su) ad([150,80,20],su/q*8,su/q*4);
      const set=v.items.some(i=>i.k==='egg'&&i.beat&&i.cook>.6&&i.scr<.4)&&v.milk>20, rr=s.c?Math.min(W,Math.sqrt(Math.max(.02,lv)/s.c)*W*(k==='bowl'?1.02:1)):W+1.5, need=Math.sqrt(ml)*(k==='board'?6:9.5), r=Math.min(rr,need), off=Math.max(0,rr-r), d=Math.hypot(L.x,L.y)||1, z=Math.min(1,off/d);
      L.a.position.set(L.x*z,Math.max(.7,lv),L.y*z);L.a.scale.set(r/1.0,60,r);L.m.color.copy(col(...c));L.m.opacity=set?1:a;L.m.roughness=set?.32:lerp(.04,.22,a-.6);L.m.normalScale.setScalar(set?.05:v.heat&&v.T>96?.95:v.heat&&v.T>70?.35:.1);if(sim)L.nm.offset.set(t*.00003*(1+(v.T>90?v.heat*4:0)),t*.00002) }
    if(v.oil>1){ const r=Math.min(W*.97,Math.sqrt(v.oil)*11),d=Math.hypot(L.ox||0,L.oy||0)||1,z=Math.min(1,Math.max(0,W-r)/d),big=ml>15; L.b.position.set((L.ox||0)*z,Math.max(.9,ml>1?lv+.6:Math.min(14,v.oil*.0236+.5)),(L.oy||0)*z); L.b.scale.set(big?r*.55:r,30,big?r*.55:r); L.om.opacity=big?.28:.5; } }
  function frame(t,V,st){ fit(); const seen=new Set(), calm=st.calm; for(const k in inst) inst[k].count=0;
    for(const k in lift){const l=lift[k];if(!l.on){for(let i=0;i<3;i++)l[i]*=.72;if(Math.abs(l[0])+l[1]+Math.abs(l[2])<.5)delete lift[k]}}
    for(const k in parts){ const o=org(k);parts[k].position.set(...o); }
    for(const k in V){ const v=V[k], o=org(k); if(k!=='top') liquid(k,v,t,!calm);
      for(const q of st.lists[k]||[]){ const {p,l,s}=q; let x,y,z; if(p.held){x=p.held[0];y=p.held[1];z=p.held[2]} else {x=o[0]+p.x;y=o[1]+p.z;z=o[2]+p.y}
        if(s.t==='rice'){const L=(5+Math.min(l.hyd,2.4)*1.5)*(.9+p.q*.2)*(1-l.mush*.35),W=.92+l.hyd*.12+l.mush*.5,c=mx([244,238,220],[255,253,246],l.cook),b=tint(l.brown);put('rice',x,y,z,0,p.a,(p.q-.5)*.5,L,c.map((n,i)=>n*b[i]/255*(.93+p.q*.07)),L*W,L*W)}
        else if(s.dot){const b=Cook.ING[l.k].col,c=tint(l.brown);put('dot',x,y+.6,z,p.q*3,p.a,0,l.k==='chilli'?1.05:.8,b.map((n,i)=>n*c[i]/255))}
        else if(s.t==='curd'){const c=tint(l.brown),b=mx([255,214,92],[255,238,176],p.q);put('curd',x,y,z,p.q*6,p.a,p.q*3,.8+p.q*.45,b.map((n,i)=>n*c[i]/255),.6+p.q*.3)}
        else if(s.t==='bit'&&l.size<=.1){const c=tint(l.brown),b=mx(flesh[l.k],l.k==='onion'?[226,178,112]:l.k==='fish'?[252,244,232]:flesh[l.k],l.cook*.8),th=l.k==='onion'?.32:.8;put('dice',x,y,z,(p.q-.5)*.6,p.a,(p.q-.5)*.8,.85+p.q*.35,b.map((n,i)=>n*c[i]/255*(.92+p.q*.1)),th*(1-l.mush*.3))}
        else { const key=l.k+s.t+l.size; let m=meshes.get(p); if(!m||m.key!==key){ if(m) scene.remove(m.g); m={key,g:build(q)}; meshes.set(p,m); scene.add(m.g); } seen.add(p); dress(m.g,q,v); m.g.position.set(x,y+(s.flat?.9+p.q*.5:0),z); m.g.rotation.y=-p.a; if(s.whole&&(l.k==='tomato'||l.k==='potato'||l.k==='onion')||s.t==='shell') m.g.rotation.z=(p.roll||0); }
      }
      if(k in fl){ const f=fl[k];f.visible=v.heat>0;if(v.heat)f.children.forEach((c,i)=>{const q=calm?1:.88+Math.sin(t*.021+i*2.1)*.1+Math.sin(t*.037+i*5)*.07;c.scale.set([0,.7,.95,1.15][v.heat],[0,.55,1,1.55][v.heat]*q,[0,.7,.95,1.15][v.heat])}); knob[k].rotation.y+=(-v.heat*.8-knob[k].rotation.y)*.25;
        const boil=v.heat&&v.T>93&&v.water>8; if(boil){const lv=o[1]+Math.min(43,World.level(v)),n=(v.T>98?18:5)*v.heat;for(let i=0;i<n;i++){const ph=((calm?0:t*.0017)+i*.618)%1,f=rnd(i*97+((calm?0:t*.0017)+i*.618|0)*31+5),a=f()*6.283,d=Math.sqrt(f())*(SP[k].W-5),r=(1.5+f()*3.6)*Math.sin(ph*3.14);put('bub',o[0]+Math.cos(a)*d,lv-.3,o[2]+Math.sin(a)*d,0,0,0,Math.max(.01,r),null,Math.max(.01,r*.75))}}
        const br=Math.max(0,...v.items.map(i=>i.brown)); if(!calm&&st.run&&((v.T>84&&v.water>3&&Math.random()<.05+v.heat*.05)||(br>.85&&v.T>120&&Math.random()<.2)||(v.T>130&&v.items.length&&Math.random()<.03))){const s=steam.find(s=>!s.visible);if(s){s.visible=true;s.userData={l:1,d:br>.85,s:Math.random()*9};s.position.set(o[0]+(Math.random()-.5)*90,o[1]+40,o[2]+(Math.random()-.5)*80)}} } }
    for(const s of steam) if(s.visible){const u=s.userData;u.l-=.0085;s.position.y+=1.5;s.position.x+=Math.sin(u.l*9+u.s)*.5;const q=34+(1-u.l)*95;s.scale.set(q,q,1);s.material.opacity=Math.sin(Math.max(0,u.l)*3.14)*(u.d?.34:.15);s.material.color.set(u.d?0x2b2828:0xffffff);if(u.l<=0)s.visible=false}
    for(const [p,m] of meshes) if(!seen.has(p)){scene.remove(m.g);m.g.traverse(q=>{if(q.isMesh)for(const a of[].concat(q.material))if(m.g.userData.m?.includes(a)||a===m.g.userData.d||a===m.g.userData.w||a===m.g.userData.y)a.dispose()});meshes.delete(p)}
    for(const k in inst){inst[k].instanceMatrix.needsUpdate=true;inst[k].instanceColor.needsUpdate=true}
    if(st.spoon){const o=org(st.spoon.v);spoon.visible=true;spoon.position.set(o[0]+st.spoon.x,o[1],o[2]+st.spoon.y);spoon.rotation.set(.34,Math.atan2(st.spoon.x,st.spoon.y),.2,'YXZ')} else spoon.visible=false;
    const so=org(st.sel),sr=st.sel==='board'?0:SP[st.sel].O+5; ring.visible=!st.photo&&sr>0; if(sr){ring.position.set(so[0],AT[st.sel][1]<228?10.6:.8,so[2]);ring.scale.set(sr,sr,1)}
    if(!st.photo) R.render(scene,cam) }

  // ---- finding things under the pointer ----
  const ray=new T.Raycaster(), pt=new T.Vector2();
  function aim(cx,cy){const r=cv.getBoundingClientRect();pt.set((cx-r.left)/r.width*2-1,1-(cy-r.top)/r.height*2);cam.updateMatrixWorld();ray.setFromCamera(pt,cam);return ray.ray}
  const inside=(cx,cy)=>{const r=cv.getBoundingClientRect();return cx>=r.left&&cx<=r.right&&cy>=r.top&&cy<=r.bottom};
  const on=(r,y)=>{const t=(y-r.origin.y)/r.direction.y;return[r.origin.x+r.direction.x*t,y,r.origin.z+r.direction.z*t]};
  function vessel(cx,cy){ const r=aim(cx,cy); let best=null; for(const k in AT){const s=SP[k],o=org(k);for(const h of[s.H,0]){const q=on(r,s.b+h),x=q[0]-o[0],y=q[2]-o[2];if(s.box?x>s.box[0]&&x<s.box[2]&&y>s.box[1]&&y<s.box[3]:Math.hypot(x,y)<s.O+(h?0:-8)){const f=on(r,s.b+2);best=best||{k,x:f[0]-o[0],y:f[2]-o[2]}}}} return best }
  const spot=(cx,cy)=>{const q=on(aim(cx,cy),0);return{k:'top',x:q[0]+MID[0],y:q[2]+MID[1]}};
  function pick(cx,cy,lists){ const r=aim(cx,cy),v=new V3(),n=new V3(); let b=null,bd=1e9; for(const k in lists){const o=org(k);for(const q of lists[k]){const {p,s}=q;if(!s.grab)continue;v.set(o[0]+p.x,o[1]+p.z,o[2]+p.y);if(s.flat){const f=on(r,o[1]+3);if(Math.hypot(f[0]-v.x,f[2]-v.z)<s.r*.95){const d=r.origin.distanceTo(n.set(...f))+6;if(d<bd){bd=d;b=q}}continue}const d2=r.distanceToPoint(v),R=s.r*1.12+(s.r<7?2:0);if(d2<R){const d=r.origin.distanceTo(v)-s.r;if(d<bd){bd=d;b=q}}}} return b }
  const hold=(cx,cy,y)=>on(aim(cx,cy),y);
  function label(k){const v=new V3(AT[k][0]-MID[0],0,AT[k][1]-MID[1]+(SP[k].box?86:AT[k][1]<228?80:84)).project(cam);return[(v.x+1)/2*w,(1-v.y)/2*h]}
  function knobAt(cx,cy){const q=on(aim(cx,cy),18);for(const k in knob)if(Math.hypot(q[0]-knob[k].position.x,q[2]-knob[k].position.z)<18)return k}

  // ---- pictures ----
  function snap(sc,c,out,bg){ const z=Math.min(cv.width,cv.height);c.aspect=cv.width/cv.height;c.updateProjectionMatrix();R.render(sc,c);const x=out.getContext('2d');x.clearRect(0,0,out.width,out.height);x.drawImage(cv,(cv.width-z)/2,(cv.height-z)/2,z,z,0,0,out.width,out.height) }
  function photo(out,V,st){ frame(0,V,{...st,photo:1}); const o=org('plate'),c=new T.PerspectiveCamera(26,1,10,3000);c.position.set(o[0],330,o[2]+290);c.lookAt(o[0],2,o[2]);snap(scene,c,out) }
  function icon(k,out){ fit(); const s=new T.Scene();s.environment=scene.environment;s.background=new C3().setRGB(24/255,122/255,114/255,S);const l=new T.DirectionalLight(0xfff1dc,2.6);l.position.set(-60,90,60);s.add(l);const g=new T.Group();s.add(g);let Z=122,Y=0;
    const glass=()=>phy({color:0xffffff,transparent:true,opacity:.2,roughness:.03,clearcoat:1,side:T.DoubleSide,envMapIntensity:1.6,depthWrite:false});
    const jar=(c,lid,tex)=>{const f=add(g,new T.CylinderGeometry(15.6,15.6,27,40),std({color:col(...c),roughness:.95,bumpMap:grain(),bumpScale:tex}),0,-5,0);g.add(lathe([[0,-20],[15,-20],[17,-18],[17,14],[14,18],[14,21]],glass()));add(g,new T.CylinderGeometry(15.5,15.5,7,48),lid==='s'?std({color:col(206,209,211),metalness:1,roughness:.28}):std({color:col(...lid),roughness:.42}),0,23,0)};
    const wat=phy({color:col(170,206,216),transparent:true,opacity:.65,roughness:.03,clearcoat:1}), stl=std({color:col(212,215,217),metalness:1,roughness:.24,side:T.DoubleSide});
    if(k==='rice')jar([240,234,214],'s',2.5);else if(k==='flour')jar([232,212,174],[150,98,52],.6);else if(k==='sugar')jar([250,250,248],[178,40,28],2);else if(k==='salt')jar([238,242,244],[42,84,140],1.4);else if(k==='chilli')jar([172,34,14],'s',.8);
    else if(k==='oil'){add(g,new T.CylinderGeometry(11,11,33,40),phy({color:col(226,160,22),transparent:true,opacity:.86,roughness:.05,clearcoat:1}),0,-6,0);g.add(lathe([[0,-24],[12,-24],[12.6,-22],[12.6,10],[5,20],[5,27]],glass()));add(g,new T.CylinderGeometry(5.8,5.8,7,24),std({color:col(150,36,26),roughness:.4}),0,29,0)}
    else if(k==='milk'){g.add(lathe([[0,-23],[12.5,-23],[13.5,-21],[13.5,8],[7,17],[7,25],[8.5,26],[8.5,28]],phy({color:col(250,249,244),roughness:.14,clearcoat:1})));add(g,new T.CylinderGeometry(9,9,3.4,30),std({color:col(40,90,150),roughness:.35,metalness:.4}),0,29,0)}
    else if(k==='water'){g.add(lathe([[0,-20],[13,-20],[14,-18],[17,20],[18,21],[16.6,20],[13,-17],[0,-17]],stl));const a=add(g,new T.CircleGeometry(16,40),wat,0,14,0);a.rotation.x=-1.571;Y=8}
    else if(k==='jug'){g.add(lathe([[0,-23],[14,-23],[21,-14],[21,2],[13,14],[14,24],[16,25],[12.4,24],[11.6,14],[0,14]],std({color:col(196,138,62),metalness:1,roughness:.3,side:T.DoubleSide})));const a=add(g,new T.TorusGeometry(12,2.2,12,30,3.4),std({color:col(196,138,62),metalness:1,roughness:.3}),18,5,0);a.rotation.z=-1.7;g.rotation.y=-.3}
    else if(k==='egg'){const m=build({l:{k:'egg'},s:{t:'shell'},p:{q:.5}});m.rotation.set(0,.4,-.7);m.scale.setScalar(1.15);g.add(m)}
    else{const m=whole(k);m.scale.setScalar(k==='fish'?.82:1.12);if(k==='choc'){m.position.y=9;m.rotation.set(.35,.5,0)}if(k==='fish'){m.rotation.set(1.0,.25,0);m.position.y=6}if(k==='tomato')m.rotation.x=.35;g.add(m)}
    const c=new T.PerspectiveCamera(26,1,1,900);c.position.set(0,46+Y*3,Z);c.lookAt(0,k==='choc'||k==='fish'?0:2,0);snap(s,c,out) }
  return {get cam(){return cam},init,frame,photo,icon,pick,vessel,spot,hold,label,knobAt,inside,lift,AT,MID,setPR,liq,get size(){return[w,h]},stats:()=>R.info.render};
})();
