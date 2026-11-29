# Format × kernel-path matrix — B4 attempt 2 analysis (Card B5)

Clock: **1800 MHz** (arm_freq=1800, arm_freq_min=1800; onboard fan pinned 255). Every table in this file shares this clock.
Run: 2026-11-21 — `out/` of the B4 attempt-2 session (build_commit=5aa3a6459 · governor ondemand · kernel 6.18.50+rpt-rpi-2712 · firmware vcgencmd 2025/11/05 17:37:18 · format_matrix.sh=21ff6105… run_matrix.sh=03229789…).
Raw inputs: `hermes-work/raw/b4a2_matrix.csv` (128 rows) · `b4a2_anchors.csv` (8 rows) · `b4a2_matrix_run.log` · `hermes-work/raw/matrix_files.csv`.
Attempt 1 (`raw/b4_*`, B4 attempt 1, stopped at its first matrix launch, real clock 1911 MHz) is **excluded from all analysis** under Amendment 5(a) — this file never reads it.
`contam=1` rows excluded from this analysis: **0** (none flagged in this session).
The optional **micro and perf phases did not run** for this card — not part of this file.

**Scoring rules, fixed by Claude on 2026-11-21 before any speed was computed** (quoted verbatim):
> Value of a cell: decision cells use the median of the 3 launch means, with the min–max range (Amendment 3(b)); other cells use the mean of their single launch, with ± stddev_ts.
> Ratio interval: [min numerator ÷ max denominator, max numerator ÷ min denominator].
> HIT or MISS on the point value at full precision, with ranges inclusive; note "interval crosses edge" where it applies.
> Corey’s predictions are scored by their "Miss if" bounds, and lines 3 and 5 by their stated ranges. Hermes’ and Claude’s ranges are scored as written. Modal and centred values are listed but not scored.
> Probability statements: report the band the result fell in and the probability each person gave it, with no HIT or MISS.
> Absolute-speed predictions are scored as written, with a note that they were made at the stock clock and are measured at 1800 MHz (Amendment 5(c)).
> The decode rule: in each arm, every format’s tg128 × file bytes within ±10% of Q4_0’s in the same arm.

## Table 1 — Speed: pp512 and tg128 per cell, ratio to Q4_0 (same arm)
Clock: **1800 MHz**. ★ = Q8_0 arm A (pswpout 536) / arm D (pswpout 43054) — swap-flagged, not excluded.
Decision cells (Q4_0, Q3_K_S): median of the 3 launch means, with the min–max range. Other cells: single-launch mean ± stddev_ts.

| file | arm | pp512 | pp512 interval | tg128 | pp512/Q4_0 | tg128/Q4_0 | src rows |
|---|---|---|---|---|---|---|---|
| 3b-mx-IQ4_NL.gguf | A | 26.6395 | ± 0.019 | 5.7911 | 0.691 | 0.994 | b4a2_matrix.csv#41 |
| 3b-mx-IQ4_NL.gguf | B | 9.4482 | ± 0.001 | 5.7693 | 0.677 | 0.995 | b4a2_matrix.csv#43 |
| 3b-mx-IQ4_NL.gguf | C | 9.4458 | ± 0.001 | 5.7610 | 1.000 | 0.991 | b4a2_matrix.csv#45 |
| 3b-mx-IQ4_NL.gguf | D | 26.6210 | ± 0.006 | 5.8108 | 0.691 | 0.997 | b4a2_matrix.csv#47 |
| 3b-mx-Q2_K.gguf | A | 8.9348 | ± 0.000 | 6.5969 | 0.232 | 1.132 | b4a2_matrix.csv#95 |
| 3b-mx-Q2_K.gguf | B | 8.9388 | ± 0.000 | 6.5535 | 0.641 | 1.130 | b4a2_matrix.csv#89 |
| 3b-mx-Q2_K.gguf | C | 8.9359 | ± 0.001 | 6.5707 | 0.946 | 1.131 | b4a2_matrix.csv#91 |
| 3b-mx-Q2_K.gguf | D | 8.9342 | ± 0.001 | 6.5963 | 0.232 | 1.132 | b4a2_matrix.csv#93 |
| 3b-mx-Q3_K_M.gguf | A | 10.6873 | ± 0.002 | 5.9882 | 0.277 | 1.028 | b4a2_matrix.csv#85 |
| 3b-mx-Q3_K_M.gguf | B | 9.6396 | ± 0.001 | 5.9323 | 0.691 | 1.023 | b4a2_matrix.csv#87 |
| 3b-mx-Q3_K_M.gguf | C | 9.6400 | ± 0.001 | 5.9487 | 1.021 | 1.024 | b4a2_matrix.csv#81 |
| 3b-mx-Q3_K_M.gguf | D | 10.6828 | ± 0.003 | 5.9866 | 0.277 | 1.027 | b4a2_matrix.csv#83 |
| 3b-mx-Q3_K_S.gguf | A | 8.1530 | [8.152 – 8.154] | 6.1497 | 0.211 | 1.056 | b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19 |
| 3b-mx-Q3_K_S.gguf | B | 8.1529 | [8.152 – 8.154] | 6.1063 | 0.584 | 1.053 | b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25 |
| 3b-mx-Q3_K_S.gguf | C | 8.1518 | [8.151 – 8.152] | 5.9844 | 0.863 | 1.030 | b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31 |
| 3b-mx-Q3_K_S.gguf | D | 8.1514 | [8.149 – 8.152] | 6.1508 | 0.212 | 1.056 | b4a2_matrix.csv#9, b4a2_matrix.csv#11, b4a2_matrix.csv#13 |
| 3b-mx-Q4_0.gguf | A | 38.5628 | [38.533 – 38.572] | 5.8253 | 1.000 | 1.000 | b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-Q4_0.gguf | B | 13.9492 | [13.939 – 13.949] | 5.8001 | 1.000 | 1.000 | b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67 |
| 3b-mx-Q4_0.gguf | C | 9.4459 | [9.445 – 9.451] | 5.8119 | 1.000 | 1.000 | b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73 |
| 3b-mx-Q4_0.gguf | D | 38.5335 | [38.521 – 38.558] | 5.8267 | 1.000 | 1.000 | b4a2_matrix.csv#75, b4a2_matrix.csv#77, b4a2_matrix.csv#79 |
| 3b-mx-Q4_K_M.gguf | A | 21.8764 | ± 0.009 | 5.5213 | 0.567 | 0.948 | b4a2_matrix.csv#7 |
| 3b-mx-Q4_K_M.gguf | B | 12.2955 | ± 0.001 | 5.5440 | 0.881 | 0.956 | b4a2_matrix.csv#1 |
| 3b-mx-Q4_K_M.gguf | C | 12.2738 | ± 0.004 | 5.5407 | 1.299 | 0.953 | b4a2_matrix.csv#3 |
| 3b-mx-Q4_K_M.gguf | D | 21.8136 | ± 0.010 | 5.5176 | 0.566 | 0.947 | b4a2_matrix.csv#5 |
| 3b-mx-Q4_K_S.gguf | A | 22.1897 | ± 0.016 | 5.7721 | 0.575 | 0.991 | b4a2_matrix.csv#37 |
| 3b-mx-Q4_K_S.gguf | B | 13.8267 | ± 0.001 | 5.7911 | 0.991 | 0.998 | b4a2_matrix.csv#39 |
| 3b-mx-Q4_K_S.gguf | C | 13.8313 | ± 0.002 | 5.5919 | 1.464 | 0.962 | b4a2_matrix.csv#33 |
| 3b-mx-Q4_K_S.gguf | D | 22.1748 | ± 0.008 | 5.7631 | 0.575 | 0.989 | b4a2_matrix.csv#35 |
| 3b-mx-Q5_K_M.gguf | A | 18.5975 | ± 0.003 | 4.6647 | 0.482 | 0.801 | b4a2_matrix.csv#99 |
| 3b-mx-Q5_K_M.gguf | B | 8.8590 | ± 0.000 | 4.6101 | 0.635 | 0.795 | b4a2_matrix.csv#101 |
| 3b-mx-Q5_K_M.gguf | C | 8.8535 | ± 0.001 | 4.6130 | 0.937 | 0.794 | b4a2_matrix.csv#103 |
| 3b-mx-Q5_K_M.gguf | D | 18.5699 | ± 0.009 | 4.6775 | 0.482 | 0.803 | b4a2_matrix.csv#97 |
| 3b-mx-Q6_K.gguf | A | 18.6871 | ± 0.001 | 4.2135 | 0.485 | 0.723 | b4a2_matrix.csv#105 |
| 3b-mx-Q6_K.gguf | B | 6.7886 | ± 0.001 | 4.1154 | 0.487 | 0.710 | b4a2_matrix.csv#107 |
| 3b-mx-Q6_K.gguf | C | 6.7861 | ± 0.000 | 4.1181 | 0.718 | 0.709 | b4a2_matrix.csv#109 |
| 3b-mx-Q6_K.gguf | D | 18.7303 | ± 0.021 | 4.2164 | 0.486 | 0.724 | b4a2_matrix.csv#111 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 536) | A | 17.0672 | ± 0.038 | 3.2968 | 0.443 | 0.566 | b4a2_matrix.csv#55 |
| 3b-mx-Q8_0.gguf | B | 14.5663 | ± 0.005 | 3.3034 | 1.044 | 0.570 | b4a2_matrix.csv#49 |
| 3b-mx-Q8_0.gguf | C | 11.5206 | ± 0.002 | 3.3061 | 1.220 | 0.569 | b4a2_matrix.csv#51 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 43054) | D | 17.2483 | ± 0.008 | 3.2538 | 0.448 | 0.558 | b4a2_matrix.csv#53 |
| 3b-mx-pure-Q3_K.gguf | A | 8.1552 | ± 0.001 | 6.5550 | 0.211 | 1.125 | b4a2_matrix.csv#125 |
| 3b-mx-pure-Q3_K.gguf | B | 8.1530 | ± 0.000 | 6.5541 | 0.584 | 1.130 | b4a2_matrix.csv#127 |
| 3b-mx-pure-Q3_K.gguf | C | 8.1538 | ± 0.000 | 6.5680 | 0.863 | 1.130 | b4a2_matrix.csv#121 |
| 3b-mx-pure-Q3_K.gguf | D | 8.1546 | ± 0.000 | 6.5596 | 0.212 | 1.126 | b4a2_matrix.csv#123 |
| 3b-mx-pure-Q4_K.gguf | A | 22.4000 | ± 0.006 | 6.1349 | 0.581 | 1.053 | b4a2_matrix.csv#115 |
| 3b-mx-pure-Q4_K.gguf | B | 14.0531 | ± 0.001 | 6.2089 | 1.007 | 1.070 | b4a2_matrix.csv#117 |
| 3b-mx-pure-Q4_K.gguf | C | 14.0601 | ± 0.003 | 6.2159 | 1.488 | 1.070 | b4a2_matrix.csv#119 |
| 3b-mx-pure-Q4_K.gguf | D | 22.3877 | ± 0.008 | 6.1332 | 0.581 | 1.053 | b4a2_matrix.csv#113 |

Reference — Q4_0 pp512 per arm: A `38.5628` · B `13.9492` · C `9.4459` · D `38.5335`. tg128: A `5.8253` · B `5.8001` · C `5.8119` · D `5.8267`.

## Table 2 — Composition (bytes by tensor type)
Clock: **1800 MHz**. From `hermes-work/raw/matrix_files.csv`.

| file | bytes | bits/wt | params | f32 | iq4_nl | q2_K | q3_K | q4_0 | q4_K | q5_K | q6_K | q8_0 | total tensor B |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 3b-mx-IQ4_NL.gguf | 1,926,624,224 | 4.7974 | 3,212,749,888 | 700,672 | 1,542,979,584 | 0 | 0 | 0 | 0 | 51,904,512 | 320,126,976 | 0 | 1,915,711,744 |
| 3b-mx-Q2_K.gguf | 1,363,932,128 | 3.3963 | 3,212,749,888 | 700,672 | 0 | 578,027,520 | 454,164,480 | 0 | 0 | 0 | 320,126,976 | 0 | 1,353,019,648 |
| 3b-mx-Q3_K_M.gguf | 1,687,155,680 | 4.2012 | 3,212,749,888 | 700,672 | 0 | 0 | 756,940,800 | 0 | 576,847,872 | 21,626,880 | 320,126,976 | 0 | 1,676,243,200 |
| 3b-mx-Q3_K_S.gguf | 1,542,845,408 | 3.8418 | 3,212,749,888 | 700,672 | 0 | 0 | 1,211,105,280 | 0 | 0 | 0 | 320,126,976 | 0 | 1,531,932,928 |
| 3b-mx-Q4_0.gguf | 1,917,187,040 | 4.7739 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 1,585,446,912 | 0 | 0 | 320,126,976 | 0 | 1,906,274,560 |
| 3b-mx-Q4_K_M.gguf | 2,019,374,048 | 5.0284 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 1,362,493,440 | 0 | 642,170,880 | 0 | 2,005,364,992 |
| 3b-mx-Q4_K_S.gguf | 1,928,197,088 | 4.8014 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 1,535,901,696 | 60,555,264 | 320,126,976 | 0 | 1,917,284,608 |
| 3b-mx-Q5_K_M.gguf | 2,322,150,368 | 5.7823 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 0 | 1,665,269,760 | 642,170,880 | 0 | 2,308,141,312 |
| 3b-mx-Q6_K.gguf | 2,643,850,208 | 6.5834 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 0 | 0 | 2,610,216,960 | 0 | 2,610,917,632 |
| 3b-mx-Q8_0.gguf | 3,421,895,648 | 8.5208 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 0 | 0 | 0 | 3,413,360,640 | 3,414,061,312 |
| 3b-mx-pure-Q3_K.gguf | 1,388,938,208 | 3.4586 | 3,212,749,888 | 700,672 | 0 | 0 | 1,380,403,200 | 0 | 0 | 0 | 0 | 0 | 1,381,103,872 |
| 3b-mx-pure-Q4_K.gguf | 1,815,608,288 | 4.5210 | 3,212,749,888 | 700,672 | 0 | 0 | 0 | 0 | 1,807,073,280 | 0 | 0 | 0 | 1,807,773,952 |

## Table 3 — Decomposition: R_A / R_B / R_C and g
Clock: **1800 MHz**. R = pp512(Q4_0) ÷ pp512(file). Interval per the ratio rule: [min(Q4_0 launch means) ÷ max(file launch means), max(Q4_0) ÷ min(file)]. For single-launch files the denominator carries no range; the numerator (Q4_0, 3 launch means) carries the range.

| file | arm | R (point) | interval | src rows |
|---|---|---|---|---|
| 3b-mx-Q3_K_S.gguf | R_A | 4.730 | [4.726 – 4.732] | b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19, b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-Q3_K_S.gguf | R_B | 1.711 | [1.710 – 1.711] | b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67 |
| 3b-mx-Q3_K_S.gguf | R_C | 1.159 | [1.159 – 1.159] | b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73 |
| 3b-mx-pure-Q3_K.gguf | R_A | 4.729 | [4.725 – 4.730] | b4a2_matrix.csv#125, b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-pure-Q3_K.gguf | R_B | 1.711 | [1.710 – 1.711] | b4a2_matrix.csv#127, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67 |
| 3b-mx-pure-Q3_K.gguf | R_C | 1.158 | [1.158 – 1.159] | b4a2_matrix.csv#121, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73 |
| 3b-mx-Q2_K.gguf | R_A | 4.316 | [4.313 – 4.317] | b4a2_matrix.csv#95, b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-Q2_K.gguf | R_B | 1.561 | [1.559 – 1.561] | b4a2_matrix.csv#89, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67 |
| 3b-mx-Q2_K.gguf | R_C | 1.057 | [1.057 – 1.058] | b4a2_matrix.csv#91, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73 |

**g** (Q4_0 arm A ÷ arm C): point **4.082**, interval **[4.077 – 4.084]** (src rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73)

**Exploratory arm D** (no decision rule reads these): repack alone (D÷C) **4.079** · llamafile on top (A÷D) **1.001** · overlap ((A÷B)÷(D÷C)) **0.678**
Arm-D row ids: b4a2_matrix.csv#75, b4a2_matrix.csv#77, b4a2_matrix.csv#79

## Table 6 — Decode: tg128 × file bytes, ±10% of Q4_0 per arm
Clock: **1800 MHz**. Per the decode rule: in each arm, every format’s tg128 × file bytes within ±10% of Q4_0’s in the same arm. Q4_0 is the reference (1.000).

| file | arm | tg128×bytes | ratio to Q4_0 | src rows |
|---|---|---|---|---|
| 3b-mx-IQ4_NL.gguf | A | 11,157,179,139 | 0.999 | b4a2_matrix.csv#42 |
| 3b-mx-IQ4_NL.gguf | B | 11,115,327,081 | 1.000 | b4a2_matrix.csv#44 |
| 3b-mx-IQ4_NL.gguf | C | 11,099,274,448 | 0.996 | b4a2_matrix.csv#46 |
| 3b-mx-IQ4_NL.gguf | D | 11,195,154,829 | 1.002 | b4a2_matrix.csv#48 |
| 3b-mx-Q2_K.gguf | A | 8,997,772,957 | 0.806 | b4a2_matrix.csv#96 |
| 3b-mx-Q2_K.gguf | B | 8,938,515,562 | 0.804 | b4a2_matrix.csv#90 |
| 3b-mx-Q2_K.gguf | C | 8,962,042,027 | 0.804 | b4a2_matrix.csv#92 |
| 3b-mx-Q2_K.gguf | D | 8,996,880,945 | 0.805 | b4a2_matrix.csv#94 |
| 3b-mx-Q3_K_M.gguf | A | 10,102,941,285 | 0.905 | b4a2_matrix.csv#86 |
| 3b-mx-Q3_K_M.gguf | B | 10,008,786,188 | 0.900 | b4a2_matrix.csv#88 |
| 3b-mx-Q3_K_M.gguf | C | 10,036,443,731 | 0.901 | b4a2_matrix.csv#82 |
| 3b-mx-Q3_K_M.gguf | D | 10,100,260,395 | 0.904 | b4a2_matrix.csv#84 |
| 3b-mx-Q3_K_S.gguf | A | 9,487,965,435 | 0.850 | b4a2_matrix.csv#16, b4a2_matrix.csv#18, b4a2_matrix.csv#20 |
| 3b-mx-Q3_K_S.gguf | B | 9,421,100,058 | 0.847 | b4a2_matrix.csv#22, b4a2_matrix.csv#24, b4a2_matrix.csv#26 |
| 3b-mx-Q3_K_S.gguf | C | 9,232,950,060 | 0.829 | b4a2_matrix.csv#28, b4a2_matrix.csv#30, b4a2_matrix.csv#32 |
| 3b-mx-Q3_K_S.gguf | D | 9,489,742,793 | 0.850 | b4a2_matrix.csv#10, b4a2_matrix.csv#12, b4a2_matrix.csv#14 |
| 3b-mx-Q4_0.gguf | A | 11,168,252,931 | 1.000 | b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62 |
| 3b-mx-Q4_0.gguf | B | 11,119,843,959 | 1.000 | b4a2_matrix.csv#64, b4a2_matrix.csv#66, b4a2_matrix.csv#68 |
| 3b-mx-Q4_0.gguf | C | 11,142,541,536 | 1.000 | b4a2_matrix.csv#70, b4a2_matrix.csv#72, b4a2_matrix.csv#74 |
| 3b-mx-Q4_0.gguf | D | 11,170,959,999 | 1.000 | b4a2_matrix.csv#76, b4a2_matrix.csv#78, b4a2_matrix.csv#80 |
| 3b-mx-Q4_K_M.gguf | A | 11,149,567,912 | 0.998 | b4a2_matrix.csv#8 |
| 3b-mx-Q4_K_M.gguf | B | 11,195,421,838 | 1.007 | b4a2_matrix.csv#2 |
| 3b-mx-Q4_K_M.gguf | C | 11,188,836,660 | 1.004 | b4a2_matrix.csv#4 |
| 3b-mx-Q4_K_M.gguf | D | 11,142,059,879 | 0.997 | b4a2_matrix.csv#6 |
| 3b-mx-Q4_K_S.gguf | A | 11,129,684,709 | 0.997 | b4a2_matrix.csv#38 |
| 3b-mx-Q4_K_S.gguf | B | 11,166,347,449 | 1.004 | b4a2_matrix.csv#40 |
| 3b-mx-Q4_K_S.gguf | C | 10,782,293,009 | 0.968 | b4a2_matrix.csv#34 |
| 3b-mx-Q4_K_S.gguf | D | 11,112,375,284 | 0.995 | b4a2_matrix.csv#36 |
| 3b-mx-Q5_K_M.gguf | A | 10,832,116,244 | 0.970 | b4a2_matrix.csv#100 |
| 3b-mx-Q5_K_M.gguf | B | 10,705,354,700 | 0.963 | b4a2_matrix.csv#102 |
| 3b-mx-Q5_K_M.gguf | C | 10,712,063,393 | 0.961 | b4a2_matrix.csv#104 |
| 3b-mx-Q5_K_M.gguf | D | 10,861,923,367 | 0.972 | b4a2_matrix.csv#98 |
| 3b-mx-Q6_K.gguf | A | 11,139,778,248 | 0.997 | b4a2_matrix.csv#106 |
| 3b-mx-Q6_K.gguf | B | 10,880,561,955 | 0.978 | b4a2_matrix.csv#108 |
| 3b-mx-Q6_K.gguf | C | 10,887,539,075 | 0.977 | b4a2_matrix.csv#110 |
| 3b-mx-Q6_K.gguf | D | 11,147,514,154 | 0.998 | b4a2_matrix.csv#112 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 536) | A | 11,281,247,400 | 1.010 | b4a2_matrix.csv#56 |
| 3b-mx-Q8_0.gguf | B | 11,304,033,803 | 1.017 | b4a2_matrix.csv#50 |
| 3b-mx-Q8_0.gguf | C | 11,312,992,326 | 1.015 | b4a2_matrix.csv#52 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 43054) | D | 11,134,273,560 | 0.997 | b4a2_matrix.csv#54 |
| 3b-mx-pure-Q3_K.gguf | A | 9,104,483,009 | 0.815 | b4a2_matrix.csv#126 |
| 3b-mx-pure-Q3_K.gguf | B | 9,103,216,297 | 0.819 | b4a2_matrix.csv#128 |
| 3b-mx-pure-Q3_K.gguf | C | 9,122,503,093 | 0.819 | b4a2_matrix.csv#122 |
| 3b-mx-pure-Q3_K.gguf | D | 9,110,847,124 | 0.816 | b4a2_matrix.csv#124 |
| 3b-mx-pure-Q4_K.gguf | A | 11,138,584,364 | 0.997 | b4a2_matrix.csv#116 |
| 3b-mx-pure-Q4_K.gguf | B | 11,272,897,618 | 1.014 | b4a2_matrix.csv#118 |
| 3b-mx-pure-Q4_K.gguf | C | 11,285,565,117 | 1.013 | b4a2_matrix.csv#120 |
| 3b-mx-pure-Q4_K.gguf | D | 11,135,543,220 | 0.997 | b4a2_matrix.csv#114 |

Decode rule verdict per arm (±10% of Q4_0): arm A: FAIL · arm B: FAIL · arm C: FAIL · arm D: FAIL

## Table 4 — Scorecard (one row per pre-registered prediction, quoted verbatim)
Clock: **1800 MHz**. HIT or MISS on the point value at full precision, ranges inclusive; absolute-speed predictions are scored as written (stock clock, measured at 1800 MHz). Modal and centred values are listed but not scored. Probability statements report the band and the probability, no HIT/MISS.

- **H1** — `Q4_0 — arm A 1.00 (abs 40–47) | arm B 1.00 (abs 29–43) | arm C 1.00 (abs 20–36)` · measured: arm A: 1.000 (HIT) · arm B: 1.000 (HIT) · arm C: 1.000 (HIT) | abs: arm A abs 38.56 t/s: MISS (40–47) · arm B abs 13.95 t/s: MISS (29–43) · arm C abs 9.45 t/s: MISS (20–36) [stock clock, measured at 1800 MHz] · verdict: **ratio HIT · HIT · HIT · abs 0/3 HIT (stock bands, measured at 1800 MHz)** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73
- **H2** — `Q3_K_S — arm A 0.17–0.22 (modal 0.21) | arm B 0.19–0.32 (modal 0.26) | arm C 0.22–0.44 (modal 0.34)` · measured: arm A: 0.211 (HIT) · arm B: 0.584 (MISS) · arm C: 0.863 (MISS) · verdict: **HIT · MISS · MISS** · rows: b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19, b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **H3** — `Q3_K_M — arm A 0.16–0.21 | arm B 0.18–0.30 | arm C 0.15–0.35` · measured: arm A: 0.277 (MISS) · arm B: 0.691 (MISS) · arm C: 1.021 (MISS) · verdict: **MISS · MISS · MISS** · rows: b4a2_matrix.csv#85, b4a2_matrix.csv#87, b4a2_matrix.csv#81
- **H4** — `pure-Q3_K — arm A 0.15–0.21 | arm B 0.17–0.30 | arm C 0.14–0.35` · measured: arm A: 0.211 (MISS) · arm B: 0.584 (MISS) · arm C: 0.863 (MISS) · verdict: **MISS · MISS · MISS** · rows: b4a2_matrix.csv#125, b4a2_matrix.csv#127, b4a2_matrix.csv#121
- **H5** — `Q2_K — arm A 0.08–0.20 | arm B 0.09–0.29 | arm C 0.07–0.34` · measured: arm A: 0.232 (MISS) · arm B: 0.641 (MISS) · arm C: 0.946 (MISS) · verdict: **MISS · MISS · MISS** · rows: b4a2_matrix.csv#95, b4a2_matrix.csv#89, b4a2_matrix.csv#91
- **H6** — `Q4_K_S — arm A 0.52–0.66 | arm B 0.45–0.71 | arm C 0.40–0.81` · measured: arm A: 0.575 (HIT) · arm B: 0.991 (MISS) · arm C: 1.464 (MISS) · verdict: **HIT · MISS · MISS** · rows: b4a2_matrix.csv#37, b4a2_matrix.csv#39, b4a2_matrix.csv#33
- **H7** — `Q4_K_M — arm A 0.50–0.62 | arm B 0.44–0.68 | arm C 0.39–0.78` · measured: arm A: 0.567 (HIT) · arm B: 0.881 (MISS) · arm C: 1.299 (MISS) · verdict: **HIT · MISS · MISS** · rows: b4a2_matrix.csv#7, b4a2_matrix.csv#1, b4a2_matrix.csv#3
- **H8** — `pure-Q4_K — arm A 0.50–0.62 | arm B 0.43–0.67 | arm C 0.38–0.77` · measured: arm A: 0.581 (HIT) · arm B: 1.007 (MISS) · arm C: 1.488 (MISS) · verdict: **HIT · MISS · MISS** · rows: b4a2_matrix.csv#115, b4a2_matrix.csv#117, b4a2_matrix.csv#119
- **H9** — `Q5_K_M — arm A 0.42–0.52 | arm B 0.37–0.57 | arm C 0.32–0.64` · measured: arm A: 0.482 (HIT) · arm B: 0.635 (MISS) · arm C: 0.937 (MISS) · verdict: **HIT · MISS · MISS** · rows: b4a2_matrix.csv#99, b4a2_matrix.csv#101, b4a2_matrix.csv#103
- **H10** — `Q6_K — arm A 0.40–0.50 | arm B 0.36–0.55 | arm C 0.31–0.62` · measured: arm A: 0.485 (HIT) · arm B: 0.487 (HIT) · arm C: 0.718 (MISS) · verdict: **HIT · HIT · MISS** · rows: b4a2_matrix.csv#105, b4a2_matrix.csv#107, b4a2_matrix.csv#109
- **H11** — `Q8_0 — arm A 0.33–0.42 | arm B 0.30–0.46 | arm C 0.26–0.52 ★ swap (pswpout 536 / 43054)` · measured: arm A: 0.443 (MISS) · arm B: 1.044 (MISS) · arm C: 1.220 (MISS) · verdict: **MISS · MISS · MISS** · rows: b4a2_matrix.csv#55, b4a2_matrix.csv#49, b4a2_matrix.csv#51
- **H12** — `IQ4_NL — arm A 0.30–0.55 | arm B 0.24–0.65 | arm C 0.20–0.72` · measured: arm A: 0.691 (MISS) · arm B: 0.677 (MISS) · arm C: 1.000 (MISS) · verdict: **MISS · MISS · MISS** · rows: b4a2_matrix.csv#41, b4a2_matrix.csv#43, b4a2_matrix.csv#45
- **R1** — `R_A (Q4_0 / Q3_K_S, arm A): 4.5–5.9, modal 4.7` · measured: 4.730 · verdict: **HIT** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19
- **R2** — `R_B (repack-off build, arm B): 3.1–5.3, modal 3.8` · measured: 1.711 · verdict: **MISS** · rows: b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67, b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25
- **R3** — `g = Q4_0 arm A / arm C: 1.3–2.0, modal 1.6` · measured: 4.082 · verdict: **MISS** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73
- **R4** — `R_C (arm C): ≈ R_A ÷ g = 2.3–4.5, modal 2.9` · measured: 1.159 · verdict: **MISS** · rows: b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **R5** — `Q3_K_S arm B vs arm A (control): −6 % to +1 %, modal −2 %` · measured: -0.00% · verdict: **HIT** · rows: b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19, b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25
- **R6** — `Q4_0 arm A / arm B pp512: 1.10–1.45, modal 1.25` · measured: 2.765 · verdict: **MISS** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67
- **R7** — `tg128(Q3_K_S) / tg128(Q4_0): 0.95–1.15` · measured: 1.056 · verdict: **HIT** · rows: b4a2_matrix.csv#16, b4a2_matrix.csv#18, b4a2_matrix.csv#20, b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62
- **R8** — `tg128(Q6_K) / tg128(Q4_0): 0.62–0.75` · measured: 0.723 · verdict: **HIT** · rows: b4a2_matrix.csv#106, b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62
- **R9** — `tg128(Q8_0) / tg128(Q4_0): 0.50–0.62 ★ swap (pswpout 536 / 43054)` · measured: 0.566 · verdict: **HIT** · rows: b4a2_matrix.csv#56, b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62
- **H-Q3** — `Q3 rule: fails on this device, in every arm.` · measured: arm A: FAIL · arm B: FAIL · arm C: FAIL · arm D: FAIL · verdict: **HIT** · rows: b4a2_matrix.csv#42, b4a2_matrix.csv#96, b4a2_matrix.csv#86, b4a2_matrix.csv#16, b4a2_matrix.csv#18, b4a2_matrix.csv#20, b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62, b4a2_matrix.csv#8, b4a2_matrix.csv#38, b4a2_matrix.csv#100, b4a2_matrix.csv#106, b4a2_matrix.csv#56, b4a2_matrix.csv#126, b4a2_matrix.csv#116, b4a2_matrix.csv#44, b4a2_matrix.csv#90, b4a2_matrix.csv#88, b4a2_matrix.csv#22, b4a2_matrix.csv#24, b4a2_matrix.csv#26, b4a2_matrix.csv#64, b4a2_matrix.csv#66, b4a2_matrix.csv#68, b4a2_matrix.csv#2, b4a2_matrix.csv#40, b4a2_matrix.csv#102, b4a2_matrix.csv#108, b4a2_matrix.csv#50, b4a2_matrix.csv#128, b4a2_matrix.csv#118, b4a2_matrix.csv#46, b4a2_matrix.csv#92, b4a2_matrix.csv#82, b4a2_matrix.csv#28, b4a2_matrix.csv#30, b4a2_matrix.csv#32, b4a2_matrix.csv#70, b4a2_matrix.csv#72, b4a2_matrix.csv#74, b4a2_matrix.csv#4, b4a2_matrix.csv#34, b4a2_matrix.csv#104, b4a2_matrix.csv#110, b4a2_matrix.csv#52, b4a2_matrix.csv#122, b4a2_matrix.csv#120
- **H-prob** — `R_C ≥ 2.5 ≈ 0.8 | R_C in 1.5–2.5 ≈ 0.15 | R_C ≤ 1.5 ≈ 0.05` · measured: R_C measured 1.159 → R_C ≤ 1.5 (p ≈ 0.05) · verdict: **no HIT/MISS** · rows: b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **C1** — `R_A (Q4_0 / Q3_K_S, normal build): 4.7-5.3` · measured: 4.730 · verdict: **HIT** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19
- **C2** — `R_C (Q4_0 / Q3_K_S, no shortcuts): 2.4-3.1, centered on 2.7` · measured: 1.159 · verdict: **MISS** · rows: b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **C3** — `g = Q4_0 normal / Q4_0 no shortcuts: about 1.5-2.2, centered near 1.85` · measured: 4.082 · verdict: **MISS** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73
- **C4** — `Repack gain (Q4_0 normal / repack-off build): 1.15-1.9, centered on 1.5` · measured: 2.765 · verdict: **MISS** · rows: b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61, b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67
- **C5** — `R_B (repack-off build): about 2.5-4.6, centered near 3.3` · measured: 1.711 · verdict: **MISS** · rows: b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67, b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25
- **C6** — `Q4_K_S / Q4_0 reading speed, normal build: 0.55-0.78, centered on 0.65` · measured: 0.575 · verdict: **HIT** · rows: b4a2_matrix.csv#37, b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61
- **C7** — `Decode rule (writing speed x file size constant within +-10% across formats): FAILS, in all three builds` · measured: arm A: FAIL · arm B: FAIL · arm C: FAIL · verdict: **HIT** · rows: b4a2_matrix.csv#42, b4a2_matrix.csv#96, b4a2_matrix.csv#86, b4a2_matrix.csv#16, b4a2_matrix.csv#18, b4a2_matrix.csv#20, b4a2_matrix.csv#58, b4a2_matrix.csv#60, b4a2_matrix.csv#62, b4a2_matrix.csv#8, b4a2_matrix.csv#38, b4a2_matrix.csv#100, b4a2_matrix.csv#106, b4a2_matrix.csv#56, b4a2_matrix.csv#126, b4a2_matrix.csv#116, b4a2_matrix.csv#44, b4a2_matrix.csv#90, b4a2_matrix.csv#88, b4a2_matrix.csv#22, b4a2_matrix.csv#24, b4a2_matrix.csv#26, b4a2_matrix.csv#64, b4a2_matrix.csv#66, b4a2_matrix.csv#68, b4a2_matrix.csv#2, b4a2_matrix.csv#40, b4a2_matrix.csv#102, b4a2_matrix.csv#108, b4a2_matrix.csv#50, b4a2_matrix.csv#128, b4a2_matrix.csv#118, b4a2_matrix.csv#46, b4a2_matrix.csv#92, b4a2_matrix.csv#82, b4a2_matrix.csv#28, b4a2_matrix.csv#30, b4a2_matrix.csv#32, b4a2_matrix.csv#70, b4a2_matrix.csv#72, b4a2_matrix.csv#74, b4a2_matrix.csv#4, b4a2_matrix.csv#34, b4a2_matrix.csv#104, b4a2_matrix.csv#110, b4a2_matrix.csv#52, b4a2_matrix.csv#122, b4a2_matrix.csv#120
- **C8** — `Confidence in the Q1 outcome (R_C): R_C >= 2.5: 80 % | R_C 1.5-2.5: 17 % | R_C <= 1.5: 3 %` · measured: R_C measured 1.159 → R_C ≤ 1.5 (p ≈ 0.03) · verdict: **no HIT/MISS** · rows: b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **cl-1** — `R_C about 1.5-2.5 (the middle band of the Q1 rule).` · measured: 1.159 · verdict: **MISS** · rows: b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73, b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31
- **cl-2** — `Q4_K_S arm-A reading speed (pp512) about 0.6-1.1x Q4_0.` · measured: 0.575 · verdict: **MISS** · rows: b4a2_matrix.csv#37, b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61

**Decision rules.** Q1 — R_C = **1.159** → ≤ 1.5 → kernel coverage explains. Q2 — pp512/Q4_0 by arm A: Q4_K_S **0.575** · Q4_K_M **0.567** · Q5_K_M **0.482** · Q6_K **0.485**. Q3 — decode rule: FAIL on arm A (3b-mx-Q2_K.gguf, 3b-mx-Q3_K_S.gguf, 3b-mx-pure-Q3_K.gguf out of tolerance) · arm B (3b-mx-Q2_K.gguf, 3b-mx-Q3_K_S.gguf, 3b-mx-pure-Q3_K.gguf) · arm C (3b-mx-Q2_K.gguf, 3b-mx-Q3_K_S.gguf, 3b-mx-pure-Q3_K.gguf) · arm D (3b-mx-Q2_K.gguf, 3b-mx-Q3_K_S.gguf, 3b-mx-pure-Q3_K.gguf). Q4 — Hermes’ per-format ratios in Table 1; Corey’s in Table 4. Controls — Q3_K_S arm A vs arm B ±5%: -0.00% (PASS) · arm D vs arm A ±5%: exploratory. Contamination control — **Mode B (Amendment 2)**, not CONTROL=1 (replaced under Amendment 2).

## Table 5 — Controls
Clock: **1800 MHz**.
**Contamination control.** The Card B4 contamination control (CONTROL=1) was **replaced by Mode B under Amendment 2** — Mode B rows carry no CONTROL marker, so that control does not apply. Anchors against the 2026-10-22 reference are informational (Amendment 3(d)); the in-session drift lines are the control:

**In-session anchors** (reference pp512 42.23 / 9.07 from 2026-10-22):
> [2026-11-21T06:08:14Z] EARLY_REF hermes3b-gsq-gs32-allq4.gguf: head=38.50 ref=42.23 diff=8.83% FAIL(informational — Amendment 3(d))
> [2026-11-21T06:08:14Z] EARLY_REF hermes3b-orig-q3_k_s.gguf: head=8.15 ref=9.07 diff=10.10% FAIL(informational — Amendment 3(d))
> [2026-11-21T11:30:35Z] ANCHOR_DRIFT hermes3b-gsq-gs32-allq4.gguf: head=38.50 tail=38.54 drift=0.10% PASS
> [2026-11-21T11:30:35Z] ANCHOR_DRIFT hermes3b-orig-q3_k_s.gguf: head=8.15 tail=8.15 drift=0.02% PASS

**Q3_K_S arm A vs arm B (expected ±5%):** measured -0.00% — PASS (point value, full precision).
**Arm D vs arm A (exploratory, ±5%):** measured -0.02% — PASS — no decision reads it.

**Context (no verdict).** Arm’s reported 3–3.2× prefill (arXiv 2501.00032, AWS Graviton3 vs llama.cpp Q4_0 @ prompt 128) vs our Q4_0 arm A / arm B prefill ratio **2.765** — hardware and baseline differ (context, not a test).

## Table 7 — Fast-path fraction (arm A) and memory
Clock: **1800 MHz**.

**Fast-path fraction (repack_mib ÷ mapped_mib, arm A)** — Q3_K_S carries the 308 MiB repack buffer.

| file | fraction | repack_mib | mapped_mib | src rows |
|---|---|---|---|---|
| 3b-mx-IQ4_NL.gguf | 1.007 | 1829.230 | 1816.400 | b4a2_matrix.csv#41 |
| 3b-mx-Q2_K.gguf | 0.238 | 308.230 | 1293.280 | b4a2_matrix.csv#95 |
| 3b-mx-Q3_K_M.gguf | 0.549 | 878.980 | 1601.530 | b4a2_matrix.csv#85 |
| 3b-mx-Q3_K_S.gguf | 0.211 | 308.230 | 1463.900 | b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19 |
| 3b-mx-Q4_0.gguf | 1.007 | 1820.230 | 1807.400 | b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-Q4_K_M.gguf | 1.007 | 1917.690 | 1904.850 | b4a2_matrix.csv#7 |
| 3b-mx-Q4_K_S.gguf | 1.007 | 1830.730 | 1817.900 | b4a2_matrix.csv#37 |
| 3b-mx-Q5_K_M.gguf | 1.007 | 2206.440 | 2190.600 | b4a2_matrix.csv#99 |
| 3b-mx-Q6_K.gguf | 1.008 | 2513.230 | 2494.210 | b4a2_matrix.csv#105 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 536) | 1.008 | 3255.230 | 3230.400 | b4a2_matrix.csv#55 |
| 3b-mx-pure-Q3_K.gguf | 0.000 | 0.000 | 1317.120 | b4a2_matrix.csv#125 |
| 3b-mx-pure-Q4_K.gguf | 1.008 | 1723.360 | 1710.530 | b4a2_matrix.csv#115 |

**Memory — peak RSS per file and arm** (max over launches):

| file | arm | RSS peak (MB) | mapped (MiB) | repack (MiB) | launches | src rows |
|---|---|---|---|---|---|---|
| 3b-mx-IQ4_NL.gguf | A | 3,839 | 1,816 | 1,829 | 1 | b4a2_matrix.csv#41 |
| 3b-mx-IQ4_NL.gguf | B | 2,022 | 1,830 | 0 | 1 | b4a2_matrix.csv#43 |
| 3b-mx-IQ4_NL.gguf | C | 2,022 | 1,830 | 0 | 1 | b4a2_matrix.csv#45 |
| 3b-mx-IQ4_NL.gguf | D | 3,839 | 1,816 | 1,829 | 1 | b4a2_matrix.csv#47 |
| 3b-mx-Q2_K.gguf | A | 1,795 | 1,293 | 308 | 1 | b4a2_matrix.csv#95 |
| 3b-mx-Q2_K.gguf | B | 1,485 | 1,293 | 0 | 1 | b4a2_matrix.csv#89 |
| 3b-mx-Q2_K.gguf | C | 1,486 | 1,293 | 0 | 1 | b4a2_matrix.csv#91 |
| 3b-mx-Q2_K.gguf | D | 1,794 | 1,293 | 308 | 1 | b4a2_matrix.csv#93 |
| 3b-mx-Q3_K_M.gguf | A | 2,673 | 1,602 | 879 | 1 | b4a2_matrix.csv#85 |
| 3b-mx-Q3_K_M.gguf | B | 1,794 | 1,602 | 0 | 1 | b4a2_matrix.csv#87 |
| 3b-mx-Q3_K_M.gguf | C | 1,794 | 1,602 | 0 | 1 | b4a2_matrix.csv#81 |
| 3b-mx-Q3_K_M.gguf | D | 2,673 | 1,602 | 879 | 1 | b4a2_matrix.csv#83 |
| 3b-mx-Q3_K_S.gguf | A | 1,965 | 1,464 | 308 | 3 | b4a2_matrix.csv#15, b4a2_matrix.csv#17, b4a2_matrix.csv#19 |
| 3b-mx-Q3_K_S.gguf | B | 1,657 | 1,464 | 0 | 3 | b4a2_matrix.csv#21, b4a2_matrix.csv#23, b4a2_matrix.csv#25 |
| 3b-mx-Q3_K_S.gguf | C | 1,656 | 1,464 | 0 | 3 | b4a2_matrix.csv#27, b4a2_matrix.csv#29, b4a2_matrix.csv#31 |
| 3b-mx-Q3_K_S.gguf | D | 1,965 | 1,464 | 308 | 3 | b4a2_matrix.csv#9, b4a2_matrix.csv#11, b4a2_matrix.csv#13 |
| 3b-mx-Q4_0.gguf | A | 3,820 | 1,807 | 1,820 | 3 | b4a2_matrix.csv#57, b4a2_matrix.csv#59, b4a2_matrix.csv#61 |
| 3b-mx-Q4_0.gguf | B | 2,013 | 1,821 | 0 | 3 | b4a2_matrix.csv#63, b4a2_matrix.csv#65, b4a2_matrix.csv#67 |
| 3b-mx-Q4_0.gguf | C | 2,013 | 1,821 | 0 | 3 | b4a2_matrix.csv#69, b4a2_matrix.csv#71, b4a2_matrix.csv#73 |
| 3b-mx-Q4_0.gguf | D | 3,820 | 1,807 | 1,820 | 3 | b4a2_matrix.csv#75, b4a2_matrix.csv#77, b4a2_matrix.csv#79 |
| 3b-mx-Q4_K_M.gguf | A | 4,015 | 1,905 | 1,918 | 1 | b4a2_matrix.csv#7 |
| 3b-mx-Q4_K_M.gguf | B | 2,111 | 1,918 | 0 | 1 | b4a2_matrix.csv#1 |
| 3b-mx-Q4_K_M.gguf | C | 2,111 | 1,918 | 0 | 1 | b4a2_matrix.csv#3 |
| 3b-mx-Q4_K_M.gguf | D | 4,015 | 1,905 | 1,918 | 1 | b4a2_matrix.csv#5 |
| 3b-mx-Q4_K_S.gguf | A | 3,841 | 1,818 | 1,831 | 1 | b4a2_matrix.csv#37 |
| 3b-mx-Q4_K_S.gguf | B | 2,024 | 1,831 | 0 | 1 | b4a2_matrix.csv#39 |
| 3b-mx-Q4_K_S.gguf | C | 2,024 | 1,831 | 0 | 1 | b4a2_matrix.csv#33 |
| 3b-mx-Q4_K_S.gguf | D | 3,841 | 1,818 | 1,831 | 1 | b4a2_matrix.csv#35 |
| 3b-mx-Q5_K_M.gguf | A | 4,590 | 2,191 | 2,206 | 1 | b4a2_matrix.csv#99 |
| 3b-mx-Q5_K_M.gguf | B | 2,400 | 2,207 | 0 | 1 | b4a2_matrix.csv#101 |
| 3b-mx-Q5_K_M.gguf | C | 2,400 | 2,207 | 0 | 1 | b4a2_matrix.csv#103 |
| 3b-mx-Q5_K_M.gguf | D | 4,590 | 2,191 | 2,206 | 1 | b4a2_matrix.csv#97 |
| 3b-mx-Q6_K.gguf | A | 5,200 | 2,494 | 2,513 | 1 | b4a2_matrix.csv#105 |
| 3b-mx-Q6_K.gguf | B | 2,706 | 2,514 | 0 | 1 | b4a2_matrix.csv#107 |
| 3b-mx-Q6_K.gguf | C | 2,706 | 2,514 | 0 | 1 | b4a2_matrix.csv#109 |
| 3b-mx-Q6_K.gguf | D | 5,200 | 2,494 | 2,513 | 1 | b4a2_matrix.csv#111 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 536) | A | 6,591 | 3,230 | 3,255 | 1 | b4a2_matrix.csv#55 |
| 3b-mx-Q8_0.gguf | B | 3,447 | 3,256 | 0 | 1 | b4a2_matrix.csv#49 |
| 3b-mx-Q8_0.gguf | C | 3,447 | 3,256 | 0 | 1 | b4a2_matrix.csv#51 |
| 3b-mx-Q8_0.gguf ★ swap (pswpout 43054) | D | 6,415 | 3,230 | 3,255 | 1 | b4a2_matrix.csv#53 |
| 3b-mx-pure-Q3_K.gguf | A | 1,509 | 1,317 | 0 | 1 | b4a2_matrix.csv#125 |
| 3b-mx-pure-Q3_K.gguf | B | 1,510 | 1,317 | 0 | 1 | b4a2_matrix.csv#127 |
| 3b-mx-pure-Q3_K.gguf | C | 1,510 | 1,317 | 0 | 1 | b4a2_matrix.csv#121 |
| 3b-mx-pure-Q3_K.gguf | D | 1,509 | 1,317 | 0 | 1 | b4a2_matrix.csv#123 |
| 3b-mx-pure-Q4_K.gguf | A | 3,627 | 1,711 | 1,723 | 1 | b4a2_matrix.csv#115 |
| 3b-mx-pure-Q4_K.gguf | B | 1,916 | 1,724 | 0 | 1 | b4a2_matrix.csv#117 |
| 3b-mx-pure-Q4_K.gguf | C | 1,916 | 1,724 | 0 | 1 | b4a2_matrix.csv#119 |
| 3b-mx-pure-Q4_K.gguf | D | 3,626 | 1,711 | 1,723 | 1 | b4a2_matrix.csv#113 |

**Arm A vs arm B — does arm A hold roughly twice the weights of arm B?**
- 3b-mx-IQ4_NL.gguf: RSS arm A 3,839 MB vs arm B 2,022 MB → **1.90×**
- 3b-mx-Q2_K.gguf: RSS arm A 1,795 MB vs arm B 1,485 MB → **1.21×**
- 3b-mx-Q3_K_M.gguf: RSS arm A 2,673 MB vs arm B 1,794 MB → **1.49×**
- 3b-mx-Q3_K_S.gguf: RSS arm A 1,965 MB vs arm B 1,657 MB → **1.19×**
- 3b-mx-Q4_0.gguf: RSS arm A 3,820 MB vs arm B 2,013 MB → **1.90×**
- 3b-mx-Q4_K_M.gguf: RSS arm A 4,015 MB vs arm B 2,111 MB → **1.90×**
- 3b-mx-Q4_K_S.gguf: RSS arm A 3,841 MB vs arm B 2,024 MB → **1.90×**
- 3b-mx-Q5_K_M.gguf: RSS arm A 4,590 MB vs arm B 2,400 MB → **1.91×**
- 3b-mx-Q6_K.gguf: RSS arm A 5,200 MB vs arm B 2,706 MB → **1.92×**
- 3b-mx-Q8_0.gguf: RSS arm A 6,591 MB vs arm B 3,447 MB → **1.91×**
- 3b-mx-pure-Q3_K.gguf: RSS arm A 1,509 MB vs arm B 1,510 MB → **1.00×**
- 3b-mx-pure-Q4_K.gguf: RSS arm A 3,627 MB vs arm B 1,916 MB → **1.89×**

**Fast-path fraction plot** — skipped: matplotlib is not installed on this host (`ModuleNotFoundError: No module named 'matplotlib'`); the table above is the substitute. `scripts/plot_matrix.py` writes the PNG when matplotlib is present.
**Micro and perf phases** — did not run for this card; no rows below.
