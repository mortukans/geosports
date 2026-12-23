precision highp float;
uniform vec2 R; uniform int S; uniform float SEED;
#define PI 3.14159265
float h1(float n){return fract(sin(n*127.1+3.7)*43758.5453);}
float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float h3(vec3 p){return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453);}
float ns(vec3 p){vec3 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);
 return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),
 mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){return ns(p)*.5+ns(p*2.1)*.27+ns(p*4.3)*.14+ns(p*8.7)*.07;}
mat2 rot(float a){float c=cos(a),s=sin(a);return mat2(c,-s,s,c);}
float box(vec3 p,vec3 b,float r){vec3 q=abs(p)-b+r;return length(max(q,0.))+min(max(q.x,max(q.y,q.z)),0.)-r;}
float cap(vec3 p,vec3 a,vec3 b,float r){vec3 q=p-a,d=b-a;return length(q-d*clamp(dot(q,d)/dot(d,d),0.,1.))-r;}
float tor(vec3 p,vec2 t){return length(vec2(length(p.xz)-t.x,p.y))-t.y;}
float cone(vec3 p,float h,float r){float t=clamp((h-p.y)/h,0.,1.);float d=length(p.xz)-r*t;return max(max(d*.8,-p.y),p.y-h);}
// truncated icosahedron: x = panel (1 pentagon), y = distance to seam
vec2 ball(vec3 n){float g=1.618034;float a=-9.,b=-9.,pa=0.;
 for(int i=0;i<12;i++){float s1=mod(float(i),2.)*2.-1.,s2=mod(floor(float(i)/2.),2.)*2.-1.;int k=i/4;vec3 c=k==0?vec3(0.,s1,s2*g):k==1?vec3(s1,s2*g,0.):vec3(s2*g,0.,s1);
  float d=dot(n,normalize(c))/.9393;if(d>a){b=a;a=d;pa=1.;}else if(d>b)b=d;}
 for(int i=0;i<20;i++){float x=float(i);float s1=mod(x,2.)*2.-1.,s2=mod(floor(x/2.),2.)*2.-1.;vec3 c;
  if(i<8)c=vec3(s1,s2,mod(floor(x/4.),2.)*2.-1.);else if(i<12)c=vec3(0.,s1*g,s2/g);else if(i<16)c=vec3(s1*g,s2/g,0.);else c=vec3(s2/g,0.,s1*g);
  float d=dot(n,normalize(c))/.9149;if(d>a){b=a;a=d;pa=0.;}else if(d>b)b=d;}
 return vec2(pa,a-b);}
float gM;
void U(inout float d,float e,float m){if(e<d){d=e;gM=m;}}
vec3 bp(vec3 p){ if(S==0){p-=vec3(0.,-.12,0.);p.xy*=rot(.22);p.yz*=rot(-.35);}else{p-=vec3(.95,-.52,.72);p.xy*=rot(.5);p.yz*=rot(.5);}return p;}
float needles(vec3 p,vec3 a,vec3 b,float L){vec3 d=b-a;float t=clamp(dot(p-a,d)/dot(d,d),0.,1.);vec3 q=p-a-d*t;vec3 u=normalize(d);
 vec3 s=normalize(cross(u,vec3(.1,.2,1.)));vec3 w=cross(u,s);float r=length(q);float an=atan(dot(q,w),dot(q,s));
 float x=dot(p-a,u)-r*.75;float cell=.035;float k=floor(x/cell);x=(fract(x/cell)-.5)*cell;
 an+=k*2.4;float na=2.*PI/9.;an=mod(an,na)-na*.5;float th=length(vec2(x*.8,an*r));
 float l=L*(1.-.55*t);return max(th-.0085*(1.-.7*r/l),r-l)*.55;}
float map(vec3 p){float d=1e5;gM=0.;
 if(S==0){ // football bauble on a fir branch
  vec3 q=bp(p);float l=length(q);float e=l-.92;if(e<.05){vec2 b=ball(q/l);e+=.022*(1.-smoothstep(0.,.03,b.y));}U(d,e*.9,1.);
  vec3 c=p-vec3(-.0,-.12,0.);c.xy*=rot(-.0);float cp=max(length(c.xz)-.17-.008*cos(atan(c.x,c.z)*16.),abs(c.y-.97)-.1)-.012;U(d,cp*.8,2.);
  vec3 o=c-vec3(0.,1.18,0.);U(d,tor(o.xzy,vec2(.1,.018)),2.);
  U(d,cap(p,vec3(0.,1.14,0.),vec3(.02,1.62,-.05),.009),2.);
  vec3 A=vec3(-3.4,2.05,-.25),B=vec3(1.5,1.5,-.1);
  U(d,cap(p,A,B,.045),3.);U(d,needles(p,A,B+vec3(.35,-.06,0.),.36),4.);
  U(d,needles(p,vec3(-1.5,1.8,-.2),vec3(-1.15,.72,.35),.27),4.);U(d,needles(p,vec3(-2.4,1.9,-.2),vec3(-2.05,.35,.1),.3),4.);
  U(d,needles(p,vec3(3.6,2.3,-.5),vec3(1.35,1.02,.1),.32),4.);U(d,needles(p,vec3(3.2,2.,-.4),vec3(2.05,.25,.1),.28),4.);
 }else if(S==1){ // present in the snow, football beside it
  float g=p.y+1.05+.12*sin(p.x*.9+1.)*cos(p.z*.7)+.05*fbm(p*2.);U(d,g*.8,5.);
  vec3 q=p-vec3(-.55,-.3,0.);q.xz*=rot(.55);U(d,box(q,vec3(.82,.66,.82),.03),6.);U(d,box(q-vec3(0.,.72,0.),vec3(.89,.13,.89),.03),7.);
  float rb=min(box(q,vec3(.15,.675,.835),.02),box(q,vec3(.835,.675,.15),.02));rb=min(rb,min(box(q-vec3(0.,.72,0.),vec3(.15,.145,.905),.02),box(q-vec3(0.,.72,0.),vec3(.905,.145,.15),.02)));U(d,rb,8.);
  vec3 b=q-vec3(0.,.92,0.);b.xz*=rot(-.55);b.x=abs(b.x);vec3 l=b-vec3(.34,.2,0.);l.xy*=rot(-.5);
  float lp=length(vec2(length(l.xy*vec2(1.,1.55))-.29,max(abs(l.z)-.12,0.)))-.022;U(d,lp*.6,8.);
  U(d,box(b,vec3(.1,.1,.14),.05),8.);vec3 tl=b-vec3(.34,-.03,.32);tl.xz*=rot(.5);tl.y+=.25*tl.x*tl.x;U(d,box(tl,vec3(.36,.016,.11),.01)*.7,8.);
  q=bp(p);float ll=length(q);float e=ll-.52;if(e<.05){vec2 k=ball(q/ll);e+=.013*(1.-smoothstep(0.,.03,k.y));}U(d,e*.9,1.);
 }else{ // inside of the snow globe + base
  vec3 q=p-vec3(0.,.12,0.);float hill=q.y+.42-.2*exp(-dot(q.xz-vec2(.15,0.),q.xz-vec2(.15,0.))*2.5)+.03*fbm(p*4.);
  U(d,max(hill*.8,length(q)-1.08),5.);
  for(int i=0;i<6;i++){float f=float(i);vec3 t=q-vec3(-.72+.29*f+.05*sin(f*7.),-.36,-.42+.26*sin(f*2.3));if(i==3)t=q-vec3(-.45,-.38,.35);
   float s=.75+.35*h1(f+2.);t/=s;float a=1e5;for(int j=0;j<3;j++){float fj=float(j);a=min(a,cone(t-vec3(0.,.06+.17*fj,0.),.34-.03*fj,.235-.055*fj));}a+=.012*sin(atan(t.x,t.z)*11.)*step(0.,t.y);U(d,a*s*.7,9.);
   U(d,cap(t,vec3(0.),vec3(0.,.1,0.),.03)*s,3.);}
  vec3 f=q-vec3(.18,-.24,.12);U(d,cap(f,vec3(0.),vec3(0.,.84,0.),.02),10.);U(d,length(f-vec3(0.,.86,0.))-.04,10.);
  vec3 k=f-vec3(.27,.65,.045*sin(f.x*11.));float tri=max(abs(k.z)-.009,max(abs(k.y)-.17*(1.-(k.x+.25)/.54),max(-k.x-.25,k.x-.3)));U(d,tri*.65,11.);
  vec3 bs=p-vec3(0.,-1.12,0.);float rr=length(bs.xz);float ba=max(rr-(.93-.22*bs.y+.0),abs(bs.y)-.24)-.03;U(d,ba*.8,12.);
  U(d,tor(bs-vec3(0.,.25,0.),vec2(.86,.045)),2.);U(d,tor(bs-vec3(0.,-.24,0.),vec2(1.0,.05)),2.);
  U(d,(p.y+1.4+.05*fbm(p*2.)+.08*sin(p.x*1.1))*.8,5.);
 }
 return d;}
vec3 nor(vec3 p){vec2 e=vec2(.0012,-.0012);return normalize(e.xyy*map(p+e.xyy)+e.yyx*map(p+e.yyx)+e.yxy*map(p+e.yxy)+e.xxx*map(p+e.xxx));}
vec3 bg(vec3 rd){vec2 u=rd.xy/max(.2,-rd.z);vec3 c=mix(vec3(.002,.006,.004),vec3(.008,.035,.02),exp(-dot(u,u)*2.));if(S==1)c=mix(vec3(.05,.025,.008),vec3(.32,.17,.04),exp(-dot(u-vec2(.1,.2),u-vec2(.1,.2))*2.5));if(S==2)c=mix(vec3(.01,.05,.03),vec3(.05,.24,.13),exp(-dot(u,u)*2.2));
 for(int i=0;i<46;i++){float f=float(i)+SEED*50.;vec2 q=vec2(h1(f)*2.4-1.2,h1(f+91.)*1.7-.55);float r=.028+.05*h1(f+33.);float d=length(u-q);
  float a=smoothstep(r,r*.86,d)*(.55+.45*smoothstep(r*.5,r,d));vec3 k=h1(f+7.)<.55?vec3(1.,.68,.25):h1(f+17.)<.5?vec3(.75,1.,.35):vec3(1.,.93,.78);if(S==1)k=vec3(1.,.75,.35);c+=k*a*(.1+.42*h1(f+55.));}
 return c;}
vec3 env(vec3 r){vec3 c=mix(vec3(.03,.05,.04),vec3(.25,.33,.3),smoothstep(-.2,1.,r.y));c+=vec3(1.6,1.5,1.35)*smoothstep(.86,.95,dot(r,normalize(vec3(-.55,.6,.6))));c+=vec3(1.,.6,.25)*.9*smoothstep(.93,.98,dot(r,normalize(vec3(.85,.1,.45))));
 for(int i=0;i<14;i++){float f=float(i);vec3 l=normalize(vec3(h1(f)*2.-1.,h1(f+9.)*1.4-.5,h1(f+5.)*1.6-.6));c+=vec3(1.,.75,.4)*smoothstep(.994,.998,dot(r,l));}return c;}
float sh(vec3 p,vec3 l){float s=1.,t=.03;for(int i=0;i<28;i++){float h=map(p+l*t);s=min(s,9.*h/t);t+=clamp(h,.02,.16);if(s<.01||t>4.)break;}return clamp(s,0.,1.);}
float ao(vec3 p,vec3 n){float o=0.,s=1.;for(int i=1;i<6;i++){float h=.05*float(i);o+=(h-map(p+n*h))*s;s*=.75;}return clamp(1.-1.6*o,0.,1.);}
vec3 shade(vec3 ro,vec3 rd,float tm,out float hit){float t=0.;hit=0.;float m=0.;for(int i=0;i<230;i++){float d=map(ro+rd*t);m=gM;if(d<.0009*t){hit=1.;break;}t+=d*.85;if(t>tm)break;}
 if(hit<.5)return bg(rd);vec3 p=ro+rd*t,n=nor(p);vec3 l=normalize(vec3(-.55,.75,.6));vec3 r=reflect(rd,n);vec3 al=vec3(.5);float sp=.1,gl=20.,me=0.;
 if(m<1.5){vec2 b=ball(normalize(bp(p)));al=mix(vec3(.88,.87,.83),vec3(.025,.04,.03),b.x);al*=mix(.3,1.,smoothstep(.0,.022,b.y));sp=.35;gl=60.;me=S==0?.22:.08;}
 else if(m<2.5){al=vec3(1.,.72,.25);me=.85;sp=1.;}
 else if(m<3.5)al=vec3(.16,.09,.05);
 else if(m<4.5){al=mix(vec3(.03,.17,.08),vec3(.1,.34,.14),ns(p*7.));al=mix(al,vec3(.9,.96,1.),smoothstep(.35,.9,n.y+.6*ns(p*5.)-.25)*.75);sp=.12;}
 else if(m<5.5){al=vec3(.86,.91,.96)*(.92+.08*fbm(p*9.));sp=.05;if(h3(floor(p*70.))>.985)sp=2.;}
 else if(m<7.5){al=vec3(.62,.04,.05)*(m>6.5?1.12:1.);vec3 q=p-vec3(-.55,-.3,0.);q.xz*=rot(.55);vec2 g=abs(n.y)>.6?q.xz:abs(dot(n,vec3(cos(.55),0.,sin(.55))))>.6?q.zy:q.xy;g*=4.2;vec2 c=fract(g+vec2(.5*mod(floor(g.y),2.),0.))-.5;float st=smoothstep(.13,.1,length(c));al=mix(al,vec3(.95,.85,.7),st*.85);sp=.25;gl=30.;me=.04;}
 else if(m<8.5){al=vec3(1.,.72,.2);sp=.8;gl=40.;me=.3;}
 else if(m<9.5){al=mix(vec3(.03,.2,.1),vec3(.08,.36,.17),ns(p*12.));al=mix(al,vec3(.95),smoothstep(.35,.75,n.y+.5*ns(p*9.)-.2));}
 else if(m<10.5){al=vec3(.95);sp=.5;}
 else if(m<11.5){al=vec3(.78,1.,.06)*1.15;}
 else {al=vec3(.18,.07,.03)*(.7+.5*fbm(vec3(p.x*2.,p.y*22.,p.z*2.)));sp=.4;gl=50.;me=.06;}
 float df=max(dot(n,l),0.)*sh(p+n*.004,l),o=ao(p,n);float fr=pow(1.-max(dot(n,-rd),0.),4.);
 vec3 c=al*(df*vec3(2.1,1.95,1.75)+o*mix(vec3(.13,.12,.1),vec3(.33,.42,.44),.5+.5*n.y)+.45*o*vec3(1.,.55,.2)*max(dot(n,normalize(vec3(.9,.1,.3))),0.))*(1.-me);
 c+=sp*pow(max(dot(n,normalize(l-rd)),0.),gl)*df*2.;c+=env(r)*o*(me*mix(vec3(1.),al,step(1.5,m))+fr*.3);
 if(m<11.5&&m>10.5)c=max(c,al*.75);
 float fg=smoothstep(4.5,10.,t);return mix(c,bg(rd),fg);}
void main(){vec3 tot=vec3(0.);
 for(int j=0;j<2;j++)for(int i=0;i<2;i++){vec2 fc=gl_FragCoord.xy+vec2(i,j)*.5-.25;vec2 u=(2.*fc-R)/R.y;
 vec3 ro,ta;float fl;if(S==0){ro=vec3(0.,.0,4.6);ta=vec3(0.,.12,0.);fl=2.05;}else if(S==1){ro=vec3(.35,.75,5.);ta=vec3(.12,-.02,0.);fl=2.35;}else{ro=vec3(0.,.42,5.);ta=vec3(0.,-.1,0.);fl=2.3;}
 vec3 w=normalize(ta-ro),a=normalize(cross(w,vec3(0.,1.,0.))),b=cross(a,w);vec3 rd=normalize(u.x*a+u.y*b+fl*w);float hit;vec3 c=shade(ro,rd,14.,hit);
 if(S==2){vec3 oc=ro-vec3(0.,.12,0.);float B=dot(oc,rd),C=dot(oc,oc)-1.21,D=B*B-C;if(D>0.){float t=-B-sqrt(D);vec3 p=ro+rd*t;if(p.y>-.86){vec3 n=normalize(p-vec3(0.,.12,0.));float fr=pow(1.-max(dot(n,-rd),0.),3.);vec3 r=reflect(rd,n);c=c*(1.-.5*fr)+vec3(.02,.05,.04)+env(r)*(.05+.5*fr);
   c+=vec3(.9,1.,.95)*.5*smoothstep(.5,1.,fr);
   for(int k=0;k<4;k++){float z=-.7+.42*float(k);float tt=(z-ro.z)/rd.z;vec3 q=ro+rd*tt-vec3(0.,.12,0.);if(length(q)<1.02&&q.y>-.3){vec2 g=q.xy*9.+float(k)*3.7;vec2 id=floor(g);vec2 o=vec2(h2(id),h2(id+7.))*.6+.2;c+=.85*smoothstep(.11,.05,length(fract(g)-o))*step(.45,h2(id+3.));}}}}}
 for(int k=0;k<4;k++){float s=3.+2.6*float(k);vec2 g=u*s+float(k)*11.3+SEED*3.;vec2 id=floor(g);vec2 o=vec2(h2(id),h2(id+4.))*.7+.15;float r=.035+.06*h2(id+8.);float a=(S==2&&length(u-vec2(0.,.1))<.62)?0.:1.;c+=a*(.4-.05*float(k))*smoothstep(r,r*.35,length(fract(g)-o))*step(.62,h2(id+2.));}
 tot+=c;}
 vec3 c=tot/4.;c=c*(2.51*c+.03)/(c*(2.43*c+.59)+.14);gl_FragColor=vec4(pow(clamp(c,0.,1.),vec3(1./2.2)),1.);}
