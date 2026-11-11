/* CPU-only harness: shipped CPU MLA projection kernels vs candidate re-tilings.
   Compiles with the same flags the tinygrad ClangCompiler uses and drives the
   real kernels through a 4-thread worker pool, like AttentionPool does.
   Usage: ./proj_bench bench|check  (env FREE_CPUS=4-7 to pin) */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <pthread.h>
#include <time.h>
#include <math.h>

typedef float MLA4 __attribute__((vector_size(16),aligned(16)));
typedef __fp16 MLAH4 __attribute__((vector_size(8),aligned(8)));
typedef int (*MLAParallel)(void (*)(void**,int,int),void**,int);
typedef struct {
  float *out;
  const float *input;
  const __fp16 *weight;
  int heads,capacity,rows,depth,columns;
  int transposed;
} MLAProjection;

static size_t mla_out_offset(const MLAProjection *w,int head,int row,int column) {
  return w->transposed ? ((size_t)row*w->heads+head)*w->columns+column
                       : ((size_t)head*w->capacity+row)*w->columns+column;
}
#define MLA_ROW_STRIDE(w) ((w)->transposed ? (size_t)(w)->heads*(w)->columns : (size_t)(w)->columns)

/* ---------------- shipped 4x4 ---------------- */
static void project_part(MLAProjection *w,int group,int groups) {
  for(int h=group;h<w->heads;h+=groups)for(int row=0;row<w->rows;row+=4) {
    int count=w->rows-row<4?w->rows-row:4;
    const float *x=w->input+((size_t)h*w->capacity+row)*w->depth;
    for(int column=0;column<w->columns;column+=4) {
      MLA4 a0={0,0,0,0},a1={0,0,0,0},a2={0,0,0,0},a3={0,0,0,0};
      const __fp16 *weights=w->weight+((size_t)h*w->columns+column)*w->depth;
      for(int k=0;k<w->depth;k++) {
        MLA4 weight=__builtin_convertvector(*(const MLAH4*)(weights+(size_t)k*4),MLA4);
        float value=x[k];a0=a0+(MLA4){value,value,value,value}*weight;
        if(count>1){value=x[w->depth+k];a1=a1+(MLA4){value,value,value,value}*weight;}
        if(count>2){value=x[2*w->depth+k];a2=a2+(MLA4){value,value,value,value}*weight;}
        if(count>3){value=x[3*w->depth+k];a3=a3+(MLA4){value,value,value,value}*weight;}
      }
      float *out=w->out+mla_out_offset(w,h,row,column);
      *(MLA4*)out=a0;
      if(count>1)*(MLA4*)(out+MLA_ROW_STRIDE(w))=a1;
      if(count>2)*(MLA4*)(out+2*MLA_ROW_STRIDE(w))=a2;
      if(count>3)*(MLA4*)(out+3*MLA_ROW_STRIDE(w))=a3;
    }
  }
}

/* ---------------- shipped blocked 8x8 (ONPU_MLA_PROJ_BLOCKED) ---------------- */
static void project_part_blocked(MLAProjection *w,int group,int groups) {
  for(int h=group;h<w->heads;h+=groups) {
    const __fp16 *wt=w->weight+(size_t)h*w->columns*w->depth;
    const float *xh=w->input+(size_t)h*w->capacity*w->depth;
    for(int row=0;row<w->rows;row+=8) {
      int count=w->rows-row<8?w->rows-row:8;
      const float *x=xh+(size_t)row*w->depth;
      for(int column=0;column<w->columns;column+=8) {
        MLA4 a00={0,0,0,0},a01={0,0,0,0},a10={0,0,0,0},a11={0,0,0,0};
        MLA4 a20={0,0,0,0},a21={0,0,0,0},a30={0,0,0,0},a31={0,0,0,0};
        MLA4 a40={0,0,0,0},a41={0,0,0,0},a50={0,0,0,0},a51={0,0,0,0};
        MLA4 a60={0,0,0,0},a61={0,0,0,0},a70={0,0,0,0},a71={0,0,0,0};
        const __fp16 *w0=wt+(size_t)column*w->depth,*w1=wt+(size_t)(column+4)*w->depth;
        for(int k=0;k<w->depth;k++) {
          MLA4 v0=__builtin_convertvector(*(const MLAH4*)(w0+(size_t)k*4),MLA4);
          MLA4 v1=__builtin_convertvector(*(const MLAH4*)(w1+(size_t)k*4),MLA4);
          float x0=x[k];MLA4 b0={x0,x0,x0,x0};
          a00=a00+b0*v0;a01=a01+b0*v1;
          if(count>1){float x1=x[w->depth+k];MLA4 b1={x1,x1,x1,x1};a10=a10+b1*v0;a11=a11+b1*v1;}
          if(count>2){float x2=x[2*w->depth+k];MLA4 b2={x2,x2,x2,x2};a20=a20+b2*v0;a21=a21+b2*v1;}
          if(count>3){float x3=x[3*w->depth+k];MLA4 b3={x3,x3,x3,x3};a30=a30+b3*v0;a31=a31+b3*v1;}
          if(count>4){float x4=x[4*w->depth+k];MLA4 b4={x4,x4,x4,x4};a40=a40+b4*v0;a41=a41+b4*v1;}
          if(count>5){float x5=x[5*w->depth+k];MLA4 b5={x5,x5,x5,x5};a50=a50+b5*v0;a51=a51+b5*v1;}
          if(count>6){float x6=x[6*w->depth+k];MLA4 b6={x6,x6,x6,x6};a60=a60+b6*v0;a61=a61+b6*v1;}
          if(count>7){float x7=x[7*w->depth+k];MLA4 b7={x7,x7,x7,x7};a70=a70+b7*v0;a71=a71+b7*v1;}
        }
        float *out=w->out+mla_out_offset(w,h,row,column);
        *(MLA4*)out=a00;*(MLA4*)(out+4)=a01;
        if(count>1){float *o=out+MLA_ROW_STRIDE(w);*(MLA4*)o=a10;*(MLA4*)(o+4)=a11;}
        if(count>2){float *o=out+2*MLA_ROW_STRIDE(w);*(MLA4*)o=a20;*(MLA4*)(o+4)=a21;}
        if(count>3){float *o=out+3*MLA_ROW_STRIDE(w);*(MLA4*)o=a30;*(MLA4*)(o+4)=a31;}
        if(count>4){float *o=out+4*MLA_ROW_STRIDE(w);*(MLA4*)o=a40;*(MLA4*)(o+4)=a41;}
        if(count>5){float *o=out+5*MLA_ROW_STRIDE(w);*(MLA4*)o=a50;*(MLA4*)(o+4)=a51;}
        if(count>6){float *o=out+6*MLA_ROW_STRIDE(w);*(MLA4*)o=a60;*(MLA4*)(o+4)=a61;}
        if(count>7){float *o=out+7*MLA_ROW_STRIDE(w);*(MLA4*)o=a70;*(MLA4*)(o+4)=a71;}
      }
    }
  }
}

/* ---------------- candidate: specialised full 8-row block, no in-loop branches,
   ld1r-style single-instruction broadcast loads. The arithmetic expression and
   the k-ascending order are identical to project_part_blocked. ---------------- */
static void project_part_blocked8(MLAProjection *w,int group,int groups) {
  const int depth=w->depth,columns=w->columns,rs=MLA_ROW_STRIDE(w);
  for(int h=group;h<w->heads;h+=groups) {
    const __fp16 *wt=w->weight+(size_t)h*columns*depth;
    const float *xh=w->input+(size_t)h*w->capacity*depth;
    int row=0;
    for(;row+8<=w->rows;row+=8) {
      const float *x0=xh+(size_t)row*depth,*x1=x0+depth,*x2=x1+depth,*x3=x2+depth;
      const float *x4=x3+depth,*x5=x4+depth,*x6=x5+depth,*x7=x6+depth;
      for(int column=0;column<columns;column+=8) {
        MLA4 a00={0,0,0,0},a01={0,0,0,0},a10={0,0,0,0},a11={0,0,0,0};
        MLA4 a20={0,0,0,0},a21={0,0,0,0},a30={0,0,0,0},a31={0,0,0,0};
        MLA4 a40={0,0,0,0},a41={0,0,0,0},a50={0,0,0,0},a51={0,0,0,0};
        MLA4 a60={0,0,0,0},a61={0,0,0,0},a70={0,0,0,0},a71={0,0,0,0};
        const __fp16 *w0=wt+(size_t)column*depth,*w1=wt+(size_t)(column+4)*depth;
        for(int k=0;k<depth;k++) {
          MLA4 v0=__builtin_convertvector(*(const MLAH4*)(w0+(size_t)k*4),MLA4);
          MLA4 v1=__builtin_convertvector(*(const MLAH4*)(w1+(size_t)k*4),MLA4);
          MLA4 b;
          b=(MLA4){x0[k],x0[k],x0[k],x0[k]};a00=a00+b*v0;a01=a01+b*v1;
          b=(MLA4){x1[k],x1[k],x1[k],x1[k]};a10=a10+b*v0;a11=a11+b*v1;
          b=(MLA4){x2[k],x2[k],x2[k],x2[k]};a20=a20+b*v0;a21=a21+b*v1;
          b=(MLA4){x3[k],x3[k],x3[k],x3[k]};a30=a30+b*v0;a31=a31+b*v1;
          b=(MLA4){x4[k],x4[k],x4[k],x4[k]};a40=a40+b*v0;a41=a41+b*v1;
          b=(MLA4){x5[k],x5[k],x5[k],x5[k]};a50=a50+b*v0;a51=a51+b*v1;
          b=(MLA4){x6[k],x6[k],x6[k],x6[k]};a60=a60+b*v0;a61=a61+b*v1;
          b=(MLA4){x7[k],x7[k],x7[k],x7[k]};a70=a70+b*v0;a71=a71+b*v1;
        }
        float *out=w->out+mla_out_offset(w,h,row,column);
        *(MLA4*)out=a00;*(MLA4*)(out+4)=a01;
        {float *o=out+rs;*(MLA4*)o=a10;*(MLA4*)(o+4)=a11;}
        {float *o=out+2*rs;*(MLA4*)o=a20;*(MLA4*)(o+4)=a21;}
        {float *o=out+3*rs;*(MLA4*)o=a30;*(MLA4*)(o+4)=a31;}
        {float *o=out+4*rs;*(MLA4*)o=a40;*(MLA4*)(o+4)=a41;}
        {float *o=out+5*rs;*(MLA4*)o=a50;*(MLA4*)(o+4)=a51;}
        {float *o=out+6*rs;*(MLA4*)o=a60;*(MLA4*)(o+4)=a61;}
        {float *o=out+7*rs;*(MLA4*)o=a70;*(MLA4*)(o+4)=a71;}
      }
    }
    if(row<w->rows) project_part_blocked(w,group,groups); /* row tail: shipped kernel */
  }
}


/* ---------------- candidate B2: full 8-row block specialised, row pointers
   precomputed independently so the k loop is 8 indexed loads + 2 weight
   loads + 2 cvt + 16 element-form FMAs (no in-loop count branches). ---------- */
static void project_row_tail(MLAProjection *w,int h,int row0) {
  for(int row=row0;row<w->rows;row+=4) {
    int count=w->rows-row<4?w->rows-row:4;
    const float *x=w->input+((size_t)h*w->capacity+row)*w->depth;
    for(int column=0;column<w->columns;column+=4) {
      MLA4 a0={0,0,0,0},a1={0,0,0,0},a2={0,0,0,0},a3={0,0,0,0};
      const __fp16 *weights=w->weight+((size_t)h*w->columns+column)*w->depth;
      for(int k=0;k<w->depth;k++) {
        MLA4 weight=__builtin_convertvector(*(const MLAH4*)(weights+(size_t)k*4),MLA4);
        float value=x[k];a0=a0+(MLA4){value,value,value,value}*weight;
        if(count>1){value=x[w->depth+k];a1=a1+(MLA4){value,value,value,value}*weight;}
        if(count>2){value=x[2*w->depth+k];a2=a2+(MLA4){value,value,value,value}*weight;}
        if(count>3){value=x[3*w->depth+k];a3=a3+(MLA4){value,value,value,value}*weight;}
      }
      float *out=w->out+mla_out_offset(w,h,row,column);
      *(MLA4*)out=a0;
      if(count>1)*(MLA4*)(out+MLA_ROW_STRIDE(w))=a1;
      if(count>2)*(MLA4*)(out+2*MLA_ROW_STRIDE(w))=a2;
      if(count>3)*(MLA4*)(out+3*MLA_ROW_STRIDE(w))=a3;
    }
  }
}
static void project_part_blocked8b(MLAProjection *w,int group,int groups) {
  const int depth=w->depth,columns=w->columns;
  const size_t rs=MLA_ROW_STRIDE(w);
  const int full=w->rows&~7;
  for(int h=group;h<w->heads;h+=groups) {
    const __fp16 *wt=w->weight+(size_t)h*columns*depth;
    const float *xh=w->input+(size_t)h*w->capacity*depth;
    for(int row=0;row<full;row+=8) {
      const float *x=xh+(size_t)row*depth;
      const float *p0=x,*p1=x+(size_t)depth,*p2=x+(size_t)2*depth,*p3=x+(size_t)3*depth;
      const float *p4=x+(size_t)4*depth,*p5=x+(size_t)5*depth,*p6=x+(size_t)6*depth,*p7=x+(size_t)7*depth;
      for(int column=0;column<columns;column+=8) {
        MLA4 a00={0,0,0,0},a01={0,0,0,0},a10={0,0,0,0},a11={0,0,0,0};
        MLA4 a20={0,0,0,0},a21={0,0,0,0},a30={0,0,0,0},a31={0,0,0,0};
        MLA4 a40={0,0,0,0},a41={0,0,0,0},a50={0,0,0,0},a51={0,0,0,0};
        MLA4 a60={0,0,0,0},a61={0,0,0,0},a70={0,0,0,0},a71={0,0,0,0};
        const __fp16 *w0=wt+(size_t)column*depth,*w1=wt+(size_t)(column+4)*depth;
        for(int k=0;k<depth;k++) {
          MLA4 v0=__builtin_convertvector(*(const MLAH4*)(w0+(size_t)k*4),MLA4);
          MLA4 v1=__builtin_convertvector(*(const MLAH4*)(w1+(size_t)k*4),MLA4);
          MLA4 b;
          b=(MLA4){p0[k],p0[k],p0[k],p0[k]};a00=a00+b*v0;a01=a01+b*v1;
          b=(MLA4){p1[k],p1[k],p1[k],p1[k]};a10=a10+b*v0;a11=a11+b*v1;
          b=(MLA4){p2[k],p2[k],p2[k],p2[k]};a20=a20+b*v0;a21=a21+b*v1;
          b=(MLA4){p3[k],p3[k],p3[k],p3[k]};a30=a30+b*v0;a31=a31+b*v1;
          b=(MLA4){p4[k],p4[k],p4[k],p4[k]};a40=a40+b*v0;a41=a41+b*v1;
          b=(MLA4){p5[k],p5[k],p5[k],p5[k]};a50=a50+b*v0;a51=a51+b*v1;
          b=(MLA4){p6[k],p6[k],p6[k],p6[k]};a60=a60+b*v0;a61=a61+b*v1;
          b=(MLA4){p7[k],p7[k],p7[k],p7[k]};a70=a70+b*v0;a71=a71+b*v1;
        }
        float *out=w->out+mla_out_offset(w,h,row,column);
        *(MLA4*)out=a00;*(MLA4*)(out+4)=a01;
        {float *o=out+rs;*(MLA4*)o=a10;*(MLA4*)(o+4)=a11;}
        {float *o=out+2*rs;*(MLA4*)o=a20;*(MLA4*)(o+4)=a21;}
        {float *o=out+3*rs;*(MLA4*)o=a30;*(MLA4*)(o+4)=a31;}
        {float *o=out+4*rs;*(MLA4*)o=a40;*(MLA4*)(o+4)=a41;}
        {float *o=out+5*rs;*(MLA4*)o=a50;*(MLA4*)(o+4)=a51;}
        {float *o=out+6*rs;*(MLA4*)o=a60;*(MLA4*)(o+4)=a61;}
        {float *o=out+7*rs;*(MLA4*)o=a70;*(MLA4*)(o+4)=a71;}
      }
    }
    if(w->rows>full) project_row_tail(w,h,full);
  }
}

/* ---------------- 4 worker threads (models AttentionPool.prefill) ---------------- */
static int active_workers=4;
static pthread_mutex_t mtx=PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t cv=PTHREAD_COND_INITIALIZER;
static unsigned gen=0;
static int ack=0,stop=0;
static void (*cur_fn)(void**,int,int)=0;
static void *cur_args=0;
static void *worker(void *arg) {
  long me=(long)arg;
  unsigned seen=0;
  for(;;) {
    pthread_mutex_lock(&mtx);
    while(gen==seen&&!stop)pthread_cond_wait(&cv,&mtx);
    if(stop){pthread_mutex_unlock(&mtx);return 0;}
    seen=gen;
    pthread_mutex_unlock(&mtx);
    cur_fn(cur_args,(int)me,active_workers);
    pthread_mutex_lock(&mtx);
    ack++;
    pthread_cond_broadcast(&cv);
    pthread_mutex_unlock(&mtx);
  }
}
static int pool_parallel(void (*fn)(void**,int,int),void **args,int unused) {
  (void)unused;
  pthread_mutex_lock(&mtx);
  cur_fn=fn;cur_args=args[0];
  gen++;ack=0;
  pthread_cond_broadcast(&cv);
  while(ack<active_workers)pthread_cond_wait(&cv,&mtx);
  pthread_mutex_unlock(&mtx);
  return 0;
}
static double now(void){struct timespec t;clock_gettime(CLOCK_MONOTONIC,&t);return t.tv_sec+1e-9*t.tv_nsec;}

static __fp16 *mkweight(size_t n,int seed){__fp16 *w=malloc(n*2);srand(seed);for(size_t i=0;i<n;i++)w[i]=(__fp16)((rand()/(double)RAND_MAX-0.5)*0.06);return w;}
static float *mkinput(size_t n,int seed){float *x=malloc(n*4);srand(seed);for(size_t i=0;i<n;i++)x[i]=(float)((rand()/(double)RAND_MAX-0.5)*2.0);return x;}
static uint32_t *snap(const float *p,size_t n){uint32_t *b=malloc(n*4);memcpy(b,p,n*4);return b;}

static double bench(void (*part)(MLAProjection*,int,int),MLAProjection *w,int iters,int nthreads) {
  void *args[4]={w,0,0,0};
  /* warm */
  for(int t=0;t<nthreads;t++)part(w,t,nthreads);
  double best=1e9;
  for(int r=0;r<5;r++){
    double t0=now();
    for(int i=0;i<iters;i++)pool_parallel((void(*)(void**,int,int))part,args,0);
    double dt=(now()-t0)/iters*1e3;
    if(dt<best)best=dt;
  }
  return best;
}

int main(int argc,char **argv){
  int do_check = argc>1 && !strcmp(argv[1],"check");
  struct { int heads,capacity,rows,depth,columns; const char *name; } cfgs[] = {
    {40,128,128,64,256,"query (40,128,64->256)"},
    {40,128,128,256,64,"value (40,128,256->64)"},
    {40,128,128,64,256,"query tail rows=125"},
    {40,1,1,64,256,"query decode cap=1"},
  };
  pthread_t th[4];
  for(long i=0;i<4;i++)pthread_create(&th[i],0,worker,(void*)i);

  for(unsigned c=0;c<sizeof(cfgs)/sizeof(cfgs[0]);c++) {
    int heads=cfgs[c].heads,cap=cfgs[c].capacity,rows=cfgs[c].rows,depth=cfgs[c].depth,columns=cfgs[c].columns;
    if(c==2)rows=125;
    size_t wn=(size_t)heads*columns*depth, xn=(size_t)heads*cap*depth, yn=(size_t)heads*cap*columns;
    __fp16 *wt=mkweight(wn,c+1);
    float *x=mkinput(xn,c+7);
    float *o1=calloc(yn,4),*o2=calloc(yn,4),*o3=calloc(yn,4),*o4=calloc(yn,4);
    MLAProjection w1={o1,x,wt,heads,cap,rows,depth,columns,0};
    MLAProjection w2={o2,x,wt,heads,cap,rows,depth,columns,0};
    MLAProjection w3={o3,x,wt,heads,cap,rows,depth,columns,0};
    MLAProjection w4={o4,x,wt,heads,cap,rows,depth,columns,0};
    for(int t=0;t<4;t++){project_part(&w1,t,4);project_part_blocked(&w2,t,4);project_part_blocked8(&w3,t,4);project_part_blocked8b(&w4,t,4);}
    /* note: blocked8 falls back to the shipped blocked kernel for row tails, so
       for the tail shape the reference is project_part_blocked (already exact). */
    uint32_t *b1=snap(o1,yn),*b2=snap(o2,yn),*b3=snap(o3,yn),*b4=snap(o4,yn);
    int bad2=0,bad3=0,bad4=0;
    for(size_t i=0;i<yn;i++){if(b1[i]!=b2[i])bad2++;if(b1[i]!=b3[i])bad3++;if(b1[i]!=b4[i])bad4++;}
    printf("%-26s exact4x4-vs-blocked=%d b8=%d b8b=%d\n",cfgs[c].name,bad2,bad3,bad4);
    if(!do_check) {
      double t4=bench(project_part,&w1,40,4), tb=bench(project_part_blocked,&w2,40,4);
      double t8=bench(project_part_blocked8,&w3,40,4), t8b=bench(project_part_blocked8b,&w4,40,4);
      printf("   blocked %8.3f  b8 %8.3f (%+.1f%%)  b8b %8.3f (%+.1f%%)  [4x4 %8.3f]\n",
        tb,t8,(t8-tb)/tb*100,t8b,(t8b-tb)/tb*100,t4);
    }
    free(wt);free(x);free(o1);free(o2);free(o3);free(o4);free(b1);free(b2);free(b3);free(b4);
  }
  pthread_mutex_lock(&mtx);stop=1;pthread_cond_broadcast(&cv);pthread_mutex_unlock(&mtx);
  for(int i=0;i<4;i++)pthread_join(th[i],0);
  return 0;
}
