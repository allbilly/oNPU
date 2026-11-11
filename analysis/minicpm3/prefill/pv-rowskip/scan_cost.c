/* Measure the pure cost of the zero-tail scan that mla_pv_row2x2 runs before its key loops. */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
typedef float M4 __attribute__((vector_size(16),aligned(1)));
static double now_ms(void){struct timespec ts;clock_gettime(CLOCK_MONOTONIC,&ts);return ts.tv_sec*1e3+ts.tv_nsec/1e6;}
static float *probs; static long TOTAL;
static int scan_row(long row,int total){ /* exactly the shipped scan for row `row` */
  int candidate=(int)row+1,zero_tail=1;
  for(int key=candidate;key<total&&zero_tail;key++) if(probs[key]!=0.0f) zero_tail=0;
  return zero_tail?candidate:total;
}
int main(void){
  const int rows=128,total=512;
  probs=malloc(sizeof(float)*total);
  for(int i=0;i<total;i++)probs[i]=1.0f;
  long acc=0;
  double best=1e9;
  for(int r=0;r<7;r++){
    double t=now_ms(); acc=0;
    for(int row=0;row<rows;row++) acc+=scan_row(row,total);
    double d=now_ms()-t; if(d<best)best=d;
  }
  printf("scan cost per whole call (128 rows, 512 keys): %.4f ms  (acc=%ld)\n",best,acc);
  printf("per prefill (62 calls): %.1f ms\n",best*62);
  return 0;
}
