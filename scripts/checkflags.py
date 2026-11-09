import sys; sys.path.insert(0,'/home/orangepi/tg-decode-all')
from tinygrad.llm.kernels import rockchip_int8 as r
from tinygrad.llm.kernels import rockchip_gelu_ffn as g
for name,mod in (('ONPU_GROUPED_DECODE_DOWN',r),('ONPU_INT8_REUSE_ACTIVATION',r),('ONPU_WIDE_RAW_SWIGLU',g)):
    print(f'  {name:32s} = {getattr(mod,name).value}')
