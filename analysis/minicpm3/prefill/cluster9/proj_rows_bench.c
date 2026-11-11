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
#include "proj_src_spec.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static MLAProjection *volatile gw; static pthread_mutex_t mtx=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv=PTHREAD_COND_INITIALIZER;
static int gen=0,ack=0,stop=0;
static void *pool_worker(void *a){
  int idx=(int)(long)a; cpu_set_t s; CPU_ZERO(&s); CPU_SET(4+idx,&s); pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  int seen=0;
  for(;;){ pthread_mutex_lock(&mtx); while(gen==seen&&!stop) pthread_cond_wait(&cv,&mtx);
    if(stop){pthread_mutex_unlock(&mtx);return NULL;} seen=gen; pthread_mutex_unlock(&mtx);
    project_part_kpair(gw,idx,4);
    pthread_mutex_lock(&mtx); ack++; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);}
  return NULL;
}
static void run(MLAProjection *w){ gw=w; pthread_mutex_lock(&mtx); gen++; pthread_cond_broadcast(&cv);
  while(ack<4) pthread_cond_wait(&cv,&mtx); ack=0; pthread_mutex_unlock(&mtx); }
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):6;
  int heads=40,cap=128,depth=64,columns=256;
  pthread_t th[4]; for(long i=0;i<4;i++) pthread_create(&th[i],0,pool_worker,(void*)i);
  for(int rows=8; rows<=128; rows*=2){
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o=aligned_alloc(64,nout*4);__fp16*wt=aligned_alloc(64,nw*2);
    for(size_t i=0;i<nin;i++)in[i]=(float)((i%97)-48)/64.0f;
    for(size_t i=0;i<nw;i++)wt[i]=(__fp16)((float)((i%53)-26)/512.0f);
    MLAProjection w={o,in,wt,heads,cap,rows,depth,columns,0};
    for(int i=0;i<2;i++) run(&w);
    double best=1e9;
    for(int i=0;i<iters;i++){double t=now_ms();run(&w);double d=now_ms()-t;if(d<best)best=d;}
    double mmac=(double)heads*rows*columns*depth/1e6;
    double gmac=mmac*1e6/(best*1e-3)/1e9, pct=gmac/72.2*100;
    printf("rows=%3d  %.3f ms/call  %.2f MMAC  %.1f GMAC/s (%.0f%% of 4-core roofline)\n",rows,best,mmac,gmac,pct);
    free(in);free(o);free(wt);
  }
  pthread_mutex_lock(&mtx); stop=1; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);
  for(int i=0;i<4;i++) pthread_join(th[i],0); return 0;
}
