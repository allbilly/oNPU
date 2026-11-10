import re,sys
lines=open(sys.argv[1]).read().split('\n')
# locate the hot qk loop: the shortest backward-branching region containing >=8 fmla
best=None
for i,l in enumerate(lines):
    if re.search(r'\tb\.ne\t',l) or re.search(r'\tb\tnz\t',l):
        # find preceding label that is the branch target
        m=re.search(r'\tb\.(ne|ge|lt|gt|le|hi|hs|lo|ls|eq)\t\.LBB\d+_\d+',l.strip())
        if not m: continue
        tgt=re.search(r'\.LBB\d+_\d+',l).group(0)
        # find label line
        for j in range(i-1,max(0,i-400),-1):
            if lines[j].strip().startswith(tgt+':'):
                region=lines[j:i+1]
                nf=sum('fmla' in x for x in region)
                if nf>=8:
                    cand=(nf,len(region),j,i,region)
                    if best is None or (nf/len(region))>(best[0]/best[1]): best=cand
                break
for tag,lab in (('fn=',''),):
  pass
if best:
    nf,n,j,i,region=best
    ldr=sum(1 for x in region if re.search(r'\tldr\t',x))
    ldp=sum(1 for x in region if re.search(r'\tldp\t',x))
    str_=sum(1 for x in region if re.search(r'\tstr\t',x))
    stp=sum(1 for x in region if re.search(r'\tstp\t',x))
    ld1=sum(1 for x in region if 'ld1r' in x or 'ldr q' in x)
    dup=sum(1 for x in region if re.search(r'\tdup\t',x))
    tot=len(region)
    print(f"hot loop: {nf} fmla / {tot} insns  ({nf/tot*100:.1f}% fmla)")
    print(f"  ldr={ldr} ldp={ldp} ldr-q/ld1r={ld1} str={str_} stp={stp} dup={dup}")
    print("  --- body:")
    for x in region: print("   ",x.strip())
