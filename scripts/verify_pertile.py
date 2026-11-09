"""Does decode_tile_columns change numerics? Must be bit-identical (same int8 codes)."""
import sys; sys.path.insert(0,"/home/orangepi/tg-decode-all")
import numpy as np
from unittest.mock import patch
from tinygrad import Tensor, nn
from tinygrad.llm.kernels.rockchip_int8 import RockchipInt8Linear

DEPTH=4096; COLS=13696

def make(tile,dtile,seed=7):
    rng=np.random.default_rng(seed)
    src=nn.Linear(DEPTH,COLS,bias=False)
    src.weight=Tensor(rng.standard_normal((COLS,DEPTH)).astype(np.float32)*0.02,device='CPU').realize()
    layer=RockchipInt8Linear(src,'on','on',tile,dtile)
    return layer

def codes(layer, which):
    ts=getattr(layer,which)
    return np.concatenate([t.numpy().reshape(-1) for t in ts])

with patch('tinygrad.runtime.ops_rockchip.int8_weight_device', return_value='CPU'):
    single=make(13696,None);   single.phase='decode'; single.prepare()
    dual  =make(24576,13696);  dual.phase='decode';   dual.prepare()

    print(f'single-13696     packed={len(single.packed)} decode_packed={len(single.decode_packed)}')
    print(f'dual-24576/13696 packed={len(dual.packed)}   decode_packed={len(dual.decode_packed)}')

    c_single=codes(single,'packed')
    c_dual_dec=codes(dual,'decode_packed')
    c_dual_pre=codes(dual,'packed')

    print(f'\n  int8 code count single={c_single.size} dual_decode={c_dual_dec.size} dual_prefill={c_dual_pre.size}')
    print(f'  single-13696 vs dual-DECODE  identical: {np.array_equal(c_single,c_dual_dec)}')
    if c_single.size==c_dual_dec.size:
        d=np.abs(c_single.astype(np.int16)-c_dual_dec.astype(np.int16))
        print(f'  max abs code diff: {int(d.max())}')
    print(f'  dual-DECODE vs dual-PREFILL identical: {np.array_equal(c_dual_dec,c_dual_pre)}  (must be False: different widths)')

    s_single=np.concatenate([t.numpy().reshape(-1) for t in single.scales])
    s_dual=np.concatenate([t.numpy().reshape(-1) for t in dual.decode_scales])
    print(f'  scales identical: {np.array_equal(s_single,s_dual)}  maxdiff={np.abs(s_single-s_dual).max():.3e}')

    print(f'\n  dual._phase_tiles("decode") width = {dual._phase_tiles("decode")[0]}')
    print(f'  dual._phase_tiles("prefill") width = {dual._phase_tiles("prefill")[0]}')
    print(f'  VERDICT: decode packing is byte-identical to a 13696 single packing -> {np.array_equal(c_single,c_dual_dec) and np.array_equal(s_single,s_dual)}')
