# Durable copy of the FP32 reference capture (task-29 preconditions)

`ref_fp32.norm.npz` — copied from `/tmp/minicpm/gate2/ref_fp32.norm.npz` at 18:29 on
2026-11-10 so the quality gate survives `/tmp` cleanup. sha256
`afdc0ff83486af683cc1e06865b936d5382976d0edf31a1a58a17258e1896cb6`, shape (64, 73448)
float32 logits + ids (64,) = the recorded reference `[59320,0,1345,28191,...]`.

**Fallback if this file is ever lost:** re-create it on hardware (window, clocks pinned):
run the FP32 arm capture on `/home/orangepi/tg-exp-stream` with the WIN_ENV + no
`ONPU_ATTN_FP16_NPU`, `JIT=0`, `--tokens 64`:
`capture_logits.py --tree /home/orangepi/tg-exp-stream --checkpoint <ckpt> --input <ref prompt>
 --tokens 64 --out /tmp/ref.npz --report /tmp/ref.report.json <WIN_ENV --extra-env pairs>`
(new capture script saves the measured trial only). If the npz has 128 rows (old script), run
`normalize_capture.py`. Then verify: logits (64, 73448), all finite, ids exactly the recorded
reference `[59320,0,1345,28191,1377,1358,2017,...]`; if the sha256 differs, record the new
sha + provenance in FIX_GATE/QUALIFICATION and update `REF_SHA` in
`run_fix_gate_captures.sh` (do not silently accept a different reference).
