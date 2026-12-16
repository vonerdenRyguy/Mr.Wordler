// A moving preview of the town up close (2026-12-15): not part of the game.
// The camera never turns, only slides and zooms, because the game would show
// ready-made pictures of all this from one angle.
const Q=new URLSearchParams(location.search),VW=720,VH=1280,FPS=30,LEN=20,TAU=Math.PI*2;
R.setSize(VW,VH);R.setClearColor('#8fd0f0',1);R.toneMappingExposure=1.12;

// ── The ground, painted ────────────────────────────────────────────────────
const GX=26,GZ=46,PXU=110,SHORE=6.3;
const PATHS=[[[-2.6,-2.5],[-2.3,-1.6],[-1.2,-.7],[-.3,.5]],[[2.3,-3.7],[1.9,-3],[.7,-2.4],[-.7,-1.2],[-.3,.5]],[[2.5,1.35],[1.7,1.6],[.5,1.2],[-.3,.5]],[[-.3,.5],[-.1,1.8],[-.7,2.9],[-.9,4.1]],[[-2.6,-2.5],[-4.5,-2],[-9,-3]]];
const spl=p=>new T.CatmullRomCurve3(p.map(([x,z])=>new T.Vector3(x,0,z)));
const pathPts=PATHS.map(p=>spl(p).getPoints(160));
const onPath=(x,z,r=.5)=>pathPts.some(p=>p.some(q=>Math.hypot(q.x-x,q.z-z)<r));
function ground(){const c=document.createElement('canvas');c.width=GX*PXU;c.height=GZ*PXU;const g=c.getContext('2d'),X=x=>(x+GX/2)*PXU,Z=z=>(z+GZ/2)*PXU;
 g.fillStyle='#7fc94f';g.fillRect(0,0,c.width,c.height);
 const blob=(x,z,r,col,a)=>{const k=g.createRadialGradient(X(x),Z(z),0,X(x),Z(z),r*PXU);k.addColorStop(0,col);k.addColorStop(1,col+'00');g.globalAlpha=a;g.fillStyle=k;g.fillRect(X(x-r),Z(z-r),2*r*PXU,2*r*PXU);g.globalAlpha=1};
 sd=11;for(let i=0;i<230;i++)blob((rnd()-.5)*GX,(rnd()-.5)*GZ,1+rnd()*2.2,['#a9dd5c','#5fb548','#8fd455'][i%3],.5);
 for(let i=0;i<9000;i++){const x=rnd()*c.width,y=rnd()*c.height;g.strokeStyle=i%2?'rgba(70,150,60,.22)':'rgba(200,240,130,.25)';g.lineWidth=2;g.beginPath();g.moveTo(x,y);g.lineTo(x+(rnd()-.5)*6,y-7-rnd()*6);g.stroke()}
 const edge=(o,col)=>{g.fillStyle=col;g.beginPath();g.moveTo(0,c.height);for(let x=-GX/2;x<=GX/2;x+=.1)g.lineTo(X(x),Z(3.35+o+.28*Math.sin(x*.9+1)+.14*Math.sin(x*2.3)+.05*Math.sin(x*7)));g.lineTo(c.width,c.height);g.fill()};
 edge(-.22,'#b9d56b');edge(0,'#f3dca2');edge(.5,'#f8e5b3');
 for(let i=0;i<2600;i++){const x=(rnd()-.5)*GX,z=4+rnd()*3;g.fillStyle=i%3?'rgba(205,165,100,.35)':'rgba(255,250,225,.6)';g.beginPath();g.arc(X(x),Z(z),1.5+rnd()*1.5,0,7);g.fill()}
 for(const[w,col]of[[.82,'#b98f58'],[.7,'#dcb57a'],[.46,'#e8c78f']])for(const p of pathPts)for(const q of p){if(q.z>3.7)continue;const r=w/2*(1+.1*Math.sin(q.x*9+q.z*7)+.06*Math.sin(q.x*21));g.fillStyle=col;g.beginPath();g.arc(X(q.x),Z(q.z),r*PXU,0,7);g.fill()}
 for(const p of pathPts)for(let i=0;i<p.length;i+=4){const q=p[i],a=rnd()*7,d=rnd()*.3;if(q.z>3.6)continue;g.fillStyle=rnd()>.5?'#c79f68':'#f4dcae';g.beginPath();g.ellipse(X(q.x+Math.cos(a)*d),Z(q.z+Math.sin(a)*d),4+rnd()*5,3+rnd()*3,a,0,7);g.fill()}
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;t.anisotropy=16;const m=new T.Mesh(new T.PlaneGeometry(GX,GZ),new T.MeshStandardMaterial({map:t,roughness:1}));m.rotation.x=-Math.PI/2;m.receiveShadow=true;S.add(m)}
ground();
const put=(o,x,z,ry=0,s=1)=>{o.position.set(x,0,z);o.rotation.y=ry;o.scale.multiplyScalar(s);S.add(o);return o};

// ── Houses ─────────────────────────────────────────────────────────────────
function cottage({roof,doorC,plaster='#fff6e3',wood='#8f5a33',w=2.3,fl=['#ff7fa8','#ffc93c','#ffffff']}){const g=new T.Group(),W=mat(wood);
 WALL.stone(g,w+.06,0,.24,'#cbbfa9');add(g,rbox(w,1.06,1.5,.04),mat(plaster),0,.2,-.8);
 const beam=(x,y,a,b,rz=0)=>add(g,rbox(a,b,.1,.025),W,x,y,0,m=>{m.rotation.z=rz});
 for(const x of[-w/2+.06,-.42,.42,w/2-.06])beam(x,.22,.11,1.02);beam(0,.2,w+.04,.1);beam(0,1.14,w+.08,.12);
 door(g,0,.06,.05,doorC,.5,.78);for(const s of[-1,1])win(g,s*(w/2-.365),.62,.02,.36,.36,TRIM,fl);
 wideRoof(g,w,1.2,.98,1.1,roof,TRIM,.24);frontGable(g,0,1.15,1.42,mat(plaster),roof,{z:.2,over:.24,rise:1.05});
 chim(g,w/2-.45,1.75,-.5,.75);
 bush(g,-w/2-.12,.22,1);bush(g,w/2+.16,.2,.9,'#63b84f','#ffd257');return g}
put(cottage({roof:'#e2553d',doorC:'#4fa84a'}),-2.7,-3.1);
put(cottage({roof:'#2fa5b8',doorC:'#f0805f',fl:['#ffffff','#b57be0','#ffc93c']}),2.3,-4.35);
put(cottage({roof:'#f0ae32',doorC:'#4f8fd1',w:2.1}),-6.2,-4.6);
put(cottage({roof:'#8a63c9',doorC:'#e2573f',w:2.1}),6.4,-3.4);

// The hut on the beach, up on its posts.
function beachHut(){const g=new T.Group(),w=1.9;for(const x of[-.85,0,.85])for(const z of[-1.1,.35])add(g,cyl(.07,.08,.5,10),mat('#8a5a34'),x,.2,z);
 for(let i=0;i<9;i++)add(g,rbox(2.3,.08,.2,.025),mat(i%2?'#c79558':'#b88347'),0,.4,-1.2+i*.215);
 WALL.straw(g,w,.46,.95,'#e9c985');for(const x of[-w/2,w/2])add(g,cyl(.07,.07,1.05,10),mat('#8a5a34'),x,.95,-.08);
 arch(g,.56,.8,.05,mat('#a8733c'),0,.46,-.04);arch(g,.44,.72,.06,mat('#5a3a20'),0,.46,-.03);
 for(const s of[-1,1]){add(g,rbox(.36,.34,.05,.03),mat('#a8733c'),s*.64,.82,-.02);add(g,box(.27,.25,.05),glow,s*.64,.99,0)}
 for(let i=0;i<5;i++){const r=1.62*(1-i*.19);add(g,cyl(r*.66,r,.36,4),mat(i%2?'#d8ab54':'#ebc574'),0,1.5+i*.235,-.5,m=>{m.geometry.rotateY(Math.PI/4);m.scale.z=.78})}
 add(g,ball(.1),mat('#ff8f6b'),0,2.75,-.5);
 for(let i=0;i<3;i++)add(g,rbox(.62,.07,.2,.02),mat('#b88347'),0,.08+i*.13,1.0-i*.2);
 for(let i=0;i<9;i++){const c=['#ff7fa8','#ffc93c','#7fd3f0'][i%3];add(g,ball(.05),mat(c,{emissive:c,emissiveIntensity:.35}),-.9+i*.225,1.27-.1*Math.sin(i/8*Math.PI),.42)}
 return g}
put(beachHut(),-2.75,4.0);

// Palms, parasol, deck chair, dock and boat.
const palms=[];
function palm(h=2.2){const g=new T.Group(),top=new T.Group();let x=0;
 for(let i=0;i<9;i++){x=.5*Math.pow(i/8,2);add(g,cyl(.085-.003*i,.11-.004*i,h/8.4,10),mat(i%2?'#b98a55':'#a87845'),x,(i+.5)*h/9,0,m=>{m.rotation.z=-.12*i/8})}
 top.position.set(x,h,0);
 for(let i=0;i<8;i++){const f=new T.Group();f.rotation.y=i/8*TAU+.2;for(let j=0;j<6;j++)add(f,new T.SphereGeometry(.2,10,8),mat(j%2?'#4fae4a':'#5fc057'),.16+j*.17,.1+.1*Math.sin(j*.75)-.028*j*j,0,m=>{m.scale.set(1.05,.28,.95-.12*j);m.rotation.z=.25-.2*j});top.add(f)}
 for(const[a,b]of[[.1,.05],[-.08,.08],[0,-.1]])add(top,ball(.1),mat('#7a4a2a'),a,-.04,b);
 g.add(top);palms.push(top);return g}
put(palm(2.5),-4.45,4.7,.2);put(palm(1.9),5.3,4.3,2.6);
function parasol(){const g=new T.Group();g.rotation.z=.14;add(g,cyl(.03,.03,1.5,8),mat('#fff3df'),0,.75,0);
 for(let i=0;i<10;i++)add(g,new T.ConeGeometry(.82,.36,4,1,true,i/10*TAU,TAU/10),mat(i%2?'#ffffff':'#f2766b',{side:2}),0,1.46,0);
 add(g,ball(.06),mat('#ffc93c'),0,1.66,0);return g}
const ps=new T.Group();ps.add(parasol());put(ps,.3,4.2);
const CH=[-.62,4.95];
function chair(){const g=new T.Group(),W=mat('#b27a45');
 for(const x of[-.26,.26]){add(g,rbox(.05,.05,.8,.02),W,x,.2,.1);add(g,rbox(.05,.72,.05,.02),W,x,.18,-.3,m=>{m.rotation.x=-.75});for(const z of[-.2,.42])add(g,cyl(.025,.025,.22,8),W,x,.11,z)}
 for(let i=0;i<5;i++)add(g,rbox(.5,.035,.155,.015),mat(i%2?'#ffffff':'#4fb3d9'),0,.23,.44-i*.155);
 for(let i=0;i<4;i++)add(g,rbox(.5,.17,.035,.015),mat(i%2?'#4fb3d9':'#ffffff'),0,.25+i*.125,-.3-i*.115,m=>{m.rotation.x=-.75});return g}
put(chair(),...CH);
put(pier(3.2,1),3.3,5.2);const bt=put(boat(1.5,'#f6c443'),4.7,8.1,.5);

// The garden: hedge, gate, beds of flowers on stems.
const GA=[2.5,-.45],flowers=[];
function flower(c,h=.34,s=1){const g=new T.Group();add(g,cyl(.014,.018,h,6),mat('#4c9a35'),0,h/2,0);
 for(const q of[-1,1])add(g,ball(.05,1),mat('#5fb548'),q*.05,h*.35,0,m=>{m.scale.set(1,.4,.6)});
 for(let i=0;i<5;i++)add(g,ball(.052*s),mat(c),Math.cos(i/5*TAU)*.068*s,h+.01,Math.sin(i/5*TAU)*.068*s,m=>{m.scale.y=.6});
 add(g,ball(.042*s),mat(c==='#ffc93c'?'#b9772f':'#ffd95a'),0,h+.035,0);return g}
{const g=new T.Group(),w=3.5,d=2.7;put(g,...GA);sd=5;
 const hedge=(x,z)=>{for(const[a,b,r]of[[0,0,.23],[.1,.12,.17],[-.1,.1,.18]])add(g,ball(r),mat(['#3f9650','#4fa84a','#58b24f'][Math.floor(rnd()*3)]),x+a,r*.95,z+b);if(rnd()>.45)add(g,ball(.05),mat(['#ffffff','#ff9dbd'][Math.floor(rnd()*2)]),x+rnd()*.2-.1,.36,z+.17)};
 for(let x=-w/2;x<=w/2+.01;x+=.29){hedge(x,-d/2);if(Math.abs(x)>.5)hedge(x,d/2)}
 for(let z=-d/2;z<=d/2;z+=.29){hedge(-w/2,z);hedge(w/2,z)}
 for(const s of[-1,1]){const b=s*.98;add(g,rbox(1.12,.09,1.9,.05),mat('#7d5232'),b,0,0);add(g,rbox(1.2,.05,1.98,.05),mat('#c9bfae'),b,0,0)}
 const cs=['#ff6f9d','#ffc93c','#ffffff','#b57be0','#ff8a4c'];
 for(const s of[-1,1])for(let r=0;r<6;r++)for(let i=0;i<4;i++){const f=flower(cs[r%5],.28+rnd()*.12,1.15);f.position.set(s*.98-.39+i*.26+(rnd()-.5)*.05,.08,-.8+r*.32);g.add(f);flowers.push(f);f.userData.k=[s,r,i]}
 for(const s of[-.5,.5]){add(g,rbox(.13,.72,.13,.03),mat('#fff6e3'),s,0,d/2);add(g,ball(.15),mat('#58ab47'),s,.78,d/2);for(let i=0;i<7;i++){const a=i/7*TAU;add(g,ball(.055),mat(i%2?'#ff7fa8':'#ffffff'),s+Math.cos(a)*.12,.8+.06*Math.sin(a*2),d/2+Math.sin(a)*.12)}}
 for(let i=0;i<6;i++)add(g,rbox(.4,.04,.3,.06),mat('#ddd2bd'),(i%2)*.06-.03,0,1.15-i*.42)}

// The well, the cherry trees, other trees, lamps, a fence and grass.
{const g=new T.Group();add(g,cyl(.46,.5,.5,26),mat('#b9b0a0'),0,.25,0);
 for(let r=0;r<3;r++)for(let i=0;i<12;i++){const a=(i+r*.5)/12*TAU;add(g,rbox(.22,.14,.07,.03),mat(sh('#c9c0b0',(hsh(i,r,3)-.5)*.3)),Math.sin(a)*.49,.02+r*.165,Math.cos(a)*.49,m=>{m.rotation.y=a})}
 add(g,cyl(.38,.38,.03,24),mat('#4db6e8'),0,.5,0);for(const x of[-.42,.42])add(g,cyl(.05,.05,1,10),mat('#8a5a34'),x,.95,0);
 add(g,lying(.06,.06,.84),mat('#a2673a'),0,1.15,0);add(g,cyl(.012,.012,.3,6),mat('#e8dcc0'),0,1,0);add(g,cyl(.13,.1,.18,14),mat('#9c6a3c'),0,.78,0);
 wideRoof(g,1.0,1.42,.36,.42,'#e07b4c',TRIM,.1);put(g,-1.85,.35,0,.95)}
const blossoms=[];
function cherry(s=1){const g=new T.Group(),top=new T.Group();add(g,cyl(.11,.2,1.1,10),mat('#7a5138'),0,.55,0);
 for(const q of[-1,1])add(g,cyl(.05,.09,.8,8),mat('#7a5138'),q*.24,1.2,0,m=>{m.rotation.z=-q*.65});sd=3;
 for(let i=0;i<34;i++){const a=rnd()*TAU,u=rnd()*2-1,r=.85*Math.cbrt(.4+rnd()*.6),q=Math.sqrt(1-u*u);add(top,ball(.27+rnd()*.12),mat(['#ffb3cb','#ffc7d9','#ff9fbf','#ffdbe7'][i%4]),Math.cos(a)*q*r*1.15,u*r*.72,Math.sin(a)*q*r)}
 for(let i=0;i<60;i++){const a=rnd()*TAU,u=rnd()*1.6-.6,q=Math.sqrt(Math.max(0,1-u*u));add(top,ball(.05,1),mat(i%2?'#ffffff':'#ff8fb5'),Math.cos(a)*q*1.28,u*.95,Math.abs(Math.sin(a)*q)*1.18)}
 top.position.y=1.9;g.add(top);blossoms.push(top);g.scale.setScalar(s);return g}
put(cherry(1.05),-.35,-3.6);put(cherry(1.15),5.4,.4);put(cherry(.95),-4.7,.9);
function leafy(s=1,k=0){const g=new T.Group();add(g,cyl(.1,.17,.7,9),mat('#8a5a34'),0,.35,0);const c=[['#4fa84a','#63bb4f','#7cc957'],['#3f9650','#55ad52','#6dc05a']][k%2];sd=17+k;
 for(let i=0;i<14;i++){const a=rnd()*TAU,u=rnd()*2-1,q=Math.sqrt(1-u*u);add(g,ball(.34),mat(c[i%3]),Math.cos(a)*q*.4,1.12+u*.42,Math.sin(a)*q*.4)}g.scale.setScalar(s);return g}
[[-5.1,-2.0,1.2],[-4.6,-5.6,1.4],[-.4,-6.2,1.5],[4.6,-5.9,1.4],[5.4,-1.6,1.1],[-6.4,-.4,1.3],[-7,2.2,1.2],[6.7,2.2,1.3],[-2.4,-6.6,1.5],[2,-7.3,1.5],[7,-6.5,1.5],[-7,-7.5,1.5],[-4.5,-8.5,1.6],[4.4,-9,1.6],[0,-9,1.6],[-6.2,-10.5,1.8],[-2.2,-11,1.8],[2.3,-11.2,1.8],[6.4,-10.8,1.8],[-4.3,-13,2],[.2,-13.2,2],[4.5,-13,2],[-7.8,-13.5,2],[8,-13.4,2]].forEach(([x,z,s],i)=>put(leafy(s,i),x,z));
function lampP(){const g=new T.Group();add(g,cyl(.035,.06,1.15,10),mat('#6b4a2b'),0,.57,0);add(g,rbox(.2,.24,.2,.04),mat('#ffe9a8',{emissive:'#ffb93d',emissiveIntensity:.9}),0,1.12,0);add(g,new T.ConeGeometry(.19,.16,4),mat('#6b4a2b'),0,1.44,0,m=>{m.rotation.y=Math.PI/4});return g}
put(lampP(),.45,.1);put(lampP(),-1.5,3.0);put(lampP(),-1.35,-1.75);
for(let i=0;i<6;i++){const g=new T.Group();add(g,rbox(.08,.46,.08,.02),mat('#fff3df'));if(i<5)for(const y of[.16,.32])add(g,rbox(.62,.05,.03,.01),mat('#fff3df'),.3,y,0);put(g,-5.8+i*.6,-1.35)}
{sd=77;const n=900,b=new T.ConeGeometry(.018,.15,4);b.translate(0,.07,0);
 const im=new T.InstancedMesh(b,new T.MeshStandardMaterial({color:'#ffffff',roughness:1}),n*3),o=new T.Object3D(),col=new T.Color();let k=0;
 const inGarden=(x,z)=>Math.abs(x-GA[0])<2.1&&Math.abs(z-GA[1])<1.8;
 for(let i=0;i<n;i++){const x=(rnd()-.5)*18,z=-11+rnd()*14;if(onPath(x,z,.5)||inGarden(x,z))continue;
  for(let j=-1;j<2;j++){o.position.set(x+j*.035,0,z);o.rotation.set(0,0,-j*.4);o.scale.setScalar(.8+rnd()*.7);o.updateMatrix();im.setMatrixAt(k,o.matrix);im.setColorAt(k++,col.set(['#5cb548','#75c850','#4aa044'][i%3]))}}
 im.count=k;im.receiveShadow=true;S.add(im);
 const cs=['#ffffff','#ffc93c','#ff8fb0','#ffffff'];for(let i=0;i<70;i++){const x=(rnd()-.5)*15,z=-8+rnd()*11;if(onPath(x,z,.6)||inGarden(x,z))continue;put(flower(cs[i%4],.16,.75),x,z)}}
for(const[x,z,r]of[[-1.0,2.2,.16],[.9,2.9,.13],[4.3,2.9,.2],[-4.9,2.9,.18],[1.9,3.9,.1]]){const g=new T.Group();add(g,ball(r,1),mat('#b9b4ac'),0,r*.6,0);add(g,ball(r*.6,1),mat('#cac5bc'),r*1.2,r*.35,.05);put(g,x,z)}
// Shells and a starfish on the sand.
function shellG(s=.2,c='#ff9d8e'){const g=new T.Group();for(let i=0;i<7;i++){const a=(i+.5)/7*Math.PI;add(g,new T.SphereGeometry(.5,12,10),mat(i%2?'#ffe0d6':c),Math.cos(a)*s*.5,Math.sin(a)*s*.5,0,m=>{m.scale.set(.42*s,1.05*s,.3*s);m.rotation.z=a-Math.PI/2})}add(g,ball(s*.24),mat(c));return g}
for(const[x,z,s,c]of[[-3.6,5.6,.12,'#f6c06b'],[2.3,5.0,.11,'#ffffff'],[2.6,5.75,.13,'#b9a3e8'],[-1.6,5.85,.1,'#ff9d8e']]){const g=shellG(s,c);g.rotation.x=-1.1;g.position.set(x,.03,z);S.add(g)}
{const g=new T.Group();for(let i=0;i<5;i++)add(g,ball(.07,1),mat('#f6a05a'),Math.cos(i/5*TAU)*.1,.03,Math.sin(i/5*TAU)*.1,m=>{m.scale.set(1.2,.5,.8);m.rotation.y=-i/5*TAU});put(g,-2.1,5.95)}

// ── The sea ────────────────────────────────────────────────────────────────
const strip=m=>{const g=new T.PlaneGeometry(GX,1,180,1);g.rotateX(-Math.PI/2);const k=new T.Mesh(g,m);k.frustumCulled=false;S.add(k);return k};
const sea=[['#fffdf4',0,.014],['#6fdcea',.14,.02],['#34bbe4',.75,.026],['#1f9dd8',1.8,.032],['#1a84c6',3.4,.038]].map(([c,o,y],i)=>{const m=strip(new T.MeshStandardMaterial({color:c,roughness:.55}));m.position.y=y;m.receiveShadow=true;return{g:m.geometry,o,i}});
const foam=[0,1,2,3].map(()=>{const m=strip(new T.MeshBasicMaterial({color:'#e9fbff',transparent:true}));m.position.y=.045;return m});
const wave=(x,t,k)=>.16*Math.sin(x*.8+k+t*.5)+.07*Math.sin(x*2.1-t*.9+k*2);
function seaAt(t){const tide=.2*Math.sin(t*1.25),n=181;
 for(const{g,o,i}of sea){const p=g.attributes.position;for(let k=0;k<n;k++){p.setZ(k,SHORE+o+(i<2?tide:tide*.3)+wave(p.getX(k),t,i>1?i*.7:0));p.setZ(k+n,GZ/2)}p.needsUpdate=true}
 foam.forEach((m,i)=>{const ph=(t*.16+i/4)%1,p=m.geometry.attributes.position,z=SHORE+.7+(1-ph)*3.4,w=.035+.05*Math.sin(ph*Math.PI);
  for(let k=0;k<n;k++){const x=p.getX(k),b=wave(x,t,i*1.9)*1.3,q=Math.max(0,Math.sin(x*1.3+i*2.2+.5*Math.sin(x*.7+i)));p.setZ(k,z+b-w*q);p.setZ(k+n,z+b+w*q)}
  p.needsUpdate=true;m.material.opacity=.8*Math.sin(ph*Math.PI)})}

// ── People ─────────────────────────────────────────────────────────────────
function person({skin,outfit,pants,hair,style,s=1}){const g=new T.Group(),body=new T.Group(),K=mat(skin,{roughness:.7}),O=mat(outfit),P=mat(pants),H2=mat(hair),eye=mat('#2d211b',{roughness:.3});g.add(body);
 const limb=(par,x,y,z,r,len,m,tip)=>{const a=new T.Group();a.position.set(x,y,z);add(a,new T.CapsuleGeometry(r,len,6,12),m,0,-len/2,0);tip(a,-len-r*.3);par.add(a);return a};
 const legs=[-1,1].map(q=>limb(g,q*.085,.28,0,.062,.13,P,(a,y)=>add(a,ball(.075),mat('#5a3a26'),0,y+.005,.03,m=>{m.scale.set(.95,.7,1.35)})));
 add(body,new T.CapsuleGeometry(.155,.15,8,18),O,0,.17,0,m=>{m.scale.set(1,1,.86)});
 if(style=='dress')add(body,new T.ConeGeometry(.25,.3,20,1),O,0,.07,0);else add(body,cyl(.158,.15,.09,18),P,0,.03,0,m=>{m.scale.z=.88});
 const arms=[-1,1].map(q=>limb(body,q*.17,.27,0,.05,.14,O,(a,y)=>add(a,ball(.055),K,0,y,0)));
 const head=new T.Group();head.position.y=.4;body.add(head);add(head,new T.SphereGeometry(.215,28,22),K,0,.17,0,m=>{m.scale.set(1.04,.97,1)});
 for(const q of[-1,1]){add(head,ball(.03),eye,q*.08,.17,.2,m=>{m.scale.set(.85,1.25,.5)});add(head,ball(.01,1),mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.6}),q*.08+.01,.187,.217);add(head,ball(.036),mat('#f58f86'),q*.135,.105,.165,m=>{m.scale.set(1,.65,.35)});add(head,ball(.045),K,q*.215,.16,0)}
 add(head,new T.TorusGeometry(.038,.009,6,14,Math.PI),eye,0,.115,.207,m=>{m.rotation.z=Math.PI});
 add(head,new T.SphereGeometry(style=='hat'?.228:.235,26,16,0,TAU,0,1.5),H2,0,style=='hat'?.16:.175,-.012,m=>{m.rotation.x=-.42});
 if(style!='hat')for(const[x,y,r]of[[-.1,.335,.075],[.02,.355,.08],[.12,.325,.07]])add(head,ball(r),H2,x,y,.1);
 if(style=='dress')for(const q of[-1,1]){add(head,ball(.095),H2,q*.235,.22,-.04);add(head,ball(.035),mat('#ff6f9d'),q*.2,.27,.02)}
 if(style=='hat'){const h=new T.Group();h.position.set(0,.29,-.02);h.rotation.x=-.16;add(h,cyl(.36,.38,.03,28),mat('#efcf85'));add(h,new T.SphereGeometry(.235,24,14,0,TAU,0,1.6),mat('#f3d793'));add(h,cyl(.238,.243,.055,24),mat('#e2573f'),0,.035,0);head.add(h)}
 const gl=new T.Group();for(const q of[-1,1])add(gl,ball(.06),mat('#2d3a4a',{roughness:.15}),q*.082,.175,.195,m=>{m.scale.set(1,.85,.4)});add(gl,box(.08,.014,.014),mat('#2d3a4a'),0,.185,.222);head.add(gl);gl.visible=false;
 g.scale.setScalar(s*1.25);S.add(g);return{g,body,legs,arms,head,glasses:gl}}
const reset=p=>{p.g.position.y=0;p.body.position.set(0,.27,0);p.body.rotation.set(0,0,0);p.body.scale.set(1,1,1);p.head.rotation.set(0,0,0);p.legs.forEach(l=>{l.rotation.set(0,0,0);l.position.z=0});p.arms.forEach((a,i)=>a.rotation.set(0,0,i?.16:-.16))};
const stride=(p,d)=>{const a=Math.sin(d*7.2);p.legs[0].rotation.x=a*.75;p.legs[1].rotation.x=-a*.75;p.arms[0].rotation.x=-a*.6;p.arms[1].rotation.x=a*.6;p.g.position.y=Math.abs(Math.cos(d*7.2))*.05;p.body.rotation.z=a*.05;p.head.rotation.z=-a*.04};
const breathe=(p,t)=>{const b=Math.sin(t*2.6);p.body.scale.set(1-b*.008,1+b*.014,1);p.head.rotation.z=Math.sin(t*1.1)*.05};
const route=(pts,t0,v=1.25)=>{const c=spl(pts),L=c.getLength(),dur=L/v;return{t0,t1:t0+dur,at(t){const u=cl((t-t0)/dur),p=c.getPointAt(u),q=c.getTangentAt(u);return{x:p.x,z:p.z,a:Math.atan2(q.x,q.z),d:u*L}}}};
const turn=(a,b,k)=>{let d=(b-a)%TAU;if(d>Math.PI)d-=TAU;if(d<-Math.PI)d+=TAU;return a+d*k};
function go(p,r,t){const w=r.at(t);p.g.position.x=w.x;p.g.position.z=w.z;p.g.rotation.y=w.a;if(t>r.t0&&t<r.t1)stride(p,w.d);return w}
// Picture bubbles over a head.
function bubble(f){const c=document.createElement('canvas');c.width=c.height=256;const x=c.getContext('2d');x.lineWidth=11;x.strokeStyle='#3b2a1e';x.fillStyle='#fffaf0';x.lineJoin='round';
 x.beginPath();x.arc(128,112,90,1.83,TAU+1.31);x.lineTo(128,238);x.closePath();x.fill();x.stroke();x.translate(128,112);f(x);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;const s=new T.Sprite(new T.SpriteMaterial({map:t,depthTest:false,toneMapped:false}));s.center.set(.5,.06);s.renderOrder=9;S.add(s);return s}
const dot=(x,a,b,r,c)=>{x.fillStyle=c;x.beginPath();x.arc(a,b,r,0,7);x.fill()};
const bFlower=bubble(x=>{for(let i=0;i<5;i++)dot(x,Math.cos(i/5*TAU-1.57)*32,Math.sin(i/5*TAU-1.57)*32,24,'#ff6f9d');dot(x,0,0,20,'#ffc93c')});
const bHeart=bubble(x=>{x.scale(1.15,1.15);x.fillStyle='#f2566e';x.beginPath();x.moveTo(0,42);x.bezierCurveTo(-72,-6,-42,-62,0,-24);x.bezierCurveTo(42,-62,72,-6,0,42);x.fill()});
const bSun=bubble(x=>{x.strokeStyle='#f5a623';x.lineWidth=11;x.lineCap='round';for(let i=0;i<8;i++){const a=i/8*TAU;x.beginPath();x.moveTo(Math.cos(a)*42,Math.sin(a)*42);x.lineTo(Math.cos(a)*58,Math.sin(a)*58);x.stroke()}dot(x,0,0,30,'#ffc93c')});
const bMusic=bubble(x=>{x.fillStyle=x.strokeStyle='#4f8fd1';x.lineWidth=11;for(const q of[-30,26]){x.beginPath();x.ellipse(q,34,17,13,-.3,0,7);x.fill();x.beginPath();x.moveTo(q+14,30);x.lineTo(q+14,-36);x.stroke()}x.lineWidth=16;x.beginPath();x.moveTo(-16,-34);x.lineTo(40,-40);x.stroke()});
const show=(b,p,a,z,t,up=1.12)=>{const k=ss(a,a+.25,t)*(1-ss(z-.2,z,t)),pop=k*(1+.18*Math.sin(cl((t-a)/.45)*Math.PI));b.visible=k>.01;b.scale.setScalar(.72*pop+.001);b.position.set(p.g.position.x,p.g.position.y+up+.03*Math.sin(t*3),p.g.position.z)};
const pip=person({skin:'#f3cda5',outfit:'#4fb0a6',pants:'#5b6c8f',hair:'#6b3f24',style:'short'}),moss=person({skin:'#b57a50',outfit:'#f0a63c',pants:'#4f7a9a',hair:'#3b2a20',style:'hat'}),june=person({skin:'#e0aa7c',outfit:'#ef6f93',pants:'#ffffff',hair:'#2e211b',style:'dress',s:.84});
// What they carry.
const bunch=new T.Group();['#ff6f9d','#ffc93c','#ffffff'].forEach((c,i)=>{const f=flower(c,.24,1.05);f.rotation.z=(i-1)*-.38;f.rotation.x=.2;bunch.add(f)});pip.arms[1].add(bunch);bunch.position.set(0,-.2,.04);bunch.rotation.x=-1.35;
const bag=new T.Group();add(bag,rbox(.1,.24,.32,.035),mat('#c0603a'),0,-.28,0);for(const z of[-.09,.09])add(bag,rbox(.108,.25,.03,.01),mat('#f3d793'),0,-.285,z);add(bag,new T.TorusGeometry(.05,.013,8,14),mat('#6b3a22'),0,-.03,0,m=>{m.rotation.y=Math.PI/2});
const held=shellG(.17);june.arms[1].add(held);held.position.set(0,-.24,.05);

// ── What each of them does ─────────────────────────────────────────────────
const [G0,G1]=GA,pick=flowers.filter(f=>{const[s,r,i]=f.userData.k;return s<0&&i==3&&(r==4||r==2)}).sort((a,b)=>b.position.z-a.position.z);
const spots=pick.map(f=>[G0-.02,G1+f.position.z+.02]);
const p1=route([[-1.4,-.8],[-.3,.5],[.9,1.45],[1.9,1.6],[2.5,1.2],spots[0]],-1.3,1.5),
 p2=route([spots[0],[G0+.02,(spots[0][1]+spots[1][1])/2],spots[1]],5.55,.85),
 p3=route([spots[1],[G0,G1+.6],[2.5,1.2],[1.7,1.6],[.4,1.2],[-.4,.4],[-1.2,-.7],[-2.2,-1.5],[-2.65,-2.35]],9.1,1.15);
function bend(p,k){p.body.rotation.x=.62*k;p.body.position.y=.27-.05*k;p.g.position.y-=.05*k;p.arms[0].rotation.x=mix(p.arms[0].rotation.x,-1.25,k);p.head.rotation.x=-.15*k;p.legs[0].rotation.x=-.22*k;p.legs[1].rotation.x=.25*k}
function pipAt(t){const p=pip,face=-Math.PI/2;reset(p);
 if(t<p1.t1)go(p,p1,t);
 else if(t<p2.t0){p.g.position.set(spots[0][0],0,spots[0][1]);breathe(p,t);p.g.rotation.y=turn(p1.at(p1.t1).a,face,ss(p1.t1,p1.t1+.3,t));bend(p,ss(p1.t1+.25,p1.t1+.75,t)*(1-ss(4.75,5.25,t)))}
 else if(t<p2.t1)go(p,p2,t);
 else if(t<p3.t0){p.g.position.set(spots[1][0],0,spots[1][1]);breathe(p,t);p.g.rotation.y=turn(face,.12,ss(7.3,7.7,t));bend(p,ss(p2.t1+.1,p2.t1+.55,t)*(1-ss(7.2,7.55,t)));
  const j=ss(7.6,7.9,t)*(1-ss(8.8,9.1,t));p.g.position.y+=Math.abs(Math.sin((t-7.7)*6.2))*.13*j;p.arms[1].rotation.x=mix(0,-1.5,j);p.arms[1].rotation.z=mix(.16,-.35,j);p.arms[0].rotation.z=mix(-.16,-1.9,j)}
 else if(t<p3.t1){go(p,p3,t);p.arms[1].rotation.x=-1}
 else{p.g.position.set(-2.7,0,-2.35);p.g.rotation.y=Math.PI}
 const home=ss(p3.t1,p3.t1+.45,t);p.g.visible=home<1;p.g.position.z-=home*.7;
 const got=[4.35,6.95];pick.forEach((f,i)=>{f.visible=t<got[i]});bunch.visible=t>got[0];bunch.children[1].visible=bunch.children[2].visible=t>got[1];
 show(bFlower,p,2.6,4.1,t);show(bHeart,p,7.75,9.2,t,1.2)}
const m1=route([[2.3,-3.75],[1.9,-3],[.7,-2.4],[-.6,-1.2],[-.3,.5],[-.1,1.8],[-.6,2.9],[-1.15,3.9],[-1.2,4.75]],2.9,1.2);
function mossAt(t){const p=moss;reset(p);p.g.visible=t>=m1.t0;p.glasses.visible=t>13;const sit=ss(12.1,12.75,t);
 if(t<m1.t1){go(p,m1,t);p.arms[0].rotation.x=0;p.arms[0].rotation.z=-.2}
 else{const end=m1.at(m1.t1),k=ss(12.0,12.5,t);breathe(p,t);const hop=ss(m1.t1+.2,m1.t1+.3,t)*(1-ss(11.75,12,t));
  p.g.rotation.y=turn(end.a,0,ss(m1.t1,m1.t1+.35,t));p.g.position.set(mix(end.x,CH[0],k),Math.abs(Math.sin((t-m1.t1)*7))*.12*hop,mix(end.z,CH[1]+.02,k));
  p.arms.forEach((a,i)=>{a.rotation.z=mix(a.rotation.z,(i?1:-1)*2.6,hop)});
  if(sit>0){p.g.position.y=Math.sin(k*Math.PI)*.22+.02*sit;p.body.rotation.x=-.72*sit;p.body.position.z=-.08*sit;p.head.rotation.x=.42*sit;
   p.legs.forEach((l,i)=>{l.rotation.x=(-1.48+.12*Math.sin(t*3+i*1.6))*sit;l.position.z=-.05*sit});
   p.arms.forEach((a,i)=>{a.rotation.x=-2.75*sit;a.rotation.z=mix(a.rotation.z,(i?-1:1)*-.55,sit)})}}
 const carried=t<m1.t1+.1;if(carried){p.arms[0].add(bag);bag.position.set(0,-.2,0);bag.rotation.set(0,0,.2);bag.scale.setScalar(1)}else{S.add(bag);bag.position.set(-1.42,.52,4.8);bag.rotation.set(0,.5,0);bag.scale.setScalar(1.25)}
 show(bSun,p,13.2,15.6,t,1.1)}
const SP=[1.35,5.45],lies=shellG(.17);lies.rotation.x=-1;lies.position.set(SP[0]+.2,.05,SP[1]+.32);S.add(lies);
const j1=route([[4.3,3.6],[3.5,4.6],[2.5,5.35],[1.95,5.4],SP],9.3,1.0);
function juneAt(t){const p=june,a=j1.t1,w=j1.at(t);reset(p);
 if(t<a){go(p,j1,t);if(t<j1.t0)breathe(p,t)}
 else{p.g.position.set(SP[0],0,SP[1]);p.g.rotation.y=turn(w.a,.5,ss(a,a+.3,t));breathe(p,t);
  const k=ss(a+.3,a+.75,t)*(1-ss(a+1.15,a+1.6,t));p.body.rotation.x=.7*k;p.g.position.y=-.06*k;p.legs[0].rotation.x=-.45*k;p.legs[1].rotation.x=.3*k;p.arms[1].rotation.x=-1.3*k;
  const ear=ss(a+1.7,a+2.1,t)*(1-ss(a+4,a+4.4,t));p.arms[1].rotation.x=mix(p.arms[1].rotation.x,-2.45,ear);p.arms[1].rotation.z=mix(.16,.25,ear);p.head.rotation.z=(-.22+.05*Math.sin(t*4))*ear;
  const up=ss(a+4.2,a+4.5,t);p.arms.forEach((x,i)=>{x.rotation.z=mix(x.rotation.z,(i?1:-1)*2.5,up)});p.g.position.y+=Math.abs(Math.sin((t-a)*6))*.14*up}
 lies.visible=t<a+.95;held.visible=!lies.visible;show(bMusic,p,a+2,a+4.3,t,.98)}

// ── Petals, smoke and butterflies ──────────────────────────────────────────
const petals=[];
{const s=new T.Shape();s.moveTo(0,0);s.bezierCurveTo(.06,.03,.06,.1,.015,.125);s.lineTo(0,.108);s.lineTo(-.015,.125);s.bezierCurveTo(-.06,.1,-.06,.03,0,0);const g=new T.ShapeGeometry(s,8);g.translate(0,-.06,0);sd=41;
 for(let i=0;i<280;i++){const m=new T.Mesh(g,mat(['#ffb3cb','#ffcfdf','#ff9fbf'][i%3],{side:2,emissive:'#ff9fbf',emissiveIntensity:.25}));m.castShadow=i%2==0;S.add(m);petals.push({m,x:rnd()*15-7.5,z:rnd()*15-8,p:rnd(),v:.085+rnd()*.05,a:rnd()*7,s:.9+rnd()*.6})}
 for(let i=0;i<110;i++){const m=new T.Mesh(g,mat('#ffb9cf',{side:2})),t=[[-.35,-3.6],[5.4,.4],[-4.7,.9]][i%3],a=rnd()*7,r=.3+rnd()*1.7;m.position.set(t[0]+Math.cos(a)*r,.012,t[1]+Math.sin(a)*r*.8+.2);m.rotation.set(-Math.PI/2,0,rnd()*7);m.receiveShadow=true;S.add(m)}}
function petalsAt(t){for(const q of petals){const k=(q.p+t*q.v)%1;q.m.position.set(q.x+k*2.6+.35*Math.sin(t*1.3+q.a),5.2*(1-k)+.02,q.z+.25*Math.sin(t*.9+q.a*2));q.m.rotation.set(t*1.7*q.s+q.a,t*1.1+q.a,t*.8);q.m.scale.setScalar(q.s*Math.min(1,k*8,(1-k)*12)+.001)}}
const smoke=[];for(const[x,z]of[[-2.0,-3.6],[3.0,-4.85]])for(let i=0;i<7;i++){const m=new T.Mesh(ball(.2,3),new T.MeshStandardMaterial({color:'#ffffff',transparent:true,emissive:'#dfe6ee',emissiveIntensity:.5}));S.add(m);smoke.push({m,x,z,p:i/7})}
const flies=['#ffffff','#ffd24d','#8fc7ff'].map((c,i)=>{const g=new T.Group(),w=[-1,1].map(q=>{const a=new T.Group();add(a,new T.CircleGeometry(.07,12),mat(c,{side:2,emissive:c,emissiveIntensity:.2}),q*.06,0,0,m=>{m.rotation.x=-Math.PI/2;m.scale.y=1.3});g.add(a);return a});add(g,new T.CapsuleGeometry(.011,.07,4,6),mat('#3b2a1e'),0,0,0,lie);S.add(g);return{g,w,i}});

// ── Light and camera ───────────────────────────────────────────────────────
S.add(new T.HemisphereLight('#e6f5ff','#a9cf8a',1.35));
const sunL=new T.DirectionalLight('#fff0cf',2.7);sunL.castShadow=true;sunL.shadow.mapSize.set(4096,4096);sunL.shadow.bias=-.0005;sunL.shadow.normalBias=.025;sunL.shadow.radius=3;Object.assign(sunL.shadow.camera,{left:-11,right:11,top:12,bottom:-12,near:1,far:60});S.add(sunL,sunL.target);sunL.position.set(-9,17,10);
const rimL=new T.DirectionalLight('#a9ccff',.6);rimL.position.set(7,4,-6);S.add(rimL);
const cam=new T.PerspectiveCamera(22,VW/VH,.5,120),TILT=41*D;
// [time, x, z, how many squares wide the picture is]
const SHOT=[[0,.2,.2,11.5],[.5,.2,.2,11.5],[3.1,2.3,-1.15,4.3],[8.7,2.2,-1.1,4.0],[11.0,-.5,3.75,5.2],[16.4,-.3,3.85,4.8],[19.2,.2,.2,11.5],[20,.2,.2,11.5]];
function camAt(t){let i=0;while(i<SHOT.length-2&&t>SHOT[i+1][0])i++;const a=SHOT[i],b=SHOT[i+1],k=ss(a[0],b[0],t),w=Math.exp(mix(Math.log(a[3]),Math.log(b[3]),k)),x=mix(a[1],b[1],k),z=mix(a[2],b[2],k),d=w/2/Math.tan(11*D)/(VW/VH);cam.position.set(x,Math.sin(TILT)*d+.3,z+Math.cos(TILT)*d);cam.lookAt(x,.3,z)}
function draw(t){camAt(t);pipAt(t);mossAt(t);juneAt(t);petalsAt(t);seaAt(t);
 for(const s of smoke){const k=(s.p+t*.14)%1;s.m.position.set(s.x+k*k*.9+.08*Math.sin(t+k*9),2.75+k*1.7,s.z);s.m.scale.setScalar(.35+k*1.1);s.m.material.opacity=.75*Math.min(1,k*6)*(1-k)}
 for(const f of flies){const a=t*.7+f.i*2.1;f.g.position.set(2.5+Math.sin(a)*1.5+.2*Math.sin(t*3+f.i),.75+.18*Math.sin(t*2.4+f.i*2),-.5+Math.cos(a*1.3)*1.1);f.g.rotation.y=Math.atan2(Math.cos(a),-Math.sin(a*1.3));f.w.forEach((w,i)=>{w.rotation.z=(i?1:-1)*(.3+.9*Math.abs(Math.sin(t*13+f.i)))})}
 flowers.forEach(f=>{f.rotation.z=.07*Math.sin(t*1.8+f.position.x*2+f.position.z)});
 palms.forEach((p,i)=>{p.rotation.z=.04*Math.sin(t*1.2+i);p.rotation.y=.05*Math.sin(t*.8+i)});blossoms.forEach((b,i)=>{b.rotation.z=.018*Math.sin(t*1.1+i*2)});
 bt.position.y=.05+.04*Math.sin(t*1.6);bt.rotation.z=.05*Math.sin(t*1.3);R.render(S,cam)}

// ── Pictures and the film ──────────────────────────────────────────────────
const post=(u,body)=>fetch(u,{method:'POST',body}),jpg=q=>new Promise(r=>R.domElement.toBlob(r,'image/jpeg',q));
try{
 if(Q.get('at'))for(const t of Q.get('at').split(',')){draw(+t);await post('/frame/'+t,await jpg(.92))}
 else{ // every frame first, then played into the recorder in real time
  const n=FPS*LEN,imgs=[];for(let i=0;i<n;i++){draw(i/FPS);imgs.push(await jpg(.96));if(i%100==0)await post('/log','frame '+i)}
  const c=document.createElement('canvas');c.width=VW;c.height=VH;document.body.append(c);const x=c.getContext('2d');
  const ready=new Map(),load=async i=>{if(i<n&&!ready.has(i))ready.set(i,await createImageBitmap(imgs[i]))};for(let i=0;i<30;i++)await load(i);x.drawImage(ready.get(0),0,0);
  const type=['video/mp4;codecs=avc1.640028','video/mp4','video/webm'].find(m=>MediaRecorder.isTypeSupported(m)),rec=new MediaRecorder(c.captureStream(FPS),{mimeType:type,videoBitsPerSecond:9e6}),parts=[];
  rec.ondataavailable=e=>parts.push(e.data);const done=new Promise(r=>{rec.onstop=r});rec.start();const z=performance.now();let last=-1,missed=0;
  await new Promise(r=>{const id=setInterval(()=>{const i=Math.floor((performance.now()-z)/1000*FPS);if(i>=n){clearInterval(id);return r()}if(i!=last){const b=ready.get(i);if(b){x.drawImage(b,0,0);for(let j=last;j<i;j++){ready.get(j)?.close();ready.delete(j)}}else missed++;last=i;load(i+29);load(i+28)}},4)});
  rec.stop();await done;await post('/log','missed '+missed);await post('/video/'+(type.includes('mp4')?'mp4':'webm'),new Blob(parts))}
 await post('/done','ok')}catch(e){await post('/done','ERR '+e.stack)}
