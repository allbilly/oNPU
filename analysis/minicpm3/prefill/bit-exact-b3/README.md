# bit-exact-b3 — four-lever combined arm (b1 + q-share) evidence

Single hardware arm of the four default-OFF bit-exact MiniCPM3 prefill levers together on the
b1+qshare tree (`/home/orangepi/tg-exp-be-b1q`, three b2 files over the b1 six-file tree):
`ONPU_INT8_ROW_FOLD=1 ONPU_MLA_VALUE_ROWMAJOR=1 ONPU_MLA_ATTN_ROWS=2 ONPU_PREFILL_QUANT_SHARE=1`.

Measured trial: TTFT **1562.6 ms**, decode 5.966 tok/s, **64/64 generated_ids = recorded reference**.
Per-label prefill profile (this arm): label sum **1553 ms** vs b1-only 1566 ms — the q-share fold
removed 124 `rockchip_quantize` calls exactly as designed (562 → **438 calls**, 57.9 → **46.0 ms**).

This is a **single hardware arm**, not a paired timing result. Its exact IDs and label counts establish
only this run's behavior; they do not qualify an end-to-end speedup. The four flags are default-OFF;
any integrated candidate still needs a same-window paired soak.

Files: `minicpm3-backend.json` (full arm report incl. `source_sha256`, clocks, ids), `arm.log`
(exact env + command). Tree pins: b1 six files (`../bit-exact-b1/files/`) + b2 three files
(`../bit-exact-b2/files/`).
