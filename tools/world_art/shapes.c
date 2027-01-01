// Tiny SDF renderer: parallel projection, soft shadow, ambient occlusion. Built for baking sprites.
#include <math.h>
#include <stdlib.h>
#define NP 24
typedef struct{float x,y,z;}V;
static inline V v(float a,float b,float c){V r={a,b,c};return r;}
static inline V sub(V a,V b){return v(a.x-b.x,a.y-b.y,a.z-b.z);}
static inline V mad(V a,V d,float t){return v(a.x+d.x*t,a.y+d.y*t,a.z+d.z*t);}
static inline float dot(V a,V b){return a.x*b.x+a.y*b.y+a.z*b.z;}
static inline float len(V a){return sqrtf(dot(a,a));}
static inline V nrm(V a){float l=len(a);return v(a.x/l,a.y/l,a.z/l);}
static inline float mx(float a,float b){return a>b?a:b;} static inline float mn(float a,float b){return a<b?a:b;}
static inline float cl(float a,float l,float h){return a<l?l:a>h?h:a;}
// 0 type 1 op 2 k 3 group 4 mat 5-7 c 8-10 p 11 ra 12 rb 13-21 rot 22 bound
static float prim(const float*q,V p){
  V d=sub(p,v(q[5],q[6],q[7]));int t=(int)q[0];
  if(t==1){V ba=sub(v(q[8],q[9],q[10]),v(q[5],q[6],q[7]));float h=cl(dot(d,ba)/mx(dot(ba,ba),1e-6f),0,1);return len(mad(d,ba,-h))-(q[11]+(q[12]-q[11])*h);}
  V l=v(q[13]*d.x+q[14]*d.y+q[15]*d.z,q[16]*d.x+q[17]*d.y+q[18]*d.z,q[19]*d.x+q[20]*d.y+q[21]*d.z);
  if(t==0){V a=v(l.x/q[8],l.y/q[9],l.z/q[10]);V b=v(a.x/q[8],a.y/q[9],a.z/q[10]);float k0=len(a),k1=len(b);return k1<1e-6f?-mn(q[8],mn(q[9],q[10])):k0*(k0-1)/k1;}
  if(t==2){float r=q[11];V a=v(fabsf(l.x)-q[8]+r,fabsf(l.y)-q[9]+r,fabsf(l.z)-q[10]+r);V m=v(mx(a.x,0),mx(a.y,0),mx(a.z,0));return len(m)+mn(mx(a.x,mx(a.y,a.z)),0)-r;}
  if(t==3){float r=q[11],h=q[9];float rr=q[8]+(q[10]-q[8])*cl(l.y/(2*h)+.5f,0,1);float a=sqrtf(l.x*l.x+l.z*l.z)-rr+r,b=fabsf(l.y)-h+r;float ma=mx(a,0),mb=mx(b,0);return (sqrtf(ma*ma+mb*mb)+mn(mx(a,b),0)-r)*.9f;}
  float a=sqrtf(l.x*l.x+l.z*l.z)-q[8];return sqrtf(a*a+l.y*l.y)-q[11];
}
static float map(const float*P,const int*ix,int n,V p,int*mat){
  float best=1e9,g=1e9;int bm=-1,gm=-1,gi=-999;
  for(int i=0;i<n;i++){const float*q=P+ix[i]*NP;int G=(int)q[3];
    if(G!=gi){if(g<best){best=g;bm=gm;}g=1e9;gm=-1;gi=G;}
    float d=prim(q,p);int op=(int)q[1];
    if(op==2){if(-d>g){g=-d;}}
    else if(op==1&&g<1e8){float k=q[2];float h=cl(.5f+.5f*(g-d)/k,0,1);if(d<g)gm=(int)q[4];g=g+(d-g)*h-k*h*(1-h);}
    else if(d<g){g=d;gm=(int)q[4];}}
  if(g<best){best=g;bm=gm;}
  if(mat)*mat=bm;return best;}
static int cull(const float*P,int n,V o,V d,float m,int*ix){int c=0;for(int i=0;i<n;i++){const float*q=P+i*NP;V a=sub(v(q[5],q[6],q[7]),o);if(q[0]==1)a=sub(v((q[5]+q[8])/2,(q[6]+q[9])/2,(q[7]+q[10])/2),o);float t=dot(a,d);float e=dot(a,a)-t*t;float R=q[22]+m;if(e<R*R)ix[c++]=i;}return c;}
// out per sample: mat shade x y z t ny nx ; ground => mat -2
void render(const float*P,int n,int w,int h,int ss,float ox,float oy,float A,float B,int ground,float*out){
  float il=1/sqrtf(A*A+B*B);V D=v(0,A*il,B*il);V L=nrm(v(-.55f,1.f,.62f));
  int W=w*ss,H=h*ss;
  #pragma omp parallel for schedule(dynamic,4)
  for(int j=0;j<H;j++){int ix[512],sx[512];for(int i=0;i<W;i++){
    float*o=out+(j*W+i)*8;o[0]=-1;for(int k=1;k<8;k++)o[k]=0;
    float X=(i+.5f)/ss-ox,Y=(j+.5f)/ss-oy;V b=v(X,0,Y/A);
    int c=cull(P,n,b,D,3,ix);float t=260;int mat=-1,hit=0;V p=b;
    if(c)for(int s=0;s<110;s++){p=mad(b,D,t);float d=map(P,ix,c,p,&mat);if(d<.02f){hit=1;break;}t-=d*.9f;if(t<0){break;}}
    V N;if(hit){const float e=.06f;int z;
      N=nrm(v(map(P,ix,c,v(p.x+e,p.y,p.z),&z)-map(P,ix,c,v(p.x-e,p.y,p.z),&z),map(P,ix,c,v(p.x,p.y+e,p.z),&z)-map(P,ix,c,v(p.x,p.y-e,p.z),&z),map(P,ix,c,v(p.x,p.y,p.z+e),&z)-map(P,ix,c,v(p.x,p.y,p.z-e),&z)));
      map(P,ix,c,p,&mat);}
    else if(ground){p=b;N=v(0,1,0);t=0;mat=-2;}else continue;
    V q=mad(p,N,.25f);int sc=cull(P,n,q,L,6,sx);float sh=1,s=.4f;
    for(int k=0;k<48&&sc&&s<90;k++){float d=map(P,sx,sc,mad(q,L,s),0);sh=mn(sh,7*d/s+.0f);if(sh<.02f)break;s+=cl(d,.25f,6);}
    sh=cl(sh,0,1);
    int ac=0;for(int k=0;k<n;k++){const float*z=P+k*NP;V a=sub(v(z[5],z[6],z[7]),p);if(z[0]==1)a=sub(v((z[5]+z[8])/2,(z[6]+z[9])/2,(z[7]+z[10])/2),p);if(len(a)<z[22]+9)sx[ac++]=k;}
    float ao=0,wg=1;if(ac)for(int k=1;k<=4;k++){float hh=.35f+1.6f*k;float d=map(P,sx,ac,mad(p,N,hh),0);ao+=(hh-mn(d,hh))*wg/hh;wg*=.7f;}
    ao=cl(1-ao*.34f,0,1);if(!ground||1){float gy=cl((p.y+1)/7,0,1);if(mat!=-2)ao*=.82f+.18f*gy;}
    float nl=mx(dot(N,L),0);
    o[0]=mat;o[1]=(.34f+.16f*N.y)*ao+.62f*nl*sh*(.6f+.4f*ao);if(mat==-2)o[1]=.28f*(1-ao)*1.6f;
    o[2]=p.x;o[3]=p.y;o[4]=p.z;o[5]=t;o[6]=N.y;o[7]=N.x;
  }}}
// Whether each of m points is inside a solid or as close to one as "near".
void inside(const float*P,int n,const float*points,int m,float near,unsigned char*out){
  #pragma omp parallel for
  for(int i=0;i<m;i++){int ix[512];for(int k=0;k<n;k++)ix[k]=k;out[i]=map(P,ix,n,v(points[i*3],points[i*3+1],points[i*3+2]),0)<near;}
}
