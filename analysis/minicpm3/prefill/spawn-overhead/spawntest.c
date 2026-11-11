#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <pthread.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef struct{int begin,end;long sink;} W;
static void*worker(void*p){W*w=p;long s=0;for(int i=w->begin;i<w->end;i++)s+=i;w->sink=s;return 0;}
int main(void){
  int R=200; double best=1e9;
  for(int rep=0;rep<9;rep++){
    __asm__ volatile("" ::: "memory");
    double t0=now();
    for(int r=0;r<R;r++){
      pthread_t th[3]; W w[4]; long total=0;
      for(int i=0;i<4;i++){w[i].begin=i*1000;w[i].end=(i+1)*1000;w[i].sink=0;}
      for(int i=0;i<3;i++)pthread_create(&th[i],0,worker,&w[i]);
      worker(&w[3]);
      for(int i=0;i<3;i++)pthread_join(th[i],0);
      for(int i=0;i<4;i++)total+=w[i].sink;
    }
    double dt=now()-t0; if(dt<best)best=dt;
  }
  printf("create+join of 3 threads per call: %.2f us/call (min of 9 x %d)\n",best/R*1e6,R);
  return 0;
}
