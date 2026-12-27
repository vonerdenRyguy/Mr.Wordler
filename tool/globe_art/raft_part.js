// The carnival raft (Ryan, 2026-12-27): the way into the games. A big plank
// raft with the helter skelter, a wheel and the tug-of-war tent on it.
// `--raft` renders only this, into assets/fair/raft.webp.
const RED='#e2473a',MILK='#fff4de',SUNNY='#ffc93c',TEAL='#2fa5b8';
const glowy=c=>mat(c,{emissive:c,emissiveIntensity:.75});
// A round striped roof: [n] stripes, hanging scallops, a flag on top.
function bigTop(g,x,y,z,r,h,a,b,n=16,fl=SUNNY){add(g,sheetG(n*4,14,(u,v)=>{const t=u*TAU,k=1-v,q=r*(Math.pow(k,1.25)*.94+.06*k);return[Math.sin(t)*q,h*v,Math.cos(t)*q,Math.floor(u*n+.001)%2?a:b]}),sheetM(),x,y,z);
 add(g,sheetG(n*8,4,(u,v)=>{const t=u*TAU,d=.1+.12*Math.abs(Math.sin(u*n*Math.PI));return[Math.sin(t)*(r+.015),-v*d,Math.cos(t)*(r+.015),Math.floor(u*n+.001)%2?b:a]}),sheetM(),x,y+.015,z);
 add(g,new T.TorusGeometry(r+.01,.03,8,60),mat(SUNNY),x,y+.01,z,m=>{m.rotation.x=Math.PI/2});add(g,ball(.075,3),mat(SUNNY),x,y+h+.02,z);const f=flagE(fl,.55);f.scale.setScalar(.72);f.position.set(x,y+h,z);g.add(f)}
function bulbs(g,a,b,n,sag,s=.038){const p=V3(...a),q=V3(...b),m=p.clone().lerp(q,.5);m.y-=sag*2;const c=new T.QuadraticBezierCurve3(p,m,q);add(g,new T.TubeGeometry(c,24,.011,6),mat('#5b4630'),0,0,0);for(let i=1;i<n;i++){const k=c.getPoint(i/n);add(g,ball(s,2),glowy([SUNNY,'#ff8a70','#8fe0d6','#ffd9f0'][i%4]),k.x,k.y-.045,k.z)}}
function pennants(g,a,b,n,sag){const p=V3(...a),q=V3(...b),m=p.clone().lerp(q,.5);m.y-=sag*2;const c=new T.QuadraticBezierCurve3(p,m,q);add(g,new T.TubeGeometry(c,24,.012,6),mat('#f3e2c0'),0,0,0);for(let i=0;i<n;i++){const k=c.getPoint((i+.5)/n),o=c.getPoint((i+.9)/n),d=(o.x-k.x)*.95;add(g,sheetG(1,3,(u,v)=>[(u*2-1)*d*(1-v),-v*.23,0,[RED,SUNNY,TEAL,MILK][i%4]]),sheetM(),k.x,k.y,k.z)}}
function skelterG(){const g=new T.Group(),H=2.5,R=t=>.62-.2*t,turns=2.6;
 add(g,sheetG(64,40,(u,v)=>{const t=u*TAU,r=R(v);return[Math.sin(t)*r,v*H,Math.cos(t)*r,(u*8+v*3.2)%2<1?RED:MILK]}),sheetM(),0,0,0);
 // The slide winds down round it, a trough with two rims.
 const at=(k,o,y=0)=>{const a=.4-k*turns*TAU,h=(1-k)*(H-.42)+.1,r=R(h/H)+.03+o;return[Math.sin(a)*r,h+y,Math.cos(a)*r]};
 add(g,sheetG(200,8,(u,v)=>{const[x,y,z]=at(u,v*.34,.13*Math.pow(v*2-1,2));return[x,y,z,v>.86||v<.14?SUNNY:'#ffdf7e']}),sheetM(),0,0,0);
 add(g,sheetG(200,3,(u,v)=>{const[x,y,z]=at(u,.34,.13-v*.25);return[x,y,z,v>.6?'#c98a1f':'#f2ab2e']}),sheetM(),0,0,0);
 // The hut at the top, and a door at the bottom.
 add(g,cyl(.56,.5,.1,32),mat('#a86f40'),0,H,0);for(let i=0;i<8;i++){const a=i/8*TAU;add(g,cyl(.026,.026,.5,8),mat(MILK),Math.sin(a)*.44,H+.3,Math.cos(a)*.44)}add(g,cyl(.4,.42,.24,28),mat(TEAL),0,H+.16,0);
 bigTop(g,0,H+.55,0,.62,.72,TEAL,MILK,12,RED);
 return g}
function wheelG(){const g=new T.Group(),R=1.18,y=1.62;for(const s of[-1,1])for(const q of[-1,1])add(g,rbox(.09,1.78,.09,.03),mat(MILK),q*.42,0,s*.2,m=>{m.rotation.z=q*.27});
 const w=new T.Group();w.position.y=y;for(const s of[-1,1]){add(w,new T.TorusGeometry(R,.045,10,72),mat(TEAL),0,0,s*.17);add(w,new T.TorusGeometry(R*.62,.022,8,60),mat(SUNNY),0,0,s*.17);for(let i=0;i<8;i++)add(w,box(.035,R*2,.03),mat(MILK),0,0,s*.17,m=>{m.rotation.z=i*Math.PI/8});for(let i=0;i<32;i++){const a=i/32*TAU;add(w,ball(.032,2),glowy(i%2?SUNNY:'#ffffff'),Math.cos(a)*R,Math.sin(a)*R,s*.17+s*.045)}}
 add(w,cyl(.17,.17,.5,24),mat(RED),0,0,0,lie);add(w,cyl(.1,.1,.56,24),mat(SUNNY),0,0,0,lie);g.add(w);
 for(let i=0;i<8;i++){const a=(i+.5)/8*TAU,x=Math.cos(a)*R,h=y+Math.sin(a)*R,c=[RED,SUNNY,'#7bc86c',TEAL,'#f58fb4','#8a7be0','#ff9b52','#5aa9ee'][i];add(g,new T.SphereGeometry(.2,20,12,0,TAU,Math.PI/2,Math.PI/2),mat(c),x,h-.17,0);add(g,cyl(.205,.205,.035,20),mat(MILK),x,h-.16,0);for(const q of[-1,1])add(g,cyl(.012,.012,.3,6),mat(MILK),x+q*.17,h-.02,0);add(g,new T.ConeGeometry(.24,.14,20),mat(sh(c,.25)),x,h+.17,0)}
 return g}
function pawnG(c,lean,hair){const q=lean>0?1:-1;const g=new T.Group();add(g,new T.LatheGeometry([[.0,0],[.2,0],[.21,.06],[.15,.14],[.1,.36],[.08,.42]].map(p=>new T.Vector2(...p)),28),mat(c),0,0,0);add(g,ball(.15,3),mat('#ffd9b0'),0,.54,0);add(g,new T.SphereGeometry(.158,20,12,0,TAU,0,1.35),mat(hair),0,.56,-.03,m=>{m.rotation.x=-.35});
 // Faces turned to each other and to us; both arms on the rope.
 const f=new T.Group();f.position.set(0,.54,0);f.rotation.y=q*.75;for(const e of[-1,1]){add(f,ball(.022,2),mat('#2a201b'),e*.055,.0,.142);add(f,ball(.026,2),mat('#ff9d8e'),e*.09,-.045,.118,m=>{m.scale.set(1,.6,.5)})}add(f,new T.TorusGeometry(.03,.008,6,14,Math.PI),mat('#8a4a3a'),0,-.035,.146,m=>{m.rotation.z=Math.PI});g.add(f);
 for(const z of[-.04,.13])add(g,new T.CapsuleGeometry(.042,.2,4,12),mat(sh(c,.12)),q*.19,.33,z+.04,m=>{m.rotation.z=q*1.75});for(const z of[-.04,.13])add(g,ball(.052,2),mat('#ffd9b0'),q*.32,.31,z+.02);
 g.rotation.z=lean;return g}
function tentG(){const g=new T.Group(),r=.86,h=.92;add(g,sheetG(96,6,(u,v)=>{const t=(.075+u*.85)*TAU;return[Math.sin(t)*r,v*h,Math.cos(t)*r,Math.floor(u*14)%2?RED:MILK]}),sheetM(),0,0,0);add(g,cyl(r-.06,r-.06,.02,40),mat('#5b2a26'),0,.02,0);
 for(const s of[-1,1])add(g,sheetG(8,10,(u,v)=>[s*(.36-u*.26*(1-v*.7)),v*h,.74+.1*Math.sin(u*3)*(1-v),u>.8?SUNNY:RED]),sheetM(),0,0,0);
 bigTop(g,0,h,0,1.0,.86,RED,MILK,14,TEAL);return g}
function raftG(){const g=new T.Group(),W=2.75,D=1.42,top=.34;
 // Barrels to float on, beams, and a deck of planks with round corners.
 for(let i=0;i<9;i++)for(const z of[D-.12,-D+.12]){const x=-W+.35+i*(W*2-.7)/8;add(g,new T.CapsuleGeometry(.2,.3,6,18),mat(i%2?'#4d8fb8':'#e0604a'),x,.08,z,m=>{m.rotation.z=Math.PI/2});for(const q of[-.12,.12])add(g,new T.TorusGeometry(.203,.016,6,20),mat('#e9dcc2'),x+q,.08,z,m=>{m.rotation.y=Math.PI/2})}
 for(const z of[-1,0,1])add(g,rbox(W*2-.1,.12,.16,.03),mat('#6f4a2c'),0,.16,z*(D-.2));
 const n=30;for(let i=0;i<n;i++){const x=-W+(i+.5)*W*2/n,e=Math.max(0,Math.abs(x)-(W-.5)),d=D-.5+Math.sqrt(Math.max(0,.25-e*e))-.03*hsh(i,2,2);add(g,rbox(W*2/n-.018,.09,d*2,.016),mat(blendC('#d3a468','#a87a4c',hsh(i,4,8))),x,top-.09+.012*hsh(i,5,1),0)}
 // A cream rope rail round the back and sides, posts with gold tops.
 const P=[];for(let i=0;i<=10;i++){const x=-W+.14+i*(W*2-.28)/10;P.push([x,-D+.1+(i==0||i==10?.3:0)])}P.unshift([-W+.08,.5]);P.push([W-.08,.5]);let last;for(const[x,z]of P){add(g,cyl(.045,.055,.42,12),mat(MILK),x,top+.2,z);add(g,ball(.06,2),mat(SUNNY),x,top+.43,z);if(last)rope(g,last,[x,top+.36,z],.06,.022);last=[x,top+.36,z]}
 const wheel=wheelG();wheel.position.set(.1,top,-.86);wheel.scale.setScalar(1.12);g.add(wheel);
 const sk=skelterG();sk.position.set(-1.62,top,-.12);g.add(sk);
 const tent=tentG();tent.position.set(1.62,top,-.25);g.add(tent);
 // Tug of war on the front of the deck: two pawns, one rope, a red ribbon.
 const z=.98,a=pawnG('#5aa9ee',.3,'#7a4a2c'),b=pawnG('#8a63c9',-.3,'#c9742e');a.position.set(-.62,top,z);b.position.set(1.12,top,z);a.scale.setScalar(1.2);b.scale.setScalar(1.2);g.add(a,b);
 add(g,lying(.04,.04,1.7),mat('#e8c795'),.25,top+.45,z+.06);for(let i=0;i<22;i++)add(g,new T.TorusGeometry(.04,.009,5,12),mat('#c9a06a'),-.56+i*.077,top+.45,z+.06,m=>{m.rotation.set(0,Math.PI/2+.5,0)});add(g,rbox(.13,.1,.13,.03),mat(RED),.25,top+.4,z+.06);add(g,box(.1,.24,.02),mat(RED),.25,top+.3,z+.12);
 // Lights and pennants from the tower to the wheel to the tent.
 pennants(g,[-1.55,top+2.62,.3],[.1,top+3.05,-.6],9,.12);pennants(g,[.1,top+3.05,-.6],[1.62,top+1.86,.05],9,.12);
 for(const x of[-W+.12,W-.12]){add(g,cyl(.04,.05,1.25,12),mat('#8a5a34'),x,top+.62,D-.42);const l=ball(.12,3);add(g,l,glowy('#ffd87a'),x,top+1.32,D-.42)}
 bulbs(g,[-W+.12,top+1.2,D-.42],[W-.12,top+1.2,D-.42],22,.2,.036);
 barrel(g,-2.35,.72,.85);g.children[g.children.length-1].position.y=top;crate(g,2.32,top,.66,.3,.3);gull(g,2.32,top+.31,.66,.85);
 const bl=new T.Group();for(const[x,y,c]of[[0,.78,RED],[-.15,.66,SUNNY],[.15,.64,TEAL]]){add(bl,ball(.13,3),mat(c,{roughness:.35}),x,y,0,m=>{m.scale.y=1.15});rope(bl,[x,y-.14,0],[0,.02,0],0,.006)}bl.position.set(-2.35,top+.36,.72);g.add(bl);
 foam(g,0,.1,W+.2,D+.16,.05);foam(g,.05,.12,W+.5,D+.36,.022);
 return g}
async function raftShot(){gp.visible=false;for(const l of[lamp1,lamp2]){Object.assign(l.shadow.camera,{left:-4,right:4,top:5,bottom:-4})}const o=raftG();o.rotation.y=-.06;enliven(o);S.add(o);await shot('raft',6.9,5.5,1.05,{},25*D);S.remove(o);
 // The helter skelter alone, for its own game's page.
 const t=enliven(skelterG());foam(t,0,0,.98,.98,.04);S.add(t);await shot('tower',2.7,4.9,.9,{},18*D);S.remove(t);
 // And the two on the rope.
 gp.visible=true;const k=new T.Group(),a=pawnG('#5aa9ee',.3,'#7a4a2c'),b=pawnG('#8a63c9',-.3,'#c9742e');a.position.x=-.78;b.position.x=.78;k.add(a,b);add(k,lying(.04,.04,1.5),mat('#e8c795'),0,.38,.06);for(let i=0;i<19;i++)add(k,new T.TorusGeometry(.04,.009,5,12),mat('#c9a06a'),-.7+i*.077,.38,.06,m=>{m.rotation.set(0,Math.PI/2+.5,0)});add(k,rbox(.13,.1,.13,.03),mat(RED),0,.33,.06);add(k,box(.1,.24,.02),mat(RED),0,.23,.12);enliven(k);S.add(k);await shot('tug',2.8,1.7,.45,{},22*D);S.remove(k)}
