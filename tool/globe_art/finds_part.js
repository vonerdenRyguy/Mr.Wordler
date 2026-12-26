// What waits to be found out on the planet (Ryan, 2026-12-26: no more gold
// circles): each shrine as a ruin, a villager stuck somewhere (their own
// picture goes between a back and a front), and the chests, stones and old
// places. make_town_life.py puts this after shrines_part.js; `--finds` renders
// only these.
const has=(g,m,f)=>{m.castShadow=m.receiveShadow=true;f(m);g.add(m);return m};
const OLD=['#9a978f','#aaa69c','#b7b3a8'],moss='#7d9a4c';
function mossy(g,list,s=1){for(const[x,y,z,r]of list)has(g,rockE(r*s,x*7+z*3,moss),m=>{m.position.set(x,y,z);m.scale.y=.38})}
function creeper(g,n,f,c='#6f9d45',s=.09){add(g,leafGeo(n,()=>{const[x,y,z]=f(rnd());return[V3(x+(rnd()-.5)*.12,y+(rnd()-.5)*.08,z+rnd()*.06),V3(rnd()-.5,.6,1),.65+.55*rnd()]},s,8),leafMat(c))}
function fallen(g,x,z,w,h,d,ry,rz,c=OLD[1]){add(g,rbox(w,h,d,.05),mat(c),x,Math.max(h,.1)*.42,z,m=>{m.rotation.set(.06,ry,rz)})}
// The shrine's own steps, blocks gone and sunk, one stone leaning and one broken.
function ruinBase(seed){const g=new T.Group(),z=-.62;sd=seed;
 for(const[r,y,h,c]of[[1.22,0,.13,OLD[0]],[1.0,.12,.12,OLD[1]],[.78,.23,.1,OLD[2]]]){const n=Math.round(r*15);add(g,cyl(r-.2,r-.1,h*.8,30),mat('#7b7565'),0,y+h*.4,z);
  for(let i=0;i<n;i++){const a=(i+.5)/n*TAU,k=hsh(i,r*9,seed);if(k>.74)continue;const off=k>.5?1:0;add(g,rbox(r*TAU/n-.03,h-.012,.22,.035),mat(sh(c,(hsh(i,r*9,2)-.5)*.3)),Math.sin(a)*(r-.09+off*.07),y+.005-off*.03,z+Math.cos(a)*(r-.09+off*.07),m=>{m.rotation.set(off*(k-.6)*1.2,a+off*.25,off*(.62-k)*1.4)})}}
 add(g,cyl(.56,.6,.02,30),mat('#8f8a7c'),0,.32,z);
 const L=new T.Group();add(L,rbox(.32,1.1,.26,.07),mat('#8f8d92'),0,0,0);add(L,rbox(.38,.12,.32,.04),mat('#a3a09c'),0,1.06,0);add(L,box(.04,.2,.02),mat('#5b5a60'),0,.6,.135);add(L,box(.13,.04,.02),mat('#5b5a60'),0,.6,.135);L.position.set(-.9,.08,z-.3);L.rotation.set(.05,.3,.3);g.add(L);
 add(g,rbox(.32,.42,.26,.07),mat('#9a98a0'),.88,.12,z-.3,m=>{m.rotation.z=-.08});add(g,rbox(.12,.16,.2,.05),mat('#86848c'),.82,.5,z-.3,m=>{m.rotation.z=.5});
 const P=new T.Group();add(P,rbox(.32,.6,.26,.07),mat('#8f8d92'),0,0,0);add(P,rbox(.38,.12,.32,.04),mat('#a3a09c'),0,.6,0);P.position.set(1.28,.14,z+.62);P.rotation.set(-1.5,0,-.7);g.add(P);
 for(const[x,q,r]of[[-1.2,.55,.12],[.35,.72,.09],[-.45,.7,.07],[1.45,-.2,.1],[-1.45,-.1,.08]])has(g,rockE(r,x*9,OLD[1]),m=>{m.position.set(x,r*.4,z+q+.35)});
 mossy(g,[[-.55,.26,z+.78,.2],[.75,.14,z+.86,.17],[-1.0,.13,z+.4,.18],[.2,.36,z+.3,.16],[.9,.52,z-.25,.12],[-1.1,1.02,z-.3,.13]]);
 creeper(g,220,u=>[-.92-u*.3,.1+u*.95,z-.14]);creeper(g,160,u=>[-.2+u*.95,.26-u*.14,z+.86],'#86ad4d',.08);
 g.add(tuftOf(130,1.5,.09,.26));return g}
const RUIN={
 // Most of the moon gate has come down.
 sight(){const g=ruinBase(3),z=-.66,n=17;for(let i=0;i<n;i++){const a=-.62+i/(n-1)*(Math.PI+1.24);if(i>4&&i<13)continue;add(g,rbox(.24,.24,.26,.04),mat(sh(OLD[2],(i%3-1)*.1)),Math.cos(a)*.66,.96+Math.sin(a)*.66-.12,z,m=>{m.rotation.z=a-Math.PI/2+(i%2)*.09})}
  for(const[x,q,r]of[[-.25,.5,.4],[.12,.3,1.1],[.42,.62,-.5],[-.5,.95,.9]])add(g,rbox(.24,.24,.26,.04),mat(OLD[2]),x,.42-(q>.8?.3:0),-.62+q*.9,m=>{m.rotation.set(r*.4,r,r*.5)});add(g,ball(.2,3),mat('#7f9aa8',{roughness:.35}),.05,.46,-.62,m=>{m.scale.y=.96});return g},
 // The post has snapped and the pinwheel lies on the steps.
 wind(){const g=ruinBase(8),z=-.66;add(g,cyl(.1,.15,.62,14),mat('#bdbab0'),0,.62,z,m=>{m.rotation.z=.12});add(g,lying(.1,.12,.95),mat('#b2afa5'),.42,.42,z+.62,m=>{m.rotation.y=.5});add(g,new T.TorusGeometry(.13,.03,8,20),mat('#a8894a'),-.02,.7,z,m=>{m.rotation.x=Math.PI/2});
  const w=new T.Group();for(let i=0;i<6;i++){if(i==1||i==4)continue;const k=new T.Group(),s=new T.Shape();s.moveTo(0,0);s.quadraticCurveTo(.34,.16,.3,.66);s.quadraticCurveTo(.02,.6,0,0);add(k,new T.ExtrudeGeometry(s,{depth:.03,bevelEnabled:false}),mat(['#6fa393','#d5d3c8'][i%2],{side:2}));k.rotation.z=i/6*TAU;w.add(k)}add(w,ball(.11,3),mat('#a8894a'),0,0,.04);w.position.set(-.42,.42,z+.72);w.rotation.set(-1.0,.1,.4);g.add(w);return g},
 // The stand has tipped over and the lyre has lost its strings.
 songs(){const g=ruinBase(14),z=-.62;add(g,cyl(.24,.34,.26,24),mat('#b5b1a8'),-.08,.44,z,m=>{m.rotation.z=.1});add(g,cyl(.33,.26,.1,24),mat('#c3bfb5'),.4,.42,z+.3,m=>{m.rotation.set(.3,0,-.9)});
  const l=new T.Group(),m=mat('#a98a45');for(const s of[-1,1]){const c=new T.CatmullRomCurve3((s<0?[[.1,-.42],[.36,-.26],[.38,.08],[.3,.2]]:[[.1,-.42],[.36,-.26],[.38,.08],[.24,.32],[.34,.52]]).map(([x,y])=>new T.Vector3(s*x,y,0)));add(l,new T.TubeGeometry(c,30,.055,10),m)}add(l,ball(.15,3),m,0,-.42,0,q=>{q.scale.y=.6});add(l,cyl(.01,.01,.5,6),mat('#d8d4c6'),.05,-.15,0,q=>{q.rotation.z=.4});l.position.set(-.12,.72,z+.32);l.rotation.set(-.75,.15,.5);g.add(l);return g},
 // The bowl is cracked and its letters have spilled out.
 plenty(){const g=ruinBase(21),z=-.62;add(g,cyl(.18,.3,.2,24),mat(OLD[1]),0,.42,z);const b=new T.Group();add(b,new T.CylinderGeometry(.6,.26,.32,30,1,true,0,TAU*.8),mat('#c0bcb1',{side:2}));add(b,cyl(.3,.26,.06,24),mat('#a19d92'),0,-.13,0);b.position.set(.02,.66,z+.04);b.rotation.set(.38,.9,.1);g.add(b);
  for(const[ch,x,y,q,ry,rz]of[['O',-.35,.36,.62,.5,.2],['E',.2,.38,.72,-.3,-.2],['S',.62,.12,1.12,-.7,.3],['A',-.72,.06,1.2,.6,-.1]]){const t=tile(ch,'#d9cdb0',.5);t.scale.setScalar(.3);t.position.set(x,y,z+q);t.rotation.set(-.35,ry,rz);g.add(t)}return g},
};
const FIND={
 // A chest half sunk in the ground, a strap of roots over it.
 chest(){const g=new T.Group(),k=new T.Group(),w=mat('#8a5a34'),b=mat('#c79a3c');add(k,rbox(1.0,.46,.62,.05),w,0,0,0);add(k,new T.CylinderGeometry(.31,.31,.98,24,1,false,0,Math.PI),mat('#7a4e2c'),0,.46,0,m=>{m.rotation.set(0,0,Math.PI/2)});for(const x of[-.36,.36]){add(k,rbox(.1,.48,.66,.02),b,x,0,0);add(k,new T.CylinderGeometry(.33,.33,.1,24,1,false,0,Math.PI),b,x,.46,0,m=>{m.rotation.z=Math.PI/2})}add(k,rbox(.2,.22,.08,.03),mat('#e8bd4c'),0,.34,.32);add(k,ball(.035),mat('#4a3420'),0,.45,.37);k.rotation.set(-.1,.25,.17);k.position.y=-.06;g.add(k);
  for(let i=0;i<15;i++){const a=i/15*TAU;has(g,rockE(.13+.05*hsh(i,2,3),i*3,'#8a6a45'),m=>{m.position.set(Math.cos(a)*.68,.0,Math.sin(a)*.5+.02);m.scale.y=.6})}creeper(g,130,u=>[-.45+u*.35,.72-u*.5,.2+u*.14]);g.add(tuftOf(70,.95,.09,.22));return g},
 // One golden tile, half in the grass and shining.
 gold(){const g=new T.Group(),t=tile('★','#ffd257',.5,.25);t.scale.setScalar(.62);t.rotation.set(.62,.35,.2);t.position.set(0,.3,0);g.add(t);for(const[x,y,z,s]of[[-.5,.62,.1,.07],[.48,.75,0,.06],[.36,.2,.45,.05],[-.3,.95,-.1,.045]])add(g,new T.OctahedronGeometry(s),glowM('#ffe28a',.9),x,y,z);for(let i=0;i<9;i++){const a=i/9*TAU;has(g,rockE(.1,i*5,'#a58a5a'),m=>{m.position.set(Math.cos(a)*.46,-.01,Math.sin(a)*.36);m.scale.y=.6})}g.add(tuftOf(60,.7,.08,.22));return g},
 boulder(){const g=new T.Group();has(g,rockE(.72,4,'#a5a6a6'),m=>{m.position.y=.38});has(g,rockE(.24,9,'#97989b'),m=>{m.position.set(.72,.1,.25)});has(g,rockE(.16,17,'#aeaeab'),m=>{m.position.set(-.68,.06,.34)});mossy(g,[[-.18,.92,.1,.3],[.3,.78,.22,.2]]);g.add(tuftOf(70,1.0,.09,.22));return g},
 // A riddle stone: a slab with a question cut in it.
 lore(){const g=new T.Group();add(g,rbox(.86,1.25,.26,.1),mat('#7f9a98'),0,-.08,0,m=>{m.rotation.set(-.06,.12,.09)});const m=mat('#d8f3ec',{emissive:'#7fe0cf',emissiveIntensity:.55}),q=new T.CatmullRomCurve3([[-.17,.86],[-.1,1.0],[.08,1.02],[.17,.88],[.08,.74],[0,.66],[0,.54]].map(([x,y])=>new T.Vector3(x-.05,y,.145)));const h=new T.Group();add(h,new T.TubeGeometry(q,36,.04,10),m);add(h,ball(.05),m,-.05,.4,.145);h.rotation.set(-.06,.12,.09);g.add(h);for(const[x,z,r]of[[-.52,.25,.15],[.55,.2,.18],[.2,.42,.1]])has(g,rockE(r,x*8,'#8d9a98'),k=>{k.position.set(x,r*.4,z)});creeper(g,130,u=>[-.42+u*.2,.1+u*.95,.13]);mossy(g,[[.2,1.12,0,.16]]);g.add(tuftOf(80,.9,.09,.24));return g},
 // An old place: broken columns and an arch gone to seed.
 landmark(){const g=new T.Group();for(const[x,z,h,r]of[[-.95,-.5,1.5,.04],[-.1,-.72,.95,-.05],[.95,-.45,.5,.07]]){add(g,rbox(.5,.16,.5,.04),mat(OLD[1]),x,.0,z);add(g,cyl(.17,.2,h,16),mat('#c9c1ab'),x,.16+h/2,z,m=>{m.rotation.z=r})}add(g,rbox(.52,.16,.52,.04),mat(OLD[2]),-.98,1.66,-.5,m=>{m.rotation.z=.12});add(g,lying(.17,.19,1.0),mat('#c1b9a3'),.35,.17,.25,m=>{m.rotation.y=.35});fallen(g,-.55,.35,.5,.18,.5,.5,.12,OLD[2]);for(const[x,z,r]of[[1.15,.25,.14],[-1.2,.15,.12],[-.1,.6,.1]])has(g,rockE(r,x*9,OLD[1]),m=>{m.position.set(x,r*.4,z)});creeper(g,240,u=>[-.95+(u-.5)*.1,.2+u*1.35,-.3]);creeper(g,120,u=>[-.1+u*.9,.36,.3]);mossy(g,[[-.95,1.86,-.5,.2],[.95,.68,-.45,.15],[-.5,.22,.4,.16]]);g.add(tuftOf(130,1.5,.09,.26));return g},
};
// Where a villager is stuck: [what is behind them, what is in front]. In their
// own size (feet at the middle), not three quarters like the rest.
const rim=(g,c,front,r0,r,n)=>{for(let i=0;i<n;i++){const a=(i+.5)/n*TAU,s=Math.sin(a);if(front?s<-.12:s>=-.12)continue;const k=r*(.8+.4*hsh(i,3,7));has(g,rockE(k,i*3+1,c),m=>{m.position.set(Math.cos(a)*r0,k*.25,s*r0*.9)})}};
const STUCK={
 hole:[()=>{const g=new T.Group();add(g,cyl(.4,.4,.012,30),mat('#3d2a1c'),0,.01,0);rim(g,'#9a7248',0,.45,.15,16);return g},()=>{const g=new T.Group();rim(g,'#a87e52',1,.45,.17,16);rim(g,'#b98f60',1,.6,.1,18);return g}],
 snow:[()=>{const g=new T.Group();add(g,cyl(.4,.4,.012,30),mat('#a9c0e6'),0,.01,0);rim(g,'#eef4ff',0,.44,.18,14);return g},()=>{const g=new T.Group();rim(g,'#ffffff',1,.45,.2,14);rim(g,'#f1f6ff',1,.62,.13,16);return g}],
 log:[()=>{const g=new T.Group();has(g,rockE(.13,5,'#a5a6a6'),m=>{m.position.set(.55,.05,-.2)});return g},()=>{const g=new T.Group();add(g,lying(.16,.19,1.35),mat('#80542f'),0,.18,.24,m=>{m.rotation.y=.14});for(const s of[-1,1])add(g,lying(.13,.13,.012),mat('#e0b57e'),s*.68,.18,.24-s*.095,m=>{m.rotation.y=.14});add(g,cyl(.045,.06,.26,10),mat('#80542f'),.3,.38,.2,m=>{m.rotation.z=-.5});mossy(g,[[-.3,.34,.27,.13],[.1,.35,.24,.1]]);creeper(g,60,u=>[.3+u*.14,.48+u*.06,.22],'#7fb04a',.08);const t=tuftOf(26,.6,.08,.18);t.position.z=.3;g.add(t);return g}],
 bramble:[()=>{const g=new T.Group();thorns(g,0);return g},()=>{const g=new T.Group();thorns(g,1);return g}],
};
function thorns(g,front){sd=front?31:17;const z0=front?.22:-.2,H=front?.26:.62;
 for(let i=0;i<15;i++){const x=(rnd()-.5)*1.1,q=rnd()<.5?-1:1,h=H*(.6+.6*rnd())*(1-x*x*.7),w=.25+rnd()*.3,z=z0+(rnd()-.5)*.2,c=new T.CatmullRomCurve3([[x,0,z],[x+q*w*.15,h*.75,z+.04],[x+q*w*.5,h,z+(rnd()-.5)*.16],[x+q*w*.95,h*(.35+.4*rnd()),z+.08]].map(k=>V3(...k)));add(g,new T.TubeGeometry(c,22,.017,7),mat(i%2?'#6f4a44':'#7f5a42'));for(let k=2;k<9;k++){const e=c.getPoint(k/9);add(g,new T.ConeGeometry(.015,.07,6),mat('#e6d3b8'),e.x,e.y+.025,e.z,m=>{m.rotation.z=(rnd()-.5)*2.4})}}
 for(const[c,n]of[['#3f7a34',260],['#5f9f41',220]])creeper(g,front?n*.6:n,()=>{const a=(rnd()-.5)*1.45,t=rnd();return[a,.04+t*H*1.1*(1-a*a*.9),z0+(rnd()-.4)*.16]},c,.1);
 if(front)for(const[x,y]of[[-.42,.2],[.36,.24],[.02,.12],[-.2,.27],[.55,.1]])add(g,ball(.045),mat('#c8375a'),x,y,.36)}
async function findShots(){gp.visible=true;
 for(const[n,f]of Object.entries(RUIN)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot('ruin_'+n,5,3.6,1.1);S.remove(o)}
 for(const[n,f]of Object.entries(FIND)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot('find_'+n,4,3,.9);S.remove(o)}
 for(const[n,[a,b]]of Object.entries(STUCK)){let o=enliven(a());S.add(o);gp.visible=true;await shot('stuck_'+n+'_b',2.4,2,.7);S.remove(o);gp.visible=false;o=enliven(b());S.add(o);await shot('stuck_'+n+'_f',2.4,2,.7);S.remove(o)}}
