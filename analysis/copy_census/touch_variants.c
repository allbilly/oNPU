/* Which read-only warm-up ("touch") loop warms NPU-written buffers fastest?
 * Compares, after evicting the source from cache (the replay's FROM_DEVICE sync
 * invalidates it), a few loop shapes against the plain memcpy that is emitted today.
 * All CPU-only, no NPU. Inputs: /tmp/mc2_bin. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>

static double now_s(void) { struct timespec ts; clock_gettime(CLOCK_MONOTONIC,&ts); return ts.tv_sec+ts.tv_nsec*1e-9; }
#define SZ (32u*1024*1024)
static unsigned char *src,*dst,*evict,*evict_dst;

/* 1 byte per 64B line, one accumulator (what the bench below calls "byte64") */
static void touch_byte64(void *s,size_t n,void *out) {
  volatile unsigned long acc=0; const unsigned char *p=s;
  for (size_t i=0;i<n;i+=64) acc+=p[i];
  *(volatile unsigned long*)out=acc;
}
/* 4 x 16B vector loads per line, 4 accumulators */
typedef unsigned int u4 __attribute__((aligned(16),ext_vector_type(4)));
static void touch_vec4(void *s,size_t n,void *out) {
  const u4 *p=s; u4 a={0,0,0,0},b={0,0,0,0},c={0,0,0,0},d={0,0,0,0};
  size_t lines=n/64;
  for (size_t i=0;i<lines;i++) { a+=p[4*i]; b+=p[4*i+1]; c+=p[4*i+2]; d+=p[4*i+3]; }
  u4 r=a+b+c+d; *(volatile unsigned*)out=r[0];
}
/* 16B per line, stride 64 (one vector load per line) */
static void touch_vec1(void *s,size_t n,void *out) {
  const u4 *p=s; u4 a={0,0,0,0};
  for (size_t i=0;i<n/64;i++) a+=p[4*i];
  *(volatile unsigned*)out=a[0];
}
/* 64B per 64B using two 32B (non-portable): skip */
static void do_memcpy(void *s,size_t n,void *d) { memcpy(d,s,n); }

static double bench(void (*fn)(void*,size_t,void*), size_t n, int reps) {
  double best=1e9;
  for (int r=0;r<reps;r++) {
    memcpy(evict_dst,evict,SZ);
    double t0=now_s(); fn(src,n,dst); double dt=now_s()-t0;
    if (dt<best) best=dt;
  }
  return best;
}
static double bench_copy(size_t n,int reps) {
  double best=1e9;
  for (int r=0;r<reps;r++) { memcpy(evict_dst,evict,SZ); double t0=now_s(); memcpy(dst,src,n); double dt=now_s()-t0; if(dt<best)best=dt; }
  return best;
}

int main(void) {
  posix_memalign((void**)&src,4096,SZ); posix_memalign((void**)&dst,4096,SZ);
  posix_memalign((void**)&evict,4096,SZ); posix_memalign((void**)&evict_dst,4096,SZ);
  memset(src,1,SZ); memset(evict,3,SZ);
  size_t sizes[]={4608*4,4096*4,24576*4,2816*4,3*4096*4,1536*4,15872*4};
  const char *names[]={"qkv18k","attn16k","ffn98k","ffntail11k","down49k","downtail6k","head62k"};
  printf("%-11s %8s %10s %10s %10s %10s\n","size","bytes","memcpy","byte64","vec1/line","vec4/line");
  for (size_t i=0;i<sizeof(sizes)/sizeof(sizes[0]);i++) {
    size_t n=sizes[i]; int reps=300;
    double c=bench_copy(n,reps), b=bench(touch_byte64,n,reps), v1=bench(touch_vec1,n,reps), v4=bench(touch_vec4,n,reps);
    printf("%-11s %8zu %6.2f GB/s %6.2f GB/s %6.2f GB/s %6.2f GB/s\n",names[i],n,
           n/c/1e9,n/b/1e9,n/v1/1e9,n/v4/1e9);
  }
  return 0;
}
