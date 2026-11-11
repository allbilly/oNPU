#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <string.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef float M4 __attribute__((aligned(16),ext_vector_type(4)));
/* PV: out[c] = sum_key p[key]*cache[key][c].  Two loop orders, same arithmetic order per c. */
int KEYS=128, VALUES=128;
static void pv_c_outer(const float*cache,const float*p,float*out,int rows){
  for(int r=0;r<rows;r++){const float*pr=p+r*KEYS;
    for(int c=0;c<VALUES;c+=4){
      M4 a={0,0,0,0};
      for(int key=0;key<KEYS;key++){M4 v=*(const M4*)(cache+(size_t)key*VALUES+c);float q=pr[key];a=a+(M4){q,q,q,q}*v;}
      *(M4*)(out+(size_t)r*VALUES+c)=a;
    }}
}
static void pv_key_outer(const float*cache,const float*p,float*out,int rows,int cvec){
  for(int r=0;r<rows;r++){const float*pr=p+r*KEYS;
    for(int c0=0;c0<VALUES;c0+=4*cvec){
      M4 acc[8]; int n=(VALUES-c0)/4<cvec?(VALUES-c0)/4:cvec;
      for(int i=0;i<n;i++)acc[i]=(M4){0,0,0,0};
      for(int key=0;key<KEYS;key++){
        float q=pr[key];
        for(int i=0;i<n;i++){M4 v=*(const M4*)(cache+(size_t)key*VALUES+c0+i*4);acc[i]=acc[i]+(M4){q,q,q,q}*v;}
      }
      for(int i=0;i<n;i++)*(M4*)(out+(size_t)r*VALUES+c0+i*4)=acc[i];
    }}
}
int main(void){
  int rows=4;
  float *cache=aligned_alloc(64,(size_t)KEYS*VALUES*4);
  float *p=aligned_alloc(64,(size_t)rows*KEYS*4);
  float *out=aligned_alloc(64,(size_t)rows*VALUES*4);
  for(int i=0;i<KEYS*VALUES;i++)cache[i]=(float)((i*7919)%1000)*1e-3f;
  for(int i=0;i<rows*KEYS;i++)p[i]=(float)((i*104729)%1000)*1e-3f;
  int R=200;
  double best_c=1e9,best[4]={1e9,1e9,1e9,1e9};
  for(int rep=0;rep<7;rep++){
    __asm__ volatile("" ::: "memory"); double t0=now();
    for(int i=0;i<R;i++)pv_c_outer(cache,p,out,rows);
    double dt=now()-t0; if(dt<best_c)best_c=dt;
  }
  for(int ci=0,idx=0;ci<3;ci++){int cvec=(ci==2?8:(ci==0?4:6));
    for(int rep=0;rep<7;rep++){
      __asm__ volatile("" ::: "memory"); double t0=now();
      for(int i=0;i<R;i++)pv_key_outer(cache,p,out,rows,cvec);
      double dt=now()-t0; if(dt<best[idx])best[idx]=dt;
    } idx++;
  }
  double s=0; for(int i=0;i<rows*VALUES;i++)s+=out[i];
  printf("c-outer      : %8.4f ms/call\n",best_c/R*1e3);
  printf("key-outer cv4: %8.4f ms/call  (%+.1f%%)\n",best[0]/R*1e3,(best[0]/best_c-1)*100);
  printf("key-outer cv6: %8.4f ms/call  (%+.1f%%)\n",best[1]/R*1e3,(best[1]/best_c-1)*100);
  printf("key-outer cv8: %8.4f ms/call  (%+.1f%%)\n",best[2]/R*1e3,(best[2]/best_c-1)*100);
  printf("sink %f\n",s);
  return 0;
}
