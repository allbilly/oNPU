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
#include "proj_src_range.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
/* static head-range split: workers=8, worker i gets a contiguous head range.
   heads=40 split as: give A76 workers more heads (they are ~3.7x faster per core). */
static MLAProjection *gw; static int hb[8],he[8],nv;
static void *wthr(void *a){
  int idx=(int)(long)a; cpu_set_t s; CPU_ZERO(&s);
  int core=(idx<4)?4+idx:idx-4; CPU_SET(core,&s); pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  project_part_kpair_range(gw,hb[idx],he[idx]);
  return NULL;
}
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):6;
  /* 8-worker head splits: index 0..3 = A76 workers, 4..7 = A55 workers.
     A76 ~2.5x the A55 vector throughput (36.0 vs 14.4 GFLOP/s measured). */
  int splits[13][8]={
    {40,0,0,0,0,0,0,0},          /* 1 worker (A76 only)          */
    {10,10,10,10,0,0,0,0},       /* 4 A76                        */
    {6,6,6,6,4,4,4,4},           /* 4 A76 + 4 A55                */
    {7,7,7,6,3,3,3,3},           /* A76-weighted                 */
    {8,7,7,6,2,2,2,2},           /* more A76 weight              */
    {0,0,0,0,10,10,10,10},       /* 4 A55 only (throughput test) */
    {10,0,0,0,0,0,0,0},          /* 1 A76 only                   */
    {0,0,0,0,10,0,0,0},          /* 1 A55 worker, 10 heads       */
    {40,0,0,0,0,0,0,0},          /* 1 A76 worker, 40 heads (per-head rate) */
    {0,0,0,0,40,0,0,0},          /* 1 A55 worker, 40 heads (per-head rate) */
    {0,0,0,0,10,10,10,10}};      /* 4 A55 workers, full job      */
  int shapes[2][5]={{40,128,128,64,256},{40,128,128,256,64}};
  for(int s=0;s<2;s++){
    int heads=shapes[s][0],cap=shapes[s][1],rows=shapes[s][2],depth=shapes[s][3],columns=shapes[s][4];
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o=aligned_alloc(64,nout*4);__fp16*wt=aligned_alloc(64,nw*2);
    for(size_t i=0;i<nin;i++)in[i]=(float)((i%97)-48)/64.0f;
    for(size_t i=0;i<nw;i++)wt[i]=(__fp16)((float)((i%53)-26)/512.0f);
    MLAProjection w={o,in,wt,heads,cap,rows,depth,columns,0}; gw=&w;
    for(int v=0;v<13;v++){
      int nh=0; for(int i=0;i<8;i++) nh+=splits[v][i];
      if(nh!=heads) continue;
      int cur=0; for(int i=0;i<8;i++){hb[i]=cur; he[i]=cur+splits[v][i]; cur+=splits[v][i];}
      nv=8;
      int wcount=0; for(int i=0;i<8;i++) if(splits[v][i]>0) wcount++;
      for(int i=0;i<2;i++){ pthread_t th[8]; for(int g=0;g<8;g++) pthread_create(&th[g],0,wthr,(void*)(long)g);
        for(int g=0;g<8;g++) pthread_join(th[g],0); }
      double best=1e9;
      for(int it=0;it<iters;it++){
        pthread_t th[8]; double t=now_ms();
        for(int g=0;g<8;g++) pthread_create(&th[g],0,wthr,(void*)(long)g);
        for(int g=0;g<8;g++) pthread_join(th[g],0);
        double d=now_ms()-t; if(d<best)best=d;
      }
      printf("shape[%d] split[%d] workers=%d  %.3f ms/call  124calls %.1f ms\n",s,v,wcount,best,best*124);
    }
    free(in);free(o);free(wt);
  }
  return 0;
}
