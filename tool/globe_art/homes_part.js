// Block houses: a filled block of letters grows a villager home. Rows are the
// kinds (cottage, longhouse, manor, great hall, palace), columns the regions
// (shore, meadow, woods, river, hills, mountains, cloud cap), in the order of
// HomeKind and Band in the app. A home stands on the back rows of the letter
// block that makes it, its doorstep on the line before the front row (z = 0
// here, 82% down the picture). render_homes.sh puts this after the helpers in
// sprites.html.
const glass=mat('#ffc857',{emissive:'#ff9d1e',emissiveIntensity:.55});
const ST=[
 {n:'shore',wall:'#fff1dc',wall2:'#f7c9b4',roof:'#2fa9b8',roof2:'#23909f',trim:'#ffffff',door:'#f2836b',chim:'#f3dfc2'},
 {n:'meadow',wall:'#fff3df',wall2:'#ffdf9e',roof:'#e2573f',roof2:'#c9452f',trim:'#ffffff',door:'#4fa84a',chim:'#c98f6b'},
 {n:'woods',wall:'#a8703e',wall2:'#8f5c30',roof:'#4f8f46',roof2:'#3f7a3a',trim:'#e8cfa0',door:'#5a3a20',chim:'#a29d96',log:1},
 {n:'river',wall:'#e3f1f8',wall2:'#bfe0ee',roof:'#3f74c4',roof2:'#3263ad',trim:'#ffffff',door:'#e0a15a',chim:'#b9b4ac'},
 {n:'hills',wall:'#d8cdb0',wall2:'#c2b492',roof:'#8a63c9',roof2:'#7450b3',trim:'#f3ead2',door:'#7a4a2a',chim:'#b3a683',stone:1},
 {n:'mountains',wall:'#b98055',wall2:'#9d683f',roof:'#f6fbff',roof2:'#dcebf6',trim:'#ffe2ae',door:'#b4372a',chim:'#8b8299',snow:1},
 {n:'cloud',wall:'#fffdf6',wall2:'#f1e7ff',roof:'#f5b82e',roof2:'#e09c14',trim:'#ffffff',door:'#9a6bd0',chim:'#ffffff',cloud:1}];
function win(g,s,x,y,z,w=.2,h=.24,ry=0){const k=new T.Group();add(k,box(w+.07,h+.07,.05),mat(s.trim));add(k,box(w,h,.07),glass);add(k,box(.022,h,.085),mat(s.trim));add(k,box(w,.022,.085),mat(s.trim));
 add(k,box(w+.12,.035,.1),mat(s.trim),0,-h/2-.05,.03);k.position.set(x,y,z);k.rotation.y=ry;g.add(k);return k}
function round(g,s,x,y,z,r=.13){add(g,new T.CylinderGeometry(r+.04,r+.04,.05,24),mat(s.trim),x,y,z,k=>{k.rotation.x=Math.PI/2});add(g,new T.CylinderGeometry(r,r,.07,24),glass,x,y,z,k=>{k.rotation.x=Math.PI/2});add(g,box(.02,r*2,.085),mat(s.trim),x,y,z);add(g,box(r*2,.02,.085),mat(s.trim),x,y,z)}
function door(g,s,x,z,w=.26,h=.44,y=0){add(g,rbox(w+.1,h+.02,.06,.02),mat(s.trim),x,y,z-.01);add(g,new T.CylinderGeometry((w+.1)/2,(w+.1)/2,.06,20),mat(s.trim),x,y+h,z-.01,k=>{k.rotation.x=Math.PI/2});
 add(g,box(w,h,.07),mat(s.door),x,y+h/2,z+.01);add(g,new T.CylinderGeometry(w/2,w/2,.07,20),mat(s.door),x,y+h,z+.01,k=>{k.rotation.x=Math.PI/2});add(g,new T.SphereGeometry(.025,10,8),mat('#ffd257'),x+w*.3,y+h*.5,z+.06);add(g,rbox(w+.2,.06,.2,.02),mat(s.chim),x,y,z+.1)}
// A roof with its ridge along x or z, a soft overhang, and rows of shingles.
function roof(g,s,w,h,d,x,y,z,alongX){const k=new T.Group(),a=alongX?d:w,b=alongX?w:d;const len=Math.hypot(a/2,h),an=Math.atan2(h,a/2);
 add(k,gable(a*.9,h*.92,b*.9),mat(s.log||s.snow?s.wall2:s.wall));
 for(const q of[-1,1]){const p=new T.Group();p.position.set(q*a/4,h/2,0);p.rotation.z=-q*an;const n=5;for(let i=0;i<n;i++){const t=(i+.5)/n-.5;add(p,rbox(len/n*1.25,.07,b,.025),mat(i%2?s.roof:s.roof2),q*t*len,.0+(n-i)*.006,0,m=>{m.rotation.z=q*.05})}
  if(s.snow)for(let i=0;i<6;i++)add(p,new T.ConeGeometry(.025,.1+.05*(i%3),6),mat('#e9f6ff'),q*len*.5,-.03,-b/2+.1+i*(b-.2)/5,m=>{m.rotation.z=q*an+Math.PI});k.add(p)}
 add(k,new T.CylinderGeometry(.05,.05,b+.03,10),mat(s.trim),0,h+.04,0,m=>{m.rotation.x=Math.PI/2});k.position.set(x,y,z);if(alongX)k.rotation.y=Math.PI/2;g.add(k)}
function body(g,s,w,h,d,x=0,y=0,z=0){if(s.log){const n=Math.round(h/.12);for(let i=0;i<n;i++){const c=mat(i%2?s.wall:s.wall2);add(g,new T.CylinderGeometry(.065,.065,w+.1,10),c,x,y+.06+i*h/n,z+d/2-.05,k=>{k.rotation.z=Math.PI/2});add(g,new T.CylinderGeometry(.065,.065,w+.1,10),c,x,y+.06+i*h/n,z-d/2+.05,k=>{k.rotation.z=Math.PI/2});
   for(const q of[-1,1])add(g,new T.CylinderGeometry(.065,.065,d+.1,10),c,x+q*(w/2-.05),y+.06+i*h/n,z,k=>{k.rotation.x=Math.PI/2})}add(g,box(w-.1,h,d-.1),mat(s.wall2),x,y+h/2,z)}
 else{add(g,rbox(w,h,d,.05),mat(s.wall),x,y,z);add(g,rbox(w+.05,.1,d+.05,.03),mat(s.wall2),x,y,z);
  if(s.stone){sd=31;for(let i=0;i<w*h*14;i++)add(g,rbox(.13+rnd()*.06,.075,.03,.012),mat(i%2?'#c4b794':'#e6dcc0'),x+(rnd()-.5)*(w-.2),y+.1+rnd()*(h-.2),z+d/2)}
  if(s.snow)for(const q of[-1,1])add(g,box(.07,h,.07),mat('#7a4a2a'),x+q*(w/2-.02),y+h/2,z+d/2-.01)}}
function chimney(g,s,x,y,z,h=.4){add(g,rbox(.17,h,.17,.03),mat(s.chim),x,y,z);add(g,rbox(.23,.06,.23,.02),mat(s.trim),x,y+h-.02,z);if(s.snow)add(g,new T.SphereGeometry(.11,12,8),mat('#ffffff'),x,y+h+.03,z,k=>{k.scale.y=.5})}
function cone(g,s,r,h,x,y,z){const n=4;for(let i=0;i<n;i++){const a=r*(1-i/n),b=r*(1-(i+1.25)/n);add(g,new T.CylinderGeometry(Math.max(.01,b),a,h/n*1.25,22),mat(i%2?s.roof:s.roof2),x,y+h*(i+.5)/n,z)}add(g,new T.SphereGeometry(.045,12,10),mat('#ffd257',{emissive:'#ffb51c',emissiveIntensity:.5}),x,y+h+.1,z)}
function turret(g,s,r,h,x,z,y=0,c=.6){add(g,new T.CylinderGeometry(r,r*1.08,h,22),mat(s.wall),x,y+h/2,z);add(g,new T.CylinderGeometry(r*1.16,r*1.06,.1,22),mat(s.trim),x,y+h,z);cone(g,s,r*1.35,c,x,y+h+.04,z);win(g,s,x,y+h*.68,z+r*.98,.11,.18)}
// Flower boxes, shells, mushrooms...: what grows by a home in each region.
function bits(g,s,w,z,y,n=4){sd=7+Math.round(w*10);for(let i=0;i<n;i++){const q=i%2?1:-1,x=q*(w/2-.02-Math.floor(i/2)*.16),zz=z+(i%3)*.05;
  if(s.n=='shore'){add(g,new T.SphereGeometry(.07,14,10,0,6.3,0,1.57),mat(i%2?'#f4a9a0':'#ffffff'),x,y,zz);add(g,new T.ConeGeometry(.05,.16,5),mat('#6cc7a0'),x+q*.1,y+.07,zz-.12)}
  else if(s.n=='meadow'||s.n=='cloud'){for(let j=0;j<3;j++){add(g,new T.SphereGeometry(.055,12,10),mat('#4fa84a'),x+(j-1)*.07,y+.04,zz);add(g,new T.SphereGeometry(.042,12,10),mat(s.cloud?['#f7c3e6','#cfe0ff','#ffe08a'][j]:['#ff6f9d','#ffc93c','#ffffff'][j]),x+(j-1)*.07,y+.12,zz+.02)}}
  else if(s.n=='woods'){add(g,new T.CylinderGeometry(.03,.035,.1,8),mat('#fff3df'),x,y+.05,zz);add(g,new T.SphereGeometry(.075,14,8,0,6.3,0,1.57),mat('#e2573f'),x,y+.09,zz);add(g,new T.SphereGeometry(.02,8,6),mat('#ffffff'),x+.02,y+.15,zz+.04)}
  else if(s.n=='river'){for(let j=0;j<3;j++){add(g,new T.CylinderGeometry(.012,.015,.34+.06*j,6),mat('#5f9c4a'),x+(j-1)*.05,y+.17,zz);add(g,new T.CylinderGeometry(.028,.028,.1,8),mat('#7a4a2a'),x+(j-1)*.05,y+.34+.05*j,zz)}}
  else if(s.n=='hills'){for(let j=0;j<4;j++)add(g,new T.SphereGeometry(.06,10,8),mat(leaf[j]),x-q*.02*j,y+.05+j*.09,zz-.04)}
  else add(g,new T.SphereGeometry(.12,14,10,0,6.3,0,1.57),mat('#ffffff'),x,y-.01,zz,k=>{k.scale.y=.7})}
 if(s.cloud)for(let i=0;i<7;i++){const a=Math.PI+i/6*Math.PI;const k=new T.Mesh(puffG,cloudM);k.position.set(Math.cos(a)*w*.56,.04,-.15+Math.sin(a)*w*.36);k.scale.set(.3,.17,.24);g.add(k)}}
function lampAt(g,x,y,z,s=.5){const l=lamp(s);l.position.set(x,y,z);g.add(l)}
function cottage(s){const g=new T.Group(),y=0,z=-.1;body(g,s,1.15,.7,.85,0,y,z);roof(g,s,1.5,.78,1.12,0,y+.68,z,false);chimney(g,s,.36,y+1.05,z-.12,.5);door(g,s,0,z+.43,.26,.36,y);win(g,s,-.38,y+.36,z+.43,.17,.2);win(g,s,.38,y+.36,z+.43,.17,.2);round(g,s,0,y+.93,z+.53,.1);
 win(g,s,-.59,y+.36,z,.2,.2,-Math.PI/2);bits(g,s,1.5,.36,y,2);g.scale.setScalar(1.08);return g}
function longhouse(s){const g=new T.Group(),y=0,z=-.2;body(g,s,2.05,.62,.8,0,y,z);roof(g,s,2.35,.66,1.12,0,y+.6,z,true);for(const x of[-.72,.72])chimney(g,s,x,y+.98,z-.1,.45);
 for(const x of[-.5,.5]){door(g,s,x,z+.4,.22,.32,y);}for(const x of[-.86,0,.86])win(g,s,x,y+.34,z+.4,.16,.19);
 body(g,s,.5,.3,.3,0,y+.66,z+.28);roof(g,s,.72,.34,.5,0,y+.94,z+.26,false);round(g,s,0,y+.84,z+.44,.09);bits(g,s,2.3,.36,y,4);lampAt(g,-1.12,y,.4,.42);g.scale.setScalar(1.02);return g}
function manor(s){const g=new T.Group(),y=0,z=-.35;body(g,s,1.35,1.25,.95,.1,y,z);roof(g,s,1.65,.75,1.2,.1,y+1.22,z,true);body(g,s,.72,1.1,.4,.35,y,z+.55);roof(g,s,.95,.58,.62,.35,y+1.08,z+.52,false);
 turret(g,s,.3,1.45,-.72,z+.28,y,.72);chimney(g,s,.62,y+1.6,z-.15,.45);door(g,s,.35,z+.76,.26,.38,y);win(g,s,.35,y+.82,z+.76,.2,.2);round(g,s,.35,y+1.25,z+.83,.09);win(g,s,-.22,y+.38,z+.48,.16,.22);win(g,s,-.22,y+.86,z+.48,.16,.22);win(g,s,-.72,y+.5,z+.6,.12,.2);
 bits(g,s,2.15,.36,y,4);lampAt(g,.92,y,.4,.42);g.scale.setScalar(.98);return g}
function hall(s){const g=new T.Group(),y=0,z=-.35;body(g,s,2.1,.85,1.0,0,y,z);roof(g,s,2.4,.95,1.4,0,y+.82,z,true);body(g,s,.95,1.15,.4,0,y,z+.52);roof(g,s,1.25,.72,.66,0,y+1.12,z+.5,false);
 door(g,s,0,z+.73,.38,.46,y);round(g,s,0,y+1.1,z+.8,.17);for(const x of[-.83,.83])win(g,s,x,y+.46,z+.5,.2,.34);for(const x of[-1.02,-.6,.6,1.02])add(g,rbox(.1,.75,.16,.03),mat(s.trim),x,y,z+.52);
 add(g,rbox(.3,.22,.3,.03),mat(s.wall),0,y+1.72,z);for(const[x,q]of[[-.13,-.13],[.13,-.13],[-.13,.13],[.13,.13]])add(g,box(.04,.2,.04),mat(s.trim),x,y+2.02,z+q);add(g,new T.SphereGeometry(.09,16,12),mat('#fff3b0',{emissive:'#ffbf2e',emissiveIntensity:1.4}),0,y+2.02,z);cone(g,s,.26,.26,0,y+2.12,z);
 for(const x of[-.72,.72])chimney(g,s,x,y+1.35,z-.15,.4);bits(g,s,2.5,.36,y,4);lampAt(g,-.45,y,.4,.45);lampAt(g,.45,y,.4,.45);g.scale.setScalar(.92);return g}
function palace(s){const g=new T.Group(),y=0,z=-.6;body(g,s,2.0,.85,1.0,0,y,z);roof(g,s,2.2,.5,1.2,0,y+.83,z,true);for(const x of[-1.02,1.02])turret(g,s,.27,1.25,x,z+.4,y,.62);for(const x of[-.62,.62])turret(g,s,.2,1.7,x,z-.2,y,.55);
 body(g,s,.9,1.55,.7,0,y,z+.3);add(g,rbox(1.02,.1,.82,.03),mat(s.trim),0,y+1.52,z+.3);for(let i=0;i<5;i++)add(g,rbox(.12,.12,.1,.02),mat(s.wall2),-.42+i*.21,y+1.6,z+.66);
 // A small sister of the Great Lantern on the roof.
 add(g,new T.CylinderGeometry(.2,.26,.3,20),mat(s.wall),0,y+1.75,z+.25);add(g,new T.SphereGeometry(.17,22,16),mat('#fff3b0',{emissive:'#ffbf2e',emissiveIntensity:1.5}),0,y+2.0,z+.25);cone(g,s,.28,.34,0,y+2.1,z+.25);
 for(let i=0;i<3;i++)add(g,rbox(.72-.1*i,.06,.36-.1*i,.02),mat(s.chim),0,y+.05*i,z+.82-.04*i);door(g,s,0,z+.66,.36,.48,y+.12);round(g,s,0,y+1.18,z+.68,.15);for(const x of[-.34,.34])win(g,s,x,y+.95,z+.66,.11,.2);for(const x of[-.68,.68])win(g,s,x,y+.45,z+.51,.16,.28);
 for(const x of[-1.02,1.02]){const f=flag('#f6c443',.34);f.position.set(x,y+1.95,z+.4);g.add(f)}bits(g,s,2.5,.36,y,4);lampAt(g,-.5,y,.4,.45);lampAt(g,.5,y,.4,.45);g.scale.setScalar(.9);return g}
try{
R.autoClear=false;R.clear();S.background=null;
const el=33*D,oc=new T.OrthographicCamera(-1.7,1.7,2.788,-.612,.1,60);oc.position.set(0,Math.sin(el)*20,Math.cos(el)*20);oc.lookAt(0,0,0);
sun.position.set(-3.2,13,7);Object.assign(sun.shadow.camera,{left:-4,right:4,top:4,bottom:-4,near:1,far:40});sun.shadow.camera.updateProjectionMatrix();sun.shadow.mapSize.set(2048,2048);rim.position.set(6,3,-4);
const gp=new T.Mesh(new T.PlaneGeometry(20,20),new T.ShadowMaterial({opacity:.28,color:'#1c3a2a'}));gp.rotation.x=-Math.PI/2;gp.receiveShadow=true;S.add(gp);
R.setScissorTest(true);
[cottage,longhouse,manor,hall,palace].forEach((f,r)=>ST.forEach((s,c)=>{const h=f(s);h.position.z=-.45*h.scale.x;const o=new T.Group();o.add(h);o.rotation.y=-.16;S.add(o);gp.visible=!s.cloud;
 const x=c*384,y=H-384-r*384;R.setViewport(x,y,384,384);R.setScissor(x,y,384,384);R.clearDepth();R.render(S,oc);S.remove(o)}));
console.log('RENDERED HOMES')}catch(e){console.log('ERR '+e.stack)}
</script></body></html>
