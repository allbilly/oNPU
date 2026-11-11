# `ONPU_MLA_PROJ_F32W` — hardware ABBA A/B (2026-11-11 14:23–14:42)

Tree `/home/orangepi/tg-exp-h5` = soak-v4 tree (`tg-exp-h4`) + FP32-prepacked MLA projection weight
table (selector 3, default-OFF flag). Control = same tree, same env, flag unset.

| order | arm | TTFT | projection label | ids |
|---|---|---:|---:|---|
| 1 | F32W-OFF | 1528.5 ms | 236.1 ms / 124 | 64/64 ✓ |
| 2 | F32W-ON | **1505.3 ms** | **204.9 ms / 124** | 64/64 ✓ |
| 3 | F32W-ON2 | **1516.5 ms** | — | 64/64 ✓ |
| 4 | F32W-OFF2 | **2448.4 ms** (VOID) | — | 64/64 ✓ |

**The fourth arm is void and must not be used.** Its 3rd warmup trial took **109.9 s** (vs ~94 s in
the other arms) and finished with the NPU at the 800 MHz step, and the measured trial then read
2448.4 ms with decode 4.15 tok/s. That is the known `AGENTS.md` failure mode (checkpoint evicted /
file-backed weights stalled) — it is 34 % below every other arm on decode tps too, so it is a
whole-machine stall, not a TTFT-only effect. Excluded with the recorded evidence, not silently.

Consequence: this is **not** a clean 2-vs-2 ABBA contrast. The valid number is the **adjacent pair**
OFF 1528.5 → ON 1505.3 = **−23.2 ms**, with the second ON arm (1516.5) sitting between the two,
consistent with the same direction. A fresh re-pair is required before this lever is quoted in a soak.

Label-level evidence (the mechanism, and the strongest number here):
`CPU:rockchip_cpu_mla_projection` **236.1 → 204.9 ms = −31.2 ms** over 124 calls
(1903 → 1652 µs/call, −13.2 %). The label says the host kernel is genuinely cheaper; label sum
1518.5 → 1494.9 (−23.6 ms), which brackets the adjacent-pair wall delta.

CPU proof (this tree, real tinygrad kernel path, `../proj-f32w/check_real_path.py`):
**uint32-identical** output vs the shipped path on both production shapes (0 mismatched of 819,200
query + 819,200 value) and on rows ∈ {7, 1}; 26 + 50 CPU tests pass. Offline C-harness:
1.833–1.839 → 1.511–1.541 ms/call (−16.9 %), 63 % → **76 % of the 2.00-FMLA/cycle A76 roofline**.

Note the offline harness predicted −40 ms and hardware delivered −23…−31 ms: production carries
~0.05–0.25 ms/call of pool-dispatch overhead the harness does not model, and the window drifted.
Take **−23 to −31 ms** as the leverage, not −40.

Files: `F32W-{OFF,ON,ON2,OFF2}.json` (arm reports incl. `source_sha256`, clocks, ids, per-trial
TTFT and the stall evidence), `off1/on1/on2/off2.log` (exact env + command). Tree changes are
bundled in `../proj-f32w/`.
