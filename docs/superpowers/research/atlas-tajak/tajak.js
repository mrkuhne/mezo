// Drawing source of the four landscapes shown to the owner on 2026-12-31 (Ma, Terhelés, Regeneráció, Alvás); numbers to port to PCLandscape.swift. Waiting for his OK.
// the same numbers as PCLandscape.swift. y in points from the canvas top; the lead starts at 186
const RISE=186;
const vivid=(h,k)=>{let [r,g,b]=[1,3,5].map(i=>parseInt(h.slice(i,i+2),16));const l=.2126*r+.7152*g+.0722*b;return '#'+[r,g,b].map(v=>Math.max(0,Math.min(255,Math.round(l+(v-l)*k))).toString(16).padStart(2,'0')).join('')};
const rnd=(i,k)=>{const v=Math.sin(i*12.9898+k*78.233)*43758.5453;return v-Math.floor(v)};
const SC={
 dusk:{h:640,sky:[[0,'#131A2C'],[80,'#25274F'],[112,'#442F62'],[140,'#6A3A62'],[166,'#8C4A5A'],[190,'#B06C58'],[240,'#5A4A6A'],[540,'#12303A']],
  light:['255,186,120',.49,190,132,.46],sun:[.47,196,18,'255,218,160',.92],clouds:[[.62,112,74,4,.10],[.98,136,56,4,.08],[.36,122,46,3.5,.07]],cc:'255,178,158',birds:[[.355,140,5],[.40,132,4],[.33,130,3.5]],stars:16,starH:110,mc:'236,170,190',
  ridges:[{y:170,f:1.29,w:[[20,5.2,.6],[9,11.3,2.1],[3,27,.4]],c:'#443A6C',m:.05,rim:'255,190,160',rc:.47},
   {y:220,f:1,w:[[24,3.7,2.9],[8,9.1,.3],[3,23,1.8]],c:'#2C4672',m:.03,p:[[.575,11],[.60,15],[.622,12],[.80,13],[.825,18],[.85,14],[.965,15],[.985,19]],pc:'#22385F',hut:.705,smoke:1},
   {y:274,f:1,w:[[20,4.4,4.6],[7,12.7,1.2]],c:'#1C4C62',m:.03,rim:'180,230,220',p:[[.585,19],[.615,26],[.642,20],[.672,30],[.70,22],[.95,28],[.98,34]],pc:'#143A4C'},
   {y:336,f:1,w:[[16,3.1,1.1],[5,10.3,3.3]],c:'#123E48',m:.03,rim:'150,220,200',p:[[.55,24],[.578,33],[.605,27],[.965,30],[.99,38]],pc:'#0D2F39'}]},
 dusk0:{h:760,sky:[[0,'#121A26'],[86,'#17293B'],[113,'#28465A'],[157,'#505C6C'],[181,'#705C60'],[238,'#4A5262'],[540,'#182E3B']],
  light:['250,170,122',.83,178,150,.42],sun:[.835,199,17,'255,206,160',.72],clouds:[[.62,120,70,4,.05],[.95,138,60,4,.06]],cc:'250,190,160',birds:[[.47,150,5],[.515,142,4],[.44,140,3.5]],stars:14,starH:140,
  ridges:[{y:170,w:[[20,5.2,.6],[9,11.3,2.1],[3,27,.4]],c:'#334C64',m:.07},{y:220,w:[[24,3.7,2.9],[8,9.1,.3],[3,23,1.8]],c:'#2C4A5E',m:.12},{y:274,w:[[20,4.4,4.6],[7,12.7,1.2]],c:'#203C4C',m:.12,p:[[.80,10],[.822,15],[.845,21],[.872,27],[.90,19],[.982,20]],pc:'#1A3240',hut:.942},{y:336,w:[[16,3.1,1.1],[5,10.3,3.3]],c:'#182E3B',m:.06},{y:520,w:[[18,3.4,3.6],[5,9.2,.4]],c:'#15242F',m:.05}]},
 peaks:{h:640,sky:[[0,'#121A26'],[90,'#1E2234'],[150,'#3A3046'],[214,'#5E3F4A'],[270,'#7E524E'],[330,'#4A3A4A'],[640,'#1E2433']],
  light:['252,152,112',.16,262,190,.48],sun:[.155,262,20,'255,204,164',.70],clouds:[[.86,196,70,5,.07],[.30,214,60,4,.06],[.97,226,60,4,.07]],cc:'250,176,150',birds:[[.80,176,5],[.84,168,4],[.77,166,3.5]],stars:10,starH:130,
  ridges:[{y:276,w:[[40,5.1,.2],[17,12.3,1.2],[5,29,.4]],c:'#4C4056',m:.08,s:1,lit:'255,176,146'},{y:326,w:[[30,6.6,2.4],[12,15,.7],[4,33,0]],c:'#3B3649',m:.10,s:1,lit:'240,150,132'},{y:388,w:[[18,3.9,4.1],[8,9.7,1]],c:'#2A2E40',m:.08,p:[[.015,14],[.03,17],[.055,25],[.085,20],[.11,14],[.135,10],[.90,13],[.93,18],[.96,24],[.985,17]],pc:'#222638'},{y:452,w:[[14,3,.8],[4,11,2]],c:'#1E2433',m:.05}]},
 lake:{h:640,sky:[[0,'#121A26'],[90,'#16303A'],[160,'#264A55'],[226,'#38595F'],[280,'#33555D'],[640,'#172C32']],
  light:['255,226,178',.88,232,150,.26],sun:[.9,236,14,'255,236,200',.55],glint:.9,birds:[[.10,196,5],[.145,188,4],[.07,186,3.5]],stars:0,starH:0,clouds:[[.12,150,90,9,.045],[.74,132,110,10,.045],[.93,208,60,8,.05],[.06,214,50,6,.05]],
  ridges:[{y:262,w:[[22,4.4,.9],[8,10.1,2.6],[3,24,.4]],c:'#33565F',m:.07},{y:304,w:[[18,3.6,3.4],[7,9.4,.2]],c:'#294953',m:.07,p:[[.02,15],[.04,20],[.065,13],[.78,9],[.80,12],[.82,17],[.845,14],[.93,16],[.955,21],[.98,15]],pc:'#25454E'}],
  water:[334,404,'#3D656C','#25444D'],
  near:[{y:410,w:[[13,3.2,2.2],[4,9.8,.6]],c:'#1D3A40',m:.05,p:[[.02,30],[.055,38],[.095,29],[.94,31],[.975,40]],pc:'#143036'},{y:468,w:[[12,2.9,.3],[4,11.5,1.4]],c:'#172C32',m:.03}],reeds:1},
 night:{h:640,sky:[[0,'#121A26'],[90,'#1A1D38'],[180,'#292850'],[270,'#3B3566'],[330,'#3A3562'],[640,'#191E32']],
  light:['206,172,255',.09,236,150,.34],band:1,shoot:[.84,196],flies:16,stars:46,starH:290,moon:[.09,236,15],
  ridges:[{y:316,w:[[18,4.7,.4],[8,10.9,1.9],[3,25,.8]],c:'#37335A',m:.07},{y:356,w:[[20,3.4,2.7],[7,9.6,.5]],c:'#2B2A4A',m:.08},{y:404,w:[[16,4.1,4.4],[6,11.9,1]],c:'#20233C',m:.07,p:[[.012,11],[.03,15],[.052,22],[.08,17],[.105,12],[.865,12],[.89,16],[.915,24],[.945,19],[.97,13]],hut:.14,pc:'#1A1D33'},{y:458,w:[[13,3,1.3],[4,10.7,3]],c:'#191E32',m:.04}]}};
for(const [n,S] of Object.entries(SC)){const k={dusk0:1.4,dusk:1,peaks:1.45,lake:1.4,night:1.3}[n];S.sky=S.sky.map(([a,c],i)=>[a,i?vivid(c,k):c]);for(const q of [...S.ridges,...(S.near||[])]){q.c=vivid(q.c,k);if(q.pc)q.pc=vivid(q.pc,k)}if(S.water)S.water=S.water.map(v=>typeof v=='string'?vivid(v,k):v)}
const TAU2=Math.PI*2;
const tri_=t=>2/Math.PI*Math.asin(Math.sin(t));
const crest=(r,x)=>{if(r.f)x=r.f-x;return r.y-r.w.reduce((s,[k,f,p])=>s+k*(r.s?tri_(x*f+p):Math.sin(x*f+p)),0);};
function land(ctx,w,name='dusk'){const S=SC[name],H=S.h;
 let g=ctx.createLinearGradient(0,0,0,H);S.sky.forEach(([a,c])=>g.addColorStop(a/H,c));ctx.fillStyle=g;ctx.fillRect(0,0,w,H);
 const [lc,lx,ly,lr,la]=S.light;const s=ctx.createRadialGradient(w*lx,ly,0,w*lx,ly,lr);s.addColorStop(0,`rgba(${lc},${la})`);s.addColorStop(.4,`rgba(${lc},${la*.44})`);s.addColorStop(1,`rgba(${lc},0)`);ctx.fillStyle=s;ctx.fillRect(0,0,w,H);
 for(let i=0;i<S.stars;i++){if(!name.startsWith('dusk')&&Math.abs(rnd(i,1)-.5)<.24&&rnd(i,2)*(S.starH-60)>60)continue;if(S.moon&&Math.hypot(rnd(i,1)*w-S.moon[0]*w,60+rnd(i,2)*(S.starH-60)-S.moon[1])<30)continue;ctx.fillStyle=`rgba(234,240,246,${.25+.3*rnd(i,3)})`;ctx.beginPath();ctx.arc(rnd(i,1)*w,60+rnd(i,2)*(S.starH-60),.6+.6*rnd(i,4),0,7);ctx.fill()}
 for(const [x,y,rw,rh,a] of S.clouds||[]){ctx.save();ctx.filter=`blur(${8*(ctx.getTransform().a)}px)`;ctx.fillStyle=`rgba(${S.cc||'214,236,236'},${a*2})`;ctx.beginPath();ctx.ellipse(x*w,y,rw,rh,0,0,7);ctx.fill();ctx.restore()}
 if(S.band){ctx.save();ctx.filter=`blur(${16*ctx.getTransform().a}px)`;ctx.strokeStyle='rgba(196,170,255,.13)';ctx.lineWidth=34;ctx.beginPath();ctx.moveTo(w*.5,20);ctx.quadraticCurveTo(w*.86,120,w*1.05,290);ctx.stroke();ctx.restore()}
 if(S.shoot){const [x,y]=S.shoot,X=x*w,q=ctx.createLinearGradient(X,y,X+34,y-17);q.addColorStop(0,'rgba(240,232,255,.75)');q.addColorStop(1,'rgba(240,232,255,0)');ctx.strokeStyle=q;ctx.lineWidth=1.3;ctx.lineCap='round';ctx.beginPath();ctx.moveTo(X,y);ctx.lineTo(X+34,y-17);ctx.stroke()}
 if(S.sun){const [x,y,q,c,a]=S.sun;const G=ctx.createRadialGradient(x*w,y,0,x*w,y,q);G.addColorStop(0,`rgba(${c},${a})`);G.addColorStop(.86,`rgba(${c},${a*.86})`);G.addColorStop(1,`rgba(${c},0)`);ctx.fillStyle=G;ctx.beginPath();ctx.arc(x*w,y,q,0,7);ctx.fill()}
 for(const [x,y,b] of S.birds||[]){const X=x*w;ctx.strokeStyle='rgba(18,26,38,.62)';ctx.lineWidth=1.1;ctx.lineCap='round';ctx.beginPath();ctx.moveTo(X-b,y-b*.35);ctx.quadraticCurveTo(X-b*.4,y-b*.55,X,y);ctx.quadraticCurveTo(X+b*.4,y-b*.55,X+b,y-b*.35);ctx.stroke()}
 if(S.moon){const [x,y,r]=S.moon;ctx.fillStyle='rgba(234,226,248,.82)';const p=new Path2D();p.arc(x*w,y,r,0,7);const q=new Path2D();q.rect(0,0,w,H);q.arc(x*w+r*.55,y-r*.28,r*.92,0,7);ctx.save();ctx.clip(q,'evenodd');ctx.fill(p);ctx.restore()}
 const hill=r=>{const p=new Path2D();p.moveTo(0,H);for(let k=0;k<=160;k++){const x=k/160;p.lineTo(x*w,crest(r,x))}p.lineTo(w,H);p.closePath();ctx.fillStyle=r.c;ctx.fill(p);
  const m=ctx.createLinearGradient(0,r.y-34,0,r.y+130);m.addColorStop(0,'rgba(190,200,214,0)');m.addColorStop(.21,`rgba(${S.mc||'190,200,214'},${r.m*.5})`);m.addColorStop(.6,`rgba(${S.mc||'190,200,214'},${r.m})`);m.addColorStop(1,'rgba(190,200,214,0)');ctx.fillStyle=m;ctx.fill(p);
  if(r.lit){ctx.save();ctx.clip(p);const N=200,Y=k=>crest(r,k/N);let pk=null;
   for(let k=1;k<=N;k++){if(Y(k)<=Y(k-1)&&Y(k)<Y(k+1))pk=k;else if(pk!=null&&(Y(k)>=Y(k-1)&&Y(k)>Y(k+1)||k==N)){const X=q=>(pk+(k-pk)*q)/N*w,D=Y(k)-Y(pk),al=.17*Math.max(.35,1-pk/N*.8);
     if(D>9){const g=ctx.createLinearGradient(0,Y(pk),0,Y(pk)+D*1.3+14);g.addColorStop(0,`rgba(${r.lit},${al})`);g.addColorStop(1,`rgba(${r.lit},0)`);ctx.fillStyle=g;ctx.beginPath();ctx.moveTo(X(0),Y(pk)-2);for(let j=pk;j<=k;j++)ctx.lineTo(j/N*w,Y(j)-2);
      for(const [q,v] of [[.62,1.15],[.55,.95],[.34,1.05],[.30,.70],[.10,.62]])ctx.lineTo(X(q),Y(pk)+D*v+8);ctx.closePath();ctx.fill()}pk=null}}
   ctx.restore();const e=ctx.createLinearGradient(0,0,w,0);e.addColorStop(0,`rgba(${r.lit},.42)`);e.addColorStop(.28,`rgba(${r.lit},.20)`);e.addColorStop(1,`rgba(${r.lit},.10)`);ctx.strokeStyle=e;ctx.lineWidth=.9;ctx.beginPath();for(let k=0;k<=160;k++)ctx.lineTo(k/160*w,crest(r,k/160));ctx.stroke()}
  if(r.rim){const e=ctx.createLinearGradient(0,0,w,0);const c=r.rc||1;e.addColorStop(0,`rgba(${r.rim},.05)`);if(r.rc){e.addColorStop(c-.2,`rgba(${r.rim},.15)`);e.addColorStop(c,`rgba(${r.rim},.6)`);e.addColorStop(c+.2,`rgba(${r.rim},.15)`)}else e.addColorStop(.5,`rgba(${r.rim},.05)`);e.addColorStop(1,`rgba(${r.rim},.2)`);ctx.strokeStyle=e;ctx.lineWidth=1;ctx.beginPath();for(let k=0;k<=160;k++)ctx.lineTo(k/160*w,crest(r,k/160));ctx.stroke()}
  if(r.hut){const X=r.hut*w,y=crest(r,r.hut)+4;
   if(r.smoke){for(let i=0;i<11;i++){const t=i/10,sx=X+5.2+Math.sin(t*4.4)*3.2*t+t*9,sy=y-19-t*31,q=1.5+t*4.6,G=ctx.createRadialGradient(sx,sy,0,sx,sy,q);G.addColorStop(0,`rgba(232,222,236,${.42*(1-t*.82)})`);G.addColorStop(1,'rgba(232,222,236,0)');ctx.fillStyle=G;ctx.fillRect(sx-q,sy-q,2*q,2*q)}
    ctx.fillStyle='#3A2C48';ctx.fillRect(X+3.6,y-18,3.2,8)}
   const dark=r.smoke?'#4A3550':r.pc,roof=r.smoke?'#2A2140':r.pc;ctx.fillStyle=dark;ctx.fillRect(X-7,y-9,14,10);ctx.fillStyle=roof;ctx.beginPath();ctx.moveTo(X-9.5,y-8.5);ctx.lineTo(X,y-16);ctx.lineTo(X+9.5,y-8.5);ctx.closePath();ctx.fill();
   const q=ctx.createRadialGradient(X,y-3.5,0,X,y-3.5,14);q.addColorStop(0,'rgba(255,206,130,.42)');q.addColorStop(1,'rgba(255,206,130,0)');ctx.fillStyle=q;ctx.fillRect(X-14,y-18,28,28);ctx.fillStyle='rgba(255,216,150,.95)';if(r.smoke){ctx.fillRect(X-4.4,y-6.4,3,3.4);ctx.fillRect(X+1.4,y-6.4,3,3.4)}else ctx.fillRect(X-1.7,y-5.4,3.4,3.6)}
  for(const [x,h] of r.p||[]){const y=crest(r,x)+3,X=x*w;ctx.fillStyle=r.pc;ctx.beginPath();if(h<18){ctx.moveTo(X,y-h);ctx.lineTo(X+h*.24,y);ctx.lineTo(X-h*.24,y);ctx.closePath()}else for(const [t,u,v] of [[1,.56,.15],[.80,.30,.21],[.56,0,.26]]){ctx.moveTo(X,y-h*t);ctx.lineTo(X+h*v,y-h*u);ctx.lineTo(X-h*v,y-h*u);ctx.closePath()}ctx.fill()}};
 S.ridges.forEach(hill);
 if(S.water){const [a,b,c1,c2]=S.water;const q=ctx.createLinearGradient(0,a,0,b);q.addColorStop(0,c1);q.addColorStop(1,c2);ctx.fillStyle=q;ctx.fillRect(0,a,w,H-a);
  for(let i=0;i<14;i++){const y=a+4+rnd(i,5)*(b-a-10),len=14+rnd(i,6)*40;ctx.fillStyle=`rgba(214,240,236,${.05+.07*rnd(i,7)})`;ctx.beginPath();ctx.roundRect(rnd(i,8)*w-len/2,y,len,1.2,.6);ctx.fill()}}
 if(S.glint){for(let i=0;i<16;i++){const y=S.water[0]+3+i*4.2,l=(5+i*1.5)*(.6+.8*rnd(i,12));ctx.fillStyle=`rgba(255,228,186,${.34-.014*i})`;ctx.beginPath();ctx.roundRect(S.glint*w-l/2+(rnd(i,13)-.5)*8,y,l,1.4,.7);ctx.fill()}}
 (S.near||[]).forEach(hill);
 (S.beds||[]).forEach(([k,x0,x1,a,b,n],q)=>{for(let i=0;i<n;i++){const u=q*40+i,x=x0+(x1-x0)*rnd(u,20),X=x*w,y=crest(S.ridges[k],x)+a+(b-a)*rnd(u,21),h=6+5*rnd(u,22),t=(rnd(u,23)-.5)*4;
  ctx.strokeStyle='rgba(92,170,142,.55)';ctx.lineWidth=.9;ctx.lineCap='round';ctx.beginPath();ctx.moveTo(X,y+h);ctx.quadraticCurveTo(X,y+h*.5,X+t,y);ctx.stroke();
  ctx.fillStyle=['rgba(250,200,104,.88)','rgba(252,146,120,.88)','rgba(206,168,255,.88)','rgba(244,240,248,.80)','rgba(244,132,168,.85)'][u%5];const z=1.3+rnd(u,24)*1.2;for(let p=0;p<5;p++){const A=p*TAU2/5+u;ctx.beginPath();ctx.arc(X+t+Math.cos(A)*z*.75,y+Math.sin(A)*z*.75,z*.62,0,7);ctx.fill()}}});
 if(S.reeds)for(let i=0;i<22;i++){const x=(i<13?.13+rnd(i,14)*.09:.86+rnd(i,14)*.06),y=crest(S.near[0],x)+7,h=15+rnd(i,15)*19,X=x*w,t=(rnd(i,16)-.5)*8;ctx.strokeStyle='rgba(20,52,54,.95)';ctx.lineWidth=1.3;ctx.lineCap='round';ctx.beginPath();ctx.moveTo(X,y);ctx.quadraticCurveTo(X,y-h*.6,X+t,y-h);ctx.stroke();if(i%3==0){ctx.strokeStyle='rgba(150,104,72,.9)';ctx.lineWidth=2.8;ctx.beginPath();ctx.moveTo(X+t*.8,y-h*.86);ctx.lineTo(X+t,y-h-3);ctx.stroke()}}
 for(let i=0;i<(S.flies||0);i++){const x=rnd(i,17);if(Math.abs(x-.44)<.27)continue;const X=x*w,y=398+rnd(i,18)*66,q=ctx.createRadialGradient(X,y,0,X,y,5);q.addColorStop(0,'rgba(255,226,150,.85)');q.addColorStop(.3,'rgba(255,214,130,.3)');q.addColorStop(1,'rgba(255,214,130,0)');ctx.fillStyle=q;ctx.fillRect(X-5,y-5,10,10)}
 for(let i=0;i<(S.flowers||0);i++){const x=rnd(i,9),r=S.near[0];if(Math.abs(x-.5)<.2)continue;const y=crest(r,x)+6+rnd(i,10)*46;ctx.fillStyle=['rgba(244,196,104,.78)','rgba(250,152,122,.75)','rgba(204,170,255,.75)','rgba(240,244,248,.65)'][i%4];ctx.beginPath();ctx.arc(x*w,y,1.2+rnd(i,11)*1.2,0,7);ctx.fill()}
}
function landscape(el,name){const w=el.clientWidth,H=SC[name].h,d=3;const c=document.createElement('canvas');c.width=w*d;c.height=H*d;c.style.cssText=`position:absolute;left:0;top:-68px;width:${w}px;height:${H}px;-webkit-mask-image:linear-gradient(transparent 0,#000 54px,#000 ${H-190}px,transparent ${H}px)`;const x=c.getContext('2d');x.scale(d,d);land(x,w,name);el.prepend(c)}
