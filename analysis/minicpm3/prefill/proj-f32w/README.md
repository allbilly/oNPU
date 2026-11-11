# proj-f32w — prepack the MLA projection weights as FP32 (bit-exact, −17 %, 63 %→76 % roofline)

The MLA projection kernel's only remaining per-call overhead was the FP16→FP32 conversion
(`fcvtl`) of every 4-wide weight vector: 4 `fcvtl` + 4 `ldr d` per 2-k step, against 32 `fmla`.
Converting the weight table ONCE at prepare time costs 10.4 MB of DRAM (the weight table is
`heads×columns×depth` fp16 = 5.2 MB; the fp32 copy is 10.4 MB) and removes both instructions from
the hot loop: each weight load becomes a single `ldr q`.

**Bit-exactness is exact, not approximate**: an fp16 value converted to fp32 by the compiler is the
*same number* the kernel's `fcvtl` produced, so the multiply/accumulate sees identical operands.
Verified as uint32-identical output (`check_f32.c`): **0 mismatched elements** of 1,310,720
(query shape) and 327,680 (value shape), on both shapes, against the shipped kpair kernel.

| variant | query ms/call | value ms/call | GMAC/s | % of 4-core roofline |
|---|---:|---:|---:|---:|
| kpair (shipped, fp16 table + `fcvtl`) | **1.833–1.839** | 1.821–1.823 | 45.8 | 63 % |
| **kpair + FP32 weight table (this)** | **1.511–1.541** | **1.519** | **54.4–55.5** | **75–77 %** |

−16.9 % per call, interleaved repeats (VAR=0/1 alternating, 7 reps, min-of).
Extrapolated to production: projection label 236.0 ms / 124 calls → **≈196 ms**, i.e. **−40 ms**
prefill TTFT (production is 2–3 % behind the harness because of pool dispatch, so expect −36…−40).

## Cost / risk notes

- **Extra resident memory: +310 MiB (CORRECTED — an earlier revision of this file said +2.6 MB,
  which was wrong by ~120×).** The absorbed projection tables are `heads×(key_columns×key_depth +
  value_columns×value_depth)` = 40×(256×64 + 64×256) = 1,310,720 elements per block = 2,621,440 B
  fp16, and the fp32 copy is 5,242,880 B ⇒ **+5,242,880 B per block × 62 blocks = +325,058,560 B
  (+310 MiB)**. Independently confirmed by the hardware arms: `cpu_mla_projection_packed_weight_bytes`
  162,529,280 (flag off) → 487,587,840 (flag on) = +325,058,560, and peak RSS
  9,303,347,200 → 9,718,030,336 (+414,683,136 B ≈ +395 MiB, the extra over the tensor delta being
  allocator/page overhead). This matters: the box peaks ~9.3 GB without it and the soak scripts
  hold ~14 GB, so **the memory budget must be checked before this lever is promoted to a soak.**
- The conversion must happen in the existing prepare path (`CPUMLAProjections` weight realise) so
  that it is not on the prefill critical path; it is a pure `.float().contiguous()` on a CPU tensor
  (measured 0.24 ms per table at 10 GB/s — negligible, and once per model).
- Flag-off must keep the fp16 table to stay byte-identical.

Files: `src_f32.c` (harness kernel copy with `project_part_f32w8`), `check_f32.c` (the uint32
equality proof), `proj_f32_bench.c` (the interleaved timing harness).

NOT YET WIRED into a tree: this is the offline proof. Next step is the tree patch
(`rockchip_mla_cpu.py` weight dtype + `rockchip_mla_projections.py` prepare) behind a default-OFF
flag, then the usual CPU tests + a hardware ABBA arm.
