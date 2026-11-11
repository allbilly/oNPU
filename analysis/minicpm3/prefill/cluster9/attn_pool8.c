#ifndef _GNU_SOURCE
#define _GNU_SOURCE
#endif
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <sched.h>
#include <time.h>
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
  y=x>=128?(float4)__builtin_inff():y; y=x<-150?(float4)0:y; y=nan?(float4)__builtin_nanf(""):y; return y;
}
#define MLA_CAUSAL_WORK 1
#define MLA_FP16 0
#define MLA_HEAD_BLOCK 4
#define MLA_ATTN_ROWS 2
#define MLA_FUSED_QK_SOFTMAX 1
#include "/home/orangepi/tg-exp-be-clean/tinygrad/llm/kernels/rockchip_mla_attention.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
/* parked 8-worker pool: 4 workers on A76 (4..7), 4 on A55 (0..3) */
static MLAWork *volatile gw; static pthread_mutex_t mtx=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv=PTHREAD_COND_INITIALIZER;
static int gen=0,ack=0,stop=0,n76=16,nw=8;
static void *pool_worker(void *a){
  int idx=(int)(long)a; cpu_set_t s; CPU_ZERO(&s);
  int core = (idx<4)? 4+idx : idx-4;
  CPU_SET(core,&s); pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  int seen=0;
  for(;;){
    pthread_mutex_lock(&mtx); while(gen==seen&&!stop) pthread_cond_wait(&cv,&mtx);
    if(stop){pthread_mutex_unlock(&mtx);return NULL;} seen=gen; pthread_mutex_unlock(&mtx);
    MLAWork *w=gw;
    if(idx<4){ for(int b=idx;b<n76;b+=4) mla_qk_softmax_part_rows2(w,b,20,1); }
    else { int g=idx-4; for(int b=n76+g;b<20;b+=4) mla_qk_softmax_part_rows2(w,b,20,1); }
    pthread_mutex_lock(&mtx); ack++; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);
  }
  return NULL;
}
static void run(MLAWork *w,int workers,double *out){
  gw=w; pthread_mutex_lock(&mtx); nw=workers; gen++; pthread_cond_broadcast(&cv);
  while(ack<workers) pthread_cond_wait(&cv,&mtx);
  ack=0; pthread_mutex_unlock(&mtx);
}
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):6; n76=getenv("N76")?atoi(getenv("N76")):16;
  int nworkers=getenv("NWW")?atoi(getenv("NWW")):8;
  const int heads=40,capacity=128,context=512,width=288,nope=256,rope=32,values=256;
  const int stride=context+capacity-1; float scale=0.10206207261596575f;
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
  pthread_t th[8];
  for(long i=0;i<8;i++) pthread_create(&th[i],0,pool_worker,(void*)i);
  double t;
  for(int r=0;r<2;r++){ run(&w,nworkers,&t); }
  double best=1e9;
  for(int r=0;r<iters;r++){ double t0=now_ms(); run(&w,nworkers,&t); double d=now_ms()-t0; if(d<best)best=d; }
  printf("pool NWW=%d N76=%d  %8.3f ms/call -> %7.1f ms/62   fnv=%08x\n",nworkers,n76,best,best*62,
   ({uint32_t h=2166136261u;const uint8_t*b=(const uint8_t*)out;for(size_t i=0;i<out_n;i++){h^=b[i];h*=16777619u;}h;}));
  pthread_mutex_lock(&mtx); stop=1; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);
  for(int i=0;i<8;i++) pthread_join(th[i],0);
  return 0;
}
