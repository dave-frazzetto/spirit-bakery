// Quick thumbnail kit: one soft-pencil stroke per line, like a 1-minute storyboard scribble.
const W=1920,H=1080;let s=11;const seed=v=>{s=v};const R=()=>{s=(s*1664525+1013904223)>>>0;return s/4294967296},rr=(a,b)=>a+(b-a)*R();
const dot=(x,y,w=9)=>S([[x,y],[x+2,y+4]],w,1);
const c=document.createElement('canvas');c.width=W;c.height=H;const g=c.getContext('2d');g.lineCap='round';g.fillStyle='#000';g.fillRect(0,0,W,H);g.globalCompositeOperation='lighten';
// The pencil in hand: graphite in the red channel, violet (the substance) in the green one, blue (Obi) in the blue one; finish() gives them their real colours.
let BLUE=false,VIOLET=false;const inBlue=f=>{BLUE=true;f();BLUE=false},inViolet=f=>{VIOLET=true;f();VIOLET=false};
function S(p,w=5,a=.8){ // open freehand stroke through p
 p=p.map(q=>[q[0]+rr(-3,3),q[1]+rr(-3,3)]);const d=[],n=p.length,at=i=>p[Math.max(0,Math.min(n-1,i))];
 for(let i=0;i<n-1;i++){const A=at(i-1),B=at(i),C=at(i+1),D=at(i+2),k=Math.max(3,Math.hypot(C[0]-B[0],C[1]-B[1])/5|0);for(let j=0;j<k;j++){const t=j/k,f=m=>.5*(2*B[m]+(C[m]-A[m])*t+(2*A[m]-5*B[m]+4*C[m]-D[m])*t*t+(3*B[m]-A[m]-3*C[m]+D[m])*t*t*t);d.push([f(0),f(1)])}}
 d.push(p[n-1]);const N=d.length,h=rr(0,9),k=rr(.018,.035),am=Math.min(4.5,N*.06),lead=rr(.75,1.1),tail=rr(.25,.6);
 const q=d.map((v,i)=>[v[0]+Math.sin(i*k+h)*am+Math.sin(i*.31+h)*.5,v[1]+Math.cos(i*k*1.3+h)*am+Math.cos(i*.27+h)*.5]);
 for(let i=1;i<N;i++){const t=i/N,pr=(lead+(tail-lead)*t*t)*(.88+.12*Math.sin(i*.06+h*2));const v=Math.min(255,255*a*(.5+.5*pr))|0;g.strokeStyle=BLUE?`rgb(0,0,${v})`:VIOLET?`rgb(0,${v},0)`:`rgb(${v},0,0)`;g.lineWidth=w*(.55+.45*pr);g.beginPath();g.moveTo(...q[i-1]);g.lineTo(...q[i]);g.stroke()}}
// Shading: a single back-and-forth scribble between edge A->B and edge C->D.
function zig(A,B,C,D,n,w=4,a=.4){const L=(p,q,t)=>[p[0]+(q[0]-p[0])*t+rr(-9,9),p[1]+(q[1]-p[1])*t+rr(-12,12)],p=[];for(let i=0;i<n;i++)p.push(L(A,B,(i+rr(-.2,.2))/n),L(C,D,(i+.5+rr(-.2,.2))/n));S(p,w,a)}
function loop(x,y,a,b,r=0,turns=1.25,w=5,al=.8,st=-2){const p=[];for(let i=0;i<=turns*9;i++){const t=st+i/9*6.283,k=1+i*.008+rr(-.04,.04),u=Math.cos(t)*a*k,v=Math.sin(t)*b*k;p.push([x+u*Math.cos(r)-v*Math.sin(r),y+u*Math.sin(r)+v*Math.cos(r)])}S(p,w,al)}
// Corners: one stroke per side, so boxes stay boxes; ends miss or overshoot a little.
function box(p,w,a){for(let i=1;i<p.length;i++){const A=p[i-1],B=p[i],d=Math.hypot(B[0]-A[0],B[1]-A[1]),e=q=>rr(-4,9)/d*q,x=B[0]-A[0],y=B[1]-A[1],u=e(1),v=e(1);S([[A[0]-x*u,A[1]-y*u],[A[0]+x*.5,A[1]+y*.5],[B[0]+x*v,B[1]+y*v]],w,a)}}
// Wipes the paper inside a closed curve, so a figure sits in front of what was drawn before it.
function wipe(p){const n=p.length,at=i=>p[(i+n)%n],mid=(a,b)=>[(a[0]+b[0])/2,(a[1]+b[1])/2];g.globalCompositeOperation='source-over';g.beginPath();g.moveTo(...mid(at(-1),at(0)));for(let i=0;i<n;i++)g.quadraticCurveTo(...at(i),...mid(at(i),at(i+1)));g.fill();g.globalCompositeOperation='lighten'}
const ring=(x,y,a,b)=>[...Array(12)].map((_,i)=>[x+Math.cos(i*.5236)*a,y+Math.sin(i*.5236)*b]);
const ball=(x,y,a,b,w=7,al=.88,r=0,t=1.3)=>{wipe(ring(x,y,a,b));loop(x,y,a,b,r,t,w,al)};
// A limb: two open lines either side of its joints.
function tube(J,w0,w1,w=7,al=.88){const n=J.length,L=[],Q=[];J.forEach((p,i)=>{const a=J[Math.max(0,i-1)],b=J[Math.min(n-1,i+1)],d=Math.hypot(b[0]-a[0],b[1]-a[1])||1,r=w0+(w1-w0)*i/(n-1),x=-(b[1]-a[1])/d*r,y=(b[0]-a[0])/d*r;L.push([p[0]+x,p[1]+y]);Q.push([p[0]-x,p[1]-y])});wipe([...L,...Q.slice().reverse()]);S(L,w,al);S(Q,w,al)}
function finish(){const o=document.getElementById('o');o.width=W;o.height=H;const x=o.getContext('2d'),A=g.getImageData(0,0,W,H).data,d=x.createImageData(W,H),P=d.data;
 const grid=(cell)=>{const gw=Math.ceil(W/cell)+2,v=new Float32Array(gw*(Math.ceil(H/cell)+2)).map(R);return(X,Y)=>{const i=X/cell|0,j=Y/cell|0,u=X/cell-i,t=Y/cell-j,k=j*gw+i;return(v[k]*(1-u)+v[k+1]*u)*(1-t)+(v[k+gw]*(1-u)+v[k+gw+1]*u)*t}},n1=grid(2.3),n2=grid(5),n3=grid(160);
 for(let y=0;y<H;y++)for(let X=0;X<W;X++){const i=(y*W+X)*4,n=n1(X,y)*.65+n2(X,y)*.35,pap=(n-.5)*7+(n3(X,y)-.5)*9,ink=al=>al?Math.max(0,Math.min(1,(al-n*.85+.12)/.4))*Math.min(1,.35+al*.65):0,k=ink(A[i]/255),u=ink(A[i+2]/255),vi=ink(A[i+1]/255);
  [243,240,232].forEach((c,m)=>{const blue=(c+pap)*(1-u)+[52,98,196][m]*u,base=blue*(1-vi)+[124,62,172][m]*vi;P[i+m]=base*(1-k)+[58,56,60][m]*k});P[i+3]=255}
 x.putImageData(d,0,0)}
