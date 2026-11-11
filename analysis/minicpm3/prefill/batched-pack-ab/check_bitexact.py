import os,hashlib,sys
import numpy as np
from tinygrad import Tensor, dtypes
import tinygrad.llm.kernels.rockchip_gelu_ffn as f
hidden=4864; depths=(4096,768)
rng=np.random.default_rng(11)
raw_np=rng.integers(-30000,30000,size=128*2*hidden,dtype=np.int32)
sa_np=rng.random(128).astype(np.float32)*0.01+0.0005
sw_np=(rng.random(2*hidden).astype(np.float32)*0.001+0.0001)
cap={}
real=f._renderer
class R:
    def __init__(self,i): self._i=i; self.target=i.target
    def __getattr__(self,n): return getattr(self._i,n)
    @property
    def compiler(self):
        inner=self._i.compiler
        class C:
            def compile_cached(self,text):
                if 'rockchip_int8_swiglu_pack' in text: cap.setdefault('src',text)
                return inner.compile_cached(text)
        return C()
f._renderer=lambda: R(real())
raw=[Tensor(raw_np.copy(),device='CPU',dtype=dtypes.int32)]
sa=[Tensor(sa_np.copy(),device='CPU',dtype=dtypes.float)]
sw=Tensor(sw_np.copy(),device='CPU',dtype=dtypes.float)
tiles=[f.ProjectionTile(0,128,0,hidden*2,0,True)]
o,s=f.pack_swiglu_projection(raw,sa,sw,tiles,128,hidden,depths,128)
o.realize(); s.realize()
tag=sys.argv[1]
open(f'/tmp/pk_{tag}.bin','wb').write(o.numpy().tobytes())
open(f'/tmp/pk_{tag}_sc.bin','wb').write(s.numpy().tobytes())
open(f'/tmp/pk_{tag}.c','w').write(cap['src'])
print(tag,'batch4:',cap['src'].count('rockchip_exp2_batch4'),'bounded:',cap['src'].count('rockchip_quantize_bounded_vector'))
