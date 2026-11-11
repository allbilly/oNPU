import numpy as np
from tinygrad import Tensor, dtypes, Context
import tinygrad.llm.kernels.rockchip_mla_attention as A
rng=np.random.default_rng(11)
heads,cap,ctx,width,nope,rope,values=40,128,512,288,256,32,256
q=Tensor(rng.standard_normal((1,heads,cap,nope)).astype(np.float32),device='CPU',dtype=dtypes.float)
qr=Tensor(rng.standard_normal((1,heads,cap,rope)).astype(np.float32),device='CPU',dtype=dtypes.float)
cache=Tensor(rng.standard_normal((1,1,ctx,width)).astype(np.float32),device='CPU',dtype=dtypes.float).contiguous().realize()
def run(flags):
    with Context(ONPU_MLA_FUSED_ATTN=1, **flags):
        m=A.MLAAttention(heads,ctx,width,values,0.10206207261596575)
        return m.query_key_softmax_value(q,cache,0,rope=qr)
# how many kernels does each mode emit?
for name,flags in (('off',{}),('on',{'ONPU_MLA_ATTN_DIRECT_VALUE':1})):
    t=run(flags)
    u=t.uop
    # walk for kernel-count: count of AFTER/AST nodes in the realized graph
    seen=set(); ops=[]
    def walk(u):
        if id(u) in seen: return
        seen.add(id(u)); ops.append(u.op.name)
        for s in u.src: walk(s)
    walk(u)
    from collections import Counter
    c=Counter(ops)
    print(name,'STAGE(contiguous copies):',c.get('STAGE',0),' AFTER(kernels):',c.get('AFTER',0))
