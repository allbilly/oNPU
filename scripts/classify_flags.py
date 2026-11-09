"""Classify every ONPU_ flag by whether it can affect ChatGLM3 DECODE."""
import re, subprocess
from pathlib import Path

TREE=Path('/home/orangepi/tg-decode-all')
flags=sorted({m for m in re.findall(r'ONPU_[A-Z0-9_]+',
    subprocess.run(['grep','-rhoE','ONPU_[A-Z0-9_]+','--include=*.py','--include=*.c',
                    'tinygrad/','extra/'],cwd=TREE,capture_output=True,text=True).stdout)})

OTHER_MODEL=('GDN','MLA','RWKV','LFM','MLA','EXPERT','SHORT_CONV')
PREFILL_ONLY_HINT=('PREFILL','124','128_rows')
TESTED=('ONPU_GROUPED_DECODE_DOWN','ONPU_INT8_REUSE_ACTIVATION','ONPU_WIDE_RAW_SWIGLU',
        'ONPU_INT8_K_SPLIT','ONPU_FUSED_GATE_MUL','ONPU_CPU_PREFILL_LAYOUT',
        'ONPU_CPU_DECODE_POOL','ONPU_INT8_SDK_PREFILL','ONPU_INT8_GROUPED_SPLIT',
        'ONPU_NPU_DOMAINS','ONPU_NPU_DOMAIN_BYTES','ONPU_BENCHMARK_CHECKPOINT_SHA256',
        'ONPU_EVIDENCE_RUN')
INFRA=('ONPU_BENCHMARK','ONPU_EVIDENCE','ONPU_REPLAY_PROFILE','ONPU_REPLAY_PROFILE_OUT',
       'ONPU_NPU_DOMAIN')

rows=[]
for f in flags:
    if any(f.startswith(p) for p in INFRA): cat='infra'
    elif any(t in f for t in OTHER_MODEL): cat='other-model'
    elif f in TESTED: cat='tested'
    elif any(h in f for h in PREFILL_ONLY_HINT): cat='prefill-only'
    else: cat='DECODE-CANDIDATE'
    rows.append((cat,f))

order={'DECODE-CANDIDATE':0,'tested':1,'prefill-only':2,'other-model':3,'infra':4}
for cat in order:
    items=[f for c,f in rows if c==cat]
    print(f'\n=== {cat} ({len(items)}) ===')
    for f in items: print('   ',f)
