import numpy as np
from tinygrad import Tensor, dtypes, Context
import tinygrad.llm.kernels.rockchip_mla_attention as A
rng=np.random.default_rng(11)
heads,cap,ctx,width,nope,rope,values=40,128,512,288,256,32,256
q=Tensor(rng.standard_normal((1,heads,cap,nope)).astype(np.float32),device='CPU',dtype=dtypes.float)
qr=Tensor(rng.standard_normal((1,heads,cap,rope)).astype(np.float32),device='CPU',dtype=dtypes.float)
cache=Tensor(rng.standard_normal((1,1,ctx,width)).astype(np.float32),device='CPU',dtype=dtypes.float).contiguous().realize()
print('cache op:',cache.uop.op.name)
def run(flags):
    with Context(ONPU_MLA_FUSED_ATTN=1, **flags):
        m=A.MLAAttention(heads,ctx,width,values,0.10206207261596575)
        return m.query_key_softmax_value(q,cache,0,rope=qr).numpy()
off=run({}); on=run({'ONPU_MLA_ATTN_DIRECT_VALUE':1})
mism=int((off.view(np.uint32)!=on.view(np.uint32)).sum())
print('size',off.size,'mismatched',mism,'BITEXACT',mism==0)
