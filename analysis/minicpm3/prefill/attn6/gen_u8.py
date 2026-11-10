import sys, re
src = open('rockchip_mla_attention.c').read()

U8 = r'''
/* 8-unit qk blocking: U8H heads x U8R rows share each U8K-key K tile, so the
   number of K-vector loads (and the K bytes streamed) per MAC halves versus the
   4-unit (2 head x 2 row) kernel. Every output still accumulates over
   ascending c (nope then rope) with one M4 FMA per c, and the softmax /
   weighted-value stages are the shipped ones (mla_pv_row2x2 called per 2-head
   x 2-row group), so results are bit-identical by construction. */
static void mla_qk_softmax_part_u8(MLAWork *w,int group,int groups,int pv) {
  const int total=w->start+w->rows;
  const int pstride=((w->context+15)&~15)+4;
  float sc[U8H][U8R][1024];
  const int nblocks=w->heads/U8H;
  const size_t qstep=(size_t)w->capacity*w->nope,rstep=(size_t)w->capacity*w->rope;
  for(int blk=group;blk<nblocks;blk+=groups) {
    const int hb=blk*U8H;
    for(int row=0;row<w->rows;row+=U8R) {
      const float *qb[U8H][U8R],*rb[U8H][U8R];
      int end[U8H][U8R],kend=0;
      for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++) {
        const float *p=w->input+((size_t)(hb+h)*w->capacity+row+r)*w->nope;
        const float *rp=w->rope?w->input_rope+((size_t)(hb+h)*w->capacity+row+r)*w->rope:p;
        qb[h][r]=p;rb[h][r]=rp;
        int e=total;
        if(w->causal_safe&&mla_causal_safe_values(p,w->nope)&&(w->rope==0||mla_causal_safe_values(rp,w->rope)))
          e=w->start+row+r+1;
        end[h][r]=e;if(e>kend)kend=e;
      }
      for(int key=0;key<kend;key+=U8K) {
        M4 a[U8H][U8R][U8K/4];
        for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++)for(int kk=0;kk<U8K/4;kk++)a[h][r][kk]=(M4){0,0,0,0};
        for(int c=0;c<w->nope;c++) {
          const float *base=w->packed+(size_t)c*pstride+key;
          for(int kk=0;kk<U8K/4;kk++) {
            M4 kv=*(const M4*)(base+4*kk);
            for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++) {
              float v=qb[h][r][c];M4 t=(M4){v,v,v,v};
              a[h][r][kk]=a[h][r][kk]+t*kv;
            }
          }
        }
        for(int c=0;c<w->rope;c++) {
          const float *base=w->packed+(size_t)(c+w->nope)*pstride+key;
          for(int kk=0;kk<U8K/4;kk++) {
            M4 kv=*(const M4*)(base+4*kk);
            for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++) {
              float v=rb[h][r][c];M4 t=(M4){v,v,v,v};
              a[h][r][kk]=a[h][r][kk]+t*kv;
            }
          }
        }
        for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++)for(int kk=0;kk<U8K/4;kk++)
          for(int lane=0;lane<4;lane++){int idx=key+4*kk+lane;
            if(idx<total)sc[h][r][idx]=idx<end[h][r]?a[h][r][kk][lane]*w->scale:-__builtin_inff();}
      }
      for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++)
        for(int key=kend;key<total;key++)sc[h][r][key]=-__builtin_inff();
      for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++) {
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
#if U8R == 2
        for(int h=0;h+2<=U8H;h+=2)
          mla_pv_row2x2(w,sc[h][0],sc[h+1][0],sc[h][1],sc[h+1][1],
            w->out+((size_t)(hb+h+0)*w->capacity+row+0)*w->values,
            w->out+((size_t)(hb+h+1)*w->capacity+row+0)*w->values,
            w->out+((size_t)(hb+h+0)*w->capacity+row+1)*w->values,
            w->out+((size_t)(hb+h+1)*w->capacity+row+1)*w->values,row);
#else
        for(int r=0;r+2<=U8R;r+=2)for(int h=0;h+2<=U8H;h+=2)
          mla_pv_row2x2(w,sc[h][r],sc[h+1][r],sc[h][r+1],sc[h+1][r+1],
            w->out+((size_t)(hb+h+0)*w->capacity+row+r+0)*w->values,
            w->out+((size_t)(hb+h+1)*w->capacity+row+r+0)*w->values,
            w->out+((size_t)(hb+h+0)*w->capacity+row+r+1)*w->values,
            w->out+((size_t)(hb+h+1)*w->capacity+row+r+1)*w->values,row+r);
#endif
      } else {
        for(int h=0;h<U8H;h++)for(int r=0;r<U8R;r++) {
          float *po=w->out+((size_t)(hb+h)*w->capacity+row+r)*w->stride;
          int k=0;
          for(;k<total;k++)po[k]=sc[h][r][k];
          for(;k<w->stride;k++)po[k]=0.0f;
        }
      }
    }
  }
}
'''

anchor = "static void mla_qk_softmax_part_rows2(MLAWork *w,int group,int groups,int pv) {"
assert anchor in src
src = src.replace(anchor, U8 + anchor, 1)

old_disp = """  if((w->heads&1)==0&&(w->rows&3)==0&&MLA_HEAD_BLOCK==4) { mla_qk_softmax_part_rows2(w,group,groups,pv); return; }"""
new_disp = """#if U8H > 0
  if(w->heads%U8H==0&&(w->rows&3)==0&&MLA_HEAD_BLOCK==4) { mla_qk_softmax_part_u8(w,group,groups,pv); return; }
#endif
  if((w->heads&1)==0&&(w->rows&3)==0&&MLA_HEAD_BLOCK==4) { mla_qk_softmax_part_rows2(w,group,groups,pv); return; }"""
assert old_disp in src
src = src.replace(old_disp, new_disp, 1)
open(sys.argv[1]+'.tmp','w').write(src)
print("wrote", sys.argv[1]+'.tmp', len(src))
