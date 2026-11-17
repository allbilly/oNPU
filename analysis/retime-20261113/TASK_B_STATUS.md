# Task B — MiniCPM3 shipped-build prefill margin: status and what actually blocks it

**Updated 2026-11-15.** The H5 candidate worktree contains all five exact-FP32 prefill-margin levers
and the four grouped/decode-pool packer signatures. Its last recorded focused CPU suite reports
**121 passed, 6 skipped, and 23 subtests**, but no retained transcript/source fingerprint ties that
result to the current dirty snapshot (four tracked local modifications); this is not current-tree
qualification. The exact retime runner now has an opt-in, fail-closed H5 gate for backend path,
profile/device/context and all four warmed MLA capture censuses, with fixture coverage. No actual
candidate API status receipt has been captured through that gate. A passing receipt will also bind
the candidate's Git commit, tracked diff and non-ignored untracked files by hash. No new MiniCPM3
hardware cohort has run, so the integrated margin is not qualified. The divergent FP16-attention
experiment remains separate/default-OFF and is not needed to test the exact-FP32 path.

---

## 1. Where the levers actually live (measured, not assumed)

Each tree was scanned for the five prefill-margin levers **and** the `grouped=`/`decode_pool=`
signature fix in `rockchip_gelu_ffn.py`:

| tree | 5 margin levers | all four pack fns accept `grouped=` | `ONPU_ATTN_FP16_NPU` |
|---|---|---|---|
| `tg-decode-all` (benchmark tree) | **0 / 5** | ❌ | ❌ |
| `tg-commit` (decode-win branch) | **0 / 5** | ❌ | ❌ |
| `tg-exp-h1`, `tg-exp-h4x`, `tg-exp-h5` | **5 / 5** | ✅ **h5 only** | ❌ |
| `tg-exp-attnnpu` (the fp16 win tree) | **0 / 5** | ❌ | ✅ |
| `tg-minicpm3-candidate` (`codex/minicpm3-h5-candidate-20261114`) | **5 / 5** | ✅ | ❌ |

⇒ A source scan finds all five margin levers and all four packer signatures in the exact-FP32 H5
candidate. The last recorded CPU pass is not tied to the current dirty snapshot. The runner now
rejects H5 timing unless the selected backend and warmed MiniCPM3 MLA label census are present, but
that gate still needs an actual candidate API run; a passing receipt will include a hash of the
candidate's Git and dirty source snapshot. The FP16 path remains separate/default-OFF because its
output divergence is unexplained; do not combine its timing with this candidate or treat a source
merge as a quality fix.

## 2. The precise bug that stops a retime on the benchmark tree

`tg-decode-all/tinygrad/llm/kernels/rockchip_gelu_ffn.py:761` calls

```python
packed,scales=pack(raw,sa,weight_scales,tiles,capacity,self.down.depth,depths,
                   math.prod(x.shape[:-1]),
                   pool=self.pool,input_scale=self.down.input_scale,
                   grouped=grouped_groups,decode_pool=decode_pool)
```

but in that tree only `pack_swiglu_projection` accepts `grouped`/`decode_pool`; the other three
(`pack_legacy_swiglu_projection`, `pack_gelu_projection`, `pack_erf_projection`) do not. So any model
routed through those paths dies with

```
pack_legacy_swiglu_projection() got an unexpected keyword argument 'grouped'      # MiniCPM4
pack_gelu_projection() got an unexpected keyword argument 'grouped'              # Gemma2
```

`tg-exp-h5` and the isolated retime candidate have the parameters on **all four**. The regression
test in the candidate exercises grouped/decode-pool forwarding on all four wrappers.

## 3. What was attempted, and how each attempt failed (all recorded)

| attempt | tree | result |
|---|---|---|
| standalone `extra.rockchip.benchmark_inference` with the leaf env | `tg-decode-all` | `RuntimeError: cycle detected in assign graph` |
| app API, `ROCKCHIP` profile, MiniCPM4 | `tg-decode-all` | `pack_legacy_swiglu_projection() … unexpected keyword argument 'grouped'` |
| app API, `ROCKCHIP` profile, Gemma2 | `tg-decode-all` | same, on `pack_gelu_projection` |
| app API, `ROCKCHIP` profile, Gemma2 | `tg-exp-h5` | load refused: `Rockchip NPU is owned by another worker` (the flock, not the model) |
| app API, `ROCKCHIP` profile, MiniCPM3 | `tg-exp-h5` | `ValueError: This model's warmed MLA native execution was not initialized` |

The last one is the informative failure: `onpu/mla.py:75` verifies that the warmed MLA native
captures match an exact label census (`rockchip_int8_swiglu_pack` 62, `cpu_mla_softmax` 62,
`cpu_mla_projection` 124, `cpu_mla_qk` 62, `cpu_mla_pv` 62). `tg-exp-h5` does not produce that
census for MiniCPM3, so the app refuses to load rather than run an unverified path. **That is a
correctness guard, not a bug to route around.**

## 4. Single-owner fact worth recording

The NPU is guarded by `fcntl.flock(..., LOCK_EX|LOCK_NB)` on `/tmp/rk3588_npu_submit.lock`
(`ops_rockchip.py:520`) and raises `Rockchip NPU is owned by another worker` on conflict. Two app
instances therefore cannot coexist, even on different ports — the second one's *model load* fails,
not its HTTP bind. Any retime script must kill the previous app and verify the lock is free:

```bash
python3 -c "import fcntl;f=open('/tmp/rk3588_npu_submit.lock','a');\
f.flock(f,fcntl.LOCK_EX|fcntl.LOCK_NB);print('FREE')"   # BlockingIOError ⇒ busy
```

## 5. So what has to happen before B can produce a number

| step | why |
|---|---|
| keep the FP16 tree separate/default-OFF until its divergence is explained | the output failure is post-prefill and its cause is unidentified |
| use the H5 exact-FP32 candidate worktree, which has all five levers and pack signatures | The last recorded CPU suite reports 121 passed, 6 skipped, and 23 subtests, but no retained transcript/source fingerprint ties it to the current dirty snapshot (four tracked local modifications); the original `tg-decode-all` copy remains unchanged |
| run the exact retime runner with `--require-h5-minicpm3` and retain its API status receipt | the new gate checks the selected backend plus all four warmed JIT censuses and selected-pool projection dispatch before timing |
| then run a pre-registered same-window cohort: RKLLM pass → cool → oNPU exact arm → cool → RKLLM pass | only a matched cohort can establish the combined margin |

The last recorded CPU suite result is not current-tree qualification. B remains open for an actual
candidate API status/census receipt and the matched hardware cohort; the FP16 merge is intentionally
not part of this work.

## 6. What B would deliver if the merge lands

The shipped exact-FP32 build's historical strict-bucket cohorts lose prefill by **+64.7…+183.7 ms**.
The five levers have separate measurements; their deltas are **not additive**. The last recorded
candidate suite reported CPU-golden passes, but its result is not tied to the current dirty snapshot;
only a retained gated candidate API status/census receipt followed by a matched hardware cohort can
establish the integrated result.
