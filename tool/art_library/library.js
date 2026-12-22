// Spare art in the game's toy look (2026-12-21): props we may use later, not
// in the app yet. Pasted after the helpers of tool/globe_art/sprites.html by
// make_library.py; each prop is drawn in its own 384 px cell, in the order of
// PROPS (make_library.py names the files).
{
const TAU=Math.PI*2;sd=21;
const cream='#fff3df',ink='#2a1c12',wood='#8a5a34',woodL='#c08a52';
const shine=mat('#ffffff',{emissive:'#ffffff',emissiveIntensity:.6});
// Two cute eyes looking out of the front (+z) at height y, sitting on a surface r away.
function eyes(g,y,z,gap=.09,r=.045){const e=mat(ink,{roughness:.3});for(const x of[-gap,gap]){add(g,new T.SphereGeometry(r,16,12),e,x,y,z);add(g,new T.SphereGeometry(r*.33,8,6),shine,x+r*.3,y+r*.4,z+r*.85)}}
function cheeks(g,y,z,gap=.16,c='#ff9e9e'){for(const x of[-gap,gap])add(g,new T.SphereGeometry(.035,10,8),mat(c),x,y,z,m=>m.scale.set(1.2,.6,.4))}
function water(g,r=1,c='#62c6f0'){add(g,new T.CylinderGeometry(r,r*1.04,.08,48),mat(c,{roughness:.35}),0,.0,0);for(let i=0;i<6;i++){const a=i/6*TAU+.3;add(g,new T.TorusGeometry(.12+rnd()*.08,.012,6,24),mat('#e8f7ff'),Math.cos(a)*r*.7,.045,Math.sin(a)*r*.6,m=>m.rotation.x=Math.PI/2)}}

const PROPS=[
// ── sea friends (spec-20 waits for them) ──
['inky',()=>{const g=new T.Group();water(g,.95);const b=mat('#b57be0',{roughness:.45});
 add(g,new T.SphereGeometry(.42,32,24),b,0,.55,0,m=>m.scale.set(1,1.12,1));
 for(let i=0;i<8;i++){const a=i/8*TAU,c=new T.TorusGeometry(.17,.07,10,20,Math.PI*1.2);add(g,c,b,Math.cos(a)*.42,.14,Math.sin(a)*.42,m=>{m.rotation.y=-a;m.rotation.x=Math.PI/2})}
 for(let i=0;i<5;i++)add(g,new T.SphereGeometry(.05,10,8),mat('#d7b0f2'),(rnd()-.5)*.5,.7+rnd()*.25,.3+rnd()*.1);
 eyes(g,.62,.37,.13,.07);cheeks(g,.5,.38,.22);add(g,new T.TorusGeometry(.07,.018,8,16,Math.PI),mat(ink),0,.5,.41,m=>m.rotation.z=Math.PI);return g}],
['gulp',()=>{const g=new T.Group();water(g,1.05);const w=whale(1);w.position.y=.15;w.rotation.y=.5;g.add(w);
 for(let i=0;i<7;i++){const a=i/7*TAU;add(g,new T.SphereGeometry(.07+rnd()*.04,10,8),mat('#bfe8ff',{roughness:.2}),Math.cos(a)*.16,1.15+rnd()*.15,Math.sin(a)*.16-.2)}
 add(g,new T.CylinderGeometry(.05,.09,.45,10),mat('#bfe8ff',{roughness:.2}),0,.92,-.2);return g}],
['nessa',()=>{const g=new T.Group();water(g,1.05,'#4aa6d6');const s=mat('#3fae8c',{roughness:.5}),sp=mat('#f6c443');
 for(const[x,r]of[[-.55,.2],[-.15,.24],[.25,.2]]){add(g,new T.TorusGeometry(r,.11,14,30,Math.PI),s,x,0,0);add(g,new T.ConeGeometry(.06,.14,8),sp,x,r+.13,0)}
 add(g,new T.CylinderGeometry(.11,.12,.75,16),s,.62,.38,0,m=>m.rotation.z=-.15);
 const hd=new T.Group();add(hd,new T.SphereGeometry(.2,24,18),s,0,0,0,m=>m.scale.set(1.1,.9,1.1));eyes(hd,.06,.19,.08,.05);cheeks(hd,-.04,.2,.13);
 for(const x of[-.08,.08])add(hd,new T.ConeGeometry(.04,.12,8),sp,x,.2,0);hd.position.set(.68,.82,.04);g.add(hd);return g}],
['bottle_crab',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.9,.95,.08,40),mat('#f3dea6'),0,0,0);const c=mat('#f2836b',{roughness:.5});
 add(g,new T.SphereGeometry(.32,28,18),c,0,.26,0,m=>m.scale.set(1.25,.62,1));
 for(const x of[-.12,.12]){add(g,new T.CylinderGeometry(.025,.025,.2,8),c,x,.48,.12);add(g,new T.SphereGeometry(.06,14,10),mat('#ffffff'),x,.6,.13);add(g,new T.SphereGeometry(.03,10,8),mat(ink),x,.61,.18)}
 for(const s of[-1,1]){for(let i=0;i<3;i++)add(g,new T.CylinderGeometry(.025,.02,.28,8),c,s*(.38+i*.03),.12,-.1+i*.12,m=>m.rotation.z=s*1.1);
  add(g,new T.SphereGeometry(.12,16,12),c,s*.5,.36,.22,m=>m.scale.set(1,.75,.8))}
 const b=new T.Group();add(b,new T.CylinderGeometry(.13,.13,.42,20),mat('#9fd9c2',{roughness:.15,transparent:true,opacity:.8}),0,0,0);add(b,new T.CylinderGeometry(.05,.07,.14,14),mat('#9fd9c2',{roughness:.15}),0,.27,0);add(b,new T.CylinderGeometry(.05,.05,.08,12),mat(woodL),0,.37,0);
 add(b,new T.CylinderGeometry(.06,.06,.25,12),mat('#fff6dd'),0,0,0,m=>m.rotation.z=Math.PI/2);b.position.set(.05,.62,.3);b.rotation.z=-1.1;g.add(b);return g}],
['message_bottle',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.85,.9,.08,40),mat('#f3dea6'),0,0,0);const b=new T.Group();
 add(b,new T.CylinderGeometry(.22,.22,.75,24),mat('#9fd9c2',{roughness:.1,transparent:true,opacity:.75}),0,0,0);add(b,new T.CylinderGeometry(.08,.12,.22,18),mat('#9fd9c2',{roughness:.1,transparent:true,opacity:.8}),0,.47,0);add(b,new T.CylinderGeometry(.085,.08,.12,16),mat(woodL),0,.62,0);
 add(b,new T.CylinderGeometry(.11,.11,.5,16),mat('#fff6dd'),0,0,0);add(b,new T.TorusGeometry(.115,.015,6,20),mat('#e2573f'),0,0,0,m=>m.rotation.x=Math.PI/2);
 b.rotation.z=Math.PI/2.4;b.position.y=.28;g.add(b);for(let i=0;i<3;i++)add(g,new T.SphereGeometry(.07,10,8),mat(['#f7c5d8','#fff3df','#ffd8a8'][i]),-.5+i*.18,.07,.4,m=>m.scale.y=.5);return g}],
// ── treasures and quests ──
['treasure_chest',()=>{const g=new T.Group();const w=mat('#9c5a2e'),gd=mat('#f6c443',{metalness:.4,roughness:.35});
 add(g,rbox(1,.5,.62,.04),w,0,0,0);for(const x of[-.38,.38])add(g,box(.08,.52,.64),gd,x,.26,0);
 const lid=new T.Group();add(lid,new T.CylinderGeometry(.31,.31,1,24,1,false,0,Math.PI),w,0,0,0,m=>{m.rotation.z=Math.PI/2});lid.position.set(0,.5,-.31);lid.rotation.x=-1.0;g.add(lid);
 for(let i=0;i<14;i++)add(g,new T.CylinderGeometry(.08,.08,.025,16),gd,(rnd()-.5)*.75,.5+rnd()*.12,(rnd()-.5)*.4,m=>{m.rotation.x=rnd()-.5;m.rotation.z=rnd()-.5});
 add(g,new T.OctahedronGeometry(.1),mat('#7fd6ff',{roughness:.1,emissive:'#3fa9e0',emissiveIntensity:.4}),.2,.66,0);add(g,new T.OctahedronGeometry(.08),mat('#ff7a9a',{roughness:.1,emissive:'#e0406a',emissiveIntensity:.4}),-.18,.64,.08);
 add(g,box(.14,.16,.05),gd,0,.4,.33);return g}],
['golden_key',()=>{const g=new T.Group();const gd=mat('#f6c443',{metalness:.5,roughness:.3});
 add(g,new T.TorusGeometry(.26,.08,16,36),gd,-.45,.55,0);add(g,new T.CylinderGeometry(.06,.06,.95,16),gd,.15,.55,0,m=>m.rotation.z=Math.PI/2);
 for(const[x,h]of[[.45,.2],[.3,.14]])add(g,box(.08,h,.1),gd,x,.55-h/2-.04,0);add(g,new T.OctahedronGeometry(.09),mat('#e2573f',{roughness:.2}),-.45,.55,.06);
 g.rotation.x=.25;g.rotation.y=-.3;return g}],
['mailbox',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.05,.06,.8,10),mat(wood),0,.4,0);
 const b=new T.Group();add(b,rbox(.4,.32,.62,.05),mat('#e2573f'),0,0,0);add(b,new T.CylinderGeometry(.2,.2,.62,24,1,false,0,Math.PI),mat('#e2573f'),0,.32,0,m=>m.rotation.x=Math.PI/2);b.rotation.y=Math.PI/2;b.position.y=.8;g.add(b);
 add(g,box(.04,.3,.04),mat('#f6c443'),.24,1.05,.1);add(g,box(.04,.12,.18),mat('#f6c443'),.24,1.18,.17);
 add(g,box(.42,.26,.02),mat('#fff6dd'),-.05,1.0,.36,m=>m.rotation.z=.15);add(g,new T.CircleGeometry(.04,12),mat('#e2573f'),-.05,1.0,.372);return g}],
['signpost',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.06,.07,1.4,10),mat(wood),0,.7,0);
 for(const[y,a,c]of[[1.2,.2,'#6cbf4b'],[.95,-.3,'#4f8fd1'],[.7,.5,'#b48a5a']]){const s=new T.Group();add(s,box(.7,.17,.05),mat(c),.3,0,0);add(s,new T.ConeGeometry(.12,.17,3),mat(c),.7,0,0,m=>{m.rotation.z=-Math.PI/2;m.scale.z=.3});s.position.y=y;s.rotation.y=a;g.add(s)}
 add(g,new T.SphereGeometry(.08,12,10),mat('#f6c443'),0,1.42,0);return g}],
['map_scroll',()=>{const g=new T.Group();const p=new T.PlaneGeometry(1.2,.85,12,1),q=p.attributes.position;for(let i=0;i<q.count;i++)q.setZ(i,Math.sin(q.getX(i)*3)*.04);p.computeVertexNormals();
 const c=document.createElement('canvas');c.width=512;c.height=360;const x=c.getContext('2d');x.fillStyle='#fbefd0';x.fillRect(0,0,512,360);x.fillStyle='#8fd0ef';x.beginPath();x.ellipse(256,180,230,160,0,0,TAU);x.fill();
 x.fillStyle='#93d36c';x.beginPath();x.ellipse(256,190,170,120,0,0,TAU);x.fill();x.fillStyle='#5aa64a';x.beginPath();x.ellipse(256,180,110,80,0,0,TAU);x.fill();x.fillStyle='#dfe0e8';x.beginPath();x.ellipse(256,165,55,40,0,0,TAU);x.fill();
 x.strokeStyle='#e2573f';x.lineWidth=7;x.setLineDash([14,12]);x.beginPath();x.moveTo(150,290);x.quadraticCurveTo(210,220,256,165);x.stroke();x.fillStyle='#e2573f';x.font='bold 60px sans-serif';x.fillText('✕',232,185);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;add(g,p,new T.MeshStandardMaterial({map:t,roughness:.9,side:2}),0,.06,0,m=>m.rotation.x=-Math.PI/2);
 for(const s of[-1,1])add(g,new T.CylinderGeometry(.07,.07,.95,16),mat(woodL),s*.62,.07,0,m=>m.rotation.x=Math.PI/2);return g}],
['lore_stone',()=>{const g=new T.Group();add(g,new T.DodecahedronGeometry(.5,1),mat('#9b90a8'),0,.45,0,m=>m.scale.set(.9,1.3,.6));
 const c=document.createElement('canvas');c.width=256;c.height=256;const x=c.getContext('2d');x.fillStyle='#9b90a8';x.fillRect(0,0,256,256);x.fillStyle='#ffe28a';x.font='bold 140px serif';x.textAlign='center';x.fillText('?',128,180);
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;add(g,new T.CircleGeometry(.24,24),new T.MeshStandardMaterial({map:t,emissive:'#ffcf4a',emissiveMap:t,emissiveIntensity:.5}),0,.55,.31);
 for(let i=0;i<5;i++)add(g,new T.SphereGeometry(.06,10,8),mat('#6cbf4b'),Math.cos(i)*.45,.04,Math.sin(i)*.3+.1,m=>m.scale.y=.5);return g}],
['trophy',()=>{const g=new T.Group();const gd=mat('#f6c443',{metalness:.5,roughness:.3});add(g,rbox(.6,.18,.6,.04),mat(wood),0,0,0);
 add(g,new T.CylinderGeometry(.1,.16,.3,20),gd,0,.33,0);add(g,new T.SphereGeometry(.38,32,20,0,TAU,Math.PI/2,Math.PI/2),gd,0,.86,0,m=>m.scale.y=1.3);add(g,new T.CylinderGeometry(.38,.38,.06,32),gd,0,.86,0);
 for(const s of[-1,1])add(g,new T.TorusGeometry(.17,.04,10,20,Math.PI*1.3),gd,s*.42,.68,0,m=>m.rotation.z=s>0?-1:Math.PI-(-1)+Math.PI);
 add(g,new T.OctahedronGeometry(.1),mat('#ffffff',{emissive:'#fff3b0',emissiveIntensity:.6}),0,1.15,0);return g}],
['medal',()=>{const g=new T.Group();for(const s of[-1,1])add(g,box(.16,.7,.03),mat(s<0?'#e2573f':'#4f8fd1'),s*.1,.95,0,m=>m.rotation.z=s*.25);
 add(g,new T.CylinderGeometry(.36,.36,.08,40),mat('#f6c443',{metalness:.5,roughness:.3}),0,.45,0,m=>m.rotation.x=Math.PI/2);
 const st=new T.Shape();for(let i=0;i<10;i++){const r=i%2?.11:.25,a=i/10*TAU+Math.PI/2;i?st.lineTo(Math.cos(a)*r,Math.sin(a)*r):st.moveTo(Math.cos(a)*r,Math.sin(a)*r)}
 add(g,new T.ExtrudeGeometry(st,{depth:.04,bevelEnabled:false}),mat('#fff3b0',{emissive:'#f6c443',emissiveIntensity:.3}),0,.45,.04);return g}],
['present',()=>{const g=new T.Group();add(g,rbox(.8,.62,.8,.05),mat('#4fa84a'),0,0,0);add(g,rbox(.88,.18,.88,.04),mat('#5bbd55'),0,.6,0);
 const r=mat('#f6c443');add(g,box(.14,.8,.84),r,0,.4,0);add(g,box(.84,.8,.14),r,0,.4,0);
 for(const s of[-1,1])add(g,new T.TorusGeometry(.15,.05,10,24),r,s*.13,.86,0,m=>{m.rotation.y=Math.PI/2;m.scale.set(1,.8,1.6)});add(g,new T.SphereGeometry(.07,12,10),r,0,.82,0);return g}],
['letter_stack',()=>{const g=new T.Group();[['W','#fff3df',-.81,0,0,-.05],['O','#fff3df',-.27,0,0,.03],['R','#fff3df',.27,0,0,-.04],['D','#ffd66b',.81,.32,.05,.18]].forEach(([ch,bg,x,y,z,r])=>{const t=tile(ch,bg,.4);t.scale.setScalar(.5);t.position.set(x,y,z);t.rotation.y=r-.5;t.rotation.z=y?-.2:0;g.add(t)});g.rotation.y=.5;return g}],
// ── seasons and weather ──
['snowman',()=>{const g=new T.Group();const s=mat('#f8fbff',{roughness:.7});add(g,new T.SphereGeometry(.42,28,20),s,0,.38,0);add(g,new T.SphereGeometry(.3,28,20),s,0,.92,0);add(g,new T.SphereGeometry(.21,28,20),s,0,1.32,0);
 eyes(g,1.38,.19,.07,.035);add(g,new T.ConeGeometry(.04,.22,12),mat('#f0862a'),0,1.31,.27,m=>m.rotation.x=Math.PI/2);
 add(g,new T.TorusGeometry(.22,.06,10,24),mat('#e2573f'),0,1.13,0,m=>m.rotation.x=Math.PI/2);add(g,box(.1,.3,.05),mat('#e2573f'),.12,.98,.22,m=>m.rotation.z=.2);
 add(g,new T.CylinderGeometry(.15,.15,.22,20),mat('#3a3550'),0,1.6,0);add(g,new T.CylinderGeometry(.24,.24,.03,24),mat('#3a3550'),0,1.5,0);
 for(const y of[.85,.98])add(g,new T.SphereGeometry(.035,10,8),mat(ink),0,y,.29);for(const s of[-1,1])add(g,new T.CylinderGeometry(.02,.025,.55,6),mat(wood),s*.42,1.0,0,m=>m.rotation.z=s*-1);return g}],
['pumpkin',()=>{const g=new T.Group();for(let i=0;i<8;i++){const a=i/8*TAU;add(g,new T.SphereGeometry(.28,20,16),mat('#f0862a'),Math.cos(a)*.18,.3,Math.sin(a)*.18,m=>m.scale.set(.75,1,.75))}
 add(g,new T.CylinderGeometry(.05,.07,.22,10),mat('#5b8a2e'),0,.6,0,m=>m.rotation.z=.2);add(g,new T.SphereGeometry(.12,12,8),mat('#6cbf4b'),.12,.6,0,m=>m.scale.set(1.4,.3,.9));
 const p2=new T.Group();for(let i=0;i<8;i++){const a=i/8*TAU;add(p2,new T.SphereGeometry(.16,16,12),mat('#f6a640'),Math.cos(a)*.1,.17,Math.sin(a)*.1,m=>m.scale.set(.75,1,.75))}p2.position.set(.55,0,.25);g.add(p2);return g}],
['autumn_tree',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.08,.12,.7,10),mat(wood),0,.35,0);
 for(const[x,y,z,r,c]of[[0,.95,0,.42,'#f0862a'],[.3,.8,.1,.3,'#e2573f'],[-.3,.82,.05,.32,'#f6c443'],[.05,1.25,-.05,.3,'#f0a63c'],[-.1,.85,.3,.25,'#e2573f']])add(g,new T.IcosahedronGeometry(r,1),mat(c),x,y,z);
 for(let i=0;i<9;i++)add(g,new T.SphereGeometry(.06,8,6),mat(['#f0862a','#e2573f','#f6c443'][i%3]),(rnd()-.5)*1.2,.03,(rnd()-.5)*.9,m=>m.scale.y=.25);return g}],
['rainbow',()=>{const g=new T.Group();['#e2573f','#f0a63c','#f6c443','#6cbf4b','#4f8fd1','#9a6bd0'].forEach((c,i)=>add(g,new T.TorusGeometry(.9-i*.09,.05,10,48,Math.PI),mat(c,{emissive:c,emissiveIntensity:.15}),0,.1,0));
 for(const s of[-1,1]){const c=single(1);c.scale.setScalar(.38);c.position.set(s*.68,-.05,.1);g.add(c)}return g}],
['mushroom_house',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.32,.38,.7,24),mat('#fff3df'),0,.35,0);add(g,new T.SphereGeometry(.62,32,20,0,TAU,0,Math.PI/2),mat('#e2573f'),0,.66,0,m=>m.scale.y=.75);
 for(let i=0;i<7;i++){const a=rnd()*TAU,h=.25+rnd()*.5;add(g,new T.SphereGeometry(.07,10,8),mat('#ffffff'),Math.cos(a)*.6*Math.sqrt(1-h*h),.66+h*.42,Math.sin(a)*.6*Math.sqrt(1-h*h),m=>m.scale.y=.5)}
 add(g,rbox(.2,.32,.04,.08),mat(wood),0,.16,.36);add(g,new T.CircleGeometry(.08,16),mat('#ffe28a',{emissive:'#ffc23d',emissiveIntensity:.8}),.18,.45,.35);return g}],
['cherry_blossom',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.07,.12,.8,10),mat('#6b4a2b'),0,.4,0);
 for(const[x,y,z,r]of[[0,1.0,0,.42],[.32,.88,.1,.3],[-.32,.9,.05,.32],[.05,1.3,-.05,.3],[-.08,.92,.32,.26]])add(g,new T.IcosahedronGeometry(r,1),mat(rnd()<.5?'#f7c5d8':'#f4b3cc'),x,y,z);
 for(let i=0;i<12;i++)add(g,new T.SphereGeometry(.04,8,6),mat('#f7c5d8'),(rnd()-.5)*1.3,.03,(rnd()-.5)*1,m=>m.scale.y=.3);return g}],
// ── animals that could live in the regions ──
['fox',()=>{const g=new T.Group();const o=mat('#f0862a'),w=mat('#fff3df');add(g,new T.SphereGeometry(.3,24,18),o,0,.32,-.05,m=>m.scale.set(.9,.85,1.25));
 add(g,new T.SphereGeometry(.25,24,18),o,0,.68,.22);add(g,new T.SphereGeometry(.16,18,14),w,0,.6,.38,m=>m.scale.set(1,.7,.8));add(g,new T.SphereGeometry(.035,10,8),mat(ink),0,.64,.5);
 for(const s of[-1,1])add(g,new T.ConeGeometry(.09,.22,12),o,s*.13,.95,.2,m=>m.rotation.z=-s*.25);eyes(g,.74,.42,.09,.035);
 add(g,new T.SphereGeometry(.17,18,14),o,0,.4,-.45,m=>{m.scale.set(.8,.8,1.8);m.rotation.x=-.6});add(g,new T.SphereGeometry(.1,14,10),w,0,.5,-.6,m=>m.scale.set(1,1,1.3));
 for(const[x,z]of[[-.13,.12],[.13,.12],[-.13,-.2],[.13,-.2]])add(g,new T.CylinderGeometry(.05,.05,.18,8),mat('#5a3a22'),x,.08,z);return g}],
['rabbit',()=>{const g=new T.Group();const f=mat('#f4ece0'),p=mat('#f7c5d8');add(g,new T.SphereGeometry(.3,24,18),f,0,.3,0,m=>m.scale.set(1,.95,1.15));add(g,new T.SphereGeometry(.22,24,18),f,0,.66,.15);
 for(const s of[-1,1]){add(g,new T.SphereGeometry(.07,14,10),f,s*.08,1.0,.1,m=>m.scale.set(.8,3,.6));add(g,new T.SphereGeometry(.045,12,8),p,s*.08,1.0,.14,m=>m.scale.set(.7,2.4,.3))}
 eyes(g,.7,.34,.08,.035);add(g,new T.SphereGeometry(.03,10,8),p,0,.64,.37);add(g,new T.SphereGeometry(.1,12,10),mat('#ffffff'),0,.32,-.35);cheeks(g,.62,.33,.13);return g}],
['owl',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.06,.06,1,8),mat(wood),.0,.15,0,m=>m.rotation.z=Math.PI/2);
 const b=mat('#9c6a3c');add(g,new T.SphereGeometry(.32,24,18),b,0,.55,0,m=>m.scale.set(1,1.15,.9));add(g,new T.SphereGeometry(.22,20,14),mat('#f3dea6'),0,.5,.15,m=>m.scale.set(1,1.1,.6));
 for(const s of[-1,1]){add(g,new T.SphereGeometry(.12,18,14),mat('#ffffff'),s*.12,.72,.22);add(g,new T.SphereGeometry(.06,12,10),mat(ink),s*.12,.72,.32);add(g,new T.ConeGeometry(.06,.14,8),b,s*.2,.95,0,m=>m.rotation.z=-s*.3)}
 add(g,new T.ConeGeometry(.04,.1,8),mat('#f0a63c'),0,.63,.3,m=>m.rotation.x=Math.PI);return g}],
['deer',()=>{const g=new T.Group();const f=mat('#c08a52'),w=mat('#fff3df');add(g,new T.SphereGeometry(.3,24,18),f,0,.6,0,m=>m.scale.set(.85,.8,1.4));
 for(const[x,z]of[[-.13,.25],[.13,.25],[-.13,-.25],[.13,-.25]])add(g,new T.CylinderGeometry(.04,.04,.45,8),mat('#8a5a34'),x,.22,z);
 add(g,new T.CylinderGeometry(.09,.12,.35,12),f,0,.88,.32,m=>m.rotation.x=.5);add(g,new T.SphereGeometry(.17,20,14),f,0,1.06,.42);add(g,new T.SphereGeometry(.07,12,10),w,0,1.0,.57);
 eyes(g,1.1,.55,.08,.03);for(const s of[-1,1]){add(g,new T.CylinderGeometry(.015,.02,.28,6),mat('#6b4a2b'),s*.1,1.3,.38,m=>m.rotation.z=-s*.35);add(g,new T.CylinderGeometry(.012,.015,.12,6),mat('#6b4a2b'),s*.17,1.38,.38,m=>m.rotation.z=-s*1.1)}
 for(let i=0;i<5;i++)add(g,new T.SphereGeometry(.03,8,6),w,(rnd()-.5)*.3,.75,(rnd()-.5)*.5);return g}],
['butterflies',()=>{const g=new T.Group();[['#f7c5d8',0,.6,0,.3],['#9fd9ff',.4,.95,.1,-.4],['#ffe28a',-.4,.85,-.1,.6]].forEach(([c,x,y,z,r])=>{const b=new T.Group();
 for(const s of[-1,1]){add(b,new T.CircleGeometry(.14,18),mat(c,{side:2}),s*.1,.05,0,m=>{m.rotation.y=s*.6});add(b,new T.CircleGeometry(.09,16),mat(c,{side:2}),s*.08,-.1,0,m=>{m.rotation.y=s*.6})}
 add(b,new T.CylinderGeometry(.02,.02,.22,8),mat(ink),0,0,0);b.position.set(x,y,z);b.rotation.y=r;g.add(b)});
 for(let i=0;i<6;i++)add(g,new T.SphereGeometry(.07,10,8),mat(['#ffffff','#f7c5d8','#ffe28a'][i%3]),(rnd()-.5)*1.2,.06,(rnd()-.5)*.8,m=>m.scale.y=.5);add(g,new T.CircleGeometry(.75,32),mat('#7cc95a'),0,.02,0,m=>m.rotation.x=-Math.PI/2);return g}],
// ── villager life ──
['picnic',()=>{const g=new T.Group();const c=document.createElement('canvas');c.width=c.height=256;const x=c.getContext('2d');for(let i=0;i<8;i++)for(let j=0;j<8;j++){x.fillStyle=(i+j)%2?'#e2573f':'#fff3df';x.fillRect(i*32,j*32,32,32)}
 const t=new T.CanvasTexture(c);t.colorSpace=T.SRGBColorSpace;add(g,new T.PlaneGeometry(1.4,1.1),new T.MeshStandardMaterial({map:t,roughness:.9}),0,.02,0,m=>m.rotation.x=-Math.PI/2);
 add(g,rbox(.42,.28,.3,.05),mat(woodL),-.25,.02,-.1);add(g,new T.TorusGeometry(.17,.025,8,20,Math.PI),mat(wood),-.25,.3,-.1);
 for(const[x,z,col]of[[.3,.2,'#e2573f'],[.42,0,'#6cbf4b'],[.2,-.1,'#f6c443']])add(g,new T.SphereGeometry(.08,14,10),mat(col),x,.1,z);
 add(g,new T.CylinderGeometry(.06,.06,.2,14),mat('#ffffff'),.1,.12,.35);add(g,new T.CylinderGeometry(.18,.18,.04,24),mat('#f3dea6'),-.15,.04,.35);return g}],
['market_stall',()=>{const g=new T.Group();add(g,rbox(1.2,.5,.6,.04),mat(woodL),0,0,0);for(const x of[-.55,.55])for(const z of[-.25,.25])add(g,new T.CylinderGeometry(.03,.03,1.1,8),mat(wood),x,.55,z);
 for(let i=0;i<6;i++)add(g,box(.21,.04,.8),mat(i%2?'#fff3df':'#e2573f'),-.525+i*.21,1.12,0,m=>m.rotation.x=.25);
 for(let i=0;i<6;i++){const t=tile('ABCDEF'[i],'#fff3df',.4);t.scale.setScalar(.2);t.position.set(-.45+i*.18,.52,.12);t.rotation.x=-.4;g.add(t)}
 for(let i=0;i<4;i++)add(g,new T.SphereGeometry(.07,12,10),mat(['#e2573f','#f6c443','#6cbf4b','#f0862a'][i]),-.3+i*.2,.56,-.15);return g}],
['bunting',()=>{const g=new T.Group();for(const x of[-.8,.8])add(g,new T.CylinderGeometry(.03,.04,1.3,8),mat(wood),x,.65,0);
 const cols=['#e2573f','#f6c443','#4f8fd1','#6cbf4b','#9a6bd0','#f0862a','#f7c5d8'];for(let i=0;i<7;i++){const x=-.68+i*.226,y=1.22-Math.sin((i+.5)/7*Math.PI)*.18;add(g,new T.ConeGeometry(.09,.2,3),mat(cols[i],{side:2}),x,y-.1,0,m=>{m.rotation.z=Math.PI;m.scale.z=.15})}
 for(let i=0;i<14;i++){const a=i/14,b=(i+1)/14,x1=-.8+a*1.6,x2=-.8+b*1.6,y1=1.25-Math.sin(a*Math.PI)*.18,y2=1.25-Math.sin(b*Math.PI)*.18;add(g,new T.CylinderGeometry(.008,.008,Math.hypot(x2-x1,y2-y1),5),mat(ink),(x1+x2)/2,(y1+y2)/2,0,m=>m.rotation.z=Math.atan2(y2-y1,x2-x1)-Math.PI/2)}return g}],
['bench_lamp',()=>{const g=new T.Group();add(g,rbox(1,.06,.32,.02),mat(woodL),0,.4,0);add(g,rbox(1,.28,.05,.02),mat(woodL),0,.62,-.15,m=>m.rotation.x=-.15);
 for(const x of[-.42,.42])for(const z of[-.12,.12])add(g,new T.CylinderGeometry(.025,.025,.4,8),mat('#3a3550'),x,.2,z);const l=lamp(1.1);l.position.set(.75,0,0);g.add(l);return g}],
['cocoa',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.3,.26,.55,28),mat('#e2573f'),0,.28,0);add(g,new T.CylinderGeometry(.27,.27,.02,28),mat('#7a4a2a'),0,.54,0);
 add(g,new T.TorusGeometry(.14,.045,10,20),mat('#e2573f'),.32,.3,0);for(let i=0;i<4;i++)add(g,new T.BoxGeometry(.1,.1,.1),mat('#ffffff'),(rnd()-.5)*.25,.58,(rnd()-.5)*.25,m=>m.rotation.set(rnd(),rnd(),rnd()));
 for(let i=0;i<3;i++)add(g,new T.TorusGeometry(.06+i*.01,.012,6,16,Math.PI*1.4),mat('#ffffff',{transparent:true,opacity:.7}),(i-1)*.12,.78+i*.1,0);return g}],
['firefly_jar',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.28,.28,.6,24),mat('#cfeff7',{roughness:.05,transparent:true,opacity:.35}),0,.3,0);add(g,new T.CylinderGeometry(.3,.3,.08,24),mat('#9c6a3c'),0,.64,0);
 add(g,new T.SphereGeometry(.22,20,16),mat('#fff59a',{emissive:'#ffd23a',emissiveIntensity:.9,transparent:true,opacity:.35}),0,.32,0);for(let i=0;i<8;i++)add(g,new T.SphereGeometry(.05,12,10),mat('#ffd23a',{emissive:'#ffb000',emissiveIntensity:1.2}),(rnd()-.5)*.35,.12+rnd()*.42,(rnd()-.5)*.35);return g}],
// ── up the mountain ──
['cloud_gate',()=>{const g=new T.Group();for(const x of[-.62,.62])add(g,new T.CylinderGeometry(.16,.2,1.3,18),mat('#f4f6fb'),x,.65,0);
 add(g,new T.TorusGeometry(.62,.13,14,40,Math.PI),mat('#f4f6fb'),0,1.3,0);for(const s of[-1,1]){const c=single(1);c.scale.setScalar(.45);c.position.set(s*.75,-.05,.15);g.add(c)}
 const d=new T.Group();for(let i=0;i<5;i++)add(d,box(.2,1.1,.05),mat(i%2?'#f6c443':'#ffe28a',{metalness:.3,roughness:.4}),-.4+i*.2,.55,0);add(d,new T.TorusGeometry(.18,.03,8,20),mat('#f6c443'),0,.8,.04);g.add(d);
 add(g,new T.SphereGeometry(.12,16,12),mat('#fff3b0',{emissive:'#ffbf2e',emissiveIntensity:1}),0,2.03,0);return g}],
['windmill',()=>{const g=new T.Group();add(g,new T.CylinderGeometry(.28,.42,1.2,8),mat('#9fc5e8'),0,.6,0);add(g,new T.ConeGeometry(.36,.4,8),mat('#4f6b8a'),0,1.4,0);
 const s=new T.Group();for(let i=0;i<4;i++){const b=new T.Group();add(b,box(.06,.7,.02),mat(wood),0,.38,0);add(b,box(.22,.55,.02),mat(cream),.12,.42,0);b.rotation.z=i*Math.PI/2+.3;s.add(b)}
 s.position.set(0,1.15,.36);g.add(s);add(g,new T.SphereGeometry(.06,12,10),mat(wood),0,1.15,.37);add(g,rbox(.2,.3,.04,.06),mat(wood),0,.15,.37);return g}],
['kite_tree',()=>{const g=new T.Group();const t=tree(1.1,0);g.add(t);const k=new T.Group();const sh=new T.Shape();sh.moveTo(0,.32);sh.lineTo(.22,0);sh.lineTo(0,-.42);sh.lineTo(-.22,0);sh.lineTo(0,.32);
 add(k,new T.ShapeGeometry(sh),mat('#e2573f',{side:2}),0,0,0);add(k,box(.02,.74,.02),mat(wood),0,-.05,.01);add(k,box(.44,.02,.02),mat(wood),0,0,.01);
 for(let i=0;i<4;i++)add(k,new T.ConeGeometry(.04,.1,4),mat(['#f6c443','#4f8fd1'][i%2]),Math.sin(i)*.06,-.55-i*.14,0,m=>m.rotation.z=Math.PI);k.position.set(.35,1.55,.2);k.rotation.z=-.3;g.add(k);return g}],
['hot_air_balloon',()=>{const g=new T.Group();const c=['#e2573f','#fff3df','#f6c443','#4f8fd1'];for(let i=0;i<8;i++)add(g,new T.SphereGeometry(.55,12,20,i/8*TAU,TAU/8),mat(c[i%4]),0,1.25,0,m=>m.scale.y=1.15);
 for(const[x,z]of[[-.14,-.14],[.14,-.14],[-.14,.14],[.14,.14]])add(g,new T.CylinderGeometry(.008,.008,.5,4),mat(wood),x*1.7,.6,z*1.7,m=>{m.rotation.z=x*-1;m.rotation.x=z});
 add(g,rbox(.36,.26,.36,.04),mat('#9c6a3c'),0,.2,0);add(g,new T.CylinderGeometry(.07,.12,.12,14),mat('#e2573f'),0,.67,0);const cl=single(1);cl.scale.setScalar(.32);cl.position.set(.55,.0,.2);g.add(cl);return g}],
['lighthouse',()=>{const g=new T.Group();add(g,new T.DodecahedronGeometry(.45,1),mat('#9b90a8'),0,0,0,m=>m.scale.set(1.3,.5,1.1));
 for(let i=0;i<5;i++)add(g,new T.CylinderGeometry(.3-i*.025,.32-i*.025,.26,24),mat(i%2?'#e2573f':'#ffffff'),0,.25+i*.26,0);
 add(g,new T.CylinderGeometry(.2,.2,.22,20),mat('#fff3b0',{emissive:'#ffbf2e',emissiveIntensity:1.4}),0,1.6,0);add(g,new T.ConeGeometry(.28,.3,20),mat('#3a3550'),0,1.86,0);add(g,new T.TorusGeometry(.25,.02,8,24),mat('#3a3550'),0,1.49,0,m=>m.rotation.x=Math.PI/2);return g}],
['campfire_logs',()=>{const g=new T.Group();for(let i=0;i<8;i++){const a=i/8*TAU;add(g,new T.SphereGeometry(.13,10,8),mat('#9a948c'),Math.cos(a)*.42,.08,Math.sin(a)*.42,m=>m.scale.y=.7)}
 for(let i=0;i<3;i++)add(g,new T.CylinderGeometry(.06,.06,.7,12),mat('#7a4a2a'),0,.12+.04*i,0,m=>{m.rotation.z=Math.PI/2;m.rotation.y=i/3*Math.PI});
 for(const[r,h,c,dx,e]of[[.2,.6,'#e8542a',0,.5],[.12,.42,'#ff8a2a',-.12,.6],[.12,.45,'#ff8a2a',.13,.6],[.06,.24,'#fff07a',0,1]])add(g,new T.ConeGeometry(r,h,16),mat(c,{emissive:c,emissiveIntensity:e}),dx,.2+h/2,0);
 for(const s of[-1,1])add(g,new T.CylinderGeometry(.1,.11,.4,12),mat(woodL),s*.75,.1,.1,m=>{m.rotation.z=Math.PI/2;m.rotation.y=s*.4});
 const st=new T.Group();add(st,new T.CylinderGeometry(.015,.015,.6,6),mat(wood),0,0,0,m=>m.rotation.z=.9);add(st,new T.SphereGeometry(.05,10,8),mat('#fff6f0'),.24,.18,0,m=>m.scale.y=1.3);st.position.set(.5,.35,.3);g.add(st);return g}],
];
R.autoClear=false;R.setClearColor(0,0);R.clear();R.setScissorTest(true);
const cell=384,cols=6;
function shot(g,i){const w=2.6,look=.7,elev=.42,c=new T.OrthographicCamera(-w/2,w/2,w/2,-w/2,.1,80);c.position.set(Math.sin(.5)*20*Math.cos(elev),look+Math.sin(elev)*20,Math.cos(.5)*20*Math.cos(elev));c.lookAt(0,look,0);c.updateMatrixWorld();c.updateProjectionMatrix();
 S.add(g);sun.position.set(5,9,7);sun.target.position.set(0,.6,0);const sc=sun.shadow.camera;sc.left=sc.bottom=-4;sc.right=sc.top=4;sc.far=40;sc.updateProjectionMatrix();
 const x=(i%cols)*cell,y=H-cell-Math.floor(i/cols)*cell;R.setViewport(x,y,cell,cell);R.setScissor(x,y,cell,cell);R.clearDepth();R.render(S,c);S.remove(g)}
const gp=new T.Mesh(new T.PlaneGeometry(20,20),new T.ShadowMaterial({opacity:.25,color:'#1c3a2a'}));gp.rotation.x=-Math.PI/2;gp.receiveShadow=true;S.add(gp);
PROPS.forEach(([n,f],i)=>{try{sd=31+i*7;shot(f(),i)}catch(e){const x=(i%cols)*cell,y=H-cell-Math.floor(i/cols)*cell;R.setViewport(x,y,cell,cell);R.setScissor(x,y,cell,cell);R.setClearColor('#ff0000',1);R.clear();R.setClearColor(0,0);console.log('ERR '+n+' '+e)}});
// the names, as pixels under the picture, for make_library.py
const txt=PROPS.map(p=>p[0]).join(','),cv=document.createElement('canvas');cv.width=W;cv.height=4;cv.style.cssText=`position:fixed;left:0;top:${H}px;width:${W}px;height:4px`;
const x2=cv.getContext('2d');for(let i=0;i<txt.length;i++){x2.fillStyle=`rgb(${txt.charCodeAt(i)},7,201)`;x2.fillRect(i,0,1,4)}document.body.append(cv);
}
