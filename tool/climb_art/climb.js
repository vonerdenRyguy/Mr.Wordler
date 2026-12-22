// The Climb's pictures (Family tab): the planet as a mountain, one layer per
// region, the Great Lantern on top. Run by make_climb.py, which pastes this
// after the helpers of tool/globe_art/sprites.html.
//   ?c=mountain  the mountain, and the spots where people stand (console)
//   ?c=props     a white pawn (the app tints it), a campfire, a cloud
{const CM=new URLSearchParams(location.search).get('c')||'mountain';
const TAU=Math.PI*2,FRONT=Math.PI/2;
sd=11;
// A wobbly edge so the layers don't look like a cake.
const wob=(a,s)=>1+.04*Math.sin(3*a+s)+.026*Math.sin(7*a+2.1*s)+.014*Math.sin(13*a+3.3*s);
function layer(g,r,h,y,top,side,s,taper=.93){
 const geo=new T.CylinderGeometry(r*taper,r,h,160,3);const p=geo.attributes.position;
 for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),a=Math.atan2(z,x),k=wob(a,s)*(1+(noise(x*2+s,p.getY(i)*3,z*2)-.5)*.05);p.setX(i,x*k);p.setZ(i,z*k)}
 geo.computeVertexNormals();
 const sm=new T.MeshStandardMaterial({color:side,roughness:.95}),tm=mat(top);
 const m=new T.Mesh(geo,[sm,tm,sm]);m.position.y=y+h/2;m.castShadow=m.receiveShadow=true;g.add(m);
 // a grass lip that hangs a little over the side
 if(top!==side){const l=new T.CylinderGeometry(r*taper*1.012,r*taper*1.03,.07,160,1),q=l.attributes.position;
  for(let i=0;i<q.count;i++){const x=q.getX(i),z=q.getZ(i),k=wob(Math.atan2(z,x),s);q.setX(i,x*k);q.setZ(i,z*k)}l.computeVertexNormals();add(g,l,mat(top),0,y+h-.035,0)}
}
const at=(a,r,y)=>[Math.cos(a)*r,y,Math.sin(a)*r];
// name, radius, height, top, side
const L=[['shore',3.12,.2,'#f3dea6','#e2c27f'],['meadow',2.88,.5,'#93d36c','#c9925c'],['woods',2.4,.56,'#5aa64a','#a7774b'],
 ['river',1.98,.09,'#62c6f0','#4aa6d6'],['hills',1.8,.58,'#c2cf72','#c9a878'],['mtn',1.34,.7,'#dfe0e8','#a49cae'],['cloud',.86,.48,'#f4f6fb','#e1e5f0'],['peak',.5,.26,'#ffffff','#e8ecf4']];
function mountain(){const g=new T.Group();
 // the sea, with shallows
 add(g,new T.CylinderGeometry(3.75,3.75,.08,128),mat('#45afe8'),0,-.04,0);
 add(g,new T.CylinderGeometry(3.32,3.32,.1,128),mat('#7cd4f4'),0,-.03,0);
 const top={};let y=0;
 L.forEach(([n,r,h,t,s],i)=>{layer(g,r,h,y,t,s,i*1.7+.4);y+=h;top[n]={y,r,s:i*1.7+.4}});
 const R=(n,a)=>top[n].r*.93*wob(a,top[n].s); // a layer's top edge at angle a
 const on=(n,a,f)=>{const lo=n==='peak'?0:R(L[L.findIndex(l=>l[0]===n)+1][0],a);return at(a,lo+(R(n,a)-lo)*f,top[n].y)};
 // stairs up the front faces, switching sides, so it reads as a climb
 [['meadow',FRONT+.28],['woods',FRONT-.32],['hills',FRONT+.3],['mtn',FRONT-.26],['cloud',FRONT+.2]].forEach(([n,a])=>{
  const i=L.findIndex(l=>l[0]===n),y0=top[L[i-1][0]].y,h=L[i][2],steps=Math.max(4,Math.round(h/.085));
  for(let k=0;k<steps;k++){const yy=y0+(k+.5)*h/steps,f=(k+.5)/steps,rr=top[n].r*(1-(1-.93)*f)*wob(a,top[n].s)+.07;
   add(g,rbox(.24,h/steps*.92,.14,.02),mat(k%2?'#e6d6b4':'#dcc9a3'),...at(a,rr,yy-h/steps*.45),m=>{m.rotation.y=-a+Math.PI/2})}});
 // the waterfall: a stream from the river over the woods and meadow to the sea
 const wa=FRONT+.78,water=mat('#8fdcf8',{emissive:'#bfeeff',emissiveIntensity:.25,roughness:.25}),foam=mat('#ffffff',{emissive:'#e8f7ff',emissiveIntensity:.3});
 for(const[n,hi]of[['woods',.82],['meadow',.72],['shore',.24]]){const i=L.findIndex(l=>l[0]===n),rIn=R(L[i+1][0],wa),rOut=top[n].r*wob(wa,top[n].s);
  if(n!=='shore')add(g,box(.2,.025,rOut-rIn+.05),water,...at(wa,(rIn+rOut)/2,top[n].y+.005),m=>{m.rotation.y=-wa+Math.PI/2});
  add(g,box(.2,hi+.02,.05),water,...at(wa,rOut+.03,top[n].y-hi/2+.01),m=>{m.rotation.y=-wa+Math.PI/2});
  for(let k=0;k<5;k++)add(g,new T.SphereGeometry(.05+rnd()*.03,10,8),foam,...at(wa+(rnd()-.5)*.09,rOut+.09+rnd()*.06,top[n].y-hi+.02))}
 // shore: a pier and boats
 const pa=FRONT-.95,pp=pier(1.2,.32);pp.position.set(...at(pa,3.12,top.shore.y-.05));pp.rotation.y=-pa-Math.PI/2;g.add(pp);
 
 // meadow: little houses (the villages), round trees, flowers, a field
 for(const[a,f,w,rf]of[[FRONT+.62,.22,'#fff3df','#e2573f'],[FRONT-.6,.2,'#fff3df','#4db6ec'],[FRONT+1.15,.45,'#fff3df','#f6c443'],[FRONT-1.2,.45,'#fff3df','#b57be0'],[FRONT+1.75,.5,'#fff3df','#7cc25a'],[FRONT-1.8,.5,'#fff3df','#e2573f'],[FRONT+2.5,.5,'#fff3df','#f6c443'],[FRONT-2.5,.5,'#fff3df','#4db6ec'],[FRONT+3.3,.5,'#fff3df','#e2573f']]){const hh=house(w,rf,.34);hh.position.set(...on('meadow',a,f));hh.rotation.y=-a+Math.PI/2;g.add(hh)}
 for(let i=0;i<34;i++){const a=rnd()*TAU,fr=Math.abs(((a-FRONT+Math.PI)%TAU+TAU)%TAU-Math.PI)<1;const t=tree(.3+rnd()*.12,0);t.position.set(...on('meadow',a,fr?.08+rnd()*.2:.15+rnd()*.7));g.add(t)}
 for(const a of[FRONT-1.05,FRONT+1.1]){const t=tree(.3,0);t.position.set(...on('meadow',a,.75));g.add(t)}
 for(let i=0;i<70;i++){const a=rnd()*TAU;add(g,new T.SphereGeometry(.03,8,6),mat(['#f58fb0','#fff6e6','#f6c443','#c9a2ff'][i%4]),...on('meadow',a,.1+rnd()*.85))}
 // woods: pines all round, thinner at the front where people stand
 for(let i=0;i<120;i++){const a=rnd()*TAU,front=Math.abs(((a-FRONT+Math.PI)%TAU+TAU)%TAU-Math.PI)<1.05;
  const t=tree(.3+rnd()*.18,1);t.position.set(...on('woods',a,front?.04+rnd()*.26:.05+rnd()*.9));g.add(t)}
 // hills: ruins and boulders
 for(const[a,f]of[[FRONT+.75,.2],[FRONT-.8,.22],[FRONT+1.5,.4],[FRONT-1.6,.45],[FRONT+2.6,.5],[FRONT-2.5,.5],[FRONT+3.6,.5]]){const u=ruin();u.scale.setScalar(.22);u.position.set(...on('hills',a,f));u.rotation.y=rnd()*TAU;g.add(u)}
 for(let i=0;i<10;i++){const a=FRONT+1+rnd()*(TAU-2),b=boulder();b.scale.setScalar(.25+rnd()*.15);b.position.set(...on('hills',a,.2+rnd()*.6));g.add(b)}
 for(let i=0;i<26;i++){const a=rnd()*TAU;add(g,new T.SphereGeometry(.14+rnd()*.1,14,10),mat(i%2?'#b3c062':'#a6b357'),...on('hills',a,rnd()),m=>m.scale.y=.45)}
 // echo mountains: snowy peaks round the back and sides
 for(let i=0;i<22;i++){const a=i/22*TAU+(rnd()-.5)*.15,fr=Math.abs(((a-FRONT+Math.PI)%TAU+TAU)%TAU-Math.PI)<.95,k=peak(fr?.24+rnd()*.08:.32+rnd()*.14,.62,i*3.1);k.position.set(...on('mtn',a,fr?.3+rnd()*.12:.35+rnd()*.45));k.rotation.y=rnd()*TAU;g.add(k)}
 // cloud cap: a soft ring of cloud
 for(let i=0;i<16;i++){const a=i/16*TAU+rnd()*.2,c=single(.9);c.scale.setScalar(.28+rnd()*.08);c.position.set(...at(a,.7+rnd()*.1,top.cloud.y-.3+rnd()*.1));g.add(c)}
 // the Great Lantern on the North Peak
 const ln=lantern();ln.scale.setScalar(.36);ln.position.y=top.peak.y;g.add(ln);
 return {g,top,on};
}
function pawn(){const g=new T.Group(),w=mat('#ffffff',{roughness:.5});
 add(g,new T.CylinderGeometry(.36,.4,.12,40),w,0,.06,0);add(g,new T.TorusGeometry(.33,.05,12,40),w,0,.13,0,m=>m.rotation.x=Math.PI/2);
 add(g,new T.CylinderGeometry(.13,.27,.55,40),w,0,.44,0);add(g,new T.CylinderGeometry(.24,.24,.07,40),w,0,.74,0);
 add(g,new T.SphereGeometry(.25,36,28),w,0,.98,0);
 const eye=mat('#2a1c12',{roughness:.3}),shine=mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.6});
 for(const x of[-.085,.085]){add(g,new T.SphereGeometry(.042,16,12),eye,x,1.0,.225);add(g,new T.SphereGeometry(.014,8,6),shine,x+.012,1.018,.262)}
 return g}
function campfire(){const g=new T.Group();for(let i=0;i<8;i++){const a=i/8*TAU;add(g,new T.SphereGeometry(.13,10,8),mat('#9a948c'),Math.cos(a)*.5,.08,Math.sin(a)*.5,m=>m.scale.y=.7)}
 for(let i=0;i<3;i++){const a=i/3*Math.PI;add(g,new T.CylinderGeometry(.07,.07,.8,12),mat('#7a4a2a'),0,.12+.05*i,0,m=>{m.rotation.z=Math.PI/2;m.rotation.y=a})}
 for(const[r,h,c,dx,dz,e]of[[.24,.75,'#e8542a',0,0,.5],[.15,.5,'#ff8a2a',-.15,.04,.6],[.15,.55,'#ff8a2a',.16,-.02,.6],[.13,.48,'#ffc23a',.02,.1,.8],[.07,.28,'#fff07a',0,.14,1]])add(g,new T.ConeGeometry(r,h,20),mat(c,{emissive:c,emissiveIntensity:e,roughness:.6}),dx,.2+h/2,dz);
 return g}
function shoot(g,w,cx,cy,size,elev,look){const c=new T.OrthographicCamera(-w/2,w/2,w/2,-w/2,.1,80);c.position.set(0,look+Math.sin(elev)*20,Math.cos(elev)*20);c.lookAt(0,look,0);c.updateMatrixWorld();c.updateProjectionMatrix();
 S.add(g);sun.position.set(5,9,7);sun.target.position.set(0,1,0);const sc=sun.shadow.camera;sc.left=sc.bottom=-7;sc.right=sc.top=7;sc.far=40;sc.updateProjectionMatrix();
 R.setViewport(cx,H-cy-size,size,size);R.setScissor(cx,H-cy-size,size,size);R.render(S,c);S.remove(g);return c}
R.autoClear=false;R.setClearColor(0,0);R.clear();R.setScissorTest(true);
if(CM==='mountain'){const m=mountain();const VIEW=7.9,LOOK=1.55;const c=shoot(m.g,VIEW,0,0,W,.6,LOOK);
 // where people stand: front spots on each layer's top, left to right
 const spots={};const v=new T.Vector3();
 for(const n of['shore','meadow','woods','river','hills','mtn','cloud','peak']){spots[n]=[];
  const k=n==='peak'?3:7,span=n==='peak'?.75:n==='cloud'?.7:n==='mtn'?.85:1.0;
  for(let i=0;i<k;i++){const a=FRONT+(k===1?0:(i/(k-1)-.5)*2*span);
   const f=n==='river'?.5:n==='shore'?.55:n==='peak'?.95:n==='mtn'?.78:.55;v.set(...m.on(n,a,f));v.project(c);spots[n].push([+((v.x+1)/2).toFixed(4),+((1-v.y)/2).toFixed(4)])}}
 spots.sea=[];for(let i=0;i<4;i++){v.set(...at(i*Math.PI/2,3.75,0));v.project(c);spots.sea.push([+((v.x+1)/2).toFixed(4),+((1-v.y)/2).toFixed(4)])}
 spots.lantern=[];v.set(0,m.top.peak.y+.62,0);v.project(c);spots.lantern.push([+((v.x+1)/2).toFixed(4),+((1-v.y)/2).toFixed(4)]);
 const txt=JSON.stringify(spots),cv=document.createElement('canvas');cv.width=W;cv.height=4;cv.style.cssText=`position:fixed;left:0;top:${H}px;width:${W}px;height:4px`;
 const x2=cv.getContext('2d');for(let i=0;i<txt.length;i++){x2.fillStyle=`rgb(${txt.charCodeAt(i)},7,201)`;x2.fillRect(i,0,1,4)}document.body.append(cv);
}else{const cell=W/4;
 shoot(pawn(),1.5,0,0,cell,.32,.55);shoot(campfire(),1.6,cell,0,cell,.5,.4);
 const p=single(1);shoot(p,2.6,cell*2,0,cell,.2,.6);{const bt=boat(1,'#f6c443');bt.rotation.y=-.75;shoot(bt,1.5,cell*3,0,cell,.3,.45)}
}
}
