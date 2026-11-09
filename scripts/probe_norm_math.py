"""Compare the dedicated vectorised rms_norm kernel against tinygrad's generic
elementwise decomposition on identical input, in float32, against a float64
reference. Settles which path is numerically closer and by how many ulps."""
import sys, os
sys.path.insert(0,'/home/orangepi/tg-decode-all')
os.environ['DEV']='CPU'
import numpy as np
from tinygrad import Tensor, dtypes
from tinygrad.llm.kernels.rockchip_cpu import rms_norm

rng=np.random.default_rng(7)
W=4096
x_np=(rng.standard_normal((1,1,W))*2.0).astype(np.float32)
w_np=(rng.standard_normal(W)*0.5+1.0).astype(np.float32)
eps=1e-6

x=Tensor(x_np).realize(); w=Tensor(w_np).realize()

# dedicated vectorised kernel
ded = rms_norm(x,w,eps).numpy()

# generic tinygrad decomposition (what the model does when the kernel is NOT selected)
g = x.pow(2).mean(axis=-1,keepdim=True).add(eps).rsqrt()
gen = (x*g).mul(w).numpy()

# float64 reference
xf=x_np.astype(np.float64); wf=w_np.astype(np.float64)
ref = xf/np.sqrt((xf*xf).mean(-1,keepdims=True)+eps)*wf

def rep(name,a):
    a=a.astype(np.float64)
    d=np.abs(a-ref)
    rel=d/np.maximum(np.abs(ref),1e-30)
    print("  %-10s vs f64: max|abs| %.3e   max rel %.3e   ulps %.3f"%(
        name, d.max(), rel.max(), np.spacing(np.float32(np.abs(ref).max()))and d.max()/np.spacing(np.float32(1.0))))

print("=== rms_norm: dedicated vectorised kernel vs generic decomposition ===")
rep("dedicated", ded)
rep("generic", gen)
dd=np.abs(ded.astype(np.float64)-gen.astype(np.float64))
print()
print("  dedicated vs generic: max|abs| %.3e  max rel %.3e"%(dd.max(), (dd/np.maximum(np.abs(gen),1e-30)).max()))
print("  bitwise identical:", np.array_equal(ded,gen))
print("  differing elements:", int((ded!=gen).sum()), "of", ded.size)
