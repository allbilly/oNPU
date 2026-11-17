# MiniCPM3-4B prefill — oNPU vs RKLLM in two tables (CPU, then NPU)

**Status (2026-11-14): scoped decomposition for the named `F32W2-ON1` run, not a current
competitor verdict.** Use the five strict-clock cohort range in `FINAL_SPEED_VERDICT.md` for the
shipped-build result; do not mix this profile's phase rows with another cohort.

**One canonical run for every oNPU number**: `analysis/minicpm3/prefill/arms/F32W2-ON1/profile.jsonl`
(prefill line, `submits=932`), wall **1488.0 ms**, tree `tg-exp-h5`, all 8 bit-exact levers
(`ONPU_INT8_ROW_FOLD`, `ONPU_MLA_VALUE_ROWMAJOR`, `ONPU_MLA_ATTN_ROWS=2`, `ONPU_PREFILL_QUANT_SHARE`,
`ONPU_PREFILL_RESIDUAL_FUSE`, `ONPU_MLA_PROJ_BLOCKED`, `ONPU_MLA_PROJ_KPAIR`,
`ONPU_MLA_PROJ_F32W`).

**Counter distinction:** this profile row records **932 submits / 2,802 tasks**. Its matching
`minicpm3-backend.json` separately reports **934 captured NPU program calls** (780 on dom0 + 154 on
dom1), and the native NPU label profile also totals 934 calls. The retained artifacts do not explain
the two-call difference; these counters have different names and must not be treated as interchangeable.

**One canonical competitor source for every RKLLM number**:
`analysis/minicpm3/rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl` (each has 12,890 submit
event rows with `t0_ns`/`t1_ns`/`hw_ns` around every ioctl) + `rkllm-regs/DISPATCH.md` (decoded
40-byte task descriptors and 4.38 M regcmd words) + `vendor-timing/VERIFY.md`. Trial 2's summary
counters disagree with its event rows; the row-based derivation and discrepancy are documented in
`VERIFY.md`.

oNPU label reconciliation: CPU **969.252** + NPU **466.317** + copies **42.119** =
**1477.687 ms** vs wall **1488.0 ms**, a **10.313 ms (0.69%)** residual.

For RKLLM, each trial's submits are split by `core_mask`; `gap_i = t0(i+1) − t1(i)` is summed within
each of the three streams, and the reported value is the **mean of those three per-core gap sums**:
**634.359 / 630.002 / 673.973 ms** (trial mean **646.111 ms**). Per-core `hw_ns` busy means are **780.806 /
778.065 / 773.579 ms** (mean **777.483 ms**). Their means sum to **1423.595 ms**, versus mean
JSONL span **1449.062 ms**; the **25.468 ms** residual is unallocated by these two estimators.
These are not a reconciled vendor host/device wall decomposition.

---

# TABLE 1 — CPU labels and vendor mean per-core inter-submit gap sums

The oNPU values below are direct sums from the canonical profile. For each RKLLM trial, gaps between
consecutive submits are summed separately within each `core_mask` stream; the table reports the mean
of the three per-core sums, then averages across trials. The destination submit's domain and task
count define the buckets. A gap is a measured interval, not a direct measurement of a named CPU
operation or a complete host-phase total; keep the two ledgers distinct. Summing all three core
streams instead would be about 1.89–2.02 seconds and is not a wall-time phase.

| oNPU CPU profile labels | ms | calls |
|---|---:|---:|
| `CPU:rockchip_cpu_mla_fused_attn` | 467.581 | 62 |
| `CPU:rockchip_cpu_mla_projection` | 197.492 | 124 |
| all other `CPU:` labels | 304.179 | — |
| **CPU label total** | **969.252** | — |
| `COPY:` labels, separate from CPU | **42.119** | 1434 |

**RKLLM mean per-core gap sums, averaged over the three trials:**

| destination-submit group | mean gap ms | interpretation |
|---|---:|---|
| `dom0`, `task_number=6` | 276.595 | measured gap bucket; work not individually attributed |
| `dom0`, `task_number=12` | 92.376 | measured gap bucket; work not individually attributed |
| `dom0`, `task_number=3` | 28.739 | measured gap bucket; work not individually attributed |
| `dom1`, all task counts | 248.401 | measured gap bucket; includes domain-switch intervals |
| **mean per-core gap sum** | **646.111** | **not a full host-phase total** |

The oNPU CPU-label total and RKLLM mean per-core gap sum have different boundaries, so their difference is not a
qualified CPU-winner measurement. The vendor trace shows QK/PV work on the NPU; the separate
softmax/attention share is not resolved by these gap buckets.

---

# TABLE 2 — NPU phase: emitted oNPU labels and RKLLM busy estimate

The current `F32W2-ON1` profile supports an emitted-label total, not the role allocation in the
older table.

| phase measure | oNPU ms | RKLLM ms | difference | basis |
|---|---:|---:|---:|---|
| **NPU phase** | **466.317** | **777.483** | **−311.2** | oNPU profile-label sum vs mean per-core `hw_ns` busy |

| emitted oNPU NPU label | dom0 ms / count | dom1 ms / count |
|---|---:|---:|
| `rockchip_int8_128_3840_768` | 21.158 / 52 | 4.017 / 10 |
| `rockchip_int8_1_24384_2560` | 0 / 0 | 5.854 / 3 |
| `rockchip_int8_1_320_2560` | 0 / 0 | 0.046 / 1 |
| `rockchip_int8_64_12288_2560` | 178.917 / 104 | 34.760 / 20 |
| `rockchip_int8_64_2560_2304` | 34.719 / 104 | 6.741 / 20 |
| `rockchip_int8_64_2560_2560` | 37.685 / 104 | 7.277 / 20 |
| `rockchip_int8_64_2560_4096` | 70.028 / 104 | 13.362 / 20 |
| `rockchip_int8_64_288_2560` | 11.571 / 104 | 2.261 / 20 |
| `rockchip_int8_64_512_2560` | 13.998 / 104 | 2.747 / 20 |
| `rockchip_int8_64_768_2560` | 17.749 / 104 | 3.426 / 20 |
| **domain totals** | **385.825** | **80.491** |

The domain totals sum to **466.317 ms** (profile category: 466.31666 ms). The RKLLM figure is a
per-core driver-busy estimate from three concurrent streams, not a role-by-role counterpart to the
oNPU emitted labels; the approximately **−311.2 ms** difference is indicative only.
The table's **934** counts are captured NPU label calls, not the profile row's **932 submits**; the
two-call difference is unresolved in the retained artifacts.

---

# BOTH TABLES TOGETHER

| resource measure | oNPU | RKLLM | delta | qualification |
|---|---:|---:|---:|---|
| CPU-label sum / mean per-core gap sum | **969.3 ms** | **646.1 ms** | — | different measurement boundaries; not a direct CPU comparison |
| NPU-label sum / per-core driver-busy mean | **466.3 ms** | **777.5 ms** | **−311.2** | different estimators; indicative, not role-by-role |
| copies | **42.1 ms** | not separately measured | — | do not combine with vendor gap buckets |
| wall | **1488.0 ms** | runner walls **1468.0 / 1446.1 / 1495.5 ms** | — | separate runs; not a paired same-window verdict |

The current artifacts support the oNPU emitted-label ledger and the vendor per-core busy estimate.
They do not support the former vendor host total or the former role-by-role NPU allocation. Use
`FINAL_SPEED_VERDICT.md` and the paired cohort records for build-qualified timing conclusions.

---

## Rules these tables obey

1. **Source and run scope are explicit.** oNPU comes from `arms/F32W2-ON1`; RKLLM values are
   reported per trace or as a three-trial mean.
2. **No cross-resource bucketing.** CPU labels, NPU labels, copies, vendor inter-submit gaps, and
   vendor per-core busy sums retain their separate definitions.
3. **Measured vs estimated is marked.** Vendor attention/softmax work is not split from raw gap
   buckets unless a named artifact supports that split.
4. **Per-core vs span is shown, not forced to reconcile.** The raw vendor estimates leave a
   19.5–35.8 ms residual per trial; its cause is not assigned here.
5. **Additive reconciliation is claimed only for oNPU labels** (0.69% residual).
6. **Roofline values are separate model-based analysis**, not measured savings in this table; see
   `../roofline-correction/README.md`.

Sources: `arms/F32W2-ON1/profile.jsonl` (oNPU CPU+NPU+copies), `arms/F32W2-ON1/minicpm3-backend.json`
(wall, clocks, ids), `rkllm-regs/vendor-timing/vendor_submits_{1,2,3}.jsonl`,
`rkllm-regs/vendor-timing/VERIFY.md` §2–§4, `rkllm-regs/DISPATCH.md` §2–§3,
`../attn3-b/` + `../roofline-correction/` (attention component split and the causal correction),
`../f32w2-hw/README.md` (the fresh −36.8 ms ABBA), `../attn6/fmla_bench.c` (2.00 FMLA/cycle ceiling).
