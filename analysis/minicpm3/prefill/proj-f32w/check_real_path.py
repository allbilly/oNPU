import numpy as np
from tinygrad import Tensor, dtypes, Context
import tinygrad.llm.kernels.rockchip_mla_cpu as M

def tables(seed=3):
  rng=np.random.default_rng(seed)
  key=Tensor(rng.standard_normal((40,256,64)).astype(np.float16),device='CPU',dtype=dtypes.half)   # query: columns=256 depth=64
  val=Tensor(rng.standard_normal((40,64,256)).astype(np.float16),device='CPU',dtype=dtypes.half)   # value: columns=64 depth=256
  xq =Tensor(rng.standard_normal((1,40,128,64)).astype(np.float32),device='CPU',dtype=dtypes.float)
  xv =Tensor(rng.standard_normal((1,40,128,256)).astype(np.float32),device='CPU',dtype=dtypes.float)
  return key,val,xq,xv

def run(key,val,xq,xv,flags):
  with Context(**flags):
    p=M.CPUMLAProjections(key,val); p.prepare()
    return p.query(xq).numpy(), p.value(xv).numpy()

key,val,xq,xv=tables()
out={}
for name,flags in (('base',{}),('kpair',{'ONPU_MLA_PROJ_KPAIR':1}),
                   ('f32w',{'ONPU_MLA_PROJ_KPAIR':1,'ONPU_MLA_PROJ_F32W':1})):
  out[name]=run(key,val,xq,xv,flags)
for name in ('kpair','f32w'):
  mism=sum(int((out['base'][i].view(np.uint32)!=out[name][i].view(np.uint32)).sum()) for i in (0,1))
  tot=sum(out['base'][i].size for i in (0,1))
  print(f'{name}: mismatched={mism} of {tot}')
assert sum(int((out['base'][i].view(np.uint32)!=out['f32w'][i].view(np.uint32)).sum()) for i in (0,1))==0
print('BITEXACT: YES (fp32 weight table == shipped path, uint32-identical)')

# partial-row shapes (7 and 1) must stay exact too
for rows_ in (7,1):
  with Context():
    p=M.CPUMLAProjections(key,val); p.prepare()
    b=(p.query(xq[:,:,:rows_,:]).numpy(), p.value(xv[:,:,:rows_,:]).numpy())
  with Context(ONPU_MLA_PROJ_KPAIR=1, ONPU_MLA_PROJ_F32W=1):
    p=M.CPUMLAProjections(key,val); p.prepare()
    c=(p.query(xq[:,:,:rows_,:]).numpy(), p.value(xv[:,:,:rows_,:]).numpy())
  mism=sum(int((b[i].view(np.uint32)!=c[i].view(np.uint32)).sum()) for i in (0,1))
  print(f'rows={rows_}: mismatched={mism} of {sum(b[i].size for i in (0,1))}')
  assert mism==0
print('ALL SHAPES BITEXACT')
