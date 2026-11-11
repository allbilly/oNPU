import time, numpy as np
from tinygrad import Tensor, dtypes, Context
import tinygrad.llm.kernels.rockchip_mla_attention as A
rng=np.random.default_rng(11)
heads,cap,ctx,width,nope,rope,values=40,128,512,288,256,32,256
q=Tensor(rng.standard_normal((1,heads,cap,nope)).astype(np.float32),device='CPU',dtype=dtypes.float)
qr=Tensor(rng.standard_normal((1,heads,cap,rope)).astype(np.float32),device='CPU',dtype=dtypes.float)
cache=Tensor(rng.standard_normal((1,1,ctx,width)).astype(np.float32),device='CPU',dtype=dtypes.float).contiguous().realize()
def bench(flags,iters=9):
    with Context(ONPU_MLA_FUSED_ATTN=1, **flags):
        m=A.MLAAttention(heads,ctx,width,values,0.10206207261596575)
        for _ in range(2): m.query_key_softmax_value(q,cache,0,rope=qr).numpy()
        best=1e9
        for _ in range(iters):
            t=time.perf_counter(); m.query_key_softmax_value(q,cache,0,rope=qr).numpy(); best=min(best,time.perf_counter()-t)
        return best*1e3
for i in range(3):
    off=bench({}); on=bench({'ONPU_MLA_ATTN_DIRECT_VALUE':1})
    print(f'copy path {off:.2f} ms  direct {on:.2f} ms  delta {off-on:+.2f}')
