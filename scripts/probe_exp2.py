import sys,hashlib; sys.path.insert(0,'/home/orangepi/tg-decode-all')
from tinygrad.llm.kernels import rockchip_cpu as C
src=C._vector_exp2_source()
print('  len=%d sha=%s'%(len(src),hashlib.sha256(src.encode()).hexdigest()[:16]))
print('  has rockchip_exp2_slow :', 'rockchip_exp2_slow' in src)
