import re,sys
lines=open(sys.argv[1]).read().split('\n')
best=None
for i,l in enumerate(lines):
    m=re.search(r'\tb\.(ne|gt|lt|ge|le|hi|hs|lo|ls|eq)\t(\.LBB\d+_\d+)',l)
    if not m: continue
    tgt=m.group(2)
    for j in range(i-1,max(0,i-700),-1):
        if lines[j].startswith(tgt+':'):
            reg=lines[j:i+1]; nf=sum('fmla' in x for x in reg)
            if nf>=12 and (best is None or nf>best[0]):
                ld=sum(1 for x in reg if re.search(r'\t(ldr|ldp|ld1r|ldur)\t',x))
                st=sum(1 for x in reg if re.search(r'\t(str|stp|stur)\t',x))
                spl=sum(1 for x in reg if 'sp, #' in x and re.search(r'\t(str|ldr)\tq',x))
                best=(nf,len(reg),ld,st,spl)
            break
print(f"  hottest loop: fmla={best[0]} insns={best[1]} loads={best[2]} stores={best[3]} stack_q_rw={best[4]}  fmla/insn={best[0]/best[1]*100:.1f}%")
