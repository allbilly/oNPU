#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <math.h>
/* PASS A as shipped: float4 maximum accum, then scalar fold of the 4 lanes,
   then a scalar tail. Compare against a producer running the SAME reduction
   while writing its float4 values. */
typedef float float4 __attribute__((aligned(16),ext_vector_type(4)));
typedef unsigned uint4 __attribute__((aligned(16),ext_vector_type(4)));
static float passA(const float*x,int depth,int*depth_left,int*out_invalid){
  float4 maximum=(float4)0; uint4 bad=(uint4)0; int i=0;
  for(;i+3<depth;i+=4){ float4 v=*(const float4*)(x+i); uint4 bits=*(const uint4*)(x+i);
    bad|=(bits&(uint4)0x7f800000)==(uint4)0x7f800000;
    float4 a=v>=(float4)0?v:-v; maximum=a>maximum?a:maximum; }
  float largest=maximum[0];for(int j=1;j<4;j++)if(maximum[j]>largest)largest=maximum[j];
  int invalid=__builtin_reduce_or(bad)!=0;
  for(;i<depth;i++){unsigned bits=*((const unsigned*)(x+i));invalid|=(bits&0x7f800000)==0x7f800000;float a=__builtin_fabsf(x[i]);if(a>largest)largest=a;}
  *out_invalid=invalid; return largest;
}
/* PRODUCER as proposed: writes the same rows to a float buffer as float4, accumulating max/bad inline */
static float producer(const float*src,int depth,float*dst,int*out_invalid){
  float4 maximum=(float4)0; uint4 bad=(uint4)0; int i=0;
  for(;i+3<depth;i+=4){ float4 v=*(const float4*)(src+i); *(float4*)(dst+i)=v;
    uint4 bits=*(const uint4*)(src+i); bad|=(bits&(uint4)0x7f800000)==(uint4)0x7f800000;
    float4 a=v>=(float4)0?v:-v; maximum=a>maximum?a:maximum; }
  float largest=maximum[0];for(int j=1;j<4;j++)if(maximum[j]>largest)largest=maximum[j];
  int invalid=__builtin_reduce_or(bad)!=0;
  for(;i<depth;i++){dst[i]=src[i];unsigned bits=*((const unsigned*)(src+i));invalid|=(bits&0x7f800000)==0x7f800000;float a=__builtin_fabsf(src[i]);if(a>largest)largest=a;}
  *out_invalid=invalid; return largest;
}
int main(void){
  int rows=128,depth=2560;
  float *x=aligned_alloc(64,(size_t)rows*depth*4), *y=aligned_alloc(64,(size_t)rows*depth*4);
  unsigned seed=12345; int mism=0, invmism=0; double maxd=0;
  for(int trial=0;trial<50;trial++){
    for(int i=0;i<rows*depth;i++){ seed=seed*1664525u+1013904223u; x[i]=((int)(seed>>9)%2000001-1000000)*1e-5f; }
    for(int row=0;row<rows;row++){
      int ia=0,ip=0;
      float a=passA(x+(size_t)row*depth,depth,NULL,&ia);
      float p=producer(x+(size_t)row*depth,depth,y+(size_t)row*depth,&ip);
      if(memcmp(&a,&p,4)!=0){mism++; double d=fabs((double)a-(double)p); if(d>maxd)maxd=d;}
      if(ia!=ip)invmism++;
      /* and the written buffer must equal the source bitwise */
      if(memcmp(x+(size_t)row*depth,y+(size_t)row*depth,(size_t)depth*4)!=0){printf("buffer mismatch row %d\n",row);return 1;}
    }
  }
  printf("trials 50 rows/call %d => %d comparisons\n",rows,50*rows);
  printf("largest mismatches: %d (max|diff| %.9g)\n",mism,maxd);
  printf("invalid-flag mismatches: %d\n",invmism);
  printf("producer output buffer bitwise == source: yes\n");
  return 0;
}
