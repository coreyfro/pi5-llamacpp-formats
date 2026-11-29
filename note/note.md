---
title: "Which llama.cpp formats are fast on a Raspberry Pi 5? Kernel coverage, not format, explains the prefill gap"
author: "Corey McGuire (independent)"
date: "Draft 1, 2026-11-29. Measured 2026-11-21 at llama.cpp commit 5aa3a6459 (b9459-4)."
bibliography: refs.bib
abstract: |
  On a Raspberry Pi 5 (Arm Cortex-A76 with dotprod, no i8mm), llama.cpp processes prompts 4.7× more slowly with Q3_K_S than with Q4_0, although the Q3_K_S file is 20% smaller. Is that the format, or which formats have optimized kernels? We built one pinned llama.cpp commit four ways, switching its two CPU fast paths (weight repacking and llamafile's kernels) on and off, and measured 12 quantizations of a 3B model under a pre-registered protocol. With no fast paths, Q4_0 is only 1.16× faster than Q3_K_S; repacking alone gives Q4_0 a 4.08× gain, so about 90% of the gap (log scale) is kernel coverage. Q3_K and Q2_K have no fast path on this CPU. At decode, 4- to 8-bit formats track file size; Q2_K and the Q3_K formats run 10–19% slower than their size predicts. Results cover one board and one commit, to the best of our knowledge at the time.
---

# 1. Introduction

Anyone running a language model on a Raspberry Pi has to pick a quantization format, and the choice can change how long a prompt takes by large factors. In our earlier measurements on a Pi 5, Q3_K_S processed a 512-token prompt 4.7× more slowly than Q4_0, even though its file is 20% smaller.

Two explanations fit that observation. The *format* explanation says Q3_K's layout costs more work to unpack: its 3-bit weights are split into low and high bit planes, with 6-bit scales for each 16-weight group inside a 256-weight superblock, while Q4_0 stores plain 4-bit values with one scale per 32 weights. The *coverage* explanation says llama.cpp has optimized kernels for some formats and not others, and Q3_K is one of the formats without one.

The two explanations predict different outcomes when the optimized kernels are switched off. If format cost dominates, Q4_0 stays far ahead; if coverage dominates, the gap mostly closes. We built one pinned commit of llama.cpp in four configurations, with each of its two CPU fast paths on or off, and measured 12 formats of the same 3B model in each. The questions, controls, decision rule and our predictions were written down and frozen before measuring.

The answer is coverage. With both fast paths off, Q4_0 is 1.16× faster than Q3_K_S; with them on, 4.73×. All three sets of predictions we registered expected a much larger format cost, and all three were wrong.

This note contributes:

- a measured table of 12 llama.cpp formats in 4 kernel configurations, prompt processing and generation, on a dotprod Arm CPU (Table 1);
- a decomposition of the Q3_K_S–Q4_0 prefill gap into kernel coverage (4.08×) and format cost (1.16×) (§4.2);
- a map of which formats have a fast path on this CPU at this commit, with practical guidance (§4.3, §5);
- benchmarking pitfalls we hit on the Pi 5, and the scripts to re-run everything at a new commit (§6, §8).

# 2. Background

During prompt processing (prefill), llama.cpp multiplies each quantized weight matrix by a batch of token activations. On an Arm CPU it has three ways to do that:

- **Generic kernels.** Every format has a dot-product kernel vectorized with NEON and, on CPUs that support it, the dotprod (`sdot`) instructions.
- **Repacking.** At load time, weights of supported formats are rearranged into interleaved layouts that let one instruction stream feed several output rows at once. Arm's engineers describe this approach and report 3–3.2× faster Q4_0 prefill on a 64-core Graviton3 [@gope2025armkernels]. Which formats get a repacked layout depends on the CPU's features and on the commit.
- **llamafile's matrix kernels.** Tiled matrix-multiply kernels contributed from the llamafile project, covering a few formats.

A further optional path, KleidiAI, was not built in any configuration here.

The Pi 5 has four Cortex-A76 cores with dotprod but without the i8mm matrix instructions. At our commit, the repack code has dotprod layouts for Q4_0, Q8_0, Q4_K, Q5_K, Q6_K and IQ4_NL, and none for Q3_K or Q2_K [@gerganov2023llamacpp]. Section 4.3 checks this against measurement.

Prior work explains why layout and kernels decide CPU quantization speed in general [@gope2025armkernels; @wei2024tmac], and a recent evaluation compares llama.cpp formats on an 8B instruction model [@kurt2026unifiedeval]. This note measures how much each kernel path contributes, format by format, on one widely used small board.

# 3. Method

**Hardware and settings.** Raspberry Pi 5 with 8 GB of memory, a copper heatsink and the onboard fan pinned at full speed (via the documented `fan_temp*` settings). The CPU clock was fixed at 1800 MHz (`arm_freq=1800`, `arm_freq_min=1800`), 25% below stock, because the stock clock throttled under sustained load (§6). Memory ran at its stock clock. Firmware 2025-11-05, kernel 6.18.50 (16 KB pages), governor `ondemand`.

**Builds.** One llama.cpp commit (5aa3a6459, release b9459-4, on upstream master), built four times:

| Build | Repacking | llamafile kernels | Role |
|---|---|---|---|
| A | on | on | default build |
| B | off | on | |
| C | off | off | generic NEON + dotprod kernels only |
| D | on | off | exploratory |

All four are Release builds with `GGML_NATIVE=ON` and OpenMP, KleidiAI and Vulkan off; the saved CMake caches differ only in the two flags and in directory paths. Runs set `GGML_DISABLE_VULKAN=1`.

**Files.** Twelve GGUF files made with `llama-quantize` at the same commit from one bf16 source of Hermes 3 3B [@teknium2024hermes3] (3.21 billion parameters), without an importance matrix: Q2_K, Q3_K_S, Q3_K_M, Q4_0, Q4_K_S, Q4_K_M, Q5_K_M, Q6_K, Q8_0, IQ4_NL, and `--pure` Q3_K and Q4_K, which use one weight type throughout. The mixed formats keep at least one Q6_K tensor (the tied embedding and output matrix). We recorded each file's sha256 and bytes per tensor type.

**Measurement.** `llama-bench -p 512 -n 128 -r 3 -t 4 -ngl 0`, giving prompt-processing speed (pp512) and generation speed (tg128) in tokens per second, each the mean of three repetitions. A run began with a thermal soak to a temperature plateau. Before every launch, the harness dropped the page cache, compacted memory and waited 20 s, then required the CPU to be at least 97% idle for 10 s. After every launch, any other process above 2% CPU marked the row as contaminated and re-queued it once. Two anchor files from earlier work, one of them a GSQ-quantized all-Q4 file [@dadgarnia2026gsq], were measured first and last, with at most 5% drift allowed. The two files the decision rule uses, Q4_0 and Q3_K_S, got three independent launches per build, and we report the median. Builds ran in a fixed rotation. The run stopped if the real ARM clock (`vcgencmd measure_clock arm`) fell more than 1% below 1800 MHz, or if the under-voltage, frequency-capped or throttled flag was set during a row. The soft-temperature-limit flag was recorded but did not stop the run.

**The measured run.** 2026-11-21, about 5.5 hours after the soak: 68 launches and 136 rows. No row was contaminated or stopped, every row ran at 1800 MHz with no throttle flags, the peak temperature was 76.5 °C, and the anchors drifted 0.10% and 0.02%.

**Pre-registration.** The questions, builds, controls, decision rule and predictions were frozen on 2026-11-02, before any matrix measurement. Six dated amendments followed before the measured run, all to measurement procedure (clock, cooling, memory reset, repeat launches) and none to predictions, thresholds or the decision rule. Rehearsals and an earlier attempt that stopped on a clock drop are excluded. The decision rule uses R_C, defined below: R_C ≥ 2.5 means format cost is real, R_C ≤ 1.5 means coverage explains the gap, and values in between mean both matter.

**Quantities.** In each build X, R_X = pp512(Q4_0) ÷ pp512(Q3_K_S). The coverage factor is g = pp512(Q4_0, A) ÷ pp512(Q4_0, C). Because Q3_K_S runs at the same speed in every build, R_A ≈ g × R_C. Intervals for a ratio run from the lowest numerator over the highest denominator to the highest numerator over the lowest denominator, using the three launches.

# 4. Results

## 4.1 The table

Table 1: Speed of 12 formats in the four builds, 3B model, 1800 MHz. pp512 and tg128 in tokens per second; bits per weight and size are for the whole file.

| Format | Bits/weight | Size (GB) | pp512 A | pp512 B | pp512 C | pp512 D | tg128 A |
|---|---:|---:|---:|---:|---:|---:|---:|
| Q2_K | 3.40 | 1.36 | 8.9 | 8.9 | 8.9 | 8.9 | 6.60 |
| Q3_K_S | 3.84 | 1.54 | 8.2 | 8.2 | 8.2 | 8.2 | 6.15 |
| pure-Q3_K | 3.46 | 1.39 | 8.2 | 8.2 | 8.2 | 8.2 | 6.55 |
| Q3_K_M | 4.20 | 1.69 | 10.7 | 9.6 | 9.6 | 10.7 | 5.99 |
| Q4_0 | 4.77 | 1.92 | 38.6 | 13.9 | 9.4 | 38.5 | 5.83 |
| IQ4_NL | 4.80 | 1.93 | 26.6 | 9.4 | 9.4 | 26.6 | 5.79 |
| Q4_K_S | 4.80 | 1.93 | 22.2 | 13.8 | 13.8 | 22.2 | 5.77 |
| pure-Q4_K | 4.52 | 1.82 | 22.4 | 14.1 | 14.1 | 22.4 | 6.13 |
| Q4_K_M | 5.03 | 2.02 | 21.9 | 12.3 | 12.3 | 21.8 | 5.52 |
| Q5_K_M | 5.78 | 2.32 | 18.6 | 8.9 | 8.9 | 18.6 | 4.66 |
| Q6_K | 6.58 | 2.64 | 18.7 | 6.8 | 6.8 | 18.7 | 4.21 |
| Q8_0 | 8.52 | 3.42 | 17.1 | 14.6 | 11.5 | 17.2 | 3.30 |

![Figure 1: Prompt-processing speed per format with generic kernels only (build C, light) and in the default build (A, dark), sorted by default-build speed. Formats without a fast path show a single dot. Builds B and D are in Table 1.](figures/pp512_by_build.png)

## 4.2 Decomposing the gap

In the default build, Q4_0 processes prompts 4.73× faster than Q3_K_S (R_A, interval 4.726–4.732). With the repacking off, the ratio is 1.71× (R_B); with both fast paths off, it is 1.16× (R_C, interval 1.1586–1.1594). The coverage factor g is 4.08×. On a log scale, coverage accounts for about 90% of the gap and format cost for about 10%. That 90/10 split is a derived presentation, not a pre-registered quantity.

The fast path that matters is repacking. Repacking alone (D ÷ C) is worth 4.08× on Q4_0, llamafile's kernels alone (B ÷ C) 1.48×, and llamafile on top of repacking (A ÷ D) 1.00×. Q3_K_S runs at 8.15 tokens per second in all four builds: no fast path touches it. The pure Q3_K file behaves the same way (R_C 1.16), and Q2_K is closer still (R_A 4.32, R_C 1.06).

By the pre-registered rule (R_C ≤ 1.5), kernel coverage explains the gap. We registered three sets of predictions: the author's, those of the local AI agent that ran the scripts, and a prior from Claude. They placed R_C at 2.4–3.1, 2.3–4.5 and 1.5–2.5 respectively, and g at 1.5–2.2 and 1.3–2.0. All missed. The author and the agent gave the outcome we observed, R_C ≤ 1.5, probabilities of 3% and 5%. Both predictions of R_A itself (4.7–5.3 and 4.5–5.9) held. The full scorecard is in the repository.

For context, Arm reports 3–3.2× for its interleaved Q4_0 kernels against llama.cpp's own Q4_0 kernel on a 64-core Graviton3 [@gope2025armkernels]. Here, repacking on versus off (A ÷ B) gives 2.76×. The hardware, thread count and baseline differ, so the two numbers are not directly comparable.

## 4.3 Which formats have a fast path

Table 2: Speed-up from each path, from Table 1's medians. Peak memory is peak resident memory during the run.

| Format | Repack (A ÷ B) | llamafile alone (B ÷ C) | llamafile on top of repack (A ÷ D) | Peak memory (A ÷ B) |
|---|---:|---:|---:|---:|
| Q2_K | 1.00 | 1.00 | 1.00 | 1.21 |
| Q3_K_S | 1.00 | 1.00 | 1.00 | 1.19 |
| pure-Q3_K | 1.00 | 1.00 | 1.00 | 1.00 |
| Q3_K_M | 1.11 | 1.00 | 1.00 | 1.49 |
| Q4_0 | 2.76 | 1.48 | 1.00 | 1.90 |
| IQ4_NL | 2.82 | 1.00 | 1.00 | 1.90 |
| Q4_K_S | 1.60 | 1.00 | 1.00 | 1.90 |
| pure-Q4_K | 1.59 | 1.00 | 1.00 | 1.89 |
| Q4_K_M | 1.78 | 1.00 | 1.00 | 1.90 |
| Q5_K_M | 2.10 | 1.00 | 1.00 | 1.91 |
| Q6_K | 2.75 | 1.00 | 1.00 | 1.92 |
| Q8_0 | 1.17 | 1.26 | 0.99 | 1.91 |

The measurements agree with the source. Formats with a dotprod repack layout gain 1.6–2.8× from repacking, Q8_0 gains 1.17×, and Q2_K and the Q3_K files gain nothing. Q3_K_M gains 1.11× because some of its tensors are Q4_K and Q5_K. llamafile's kernels speed up only Q4_0 and Q8_0 here, and add nothing once repacking is on.

Without any fast path (build C), Q4_0 is not a fast format: pure Q4_K is 1.49× faster, Q4_K_S 1.46×, Q4_K_M 1.30× and Q8_0 1.22×. Q4_0's lead in the default build comes from repacking.

## 4.4 Decode

Generation multiplies one token at a time, and the fast paths barely matter there: every format's tg128 varies by at most 3.6% across the four builds. For the 4- to 8-bit formats (Q4_0, IQ4_NL, the Q4_K files, Q5_K_M, Q6_K and Q8_0), generation speed × file size stays within 3% of Q4_0's (about 11.2 GB/s), consistent with a Pi 5 decode bandwidth near 10 GB/s reported by llama.cpp contributors [@llamacpp2026pi5bandwidth]. Q2_K and the Q3_K formats fall short: Q3_K_S by 15.0%, pure Q3_K by 18.5%, Q2_K by 19.4%, and Q3_K_M by 9.5%. (Q3_K_M reaches 4.20 bits per weight only because it mixes in Q4_K, Q5_K and Q6_K tensors.)

The pre-registered decode rule, that every format stays within ±10%, therefore fails in all four builds. In practice, moving from Q4_0 to Q3_K_S saves about 20% of the bytes but speeds generation up by only about 6%. This pattern is consistent with the argument that dequantization-based kernels lose efficiency below 4 bits [@wei2024tmac]; we did not test the mechanism.

## 4.5 Memory

A repacked format holds a second, rearranged copy of its weights, and peak resident memory in build A is about 1.9× that of build B (for Q4_0, 3,820 MiB against 2,013 MiB). Q8_0 peaked at 6.4 GiB on a board with 7.9 GiB of memory, and the system swapped during its rows in builds A and D (536 and 43,054 swapped-out 16 KB pages). No pre-registered rule excludes those rows, so they are kept and flagged. The original mapped copy is reclaimable page cache, so larger models can still run: an 8B Q4_0 file ran in the default build in our October measurements. On 8 GB, though, they risk swapping.

# 5. What to run on a Pi 5

For this CPU class and this commit:

- **Prompt-heavy work, default build.** Q4_0 is the fastest (38.6 tokens per second at 1.8 GHz), then IQ4_NL (26.6) and the Q4_K family (about 22). Q5_K_M, Q6_K and Q8_0 run at 17–19. The Q3_K and Q2_K formats run at 8–11, up to 4.7× slower than Q4_0, despite being smaller.
- **Generation-heavy work.** Speed follows file size from 4 bits up. Going below 4 bits buys less speed than the size suggests, though the smaller file still saves memory.
- **Building llama.cpp yourself.** Keep repacking on, as it is by default. Without it, Q4_0 loses most of its lead, and Q4_K_S or a pure Q4_K file becomes the faster choice.
- **Memory.** Repacked formats roughly double peak memory, so leave headroom on 8 GB.
- **Quality** was not measured here. Choose among the fast formats with a quality benchmark for your task [@kurt2026unifiedeval].

Other CPUs get different repack layouts (for example with i8mm), and llama.cpp adds paths over time. The 15-minute check in §8 re-tests the headline on any board.

# 6. Pitfalls when benchmarking a Pi 5

- **The stock clock throttles.** At the stock 2.4 GHz, with a copper heatsink and the default fan curve, every row of a characterization session throttled, with peaks of 84–87 °C. The default curve ran the fan at PWM 75 of 255 at idle. Pinning the fan at full speed and fixing the clock at 1.8 GHz kept the hottest workloads at or below 76.5 °C.
- **The firmware lowers the clock quietly.** At 2.0 GHz, once the chip reached about 80 °C, the real ARM clock dropped in steps of about 55 MHz, as low as 1.80 GHz, with only the soft-limit flag set, while Linux reported 2.0 GHz throughout. Read `vcgencmd measure_clock arm`, not `scaling_cur_freq`.
- **The first run after another model can be slow.** A load that repacks 1.7 GiB of weights, right after a different model, ran 2–7% slow (36.0–38.0 against 38.6 tokens per second). Dropping the page cache and compacting memory before each launch removed the effect (38.6–38.7). We did not establish the kernel mechanism.
- **Repacking doubles memory** (§4.5).
- **Background processes matter.** In a rehearsal, an idle AI agent left running on the board shifted one anchor by 2.6%. For the measured run we stopped it and checked idleness before every row.

# 7. Limitations

These results come from one board and one CPU class (Cortex-A76, dotprod, no i8mm), at one llama.cpp commit (5aa3a6459, b9459-4), measured in one session on 2026-11-21. llama.cpp adds fast paths over time. A repack layout for Q3_K would change the default-build numbers, and the build C results suggest the remaining gap would then be close to the 1.16× format residual. That is an estimate, not a measurement. On 2026-11-29 we checked the source of llama.cpp master (commit f6d944f): the dotprod repack layouts for the formats we measured were still present, and Q3_K and Q2_K still had none on Arm. We did not re-measure at that commit.

We measured one 3B model. In October, an 8B pair in the default build showed a similar ratio (4.76×, at the stock clock with an earlier harness), but we did not decompose it. The fixed 1.8 GHz clock lowers absolute speeds compared with stock: in October, Q4_0 ran at 42.5 tokens per second at the stock clock. The ratios were similar (4.69 then, 4.73 here). We used llama-bench's synthetic workload (a 512-token prompt, 128 generated tokens, 4 threads) and did not measure output quality. KleidiAI was not built.

All of this reflects our best knowledge at the time of measurement. Corrections are welcome.

# 8. Reproducibility and AI use

**Reproducing it.** The repository (https://github.com/coreyfro/pi5-llamacpp-formats; archived as v1.0 at https://doi.org/10.5281/zenodo.24663490) holds the build flags (CMake caches), file hashes and tensor histograms, the measurement harness, the raw per-row CSVs with sha256 checksums, the analysis script (which regenerates every table byte for byte), the script that generates this note's tables, and the pre-registration with its amendments. A 15-minute check needs only builds A and C and two files:

```
for b in build-generic build-default; do for m in Q4_0 Q3_K_S; do
  GGML_DISABLE_VULKAN=1 ./$b/bin/llama-bench -m 3b-mx-$m.gguf -ngl 0 -p 512 -n 0 -r 3 -t 4
done; done
```

On this board at 1.8 GHz, it should give a Q4_0 ÷ Q3_K_S ratio of about 1.16 in the generic build and about 4.7 in the default build.

**AI use.** This project used AI assistance throughout, and we describe it so readers can weigh it. Claude (Anthropic) wrote the plan and task cards, reviewed every step, and drafted this note from the author's decisions. A locally run agent, Hermes, wrote the measurement and analysis scripts and collected the data. The author ran the measurement sessions, made every decision, verified the results, and is responsible for all claims. As an independent check on 2026-11-29, the author re-ran the four headline measurements by hand, without the harness or any AI-written script, and got Q4_0 ÷ Q3_K_S ratios of 1.16 in the generic build (9.45 against 8.15 tokens per second) and about 4.7 in the default build (38.59 against 8.15). Errors made during the project, including those made by the AI tools, are logged in the repository.

# References
