#!/usr/bin/env bash
# Card B1 step 3-4 — quantize the 3B matrix (12 files) on the quantization host.
# Written by Hermes 2026-11-02 for hermes-work/cards/B1.md. Runnable top to bottom
# from ~/matrix-work on the quantization host. No imatrix anywhere (v1 rule). Source is bf16
# (recorded choice: bf16, not f16 — it is the only 3B source on the forge).
# Pinned build: llama-pinned @ 5aa3a64596a1dc67a5aeb55dbd3d743f4d84126c (see report).
set -euo pipefail

Q="$HOME/matrix-work/llama-pinned/build-pinned/bin/llama-quantize"
SRC="$HOME/gsq-work/hermes3b-orig-bf16.gguf"
OUT="$HOME/matrix-work/out"
mkdir -p "$OUT"
cd "$OUT"

# mixed (default recipes): ten types
# NOTE (pitfall found 2026-11-02 at this commit): try_parse_ftype() falls back to
# std::stoi, so an output path starting with a digit ("3b-mx-...") is consumed as a
# NUMERIC ftype (stoi("3B-MX-Q2_K.GGUF") == 3 == Q4_1) and the real type argument
# lands in the nthread slot -> "invalid nthread" abort. The "./" prefix makes stoi
# throw, so argv[2] is correctly treated as the output path. Files on disk keep the
# exact card names.
for T in Q2_K Q3_K_S Q3_K_M Q4_0 Q4_K_S Q4_K_M Q5_K_M Q6_K Q8_0 IQ4_NL; do
    echo "== $T $(date -u +%H:%M:%S)"
    "$Q" "$SRC" "./3b-mx-$T.gguf" "$T"
done

# pure (--pure turns off k-quant mixing): two types
echo "== pure Q3_K $(date -u +%H:%M:%S)"
"$Q" --pure "$SRC" ./3b-mx-pure-Q3_K.gguf Q3_K
echo "== pure Q4_K $(date -u +%H:%M:%S)"
"$Q" --pure "$SRC" ./3b-mx-pure-Q4_K.gguf Q4_K

sha256sum 3b-mx-*.gguf > matrix_sha256.txt
ls -l 3b-mx-*.gguf
echo "DONE $(date -u +%FT%TZ)"
