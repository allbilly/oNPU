# `ONPU_MLA_PROJ_KPAIR` — hardware ABBA A/B (2026-11-11 06:31–06:49)

Tree `/home/orangepi/tg-exp-h4` = current best tree (`tg-exp-h1`: five bit-exact levers + FFN
residual fold) + the kpair projection kernel (3 files from `../l1-proj-kpair/files/`).
Single variable: `ONPU_MLA_PROJ_KPAIR=1`. Single-owner window verified before the first arm
(`pytest/clang` processes = 0, load 3.75 falling), ids 64/64 reference on **all four** arms.

| order | arm | TTFT (measured trial) | projection label |
|---|---|---:|---:|
| 1 | KPAIR-OFF | 1530.55 ms | 256.5 ms / 124 = 2069 µs/call |
| 2 | KPAIR-ON | **1525.58 ms** | **236.0 ms / 124 = 1903 µs/call** |
| 3 | KPAIR-ON2 | **1538.55 ms** | **241.3 ms / 124 = 1946 µs/call** |
| 4 | KPAIR-OFF2 | 1583.53 ms | 264.2 ms / 124 = 2131 µs/call |

ABBA estimator (mean of the two ON arms vs mean of the two OFF arms):
`(1525.58 + 1538.55)/2 − (1530.55 + 1583.53)/2 = 1532.07 − 1557.04 = **−25.0 ms**`.
Projection label: `238.7 vs 260.4 = **−21.7 ms**` — the label delta matches the TTFT delta, which
is what a pure host-kernel improvement should do.

Caveat recorded: the window drifted +53 ms between the first and last arm (OFF 1530.55 → OFF2
1583.53, ON 1525.58 → 1538.55). The ABBA structure cancels linear drift, which is why the lever is
reported as the ABBA contrast and not as any single pair; the two ON-minus-OFF contrasts are
**−5.0 ms** (adjacent, drifted window) and **−45.0 ms** (later window), bracketing the −25.0 ms
ABBA estimate.

Verdict: **bit-exact lever, measured −25 ms (−1.6 %) on this box** — smaller than the −26 ms the
offline harness predicted only because the harness's blocked-kernel baseline (2.03 ms/call) is
already faster than production (2.07–2.13 ms/call): production kpair = 1.90–1.95 vs harness 1.82–1.86.
It is additive to the six existing levers and changes nothing on the NPU side (same submits/tasks).

Files: `KPAIR-OFF.json`, `KPAIR-ON.json`, `KPAIR-ON2.json`, `KPAIR-OFF2.json` (arm reports incl.
`source_sha256`, clocks, ids), `off1.log`, `on1.log`, `on2.log`, `off2.log` (exact env + command).
