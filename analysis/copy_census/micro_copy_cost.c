/* CPU-only microbenchmark of the two components of a replay COPY (no NPU).
 *
 * Measures, for the real decode copy size mix:
 *   memcpy_cached : memcpy(dst,src,n) with src hot in L1/L2  (upper bound rate)
 *   memcpy_dram   : memcpy(dst,src,n) after evicting src from cache with a
 *                   32 MB sweep -> models the real NPU->CPU download (the NPU
 *                   wrote the source, so the CPU lines are invalid after civac)
 *   read_dram     : sum of bytes in src after the same eviction -> what the CPU
 *                   consumer would pay if we BORROW the NPU mapping instead of
 *                   copying (uncached-after-invalidate streaming read)
 *   civac         : dc civac over n bytes (the native FROM_DEVICE sync)
 *   cvac          : dc cvac over n bytes (the native TO_DEVICE sync on uploads)
 *
 * Answers: is a COPY's 4.85 us really memcpy (=> borrow saves it), or is it the
 * cache maintenance + fixed cost?
 * build: clang -O2 -o /tmp/mc micro_copy_cost.c
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <time.h>

static double now_s(void) {
  struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec + ts.tv_nsec * 1e-9;
}
static uint64_t ctr_el0(void) { uint64_t v; __asm__ volatile("mrs %0, ctr_el0" : "=r"(v)); return v; }
static void civac(void *p, size_t n) {
  uintptr_t line = 4u << ((ctr_el0() >> 16) & 15u), s = (uintptr_t)p & ~(line-1), e = (uintptr_t)p + n;
  for (uintptr_t q = s; q < e; q += line) __asm__ volatile("dc civac, %0" :: "r"(q) : "memory");
  __asm__ volatile("dsb sy" ::: "memory");
}
static void cvac(void *p, size_t n) {
  uintptr_t line = 4u << ((ctr_el0() >> 16) & 15u), s = (uintptr_t)p & ~(line-1), e = (uintptr_t)p + n;
  for (uintptr_t q = s; q < e; q += line) __asm__ volatile("dc cvac, %0" :: "r"(q) : "memory");
  __asm__ volatile("dsb sy" ::: "memory");
}

#define SZ 32u*1024*1024
static unsigned char *src, *dst, *evict, *evict_dst;

static double bench(void (*fn)(const void*, void*, size_t), size_t n, int reps, int evict_src) {
  double best = 1e9;
  for (int r = 0; r < reps; r++) {
    if (evict_src) memcpy(evict_dst, evict, SZ);   /* 32 MB sweep evicts src */
    double t0 = now_s();
    fn(src, dst, n);
    double dt = now_s() - t0;
    if (dt < best) best = dt;
  }
  return best;
}
static void do_memcpy(const void *s, void *d, size_t n) { memcpy(d, s, n); }
static void do_borrow(const void *s, void *d, size_t n) {
  const unsigned char *p = (const unsigned char*)s; unsigned long acc = 0;
  for (size_t i = 0; i < n; i += 64) acc += p[i];
  *(volatile unsigned long*)d = acc;
}
static void do_civac(const void *s, void *d, size_t n) { civac((void*)s, n); (void)d; }
static void do_cvac(const void *s, void *d, size_t n) { cvac((void*)s, n); (void)d; }

int main(void) {
  posix_memalign((void**)&src, 4096, SZ); posix_memalign((void**)&dst, 4096, SZ);
  posix_memalign((void**)&evict, 4096, SZ); posix_memalign((void**)&evict_dst, 4096, SZ);
  memset(src, 1, SZ); memset(dst, 2, SZ); memset(evict, 3, SZ);
  size_t sizes[] = {4096*4, 4096*4, 24576*4, 2816*4, 3*4096*4, 1536*4, 15872*4, 27392*4, 1024*1024};
  const char *names[] = {"qkv16k","attn16k","ffn98k","ffn11k","down49k","down6k","head62k","ffn109k","1MB"};
  printf("%-9s %8s %11s %11s %11s %11s %11s\n","name","bytes","mmap_cache","mmap_dram","borrow_dram","civac","cvac");
  printf("%-9s %8s %11s %11s %11s %11s %11s\n","","","us (GB/s)","us (GB/s)","us (GB/s)","us","us");
  for (size_t i = 0; i < sizeof(sizes)/sizeof(sizes[0]); i++) {
    size_t n = sizes[i];
    int reps = (n >= 1024u*1024u) ? 40 : 400;
    double c  = bench(do_memcpy, n, reps, 0);
    double d  = bench(do_memcpy, n, reps, 1);
    double br = bench(do_borrow, n, reps, 1);
    double ci = bench(do_civac,  n, reps, 0);
    double cv = bench(do_cvac,   n, reps, 0);
    printf("%-9s %8zu %6.2f(%5.1f) %6.2f(%5.1f) %6.2f(%5.1f) %11.2f %11.2f\n",
           names[i], n,
           c*1e6, n/c/1e9, d*1e6, n/d/1e9, br*1e6, n/br/1e9, ci*1e6, cv*1e6);
  }
  /* weighted per-token totals with the decode census sizes:
     downloads: 28*(16k+16k+98k+11k+49k+6k) + 2*98k(24576*4) + 62k
     note the 16k entries: qkv=4608*4=18432 and attn=4096*4=16384; use 16384 both to stay conservative */
  size_t dl = 28*(size_t)(4608*4 + 4096*4 + 24576*4 + 2816*4 + 3*4096*4 + 1536*4) + 2*24576*4 + 15872*4;
  printf("\ndownload bytes/token = %.3f MB\n", dl/1048576.0);
  return 0;
}
