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
#if defined(INSTR)
#include "rockchip_mla_attention_instr.c"
#elif defined(INSTR6)
#include "rockchip_mla_attention_instr6.c"
#elif defined(PVK)
#include "rockchip_mla_attention_pv8.c"
#elif defined(PSK)
#include "rockchip_mla_attention_ps.c"
#else
#include "rockchip_mla_attention.c"
#endif

/* ------------- 4 worker threads (models AttentionPool.prefill) ------------- */
#define NW 4
static int active_workers=NW;
static pthread_mutex_t mtx=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv=PTHREAD_COND_INITIALIZER;
static unsigned gen=0;
static int ack=0,stop=0;
static void (*cur_fn)(void**,int,int)=0;
static void *cur_args=0;
static void *worker(void *arg) {
  long me=(long)arg;unsigned seen=0;
  for(;;) {
    pthread_mutex_lock(&mtx);
    while(gen==seen&&!stop)pthread_cond_wait(&cv,&mtx);
    if(stop){pthread_mutex_unlock(&mtx);return 0;}
    seen=gen;pthread_mutex_unlock(&mtx);
    cur_fn(cur_args,0,(int)me);
    pthread_mutex_lock(&mtx);ack++;pthread_cond_broadcast(&cv);pthread_mutex_unlock(&mtx);
  }
}
static int pool_parallel(void (*fn)(void**,int,int),void **args,int unused) {
  (void)unused;
  pthread_mutex_lock(&mtx);cur_fn=fn;cur_args=args;gen++;ack=0;
  pthread_cond_broadcast(&cv);
  while(ack<active_workers)pthread_cond_wait(&cv,&mtx);
  pthread_mutex_unlock(&mtx);return 0;
}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
static double bench(MLAWork *w,int iters){
  void *args[4]={w,0,0,0};
  pool_parallel(mla_qk_softmax_worker,args,0);
  double best=1e9;
  for(int r=0;r<7;r++){
    double t0=now();
    for(int i=0;i<iters;i++)pool_parallel(mla_qk_softmax_worker,args,0);
    double dt=(now()-t0)/iters*1e3;
    if(dt<best)best=dt;
  }
  return best;
}
static uint32_t fnv(const void *p,size_t n){const uint8_t *b=p;uint32_t h=2166136261u;for(size_t i=0;i<n;i++){h^=b[i];h*=16777619u;}return h;}

int main(int argc,char **argv){
  setvbuf(stdout,0,_IONBF,0);
  int do_check=argc>1&&!strcmp(argv[1],"check");
  int start=argc>2?atoi(argv[2]):0, rows=argc>3?atoi(argv[3]):128;
  const int heads=40,capacity=128,context=512,width=288,nope=256,rope=32,values=256;
  const int stride=context+capacity-1; /* 639: what the driver passes for prefill */
  float scale=0.10206207261596575f;    /* 1/sqrt(96), MiniCPM3-4B head_dim */
  size_t cache_n=(size_t)context*width, in_n=(size_t)heads*capacity*nope;
  size_t rope_n=(size_t)heads*capacity*rope, out_n=(size_t)heads*capacity*values;
  float *cache=malloc(cache_n*4),*inp=malloc(in_n*4),*ir=malloc(rope_n*4),*out=calloc(out_n,4),*out2=calloc(out_n,4);
  srand(11);
  for(size_t i=0;i<cache_n;i++)cache[i]=(float)((rand()/(double)RAND_MAX-0.5)*2.0);
  for(size_t i=0;i<in_n;i++)inp[i]=(float)((rand()/(double)RAND_MAX-0.5)*1.0);
  for(size_t i=0;i<rope_n;i++)ir[i]=(float)((rand()/(double)RAND_MAX-0.5)*1.0);
  int startv=start,rowsv=rows;

#ifdef MLA_PSTRIDE
  const int pstride=MLA_PSTRIDE;
#else
  const int pstride=((context+15)&~15)+4;
#endif
  float *packed=malloc((size_t)width*pstride*4);
  for(int c=0;c<width;c++) {
    for(int key=0;key<start+rows;key++)packed[(size_t)c*pstride+key]=cache[(size_t)key*width+c];
    for(int key=start+rows;key<((start+rows+15)&~15);key++)packed[(size_t)c*pstride+key]=0;
  }
#ifdef POISON
  /* POISON=1: plant a finite value above 2^50 in the latent cache AND its packed
     copy so mla_causal_safe_values() fails and w.causal_safe becomes 0. Both
     kernels then use the FULL key range (end=total; pv runs the whole range and
     evaluates mla_tail_needed) instead of the causal-truncated shortcut, which is
     the otherwise-untested branch of the signed-zero/non-finite tail guard. */
  if(getenv("POISON")!=0&&atoi(getenv("POISON"))!=0){cache[0]=1.0e16f;packed[0]=1.0e16f;}
#endif
  MLAWork w={out,inp,ir,cache,packed,heads,capacity,rows,start,context,width,nope,rope,values,stride,
             scale,{0,0,0,0},0,1};
  pthread_t th[NW];
  for(long i=0;i<NW;i++)pthread_create(&th[i],0,worker,(void*)i);
  void *args[4]={&w,0,0,0};
  mla_execute_qk_softmax(&w,(mla_parallel_fn)pool_parallel,1);
  mla_execute_qk_softmax(&w,(mla_parallel_fn)pool_parallel,1);
  printf("rows=%d start=%d fused-attn(%d): fnv=%08x\n",rowsv,startv,ATTN_ROWS,fnv(out,out_n*4));
  if(!do_check){
    /* reference: same call reached through the shipped serial path for sanity */
    double t=bench(&w,20);
    printf("   %8.3f ms/call  -> %7.1f ms over 62 prefill calls\n",t,t*62);
  } else {
    FILE *f=fopen("attn_out_" SUF ".bin","wb");
    fwrite(out,4,out_n,f);fclose(f);
  }
  /* also emit the serial-mode result for reference-free comparison */
  memset(out2,0,out_n*4);
  MLAWork w2=w; w2.out=out2;
  mla_execute_qk_softmax(&w2,0,1);
  printf("   serial-vs-pool identical=%d\n",memcmp(out,out2,out_n*4)==0);
  (void)startv;(void)rowsv;(void)args;
  pthread_mutex_lock(&mtx);stop=1;pthread_cond_broadcast(&cv);pthread_mutex_unlock(&mtx);
  for(int i=0;i<NW;i++)pthread_join(th[i],0);
  return 0;
}
