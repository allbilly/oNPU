#!/usr/bin/env python3
"""Re-apply the per-phase tile patch to a worktree (idempotent)."""
from __future__ import annotations
import sys
from pathlib import Path

TREE = Path(sys.argv[1] if len(sys.argv) > 1 else "/tmp/opencode/tg-per2")
RK = TREE / "tinygrad/llm/kernels/rockchip.py"
R8 = TREE / "tinygrad/llm/kernels/rockchip_int8.py"
BI = TREE / "extra/rockchip/benchmark_inference.py"


def patch(path: Path, old: str, new: str, label: str) -> None:
    s = path.read_text()
    if new in s:
        print(f"  SKIP  {label}")
        return
    if old not in s:
        print(f"  FAIL  {label}")
        sys.exit(1)
    path.write_text(s.replace(old, new, 1))
    print(f"  OK    {label}")


print("rockchip.py")
patch(RK,
"""  def __init__(self, source:nn.Linear, prefill:str, decode:str, tile_columns:int=4096):
    if prefill not in ('off','auto','on') or decode not in ('off','auto','on'): raise ValueError('Invalid NPU placement')
    if not 32<=tile_columns<=24576 or tile_columns%32: raise ValueError('Invalid NPU column tile')
    self.source, self.prefill, self.decode = source, prefill, decode
    self.tile_columns = tile_columns""",
"""  def __init__(self, source:nn.Linear, prefill:str, decode:str, tile_columns:int=4096,
               decode_tile_columns:int|None=None):
    if prefill not in ('off','auto','on') or decode not in ('off','auto','on'): raise ValueError('Invalid NPU placement')
    if not 32<=tile_columns<=24576 or tile_columns%32: raise ValueError('Invalid NPU column tile')
    if decode_tile_columns is not None and (not 32<=decode_tile_columns<=24576 or decode_tile_columns%32):
      raise ValueError('Invalid NPU decode column tile')
    self.source, self.prefill, self.decode = source, prefill, decode
    self.tile_columns = tile_columns
    # Prefill caps each core at n<=4096 (12288 across three cores); a packed width
    # above that is re-chunked per phase. Decode may therefore pack separately.
    self.decode_tile_columns = decode_tile_columns if decode_tile_columns is not None else tile_columns
    self.decode_packed:list[Tensor] = []""",
"__init__")

patch(RK,
"""  def release_packed(self): self.packed.clear()""",
"""  def _tiles_for(self, phase:str|None) -> tuple[int,list[Tensor]]:
    \"\"\"Return (tile width, packed tiles) for the phase about to run.\"\"\"
    if phase=='decode' and self.decode_tile_columns!=self.tile_columns:
      if not self.decode_packed:
        self.decode_packed = [pack_weight(self.weight[start:start+self.decode_tile_columns]).realize()
                              for start in range(0,self.columns,self.decode_tile_columns)]
      return self.decode_tile_columns, self.decode_packed
    return self.tile_columns, self.packed

  def release_packed(self):
    self.packed.clear()
    self.decode_packed.clear()""",
"_tiles_for")

patch(RK,
"""    if self.batch_prefill and x.device=='CPU' and dense.shape[0]==1024 and len(self.packed)==1:""",
"""    tile_columns, packed = self._tiles_for(self.phase)
    if self.batch_prefill and x.device=='CPU' and dense.shape[0]==1024 and len(packed)==1:""",
"npu head")

patch(RK,
"""      out=unpack_tiles(batched_matmul(dense,self.packed[0],self.columns))[:,:self.columns]""",
"""      out=unpack_tiles(batched_matmul(dense,packed[0],self.columns))[:,:self.columns]""",
"batched")

patch(RK,
"""    raw = x.device=='CPU' and dense.shape[0]>1 and len(self.packed)==1 and round_up(self.columns,32)<=12288 \\""",
"""    raw = x.device=='CPU' and dense.shape[0]>1 and len(packed)==1 and round_up(self.columns,32)<=12288 \\""",
"raw check")

patch(RK,
"""        rows.append(packed_matmul(part,self.packed[0],self.columns,raw_output=True).reshape(round_up(self.columns,32)//4,part.shape[0],4))""",
"""        rows.append(packed_matmul(part,packed[0],self.columns,raw_output=True).reshape(round_up(self.columns,32)//4,part.shape[0],4))""",
"raw matmul")

patch(RK,
"""      for i,w in enumerate(self.packed):
        width = min(self.tile_columns,self.columns-i*self.tile_columns)""",
"""      for i,w in enumerate(packed):
        width = min(tile_columns,self.columns-i*tile_columns)""",
"packed loop")

patch(RK,
"""def configure(model, prefill:str='off', decode:str='off', tile_columns:int=4096, fuse_projections:bool=False,""",
"""def configure(model, prefill:str='off', decode:str='off', tile_columns:int=4096, fuse_projections:bool=False,
              decode_tile_columns:int|None=None,""",
"configure sig")

patch(RK,
"""        layer = selected_type(value,prefill,decode,tile_columns)""",
"""        layer = (selected_type(value,prefill,decode,tile_columns,decode_tile_columns)
                 if decode_tile_columns is not None else selected_type(value,prefill,decode,tile_columns))""",
"layer ctor")

print("rockchip_int8.py")
patch(R8,
"""      reuse_activation = bool(ONPU_INT8_REUSE_ACTIVATION) and count==1 and len(self.packed)>1
      if reuse_activation:
        payload,activation_scales = quantize(self.scaled_input(part),padded_depth(self.depth))
      for index,(weight,scales) in enumerate(zip(self.packed,self.scales)):
        width = min(self.tile_columns,self.columns-index*self.tile_columns)
        limit = 24576 if count==1 else 12288
        for col in range(0,width,limit):
          chunk = min(limit,width-col)
          if reuse_activation:
            raw = raw_int8_matmul(payload,weight,count,chunk,column_offset=col)
            columns.append(dequantize_tiles([raw],[activation_scales],scales[col:col+chunk],[count],chunk))
          else:
            columns.append(packed_int8_matmul(self.scaled_input(part),weight,scales,chunk,col))""",
"""      reuse_activation = bool(ONPU_INT8_REUSE_ACTIVATION) and count==1 and len(packed)>1
      if reuse_activation:
        payload,activation_scales = quantize(self.scaled_input(part),padded_depth(self.depth))
      for index,(weight,ws) in enumerate(zip(packed,scales)):
        width = min(tile_columns,self.columns-index*tile_columns)
        limit = 24576 if count==1 else 12288
        for col in range(0,width,limit):
          chunk = min(limit,width-col)
          if reuse_activation:
            raw = raw_int8_matmul(payload,weight,count,chunk,column_offset=col)
            columns.append(dequantize_tiles([raw],[activation_scales],ws[col:col+chunk],[count],chunk))
          else:
            columns.append(packed_int8_matmul(self.scaled_input(part),weight,ws,chunk,col))""",
"int8 loop")

patch(R8, """import copy, functools, struct""", """import copy, functools, math, struct""", "math import")

patch(R8,
"""from tinygrad.llm.kernels.rockchip import RockchipLinear, RockchipFeedForward, RockchipProjections, RockchipPreparedQKV""",
"""from tinygrad.llm.kernels.rockchip import RockchipLinear, RockchipFeedForward, RockchipProjections, RockchipPreparedQKV
from tinygrad.uop.ops import resolve""",
"resolve import")

print("benchmark_inference.py")
patch(BI,
"""  parser.add_argument('--tile-columns',type=int,default=4096)""",
"""  parser.add_argument('--tile-columns',type=int,default=4096)
  parser.add_argument('--decode-tile-columns',type=int,default=None,
                      help='Optional separate column tile for the decode phase (m=1).')""",
"flag")

patch(BI,
"""                                 tile_columns=args.tile_columns,fuse_projections=args.fuse_projections,""",
"""                                 tile_columns=args.tile_columns,decode_tile_columns=args.decode_tile_columns,
                                 fuse_projections=args.fuse_projections,""",
"plumb")

print("\npatch complete")
