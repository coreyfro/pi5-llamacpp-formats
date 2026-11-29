# Pre-registration: format × kernel-path matrix

Written before any new measurement. After Corey commits it (`prereg signed`) it changes only by appended `AMENDMENT` sections.

Scope: results describe the device(s) actually measured, named by CPU model and feature flags. Statements about other CPUs are out of scope unless Card B6 measures them or others contribute rows.

**Pinned llama.cpp commit:** `5aa3a64596a1dc67a5aeb55dbd3d743f4d84126c` (`b9459-4-g5aa3a6459`) — clean tree, contained in `origin/master` (`recon.md` §3).
**Local patches:** none found (tree clean; no local commits ahead of upstream) — `recon.md` §3.
**Arms — four fresh builds of the pinned commit, all made in Card B2.** One worktree off the pinned SHA (`git -C ~/llama.cpp worktree add ~/llama.cpp-pinned 5aa3a6459`, `cards/B2.md` step 1), configured four ways so the arms differ **only** in which fast paths are compiled in. All Release, `-DGGML_NATIVE=ON`, compiled for `cortex-a76+dotprod+noi8mm+nosve+nosme`:

- **Arm A = `build-default`:** `GGML_CPU_REPACK=ON`, `GGML_LLAMAFILE=ON`, `GGML_CPU_KLEIDIAI=OFF`.
- **Arm B = `build-norepack`:** arm A plus `-DGGML_CPU_REPACK=OFF -DGGML_CPU_KLEIDIAI=OFF` (llamafile stays ON). Its own build because the pinned `llama-bench` has no `--repack` flag — see "Changes from the skeleton" §1.
- **Arm C = `build-generic`:** arm A plus `-DGGML_CPU_REPACK=OFF -DGGML_CPU_KLEIDIAI=OFF -DGGML_LLAMAFILE=OFF`. **"Generic" means "no extra fast path" — no repack, no llamafile, no KleidiAI. It does not mean llama.cpp's scalar `*_generic` kernels.** Arm C still compiles and runs the 24 `ggml_vec_dot_*` kernels in `ggml/src/ggml-cpu/arch/arm/quants.c`: those bodies take their `#elif defined __ARM_NEON` branch on this board (e.g. `ggml_vec_dot_q4_K_q8_K`, L2715) and reach the scalar `ggml_vec_dot_q4_K_q8_K_generic` (`ggml/src/ggml-cpu/quants.c:645`) only through a final `#else` that A76 never takes. Those kernels are **NEON + dotprod (sdot)**, checked in the machine code, read-only, on the existing reference build: `objdump -d --no-show-raw-insn ggml/src/ggml-cpu/libggml-cpu.a | awk '/<ggml_vec_dot_q4_0_q8_0>:/,/^$/' | grep -c sdot` → **4**, and the same 4 in the linked `llama-bench` (`raw/c4_sdot_objdump.txt`, `78d247c9`). The reason my first pass got this wrong is that dotprod does not arrive through a guard in `arch/arm/quants.c`: `ggml_vdotq_s32` (`ggml/src/ggml-cpu/ggml-cpu-impl.h:307–321`) is `#define ggml_vdotq_s32(a, b, c) vdotq_s32(a, b, c)` whenever `__ARM_FEATURE_DOTPROD` is defined — which `-march=native` on this A76 does — and the vec_dot bodies call it. Only the int8-MAC (i8mm) bodies are absent here (`__ARM_FEATURE_MATMUL_INT8`; no `smmla`/`ummla` in the disassembly). **What arms B and C remove is repack and llamafile** (plus KleidiAI), not dotprod; the repack path adds *its own* dotprod kernels on top (`ggml_cpu_has_dotprod()` in the dispatch, `raw/c4_repack_get_optimal_repack_type.txt`).
- **Arm D = `build-repackonly`:** arm A plus `-DGGML_LLAMAFILE=OFF` — repack ON, llamafile OFF, KleidiAI OFF. **Exploratory: no decision rule, threshold or control depends on it, and no prediction is registered for it.** It completes the 2×2 grid of repack {on, off} × llamafile {on, off}, so repack alone (D ÷ C), llamafile on top of repack (A ÷ D), and the overlap (A ÷ B) ÷ (D ÷ C) can be measured, all as Q4_0 pp512 ratios in the decomposition item. Anything added for arm D later must be dated before Card B4 starts.

**Vulkan is OFF in all four new builds** (`-DGGML_VULKAN=OFF`), unlike the reference tree, which has `GGML_VULKAN=ON` (`recon.md` §4). Every arm runs CPU-only under `-ngl 0`, so this removes a backend from the process rather than disabling one at runtime; KleidiAI stays OFF in all four arms. CPU rows still carry `GGML_DISABLE_VULKAN=1` (PLAN §2 rule 8) so the command line is identical to the historical rows and to any row run against a Vulkan-enabled build.

No arm runs a pre-existing binary: arm A is built fresh too, so all four come from the same worktree and compiler invocation. B2 saves each `CMakeCache.txt`, diffs them pairwise (anything differing beyond the fast-path flags above is a configure bug, not a variant), and records every binary's sha256 plus `--version`; those hashes are what identify an arm in a result row. None of the four builds exists yet (`recon.md` §10).

**Reference tree — not an arm:** `/home/USER/llama.cpp/build`. It is a **mixed-age** tree (`llama-bench` Sep 29, `llama-quantize` and `test-backend-ops` Jun 1; `recon.md` §7) whose flag set — `CMAKE_BUILD_TYPE=Release`, `GGML_NATIVE=ON`, `GGML_CPU_REPACK=ON`, `GGML_LLAMAFILE=ON`, `GGML_CPU_KLEIDIAI=OFF`, `GGML_VULKAN=ON` (`recon.md` §4) — the new arms are modelled on, and which produced the historical rows in `raw/a1_baseline_rows.txt`. It is used for reference only and is **not** build-default / arm A.
**Models:** 3B first. Source for re-quantisation: the quantization host `/home/redacted/gsq-work/hermes3b-orig-bf16.gguf`, 6,433,684,448 B, sha256 `adf99e73…b4d4e` (`recon.md` §8). Matrix files: the 12 per size named in `cards/B1.md`, written to `~/gsq-bench/models-matrix/3b/`.
**Device:** Arm Cortex-A76 ×4, **dotprod yes** (`asimddp`), **i8mm no**, SVE no, SME no (Raspberry Pi 5 Model B Rev 1.0, 8 GB, 4×2400 MHz, governor `conservative`) — `recon.md` §2.
**Matrix files:** `raw/matrix_files.csv` — **does not exist yet**; Card B1 creates it (file, bytes, sha256, bits/weight, bytes per tensor type). Nothing in this file depends on a hash that has not been produced: B1 must append the 12 rows and they become part of the record.
**Prior measurements used to ground the predictions below:** `raw/a1_baseline_rows.txt` (sha256_8 `fc8c206d`) — CPU rows from `~/gsq-bench/results_20261006_1419.csv` and all rows of `~/gsq-bench/mlock/clean_pi_cpu.csv`, same device, same pinned build.

## Questions

- **Q1. Coverage or format?** Why is Q3_K_S prefill about 4.7× slower than Q4_0 on the Pi's A76?
  - R_A = pp512(Q4_0) / pp512(Q3_K_S), default build.
  - R_B = the same on `build-norepack` (repack compiled out; see "Changes from the skeleton" §1).
  - R_C = the same on `build-generic` (REPACK, KLEIDIAI and LLAMAFILE all OFF, same commit).
  - Rule: **R_C ≥ 2.5** → format-level cost is real beyond kernel coverage. **R_C ≤ 1.5** → kernel coverage explains the gap. **In between** → report R_C and **g** (defined in "Predicted magnitudes") together; no single-cause claim.
- **Q2. Are k-quants slow on this CPU in general?** pp512 of Q4_K_S, Q4_K_M, Q5_K_M, Q6_K relative to Q4_0 (arm A).
- **Q3. Does decode track bytes?** tg128 × file size roughly constant across formats (±10%), per arm.

## Arms and measurements

Arms A–D = the four fresh builds defined at the top (one pinned commit, one worktree, each binary identified by sha256 in `raw/b2_*`; arm D exploratory — no rule, threshold, control or prediction depends on it). The `build_commit` column must read `5aa3a6459` in every row; the arm is identified by which build directory and binary hash produced it, never by file dates.

Per row:

```
GGML_DISABLE_VULKAN=1 <build>/bin/llama-bench -m <file> -ngl 0 -p 512 -n 128 -r 3 -t 4 -o csv < /dev/null
```

Files: the 12 per size from Card B1. Parse `llama-bench -o csv` by column name (`test`, `avg_ts`, `stddev_ts`, `build_commit`, `model_size`), never by position (PLAN §2 rule 8).

Row order, fixed in advance so no arm can sit in a hotter part of the run: for each format, arms are run in a rotating order A,B,C,D → B,C,D,A → C,D,A,B → D,A,B,C keyed by the format's index (mod 4) in `raw/matrix_files.csv`. Anchors (the two GGUFs named in Controls) run at the start and at the end of every session block.

Optional extras, only if time allows and never used to decide a rule: `micro` (GFLOPS per type), `perf` (instructions per token). Neither exists on this Pi today (`recon.md` §7), so treat both as out of scope unless B2 builds them.

Estimated wall time for the 48 core rows (12 files × 4 arms): 1.3–4.0 h from the historical rates in `raw/a1_baseline_rows.txt`, plus idle-gate waits. B4 writes `WAITING until <ETA>`.

## Watch items from prior art (state before measuring; verified against primary sources in `results/prior_art_verified.md`)

- **The arm I expect to break Q3 is arm A, for Q3_K_S and Q2_K** (kernel coverage and unpack cost). KleidiAI is OFF in all four arms (`recon.md` §4 for the reference tree, "Arms" above), so no arm here has a KleidiAI path at all.
- T-MAC, in its own words: "the efficacy of such methods is contingent upon the assumption that dequantization does not become a bottleneck", and on the low-bit case, "it fails to fully capitalize on the benefits of low-bit weights" (`arxiv.org/html/2407.00088v2`, Motivation section; `results/prior_art_verified.md` row 2). Expect Q2_K and Q3_K to be slower than Q4_0 in arm C as well — predicted ratios below 1 in every arm (table).
- Arm's kernel paper reports 3–3.2× prefill for interleaved 4-bit layouts (measured on AWS Graviton3 against llama.cpp's own Q4_0 kernel at prompt length 128; `results/prior_art_verified.md` row 1). **Predicted Q4_0 arm A / arm B prefill ratio: 1.10–1.45 (modal 1.25).** Reasoning from our own rows only: arm B has never been measured on this device, so this is a modelled range; the one anchor we have is that the *same* file on the *same* build reads 46.89 (`a1_baseline_rows.txt` L21) and 42.50 (L40) in two harnesses — a 1.10× spread from posture and date alone, so a ratio at or below ~1.10 would not separate the repack path from ordinary run-to-run scatter. If it measures ≥ 2.0 that is a finding about the non-repack path on A76, not an error to be explained away.

## Controls (a failed control invalidates the run, not the hypothesis)

- `Q3_K_S` pp512 in arm A vs arm B within ±5%. **Interpretation pre-registered:** Q3_K_S is not repack-free. The only Q3_K_S tensor on a fast path is the Q6_K tied embedding/output matrix `token_embd.weight`, which lands in a 308.23 MiB `CPU_REPACK` buffer (`recon.md` §5, line 85); all 196 block weights are on plain CPU. A violation in the direction "arm B slower" is expected from that tensor; a violation in the other direction, or |Δ| > 10%, means something else moved and I stop and report.
- `Q3_K_S` pp512 in arm D vs arm A within ±5% (exploratory arm-D check). Both builds have repack ON and Q3_K gets no llamafile path, so the two loads are identical; a violation means arm D's build is not what was configured. It flags arm D's rows for rebuild or drop and does **not** invalidate the A/B/C run — no decision rule reads it.
- Anchors within 5% of the 2026-10-22 values: 3B `hermes3b-gsq-gs32-allq4` pp512 **42.23**, 3B `hermes3b-orig-q3_k_s` pp512 **9.07** (`raw/a1_baseline_rows.txt`, rows dated 2026-10-22T01:43:30Z and 01:52:12Z).
- Contamination control (Card B4): frozen vs idle-resident Hermes within 2% on both anchors.

## Exclusions and analysis plan

- Rows flagged `contam=1` are excluded from tables and listed separately. More than 5% flagged → stop and report.
- Additional stop conditions carried from PLAN §2: anchor drift > 5%, throttle bits 0–3 set mid-run (sticky 16–19 ignored, `recon.md` §7), disk < 10 % free, a `--pure` file with mixed tensor types, `build_commit` ≠ the pinned SHA, contamination control failure.
- Tables Card B5 will produce, mechanically:
  1. **speed** — per format × arm: pp512 mean ± stddev (r=3), tg128 mean ± stddev, ratio to Q4_0 in the same arm.
  2. **composition** — per file: bytes by tensor type (from `raw/matrix_files.csv`) and fast-path fraction = repacked **block** tensors / total block tensors (output matrix excluded; `recon.md` §5).
  3. **decomposition** — R_A, R_B, R_C with intervals from the three repetitions, plus **g** = pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm C), plus, **exploratory (arm D; no rule depends on them)**: repack alone = pp512(Q4_0, arm D) ÷ pp512(Q4_0, arm C), llamafile on top of repack = pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm D), and the overlap = (pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm B)) ÷ (pp512(Q4_0, arm D) ÷ pp512(Q4_0, arm C)).
  4. **scorecard** — one line per decision rule (Q1 band, Q2, Q3, both controls): PASS / FAIL / INVALID, with the numbers that decided it.
  5. **controls** — anchor values at start and end of every session block, top-3 non-bench CPU consumers per row, ssh sessions.
  6. **decode** — tg128 × file bytes per format per arm, and the ratio to Q4_0 in the same arm, against the ±10% rule.

## Predictions: Hermes

Every number below is derived from `raw/a1_baseline_rows.txt` (same device, same pinned build) and the repack-entry map in `recon.md` §6. Historical rows come from an older harness whose thread count and posture are not recorded per row, so they set **ranges**, not point expectations. Arm B and arm C have never been measured on this device at all: those columns are modelled, and **one** model generates every cell — *a format with a repack entry loses roughly the factor Q4_0 loses, so its ratio to Q4_0 stays put; a format with no entry keeps its absolute pp512 (±3 %), so its ratio to Q4_0 rises by exactly the factor Q4_0 lost.* Two named factors carry it: **Q4_0 arm A ÷ arm B = 1.10–1.45** (modal 1.25) and **g = pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm C) = 1.3–2.0** (modal 1.6), both in the table below. Every arm B / arm C cell is one of those two applied to the arm A value.

pp512 ratio to Q4_0 in the same arm (Q4_0 = 1.00 by definition):

| Format | arm A | arm B | arm C | Basis / reasoning (one line) |
|---|---|---|---|---|
| Q4_0 | 1.00 (abs 40–47) | 1.00 (abs 29–43) | 1.00 (abs **20–36**) | hist pp512 46.89 (`a1_baseline_rows.txt` L21) and 42.50 (L40); arm B absolute = that ÷ 1.10–1.45, arm C = that ÷ g (1.3–2.0) |
| Q3_K_S | 0.17–0.22 (modal 0.21) | **0.19–0.32** (modal 0.26) | **0.22–0.44** (modal 0.34 = 0.21 × g) | hist 9.17/46.89 = 0.196 (L23/L21), anchor pair 9.07/42.50 = 0.213; no repack entry, so its pp512 is unchanged and the ratio rises by the factor Q4_0 lost (× 1.10–1.45 in arm B, × g in arm C) |
| Q3_K_M | 0.16–0.21 | 0.18–0.30 | 0.15–0.35 | same kernel as Q3_K_S (`recon.md` §6: none), ~12 % more weight bytes → marginally slower |
| pure-Q3_K | 0.15–0.21 | 0.17–0.30 | 0.14–0.35 | same kernel; `--pure` bytes land between Q3_K_S and Q3_K_M |
| Q2_K | 0.08–0.20 | 0.09–0.29 | 0.07–0.34 | no ARM repack entry at all (`recon.md` §6) + heaviest unpack; T-MAC says sub-4-bit does not pay; widest band in the table |
| Q4_K_S | 0.52–0.66 | 0.45–0.71 | 0.40–0.81 | never measured on this Pi (PLAN §1 item 4); same `8x4` repacked path as Q4_K_M with ~4 % fewer bytes → slightly faster than it |
| Q4_K_M | 0.50–0.62 | 0.44–0.68 | 0.39–0.78 | hist 25.67/46.89 = 0.547 (L19/L21) |
| pure-Q4_K | 0.50–0.62 | 0.43–0.67 | 0.38–0.77 | same repacked path; `--pure` removes the Q4_0/Q6_K mix, bytes land between Q4_K_S and Q4_K_M |
| Q5_K_M | 0.42–0.52 | 0.37–0.57 | 0.32–0.64 | hist 21.82/46.89 = 0.465 (L17/L21) |
| Q6_K | 0.40–0.50 | 0.36–0.55 | 0.31–0.62 | hist 21.27/46.89 = 0.454 (L15/L21) |
| Q8_0 | 0.33–0.42 | 0.30–0.46 | 0.26–0.52 | hist 17.68/46.89 = 0.377 (L13/L21) |
| IQ4_NL | 0.30–0.55 | 0.24–0.65 | 0.20–0.72 | dotprod-only repack entry, no i8mm (`recon.md` §6); never measured here, so deliberately wide |

Ratios and controls:

| Quantity | Predicted range | Why |
|---|---|---|
| R_A (Q4_0 / Q3_K_S, arm A) | **4.5–5.9**, modal 4.7 | = 1 / the Q3_K_S arm-A ratio 0.17–0.22 above; hist 46.89/9.17 = 5.11 and 42.50/9.07 = 4.69 (`a1_baseline_rows.txt`) sit inside it |
| R_B (arm B) | **3.1–5.3**, modal 3.8 | = R_A ÷ (Q4_0 arm A/arm B): endpoints 4.5/1.45 … 5.9/1.10, modal 4.7/1.25 |
| **g** = pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm C) | **1.3–2.0**, modal 1.6 | what both fast paths together are worth on Q4_0 alone: arm C gives up the dotprod repack path (`q4_0_4x4_q8_0`, dispatch L4561–4563) *and* llamafile's SGEMM at once, and the two historical builds that still had both differed by only 1.10× (46.89 vs 42.50), so losing both must cost more than that |
| R_C (arm C) | **≈ R_A ÷ g = 2.3–4.5**, modal 2.9 | Q3_K_S keeps its absolute pp512, so the whole arm-C change in the ratio is g: endpoints 4.5/2.0 … 5.9/1.3, modal 4.7/1.6 |
| Q3_K_S arm B vs arm A (control) | **−6 % to +1 %**, modal −2 % | it loses the one repacked tensor (`token_embd.weight`, 308.23 MiB, `recon.md` §5 L85); small, but not literally zero |
| Q4_0 arm A / arm B pp512 | **1.10–1.45**, modal 1.25 | modelled, never measured here; floor from our own rows — the same file/build reads 46.89 (L21) and 42.50 (L40), a 1.10× spread with repack unchanged |
| tg128(Q3_K_S) / tg128(Q4_0) | **0.95–1.15** | hist 6.13/5.95 = 1.03 (L22/L24) and 6.21/5.60 = 1.11 — flat, although Q3_K_S is 0.805× the bytes (1,542,845,408 / 1,917,187,040 B) |
| tg128(Q6_K) / tg128(Q4_0) | **0.62–0.75** | hist 4.05/5.95 = 0.68; byte-proportional would say ~0.87 |
| tg128(Q8_0) / tg128(Q4_0) | **0.50–0.62** | hist 3.35/5.95 = 0.563; byte-proportional would say ~0.67 |

Explicit prediction about the Q3 rule: **it fails on this device, in every arm.** Between Q4_0 and Q3_K_S decode is flat while bytes fall 20 % (rule wants +24 %); between Q4_0 and Q6_K/Q8_0 decode falls faster than bytes. At 4 threads on A76 the tg128 loop is not purely bandwidth-bound, so `tg128 × file size` is expected to spread well past ±10 %.

Confidence in the Q1 rule outcome, stated before measuring, and consistent with the bands above (R_C's floor is 2.3, so almost none of my mass sits near the 1.5 threshold): **R_C ≥ 2.5 ≈ 0.8; R_C in 1.5–2.5 ≈ 0.15; R_C ≤ 1.5 ≈ 0.05.** That last one needs g ≥ 3.0 (R_A/g ≤ 1.5 with R_A at its floor of 4.5; g > 3.9 if R_A lands near its upper end) — arm C losing 3–4× on Q4_0 alone — which nothing here supports. I expect "format cost is real, and the fast paths are worth **g ≈ 1.6×** on Q4_0", not a single-cause story. Coverage is read off g directly: g below ~1.2 means the fast paths barely matter for Q4_0 and R_C is almost entirely format; g above ~2.5 means they explain most of R_A. If measured g lands outside 1.3–2.0 I will report it as a miss on this prediction, not re-anchor R_C.

## Predictions: Corey

Written 2026-11-01, before any new measurement.

Method. My background is embedded systems, and the vocabulary here was new
to me, so given the compressed timeline I worked these out in a dialogue
with Claude (Anthropic's AI assistant), one question at a time. I gave
central estimates as ratios and percentages. Claude explained each quantity,
did the arithmetic for the derived lines (3 and 5), and proposed range edges
for lines 2, 4 and 6, which I accepted. I understood the ranges but relied on
Claude to calculate the final values.

Exposure. Before writing, I had been shown Hermes' predictions, Claude's
sealed prior and a community benchmark (Turing Pi, RK3588), without yet
understanding them. I cannot rule out influence. These estimates are a human
judgment informed by Claude's explanations, not independent of them; Claude's
sealed prior (2026-10-27, unedited) is the separate one.

1. R_A (Q4_0 / Q3_K_S, normal build): 4.7-5.3
   Why: earlier runs gave 4.69 (quiet run, 2026-10-22) and 5.11 (older sweep,
   conditions not recorded). Heat and background load should slow both files
   about equally, so I expect the ratio to be fairly stable. I did not record
   the temperatures of the earlier runs, so I cannot correct for them.
   Miss if: below 4.5 or above 5.5.

2. R_C (Q4_0 / Q3_K_S, no shortcuts): 2.4-3.1, centered on 2.7
   Why: I expect Q4_0's layout to keep a real advantage over Q3_K_S even with
   no shortcuts. I cannot separate alignment from the other format
   differences (scale layout, bit planes), so I will read a high R_C as
   "format cost is real", not as "alignment explains it".
   Miss if: below 2.2 or above 3.3.

3. g = Q4_0 normal / Q4_0 no shortcuts: about 1.5-2.2, centered near 1.85
   (derived: R_A / R_C).

4. Repack gain (Q4_0 normal / repack-off build): 1.15-1.9, centered on 1.5
   Why: I know both shortcuts help and one helps more, but I have not dug in
   deeply enough to have an intuition for how the gain splits between them,
   so the range is deliberately wide.
   Miss if: below 1.1 or above 2.0.

5. R_B (repack-off build): about 2.5-4.6, centered near 3.3
   (derived: R_A / repack gain).

6. Q4_K_S / Q4_0 reading speed, normal build: 0.55-0.78, centered on 0.65
   Why: I expect efficient packing of one consistent bit depth to have real
   optimization potential, and mixed weights and per-block bookkeeping to
   carry a cost.
   Miss if: below 0.5 or above 0.85.

7. Decode rule (writing speed x file size constant within +-10% across
   formats): FAILS, in all three builds.
   Why: Q4_0 gets more writing speed per byte than Q3_K_S (old rows: about
   10.7-11.4 vs 9.5-9.6 GB/s, 10-17% apart). I think heavier unpacking leaves
   memory idle part of the time, and cleaner packing keeps it busier.
   Miss if: every format lands within +-10% of Q4_0.

8. Confidence in the Q1 outcome (R_C):
   R_C >= 2.5: 80 %   R_C 1.5-2.5: 17 %   R_C <= 1.5: 3 %

In one sentence: I suspect the way weights are packed matters beyond whether
a shortcut exists; I'd guess Q4_0 stays about 2.5-3x faster than Q3_K_S at
reading even with no shortcuts, I'm least sure how the shortcut gain splits
between repack and llamafile, and mostly I'm here to find out.

## Prior: Claude

Sealed by Claude on 2026-10-27, in chat, before any new measurement (a
guess, low confidence) and not stored in the repo until now. Pasted into this
file by Claude at Corey's request on 2026-11-01. These are the same two
numbers that were sealed:

- R_C about 1.5-2.5 (the middle band of the Q1 rule).
- Q4_K_S arm-A reading speed (pp512) about 0.6-1.1x Q4_0.

## Changes from the skeleton

1. **Arm B cannot be `llama-bench --repack 0` at the pinned commit.** The full CLI surface of the pinned binary has no repack flag (`raw/a1_llama_bench_help.txt`, sha256_8 `7bf3dbe8`), and at `5aa3a6459` the toggle lives only in `common/arg.cpp:2041` (`--repack` / `--no-repack`, env `LLAMA_ARG_REPACK`) → `common/common.cpp:1536` → `model_params.use_extra_bufts`; `git grep` for `repack` under `tools/llama-bench` returns nothing, so llama-bench always loads with extra buffer types on (`raw/a1_repack_flag_gitgrep.txt`, sha256_8 `2f90ca9a`). **Substitute:** arm B runs on a third build, `build-norepack` (`-DGGML_CPU_REPACK=OFF`, llamafile ON), using the compile-time option at `ggml/CMakeLists.txt:152`. Verification that the arm really is off: a `llama-bench -v` load of Q4_0 on that build must print **zero** `CPU_REPACK` buffer lines, the same evidence style as `recon.md` §5. Impact: R_B measures "repack compiled out" rather than "repack switched off at runtime". With KLEIDIAI already OFF and no AMX on this CPU the two should coincide, but they are not literally the same switch, so B5 labels R_B accordingly. The alternative (measuring arm B with `llama-cli --no-repack`) was rejected: a different harness for one arm is worse than an extra build.
2. **Q1 thresholds and Q2/Q3 kept unchanged** (2.5 / 1.5 bands; k-quant ladder; ±10 % decode). Nothing in A0 showed them unmeasurable.
3. **Control wording kept, interpretation added** for the Q3_K_S arm A vs B control (see Controls) because A0 found that file is not repack-free. No threshold changed.
4. **Bytes-per-weight arithmetic must use `stat` sizes, not the CSV column.** llama.cpp's `model_size` column is an estimate: it reports 1,909,352,704 B for `hermes3b-orig-q4_0.gguf` where the file is 1,917,187,040 B (and 1,535,011,072 vs 1,542,845,408 for Q3_K_S) — `recon.md` §5 vs `raw/a1_baseline_rows.txt` L10–11. `raw/matrix_files.csv` records `stat` bytes.
5. **File list deferred, not invented.** The 12 matrix files do not exist yet; the names and types are fixed by `cards/B1.md`, and their hashes land in `raw/matrix_files.csv` before any arm runs.

6. **Arm C's name and the coverage statistic (Card C4 follow-up, 2026-10-29).** Two changes from the skeleton's phrasing, neither touching a threshold. (a) "generic" is now defined as *no extra fast path*, with the verified statement that arm C keeps the NEON + sdot `ggml_vec_dot_*` kernels in `arch/arm/quants.c` and not the scalar `*_generic` fallbacks — see "Arms". The name `build-generic` stays, because it is what `cards/B2.md` and the STATE row call it. (b) The skeleton's coverage factor **R_A / R_C** is replaced by a direct prediction of **g = pp512(Q4_0, arm A) ÷ pp512(Q4_0, arm C)**, with R_C derived as R_A ÷ g; a ratio of two ratios inherited both arms' noise and its band straddled 1, which made it unfalsifiable. Q1's thresholds (≥ 2.5 / ≤ 1.5) are unchanged, as is item 2 above; the middle-band *reporting* instruction and the decomposition step in "Analysis" now name g instead of R_A / R_C, which is a statistic change, not a threshold change.
7. **Arm C's vec_dot kernels are NEON + dotprod, not plain NEON (corrected 2026-10-29 after mentor review).** My earlier sentence came from grepping for explicit `__ARM_FEATURE_DOTPROD` guards inside `arch/arm/quants.c` and finding them only on nvfp4/tq1_0/tq2_0; dotprod actually arrives via `ggml_vdotq_s32` in `ggml-cpu-impl.h:307–321`, so it is a property of `-march=native`, not of that file. Verified empirically: 4 × `sdot` in `ggml_vec_dot_q4_0_q8_0`, no `smmla`/`ummla` (`raw/c4_sdot_objdump.txt`). Corrected statement: arm C keeps NEON + sdot vec_dot kernels; **what B and C remove is repack and llamafile**. No threshold, range or probability is changed by this entry.
8. **Arm D added (2026-11-01, before any build or measurement; the premature freeze was removed — `AUDIT-LOG.md`).** `build-repackonly` = arm A plus `-DGGML_LLAMAFILE=OFF` (repack ON, llamafile OFF, KleidiAI OFF); exploratory — it completes the repack × llamafile 2×2 grid, with repack alone (D ÷ C), llamafile on top of repack (A ÷ D) and the overlap ((A ÷ B) ÷ (D ÷ C)) measured as Q4_0 ratios in the decomposition item. No decision rule, threshold, control verdict, prediction, range or probability depends on arm D; no existing prediction was changed, and "Predictions: Corey" and "Prior: Claude" are untouched. Row-count estimate updated 36 → 48 core rows (12 files × 4 arms); the ±5 % arm-D vs arm-A Q3_K_S check in Controls flags only arm D's rows. Any prediction registered for arm D later must be dated before Card B4 starts.

## Amendments

1. **2026-11-06 — control rule wording (mean of three vs mean of three).** "The control compares, for each anchor, the mean pp512 of the three frozen runs with the mean of the three Hermes-resident runs; PASS if they differ by ≤2%. Per-pair differences are reported but do not decide. Reason: per-pair 2% comparisons would fail by chance more often than not at ~2% run-to-run noise. No threshold changed."

2. **2026-11-06 — Mode B fallback for B4; rehearsal rows excluded.** "In rehearsal b3rev6 (one file, shortened soak, agent resident) the control gave 2.62% on one anchor (FAIL) and 0.98% on the other (PASS). Per the plan's fallback, the B4 run is made with the agent processes stopped by hand (Mode B), verified by the pre-flight and the witness. Rehearsal rows (b3rev*) are excluded from all results. No threshold, prediction or decision rule changes."

3. 2026-11-16, before any B4 data. (a) The during-bench non-bench CPU share (nb) is recorded as a diagnostic only; exclusion uses the original rule (idle ≥97% before the row; any non-bench consumer >2% after). (b) The cells the decision rules use (Q4_0 and Q3_K_S in arms A, B, C and D) are measured in three independent launches in the session, rotation preserved; the value per cell is the median of the three launch means, with the min–max range reported. Other cells get one launch. (c) The CPU governor is recorded per run and not pinned; the frozen device line says conservative, the board runs ondemand. (d) The stock cooler was replaced by a copper heatsink of near-identical design after the 2026-10-22 reference values were taken. If the characterization session shows an anchor more than 5% from its reference, the reference comparison becomes informational and the in-session first-to-last anchor drift (≤5%) remains the control. This is decided from the characterization, before B4. No threshold, prediction or decision rule changes.

4. 2026-11-17, before any B4 data. (a) Fixed clock. With the stock-design cooler, sustained load at the stock 2.4 GHz throttled the CPU in every row of the characterization session (throttle bits 1–3 set; in-row peaks 84–87 °C), and a hand test at 2.2 GHz also showed real clock drops (raw/throttle_watch_2200.txt). The B4 run is made at a fixed ARM clock of 2000 MHz (arm_freq=2000, arm_freq_min=2000), with memory at its stock clock (the Pi 5 memory clock is not adjustable in a supported way). Firmware 2025-11-05 17:37:18, kernel 6.18.50+rpt-rpi-2712; the available EEPROM update is not installed. Absolute speeds therefore differ from stock, and the compute-to-memory balance shifts, which matters most for the decode rule (Q3). The 2026-10-22 anchor references were taken at the stock clock and are informational (Amendment 3(d)); the in-session anchor drift (≤5%) remains a control. Predictions are unchanged and are scored at this clock. (b) Throttle stop condition, made precise. A row is invalid, and the run stops, if the real ARM clock (vcgencmd measure_clock arm, sampled every 2 s during the row) falls more than 1% below 2000 MHz, or if throttle bit 0 (under-voltage), bit 1 (frequency capped) or bit 2 (throttled) is set during the row. Bit 3 (soft temperature limit) is recorded but does not stop the run: a hand test at 2.0 GHz showed the clock unchanged while bit 3 was set (raw/throttle_watch_2000.txt). No threshold, prediction or decision rule changes.

5. 2026-11-19, after B4 attempt 1 and before B4 attempt 2. (a) Attempt 1. B4 attempt 1 (2026-11-18, 2000 MHz) stopped under Amendment 4(b) at its first matrix launch (arm B, 3b-mx-Q4_K_M): the real ARM clock read 1911 MHz. It recorded four arm-A anchor rows and no matrix rows. No decision cell was measured. Its rows are excluded from all analysis, the same way rehearsal rows are excluded (Amendment 2). (b) Diagnosis. A hand test (raw/b4_diag_watch.txt) showed the firmware lowering the real clock in steps of about 55 MHz once the SoC reached about 80 °C, with only throttle bit 3 (soft temperature limit) set. The statement in 4(b) that bit 3 alone left the clock unchanged held for the short test it cites, but not for the hottest workloads. The stop rule itself is unchanged: bits 0–2 stop the run, bit 3 is recorded, and a real-clock drop of more than 1% stops the run whatever the bits. (c) New clock and cooling. Attempt 2 runs at a fixed ARM clock of 1800 MHz (arm_freq=1800, arm_freq_min=1800), replacing the 2000 MHz of 4(a). The stop threshold is therefore 1782 MHz. The onboard fan is pinned at full speed (PWM 255) with the documented fan_temp0–3 dtparams in config.txt. The heatsink is the same as in attempt 1, and the memory clock stays at stock. A hand test at this setting read 1800 MHz throughout, peaked at 74.1 °C and showed no throttle bits (raw/fan_watch_1800.txt: arm B Q4_K_M ×2, then arm C Q8_0 ×1, 926 one-second samples). Absolute speeds again differ from stock and from 2000 MHz, and the compute-to-memory balance shifts further. This matters most for the decode rule (Q3). Every reported number states its clock. Predictions are unchanged and are scored at this clock. (d) Motivation. This amendment was written after attempt 1, which produced no data on any hypothesis. It is motivated only by clock and temperature readings; no measured speed, including the qual3 rehearsal numbers, was used. No threshold, prediction or decision rule changes.

6. 2026-11-20, after qual4 and before B4 attempt 2. (a) Finding. In qual4 (1800 MHz; the clock and throttle bits were clean in every row), the first arm-A run of the gs32 anchor after a different model was slow: 37.69, 35.91 and 36.43 t/s pp512, against 38.5–38.6 for immediate re-runs. The post-row witness flagged two of these (kcompactd) and re-queued them. The third was not flagged, and it failed the in-session anchor drift check (5.70%) in qual4b. The same pattern appeared in qual3 (arm A Q4_0 first launch 40.14, retry 42.30). (b) Diagnostic. A hand test (raw/diag_compact.txt: three rounds of Q8_0 churn on arm C, reading only gs32 on arm A) gave gs32 pp512 of 37.33, 38.03 and 36.03 for the first run after churn, and 38.60, 38.60 and 38.58 for an immediate second run. A first run after sync, dropping the page cache (vm.drop_caches=3), forcing memory compaction (vm.compact_memory=1) and a 20 s pause gave 38.69, 38.63 and 38.59. The kernel mechanism is not established; the effect of the reset is. (c) Procedure change. Before every bench launch in B4, the harness runs sync, drop_caches=3 and compact_memory=1, waits 20 s, and then runs the idle witness as before. This applies to anchors and matrix launches in all arms alike, including re-queued launches and the first anchor after the soak. A failed reset is FATAL. The harness also records, for each row, the kcompactd CPU ticks and the swap-in and swap-out counts during that row, as diagnostics only. (d) Motivation. The diagnostic read only the gs32 anchor (not a hypothesis file) and kernel counters. No matrix speed was used, including the qual3 and qual4 matrix rows. The witness, contamination, anchor and stop rules are unchanged. No threshold, prediction or decision rule changes.
