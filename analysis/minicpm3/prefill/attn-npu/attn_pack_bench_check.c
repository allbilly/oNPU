// CPU-only microbenchmark for the MiniCPM3 MLA prefill NPU-attention host pack/unpack kernels.
// No NPU is touched. Purpose: measure achievable throughput (GB/s) for the exact byte movements
// a dedicated C pack kernel would do between the CPU reference attention layout and the
// RockchipGroupedMatmul FP16 layouts (dynamic row-major QK/PV plans), plus the expansion payload,
// the exact-order softmax->fp16 probability pack, and the unpack+quantize of the PV result.
//
// Build: clang -O3 -mcpu=native -pthread -o attn_pack_bench attn_pack_bench.c
// Run:   ./attn_pack_bench
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>
#include <pthread.h>
#include <math.h>

#define HEADS   40
#define CAP     128
#define ROWS    128
#define PAD     128
#define NOPE    64
#define ROPE    32
#define QKD     (NOPE+ROPE)
#define VDIM    64
#define LATENT  256
#define THREADS 4
#define QK_SCALE 0.10206207261596575f  // 1/sqrt(96), float32 of reference scale

typedef __fp16 half;
static double now_ms(void){ struct timespec ts; clock_gettime(CLOCK_MONOTONIC,&ts); return ts.tv_sec*1e3+ts.tv_nsec/1e6; }

static float *q_nope, *q_rope, *scores, *pv_out, *knope_f32, *v_f32, *krope_f32, *cache_f32;
static half *qa, *ka, *va, *prob, *exp_payload;
static int8_t *quant_out; static float *quant_scale;

// 1. q payload for the row-major QK plan: (heads, capacity, qk_dim) fp16 contiguous.
static void qpack_part(int h0,int h1){
  for(int h=h0;h<h1;h++)for(int r=0;r<CAP;r++){
    const float *g=q_nope+((size_t)h*CAP+r)*NOPE, *u=q_rope+((size_t)h*CAP+r)*ROPE;
    half *d=qa+((size_t)h*CAP+r)*QKD;
    for(int c=0;c<NOPE;c+=4){
      d[c+0]=(half)g[c+0];d[c+1]=(half)g[c+1];d[c+2]=(half)g[c+2];d[c+3]=(half)g[c+3];
    }
    for(int c=0;c<ROPE;c+=4){
      d[NOPE+c+0]=(half)u[c+0];d[NOPE+c+1]=(half)u[c+1];d[NOPE+c+2]=(half)u[c+2];d[NOPE+c+3]=(half)u[c+3];
    }
  }
}
// 2. K RHS for the QK plan: (heads, nblock=8, kblock=3, ninner=16, kinner=32) fp16.
static void kpack_part(int h0,int h1){
  for(int h=h0;h<h1;h++){
    half *dst=ka+(size_t)h*PAD*QKD;
    for(int nblk=0;nblk<PAD/16;nblk++)for(int kblk=0;kblk<QKD/32;kblk++){
      half *blk=dst+(size_t)(nblk*(QKD/32)+kblk)*512;
      for(int ni=0;ni<16;ni++){
        int key=nblk*16+ni;
        for(int ki=0;ki<32;ki++){
          int dim=kblk*32+ki; float val;
          if(dim<NOPE) val=knope_f32[(size_t)key*(HEADS*NOPE)+h*NOPE+dim];
          else val=krope_f32[(size_t)key*ROPE+(dim-NOPE)];
          blk[ni*32+ki]=(half)val;
        }
      }
    }
  }
}
// 3. V RHS for the PV plan: (heads, nblock=4, kblock=4, ninner=16, kinner=32) fp16.
static void vpack_part(int h0,int h1){
  for(int h=h0;h<h1;h++){
    half *dst=va+(size_t)h*VDIM*PAD;
    for(int nblk=0;nblk<VDIM/16;nblk++)for(int kblk=0;kblk<PAD/32;kblk++){
      half *blk=dst+(size_t)(nblk*(PAD/32)+kblk)*512;
      for(int ni=0;ni<16;ni++){
        int vd=nblk*16+ni;
        for(int ki=0;ki<32;ki++){
          int key=kblk*32+ki;
          blk[ni*32+ki]=(half)v_f32[(size_t)key*(HEADS*VDIM)+h*VDIM+vd];
        }
      }
    }
  }
}
static float exp2v(float x){
  int q=(int)(x+(x<0?-0.5f:0.5f));
  float s=x-(float)q;
  float y=((((((0.00015359208919107914f*s+0.0013392627006396651f)*s+0.009618384763598442f)*s+
       0.055503472685813904f)*s+0.24022644758224487f)*s+0.6931471824645996f)*s+1.0f);
  union{float f;uint32_t u;}v; v.f=y; v.u+=(uint32_t)q*0x800000u; return v.f;
}
// 4. exact-order causal softmax over the NPU QK score buffer -> fp16 probability payload.
static void softmax_part(int h0,int h1){
  for(int h=h0;h<h1;h++)for(int r=0;r<CAP;r++){
    const float *sc=scores+((size_t)h*CAP+r)*PAD;
    half *dst=prob+((size_t)h*CAP+r)*PAD;
    int end=r+1;
    float scaled[128];
    for(int t=0;t<end;t++) scaled[t]=sc[t]*QK_SCALE;
    float maximum=-INFINITY;
    for(int t=0;t<end;t++) if(maximum<scaled[t]) maximum=scaled[t];
    float sum=0.0f; float e[128];
    int t=0;
    for(;t+4<=end;t+=4){
      e[t+0]=exp2v((scaled[t+0]-maximum)*1.4426950216293335f);
      e[t+1]=exp2v((scaled[t+1]-maximum)*1.4426950216293335f);
      e[t+2]=exp2v((scaled[t+2]-maximum)*1.4426950216293335f);
      e[t+3]=exp2v((scaled[t+3]-maximum)*1.4426950216293335f);
      sum+=e[t+0];sum+=e[t+1];sum+=e[t+2];sum+=e[t+3];
    }
    for(;t<end;t++){ e[t]=exp2v((scaled[t]-maximum)*1.4426950216293335f); sum+=e[t]; }
    for(t=0;t<end;t++) dst[t]=(half)(e[t]/sum);
    for(;t<PAD;t++) dst[t]=(half)0;
  }
}
// 5. unpack PV result (heads, capacity, vdim) f32 -> token-major f32 + fused exact dynamic quantize.
static void unpack_quant_part(int r0,int r1){
  for(int r=r0;r<r1;r++){
    float row[HEADS*VDIM];
    for(int h=0;h<HEADS;h++){
      const float *src=pv_out+((size_t)h*CAP+r)*VDIM;
      memcpy(row+(size_t)h*VDIM,src,VDIM*sizeof(float));
    }
    float largest=0.0f;
    for(int c=0;c<HEADS*VDIM;c++){ float a=row[c]>=0?row[c]:-row[c]; if(a>largest)largest=a; }
    float scale=largest/127.0f; if(scale<1e-8f)scale=1e-8f;
    float inverse=1.0f/scale;
    int8_t *dst=quant_out+(size_t)r*(HEADS*VDIM);
    for(int c=0;c<HEADS*VDIM;c++){
      float q=row[c]*inverse;
      int i=(int)(q+(q<0?-0.5f:0.5f));
      if(i>127)i=127; if(i<-127)i=-127; dst[c]=(int8_t)i;
    }
    quant_scale[r]=scale;
  }
}
// 6. expansion lhs payload: replicate c_kv (rows,256) f32 -> (groups=40, rows, 256) fp16
static void exp_payload_part(int h0,int h1){
  for(int h=h0;h<h1;h++){
    half *dst=exp_payload+((size_t)h*CAP)*LATENT;
    for(int r=0;r<CAP;r++){
      const float *src=cache_f32+(size_t)r*288;
      for(int c=0;c<LATENT;c+=4){
        dst[(size_t)r*LATENT+c+0]=(half)src[c+0];
        dst[(size_t)r*LATENT+c+1]=(half)src[c+1];
        dst[(size_t)r*LATENT+c+2]=(half)src[c+2];
        dst[(size_t)r*LATENT+c+3]=(half)src[c+3];
      }
    }
  }
}

typedef void (*part_fn)(int,int);
static part_fn cur_fn;
static void *head_worker(void *arg){
  long g=(long)arg; int span=HEADS/THREADS, h0=(int)g*span, h1=(g==THREADS-1)?HEADS:h0+span;
  cur_fn(h0,h1); return NULL;
}
static void run_heads(part_fn fn){
  cur_fn=fn; pthread_t th[THREADS];
  for(long g=1;g<THREADS;g++) pthread_create(&th[g],NULL,head_worker,(void*)g);
  head_worker((void*)0);
  for(long g=1;g<THREADS;g++) pthread_join(th[g],NULL);
}
static void *row_worker(void *arg){
  long g=(long)arg; int span=ROWS/4, r0=(int)g*span, r1=(g==3)?ROWS:r0+span;
  unpack_quant_part(r0,r1); return NULL;
}
static void call_qpack(void){ run_heads(qpack_part); }
static void call_kpack(void){ run_heads(kpack_part); }
static void call_vpack(void){ run_heads(vpack_part); }
static void call_soft(void){ run_heads(softmax_part); }
static void call_unpack(void){
  pthread_t th[4];
  for(long g=1;g<4;g++) pthread_create(&th[g],NULL,row_worker,(void*)g);
  row_worker((void*)0);
  for(long g=1;g<4;g++) pthread_join(th[g],NULL);
}
static void call_exp(void){ run_heads(exp_payload_part); }
static void call_mc26(void){ memcpy(ka,knope_f32,2620000); }
static void call_mcall(void){ memcpy(ka,knope_f32,1310000); memcpy(va,v_f32,1310000); }

static double bench(void(*fn)(void),int iters){
  double best=1e9;
  for(int i=0;i<iters;i++){
    double t0=now_ms(); fn(); double dt=now_ms()-t0;
    if(dt<best)best=dt;
  }
  return best;
}

int bench_main(void){
  size_t nq=(size_t)HEADS*CAP*NOPE, nr=(size_t)HEADS*CAP*ROPE;
  q_nope=malloc(nq*4); q_rope=malloc(nr*4);
  scores=malloc((size_t)HEADS*CAP*PAD*4); pv_out=malloc((size_t)HEADS*CAP*VDIM*4);
  knope_f32=malloc((size_t)CAP*HEADS*NOPE*4); v_f32=malloc((size_t)CAP*HEADS*VDIM*4);
  krope_f32=malloc((size_t)CAP*ROPE*4); cache_f32=malloc((size_t)CAP*288*4);
  qa=malloc((size_t)HEADS*CAP*QKD*2); ka=malloc((size_t)HEADS*PAD*QKD*2); va=malloc((size_t)HEADS*VDIM*PAD*2);
  prob=malloc((size_t)HEADS*CAP*PAD*2); exp_payload=malloc((size_t)HEADS*CAP*LATENT*2);
  quant_out=malloc((size_t)ROWS*HEADS*VDIM); quant_scale=malloc(ROWS*4);
  srand(42);
  for(size_t i=0;i<nq;i++) q_nope[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<nr;i++) q_rope[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<(size_t)HEADS*CAP*PAD;i++) scores[i]=((rand()/(float)RAND_MAX)-0.5f)*20;
  for(size_t i=0;i<(size_t)HEADS*CAP*VDIM;i++) pv_out[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<(size_t)CAP*HEADS*NOPE;i++) knope_f32[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<(size_t)CAP*HEADS*VDIM;i++) v_f32[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<(size_t)CAP*ROPE;i++) krope_f32[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  for(size_t i=0;i<(size_t)CAP*288;i++) cache_f32[i]=((rand()/(float)RAND_MAX)-0.5f)*2;
  call_qpack(); call_kpack(); call_vpack(); call_soft(); call_unpack(); call_exp();
  int it=40;
  double t_q=bench(call_qpack,it), t_k=bench(call_kpack,it), t_v=bench(call_vpack,it);
  double t_s=bench(call_soft,it), t_u=bench(call_unpack,it), t_e=bench(call_exp,it);
  double t_mc=bench(call_mc26,it), t_mc2=bench(call_mcall,it);
  double mbq=((double)nq*4+(double)nr*4+(double)HEADS*CAP*QKD*2)/1e6;
  double mbk=((double)CAP*HEADS*NOPE*4+(double)CAP*ROPE*4+(double)HEADS*PAD*QKD*2)/1e6;
  double mbv=((double)CAP*HEADS*VDIM*4+(double)HEADS*VDIM*PAD*2)/1e6;
  double mbs=((double)HEADS*CAP*PAD*4+(double)HEADS*CAP*PAD*2)/1e6;
  double mbu=((double)HEADS*CAP*VDIM*4+(double)ROWS*HEADS*VDIM+(double)ROWS*4)/1e6;
  double mbe=((double)HEADS*CAP*LATENT*2+(double)CAP*LATENT*4)/1e6;
  printf("kernel            ms      MB      GB/s\n");
  printf("qpack           %7.3f  %7.2f  %6.2f\n",t_q,mbq,mbq/t_q);
  printf("kpack           %7.3f  %7.2f  %6.2f\n",t_k,mbk,mbk/t_k);
  printf("vpack           %7.3f  %7.2f  %6.2f\n",t_v,mbv,mbv/t_v);
  printf("softmax_pack    %7.3f  %7.2f  %6.2f\n",t_s,mbs,mbs/t_s);
  printf("unpack_quant    %7.3f  %7.2f  %6.2f\n",t_u,mbu,mbu/t_u);
  printf("exp_payload     %7.3f  %7.2f  %6.2f\n",t_e,mbe,mbe/t_e);
  printf("memcpy 2.62MB   %7.3f  %7.2f  %6.2f\n",t_mc,2.62,2.62/t_mc);
  printf("memcpy 2x1.31MB %7.3f  %7.2f  %6.2f\n",t_mc2,2.62,2.62/t_mc2);
  printf("HOST_TOTAL_MS_PER_LAYER %.3f\n",t_q+t_k+t_v+t_s+t_u+t_e+2*t_mc2);
  return 0;
}
// ---- layout self-check driver: write source + destination buffers for Python verification ----
static void dump(const char *path,const void *p,size_t n){ FILE *f=fopen(path,"wb"); if(!f){perror(path);exit(2);} fwrite(p,1,n,f); fclose(f); }
int check_main(const char *dir){
  size_t nq=(size_t)HEADS*CAP*NOPE, nr=(size_t)HEADS*CAP*ROPE;
  q_nope=malloc(nq*4); q_rope=malloc(nr*4);
  scores=malloc((size_t)HEADS*CAP*PAD*4); pv_out=malloc((size_t)HEADS*CAP*VDIM*4);
  knope_f32=malloc((size_t)CAP*HEADS*NOPE*4); v_f32=malloc((size_t)CAP*HEADS*VDIM*4);
  krope_f32=malloc((size_t)CAP*ROPE*4); cache_f32=malloc((size_t)CAP*288*4);
  qa=malloc((size_t)HEADS*CAP*QKD*2); ka=malloc((size_t)HEADS*PAD*QKD*2); va=malloc((size_t)HEADS*VDIM*PAD*2);
  prob=malloc((size_t)HEADS*CAP*PAD*2); exp_payload=malloc((size_t)HEADS*CAP*LATENT*2);
  quant_out=malloc((size_t)ROWS*HEADS*VDIM); quant_scale=malloc(ROWS*4);
  for(size_t i=0;i<nq;i++) q_nope[i]=(float)((int)(i%10007)-5000)/97.0f;
  for(size_t i=0;i<nr;i++) q_rope[i]=(float)((int)(i%7919)-4000)/89.0f;
  for(size_t i=0;i<(size_t)HEADS*CAP*PAD;i++) scores[i]=(float)((int)(i%6007)-3000)/101.0f;
  for(size_t i=0;i<(size_t)HEADS*CAP*VDIM;i++) pv_out[i]=(float)((int)(i%5003)-2500)/83.0f;
  for(size_t i=0;i<(size_t)CAP*HEADS*NOPE;i++) knope_f32[i]=(float)((int)(i%9001)-4500)/79.0f;
  for(size_t i=0;i<(size_t)CAP*HEADS*VDIM;i++) v_f32[i]=(float)((int)(i%8009)-4000)/73.0f;
  for(size_t i=0;i<(size_t)CAP*ROPE;i++) krope_f32[i]=(float)((int)(i%2003)-1000)/67.0f;
  for(size_t i=0;i<(size_t)CAP*288;i++) cache_f32[i]=(float)((int)(i%7001)-3500)/71.0f;
  qpack_part(0,HEADS); kpack_part(0,HEADS); vpack_part(0,HEADS);
  softmax_part(0,HEADS); unpack_quant_part(0,ROWS); exp_payload_part(0,HEADS);
  char p[512];
#define D(name,buf,sz) snprintf(p,sizeof(p),"%s/%s",dir,name); dump(p,buf,sz)
  D("q_nope.f32",q_nope,(size_t)nq*4); D("q_rope.f32",q_rope,(size_t)nr*4);
  D("knope.f32",knope_f32,(size_t)CAP*HEADS*NOPE*4); D("v.f32",v_f32,(size_t)CAP*HEADS*VDIM*4);
  D("krope.f32",krope_f32,(size_t)CAP*ROPE*4); D("cache.f32",cache_f32,(size_t)CAP*288*4);
  D("scores.f32",scores,(size_t)HEADS*CAP*PAD*4); D("pv.f32",pv_out,(size_t)HEADS*CAP*VDIM*4);
  D("qa.f16",qa,(size_t)HEADS*CAP*QKD*2); D("ka.f16",ka,(size_t)HEADS*PAD*QKD*2);
  D("va.f16",va,(size_t)HEADS*VDIM*PAD*2); D("prob.f16",prob,(size_t)HEADS*CAP*PAD*2);
  D("exp_payload.f16",exp_payload,(size_t)HEADS*CAP*LATENT*2);
  D("quant.i8",quant_out,(size_t)ROWS*HEADS*VDIM); D("quant_scale.f32",quant_scale,(size_t)ROWS*4);
  return 0;
}
int main(int argc,char**argv){
  if(argc>1 && strcmp(argv[1],"--check")==0) return check_main(argc>2?argv[2]:".");
  return bench_main();
}
