/* Hybrid-cluster driver: 4 A76 workers + 4 A55 workers, dynamic work queue (atomic counter).
   Each output block is computed entirely by ONE worker => bit-exact. */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <time.h>
#include "proj_src.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static MLAProjection *volatile gw; static atomic_int next_blk, nblocks_limit; static int gstop;
static void *q_th(void *a){
  long pin=(long)a; cpu_set_t s; CPU_ZERO(&s); CPU_SET(pin,&s);
  setpriority(PRIO_PROCESS,(unsigned long)0,0);
  pthread_setaffinity_np(pthread_self(),sizeof(s),&s);
  for(;;){
    int blk=atomic_fetch_add(&next_blk,1);
    if(blk>=nblocks_limit){ if(gstop) return NULL; sched_yield(); continue; }
    project_part_kpair(gw,blk,nblocks_limit);
  }
  return NULL;
}
int main(int argc,char**argv){
  int iters=argc>1?atoi(argv[1]):5;
  int shapes[2][5]={{40,128,128,64,256},{40,128,128,256,64}};
  for(int s=0;s<2;s++){
    int heads=shapes[s][0],cap=shapes[s][1],rows=shapes[s][2],depth=shapes[s][3],columns=shapes[s][4];
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o=aligned_alloc(64,nout*4);__fp16*wt=aligned_alloc(64,nw*2);
    for(size_t i=0;i<nin;i++)in[i]=(float)((i%97)-48)/64.0f;
    for(size_t i=0;i<nw;i++)wt[i]=(__fp16)((float)((i%53)-26)/512.0f);
    MLAProjection w={o,in,wt,heads,cap,rows,depth,columns,0};
    int nb=head_blocks(&w); /* 20 blocks for heads=40,HB=4 */
    gstop=0; for(int i=0;i<3;i++){ gw=&w; atomic_store(&next_blk,0); nblocks_limit=nb;
      int fired=0; while(atomic_load(&next_blk)<nb){ struct timespec ts={0,200000}; nanosleep(&ts,0);} fired++; (void)fired; }
    double best=1e9;
    for(int i=0;i<iters;i++){
      double t=now_ms(); gw=&w; nblocks_limit=nb; atomic_store(&next_blk,0);
      while(atomic_load(&next_blk)<nb){ struct timespec ts={0,200000}; nanosleep(&ts,0); }
      double d=now_ms()-t; if(d<best)best=d;
    }
    printf("shape[%d] HYBRID8 %.3f ms/call  124calls %.1f ms  (blocks=%d)\n",s,best,best*124,nb);
  }
  return 0;
}
