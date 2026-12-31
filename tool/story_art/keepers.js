// The people of the chapter movies (lib/story/chapter_movies.dart): Mr. W,
// Miss M and the Keepers, and a few things they need. Sculpted with the clay
// tools of tool/people_art/people.js, under the same light as the villagers.
// Everyone is drawn in layers: a body, a few faces and an arm that waves.
// make_keepers.py puts this between those tools and their camera.
const G=(...a)=>P(...a),cx=(f,g,k)=>both(f,g,k);
const on=(f,x,y,z=2.6)=>{hd=f;CX=x;HY=y;ZS=z};
const all=(x0,y0,z0,x1,y1,z1)=>[x0,y0,z0,x1,y1,z1];
const at=(m,x,y,z)=>{m.position.set(x,y,z);return m};
const sph=(r,m,x=0,y=0,z=0,sx=1,sy=1,sz=1)=>mesh(new T.SphereGeometry(r,32,22),m,k=>{k.position.set(x,y,z);k.scale.set(sx,sy,sz)});
const cyl=(a,b,h,m,x=0,y=0,z=0,n=40)=>at(mesh(new T.CylinderGeometry(a,b,h,n),m),x,y,z);
let seed=5;const rnd=()=>{seed=(seed*16807)%2147483647;return seed/2147483647};
await Promise.all(['Lil'].map(async n=>{const f=new FontFace(n,'url(/font)');await f.load();document.fonts.add(f)}));
// A letter lying on something flat.
const mixBall=(x,y,z)=>ring(x,y,z,.24,.13,1,1);
function letter(ch,size,x,y,z,color='#3b2a20',dark=1){const c=document.createElement('canvas');c.width=c.height=512;const g=c.getContext('2d');g.font='430px Lil';g.textAlign='center';g.textBaseline='alphabetic';g.fillStyle='#fff';const m=g.measureText(ch);g.fillText(ch,256,256+(m.actualBoundingBoxAscent-m.actualBoundingBoxDescent)/2);
 const t=new T.CanvasTexture(c);t.anisotropy=8;const k=mesh(new T.PlaneGeometry(size,size),P(color,{roughness:.6}).clone());k.material.alphaMap=t;k.material.transparent=true;k.material.opacity=dark;k.material.userData.tag='plain';t.colorSpace=T.NoColorSpace;k.castShadow=false;return at(k,x,y,z)}

// ── Faces ─────────────────────────────────────────────────────────────────
const blushM=P('#ff7f73',{transparent:true,opacity:.42,roughness:.9,depthWrite:false});
const ey=(x,y,s=1)=>[stick(x,y,.1*s,.15*s,.05*s,eyeM),stick(x-.03*s,y+.055*s,.036*s,.045*s,.02*s,lightM,0,.045*s),stick(x+.035*s,y-.05*s,.017*s,.02*s,.012*s,lightM,0,.047*s)];
const shutE=(x,y,s=1)=>[stroke([-.12,-.06,0,.06,.12].map(q=>[x+q*s,y-(.05-.06*(q/.12)**2)*s]),.025*s,lineM,.012,.45)];
const cheek=(x,y,s=1)=>stick(x,y,.12*s,.085*s,.014,blushM,0,.02);
const smileM=(y,w,d,r=.024)=>stroke([-1,-.6,-.2,.2,.6,1].map(t=>[t*w,y-d*(1-t*t)]),r,lineM,.012,.35);
const openM=(y,w,d)=>[decal((u,v)=>{const t=u*2-1;return[t*w*(1-.1*v),mix(y+.03*t*t,y-d*sqrt(max(0,1-t*t)),v)]},P('#7c2430',{roughness:.7}),.014),decal((u,v)=>{const t=u*2-1;return[t*w*.55,mix(y-d*.62,y-d*.96*sqrt(max(0,1-t*t*.35)),v)]},P('#f47c7c'),.022)];
const browB=(x,y,q,s,m,tilt=0,r=.045)=>stroke([[x-.15*s,y-.03*s-q*tilt],[x,y+.04*s],[x+.15*s,y-.03*s+q*tilt]],r*s,m,.02,.4);

// ── Tile people ───────────────────────────────────────────────────────────
const GOLD=P('#f7bd36',{roughness:.5}),GOLD2=P('#d8982a',{roughness:.6}),GLOVE=P('#fff6e6',{roughness:.75});
function tile(ch,boots){const front=.42,shape=box(0,1.42,0,.84,.92,front,.2);
 const legs=[-1,1].flatMap(q=>[clay(cap([q*.34,.62,0],[q*.36,.16,.02],.13,.12),GOLD2,all(-1,0,-.5,1,1,.6),.024),clay(cx(join(.08,ell(q*.4,.13,.14,.25,.19,.34),ell(q*.37,.24,0,.19,.16,.2)),(x,y,z)=>-y,.02),boots,all(-1,-.05,-.5,1,.6,.7),.022)]);
 return{shape,front,body:[clay(shape,GOLD,all(-1.1,.3,-.6,1.1,2.6,.6),.026),clay(cx(grow(shape,.012),(x,y,z)=>y-.66,.03),GOLD2,all(-1.1,.3,-.6,1.1,1,.6),.024),letter(ch,1.02,0,1.0,front+.016),...legs]}}
// An arm from the shoulder: hanging (a) or up and waving.
const armOf=(q,up)=>{const s=[q*.8,1.3,.04],e=up?[q*1.16,1.42,.16]:[q*1.1,.98,.12],h=up?[q*1.3,1.92,.24]:[q*1.06,.62,.26];
 return[clay(join(.08,cap(s,e,.12,.11),cap(e,h,.11,.1)),GOLD2,all(-1.8,.2,-.5,1.8,2.6,.8),.024),clay(join(.07,ell(...h,.17,.19,.15),up?cap(h,[h[0]-q*.2,h[1]+.05,h[2]+.06],.07,.055):cap(h,[h[0]-q*.13,h[1]+.12,h[2]+.1],.07,.055)),GLOVE,all(-1.8,.2,-.5,1.8,2.6,.8),.02)]};
const tileFace=(o,brow)=>{on(o.shape,0,1.95);const E=.29;const rest=[cheek(-.52,-.16),cheek(.52,-.16),...brow];return{
 rest:[...ey(-E,.0,.92),...ey(E,.0,.92),smileM(-.17,.13,.07),...rest],
 blink:[...shutE(-E,.0),...shutE(E,.0),smileM(-.17,.13,.07),...rest],
 talk:[...ey(-E,.0,.92),...ey(E,.0,.92),...openM(-.14,.13,.15),...rest]}};

const WHO={
mrw(){const o=tile('W',P('#6b432b',{roughness:.6}));const blue=P('#3f7fc0',{roughness:.8}),band=P('#27557f',{roughness:.75});
 const dome=cx(join(.1,ell(0,2.42,-.02,.8,.5,.52),ell(0,2.62,-.06,.6,.38,.46)),(x,y,z)=>2.36-y,.04);
 const hat=[clay(dome,blue,all(-1.1,2,-.9,1.1,3.2,.9),.024),clay(cx(grow(dome,.035),(x,y,z)=>abs(y-2.43)-.075,.02),band,all(-1.1,2.2,-.9,1.1,2.7,.9),.02),clay(cx(ell(0,2.36,.5,.62,.1,.42),(x,y,z)=>.32-z,.03),band,all(-1,2.1,.2,1,2.6,1.1),.018),sph(.11,P('#ffd257',{roughness:.25}),0,2.5,.53,1,1,.5),sph(.045,P('#fff2b8',{emissive:'#ffdc7a',emissiveIntensity:.9}),0,2.5,.585,1,1,.5)];
 return{body:[...o.body,...hat,...armOf(-1,0)],arm:armOf(1,1),...tileFace(o,[browB(-.29,.23,-1,.7,lineM,.01,.034),browB(.29,.23,1,.7,lineM,.01,.034)]),pivot:[.8,1.3,.04]}},
missm(){const plum=P('#8e3b5e',{roughness:.45}),o=tile('M',P('#8e3b5e',{roughness:.5})),hair=P('#c9c0dc',{roughness:.55}),coral=P('#ff7d6b',{roughness:.6});
 const comb=f=>(x,y,z)=>f(x,y,z)-.012*sin(atan2(x,1.2-(y-1.6)*.55)*34);
 const part=(x,y)=>2.2+.0*y-.52*cl((abs(x)-.06)/.86)**1.7;
 const top=cx(join(.14,ell(0,2.2,-.04,1.0,.56,.6),ell(-.86,1.86,.02,.2,.5,.5),ell(.86,1.86,.02,.2,.5,.5)),(x,y,z)=>max(part(x,y)-y,-.2+z*.0-max(0,.0))*.8,.05);
 const bun=join(.05,ell(0,2.98,-.06,.36,.33,.34),mixBall(0,2.98,-.06));
 const flower=[0,1,2,3,4].map(i=>sph(.105,coral,.62+cos(i*TAU/5)*.13,2.42+sin(i*TAU/5)*.13,.5,1,1,.55)).concat(sph(.075,P('#ffd257'),.62,2.42,.56,1,1,.6));
 on(o.shape,0,1.95);const rim=[-1,1].map(q=>mesh(new T.TorusGeometry(.215,.03,14,48),plum,m=>m.position.set(q*.29,1.95,.49))),bar=stroke([[-.085,.03],[0,.06],[.085,.03]],.026,plum,.06,.1);
 return{body:[...o.body,clay(comb(top),hair,all(-1.3,1.2,-.8,1.3,3,.8),.02),clay(bun,hair,all(-.6,2.4,-.6,.6,3.5,.5),.02),mesh(new T.TorusGeometry(.27,.055,14,40),plum,m=>{m.rotation.x=PI/2-.1;m.position.set(0,2.72,-.05)}),...flower,...armOf(-1,0)],
  arm:armOf(1,1),...(()=>{const f=tileFace(o,[browB(-.29,.31,-1,.62,hair,-.02,.05),browB(.29,.31,1,.62,hair,-.02,.05),...rim,bar]);return f})(),pivot:[.8,1.3,.04]}},
cow(){const wh=P('#fffaf2',{roughness:.85}),br=P('#8a5a3e',{roughness:.85}),pk=P('#f6b1ae',{roughness:.7}),hoof=P('#5b4034');
 const b=join(.2,ell(-.15,1.28,0,1.12,.66,.62),ell(.55,1.4,.05,.55,.55,.5)),h=join(.12,ell(1.02,1.98,.4,.46,.5,.44),ell(1.02,1.72,.6,.42,.34,.38)),R=all(-1.7,0,-1,1.9,2.9,1.4);
 const spot=(f,...q)=>clay(cx(grow(f,.012),many(q,.12),.02),br,R,.024);
 on(h,1.02,2.08);const nose=[clay(ell(1.02,1.68,.78,.36,.25,.26),pk,R,.022),...[-1,1].map(q=>sph(.05,P('#a8605f'),1.02+q*.14,1.74,1.02,.8,1.1,.5))];
 const ear=q=>[clay(ell(1.02+q*.58,2.16,.3,.27,.13,.1),wh,R,.02),clay(ell(1.02+q*.58,2.15,.38,.17,.075,.05),pk,R,.018)],horn=q=>clay(cap([1.02+q*.24,2.4,.32],[1.02+q*.33,2.66,.34],.085,.045),P('#f0dcb0'),R,.02);
 const rest=[cheek(-.33,-.12,.8),cheek(.33,-.12,.8)],E=.2;
 return{body:[clay(b,wh,R,.028),spot(b,[-.7,1.75,.3,.42],[-.35,1.9,.0,.36]),spot(b,[.15,1.05,.55,.34]),spot(b,[-1.2,1.1,.3,.34]),clay(h,wh,R,.024),spot(h,[1.36,2.3,.6,.32]),...nose,...ear(-1),...ear(1),horn(-1),horn(1),
  ...[[-.85,.34],[-.6,-.3],[.45,.36],[.7,-.26]].flatMap(([x,z])=>[clay(cap([x,.95,z],[x,.2,z],.21,.18),wh,R,.026),clay(cx(cap([x,.3,z],[x,.1,z],.2,.21),(a,y,c)=>max(y-.24,-y),.02),hoof,R,.022)]),
  clay(cap([-1.2,1.5,0],[-1.42,.85,.1],.05,.045),wh,R,.018),clay(ell(-1.44,.76,.1,.11,.17,.1),br,R,.018),
  ...[0,1,2,3,4].map(i=>sph(.085,P('#ff9fb8'),.72+cos(i*TAU/5)*.1,2.42+sin(i*TAU/5)*.1,.62,1,1,.5)),sph(.06,P('#ffd257'),.72,2.42,.67,1,1,.6)],
  rest:[...ey(-E,.03,.8),...ey(E,.03,.8),...rest],blink:[...shutE(-E,.03,.8),...shutE(E,.03,.8),...rest]}},
oak(){const bark=P('#a47148',{roughness:.95}),dk=P('#7c5033',{roughness:.95}),moss=P('#6fb14e',{roughness:1});
 const tr=(x,y,z)=>{const a=atan2(x,z);return join(.35,cap([0,.2,0],[0,2.9,0],.92,.7),...[-2.4,-1.35,-.5,.55,1.4,2.5].map((q,i)=>cap([sin(q)*.5,.42,cos(q)*.45],[sin(q)*(1.35+.1*(i%2)),.05,cos(q)*1.05],.34,.13)))(x,y,z)+.035*sin(a*11+.7*sin(y*3))*cl(abs(a)*1.6-.45)};
 const T0=cx(tr,(x,y,z)=>-y,.05),R=all(-1.9,-.05,-1.5,1.9,3.2,1.7);
 const balls=[[-1.35,3.3,.1,.72],[-.75,3.95,0,.82],[.1,4.15,-.1,.88],[.95,3.85,0,.78],[1.45,3.2,.1,.66],[.55,3.25,.45,.62],[-.5,3.25,.5,.62],[0,3.6,.3,.8]];
 const greens=['#4f9a3c','#62ad46','#79bf52','#8fcc5e','#3f8a38'].map(c=>new T.Color(c)),pos=[],col=[];seed=9;
 for(let n=0;n<9000;n++){const b=balls[floor(rnd()*balls.length)],u=rnd()*2-1,a=rnd()*TAU,s=sqrt(1-u*u),d=V(cos(a)*s,u,sin(a)*s),p=V(b[0],b[1],b[2]).addScaledVector(d,b[3]*(.93+rnd()*.14));if(balls.some(c=>c!=b&&hypot(p.x-c[0],p.y-c[1],p.z-c[2])<c[3]*.86))continue;
  const up=V(rnd()-.5,rnd()-.5,rnd()-.5).normalize(),e=d.clone().addScaledVector(up,.75).normalize(),t=new T.Vector3().crossVectors(e,up).normalize(),w=new T.Vector3().crossVectors(e,t),l=.13+rnd()*.07,A=p.clone().addScaledVector(t,l),B2=p.clone().addScaledVector(t,-l),C=p.clone().addScaledVector(w,l*.5).addScaledVector(e,.03),D=p.clone().addScaledVector(w,-l*.5).addScaledVector(e,.03),k=greens[floor(cl(.35+u*.45+rnd()*.5-.25)*4.99*.8)],m=.9+rnd()*.2;
  for(const q of[A,C,B2,A,B2,D]){pos.push(q.x,q.y,q.z);col.push(k.r*m,k.g*m,k.b*m)}}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(pos,3));g.setAttribute('color',new T.Float32BufferAttribute(col,3));g.computeVertexNormals();
 on(tr,0,1.62);const nose=clay(join(.08,ell(0,1.42,.86,.17,.14,.17)),dk,R,.018),E=.33,rest=[nose,cheek(-.6,-.22,1.15),cheek(.6,-.22,1.15)];
 const br=(t)=>[browB(-E,.33,-1,1.25,moss,t,.09),browB(E,.33,1,1.25,moss,t,.09)];
 const nub=q=>[clay(cap([q*.7,1.9,.1],[q*1.35,2.25,.25],.16,.09),bark,all(-1.9,1.4,-.6,1.9,2.8,.9),.022),...[0,1,2].map(i=>sph(.13,P(['#62ad46','#79bf52','#8fcc5e'][i]),q*(1.38+.09*i),2.3+.1*sin(i*2),.27,1.3,.55,1))];
 return{body:[clay(T0,bark,R,.028),clay(many(balls.map(b=>[b[0],b[1],b[2],b[3]*.95]),.1),P('#3f8238',{roughness:1}),all(-2.2,2.3,-1.1,2.3,5.1,1.3),.034),mesh(g,P('#ffffff',{roughness:.9,vertexColors:true})),...nub(-1),...nub(1),...[[-1.1,.16,.75],[1.15,.15,.7],[-.6,.14,1.1]].map(([x,y,z])=>clay(cx(ell(x,y,z,.28,.13,.2),(a,b,c)=>-b,.02),moss,R,.022))],
  rest:[...ey(-E,.06,1.15),...ey(E,.06,1.15),smileM(-.47,.24,.1,.034),...rest,...br(0)],blink:[...shutE(-E,.06,1.15),...shutE(E,.06,1.15),smileM(-.47,.24,.1,.034),...rest,...br(0)],
  talk:[...ey(-E,.06,1.15),...ey(E,.06,1.15),...openM(-.42,.24,.24),...rest,...br(0)],sad:[...ey(-E,.04,1.15),...ey(E,.04,1.15),stroke([-1,-.5,0,.5,1].map(t=>[t*.2,-.56+.09*(1-t*t)]),.034,lineM,.012,.35),...rest,...br(-.09)]}},
mossback(){const skin=P('#b7c873',{roughness:.8}),sh=P('#8a6c48',{roughness:.7}),lt=P('#b1905f',{roughness:.7}),moss=['#6fb14e','#83c25a','#5c9c44'].map(c=>P(c,{roughness:1})),R=all(-1.9,-.05,-1.4,2.1,3,1.6);
 const dome=cx(ell(-.35,.62,0,1.38,1.36,1.12),(x,y,z)=>.42-y,.08),h=join(.12,ell(1.28,1.72,.35,.52,.46,.46),ell(1.36,1.58,.5,.4,.32,.38));
 const scutes=[[-.35,1.62,.75,.36],[-1.05,1.3,.66,.32],[.38,1.28,.72,.31],[-.72,.86,1.0,.29],[.05,.86,1.02,.29],[-1.5,.8,.45,.27],[.8,.8,.55,.24]].map(b=>clay(cx(grow(dome,.045),ball(...b),.05),lt,R,.022));
 seed=21;const mo=[];for(let i=0;i<46;i++){const a=rnd()*TAU,r=sqrt(rnd())*.95,x=-.35+cos(a)*r,z=sin(a)*r*.78,y=.62+1.36*sqrt(max(0,1-((x+.35)/1.38)**2-(z/1.12)**2));mo.push(sph(.13+rnd()*.12,moss[floor(rnd()*3)],x,y,z,1.2,.6,1.1))}
 const daisy=(x,y,z)=>[cyl(.018,.018,.3,moss[2],x,y-.12,z),...[0,1,2,3,4,5].map(i=>sph(.065,P('#ffffff'),x+cos(i*TAU/6)*.085,y+.05,z+sin(i*TAU/6)*.06+.03,1,.7,1)),sph(.055,P('#ffcf4a'),x,y+.075,z+.04)];
 on(h,1.28,1.78);const E=.21,wh=P('#ffffff',{roughness:1}),rest=[cheek(-.36,-.16,.85),cheek(.36,-.16,.85),browB(-E,.25,-1,.85,wh,.0,.085),browB(E,.25,1,.85,wh,.0,.085)],W2=.17;
 return{body:[clay(dome,sh,R,.028),...scutes,mesh(new T.TorusGeometry(1.33,.11,18,72),lt,m=>{m.rotation.x=PI/2;m.scale.set(1,.8,1);m.position.set(-.35,.47,0)}),clay(cx(ell(-.35,.42,0,1.25,.26,.98),(x,y,z)=>.18-y,.04),P('#e5d79b'),R,.03),
  ...[[-1.15,.62],[.45,.68],[-1.05,-.5],[.5,-.5]].map(([x,z])=>clay(cx(cap([x,.42,z],[x+.05,.16,z+.08],.29,.27),(a,y,c)=>-y,.04),skin,R,.026)),clay(cap([.7,.75,.2],[1.2,1.5,.33],.3,.26),skin,R,.026),clay(h,skin,R,.024),clay(cap([-1.6,.45,0],[-1.86,.34,.05],.13,.05),skin,R,.02),...mo,...daisy(-.75,2.13,.35),...daisy(.05,2.2,.3),...daisy(-.3,2.28,-.1)],
  rest:[...ey(-E,.02,.85),...ey(E,.02,.85),smileM(-.22,W2,.07),...rest],blink:[...shutE(-E,.02,.85),...shutE(E,.02,.85),smileM(-.22,W2,.07),...rest],talk:[...ey(-E,.02,.85),...ey(E,.02,.85),...openM(-.2,.15,.14),...rest]}},
echo(){const rk=P('#8fa2c6',{roughness:.9}),R=all(-2.5,-.05,-2.1,2.5,4.6,2.1);
 const cone=(X,Z,H,W2,s)=>(x,y,z)=>{const a=atan2(x-X,z-Z),r=hypot(x-X,z-Z),e=.1*sin(a*5+s)+.06*sin(a*9+s*2),k=W2/H;return(r-(H-y)*k-e*cl((H-y)/H*1.5))/sqrt(1+k*k)};
 const m=cx(join(.18,grow(cone(0,0,3.95,1.75,1),-.0),cone(-1.25,-.1,2.35,1.0,2),cone(1.3,-.15,2.6,1.0,4)),(x,y,z)=>-y,.05);
 const line=(x,z)=>2.85+.2*sin(atan2(x,z)*6)-.95*cl((abs(x)-.75)*2.2);
 const snow=clay(cx(grow(m,.055),(x,y,z)=>line(x,z)-y,.06),P('#ffffff',{roughness:.7}),R,.03);
 on(m,0,1.75,2.4);const E=.36,rest=[cheek(-.68,-.2,1.2),cheek(.68,-.2,1.2),browB(-E,.4,-1,1.0,P('#ffffff'),-.07,.07),browB(E,.4,1,1.0,P('#ffffff'),-.07,.07)];
 const pine=(x,z,s)=>[cyl(.05*s,.07*s,.3*s,P('#7c5033'),x,.12*s,z,10),...[0,1,2].map(i=>at(mesh(new T.ConeGeometry((.36-.09*i)*s,.44*s,16),P(['#2f7d52','#3a8d5c','#49a06b'][i])),x,(.42+.26*i)*s,z))];
 return{body:[clay(m,rk,R,.032),snow,...pine(-1.75,.95,1.05),...pine(-1.35,1.25,.75),...pine(1.8,.9,1.1),...pine(1.42,1.25,.8)],
  rest:[...ey(-E,.05,1.3),...ey(E,.05,1.3),smileM(-.3,.26,.12,.036),...rest],blink:[...shutE(-E,.05,1.3),...shutE(E,.05,1.3),smileM(-.3,.26,.12,.036),...rest],talk:[...ey(-E,.05,1.3),...ey(E,.05,1.3),...openM(-.26,.27,.32),...rest]}},
nimbus(){const c=P('#ffffff',{roughness:1,emissive:'#cfc6f5',emissiveIntensity:.14}),b=[[-1.25,.95,0,.55],[-.65,1.35,0,.75],[.2,1.6,-.05,.88],[1.0,1.25,0,.68],[1.5,.85,0,.45],[0,.9,.2,.78],[-.6,.8,.15,.62],[.7,.8,.15,.62]],f=many(b,.14);
 on(f,.05,1.2);const E=.3,rest=[cheek(-.56,-.18,1.1),cheek(.56,-.18,1.1)];
 return{body:[clay(f,c,all(-2,.1,-1.1,2.1,2.7,1.2),.03)],
  rest:[...ey(-E,.05,1.1),...ey(E,.05,1.1),smileM(-.2,.16,.08,.03),...rest],blink:[...shutE(-E,.05,1.1),...shutE(E,.05,1.1),smileM(-.2,.16,.08,.03),...rest],talk:[...ey(-E,.05,1.1),...ey(E,.05,1.1),...openM(-.18,.16,.18),...rest]}},
lamp(){const br=P('#c98b2e',{roughness:.35}),pl=P('#8e3b5e',{roughness:.5}),gl=P('#ffe08a',{emissive:'#ffc54a',emissiveIntensity:.85,roughness:.3});
 return{body:[cyl(.62,.7,.18,pl,0,.09),cyl(.5,.58,.12,br,0,.24),clay(ell(0,.92,0,.5,.66,.5),gl,all(-.8,.1,-.8,.8,1.8,.8),.02),clay(join(.05,ell(0,.78,.46,.13,.18,.06),cap([0,.85,.46],[.02,1.12,.46],.08,.02)),P('#ff8a2b',{emissive:'#ff7a1a',emissiveIntensity:.6}),all(-.3,.4,.3,.3,1.3,.6),.012),
  ...[0,1,2,3].map(i=>{const a=PI/4+i*PI/2;return mesh(new T.TorusGeometry(.6,.03,10,30,PI),br,m=>{m.rotation.set(0,a,0);m.rotateZ(-PI/2);m.position.set(0,.92,0);m.scale.set(1.1,.93,1)})}),cyl(.36,.52,.2,pl,0,1.6),cyl(.16,.34,.16,br,0,1.76),sph(.1,br,0,1.88,0),mesh(new T.TorusGeometry(.46,.035,12,40,PI),br,m=>m.position.set(0,1.72,0))]}},
ruins(){const st=['#c9c1ac','#b9b09a','#d5cdb8','#aea68f'],g=[],moss=P('#79b552',{roughness:1});seed=33;
 const blk=(x,y,z,w,h,d,ch)=>{const k=clay(box(0,0,0,w/2,h/2,d/2,.07),P(st[floor(rnd()*4)],{roughness:.95}),all(-w/2-.05,-h/2-.05,-d/2-.05,w/2+.05,h/2+.05,d/2+.05),.035);k.position.set(x,y,z);k.rotation.z=(rnd()-.5)*.03;g.push(k);if(ch)g.push(letter(ch,h*.86,x,y,z+d/2+.012,'#6d6552',.9))};
 const row=(y,x0,ws,zs=0,word='')=>{let x=x0;ws.forEach((w,i)=>{blk(x+w/2,y,zs,w-.03,.58,.7,word[i]);x+=w})};
 row(.3,-2.0,[.75,.62,.8,.66,.75,.5]);row(.9,-2.0,[.62,.62,.62,.62,.62],0,'STORY');row(1.5,-2.0,[.8,.6,.75]);row(2.1,-2.0,[.6,.7]);blk(-1.7,2.65,0,.55,.5,.6);
 blk(1.55,1.0,.05,.62,2.0,.62);blk(1.55,2.12,.05,.8,.26,.8);
 for(const[x,y,z,s]of[[-1.2,2.44,.2,.26],[-.6,1.84,.2,.3],[.8,1.22,.2,.24],[1.55,2.28,.2,.3],[-1.9,.05,.45,.3],[.3,.05,.5,.34],[1.9,.05,.4,.28]])g.push(clay(cx(ell(0,0,0,s,s*.4,s*.8),(a,b,c)=>-b-.05,.02),moss,all(-.5,-.2,-.5,.5,.3,.5),.022)),at(g[g.length-1],x,y,z);
 return{body:g}},
lantern(){const wd=P('#a8672f',{roughness:.55}),dk=P('#7a4722',{roughness:.6}),gd=P('#ffcf4a',{roughness:.25});
 return{body:[clay(cx((x,y,z)=>{const k=(4.15-y)/1.0;return(max(abs(x)-k*1.95,abs(z)-k*.7))*.6},(x,y,z)=>3.28-y,.07),wd,all(-2.1,3.1,-1,2.1,4.4,1),.03),clay(box(0,3.24,0,1.86,.1,.62,.06),dk,all(-2,3,-.8,2,3.5,.8),.026),sph(.2,gd,0,4.22,0),clay(box(0,.18,0,1.95,.18,.68,.08),wd,all(-2.1,-.1,-.8,2.1,.5,.8),.028),clay(box(0,.44,0,1.8,.09,.58,.05),dk,all(-2,.3,-.7,2,.6,.7),.024),...[-1.72,1.72].map(x=>clay(box(x,1.85,0,.13,1.4,.3,.06),dk,all(x-.2,.4,-.4,x+.2,3.3,.4),.024))]}},
peak(){const cone=(X,Z,H,W2,q)=>(x,y,z)=>{const a=atan2(x-X,z-Z),r=hypot(x-X,z-Z),e=.12*sin(a*5+q)+.07*sin(a*9+q*2),k=W2/H;return(r-(H-y)*k-e*cl((H-y)/H*1.5))/sqrt(1+k*k)};
 const m=cx(cx(join(.2,cone(0,0,3.7,1.75,1),cone(-1.2,.1,1.75,.95,2),cone(1.25,0,2.05,1.0,4),cone(.55,.7,1.35,.9,3)),(x,y,z)=>y-2.75,.1),(x,y,z)=>-y,.05),R=all(-2.6,-.05,-2.2,2.6,3.1,2.4);
 const rd=P('#d9473b',{roughness:.5}),wh=P('#fff7ea',{roughness:.6}),dk=P('#5b3a30',{roughness:.6});const s=.62,Y=2.66,c=(a,b,h,mt,y)=>cyl(a*s,b*s,h*s,mt,0,Y+y*s,0);
 return{body:[clay(m,P('#7f92c4',{roughness:.95}),R,.034),clay(cx(grow(m,.05),(x,y,z)=>1.95+.22*sin(atan2(x,z)*6)-.95*cl((abs(x)-.7)*2)-y,.07),P('#f4f7ff',{roughness:.8}),R,.034),
  c(.5,.56,.42,wh,.2),c(.45,.5,.42,rd,.62),c(.4,.45,.42,wh,1.04),c(.35,.4,.42,rd,1.46),c(.52,.42,.12,dk,1.73),c(.28,.28,.46,P('#ffe9a8',{roughness:.2,emissive:'#6b6f8f',emissiveIntensity:.25}),2.02),...[0,1,2,3,4,5].map(i=>cyl(.022*s,.022*s,.46*s,dk,cos(i*TAU/6)*.3*s,Y+2.02*s,sin(i*TAU/6)*.3*s,8)),at(mesh(new T.ConeGeometry(.42*s,.4*s,40),rd),0,Y+2.45*s,0),sph(.07*s,P('#ffcf4a'),0,Y+2.7*s,0)],light:[0,Y+2.02*s,0]}},
};
