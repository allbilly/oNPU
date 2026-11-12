#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#include <math.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef float float4 __attribute__((aligned(16),ext_vector_type(4)));
int main(void){
  int total=128;
  float sc[1024]; for(int i=0;i<1024;i++)sc[i]=(float)(i%97)+1.0f;
  float sum=3.7f;
  double best=1e9;
  for(int r=0;r<20;r++){
    __asm__ volatile("" ::: "memory");
    double t0=now();
    for(int rep=0;rep<200;rep++){ for(int k=0;k<total;k++)sc[k]/=sum; }
    double dt=now()-t0; if(dt<best)best=dt;
  }
  printf("scalar-form /sum over %d keys: %.4f us per pass\n", total, best/200*1e6);
  double s=0; for(int i=0;i<total;i++)s+=sc[i];
  printf("sink %f\n",s);
  return 0;
}
