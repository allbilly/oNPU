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
#include "proj_src_f32.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static MLAProjection *volatile gw; static pthread_mutex_t mtx=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv=PTHREAD_COND_INITIALIZER;
static int gen=0,ack=0,stop=0,var_sel=0;
static void *pool_worker(void *a){
  int idx=(int)(long)a; cpu_set_t s; CPU_ZERO(&s); CPU_SET(4+idx,&s); pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  int seen=0;
  for(;;){ pthread_mutex_lock(&mtx); while(gen==seen&&!stop) pthread_cond_wait(&cv,&mtx);
    if(stop){pthread_mutex_unlock(&mtx);return NULL;} seen=gen; pthread_mutex_unlock(&mtx);
    if(var_sel) project_part_f32w8(gw,idx,4); else project_part_kpair(gw,idx,4);
    pthread_mutex_lock(&mtx); ack++; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);}
  return NULL;
}
static void run(MLAProjection *w){ gw=w; pthread_mutex_lock(&mtx); gen++; pthread_cond_broadcast(&cv);
  while(ack<4) pthread_cond_wait(&cv,&mtx); ack=0; pthread_mutex_unlock(&mtx); }
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):6; var_sel=getenv("VAR")?atoi(getenv("VAR")):1;
  pthread_t th[4]; for(long i=0;i<4;i++) pthread_create(&th[i],0,pool_worker,(void*)i);
  int shapes[3][5]={{40,128,128,64,256},{40,128,128,256,64},{40,128,128,64,256}};
  for(int s=0;s<2;s++){
    int heads=shapes[s][0],cap=shapes[s][1],rows=shapes[s][2],depth=shapes[s][3],columns=shapes[s][4];
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o=aligned_alloc(64,nout*4);
    __fp16*w16=aligned_alloc(64,nw*2);
    float*w32=aligned_alloc(64,nw*4);
    for(size_t i=0;i<nin;i++)in[i]=(float)((i%7)-3)/512.0f;
    for(size_t i=0;i<nw;i++{w16[i]=(__fp16)((float)((i%5)-2)/512.0f); w32[i]=(float)w16[i];}
    MLAProjection w={o,in,(const __fp16*)(var_sel?w32:w16),heads,cap,rows,depth,columns,0};
    for(int i=0;i<2;i++) run(&w);
    double best=1e9;
    for(int i=0;i<iters;i++){double t=now_ms();run(&w);double d=now_ms()-t;if(d<best)best=d;}
    double sum=0; for(size_t i=0;i<nout;i+=997) sum+=o[i];
    double gmac=(double)heads*rows*columns*depth/(best*1e-3)/1e9;
    printf("shape[%d] VAR=%d  %.3f ms/call  %.1f GMAC/s (%.0f%% roof) sum=%.6f\n",s,var_sel,best,gmac,gmac/72.2*100,sum);
    free(in);free(o);free(w16);free(w32);
  }
  pthread_mutex_lock(&mtx); stop=1; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);
  for(int i=0;i<4;i++) pthread_join(th[i],0); return 0;
}
