// The cast as neutral stand-ins: blank mannequin girl, glowing blob Obi, bed-sheet ghost Grandma.
const off=(p,x,y)=>[p[0]+x,p[1]+y];
function face(x,y,k,dx,mood){const X=x+dx*16*k;dot(X-13*k,y-6*k,8);dot(X+13*k,y-6*k,8);
 if(mood==='o')loop(X,y+21*k,7*k,10*k,0,1.2,5,.85);else if(mood==='flat')S([[X-9*k,y+20*k],[X+10*k,y+19*k]],5,.8);else if(mood==='grr'){S([[X-24*k,y-24*k],[X-7*k,y-15*k]],5,.85);S([[X+22*k,y-25*k],[X+7*k,y-15*k]],5,.85);S([[X-10*k,y+22*k],[X,y+15*k],[X+11*k,y+22*k]],5,.85)}else if(mood)S([[X-12*k,y+15*k],[X,y+23*k],[X+13*k,y+14*k]],5,.85)}
function chef(x,y,k,r=0){const q=(u,v)=>[x+(u*Math.cos(r)-v*Math.sin(r))*k,y+(u*Math.sin(r)+v*Math.cos(r))*k];
 const top=[q(-30,-24),q(-56,-40),q(-54,-74),q(-28,-80),q(-10,-104),q(20,-98),q(30,-80),q(56,-72),q(54,-40),q(30,-24)];wipe([...top,q(32,8),q(-32,8)]);
 S(top,7,.9);S([q(-32,-26),q(-31,6),q(0,12),q(32,5),q(31,-27)],7,.9);S([q(-29,-22),q(2,-17),q(30,-23)],5,.7);S([q(-12,-34),q(-15,-62)],4,.55);S([q(13,-33),q(17,-60)],4,.55)}
// h head, n neck, p pelvis; far / near limbs as [elbow, hand] and [knee, foot]; d = facing (-1 left, 1 right)
function girl({k=1,h,n,p,fa,na,fl,nl,d=1,mood,hat,tilt=0,look=d}){
 const sh=off(n,0,18*k),arm=(a,w)=>{if(!a)return;tube([sh,...a],16*k,10*k,w);ball(...a[1],15*k,14*k,w)},leg=(a,w)=>{if(!a)return;tube([p,...a],23*k,12*k,w);const f=a[1];ball(f[0]+d*16*k,f[1]+4*k,32*k,12*k,w)};
 arm(fa,6);leg(fl,6);
 const X=p[0]-n[0],Y=p[1]-n[1],D=Math.hypot(X,Y),u=-Y/D*k,v=X/D*k,at=(t,r)=>[n[0]+X*t+u*r,n[1]+Y*t+v*r];
 wipe([at(0,12),at(.18,36),at(1.1,28),at(1.1,-28),at(.18,-36),at(0,-12)]);
 S([at(-.05,12),at(.12,33),at(.6,28),at(1.08,30)],7,.88);S([at(-.05,-12),at(.12,-33),at(.6,-27),at(1.08,-30)],7,.88);
 leg(nl,7);ball(...h,45*k,52*k,7.5,.9,tilt,1.4);if(mood)face(...h,k,look,mood);if(hat)chef(h[0]-d*4*k,h[1]-40*k,k,tilt);arm(na,7)}
function obi(x,y,r,{look=0,mood='smile',arms=[[-1.25,.2],[1.25,.2]],glow=true,w=7}={}){
 if(glow)for(let i=0;i<9;i++){const t=i*.698+rr(-.15,.15);if(Math.sin(t)>.75)continue;const a=r*rr(1.5,1.65),b=a+r*rr(.25,.5);S([[x+Math.cos(t)*a,y+Math.sin(t)*a],[x+Math.cos(t)*b,y+Math.sin(t)*b]],5,.6)}
 arms.forEach(([u,v])=>{const s=Math.sign(u);tube([[x+s*r*.75,y+r*.15],[x+u*r,y+v*r]],r*.17,r*.14,6);ball(x+u*r,y+v*r,r*.2,r*.19,6)});
 const body=[[x-r*.5,y-r*.85],[x-r*.95,y-r*.1],[x-r*.9,y+r*.75],[x,y+r*.98],[x+r*.9,y+r*.75],[x+r*.95,y-r*.1],[x+r*.5,y-r*.85],[x,y-r*1.05]];wipe(body);S([...body,body[0],body[1]],w,.9);
 face(x,y-r*.12,r/46,look,mood);S([[x-r*.5,y+r*.95],[x-r*.45,y+r*1.12],[x-r*.15,y+r*1.1]],6,.8);S([[x+r*.15,y+r*1.1],[x+r*.45,y+r*1.12],[x+r*.5,y+r*.95]],6,.8)}
// Grandma: base at (x,y), leaning by r radians
function granny(x,y,k,{look=0,mood='smile',hat=true,r=0,arms=[]}={}){const q=(u,v)=>[x+(u*Math.cos(r)-v*Math.sin(r))*k,y+(u*Math.sin(r)+v*Math.cos(r))*k];
 arms.forEach(a=>{tube([q(Math.sign(a[0])*66,-170),...(a.length>2?[a[2]]:[]),[a[0]*1,a[1]]].map((p,i)=>i?(a.abs?p:q(...p)):p),17*k,12*k,7);ball(...(a.abs?a:q(a[0],a[1])),18*k,17*k,7)});
 const L=[q(-98,-4),q(-92,-120),q(-72,-220),q(-34,-276),q(4,-286),q(42,-274),q(76,-214),q(92,-118),q(104,-6)];
 const hem=[q(-98,-4),q(-70,-26),q(-42,2),q(-12,-24),q(20,4),q(48,-22),q(76,2),q(104,-6)];wipe([...L,...hem.slice().reverse()]);S(L,7.5,.9);S(hem,7,.85);
 S([q(-40,-60),q(-46,-110)],4,.45);S([q(46,-56),q(50,-100)],4,.45);
 const f=q(0,-212);face(...f,k*1.15,look,mood);if(hat)chef(...q(2,-272),k*1.05,r)}
function cat(x,y,k,f=1,run=false,w=7){const q=(u,v)=>[x+u*k*f,y+v*k],s=(a,W=w)=>S(a.map(p=>q(...p)),W,.88);
 wipe([[-70,-42],[-30,-86],[20,-72],[60,-88],[96,-66],[78,-38],[44,-14],[-50,-12]].map(p=>q(...p)));
 if(run){s([[-74,-46],[-110,-74],[-150,-70]]);s([[-74,-46],[-20,-72],[48,-60]]);s([[-50,-18],[0,-30],[46,-24]]);s([[-72,-40],[-104,-8],[-128,2]]);s([[-50,-18],[-80,8],[-100,18]]);s([[50,-34],[86,-14],[112,-10]]);s([[42,-24],[70,4],[94,10]])}
 else{s([[-70,-40],[-96,-84],[-82,-132],[-94,-146]]);s([[-72,-40],[-34,-86],[16,-72],[50,-52]]);s([[-48,-10],[0,-28],[42,-14]]);s([[-72,-40],[-74,-6],[-70,24],[-58,25]]);s([[-48,-10],[-48,24],[-36,24]]);s([[54,-38],[54,0],[60,24],[72,24]]);s([[40,-14],[36,24],[48,25]])}
 loop(...q(74,-62),24*k,22*k,0,1.2,w,.88);s([[56,-78],[54,-108],[72,-85]]);s([[78,-85],[94,-107],[95,-74]]);dot(...q(80,-66),7);s([[88,-50],[112,-46]],4);s([[88,-54],[112,-58]],4)}
const bang=(x,y,h=46)=>{S([[x,y-h],[x-2,y]],9,.95);dot(x-2,y+18,11)};
const loaf=(x,y,w=70)=>{S([[x-w/2,y],[x-w*.5,y-w*.35],[x,y-w*.52],[x+w*.5,y-w*.34],[x+w/2,y],[x-w/2,y+2]],5,.6);S([[x-w*.15,y-w*.36],[x-w*.02,y-w*.2]],4,.5);S([[x+w*.12,y-w*.36],[x+w*.24,y-w*.2]],4,.5)};
const steam=(x,y,h=70)=>S([[x,y],[x-12,y-h*.3],[x+10,y-h*.6],[x-4,y-h]],5,.55);
const shade=(A,B,C,D,n=10,a=.42)=>zig(A,B,C,D,n,5,a);
function pane(x,y,w,h){box([[x,y+h],[x,y],[x+w,y],[x+w,y+h],[x,y+h]],6,.62);S([[x+w/2,y],[x+w/2+3,y+h]],5,.5);S([[x,y+h/2],[x+w,y+h/2-3]],5,.5)}
