#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef float float4 __attribute__((aligned(16),ext_vector_type(4)));
typedef unsigned uint4 __attribute__((aligned(16),ext_vector_type(4)));
typedef int int4 __attribute__((aligned(16),ext_vector_type(4)));
typedef unsigned char char4 __attribute__((aligned(1),ext_vector_type(4)));
static volatile float g_lg; static volatile int g_c;
static void passA(const float*x,int depth,float*out_largest,int*out_invalid){
  float4 maximum=(float4)0; uint4 bad=(uint4)0; int i=0;
  for(;i+3<depth;i+=4){
    float4 v=*(const float4*)(x+i); uint4 bits=*(const uint4*)(x+i);
    bad|=(bits&(uint4)0x7f800000)==(uint4)0x7f800000;
    float4 a=v>=(float4)0?v:-v; maximum=a>maximum?a:maximum;
  }
  float largest=maximum[0];for(int j=1;j<4;j++)if(maximum[j]>largest)largest=maximum[j];
  int invalid=__builtin_reduce_or(bad)!=0;
  for(;i<depth;i++){unsigned bits=*((const unsigned*)(x+i));invalid|=(bits&0x7f800000)==0x7f800000;float a=__builtin_fabsf(x[i]);if(a>largest)largest=a;}
  *out_largest=largest;*out_invalid=invalid;
}
static void passB(const float*x,int depth,unsigned char*out,int padded,float inverse){
  int i=0;
  for(;i+3<depth;i+=4){float4 v=*(const float4*)(x+i);float4 s=v*(float4)inverse;
    int4 n=__builtin_convertvector(s,int4);char4 c=__builtin_convertvector(n,char4);
    *(char4*)(out+i)=c;}
  for(;i<depth;i++){float q=__builtin_nearbyintf(x[i]*inverse);if(q>127)q=127;if(q<-127)q=-127;out[i]=(unsigned char)q;}
  for(;i<padded;i++)out[i]=0;
}
int main(void){
  int rows=128,depth=12288,padded=12288;
  float *x=aligned_alloc(64,(size_t)rows*depth*4);
  unsigned char *out=aligned_alloc(64,(size_t)rows*padded);
  for(int i=0;i<rows*depth;i++)x[i]=(float)((i*7919)%1000-500)*0.01f;
  float gsink=0; int R=20;
  for(int mode=0;mode<3;mode++){
    double t0=now();
    for(int r=0;r<R;r++){
      __asm__ volatile("" ::: "memory");
      for(int row=0;row<rows;row++){
        const float*row_x=x+(size_t)row*depth;
        float lg=1.27f;int inv=0;
        if(mode==2){lg=1.27f;inv=1.0f/1.27f;}
        else {passA(row_x,depth,&lg,&inv); if(mode==0){g_lg=lg;g_c=inv;continue;} inv=1.0f/(lg/127.0f);}
        passB(row_x,depth,out+(size_t)row*padded,padded,(float)inv);
      }

    }
    printf("mode %d: %.4f ms/call\n",mode,(now()-t0)/R*1e3);
  }
  { long sum=0; for(int i=0;i<rows*padded;i++) sum+=out[i]; printf("sink %f outsum %ld\n",(double)g_lg,sum); }
  return 0;
}
