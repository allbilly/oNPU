/* Drive the TREE's own rockchip_mla_cpu.c verbatim: 4-worker pool exactly like AttentionPool. */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <time.h>
#include "/home/orangepi/tg-exp-h3/tinygrad/llm/kernels/rockchip_mla_cpu.c"
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static pthread_barrier_t bar; static MLAProjection *volatile gw; static int gwhich,gstop;
#ifdef HAS_KPAIR
static void *kpair_th(void *a){int g=(int)(intptr_t)a;for(;;){pthread_barrier_wait(&bar);if(gstop)return NULL;
  project_part_kpair(gw,g,4);pthread_barrier_wait(&bar);}}
#endif
static void *blocked_th(void *a){int g=(int)(intptr_t)a;for(;;){pthread_barrier_wait(&bar);if(gstop)return NULL;
  project_part_blocked(gw,g,4);pthread_barrier_wait(&bar);}}
static void *shipped_th(void *a){int g=(int)(intptr_t)a;for(;;){pthread_barrier_wait(&bar);if(gstop)return NULL;
  project_part(gw,g,4);pthread_barrier_wait(&bar);}}
static pthread_barrier_t *B[3];
static void start(int which){
  pthread_barrier_init(&bar,NULL,5);B[0]=B[1]=B[2]=&bar;
  for(int g=0;g<4;g++){pthread_t t;void*(*fn)(void*)=blocked_th;
#ifdef HAS_KPAIR
    if(which==2)fn=kpair_th; else
#endif
    if(which==0)fn=shipped_th;
    pthread_create(&t,NULL,fn,(void*)(intptr_t)g);pthread_detach(t);}
}
static void run(MLAProjection *w,int which){gwhich=which;gw=w;pthread_barrier_wait(&bar);pthread_barrier_wait(&bar);}
int main(int argc,char**argv){
  int which=argc>1?atoi(argv[1]):2, iters=argc>2?atoi(argv[2]):9;
  start(which);
  int shapes[4][5]={{40,128,128,64,256},{40,128,128,256,64},{40,1,1,64,256},{40,1,1,256,64}};
  for(int s=0;s<4;s++){
    int heads=shapes[s][0],cap=shapes[s][1],rows=shapes[s][2],depth=shapes[s][3],columns=shapes[s][4];
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o=aligned_alloc(64,nout*4);__fp16*wt=aligned_alloc(64,nw*2);
    for(size_t i=0;i<nin;i++)in[i]=(float)((i%97)-48)/64.0f;
    for(size_t i=0;i<nw;i++)wt[i]=(__fp16)((float)((i%53)-26)/512.0f);
    MLAProjection w={o,in,wt,heads,cap,rows,depth,columns,0};
    for(int i=0;i<3;i++)run(&w,which);
    double best=1e9;
    for(int i=0;i<(s<2?iters:iters*20);i++){double t=now_ms();run(&w,which);double d=now_ms()-t;if(d<best)best=d;}
    volatile float sink=o[0];(void)sink;
    printf("shape[%d] which=%d %.3f ms/call  124calls %.1f ms\n",s,which,best,best*124);
    free(in);free(o);free(wt);
  }
  return 0;
}
