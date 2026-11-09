/* Standalone bit-exact + speed harness for the MiniCPM3 CPU MLA projection kernel.
 *
 * Compares the shipped `project_part` (rockchip_mla_cpu.c, 4 rows x 4 cols per
 * inner block, weight table re-read per 4-row group) against a re-tiled variant
 * (8 rows x 8 cols per block, weight table re-read per 8-row group) on the
 * production prefill shapes. Every output is compared bit-for-bit (memcmp);
 * each row/column/lane still accumulates k ascending with the same
 * `acc = acc + x*w` expression, so the results must be identical.
 *
 * Build/run (timing only when the box is idle; correctness is cheap):
 *   clang -O2 -march=native -o l1_proj l1_proj.c -lpthread
 *   ./l1_proj check
 *   taskset -c 4-7 ./l1_proj bench
 */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

typedef float MLA4 __attribute__((vector_size(16), aligned(16)));
typedef __fp16 MLAH4 __attribute__((vector_size(8), aligned(8)));
typedef int (*MLAParallel)(void (*)(void **, int, int), void **, int);
typedef struct {
  float *out;
  const float *input;
  const __fp16 *weight;
  int heads, capacity, rows, depth, columns;
} MLAProjection;

/* ------------------------------------------------------------------ shipped */
static void project_part(MLAProjection *w, int group, int groups) {
  for (int h = group; h < w->heads; h += groups)
    for (int row = 0; row < w->rows; row += 4) {
      int count = w->rows - row < 4 ? w->rows - row : 4;
      const float *x = w->input + ((size_t)h * w->capacity + row) * w->depth;
      for (int column = 0; column < w->columns; column += 4) {
        MLA4 a0 = {0, 0, 0, 0}, a1 = {0, 0, 0, 0}, a2 = {0, 0, 0, 0}, a3 = {0, 0, 0, 0};
        const __fp16 *weights = w->weight + ((size_t)h * w->columns + column) * w->depth;
        for (int k = 0; k < w->depth; k++) {
          MLA4 weight = __builtin_convertvector(*(const MLAH4 *)(weights + (size_t)k * 4), MLA4);
          float value = x[k]; a0 = a0 + (MLA4){value, value, value, value} * weight;
          if (count > 1) { value = x[w->depth + k]; a1 = a1 + (MLA4){value, value, value, value} * weight; }
          if (count > 2) { value = x[2 * w->depth + k]; a2 = a2 + (MLA4){value, value, value, value} * weight; }
          if (count > 3) { value = x[3 * w->depth + k]; a3 = a3 + (MLA4){value, value, value, value} * weight; }
        }
        float *out = w->out + ((size_t)h * w->capacity + row) * w->columns + column;
        *(MLA4 *)out = a0;
        if (count > 1) *(MLA4 *)(out + w->columns) = a1;
        if (count > 2) *(MLA4 *)(out + 2 * w->columns) = a2;
        if (count > 3) *(MLA4 *)(out + 3 * w->columns) = a3;
      }
    }
}

/* --------------------------------------------------------------- 8 rows/8 cols
 * Same per-lane scalar arithmetic and k order; the only change is that one
 * weight vector feeds eight rows and two column vectors before moving to k+1. */
static void project_part_t8c8(MLAProjection *w, int group, int groups) {
  for (int h = group; h < w->heads; h += groups) {
    const __fp16 *wt = w->weight + (size_t)h * w->columns * w->depth;
    const float *xh = w->input + (size_t)h * w->capacity * w->depth;
    for (int row = 0; row < w->rows; row += 8) {
      int count = w->rows - row < 8 ? w->rows - row : 8;
      const float *x = xh + (size_t)row * w->depth;
      for (int column = 0; column < w->columns; column += 8) {
        MLA4 a00 = {0,0,0,0}, a01 = {0,0,0,0}, a10 = {0,0,0,0}, a11 = {0,0,0,0};
        MLA4 a20 = {0,0,0,0}, a21 = {0,0,0,0}, a30 = {0,0,0,0}, a31 = {0,0,0,0};
        MLA4 a40 = {0,0,0,0}, a41 = {0,0,0,0}, a50 = {0,0,0,0}, a51 = {0,0,0,0};
        MLA4 a60 = {0,0,0,0}, a61 = {0,0,0,0}, a70 = {0,0,0,0}, a71 = {0,0,0,0};
        const __fp16 *w0 = wt + (size_t)column * w->depth;
        const __fp16 *w1 = wt + (size_t)(column + 4) * w->depth;
        for (int k = 0; k < w->depth; k++) {
          MLA4 v0 = __builtin_convertvector(*(const MLAH4 *)(w0 + (size_t)k * 4), MLA4);
          MLA4 v1 = __builtin_convertvector(*(const MLAH4 *)(w1 + (size_t)k * 4), MLA4);
          float x0 = x[k]; MLA4 b0 = {x0, x0, x0, x0};
          a00 = a00 + b0 * v0; a01 = a01 + b0 * v1;
          if (count > 1) { float x1 = x[w->depth + k]; MLA4 b1 = {x1, x1, x1, x1};
            a10 = a10 + b1 * v0; a11 = a11 + b1 * v1; }
          if (count > 2) { float x2 = x[2 * w->depth + k]; MLA4 b2 = {x2, x2, x2, x2};
            a20 = a20 + b2 * v0; a21 = a21 + b2 * v1; }
          if (count > 3) { float x3 = x[3 * w->depth + k]; MLA4 b3 = {x3, x3, x3, x3};
            a30 = a30 + b3 * v0; a31 = a31 + b3 * v1; }
          if (count > 4) { float x4 = x[4 * w->depth + k]; MLA4 b4 = {x4, x4, x4, x4};
            a40 = a40 + b4 * v0; a41 = a41 + b4 * v1; }
          if (count > 5) { float x5 = x[5 * w->depth + k]; MLA4 b5 = {x5, x5, x5, x5};
            a50 = a50 + b5 * v0; a51 = a51 + b5 * v1; }
          if (count > 6) { float x6 = x[6 * w->depth + k]; MLA4 b6 = {x6, x6, x6, x6};
            a60 = a60 + b6 * v0; a61 = a61 + b6 * v1; }
          if (count > 7) { float x7 = x[7 * w->depth + k]; MLA4 b7 = {x7, x7, x7, x7};
            a70 = a70 + b7 * v0; a71 = a71 + b7 * v1; }
        }
        float *out = w->out + ((size_t)h * w->capacity + row) * w->columns + column;
        *(MLA4 *)out = a00; *(MLA4 *)(out + 4) = a01;
        if (count > 1) { float *o1 = out + w->columns; *(MLA4 *)o1 = a10; *(MLA4 *)(o1 + 4) = a11; }
        if (count > 2) { float *o2 = out + 2 * w->columns; *(MLA4 *)o2 = a20; *(MLA4 *)(o2 + 4) = a21; }
        if (count > 3) { float *o3 = out + 3 * w->columns; *(MLA4 *)o3 = a30; *(MLA4 *)(o3 + 4) = a31; }
        if (count > 4) { float *o4 = out + 4 * w->columns; *(MLA4 *)o4 = a40; *(MLA4 *)(o4 + 4) = a41; }
        if (count > 5) { float *o5 = out + 5 * w->columns; *(MLA4 *)o5 = a50; *(MLA4 *)(o5 + 4) = a51; }
        if (count > 6) { float *o6 = out + 6 * w->columns; *(MLA4 *)o6 = a60; *(MLA4 *)(o6 + 4) = a61; }
        if (count > 7) { float *o7 = out + 7 * w->columns; *(MLA4 *)o7 = a70; *(MLA4 *)(o7 + 4) = a71; }
      }
    }
  }
}

/* ------------------------------------------------------------------- harness */
static double now_ms(void) {
  struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1e3 + ts.tv_nsec / 1e6;
}
static uint64_t rng_state = 0x243f6a8885a308d3ULL;
static uint64_t xorshift(void) { uint64_t x = rng_state; x ^= x << 13; x ^= x >> 7; x ^= x << 17; return rng_state = x; }
static float rnd_float(void) { return (float)((int64_t)(xorshift() >> 11) - (1LL << 52)) / (float)(1LL << 45); }
static __fp16 rnd_half(void) {  /* finite, moderate range */
  float v = rnd_float() * 0.25f;
  return (__fp16)v;
}

/* persistent 4-worker pool: production splits heads over 4 parked workers */
static pthread_barrier_t g_bar;
static MLAProjection *volatile g_w;
static volatile int g_which, g_stop;
volatile long g_groups = 0;
static void *pool_thread(void *arg) {
  int g = (int)(intptr_t)arg;
  for (;;) {
    pthread_barrier_wait(&g_bar);            /* work available */
    if (g_stop) return NULL;
    if (g_which) project_part_t8c8(g_w, g, 4); else project_part(g_w, g, 4);
    pthread_barrier_wait(&g_bar);            /* done */
  }
}
static void pool_start(void) {
  pthread_barrier_init(&g_bar, NULL, 5);
  for (int g = 0; g < 4; g++) { pthread_t t; pthread_create(&t, NULL, pool_thread, (void *)(intptr_t)g); pthread_detach(t); }
}
static void run_four(MLAProjection *w, int which) {
  if (which && (w->columns % 8)) which = 0;   /* mirror mla_project's fallback */
  g_w = w; g_which = which;
  pthread_barrier_wait(&g_bar);              /* release workers */
  pthread_barrier_wait(&g_bar);              /* wait for done */
}

/* production shapes: query (depth 64 -> columns 256) and value (depth 256 -> columns 64) */
static const int shapes[][5] = {
  /* heads capacity rows depth columns */
  {40, 128, 128, 64, 256},
  {40, 128, 128, 256, 64},
  {40, 128,   7, 64, 256},   /* non-multiple-of-8 row tail */
  {40, 128,   1, 64, 256},   /* decode row count */
  {40, 128, 128, 64,   8},   /* 8-col only sanity */
  {40,   1,   1, 64, 256},   /* decode query, capacity=1 */
  {40,   1,   1, 256, 64},   /* decode value, capacity=1 */
  { 4, 128, 128, 64,  68},   /* columns not a multiple of 8 -> shipped kernel fallback */
};

static int check_shape(const int *s) {
  int heads = s[0], cap = s[1], rows = s[2], depth = s[3], columns = s[4];
  size_t nin = (size_t)heads * cap * depth, nw = (size_t)heads * columns * depth, nout = (size_t)heads * cap * columns;
  float *in = aligned_alloc(64, nin * 4), *o1 = aligned_alloc(64, nout * 4), *o2 = aligned_alloc(64, nout * 4);
  __fp16 *wt = aligned_alloc(64, nw * 2);
  for (size_t i = 0; i < nin; i++) in[i] = rnd_float();
  for (size_t i = 0; i < nw; i++) wt[i] = rnd_half();
  memset(o1, 0xA5, nout * 4); memset(o2, 0xA5, nout * 4);  /* poison: catch unwritten rows */
  MLAProjection w = {o1, in, wt, heads, cap, rows, depth, columns};
  run_four(&w, 0);
  w.out = o2; run_four(&w, 1);
  int bad = 0;
  size_t nbad = 0;
  for (size_t i = 0; i < (size_t)heads * rows * columns; i++) {
    size_t h = i / ((size_t)rows * columns), r = (i / columns) % rows, c = i % columns;
    size_t j = (h * cap + r) * columns + c;
    if (memcmp(&o1[j], &o2[j], 4)) { if (bad++ < 5) fprintf(stderr, "  mismatch h=%zu r=%zu c=%zu: %a vs %a\n", h, r, c, o1[j], o2[j]); nbad++; }
    if (o2[j] != o2[j]) nbad++;
  }
  printf("shape h=%d cap=%d rows=%d depth=%d cols=%d: %s (%zu mismatches)\n",
         heads, cap, rows, depth, columns, nbad ? "MISMATCH" : "bit-exact", nbad);
  free(in); free(o1); free(o2); free(wt);
  return nbad == 0;
}

static double bench_shape(const int *s, int which, int iters) {
  int heads = s[0], cap = s[1], rows = s[2], depth = s[3], columns = s[4];
  size_t nin = (size_t)heads * cap * depth, nw = (size_t)heads * columns * depth, nout = (size_t)heads * cap * columns;
  float *in = aligned_alloc(64, nin * 4), *o = aligned_alloc(64, nout * 4);
  __fp16 *wt = aligned_alloc(64, nw * 2);
  for (size_t i = 0; i < nin; i++) in[i] = rnd_float();
  for (size_t i = 0; i < nw; i++) wt[i] = rnd_half();
  MLAProjection w = {o, in, wt, heads, cap, rows, depth, columns};
  for (int k = 0; k < 3; k++) run_four(&w, which);
  double best = 1e9;
  for (int it = 0; it < iters; it++) {
    double t = now_ms(); run_four(&w, which); double d = now_ms() - t;
    __asm__ __volatile__("" ::: "memory");  /* keep the call in the loop */
    if (d < best) best = d;
  }
  volatile float sink = o[0]; (void)sink;
  free(in); free(o); free(wt);
  return best;
}

int main(int argc, char **argv) {
  int mode = argc > 1 ? (strcmp(argv[1], "bench") == 0) : 0;
  int ok = 1;
  pool_start();
  for (size_t i = 0; i < sizeof(shapes) / sizeof(shapes[0]); i++) ok &= check_shape(shapes[i]);
  if (!ok) { printf("BIT-EXACT CHECK FAILED\n"); return 1; }
  printf("ALL BIT-EXACT\n");
  if (mode) {
    for (size_t i = 0; i < 2; i++) {  /* the two production GEMMs */
      double old_ms = bench_shape(shapes[i], 0, 5), new_ms = bench_shape(shapes[i], 1, 5);
      printf("prefill shape[%zu] old %.3f ms  new %.3f ms  delta %.1f%%   prefill(62x2 calls): %.1f -> %.1f ms\n",
             i, old_ms, new_ms, (new_ms / old_ms - 1) * 100, 62 * old_ms, 62 * new_ms);
    }
    double d_old = 0, d_new = 0;
    for (size_t i = 5; i < 7; i++) d_old += bench_shape(shapes[i], 0, 200), d_new += bench_shape(shapes[i], 1, 200);
    /* d_old/d_new are the sum of ONE query call + ONE value call (per-call ms).
       Per decode token each projection type runs 62 times. */
    printf("decode query+value pair: old %.3f ms  new %.3f ms  delta %.1f%%  -> per token (x62): old %.2f ms new %.2f ms\n",
           d_old, d_new, (d_new / d_old - 1) * 100, 62 * d_old, 62 * d_new);
    printf("worker group executions total: %ld (expected >= %d)\n", g_groups, 400*2 + 3*2);
  }
  return 0;
}
