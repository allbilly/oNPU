#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
/* CPU-only harness for the fused MLA qk+softmax+pv prefill kernel.
   Compiles the real emitted kernel (same source + defines the driver uses) and
   drives it with a 4-thread worker pool at production geometry.
   Build:  clang -O2 -mcpu=native -ffixed-x18 -fno-math-errno -fno-ident -pthread \
                  -DATTN_ROWS=0|2|4 -DSUF=... attn_bench.c -o attn_bench
   Run:    ./attn_bench check|bench   (writes attn_out_<SUF>.bin for comparison) */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <sched.h>
#include <pthread.h>
#include <stdatomic.h>
#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <time.h>

/* ---- exactly what _vector_exp2_source() renders with default flags ---- */
typedef float float4 __attribute__((aligned(16),ext_vector_type(4)));
typedef int int4 __attribute__((aligned(16),ext_vector_type(4)));
typedef __fp16 half4 __attribute__((aligned(8),ext_vector_type(4)));
static __attribute__((always_inline)) float4 rockchip_exp2_vector(float4 x) {
  int4 nan=x!=x;
  float4 safe=((x==(float4)__builtin_inff())|(x==(float4)-__builtin_inff())|nan)?(float4)0:x;
  int4 q=__builtin_convertvector(safe+(safe<0?(float4)-.5f:(float4).5f),int4),q1=q>>1;
  float4 s=safe-__builtin_convertvector(q,float4);
  float4 y=((((((0.00015359208919107914f*s+0.0013392627006396651f)*s+0.009618384763598442f)*s+
      0.055503472685813904f)*s+0.24022644758224487f)*s+0.6931471824645996f)*s+1.0f)
      *__builtin_bit_cast(float4,(q1+127)<<23)*__builtin_bit_cast(float4,(q-q1+127)<<23);
  y=x>=128?(float4)__builtin_inff():y;
  y=x<-150?(float4)0:y;
  y=nan?(float4)__builtin_nanf(""):y;
  return y;
}

#ifndef ATTN_ROWS
#define ATTN_ROWS 2
#endif
#define MLA_CAUSAL_WORK 1
#define MLA_FP16 0
#define MLA_HEAD_BLOCK 4
#define MLA_ATTN_ROWS ATTN_ROWS
#define MLA_FUSED_QK_SOFTMAX 1

#include "attn_src.c"

static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static MLAWork *gw; static atomic_int nxt; static int nunits,pv_mode,rowpair,nblocks_g;
static void *wthr(void *a){
  long pin=(long)a; cpu_set_t s; CPU_ZERO(&s); CPU_SET(pin,&s);
  pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  for(;;){
    int u=atomic_fetch_add(&nxt,1);
    if(u>=nunits) return NULL;
    int blk=u/rowpair, rp=u%rowpair;
    mla_row_filter=rp*2;
    mla_qk_softmax_part_rows2(gw,blk,nblocks_g,pv_mode);
  }
  return NULL;
}
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):4; pv_mode=1;
  const int heads=40,capacity=128,context=512,width=288,nope=256,rope=32,values=256;
  const int stride=context+capacity-1;
  float scale=0.10206207261596575f;
  size_t cache_n=(size_t)context*width,in_n=(size_t)heads*capacity*nope,rope_n=(size_t)heads*capacity*rope,out_n=(size_t)heads*capacity*values;
  float *cache=malloc(cache_n*4),*inp=malloc(in_n*4),*ir=malloc(rope_n*4),*out=calloc(out_n,4);
  srand(11);
  for(size_t i=0;i<cache_n;i++)cache[i]=(float)((rand()/(double)RAND_MAX-0.5)*2.0);
  for(size_t i=0;i<in_n;i++)inp[i]=(float)((rand()/(double)RAND_MAX-0.5)*1.0);
  for(size_t i=0;i<rope_n;i++)ir[i]=(float)((rand()/(double)RAND_MAX-0.5)*1.0);
  const int pstride=((context+15)&~15)+4;
  float *packed=malloc((size_t)width*pstride*4);
  for(int c=0;c<width;c++){
    for(int key=0;key<capacity;key++)packed[(size_t)c*pstride+key]=cache[(size_t)key*width+c];
    for(int key=capacity;key<((capacity+15)&~15);key++)packed[(size_t)c*pstride+key]=0;
  }
  MLAWork w={out,inp,ir,cache,packed,heads,capacity,capacity,0,context,width,nope,rope,values,stride,scale,{0,0,0,0},0,1};
  gw=&w; rowpair=capacity/2; nblocks_g=heads/2; nunits=nblocks_g*rowpair;
  printf("units=%d\n",nunits);
  int NWW=(getenv("NWW")?atoi(getenv("NWW")):8); int cpus[8]={0,1,2,3,4,5,6,7};
  pthread_t th[8];
  for(int r=0;r<2;r++){
    for(int i=0;i<NWW;i++)pthread_create(&th[i],0,wthr,(void*)(long)cpus[i]);
    atomic_store(&nxt,0);
    while(atomic_load(&nxt)<nunits){struct timespec ts={0,50000};nanosleep(&ts,0);}
    for(int i=0;i<NWW;i++)pthread_join(th[i],0);
  }
  double best=1e9;
  for(int r=0;r<iters;r++){
    for(int i=0;i<NWW;i++)pthread_create(&th[i],0,wthr,(void*)(long)cpus[i]);
    double t=now_ms(); atomic_store(&nxt,0);
    while(atomic_load(&nxt)<nunits){struct timespec ts={0,20000};nanosleep(&ts,0);}
    double d=now_ms()-t; if(d<best)best=d;
    for(int i=0;i<NWW;i++)pthread_join(th[i],0);
  }
  printf("   %8.3f ms/call -> %7.1f ms over 62 prefill calls (8 workers: 4 A76 + 4 A55)\n",best,best*62);
  printf("   out fnv=%08x\n",({uint32_t h=2166136261u;const uint8_t*b=(const uint8_t*)out;for(size_t i=0;i<out_n;i++){h^=b[i];h*=16777619u;}h;}));
  return 0;
}
