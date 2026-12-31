// What Mr. W's Shop sells for the village (2026-12-28): things you put on the
// grass yourself. `--decor` renders only these, into assets/globe/decor.webp.
// The fountain and the carousel have a few frames each, so they move.
const petals=['#ff8fb0','#ffd257','#ffffff','#b57be0','#ff9b52','#8fd3ff'];
const iron=()=>mat('#3f4a5c',{roughness:.45});
function dFlowers(){const g=new T.Group();add(g,sheetG(60,8,(u,v)=>{const t=u*TAU,r=.62*(1-v);return[Math.sin(t)*r*1.25,.1*Math.sqrt(Math.max(0,1-(1-v)**3))+.01,Math.cos(t)*r*.8,'#7a5236']}),sheetM(),0,0,0);
 sd=5;for(let i=0;i<22;i++){const a=i/22*TAU;add(g,ball(.075,2),mat(['#d9d2c4','#c9c2b6','#e6dfd2'][i%3]),Math.sin(a)*.78,.04,Math.cos(a)*.5,m=>{m.scale.set(1.15,.8,1);m.rotation.y=a})}
 for(let i=0;i<19;i++){const k=Math.sqrt((i+.5)/19),a=i*2.4,f=flower(petals[i%6],.24+.2*rnd()+.1*(1-k),1.35);f.position.set(Math.sin(a)*k*.62,.06,Math.cos(a)*k*.38);f.rotation.set(.12,rnd()*.6-.3,-Math.sin(a)*k*.22);g.add(f)}
 return g}
function dMailbox(){const g=new T.Group(),c='#e2573f';add(g,rbox(.1,.78,.1,.02),mat('#8a5a34'),0,0,0);
 add(g,rbox(.36,.05,.46,.02),mat('#a86f40'),0,.76,0);add(g,box(.32,.2,.5),mat(c),0,.9,.02);add(g,lie2(.16,.5),mat(c),0,1.0,.02);
 add(g,lie2(.168,.03),mat(sh(c,-.2)),0,1.0,.26);add(g,box(.336,.2,.03),mat(sh(c,-.2)),0,.9,.26);add(g,ball(.024,2),mat(SUNNY),0,1.03,.29);
 // A letter tile peeks out, and the little flag is up.
 add(g,rbox(.17,.17,.03,.012),mat('#fff1cf'),-.02,.84,.28,m=>{m.rotation.z=.12});add(g,box(.02,.26,.02),mat('#fff4de'),.175,1.08,-.06);add(g,box(.02,.1,.15),mat(SUNNY),.175,1.17,.0);
 bush(g,-.26,.06,.62,'#58ab47','#ff8fb0');bush(g,.24,.1,.5,'#6cbb50','#ffd257');return g}
const lie2=(r,l)=>{const q=cyl(r,r,l,28);q.rotateX(Math.PI/2);return q};
function dLamp(){const g=new T.Group(),k=iron();add(g,cyl(.15,.19,.1,20),k,0,.05,0);add(g,cyl(.09,.13,.12,20),k,0,.15,0);add(g,cyl(.035,.05,1.25,14),k,0,.8,0);add(g,ball(.065,3),k,0,.75,0);
 add(g,cyl(.13,.05,.1,8),k,0,1.46,0);add(g,cyl(.17,.12,.3,8),glowy('#ffd98a'),0,1.65,0);for(let i=0;i<8;i++){const a=(i+.5)/8*TAU;add(g,cyl(.012,.012,.31,6),k,Math.sin(a)*.15,1.65,Math.cos(a)*.15,m=>{m.rotation.z=-Math.sin(a)*.16;m.rotation.x=Math.cos(a)*.16})}
 add(g,cyl(.03,.23,.16,8),k,0,1.88,0);add(g,ball(.045,3),mat(SUNNY),0,1.99,0);
 // A flower basket hangs from an arm.
 add(g,new T.TorusGeometry(.16,.018,8,20,Math.PI*.6),k,.17,1.2,0,m=>{m.rotation.z=.6});add(g,cyl(.008,.008,.16,6),k,.31,1.16,0);add(g,new T.SphereGeometry(.13,18,10,0,TAU,Math.PI/2,Math.PI/2),mat('#a86f40'),.31,1.08,0);
 sd=9;for(let i=0;i<12;i++){const a=i*2.4,r=.13*Math.sqrt((i+.5)/12);add(g,ball(.05,2),mat(i%3?petals[i%6]:'#5fae3e'),.31+Math.sin(a)*r,1.1+.05*(1-r/.13),Math.cos(a)*r)}return g}
function dSnowman(){const g=new T.Group(),s=mat('#fbfdff',{roughness:.7}),d=mat('#2f2a33');add(g,new T.SphereGeometry(.42,36,26),s,0,.34,0,m=>{m.scale.y=.9});add(g,new T.SphereGeometry(.31,34,24),s,0,.86,0);add(g,new T.SphereGeometry(.25,34,24),s,0,1.28,0);
 for(const q of[-1,1])add(g,ball(.032,2),d,q*.09,1.33,.225);add(g,new T.ConeGeometry(.042,.24,14),mat('#ff8a2e'),.0,1.26,.34,m=>{m.rotation.x=Math.PI/2});for(let i=0;i<5;i++){const a=(i-2)*.28;add(g,ball(.016,2),d,Math.sin(a)*.13,1.19-.035*Math.cos(a*1.6)+.01,.235-.03*Math.abs(a))}
 for(const[y,z]of[[.95,.3],[.8,.31],[.5,.41]])add(g,ball(.032,2),d,0,y,z);
 add(g,new T.TorusGeometry(.22,.065,12,32),mat('#e2473a'),0,1.09,0,m=>{m.rotation.x=Math.PI/2});add(g,rbox(.13,.36,.06,.025),mat('#e2473a'),.13,.72,.27,m=>{m.rotation.set(-.12,0,.1)});for(const y of[.76,.82])add(g,box(.135,.025,.066),mat(MILK),.13,y,.272,m=>{m.rotation.set(-.12,0,.1)});
 for(const q of[-1,1]){add(g,cyl(.018,.024,.5,8),mat('#7a5236'),q*.46,1.0,.02,m=>{m.rotation.z=-q*1.0});for(const e of[-.5,.4])add(g,cyl(.01,.014,.15,6),mat('#7a5236'),q*.66,1.16,.02,m=>{m.rotation.z=-q*(1+e)})}
 add(g,cyl(.3,.3,.035,28),d,0,1.46,-.02,m=>{m.rotation.x=-.1});add(g,cyl(.2,.19,.26,28),d,0,1.6,-.035,m=>{m.rotation.x=-.1});add(g,cyl(.203,.2,.06,28),mat(TEAL),0,1.51,-.025,m=>{m.rotation.x=-.1});return g}
function dBench(){const g=new T.Group(),w=mat('#c98a4f'),k=iron();for(const q of[-1,1]){add(g,box(.05,.34,.05),k,q*.55,.17,.2);add(g,box(.05,.34,.05),k,q*.55,.17,-.14);add(g,box(.05,.05,.44),k,q*.55,.36,.02);add(g,box(.05,.5,.05),k,q*.55,.6,-.19,m=>{m.rotation.x=-.16});add(g,box(.05,.045,.36),k,q*.6,.58,.04);add(g,ball(.04,2),mat(SUNNY),q*.6,.6,.22)}
 for(let i=0;i<4;i++)add(g,rbox(1.28,.045,.095,.018),w,0,.38,.2-i*.11);for(let i=0;i<3;i++)add(g,rbox(1.28,.1,.04,.016),w,0,.5+i*.13,-.2-i*.022,m=>{m.rotation.x=-.16});
 // Two cushions.
 add(g,rbox(.3,.09,.26,.04),mat('#ff8a70'),-.32,.43,.03);add(g,rbox(.27,.26,.09,.04),mat('#ffd257'),.36,.44,-.08,m=>{m.rotation.set(-.25,-.15,.1)});return g}
function dPicnic(){const g=new T.Group(),N=8;add(g,sheetG(N*8,N*8,(u,v)=>{const a=Math.floor(Math.min(u,.999)*N)%2,b=Math.floor(Math.min(v,.999)*N)%2;return[(u-.5)*1.7,.03+.012*Math.sin(u*9)*Math.sin(v*7),(v-.5)*1.2,a&&b?'#d9443a':a||b?'#f08f86':'#fff6e6']}),sheetM(),0,0,0,m=>{m.rotation.y=.2});
 add(g,rbox(.46,.24,.32,.05),mat('#c98a4f'),-.42,.03,-.2);for(const y of[.09,.16])add(g,rbox(.475,.02,.335,.01),mat('#a86a34'),-.42,y,-.2);add(g,new T.TorusGeometry(.19,.022,10,26,Math.PI),mat('#a86a34'),-.42,.24,-.2);add(g,rbox(.2,.04,.33,.015),mat('#fff6e6'),-.3,.25,-.2);
 // Watermelon, a pie, juice and an apple.
 add(g,(()=>{const q=new T.CylinderGeometry(.2,.2,.09,26,1,false,0,Math.PI);q.rotateX(Math.PI/2);q.rotateZ(Math.PI/2);return q})(),mat('#4f9d3a'),.0,.06,.22,m=>{m.rotation.set(-.5,.2,0)});add(g,(()=>{const q=new T.CylinderGeometry(.17,.17,.095,26,1,false,0,Math.PI);q.rotateX(Math.PI/2);q.rotateZ(Math.PI/2);return q})(),mat('#f2525a'),.0,.063,.222,m=>{m.rotation.set(-.5,.2,0)});
 add(g,cyl(.2,.16,.07,28),mat('#e8b06a'),.36,.07,-.12);add(g,cyl(.17,.17,.03,28),mat('#8a3ab0'),.36,.11,-.12);for(let i=0;i<8;i++)add(g,ball(.035,2),mat('#f6cf92'),.36+Math.sin(i/8*TAU)*.18,.115,-.12+Math.cos(i/8*TAU)*.18);
 add(g,cyl(.07,.06,.17,18),mat('#ffb347',{roughness:.3}),.5,.12,.26);add(g,cyl(.01,.01,.2,6),mat('#e2473a'),.52,.24,.26,m=>{m.rotation.z=-.3});add(g,ball(.07,3),mat('#e2473a'),-.5,.1,.24);add(g,cyl(.008,.008,.05,5),mat('#6b4327'),-.5,.18,.24);return g}
// A hedge cut like a rabbit, in a pot.
function dTopiary(){const g=new T.Group(),B=[[0,.78,0,.36,.38,.33],[0,1.3,.04,.27,.25,.26],[-.12,1.68,.0,.085,.27,.08],[.12,1.68,.0,.085,.27,.08],[0,.72,-.34,.12,.12,.12],[-.24,.62,.24,.12,.1,.15],[.24,.62,.24,.12,.1,.15],[-.2,.98,.22,.09,.14,.1],[.2,.98,.22,.09,.14,.1]],W=B.map(b=>b[3]*b[4]);const tot=W.reduce((a,b)=>a+b);
 add(g,cyl(.4,.3,.36,30),mat('#d9774a'),0,.18,0);add(g,cyl(.44,.44,.09,30),mat('#e88a5c'),0,.36,0);add(g,cyl(.38,.38,.02,30),mat('#5b3d28'),0,.41,0);
 for(const b of B)add(g,ball(1,3),mat('#3f8a35'),b[0],b[1],b[2],m=>{m.scale.set(b[3]*.94,b[4]*.94,b[5]*.94)});
 add(g,leafGeo(7600,()=>{let r=rnd()*tot,i=0;while(r>W[i]&&i<B.length-1)r-=W[i++];const b=B[i],d=V3(rnd()-.5,rnd()-.5,rnd()-.5).normalize(),p=V3(b[0]+d.x*b[3],b[1]+d.y*b[4],b[2]+d.z*b[5]);return[p,d,.82+.42*c01((p.y-.4)/1.4)]},.05,44),leafMat('#6cbb46'),0,0,0);
 for(const q of[-1,1])add(g,ball(.034,2),mat('#2f2a33',{roughness:.2}),q*.1,1.36,.29);add(g,ball(.036,2),mat('#ff8fb0'),0,1.28,.315);
 // A bow tie.
 for(const q of[-1,1])add(g,new T.ConeGeometry(.09,.17,16),mat('#e2473a'),q*.09,1.08,.31,m=>{m.rotation.z=q*Math.PI/2;m.scale.z=.6});add(g,ball(.045,2),mat(SUNNY),0,1.08,.34);return g}
function dSeesaw(){const g=new T.Group();add(g,gable(.42,.4,.34),mat('#4f8fd1'),0,0,0);add(g,lie2(.07,.44),mat(SUNNY),0,.42,0);const p=new T.Group();p.position.y=.46;p.rotation.z=.2;add(p,rbox(2.1,.07,.26,.03),mat('#e2573f'),0,0,0);
 for(const q of[-1,1]){add(p,rbox(.34,.05,.3,.02),mat('#ffd257'),q*.86,.07,0);add(p,cyl(.022,.022,.24,8),mat('#e9dcc2'),q*.62,.17,0);add(p,lie2(.022,.26),mat('#e9dcc2'),q*.62,.29,0)}g.add(p);
 add(g,new T.TorusGeometry(.13,.06,12,26),mat('#3f4a5c'),-1.0,.06,0,m=>{m.rotation.x=Math.PI/2});add(g,new T.TorusGeometry(.13,.06,12,26),mat('#3f4a5c'),1.0,.06,0,m=>{m.rotation.x=Math.PI/2});return g}
function duckG(c='#ffd257',s=1){const g=new T.Group();add(g,ball(.15,3),mat(c),0,.1,0,m=>{m.scale.set(1.25,.8,.95)});add(g,ball(.07,2),mat(c),-.17,.17,0,m=>{m.scale.set(1,.7,.8)});add(g,ball(.1,3),mat(c),.13,.27,0);add(g,ball(.045,2),mat('#ff8a2e'),.23,.255,0,m=>{m.scale.set(1.2,.55,.9)});for(const q of[-1,1]){add(g,ball(.017,2),mat('#2f2a33'),.17,.3,q*.075);add(g,ball(.09,2),mat(sh(c,-.12)),-.03,.13,q*.12,m=>{m.scale.set(1.15,.6,.35)})}g.scale.setScalar(s);return g}
const pondW=(ph=0)=>new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.12,emissive:'#1c86b8',emissiveIntensity:.18});
function dPond(ph){const g=new T.Group(),R=t=>1.02+.09*Math.sin(t*2+.5)+.05*Math.sin(t*3);
 add(g,sheetG(90,16,(u,v)=>{const t=u*TAU,r=R(t)*v,w=Math.sin(v*17-ph*TAU+Math.sin(t*2)*.8);return[Math.sin(t)*r,.055+.005*w,Math.cos(t)*r*.66,w>.86&&v>.25&&v<.95?'#a5e4f2':v>.9?'#7fd3e6':'#48b4d8']}),pondW(),0,0,0);
 sd=3;for(let i=0;i<30;i++){const t=i/30*TAU,r=R(t)+.07;add(g,ball(.095+.03*rnd(),2),mat(['#cfc8bb','#bdb6aa','#ddd6c9','#b4b0a8'][i%4]),Math.sin(t)*r,.045,Math.cos(t)*r*.68,m=>{m.scale.set(1.1,.75,.95);m.rotation.y=rnd()*3})}
 for(const[x,z,r,f]of[[-.55,.28,.15,1],[-.33,.42,.11,0],[.62,-.25,.14,1]]){add(g,new T.CircleGeometry(r,26,.35,TAU-.7),mat('#5fae3e',{side:2}),x,.075,z,m=>{m.rotation.x=-Math.PI/2;m.rotation.z=x*3});if(f)for(let i=0;i<7;i++){const a=i/7*TAU;add(g,ball(.045,2),mat('#ffb3cb'),x+Math.sin(a)*.055,.12,z+Math.cos(a)*.055,m=>{m.scale.set(.7,1.2,.7)})}if(f)add(g,ball(.03,2),mat(SUNNY),x,.15,z)}
 const bob=q=>.05+.018*Math.sin((ph+q)*TAU),a=duckG('#ffffff',1.15),b=duckG('#ffd257',.72),c=duckG('#ffd257',.72);a.position.set(.18,bob(0),.12);a.rotation.y=-.25;b.position.set(-.2,bob(.3),.02);b.rotation.y=-.2;c.position.set(-.48,bob(.6),-.12);c.rotation.y=-.35;g.add(a,b,c);
 for(let i=0;i<8;i++){const x=-.98+.05*i-.02*(i%3),z=-.42-.05*(i%3);add(g,cyl(.012,.016,.6+.12*(i%3),6),mat('#5a9a3a'),x,.3,z,m=>{m.rotation.z=.1-.03*i});if(i%2)add(g,new T.CapsuleGeometry(.032,.12,4,10),mat('#8a5a34'),x-.04+.012*i,.64+.1*(i%3),z)}
 return g}
// Two bowls, with the water falling from one to the next.
function dFountain(ph){const g=new T.Group(),st=mat('#efe6d6'),st2=mat('#dccfba'),wat=()=>new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.12,emissive:'#1c86b8',emissiveIntensity:.18}),fall=()=>new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.15,transparent:true,opacity:.82,emissive:'#7fd3f0',emissiveIntensity:.25,depthWrite:false});
 add(g,cyl(1.1,1.16,.1,8),st2,0,.05,0);add(g,new T.LatheGeometry([[1.02,.08],[1.06,.36],[1.12,.4],[1.12,.46],[.98,.46],[.96,.4],[.92,.14]].map(p=>new T.Vector2(...p)),64),st,0,0,0);
 const pool=(r,y)=>add(g,sheetG(80,18,(u,v)=>{const t=u*TAU,w=Math.sin(v*20-ph*TAU);return[Math.sin(t)*r*v,y+.008*w,Math.cos(t)*r*v,w>.84&&v>.2?'#c5eff8':'#4db9dc']}),wat(),0,0,0);
 pool(.96,.38);add(g,new T.LatheGeometry([[.24,.1],[.15,.3],[.1,.55],[.13,.78],[.17,.84],[.56,.98],[.62,1.06],[.58,1.08],[.5,1.02],[.001,.99]].map(p=>new T.Vector2(...p)),56),st,0,0,0);pool(.53,1.05);
 add(g,new T.LatheGeometry([[.12,1.0],[.07,1.12],[.06,1.3],[.09,1.4],[.27,1.48],[.31,1.55],[.27,1.56],[.001,1.5]].map(p=>new T.Vector2(...p)),48),st,0,0,0);pool(.25,1.54);
 const wA=C('#8fd8ee'),wB=C('#ffffff'),drop=(r0,r1,y0,y1,n)=>add(g,sheetG(n*14,60,(u,v)=>{const t=u*TAU,r=r0+(r1-r0)*Math.sqrt(v),q=u*n,k=.5+.5*Math.cos(q*TAU),lane=Math.floor(q*2+.5)%(n*2),s=.5+.5*Math.sin(v*11-ph*TAU+lane*2.4),m=Math.pow(.5+.5*Math.cos((q*2)*TAU),.7);return[Math.sin(t)*(r+.025*k),y0+(y1-y0)*(v*.25+v*v*.75)+.03*Math.sin(v*Math.PI),Math.cos(t)*(r+.025*k),'#'+wA.clone().lerp(wB,Math.min(1,.12+.88*s*m)).getHexString()]}),fall(),0,0,0);
 drop(.3,.44,1.55,1.05,14);drop(.61,.78,1.07,.38,20);
 // The top jet, and drops flying off it.
 for(let i=0;i<9;i++){const a=i/9*TAU;for(let j=0;j<6;j++){const t=((j+ph+i*.37)%6)/6,r=.2*t;add(g,ball(.032*(1-t*.35),2),mat('#d7f4fc',{roughness:.1,emissive:'#8fdcf2',emissiveIntensity:.5}),Math.sin(a)*r,1.56+1.35*t-1.4*t*t+.12*(1-t),Math.cos(a)*r)}}
 add(g,cyl(.02,.05,.34,14),mat('#e6f8fd',{roughness:.1,emissive:'#9fe2f5',emissiveIntensity:.5}),0,1.7,0);
 for(let i=0;i<8;i++){const a=(i+.5)/8*TAU;add(g,ball(.06,2),mat(SUNNY,{roughness:.35}),Math.sin(a)*1.13,.27,Math.cos(a)*1.13)}return g}
function dBandstand(){const g=new T.Group(),n=8,R=1.05;add(g,cyl(1.2,1.24,.16,n*1),mat('#e9dcc2'),0,.08,0,m=>{m.rotation.y=Math.PI/8});add(g,cyl(1.12,1.12,.08,8),mat('#c98a4f'),0,.2,0,m=>{m.rotation.y=Math.PI/8});for(const[z,y]of[[1.2,.08],[1.36,.03]])add(g,rbox(.7,y+.04,.2,.015),mat('#e9dcc2'),0,0,z);
 for(let i=0;i<n;i++){const a=(i+.5)/n*TAU,x=Math.sin(a)*R,z=Math.cos(a)*R;add(g,cyl(.045,.05,1.3,12),mat('#fffaf0'),x,.88,z);add(g,ball(.07,2),mat('#fffaf0'),x,.26,z);const b=(i+1.5)/n*TAU,x2=Math.sin(b)*R,z2=Math.cos(b)*R;
  if(i!=n-1){const mx=(x+x2)/2,mz=(z+z2)/2,l=Math.hypot(x2-x,z2-z),ry=Math.atan2(-(z2-z),x2-x);add(g,box(l,.05,.05),mat('#fffaf0'),mx,.62,mz,m=>{m.rotation.y=ry});for(let j=1;j<6;j++)add(g,cyl(.016,.016,.36,8),mat('#fffaf0'),x+(x2-x)*j/6,.43,z+(z2-z)*j/6)}
  add(g,new T.TorusGeometry(.38,.025,8,18,Math.PI),mat('#fffaf0'),(x+x2)/2,1.3,(z+z2)/2,m=>{m.rotation.y=Math.atan2(-(z2-z),x2-x);m.scale.y=.5})}
 bigTop(g,0,1.55,0,1.28,.72,'#5aa9ee',MILK,16,'#e2473a');for(let i=0;i<n;i++){const a=(i+.5)/n*TAU,b=(i+1.5)/n*TAU;bulbs(g,[Math.sin(a)*1.2,1.42,Math.cos(a)*1.2],[Math.sin(b)*1.2,1.42,Math.cos(b)*1.2],5,.06,.034)}
 // A drum, a horn on its stand and a music stand, waiting for players.
 add(g,cyl(.24,.24,.26,28),mat('#e2473a'),-.4,.38,.1);for(const y of[.26,.5])add(g,cyl(.25,.25,.035,28),mat(SUNNY),-.4,y,.1);add(g,cyl(.225,.225,.02,28),mat('#fffaf0'),-.4,.52,.1);for(const q of[-1,1])add(g,cyl(.012,.012,.3,6),mat('#c98a4f'),-.4+q*.06,.56,.1,m=>{m.rotation.set(Math.PI/2-.2,0,q*.5)});
 add(g,cyl(.012,.02,.5,8),iron(),.38,.48,.15);add(g,box(.34,.24,.02),mat('#fffaf0'),.38,.78,.15,m=>{m.rotation.x=-.4});for(let i=0;i<3;i++)add(g,ball(.022,2),iron(),.3+i*.08,.76+.03*(i%2),.175);return g}
function pony(c,mane,sad){const g=new T.Group(),m=mat(c,{roughness:.5});add(g,ball(.17,3),m,0,.36,0,k=>{k.scale.set(1.35,.85,.8)});add(g,new T.CapsuleGeometry(.075,.2,6,14),m,.2,.52,0,k=>{k.rotation.z=-.55});add(g,new T.CapsuleGeometry(.062,.12,6,14),m,.33,.62,0,k=>{k.rotation.z=1.15});for(const q of[-1,1]){add(g,new T.ConeGeometry(.024,.075,8),m,.27,.74,q*.04);add(g,ball(.016,2),mat('#2f2a33'),.33,.66,q*.058)}
 for(let i=0;i<5;i++)add(g,ball(.05,2),mat(mane),.21-.035*i,.7-.075*i,0,k=>{k.scale.set(1,1,.7)});for(let i=0;i<4;i++)add(g,ball(.05-.005*i,2),mat(mane),-.24-.035*i,.4-.07*i,0);
 for(const[x,r]of[[.15,-.75],[-.14,.55]])for(const q of[-1,1])add(g,new T.CapsuleGeometry(.032,.17,4,10),m,x+(x>0?.06:-.05),.2,q*.075,k=>{k.rotation.z=r*(q>0?-1:-.55)*(x>0?-1:-1)});
 add(g,ball(.12,2),mat(sad),-.01,.45,0,k=>{k.scale.set(1.05,.55,1.12)});add(g,ball(.025,2),mat(SUNNY),.3,.7,.0);return g}
// Six ponies: a sixth of a turn brings the next one round, so the frames loop.
function dCarousel(ph){const g=new T.Group(),R=.92,n=6;add(g,cyl(1.32,1.36,.14,48),mat('#e2473a'),0,.07,0);add(g,cyl(1.33,1.33,.03,48),mat(SUNNY),0,.145,0);add(g,cyl(1.26,1.26,.05,48),mat('#f3d793'),0,.15,0);
 add(g,sheetG(96,6,(u,v)=>{const t=(u+ph/n)*TAU;return[Math.sin(t)*.36,.17+v*1.5,Math.cos(t)*.36,Math.floor((u%1)*12)%2?'#5aa9ee':MILK]}),sheetM(),0,0,0);for(const y of[.26,1.5])add(g,new T.TorusGeometry(.37,.035,8,40),mat(SUNNY),0,y,0,m=>{m.rotation.x=Math.PI/2});
 const C=[['#ffffff','#ff8fb0','#b57be0'],['#f6d7b0','#a4583c','#2fa5b8'],['#d9c8ff','#8a63c9','#ffc93c'],['#ffffff','#5aa9ee','#e2473a'],['#ffd3e0','#e8436a','#5fae3e'],['#cfeef0','#2fa5b8','#ff9b52']];
 for(let i=0;i<n;i++){const a=(i+ph)/n*TAU,x=Math.sin(a)*R,z=Math.cos(a)*R,h=.12+.1*Math.sin(((i%2)*.5+ph*1)*TAU);add(g,cyl(.022,.022,1.55,10),mat(SUNNY,{roughness:.3}),x,.94,z);
  const p=pony(...C[0].map((_,j)=>C[i%2?3:0][j]));p.position.set(x,h+.08,z);p.rotation.y=a;p.scale.setScalar(1.18);g.add(p)}
 bigTop(g,0,1.72,0,1.42,.82,'#e2473a',MILK,18,SUNNY);for(let i=0;i<24;i++){const a=(i+.5)/24*TAU;add(g,ball(.045,2),glowy(i%2?SUNNY:'#ffd9f0'),Math.sin(a)*1.45,1.73,Math.cos(a)*1.45)}return g}
// 2026-12-30: eight more. A garden gnome with a letter tile.
function dGnome(){const g=new T.Group();for(const q of[-1,1])add(g,ball(.13,3),mat('#6b4a2b'),q*.13,.09,.07,m=>{m.scale.set(.9,.7,1.35)});
 add(g,new T.LatheGeometry([[.001,.1],[.27,.12],[.31,.24],[.27,.46],[.18,.62],[.001,.68]].map(p=>new T.Vector2(...p)),40),mat('#4f8fd1'),0,0,0);add(g,new T.TorusGeometry(.295,.032,10,40),mat('#5b3d28'),0,.3,0,m=>{m.rotation.x=Math.PI/2});add(g,rbox(.12,.1,.04,.015),mat(SUNNY),0,.25,.305);
 add(g,ball(.21,3),mat('#f3b98c'),0,.74,.02);for(const q of[-1,1]){add(g,ball(.028,2),mat('#2f2a33',{roughness:.2}),q*.085,.79,.205);add(g,ball(.045,2),mat('#f58f86'),q*.14,.72,.165,m=>{m.scale.set(1,.7,.4)})}
 add(g,ball(.062,3),mat('#ee9d78'),0,.735,.235);
 // A beard in soft curls, and a red hat that leans.
 for(const[x,y,z,r]of[[0,.55,.21,.13],[-.1,.61,.19,.09],[.1,.61,.19,.09],[0,.43,.22,.085],[-.06,.68,.225,.055],[.06,.68,.225,.055],[-.17,.7,.12,.065],[.17,.7,.12,.065]])add(g,ball(r,3),mat('#fbf6ec'),x,y,z);
 add(g,new T.LatheGeometry([[.25,.84],[.265,.88],[.21,1.0],[.13,1.2],[.05,1.38],[.001,1.43]].map(p=>new T.Vector2(...p)),40),mat('#e2473a'),0,0,-.01,m=>{m.rotation.z=-.07});add(g,new T.TorusGeometry(.245,.035,10,40),mat('#c93a30'),0,.865,-.005,m=>{m.rotation.x=Math.PI/2});
 for(const q of[-1,1])add(g,new T.CapsuleGeometry(.062,.2,6,14),mat('#4f8fd1'),q*.29,.42,.12,m=>{m.rotation.set(-.9,0,q*.25)});for(const q of[-1,1])add(g,ball(.06,2),mat('#f3b98c'),q*.24,.35,.27);
 add(g,rbox(.3,.3,.07,.03),mat('#fff1cf'),0,.18,.36);add(g,new T.OctahedronGeometry(.075),mat(SUNNY,{emissive:SUNNY,emissiveIntensity:.3}),0,.335,.405,m=>{m.scale.z=.4});return g}
// A pinwheel on a stick: a quarter turn brings the next sail round.
function dPinwheel(ph){const g=new T.Group();add(g,cyl(.026,.034,1.15,12),mat('#fffaf0'),0,.57,0);const w=new T.Group();w.position.set(0,1.18,.07);w.rotation.set(-.12,0,-ph*TAU/4);
 const C2=['#e2473a','#ffc93c','#5aa9ee','#6cbb50'];for(let i=0;i<8;i++){const a=i/8*TAU,sh2=new T.Shape();sh2.moveTo(0,0);sh2.lineTo(.0,.5);sh2.quadraticCurveTo(.24,.46,.24,.24);sh2.lineTo(0,0);add(w,new T.ExtrudeGeometry(sh2,{depth:.018,bevelEnabled:true,bevelSize:.008,bevelThickness:.008,bevelSegments:2,curveSegments:10}),mat(C2[i%2?(i>>1)%2?1:3:(i>>1)%2?0:2]),0,0,0,m=>{m.rotation.set(0,-.22,-a,'ZYX')})}
 add(w,ball(.065,3),mat(SUNNY),0,0,.05);g.add(w);tulip(g,-.2,.1,'#ff8fb0',.2);tulip(g,.2,.12,'#ffd257',.17);for(const[x,z]of[[-.1,.12],[.1,.06],[0,.16]])tuft(g,x,z,.8);return g}
// A round straw hive on a stool, and its bees: a quarter round and the next
// one is there, so the frames loop.
function dBeehive(ph){const g=new T.Group();for(const q of[-1,1])for(const z of[-.16,.18])add(g,cyl(.035,.03,.34,8),mat('#8a5a34'),q*.26,.16,z,m=>{m.rotation.z=q*.1});add(g,rbox(.78,.07,.6,.025),mat('#b9794a'),0,.33,0);
 const R=[.32,.36,.355,.32,.255,.16];R.forEach((r,i)=>add(g,new T.TorusGeometry(r-.05,.078,14,44),mat(i%2?'#e9b64a':'#f2c661'),0,.46+i*.118,0,m=>{m.rotation.x=Math.PI/2}));add(g,cyl(.3,.3,.5,32),mat('#dfa93f'),0,.66,0);add(g,ball(.12,3),mat('#e9b64a'),0,1.1,0,m=>{m.scale.y=.7});
 arch(g,.18,.2,.05,mat('#5b3420'),0,.42,.315);add(g,rbox(.3,.035,.12,.012),mat('#8a5a34'),0,.4,.37);
 for(let i=0;i<4;i++){const a=(i+ph)/4*TAU,b=new T.Group();b.position.set(Math.sin(a)*.66,.88+.16*Math.sin(a*2+.6),Math.cos(a)*.48);b.rotation.y=a+Math.PI/2;add(b,ball(.058,3),mat('#ffc93c'),0,0,0,m=>{m.scale.set(.9,.9,1.3)});for(const z of[-.028,.022])add(b,new T.TorusGeometry(.049,.012,8,20),mat('#2f2a33'),0,0,z);add(b,ball(.036,2),mat('#2f2a33'),0,.008,.075);for(const q of[-1,1])add(b,ball(.045,2),mat('#eaf7ff',{roughness:.2}),q*.05,.058,-.008,m=>{m.scale.set(1,.22,.65);m.rotation.z=q*.5});g.add(b)}
 tulip(g,-.44,.2,'#b57be0',.24);tulip(g,.46,.14,'#ff8fb0',.26);tulip(g,.36,.28,'#ffffff',.2);return g}
// Logs, stones and a flame that flickers, with a marshmallow over it.
function dCampfire(ph){const g=new T.Group();sd=8;add(g,cyl(.42,.46,.03,30),mat('#6b5a4c'),0,.012,0);for(let i=0;i<11;i++){const a=i/11*TAU;add(g,new T.DodecahedronGeometry(.105+.025*rnd(),1),mat(['#b9b4ac','#a8a39b','#cac5bc'][i%3]),Math.sin(a)*.47,.05,Math.cos(a)*.43,m=>{m.rotation.y=a*3;m.scale.y=.8})}
 for(let i=0;i<5;i++){const a=i/5*TAU+.3;add(g,cyl(.05,.058,.56,12),mat(i%2?'#8a5a34':'#7a4c2a'),Math.sin(a)*.15,.2,Math.cos(a)*.15,m=>{m.rotation.set(Math.cos(a)*-.72,0,Math.sin(a)*.72)})}
 const flame=(r,h,c,k,x,z,q)=>add(g,sheetG(30,18,(u,v)=>{const t=u*TAU,w=r*Math.pow(Math.sin(Math.PI*Math.pow(v*.94+.06,.62)),.9)*(1-v*.25),s=Math.sin(v*5-ph*TAU+q)*.09*v;return[x+Math.sin(t)*w+s,.14+h*v*(1+.09*Math.sin(ph*TAU+q)),z+Math.cos(t)*w+s*.3,c]}),new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:1,emissive:c,emissiveIntensity:k}),0,0,0,m=>{m.castShadow=false});
 flame(.25,.78,'#ff6a1f',.75,0,0,0);flame(.13,.5,'#ff8a2e',.75,-.17,.06,2.1);flame(.13,.46,'#ff8a2e',.75,.17,.05,4.1);flame(.17,.52,'#ffb52e',.9,0,.11,1.1);flame(.095,.32,'#ffe48a',1,0,.2,3);
 for(let i=0;i<4;i++){const t=((ph+i*.25)%1);add(g,ball(.02*(1-t*.6),2),glowy('#ffc23c'),.14*Math.sin(i*2.1+t*3),.75+t*.55,.05*Math.cos(i*3))}
 // Two log seats.
 for(const q of[-1,1]){add(g,lie2(.13,.62),mat('#9a6238'),q*.86,.12,.05,m=>{m.rotation.y=q*.35});for(const e of[-1,1])add(g,lie2(.108,.02),mat('#e6c08e'),q*.86+q*.107*e,.12,.05+e*.297,m=>{m.rotation.y=q*.35})}
 add(g,cyl(.01,.012,.72,6),mat('#7a5236'),.42,.5,.24,m=>{m.rotation.z=1.0});add(g,new T.CapsuleGeometry(.045,.05,6,14),mat('#fffaf0'),.13,.7,.24,m=>{m.rotation.z=1.0});return g}
// A stand with a striped roof, a big jug and lemons.
function dLemonade(){const g=new T.Group();add(g,rbox(1.3,.62,.5,.035),mat('#fff6e3'),0,0,0);for(let i=0;i<7;i++)add(g,rbox(.135,.56,.03,.012),mat(i%2?'#fff6e3':'#ffd257'),-.51+i*.17,.03,.255);add(g,rbox(1.46,.07,.66,.025),mat('#c98a4f'),0,.62,.02);
 for(const q of[-1,1]){add(g,cyl(.032,.036,1.72,12),mat('#fffaf0'),q*.62,.86,.2);add(g,cyl(.032,.036,1.9,12),mat('#fffaf0'),q*.62,.95,-.2)}
 // The awning, with round flaps.
 for(let i=0;i<8;i++){const c=i%2?'#fffaf0':'#ffc93c',x=-.7+(i+.5)*.175;add(g,box(.175,.03,.72),mat(c),x,1.78,.05,m=>{m.rotation.x=.3});add(g,cyl(.0875,.0875,.028,24),mat(c),x,1.655,.395,m=>{m.rotation.x=Math.PI/2});add(g,box(.175,.06,.028),mat(c),x,1.685,.395)}
 // A big lemon on top.
 const lemon=(p,x,y,z,r,rz=.3)=>{add(p,ball(r,3),mat('#ffdb3a',{roughness:.5}),x,y,z,m=>{m.scale.set(1.28,1,1);m.rotation.z=rz});for(const q of[-1,1])add(p,ball(r*.3,2),mat('#f5c81f'),x+q*Math.cos(rz)*r*1.24,y+q*Math.sin(rz)*r*1.24,z)};
 lemon(g,0,2.06,.1,.17,.2);for(const q of[-1,1])add(g,ball(.1,2),mat('#6cbb50'),q*.07,2.25,.08,m=>{m.scale.set(1.2,.3,.6);m.rotation.z=q*.5});
 add(g,cyl(.13,.15,.32,30),new T.MeshStandardMaterial({color:'#ffe676',roughness:.1,emissive:'#ffdb3a',emissiveIntensity:.2}),-.32,.85,.08);add(g,cyl(.145,.135,.05,30),mat('#eaf7ff',{roughness:.15}),-.32,1.02,.08);add(g,new T.TorusGeometry(.08,.02,10,24,Math.PI),mat('#eaf7ff',{roughness:.15}),-.47,.86,.08,m=>{m.rotation.z=Math.PI/2});
 for(const x of[.0,.16]){add(g,cyl(.06,.05,.14,20),mat('#ffe676',{roughness:.15}),x,.76,.16);add(g,cyl(.007,.007,.2,6),mat('#e2473a'),x+.02,.86,.16,m=>{m.rotation.z=-.25})}
 add(g,cyl(.17,.12,.1,24),mat('#a86f40'),.46,.74,.08);for(const[x,y,z]of[[.4,.81,.1],[.52,.81,.06],[.46,.82,.16],[.46,.9,.09]])lemon(g,x,y,z,.062,x*3);
 // The sign: three little tiles.
 for(let i=0;i<3;i++)add(g,rbox(.17,.17,.03,.02),mat('#fff1cf'),(i-1)*.2,.24,.29,m=>{m.rotation.z=(i-1)*-.08});for(let i=0;i<3;i++)lemon(g,(i-1)*.2,.325,.315,.045,.3);
 bush(g,-.82,.12,.7,'#58ab47','#ffd257');bush(g,.84,.1,.62,'#6cbb50','#ffffff');return g}
// A slide with steps up the back.
function dSlide(){const g=new T.Group(),bl=mat('#5aa9ee'),red=mat('#e2473a'),y=mat(SUNNY);
 for(const q of[-1,1]){for(const x of[-.72,-.36])add(g,cyl(.04,.045,x<-.5?1.55:1.55,12),bl,x,.77,q*.26);add(g,ball(.062,2),y,-.72,1.57,q*.26);add(g,ball(.062,2),y,-.36,1.57,q*.26);add(g,box(.36,.045,.045),bl,-.54,1.4,q*.26)}
 add(g,rbox(.46,.06,.6,.02),mat('#c98a4f'),-.54,1.0,0);
 for(const q of[-1,1])add(g,cyl(.034,.034,1.18,10),red,-.94,.56,q*.2,m=>{m.rotation.z=-.36});for(let i=0;i<5;i++)add(g,cyl(.026,.026,.4,10),y,-1.11+i*.078,.14+i*.205,0,m=>{m.rotation.x=Math.PI/2});
 // The chute: a smooth curve with rounded sides.
 const at=t=>[-.34+1.42*t,1.03-(.95*(t*t*(3-2*t)))*.98+.06*Math.max(0,t-.86)*5],prof=[[-.27,.17],[-.25,.05],[-.17,0],[.17,0],[.25,.05],[.27,.17]];
 add(g,sheetG(44,5,(u,v)=>{const[x,h]=at(u),p=prof[Math.round(v*5)];return[x,h+p[1],p[0],Math.abs(p[0])>.2?'#ffb52e':'#ffd257']}),sheetM({roughness:.35}),0,0,0);
 for(const q of[-1,1]){const pts=[];for(let i=0;i<=24;i++){const[x,h]=at(i/24);pts.push(V3(x,h+.175,q*.27))}add(g,new T.TubeGeometry(new T.CatmullRomCurve3(pts),50,.03,10),red,0,0,0)}
 for(const q of[-1,1])add(g,cyl(.03,.034,.5,10),bl,.36,.25,q*.2);
 // A little striped roof on top, and a flag.
 bigTop(g,-.54,1.58,0,.46,.36,'#e2473a',MILK,10,SUNNY);add(g,cyl(.3,.34,.03,28),mat('#f0d9a0'),1.16,.015,0,m=>{m.scale.z=.9});return g}
// A leafy tree with a house in it, a ladder and a swing.
function dTreehouse(){const g=new T.Group(),bark=mat('#8a5a34'),wd=mat('#d39a5c');
 add(g,new T.LatheGeometry([[.42,0],[.27,.12],[.21,.5],[.2,1.1],[.24,1.5],[.001,1.6]].map(p=>new T.Vector2(...p)),26),bark,-.1,0,-.1);for(const[a,r]of[[.4,.3],[2.3,.26],[4.2,.28]])add(g,new T.CapsuleGeometry(.07,.3,5,10),bark,-.1+Math.sin(a)*r,.06,-.1+Math.cos(a)*r,m=>{m.rotation.set(Math.cos(a)*1.15,0,-Math.sin(a)*1.15)});
 const crown=(n,seed,B,c)=>{for(const b of B)add(g,ball(1,3),leafCore(c),b[0],b[1],b[2],m=>{m.scale.setScalar(b[3]*.86)});add(g,leafGeo(n,()=>{const b=B[Math.floor(rnd()*B.length)],d=V3(rnd()-.5,rnd()-.5,rnd()-.5).normalize(),q=.86+.2*rnd();return[V3(b[0]+d.x*b[3]*q,b[1]+d.y*b[3]*q,b[2]+d.z*b[3]*q),d,.7+.6*c01((d.y+1)/2)]},.1,seed),leafMat(c),0,0,0)};
 crown(9000,61,[[-.1,2.62,-.42,.62],[-.72,2.3,-.42,.5],[.55,2.38,-.44,.5],[-.42,2.86,-.38,.42],[.28,2.88,-.4,.42],[-1.0,1.92,-.36,.34],[.88,1.98,-.38,.34]],'#6cbb46');
 // The house on its deck.
 add(g,rbox(1.62,.09,1.06,.03),mat('#b9794a'),0,1.2,.12);for(let i=0;i<9;i++)add(g,box(.012,.095,1.05),mat('#8a5a34'),-.72+i*.18,1.245,.125);for(const q of[-1,1])add(g,cyl(.035,.035,.85,8),bark,q*.42,.98,.36,m=>{m.rotation.set(-.35,0,q*.75)});
 add(g,rbox(.98,.62,.62,.03),wd,-.06,1.28,.0);for(let i=0;i<3;i++)add(g,box(.985,.012,.625),mat('#a9743f'),-.06,1.44+i*.155,.31-.31);
 add(g,gable(1.0,.42,.62),wd,-.06,1.9,0);for(const q of[-1,1])add(g,rbox(.8,.07,.86,.025),mat('#e2573f'),-.06+q*.285,2.1,.02,m=>{m.rotation.z=-q*.7});
 door(g,-.28,1.28,.31,'#4f8fd1',.27,.42);win(g,.18,1.42,.31,.22,.22);add(g,cyl(.085,.085,.05,24),glow,-.06,2.08,.34,lie);
 for(let i=0;i<10;i++){const x=-.76+i*.169;if(i==4||i==5)continue;add(g,cyl(.022,.022,.3,8),mat('#fffaf0'),x,1.38,.62)}for(const[a,b]of[[-.76,-.25],[.25,.76]])add(g,rbox(b-a+.05,.045,.05,.015),mat('#fffaf0'),(a+b)/2,1.51,.62);
 // The ladder leans on the gap, a tyre swing hangs beside it.
 for(const q of[-1,1])add(g,cyl(.028,.028,1.36,8),mat('#c98a4f'),q*.15,.62,.8,m=>{m.rotation.x=-.24});for(let i=0;i<6;i++)add(g,cyl(.022,.022,.3,8),mat('#c98a4f'),0,.12+i*.2,.92-i*.049,m=>{m.rotation.z=Math.PI/2});
 add(g,cyl(.012,.012,.62,6),mat('#e9dcc2'),.66,.88,.42);add(g,new T.TorusGeometry(.15,.058,12,28),mat('#3f4a5c'),.66,.42,.42,m=>{m.rotation.y=.35});
 bush(g,-.62,.42,.8,'#58ab47','#ff8fb0');for(const[x,c]of[[-.36,'#ffd257'],[.4,'#ffffff'],[.9,'#ff8fb0']])tulip(g,x,.75+.05*x,c,.2);return g}
// A rainbow between two clouds, with stars on it.
function dRainbow(){const g=new T.Group();['#f2525a','#ff9b3c','#ffd94a','#6cc95a','#4fa9f0','#a57be6'].forEach((c,i)=>add(g,new T.TorusGeometry(1.3-i*.115,.062,16,70,Math.PI),mat(c,{roughness:.45,emissive:c,emissiveIntensity:.12}),0,.18,0));
 const puff=(x)=>{for(const[a,b,z,r]of[[0,.2,.05,.27],[-.24,.15,.08,.2],[.24,.15,.08,.2],[-.1,.12,.2,.17],[.13,.13,.2,.17],[-.38,.1,.04,.12],[.38,.1,.04,.12]])add(g,ball(r,4),mat('#ffffff',{roughness:.9,emissive:'#dcd8ff',emissiveIntensity:.16}),x+a,b,z)};puff(-1.01);puff(1.01);
 const star=(x,y,z,s,r)=>{const k=new T.Shape();for(let i=0;i<10;i++){const a=i/10*TAU+Math.PI/2,q=i%2?s*.48:s;k[i?'lineTo':'moveTo'](Math.cos(a)*q,Math.sin(a)*q)}k.closePath();add(g,new T.ExtrudeGeometry(k,{depth:.04,bevelEnabled:true,bevelSize:.025,bevelThickness:.025,bevelSegments:4}),mat('#ffd24a',{roughness:.35,emissive:'#ffb52e',emissiveIntensity:.35}),x,y,z,m=>{m.rotation.z=r})};
 star(-.98,.42,.32,.13,.2);star(1.04,.4,.32,.11,-.25);star(0,1.56,.06,.15,0);return g}
// The gold packs of the shop's Get gold page (gold_screen.dart): a few coins, a
// bag of them and a chest. Not for the grass: they only use this sheet.
const goldM=(c='#ffc93c')=>mat(c,{roughness:.28,metalness:.35,emissive:'#ff9d1e',emissiveIntensity:.16});
function coin(r=.2){const g=new T.Group(),t=r*.3;add(g,new T.CylinderGeometry(r,r,t,48),goldM(),0,0,0);
 for(const q of[-1,1]){add(g,new T.TorusGeometry(r*.9,r*.09,12,48),goldM('#ffd85e'),0,q*t*.5,0,m=>{m.rotation.x=Math.PI/2});
  const s=new T.Shape();for(let i=0;i<10;i++){const a=i/10*TAU+Math.PI/2,k=(i%2?.3:.6)*r;s[i?'lineTo':'moveTo'](Math.cos(a)*k,Math.sin(a)*k)}s.closePath();
  add(g,new T.ExtrudeGeometry(s,{depth:r*.05,bevelEnabled:true,bevelSize:r*.03,bevelThickness:r*.03,bevelSegments:3}),goldM('#fff0a8'),0,q*t*.5,0,m=>{m.rotation.x=-q*Math.PI/2})}
 return g}
const lay=(g,x,y,z,rx=0,rz=0,r=.2)=>{const c=coin(r);c.position.set(x,y,z);c.rotation.set(rx,x*3,rz);g.add(c)};
function dGold0(){const g=new T.Group();for(let i=0;i<4;i++)lay(g,-.3+.02*(i%2),.04+i*.066,-.05,0,0,.23);for(let i=0;i<2;i++)lay(g,.24-.02*i,.04+i*.066,-.12,0,0,.23);
 lay(g,.0,.05,.28,.05,0,.23);lay(g,.5,.2,.12,1.15,-.35,.23);const o=new T.Group();g.position.x=-.11;o.add(g);return o}
function dGold1(){const g=new T.Group(),c='#b9743a',cloth=mat(c,{roughness:.95,side:2});
 add(g,sheetG(96,40,(u,v)=>{const a=u*TAU,y=v*1.12,b=Math.sin(Math.min(1,v/.62)*Math.PI*.5),r=(v<.62?.3+.32*Math.sin(Math.min(1,v/.3)*Math.PI/2)-.07*Math.max(0,v-.3)/.32:.55-.22*Math.sin((v-.62)/.2*Math.PI/2)*(v<.82?1:0)-(v>=.82?.22-.22*(v-.82)/.18:0)),w=1+.045*Math.sin(a*9)*(v>.45?1:v/.45);return[Math.sin(a)*r*w,y*(.92),Math.cos(a)*r*w*.86,sh(c,v>.8?.08:-.04+.1*Math.sin(a*9))]}),sheetM(),0,0,0,m=>{m.material=m.material.clone();m.material.side=2});
 add(g,new T.TorusGeometry(.34,.04,12,48),mat('#ffd257',{roughness:.5}),0,.84,0,m=>{m.rotation.x=Math.PI/2;m.scale.y=.86});
 sd=9;for(let i=0;i<13;i++){const a=i*2.4,k=Math.sqrt(i/13)*.36;lay(g,Math.sin(a)*k,1.02+.13*(1-k*2)+.02*(i%3),Math.cos(a)*k*.86,.5*Math.cos(a)+.2,-.6*Math.sin(a),.19)}
 const s=coin(.21);s.position.set(0,.47,.5);s.rotation.x=Math.PI/2-.12;g.add(s);
 lay(g,.62,.05,.3,.02,0,.21);lay(g,.68,.11,.26,.12,.1,.21);lay(g,-.62,.05,.34,0,0,.21);return g}
function dGold2(){const g=new T.Group(),w=mat('#9a5c30'),d=mat('#7a4622'),b=goldM('#f2bd3a');add(g,rbox(1.7,.72,1.0,.05),w,0,0,0);for(const y of[.24,.48])add(g,box(1.71,.018,1.01),d,0,y,0);add(g,rbox(1.76,.1,1.06,.03),b,0,.66,0);
 for(const x of[-.62,.62])add(g,rbox(.16,.72,1.05,.02),b,x,0,0);add(g,rbox(.3,.32,.1,.04),b,0,.42,.52);add(g,ball(.05),mat('#4a3420'),0,.6,.58);
 // The lid stands open behind.
 const l=new T.Group();l.position.set(0,.7,-.5);l.rotation.x=-.22;add(l,rbox(1.7,.86,.3,.12),w,0,0,-.1);add(l,rbox(1.42,.68,.04,.08),mat('#4e2a10'),0,.08,.055);for(const x of[-.62,.62])add(l,rbox(.16,.9,.34,.1),b,x,0,-.1);add(l,rbox(1.76,.09,.34,.04),b,0,.8,-.1);g.add(l);
 sd=3;for(let i=0;i<60;i++){const a=i*2.4,k=Math.sqrt(i/60);lay(g,Math.sin(a)*k*.68,.74+.36*(1-k*k)+.05*rnd(),Math.cos(a)*k*.38,.7*(rnd()-.3),.8*(rnd()-.5),.19)}
 lay(g,-1.0,.05,.5,0,0,.21);lay(g,-.94,.11,.46,.1,.1,.21);lay(g,1.02,.05,.44,0,0,.21);lay(g,.78,.05,.74,0,0,.21);lay(g,-.55,.2,.68,1.2,.3,.21);return g}
// Name, model, size against a villager, and the picture's width, height and foot (in units), frames.
const DECOR=[['flowers',dFlowers,.9,2.6,1.8,.6],['mailbox',dMailbox,.8,2.2,2,.5],['lamp',dLamp,.86,2.4,2.4,.5],['snowman',dSnowman,.72,2.2,2.2,.5],['bench',dBench,.86,2.6,1.7,.5],['picnic',dPicnic,.9,3,1.7,.8],['topiary',dTopiary,.86,2.2,2.4,.5],['seesaw',dSeesaw,.72,3,1.7,.6],
 ['pond',dPond,.84,3.4,1.9,.9,8],['fountain',dFountain,.84,3.6,3.2,1,6],['bandstand',dBandstand,.86,4.4,3.7,1.3],['carousel',dCarousel,.86,4.6,4,1.4,12],
 ['gnome',dGnome,.6,2,1.8,.5],['pinwheel',dPinwheel,.78,2.2,2.2,.5,6],['beehive',dBeehive,.8,2.4,2,.6,8],['campfire',dCampfire,.8,3.2,2,.8,6],['lemonade',dLemonade,.84,3.8,2.9,.6],['slide',dSlide,.86,4.4,2.7,.6],['treehouse',dTreehouse,.95,5.8,4.2,1.1],['rainbow',dRainbow,.9,4.6,2.4,.7],['gold0',dGold0,1.3,3,1.5,.7],['gold1',dGold1,1.05,3.4,2.2,.8],['gold2',dGold2,.9,5,2.7,.9]];
async function decorShots(){gp.visible=true;for(const l of[lamp1,lamp2]){Object.assign(l.shadow.camera,{left:-6,right:6,top:7,bottom:-6});l.shadow.mapSize.set(1536,1536);l.shadow.camera.updateProjectionMatrix()}for(const[n,f,s,w,h,foot,fr]of DECOR)for(let i=0;i<(fr??1);i++){const o=enliven(f(i/(fr??1)));o.scale.multiplyScalar(s);S.add(o);await shot('d_'+n+(fr?'_'+i:''),w,h,foot);S.remove(o)}}
// A few more poses for the villagers, packed on the same sheet: sitting on a
// bench (and from behind, to look at the stars), dancing, and hand in hand.
async function morePoses(){SAMPLES=24;gp.visible=false;const p=folk(),v=new T.Vector3(),cam=new T.OrthographicCamera(-1,1,1,-1,.1,60);cam.position.set(0,Math.sin(EL)*20,Math.cos(EL)*20);cam.lookAt(0,0,0);cam.updateMatrixWorld();
 const where=o=>{p.g.updateMatrixWorld(true);o.getWorldPosition(v);v.project(cam);return[+(v.x).toFixed(4),+(v.y).toFixed(4)]},pose={},put=(n,ry,f)=>{pose[n]={ry,f}};
 const sit=(kick,arms)=>{p.legs.forEach((l,k)=>{l.rotation.x=-1.35+kick*(k?1:-1);l.position.z=.04});p.arms.forEach((a,k)=>{a.rotation.x=arms;a.rotation.z=(k?1:-1)*.28})};
 for(const i of[0,1,2])put('rest_f'+i,0,()=>sit((i-1)*.22,-.35));
 put('rest_b0',180*D,()=>{sit(0,.5);p.body.rotation.x=-.16});
 for(let i=0;i<8;i++)put('dance_f'+i,0,()=>{const t=i/8*TAU,s=Math.sin(t);p.body.rotation.z=-.2*s;p.body.position.x=.03*s;p.arms.forEach((a,k)=>{const up=.5+.5*(k?s:-s);a.rotation.z=(k?1:-1)*(.7+1.9*up);a.rotation.x=-.2});p.legs.forEach((l,k)=>{const up=Math.max(0,k?-s:s);l.rotation.z=(k?1:-1)*(.12+.45*up);l.position.y+=.05*up})});
 for(let i=0;i<4;i++)put('pair_q'+i,42*D,()=>{const s=Math.sin(i/4*TAU);p.body.rotation.z=.1*s;p.arms.forEach((a,k)=>{a.rotation.x=-1.45-.14*s;a.rotation.z=(k?-1:1)*.1});p.legs.forEach((l,k)=>{const up=Math.max(0,k?s:-s);l.rotation.x=.55*up;l.position.y+=.03*up})});
 for(const[n,{ry,f}]of Object.entries(pose)){reset(p);const ys=p.legs.map(l=>l.position.y);p.g.rotation.y=ry;p.g.position.set(0,0,0);f();p.head.visible=false;const at={head:where(p.head),hand:where(p.hands[1])};
  for(const l of['all','pants','skin','plain']){look(p.g,l);p.head.visible=false;await shot(`d_p_${n}_${l}`,1.5,1.6,.35,l=='all'?at:{})}p.legs.forEach((l,k)=>{l.position.y=ys[k];l.position.z=0;l.rotation.z=0});p.body.position.x=0;p.body.rotation.z=0}}
