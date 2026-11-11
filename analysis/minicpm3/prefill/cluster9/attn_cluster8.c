/* 8-worker cross-cluster attention driver: 4 A76 + 4 A55 workers sharing a work queue.
   Work unit = one (blk,row-pair) tile from the rows2 kernel's own loop nest; each tile
   is computed entirely by ONE worker with the shipped per-tile code => bit-identical. */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <sched.h>
#include <stdatomic.h>
#include <stdint.h>
#include <time.h>
#include "/home/orangepi/tg-exp-be-clean/tinygrad/llm/kernels/rockchip_mla_attention.c"

typedef struct_tasks {
