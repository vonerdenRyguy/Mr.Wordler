// Your character: every part on its own, sculpted out of soft shapes (distance
// fields, smoothed into each other like clay) and drawn by the same evening
// light as the planet. Parts to be coloured in the app are drawn in grey;
// make_people.py cuts them out and writes lib/people/people_sheet.dart.
import * as T from 'three';
const PX=__PX__,VW=3.9,VH=4.5,FOOT=.32,YAW=-.3,EL=.13,ONLY=__ONLY__,SAMPLES=__SAMPLES__;
const log=m=>fetch('/log',{method:'POST',body:String(m)});
window.addEventListener('error',e=>log('ERR '+e.message+' '+e.lineno));
const W=Math.round(VW*PX),H=Math.round(VH*PX),TAU=Math.PI*2;
const R=new T.WebGLRenderer({antialias:false,alpha:true,preserveDrawingBuffer:true});R.setPixelRatio(1);R.setSize(W,H);R.setClearColor(0,0);R.autoClear=false;
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFShadowMap;R.toneMapping=T.NoToneMapping;document.body.append(R.domElement);
const gl=R.getContext();for(const x of['EXT_float_blend','OES_texture_float_linear','EXT_color_buffer_float'])gl.getExtension(x);
const S=new T.Scene(),V=(x,y,z)=>new T.Vector3(x,y,z),root=new T.Group();root.rotation.y=YAW;S.add(root);

// ── Shapes ────────────────────────────────────────────────────────────────
const {min,max,abs,sqrt,sin,cos,hypot,atan2,PI,floor,pow,sign,exp}=Math,cl=(x,a=0,b=1)=>min(b,max(a,x)),mix=(a,b,t)=>a+(b-a)*t,sm=(a,b,x)=>{const t=cl((x-a)/(b-a));return t*t*(3-2*t)};
const smin=(a,b,k)=>{const h=max(k-abs(a-b),0)/k;return min(a,b)-h*h*k*.25},smax=(a,b,k)=>-smin(-a,-b,k);
const ell=(cx,cy,cz,rx,ry,rz)=>(x,y,z)=>{x-=cx;y-=cy;z-=cz;const a=hypot(x/rx,y/ry,z/rz),b=hypot(x/rx/rx,y/ry/ry,z/rz/rz);return b<1e-6?-min(rx,ry,rz):a*(a-1)/b};
const ball=(cx,cy,cz,r)=>(x,y,z)=>hypot(x-cx,y-cy,z-cz)-r;
const cap=(a,b,r,q=r)=>{const d=[b[0]-a[0],b[1]-a[1],b[2]-a[2]],l=d[0]**2+d[1]**2+d[2]**2;return(x,y,z)=>{const t=cl(((x-a[0])*d[0]+(y-a[1])*d[1]+(z-a[2])*d[2])/l);return hypot(x-a[0]-d[0]*t,y-a[1]-d[1]*t,z-a[2]-d[2]*t)-mix(r,q,t)}};
const box=(cx,cy,cz,a,b,c,r)=>(x,y,z)=>{const p=abs(x-cx)-a+r,q=abs(y-cy)-b+r,s=abs(z-cz)-c+r;return hypot(max(p,0),max(q,0),max(s,0))+min(max(p,q,s),0)-r};
const ring=(cx,cy,cz,r,t,sq=1,flat=1)=>(x,y,z)=>hypot(hypot(x-cx,(z-cz)/sq)-r,(y-cy)/flat)*min(1,flat)-t*min(1,flat);
const join=(k,...f)=>(x,y,z)=>{let d=f[0](x,y,z);for(let i=1;i<f.length;i++)d=smin(d,f[i](x,y,z),k);return d};
const cut=(f,g,k=.05)=>(x,y,z)=>smax(f(x,y,z),-g(x,y,z),k),both=(f,g,k=.05)=>(x,y,z)=>smax(f(x,y,z),g(x,y,z),k);
const grow=(f,r)=>(x,y,z)=>f(x,y,z)-r;
// A lock of hair: thick where it starts, a point where it ends.
const lock=(pts,r0,r1,mid=1.12,n=9)=>{n*=2;const c=new T.CatmullRomCurve3(pts.map(p=>V(...p))),P=c.getPoints(n),r=i=>{const t=i/n;return mix(r0,r1,t*t)*(1+(mid-1)*sin(t*PI))},f=[];for(let i=0;i<n;i++)f.push(cap(P[i].toArray(),P[i+1].toArray(),r(i),r(i+1)));
 const b=new T.Box3().setFromPoints(P).expandByScalar(max(r0,r1)*mid+.02);
 return(x,y,z)=>{const q=max(b.min.x-x,x-b.max.x,b.min.y-y,y-b.max.y,b.min.z-z,z-b.max.z);if(q>.35)return q;let d=9;for(const g of f)d=min(d,g(x,y,z));return d}};
const many=(balls,k)=>(x,y,z)=>{let d=9;for(const[a,b,c,r]of balls){const e=hypot(x-a,y-b,z-c)-r;if(e<d+k)d=smin(d,e,k)}return d};
// Its skin, by surface nets.
function skin(f,[x0,y0,z0,x1,y1,z1],h=.026){const nx=Math.ceil((x1-x0)/h)+1,ny=Math.ceil((y1-y0)/h)+1,nz=Math.ceil((z1-z0)/h)+1,g=new Float32Array(nx*ny*nz),id=new Int32Array(nx*ny*nz).fill(-1),at=(i,j,k)=>i+nx*(j+ny*k),P=[],N=[],I=[];
 // (Coarse first: far from the skin nothing needs working out.)
 for(let k=0;k<nz;k++)for(let j=0;j<ny;j++){let i=0;while(i<nx){const d=f(x0+i*h,y0+j*h,z0+k*h);g[at(i,j,k)]=d;const s=Math.min(nx-i-1,Math.max(0,floor(abs(d)*.6/h)-2));for(let q=1;q<=s;q++)g[at(i+q,j,k)]=d;i+=s+1}}
 const E=[[0,1],[0,2],[0,4],[1,3],[1,5],[2,3],[2,6],[3,7],[4,5],[4,6],[5,7],[6,7]];
 for(let k=0;k<nz-1;k++)for(let j=0;j<ny-1;j++)for(let i=0;i<nx-1;i++){const c=[];let s=0;for(let q=0;q<8;q++){const v=g[at(i+(q&1),j+(q>>1&1),k+(q>>2))];c.push(v);if(v<0)s++}if(!s||s==8)continue;
  let a=0,b=0,e=0,n=0;for(const[p,q]of E){if(c[p]<0==c[q]<0)continue;const t=c[p]/(c[p]-c[q]);a+=mix(p&1,q&1,t);b+=mix(p>>1&1,q>>1&1,t);e+=mix(p>>2,q>>2,t);n++}
  id[at(i,j,k)]=P.length/3;P.push(x0+(i+a/n)*h,y0+(j+b/n)*h,z0+(k+e/n)*h)}
 for(let k=1;k<nz-1;k++)for(let j=1;j<ny-1;j++)for(let i=1;i<nx-1;i++){const v=g[at(i,j,k)]<0,F=(a,b,c,d,w)=>{if(a<0||b<0||c<0||d<0)return;w?I.push(a,b,c,a,c,d):I.push(a,c,b,a,d,c)};
  if(v!=g[at(i+1,j,k)]<0)F(id[at(i,j-1,k-1)],id[at(i,j,k-1)],id[at(i,j,k)],id[at(i,j-1,k)],v);
  if(v!=g[at(i,j+1,k)]<0)F(id[at(i-1,j,k-1)],id[at(i-1,j,k)],id[at(i,j,k)],id[at(i,j,k-1)],v);
  if(v!=g[at(i,j,k+1)]<0)F(id[at(i-1,j-1,k)],id[at(i,j-1,k)],id[at(i,j,k)],id[at(i-1,j,k)],v)}
 const e=.004;for(let q=0;q<P.length;q+=3){let x=P[q],y=P[q+1],z=P[q+2],a,b,c,l;for(let r=0;r<2;r++){a=f(x+e,y,z)-f(x-e,y,z);b=f(x,y+e,z)-f(x,y-e,z);c=f(x,y,z+e)-f(x,y,z-e);l=hypot(a,b,c)||1;if(r)break;const d=f(x,y,z);if(abs(d)<h){x-=a/l*d;y-=b/l*d;z-=c/l*d;P[q]=x;P[q+1]=y;P[q+2]=z}}N.push(a/l,b/l,c/l)}
 const o=new T.BufferGeometry();o.setAttribute('position',new T.Float32BufferAttribute(P,3));o.setAttribute('normal',new T.Float32BufferAttribute(N,3));o.setIndex(I);return o}

// ── What it is made of ────────────────────────────────────────────────────
const MS={};
const M=(tag,c='#ffffff',o={})=>{const k=tag+c+JSON.stringify(o);if(MS[k])return MS[k];const m=new T.MeshPhysicalMaterial({color:c,roughness:.72,side:T.DoubleSide,...o});m.userData.tag=tag;return MS[k]=m};
const SKIN=M('skin','#ffffff',{roughness:.62}),CLOTH=M('tint','#ffffff',{roughness:.86}),HAIR=M('hair','#ffffff',{roughness:.5}),P=(c,o)=>M('plain',c,o);
const mesh=(g,m,f)=>{const k=new T.Mesh(g,m);k.castShadow=k.receiveShadow=true;if(f)f(k);return k};
const B={body:[-1.1,-.05,-.8,1.1,1.75,.9],arm:[-1.6,.35,-.8,1.6,2.9,1],head:[-1.5,1.0,-1.5,1.5,3.5,1.4],hair:[-1.75,.35,-1.75,1.75,4.1,1.6]};
const clay=(f,m,b=B.body,h)=>mesh(skin(f,b,h),m);

// ── The head ──────────────────────────────────────────────────────────────
const HY=2.24,hd=join(.25,ell(0,HY+.06,-.02,.97,.9,.92),ell(0,HY-.24,.06,.9,.64,.82));
const headF=join(.05,hd,ell(-.97,HY-.12,-.02,.15,.2,.12),ell(.97,HY-.12,-.02,.15,.2,.12));
const nose=ell(0,HY-.16,.93,.105,.085,.1);
// A point of the face: [x] across, [y] up from the middle of the head.
function face(x,y,off=0){y+=HY;let z=1.6;for(let i=0;i<60;i++){const d=hd(x,y,z);z-=d*.8;if(d<.0005)break}const e=.003,n=V(hd(x+e,y,z)-hd(x-e,y,z),hd(x,y+e,z)-hd(x,y-e,z),hd(x,y,z+e)-hd(x,y,z-e)).normalize();return{p:V(x,y,z).addScaledVector(n,off),n}}
const stick=(x,y,a,b,c,m,turn=0,off=0)=>{const{p,n}=face(x,y,off),k=mesh(new T.SphereGeometry(1,40,28),m);k.scale.set(a,b,c);k.position.copy(p);k.quaternion.setFromUnitVectors(V(0,0,1),n);k.rotateZ(turn);return k};
const stroke=(pts,r,m,off=.012,taper=.5)=>{const c=new T.CatmullRomCurve3(pts.map(([x,y])=>face(x,y,off).p)),g=new T.Group(),n=40;const t=new T.TubeGeometry(c,n,r,12),p=t.attributes.position,q=t.attributes.normal;for(let i=0;i<=n;i++){const k=1-taper*pow(abs(i/n*2-1),2.2);for(let j=0;j<=12;j++){const o=i*13+j;p.setXYZ(o,p.getX(o)-q.getX(o)*r*(1-k),p.getY(o)-q.getY(o)*r*(1-k),p.getZ(o)-q.getZ(o)*r*(1-k))}}g.add(mesh(t,m));for(const e of[0,1]){const b=mesh(new T.SphereGeometry(r*(1-taper),14,10),m);b.position.copy(c.getPoint(e));g.add(b)}return g};
// A flat shape lying on the face: [f](u,v) gives a place on it.
const decal=(f,m,off=.01,nu=36,nv=14,alpha)=>{const P2=[],N2=[],C=[],I=[];for(let j=0;j<=nv;j++)for(let i=0;i<=nu;i++){const[x,y]=f(i/nu,j/nv),q=face(x,y,off);P2.push(...q.p.toArray());N2.push(...q.n.toArray());C.push(1,1,1,alpha?alpha(i/nu,j/nv):1)}for(let j=0;j<nv;j++)for(let i=0;i<nu;i++){const a=j*(nu+1)+i;I.push(a,a+1,a+nu+2,a,a+nu+2,a+nu+1)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(P2,3));g.setAttribute('normal',new T.Float32BufferAttribute(N2,3));g.setAttribute('color',new T.Float32BufferAttribute(C,4));g.setIndex(I);const k=mesh(g,m);k.castShadow=false;return k};
const INK='#2b1c1a',eyeM=P(INK,{roughness:.18}),lightM=P('#ffffff',{emissive:'#ffffff',emissiveIntensity:.75}),lineM=P('#3a221d',{roughness:.6}),browM=HAIR,IRIS=M('iris','#ffffff',{roughness:.25});
const EX=.37,EY=-.03;
const eye=(q,s=1)=>[stick(q*EX,EY,.118*s,.17*s,.05,eyeM),stick(q*EX,EY-.016,.09*s,.132*s,.026,IRIS,0,.034),stick(q*EX,EY-.006,.056*s,.088*s,.02,eyeM,0,.048),stick(q*EX-.035,EY+.065,.04*s,.05*s,.02,lightM,0,.06),stick(q*EX+.04,EY-.065,.02,.024,.014,lightM,0,.062)];
const shut=(q,up=1)=>[stroke([-.13,-.07,0,.07,.13].map(x=>[q*EX+x,EY-.02+up*(.08-.085*(x/.13)**2)]),.027,lineM,.012,.45)];
const lash=q=>[0,1,2].map(i=>stroke([[q*(EX+.07+.02*i),EY+.13-.05*i],[q*(EX+.13+.035*i),EY+.2-.075*i]],.017,lineM,.02,.6));
// What girls' eyes wear on top of any face: a soft lid line and lashes.
const lid=(q,s=1)=>[stroke([-1,-.6,0,.6,1].map(t=>[q*EX+t*.122*s,EY+(.05+.128*sqrt(max(0,1-t*t*.92)))*s]),.021,lineM,.03,.45),...[0,1,2].map(i=>stroke([[q*(EX+.075+.022*i),EY+.145-.045*i],[q*(EX+.15+.03*i),EY+.225-.08*i]],.019,lineM,.024,.6))];
const lidShut=(q,up=1)=>[0,1,2].map(i=>stroke([[q*(EX+.06+.035*i),EY+up*(.045-.035*i)-.02],[q*(EX+.1+.055*i),EY+(up>0?.1-.055*i:-.12+.03*i)]],.017,lineM,.02,.6));
const line2=P('#7a4a3c',{transparent:true,opacity:.6,roughness:.8,depthWrite:false}),crease=(pts,w=.012)=>stroke(pts,w,line2,.008,.7);
const oh=(w=.075,d=.095,y=-.45)=>[decal((u,v)=>{const a=u*TAU;return[cos(a)*v*w,y+sin(a)*v*d]},P('#7c2430',{roughness:.7}),.014),decal((u,v)=>{const a=u*TAU;return[cos(a)*v*w*.6,y-d*.45+sin(a)*v*d*.38]},P('#f47c7c'),.02)];
const brow=(q,y=.28,tilt=.025,w=.13)=>stroke([[q*(EX-w),EY+y+.0],[q*(EX-.01),EY+y+.045],[q*(EX+w),EY+y-tilt]],.031,browM,.014,.55);
const blush=q=>{const m=P('#ff6f6a',{emissive:'#ff5a5a',emissiveIntensity:.55,transparent:true,opacity:.36,vertexColors:true,depthWrite:false,roughness:1});return decal((u,v)=>[q*.6+cos(u*TAU)*v*.19,-.29+sin(u*TAU)*v*.12],m,.006,36,12,(u,v)=>1-sm(.25,1,v))};
const smile=(w=.21,d=.1,y=-.4,r=.022)=>stroke([-1,-.6,-.2,.2,.6,1].map(t=>[t*w,y-d*(1-t*t)]),r,lineM,.012,.4);
const grin=(w=.25,d=.2,y=-.36)=>{const e=t=>y+.03*t*t*1.2,g=[decal((u,v)=>{const t=u*2-1;return[t*w*(1-.12*v*v),mix(e(t),y-d*sqrt(max(0,1-t*t)),v)]},P('#7c2430',{roughness:.7}),.012),
 decal((u,v)=>{const t=(u*2-1)*.86;return[t*w,mix(e(t)-.004,e(t)-.062*sqrt(max(0,1-t*t)),v)]},P('#fffdf6',{roughness:.35,emissive:'#ffffff',emissiveIntensity:.4}),.018),
 decal((u,v)=>{const a=u*TAU;return[cos(a)*v*w*.5,y-d*.78+sin(a)*v*d*.2]},P('#f47c7c'),.017),stroke([-1,-.5,0,.5,1].map(t=>[t*w,e(t)]),.016,lineM,.014,.2)];return g};
const tongue=()=>decal((u,v)=>{const a=u*TAU;return[.05+cos(a)*v*.075,-.51+sin(a)*v*.075]},P('#f47c7c',{roughness:.5}),.02);
const freckle=()=>[-1,1].flatMap(q=>[[.44,-.2],[.54,-.25],[.63,-.2],[.5,-.31]].map(([x,y])=>stick(q*x,y,.018,.018,.006,P('#b06a45'))));
const FACES={
 smile:()=>({eyes:[-1,1].flatMap(q=>eye(q)),rest:[smile(),brow(-1),brow(1)]}),
 grin:()=>({eyes:[-1,1].flatMap(q=>eye(q,1.05)),rest:[...grin(),brow(-1,.3),brow(1,.3)]}),
 happy:()=>({eyes:[-1,1].flatMap(q=>shut(q)),rest:[...grin(.2,.16,-.38),brow(-1,.25),brow(1,.25)],same:1}),
 lashes:()=>({own:1,eyes:[-1,1].flatMap(q=>[...eye(q,1.05),...lash(q)]),rest:[smile(.16,.075),brow(-1,.3,.04,.11),brow(1,.3,.04,.11)]}),
 wink:()=>({eyes:[...eye(-1),...shut(1)],rest:[smile(.2,.09),tongue(),brow(-1,.31),brow(1,.22)]}),
 freckles:()=>({eyes:[-1,1].flatMap(q=>eye(q)),rest:[...grin(.2,.15,-.38),...freckle(),brow(-1),brow(1)]}),
 wow:()=>({s:1.12,eyes:[-1,1].flatMap(q=>eye(q,1.12)),rest:[...oh(),brow(-1,.36),brow(1,.36)]}),
 calm:()=>({shut:-1,eyes:[-1,1].flatMap(q=>shut(q,-1)),rest:[smile(.17,.07),brow(-1,.24),brow(1,.24)],same:1}),
 cheeky:()=>({eyes:[-1,1].flatMap(q=>eye(q)),rest:[stroke([[-.13,-.44],[-.02,-.47],[.1,-.45],[.22,-.36]],.023,lineM,.012,.4),crease([[.27,-.3],[.29,-.36],[.27,-.41]],.013),brow(-1,.22,.0),brow(1,.36,.03)]}),
 gap:()=>({s:1.05,eyes:[-1,1].flatMap(q=>eye(q,1.05)),rest:[...grin(.23,.19,-.36),decal((u,v)=>[(u-.5)*.055,-.362-.058*v],P('#7c2430'),.026),...freckle(),brow(-1,.3),brow(1,.3)]}),
 lips:()=>({s:1.03,eyes:[-1,1].flatMap(q=>eye(q,1.03)),rest:[
  decal((u,v)=>{const t=u*2-1,k=1-t*t;return[t*.17,-.425+.055*t*t+mix(.05*sqrt(max(0,k))*(1-.35*exp(-t*t*40)),-.062*sqrt(max(0,k)),v)]},P('#d9405a',{roughness:.3}),.016),
  stroke([-1,-.5,0,.5,1].map(t=>[t*.15,-.425+.05*t*t]),.01,P('#8a2438'),.024,.4),brow(-1,.3,.035,.12),brow(1,.3,.035,.12)]}),
 kind:()=>({eyes:[-1,1].flatMap(q=>eye(q,.96)),s:.96,rest:[smile(.23,.11),...[-1,1].flatMap(q=>[crease([[q*.3,-.29],[q*.35,-.37],[q*.34,-.46]],.014),crease([[q*.55,.02],[q*.63,.06]]),crease([[q*.56,-.04],[q*.65,-.05]]),crease([[q*.27,-.24],[q*.37,-.265],[q*.46,-.24]],.011)]),crease([[-.2,.42],[0,.44],[.2,.42]],.011),brow(-1,.27),brow(1,.27)]}),
 shy:()=>({eyes:[-1,1].flatMap(q=>eye(q,.95)),s:.95,rest:[stroke([[-.1,-.4],[-.05,-.435],[0,-.41],[.05,-.435],[.1,-.4]],.02,lineM,.012,.4),blush(-1),blush(1),brow(-1,.27,-.03),brow(1,.27,-.03)]}),
};

// ── Beards ────────────────────────────────────────────────────────────────
const tache=q=>lock([[q*.02,HY-.29,1.0],[q*.18,HY-.3,.97],[q*.33,HY-.37,.88],[q*.42,HY-.3,.82]],.085,.02,1.25);
const jaw=(lo,hi)=>{const o=grow(hd,.05);return(x,y,z)=>{const r=y-HY,top=-.36+.3*sm(.4,.92,abs(x));let d=o(x,y,z)-.013*sin(atan2(x,z)*26+1.5*sin(y*7));d=smax(d,r-top,.07);d=smax(d,-z-.02-.1*(r+.4),.08);const m=ell(0,HY-.43,1,.25,.11,.4)(x,y,z);return smax(d,-m,.05)}};
const BEARDS={
 moustache:()=>clay(join(.05,tache(-1),tache(1)),HAIR,B.head,.02),
 beard:()=>clay(join(.05,jaw(),tache(-1),tache(1),ell(0,HY-.8,.5,.3,.13,.24)),HAIR,B.head,.022),
 goatee:()=>{const o=grow(hd,.06),m=ell(0,HY-.4,1,.3,.17,.5);return clay(join(.05,(x,y,z)=>smax(smax(o(x,y,z)-.01*sin(x*40),hypot(x*1.05,(y-HY+.62)*.95)-.27,.08),-m(x,y,z),.05)+(z<0?1:0),tache(-1),tache(1)),HAIR,B.head,.02)},
};

// ── Hair ──────────────────────────────────────────────────────────────────
// A cap of hair over the head: [t] thick, open where the face is.
const strands=(n,a,wx=0,wz=-.15)=>(x,y,z)=>{const q=atan2(x-wx,z-wz);return a*sin(q*n+2.2*sin(y*3.1+q*2))*sm(.05,.4,hypot(x-wx,z-wz))};
const crown=(t,{line=.36,side=.62,low=-.5,k=.1,n=17,a=.02,wx=0,tall=0}={})=>{const o=grow(hd,t),w=strands(n,a,wx);return(x,y,z)=>{const r=y-HY;let d=o(x,y-tall*sm(0,.9,r)*.5,z)+w(x,r,z);
  // The face is open below the hair line, and round to the ears.
  const f=max(r-(line-.55*max(0,abs(x)-side)*1.4),abs(x)-.96,-(z-.12-.35*sm(-.1,.5,-r)));d=smax(d,-f,k);return smax(d,low-r+.35*max(0,z),k)}};
const rel=(...p)=>p.map(([x,y,z])=>[x,HY+y,z]);
const spots=(n,keep,r,size)=>{const o=[];for(let i=0;i<n;i++){const y=1-2*(i+.5)/n,q=i*2.39996,s=sqrt(1-y*y),x=cos(q)*s,z=sin(q)*s;if(keep(x,y,z))o.push([x*r*.98,HY+.03+y*r*.95,z*r*.96,size*(1+.18*sin(i*12.9))])}return o};
const HAIRS={
 short:()=>join(.07,crown(.12,{line:.42,low:-.28}),
  lock(rel([.42,.8,.5],[.1,.8,.8],[-.36,.6,.86],[-.78,.24,.62]),.2,.05),lock(rel([.44,.82,.42],[.2,.9,.62],[-.25,.78,.76],[-.72,.5,.58]),.2,.07),
  lock(rel([.4,.78,.56],[.62,.66,.66],[.82,.4,.52],[.94,.08,.3]),.16,.05),lock(rel([.4,.86,.3],[-.1,1.02,.3],[-.6,.8,.2],[-.95,.4,.1]),.2,.1),lock(rel([.3,.72,.66],[0,.64,.9],[-.3,.45,.95],[-.5,.3,.9]),.13,.03)),
 spiky:()=>join(.06,crown(.1,{line:.44,low:-.25}),...[[-.62,.55,.5,-.95,.98,.5],[-.3,.78,.55,-.5,1.32,.5],[.05,.82,.55,.05,1.46,.45],[.36,.78,.5,.55,1.34,.4],[.66,.55,.42,1.02,.98,.3],[-.45,.8,.05,-.72,1.3,-.1],[0,.95,.1,-.08,1.5,-.05],[.45,.8,.05,.72,1.28,-.1],[-.85,.3,0,-1.22,.55,-.1],[.85,.3,0,1.22,.55,-.1],[0,.7,-.6,0,1.15,-.95]].map(([a,b,c,d,e,f])=>lock(rel([a,b,c],[(a+d)/2-.02,(b+e)/2+.05,(c+f)/2+.04],[d,e,f]),.25,.025,1.02)),
  ...[[-.5,.3],[-.17,.22],[.17,.25],[.5,.32]].map(([x,y],i)=>lock(rel([x*.9,.72,.62],[x*1.05,.55,.86],[x*1.15+.05,y+.05,.96-x*x*.35]),.16,.02))),
 curly:()=>join(.05,crown(.1,{line:.46,low:-.3,a:0}),many(spots(120,(x,y,z)=>y>-.28&&!(z>.35&&y<.44-.5*max(0,abs(x)-.55)),1.03,.2),.05)),
 afro:()=>{const o=join(.1,crown(.12,{line:.5,low:-.35,a:0}),cut(ell(0,HY+.32,-.18,1.36,1.2,1.2),(x,y,z)=>max(y-HY-.46,abs(x)-.98,-(z+.06)),.14)),b=spots(420,()=>1,1,1);return(x,y,z)=>{let d=o(x,y,z);if(d>.2)return d-.05;const e=sm(.02,.3,hypot(x,(y-HY)*.9,max(0,z))-.75);return d-e*(.03*sin(x*15+1.3*sin(y*9))*sin(y*15+sin(z*8))*sin(z*15+cos(x*7))+.008*sin(x*30)*sin(y*29)*sin(z*31))}},
 bob:()=>{const sh=(x,y,z)=>{const r=y-HY,o=ell(0,HY-.12,-.12,1.2,.98,1.06)(x,y,z)+strands(20,.014)(x,r,z);const f=max(r-.4,abs(x)-.83+.1*sm(-.3,-.8,r),-(z-.1));return smax(smax(o,-f,.1),-.8-r+.2*z,.12)};
  return join(.06,crown(.13,{line:.36,low:-.4}),sh,...[-.7,-.5,-.3,-.1,.1,.3,.5,.7].map((x,i)=>lock(rel([x*.5,.85,.5],[x*.9,.68,.84],[x*1.06,.27-.03*(i%2),1.0-x*x*.4]),.17,.12)))},
 long:()=>join(.07,crown(.13,{line:.4,low:-.5}),...[-1,1].flatMap(q=>[lock(rel([q*.12,.84,.35],[q*.62,.68,.56],[q*.93,.1,.42],[q*.98,-.7,.36],[q*.86,-1.42,.42]),.2,.09,1.2,14),lock(rel([q*.3,.84,.05],[q*.9,.45,.1],[q*1.04,-.4,-.05],[q*.98,-1.3,-.05]),.24,.14,1.12,12)]),
  both(ell(0,HY-.55,-.42,1.08,1.35,.62),(x,y,z)=>-1.45-(y-HY)+.06*sin(x*13),.1),ell(0,HY+.6,-.08,.72,.44,.7),lock(rel([.1,.86,.45],[-.25,.76,.75],[-.62,.45,.78],[-.86,.05,.6]),.17,.05),lock(rel([.12,.86,.45],[.4,.76,.7],[.7,.45,.72],[.9,.05,.52]),.16,.05)),
 wavy:()=>join(.07,crown(.14,{line:.42,low:-.5}),...[-1,1].flatMap(q=>[0,1,2].map(i=>{const z=.42-.38*i,s=i*.9;return lock(rel([q*.2,.9,.3-.2*i],[q*.86,.55,z],[q*(1.18+.05*sin(s)),.08,z],[q*(1.02),-.32,z+.06],[q*(1.24),-.7,z],[q*1.02,-1.08,z+.08],[q*1.14,-1.34,z+.02]),.22,.06,1.1,16)})),
  both(ell(0,HY-.5,-.42,1.1,1.3,.6),(x,y,z)=>-1.35-(y-HY)+.06*sin(x*11),.1),lock(rel([-.35,.88,.4],[.05,.86,.76],[.5,.62,.8],[.86,.2,.58],[1.02,-.06,.4]),.2,.07),lock(rel([-.35,.88,.4],[-.55,.7,.7],[-.8,.4,.62],[-.98,.05,.4]),.17,.06)),
 ponytail:()=>join(.05,crown(.09,{line:.47,low:-.42,n:22,a:.016}),lock(rel([.2,.86,.5],[-.2,.8,.74],[-.62,.52,.74],[-.92,.05,.42]),.15,.03),lock(rel([.2,.86,.5],[.5,.74,.68],[.78,.42,.6],[.93,.02,.36]),.13,.03),ball(.52,HY+.88,-.42,.2),lock(rel([.52,.88,-.42],[.98,1.22,-.5],[1.4,.8,-.5],[1.36,.05,-.42],[1.22,-.42,-.3]),.21,.03,1.45,16)),
 bun:()=>join(.045,crown(.09,{line:.46,low:-.42,n:22,a:.016}),(x,y,z)=>ell(0,HY+1.12,-.12,.42,.37,.4)(x,y,z)+.018*sin(atan2(x,z+.12)*3+y*22),lock(rel([.05,.86,.5],[-.35,.74,.74],[-.72,.44,.66],[-.94,0,.36]),.14,.03),lock(rel([.05,.86,.5],[.4,.76,.72],[.74,.44,.62],[.94,0,.34]),.14,.03),lock(rel([-.93,.05,.36],[-1.0,-.2,.36],[-.93,-.46,.4]),.05,.012)),
 pigtails:()=>join(.05,crown(.1,{line:.42,low:-.4,n:20,a:.015}),...[-1,1].flatMap(q=>[ball(q*1.0,HY+.42,-.2,.17),lock(rel([q*1.0,.42,-.2],[q*1.38,.5,-.1],[q*1.5,.02,.02],[q*1.3,-.52,.1]),.2,.03,1.5,14)]),...[-.55,-.2,.2,.55].map(x=>lock(rel([x*.4,.86,.5],[x*.9,.68,.82],[x*1.12,.34,.98-x*x*.36]),.16,.05))),
 braids:()=>join(.045,crown(.11,{line:.46,low:-.42,n:20,a:.015}),lock(rel([0,.92,.4],[-.36,.78,.74],[-.76,.42,.64],[-.96,-.05,.34]),.16,.06),lock(rel([0,.92,.4],[.36,.78,.74],[.76,.42,.64],[.96,-.05,.34]),.16,.06),...[-1,1].map(q=>many([...Array(8)].flatMap((_,i)=>[[q*(1.0-.05*i*(i>3?.8:.2))+.055*(i%2?1:-1),HY-.28-i*.155,.3+.05*sin(i*.6),.145-.006*i]]),.03)),...[-1,1].map(q=>lock(rel([q*.86,-1.52,.32],[q*.84,-1.66,.33],[q*.84,-1.8,.32]),.09,.03))),
 sides:()=>many(spots(170,(x,y,z)=>y>-.36&&y<.26&&z<.34&&(abs(x)>.6||z<0),1.01,.18),.06),

 // 2026-12-27: more to choose from.
 buzz:()=>crown(.05,{line:.5,low:-.3,a:.004,n:60}),
 fade:()=>join(.05,crown(.045,{line:.5,low:-.24,a:0}),many(spots(230,(x,y,z)=>y>.5||(y>.38&&z>.2&&y>.5-.2*z),1.05,.135),.04)),
 parted:()=>join(.05,crown(.1,{line:.47,low:-.3,n:24,a:.012}),lock(rel([.42,.88,.3],[-.05,1.08,.34],[-.6,.86,.26],[-.98,.3,.12]),.24,.12),lock(rel([.44,.84,.52],[0,.98,.7],[-.5,.78,.7],[-.93,.26,.42]),.2,.08),lock(rel([.42,.78,.66],[.02,.82,.86],[-.42,.66,.84],[-.84,.3,.6]),.13,.04),lock(rel([.5,.84,.5],[.76,.68,.5],[.95,.28,.32],[.97,-.08,.2]),.15,.06)),
 quiff:()=>join(.06,crown(.06,{line:.47,low:-.27,n:30,a:.008}),...[-.58,-.3,0,.3,.58].map((x,i)=>lock(rel([x*.95,.62-.12*x*x,.74],[x*1.12-.03,.92,.92-.3*x*x],[x*1.05-.05,1.2-.35*x*x,.55],[x*.9,1.14-.3*x*x,-.05],[x*.8,.95,-.5]),.23,.07,1.08,12))),
 mohawk:()=>join(.05,crown(.04,{line:.52,low:-.22,a:.003,n:60}),...[...Array(8)].map((_,i)=>{const a=(50+i*18)*PI/180,c=cos(a),n=sin(a);return lock(rel([0,n*.8,c*.8],[.02*(i%2?1:-1),n*1.14,c*1.14-.03],[0,n*1.42+.03,c*1.36-.14]),.23,.06,1.02)})),
 locs:()=>join(.03,crown(.1,{line:.47,low:-.4,a:0}),...[...Array(17)].map((_,i)=>{const a=(52+i*16)*PI/180,x=sin(a),z=cos(a),l=-.52-.1*(i%3);return lock(rel([x*.35,.94,z*.35],[x*.92,.62,z*.88],[x*1.1,.05,z*1.02],[x*1.08+.03*(i%2?1:-1),l,z*1.0]),.125,.095,1.05,9)}),...[-.62,-.32,-.02,.28,.58].map((x,i)=>lock(rel([x*.4,.94,.35],[x*.95,.78,.72],[x*1.15+.08,.44-.04*(i%2),.97-x*x*.4]),.125,.085))),
 pixie:()=>join(.05,crown(.1,{line:.42,low:-.36,n:22,a:.015}),lock(rel([.5,.8,.45],[.12,.94,.72],[-.42,.62,.9],[-.8,.2,.68]),.2,.03),lock(rel([.5,.84,.3],[-.1,1.06,.45],[-.7,.72,.5],[-1.0,.14,.3]),.22,.06),lock(rel([.52,.78,.5],[.78,.56,.56],[.95,.1,.4],[.9,-.2,.46]),.14,.02),lock(rel([-.95,.2,.3],[-1.0,-.12,.36],[-.88,-.36,.46]),.12,.02),lock(rel([.4,.76,.62],[.12,.74,.86],[-.2,.5,.96]),.12,.02)),
 bangs:()=>join(.05,crown(.13,{line:.34,low:-.5}),...[-1,1].flatMap(q=>[lock(rel([q*.2,.88,.2],[q*.88,.55,.42],[q*1.02,-.1,.4],[q*1.0,-.8,.34],[q*.98,-1.4,.36]),.2,.15,1.1,14),lock(rel([q*.3,.84,.0],[q*.98,.45,.05],[q*1.1,-.4,-.05],[q*1.06,-1.4,-.05]),.22,.17,1.08,12)]),
  both(ell(0,HY-.55,-.42,1.1,1.4,.62),(x,y,z)=>-1.46-(y-HY),.05),...[-.72,-.54,-.36,-.18,0,.18,.36,.54,.72].map(x=>lock(rel([x*.45,.88,.45],[x*.92,.7,.84],[x*1.02,.24,1.0-x*x*.42]),.15,.115))),
 curlylong:()=>join(.045,crown(.13,{line:.42,low:-.5,a:0}),many([...spots(80,(x,y,z)=>y>-.4&&!(z>.3&&y<.44-.5*max(0,abs(x)-.55)),1.06,.25),...[-1,1].flatMap(q=>[...Array(24)].map((_,i)=>{const c=i%3,w=floor(i/3);return[q*(1.04+.2*sin(i*2.3+w)+.05*c),HY-.1-w*.165+.05*sin(i*5),.36-c*.32+.1*cos(i*1.7+w),.19+.06*sin(i*3.1)]})),...[...Array(30)].map((_,i)=>[(i%6-2.5)*.36,HY-.35-floor(i/6)*.24,-.6+.05*sin(i*3),.26])],.045)),
 buns:()=>join(.045,crown(.09,{line:.46,low:-.42,n:22,a:.016}),...[-1,1].flatMap(q=>[(x,y,z)=>ell(q*.72,HY+.98,-.1,.37,.35,.36)(x,y,z)+.017*sin(atan2(x-q*.72,z+.1)*3*q+(y-HY)*22),lock(rel([0,.92,.42],[q*.36,.78,.74],[q*.76,.42,.64],[q*.96,-.02,.34]),.15,.03),lock(rel([q*.95,.05,.36],[q*1.02,-.2,.38],[q*.93,-.48,.42]),.055,.012)])),
 puffs:()=>{const o=join(.05,crown(.09,{line:.47,low:-.4,a:.006,n:40}),...[-1,1].map(q=>lock(rel([0,.94,.4],[q*.36,.8,.72],[q*.74,.5,.62],[q*.9,.35,.2]),.12,.08))),b=[-1,1].map(q=>ell(q*1.08,HY+.68,-.18,.55,.54,.5));return(x,y,z)=>{const h=o(x,y,z);let d=min(b[0](x,y,z),b[1](x,y,z));if(d<.2)d-=.03*sin(x*17+1.3*sin(y*9))*sin(y*17+sin(z*8))*sin(z*17+cos(x*7))+.008*sin(x*32)*sin(y*31)*sin(z*33);return smin(h,d,.05)}},
 halfup:()=>join(.06,crown(.12,{line:.44,low:-.5,n:22,a:.016}),(x,y,z)=>ell(0,HY+1.1,-.2,.33,.3,.32)(x,y,z)+.016*sin(atan2(x,z+.2)*3+y*24),...[-1,1].flatMap(q=>[lock(rel([q*.06,.9,.4],[q*.45,.78,.7],[q*.82,.42,.62],[q*.98,.1,.2]),.16,.08),lock(rel([q*.4,.7,-.1],[q*.98,.35,.12],[q*1.06,-.3,.2],[q*.98,-.9,.26],[q*1.08,-1.36,.3]),.2,.05,1.2,14)]),both(ell(0,HY-.52,-.42,1.06,1.3,.6),(x,y,z)=>-1.38-(y-HY)+.06*sin(x*12),.1)),
 sidebraid:()=>join(.045,crown(.11,{line:.44,low:-.45,n:20,a:.015}),lock(rel([-.4,.88,.4],[.02,.88,.76],[.5,.62,.8],[.9,.12,.52],[.98,-.3,.4]),.18,.1),lock(rel([-.4,.88,.4],[-.66,.66,.62],[-.92,.2,.46],[-.96,-.2,.3]),.15,.06),lock(rel([.98,.1,-.1],[1.0,-.25,.2],[.95,-.45,.4]),.24,.16),many([...Array(8)].flatMap((_,i)=>[[.95-.035*i+.075*(i%2?1:-1),HY-.45-i*.15,.42+.03*i,.17-.008*i]]),.03),lock(rel([.7,-1.68,.64],[.68,-1.84,.65],[.67,-1.98,.64]),.1,.03)),
 updo:()=>join(.05,crown(.17,{line:.46,low:-.36,n:16,a:.022}),(x,y,z)=>ell(0,HY+1.06,-.36,.52,.4,.46)(x,y,z)+.022*sin(atan2(x,z+.36)*2+y*17),...[-1,1].map(q=>lock(rel([q*.05,.92,.5],[q*.45,.86,.74],[q*.86,.5,.58],[q*1.04,.05,.24]),.2,.1)),lock(rel([-.3,.86,.62],[0,.84,.84],[.4,.66,.84]),.13,.05)),
 curls:()=>join(.05,crown(.13,{line:.44,low:-.3,a:0}),many(spots(74,(x,y,z)=>y>-.34&&!(z>.3&&y<.4-.6*max(0,abs(x)-.6)),1.1,.29),.045)),
};
// Under a hat only what comes out below its band is left.
const band=(x,y,z)=>y-HY-.34-.16*z,under=f=>(x,y,z)=>smax(f(x,y,z),band(x,y,z)-.02,.12);
const TIES={sidebraid:()=>[mesh(new T.TorusGeometry(.085,.045,12,24),P('#ffc93c'),m=>{m.position.set(.71,HY-1.66,.64);m.rotation.x=PI/2})],ponytail:()=>[mesh(new T.TorusGeometry(.17,.06,14,30),P('#ff6b5e'),m=>{m.position.set(.62,HY+.98,-.44);m.lookAt(2,HY+2.1,-.6)})],pigtails:()=>[-1,1].map(q=>mesh(new T.TorusGeometry(.15,.06,14,30),P('#ffc93c'),m=>{m.position.set(q*1.11,HY+.46,-.18);m.lookAt(q*3,HY+.7,.1)})),braids:()=>[-1,1].map(q=>mesh(new T.TorusGeometry(.075,.04,12,24),P('#ff6b5e'),m=>{m.position.set(q*.855,HY-1.5,.32);m.rotation.x=PI/2}))};

// ── Hats ──────────────────────────────────────────────────────────────────
// Made upright round the head's middle, then set on it leaning back a little.
const lathe=(pts,m,n=64)=>mesh(new T.LatheGeometry(new T.SplineCurve(pts.map(p=>new T.Vector2(...p))).getPoints(60),n),m);
const hatG=(lean=-.16,y=.36)=>{const g=new T.Group();g.position.set(0,HY+y,-.02);g.rotation.x=lean;return g};
const TINT=M('tint','#ffffff',{roughness:.8}),dome=(r,h,m,pow2=2.4,low=0)=>{const p=[];for(let i=0;i<=40;i++){const a=i/40*PI/2;p.push(new T.Vector2(max(.0001,r*pow(cos(a),2/pow2)),low+(h-low)*pow(sin(a),2/pow2)))}return mesh(new T.LatheGeometry(p,72),m)};
const torus=(r,t,m,y=0,sy=1)=>mesh(new T.TorusGeometry(r,t,18,80),m,k=>{k.rotation.x=PI/2;k.position.y=y;k.scale.z=sy});
// A hair band over the top of the head, for ears to sit on.
const band2=m=>{const g=new T.Group();g.position.set(0,HY,-.05);const c=new T.CatmullRomCurve3([...Array(17)].map((_,i)=>{const a=.05+i/16*(PI-.1);return V(cos(a)*1.12,sin(a)*1.14-.02,0)}));g.add(mesh(new T.TubeGeometry(c,60,.06,14),m));return g};
const HATS={
 cap(){const g=hatG();g.add(dome(1.09,.92,TINT,2.3,-.06),torus(1.085,.045,TINT,-.03,1.3));
  const f=both(both((x,y,z)=>hypot(x/1.02,(z-.62)/1.06)-1+0,(x,y,z)=>abs(y+.03+.16*x*x+.34*(z-1.0))-.035,.03),(x,y,z)=>.8-z-.28*x*x,.04);g.add(mesh(skin(f,[-1.2,-.6,.2,1.2,.3,1.9],.024),TINT));g.add(mesh(new T.SphereGeometry(.1,20,14),TINT,m=>{m.position.y=.93;m.scale.y=.6}));
  for(let i=0;i<6;i++){const a=i/6*TAU+PI/6,c=new T.CatmullRomCurve3([...Array(12)].map((_,k)=>{const t=k/11*PI/2;return V(cos(a)*1.098*pow(cos(t),.87),-.04+.97*pow(sin(t),.87),sin(a)*1.098*pow(cos(t),.87))}));g.add(mesh(new T.TubeGeometry(c,30,.012,6),TINT))}
  const t=tileG(.42);t.position.set(0,.42,1.03);t.rotation.x=-.42;g.add(t);return[g]},
 beanie(){const g=hatG(-.2,.3),f=(x,y,z)=>{const q=atan2(x,z);return ell(0,.08,0,1.12,1.02,1.1)(x,y,z)-.022*abs(sin(q*16))*sm(1.05,.6,y)};g.add(mesh(skin(both(f,(x,y,z)=>-y,.03),[-1.3,-.1,-1.3,1.3,1.2,1.3],.024),TINT));
  const b=(x,y,z)=>{const q=atan2(x,z),r=hypot(x,z)-1.12;return hypot(max(abs(r)-.05,0),max(abs(y-.03)-.13,0))-.06-.016*sin(q*42)};g.add(mesh(skin(b,[-1.35,-.3,-1.35,1.35,.35,1.35],.022),P('#fff4de',{roughness:.95})));
  const p=many([...Array(90)].map((_,i)=>{const y=1-2*(i+.5)/90,q=i*2.4,s=sqrt(1-y*y);return[cos(q)*s*.23,1.2+y*.23,sin(q)*s*.23,.075]}),.02);g.add(mesh(skin(p,[-.4,.8,-.4,.4,1.6,.4],.02),P('#fff4de',{roughness:.95})));return[g]},
 straw(){const g=hatG(-.2,.34),m=P('#f0cd7e',{roughness:.8}),w=new T.LatheGeometry([...Array(61)].map((_,i)=>{const t=i/60;return new T.Vector2(1.0+t*.78,-.02+.05*sin(t*3)-.16*t*t)}),90),p=w.attributes.position;for(let i=0;i<p.count;i++){const a=atan2(p.getX(i),p.getZ(i)),r=hypot(p.getX(i),p.getZ(i));p.setY(i,p.getY(i)+(r-1)*.09*sin(a*3+1))}w.computeVertexNormals();g.add(mesh(w,m));
  const d=dome(1.05,.8,m,2.9,-.02),q=d.geometry.attributes.position;for(let i=0;i<q.count;i++){const k=1+.009*sin(q.getY(i)*70);q.setX(i,q.getX(i)*k);q.setZ(i,q.getZ(i)*k)}d.geometry.computeVertexNormals();g.add(d);g.add(mesh(new T.CylinderGeometry(1.066,1.085,.2,72,1,true),TINT,k=>{k.position.y=.1}));
  g.add(mesh(new T.TorusGeometry(1.76,.032,10,90),m,k=>{k.rotation.x=PI/2;k.position.y=-.175;k.visible=false}));return[g]},
 explorer(){const g=hatG(-.17,.33),m=P('#cfa76a',{roughness:.85}),w=new T.LatheGeometry([...Array(41)].map((_,i)=>{const t=i/40;return new T.Vector2(1.0+t*.6,0-.1*t+.03*sin(t*PI))}).concat([...Array(12)].map((_,i)=>{const a=i/11*PI;return new T.Vector2(1.6+.035*sin(a),-.1-.035+.035*cos(a))}),[...Array(20)].map((_,i)=>{const t=1-i/19;return new T.Vector2(1.0+t*.6,-.07-.1*t+.03*sin(t*PI))})),90),p=w.attributes.position;for(let i=0;i<p.count;i++){const x=p.getX(i),z=p.getZ(i),r=hypot(x,z);p.setY(i,p.getY(i)+max(0,r-1)*.62*pow(abs(x)/r,3))}w.computeVertexNormals();g.add(mesh(w,m));
  const f=(x,y,z)=>smax(ell(0,-.05,0,1.05,.98,1.03)(x,y,z),-ell(0,1.12,.25,.22,.42,.95)(x,y,z),.28);g.add(mesh(skin(both(f,(x,y,z)=>-y-.03,.03),[-1.2,-.1,-1.2,1.2,1.1,1.2],.024),m));g.add(mesh(new T.CylinderGeometry(1.045,1.075,.2,72,1,true),TINT,k=>{k.position.y=.09}));
  g.add(mesh(new T.TorusGeometry(.09,.026,12,24),P('#ffd257',{roughness:.3}),k=>{k.position.set(-.55,.1,.93);k.rotation.y=-.53}));return[g]},
 wizard(){const g=hatG(-.12,.32),n=70,P2=[...Array(9)].map((_,i)=>{const t=i/8;return V(.5*t*t*t+.05*sin(t*5),1.75*t-.28*t*t*t,-.16*t)}),c=new T.CatmullRomCurve3(P2),t=new T.TubeGeometry(c,n,1,48),p=t.attributes.position;for(let i=0;i<=n;i++){const k=i/n,o=c.getPointAt(k),r=1.04*pow(1-k,.86)+.03-.028*sm(.0,.1,abs(sin(k*9)))*(1-k);for(let j=0;j<=48;j++){const q=i*49+j;p.setXYZ(q,o.x+(p.getX(q)-o.x)*r,o.y+(p.getY(q)-o.y)*r,o.z+(p.getZ(q)-o.z)*r)}}t.computeVertexNormals();g.add(mesh(t,TINT));
  const w=new T.LatheGeometry([...Array(41)].map((_,i)=>{const t=i/40;return new T.Vector2(.98+t*.68,.02-.1*t*t+.03*sin(t*PI))}),90),q=w.attributes.position;for(let i=0;i<q.count;i++){const a=atan2(q.getX(i),q.getZ(i)),r=hypot(q.getX(i),q.getZ(i));q.setY(i,q.getY(i)+(r-1)*.14*sin(a*4))}w.computeVertexNormals();g.add(mesh(w,TINT));
  g.add(mesh(new T.CylinderGeometry(1.035,1.1,.19,72,1,true),P('#ffc93c'),k=>{k.position.y=.12}));for(const[a,y,s]of[[-.5,.62,.17],[.35,.5,.12],[.05,1.0,.11]]){const r=1.04*pow(1-y/1.5,.86)+.05,k=starG(s,'#ffd257');k.position.set(sin(a)*r+.03,y,cos(a)*r);k.rotation.set(-.5,a,.2);g.add(k)}return[g]},
 crown(){const g=hatG(-.14,.5),m=P('#ffc426',{roughness:.3}),n=8,f=(x,y,z)=>{const q=atan2(x,z)+PI/n,r=hypot(x,z)-.93-.1*y,k=abs(((q/TAU*n)%1+1)%1-.5)*2,top=.16+.44*pow(k,1.15)*sm(-.35,.05,z);return max(hypot(max(abs(r)-.02,0),0)-.028,smax(y-top,-.12-y,.04))*.8};g.add(mesh(skin(f,[-1.2,-.3,-1.2,1.2,.8,1.2],.02),m));g.add(torus(.935,.055,m,-.09));
  for(let i=0;i<n;i++){const a=(i+.5)/n*TAU;if(cos(a)>0)g.add(mesh(new T.SphereGeometry(.075,18,14),m,k=>{k.position.set(sin(a)*.99,.63,cos(a)*.99)}));g.add(mesh(new T.SphereGeometry(.08,20,14),i%2?TINT:P('#fff4de',{roughness:.25}),k=>{k.position.set(sin(a)*.975,.12,cos(a)*.975);k.scale.set(1,1.2,.7);k.rotation.y=a}))}return[g]},
 party(){const g=hatG(-.06,.72),c=mesh(new T.ConeGeometry(.5,.98,64,40,true),TINT,k=>{k.position.y=.53});g.add(c);for(let i=0;i<22;i++){const t=.06+.82*i/21,a=i*2.4,r=.5*(1-t)+.006;g.add(mesh(new T.SphereGeometry(.052,16,12),P(['#fff4de','#ffc93c','#5fc3ea'][i%3]),k=>{k.position.set(sin(a)*r,.04+t*.98,cos(a)*r)}))}
  g.add(mesh(skin(many([...Array(50)].map((_,i)=>{const y=1-2*(i+.5)/50,q=i*2.4,s=sqrt(1-y*y);return[cos(q)*s*.13,1.04+y*.13,sin(q)*s*.13,.05]}),.015),[-.25,.8,-.25,.25,1.3,.25],.016),P('#ffc93c')));g.add(mesh(skin(many([...Array(26)].map((_,i)=>[sin(i/26*TAU)*.5,.05,cos(i/26*TAU)*.5,.075]),.02),[-.65,-.1,-.65,.65,.2,.65],.018),P('#fff4de')));g.rotation.z=-.16;g.position.x=.1;return[g]},
 flowers(){const g=hatG(-.2,.47);const n=15;for(let i=0;i<n;i++){const a=i/n*TAU,r=1.05,k=flowerG(['tint','#fff4de','#ffc93c','tint','#ff9ec0'][i%5],.2+.03*sin(i*5));k.position.set(sin(a)*r,.02*sin(i*7),cos(a)*r);k.rotation.y=a;g.add(k);for(const s of[-1,1])g.add(mesh(new T.SphereGeometry(1,16,10),P('#5da84a'),l=>{const b=a+.21;l.position.set(sin(b)*1.03,.1*s,cos(b)*1.03);l.scale.set(.06,.12,.03);l.rotation.set(0,b,s*.7)}))}return[g]},
 bow(){const g=new T.Group();g.position.set(-.42,HY+.93,.36);g.rotation.set(-.5,-.3,.3);const f=q=>(x,y,z)=>{x*=q;const w=.1+.42*cl(x/.5);return smax(ell(.3,0,0,.33,w*.62,.17)(x,y,z),-ell(.36,0,.13,.17,.13,.1)(x,y,z),.06)};for(const q of[-1,1]){g.add(mesh(skin(f(q),[-.7,-.4,-.3,.7,.4,.3],.018),TINT))}g.add(mesh(new T.SphereGeometry(.115,24,18),TINT,k=>{k.scale.set(.9,1.1,.95);k.position.z=.05}));return[g]},
 headphones(){const g=new T.Group();g.position.set(0,HY,-.05);const c=new T.CatmullRomCurve3([...Array(17)].map((_,i)=>{const a=-.12+i/16*(PI+.24);return V(cos(a)*1.13,sin(a)*1.16-.02,0)}));g.add(mesh(new T.TubeGeometry(c,60,.075,16),TINT));const c2=new T.CatmullRomCurve3([...Array(9)].map((_,i)=>{const a=PI/2-.55+i/8*1.1;return V(cos(a)*1.1,sin(a)*1.13-.02,0)}));g.add(mesh(new T.TubeGeometry(c2,40,.12,16),P('#fff4de')));
  for(const q of[-1,1]){g.add(mesh(new T.CylinderGeometry(.3,.33,.2,48),P('#fff4de'),k=>{k.rotation.z=PI/2;k.position.set(q*1.06,-.1,0)}));g.add(mesh(skin(ell(0,0,0,.14,.3,.3),[-.3,-.4,-.4,.3,.4,.4],.02),TINT,k=>{k.position.set(q*1.18,-.1,0)}))}return[g]},
 scarf(){// A headscarf: round the face, and down over the shoulders.
  const o=(x,y,z)=>{const r=y-HY;let d=smin(grow(hd,.12)(x,y,z),headF(x,y,z)-.05,.1);d=smin(d,ell(0,HY-.92,.02,.78,.42,.66)(x,y,z),.3);d-=.02*sin(atan2(x,z-.2)*9+4*sin(r*2.2))*sm(.2,-.7,r);const f=ell(0,HY-.12,1.02,.76,.74,.8)(x,y,z);return smax(d,-f,.07)};
  const g=[clay(o,TINT,B.hair,.024)];const c=new T.CatmullRomCurve3([...Array(5)].map((_,i)=>V(-.5+.32*i,HY-.92-.1*sin(i/4*PI),.68-.12*abs(i-2)*.5)));g.push(clay(lock([[-.62,HY-.72,.6],[-.1,HY-1.0,.76],[.45,HY-.86,.66],[.74,HY-.55,.5]],.12,.07,1.2),TINT,B.hair,.022));return g},
 // ── From Mr. W's Shop ──
 bunny(){const g=band2(P('#fff4de'));for(const q of[-1,1]){const e=new T.Group();e.position.set(q*.44,.98,.02);e.rotation.z=-q*.2;e.add(mesh(skin(ell(0,.42,0,.2,.5,.12),[-.3,-.15,-.2,.3,1,.2],.016),TINT),mesh(skin(ell(0,.42,.085,.105,.36,.06),[-.2,-.05,-.05,.2,.9,.2],.012),P('#ffb3c7')));g.add(e)}return[g]},
 cat(){const g=band2(P('#fff4de'));for(const q of[-1,1]){const e=new T.Group();e.position.set(q*.6,.84,.04);e.rotation.z=-q*.42;const t=(r,h)=>lathe([[r,0],[r*.86,h*.32],[r*.45,h*.72],[r*.1,h*.96],[.001,h]],TINT);const o=t(.3,.56);o.scale.z=.55;const i=t(.19,.4);i.material=P('#ffb3c7');i.scale.z=.4;i.position.set(0,.03,.12);e.add(o,i);g.add(e)}return[g]},
 unicorn(){const g=band2(P('#fff4de')),h=new T.Group();h.position.set(0,.98,.4);h.rotation.x=.3;h.add(mesh(skin((x,y,z)=>{const t=cl(y/.82),r=.17*(1-t)+.012,a=atan2(x,z);return(hypot(x,z)-r-.018*(1-t)*sin(a+y*30))*.8+max(0,-y)+max(0,y-.82)},[-.3,-.02,-.3,.3,.9,.3],.012),P('#ffcf4a',{roughness:.3})));g.add(h);
  for(const q of[-1,1]){const e=lathe([[.17,0],[.15,.14],[.07,.3],[.001,.4]],TINT);e.position.set(q*.66,.8,.05);e.rotation.z=-q*.5;e.scale.z=.6;g.add(e)}
  for(const[a,c,r]of[[-.42,'tint',.2],[.42,'#ff9ec0',.2],[-.12,'#8fd3ff',.15],[.16,'#ffc93c',.15],[-.72,'#fff4de',.15],[.72,'tint',.15]]){const k=flowerG(c,r);k.position.set(sin(a)*1.16,cos(a)*1.12+.02,.2+(r<.2?.12:0));k.rotation.set(-.35,a*.5,-a);g.add(k)}return[g]},
 frog(){const g=hatG(-.2,.28);g.add(mesh(skin(both(ell(0,.02,0,1.15,1.0,1.13),(x,y,z)=>-y,.03),[-1.3,-.1,-1.3,1.3,1.2,1.3],.024),TINT),torus(1.12,.1,TINT,.03));
  for(const q of[-1,1]){g.add(mesh(new T.SphereGeometry(.3,32,24),TINT,k=>k.position.set(q*.5,.92,.42)),mesh(new T.SphereGeometry(.215,30,22),P('#fffdf6',{roughness:.3}),k=>k.position.set(q*.5,.97,.56)),mesh(new T.SphereGeometry(.125,26,20),P(INK,{roughness:.15}),k=>{k.position.set(q*.48,.97,.69)}),mesh(new T.SphereGeometry(.035,14,10),P('#ffffff',{emissive:'#ffffff',emissiveIntensity:.8}),k=>k.position.set(q*.48-.04,1.03,.81)),mesh(new T.SphereGeometry(1,24,16),P('#ff9d9d'),k=>{k.position.set(q*.66,.42,.86);k.scale.set(.13,.085,.05);k.rotation.y=q*.65}))}
  const c=new T.CatmullRomCurve3([...Array(13)].map((_,i)=>{const a=(i/12-.5)*1.25,y=.36+.5*a*a,r=sqrt(1-((y-.02)/1)**2)*1.15+.01;return V(sin(a)*r,y,cos(a)*r*.985)}));g.add(mesh(new T.TubeGeometry(c,40,.03,10),P('#2f4a2a')));return[g]},
 mushroom(){const g=hatG(-.16,.26),r=1.52,h=1.12,at=a=>[r*pow(cos(a),2/2.3),-.05+(h+.05)*pow(sin(a),2/2.3)];g.add(dome(r,h,TINT,2.3,-.05));
  g.add(lathe([[r,-.05],[r-.03,-.12],[1.25,-.08],[.95,.0]],P('#fff0d2')));
  for(const[a,b,s]of[[.42,0,.25],[.3,.85,.2],[.34,-.8,.21],[.95,.55,.17],[.9,-.5,.2],[.12,.42,.11],[.12,-.4,.12],[1.3,.2,.13],[.25,1.6,.17],[.25,-1.55,.17]]){const[x,y]=at(a),[u,w]=at(a+.02),n=V(-(w-y),(u-x),0).normalize().multiplyScalar(-1);const k=mesh(new T.SphereGeometry(1,26,18),P('#fff6e2'));k.scale.set(s,s,.05);const N=V(sin(b)*n.x,n.y,cos(b)*n.x);if(N.y<0)N.multiplyScalar(-1);k.position.set(sin(b)*x,y,cos(b)*x);k.quaternion.setFromUnitVectors(V(0,0,1),N);g.add(k)}return[g]},
 chef(){const g=hatG(-.12,.3),w=P('#fffaf0',{roughness:.9});g.add(mesh(new T.CylinderGeometry(1.1,1.07,.42,72,1,true),w,k=>{k.position.y=.17}),torus(1.07,.05,w,-.03),mesh(new T.CylinderGeometry(1.12,1.115,.13,72,1,true),TINT,k=>{k.position.y=.12}));
  g.add(mesh(skin(join(.12,...[...Array(8)].map((_,i)=>ell(sin(i/8*TAU+.35)*.72,.74+.04*sin(i*2.3),cos(i/8*TAU+.35)*.72,.5,.46,.5)),ell(0,.98,0,.72,.42,.72)),[-1.5,.15,-1.5,1.5,1.6,1.5],.028),w));return[g]},
 pirate(){const g=hatG(-.16,.36),tp=x=>1.02-.52*pow(abs(x)/1.4,1.8);g.add(dome(1.08,.86,TINT,2.5,-.05));
  const f=q=>(x,y,z)=>{const k=max(0,y)*.16,r=hypot(x/1.32,z/(1.1+k))-1;return max(abs(r)*1.1-.045,(y-tp(x))*.8,(.34*pow(abs(x)/1.32,2.2)-.1-y)*.85,-q*z-.12)};g.add(mesh(skin(f(1),[-1.7,-.2,-.2,1.7,1.1,1.5],.022),TINT),mesh(skin(f(-1),[-1.7,-.2,-1.5,1.7,1.1,.2],.03),TINT));
  const e=new T.CatmullRomCurve3([...Array(25)].map((_,i)=>{const a=(i/24-.5)*2.9,x=sin(a)*1.32,y=tp(x);return V(x,y+.01,cos(a)*(1.1+max(0,y)*.16)+.01)}));g.add(mesh(new T.TubeGeometry(e,70,.05,12),P('#ffd257',{roughness:.35})));
  const s=new T.Group(),b=P('#fffaf0'),d=P(INK);s.position.set(0,.45,1.23);s.rotation.x=-.03;for(const q of[-1,1]){s.add(mesh(new T.CapsuleGeometry(.045,.55,6,14),b,k=>{k.rotation.z=q*1.05;k.position.set(0,-.06,-.02);k.scale.z=.6}));for(const z of[-1,1])for(const y of[-.03,.05])s.add(mesh(new T.SphereGeometry(.062,14,10),b,k=>k.position.set(z*.3,-.06+q*z*-.17+y,-.02)))}
  s.add(mesh(new T.SphereGeometry(.2,30,22),b,k=>{k.scale.set(1.05,.95,.5);k.position.y=.06}),mesh(skin(box(0,-.13,0,.11,.07,.07,.04),[-.2,-.3,-.15,.2,.1,.15],.01),b));for(const q of[-1,1])s.add(mesh(new T.SphereGeometry(.052,16,12),d,k=>{k.position.set(q*.078,.05,.095);k.scale.z=.4}));g.add(s);return[g]},
 // 2026-12-30: three more.
 duck(){const g=hatG(-.2,.28),b=P('#ff9b3c',{roughness:.5});g.add(mesh(skin(both(ell(0,.02,0,1.15,1.04,1.13),(x,y,z)=>-y,.03),[-1.3,-.1,-1.3,1.3,1.2,1.3],.024),TINT),torus(1.12,.1,TINT,.03));
  g.add(mesh(skin(join(.05,ell(0,.44,1.24,.37,.085,.33),ell(0,.36,1.18,.29,.06,.24)),[-.5,.2,.75,.5,.65,1.7],.016),b));for(const q of[-1,1])g.add(mesh(new T.SphereGeometry(.022,12,8),P('#b85f1a'),k=>k.position.set(q*.09,.52,1.38)),mesh(new T.SphereGeometry(1,28,22),P(INK,{roughness:.15}),k=>{k.position.set(q*.42,.68,.8);k.scale.set(.1,.14,.08)}),mesh(new T.SphereGeometry(.035,14,10),P('#ffffff',{emissive:'#ffffff',emissiveIntensity:.8}),k=>k.position.set(q*.42-.03,.74,.87)),mesh(new T.SphereGeometry(1,24,16),P('#ff9d9d'),k=>{k.position.set(q*.68,.45,.82);k.scale.set(.12,.08,.05);k.rotation.y=q*.65}));
  g.add(mesh(skin(join(.03,lock([[0,1.0,-.02],[-.05,1.24,.02],[-.2,1.4,.06]],.1,.03),lock([[0,1.0,-.02],[.04,1.28,0],[.02,1.5,.04]],.1,.03),lock([[0,1.0,-.02],[.12,1.22,.02],[.25,1.32,.06]],.09,.03)),[-.4,.85,-.25,.4,1.65,.3],.016),TINT));return[g]},
 propeller(){const g=hatG(-.18,.34),n=6,c=['#ff5f52','#ffc93c','#5aa9ee','#6fcf6a','#ff9b3c','#b57be0'],y0=-.04,h=.9,r=1.1;
  for(let i=0;i<n;i++){const p=[];for(let k=0;k<=30;k++){const a=k/30*PI/2;p.push(new T.Vector2(max(.0001,r*pow(cos(a),2/2.4)),y0+(h-y0)*pow(sin(a),2/2.4)))}g.add(mesh(new T.LatheGeometry(p,14,i/n*TAU,TAU/n),P(c[i],{roughness:.8})))}
  g.add(torus(1.09,.06,TINT,-.02,1.3));const f=both(both((x,y,z)=>hypot(x/.95,(z-.62)/.94)-1,(x,y,z)=>abs(y+.03+.16*x*x+.34*(z-1.0))-.035,.03),(x,y,z)=>.8-z-.28*x*x,.04);g.add(mesh(skin(f,[-1.2,-.6,.2,1.2,.3,1.8],.024),TINT));
  g.add(mesh(new T.CylinderGeometry(.04,.04,.3,14),P('#fff4de'),k=>{k.position.y=1.0}),mesh(new T.SphereGeometry(.1,22,16),P('#ff5f52',{roughness:.3}),k=>{k.position.y=1.16}));for(const q of[-1,1])g.add(mesh(skin(ell(0,0,0,.34,.045,.13),[-.4,-.1,-.2,.4,.1,.2],.014),P(q>0?'#ffc93c':'#5aa9ee',{roughness:.4}),k=>{k.position.set(q*.4,1.16,q*-.08);k.rotation.set(q*.45,.2,0)}));return[g]},
 viking(){const g=hatG(-.16,.32),m=P('#c5ccd9',{roughness:.3}),d=P('#ffd257',{roughness:.35}),h=P('#fff4de',{roughness:.5});g.add(dome(1.12,.98,m,2.2,-.05),torus(1.12,.1,TINT,.0,1.5));
  for(const v of[0,PI/2]){const c=new T.CatmullRomCurve3([...Array(17)].map((_,i)=>{const a=i/16*PI;return V(cos(a)*1.14*cos(v),.03+sin(a)*.98,cos(a)*1.14*sin(v))}));g.add(mesh(new T.TubeGeometry(c,50,.055,12),d))}
  for(let i=0;i<14;i++){const a=(i+.5)/14*TAU;g.add(mesh(new T.SphereGeometry(.045,14,10),d,k=>k.position.set(sin(a)*1.22,.0,cos(a)*1.22)))}
  for(const q of[-1,1])g.add(mesh(skin(lock([[q*1.0,.34,.05],[q*1.42,.42,.08],[q*1.64,.8,.1],[q*1.56,1.22,.12]],.2,.03,1.02,12),[q>0?.7:-1.95,.05,-.25,q>0?1.95:-.7,1.4,.4],.02),h),mesh(new T.TorusGeometry(.215,.06,14,30),d,k=>{k.position.set(q*1.12,.35,.05);k.rotation.y=PI/2}));return[g]},
 space(){const g=new T.Group();g.position.set(0,HY,-.02);const R0=1.42,lo=-1.02,sr=sqrt(R0*R0-lo*lo),glass=P('#cfeaff',{transparent:true,opacity:.2,roughness:.05,depthWrite:false}),th=Math.acos(lo/R0);
  g.add(mesh(new T.SphereGeometry(R0,72,48,0,TAU,0,th),glass,k=>{k.castShadow=false}));g.add(torus(sr+.02,.12,P('#f4f2ee',{roughness:.4}),lo),torus(sr+.05,.05,TINT,lo+.11));
  const shine=(a0,a1,b,w,o)=>{const p=[],n=30,ix=[];for(let i=0;i<=n;i++){const a=mix(a0,a1,i/n),k=w*sqrt(max(0,1-(i/n*2-1)**2));for(const s of[-1,1]){const y=sin(a),r=cos(a);p.push(sin(b+s*k)*r*(R0+.01),y*(R0+.01),cos(b+s*k)*r*(R0+.01))}if(i<n){const j=i*2;ix.push(j,j+1,j+3,j,j+3,j+2)}}const q=new T.BufferGeometry();q.setAttribute('position',new T.Float32BufferAttribute(p,3));q.setIndex(ix);q.computeVertexNormals();g.add(mesh(q,P('#ffffff',{transparent:true,opacity:o,emissive:'#ffffff',emissiveIntensity:.9,depthWrite:false}),m=>{m.castShadow=false}))};
  shine(-.1,.75,-.62,.075,.6);shine(-.38,-.2,-.66,.05,.5);
  for(const q of[-1,1])g.add(mesh(new T.CylinderGeometry(.24,.27,.16,40),TINT,k=>{k.rotation.z=PI/2;k.position.set(q*1.42,-.1,0)}),mesh(new T.CylinderGeometry(.13,.13,.2,30),P('#f4f2ee'),k=>{k.rotation.z=PI/2;k.position.set(q*1.45,-.1,0)}));
  g.add(mesh(new T.CylinderGeometry(.025,.03,.36,12),P('#d8dbe2'),k=>{k.position.set(1.42,.26,0)}),mesh(new T.SphereGeometry(.09,20,14),P('#ff6b5e',{emissive:'#ff4a3a',emissiveIntensity:.5}),k=>k.position.set(1.42,.48,0)));return[g]},
};
const OPEN=new Set(['crown','party','flowers','bow','headphones','bunny','cat','unicorn','space']);
function starG(r,c){const s=new T.Shape();for(let i=0;i<10;i++){const a=i/10*TAU+PI/2,q=i%2?r*.48:r;s[i?'lineTo':'moveTo'](cos(a)*q,sin(a)*q)}s.closePath();return mesh(new T.ExtrudeGeometry(s,{depth:.02,bevelEnabled:true,bevelSize:.018,bevelThickness:.018,bevelSegments:4}),P(c,{roughness:.4}))}
function flowerG(c,r){const g=new T.Group(),m=c=='tint'?TINT:P(c);for(let i=0;i<5;i++){const a=i/5*TAU;g.add(mesh(new T.SphereGeometry(1,20,14),m,k=>{k.position.set(cos(a)*r*.52,sin(a)*r*.52,.02);k.scale.set(r*.48,r*.48,r*.24)}))}g.add(mesh(new T.SphereGeometry(r*.32,18,14),P(c=='#ffc93c'?'#fff4de':'#ffc93c'),k=>{k.position.z=.07}));return g}
// A blank wooden tile: the app writes your letter on it.
function tileG(s){const g=new T.Group();g.add(mesh(skin(box(0,0,0,s/2,s/2,.05,.045),[-s,-s,-.12,s,s,.12],.014),P('#fbe3b0',{roughness:.6})));g.add(mesh(skin(box(0,0,.035,s*.4,s*.4,.028,.026),[-s,-s,-.1,s,s,.12],.012),P('#fff3d6',{roughness:.6})));return g}

// ── Glasses ───────────────────────────────────────────────────────────────
function glasses(shape,frame,lens){const g=[],rim=[];for(const q of[-1,1]){const{p,n}=face(q*EX,EY,.13),k=new T.Group();k.position.copy(p);k.quaternion.setFromUnitVectors(V(0,0,1),V(n.x*.55,0,1).normalize());const c=new T.CatmullRomCurve3(shape(q).map(([x,y])=>V(x,y,0)),true);k.add(mesh(new T.TubeGeometry(c,90,.034,12,true),frame));
  if(lens){const s=new T.Shape(c.getPoints(80).map(v=>new T.Vector2(v.x,v.y)));k.add(mesh(new T.ShapeGeometry(s,12),lens,m=>{m.castShadow=false}))}g.push(k);
  const arm=new T.CatmullRomCurve3([p.clone().add(V(q*.24,.05,-.03)),V(q*.95,HY+.03,.42),V(q*.99,HY,.02)]);g.push(mesh(new T.TubeGeometry(arm,30,.027,10),frame));rim.push(p)}
 const b=new T.CatmullRomCurve3([rim[0].clone().add(V(.235,.03,.02)),V(0,HY+.04,1.16),rim[1].clone().add(V(-.235,.03,.02))]);g.push(mesh(new T.TubeGeometry(b,24,.03,10),frame));return g}
const round=r=>()=>[...Array(20)].map((_,i)=>[cos(i/20*TAU)*r,sin(i/20*TAU)*r]);
const square=()=>[...Array(32)].map((_,i)=>{const a=i/32*TAU,c=cos(a),s=sin(a);return[.255*sign(c)*pow(abs(c),.5),.2*sign(s)*pow(abs(s),.5)]});
const star=()=>[...Array(40)].map((_,i)=>{const a=i/40*TAU+PI/2,r=.235+.055*cos(5*(a-PI/2));return[cos(a)*r*1.05,sin(a)*r*1.05]});
const heart=()=>[...Array(44)].map((_,i)=>{const a=i/44*TAU;return[pow(abs(sin(a)),3)*sign(sin(a))*.27,(13*cos(a)-5*cos(2*a)-2*cos(3*a)-cos(4*a))/16*.255+.02]});
const pane=P('#dff3ff',{transparent:true,opacity:.22,roughness:.1,depthWrite:false}),dark=P('#2b2a3f',{roughness:.12,emissive:'#2a3157',emissiveIntensity:.25});
const GLASSES={round:()=>glasses(round(.245),P('#3b2a2a',{roughness:.35}),pane),square:()=>glasses(square,P('#c9443b',{roughness:.35}),pane),sun:()=>glasses(square,P('#2a2433',{roughness:.3}),dark),heart:()=>glasses(heart,P('#e8436a',{roughness:.3}),P('#ff9ec0',{transparent:true,opacity:.5,roughness:.15,depthWrite:false})),swim:()=>{const g=glasses(round(.27),P('#ff8a2e',{roughness:.35}),P('#58c4ee',{transparent:true,opacity:.42,roughness:.08,depthWrite:false}));for(const q of[-1,1]){const p=new T.CatmullRomCurve3([face(q*(EX+.27),EY,.12).p,V(q*.93,HY+.02,.5),V(q*1.03,HY+.02,.1)]);g.push(mesh(new T.TubeGeometry(p,24,.075,12),P('#ff8a2e',{roughness:.5})))}return g},star:()=>glasses(star,P('#ffc32e',{roughness:.3}),P('#ff8fb5',{transparent:true,opacity:.55,roughness:.15,depthWrite:false}))};

// ── Clothes ───────────────────────────────────────────────────────────────
const torsoF=join(.2,ell(0,.82,0,.49,.4,.4),ell(0,1.18,-.01,.41,.38,.34));
const leg=(q,a,b,r,s=r)=>cap([q*.215,a,0],[q*.23,b,.02],r,s);
const shoe=(q,g=0)=>join(.08,ell(q*.245,.15,.1,.215+g,.155+g,.31+g),cap([q*.235,.2,-.02],[q*.235,.3,-.02],.17+g));
const sole=q=>both(ell(q*.245,.1,.1,.245,.2,.34),(x,y,z)=>y-.085,.03);
const SHOE='#6a4634',shoes=(c=SHOE,s='#fff4de')=>[-1,1].flatMap(q=>[clay(shoe(q),c=='tint'?CLOTH:P(c,{roughness:.6}),B.body,.022),clay(sole(q),P(s),B.body,.022)]);
const boots=(c,s)=>[-1,1].flatMap(q=>[clay(join(.1,shoe(q,.03),cap([q*.235,.2,-.01],[q*.23,.5,-.01],.21,.225)),c=='tint'?CLOTH:P(c,{roughness:.4}),B.body,.022),clay(both(grow(cap([q*.23,.44,-.01],[q*.23,.56,-.01],.235,.235),0),(x,y,z)=>abs(y-.52)-.055,.03),P(s),B.body,.02)]);
const pants=(c,lo=.27,r=.215)=>clay(join(.09,both(grow(torsoF,.015),(x,y,z)=>y-.8,.03),leg(-1,.66,lo,r+.02,r),leg(1,.66,lo,r+.02,r)),c=='tint'?CLOTH:P(c,{roughness:.9}));
const cuffs=(c,y,r=.225)=>[-1,1].map(q=>clay(both(leg(q,.6,.2,r+.012),(x,yy,z)=>abs(yy-y)-.05,.03),P(c),B.body,.02));
const socks=(c='#fff4de')=>[-1,1].map(q=>clay(leg(q,.42,.26,.155),P(c),B.body,.022));
const legsS=()=>[-1,1].map(q=>clay(leg(q,.66,.28,.165,.15),SKIN,B.body,.024));
const top=(lo=.62,g=.045)=>both(grow(torsoF,g),(x,y,z)=>lo-y,.05),neckline=(r,y,c,t=.06)=>mesh(new T.TorusGeometry(r,t,16,48),c,m=>{m.rotation.x=PI/2-.12;m.position.set(0,y,.01);m.scale.set(1,.88,1.1)});
// An arm hangs from the shoulder.
const SH=[.4,1.3,0],armP=q=>[[q*.36,1.28,0],[q*.62,1.03,.02],[q*.72,.72,.12]];
// [straight]: held out to the side, for the app to bend into any move it likes
// (person_moves.dart). Its hand is 'open' or 'shut'.
const OUT=[[0,1.5,0],[.38,1.5,0],[.76,1.5,0]];
function arm(q,{sleeve=1,m=CLOTH,cuff,r=.155,puff=0,glove}={},straight){const[a,b,c]=straight?OUT:armP(q),out=[],full=(r0,r1)=>lock([a,b,c],r0,r1,1.04,8),at=t=>new T.CatmullRomCurve3([V(...a),V(...b),V(...c)]).getPoint(t),dir=t=>at(min(1,t+.02)).sub(at(t-.02)).normalize(),hm=glove?P(glove):SKIN;
 const h=at(1.0).addScaledVector(dir(.98),.06),d=dir(.98),bx=straight?[-.3,1.12,-.36,1.32,1.95,.4]:B.arm;
 const th=[h.x-q*.06,h.y+.03,h.z+.15];
 const hand=straight=='open'?join(.05,ell(h.x+.03,h.y,h.z,.165,.155,.1),cap([h.x-.02,h.y+.06,h.z+.03],[h.x+.07,h.y+.225,h.z+.05],.062,.056),...[-1,0,1].map(i=>cap([h.x+.08,h.y+i*.085,h.z],[h.x+.265-.03*abs(i)-(i<0?.015:0),h.y+i*.125,h.z],.06,.055)))
  :straight?join(.05,ball(h.x+.01,h.y,h.z,.15),cap([h.x,h.y+.03,h.z+.06],[h.x+.09,h.y+.06,h.z+.13],.06,.055))
  :join(.05,ball(h.x,h.y,h.z,.145),cap([h.x,h.y,h.z],th,.06,.055));
 out.push(clay(sleeve<.95?join(.05,hand,full(r*.86,.1)):hand,hm,bx,.02));
 if(sleeve>0){const e=at(sleeve),n=dir(min(.98,sleeve)),f=full(r+.03+puff,r-.005+puff*.6);out.push(clay(both(f,(x,y,z)=>(x-e.x)*n.x+(y-e.y)*n.y+(z-e.z)*n.z+.02,.04),m,bx,.022));
  if(cuff){const k=mesh(new T.TorusGeometry(r-.012+puff*.5,.045,14,36),cuff);k.position.copy(e).addScaledVector(n,-.03);k.quaternion.setFromUnitVectors(V(0,0,1),n);out.push(k)}}
 return out}
const chest=(y,off=.05)=>{let z=1;for(let i=0;i<50;i++)z-=torsoF(0,y,z)*.8;return z+off};
// Lays [k] flat on the chest, [x] across and [y] up.
const put2=(k,x,y,off)=>{let z=1;for(let i=0;i<60;i++)z-=torsoF(x,y,z)*.8;const e=.004,n=V(torsoF(x+e,y,z)-torsoF(x-e,y,z),torsoF(x,y+e,z)-torsoF(x,y-e,z),torsoF(x,y,z+e)-torsoF(x,y,z-e)).normalize();k.position.set(x,y,z).addScaledVector(n,off);k.quaternion.setFromUnitVectors(V(0,0,1),n);return k};
const button=(x,y,z,c,r=.045)=>mesh(new T.SphereGeometry(r,18,12),P(c,{roughness:.3}),m=>{m.position.set(x,y,z);m.scale.z=.5});
const stripes=(f,ys,w,m)=>ys.map(y=>clay(both(grow(f,.006),(x,yy,z)=>abs(yy-y)-w,.012),m,B.body,.02));
const DEN='#4a6fa8';
const CLOTHES={
 // The game's own shirt: your letter on a wooden tile.
 tile:()=>{const t=tileG(.42);t.position.set(0,1.0,chest(1.0,.075));t.rotation.x=-.1;return{torso:[clay(top(),CLOTH),neckline(.25,1.47,CLOTH,.055),t,pants('#3f5f92'),...cuffs('#5f82b8',.33),...shoes()],arm:{sleeve:.42}}},
 hoodie:()=>({torso:[clay(join(.08,top(.6,.07),box(0,.8,.42,.27,.15,.1,.08)),CLOTH),clay(both(grow(torsoF,.085),(x,y,z)=>abs(y-.6)-.055,.03),CLOTH),
   clay(cut(ell(0,1.5,-.06,.52,.2,.46),ell(0,1.62,.1,.31,.24,.34),.06),CLOTH,B.body,.02),...[-1,1].flatMap(q=>[mesh(new T.TubeGeometry(new T.CatmullRomCurve3([V(q*.12,1.42,.4),V(q*.14,1.3,.47),V(q*.13,1.12,.5)]),20,.02,8),P('#fff4de')),button(q*.13,1.1,.5,'#fff4de',.034)]),pants('#454a5e'),...shoes('#f1f4f7','#ffffff')],arm:{sleeve:.93,cuff:CLOTH,puff:.02}}),
 stripes:()=>({torso:[clay(top(.6),P('#fff4de',{roughness:.9})),...stripes(top(.6),[.7,.88,1.06,1.24],.045,CLOTH),neckline(.25,1.47,CLOTH,.06),pants('#3f5f92'),...cuffs('#5f82b8',.33),...shoes('#d9534a','#fff4de')],arm:{sleeve:.93,m:P('#fff4de',{roughness:.9}),cuff:CLOTH}}),
 overalls:()=>({torso:[clay(top(.7,.035),P('#fff4de',{roughness:.9})),neckline(.25,1.46,P('#fff4de'),.05),pants('tint',.27,.23),clay(join(.05,both(grow(torsoF,.06),(x,y,z)=>y-.86,.03),both(both(grow(torsoF,.075),(x,y,z)=>max(y-1.2,.7-y,-z),.03),(x,y,z)=>abs(x)-.27,.04)),CLOTH),
   ...[-1,1].map(q=>mesh(new T.TubeGeometry(new T.CatmullRomCurve3([V(q*.22,1.14,.41),V(q*.27,1.38,.3),V(q*.28,1.5,.02),V(q*.2,1.3,-.38)]),30,.05,12),CLOTH)),...[-1,1].map(q=>button(q*.22,1.13,.455,'#ffd257',.055)),clay(both(box(0,.98,.42,.14,.1,.06,.04),(x,y,z)=>-z,.02),CLOTH,B.body,.018),...cuffs('#fff4de',.33,.238),...shoes()],arm:{sleeve:.42,m:P('#fff4de',{roughness:.9})}}),
 dress:()=>{const sk=(x,y,z)=>{const q=atan2(x,z),t=cl((1.05-y)/.62),r=mix(.4,.76,pow(t,.85))+.035*t*sin(q*9);return max((hypot(x,z*1.12)-r)*.8,smax(y-1.1,.44-y,.05))};return{torso:[clay(join(.08,top(.95,.04),sk),CLOTH),clay(both(grow(torsoF,.075),(x,y,z)=>abs(y-1.0)-.05,.03),P('#fff4de')),...[...Array(18)].map((_,i)=>{const a=i/18*TAU;return mesh(new T.SphereGeometry(.05,14,10),P('#fff4de'),m=>{m.position.set(sin(a)*.79,.47,cos(a)*.7)})}),
   clay(both(both(ell(0,1.44,.02,.42,.13,.4),(x,y,z)=>-ell(0,1.6,.05,.24,.2,.26)(x,y,z),.04),(x,y,z)=>.04-z-.4*abs(x)*0,.04),P('#fff4de'),B.body,.018),...legsS(),...socks(),...shoes('#d9534a','#8f2f2c')],arm:{sleeve:.34,puff:.05}}},
 jacket:()=>({torso:[clay(top(.6,.03),P('#fff4de',{roughness:.9})),clay(cut(top(.55,.085),(x,y,z)=>max(abs(x)-.13-.12*max(0,y-1.0),-z),.04),CLOTH),mesh(new T.TorusGeometry(.33,.115,20,48),P('#ffc93c',{roughness:.95}),m=>{m.rotation.x=PI/2-.1;m.position.set(0,1.44,.02);m.scale.set(1.05,.95,1)}),clay(join(.03,box(-.14,1.18,.5,.1,.2,.045,.04)),P('#ffc93c',{roughness:.95}),B.body,.018),
   ...[-1,1].map(q=>clay(box(q*.32,.82,.38,.13,.1,.06,.045),CLOTH,B.body,.018)),button(.2,1.02,.47,'#fff4de'),button(.2,.8,.49,'#fff4de'),pants('#8a6a4a'),...boots('#5a3b2c','#c79a63')],arm:{sleeve:.9,cuff:P('#fff4de'),puff:.02}}),
 raincoat:()=>{const c=(x,y,z)=>{const t=cl((1.3-y)/.8);return smax((hypot(x,z*1.13)-mix(.42,.62,t))*.9,smax(y-1.42,.46-y,.06),.12)};return{torso:[clay(join(.08,c,top(.8,.05)),M('tint','#ffffff',{roughness:.42})),clay(cut(ell(0,1.5,-.02,.5,.17,.45),ell(0,1.63,.12,.3,.22,.32),.05),M('tint','#ffffff',{roughness:.42}),B.body,.02),...[1.2,.96,.72].map((y,i)=>button(0,y,.45+i*.055,'#fff4de',.055)),
   ...[-1,1].map(q=>clay(box(q*.32,.72,.44,.13,.045,.05,.035),M('tint','#ffffff',{roughness:.42}),B.body,.018)),...legsS(),...boots('#ffc93c','#fff4de')],arm:{sleeve:.9,m:M('tint','#ffffff',{roughness:.42}),puff:.05}}},

 skirt:()=>{const sk=(x,y,z)=>{const q=atan2(x,z),t=cl((.98-y)/.55),r=mix(.42,.72,pow(t,.8))+.03*t*sin(q*14);return max((hypot(x,z*1.12)-r)*.8,smax(y-.98,.46-y,.04))},m=P('#4a5f98',{roughness:.9});return{torso:[clay(top(.86,.045),CLOTH),neckline(.25,1.47,P('#fff4de'),.05),clay(sk,m),clay(both(grow(torsoF,.07),(x,y,z)=>abs(y-.95)-.045,.02),P('#ffc93c')),
   (()=>{const h=new T.Shape();h.moveTo(0,-.12);h.bezierCurveTo(-.2,.02,-.11,.15,0,.06);h.bezierCurveTo(.11,.15,.2,.02,0,-.12);return mesh(new T.ExtrudeGeometry(h,{depth:.02,bevelEnabled:true,bevelSize:.018,bevelThickness:.018,bevelSegments:4}),P('#fff4de'),m=>{m.position.set(0,1.16,chest(1.16,.05));m.rotation.x=-.2})})(),...legsS(),...socks(),...shoes('#f1f4f7','#ff9ec0')],arm:{sleeve:.4,puff:.03}}},
 shirt:()=>({torso:[clay(top(.6,.035),P('#fff4de',{roughness:.9})),clay(cut(top(.6,.075),(x,y,z)=>max(abs(x)-.02-.42*max(0,y-.98),-z),.03),CLOTH),neckline(.24,1.47,P('#fff4de'),.06),...[-1,1].map(q=>clay(ell(q*.13,1.36,chest(1.36,.13),.12,.085,.05),CLOTH,B.body,.014)),clay(ball(0,1.36,chest(1.36,.15),.05),CLOTH,B.body,.014),button(0,1.0,chest(1.0,.1),'#ffd257',.036),button(0,.84,chest(.84,.1),'#ffd257',.036),pants('#454a5e'),...shoes('#3b2f3a','#1f1a22')],arm:{sleeve:.93,m:P('#fff4de',{roughness:.9}),cuff:P('#ffe3b0')}}),
 sport:()=>({torso:[clay(top(.6,.06),CLOTH),clay(both(both(grow(torsoF,.07),(x,y,z)=>abs(x)-.022,.01),(x,y,z)=>max(-z,.62-y),.01),P('#fff4de'),B.body,.016),neckline(.27,1.47,CLOTH,.085),mesh(new T.BoxGeometry(.045,.085,.03),P('#ffd257',{roughness:.3}),m=>m.position.set(0,1.34,chest(1.34,.085))),pants('tint',.27,.225),...[-1,1].map(q=>clay(both(leg(q,.66,.27,.255,.235),(x,y,z)=>max(abs(z-.02)-.045,(q>0?.3-x:x+.3)),.012),P('#fff4de'),B.body,.016)),...shoes('#f1f4f7','#ff6b5e')],arm:{sleeve:.93,cuff:P('#fff4de'),puff:.01}}),
 cardigan:()=>{const sk=(x,y,z)=>{const q=atan2(x,z),t=cl((.95-y)/.7),r=mix(.45,.66,pow(t,.8))+.022*t*sin(q*10);return max((hypot(x,z*1.12)-r)*.85,smax(y-.95,.25-y,.05))};return{torso:[clay(top(.8,.03),P('#fff4de',{roughness:.9})),clay(sk,P('#7a5470',{roughness:.9})),clay(cut(top(.62,.085),(x,y,z)=>max(abs(x)-.15,-z),.05),CLOTH),neckline(.25,1.46,P('#fff4de'),.06),
   ...[...Array(11)].map((_,i)=>{const t=(i-5)/5,y=1.3+.13*t*t;return button(t*.24,y,chest(y,.09)-.13*t*t,'#fffdf6',.038)}),...[1.05,.88,.72].map(y=>button(.21,y,chest(y,.09)-.03,'#ffd257',.04)),...shoes()],arm:{sleeve:.9,cuff:CLOTH,puff:.02}}},
 captain:()=>({torso:[clay(top(.58,.06),CLOTH),clay(both(both(grow(torsoF,.075),(x,y,z)=>max(abs(x)-.17-.22*max(0,y-1.1),-z),.03),(x,y,z)=>1.12-y-0,.03),P('#fff4de')),neckline(.27,1.47,P('#fff4de'),.07),clay(both(grow(torsoF,.08),(x,y,z)=>abs(y-.68)-.05,.02),P('#3b2a2a')),mesh(new T.TorusGeometry(.07,.02,10,24),P('#ffd257',{roughness:.3}),m=>{m.position.set(0,.68,.5)}),...[-1,1].flatMap(q=>[.86,1.0].map(y=>button(q*.15,y,.47,'#ffd257',.05))),...[-1,1].flatMap(q=>[clay(ell(q*.45,1.42,0,.17,.06,.15),P('#ffd257',{roughness:.4}),B.body,.018)]),pants('#fff4de'),...shoes('#3b2f3a','#1f1a22')],arm:{sleeve:.9,cuff:P('#ffd257',{roughness:.4})}}),
 // ── From Mr. W's Shop ──
 pajamas:()=>{const m=P('#fff4de',{roughness:.9}),st=(x,y,s,r)=>{const k=starG(s,'#fff4de');put2(k,x,y,.066);k.rotateZ(r);return k};return{torso:[clay(top(.5,.065),CLOTH),neckline(.27,1.46,m,.07),...[-1,1].map(q=>clay(ell(q*.17,1.36,chest(1.36,.07)-.02,.17,.1,.06),m,B.body,.014)),...[1.14,.94,.74].map(y=>button(0,y,chest(y,.075),'#fff4de',.045)),st(-.27,1.12,.09,.2),st(.28,1.0,.075,-.3),st(-.24,.78,.075,.5),st(.25,.7,.09,0),pants('tint',.25,.24),...[-1,1].map(q=>clay(both(leg(q,.6,.2,.262),(x,y,z)=>abs(y-.31)-.045,.03),m,B.body,.02)),
   ...[-1,1].flatMap(q=>[clay(join(.08,ell(q*.245,.16,.13,.23,.16,.31)),m,B.body,.02),clay(join(.03,cap([q*.245-.08,.28,.28],[q*.245-.12,.44,.22],.05,.035),cap([q*.245+.08,.28,.28],[q*.245+.12,.44,.22],.05,.035)),P('#ffb3c7'),B.body,.016),...[-1,1].map(e=>mesh(new T.SphereGeometry(.026,12,10),P(INK),k=>k.position.set(q*.245+e*.07,.21,.42)))])],arm:{sleeve:.93,cuff:m,puff:.03}}},
 ballet:()=>{const ruf=(r0,r1,y0,dy,w,ph)=>{const nu=220,nv=10,p=[],ix=[];for(let j=0;j<=nv;j++)for(let i=0;i<=nu;i++){const a=i/nu*TAU,t=j/nv,r=mix(r0,r1,t);p.push(sin(a)*r,y0-dy*t*t+w*t*sin(a*17+ph),cos(a)*r*.92)}for(let j=0;j<nv;j++)for(let i=0;i<nu;i++){const a=j*(nu+1)+i;ix.push(a,a+nu+1,a+1,a+1,a+nu+1,a+nu+2)}const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setIndex(ix);g.computeVertexNormals();return g},m=P('#fff4de',{roughness:.9});return{torso:[clay(both(top(.8,.045),(x,y,z)=>y-1.36+.1*cos(x*7),.03),CLOTH),clay(both(grow(torsoF,.015),(x,y,z)=>max(1.24-y,-9),.02),SKIN),...[-1,1].map(q=>mesh(new T.TubeGeometry(new T.CatmullRomCurve3([V(q*.24,1.2,.42),V(q*.27,1.4,.26),V(q*.26,1.48,0),V(q*.2,1.3,-.34)]),24,.035,10),CLOTH)),
   mesh(ruf(.36,.84,.92,.2,.05,0),CLOTH),mesh(ruf(.36,.9,.86,.26,.055,1.2),m),mesh(ruf(.36,.86,.8,.3,.05,2.4),CLOTH),clay(both(grow(torsoF,.075),(x,y,z)=>abs(y-.95)-.04,.02),P('#ffd257',{roughness:.4})),(()=>{const k=flowerG('#fff4de',.13);put2(k,.0,1.18,.07);return k})(),
   ...legsS(),...[-1,1].flatMap(q=>[clay(shoe(q,-.012),CLOTH,B.body,.02),...[.3,.4].map(y=>mesh(new T.TorusGeometry(.165,.022,10,30),CLOTH,k=>{k.position.set(q*.232,y,.0);k.rotation.x=PI/2+(y>.35?.3:-.3)}))])],arm:{sleeve:0}}},
 // 2026-12-30: two more.
 penguin:()=>{const b=join(.12,ell(0,.8,0,.62,.55,.52),both(grow(torsoF,.075),(x,y,z)=>.7-y,.04)),w=P('#fffaf0',{roughness:.9}),o=P('#ff9b3c',{roughness:.6});return{torso:[clay(b,CLOTH),clay(both(grow(b,.014),(x,y,z)=>max(min(hypot(x/.42,(y-.76)/.47),hypot(x/.33,(y-1.16)/.33))-1,-z)*.3,.02),w,B.body,.018),mesh(new T.TorusGeometry(.32,.12,20,48),CLOTH,m=>{m.rotation.x=PI/2-.12;m.position.set(0,1.45,.01);m.scale.set(1.05,.95,1)}),
   ...[-1,1].map(q=>clay(ell(q*.15,1.33,chest(1.33,.12),.14,.095,.06),P('#e2473a'),B.body,.014)),clay(ball(0,1.33,chest(1.33,.15),.055),P('#c9372c'),B.body,.014),clay(lock([[0,.5,-.4],[0,.36,-.62],[0,.34,-.78]],.2,.05),CLOTH,B.body,.02),
   ...[-1,1].flatMap(q=>[clay(leg(q,.55,.25,.2),CLOTH,B.body,.022),clay(join(.05,ell(q*.27,.1,.1,.2,.1,.22),...[-1,0,1].map(e=>cap([q*.27,.09,.14],[q*.27+e*.17,.075,.42-.05*abs(e)],.085,.075))),o,B.body,.018)])],arm:{sleeve:1,cuff:null,puff:.06,glove:null}}},
 wizard:()=>{const R2=y=>mix(.44,.86,pow(cl((1.4-y)/1.28),.95)),robe=(x,y,z)=>{const q=atan2(x,z),t=cl((1.4-y)/1.28);return max((hypot(x,z*1.1)-R2(y)-.03*t*sin(q*11))*.85,smax(y-1.42,.09-y,.05))},g=P('#ffd257',{roughness:.35}),at=(a,y,o=.03)=>{const r=R2(y)+o;return V(sin(a)*r,y,cos(a)*r/1.1)},st=(a,y,s,r)=>{const k=starG(s,'#ffd257');k.position.copy(at(a,y));k.rotation.set(-.26,a,r);return k};
  return{torso:[clay(join(.05,robe,top(.8,.05)),CLOTH,[-1.1,-.05,-1,1.1,1.6,1],.024),mesh(skin((x,y,z)=>{const q=atan2(x,z),r=hypot(x,z*1.1)-R2(.13)-.03*sin(q*11);return hypot(r,y-.13)-.05},[-1.1,-.05,-1,1.1,.3,1],.02),g),
   clay(cut(ell(0,1.47,-.02,.52,.17,.45),ell(0,1.62,.1,.3,.24,.32),.05),CLOTH,B.body,.02),mesh(new T.TorusGeometry(1,.045/.56,12,60),g,m=>{const r=R2(.86)+.02;m.position.y=.86;m.rotation.x=PI/2;m.scale.set(r,r/1.1,.6)}),...[-.07,.09].map((x,i)=>clay(cap([x*.6,.84,R2(.84)/1.1+.03],[x*1.5,.52-.08*i,R2(.5)/1.1+.06],.03,.045),g,B.body,.014)),
   st(-.42,1.14,.09,.2),st(.38,1.2,.07,-.3),st(.62,.58,.12,.1),st(-.62,.48,.1,-.2),st(-.95,.8,.08,.3),st(1.0,.86,.08,-.1),st(.18,.34,.07,.4),...shoes('#5b3d78','#ffd257')],arm:{sleeve:.9,cuff:g,puff:.1}}},
 bee:()=>{const f=join(.1,ell(0,.84,0,.63,.54,.55),both(grow(torsoF,.06),(x,y,z)=>.8-y,.04)),k=P('#3b2a2e',{roughness:.85}),w=P('#eef8ff',{roughness:.25,transparent:true,opacity:.86});return{torso:[...[-1,1].flatMap(q=>[mesh(skin(ell(0,0,0,.44,.3,.05),[-.5,-.35,-.1,.5,.35,.1],.018),w,m=>{m.position.set(q*.78,1.28,-.42);m.rotation.set(0,q*.25,q*.5)}),mesh(skin(ell(0,0,0,.3,.2,.045),[-.35,-.25,-.1,.35,.25,.1],.016),w,m=>{m.position.set(q*.74,.86,-.42);m.rotation.set(0,q*.25,-q*.25)})]),
   clay(f,CLOTH),...stripes(f,[.58,.86,1.14],.062,k),neckline(.27,1.46,P('#fff4de',{roughness:.95}),.09),pants('#3b2a2e',.27,.2),...shoes('#3b2a2e','#ffc93c')],arm:{sleeve:.93,m:k,cuff:CLOTH}}},
 hero:()=>{const suit='#3f63b0',c=(()=>{const nu=70,nv=40,p=[],ix=[];for(let j=0;j<=nv;j++)for(let i=0;i<=nu;i++){const u=i/nu*2-1,t=j/nv,w=mix(.42,1.02,pow(t,.75));p.push(u*w,mix(1.47,.22,t)+.04*cos(u*9)*t,-.3-.26*t+.3*u*u*(1-.35*t)+.055*sin(u*11)*t)}for(let j=0;j<nv;j++)for(let i=0;i<nu;i++){const a=j*(nu+1)+i;ix.push(a,a+nu+1,a+1,a+1,a+nu+1,a+nu+2)}const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(p,3));g.setIndex(ix);g.computeVertexNormals();return mesh(g,CLOTH)})(),k=starG(.2,'#ffd257');put2(k,0,1.08,.06);return{torso:[c,clay(top(.6,.045),P(suit)),mesh(new T.TorusGeometry(.3,.1,18,48),CLOTH,m=>{m.rotation.x=PI/2-.16;m.position.set(0,1.45,.03);m.scale.set(1.08,.95,1)}),k,clay(both(grow(torsoF,.075),(x,y,z)=>abs(y-.7)-.055,.02),P('#ffd257',{roughness:.4})),pants(suit,.27,.2),clay(both(join(.08,both(grow(torsoF,.045),(x,y,z)=>y-.72,.03),leg(-1,.66,.5,.25,.235),leg(1,.66,.5,.25,.235)),(x,y,z)=>.5-y,.03),CLOTH),...boots('tint','#ffd257')],arm:{sleeve:.95,m:P(suit),cuff:CLOTH}}},
 dino:()=>{const b=join(.12,ell(0,.8,0,.6,.5,.5),both(grow(torsoF,.075),(x,y,z)=>.7-y,.04)),tl=[[.1,.42,-.42],[.55,.26,-.62],[1.0,.34,-.5],[1.3,.66,-.36]],or=P('#ffb347'),sp=(x,y,z,s,rz,rx=0)=>mesh(new T.ConeGeometry(.12*s,.24*s,20),or,m=>{m.position.set(x,y,z);m.rotation.set(rx,0,rz);m.scale.z=.5});return{torso:[clay(lock(tl,.27,.04,1.05,12),CLOTH,[-1,-.05,-1.2,1.7,1.2,.3],.022),sp(.5,.56,-.58,1,.1),sp(.84,.6,-.54,.95,-.1),sp(1.12,.78,-.42,.8,.35),...[-1,1].map(q=>sp(q*.53,1.46,-.1,1.05,-q*.6)),
   clay(b,CLOTH),clay(both(grow(b,.012),(x,y,z)=>max(hypot(x/.36,(y-.8)/.44)-1,-z)*.3,.02),P('#fff0c9'),B.body,.018),...[.6,.76,.92].map(y=>clay(both(grow(b,.02),(x,yy,z)=>max(abs(yy-y)-.012,abs(x)-.27+.5*(y-.76)**2,-z),.008),P('#e8c98a'),B.body,.014)),mesh(new T.TorusGeometry(.32,.12,20,48),CLOTH,m=>{m.rotation.x=PI/2-.12;m.position.set(0,1.45,.01);m.scale.set(1.05,.95,1)}),
   ...[-1,1].flatMap(q=>[clay(join(.1,ell(q*.27,.17,.1,.27,.18,.34),leg(q,.6,.25,.26)),CLOTH,B.body,.022),...[-1,0,1].map(e=>mesh(new T.SphereGeometry(.06,16,12),P('#fff4de'),m=>{m.position.set(q*.27+e*.13,.1,.41-.04*abs(e));m.scale.set(1,1,.9)}))])],arm:{sleeve:.95,cuff:CLOTH,puff:.05}}},
 knight:()=>{const mt=P('#c5ccd9',{roughness:.28}),d=P('#98a2b5',{roughness:.35}),k=starG(.17,'#ffd257');put2(k,0,1.1,.095);return{torso:[clay(top(.62,.055),mt),clay(both(both(grow(torsoF,.085),(x,y,z)=>max(abs(x)-.3+.1*max(0,y-1),-z),.02),(x,y,z)=>max(y-1.4,.62-y),.02),CLOTH),clay(both((x,y,z)=>hypot(x,(z-.0)*1.0)-.5-.12*(.7-y),(x,y,z)=>max(abs(x)-.26,-z,y-.68,.4-y),.02),CLOTH,B.body,.02),k,clay(both(grow(torsoF,.1),(x,y,z)=>abs(y-.68)-.05,.02),P('#6a4634')),mesh(new T.TorusGeometry(.07,.022,10,24),P('#ffd257',{roughness:.3}),m=>m.position.set(0,.68,.52)),mesh(new T.TorusGeometry(.29,.09,18,48),d,m=>{m.rotation.x=PI/2-.12;m.position.set(0,1.46,.01);m.scale.set(1.05,.95,1)}),
   pants('#98a2b5',.27,.2),...[-1,1].flatMap(q=>[clay(ell(q*.235,.42,.1,.15,.13,.17),mt,B.body,.018),clay(shoe(q,.02),mt,B.body,.02),clay(sole(q),d,B.body,.02),clay(both(ell(q*.5,1.33,0,.27,.22,.27),(x,y,z)=>1.24-y,.04),mt,B.body,.02),clay(both(ell(q*.5,1.33,0,.285,.235,.285),(x,y,z)=>abs(y-1.26)-.03,.02),P('#ffd257',{roughness:.35}),B.body,.018)])],arm:{sleeve:.72,m:mt,cuff:P('#ffd257',{roughness:.35}),glove:'#98a2b5',puff:.02}}},
 space:()=>{const w=P('#f5f3ee',{roughness:.6}),g=P('#b9c2d0',{roughness:.4});return{torso:[clay(join(.1,top(.55,.1),ell(0,.86,0,.58,.46,.5)),w),clay(both(join(.1,grow(torsoF,.115),ell(0,.86,0,.595,.475,.515)),(x,y,z)=>abs(y-.62)-.045,.02),CLOTH),mesh(new T.TorusGeometry(.34,.1,18,48),g,m=>{m.rotation.x=PI/2-.1;m.position.set(0,1.47,.01);m.scale.set(1.05,.95,1)}),clay(box(0,1.0,.53,.23,.17,.07,.05),g,B.body,.016),
   ...[['#ff5f52',-.12,1.07],['#ffc93c',0,1.07],['#6fcf6a',.12,1.07]].map(([c,x,y])=>mesh(new T.SphereGeometry(.042,18,12),P(c,{roughness:.25}),m=>{m.position.set(x,y,.6);m.scale.z=.5})),clay(box(0,.94,.595,.15,.035,.015,.012),P('#39435a'),B.body,.012),...[-1,1].map(q=>clay(box(q*.32,1.0,-.42,.2,.36,.16,.09),g,B.body,.022)),pants('#f5f3ee',.27,.255),...[-1,1].map(q=>clay(both(leg(q,.66,.27,.29,.27),(x,y,z)=>abs(y-.46)-.035,.02),CLOTH,B.body,.018)),...boots('tint','#f5f3ee')],arm:{sleeve:.9,m:w,cuff:CLOTH,puff:.06,glove:'#b9c2d0'}}},
 royal:()=>{const er=P('#fffaf0',{roughness:.95}),R2=y=>mix(.47,.86,pow(cl((1.42-y)/1.3),.9)),robe=(x,y,z)=>{const q=atan2(x,z),t=cl((1.42-y)/1.3);return max((hypot(x,z*1.1)-R2(y)-.025*t*sin(q*13))*.85,smax(y-1.42,.09-y,.05))},open=(x,y,z)=>max(abs(x)-.13-.2*cl((1.42-y)/1.3),-z),ed=q=>new T.CatmullRomCurve3([...Array(16)].map((_,i)=>{const y=mix(1.4,.1,i/15),x=q*(.15+.2*cl((1.42-y)/1.3)),r=R2(y)+.02;return V(x,y,sqrt(max(.01,r*r-x*x))/1.1)})),dots=[];
  for(const q of[-1,1])for(let i=0;i<6;i++){const p=ed(q).getPoint(.12+i*.16);dots.push(mesh(new T.SphereGeometry(1,12,10),P('#3b2a2e'),m=>{m.position.set(p.x+q*.01,p.y,p.z+.075);m.scale.set(.02,.042,.012)}))}for(let i=0;i<9;i++){const a=(i/8-.5)*2.3;if(abs(a)<.25)continue;dots.push(mesh(new T.SphereGeometry(1,12,10),P('#3b2a2e'),m=>{m.position.set(sin(a)*.49,1.42-.05*cos(a),cos(a)*.47);m.scale.set(.024,.04,.024)}))}
  return{torso:[clay(join(.05,top(.6,.035),both((x,y,z)=>hypot(x,z*1.1)-mix(.46,.6,cl((.95-y)/.75)),(x,y,z)=>max(y-.95,.2-y),.04)),P('#ffd97a',{roughness:.6})),...[1.16,.98,.8,.62].map(y=>mesh(new T.SphereGeometry(.045,16,12),P('#e8436a',{roughness:.2}),m=>{m.position.set(0,y,max(chest(y,.03),mix(.46,.6,cl((.95-y)/.75))/1.1)+.015);m.scale.z=.6})),
   clay(cut(robe,open,.03),CLOTH,[-1.1,-.05,-1,1.1,1.6,1],.024),...[-1,1].map(q=>mesh(new T.TubeGeometry(ed(q),40,.075,14),er)),mesh(skin((x,y,z)=>{const r=hypot(x,z*1.1)-R2(.12);return max(hypot(r,(y-.12))-.08,-open(x,y,z))},[-1.1,-.05,-1,1.1,.3,1],.02),er),mesh(new T.TorusGeometry(.38,.15,22,56),er,m=>{m.rotation.x=PI/2-.12;m.position.set(0,1.42,.01);m.scale.set(1.08,.98,.85)}),...dots,mesh(new T.SphereGeometry(.09,22,16),P('#ffd257',{roughness:.25}),m=>{m.position.set(0,1.32,.55);m.scale.z=.6}),...shoes('#8a2438','#ffd257')],arm:{sleeve:.86,cuff:er,puff:.09}}},
};

// ── Drawing ───────────────────────────────────────────────────────────────
S.add(new T.HemisphereLight('#efe6ff','#d8b9a0',.5));
const sun=new T.DirectionalLight('#ffe9cf',2.5),sky=new T.DirectionalLight('#f1ecff',1.55),rim=new T.DirectionalLight('#cfd8ff',1.5);
for(const l of[sun,sky,rim]){l.castShadow=true;l.shadow.mapSize.set(1024,1024);l.shadow.bias=-.0012;l.shadow.normalBias=.022;Object.assign(l.shadow.camera,{left:-2.6,right:2.6,top:2.8,bottom:-2.8,near:1,far:24});l.target.position.set(0,1.9,0);S.add(l,l.target)}
const quad=(f,u,b)=>{const m=new T.ShaderMaterial({uniforms:u,vertexShader:'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:f,depthTest:false,depthWrite:false,...b}),s=new T.Scene(),k=new T.Mesh(new T.PlaneGeometry(2,2),m);k.frustumCulled=false;s.add(k);return{s,u}},flat=new T.OrthographicCamera(-1,1,1,-1,0,1);
const addQ=quad('uniform sampler2D t;uniform float k;varying vec2 u;void main(){gl_FragColor=min(texture2D(t,u),vec4(9.))*k;}',{t:{value:null},k:{value:1}},{blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneFactor,blendEquation:T.AddEquation});
const outQ=quad('uniform sampler2D t;uniform float e;varying vec2 u;vec3 ac(vec3 x){return clamp((x*(2.51*x+.03))/(x*(2.43*x+.59)+.14),0.,1.);}void main(){vec4 q=texture2D(t,u);vec3 c=q.rgb/max(q.a,.0001);c=pow(ac(c*e),vec3(1./2.2));gl_FragColor=vec4(clamp(c,0.,1.)*q.a,q.a);}',{t:{value:null},e:{value:.62}},{blending:T.NoBlending});
const hal=(i,b)=>{let f=1,r=0;while(i>0){f/=b;r+=f*(i%b);i=floor(i/b)}return r};
const rt=new T.WebGLRenderTarget(W,H,{type:T.HalfFloatType}),acc=new T.WebGLRenderTarget(W,H,{type:T.FloatType,minFilter:T.NearestFilter,magFilter:T.NearestFilter});
const cam=new T.OrthographicCamera(-VW/2,VW/2,VH-FOOT,-FOOT,.1,40);cam.position.set(0,sin(EL)*20,cos(EL)*20);cam.lookAt(0,0,0);cam.updateMatrixWorld();
const hole=new T.MeshBasicMaterial({colorWrite:false,side:T.DoubleSide}),pv=document.createElement('canvas'),px=pv.getContext('2d');
const box2=(a,b)=>V(sqrt(-2*Math.log(max(a,1e-4)))*cos(TAU*b),sqrt(-2*Math.log(max(a,1e-4)))*sin(TAU*b),0);
const names=[];
// Draws what of [show] is made of [tag]; the rest of it, and [solid], only hides.
async function shot(name,show,tag,solid=[]){if(ONLY.length&&!ONLY.some(o=>name.startsWith(o)))return;root.clear();let any=false;
 for(const[list,on]of[[show,1],[solid,0]])for(const o of list){root.add(o);o.traverse(m=>{if(!m.isMesh)return;m.userData.m??=m.material;const y=on&&m.userData.m.userData.tag==tag;any||=y;m.visible=true;m.material=y?m.userData.m:hole;m.renderOrder=y?(m.userData.m.transparent?2:1):0;if(!y&&m.userData.m.transparent)m.visible=false})}
 if(!any)return;
 R.setRenderTarget(acc);R.clear();addQ.u.t.value=rt.texture;addQ.u.k.value=1/SAMPLES;
 for(let i=0;i<SAMPLES;i++){const a=hal(i+1,2),b=hal(i+1,3),e=hal(i+1,5),d=hal(i+1,7),j=box2(a,b);
  sun.position.set(-4.6+j.x*1.1,6.6+j.y*1.1,7.2+(e-.5)*2);const r=sqrt(e),q=d*TAU;sky.position.set(cos(q)*r,sqrt(1-e)+.12,sin(q)*r*.9+.25).multiplyScalar(9);rim.position.set(6.5+j.y*.8,5+j.x*.9,-5.5);
  for(const l of[sun,sky,rim])l.position.y+=1.9;
  cam.setViewOffset(W,H,hal(i+1,2)-.5,hal(i+1,3)-.5,W,H);R.setRenderTarget(rt);R.setClearColor(0,0);R.clear();R.render(S,cam);R.setRenderTarget(acc);R.render(addQ.s,flat)}
 R.setRenderTarget(null);R.clear();outQ.u.t.value=acc.texture;outQ.u.e.value=tag=='plain'?1.12:.62;R.render(outQ.s,flat);pv.width=W;pv.height=H;px.clearRect(0,0,W,H);px.drawImage(R.domElement,0,0);
 const blob=await new Promise(r=>pv.toBlob(r,'image/png'));await fetch('/pic/'+name,{method:'POST',body:blob});names.push(name)}
const want=n=>!ONLY.length||ONLY.some(o=>n.startsWith(o)||o.startsWith(n));
const spot=(x,y,z)=>{const v=V(x,y,z);root.updateMatrixWorld(true);v.applyMatrix4(root.matrixWorld).project(cam);return[+((v.x+1)/2).toFixed(4),+((1-v.y)/2).toFixed(4)]};
try{
 const head=()=>[clay(headF,SKIN,B.head,.026),clay(nose,SKIN,[-.2,HY-.35,.7,.2,HY,1.1],.012)],H1=head(),blob=clay(grow(torsoF,.02),SKIN);
 await shot('head',H1,'skin');
 for(const[n,f]of Object.entries(FACES)){if(!want('face_'+n))continue;const{eyes,rest,same,own,s=1,shut:up=1}=f(),b=[-1,1].map(blush);if(!own){await shot(`face_${n}_lash`,[-1,1].flatMap(q=>same||(n=='wink'&&q>0)?lidShut(q,up):lid(q,s)),'plain',H1)}for(const t of['plain','hair','iris'])await shot(`face_${n}_${t}`,[...eyes,...rest,...b],t,H1);if(!same)await shot(`face_${n}_shut`,[...[-1,1].flatMap(q=>shut(q,-1)),...rest,...b],'plain',H1)}
 if(want('lash_shut'))await shot('lash_shut',[-1,1].flatMap(q=>lidShut(q,-1)),'plain',H1);
 for(const[n,f]of Object.entries(BEARDS))if(want('beard_'+n))await shot('beard_'+n,[f()],'hair',H1);
 for(const[n,f]of Object.entries(HAIRS)){if(!want('hair_'+n))continue;const F=f();for(const u of[0,1]){const m=[clay(u?under(F):F,HAIR,B.hair,.026),...(TIES[n]?.()??[]).filter(()=>!u||n!='ponytail')],k=`hair_${n}${u?'_u':''}`;await shot(k+'_back',m,'hair');await shot(k+'_backp',m,'plain');await shot(k,m,'hair',[...H1,blob]);await shot(k+'_p',m,'plain',[...H1,blob])}}
 for(const[n,f]of Object.entries(HATS)){if(!want('hat_'+n))continue;const m=f(),h=OPEN.has(n)&&n!='bow'?[...H1,clay(n=='headphones'?crown(.1,{a:0}):grow(hd,.13),SKIN,B.head,.03)]:H1;for(const t of['tint','plain'])await shot(`hat_${n}_${t}`,m,t,n=='party'?H1:h)}
 for(const[n,f]of Object.entries(GLASSES)){if(!want('glasses_'+n))continue;await shot('glasses_'+n,f(),'plain',H1)}
 for(const[n,f]of Object.entries(CLOTHES)){if(!want('clothes_'+n))continue;const c=f();for(const t of['tint','skin','plain'])await shot(`clothes_${n}_${t}`,c.torso,t);
  for(const[k,q]of[['l',-1],['r',1]]){const a=arm(q,c.arm);for(const t of['tint','skin','plain'])await shot(`clothes_${n}_${k}_${t}`,a,t)}}
 // The arms that move, seen straight from the front.
 root.rotation.y=0;const armAt=spot(0,1.5,0),handAt=spot(.76,1.5,0);
 for(const[n,f]of Object.entries(CLOTHES)){if(!want('arm_'+n))continue;const c=f();for(const k of['open','shut']){const a=arm(1,c.arm,k);for(const t of['tint','skin','plain'])await shot(`arm_${n}_${k}_${t}`,a,t)}}
 root.rotation.y=YAW;
 await fetch('/done',{method:'POST',body:JSON.stringify({names,w:W,h:H,at:{arm:armAt,hand:handAt,shoulder:spot(SH[0],SH[1],0),foot:spot(0,0,0),head:spot(0,HY,0),headTop:spot(0,HY+.95,0),tile:spot(0,1.0,chest(1.0,.14)),tileX:spot(.21,1.0,chest(1.0,.14)),tileY:spot(0,1.21,chest(1.21,.14)),capTile:spot(0,HY+.76,1.02)}})})
}catch(e){await log(e&&e.stack||e);await fetch('/done',{method:'POST',body:'{}'})}
