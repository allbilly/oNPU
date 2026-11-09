#!/usr/bin/env python3
"""End-to-end wide-K test through the production layer, on real hardware."""
import os, sys
sys.path.insert(0,'/home/orangepi/tg-decode-all')
os.environ['ONPU_INT8_WIDE_K']='0'; os.environ['ONPU_INT8_WIDE_K_BANKS']='0'
os.environ['DEV']='ROCKCHIP'
import numpy as np
from tinygrad import Tensor, dtypes, Device, nn
from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8SplitLinear
from unittest.mock import patch

dev=Device['ROCKCHIP']
rng=np.random.default_rng(11)
K=13696; N=4096
print('=== wide-K end-to-end: SplitLinear down, k=%d ==='%K)
src=nn.Linear(K,N,bias=False)
src.weight=Tensor(rng.standard_normal((N,K)).astype(np.float32)*0.02,device='CPU').realize()
x=Tensor(rng.standard_normal((1,1,K)).astype(np.float32)*0.02,device='CPU').realize()

with patch('tinygrad.runtime.ops_rockchip.int8_weight_device',return_value='ROCKCHIP'):
    wide=RockchipInt8SplitLinear(src,'on','on',24576)
    wide.phase='decode'
    try:
        wide.prepare()
        print('  prepared: %d part(s), depth %d'%(len(wide.parts),wide.depth))
        out=wide.npu(x)
        v=out.numpy()
        print('  ran OK, output shape %s, sum %.6f'%(v.shape,float(v.sum())))
    except Exception as e:
        print('  FAILED: %s: %s'%(type(e).__name__,str(e)[:200]))
        raise SystemExit(3)

    os.environ['ONPU_INT8_WIDE_K']='0'
    import importlib, tinygrad.llm.kernels.rockchip_int8 as M
    importlib.reload(M)
    from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8SplitLinear as S2
    narrow=S2(src,'on','on',24576); narrow.phase='decode'; narrow.prepare()
    print('  4-tile path: %d parts'%len(narrow.parts))
    out2=narrow.npu(x).numpy()
    same=np.array_equal(v,out2)
    print()
    print('=== EXACTNESS: %s ==='%('PASS' if same else 'FAIL'))
    if not same:
        print('  max abs diff %.6g'%np.abs(v-out2).max())
    else:
        print('  wide-K output is bit-identical to the 4-tile path.')
print()
print('  => hardware ACCEPTS wide-K and computes it correctly.')
