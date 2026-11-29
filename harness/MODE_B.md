# Mode B runbook — agent QUIT (PLAN §3; PREREGISTRATION Amendment 2, as amended by 3)

Mode B = measurement runs happen with the Hermes agent **quit** — not idle,
not SIGSTOP-frozen (a freeze was tried and rejected: it missed separately
started services). Hermes prepares, **Corey runs**; the paper says "agent
quit; board witnessed idle". Rehearsal rows (`b3rev*`, `modeb*`) are excluded
from all results. `--pin-governor` is never used (Amendment 3(c): the governor
is recorded per run, not pinned). The launcher refuses to start while any
Hermes process exists, while the board is warm, or while it is not idle.

## Corey's checklist — every measurement session

1. Reboot the Pi (clears the sticky throttle bits 16–19).
2. Quit Hermes (`/exit` in the TUI; verify `pgrep -x hermes` is empty).
   Close `btop`. Open no page served by the Pi and no Xpra session.
3. Pre-flight + inventory:
   ```bash
   ~/gsq-bench/matrix/run_matrix.sh check
   ```
   Saves the inventory (processes, listening ports with owners via
   `sudo ss -ltnp`, running services, timers — names only, never arguments,
   tokens or environment) to `hermes-work/raw/inventory_<UTC>.txt`, then runs
   the board checks. Must end **0 FAIL**.
4. Launch (see the session-specific commands below). Start around 08:00 local
   so the run ends before the 15:41 tmpfiles timer; avoid the 18:26 and
   midnight timers.
5. Hands off until the screen session ends — no kill, no edits, no polling.
   Then restart Hermes and say "check B4".

## Confirmation run (before B4 attempt 2; sessions qual4a + qual4b, ~2×30 min)

The clock is fixed at **1800 MHz** (`arm_freq=1800 arm_freq_min=1800`) with
the onboard fan pinned at PWM 255 via `fan_temp*` dtparams in config.txt
(Amendment 5, appended 2026-11-19).
The 1.8 GHz hand test (`raw/fan_watch_1800.txt`, 926 samples at 1 s) held
1800 MHz in every sample, throttle bits 0 throughout, fan PWM 255. Before B4
attempt 2, confirm the stop conditions hold at 1800 MHz on the two hottest
workloads, one launch each:

```bash
cd ~/gsq-bench/matrix
./run_matrix.sh go --session qual4a \
  --env FILES=3b-mx-Q4_K_M.gguf --env ARMS=B --env EARLY_REF_MODE=informational
./run_matrix.sh go --session qual4b \
  --env FILES=3b-mx-Q8_0.gguf --env ARMS=C --env EARLY_REF_MODE=informational
```

Each session = soak + head/tail anchors + 1 launch. Any
`FATAL: throttle bits 0-2 …` or `FATAL: real ARM clock …` (Amendment 4(b))
stops the run — report, do not proceed to B4 attempt 2. A row that hits a
stop condition is now recorded in the CSV with `stopped=1` and its
diagnostics before the FATAL (2026-11-19 script fix).

Exact commands confirmed by `--dry-run` 2026-11-19 (benches nothing; a
dry-run writes only to `~/gsq-bench/matrix/dryrun/` — `out/` verified
byte-identical by sha256 before/after, both via `go --dry-run` and direct
`format_matrix.sh --dry-run`):

```
(--dry-run benches nothing, so board qualification is skipped)
launching: screen -dmS qual4a  env FILES=3b-mx-Q4_K_M.gguf ARMS=B EARLY_REF_MODE=informational DRY_OUT_DIR=/home/USER/gsq-bench/matrix/dryrun SIZES=3b PHASES=anchors,matrix DRY=1 PIN=0
running.  watch: /home/USER/gsq-bench/matrix/run_matrix.sh watch --session qual4a
detach from the tail with Ctrl-C; the run keeps going.
--- dry-run log (~/gsq-bench/matrix/dryrun/matrix_run.log):
[2026-11-19T12:04:33Z] === format_matrix START device=agent SIZES=3b PHASES=anchors,matrix SMOKE=0 CONTROL=0 SEED=20261103 FILES=3b-mx-Q4_K_M.gguf SOAK_SECS=300 SMOKE_ARM_CFG_MHZ=off ===
[2026-11-19T12:04:33Z] models size=3b (shuffled, seed 20261103):
  /home/USER/gsq-bench/models-matrix/3b/3b-mx-Q4_K_M.gguf
[2026-11-19T12:04:33Z] DRY-RUN: sizes=3b arms=B (filtered; rotation preserved) phases=anchors,matrix
[2026-11-19T12:04:33Z]   size 3b: 1 models x 1 arms = 1 arm-launches (x2 test rows each; Amendment 3(b): decision cells x3)
[2026-11-19T12:04:33Z]   estimated core hours: 0.1 h (+soak 300s, anchors, micro)
[2026-11-19T12:04:33Z] LAUNCHER_EXIT=0
```

qual4b (same shape, 12:04:36Z): `env FILES=3b-mx-Q8_0.gguf ARMS=C
EARLY_REF_MODE=informational DRY_OUT_DIR=…`; log lists
`3b-mx-Q8_0.gguf`, `DRY-RUN: … arms=C …`, `1 models x 1 arms =
1 arm-launches`, `LAUNCHER_EXIT=0`.

## qual5 — mem_reset qualification (Amendment 6(c); one session, ~35 min)

The qual4b command unchanged except the session name. Runs arm C
`3b-mx-Q8_0.gguf` with the new mem_reset (sync, drop_caches=3,
compact_memory=1, 20 s wait) before every launch, and records the
`kcompactd_ticks`/`pswpin`/`pswpout` row diagnostics.

```bash
cd ~/gsq-bench/matrix
./run_matrix.sh go --session qual5 --env FILES=3b-mx-Q8_0.gguf --env ARMS=C --env EARLY_REF_MODE=informational
```

Dry-run confirmed 2026-11-20T21:58:50Z (benches nothing; `out/` verified
byte-identical by sha256 before/after):

```
(--dry-run benches nothing, so board qualification is skipped)
launching: screen -dmS qual5  env FILES=3b-mx-Q8_0.gguf ARMS=C EARLY_REF_MODE=informational DRY_OUT_DIR=/home/USER/gsq-bench/matrix/dryrun SIZES=3b PHASES=anchors,matrix DRY=1 PIN=0
running.  watch: /home/USER/gsq-bench/matrix/run_matrix.sh watch --session qual5
detach from the tail with Ctrl-C; the run keeps going.
--- dry-run log (~/gsq-bench/matrix/dryrun/matrix_run.log):
[2026-11-20T21:58:50Z] === format_matrix START device=agent SIZES=3b PHASES=anchors,matrix SMOKE=0 CONTROL=0 SEED=20261103 FILES=3b-mx-Q8_0.gguf SOAK_SECS=300 SMOKE_ARM_CFG_MHZ=off ===
[2026-11-20T21:58:50Z] models size=3b (shuffled, seed 20261103):
  /home/USER/gsq-bench/models-matrix/3b/3b-mx-Q8_0.gguf
[2026-11-20T21:58:50Z] DRY-RUN: sizes=3b arms=C (filtered; rotation preserved) phases=anchors,matrix
[2026-11-20T21:58:50Z]   size 3b: 1 models x 1 arms = 1 arm-launches (x2 test rows each; Amendment 3(b): decision cells x3)
[2026-11-20T21:58:50Z]   estimated core hours: 0.1 h (+soak 300s, anchors, micro)
[2026-11-20T21:58:50Z] LAUNCHER_EXIT=0
```

Current script sha256 (repo == deployed, 2026-11-21): `format_matrix.sh=21ff6105a0ba26c766ec3e5803c33027c9edaeaeb9e3cd3476d8b926c779f547` · `run_matrix.sh=032297896a86755d06f0ffa1bf5a0f2a0dfc26e8f890048b878b2006d93cb2da`.

## B4 measurement run — attempt 2

```bash
cd ~/gsq-bench/matrix
./run_matrix.sh go --env EARLY_REF_MODE=informational
```

Clock note (attempt 2): run at **1800 MHz** — `arm_freq=1800
arm_freq_min=1800` + fan pinned (Amendment 5); the Amendment
4(b) row check compares against the configured 1800 MHz (stop threshold
1782 MHz). Otherwise unchanged
from attempt 1: no FILES filter, no soak override.
`EARLY_REF_MODE=informational` per
Amendment 3(d)/4(a): the 2026-10-22 anchor references were taken at the
stock clock; the in-session first-to-last drift (≤5%) remains the control.
Amendment 3(b) is built into `format_matrix.sh`: `3b-mx-Q4_0.gguf` and
`3b-mx-Q3_K_S.gguf` get **three independent launches per arm** (each with
its own witness, load probe and post-row check; B5 takes the median of the
three launch means with the min–max range); the other cells get one launch.
The frozen arm rotation is preserved. 64 arm-launches ≈ 5–6 h.

## What the harness records

- Per row: witness idle before (≥97%, 5 tries); after, the top-3 non-bench
  consumers (any >2% → `contam=1`, re-queue once); during the row,
  `bench_monitor.py` samples temperature / CPU frequency / throttle bits 0–3
  / real ARM clock (`vcgencmd measure_clock arm`) every 2 s → `tmax_c`,
  `fmin_mhz`, `throttle_bits`, `armfmin_mhz`, `armfavg_mhz` columns. The
  during-bench non-bench share `nb` is a logged diagnostic only (Amendment
  3(a)). **Amendment 4(b) stop:** bits 0–2 set during a row/pass, or
  `armfmin` more than 1% below the configured `arm_freq`, is FATAL and stops
  the run; bit 3 (soft temperature limit) is recorded only.
- Every `EARLY_REF` and `ANCHOR_*` line goes into the run log. The final
  anchor check uses accepted rows (last attempt per file; head value captured
  at EARLY_REF time).
- CSV headers carry the governor, the script sha256 pair, and the four arms'
  CMake flags.

## Failure modes

- `FATAL` / `ANCHOR_CHECK_FAILED` in the log → report, do not re-run
  (Card B4). `LAUNCHER_EXIT=<rc>` marks the end; since 2026-11-19 it is
  non-zero whenever the log holds a FATAL or the run ended without
  MATRIX_DONE, and `run_matrix.sh status` prints `state: STOPPED` for such
  a run. A stop-condition row is recorded with `stopped=1` before the FATAL.
- Witness flags rows although the agent is quit → something else is on the
  board; `top -b -n1 | head -15`, stop, investigate.
- Monitor: `~/gsq-bench/matrix/run_matrix.sh watch --session <name>` (or
  `status`). SSH monitoring is fine; it is the agent that must be gone.
- Collect: Hermes copies `out/<name>/*.csv`, the run log and the inventory
  into `hermes-work/raw/` with sha256 appended to `raw/SHA256SUMS.txt`
  (prefix `hermes-work/raw/`).
