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
#include "src_f32.c"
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
int main(void){
  pthread_t th[4]; for(long i=0;i<4;i++) pthread_create(&th[i],0,pool_worker,(void*)i);
  int shapes[2][5]={{40,128,128,64,256},{40,128,128,256,64}};
  int fails=0;
  for(int s=0;s<2;s++){
    int heads=shapes[s][0],cap=shapes[s][1],rows=shapes[s][2],depth=shapes[s][3],columns=shapes[s][4];
    size_t nin=(size_t)heads*cap*depth,nw=(size_t)heads*columns*depth,nout=(size_t)heads*cap*columns;
    float*in=aligned_alloc(64,nin*4),*o16=aligned_alloc(64,nout*4),*o32=aligned_alloc(64,nout*4);
    __fp16*w16=aligned_alloc(64,nw*2);
    float*w32=aligned_alloc(64,nw*4);
    for(size_t i=0;i<nin;i++)in[i]=(float)(int)(i%17)-8.0f;
    for(size_t i=0;i<nw;i++){
      float v=(float)((int)(i%29)-14)*0.037f;         /* values chosen to be fp16-representable-ish */
      w16[i]=(__fp16)v; w32[i]=(float)w16[i];          /* fp16 -> fp32 conversion is EXACT */
    }
    MLAProjection wa={o16,in,(const __fp16*)w16,heads,cap,rows,depth,columns,0};
    MLAProjection wb={o32,in,(const __fp16*)w32,heads,cap,rows,depth,columns,0};
    memset(o16,0,nout*4); memset(o32,0,nout*4);
    var_sel=0; run(&wa);
    var_sel=1; run(&wb);
    int bad=0; size_t first=0;
    for(size_t i=0;i<nout;i++){
      if(memcmp(&o16[i],&o32[i],4)!=0){ if(!bad) first=i;
        if(bad<8) printf("   idx %zu: o16=%.9g o32=%.9g (head=%zu row=%zu col=%zu)\n",i,o16[i],o32[i],
          (i/columns)/cap,(i/columns)%cap,i%columns);
        bad++; }
    }
    printf("shape[%d]: mismatched elements=%d (of %zu)  o16[0]=%.9g o32[0]=%.9g\n",s,bad,nout,o16[0],o32[0]);
    if(bad) fails++;
    free(in);free(o16);free(o32);free(w16);free(w32);
  }
  pthread_mutex_lock(&mtx); stop=1; pthread_cond_broadcast(&cv); pthread_mutex_unlock(&mtx);
  for(int i=0;i<4;i++) pthread_join(th[i],0);
  printf(fails? "BITEXACT: NO\n" : "BITEXACT: YES (uint32-identical output, both shapes)\n");
  return fails?1:0;
}
