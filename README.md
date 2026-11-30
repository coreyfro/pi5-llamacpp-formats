# Which llama.cpp formats are fast on a Raspberry Pi 5?

[![DOI](https://zenodo.org/badge/DOI/10.5281/zenodo.24663490.svg)](https://doi.org/10.5281/zenodo.24663490)

On a Raspberry Pi 5, llama.cpp processes prompts **4.7× more slowly with Q3_K_S than with Q4_0**. That gap is almost entirely **kernel coverage**: Q4_0 has an optimized "repacked" fast path on this CPU and Q3_K_S has none. With all fast paths switched off, Q4_0 is only 1.16× faster.

Repacking happens in RAM when the model loads: **your GGUF files stay exactly as they are.** **The catch is memory.** Repacking keeps a private, rearranged copy of the weights, about one file's worth, that the system can't reclaim. Without repacking, the weights stay in file cache the kernel can drop when it needs memory. Peak RSS shows about 1.9×, but that double-counts the reclaimable cache. `--no-mmap` doesn't help; it uses more memory, not less ([exploratory test](exploratory/nommap/)).

**The note:** [`note/note.pdf`](note/note.pdf), with Markdown source in [`note/note.md`](note/note.md).

## Try it on your own board (15 minutes)

Don't take our word for it. Build llama.cpp twice: the default build, and a generic build with `-DGGML_CPU_REPACK=OFF -DGGML_LLAMAFILE=OFF`. Make a Q4_0 and a Q3_K_S file of any small model, then run:

```
for b in build-generic build-default; do for m in Q4_0 Q3_K_S; do
  GGML_DISABLE_VULKAN=1 ./$b/bin/llama-bench -m model-$m.gguf -ngl 0 -p 512 -n 0 -r 3 -t 4
done; done
```

With our files (Hermes 3 3B) on a Pi 5, the Q4_0 ÷ Q3_K_S ratio comes out at about 1.16 in the generic build and about 4.7 in the default build. If your board gives something different, we'd like to hear about it.

## What to run on a Pi 5

Hermes 3 3B, llama.cpp b9459 (commit 5aa3a6459), Raspberry Pi 5 8 GB, CPU fixed at 1.8 GHz, 4 threads. Prompt processing is `pp512`; generation is `tg128`.

| Format | File size (GB) | Prompt processing, default build (tokens/s) | Generation (tokens/s) | Prompt processing without fast paths (tokens/s) |
|---|---:|---:|---:|---:|
| Q4_0 | 1.92 | 38.6 | 5.83 | 9.4 |
| IQ4_NL | 1.93 | 26.6 | 5.79 | 9.4 |
| pure-Q4_K | 1.82 | 22.4 | 6.13 | 14.1 |
| Q4_K_S | 1.93 | 22.2 | 5.77 | 13.8 |
| Q4_K_M | 2.02 | 21.9 | 5.52 | 12.3 |
| Q6_K | 2.64 | 18.7 | 4.21 | 6.8 |
| Q5_K_M | 2.32 | 18.6 | 4.66 | 8.9 |
| Q8_0 | 3.42 | 17.1 | 3.30 | 11.5 |
| Q3_K_M | 1.69 | 10.7 | 5.99 | 9.6 |
| Q2_K | 1.36 | 8.9 | 6.60 | 8.9 |
| pure-Q3_K | 1.39 | 8.2 | 6.55 | 8.2 |
| Q3_K_S | 1.54 | 8.2 | 6.15 | 8.2 |

- **Prompt-heavy work:** Q4_0, then IQ4_NL, then the Q4_K family. The Q3_K and Q2_K formats are 3.6–4.7× slower than Q4_0, even though they're smaller.
- **Generation-heavy work:** speed follows file size from 4 bits up. Going below 4 bits buys less speed than the size suggests.
- **Memory:** repacked formats need about one extra file's worth of memory that can't be reclaimed (peak RSS reads about 1.9×). Keep mmap on, and leave headroom on 8 GB.
- **Quality** was not measured here.

These numbers hold for this CPU class (Cortex-A76: dotprod, no i8mm) and this commit. They reflect our best knowledge at the time of measurement (2026-11-21). Corrections are welcome: please open an issue.

## What's here

| Folder | Contents |
|---|---|
| `note/` | the note (Markdown, PDF), its references, the scripts that generate its tables and figure, and `check_numbers.py`, which checks every number in the note against the raw data |
| `raw/` | per-row results of the measured run (`b4a2_*`), the 12 files' sizes and tensor types, the four builds' CMake caches, `SHA256SUMS.txt` |
| `results/` | all analysis tables and the full prediction scorecard |
| `analysis/` | `analyze_matrix.py`, which regenerates `results/` byte for byte (`python3 analysis/analyze_matrix.py`) |
| `harness/` | the measurement harness and runbook (`run_matrix.sh`, `format_matrix.sh`, `bench_monitor.py`, `MODE_B.md`) and the quantization script |
| `prereg/` | the pre-registration, frozen before measuring, with its six dated amendments |
| `exploratory/` | tests run after publication, not pre-registered (`nommap/`: repacking's memory cost and `--no-mmap`) |
| `process/` | the audit log of process errors, including those made by AI tools |

`REDACTIONS.md` lists the seven files edited before publication, to remove a username and a hostname.

## AI use

AI assistance was used throughout: Claude (Anthropic) for planning, review and drafting, and a local agent for scripts and data collection. The author made every decision and independently reproduced the headline. Details are in §8 of the note.

## Citing

Corey McGuire. *Which llama.cpp formats are fast on a Raspberry Pi 5? Kernel coverage, not format, explains the prefill gap.* 2026. DOI: [10.5281/zenodo.24663490](https://doi.org/10.5281/zenodo.24663490)

## License

Code: MIT. The note, figures and data: CC BY 4.0. See `LICENSE`.
