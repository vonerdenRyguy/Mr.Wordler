// The town up close: its houses, its trees and its people, each rendered as a
// ready-made picture. make_town_life.py puts this after the helpers of
// sprites.html, town_part.js and the models of town_preview_part.js, then packs
// what it is sent into assets/globe/life.webp.
const UNIT=220,EL=36*D;
R.autoClear=false;R.toneMappingExposure=1.18;
const pv=document.createElement('canvas'),px=pv.getContext('2d',{willReadFrequently:true});
S.add(new T.HemisphereLight('#e6f5ff','#a9cf8a',1.35));
const lit=new T.DirectionalLight('#fff0cf',2.7);lit.castShadow=true;lit.shadow.mapSize.set(2048,2048);lit.shadow.bias=-.0005;lit.shadow.normalBias=.025;lit.shadow.radius=3;Object.assign(lit.shadow.camera,{left:-4,right:4,top:5,bottom:-4,near:1,far:40});S.add(lit,lit.target);lit.position.set(-7,13,8);
const rimL=new T.DirectionalLight('#a9ccff',.6);rimL.position.set(7,4,-6);S.add(rimL);
const gp=new T.Mesh(new T.PlaneGeometry(20,20),new T.ShadowMaterial({opacity:.3,color:'#1c3a2a'}));gp.rotation.x=-Math.PI/2;gp.receiveShadow=true;S.add(gp);
const out=[];
// One picture: w x h units, its ground point (the world's middle) at (w/2, h-foot).
async function shot(name,w,h,foot,extra={},el=EL){const W2=Math.round(w*UNIT),H2=Math.round(h*UNIT),c=new T.OrthographicCamera(-w/2,w/2,h-foot,-foot,.1,60);
 c.position.set(0,Math.sin(el)*20,Math.cos(el)*20);c.lookAt(0,0,0);R.setSize(W2,H2);R.setClearColor(0,0);R.clear();R.render(S,c);
 const b=await new Promise(r=>R.domElement.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:b});out.push({name,ax:W2/2,ay:H2-foot*UNIT,...extra})}
const centre=f=>(g=>{const k=new T.Group();k.add(g);return k})(f());

// ── Houses ─────────────────────────────────────────────────────────────────
const cotC={shore1:{roof:'#2fa5b8',doorC:'#f0805f',plaster:'#fffaf0',wood:'#b9794a',fl:['#ffffff','#ff9d8e','#ffc93c']},shore2:{roof:'#f2836b',doorC:'#2fa5b8',plaster:'#fffaf0',wood:'#b9794a'},
 meadow1:{roof:'#e2553d',doorC:'#4fa84a'},meadow2:{roof:'#2fa5b8',doorC:'#f0805f',fl:['#ffffff','#b57be0','#ffc93c']},meadow3:{roof:'#f0ae32',doorC:'#4f8fd1'},meadow4:{roof:'#8a63c9',doorC:'#e2573f'},
 woods1:{roof:'#4b8f47',doorC:'#b4502f',plaster:'#f6e6c2',wood:'#5f3b1f'},river1:{roof:'#3a6fc0',doorC:'#e0a15a',plaster:'#f2fafd',wood:'#4d7195'},hills1:{roof:'#8459c4',doorC:'#7a4a2a',plaster:'#f7efd9',wood:'#6b5a3c'},
 mountains1:{roof:'#b4574a',doorC:'#b4372a',plaster:'#fbf1e2',wood:'#6b4327'},clouds1:{roof:'#f0ae22',doorC:'#9a6bd0',plaster:'#ffffff',wood:'#b98f3a'}};
function bigShell(){const g=new T.Group(),a=shellG(1.25,'#ff9d8e');a.rotation.x=-.35;a.position.set(0,.06,0);g.add(a);
 for(const[x,z,s,c]of[[-.75,.35,.2,'#f6c06b'],[.72,.45,.17,'#b9a3e8'],[.35,.65,.14,'#ffffff']]){const q=shellG(s,c);q.rotation.x=-1;q.position.set(x,.04,z);g.add(q)}
 add(g,cyl(1.05,1.12,.05,30),mat('#f3dca2'),0,0,.05,m=>{m.scale.z=.72});return g}
function beachSet(){const g=new T.Group(),c=chair(),p=parasol();c.position.set(-.35,0,.3);c.rotation.y=.25;p.position.set(.35,0,-.15);g.add(c,p);return g}
// Petals lie on the grass under a cherry tree.
function cherryP(){const g=cherry(1),s=new T.CircleGeometry(.05,8);sd=23;for(let i=0;i<46;i++){const a=rnd()*TAU,r=.25+rnd()*1.25;add(g,s,mat(['#ffb3cb','#ffd3e0'][i%2],{side:2}),Math.cos(a)*r,.015,Math.sin(a)*r*.8+.1,m=>{m.rotation.set(-Math.PI/2,0,rnd()*7);m.scale.y=.65;m.castShadow=false})}return g}
function suitcase(){const g=new T.Group();add(g,rbox(.32,.24,.1,.035),mat('#c0603a'),0,-.28,0);for(const x of[-.09,.09])add(g,rbox(.03,.25,.108,.01),mat('#f3d793'),x,-.285,0);add(g,new T.TorusGeometry(.05,.013,8,14),mat('#6b3a22'),0,-.03,0);return g}
const H3=[...Object.entries(cotC).map(([k,c])=>['cot_'+k,()=>cottage({...c,w:2.1}),.75]),
 ['house',()=>cottage({roof:'#4f8fd1',doorC:'#e2573f',w:2.4}),.78],
 ['hut',()=>{const g=beachHut();g.position.z=.4;return centre(()=>g)},.72],['garden',()=>gardenG(),.62],['well',()=>wellG(),.85],['shell',()=>bigShell(),.8],
 ['cherry',()=>cherryP(),.66],['leafy1',()=>leafy(1.1,0),.72],['leafy2',()=>leafy(1.2,1),.72],['palm',()=>palm(2.3),.6],['lamp',()=>lampP(),.75],['beach',()=>beachSet(),.75],
 ...Object.entries(NEW).map(([n,f])=>[n,f,.75])];

// ── People: every part on its own, pale, so the game can colour it ─────────
const white=new T.MeshStandardMaterial({color:'#ffffff',roughness:.8}),hole=new T.MeshBasicMaterial({colorWrite:false});
const TAG={skin:'#010101',outfit:'#020202',pants:'#030303',hair:'#040404',scarf:'#050505'};
function look(root,layer){root.traverse(m=>{if(!m.isMesh)return;m.userData.m??=m.material;const tag=Object.keys(TAG).find(k=>m.userData.m===TM[k])||'plain';
 m.material=layer==='all'?white:tag===layer?(layer==='plain'||layer==='scarf'?(layer==='scarf'?mat('#f2b01e'):m.userData.m):white):hole;
 // (What hides things goes first, or hair behind a head is drawn over its face.)
 m.renderOrder=m.material===hole?-1:0})}
const TM={skin:mat(TAG.skin,{roughness:.7}),outfit:mat(TAG.outfit),pants:mat(TAG.pants),hair:mat(TAG.hair),scarf:mat(TAG.scarf)};
const HAIR=['short','tuft','long','bun','cap','strawHat','beanie'];
function folk(){ // as town_preview_part.js's person(), with its parts told apart
 const g=new T.Group(),body=new T.Group(),K=TM.skin,O=TM.outfit,P=TM.pants,H2=TM.hair,eye=mat('#2d211b',{roughness:.3});g.add(body);
 const limb=(par,x,y,z,r,len,m,tip)=>{const a=new T.Group();a.position.set(x,y,z);add(a,new T.CapsuleGeometry(r,len,6,12),m,0,-len/2,0);tip(a,-len-r*.3);par.add(a);return a};
 const legs=[-1,1].map(q=>limb(g,q*.085,.28,0,.062,.13,P,(a,y)=>add(a,ball(.075),mat('#5a3a26'),0,y+.005,.03,m=>{m.scale.set(.95,.7,1.35)})));
 add(body,new T.CapsuleGeometry(.155,.15,8,18),O,0,.17,0,m=>{m.scale.set(1,1,.86)});add(body,cyl(.158,.15,.09,18),P,0,.03,0,m=>{m.scale.z=.88});
 const hands=[];const arms=[-1,1].map(q=>limb(body,q*.17,.27,0,.05,.14,O,(a,y)=>hands.push(add(a,ball(.055),K,0,y,0))));
 const head=new T.Group();head.position.y=.4;body.add(head);add(head,new T.SphereGeometry(.215,28,22),K,0,.17,0,m=>{m.scale.set(1.04,.97,1)});
 for(const q of[-1,1]){add(head,ball(.03),eye,q*.08,.17,.2,m=>{m.scale.set(.85,1.25,.5)});add(head,ball(.01,1),mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.6}),q*.08+.01,.187,.217);add(head,ball(.036),mat('#f58f86'),q*.135,.105,.165,m=>{m.scale.set(1,.65,.35)});add(head,ball(.045),K,q*.215,.16,0)}
 add(head,new T.TorusGeometry(.038,.009,6,14,Math.PI),eye,0,.115,.207,m=>{m.rotation.z=Math.PI});
 add(head,new T.TorusGeometry(.15,.045,10,24),TM.scarf,0,-.02,0,m=>{m.rotation.x=Math.PI/2;m.scale.z=1.1;m.userData.only='scarf'});add(head,rbox(.08,.2,.05,.02),TM.scarf,.07,-.2,.16,m=>{m.userData.only='scarf'});
 const tops={};for(const st of HAIR){const t=tops[st]=new T.Group();head.add(t);const hat=st=='cap'||st=='strawHat'||st=='beanie';
  add(t,new T.SphereGeometry(hat?.228:.235,26,16,0,TAU,0,1.5),H2,0,hat?.16:.175,-.012,m=>{m.rotation.x=-.42});
  if(!hat)for(const[x,y,r]of[[-.1,.335,.075],[.02,.355,.08],[.12,.325,.07]])add(t,ball(r),H2,x,y,.1);
  if(st=='tuft')for(const[x,y,r]of[[0,.42,.075],[.04,.48,.055],[.08,.52,.035]])add(t,ball(r),H2,x,y,.02);
  if(st=='long'){for(const q of[-1,1])add(t,new T.CapsuleGeometry(.075,.2,6,12),H2,q*.2,.06,-.04);add(t,new T.CapsuleGeometry(.17,.14,8,16),H2,0,.05,-.1)}
  if(st=='bun'){add(t,ball(.11),H2,0,.45,-.05);add(t,new T.TorusGeometry(.07,.02,8,18),mat('#ff6f9d'),0,.385,-.04,m=>{m.rotation.x=1.5})}
  if(st=='cap'){add(t,new T.SphereGeometry(.246,24,14,0,TAU,0,1.45),O,0,.2,-.015,m=>{m.rotation.x=-.12});add(t,cyl(.15,.15,.03,24),O,0,.275,.17,m=>{m.rotation.x=-.25});add(t,ball(.03),O,0,.445,-.03)}
  if(st=='strawHat'){const h=new T.Group();h.position.set(0,.29,-.02);h.rotation.x=-.16;add(h,cyl(.36,.38,.03,28),mat('#efcf85'));add(h,new T.SphereGeometry(.235,24,14,0,TAU,0,1.6),mat('#f3d793'));add(h,cyl(.238,.243,.055,24),mat('#e2573f'),0,.035,0);t.add(h)}
  if(st=='beanie'){add(t,new T.SphereGeometry(.25,24,14,0,TAU,0,1.35),O,0,.2,-.015,m=>{m.rotation.x=-.2});add(t,new T.TorusGeometry(.235,.042,10,28),O,0,.235,.0,m=>{m.rotation.x=Math.PI/2-.2});add(t,ball(.075),mat('#ffffff'),0,.49,-.05)}}
 const shades=new T.Group();for(const q of[-1,1])add(shades,ball(.06),mat('#2d3a4a',{roughness:.15}),q*.082,.175,.195,m=>{m.scale.set(1,.85,.4)});add(shades,box(.08,.014,.014),mat('#2d3a4a'),0,.185,.222);shades.visible=false;head.add(shades);
 g.scale.setScalar(1.25*.75);S.add(g);return{g,body,legs,arms,hands,head,tops,shades}}

try{
 if(!HEADS)await shrineShots();
 if(!SHRINES){
 gp.visible=false;if(!HEADS){
 gp.visible=true;
 for(const[name,f,s]of H3){sd=7;const o=f();o.scale.multiplyScalar(s);S.add(o);await shot(name,3.6,3.8,.95);S.remove(o)}
 {const o=LIVE.camp();o.scale.setScalar(.75);S.add(o);await shot('camp',2,1.4,.6);S.remove(o)}
 gp.visible=false;
 for(const[n,f]of Object.entries(RAILS)){const o=f();o.scale.setScalar(.75);S.add(o);await shot(n+'_rail',3.4,3.4,.95);S.remove(o)}
 for(const[n,f]of Object.entries(LIVE)){if(n=='camp')continue;const o=f();o.scale.setScalar(n.startsWith('hen')?.85:.75);S.add(o);await shot(n,2.4,3.6,.8);S.remove(o)}
 for(const[n,f]of Object.entries(PORT)){const o=f();o.scale.setScalar(.75);S.add(o);await shot(n,2.8,n=='pier'?4:3.4,n=='pier'?2.6:.8);S.remove(o)}
 for(const[n,f]of Object.entries(FLAT)){const o=f();o.scale.setScalar(.75);S.add(o);await shot(n,2.2,2.6,1.3,{},0);S.remove(o)}
 for(const[n,f]of Object.entries(HOLD)){const o=f();S.add(o);await shot(n,1.6,1.8,.9);S.remove(o)}
 // Small things: a shadow, what they carry, and picture bubbles.
 {const o=flower('#ff6f9d',.24,1.05),p=flower('#ffc93c',.24,1.05),k=new T.Group();o.rotation.z=.35;p.rotation.z=-.35;k.add(o,p,flower('#ffffff',.26,1.05));k.scale.setScalar(.95);S.add(k);await shot('bunch',.6,.6,.1);S.remove(k)}
 {const k=shellG(.24,'#ff9d8e');S.add(k);await shot('shellet',.5,.5,.15);S.remove(k)}
 {const k=shellG(.2,'#f6c06b');k.rotation.x=-1.1;S.add(k);await shot('sandshell',.4,.4,.15);S.remove(k)}
 {const k=suitcase();k.rotation.y=.35;k.scale.setScalar(.95);S.add(k);await shot('bag',.6,.7,.5);S.remove(k)}
 // A cottage's door: the dark behind it, and the door itself from its hinge.
 {const k=new T.Group();arch(k,.5,.78,.1,mat('#4a2f1c'),0,.06,.05);arch(k,.36,.6,.02,mat('#8a5a2c',{emissive:'#ffb347',emissiveIntensity:.35}),0,.06,.16);k.scale.setScalar(.75);S.add(k);await shot('door_in',.9,1,.3);S.remove(k)}
 {const k=new T.Group();arch(k,.5,.78,.05,mat('#ffffff'),.25,.06,.05);arch(k,.34,.58,.03,mat('#dddddd'),.25,.12,.09);add(k,ball(.034),mat('#ffd257'),.42,.4,.13);k.scale.setScalar(.75);S.add(k);await shot('door_leaf',1,1,.3);S.remove(k)}
 {const k=new T.Group();add(k,rbox(.44,.74,.05,.02),mat('#ffffff'),.22,.04,0);for(const y of[.1,.42])add(k,rbox(.3,.25,.03,.02),mat('#dcdcdc'),.22,y,.03);add(k,ball(.034),mat('#ffd257'),.37,.4,.06);k.scale.setScalar(.75);S.add(k);await shot('door_side',1,1,.3);S.remove(k)}
 const fly=async(name,c,d)=>{const q=document.createElement('canvas');q.width=72;q.height=64;const x=q.getContext('2d');for(const s of[-1,1]){x.fillStyle=c;x.beginPath();x.ellipse(36+s*17,22,15,17,s*.5,0,7);x.fill();x.fillStyle=d;x.beginPath();x.ellipse(36+s*12,45,10,12,-s*.4,0,7);x.fill();x.fillStyle='rgba(255,255,255,.75)';x.beginPath();x.arc(36+s*20,19,5,0,7);x.fill()}x.strokeStyle='#3b2a1e';x.lineCap='round';x.lineWidth=6;x.beginPath();x.moveTo(36,18);x.lineTo(36,50);x.stroke();x.lineWidth=2.5;for(const s of[-1,1]){x.beginPath();x.moveTo(36,18);x.lineTo(36+s*8,5);x.stroke()}const b=await new Promise(r=>q.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:b});out.push({name,ax:36,ay:32})};
 await fly('fly0','#ffffff','#ffe3ee');await fly('fly1','#ffd24d','#ffb13d');await fly('fly2','#8fc7ff','#6aa9f2');
 const icon=async(name,f)=>{const c=document.createElement('canvas');c.width=c.height=160;const x=c.getContext('2d');x.scale(160/256,160/256);x.lineWidth=11;x.strokeStyle='#3b2a1e';x.fillStyle='#fffaf0';x.lineJoin='round';x.beginPath();x.arc(128,112,90,1.83,TAU+1.31);x.lineTo(128,238);x.closePath();x.fill();x.stroke();x.translate(128,112);f(x);
  const b=await new Promise(r=>c.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:b});out.push({name,ax:80,ay:150})};
 const dotI=(x,a,b,r,c)=>{x.fillStyle=c;x.beginPath();x.arc(a,b,r,0,7);x.fill()};
 await icon('b_flower',x=>{for(let i=0;i<5;i++)dotI(x,Math.cos(i/5*TAU-1.57)*32,Math.sin(i/5*TAU-1.57)*32,24,'#ff6f9d');dotI(x,0,0,20,'#ffc93c')});
 await icon('b_heart',x=>{x.scale(1.15,1.15);x.fillStyle='#f2566e';x.beginPath();x.moveTo(0,42);x.bezierCurveTo(-72,-6,-42,-62,0,-24);x.bezierCurveTo(42,-62,72,-6,0,42);x.fill()});
 await icon('b_sun',x=>{x.strokeStyle='#f5a623';x.lineWidth=11;x.lineCap='round';for(let i=0;i<8;i++){const a=i/8*TAU;x.beginPath();x.moveTo(Math.cos(a)*42,Math.sin(a)*42);x.lineTo(Math.cos(a)*58,Math.sin(a)*58);x.stroke()}dotI(x,0,0,30,'#ffc93c')});
 await icon('b_music',x=>{x.fillStyle=x.strokeStyle='#4f8fd1';x.lineWidth=11;for(const q of[-30,26]){x.beginPath();x.ellipse(q,34,17,13,-.3,0,7);x.fill();x.beginPath();x.moveTo(q+14,30);x.lineTo(q+14,-36);x.stroke()}x.lineWidth=16;x.beginPath();x.moveTo(-16,-34);x.lineTo(40,-40);x.stroke()});
 await icon('b_drop',x=>{x.fillStyle='#3aa5e0';x.beginPath();x.moveTo(0,-56);x.bezierCurveTo(16,-24,42,0,42,22);x.arc(0,18,42,.1,Math.PI-.1);x.bezierCurveTo(-42,0,-16,-24,0,-56);x.fill();x.fillStyle='#bfe8ff';x.beginPath();x.ellipse(-16,24,8,13,.3,0,7);x.fill()});
 await icon('b_fish',x=>{x.fillStyle='#4fa3d1';x.beginPath();x.ellipse(-8,0,40,25,0,0,7);x.fill();x.beginPath();x.moveTo(24,0);x.lineTo(56,-26);x.lineTo(56,26);x.closePath();x.fill();dotI(x,-28,-6,6,'#ffffff')});
 await icon('b_gem',x=>{x.fillStyle='#58c7f3';x.beginPath();x.moveTo(-26,-38);x.lineTo(26,-38);x.lineTo(50,-8);x.lineTo(0,48);x.lineTo(-50,-8);x.closePath();x.fill();x.fillStyle='#c4efff';x.beginPath();x.moveTo(-14,-38);x.lineTo(14,-38);x.lineTo(20,-8);x.lineTo(-20,-8);x.closePath();x.fill()});
 await icon('b_snow',x=>{x.strokeStyle='#5ab4e0';x.lineWidth=10;x.lineCap='round';for(let i=0;i<6;i++){x.save();x.rotate(i/6*TAU);x.beginPath();x.moveTo(0,0);x.lineTo(0,-52);x.moveTo(-15,-46);x.lineTo(0,-32);x.lineTo(15,-46);x.stroke();x.restore()}});
 await icon('b_star',x=>{x.fillStyle='#ffc93c';x.strokeStyle='#e09a1a';x.lineWidth=7;x.beginPath();for(let i=0;i<10;i++){const a=-Math.PI/2+i/10*TAU,r=i%2?25:56;x.lineTo(Math.cos(a)*r,Math.sin(a)*r)}x.closePath();x.fill();x.stroke()});
 await icon('b_fire',x=>{x.fillStyle='#f2803a';x.beginPath();x.moveTo(0,-58);x.bezierCurveTo(10,-26,46,-10,40,22);x.bezierCurveTo(36,50,-36,50,-40,22);x.bezierCurveTo(-42,2,-24,-8,-20,-26);x.bezierCurveTo(-8,-20,0,-36,0,-58);x.fill();x.fillStyle='#ffd24d';x.beginPath();x.moveTo(2,-12);x.bezierCurveTo(8,6,24,12,20,28);x.bezierCurveTo(14,44,-16,44,-20,26);x.bezierCurveTo(-20,10,-2,8,2,-12);x.fill()});
 // Flames, a bat, and a plain bit of string.
 const art=async(name,w,h,ax,ay,f)=>{const c=document.createElement('canvas');c.width=w;c.height=h;f(c.getContext('2d'));const b=await new Promise(r=>c.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:b});out.push({name,ax,ay})};
 for(const i of[0,1,2,3])await art('fire'+i,120,150,60,140,x=>{x.translate(60,140);const t=i/4*TAU;for(const[k,c]of[[1,'#f2603a'],[.74,'#ff9d2e'],[.45,'#ffe27a']]){x.fillStyle=c;x.beginPath();const l=10*Math.sin(t)*k,q=12*Math.cos(t)*k;x.moveTo(l,-128*k-q*.4);x.bezierCurveTo(14*k+q,-86*k,50*k,-62*k,42*k,-22*k);x.bezierCurveTo(36*k,6,-36*k,6,-42*k,-22*k);x.bezierCurveTo(-46*k,-58*k,-16*k-q,-72*k,l,-128*k-q*.4);x.fill()}});
 await art('bat',110,60,55,30,x=>{x.fillStyle='#3d3450';for(const s of[-1,1]){x.beginPath();x.moveTo(55,20);x.quadraticCurveTo(55+s*30,0,55+s*52,16);x.quadraticCurveTo(55+s*40,22,55+s*38,36);x.quadraticCurveTo(55+s*26,28,55+s*20,42);x.quadraticCurveTo(55+s*12,32,55,40);x.fill();x.beginPath();x.moveTo(55+s*2,18);x.lineTo(55+s*9,5);x.lineTo(55+s*12,20);x.fill()}x.beginPath();x.ellipse(55,27,12,15,0,0,7);x.fill();for(const s of[-1,1])dotI(x,55+s*5,23,3,'#ffe27a')});
 await art('line',8,8,4,0,x=>{x.fillStyle='#ffffff';x.fillRect(0,0,8,8)});
 {const c=document.createElement('canvas');c.width=96;c.height=48;const x=c.getContext('2d');x.scale(1,.5);const k=x.createRadialGradient(48,48,0,48,48,46);k.addColorStop(0,'rgba(28,58,42,.42)');k.addColorStop(.6,'rgba(28,58,42,.3)');k.addColorStop(1,'rgba(28,58,42,0)');x.fillStyle=k;x.fillRect(0,0,96,96);const b=await new Promise(r=>c.toBlob(r,'image/png'));await fetch('/pic/shadow',{method:'POST',body:b});out.push({name:'shadow',ax:48,ay:24})}

 }
 const p=folk(),v=new T.Vector3(),cam=new T.OrthographicCamera(-1,1,1,-1,.1,60);cam.position.set(0,Math.sin(EL)*20,Math.cos(EL)*20);cam.lookAt(0,0,0);cam.updateMatrixWorld();
 const where=o=>{p.g.updateMatrixWorld(true);o.getWorldPosition(v);v.project(cam);return[+(v.x).toFixed(4),+(v.y).toFixed(4)]};
 const pose={},put2=(n,ry,f)=>{pose[n]={ry,f}};
 for(const[d,ry]of[['f',0],['s',70*D],['b',180*D]])for(let i=0;i<12;i++)put2(`walk_${d}${i}`,ry,()=>stride(p,i/12*TAU/7.2));
 put2('idle_q',42*D,()=>{});put2('idle_f',0,()=>{});put2('idle_b',180*D,()=>{});put2('idle_s',70*D,()=>{});
 for(const i of[0,1,2,3])put2('wave_f'+i,0,()=>{p.arms[1].rotation.z=2+i*.28});
 for(const i of[1,2,3]){put2('cheer_f'+i,0,()=>{p.arms.forEach((a,k)=>{a.rotation.z=(k?1:-1)*[0,.95,1.8,2.6][i]})});put2('ear_f'+i,0,()=>{p.arms[1].rotation.x=-2.45*i/3;p.arms[1].rotation.z=.16+.03*i;p.body.rotation.z=-.03*i})}
 for(const i of[1,2,3,4])put2('bend_q'+i,42*D,()=>bend(p,i/4));
 put2('hold_q',42*D,()=>{p.arms[1].rotation.x=-1.4});
 // On the swing: both hands on the ropes, kicking.
 for(const i of[0,1,2])put2('sit_s'+i,70*D,()=>{p.body.rotation.x=-.12;p.legs.forEach(l=>{l.rotation.x=-1.5+(i-1)*.45;l.position.z=.02});p.arms.forEach((a,k)=>{a.rotation.x=-1.9;a.rotation.z=(k?1:-1)*.12})});
 // Lying back on the deck chair, kicking their feet.
 for(const i of[0,1,2,3])put2('lounge_l'+i,.25,()=>{const t=i/4*TAU;p.g.position.y=.02;p.body.rotation.x=-.72;p.body.position.z=-.08;p.head.rotation.x=.42;p.legs.forEach((l,k)=>{l.rotation.x=-1.48+.13*Math.sin(t+k*Math.PI);l.position.z=-.05});p.arms.forEach((a,k)=>{a.rotation.x=-2.75;a.rotation.z=(k?-1:1)*-.55})});
 if(!HEADS)for(const[n,{ry,f}]of Object.entries(pose)){reset(p);p.g.rotation.y=ry;p.g.position.set(0,0,0);f();p.head.visible=false;const at={head:where(p.head),hand:where(p.hands[1])};
  for(const l of['all','pants','skin','plain']){look(p.g,l);p.head.visible=false;await shot(`p_${n}_${l}`,1.5,1.6,.35,l=='all'?at:{})}}
 // Heads, drawn round the neck.
 p.head.visible=true;p.legs.forEach(l=>l.visible=false);p.arms.forEach(a=>a.visible=false);p.body.children.forEach(c=>{c.visible=c===p.head});
 for(const[d,ry,rx]of[['f',0,0],['q',42*D,0],['s',70*D,0],['b',180*D,0],['l',.25,-.3],...[1,2,3,4].map(i=>['n'+i,42*D,.47*i/4])]){reset(p);p.shades.visible=d=='l';p.g.rotation.y=ry;p.head.rotation.x=rx;p.g.position.set(0,0,0);
  p.g.updateMatrixWorld(true);p.head.getWorldPosition(v);p.g.position.sub(v);
  const only=(tops,scarf)=>{for(const k in p.tops)p.tops[k].visible=tops===k;p.head.traverse(m=>{if(m.userData.only)m.visible=scarf})};
  only(null,false);look(p.g,'all');await shot('h_'+d+'_skin',1.2,1.2,.5);look(p.g,'plain');await shot('h_'+d+'_plain',1.2,1.2,.5);
  only(null,true);look(p.g,'scarf');await shot('h_'+d+'_scarf',1.2,1.2,.5);
  for(const st of HAIR){only(st,false);for(const l of['hair','outfit','plain']){look(p.g,l);if(l=='plain'){p.head.children.forEach(m=>{if(m.isMesh){m.material=hole;m.renderOrder=-1}})}await shot(`h_${d}_${st}_${l}`,1.2,1.2,.5)}}}
}
 await fetch('/done',{method:'POST',body:JSON.stringify(out)})
}catch(e){await fetch('/log',{method:'POST',body:String(e&&e.stack||e)});await fetch('/done',{method:'POST',body:'[]'})}
