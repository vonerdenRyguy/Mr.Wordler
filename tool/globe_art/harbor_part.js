// The harbor: the Great Lantern, the pier, the boats and flags, the DOCK's
// boathouse and the great shell. make_town_life.py puts this between
// town_buildings_part.js and town_life_part.js.
// A sheet of [nu] by [nv] points, coloured point by point: at(u,v) gives [x,y,z,colour].
function sheetG(nu,nv,at){const P=[],K=[],I=[],q=new T.Color();for(let i=0;i<=nu;i++)for(let j=0;j<=nv;j++){const[x,y,z,c]=at(i/nu,j/nv);P.push(x,y,z);q.set(c);K.push(q.r,q.g,q.b);if(i<nu&&j<nv){const a=i*(nv+1)+j,b=a+nv+1;I.push(a,b,a+1,b,b+1,a+1)}}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('color',new T.Float32BufferAttribute(K,3));g.setIndex(I);g.computeVertexNormals();return g}
const sheetM=(o={})=>new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.85,...o});
const blendC=(a,b,k)=>'#'+C(a).lerp(C(b),Math.min(1,Math.max(0,k))).getHexString();
const foam=(g,x,z,w,d,r=.035)=>add(g,new T.TorusGeometry(1,r/Math.max(w,d),8,40),mat('#ffffff',{emissive:'#cfeeff',emissiveIntensity:.35}),x,.015,z,m=>{m.rotation.x=Math.PI/2;m.scale.set(w,d,w*.5)});
const rope=(g,a,b,sag=.12,r=.018)=>{const p=V3(...a),q=V3(...b),m=p.clone().lerp(q,.5);m.y-=sag*2;add(g,new T.TubeGeometry(new T.QuadraticBezierCurve3(p,m,q),14,r,7),mat('#dcc294'),0,0,0)};
const coil=(g,x,y,z,r=.13)=>{for(let i=0;i<3;i++)add(g,new T.TorusGeometry(r-i*.012,.026,8,22),mat(i%2?'#dcc294':'#c9ab76'),x,y+.02+i*.04,z,m=>{m.rotation.x=Math.PI/2})};
const crate=(g,x,y,z,s=.34,r=0)=>{const k=new T.Group();add(k,rbox(s*.94,s*.94,s*.94,.01),mat('#7d5232'),0,.01,0);for(let i=0;i<4;i++)for(const[a,b]of[[0,s/2],[1,s/2]])add(k,rbox(a?.035:s,s/4-.015,a?s:.035,.01),mat(i%2?'#b98a55':'#a97a48'),a?b:0,i*s/4+.01,a?0:b);for(const q of[-1,1])add(k,rbox(.055,s,.03,.01),mat('#c79a62'),q*(s/2-.03),0,s/2+.022);k.position.set(x,y,z);k.rotation.y=r;g.add(k);return k};
const barrel=(g,x,z,s=1)=>{const k=new T.Group(),p=[];for(let i=0;i<=10;i++){const t=i/10;p.push(new T.Vector2(.14+.035*Math.sin(t*Math.PI),t*.42))}add(k,new T.LatheGeometry(p,24),mat('#9c6a3c'),0,0,0);for(let i=0;i<12;i++){const a=i/12*TAU;add(k,box(.008,.38,.01),mat('#6f4526'),Math.sin(a)*.172,.21,Math.cos(a)*.172,m=>{m.rotation.y=a})}for(const y of[.08,.34])add(k,cyl(.17,.17,.035,24),mat('#59636d'),0,y,0);add(k,cyl(.13,.13,.02,20),mat('#b98a55'),0,.42,0);k.position.set(x,0,z);k.scale.setScalar(s);g.add(k)};
const lifebuoy=(g,x,y,z,r=.17,f)=>{for(let i=0;i<8;i++)add(g,new T.TorusGeometry(r,r*.32,10,8,TAU/8),mat(i%2?'#fff7ea':'#e2473a'),x,y,z,m=>{m.rotation.z=i*TAU/8;if(f)f(m)})};
const gull=(g,x,y,z,s=1)=>{const k=new T.Group();add(k,ball(.1,3),mat('#ffffff'),0,.12,0,m=>{m.scale.set(1.5,.85,.8)});add(k,ball(.065,3),mat('#ffffff'),.12,.24,0);add(k,new T.ConeGeometry(.02,.08,8),mat('#f2a33a'),.2,.235,0,m=>{m.rotation.z=-Math.PI/2});for(const q of[-1,1]){add(k,ball(.08,3),mat('#a9b4c0'),-.05,.14,q*.06,m=>{m.scale.set(1.6,.6,.35)});add(k,ball(.011),mat('#1f1a18'),.15,.255,q*.05);add(k,cyl(.008,.008,.07,5),mat('#f2a33a'),0,.03,q*.03)}k.position.set(x,y,z);k.scale.setScalar(s);g.add(k)};
// A hull of overlapping planks, [L] long: the top one painted, a rail round it.
function hull(L,W,H,paint,wood='#a86f40'){const g=new T.Group(),half=u=>W*Math.pow(Math.max(0,1-Math.pow(Math.abs(u*2-1),u>.5?2.1:3.4)),.62),top=u=>H*(1+.42*Math.pow(Math.abs(u*2-1),2.4)*(u>.5?1.25:.8)),N=5;
 for(const s of[-1,1])for(let k=0;k<N;k++)add(g,sheetG(44,3,(u,v)=>{const t=(k+v)/N,w=half(u)*Math.pow(t*.86+.14,.42)+(1-v)*.022;return[(u-.5)*L*(.86+.14*t),top(u)*t,s*w,k==N-1?paint:blendC(wood,'#6b4025',hsh(k,s,3)*.35+(1-v)*.15)]}),sheetM(),0,0,0);
 add(g,sheetG(40,8,(u,v)=>[(u-.5)*L*.94,top(u)*.62,(v*2-1)*half(u)*.86,v*8%2<1?'#c89a62':'#b98a55']),sheetM(),0,0,0);
 for(const s of[-1,1]){const c=new T.CatmullRomCurve3(Array.from({length:23},(_,i)=>{const u=i/22;return V3((u-.5)*L,top(u)+.005,s*half(u))}));add(g,new T.TubeGeometry(c,60,.027,8),mat('#f3e2c0'),0,0,0)}
 return g}
const cloth=(c,seam)=>(u,v,shade=0)=>blendC(blendC(c,'#ffffff',.12*Math.sin(u*5+v*3)),seam,(Math.abs((v*5)%1-.5)>.45?.35:0)+shade);
function flagE(c,h=1.5){const g=new T.Group();add(g,cyl(.028,.04,h,12),mat('#e9dcc2'),0,h/2,0);add(g,ball(.06,3),mat('#ffd257'),0,h+.03,0);for(const y of[.08,.16])add(g,cyl(.055,.06,.05,12),mat('#8a5a34'),0,y,0);
 add(g,sheetG(26,10,(u,v)=>{const k=u*(.6+.4*u);return[.03+u*.78,h-.06-v*.46*(1-.12*u)-.05*u,.09*k*Math.sin(u*8.5-v*1.1),blendC(c,sh(c,-.35),.4*c01(.5+.5*Math.cos(u*8.5-v*1.1))+(v>.93||v<.07?.25:0))]}),sheetM(),0,0,0);stones(g,[[.1,.05,.07],[-.09,.04,.06]]);return g}
function shipE(c){const g=new T.Group(),k=hull(1.75,.36,.4,c);add(k,rbox(.12,.05,.56,.02),mat('#d9b27a'),-.42,.3,0);add(k,rbox(.12,.05,.6,.02),mat('#d9b27a'),.3,.3,0);add(k,cyl(.026,.036,1.75,12),mat('#8a5a34'),.08,1.1,0);add(k,lying(.02,.024,.86),mat('#8a5a34'),-.34,.62,0);
 // The mainsail behind the mast and a cream jib before it, both full of wind.
 const m=cloth(c,sh(c,-.4)),j=cloth('#fff4de','#d8b98a');
 add(k,sheetG(22,26,(u,v)=>{const w=.8*Math.pow(1-v,.8);return[.05-u*w,.66+v*1.22+u*.05,.17*Math.sin(u*Math.PI*.8)*(1-v*.6),m(u,v)]}),sheetM({emissive:c,emissiveIntensity:.12}),0,0,0);
 add(k,sheetG(18,24,(u,v)=>{const x0=.14+.02*v;return[x0+u*(1-v)*.72,.52+v*1.2+u*(1-v)*.04,.14*Math.sin(u*Math.PI*.8)*(1-v),j(u,v)]}),sheetM({emissive:'#fff0d0',emissiveIntensity:.12}),0,0,0);
 rope(k,[.86,.55,0],[.1,1.94,0],0,.008);rope(k,[-.8,.5,0],[.06,1.94,0],0,.008);
 add(k,sheetG(12,3,(u,v)=>[.09-u*.3,1.98-v*.1*(1-u),.03*Math.sin(u*7),'#fff4de']),sheetM(),0,0,0);
 lifebuoy(k,-.1,.24,.4,.085);barrel(k,-.62,0,.5);k.children[k.children.length-1].position.y=.27;k.rotation.y=.32;k.position.y=-.05;g.add(k);foam(g,0,0,.9,.38);foam(g,-.08,.05,1.08,.5,.016);return g}
function canoeE(){const g=new T.Group(),k=hull(1.7,.25,.3,'#ef6a5a','#c4553f');for(const x of[-.36,.36])add(k,rbox(.13,.035,.4,.015),mat('#e8c795'),x,.26,0);add(k,new T.CapsuleGeometry(.018,1.1,4,8),mat('#e8c795'),.1,.4,.12,m=>{m.rotation.z=1.38});add(k,ball(.1),mat('#e8c795'),.7,.5,.12,m=>{m.scale.set(1.5,.7,.2)});k.rotation.y=.22;k.position.y=-.03;g.add(k);foam(g,0,0,.88,.3);return g}
// The village's own pier: old planks on roped posts, a lamp at its end.
function pierE(L=3.6,lamps=1){const g=new T.Group(),W=.54,n=Math.round(L*5);
 for(let i=0;i<n;i++)add(g,rbox(W*2+.1*hsh(i,1,1),.075,L/n-.022,.016),mat(blendC('#c9995f','#8f6a48',hsh(i,4,8))),(hsh(i,2,2)-.5)*.07,.34+.018*hsh(i,5,1),-.2+i*L/n,m=>{m.rotation.y=(hsh(i,3,3)-.5)*.07});
 for(let i=0;i<n;i++)for(const s of[-1,1])add(g,ball(.014),mat('#4b3a2c'),s*W*.78,.43,-.2+i*L/n);
 const c=Math.round(L/1.03);for(const s of[-1,1]){add(g,box(.09,.1,L-.1),mat('#6f4a2c'),s*W*.78,.27,L/2-.3);let last;
  for(let i=0;i<=c;i++){const z=-.05+i*(L-.25)/c,h=.78+.1*hsh(i,s,6),x=s*(W+.1);add(g,cyl(.082,.1,h,14),mat('#7d5636'),x,h/2,z,m=>{m.rotation.z=(hsh(i,s,2)-.5)*.07});add(g,cyl(.086,.104,.13,14),mat('#4c5a3c'),x,.06,z);add(g,cyl(.07,.082,.03,14),mat('#d0a877'),x,h+.01,z);for(const y of[.1,.135,.17])add(g,new T.TorusGeometry(.09,.018,7,16),mat('#e2caa0'),x,h-y,z,m=>{m.rotation.x=Math.PI/2});
   if(last)rope(g,last,[x,h-.13,z],.09,.02);last=[x,h-.13,z];if(i>1)foam(g,x,z,.15,.13,.016)}}
 for(const s of lamps?[-1,1]:[]){const l=lamp(.72);l.position.set(s*(W+.1),.72,L-.3);g.add(l)}
 barrel(g,.3,1.75,.95);g.children[g.children.length-1].position.y=.42;coil(g,-.28,.42,1.2);if(L>3)crate(g,-.27,.42,2.35,.28,.2);gull(g,W+.1,.86,1.02,.8);return g}
// The DOCK word: a boathouse with a boat waiting on its slip.
function dockG(){const g=new T.Group(),w=2.1,wall='#4f9db0',trim='#fff3dc',roof='#a4583c';
 for(let i=0;i<13;i++)add(g,rbox(.2,.07,.62+.1*hsh(i,1,1),.015),mat(blendC('#c9995f','#94704e',hsh(i,2,5))),-1.24+i*.207,.01,.2);
 for(let i=0;i<5;i++)add(g,cyl(.06,.07,.2,12),mat('#7d5636'),-1.26+i*.63,.09,.5);
 add(g,rbox(w-.04,1.05,1.5,.02),mat('#1f2a33'),0,.06,-.9);
 for(const s of[-1,1]){const x=s*(w/2-.2);add(g,rbox(.4,1.05,.12,.02),mat(sh(wall,-.1)),x,.06,-.06);for(let i=0;i<5;i++)add(g,rbox(.42,.19,.06,.015),mat(blendC(wall,'#8fc3cc',hsh(i,s,3)*.5)),x,.07+i*.207,.02,m=>{m.rotation.x=.06});add(g,rbox(.1,1.12,.14,.02),mat(trim),s*w/2,.04,.02);add(g,rbox(.09,1.0,.14,.02),mat(trim),s*.63,.06,.03)}
 add(g,rbox(w+.12,.13,.16,.02),mat(trim),0,1.03,.03);
 frontGable(g,0,w,1.16,mat(wall),roof,{z:-.02,over:.26,rise:1.0,trim,round:0,deep:1.75});
 add(g,cyl(.075,.075,1.86,14),mat('#c26a4a'),0,2.09,-.32,lie);lifebuoy(g,0,1.52,.14,.19);for(const s of[-1,1])add(g,rbox(.62,.05,.02,.01),mat(sh(wall,-.2)),s*.52,1.24,.02);
 // The boat's bow, out of the dark, on its two skids.
 for(const s of[-1,1])add(g,rbox(.09,.09,1.5,.02),mat('#8a5a34'),s*.26,.08,.05);
 const b=hull(1.45,.33,.36,'#ef5b49');b.rotation.y=-Math.PI/2;b.position.set(0,.13,.02);g.add(b);
 const l=lamp(.5);l.position.set(-.63,.92,.16);l.scale.setScalar(.34);g.add(l);
 // What a fisher leaves about: crates, a barrel, oars, a net hung to dry.
 crate(g,.98,.08,.34,.32,.25);crate(g,1.0,.4,.33,.24,-.2);barrel(g,1.36,.12,1);coil(g,-.78,.08,.36,.13);
 for(const q of[0,.13]){add(g,cyl(.02,.02,1.25,8),mat('#e8c795'),-1.24+q,.66,.02,m=>{m.rotation.z=-.1-q;m.rotation.x=-.14});add(g,rbox(.12,.32,.03,.03),mat('#ef5b49'),-1.18+q*1.9,1.16,-.07,m=>{m.rotation.z=-.1-q})}
 for(const x of[1.3,2.0])add(g,cyl(.03,.04,.95,8),mat('#7d5636'),x,.47,-.5);
 for(let i=0;i<=9;i++)rope(g,[1.32+i*.073,.9,-.5],[1.32+i*.073,.28+.08*Math.sin(i),-.44],0,.007);for(let j=0;j<8;j++)rope(g,[1.3,.88-j*.08,-.49],[2.0,.88-j*.08,-.49],.045,.007);for(let i=0;i<4;i++)add(g,ball(.05,2),mat(i%2?'#ffc93c':'#e2473a'),1.38+i*.18,.9,-.46);
 gull(g,.05,2.15,-.1,1);stones(g,[[-1.42,.34,.11],[1.62,.3,.09],[-1.55,.1,.07]]);g.add((k=>{k.position.set(-1.45,0,-.15);return k})(tuftOf(40,.22,.2,.42)));g.add((k=>{k.position.set(1.62,0,-.05);return k})(tuftOf(30,.2,.18,.36)));return g}
// The BOAT word: a small sailing boat up on its stocks, with what it will carry.
// [front] is only the near side of its hull, drawn over whoever stands in it.
function onStocks(paint,wood,L,W,H,front){const k=hull(L,W,H,paint,wood);if(front)[...k.children].forEach((m,i)=>{if(!((i>4&&i<10)||i==12))k.remove(m)});k.rotation.y=.2;k.position.set(-.18,.2,-.32);return k}
const boatHull=f=>onStocks('#ef6a5a','#a86f40',2.05,.42,.46,f);
function boatG(){const g=new T.Group(),h=sandHeap(1.62,.95,.13,5);h.position.z=-.2;g.add(h);
 for(const x of[-.78,.36])for(const s of[-1,1]){add(g,rbox(.1,.5,.1,.02),mat('#8a5a34'),x,.02,-.32+s*.37-x*.1,m=>{m.rotation.x=-s*.32});add(g,rbox(.13,.09,.2,.02),mat('#6f4a2c'),x,.03,-.32+s*.46-x*.1)}
 for(let i=0;i<5;i++)add(g,lying(.05,.05,.95),mat(i%2?'#b98a55':'#a5774a'),-1.0+i*.42,.07,-.3,m=>{m.rotation.set(Math.PI/2,0,0)});
 const k=boatHull();add(k,rbox(.13,.05,.68,.02),mat('#d9b27a'),-.5,.37,0);add(k,rbox(.13,.05,.72,.02),mat('#d9b27a'),.36,.37,0);
 add(k,cyl(.03,.042,2.0,12),mat('#8a5a34'),.12,1.3,0);add(k,lying(.022,.028,1.0),mat('#8a5a34'),-.36,.76,0);
 add(k,sheetG(30,30,(u,v)=>{const w=.94*Math.pow(1-v,.8);return[.09-u*w,.79+v*1.36+u*.05,.2*Math.sin(u*Math.PI*.8)*(1-v*.6),(v*5)%2<1?'#fff4de':blendC('#ef6a5a','#ff9a86',u)]}),sheetM({emissive:'#ffd9c0',emissiveIntensity:.1}),0,0,0);
 add(k,sheetG(20,26,(u,v)=>{const x0=.18+.02*v;return[x0+u*(1-v)*.78,.64+v*1.34+u*(1-v)*.04,.15*Math.sin(u*Math.PI*.8)*(1-v),blendC('#fff4de','#ecd3a6',(v*5)%1<.06?.5:.12*u)]}),sheetM({emissive:'#fff0d0',emissiveIntensity:.12}),0,0,0);
 rope(k,[1.0,.62,0],[.14,2.2,0],0,.009);rope(k,[-.94,.56,0],[.1,2.2,0],0,.009);
 add(k,sheetG(14,3,(u,v)=>[.13-u*.36,2.28-v*.13*(1-u),.04*Math.sin(u*7),'#ffc93c']),sheetM(),0,0,0);lifebuoy(k,-.62,.27,.43,.11);g.add(k);
 crate(g,1.12,.05,.16,.36,.2);crate(g,1.2,.41,.14,.27,-.25);crate(g,.74,.05,.36,.27,-.3);barrel(g,1.42,-.3,1.05);
 for(const[x,z,c]of[[-1.18,.34,'#f3e3c3'],[-.9,.45,'#e8d3a8']]){add(g,ball(.15,3),mat(c),x,.17,z,m=>{m.scale.set(1,1.1,.8)});add(g,cyl(.045,.065,.09,12),mat(c),x,.35,z)}
 coil(g,.42,.06,.5,.12);gull(g,-1.34,.32,-.42,.9);add(g,cyl(.06,.07,.34,10),mat('#7d5636'),-1.34,.16,-.42);const t=tuftOf(40,.2,.2,.45);t.position.set(1.5,.02,-.62);g.add(t);const t2=tuftOf(30,.18,.18,.38);t2.position.set(-1.52,.02,.05);g.add(t2);return g}
// The CANOE word: a canoe on two trestles by the river, its paddles beside it.
function canoeG(){const g=new T.Group(),z=-.35;for(const x of[-.62,.62]){for(const s of[-1,1])add(g,cyl(.035,.045,.62,10),mat('#7d5636'),x,.29,z+s*.2,m=>{m.rotation.x=-s*.34});add(g,rbox(.09,.07,.62,.02),mat('#a5774a'),x,.46,z)}
 const k=hull(2.25,.32,.36,'#f0a63c','#c4553f');for(const x of[-.5,0,.5])add(k,rbox(.12,.035,.52,.015),mat('#e8c795'),x,.31,0);
 for(let i=0;i<5;i++)for(const s of[-1,1])add(k,ball(.05,2),mat('#fff4de'),-.6+i*.3,.29,s*.325,m=>{m.scale.z=.4});k.position.set(0,.52,z);k.rotation.y=.08;g.add(k);
 for(const[x,r,c]of[[1.02,-.14,'#ef5b49'],[1.2,-.26,'#4fa3d1']]){const p=new T.Group();add(p,cyl(.022,.022,1.1,10),mat('#e8c795'),0,.75,0);add(p,rbox(.17,.38,.035,.015),mat(c),0,.06,0);add(p,ball(.035,2),mat('#e8c795'),0,1.31,0);p.rotation.set(-.2,0,r);p.position.set(x,.02,.02);g.add(p)}
 barrel(g,-1.22,.02,.85);coil(g,-.8,0,.26,.12);add(g,cyl(.15,.12,.24,18),mat('#8fa9b5'),-.36,.13,.26);add(g,new T.TorusGeometry(.13,.012,6,20,Math.PI),mat('#5c6e78'),-.36,.24,.26);add(g,ball(.07,2),mat('#7cc6e8'),-.36,.27,.26,m=>{m.scale.set(.6,1.3,.5);m.rotation.z=.4});
 stones(g,[[.62,.3,.09],[.85,.36,.06],[-1.3,.36,.07]]);bush(g,1.5,-.35,.7,'#58ab47','#ffd257');for(const[x,q]of[[-1.5,-.3],[.3,.34]]){const t=tuftOf(36,.2,.18,.42);t.position.set(x,0,q);g.add(t)}return g}
// A heap of sand with a ragged edge that thins out into the beach.
function sandHeap(rx,rz,h,seed=3){const a=sheetG(72,18,(u,v)=>{const q=u*TAU,edge=1+.13*Math.sin(q*3+seed)+.08*Math.sin(q*5+seed*2)+.04*Math.sin(q*9),r=v*edge,y=h*Math.pow(c01(1-v),.8)*(1+.25*Math.sin(q*2+v*5))-.015*v;return[Math.cos(q)*rx*r,y+.012*Math.sin(r*34+q),Math.sin(q)*rz*r,blendC('#f0d59c','#e2bd7c',.5+.5*Math.sin(r*34+q))]});const m=new T.Mesh(a,sheetM());m.receiveShadow=true;return m}
// One half of a scallop, [s] tall: ribs from its hinge, a wavy edge, rings of growth.
function scallop(s,c,deep=.34,ribs=11){return sheetG(150,34,(u,v)=>{const a=(u-.5)*2.72,rib=Math.cos((u*ribs)*TAU),t=Math.pow(v,.8),R=s*(1+.035*rib)*(1-.16*Math.pow(Math.abs(u*2-1),3)),z=deep*s*Math.sin(Math.min(1,v*1.02)*Math.PI*.86)*(1-.35*Math.pow(Math.abs(u*2-1),2))+.034*s*rib*t;
  const grow=.5+.5*Math.sin(v*26+Math.sin(u*9)),k=blendC(blendC(c,'#fff1e2',.72*Math.pow(1-v,1.6)+.22*(rib>0?1:0)*v),sh(c,-.2),.34*grow*grow*v+.3*c01(-rib)*t);return[Math.sin(a)*R*t,Math.cos(a)*R*t,z,k]})}
function shellBig(){const g=new T.Group(),c='#ff8f80';g.add(sandHeap(1.42,.78,.2));
 const up=new T.Group();add(up,scallop(1.32,c),sheetM({roughness:.45}),0,0,0);add(up,scallop(1.28,'#fff0ea',.3),sheetM({roughness:.28,emissive:'#ffc9c0',emissiveIntensity:.1}),0,0,.02);for(const s of[-1,1])add(up,rbox(.36,.17,.1,.05),mat('#ffb3a4'),s*.2,-.05,-.02,m=>{m.rotation.z=-s*.12});up.rotation.x=-.3;up.position.set(0,.12,-.36);g.add(up);
 const lo=new T.Group();add(lo,scallop(1.02,c,.26),sheetM({roughness:.5,side:T.DoubleSide}),0,0,0);lo.rotation.x=Math.PI/2-.12;lo.position.set(0,.36,-.32);lo.scale.set(1,.72,1);g.add(lo);
 add(g,scallop(.94,'#fff3ee',.16),sheetM({roughness:.3}),0,.4,-.3,m=>{m.rotation.x=Math.PI/2-.12;m.scale.y=.7});
 add(g,ball(.23,5),new T.MeshStandardMaterial({color:'#fffaf4',roughness:.12,metalness:.05,emissive:'#ffe3ea',emissiveIntensity:.28}),0,.55,-.0);
 // Sand drifted up over its foot, a starfish, small shells, beach grass.
 const d=sandHeap(.95,.3,.2,8);d.position.set(0,.02,.46);g.add(d);
 const star=new T.Group();for(let i=0;i<5;i++){const a=i/5*TAU;add(star,ball(.09,3),mat('#ffab3d'),Math.sin(a)*.09,0,Math.cos(a)*.09,m=>{m.scale.set(.62,.42,1.5);m.rotation.y=a})}add(star,ball(.075,3),mat('#ffbe5c'),0,.02,0,m=>{m.scale.y=.6});star.position.set(-.86,.12,.42);star.rotation.set(.25,.4,.1);g.add(star);
 for(const[x,z,s,q,r]of[[.82,.44,.24,'#b9a3e8',.4],[1.12,.12,.16,'#ffd08a',-.5],[.48,.68,.13,'#ffffff',.1],[-1.18,.1,.15,'#ffffff',.7]])add(g,scallop(s,q,.4,7),sheetM({roughness:.5}),x,.07,z,m=>{m.rotation.set(-.95,0,r)});
 for(const[x,z,n]of[[-1.2,-.3,46],[1.24,-.34,40]]){const t=tuftOf(n,.2,.24,.5);t.position.set(x,.03,z);g.add(t)}stones(g,[[1.36,.3,.06],[-1.05,.62,.05]],'#cfc4b4');return g}
// The Great Lantern: a whitewashed stone lighthouse on its rocks.
function lighthouse(){const g=new T.Group(),H=2.35,r=t=>mix(.66,.41,Math.pow(t,.85)),n=17;
 for(const[x,z,q,s]of[[-.72,.28,.36,3],[.7,.34,.4,8],[.05,.66,.3,12],[-.98,-.2,.3,17],[1.02,-.15,.3,21],[-.38,.62,.24,25],[.45,.72,.2,31],[-.5,-.6,.4,5],[.5,-.6,.4,7]]){const m=rockE(q,s,s%2?'#8f8d92':'#a19e9f');m.position.set(x,q*.3,z);m.castShadow=m.receiveShadow=true;g.add(m)}
 mossy(g,[[-.72,.36,.36,.24],[.62,.42,.42,.24],[.1,.3,.76,.17]]);
 add(g,cyl(.8,.9,.3,40),mat('#b4aca4'),0,.32,0);add(g,cyl(.76,.8,.06,40),mat('#d6cec2'),0,.49,0);
 add(g,cyl(r(1)-.05,r(0)-.05,H,32),mat('#d9cfc4'),0,.5+H/2,0);
 for(let i=0;i<n;i++){const t=(i+.5)/n,R=r(t),k=20,red=(i>=3&&i<7)||(i>=11&&i<15);for(let j=0;j<k;j++){const a=(j+(i%2)*.5)/k*TAU,v=hsh(i,j,4);if(Math.cos(a)<-.35)continue;add(g,rbox(R*TAU/k-.012,H/n-.012,.09,.02),mat(red?blendC('#d9493a','#f07a5e',v*.75):blendC('#fffaf0','#e2d6c6',v*.8)),Math.sin(a)*(R-.03),.5+i*H/n,Math.cos(a)*(R-.03),m=>{m.rotation.y=a})}}
 // Its door, up three steps, and two windows one over the other.
 arch(g,.42,.62,.12,mat('#c9bfb2'),0,.5,.6);arch(g,.3,.5,.12,mat('#2f7f86'),0,.5,.64);arch(g,.15,.09,.03,glow,0,.83,.77);add(g,ball(.025),mat('#ffd257'),.09,.7,.78);for(let i=0;i<3;i++)add(g,rbox(.62-.06*i,.1,.16,.02),mat(i%2?'#c9bfb2':'#b9afa3'),0,.4-i*.1,.82+i*.12);
 for(const[y,z]of[[1.42,.54],[2.1,.475]]){arch(g,.26,.36,.06,mat('#c9bfb2'),0,y,z);arch(g,.17,.27,.07,glow,0,y+.03,z+.02);add(g,box(.02,.26,.05),mat('#fffaf0'),0,y+.15,z+.08)}
 // The gallery on its brackets, with a rail.
 const y=.5+H;for(let i=0;i<14;i++){const a=i/14*TAU;add(g,rbox(.05,.18,.2,.015),mat('#5b4a44'),Math.sin(a)*.47,y-.12,Math.cos(a)*.47,m=>{m.rotation.y=a})}
 add(g,cyl(.64,.56,.1,40),mat('#7a5a48'),0,y+.08,0);add(g,cyl(.65,.65,.035,40),mat('#e9dcc6'),0,y+.145,0);
 for(let i=0;i<18;i++){const a=i/18*TAU;add(g,cyl(.013,.013,.24,6),mat('#3f3a40'),Math.sin(a)*.6,y+.28,Math.cos(a)*.6)}for(const h of[.26,.4])add(g,new T.TorusGeometry(.6,.016,8,48),mat('#3f3a40'),0,y+h,0,m=>{m.rotation.x=Math.PI/2});
 // The lamp behind its glass.
 add(g,cyl(.36,.38,.14,28),mat('#fffaf0'),0,y+.22,0);add(g,cyl(.3,.3,.56,28),mat('#ffd97a',{emissive:'#ffb53a',emissiveIntensity:.85}),0,y+.56,0);add(g,ball(.2,4),mat('#fff6d8',{emissive:'#ffe9a0',emissiveIntensity:1}),0,y+.56,.14);
 for(let i=0;i<10;i++){const a=(i+.5)/10*TAU;add(g,box(.028,.58,.028),mat('#3f3a40'),Math.sin(a)*.325,y+.56,Math.cos(a)*.325,m=>{m.rotation.y=a})}add(g,new T.TorusGeometry(.325,.014,8,40),mat('#3f3a40'),0,y+.56,0,m=>{m.rotation.x=Math.PI/2});
 // A copper-red dome, ribbed, with a golden ball.
 add(g,cyl(.44,.4,.07,36),mat('#8f3a30'),0,y+.87,0);const p=[];for(let i=0;i<=12;i++){const t=i/12;p.push(new T.Vector2(.45*Math.pow(Math.cos(t*Math.PI/2),.75)+.001,t*.42))}add(g,new T.LatheGeometry(p,40),mat('#d9493a'),0,y+.9,0);
 for(let i=0;i<12;i++){const a=i/12*TAU,c=new T.CatmullRomCurve3(p.map(q=>V3(Math.sin(a)*q.x*1.01,q.y,Math.cos(a)*q.x*1.01)));add(g,new T.TubeGeometry(c,14,.014,6),mat('#a83428'),0,y+.9,0)}add(g,cyl(.05,.09,.1,16),mat('#ffd257'),0,y+1.34,0);add(g,ball(.075,3),mat('#ffd257'),0,y+1.44,0);add(g,cyl(.008,.012,.26,6),mat('#5b4a44'),0,y+1.6,0);
 bush(g,-.98,.42,.75);bush(g,1.05,.36,.65,'#63b84f','#ffd257');const t1=tuftOf(40,.24,.16,.34);t1.position.set(.86,.02,.72);g.add(t1);const t2=tuftOf(34,.22,.16,.34);t2.position.set(-.62,.02,.84);g.add(t2);return g}
// A round bush of leaves with a few flowers.
function bush(g,x,z,s=1,c='#58ab47',fl='#ff8fb0'){const keep=sd,B=[[0,.17,0,.2],[.17,.12,.02,.15],[-.16,.13,.03,.16]].map(q=>q.map(v=>v*s)),k=new T.Group();
 add(k,leafGeo(520,()=>{const[a,b,e,r]=B[Math.floor(rnd()*3)],d=V3(rnd()-.5,rnd()-.35,rnd()-.42).normalize(),p=V3(a,b,e).addScaledVector(d,r*(.8+.3*rnd()));p.y=Math.max(.01,p.y);return[p,d,.62+.62*c01(p.y/(.36*s))]},.075*s,Math.round(Math.abs(x*97+z*31))+40),leafMat(sh(c,.1)));for(const[a,b,e,r]of B)add(k,ball(r*.86,2),leafCore(c),a,b,e);
 if(fl)for(const[a,b,e]of[[-.12,.3,.14],[.06,.24,.21],[.2,.22,.13],[-.22,.16,.15],[.02,.36,.08]])add(k,ball(.034*s,2),mat(fl),a*s,b*s,e*s);k.position.set(x,0,z);g.add(k);sd=keep}
// Long grass over a round hill ([w], [h], [d] its half sizes); not where [free] says.
function grassy(g,w,h,d,z,n,free,c='#7db544',len=.13){const keep=sd;add(g,leafGeo(n,()=>{let x,y,q,t=0;do{const a=rnd()*TAU,u=rnd(),r=Math.sqrt(1-u*u);x=Math.cos(a)*r;y=u;q=Math.sin(a)*r}while(free&&free(x*w,y*h,z+q*d)&&t++<40);return[V3(x*w,y*h+.02,z+q*d),V3(x*.7,.75,q*.7+.2).normalize(),.6+.5*y+.22*noise(x*5,y*5,q*5)]},len,71),leafMat(c));sd=keep}
{const den=NEW.den,tunnel=NEW.tunnel,kite=NEW.kite,swing=NEW.swing;
 NEW.den=()=>{const g=den();g.children.filter(m=>m.isMesh&&m.geometry.type=='IcosahedronGeometry'&&m.position.z<-.05).forEach(m=>g.remove(m));g.children.filter(m=>m.isGroup).forEach(m=>g.remove(m));grassy(g,1.3,1.2,1.0,-.95,7000,(x,y,z)=>Math.abs(x)<.6&&y<.86&&z>-.5);const t=leafyTree('#86c238',11,.62);t.position.set(.6,.85,-1.15);g.add(t);bush(g,-1.2,-.15,.9);bush(g,1.22,-.2,.8,'#63b84f','#ffd257');return g};
 NEW.tunnel=()=>{const g=tunnel();g.children.filter(m=>m.isMesh&&m.geometry.type=='IcosahedronGeometry'&&m.position.z<-.05).forEach(m=>g.remove(m));g.children.filter(m=>m.isGroup&&m.position.y>.5).forEach(m=>g.remove(m));grassy(g,1.45,1.5,1.0,-.98,8000,(x,y,z)=>Math.abs(x)<.95&&y<1.2&&z>-.75);let k=0;for(const[x,y,z,s]of[[-.8,.85,-1.1,.72],[.75,.95,-1.2,.85]]){const t=leafyTree(k++?'#5fae3e':'#86c238',30+k,s);t.position.set(x,y,z);g.add(t)}bush(g,-1.15,.05,.8);return g};
 NEW.kite=()=>{const g=kite();grassy(g,1.17,.37,.82,-.5,5200,(x,y,z)=>x<-.02&&x>-.85&&z>-.55&&z<-.2,'#86c84a',.1);return g};
 NEW.swing=()=>{const g=swing();g.children.filter(m=>m.isMesh&&m.position.y>1.9).forEach(m=>g.remove(m));const B=[];sd=9;for(let i=0;i<13;i++){const a=i*2.4,r=i?.3+.45*rnd():0;B.push([V3(-.5+Math.cos(a)*r,2.3+(i%4)*.24,-.35+Math.sin(a)*r*.6),.34+.12*rnd()])}
  add(g,leafGeo(8200,()=>{const[q,r]=B[Math.floor(rnd()*13)],d=V3(rnd()-.5,rnd()-.42,rnd()-.45).normalize();const p=q.clone().addScaledVector(d,r*(.75+.33*rnd()));return[p,d,.7+.6*c01((p.y-1.9)/1.2)]},.1,17),leafMat('#79bd3c'));for(const[q,r]of B)add(g,ball(r*.82,2),leafCore('#5fae3e'),q.x,q.y,q.z);for(const[x,y]of[[-1.0,2.2],[-.4,2.6],[.1,2.3],[-.75,2.9],[-.15,2.05]])add(g,ball(.07,3),mat('#e2473a'),x,y,.24);return g}}
delete PORT.canoe;RAILS.boat=()=>{const g=new T.Group();g.add(boatHull(1));return g};
Object.assign(PORT,{pier:()=>pierE(),ship0:()=>shipE('#ffc93c'),ship1:()=>shipE('#ef6a5a'),ship2:()=>shipE('#63bb4f'),ship3:canoeE,pflag0:()=>flagE('#ffc93c'),pflag1:()=>flagE('#ef6a5a'),pflag2:()=>flagE('#63bb4f')});
