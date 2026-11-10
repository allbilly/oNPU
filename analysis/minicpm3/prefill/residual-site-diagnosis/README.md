# Residual-fuse site diagnosis (2026-11-11): the fold fuses the ATTENTION site, not the FFN one

Method: `ONPU_RF_DEBUG=1` in a scratch tree (`/home/orangepi/tg-exp-rf2`, a `cp -a` of
`tg-exp-rfpool`) prints, at every `_prefill_residual_add` call, the site tag, the value's op
chain, the `_walk_registered` result and the shapes. One hardware arm (RF-DBGSITE / RF-DBG2,
five-lever config, TTFT 1565.3 ms, ids 64/64).

Result (496 calls = 62 blocks × 2 sites × ... over 4 trials):

```
[RF] site=attn value.op=Ops.SHRINK max=(1, 128, 2560) found=yes
[RF] site=ffn  value.op=Ops.SHRINK max=(1, 128, 2560) found=no  chain=SHRINK>RESHAPE>ADD>AFTER>RESHAPE>ALLOC>CONST
```

So the profile's 62 `rockchip_dequantize_residual_add` calls are the **attention-output** residual
(1 part), and the **FFN block-output residual (`E_28toks2A256029`, 24 ms / 123 calls) never folds**.

Root cause (code, `RockchipInt8SplitLinear.npu` in `rockchip_int8.py`): the FFN down projection takes
the **early grouped branch** whenever `self.grouped_weight is not None` (grouped weights exist and
`capacity<=128`), i.e. exactly in the 128-token prefill. That branch builds the output with
`grouped_int8_matmul` (an `AFTER` custom kernel) plus one remaining part and **does not call
`_register_prefill_sum`** — the registration lives only in the non-grouped path below it. The value
chain above shows precisely that: `SHRINK>RESHAPE>ADD>AFTER>` — an ADD over custom-kernel outputs,
not the registered part-dequantizer sum.

Consequence: the ffn fold needs either (a) registration + a corresponding grouped
dequantize+residual kernel (3-group kernel outputs summed with the 4th part, then the residual add),
or (b) skipping the grouped branch in prefill (phase-dependent) so the plain per-part path registers.
Both are host-side, bit-exact-able, and worth ~24 ms of label time plus part of the 2 `E_128_640_4`
calls. This is the exact fix now assigned to the host-fuse worker; recorded here so the next session
does not re-derive it.

Note: the same early-branch fragility was already flagged in `bit-exact-b4/README.md`; this is the
measured confirmation with the op chain.
