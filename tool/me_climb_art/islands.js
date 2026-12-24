// The Me tab's islands (2026-12-24): one floating island per region, each
// building drawn by itself over its bare island. See make_islands.py.
const TAU=Math.PI*2,FR=Math.PI/2,U=__U__;
const wob=(a,s)=>1+.05*Math.sin(3*a+s)+.03*Math.sin(5*a+2.1*s)+.015*Math.sin(11*a+3.3*s);
const at=(a,r,y)=>[Math.cos(a)*r,y,Math.sin(a)*r];
// a floating island: a soft top with a lip, layered earth, a rocky tail
function isle(o){const g=new T.Group(),{r=1.75,top,lip,soil,rock,s=1}=o;
 const disc=(R0,R1,h,y,c,n=1)=>{const geo=new T.CylinderGeometry(R0,R1,h,120,4),p=geo.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),a=Math.atan2(z,x),k=wob(a,s)*(1+(noise(x*3+s,p.getY(i)*4,z*3)-.5)*.07*n);p.setX(i,x*k);p.setZ(i,z*k)}geo.computeVertexNormals();add(g,geo,mat(c),0,y,0)};
 disc(r,r*1.02,.16,-.08,top,.2);disc(r*1.03,r*.98,.16,-.17,lip,.3);
 disc(r*.97,r*.84,.38,-.42,soil);
 const geo=new T.ConeGeometry(r*.86,1.75,64,14),p=geo.attributes.position;geo.rotateX(Math.PI);for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),a=Math.atan2(z,x),q=noise(a*2.2+s*3,y*2.4,s)+.5*noise(a*5+s,y*5,s*2),k=wob(a,s)*(.72+q*.42);p.setX(i,x*k);p.setZ(i,z*k);p.setY(i,y+(noise(x*3,s,z*3)-.5)*.16)}geo.computeVertexNormals();
 add(g,geo,mat(rock,{flatShading:true}),0,-1.42,0);
 sd=Math.round(s*97)+5;for(let i=0;i<5;i++){const a=rnd()*TAU;add(g,new T.DodecahedronGeometry(.07+rnd()*.1,0),mat(rock,{flatShading:true}),...at(a,r*(.75+rnd()*.35),-1.2-rnd()*.9))}
 return g}
const put=(g,o,x,z,k=1,ry=0,y=0)=>{o.position.set(x,y,z);o.scale.multiplyScalar(k);o.rotation.y=ry;g.add(o);return o};
// A building: kept by its word, so it can be drawn by itself.
const B=(g,word,o,...p)=>{put(g,o,...p);(g.userData.b??=[]).push([word,o]);return o};
const flowers=(g,n,r0,r1,s)=>{sd=s;for(let i=0;i<n;i++){const a=rnd()*TAU;add(g,new T.SphereGeometry(.035,8,6),mat(['#ff8fb0','#fff6e6','#f6c443','#c9a2ff'][i%4]),...at(a,r0+rnd()*(r1-r0),.02))}};
const trees=(g,n,k,r0,r1,s,h=.62,skip=()=>0)=>{sd=s;for(let i=0;i<n;i++){const a=rnd()*TAU,r=r0+rnd()*(r1-r0),x=Math.cos(a)*r,z=Math.sin(a)*r,t=tree(h*(.8+rnd()*.5),k);if(!skip(x,z))put(g,t,x,z)}};
const fall=(g,a,r,w,h,y=0)=>{const wm=mat('#8fdcf8',{emissive:'#bfeeff',emissiveIntensity:.3,roughness:.25}),f=mat('#ffffff',{emissive:'#e8f7ff',emissiveIntensity:.35});const p=at(a,r,y-h/2);add(g,rbox(w,h,.1,.04),wm,p[0],p[1]-h/2,p[2],m=>{m.rotation.y=-a+Math.PI/2});for(let i=0;i<3;i++)add(g,rbox(.035,h*(.5+.15*i),.12,.015),f,p[0]+(i-1)*w*.28,y-h*(.75+.05*i),p[2],m=>{m.rotation.y=-a+Math.PI/2});for(let i=0;i<9;i++)add(g,new T.SphereGeometry(.07+rnd()*.07,12,8),f,p[0]+(rnd()-.5)*w*1.3,y-h+rnd()*.1,p[2]+(rnd()-.3)*.18)};
function kite(){const g=new T.Group();const s=new T.Shape();s.moveTo(0,.42);s.lineTo(.3,.08);s.lineTo(0,-.42);s.lineTo(-.3,.08);s.lineTo(0,.42);add(g,new T.ExtrudeGeometry(s,{depth:.04,bevelEnabled:false}),mat('#e2573f'),0,1.25,0,m=>m.rotation.z=.4);for(let i=0;i<4;i++)add(g,new T.OctahedronGeometry(.07),mat(['#f6c443','#4db6ec'][i%2]),.2+.12*i,.75-.17*i,0);add(g,new T.CylinderGeometry(.03,.04,.9,8),mat('#8a5a34'),.55,.15,0);return g}
function balloon(){const g=new T.Group(),n=12;for(let i=0;i<n;i++)add(g,new T.SphereGeometry(.55,6,24,i/n*TAU,TAU/n),mat(i%2?'#fff3df':['#e2573f','#f6c443','#4db6ec'][Math.floor(i/2)%3]),0,1.5,0,m=>m.scale.y=1.12);add(g,rbox(.32,.26,.32,.05),mat('#b27a45'),0,.45,0);for(const x of[-.14,.14])for(const z of[-.14,.14])add(g,new T.CylinderGeometry(.012,.012,.42,6),mat('#6b4a2b'),x,.88,z);return g}
function bell(){const g=new T.Group();for(const x of[-.38,.38])add(g,box(.09,1,.09),mat('#8a5a34'),x,.5,0);add(g,gable(1.1,.32,.5),mat('#4f8fd1'),0,1,0);add(g,new T.CylinderGeometry(.1,.26,.36,24),mat('#f6c443',{roughness:.3}),0,.66,0);add(g,new T.SphereGeometry(.07,12,10),mat('#b98328'),0,.45,0);return g}
const pal={shore:['#f6e3b0','#ecd193','#d9b27a','#b98f66'],meadow:['#93d36c','#79bf55','#b87f4e','#a0714b'],woods:['#5aa64a','#478f3d','#a07048','#84604a'],river:['#8ccf6a','#74ba55','#b08058','#8d7a72'],hills:['#c5d275','#aab95c','#cdaa74','#b0987a'],mtn:['#eef1f8','#d3d7e6','#a69db4','#8d849f'],cloud:['#ffffff','#f1f5fd','#e4ebf7','#d5dff0'],peak:['#ffffff','#e3e9f5','#b8c0d6','#98a1bf']};
const mk=(n,s,r)=>{const[a,b,c,d]=pal[n];return isle({top:a,lip:b,soil:c,rock:d,s,r})};
const I={
shore(){const g=mk('shore',1.3,1.8);add(g,new T.CylinderGeometry(1.35,1.4,.07,80),mat('#62c6f0',{roughness:.3}),.42,.0,.62,m=>{m.scale.z=.62;m.receiveShadow=true});add(g,new T.CylinderGeometry(1.42,1.42,.05,80),mat('#d9f4ff'),.42,-.005,.62,m=>m.scale.z=.64);
 fall(g,FR-.28,1.72,.62,1.25,.03);fall(g,FR+.3,1.62,.3,.8,.03);
 B(g,'HUT',hut(),-.95,-.45,.95,.35);const p=pier(1.3,.85);B(g,'DOCK',p,.15,-.35,1,.12);B(g,'BOAT',boat(1,'#e2573f'),1.0,.5,.95,-.7,.03);B(g,'SHELL',shell(),-.95,.55,.62,.35);
 const palm=(x,z,k)=>{const t=new T.Group();for(let i=0;i<6;i++)add(t,new T.CylinderGeometry(.06,.07,.22,10),mat(i%2?'#a2673a':'#b98350'),i*i*.012,.1+i*.19,0);for(let i=0;i<7;i++){const a=i/7*TAU,l=new T.SphereGeometry(.4,12,8);l.scale(1,.1,.32);l.translate(.36,0,0);add(t,l,mat(i%2?'#4fae4a':'#66bf52'),.3,1.24,0,m=>{m.rotation.order='YXZ';m.rotation.y=a;m.rotation.z=-.42})}put(g,t,x,z,k)};palm(-.3,-1.25,1);palm(.75,-1.1,.8);palm(-1.5,.0,.65);return g},
meadow(){const g=mk('meadow',2.6,1.85);B(g,'BARN',barn(),-.95,-.75,.85,.35);B(g,'HOUSE',hs('#4db6ec'),.15,-1.0,.7,-.1);B(g,'FARM',farm(),1.0,-.45,.62,-.3);B(g,'WELL',well(),.05,.05,.85);B(g,'GARDEN',garden(),-.95,.55,.62,.3);trees(g,9,0,1.45,1.68,31,.55,(x,z)=>z>.7);put(g,tree(.6,0),1.35,.6);flowers(g,46,.7,1.7,9);
 for(const[x,z]of[[.75,.55],[1.0,.35]])add(g,new T.SphereGeometry(.13,16,12),mat('#fffaf0'),x,.15,z,m=>m.scale.set(1.25,1,1));for(const[x,z]of[[.9,.6],[1.15,.4]])add(g,new T.SphereGeometry(.07,12,10),mat('#3b2a1e'),x,.18,z);return g},
woods(){const g=mk('woods',4.1,1.85);trees(g,46,1,.75,1.72,17,.72,(x,z)=>z>.05&&Math.abs(x)<1.3||Math.hypot(x+.75,z+.35)<.55||Math.hypot(x-.8,z+.35)<.6);B(g,'CABIN',cabin(),-.75,-.3,.85,.35);B(g,'DEN',den(),-.95,.6,.6,.35);B(g,'LODGE',lodge(),.62,-.55,.7,-.25);B(g,'SWING',swing(),1.05,.55,.6,-.2);
 for(const[x,z]of[[-.3,.95],[.35,1.15],[1.5,.2]]){add(g,new T.CylinderGeometry(.03,.04,.12,8),mat('#fff3df'),x,.06,z);add(g,new T.SphereGeometry(.09,14,8,0,TAU,0,1.6),mat('#e2573f'),x,.1,z)}return g},
river(){const g=mk('river',5.7,1.85);const w=mat('#62c6f0',{roughness:.3});add(g,rbox(3.4,.06,.85,.03),w,0,-.01,.15,m=>m.rotation.y=.16);fall(g,.02,1.72,.75,1.4,.03);fall(g,Math.PI-.18,1.72,.75,1.1,.03);
 B(g,'MILL',mill(),-.85,-.55,.85,.3);B(g,'BRIDGE',bridge(),.3,.2,.62,1.4);B(g,'DAM',dam(),-1.0,.3,.42,.1);B(g,'CANOE',canoe(),1.05,.02,.5,.3);trees(g,16,0,1.2,1.65,41,.55,(x,z)=>z>-.35&&z<.75||z>.7&&x<.75);trees(g,8,1,.9,1.6,43,.6,(x,z)=>z>-.5);flowers(g,20,1,1.7,3);return g},
hills(){const g=mk('hills',7.2,1.85);for(const[x,z,k]of[[-1.1,-.9,.5],[.3,-1.2,.62],[1.25,-.7,.45]])add(g,new T.SphereGeometry(1,24,14),mat('#b3c062'),x,-.02,z,m=>m.scale.set(k*1.2,k*.6,k));B(g,'CASTLE',castle(),.0,-.55,.95,0,.12);B(g,'TOWER',tower(),-1.1,-.3,.62);B(g,'FORT',fort(),1.05,-.05,.55,-.3);B(g,'STATUE',statue(),-.55,.65,.7);const u=ruin();put(g,u,.55,.75,.42,.4);put(g,boulder(),-1.3,.5,.5);return g},
mtn(){const g=mk('mtn',8.4,1.85);for(const[x,z,k,h]of[[-.9,-.85,.85,3],[.25,-1.05,1.05,7],[1.15,-.65,.78,12],[-1.4,-.25,.5,15],[1.5,.1,.42,21]])put(g,peak(k,.6,h),x,z);B(g,'CAVE',cave(),-.85,.3,.5,.3);B(g,'IGLOO',igloo(),.75,.45,.55,-.2);B(g,'MINE',mine(),-.05,-.1,.42);B(g,'TUNNEL',tunnel(),.1,.85,.35);trees(g,8,1,1.2,1.6,77,.42,(x,z)=>z<-.2);return g},
cloud(){const g=new T.Group();sd=12;for(let i=0;i<34;i++){const a=i/34*TAU*2.4,r=.35+1.25*(i/34);const c=single(.9);put(g,c,Math.cos(a)*r,Math.sin(a)*r,.55+rnd()*.25,rnd()*6,-.42-.2*rnd())}for(let i=0;i<8;i++){const a=rnd()*TAU;put(g,single(.8),Math.cos(a)*.7,Math.sin(a)*.7,.5+rnd()*.3,0,-.85-rnd()*.3)}
 B(g,'BALLOON',balloon(),-.95,-.4,.95,0,.05);B(g,'WINDMILL',mill(),.75,-.5,.9,-.2,.05);B(g,'BELL',bell(),-.05,.25,.75,.1,.08);B(g,'KITE',kite(),1.05,.5,.75,0,.05);return g},
peak(){const g=mk('peak',10.3,1.45);for(const[x,z,k,h]of[[-.85,-.55,.55,33],[.85,-.6,.5,37],[-1.1,.2,.32,39]])put(g,peak(k,.75,h),x,z);put(g,lantern(),0,-.1,1.15);for(const[x,z]of[[.8,.5],[-.6,.75]]){const l=lamp(.7);put(g,l,x,z)}return g}};
function you(){const g=new T.Group(),w=mat('#f6c443',{roughness:.45});add(g,new T.CylinderGeometry(.36,.4,.12,40),w,0,.06,0);add(g,new T.TorusGeometry(.33,.05,12,40),w,0,.13,0,m=>m.rotation.x=Math.PI/2);add(g,new T.CylinderGeometry(.13,.27,.55,40),w,0,.44,0);add(g,new T.CylinderGeometry(.24,.24,.07,40),w,0,.74,0);add(g,new T.SphereGeometry(.25,36,28),w,0,.98,0);
 const e=mat('#2a1c12',{roughness:.3});for(const x of[-.085,.085])add(g,new T.SphereGeometry(.042,16,12),e,x,1.0,.225);add(g,new T.TorusGeometry(.05,.013,8,16,Math.PI),e,0,.94,.235,m=>m.rotation.z=Math.PI);
 add(g,rbox(.34,.36,.2,.07),mat('#a2673a'),0,.34,-.3);add(g,new T.CylinderGeometry(.08,.08,.44,16),mat('#e2573f'),0,.77,-.3,m=>m.rotation.z=Math.PI/2);
 const f=flag('#e2573f',.85);put(g,f,.42,-.02);return g}

// What stands in front hides what is behind: the island goes into the depth
// only, and shows nothing but the building's shadow on it.
const hold=new T.MeshBasicMaterial({colorWrite:false}),shade=new T.ShadowMaterial({opacity:.3,color:'#1b2a1a'});
function alone(g,o){const mine=new Set();o.traverse(m=>mine.add(m));const undo=[];
 const all=[];g.traverse(m=>{if(m.isMesh&&!mine.has(m))all.push(m)});all.forEach(m=>{let hid=false;for(const[,b]of g.userData.b){b.traverse(k=>{if(k===m)hid=true})}
  undo.push([m,m.material,m.castShadow,m.visible,m.renderOrder]);if(hid){m.visible=false;return}
  m.material=shade;m.castShadow=false;const h=new T.Mesh(m.geometry,hold);h.renderOrder=-1;h.castShadow=h.receiveShadow=false;h.userData.tmp=1;m.add(h)});
 return()=>{for(const[m,a,c,v,r]of undo){m.material=a;m.castShadow=c;m.visible=v;m.renderOrder=r;for(const h of[...m.children])if(h.userData.tmp)m.remove(h)}}}
function shoot(o,wU,hU,x,y,foot,elev=.52){const w=Math.round(wU*U),h=Math.round(hU*U),c=new T.OrthographicCamera(-wU/2,wU/2,hU-foot,-foot,.1,80);c.position.set(0,Math.sin(elev)*20,Math.cos(elev)*20);c.lookAt(0,0,0);c.updateMatrixWorld();c.updateProjectionMatrix();
 S.add(o);sun.position.set(5,9,7);sun.target.position.set(0,0,0);const sc=sun.shadow.camera;sc.left=sc.bottom=-3.2;sc.right=sc.top=3.2;sc.far=40;sc.updateProjectionMatrix();R.setViewport(x,H-y-h,w,h);R.setScissor(x,H-y-h,w,h);R.render(S,c);S.remove(o)}
R.toneMappingExposure=1.06;R.autoClear=false;R.setClearColor(0,0);R.clear();R.setScissorTest(true);
const JOB=__JOB__,CW=4.4,CH=4.9;
if(JOB.props){shoot(you(),1.6,1.6,0,0,.25,.35);shoot(single(1),2.4,1.6,Math.round(1.6*U),0,.35,.2);
 JOB.letters.forEach((ch,i)=>{const g=new T.Group(),t=tile(ch,'#f7dfae',.3);t.rotation.x=.42;t.rotation.z=(i%3-1)*.09;g.add(t);shoot(g,1.1,1.25,Math.round((i%8)*1.1*U),Math.round((1.6+1.25*Math.floor(i/8))*U),.62,.52)})}
else{let n=0;const cell=()=>{const x=(n%JOB.cols)*JOB.w,y=Math.floor(n/JOB.cols)*JOB.h;n++;return[x,y]};
 for(const name of JOB.islands){const g=I[name](),bs=g.userData.b||[];for(const[,o]of bs)o.visible=false;shoot(g,CW,CH,...cell(),2.35);
  for(const w of JOB.words[name]){const o=bs.find(b=>b[0]===w)[1];o.visible=true;const back=alone(g,o);shoot(g,CW,CH,...cell(),2.35);back();o.visible=false}}}
