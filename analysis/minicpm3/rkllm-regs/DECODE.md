# RKLLM MiniCPM3 prefill — captured task/register program decoded

Status: **first calibration complete** on `bo-live/` (2026-11-10 14:4x, verifier, offline CPU only).
Parser: `/home/orangepi/oNPU/scripts/parse_rkllm_regs.py`. Raw JSON: `/tmp/tasks-decoded-live.json`
(1.5 GB with all word lists; rerun for a lean copy). Capture files were treated read-only.

## TL;DR

1. The regcmd word format is **`(target << 48) | (value << 16) | reg`** (register offset in the
   low 16 bits), exactly oNPU's `_cmd()`/`int8_body()` convention. The emitted register
   order is byte-for-byte the same as oNPU's `_MATMUL_REGISTERS` sequence (108 words/task).
2. Full calibration on a clean task: gem1 task0 = **q_a matmul, m=2, n=256, k=2560**. The
   vendor word list is reproduced by oNPU's `int8_body(2,256,2560)` modulo exactly the
   **16 SDK A16/C4 override registers** oNPU already implements in `int8_sdk_body()`.
   => the base recipe engine is understood; what is missing for deep-K is the **M scheme**.
3. The capture's geometry families (per-core n, k) are: q_a 256x2560, kv_a 96x2560, q_b 1280x768,
   gate+up 2144/2144/2112x2560, attn_output 864/864/832x2560, ffn_down 864/864/832x**6400**,
   plus unidentified 1696x256 (and 1728x256) and 8128x2560 families. **Note:** ffn_down is one
   k=6400 task in the vendor plan (no 4096+2304 k-split), and kv_a is 288 total, not 320.
4. M buckets observed per family: common set {1,2,4,6,8,10,12,14,16,24,32,40,48,56,64,96,128},
   truncated at a k-dependent maximum: **k=768/256 -> 128, k=2560 -> 48, k=6400 -> 16**.
   Large-M tasks use a *different* encoding of the surface-stride registers than the linear SDK
   formulas (task 7/8/9 below). **This is the vendor deep-K M scheme that oNPU's formula
   extension is missing.**
5. `bo-live/` is structurally complete (90,894/90,894 tasks contained, word arrays populated) but
   it is a **live multi-run arena** (per-layer slots overwritten across runs), so the exact
   submitted 128-token program cannot be reconstructed from it. The deterministic `bo/` +
   `submits/` capture is required for the definitive dispatch/M sequence (see last section).

## 1. Data layout (verified)

* `regtask` BO = array of 40-byte `struct rknpu_task` (`<IIIIIIIIQ`):
  flags, op_idx, enable_mask, int_mask, int_clear, int_status, regcfg_amount,
  regcfg_offset, regcmd_addr (u64). gem1 = domain 0, gem5 = domain 1, 1,818,624 B each
  (45,465 slots).
* `regcmd` BO = array of 8-byte words; gem2 = domain 0 (35,086,336 B), gem6 = domain 1.
* Observed task fields: `flags=0` everywhere; `op_idx` in {0 (75,690 tasks), 1};
  `enable_mask` in {0xd (83,064), 0x18}; `int_mask=0x300`, `int_clear=131071`,
  `int_status=0`; `regcfg_offset=0`; `regcfg_amount` histogram
  {108: 70,584, 69: 7,770, 12: 7,092, 20: 2,994, 19: 750, 17: 900, 13: 462, 18: 102,
  16: 156, 23: 6, 24: 18, 9: 60}. Only `amount>=100` tasks are matmul programs (108 words).
* `regcmd_addr` is a **sign-extended 32-bit IOVA**, not a CPU/obj pointer: domain 0 tasks
  carry `0xffffffff_fdcae000 + k*0x380`, domain 1 `0xffffffff_fdcce000 + k*0x380`
  (0x380 = 112 words stride; 108 used + 4 pad). Containment: **90,894 / 90,894 tasks
  (100%)** resolve into gem2/gem6 using the DMA bases from `capture/vendor-alloc-log.txt`.
* Word decode: `target=(w>>48)&0xffff`, `value=(w>>16)&0xffffffff`, `reg=w&0xffff`.
  Targets seen: 0x201 (CNA 1,897,995 words), 0x1001 (DPU 2,025,582), 0x801 178,935,
  0x101 61,677, 0x41/0x81 45,447 each, 0x8193 70,080. Non-zero words: 4,325,163/4,385,792.
* Register meanings come from `~/npu/docs/rk3588_trm.md` (RKNN_CNA/RKNN_DPU blocks);
  decode of m/n/k below uses the TRM field layouts, not guesses.

## 2. Calibration case: task 0 = q_a (m=2, n=256, k=2560)

Task 0 (gem1, op_idx 0, enable 0xd, amount 108, regcmd domain 0 offset 0):
0x1024 channel=2560 (real=2559), 0x1030 weight_bytes=655,360=2560*256,
0x1034 bytes/kernel=2560, 0x1038 low16=256, 0x1020 width=2/height=1,
0x1028=2, 0x1080=-3m, 0x1044=80=m*k/64, 0x4024=32=m*16, 0x4030=m-1,
0x40c0=256=m*128, 0x1084 width=2. m=2 is the 2-token smoke/bench prompt; n=256 is
768/3 (per-core slice); k=2560 is q_a's input depth.

Comparing the vendor list against `int8_body(2,256,2560)` gives **the same length (108),
the same register order, and identical values on every register except these 16**
(these are precisely oNPU's SDK A16/C4 overrides from `int8_sdk_body`, with the m-value
now known to be the row count):

| reg | oNPU `int8_body(2,256,2560)` | vendor | semantic (TRM) |
|---|---|---|---|
| 0x100c | 0x20000000 | 0x0 | feature surface reserved/A16 mode |
| 0x1010 | 0x30 | 0x20 | cna_conv_con2 kernel_group (A16: 32) |
| 0x1020 | 0x00010002 | 0x00020001 | data_size0: width,height (M in width) |
| 0x1028 | 0x1 | 0x2 | data_size2 dataout_width = m |
| 0x1040 | 0x75 | 0xb1 | cbuf_con0 banks: (12-banks)<<4 \| banks, banks=ceil(m*k/32768) |
| 0x1044 | 0x28 | 0x50 | cbuf_con1 data_entries = m*k/64 |
| 0x107c | 0xa0 | 0x8 | fc_data_size = m*4 |
| 0x1080 | 0x0 | 0x0ffffffa | = -3m |
| 0x1084 | 0x00010002 | 0x00020001 | fc_data_size0: dma_width,dma_height (M in width) |
| 0x3014 | 0x00010000 | 0x1 | dataout = m-1 |
| 0x4024 | 0x10 | 0x20 | dpu_data_cube_width = m*16 |
| 0x4030 | 0x0 | 0x1 | data_cube_height = m-1 |
| 0x4034 | 0x1 | 0x0 | dst_surf_stride = 0 |
| 0x4038 | 0x003f003f | 0x0 | crop = 0 |
| 0x405c | 0x00010000 | 0x1 | = m-1 |
| 0x40c0 | 0x80 | 0x100 | surface = m*128 |

Conclusion: the vendor uses the **SDK A16/C4 recipe family** (not the default `int8_body`
recipe) for every captured task, and oNPU already owns that code path
(`int8_sdk_body` / `int8_sdk_bodies` / `int8_sdk_decode_body`). For m=2 all 16 values are
linear in m and match those helpers' formulas. The remaining unknown is the **large-M
branch** of the same family (next section), which is exactly where the "formula extension
timed out" happened.

## 3. Geometry families (decoded, per-core slices)

| family (per task) | implied op | per-core n split | k | max m bucket | tasks in bo-live |
|---|---|---|---:|---:|---:|
| n=256, k=2560 | q_a (768 total) | 256*3 | 2560 | 48 | 2,418 |
| n=96, k=2560 | kv_a (**288** total, not 320) | 96*3 | 2560 | 48 | 2,418 |
| n=1280, k=768 | q_b (3840 total) | 1280*3 | 768 | 128 | 3,162 |
| n=2144/2144/2112, k=2560 | gate+up, one 6400-wide projection | 2144+2144+2112 | 2560 | 48 | 3,224 |
| n=864/864/832, k=2560 | attn_output (2560) | 864+864+832 | 2560 | 48 | 1,612 (+806) |
| n=864/864/832, k=6400 | ffn_down (2560) | 864+864+832 | **6400 (one task)** | 16 | 1,116 (+558) |
| n=1696 (and 1728), k=256 | unidentified (MLA k/v projection?) | per-core split unknown | 256 | 128 | 2,108 + 1,054 |
| n=8128, k=2560 | unidentified (lm_head shard candidate) | - | 2560 | 48 | 78 |

Notable vs the task brief: the vendor does **not** split ffn_down into k=4096+2304 tasks
(it issues one k=6400 task per core) and kv_a totals 288 columns rather than 320. The
gate+up family indicates gate and up are separate 6400-column matmuls (per-core 2144),
not one fused 12800-wide task.

M bucket table per family (observed): {1,2,4,6,8,10,12,14,16,24,32,40,48,56,64,96,128},
truncated at max m = 48 for k=2560, 16 for k=6400, 128 for k=768/256. The products
m*k at the truncation point are 122,880 / 102,400 / 98,304 / 32,768 bytes — consistent
with an **A-tile budget of roughly 120-128 KB** plus an M cap of 128. A 128-token prompt
therefore cannot be one m=128 task for the k=2560 and k=6400 families; it must be served
by several M chunks (e.g. 48+48+32). Confirming the exact chunk sequence is the job of
the deterministic `bo/` capture (task_start/task_number per submit).

### Large-M tasks use a different surface encoding (the missing recipe)

Tasks 7 (m=46), 8 (m=50), 9 (m=28) of q_a vs task 0 (m=2), same family n=256 k=2560:

| reg | m=2 | m=46 | m=50 | m=28 | note |
|---|---|---|---|---|---|
| 0x1020 | 0x00020001 | 0x002e0001 | 0x00320001 | 0x001c0001 | width=m, height=1 (same rule) |
| 0x1040 | 0xb1 | 0x84 | 0x84 | 0x93 | bank split changes with m |
| 0x1044 | 0x50 | 0x730 | 0x7d0 | 0x460 | data_entries = m*k/64 (same rule) |
| 0x107c | 0x8 | 0x60 | 0x60 | 0x80 | NOT m*4 for large m |
| 0x1080 | 0x0ffffffa | 0x32 | 0x2e | 0x64 | NOT -3m for large m |
| 0x4024 | 0x20 | 0x600 | 0x600 | 0x800 | NOT m*16 for large m |
| 0x40c0 | 0x100 | 0x3000 | 0x3000 | 0x4000 | NOT m*128 for large m |
| 0x3014/0x4030/0x405c | m-1 | m-1 | m-1 | m-1 | same rule |
| lhs/dst addr | base | base+0x320 | base+0x320 | base+0x640 | chunk row start * 16 bytes |

The 0x320/0x640 address steps are 50*16 / 100*16, i.e. the A16 surface advances 16 bytes
per row, so these tasks are M-chunk instances at row offsets 0/50/100. The registers
0x1040/0x107c/0x1080/0x4024/0x40c0 are the values our formula extension got wrong; they
must be fitted from the deterministic capture per (k, m) before an m=48..128 deep-K task
can be built.

## 4. Verbatim register words (one instance per decoded geometry)

Format: raw 64-bit word hex (without the 0x prefix), 6 per line, in the emitted order
(matches `_MATMUL_REGISTERS`). All instances are m=2 from the smoke run in `bo-live/`.

**task 0 — q_a — per-core 768x2560 (m=2, n=256, k=2560)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020109ff0a001024 0201000000021028 020100000002102c
  0201000a00001030 020100000a001034 0201010101001038 0201000000b11040 0201000000501044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 020100000a001088 0201000000001100 0201000000001104 0201163360001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 0801000000ff3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  100100ff00ff403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 1001000000ff4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 66 — q_b — per-core 3840x768 (m=2, n=1280, k=768)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020102ff03001024 0201000000021028 020100000002102c
  0201000f00001030 0201000003001034 0201010105001038 0201000000b11040 0201000000181044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 0201000003001088 0201000000001100 0201000000001104 0201165160001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 0801000004ff3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  100104ff04ff403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 1001000004ff4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 117 — kv_a — per-core 288x2560 (m=2, n=96, k=2560)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020109ff0a001024 0201000000021028 020100000002102c
  02010003c0001030 020100000a001034 0201010100601038 0201000000b11040 0201000000501044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 020100000a001088 0201000000001100 0201000000001104 0201167e60001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000005f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001005f005f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000005f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 200 — unidentified family (m=2, n=1696, k=256)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020100ff01001024 0201000000021028 020100000002102c
  02010006a0001030 0201000001001034 0201010106a01038 0201000000b11040 0201000000081044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201145f60001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 0201000001001088 0201000000001100 0201000000001104 0201169060001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000069f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 10011489e0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001069f069f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000069f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 234 — attn_output — per-core 2560x2560 (m=2, n=864, k=2560)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020109ff0a001024 0201000000021028 020100000002102c
  02010021c0001030 020100000a001034 0201010103601038 0201000000b11040 0201000000501044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 020100000a001088 0201000000001100 0201000000001104 0201169da0001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000035f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001035f035f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000035f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 300 — gate+up — per-core 6400x2560 (m=2, n=2144, k=2560)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020109ff0a001024 0201000000021028 020100000002102c
  02010053c0001030 020100000a001034 0201010108601038 0201000000b11040 0201000000501044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 020100000a001088 0201000000001100 0201000000001104 02011701a0001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000085f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001085f085f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000085f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 344 — gate+up k-tail core (m=2, n=2112, k=2560)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020109ff0a001024 0201000000021028 020100000002102c
  0201005280001030 020100000a001034 0201010108401038 0201000000b11040 0201000000501044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201154960001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 020100000a001088 0201000000001100 0201000000001104 020117a920001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000083f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 10011573e0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001083f083f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000083f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

**task 432 — ffn_down — per-core 2560x6400 (m=2, n=864, k=6400)**
```
  0201000000b11040 0201000000001104 0201000000001100 020100000000100c 10010000000e4004 020100000000100c
  0201000000201010 0201000000091014 0201000200011020 020118ff19001024 0201000000021028 020100000002102c
  0201005460001030 0201000019001034 0201010103601038 0201000000b11040 0201000000c81044 02010000000b104c
  0201000100001050 0201000100001054 0201000100001058 020100010000105c 0201000000001060 0201000000001064
  0201000000001068 0201137560001070 0201000000001074 0201000f000f1078 020100000008107c 02010ffffffa1080
  0201000200011084 0201000019001088 0201000000001100 0201000000001104 020118f5a0001110 0201000000001140
  0201000000001144 0201000000001148 020100000000114c 0201000000001150 0201000000001154 0201000000001158
  020100000000115c 0201000000001160 0201000000001164 0201000000001168 020100000000116c 0201000000001170
  0201000000001174 0201000000001178 020100000000117c 0201000000001180 0201000000001184 0801000000013010
  0801000000013014 08010000035f3018 080100000000301c 0801000000003030 1001000001e4400c 1001800000004010
  1001000000004014 1001139fe0004020 1001000000204024 1001000000014030 1001000000004034 1001000000004038
  1001035f035f403c 1001000000534040 1001000000004044 1001000000004048 100100000000404c 1001000007fc4050
  1001000000004054 10010000035f4058 100100000001405c 1001000000534060 1001000000004064 1001000000004068
  100100000000406c 1001000003834070 1001000000004074 1001000000014078 100100000000407c 1001000000004080
  1001000000014084 1001000000004088 1001000000004090 1001000000004094 1001000000004098 100100000000409c
  10010000000040a0 10010000000040a4 10010000000040a8 10010000000040ac 10010000010040c0 10010000000040c4
  1001000000004100 1001000000004104 1001000000004108 100100000000410c 1001000000004110 1001000000004114
  1001000000004118 100100000000411c 1001000000004120 1001000000004124 1001000000004128 100100000000412c
```

## 5. Path to the definitive recipe (`bo/` capture)

When `analysis/minicpm3/rkllm-regs/bo/` and `submits/` land:

1. `python3 /home/orangepi/oNPU/scripts/parse_rkllm_regs.py --dir .../rkllm-regs --out /tmp/tasks.json`
   (auto-detects `bo/`; use `--bo-live` for this snapshot; `--verbatim 0,12,34` prints words).
2. Parse `submits/` submit structs (104 B, see NOTES.md) and map each submit's
   `task_obj_addr`/`task_base_addr` to the gem1/gem5 IOVAs, then `task_start..task_start+task_number`
   to task indices -> reconstruct the ordered (layer, op, core, m) plan.
3. For the deep-K families extract the *actually submitted* M sequence (expect chunks such as
   48+48+32 for k=2560, 16*8 for k=6400, 128 for k=768) and their full word lists; the
   registers in the "large-M" table above are the ones to fill into oNPU's recipe.
4. Diff those words against oNPU `int8_body` for the same (m,n,k) and record the final
   recipe; then the NPU phase can be replayed with M chunks (bit-exact by construction:
   int32 sums, rows independent) instead of the current 2x64-row tiling.

## 6. Reproduce

```
/home/orangepi/tinygrad/.venv/bin/python /home/orangepi/oNPU/scripts/parse_rkllm_regs.py \\
    --bo-live --out /tmp/tasks-decoded-live.json --verbatim 0,66,117,200,234,300,344,432
```
(`--dir` defaults to the rkllm-regs capture dir; the script picks `bo/` when present and
falls back to `bo-live/` only if asked or if `bo/` is absent.)

---

## 7. Deterministic capture (`bo/` + `submits/run1.jsonl`) — first structural decode

The deterministic dump landed while this note was being written; this section records
the first pass over it (my parser plus the `analysis/` scripts that appeared alongside
the dump; conclusions cross-checked between both).

**Capture shape:** `submits/run1.jsonl` = **12,890 submits / 25,765 task executions**
for one 128-token prefill. Rows executed per (n,k) family, summed over the capture:
q_a 23,808 = 62 layers x 3 cores x **128 rows**, i.e. the whole prompt goes through each
matmul once, but as **two 64-row chunks** (not as m=128 tasks).

**Per-core / per-chunk dispatch** (from the decoded submit trace, layer 1):

| op | submits (core masks) | tasks per submit | rows per chunk |
|---|---|---|---|
| q_a (n=256,k=2560) | 3 (mask 4,1,2) | 2: m=14 then m=50 (one 108-word program each) | 64 = 50+14 |
| q_b (n=1280,k=768) | 3 | 1: m=64 | 64 |
| kv_a (n=96,k=2560) | 3 | 2: m=14 + m=50 | 64 = 50+14 |
| attn_output (n=864/832,k=2560) | 3 | 2: m=14 + m=50 | 64 = 50+14 |
| gate+up (n=2144/2112,k=2560) | 3 per projection | 2: m=14 + m=50 | 64 = 50+14 |
| ffn_down (n=864/832,k=6400) | 3 | 4: m=4, m=20 + two continuation programs (20 and 12 words) | 64 = 4+20+20+20 |
| n=1696/1728, k=256 | 1 per core | 1: m=64 | 64 |

So the vendor does **not** use m=128 tiles either: it uses the same 64-row chunks as
oNPU but splits each chunk's deep-K matmul into an M-bucket pair (50+14 for k=2560,
20+20+20+4 for k=6400, single 64 for k<=768). This corrects the earlier assumption in
the task brief.

**Task chaining (new mechanism):** within a submit the vendor chains tasks: the first
task carries the full 108-word register program (the one calibrated in section 2), the
following tasks in the same chain are **incremental patch programs** of only 20 words
(they rewrite the M-dependent registers and the three addresses) and the chain ends
with a **12-word tail** program. The 4-word gap after each 108-word program
(stride 0x380 = 112 words) holds the PC link to the next chain element. oNPU currently
emits one full 108-word program per submit/task; adopting the delta-chain layout is a
concrete, bit-exact dispatch-change candidate (same NPU instructions, far fewer command
words per extra M chunk).

**Domain-1 helper block:** between layer op groups the trace shows a large repeated block
of domain-1 submits of `op_idx=1`, 69-word programs with tiny geometries
(m=1, n=64/96/128, k=96/64/128; ~9,920 executions). Their programs use a different
register block (`0x50xx`, `0x10/0x14/0x8` on targets `0x41/0x81/0x101`), so they are
NOT matmuls — they look like NPU-side weight/data preparation for the 188 MB domain-1
area. Their exact role is the main open item of the deterministic capture (see next).

**Known parser caveat (fixed in the script):** the two IOMMU domains have numerically
overlapping IOVA spaces (gem2 0xfdcae000..0xff92bfff, gem6 0xfdcce000..0xff94bfff), so a
regcmd address alone cannot identify its domain. The task BO does (gem1->gem2 dom0,
gem5->gem6 dom1); the parser now resolves by task BO first and the earlier
address-range-only classification is superseded.

**Next steps on the deterministic capture:**

1. Decode the 20-word continuation and 12-word tail programs register-by-register
   (which fields they patch; whether the 4-word tail PC link matches oNPU's PC
   tail layout) -> the exact delta-chain recipe.
2. Decode the `op_idx=1` 69-word dom1 programs (register block 0x50xx / targets
   0x41/0x81/0x101) and classify what the vendor prepares on the NPU per layer.
3. Reconstruct the ordered per-layer dispatch (104 submits/layer/chunk observed:
   ~21 domain-0 matmul submits + ~80 domain-1 helpers + extras) and compare against
   oNPU's 479 submits/prefill (3.74/token).

---

## 8. Exact deep-K M-split recipe (decoded from `bo/` chains)

The deterministic capture resolves the "large-M branch" completely. The vendor's
deep-K tasks are the same SDK A16/C4 family as the m=2 calibration, with the M
dimension split **inside a submit** into per-task chunks and the tasks chained with
oNPU's existing PC-tail mechanism.

### 8.1 Chaining (identical layout to oNPU's `ONPU_MERGE_SUBMITS` PC tails)

Each task's 112-word region = 108 command words + 4 tail words
(`0x0010` PC base address, `0x0014` PC register-amount, target `0x101`):

| tail word | chained task | chain end |
|---|---|---|
| `0x101/0x10` (PC_BASE_ADDRESS) | next task's regcmd IOVA, 16-aligned (`0x0101_<addr>_0010`) | `0` (no jump) |
| `0x101/0x14` (PC_REGISTER_AMOUNTS) | `ceildiv(next_words,2)+1` (108 words -> 55 = 0x37; 20-word continuation -> 11 = 0xb) | own count (0x37) |

The continuation programs are **incremental patches**: only the registers that change
for the next M chunk are rewritten (20 words for an m-bucket continuation, 12 for the
final tail), instead of a full 108-word program. Decoded 20-word continuation example
(ffn_down m=20, task idx541) writes exactly:
`0x100c=0x20000000, 0x1020=(m<<16)|1, 0x1028=m, 0x102c=m, 0x1040=banks,
0x1044=m*k/64, 0x1070=A row address, 0x1080=remaining_rows, 0x1084=(m<<16)|1,
0x1088=k, 0x1100=0, 0x1104=0, 0x1110=W address, 0x3014=m-1, 0x4004=0xe,
0x4020=dst row address, 0x4030=m-1, 0x4058=n-1, 0x405c=m-1`.

### 8.2 M-dependent register formulas (verified against every decoded task)

Per task, with `m` = this task's row count, `chunk` = rows of the whole submit's M
extent (64 in the capture), `n,k` = GEMM geometry:

| reg | value | evidence |
|---|---|---|
| 0x100c | `1<<29` when the submit splits M into >1 task, `0` for a single-task chunk | q_a pair (m=14/50) = 0x20000000; q_b single m=64 = 0 |
| 0x1010 | 0x20 (A16 kernel group) | all |
| 0x1020, 0x1084 | `(m<<16)    1` (M in the width field) | all |
| 0x1028, 0x102c | `m` | all |
| 0x1040 | `((12-banks)<<4)     banks`, `banks=ceildiv(m*k,32768)` | m=64,k=768 -> 0xa2; m=50,k=2560 -> 0x84; m=4,k=2560 -> 0xb1 |
| 0x1044 | `m*k//64` | m=50,k=2560 -> 0x7d0; m=4,k=6400 -> 0x190 |
| 0x107c | single-task chunk: `m*4`; split chunk: `64` (chunk rows) | q_b m=64 -> 0x100; split tasks -> 0x40 |
| 0x1080 | single-task chunk: `-3*m`; split chunk: `chunk - m` | q_a m=14 -> 0x32 (=64-14); m=50 -> 0xe (=64-50) |
| 0x3014, 0x4030, 0x405c | `m-1` | all |
| 0x4024 | `chunk*16` | m=14/50 -> 0x400 (=64*16); m=2 single -> 0x20 |
| 0x40c0 | `chunk*128` | split -> 0x2000 (=64*128); single m=4 -> 0x200 |
| 0x1070, 0x4020 | A/dst addresses advance by `row_start*16` (A16 surface: 16 bytes per row) | q_a m=14 at +0x320 = 50*16; down m=4 at +0x3c0 = 60*16 |

Everything else matches the calibration table (section 2). So the recipe is fully
formula-driven; oNPU's `int8_sdk_bodies` already implements the same `banks` formula
and A16 row-blocked addressing — the missing pieces were (a) the split-mode flag
`0x100c`, (b) the chunk-relative values `0x4024/0x40c0/0x1080`, (c) `0x107c`, and
(d) the delta-chain layout. With these, a bit-exact reimplementation of the vendor's
m<=64 chunks is possible without any m=128 task (and an m=128 task would exceed the
bank budget the vendor itself respects).

Open semantic question for the Lead's reimplementation: within a split chunk the two
M tasks reference the **same weight matrix** (same rhs address) but are separate
chains, so the weight tile is addressed twice; whether the NPU/CBUF retains it between
chained tasks decides whether the vendor's split is neutral or costs a second weight
stream. That is measurable with the existing irq/timing probes, and matters for the
expected NPU-phase saving.

### 8.3 Domain-1 helper programs (still open)

The 69-word `op_idx=1`/`enable=0x18` programs are **two chained DPU/PPU sub-programs**
(register blocks 0x40xx and 0x50xx, targets 0x1001 and 0x2001) writing into the
domain-1 weight area (`dst` addresses fall inside gem7 = 188,088,320 B, which is
exactly lm_head size 73,448x2,560 int8). The second block (`0x50xx`: 0x5004=0xe,
0x500c=3, 0x5010=0x3f, 0x5014=0x17, 0x5018=dst, 0x5034=1, 0x5044=0x17849,
0x5048=0x400000, 0x504c=0xffffd0c0, 0x5068=0x01010101) is a DPU pass over the same
area. They are not matmuls; role to be confirmed (weight transformation/prefetch
candidate). Their count: ~9,920 executions per prefill (160 per layer).

---

## 9. Reference implementation + full-capture validation (`scripts/rkllm_chain_recipe.py`)

The decoded recipe is now implemented and validated against the **entire** deterministic
capture:

```
/home/orangepi/tinygrad/.venv/bin/python /home/orangepi/oNPU/scripts/rkllm_chain_recipe.py --selftest
  full program   gem1 idx   65 m= 50 n=  256 k= 2560: 108/108 words
  full program   gem1 idx   64 m= 14 n=  256 k= 2560: 108/108 words
  full program   gem1 idx   99 m= 64 n= 1280 k=  768: 108/108 words
  full program   gem1 idx  539 m=  4 n=  832 k= 6400: 108/108 words
  full program   gem1 idx  540 m= 20 n=  832 k= 6400: 108/108 words
  continuation   gem1 idx  541 m=20 n=832 k=6400: 20/20 words OK
  continuation   gem1 idx  542 m=20 n=832 k=6400: 12/12 words OK
  auto-regeneration: full programs 61,212/61,212 exact, continuations 5,736/5,736 exact,
                     fixed tails 61,212/61,212
  SELFTEST PASS
```

`rkllm_chain_recipe.py` exposes `vendor_task_words()` (one 108-word program),
`continuation_words()` (the fixed 20/12-word patch templates), `vendor_chain_tail()`
(the 4 PC/interrupt words) and `vendor_chunk()` (a whole M-split chain). It is a
dependency-free reference (its own copy of the register order), so it can be used as
the golden model for the oNPU reimplementation.

### 9.1 Correction to the executed-plan interpretation

Section 7 said the prompt is processed as two 64-row chunks. The submit stream confirms
this for the run that was captured: each matmul submit carries a **64-row chain**
(e.g. q_a = (m=14, m=50); ffn_down k=6400 = (m=4, m=20, m=20, m=20)), one submit per
core, with two chunk rounds per layer (128 rows / core / layer in total). The
`bo/` task table additionally contains prebuilt chains for other M sizes - e.g.
96-row (m=46+50) and 128-row (m=28+50+50) variants - but the submits of `run1` do not
reference them.

### 9.2 Consequence for the prefill gap

The vendor's executed prefill therefore **also streams every weight twice** (two
64-row chunk rounds) and additionally splits each 64-row chunk into 2-4 M tasks. So the
NPU phase difference cannot be explained by "vendor tiles m=128" - there is no m=128
task in the captured execution. The remaining prefill gap is most likely where the
earlier decomposition already pointed: host-side (CPU MLA / host chain), not NPU
weight streaming. The M-split/chain organisation is still a valid dispatch-side
improvement candidate (fewer command words per extra M task, same instruction
repertoire), but its wall effect should be bounded by the program-setup cost, not by
weight traffic.

### 9.3 What remains undecoded

* the domain-1 69-word `op_idx=1` helpers (two chained DPU/PPU programs writing into
  the 188 MB domain-1 area; ~160 executions/layer) - role still open;
* whether the hardware retains a weight tile between chained M tasks (decides whether
  the vendor's split costs an extra weight stream);
* the exact per-layer ordering of all submit groups (the first ~120 submits are decoded
  in `analysis/full_trace.py`; a complete layer map is the next step).
