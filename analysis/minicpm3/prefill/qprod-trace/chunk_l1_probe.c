#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef float float4 __attribute__((aligned(16),ext_vector_type(4)));
typedef int int4 __attribute__((aligned(16),ext_vector_type(4)));
typedef unsigned uint4 __attribute__((aligned(16),ext_vector_type(4)));
typedef unsigned char char4 __attribute__((aligned(1),ext_vector_type(4)));
static float passA(const float*x,int depth,int*inv){
  float4 maximum=(float4)0; uint4 bad=(uint4)0; int i=0;
  for(;i+3<depth;i+=4){float4 v=*(const float4*)(x+i);uint4 bits=*(const uint4*)(x+i);
    bad|=(bits&(uint4)0x7f800000)==(uint4)0x7f800000;
    float4 a=v>=(float4)0?v:-v;maximum=a>maximum?a:maximum;}
  float lg=maximum[0];for(int j=1;j<4;j++)if(maximum[j]>lg)lg=maximum[j];
  *inv=__builtin_reduce_or(bad)!=0;
  for(;i<depth;i++){unsigned b=*((const unsigned*)(x+i));*inv|=(b&0x7f800000)==0x7f800000;float a=__builtin_fabsf(x[i]);if(a>lg)lg=a;}
  return lg;
}
static void passB(const float*x,int depth,unsigned char*out,float inv){
  int i=0;
  for(;i+3<depth;i+=4){float4 v=*(const float4*)(x+i);int4 n=__builtin_convertvector(v*(float4)inv,int4);*(char4*)(out+i)=__builtin_convertvector(n,char4);}
  for(;i<depth;i++){out[i]=(unsigned char)__builtin_nearbyintf(x[i]*inv);}
}
int main(void){
  int rows=64,depth=2560; int CH=2;
  for(CH=2;CH<=64;CH*=2){
    float *x=aligned_alloc(64,(size_t)rows*depth*4);
    unsigned char *o=aligned_alloc(64,(size_t)rows*depth);
    for(int i=0;i<rows*depth;i++)x[i]=(float)((i*7919)%1000-500)*0.01f;
    double best=1e9;
    for(int rep=0;rep<7;rep++){
      __asm__ volatile("" ::: "memory");
      double t0=now();
      for(int r0=0;r0<rows;r0+=CH){
        int nrows=(rows-r0<CH)?rows-r0:CH;
        /* pass A over the chunk, keeping the maxes in registers/L1 */
        float invs[64]; int invd;
        for(int r=0;r<nrows;r++){int iv;float lg=passA(x+(size_t)(r0+r)*depth,depth,&iv);invs[r]=(iv?0.0f:1.0f)/(lg/127.0f);(void)invd;}
        /* pass B over the SAME chunk: data is now L1-hot */
        for(int r=0;r<nrows;r++)passB(x+(size_t)(r0+r)*depth,depth,o+(size_t)(r0+r)*depth,invs[r]);
      }
      double dt=now()-t0; if(dt<best)best=dt;
    }
    long s=0; for(int i=0;i<rows*depth;i++)s+=o[i];
    printf("chunk=%2d rows (%3d KB): %8.4f ms/call  sink=%ld\n",CH,CH*2560*4/1024,best*1e3,s);
  }
  return 0;
}
