"""Do the K/L/M/N/O flags actually change generated code? A no-op flag is an invalid arm."""
import os,sys
sys.path.insert(0,'/home/orangepi/tg-decode-all')
from tinygrad.llm.kernels import rockchip_cpu as C, rockchip_padding as P, rockchip_replay as R
print('  ONPU_ZERO_PAD_VIEWS       =',P.ONPU_ZERO_PAD_VIEWS.value)
print('  ONPU_REPLAY_BORROW_OUTPUTS=',R.getenv('ONPU_REPLAY_BORROW_OUTPUTS',0))
print('  ONPU_EXP2_FAST_PATH       =',C.ONPU_EXP2_FAST_PATH.value)
print('  ONPU_EXP2_SCALE_BITS      =',C.ONPU_EXP2_SCALE_BITS.value)
src=C._vector_exp2_source()
print('  exp2 source uses reciprocal-square-estimate fast path:', 'rcp' in src or 'fast' in src.lower())
