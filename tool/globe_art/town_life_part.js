// The town up close: its houses, its trees and its people, each rendered as a
// ready-made picture. make_town_life.py puts this after the helpers of
// sprites.html, town_part.js and the models of town_preview_part.js, then packs
// what it is sent into assets/globe/life.webp.
let UNIT=__UNIT__;const EL=36*D;
window.addEventListener('error',e=>fetch('/log',{method:'POST',body:'ERR '+e.message+' '+e.lineno}));
R.autoClear=false;R.toneMapping=T.NoToneMapping;R.shadowMap.type=T.PCFShadowMap;
const pv=document.createElement('canvas'),px=pv.getContext('2d',{willReadFrequently:true});
// Evening: a low warm sun from the left, a soft violet sky, and shadows that
// are the average of many drawings, so they are soft everywhere.
const V3=(x,y,z)=>new T.Vector3(x,y,z),glx=R.getContext();glx.getExtension('EXT_float_blend');glx.getExtension('OES_texture_float_linear');glx.getExtension('EXT_color_buffer_float');
S.add(new T.HemisphereLight('#f4e4ff','#c9bd80',1.15));
const lamp1=new T.DirectionalLight('#ffbf80',3.3),lamp2=new T.DirectionalLight('#cfc4ff',1.15);
for(const l of[lamp1,lamp2]){l.castShadow=true;l.shadow.mapSize.set(1024,1024);l.shadow.bias=-.0008;l.shadow.normalBias=.03;Object.assign(l.shadow.camera,{left:-4,right:4,top:5,bottom:-4,near:1,far:50});S.add(l,l.target)}
const front=new T.DirectionalLight('#ffe3c4',.8);front.position.set(-3,6,14);S.add(front);
const gp=new T.Mesh(new T.PlaneGeometry(20,20),new T.ShadowMaterial({opacity:.4,color:'#1b2146'}));gp.rotation.x=-Math.PI/2;gp.receiveShadow=true;S.add(gp);
const sunAt=V3(-.74,.8,.4).normalize();
const quadS=(f,u,b)=>{const m=new T.ShaderMaterial({uniforms:u,vertexShader:'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:f,depthTest:false,depthWrite:false,...b}),s=new T.Scene(),k=new T.Mesh(new T.PlaneGeometry(2,2),m);k.frustumCulled=false;s.add(k);return{s,u}},flatC=new T.OrthographicCamera(-1,1,1,-1,0,1);
const addQ=quadS('uniform sampler2D t;uniform float k;varying vec2 u;void main(){gl_FragColor=min(texture2D(t,u),vec4(9.))*k;}',{t:{value:null},k:{value:1}},{blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneFactor,blendEquation:T.AddEquation});
const outQ=quadS('uniform sampler2D t;varying vec2 u;vec3 ac(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}void main(){vec4 q=texture2D(t,u);vec3 c=q.rgb/max(q.a,.0001);q.a=clamp((q.a-.07)/.93,0.,1.);c=ac(c*.66);c=pow(c,vec3(1./2.2));float l=dot(c,vec3(.3,.59,.11));c=mix(vec3(l),c,.94);c=mix(c,c*c*(3.-2.*c),.06);gl_FragColor=vec4(clamp(c,0.,1.)*q.a,q.a);}',{t:{value:null}},{blending:T.NoBlending});
const hal=(i,b)=>{let f=1,r=0;while(i>0){f/=b;r+=f*(i%b);i=Math.floor(i/b)}return r};
let SAMPLES=72;
const out=[];
// One picture: w x h units, its ground point (the world's middle) at (w/2, h-foot).
async function shot(name,w,h,foot,extra={},el=EL){if(TRY.length&&!TRY.includes(name))return;
 const W2=Math.round(w*UNIT),H2=Math.round(h*UNIT),c=new T.OrthographicCamera(-w/2,w/2,h-foot,-foot,.1,60);
 c.position.set(0,Math.sin(el)*20,Math.cos(el)*20);c.lookAt(0,0,0);R.setSize(W2,H2);
 const rt=new T.WebGLRenderTarget(W2,H2,{type:T.HalfFloatType}),acc=new T.WebGLRenderTarget(W2,H2,{type:T.FloatType,minFilter:T.NearestFilter,magFilter:T.NearestFilter});
 R.setRenderTarget(acc);R.setClearColor(0,0);R.clear();addQ.u.t.value=rt.texture;addQ.u.k.value=1/SAMPLES;
 for(let i=0;i<SAMPLES;i++){const a=hal(i+1,2),b=hal(i+1,3),e=hal(i+1,5),d=hal(i+1,7);
  lamp1.position.copy(sunAt).add(V3(a-.5,b-.5,e-.5).multiplyScalar(.11)).normalize().multiplyScalar(22);
  const ph=e*6.283,ct=Math.sqrt(1-d*.93),st=Math.sqrt(1-ct*ct);lamp2.position.set(Math.cos(ph)*st,ct+.06,Math.sin(ph)*st).normalize().multiplyScalar(22);
  c.setViewOffset(W2,H2,a-.5,b-.5,W2,H2);R.setRenderTarget(rt);R.clear();R.render(S,c);R.setRenderTarget(acc);R.render(addQ.s,flatC)}
 R.setRenderTarget(null);R.clear();outQ.u.t.value=acc.texture;R.render(outQ.s,flatC);rt.dispose();acc.dispose();
 const b=await new Promise(r=>R.domElement.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:b});out.push({name,ax:W2/2,ay:H2-foot*UNIT,unit:UNIT,...extra})}
// Every surface gets a little life: patches lighter and darker, tiny bumps.
const GL3=`float h3(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float n3(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fb(vec3 p){return n3(p)*.5+n3(p*2.03)*.25+n3(p*4.1)*.15+n3(p*8.3)*.1;}`;
function live(m,amt=.24,sc=5,bump=.07){m.onBeforeCompile=s=>{s.vertexShader='varying vec3 vWp;\n'+s.vertexShader.replace('#include <begin_vertex>','#include <begin_vertex>\nvec4 wq=vec4(transformed,1.);\n#ifdef USE_INSTANCING\nwq=instanceMatrix*wq;\n#endif\nvWp=(modelMatrix*wq).xyz;');
 s.fragmentShader='varying vec3 vWp;\n'+GL3+'\n'+s.fragmentShader.replace('#include <color_fragment>',`#include <color_fragment>\ndiffuseColor.rgb*=1.+${amt.toFixed(2)}*(fb(vWp*${sc.toFixed(2)})-.5)*2.;`)
 .replace('#include <normal_fragment_maps>',bump?`#include <normal_fragment_maps>\n{vec3 bp=vWp*${(sc*2.2).toFixed(2)};float e=.12,b0=fb(bp);vec3 gr=vec3(fb(bp+vec3(e,0,0))-b0,fb(bp+vec3(0,e,0))-b0,fb(bp+vec3(0,0,e))-b0)/e;normal=normalize(normal-${bump.toFixed(2)}*(viewMatrix*vec4(gr,0.)).xyz);}`:'#include <normal_fragment_maps>')};m.customProgramCacheKey=()=>'lv'+amt+sc+bump;m.userData.live=1;return m}
// (Not on people: it would swim about as they walk.) Windows and lamps glow.
const enliven=o=>{o.traverse(m=>{const k=m.material;if(!m.isMesh||!k.isMeshStandardMaterial||k.userData.live)return;if(k.emissiveIntensity&&k.emissive.getHex()){k.emissiveIntensity*=1.7;k.userData.live=1}else if(!k.map)live(k)});return o};
// ── Trees made of leaves ───────────────────────────────────────────────────
function leafGeo(n,at,size,seed){const P=[],N=[],C=[],I=[],o=new T.Object3D(),v=V3();sd=seed;for(let i=0;i<n;i++){const[p,q,sh]=at(i/n);o.position.copy(p);o.rotation.set(rnd()*6.3,rnd()*6.3,rnd()*6.3);o.scale.setScalar(size*(.7+.6*rnd()));o.updateMatrix();const k=P.length/3;
  for(const[a,b]of[[-.5,0],[0,-.32],[.5,0],[0,.32]]){v.set(a,b,0).applyMatrix4(o.matrix);P.push(v.x,v.y,v.z);const e=.35;N.push(q.x+(rnd()-.5)*e,q.y+(rnd()-.5)*e,q.z+(rnd()-.5)*e);const t=sh*(.84+.32*rnd());C.push(t,t,t*.94)}I.push(k,k+1,k+2,k,k+2,k+3)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('color',new T.Float32BufferAttribute(C,3));g.setIndex(I);return g}
const c01=x=>Math.min(1,Math.max(0,x)),leafMat=c=>live(new T.MeshStandardMaterial({color:c,vertexColors:true,side:T.DoubleSide,roughness:.75}),.16,.9,0);
const leafCore=c=>live(new T.MeshStandardMaterial({color:new T.Color(c).multiplyScalar(.6),roughness:1}),.5,9,0);
function leafyTree(c,seed,s=1,n=5200,size=.095,wide=1){const g=new T.Group(),B=[];sd=seed;for(let i=0;i<10;i++){const a=i*2.4+rnd()*.5,r=(i?.36+.14*rnd():0)*wide;B.push([V3(Math.cos(a)*r,1+(i%3)*.24-.12+(i?0:.38),Math.sin(a)*r),.29+.13*rnd()])}
 add(g,leafGeo(n,()=>{const[q,r]=B[Math.floor(rnd()*10)],d=V3(rnd()-.5,rnd()-.42,rnd()-.5).normalize(),p=q.clone().addScaledVector(d,r*(.72+.33*rnd()));return[p,p.clone().sub(V3(0,.85,0)).normalize().lerp(d,.55).normalize(),.72+.75*c01((p.y-.6)/1.15)]},size,seed+5),leafMat(c));for(const[q,r]of B)add(g,new T.IcosahedronGeometry(r*.8,2),leafCore(c),q.x,q.y,q.z);
 const bark=mat('#7a5236',{roughness:.95});add(g,cyl(.05,.09,1,9),bark,0,.45,0);for(const q of[-1,1])add(g,cyl(.03,.05,.5,7),bark,q*.13,.85,0,m=>{m.rotation.z=-q*.6});g.scale.setScalar(s);return g}
function pineTree(c,seed,s=1,n=2200){const g=new T.Group();add(g,leafGeo(n,()=>{const l=Math.floor(rnd()*6),k=Math.sqrt(rnd()),y=.35+l*.27+(1-k)*.3,r=(.58-l*.085)*k,a=rnd()*6.283;return[V3(Math.cos(a)*r,y,Math.sin(a)*r),V3(Math.cos(a)*.75,.62,Math.sin(a)*.75),.6+.8*k]},.1,seed),leafMat(c));add(g,cyl(.05,.1,.7,8),mat('#6d4a2f',{roughness:.95}),0,.3,0);g.scale.setScalar(s);return g}
const centre=f=>(g=>{const k=new T.Group();k.add(g);return k})(f());

// ── Houses ─────────────────────────────────────────────────────────────────
const cotC={shore1:{roof:'#2fa5b8',doorC:'#f0805f',plaster:'#fffaf0',wood:'#b9794a',fl:['#ffffff','#ff9d8e','#ffc93c']},shore2:{roof:'#f2836b',doorC:'#2fa5b8',plaster:'#fffaf0',wood:'#b9794a'},
 meadow1:{roof:'#e2553d',doorC:'#4fa84a'},meadow2:{roof:'#2fa5b8',doorC:'#f0805f',fl:['#ffffff','#b57be0','#ffc93c']},meadow3:{roof:'#f0ae32',doorC:'#4f8fd1'},meadow4:{roof:'#8a63c9',doorC:'#e2573f'},
 woods1:{roof:'#4b8f47',doorC:'#b4502f',plaster:'#f6e6c2',wood:'#5f3b1f'},river1:{roof:'#3a6fc0',doorC:'#e0a15a',plaster:'#f2fafd',wood:'#4d7195'},hills1:{roof:'#8459c4',doorC:'#7a4a2a',plaster:'#f7efd9',wood:'#6b5a3c'},
 mountains1:{roof:'#b4574a',doorC:'#b4372a',plaster:'#fbf1e2',wood:'#6b4327'},clouds1:{roof:'#f0ae22',doorC:'#9a6bd0',plaster:'#ffffff',wood:'#b98f3a'}};
function beachSet(){const g=new T.Group(),c=chair(),p=parasol();c.position.set(-.35,0,.3);c.rotation.y=.25;p.position.set(.35,0,-.15);g.add(c,p);return g}
// Petals lie on the grass under a cherry tree.
function cherryP(){const g=leafyTree('#ffb0d0',31,1.62,11000,.085,1.12),s=new T.CircleGeometry(.05,8);sd=23;for(let i=0;i<46;i++){const a=rnd()*TAU,r=.25+rnd()*1.25;add(g,s,mat(['#ffb3cb','#ffd3e0'][i%2],{side:2}),Math.cos(a)*r,.015,Math.sin(a)*r*.8+.1,m=>{m.rotation.set(-Math.PI/2,0,rnd()*7);m.scale.y=.65;m.castShadow=false})}return g}
function suitcase(){const g=new T.Group();add(g,rbox(.32,.24,.1,.035),mat('#c0603a'),0,-.28,0);for(const x of[-.09,.09])add(g,rbox(.03,.25,.108,.01),mat('#f3d793'),x,-.285,0);add(g,new T.TorusGeometry(.05,.013,8,14),mat('#6b3a22'),0,-.03,0);return g}
const H3=[...Object.entries(cotC).map(([k,c])=>['cot_'+k,()=>cottage({...c,w:2.1}),.75]),
 ['house',()=>cottage({roof:'#4f8fd1',doorC:'#e2573f',w:2.4}),.78],
 ['hut',()=>{const g=beachHut();g.position.z=.4;return centre(()=>g)},.72],['garden',()=>gardenG(),.62],['well',()=>wellG(),.85],['shell',()=>shellBig(),.8],['dock',()=>dockG(),.74],['boat',()=>boatG(),.75],['canoe',()=>canoeG(),.75],
 ['cherry',()=>cherryP(),.66],['leafy1',()=>leafyTree('#86c238',11,1.12),.72],['leafy2',()=>leafyTree('#5fae3e',77,1.24),.72],['palm',()=>palm(2.3),.6],['lamp',()=>lampP(),.75],['beach',()=>beachSet(),.75],
 ['oak1',()=>leafyTree('#4f9d3a',5,1.2),.72],['pine1',()=>pineTree('#4a9356',5,1.25),.72],['pine2',()=>pineTree('#5da35a',9,1.1),.72],
 ...Object.entries(NEW).map(([n,f])=>[n,f,.75])];

// ── The meadow: a patch of grass that repeats, and what grows on it ────────
function blades(n,at,h0,h1,w=.016){const P=[],N=[],C=[],I=[],c=new T.Color(),d=new T.Color();for(let i=0;i<n;i++){const[x,z,t,k0=1]=at(),h=(h0+(h1-h0)*rnd())*k0,a=rnd()*TAU,lx=(rnd()-.5)*h*.9,lz=(rnd()-.35)*h*.7,k=P.length/3,q=w*(.7+.7*rnd());
  P.push(x-Math.cos(a)*q,0,z-Math.sin(a)*q,x+Math.cos(a)*q,0,z+Math.sin(a)*q,x+lx,h,z+lz);for(let j=0;j<3;j++)N.push((rnd()-.5)*.5,1,.35);
  c.set('#5fb044').lerp(d.set('#a2dc62'),t);C.push(c.r*.85,c.g*.85,c.b*.85,c.r*.85,c.g*.85,c.b*.85,c.r*1.25,c.g*1.25,c.b*1.2);I.push(k,k+1,k+2)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P,3));g.setAttribute('normal',new T.Float32BufferAttribute(N,3));g.setAttribute('color',new T.Float32BufferAttribute(C,3));g.setIndex(I);
 const m=new T.Mesh(g,new T.MeshStandardMaterial({vertexColors:true,side:T.DoubleSide,roughness:.8}));m.castShadow=m.receiveShadow=true;return m}
const TILE=6;
function meadow(){const g=new T.Group();sd=404;const w=TAU/TILE,wave=(x,z)=>.5+.2*Math.sin(w*(x+z*2)+1)+.16*Math.sin(w*(3*x-z)+2)+.14*Math.sin(w*(2*x+3*z));
 const one=blades(52000,()=>{const x=rnd()*TILE-TILE/2,z=rnd()*TILE-TILE/2,t=c01(wave(x,z)*.8+(rnd()-.5)*.45);return[x,z,t,.6+.6*wave(z,x)]},.06,.13);
 for(const x of[-1,0,1])for(const z of[-1,0,1]){const m=new T.Mesh(one.geometry,one.material);m.receiveShadow=true;m.castShadow=true;m.position.set(x*TILE,0,z*TILE);g.add(m)}
 const f=new T.Mesh(new T.PlaneGeometry(40,40),new T.MeshStandardMaterial({color:'#8ccb58',roughness:1}));f.rotation.x=-Math.PI/2;f.receiveShadow=true;g.add(f);return g}
const tuftOf=(n,r,a,b)=>{sd=n;return blades(n,()=>{const k=rnd()*TAU,q=Math.sqrt(rnd())*r;return[Math.cos(k)*q,Math.sin(k)*q*.8,.35+rnd()*.6]},a,b,.022)};
const daisies=c=>{const g=new T.Group();sd=9;g.add(tuftOf(26,.16,.12,.3));for(const[x,z,h]of[[-.13,.03,.36],[.12,-.04,.44],[.03,.1,.28]]){const f=flower(c,h,1.15);f.position.set(x,0,z);f.rotation.z=-x;g.add(f)}return g};
const stoneBit=()=>{const g=new T.Group();sd=3;for(const[x,z,r]of[[0,0,.2],[.23,.07,.1],[-.2,.1,.08]])add(g,new T.DodecahedronGeometry(r,2),live(mat('#aaa39a',{roughness:.95}),.3,7,.3),x,r*.45,z,m=>{m.scale.y=.7});g.add(tuftOf(14,.3,.08,.18));return g};
const BITS=[()=>tuftOf(60,.2,.2,.42),()=>daisies('#ff7fa8'),()=>daisies('#ffc93c'),()=>daisies('#ffffff'),stoneBit,()=>{const q=shellG(.3,'#ffb9a0');q.rotation.x=-.9;q.position.y=.05;return q}];

// ── The land far off: peaks, rocks, ruins and clouds (leafy_sprites.py) ────
const ridged=(x,y,z)=>{let r=0,a=.5,f=1;for(let i=0;i<5;i++){r+=a*(1-Math.abs(noise(x*f+9*i,y*f,z*f)*2-1));a*=.5;f*=2.07}return r};
function peakE(h,snow,seed){const g=new T.Group(),a=new T.CylinderGeometry(.02,1,1,220,150,true);a.translate(0,.5,0);const p=a.attributes.position,c=new Float32Array(p.count*3),q=new T.Color(),w=new T.Color();
 for(let i=0;i<p.count;i++){const x=p.getX(i),y=p.getY(i),z=p.getZ(i),an=Math.atan2(z,x),R0=(1-y)*(1-.28*y*(1-y)*4*.6),k=ridged(Math.cos(an)*1.7+seed,y*1.5+seed*.3,Math.sin(an)*1.7)-.62,r=Math.max(.012,R0*(1+k*1.05)+.02*(1-y));
  p.setXYZ(i,Math.cos(an)*r,y*h+k*.34*(1-y)*Math.min(1,y*6),Math.sin(an)*r);
  const line=snow+(ridged(x*3+4,y*2,z*3+seed)-.6)*.55,s=c01((y-line)/.035);q.set('#a9a3aa').lerp(w.set('#7f7888'),c01(.5-k*2.2)).lerp(w.set('#8c9a68'),c01((.13-y)*9)*.6).lerp(w.set('#ffffff'),s);q.toArray(c,i*3)}
 a.setAttribute('color',new T.BufferAttribute(c,3));a.computeVertexNormals();add(g,a,live(new T.MeshStandardMaterial({vertexColors:true,roughness:.95,side:T.DoubleSide}),.2,6,.3),0,0,0,m=>{m.rotation.y=Math.PI});return g}
function rockE(r,seed,c){const a=new T.IcosahedronGeometry(1,24),p=a.attributes.position,v=V3();for(let i=0;i<p.count;i++){v.fromBufferAttribute(p,i);const k=.78+.42*ridged(v.x*.9+seed,v.y*.9,v.z*.9);v.multiplyScalar(k*r);p.setXYZ(i,v.x,Math.max(v.y*.78,-r*.3),v.z)}
 a.deleteAttribute('normal');a.deleteAttribute('uv');a.computeVertexNormals();return new T.Mesh(a,live(mat(c,{roughness:.95}),.3,5,.28))}
function rocksE(){const g=new T.Group();for(const[x,z,r,s,c]of[[0,0,.46,3,'#a5a6a6'],[.52,.16,.26,8,'#989a9d'],[-.42,.22,.17,14,'#aeaeab']]){const m=rockE(r,s,c);m.position.set(x,r*.28,z);m.castShadow=m.receiveShadow=true;g.add(m)}return g}
function ruinE(){const g=enliven(ruin());sd=5;for(const[x,z]of[[-.75,.35],[.85,.2],[.1,.55]])add(g,rockE(.13,x*9,'#c4b797').geometry,mat('#c9c3b0'),x,.05,z);
 add(g,leafGeo(420,()=>{const u=rnd();return[V3(-.85+u*.9,1.36-rnd()*.38*(1-u),.18+rnd()*.06),V3(0,.5,1),.7+.5*rnd()]},.1,8),leafMat('#7fb04a'));return g}
// A bank of cloud: many round lumps, bright on top and lilac below.
function cloudE(w,seed,n=90){const g=new T.Group(),m=new T.MeshStandardMaterial({color:'#ffffff',roughness:1,emissive:'#cfc3ff',emissiveIntensity:.2});sd=seed;
 for(let i=0;i<n;i++){const u=rnd()*2-1,hump=(1-u*u),r=(.1+.17*rnd())*(.5+.8*hump),a=new T.IcosahedronGeometry(r,16),p=a.attributes.position,v=V3(),o=i*3.1;for(let j=0;j<p.count;j++){v.fromBufferAttribute(p,j);v.multiplyScalar(1+.1*(noise(v.x*6+o,v.y*6,v.z*6)-.5));p.setXYZ(j,v.x,v.y,v.z)}a.deleteAttribute('normal');a.deleteAttribute('uv');a.computeVertexNormals();
  const k=new T.Mesh(a,m);k.position.set(u*w*.5,.24+hump*.42*Math.pow(rnd(),.8),(rnd()-.5)*.5*hump);k.castShadow=k.receiveShadow=true;g.add(k)}return g}
const LAND=[['peakA',()=>peakE(1.75,.58,11),1],['peakB',()=>peakE(2.05,.5,23),1],['peakC',()=>peakE(1.55,.66,37),1],['boulder',rocksE,1],['ruin',ruinE,1],['puff',()=>cloudE(1.5,5,80),0],['puffWide',()=>cloudE(2.1,9),0],['cloud',()=>cloudE(2.3,21),0],
 ['lantern',()=>enliven(lighthouse()),0],['port',()=>enliven(pierE(2.1)),0],...[['Gold','#ffc93c'],['Coral','#ef6a5a'],['Green','#63bb4f']].flatMap(([n,c])=>[['boat'+n,()=>enliven(shipE(c)),0],['flag'+n,()=>enliven(flagE(c)),1]]),['flagBlank',()=>enliven(flagE('#fff6e6')),1]];

// ── People: every part on its own, pale, so the game can colour it ─────────
const white=new T.MeshStandardMaterial({color:'#ffffff',roughness:.8}),hole=new T.MeshBasicMaterial({colorWrite:false});
const TAG={skin:'#010101',outfit:'#020202',pants:'#030303',hair:'#040404',scarf:'#050505'};
function look(root,layer){root.traverse(m=>{if(!m.isMesh)return;m.userData.m??=m.material;const tag=Object.keys(TAG).find(k=>m.userData.m===TM[k])||'plain';
 m.material=layer==='all'?white:tag===layer?(layer==='plain'||layer==='scarf'?(layer==='scarf'?mat('#f2b01e'):m.userData.m):white):hole;
 // (What hides things goes first, or hair behind a head is drawn over its face.)
 m.renderOrder=m.material===hole?-1:0})}
const TM={skin:mat(TAG.skin,{roughness:.7}),outfit:mat(TAG.outfit),pants:mat(TAG.pants),hair:mat(TAG.hair),scarf:mat(TAG.scarf)};
const HAIR=['short','tuft','long','bun','cap','strawHat','beanie','pigtails','bow'];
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
  // Two tails that swing out from pink bands.
  if(st=='pigtails')for(const q of[-1,1]){add(t,ball(.055),mat('#ff6f9d'),q*.232,.245,-.03);const a=new T.Group();a.position.set(q*.262,.235,-.035);a.rotation.z=q*.42;t.add(a);add(a,ball(.082),H2,q*.012,-.045,0);add(a,new T.CapsuleGeometry(.078,.09,6,14),H2,q*.018,-.125,0);add(a,ball(.05),H2,q*.008,-.225,0);add(a,ball(.028),H2,-q*.004,-.275,0)}
  // Chin-length, with a big bow the colour of their clothes.
  if(st=='bow'){for(const q of[-1,1])add(t,new T.CapsuleGeometry(.07,.1,6,12),H2,q*.195,.12,-.035);add(t,new T.CapsuleGeometry(.175,.05,8,16),H2,0,.12,-.085);
   const b=new T.Group();b.position.set(.1,.415,.05);b.rotation.set(-.35,.1,-.3);b.scale.setScalar(1.12);t.add(b);for(const q of[-1,1]){add(b,new T.SphereGeometry(.085,18,14),O,q*.088,.012,0,m=>{m.scale.set(1,.82,.5);m.rotation.z=q*.28});}add(b,ball(.042),O,0,.004,.022)}
  if(st=='cap'){add(t,new T.SphereGeometry(.246,24,14,0,TAU,0,1.45),O,0,.2,-.015,m=>{m.rotation.x=-.12});add(t,cyl(.15,.15,.03,24),O,0,.275,.17,m=>{m.rotation.x=-.25});add(t,ball(.03),O,0,.445,-.03)}
  if(st=='strawHat'){const h=new T.Group();h.position.set(0,.29,-.02);h.rotation.x=-.16;add(h,cyl(.36,.38,.03,28),mat('#efcf85'));add(h,new T.SphereGeometry(.235,24,14,0,TAU,0,1.6),mat('#f3d793'));add(h,cyl(.238,.243,.055,24),mat('#e2573f'),0,.035,0);t.add(h)}
  if(st=='beanie'){add(t,new T.SphereGeometry(.25,24,14,0,TAU,0,1.35),O,0,.2,-.015,m=>{m.rotation.x=-.2});add(t,new T.TorusGeometry(.235,.042,10,28),O,0,.235,.0,m=>{m.rotation.x=Math.PI/2-.2});add(t,ball(.075),mat('#ffffff'),0,.49,-.05)}}
 const shades=new T.Group();for(const q of[-1,1])add(shades,ball(.06),mat('#2d3a4a',{roughness:.15}),q*.082,.175,.195,m=>{m.scale.set(1,.85,.4)});add(shades,box(.08,.014,.014),mat('#2d3a4a'),0,.185,.222);shades.visible=false;head.add(shades);
 g.scale.setScalar(1.25*.75);S.add(g);return{g,body,legs,arms,hands,head,tops,shades}}

/*DECOR*/
/*CLOSE*/
try{
 if(CLOSE){gp.visible=false;await closeShots();await closeIcons();UNIT=445}
 if(DECO){await decorShots();await morePoses();await fetch('/done',{method:'POST',body:JSON.stringify(out)});throw 'only the decorations'}
 if(RAFT){await raftShot();await fetch('/done',{method:'POST',body:JSON.stringify(out)});throw 'only the raft'}
 if(FINDS){await findShots();await fetch('/done',{method:'POST',body:JSON.stringify(out)});throw 'only the finds'}
 if(LANDS){for(const[n,f,sh]of LAND){gp.visible=!!sh;const o=f();S.add(o);await shot('land_'+n,3.6,n=='lantern'?4.8:3.2,n=='port'?1.6:.8);S.remove(o)}await fetch('/done',{method:'POST',body:JSON.stringify(out)});throw 'only the land'}
 if(!HEADS&&!SHRINES){for(const l of[lamp1,lamp2]){Object.assign(l.shadow.camera,{left:-6,right:6,top:6,bottom:-6});l.shadow.mapSize.set(4096,4096);l.shadow.camera.updateProjectionMatrix()}
  const g=meadow(),h=TILE*Math.sin(EL);S.add(g);await shot('tile_grass',TILE,h,h/2);S.remove(g);for(const l of[lamp1,lamp2]){Object.assign(l.shadow.camera,{left:-4,right:4,top:5,bottom:-4});l.shadow.mapSize.set(1024,1024);l.shadow.map?.dispose();l.shadow.map=null;l.shadow.camera.updateProjectionMatrix()}
  for(let i=0;i<BITS.length;i++){const o=BITS[i]();o.scale.setScalar(.84);S.add(o);await shot('bit_'+i,1,1,.1);S.remove(o)}}
 if(!HEADS){await shrineShots();if(!SHRINES)await findShots()}
 if(!SHRINES){
 gp.visible=false;if(!HEADS){
 gp.visible=true;
 for(const[name,f,s]of H3){sd=7;const o=enliven(f());o.scale.multiplyScalar(s);S.add(o);await shot(name,6.2,4.2,1.1);S.remove(o)}
 {const o=enliven(LIVE.camp());o.scale.setScalar(.75);S.add(o);await shot('camp',2,1.4,.6);S.remove(o)}
 gp.visible=false;
 for(const[n,f]of Object.entries(RAILS)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot(n+'_rail',3.4,3.4,.95);S.remove(o)}
 for(const[n,f]of Object.entries(LIVE)){if(n=='camp')continue;const o=enliven(f());o.scale.setScalar(n.startsWith('hen')?.85:.75);S.add(o);await shot(n,2.4,3.6,.8);S.remove(o)}
 for(const[n,f]of Object.entries(PORT)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot(n,2.8,n=='pier'?4:3.4,n=='pier'?2.6:.8);S.remove(o)}
 for(const[n,f]of Object.entries(FLAT)){const o=enliven(f());o.scale.setScalar(.75);S.add(o);await shot(n,2.2,2.6,1.3,{},0);S.remove(o)}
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
 SAMPLES=CLOSE?32:24;if(CLOSE&&TRY.length&&!TRY.some(n=>/^[ph]_/.test(n))){await fetch('/done',{method:'POST',body:JSON.stringify(out)});throw 'only a look'}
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
 // (Nobody in a movie turns their back.)
 if(!HEADS||CLOSE)for(const[n,{ry,f}]of Object.entries(pose)){if(CLOSE&&/_b\d*$/.test(n))continue;reset(p);p.g.rotation.y=ry;p.g.position.set(0,0,0);f();p.head.visible=false;const at={head:where(p.head),hand:where(p.hands[1])};
  for(const l of['all','pants','skin','plain']){look(p.g,l);p.head.visible=false;await shot(`p_${n}_${l}`,1.5,1.6,.35,l=='all'?at:{})}}
 // Heads, drawn round the neck.
 p.head.visible=true;p.legs.forEach(l=>l.visible=false);p.arms.forEach(a=>a.visible=false);p.body.children.forEach(c=>{c.visible=c===p.head});
 for(const[d,ry,rx]of[['f',0,0],['q',42*D,0],['s',70*D,0],['b',180*D,0],['l',.25,-.3],...[1,2,3,4].map(i=>['n'+i,42*D,.47*i/4])]){if(CLOSE&&d=='b')continue;reset(p);p.shades.visible=d=='l';p.g.rotation.y=ry;p.head.rotation.x=rx;p.g.position.set(0,0,0);
  p.g.updateMatrixWorld(true);p.head.getWorldPosition(v);p.g.position.sub(v);
  const only=(tops,scarf)=>{for(const k in p.tops)p.tops[k].visible=tops===k;p.head.traverse(m=>{if(m.userData.only)m.visible=scarf})};
  only(null,false);look(p.g,'all');await shot('h_'+d+'_skin',1.2,1.2,.5);look(p.g,'plain');await shot('h_'+d+'_plain',1.2,1.2,.5);
  only(null,true);look(p.g,'scarf');await shot('h_'+d+'_scarf',1.2,1.2,.5);
  for(const st of HAIR){only(st,false);for(const l of['hair','outfit','plain']){look(p.g,l);if(l=='plain'){p.head.children.forEach(m=>{if(m.isMesh){m.material=hole;m.renderOrder=-1}})}await shot(`h_${d}_${st}_${l}`,1.2,1.2,.5)}}}
}
 await fetch('/done',{method:'POST',body:JSON.stringify(out)})
}catch(e){await fetch('/log',{method:'POST',body:String(e&&e.stack||e)});await fetch('/done',{method:'POST',body:'[]'})}
