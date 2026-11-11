import numpy as np, time
from tinygrad import Tensor, dtypes, Context
from tinygrad.llm.kernels import rockchip_mla_cpu as M

rng=np.random.default_rng(3)
key=Tensor(rng.standard_normal((40,256,64)).astype(np.float16),device='CPU',dtype=dtypes.half)
val=Tensor(rng.standard_normal((40,64,256)).astype(np.float16),device='CPU',dtype=dtypes.half)
xq =Tensor(rng.standard_normal((1,40,128,64)).astype(np.float32),device='CPU',dtype=dtypes.float)
xv =Tensor(rng.standard_normal((1,40,128,256)).astype(np.float32),device='CPU',dtype=dtypes.float)

def bench(flags,iters=7):
    with Context(**flags):
        p=M.CPUMLAProjections(key,val); p.prepare()
        for _ in range(3): p.query(xq).numpy(); p.value(xv).numpy()
        best=1e9
        for _ in range(iters):
            t=time.perf_counter()
            p.query(xq).numpy(); p.value(xv).numpy()
            best=min(best,time.perf_counter()-t)
        return best*1e3

for name,flags in (('kpair',{'ONPU_MLA_PROJ_KPAIR':1}),
                   ('f32w ',{'ONPU_MLA_PROJ_KPAIR':1,'ONPU_MLA_PROJ_F32W':1})):
    ms=bench(flags)
    print(f'{name}: {ms:.3f} ms per (query+value) pair  => {ms*124/2:.1f} ms over 62 q+v pairs')
