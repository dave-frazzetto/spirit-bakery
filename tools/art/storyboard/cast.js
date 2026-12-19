// The cast as stand-ins: blank mannequin girl, Obi the slim blue cat-spirit, Grandma the round ghost with a wispy tail.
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
// Obi: paws at (x,y), facing f. pose: sit, wave (one paw up), cower (ears flat, tail tucked), stand, hold (one arm out to `paw`, in his own units).
function obi(x,y,k=1,f=1,{pose='sit',mood='smile',glow=true,paw=[86,-96]}={}){const q=(u,v)=>[x+u*k*f,y+v*k],s=(a,w=7,al=.95)=>S(a.map(p=>q(...p)),w,al),st=pose==='stand',low=pose==='cower',hx=st?64:22,hy=st?-96:low?-84:-112,h=(u,v)=>[hx+u,hy+v];
 if(glow)for(let i=0;i<9;i++){const a=i*.698+rr(-.15,.15);if(Math.sin(a)>.45)continue;const c=q(st?10:-4,-80),m=k*rr(128,138),b=m+k*rr(16,30);S([[c[0]+Math.cos(a)*m,c[1]+Math.sin(a)*m],[c[0]+Math.cos(a)*b,c[1]+Math.sin(a)*b]],5,.55)}
 inBlue(()=>{
  const tail=st?[[-56,-62],[-98,-70],[-112,-112],[-84,-136],[-72,-112]]:low?[[-30,-8],[-62,-14],[-58,8],[-10,12],[26,8]]:[[-32,-8],[-78,-6],[-100,-50],[-74,-92],[-96,-124],[-118,-108]];
  s(tail,15*k,.4);s(tail.map(p=>[p[0]-5,p[1]-5]));s(tail.map(p=>[p[0]+5,p[1]+4]));
  const body=st?[[50,-84],[0,-72],[-48,-66],[-60,-40],[-40,-26],[0,-24],[40,-32],[58,-66]]:[[-2,hy+20],[-28,-58],[-38,-18],[-28,2],[40,2],[42,-50],[40,hy+22]];wipe(body.map(p=>q(...p)));
  if(st){zig(q(-50,-60),q(44,-74),q(-44,-32),q(38,-36),9,6,.38);s([[42,-78],[0,-70],[-44,-67],[-58,-42]]);s([[-40,-28],[0,-23],[34,-33]]);s([[54,-66],[50,-30],[52,0],[66,1]]);s([[34,-34],[36,0],[47,1]]);s([[-58,-44],[-60,-20],[-52,0],[-40,1]]);s([[-40,-28],[-36,0],[-26,1]])}
  else{zig(q(-14,hy+34),q(32,hy+34),q(-28,-8),q(30,-8),8,6,.38);s([[-4,hy+22],[-27,-58],[-37,-18],[-28,1],[16,2]]);s([[38,hy+24],[42,-48],[38,-34]]);s([[-26,0],[-4,-34],[15,-3]]);s([[18,-42],[19,0],[33,1]]);
   pose==='wave'?(s([[38,-52],[62,-60],[78,-92]]),s([[40,-38],[72,-48],[90,-86],[78,-94]])):pose==='hold'?(s([[38,-52],[(38+paw[0])/2,(-56+paw[1])/2+4],[paw[0]-3,paw[1]-7]]),s([[40,-36],[(48+paw[0])/2,(-32+paw[1])/2+6],[paw[0]+7,paw[1]+3],[paw[0]-3,paw[1]-7]])):s([[38,-46],[39,0],[53,1]])}
  // head: big ears, cheek tufts
  const ears=low?[[[-20,-8],[-74,-22],[-22,12]],[[30,-12],[78,-34],[34,10]]]:[[[-28,-10],[-54,-78],[-6,-28]],[[10,-28],[50,-84],[32,-8]]];
  ears.forEach(e=>{wipe([...e,[0,0]].map(p=>q(...h(...p))));for(let i=0;i<2;i++)S([q(...h(...e[i])),q(...h((e[i][0]+e[i+1][0])/2+(i?3:-3),(e[i][1]+e[i+1][1])/2)),q(...h(...e[i+1]))],7,.95);const c=q(...h((e[0][0]+e[2][0])/2,(e[0][1]+e[2][1])/2));S([c,[c[0]*.45+q(...h(...e[1]))[0]*.55,c[1]*.45+q(...h(...e[1]))[1]*.55]],6,.5)});
  const c=q(...h(0,0));wipe(ring(...c,36*k,29*k));loop(...c,36*k,29*k,0,1.25,7.5,.95);s([h(-32,6),h(-54,16),h(-28,18)],6);s([h(33,4),h(55,13),h(29,17)],6);
  // a small crescent on the forehead: he is the Spirit of Dreams
  s([h(8,-22),h(0,-18),h(1,-10),h(9,-8)],5,.95)});
 for(const u of[-9,17]){const e=q(...h(u,1));low||mood==='o'||mood==='look'?dot(...e,10*Math.max(.8,k)):S([q(...h(u-5,-3)),q(...h(u,4)),q(...h(u+6,-2))],6,.95)}
 mood==='o'?loop(...q(...h(5,16)),5*k,6*k,0,1.2,4,.85):S([q(...h(-3,12)),q(...h(4,17)),q(...h(12,11))],5,.85)}
// A ghost with a round head and a body that trails off into a wisp. (x,y) is the bottom, r the lean, t the side the tail curls to.
function ghost(x,y,k,{r=0,t=1,arms=[]}={}){const q=(u,v)=>[x+(u*Math.cos(r)-v*Math.sin(r))*k,y+(u*Math.sin(r)+v*Math.cos(r))*k],m=a=>a.map(p=>q(p[0]*t,p[1]));
 const L=m([[-62,-196],[-66,-140],[-58,-84],[-30,-34],[14,-6],[58,-8],[84,-34]]),Q=m([[62,-196],[68,-140],[60,-92],[46,-58],[58,-36],[84,-34]]);
 arms.forEach(a=>{const sg=Math.sign(a[0]),A=q(sg*52,-166),B=q(...a);tube([A,B],17*k,11*k,7);ball(...B,17*k,16*k,7)});
 wipe([...L,...Q.slice().reverse()]);S(L,7.5,.9);S(Q,7.5,.9);const c=q(0,-236);wipe(ring(...c,80*k,68*k));
 const H=[];for(let i=0;i<=10;i++){const a=2.45+i/10*4.5;H.push(q(Math.cos(a)*80,-236+Math.sin(a)*68))}S(H,7.5,.9);S(m([[-34,-110],[-30,-76]]),4,.45);return q}
// Grandma: round glasses, bun and toque, like her dialogue portrait.
function granny(x,y,k,{look=0,mood='smile',hat=true,r=0,t=1,arms=[]}={}){const b=[x+(66*Math.cos(r)+292*Math.sin(r))*k,y+(66*Math.sin(r)-292*Math.cos(r))*k];ball(...b,25*k,23*k,6.5);
 const q=ghost(x,y,k,{r,t,arms}),d=look*12;for(const u of[-27,27]){loop(...q(u+d,-236),21*k,20*k,0,1.15,5.5,.85);mood==='o'?dot(...q(u+d,-238),9):S([q(u+d-9,-233),q(u+d,-242),q(u+d+9,-233)],6,.95)}
 S([q(d-6,-238),q(d+6,-238)],5,.8);mood==='o'?loop(...q(d,-196),9*k,12*k,0,1.2,5.5,.9):S([q(d-16,-204),q(d,-193),q(d+17,-205)],6,.9);if(hat)chef(...q(0,-292),k*1.2,r)}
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
