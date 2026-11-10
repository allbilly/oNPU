#include <stdio.h>
#include <time.h>
typedef float float4 __attribute__((vector_size(16),aligned(16)));
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
volatile float sink;
int main(void){
  float4 a0={1,1,1,1},a1={2,2,2,2},a2={3,3,3,3},a3={4,4,4,4};
  float4 b0={1.0001f,1.0001f,1.0001f,1.0001f},c0={1.0002f,1.0002f,1.0002f,1.0002f};
  long N=20000000;
  for(int rep=0;rep<3;rep++){
    double t0=now();
    for(long i=0;i<N;i++){
      a0=a0+b0*c0; a1=a1+b0*c0; a2=a2+b0*c0; a3=a3+b0*c0;
      a0=a0+b0*c0; a1=a1+b0*c0; a2=a2+b0*c0; a3=a3+b0*c0;
    }
    double dt=now()-t0;
    double fma=(double)N*8;
    printf("  %d FMLA in %.3f s = %.2f FMLA/cycle @2.25GHz (%.2f GFLOP/s)\n",(int)fma,dt,fma/dt/2.25e9,fma*8/dt/1e9);
  }
  sink=a0[0]+a1[1]+a2[2]+a3[3];
  return 0;
}
