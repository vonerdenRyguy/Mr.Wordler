// The four shrines: old round steps, two standing stones with runes that glow
// in the shrine's own colour, and a thing in the middle that floats (its own
// picture, so the game can bob or turn it). Nothing else in the town is round
// stone with light in it. make_town_life.py puts this after
// town_buildings_part.js; `--shrines` renders only these.
const glowM=(c,k=.75)=>mat(c,{emissive:c,emissiveIntensity:k,roughness:.45});
function shrineBase(glow){const g=new T.Group(),z=-.62;
 for(const[r,y,h,c]of[[1.22,0,.13,'#a9a9b8'],[1.0,.13,.13,'#bcbccb'],[.78,.26,.12,'#cfcfdc']]){const n=Math.round(r*15);add(g,cyl(r-.05,r-.03,h,36),mat(sh(c,-.22)),0,y+h/2,z);
  for(let i=0;i<n;i++){const a=(i+.5)/n*TAU;add(g,rbox(r*TAU/n-.025,h-.012,.2,.03),mat(sh(c,(hsh(i,r*9,2)-.5)*.2)),Math.sin(a)*(r-.09),y+.005,z+Math.cos(a)*(r-.09),m=>{m.rotation.y=a})}}
 add(g,cyl(.64,.64,.02,36),mat('#dcdce8'),0,.385,z);add(g,new T.TorusGeometry(.5,.028,8,40),glowM(glow),0,.4,z,m=>{m.rotation.x=Math.PI/2});
 for(const s of[-1,1]){const k=new T.Group();add(k,rbox(.32,1.18,.26,.07),mat(s>0?'#a4a4b6':'#b0b0c1'));add(k,rbox(.38,.12,.32,.04),mat('#c6c6d5'),0,1.14,0);
  add(k,new T.OctahedronGeometry(.055),glowM(glow),0,.88,.14,m=>{m.scale.set(1,1.5,.5)});add(k,box(.035,.2,.02),glowM(glow),0,.6,.135);add(k,box(.13,.035,.02),glowM(glow),0,.6,.135);add(k,new T.TorusGeometry(.05,.017,8,18),glowM(glow),0,.34,.135);
  k.position.set(s*.86,.13,z-.32);k.rotation.z=-s*.05;k.rotation.y=-s*.3;g.add(k);add(g,ball(.1),mat('#6fae55'),s*1.0,.2,z+.02,m=>{m.scale.y=.55});tuft(g,s*1.12,-.12,.8)}
 for(const[x,q,c]of[[-.98,.2,'#ffffff'],[-.82,.34,glow],[.95,.24,glow],[.78,.36,'#ffffff']]){const f=flower(c,.17,1);f.position.set(x,0,q-.1);g.add(f)}return g}
const SHRINE={
 // A moon gate; a crystal ball floats inside it.
 sight(){const g=shrineBase('#5cc8ff'),n=17;for(let i=0;i<n;i++){const a=-.62+i/(n-1)*(Math.PI+1.24);add(g,rbox(.24,.24,.26,.04),mat(sh('#cfcfdc',(i%3-1)*.07)),Math.cos(a)*.66,1.02+Math.sin(a)*.66-.12,-.66,m=>{m.rotation.z=a-Math.PI/2})}return g},
 // A tall post for the pinwheel, with ribbons.
 wind(){const g=shrineBase('#4fe0b8'),z=-.66;add(g,cyl(.1,.15,1.5,14),mat('#e8e8f2'),0,1.1,z);for(const y of[.62,1.0,1.38])add(g,new T.TorusGeometry(.13,.03,8,20),mat('#f0c24a'),0,y,z,m=>{m.rotation.x=Math.PI/2});add(g,ball(.15),mat('#f0c24a'),0,1.88,z);return g},
 // A carved stand for the lyre.
 songs(){const g=shrineBase('#ff8fc4'),z=-.62;add(g,cyl(.24,.34,.26,24),mat('#e3e0ee'),0,.52,z);add(g,cyl(.33,.26,.1,24),mat('#f3f0fa'),0,.69,z);for(let i=0;i<8;i++){const a=i/8*TAU;add(g,ball(.035),mat('#f0c24a'),Math.sin(a)*.31,.7,z+Math.cos(a)*.31)}return g},
 // A stone bowl heaped with letters.
 plenty(){const g=shrineBase('#ffc93c'),z=-.62;add(g,cyl(.18,.3,.2,24),mat('#cfcfdc'),0,.49,z);add(g,cyl(.6,.26,.32,30),mat('#e3e0ee'),0,.73,z);add(g,new T.TorusGeometry(.59,.05,10,36),mat('#f0c24a'),0,.89,z,m=>{m.rotation.x=Math.PI/2});
  for(const[ch,c,x,y,q,ry,rz]of[['O','#f7e6c4',-.3,.9,.18,.3,.2],['E','#ffb3cb',.05,.92,.3,-.2,-.1],['S','#a9dcf5',.33,.9,.1,-.5,-.25],['A','#c9ecb0',-.12,.98,-.08,.4,.1],['R','#f7e6c4',.22,1.0,-.2,.1,.3]]){const t=tile(ch,c,.5);t.scale.setScalar(.3);t.position.set(x,y,z+q);t.rotation.set(.75,ry,rz);g.add(t)}return g},
};
// What floats: [model, turned flat to look at you].
const FLOAT={
 sight:[()=>{const g=new T.Group();add(g,ball(.34,4),mat('#58bdf5',{roughness:.12,emissive:'#2f9fe6',emissiveIntensity:.45}));{const s=new T.Shape();for(let i=0;i<10;i++){const a=i/10*TAU+Math.PI/2,r=i%2?.09:.2;s[i?'lineTo':'moveTo'](Math.cos(a)*r,Math.sin(a)*r)}add(g,new T.ExtrudeGeometry(s,{depth:.04,bevelEnabled:true,bevelSize:.015,bevelThickness:.015,bevelSegments:2}),glowM('#ffe28a',.8),0,-.01,.31)}add(g,ball(.05),mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.8}),-.16,.2,.26);add(g,new T.TorusGeometry(.42,.035,10,44),mat('#f0c24a'));for(let i=0;i<4;i++){const a=i/4*TAU+.78;add(g,new T.OctahedronGeometry(.07),glowM('#5cc8ff'),Math.cos(a)*.42,Math.sin(a)*.42,0)}return g},0],
 wind:[()=>{const g=new T.Group();for(let i=0;i<6;i++){const k=new T.Group(),s=new T.Shape();s.moveTo(0,0);s.quadraticCurveTo(.34,.16,.3,.66);s.quadraticCurveTo(.02,.6,0,0);const e=new T.ExtrudeGeometry(s,{depth:.03,bevelEnabled:true,bevelSize:.012,bevelThickness:.012,bevelSegments:2});add(k,e,mat(['#38c9a4','#ffffff'][i%2],{side:2}));k.rotation.z=i/6*TAU;g.add(k)}add(g,ball(.11,3),mat('#f0c24a'),0,0,.06);return g},1],
 songs:[()=>{const g=new T.Group(),m=mat('#f3bd38',{roughness:.4,emissive:'#d98a12',emissiveIntensity:.2});for(const s of[-1,1]){const c=new T.CatmullRomCurve3([[.1,-.42],[.36,-.26],[.38,.08],[.24,.32],[.34,.52]].map(([x,y])=>new T.Vector3(s*x,y,0)));add(g,new T.TubeGeometry(c,30,.05,10),m);add(g,ball(.075,3),m,s*.34,.54,0)}add(g,lying(.035,.035,.62),m,0,.34,0);add(g,ball(.15,3),m,0,-.42,0,q=>{q.scale.y=.6});for(let i=0;i<5;i++)add(g,cyl(.01,.01,.7,6),mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.6}),-.16+i*.08,-.02,0);add(g,ball(.05),glowM('#ff8fc4'),0,-.42,.13);return g},0],
 plenty:[()=>{const g=tile('?','#ffd257',.5,.35);g.scale.setScalar(.58);g.rotation.set(.95,.45,0,'XYZ');const k=new T.Group();k.add(g);for(const[x,y,s]of[[-.42,.2,.07],[.44,.05,.06],[.3,.4,.05],[-.34,-.16,.045]])add(k,new T.OctahedronGeometry(s),glowM('#ffe28a',.9),x,y,.1);return k},0],
};
async function shrineShots(){gp.visible=true;for(const[n,f]of Object.entries(SHRINE)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot('shrine_'+n,5,3.6,1.1);S.remove(o)}gp.visible=false;
 for(const[n,[f,flat]]of Object.entries(FLOAT)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot('float_'+n,1.6,1.6,.8,{},flat?0:EL*.35);S.remove(o)}}
