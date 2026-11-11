#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <pthread.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef struct{double *src,*dst;size_t n;double sec;} W;
static void*worker(void*p){W*w=p;double t0=now();memcpy(w->dst,w->src,w->n*8);w->sec=now()-t0;return 0;}
int main(void){
  size_t chunk=1024*1024;            /* 1M doubles = 8 MB per thread */
  int T=4;
  double *src=aligned_alloc(64,chunk*8*T), *dst=aligned_alloc(64,chunk*8*T);
  for(size_t i=0;i<chunk*T;i++){src[i]=i;}
  for(int t=1;t<=T;t++){
    double best=1e9;
    for(int rep=0;rep<5;rep++){
      W w[4]; pthread_t th[4];
      double t0=now();
      for(int i=0;i<t;i++){
        w[i]=(W){src+i*chunk,dst+i*chunk,chunk,0};   /* DISJOINT chunks */
        pthread_create(&th[i],0,worker,&w[i]);
      }
      for(int i=0;i<t;i++) pthread_join(th[i],0);
      double dt=now()-t0;
      if(dt<best)best=dt;
    }
    /* bytes moved = 2 x (t chunks x 8 MB) */
    double bytes=2.0*(double)t*chunk*8;
    printf("threads=%d  %.2f GB/s  (%.3f ms for %.1f MB)\n",t,bytes/best/1e9,best*1e3,bytes/1e6);
  }
  return 0;
}
