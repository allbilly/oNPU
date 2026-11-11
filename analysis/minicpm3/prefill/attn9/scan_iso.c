#include <stdio.h>
#include <stdlib.h>
#include <time.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
/* exactly the shipped scan: per q-vector, walk nope floats checking |x| <= 2^50 */
static int safe(const float *x,int count){
  for(int i=0;i<count;i++){union{float f;unsigned u;}b={.f=x[i]};if((b.u&0x7fffffffU)>0x58800000U)return 0;}
  return 1;
}
int main(void){
  const int nope=256, rowpairs=64, blocks=62;
  float *v=malloc(sizeof(float)*nope*4);   /* 4 q vectors */
  for(int i=0;i<nope*4;i++)v[i]=(float)(i%7)*0.01f;
  volatile int sink=0;
  /* per block: rowpairs * 4 calls */
  for(int r=0;r<3;r++){
    double t0=now(); long calls=0;
    for(int b=0;b<blocks;b++) for(int rp=0;rp<rowpairs;rp++) for(int q=0;q<4;q++){sink+=safe(v,q<nope?nope:nope);calls++;}
    double dt=now()-t0;
    printf("  causal-scan whole prefill: %.3f ms  (%ld calls, %.2f us/call)\n",dt*1e3,calls,dt*1e3*1e3/calls);
  }
  return 0;
}
