const $=id=>document.getElementById(id), c=$('c'), ctx=c.getContext('2d',{alpha:false}), T=5.10;
let images={}, custom=null, time=0, idle=0, playing=false, paused=false, looping=false, hover=0, hovered=false, last=performance.now(), hold=0, ready=false;
const clamp=x=>Math.max(0,Math.min(1,x)), smooth=(a,b,t)=>{let x=clamp((t-a)/(b-a));return x*x*(3-2*x)}, ease=(a,b,t)=>{let x=clamp((t-a)/(b-a));return x*x*x*(x*(6*x-15)+10)};
function cover(im){let s=Math.max(c.width/im.width,c.height/im.height);ctx.drawImage(im,(c.width-im.width*s)/2,(c.height-im.height*s)/2,im.width*s,im.height*s)}
// Closed -> align -> crack and reveal light -> release -> open. All motion is continuous.
const ALIGN=2.30, CRACK=2.47, CRACK_END=2.95, RELEASE=3.13;
function pose(n,t){let dx=0,dy=0,scale=1,alpha=1;
 let crack=ease(CRACK,CRACK_END,t), p=ease(3.55,4.87,t), q=ease(3.25,4.09,t), m=ease(RELEASE,3.60,t);
 if(n==='veil'){alpha=1-smooth(3.55,4.68,t)}
 if(n.startsWith('panel_')){let a=n.slice(-2),z=crack*.009+p*.63;dx=a[1]==='w'?-z:z;dy=a[0]==='n'?-z:z;}
 if(n.startsWith('bolt_')){let a=n.slice(-1),z=q*.77;dx=a==='w'?-z:a==='e'?z:0;dy=a==='n'?-z:a==='s'?z:0;}
 if(n==='lock'){scale=1-m*.28;alpha=1-smooth(3.28,3.60,t);}
 return {dx,dy,scale,alpha};}
function drawLayer(l,t,light,crack){let p=pose(l.name,t);if(p.alpha<.001)return;let W=c.width,H=c.height,cx=LAYOUT.center[0],cy=LAYOUT.center[1];let x=(cx+(l.x-cx)*p.scale+p.dx)*W,y=(cy+(l.y-cy)*p.scale+p.dy)*H,w=l.w*W*p.scale,h=l.h*H*p.scale;let dark=images[l.name+'_sealed'];ctx.save();ctx.globalAlpha=p.alpha;ctx.drawImage(dark||images[l.name],x,y,w,h);if(dark&&crack>0){ctx.globalAlpha=p.alpha*crack;ctx.drawImage(images[l.name],x,y,w,h);}if(light>0){ctx.globalAlpha=p.alpha*light*(dark?crack:1);ctx.globalCompositeOperation='screen';ctx.drawImage(images[l.name+'_glow'],x,y,w,h);}const openLight=images[l.name+'_opening_light'];if(openLight&&crack>0){ctx.globalCompositeOperation='screen';ctx.globalAlpha=p.alpha*crack*(1-smooth(4.02,4.76,t))*(.76+.08*Math.sin(t*11));ctx.drawImage(openLight,x,y,w,h);}ctx.restore();}
const haloCanvas=document.createElement('canvas'), haloCtx=haloCanvas.getContext('2d');
function rim(t,clock){
 const W=c.width,H=c.height,cx=LAYOUT.center[0]*W,cy=LAYOUT.center[1]*H;
 const charge=smooth(.08,1.32,t), vanish=1-smooth(3.55,4.68,t);
 if(vanish<=0)return;
 const pulse=.5+.5*Math.sin(clock*1.35);
 ctx.save();
 // The original glow is replaced at rest, not merely overlaid with another ring.
 if(t<CRACK){ctx.globalAlpha=1;ctx.drawImage(images.veil_idle,0,0,W,H);
 ctx.globalAlpha=clamp(charge*(.84+.13*Math.sin(clock*5.1))+(1-charge)*(.04+.055*pulse));ctx.drawImage(images.veil,0,0,W,H);}
 // Travelling intensity peaks selectively illuminate the real smoke and fissures.
 if(haloCanvas.width!==W||haloCanvas.height!==H){haloCanvas.width=W;haloCanvas.height=H;}
 haloCtx.clearRect(0,0,W,H);haloCtx.globalCompositeOperation='source-over';haloCtx.drawImage(images.veil_energy,0,0,W,H);
 let g=haloCtx.createConicGradient(clock*(.40+.56*charge),cx,cy);
 for(let j=0;j<=32;j++){let a=j/32*2*Math.PI;let wave=.37+.29*Math.sin(a*3+clock*2.7)+.21*Math.sin(a*5-clock*3.1)+.10*Math.cos(a*8+clock*4.2);g.addColorStop(j/32,'rgba(255,255,255,'+clamp(wave)+')');}
 haloCtx.globalCompositeOperation='destination-in';haloCtx.fillStyle=g;haloCtx.fillRect(0,0,W,H);haloCtx.globalCompositeOperation='source-over';
 ctx.globalCompositeOperation='screen';ctx.globalAlpha=vanish*(.035+.035*pulse+charge*(.48+.15*Math.sin(clock*3.4)));ctx.drawImage(haloCanvas,0,0,W,H);ctx.restore();
}
function render(t,clock=0,h=0,mode=$('mode').value){if(!ready)return;const W=c.width,H=c.height,cx=LAYOUT.center[0]*W,cy=LAYOUT.center[1]*H;ctx.globalAlpha=1;ctx.globalCompositeOperation='source-over';ctx.fillStyle='#080e22';ctx.fillRect(0,0,W,H);
 if(t<CRACK){
  // Opaque stationary sealed stone under the rotating annulus.
  ctx.drawImage(images.gate_sealed,0,0,W,H);
  if(t<ALIGN){
   const angle=Math.PI*(1-ease(.08,ALIGN,t));
   ctx.save();ctx.translate(cx,cy);ctx.rotate(angle);
   ctx.drawImage(images.symbol_ring,-cx,-cy,W,H);ctx.restore();
   for(let l of LAYOUT.layers){if(l.name.startsWith('bolt_')||l.name==='lock')drawLayer(l,0,0,0);}
  }
  rim(t,clock);
  return;
 }
 // Power remains hidden throughout the crack-light stage. Only then can it be revealed.
 let reveal=smooth(3.54,4.03,t);cover(mode==='hide'?images.unknown_power:(custom||images.example_power));ctx.globalAlpha=1-reveal;ctx.fillStyle='#080e23';ctx.fillRect(0,0,W,H);ctx.globalAlpha=1;
 let crack=smooth(CRACK,CRACK_END,t), lit=crack*(1-smooth(3.84,4.53,t));
 // A thin, real light source behind the slightly parted stone, rather than a full-screen flash.
 if(lit>0){ctx.save();const surge=lit*(.90+.10*Math.sin(clock*9.5))*(1-.38*smooth(3.55,4.10,t));let g=ctx.createRadialGradient(cx,cy,0,cx,cy,W*.42);g.addColorStop(0,'rgba(222,245,255,'+(.95*surge)+')');g.addColorStop(.34,'rgba(110,187,255,'+(.94*surge)+')');g.addColorStop(.60,'rgba(35,107,255,'+(.73*surge)+')');g.addColorStop(1,'rgba(4,18,80,0)');ctx.fillStyle=g;ctx.fillRect(0,0,W,H);
 // Bright internal annular source, occluded by the moving stone rather than drawn over it.
 const ringFade=1-smooth(3.43,3.98,t);ctx.globalAlpha=ringFade;let ring=ctx.createRadialGradient(cx,cy,W*.12,cx,cy,W*.26);ring.addColorStop(0,'rgba(28,85,255,0)');ring.addColorStop(.24,'rgba(48,112,255,'+(.46*surge)+')');ring.addColorStop(.39,'rgba(143,216,255,'+(.95*surge)+')');ring.addColorStop(.42,'rgba(239,253,255,'+surge+')');ring.addColorStop(.46,'rgba(132,209,255,'+(.92*surge)+')');ring.addColorStop(.70,'rgba(31,94,255,'+(.35*surge)+')');ring.addColorStop(1,'rgba(8,28,160,0)');ctx.globalCompositeOperation='screen';ctx.fillStyle=ring;ctx.fillRect(0,0,W,H);ctx.restore();}
 for(let l of LAYOUT.layers)drawLayer(l,t,.24*lit,crack);
 rim(t,clock);
}
function ui(){let n=time<.08?0:time<CRACK?1:time<RELEASE?2:3;$('status').textContent=time>=T?($('mode').value==='hide'?'Unlocked · concealed':'Unlocked · revealed'):time<.08?'Sealed':time<ALIGN?'Rotating symbol ring':time<CRACK?'Aligned · upright':time<CRACK_END?'Stone cracks · light revealed':time<RELEASE?'Light revealed · gate held':time<3.55?'Lock releasing':'Gate opening';$('clock').textContent=time.toFixed(2)+' s';$('scrub').value=time;for(let i=0;i<4;i++)$('s'+i).classList.toggle('active',i===n);}
function frame(now){let dt=Math.min(.05,(now-last)/1000);last=now;if(!paused){idle+=dt;hover+=(Number(hovered)-hover)*(1-Math.exp(-dt*5));if(playing){time=Math.min(T,time+dt*Number($('speed').value));if(time>=T){playing=false;hold=0}}else if(looping){hold+=dt;if(hold>1.0){time=0;playing=true;hold=0}}}render(time,idle,hover);ui();requestAnimationFrame(frame);}
$('open').onclick=()=>{time=0;playing=true;paused=false;$('pause').textContent='Pause';};$('reset').onclick=()=>{time=0;playing=false;looping=false;hold=0;$('loop').textContent='Loop: off';};$('pause').onclick=()=>{paused=!paused;$('pause').textContent=paused?'Resume':'Pause'};$('loop').onclick=()=>{looping=!looping;$('loop').textContent='Loop: '+(looping?'on':'off');if(looping){time=0;playing=true;paused=false;$('pause').textContent='Pause'}};$('scrub').oninput=e=>{playing=false;looping=false;time=Number(e.target.value);$('loop').textContent='Loop: off';};c.onmouseenter=()=>hovered=true;c.onmouseleave=()=>hovered=false;c.onclick=()=>{$('open').click()};$('upload').onchange=e=>{let f=e.target.files[0];if(!f)return;let url=URL.createObjectURL(f),im=new Image;im.onload=()=>{custom=im;URL.revokeObjectURL(url)};im.src=url;};
Promise.all(Object.entries(FILES).map(([k,v])=>new Promise((res,rej)=>{let im=new Image;im.onload=()=>{images[k]=im;res()};im.onerror=rej;im.src=v}))).then(()=>{ready=true;window.gateReady=true;looping=false;playing=false;last=performance.now();$('loop').textContent='Loop: off';window.renderGate=(t,w=720,mode='show',clock=t)=>{c.width=c.height=w;render(t,clock,0,mode);return c.toDataURL('image/png')};requestAnimationFrame(frame)}).catch(e=>{$('status').textContent='Texture load failed';console.error(e)});
