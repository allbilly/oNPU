#include <stdio.h>
#include <stdlib.h>
#include <time.h>
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}
typedef float M4 __attribute__((aligned(16),ext_vector_type(4)));
int main(void){
  size_t n=40UL*128*256;
  float*buf=aligned_alloc(64,n*4);
  for(size_t i=0;i<n;i++)buf[i]=(float)i;
  double best=1e9;
  for(int r=0;r<15;r++){
    __asm__ volatile("" ::: "memory");
    double t0=now();
    /* exactly the shipped form: a plain scalar loop the compiler may or may not memset */
    for(unsigned long i=0;i<n;i++)buf[i]=0;
    __asm__ volatile("" ::: "memory");
    double dt=now()-t0; if(dt<best)best=dt;
  }
  /* consume so it cannot be elided */
  double s=0; for(size_t i=0;i<n;i+=512)s+=buf[i];
  printf("shipped-form zero over %.2f MB: %.4f ms/call => %.1f ms/prefill (62 calls), %.1f GB/s\n",
         n*4/1e6, best*1e3, best*1e3*62, (n*4/1e9)/best);
  printf("sink %f\n",s);
  return 0;
}
