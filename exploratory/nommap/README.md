# Exploratory: repacking's memory cost, and whether `--no-mmap` helps

Measured 2026-11-30, after publication; **not pre-registered**. One run per row, same board and builds as the note (Pi 5 at 1.8 GHz, llama.cpp b9459), memory reset before each run. Files: `nommap_test.py` (the script), `nommap_test.txt` (its output). The script was recreated from the version that was run; the output was copied from the author's terminal.

- **Peak RSS** is what the note reports (about 1.9× with repacking). It counts mapped file pages, which the kernel can reclaim.
- **System memory taken** is how far `MemAvailable` dropped during the run: memory the kernel could not reclaim, including llama-bench's own working buffers.

Findings:
- **Repacking's real cost is about one extra copy of the weights that can't be reclaimed,** not a doubling. Q4_0 3B takes 2,088 MiB with repacking against 232 MiB without, because without repacking the weights stay in reclaimable file cache.
- **`--no-mmap` doesn't help.** It lowers the peak-RSS reading (Q4_0 3,820 → 2,512 MiB) but takes *more* memory: 2,485 against 2,088 MiB for Q4_0, and 4,244 against 3,555 for Q8_0. Speed is unchanged. Keep mmap on (the default).
- No run swapped. The swap seen during Q8_0 rows in the main run likely depended on the board's state at that point in a 5.5-hour session.
