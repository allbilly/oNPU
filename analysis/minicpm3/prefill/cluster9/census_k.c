#include <stdio.h>
#include "kpair_only.c"
int main(int argc,char**argv){
  MLAProjection w; w.heads=40; w.capacity=128; w.rows=128; w.depth=argc>1?atoi(argv[1]):256; w.columns=argc>2?atoi(argv[2]):64;
  size_t nw=(size_t)w.heads*w.columns*w.depth, nin=(size_t)w.heads*w.capacity*w.depth, nout=(size_t)w.heads*w.capacity*w.columns;
  __fp16 *wt=malloc(nw*2+64); float *in=malloc(nin*4+64), *o=malloc(nout*4+64);
  for(size_t i=0;i<nw;i++)wt[i]=(__fp16)0.0011f;
  for(size_t i=0;i<nin;i++)in[i]=0.0022f;
  w.weight=wt; w.input=in; w.out=o;
  project_kpair_one(&w,0,1);
  printf("done %f\n",(double)o[0]);
  free(wt);free(in);free(o); return 0;
}
