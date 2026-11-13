# Task B — MiniCPM3 shipped-build prefill margin: status and what actually blocks it

**Updated 2026-11-13.** Task B was "close MiniCPM3's shipped-build prefill deficit by landing the
measured bit-exact margin (row-paired attention −95 ms, `E_*` ~−55, cast fold ~−39,
value-rowmajor+row-fold ~−35, quant reuse ~−11, vs a **+63.2 ms** deficit)". This file records what
was found, because the honest outcome is **blocked on a tree merge, not on a missing lever**. The
three source snapshots are now committed locally in `~/tinygrad` as `codex/freeze-tg-exp-attnnpu-20261113`
(`47783ca7`), `codex/freeze-tg-exp-h5-20261113` (`bad06095`), and
`codex/freeze-tg-decode-all-20261113` (`518ea2db`). They are not pushed yet, and no tree was merged.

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

⇒ **No single tree has both the prefill-margin levers and the fp16 attention path.** That is the
real blocker: the two halves of the MiniCPM3 story were developed in different worktrees and remain
unmerged. Their exact source snapshots are now preserved in the local branches listed above; the
plain source directories remain unchanged and still have no `.git` themselves.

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

`tg-exp-h5` has the parameters on **all four** (8 occurrences of the signature), so it is the tree
where those models load.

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
| **push the three freeze branches to the remote** | local commits still share the SD-card failure risk |
| **merge the five prefill-margin levers into `tg-exp-attnnpu`** (or merge the fp16 path into `tg-exp-h5`) | no single tree has both halves |
| carry `grouped=`/`decode_pool=` on all four pack functions in whichever tree becomes canonical | otherwise MiniCPM4/Gemma2/erf-GELU models cannot load |
| keep the `onpu/mla.py` label census satisfied | the guard exists to stop unverified MLA paths running silently |
| then one sandwich window: RKLLM pass → cool → oNPU exact arm → cool → RKLLM pass | same-window comparison, which is the only admissible form |

Estimated: the merge is small (5 levers are already implemented and tested in h5/h1/h4x; the
signature fix is 4 function signatures), but it is **tree surgery**, and it must be verified with the
CPU goldens before any hardware run. That is why B is **not** done in this session: attempting it as
a benchmark run would have produced a number from a tree that cannot load the model.

## 6. What B would deliver if the merge lands

The shipped exact-FP32 build is **+63.2 ms** behind (soak6: 1466.1 vs 1403.0). The five levers sum,
in isolated A/Bs, to roughly −235 ms — but **overlap must be measured, never summed**, and single
window A/Bs of this size were previously shown to be unreliable (the FFN fold measured −43.7 ms in
one window and ~−6 ms end-to-end). So the realistic expectation is "some fraction of −235 ms", and
the measurement plan is: land each lever ON, one sandwich window, then report the *measured*
delta per lever with its own ABBA pair.
