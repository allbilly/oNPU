/* 8-unit blocking for the fused prefill MLA attention (analysis harness).
   Included from rockchip_mla_attention_8u.c inside the MLA_ATTN_ROWS >= 2
   region; only compiled when MLA_ATTN_ROWS >= 4.  ONPU8_VAR picks the shape:
     1 = 4 heads x 2 rows (32 M4 accumulators, K tile shared by 8 units)
     2 = 2 heads x 4 rows (32 M4 accumulators, K tile shared by 8 units)
   The weighted-value stage stays the shipped mla_pv_row2x2 called twice, so it
   is bit-exact by construction; the qk/softmax reproduce the shipped rows2
   per-(head-pair,row) causal end, -inf mask, exact softmax and tail guard. */
#if MLA_ATTN_ROWS >= 4
#ifndef ONPU8_VAR
#define ONPU8_VAR 1
#endif
static int mla_u8_calls;
#define U8_GROUP(u) M4 a##u##0={0,0,0,0},a##u##1={0,0,0,0},a##u##2={0,0,0,0},a##u##3={0,0,0,0}
#define U8_ACC(u,t) a##u##0=a##u##0+t*k0;a##u##1=a##u##1+t*k1;a##u##2=a##u##2+t*k2;a##u##3=a##u##3+t*k3
#define U8_STORE(u,h,r,e0) sc[h][r][idx]=idx<e0?a##u##0[lane]*w->scale:-__builtin_inff()
#define U8_STORE4(u,h,r,e0,l) sc[h][r][idx]=idx<e0?a##u##l[lane]*w->scale:-__builtin_inff()

#if ONPU8_VAR == 1
/* 4 heads x 2 rows: units 0..3 are heads 0..3 of row+0, units 4..7 of row+1.
   Excitation ends are per (head-pair,row), exactly the two rows2 blocks that
   would have processed these heads, so a mixed causal_safe input also gives the
   identical score bits. */
static void mla_qk_softmax_part_rows4(MLAWork *w,int group,int groups,int pv) {
  const int total=w->start+w->rows;
  const int pstride=((w->context+15)&~15)+4;
  float sc[4][2][1024];
  const int nblocks=w->heads/4,npairs=w->rows/2,nunits=nblocks*npairs;
  const size_t qstep=(size_t)w->capacity*w->nope,rstep=(size_t)w->capacity*w->rope;
  for(int unit=group;unit<nunits;unit+=groups) {
    const int blk=unit/npairs,row=2*(unit-blk*npairs),hb=blk*4;
    if(mla_u8_calls++==0)fprintf(stderr,"[8-unit path active var1]\n");
    const float *p0=w->input+((size_t)(hb+0)*w->capacity+row)*w->nope;
    const float *p1=p0+qstep,*p2=p1+qstep,*p3=p2+qstep;
    const float *p0b=p0+w->nope,*p1b=p1+w->nope,*p2b=p2+w->nope,*p3b=p3+w->nope;
    const float *r0=w->rope?w->input_rope+((size_t)(hb+0)*w->capacity+row)*w->rope:p0;
    const float *r1=w->rope?r0+rstep:p1,*r2=w->rope?r1+rstep:p2,*r3=w->rope?r2+rstep:p3;
    const float *r0b=w->rope?r0+w->rope:p0b,*r1b=w->rope?r1+w->rope:p1b;
    const float *r2b=w->rope?r2+w->rope:p2b,*r3b=w->rope?r3+w->rope:p3b;
    int eA0=total,eB0=total,eA1=total,eB1=total;
    if(w->causal_safe&&mla_causal_safe_values(p0,w->nope)&&mla_causal_safe_values(p1,w->nope)
       &&(w->rope==0||(mla_causal_safe_values(r0,w->rope)&&mla_causal_safe_values(r1,w->rope))))
      eA0=w->start+row+1;
    if(w->causal_safe&&mla_causal_safe_values(p2,w->nope)&&mla_causal_safe_values(p3,w->nope)
       &&(w->rope==0||(mla_causal_safe_values(r2,w->rope)&&mla_causal_safe_values(r3,w->rope))))
      eB0=w->start+row+1;
    if(w->causal_safe&&mla_causal_safe_values(p0b,w->nope)&&mla_causal_safe_values(p1b,w->nope)
       &&(w->rope==0||(mla_causal_safe_values(r0b,w->rope)&&mla_causal_safe_values(r1b,w->rope))))
      eA1=w->start+row+2;
    if(w->causal_safe&&mla_causal_safe_values(p2b,w->nope)&&mla_causal_safe_values(p3b,w->nope)
       &&(w->rope==0||(mla_causal_safe_values(r2b,w->rope)&&mla_causal_safe_values(r3b,w->rope))))
      eB1=w->start+row+2;
    int kend=eA0>eA1?eA0:eA1;if(eB0>kend)kend=eB0;if(eB1>kend)kend=eB1;
    for(int key=0;key<kend;key+=16) {
      U8_GROUP(0);U8_GROUP(1);U8_GROUP(2);U8_GROUP(3);
      U8_GROUP(4);U8_GROUP(5);U8_GROUP(6);U8_GROUP(7);
      for(int c=0;c<w->nope;c++) {
        const float *base=w->packed+(size_t)c*pstride+key;
        M4 k0=*(const M4*)(base),k1=*(const M4*)(base+4),k2=*(const M4*)(base+8),k3=*(const M4*)(base+12);
        float v;M4 t;
        v=p0[c];t=(M4){v,v,v,v};U8_ACC(0,t);
        v=p1[c];t=(M4){v,v,v,v};U8_ACC(1,t);
        v=p2[c];t=(M4){v,v,v,v};U8_ACC(2,t);
        v=p3[c];t=(M4){v,v,v,v};U8_ACC(3,t);
        v=p0b[c];t=(M4){v,v,v,v};U8_ACC(4,t);
        v=p1b[c];t=(M4){v,v,v,v};U8_ACC(5,t);
        v=p2b[c];t=(M4){v,v,v,v};U8_ACC(6,t);
        v=p3b[c];t=(M4){v,v,v,v};U8_ACC(7,t);
      }
      for(int c=0;c<w->rope;c++) {
        const float *base=w->packed+(size_t)(c+w->nope)*pstride+key;
        M4 k0=*(const M4*)(base),k1=*(const M4*)(base+4),k2=*(const M4*)(base+8),k3=*(const M4*)(base+12);
        float v;M4 t;
        v=r0[c];t=(M4){v,v,v,v};U8_ACC(0,t);
        v=r1[c];t=(M4){v,v,v,v};U8_ACC(1,t);
        v=r2[c];t=(M4){v,v,v,v};U8_ACC(2,t);
        v=r3[c];t=(M4){v,v,v,v};U8_ACC(3,t);
        v=r0b[c];t=(M4){v,v,v,v};U8_ACC(4,t);
        v=r1b[c];t=(M4){v,v,v,v};U8_ACC(5,t);
        v=r2b[c];t=(M4){v,v,v,v};U8_ACC(6,t);
        v=r3b[c];t=(M4){v,v,v,v};U8_ACC(7,t);
      }
      for(int lane=0;lane<4;lane++){int idx=key+lane;if(idx<total){
        U8_STORE4(0,0,0,eA0,0);U8_STORE4(1,1,0,eA0,0);U8_STORE4(2,2,0,eB0,0);U8_STORE4(3,3,0,eB0,0);
        U8_STORE4(4,0,1,eA1,0);U8_STORE4(5,1,1,eA1,0);U8_STORE4(6,2,1,eB1,0);U8_STORE4(7,3,1,eB1,0);}}
      for(int lane=0;lane<4;lane++){int idx=key+4+lane;if(idx<total){
        U8_STORE4(0,0,0,eA0,1);U8_STORE4(1,1,0,eA0,1);U8_STORE4(2,2,0,eB0,1);U8_STORE4(3,3,0,eB0,1);
        U8_STORE4(4,0,1,eA1,1);U8_STORE4(5,1,1,eA1,1);U8_STORE4(6,2,1,eB1,1);U8_STORE4(7,3,1,eB1,1);}}
      for(int lane=0;lane<4;lane++){int idx=key+8+lane;if(idx<total){
        U8_STORE4(0,0,0,eA0,2);U8_STORE4(1,1,0,eA0,2);U8_STORE4(2,2,0,eB0,2);U8_STORE4(3,3,0,eB0,2);
        U8_STORE4(4,0,1,eA1,2);U8_STORE4(5,1,1,eA1,2);U8_STORE4(6,2,1,eB1,2);U8_STORE4(7,3,1,eB1,2);}}
      for(int lane=0;lane<4;lane++){int idx=key+12+lane;if(idx<total){
        U8_STORE4(0,0,0,eA0,3);U8_STORE4(1,1,0,eA0,3);U8_STORE4(2,2,0,eB0,3);U8_STORE4(3,3,0,eB0,3);
        U8_STORE4(4,0,1,eA1,3);U8_STORE4(5,1,1,eA1,3);U8_STORE4(6,2,1,eB1,3);U8_STORE4(7,3,1,eB1,3);}}
    }
    for(int h=0;h<4;h++) {
      const int e0=h<2?eA0:eB0,e1=h<2?eA1:eB1;
      for(int key=e0;key<total;key++)sc[h][0][key]=-__builtin_inff();
      for(int key=e1;key<total;key++)sc[h][1][key]=-__builtin_inff();
    }
    for(int h=0;h<4;h++)for(int r=0;r<2;r++) {
      float maximum=-__builtin_inff();
      for(int k=0;k<total;k++)if(maximum<sc[h][r][k])maximum=sc[h][r][k];
      float sum=0.0f;
      int k=0;
      for(;k+4<=total;k+=4) {
        float4 x={sc[h][r][k],sc[h][r][k+1],sc[h][r][k+2],sc[h][r][k+3]};
        x=(x-(float4)maximum)*(float4)1.4426950216293335f;
        float4 e=rockchip_exp2_vector(x);
        sc[h][r][k]=e[0];sc[h][r][k+1]=e[1];sc[h][r][k+2]=e[2];sc[h][r][k+3]=e[3];
        sum+=e[0];sum+=e[1];sum+=e[2];sum+=e[3];
      }
      for(;k<total;k++) {
        float x=(sc[h][r][k]-maximum)*1.4426950216293335f;
        float4 e4=rockchip_exp2_vector((float4){x,x,x,x});
        sc[h][r][k]=e4[0];sum+=e4[0];
      }
      for(k=0;k<total;k++)sc[h][r][k]/=sum;
    }
    if(pv) {
      mla_pv_row2x2(w,sc[0][0],sc[1][0],sc[0][1],sc[1][1],
        w->out+((size_t)(hb+0)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+0)*w->capacity+row+1)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row+1)*w->values,row);
      mla_pv_row2x2(w,sc[2][0],sc[3][0],sc[2][1],sc[3][1],
        w->out+((size_t)(hb+2)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+3)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+2)*w->capacity+row+1)*w->values,
        w->out+((size_t)(hb+3)*w->capacity+row+1)*w->values,row);
    } else {
      for(int h=0;h<4;h++)for(int r=0;r<2;r++) {
        float *po=w->out+((size_t)(hb+h)*w->capacity+row+r)*w->stride;
        int k=0;
        for(;k<total;k++)po[k]=sc[h][r][k];
        for(;k<w->stride;k++)po[k]=0.0f;
      }
    }
  }
}
#elif ONPU8_VAR == 2
/* 2 heads x 4 rows: units 0..3 are rows 0..3 of head hb, units 4..7 of hb+1.
   One head pair, so the excitation end is per row exactly like rows2. */
static void mla_qk_softmax_part_rows4b(MLAWork *w,int group,int groups,int pv) {
  const int total=w->start+w->rows;
  const int pstride=((w->context+15)&~15)+4;
  float sc[2][4][1024];
  const int nblocks=w->heads/2,nquads=w->rows/4,nunits=nblocks*nquads;
  const size_t qstep=(size_t)w->capacity*w->nope,rstep=(size_t)w->capacity*w->rope;
  for(int unit=group;unit<nunits;unit+=groups) {
    const int blk=unit/nquads,row=4*(unit-blk*nquads),hb=blk*2;
    if(mla_u8_calls++==0)fprintf(stderr,"[8-unit path active var2]\n");
    const float *p0=w->input+((size_t)(hb+0)*w->capacity+row)*w->nope;
    const float *p1=p0+w->nope,*p2=p1+w->nope,*p3=p2+w->nope;
    const float *p4=w->input+((size_t)(hb+1)*w->capacity+row)*w->nope;
    const float *p5=p4+w->nope,*p6=p5+w->nope,*p7=p6+w->nope;
    const float *r0=w->rope?w->input_rope+((size_t)(hb+0)*w->capacity+row)*w->rope:p0;
    const float *r1=w->rope?r0+w->rope:p1,*r2=w->rope?r1+w->rope:p2,*r3=w->rope?r2+w->rope:p3;
    const float *r4=w->rope?w->input_rope+((size_t)(hb+1)*w->capacity+row)*w->rope:p4;
    const float *r5=w->rope?r4+w->rope:p5,*r6=w->rope?r5+w->rope:p6,*r7=w->rope?r6+w->rope:p7;
    int e0=total,e1=total,e2=total,e3=total;
#define U8B_SAFE(X,R) (w->causal_safe&&mla_causal_safe_values(X,w->nope)&&(w->rope==0||mla_causal_safe_values(R,w->rope)))
    if(U8B_SAFE(p0,r0)&&U8B_SAFE(p4,r4))e0=w->start+row+1;
    if(U8B_SAFE(p1,r1)&&U8B_SAFE(p5,r5))e1=w->start+row+2;
    if(U8B_SAFE(p2,r2)&&U8B_SAFE(p6,r6))e2=w->start+row+3;
    if(U8B_SAFE(p3,r3)&&U8B_SAFE(p7,r7))e3=w->start+row+4;
#undef U8B_SAFE
    int kend=e0>e1?e0:e1;if(e2>kend)kend=e2;if(e3>kend)kend=e3;
    for(int key=0;key<kend;key+=16) {
      U8_GROUP(0);U8_GROUP(1);U8_GROUP(2);U8_GROUP(3);
      U8_GROUP(4);U8_GROUP(5);U8_GROUP(6);U8_GROUP(7);
      for(int c=0;c<w->nope;c++) {
        const float *base=w->packed+(size_t)c*pstride+key;
        M4 k0=*(const M4*)(base),k1=*(const M4*)(base+4),k2=*(const M4*)(base+8),k3=*(const M4*)(base+12);
        float v;M4 t;
        v=p0[c];t=(M4){v,v,v,v};U8_ACC(0,t);
        v=p1[c];t=(M4){v,v,v,v};U8_ACC(1,t);
        v=p2[c];t=(M4){v,v,v,v};U8_ACC(2,t);
        v=p3[c];t=(M4){v,v,v,v};U8_ACC(3,t);
        v=p4[c];t=(M4){v,v,v,v};U8_ACC(4,t);
        v=p5[c];t=(M4){v,v,v,v};U8_ACC(5,t);
        v=p6[c];t=(M4){v,v,v,v};U8_ACC(6,t);
        v=p7[c];t=(M4){v,v,v,v};U8_ACC(7,t);
      }
      for(int c=0;c<w->rope;c++) {
        const float *base=w->packed+(size_t)(c+w->nope)*pstride+key;
        M4 k0=*(const M4*)(base),k1=*(const M4*)(base+4),k2=*(const M4*)(base+8),k3=*(const M4*)(base+12);
        float v;M4 t;
        v=r0[c];t=(M4){v,v,v,v};U8_ACC(0,t);
        v=r1[c];t=(M4){v,v,v,v};U8_ACC(1,t);
        v=r2[c];t=(M4){v,v,v,v};U8_ACC(2,t);
        v=r3[c];t=(M4){v,v,v,v};U8_ACC(3,t);
        v=r4[c];t=(M4){v,v,v,v};U8_ACC(4,t);
        v=r5[c];t=(M4){v,v,v,v};U8_ACC(5,t);
        v=r6[c];t=(M4){v,v,v,v};U8_ACC(6,t);
        v=r7[c];t=(M4){v,v,v,v};U8_ACC(7,t);
      }
      for(int lane=0;lane<4;lane++){int idx=key+lane;if(idx<total){
        U8_STORE4(0,0,0,e0,0);U8_STORE4(1,0,1,e1,0);U8_STORE4(2,0,2,e2,0);U8_STORE4(3,0,3,e3,0);
        U8_STORE4(4,1,0,e0,0);U8_STORE4(5,1,1,e1,0);U8_STORE4(6,1,2,e2,0);U8_STORE4(7,1,3,e3,0);}}
      for(int lane=0;lane<4;lane++){int idx=key+4+lane;if(idx<total){
        U8_STORE4(0,0,0,e0,1);U8_STORE4(1,0,1,e1,1);U8_STORE4(2,0,2,e2,1);U8_STORE4(3,0,3,e3,1);
        U8_STORE4(4,1,0,e0,1);U8_STORE4(5,1,1,e1,1);U8_STORE4(6,1,2,e2,1);U8_STORE4(7,1,3,e3,1);}}
      for(int lane=0;lane<4;lane++){int idx=key+8+lane;if(idx<total){
        U8_STORE4(0,0,0,e0,2);U8_STORE4(1,0,1,e1,2);U8_STORE4(2,0,2,e2,2);U8_STORE4(3,0,3,e3,2);
        U8_STORE4(4,1,0,e0,2);U8_STORE4(5,1,1,e1,2);U8_STORE4(6,1,2,e2,2);U8_STORE4(7,1,3,e3,2);}}
      for(int lane=0;lane<4;lane++){int idx=key+12+lane;if(idx<total){
        U8_STORE4(0,0,0,e0,3);U8_STORE4(1,0,1,e1,3);U8_STORE4(2,0,2,e2,3);U8_STORE4(3,0,3,e3,3);
        U8_STORE4(4,1,0,e0,3);U8_STORE4(5,1,1,e1,3);U8_STORE4(6,1,2,e2,3);U8_STORE4(7,1,3,e3,3);}}
    }
    for(int h=0;h<2;h++)for(int r=0;r<4;r++) {
      const int e=r==0?e0:r==1?e1:r==2?e2:e3;
      for(int key=e;key<total;key++)sc[h][r][key]=-__builtin_inff();
    }
    for(int h=0;h<2;h++)for(int r=0;r<4;r++) {
      float maximum=-__builtin_inff();
      for(int k=0;k<total;k++)if(maximum<sc[h][r][k])maximum=sc[h][r][k];
      float sum=0.0f;
      int k=0;
      for(;k+4<=total;k+=4) {
        float4 x={sc[h][r][k],sc[h][r][k+1],sc[h][r][k+2],sc[h][r][k+3]};
        x=(x-(float4)maximum)*(float4)1.4426950216293335f;
        float4 e=rockchip_exp2_vector(x);
        sc[h][r][k]=e[0];sc[h][r][k+1]=e[1];sc[h][r][k+2]=e[2];sc[h][r][k+3]=e[3];
        sum+=e[0];sum+=e[1];sum+=e[2];sum+=e[3];
      }
      for(;k<total;k++) {
        float x=(sc[h][r][k]-maximum)*1.4426950216293335f;
        float4 e4=rockchip_exp2_vector((float4){x,x,x,x});
        sc[h][r][k]=e4[0];sum+=e4[0];
      }
      for(k=0;k<total;k++)sc[h][r][k]/=sum;
    }
    if(pv) {
      mla_pv_row2x2(w,sc[0][0],sc[1][0],sc[0][1],sc[1][1],
        w->out+((size_t)(hb+0)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row)*w->values,
        w->out+((size_t)(hb+0)*w->capacity+row+1)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row+1)*w->values,row);
      mla_pv_row2x2(w,sc[0][2],sc[1][2],sc[0][3],sc[1][3],
        w->out+((size_t)(hb+0)*w->capacity+row+2)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row+2)*w->values,
        w->out+((size_t)(hb+0)*w->capacity+row+3)*w->values,
        w->out+((size_t)(hb+1)*w->capacity+row+3)*w->values,row+2);
    } else {
      for(int h=0;h<2;h++)for(int r=0;r<4;r++) {
        float *po=w->out+((size_t)(hb+h)*w->capacity+row+r)*w->stride;
        int k=0;
        for(;k<total;k++)po[k]=sc[h][r][k];
        for(;k<w->stride;k++)po[k]=0.0f;
      }
    }
  }
}
#endif
#undef U8_GROUP
#undef U8_ACC
#undef U8_STORE
#undef U8_STORE4
#endif
