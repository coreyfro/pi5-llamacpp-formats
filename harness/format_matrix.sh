#!/usr/bin/env bash
# ============================================================================
# format_matrix.sh — GSQ four-arm matrix runner (Card B3, revision 2)
# origin: bench/pi_bench_clean.sh @ 49d6b36
#   Reused: REAL_HOME handling · log() · stamp() (device-agnostic form) ·
#   heat-soak gate (>=SOAK_SECS real load + temperature plateau, ABORT if
#   unreachable) · PHASES with per-phase CSV truncation · final MATRIX_DONE
#   marker · "FATAL, never silent skip" behaviour.
#   Replaced: the process-name witness (would trip on Hermes itself) with
#   the load-based witness from PLAN.md §3 rule 3; mlock/V3D phases dropped;
#   arms are now the four pinned builds A–D.
# Revision 2 (B3 review): frozen arm rotation per PREREGISTRATION row-order
#   rule; real soak plateau check (last two passes within 1 °C, abort at 4×);
#   CONTROL=1 interleaved frozen/resident anchor pairs with 2% PASS/FAIL;
#   anchor-check failure exits non-zero + ANCHOR_CHECK_FAILED marker; CPU
#   model via lscpu (was broken `lscpu -s`); max RSS + during-bench non-bench
#   CPU share via bench_monitor.py (os.wait4 rusage; /usr/bin/time absent).
# Revision 3 (b3rev abort, 2026-11-05): the soak ceiling was a flat 4x SOAK_SECS
#   with no minimum pass count, so on a board where a single llama-bench pass
#   (~128 s) already exceeds the target the loop aborted at pass 1, before a plateau was
#   reachable — out/b3rev_run.log logged one 128 s pass then "FATAL: soak exceeded
#   4x target without plateau" against a 120 s ceiling (and elapsed=0s, because EL
#   was sampled at the top of the loop).
#   Now: plateau = two consecutive passes within 1 °C after >=SOAK_SECS of load;
#   ceiling max(4xSOAK_SECS, 3xlast pass) and only consulted once >=2 passes are
#   done; hard cap SOAK_MAX_PASSES; abort on get_throttled bits 0-3 (PLAN §2 stop
#   condition) or above SOAK_MAX_TEMP_C. Verified: 7 stub scenarios + live arm-A
#   soak — 3 passes / 472 s, plateau 78.2→77.7 °C, throttle_bits=0, 2400 MHz held.
# Revision 4 (B3 review, 2026-11-05): CONTROL verdict decided by per-anchor
#   MEANS of the three frozen vs three resident runs (<=2%); per-pair diffs
#   printed but informational. Pair order alternates: F->R, R->F, F->R. Freeze
#   target accepts HERMES_PGID (process group) or comma-separated HERMES_PID
#   list; refuses own PGID. A mid-bench non-bench-CPU flag now re-queues the
#   row once, same as the post-row flag (unified requeue_reason).
# Revision 5 (B3 fix pass, 2026-11-16, after the modeb1 rehearsal):
#   * FINAL ANCHOR CHECK USES ACCEPTED ROWS (last attempt per file; the head
#     value is captured at EARLY_REF time into .anchor_head_accepted). modeb1
#     false-FAILED drift 13.1% because the check compared a contaminated,
#     re-queued head attempt (48.09) with the accepted tail (42.17);
#     accepted-vs-accepted is 3.38% PASS.
#   * every ANCHOR_* / EARLY_REF line now goes through log() into the run log.
#   * EARLY_REF_MODE=enforce (default) | informational — Amendment 3(d): when
#     informational, reference comparisons (EARLY_REF + ANCHOR_REF) are
#     recorded but never abort; the in-session first-to-last ANCHOR_DRIFT
#     (<=5%) stays the control either way.
#   * nb (during-bench non-bench CPU share) is a RECORDED DIAGNOSTIC ONLY —
#     no contam, no re-queue (Amendment 3(a); exclusion stays the original
#     rule: witness >=97% before the row, any non-bench consumer >2% after).
#   * per-row during-row sensors: bench_monitor.py samples temp / freq /
#     throttle bits 0-3 every 2 s; each row records tmax_c, fmin_mhz,
#     throttle_bits (new CSV columns, appended at the end).
#   * REPEAT=N independent launches per (file, arm) and ARMS=A,B arm filter
#     (characterization session); Amendment 3(b) built in: DECISION_FILES
#     (default 3b-mx-Q4_0.gguf,3b-mx-Q3_K_S.gguf) get 3 launches per arm in
#     the real run, rotation preserved; other cells 1 launch.
#   * governor recorded in every CSV header (Amendment 3(c)); never pinned.
# Device-agnostic: temperature from /sys/class/thermal/thermal_zone*/temp,
# frequency from cpufreq scaling_cur_freq; vcgencmd used ONLY if present.
# Board details (threads, soak, paths, anchor refs) live in
# profiles/<device>.env — nothing below assumes a Raspberry Pi.
# RUN:  SIZES=3b PHASES=anchors,matrix bash format_matrix.sh [--dry-run]
#       SMOKE=1    one small model × each arm, -r 1 -p 32 -n 8 → smoke_<arm>.csv
#       FILES=a.gguf[,b.gguf]   restrict matrix to these basenames (exercise)
#       SOAK_SECS_OVERRIDE=N    override profile soak target (exercise; plain
#                               SOAK_SECS is owned by the profile)
#       SOAK_MAX_TEMP_C=C       abort soak above this temp (default 82; Pi 5
#                               soft-throttles at 80)
#       SOAK_MAX_PASSES=N       hard cap on soak passes (default 12) — the
#                               termination guarantee the old 4x ceiling tried
#                               to provide without deadlocking a cold board
#       SMOKE_ARM_CFG_MHZ=MHz   fault injection (SMOKE=1 only; refused with
#                               FATAL otherwise): pretend config.txt says this
#                               clock, to exercise the Amendment 4(b) row stop
#                               path (stopped=1 row + FATAL) deterministically
#       CONTROL=1  Card B4 contamination control: 3 interleaved anchor pairs,
#                  alternating frozen/resident order; verdict from per-anchor
#                  MEANS vs 2%. Freeze target: HERMES_PGID=<pgid> (process
#                  group) or HERMES_PID=<pid>[,<pid>...] — Hermes is several
#                  processes. Script traps CONT on EXIT/INT/TERM before the
#                  first freeze; refuses its own PGID (self-freeze).
# Env: SIZES PHASES SMOKE CONTROL FILES SOAK_SECS_OVERRIDE HERMES_PGID
#      HERMES_PID SEED DEVICE SOAK_MAX_TEMP_C SOAK_MAX_PASSES
#      ARMS REPEAT DECISION_FILES EARLY_REF_MODE (see Revision 5 above)
# ============================================================================
set -uo pipefail
cd "$(dirname "$0")" || exit 1
SCRIPT_DIR=$(pwd)   # absolute, for provenance sha256 in CSV headers

REAL_HOME=$(getent passwd "${SUDO_USER:-$(id -un)}" | cut -d: -f6)
[ -d "$REAL_HOME" ] || REAL_HOME=$HOME

PINNED=5aa3a6459   # pinned llama.cpp commit for every arm (verified per row)

# ---------- device profile --------------------------------------------------
DEVICE="${DEVICE:-$(hostname -s)}"
_PROFILE_CAPTURE_OUT_DIR="${OUT_DIR:-}"   # caller value, restored after profile source
PROFILE="profiles/${DEVICE}.env"
[ -f "$PROFILE" ] || { echo "FATAL: no device profile $PROFILE — create profiles/<device>.env"; exit 1; }
# shellcheck disable=SC1090
. "$PROFILE"
# Caller-set OUT_DIR must win: the profile assigns OUT_DIR unconditionally,
# which silently clobbered per-run dirs (b3rev3's CSVs were overwritten by
# b3rev6 in the shared out/ — found 2026-11-05).
[ -n "${_PROFILE_CAPTURE_OUT_DIR:-}" ] && OUT_DIR="$_PROFILE_CAPTURE_OUT_DIR"
for v in THREADS SOAK_SECS BUILD_ROOT MODEL_ROOT ANCHOR_DIR OUT_DIR SEED \
         ANCHOR_GS32 ANCHOR_Q3KS MATRIX_FILES; do
  [ -n "${!v:-}" ] || { echo "FATAL: profile $PROFILE missing $v"; exit 1; }
done
[ -f "$MATRIX_FILES" ] || { echo "FATAL: MATRIX_FILES=$MATRIX_FILES not found (arm rotation index source)"; exit 1; }
SOAK_SECS="${SOAK_SECS_OVERRIDE:-$SOAK_SECS}"
# soak gate limits (revision 3, after the b3rev abort at SOAK_SECS=30). One pass
# is a whole llama-bench pp512+tg128 run (~128 s on this board), so these two
# knobs bound the loop independently of SOAK_SECS.
SOAK_MAX_TEMP_C="${SOAK_MAX_TEMP_C:-84}"   # abort above this (raised 82→84 2026-11-17, Amendment 4; bit-3 soft-cap is the real guard now)
SOAK_MAX_PASSES="${SOAK_MAX_PASSES:-12}"   # hard cap on soak passes (termination guarantee)

# ---------- knobs ------------------------------------------------------------
SIZES="${SIZES:-3b}"
PHASES="${PHASES:-anchors,matrix}"
SMOKE="${SMOKE:-0}"; CONTROL="${CONTROL:-0}"; HERMES_PID="${HERMES_PID:-}"
# B3 fix pass 2026-11-16 knobs (Revision 5):
#   ARMS="A,C"          restrict arms (characterization); rotation order kept
#   REPEAT=N            independent launches per (file, arm); overrides the
#                       per-file decision-cell rule (characterization session)
#   DECISION_FILES      comma list; Amendment 3(b): each gets 3 launches per
#                       arm in the real run (B5 uses median of launch means)
#   EARLY_REF_MODE      enforce (default) | informational — Amendment 3(d)
#   MEM_RESET_WAIT      seconds to wait after drop_caches/compact_memory before
#                       the witness (default 20; Amendment 6(c), 2026-11-20)
ARMS="${ARMS:-}"
REPEAT="${REPEAT:-}"
DECISION_FILES="${DECISION_FILES:-3b-mx-Q4_0.gguf,3b-mx-Q3_K_S.gguf}"
EARLY_REF_MODE="${EARLY_REF_MODE:-enforce}"
case "$EARLY_REF_MODE" in enforce|informational) ;; *) echo "FATAL: EARLY_REF_MODE must be enforce|informational (got '$EARLY_REF_MODE')"; exit 1;; esac
# Corey 2026-11-19 (B4 attempt-2 prep): fault-injection knob for the Amendment
# 4(b) row stop path. SMOKE_ARM_CFG_MHZ=<MHz> makes arm_freq_cfg() report that
# configured clock — ONLY when SMOKE=1 (guard below refuses it otherwise,
# before anything benches) — so the stopped=1 row + FATAL path can be
# exercised deterministically without touching config.txt. Never set for a
# measurement run.
SMOKE_ARM_CFG_MHZ="${SMOKE_ARM_CFG_MHZ:-}"
DRY=0; [ "${1:-}" = "--dry-run" ] && DRY=1
# Corey 2026-11-19 (B4 attempt-2 prep): a dry-run must leave the real OUT_DIR
# byte-identical — out/matrix_run.log and every CSV unchanged. All dry-run
# artifacts (log, any CSV headers) go to an isolated directory instead:
# DRY_OUT_DIR when set (run_matrix.sh go --dry-run), else a fresh mktemp dir.
if [ "$DRY" = 1 ]; then
  OUT_DIR="${DRY_OUT_DIR:-$(mktemp -d "${TMPDIR:-/tmp}/gsq-dryrun.XXXXXXXX")}"
  mkdir -p "$OUT_DIR" || { echo "FATAL: cannot create dry-run dir $OUT_DIR"; exit 1; }
  echo "[dry-run] artifacts isolated in $OUT_DIR — real OUT_DIR untouched"
fi
mkdir -p "$OUT_DIR"
LOG="$OUT_DIR/matrix_run.log"; [ -p /dev/stdout ] || : > "$LOG"
log() { echo "[$(date -u +%FT%TZ)] $*" | tee -a "$LOG"; }
# Fault-injection knob guard (Corey 2026-11-19): refuse before anything runs.
if [ -n "$SMOKE_ARM_CFG_MHZ" ]; then
  case "$SMOKE_ARM_CFG_MHZ" in (*[!0-9]*|'') log "FATAL: SMOKE_ARM_CFG_MHZ must be a whole MHz number (got '$SMOKE_ARM_CFG_MHZ')"; exit 1;; esac
  if [ "$SMOKE" != 1 ]; then log "FATAL: SMOKE_ARM_CFG_MHZ=$SMOKE_ARM_CFG_MHZ set without SMOKE=1 — refusing (fault-injection knob is smoke-only)"; exit 1; fi
  log "SMOKE_ARM_CFG_MHZ=$SMOKE_ARM_CFG_MHZ — fault injection ACTIVE (SMOKE=1): row clock checks compare against $SMOKE_ARM_CFG_MHZ MHz, not config.txt"
fi
run_phase() { [[ ",$PHASES," == *",$1,"* ]]; }

build_of() { case "$1" in
  A) echo "$BUILD_ROOT/build-default" ;;   B) echo "$BUILD_ROOT/build-norepack" ;;
  C) echo "$BUILD_ROOT/build-generic" ;;   D) echo "$BUILD_ROOT/build-repackonly" ;;
  *) echo "FATAL: unknown arm $1" >&2; exit 1 ;; esac; }

# Frozen rotation (PREREGISTRATION.md row order): arms run in rotating order
# A,B,C,D → B,C,D,A → C,D,A,B → D,A,B,C keyed by the format's index (mod 4)
# in raw/matrix_files.csv. Never reorder at runtime.
arm_order_for() {  # $1=model basename -> "A B C D" in rotation order
  local idx rot
  idx=$(awk -F, -v f="$1" 'NR>1 && $1==f {print NR-2; exit}' "$MATRIX_FILES")
  if [ -z "$idx" ]; then
    log "WARN: $1 not listed in $MATRIX_FILES — default order A B C D"
    echo "A B C D"; return
  fi
  rot=$(( idx % 4 ))
  echo "$rot" | awk '{r=$1; split("A B C D",a," "); s=""; for(i=0;i<4;i++) s=s (i?" ":"") a[((i+r)%4)+1]; print s}'
}

# Fix pass 2026-11-16: ARMS="A,C" restricts the arms actually run (used by the
# characterization session); the frozen rotation order is preserved, only
# entries outside ARMS are dropped. Empty ARMS (default) = all four arms.
arm_order_used() {  # $1=model basename -> rotation order, ARMS-filtered
  local f=$1 o a out=""
  o=$(arm_order_for "$f")
  if [ -z "$ARMS" ]; then echo "$o"; return; fi
  for a in $o; do case ",$ARMS," in *",$a,"*) out="$out $a";; esac; done
  echo $out
}

# Amendment 3(b): the decision cells (DECISION_FILES) are measured in three
# independent launches per arm in the real run; other cells get one. An
# explicit REPEAT=N overrides for every file (characterization session).
repeat_for() {  # $1=model basename -> launches per (file, arm)
  local f=$1
  if [ -n "$REPEAT" ]; then echo "$REPEAT"; return; fi
  case ",$DECISION_FILES," in
    *",$f,"*) echo 3 ;;
    *)        echo 1 ;;
  esac
}

# ---------- device-agnostic sensors ------------------------------------------
cpu_desc() {
  local model flags
  # revision-2 fix: `lscpu -s` is --parse, not the summary — use plain lscpu.
  model=$(lscpu 2>/dev/null | awk -F: '/^Model name/{sub(/^ +/,"",$2); print $2; exit}')
  [ -n "$model" ] || model=$(grep -m1 -E "^Model[[:space:]]*:" /proc/cpuinfo 2>/dev/null | cut -d: -f2- | sed 's/^ *//')
  flags=$(grep -m1 "^Features\|^flags" /proc/cpuinfo | tr ' ' '\n' \
    | grep -E "^(dotprod|i8mm|asimddp|sve|sve2|avx2|avx512[a-z0-9_]*)$" | sort -u | tr '\n' ',' | sed 's/,$//')
  echo "${model:-unknown} | ${flags:-none}"
}
temp_c() {  # hottest thermal zone, Celsius; vcgencmd fallback if present
  local best="" z t
  for z in /sys/class/thermal/thermal_zone*/temp; do
    [ -r "$z" ] || continue
    t=$(awk '{printf "%.1f", $1/1000}' "$z")
    best=$(echo "${best:-$t} $t" | awk '{print ($2>$1)?$2:$1}')
  done
  if [ -z "$best" ] && command -v vcgencmd >/dev/null 2>&1; then
    best=$(vcgencmd measure_temp | cut -d= -f2 | tr -d "'C")
  fi
  echo "${best:-NA}"
}
freq_mhz() { awk '{printf "%.0f", $1/1000}' /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq 2>/dev/null || echo NA; }
freq_max_mhz() { awk '{printf "%.0f", $1/1000}' /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null || echo NA; }
memavail_mb() { awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo; }
throttle_flag() {  # 1 if get_throttled bits 0-3 set OR cur freq < max freq
  local th=0 v
  if command -v vcgencmd >/dev/null 2>&1; then
    v=$(vcgencmd get_throttled 2>/dev/null | cut -d= -f2)
    [ -n "$v" ] && [ $(( v & 0xF )) -ne 0 ] && th=1
  fi
  local cur mx; cur=$(freq_mhz); mx=$(freq_max_mhz)
  [ "$cur" != NA ] && [ "$mx" != NA ] && [ "$cur" -lt "$mx" ] && th=1
  echo "$th"
}
throttle_bits() {  # get_throttled bits 0-3 ONLY (PLAN §3: 16-19 are sticky
                   # history since boot — this Pi reads 0xe0000, so the sticky
                   # bits must never be a trigger). NA if vcgencmd is absent.
  command -v vcgencmd >/dev/null 2>&1 || { echo NA; return; }
  local v; v=$(vcgencmd get_throttled 2>/dev/null | cut -d= -f2)
  if [ -n "$v" ]; then echo "$(( v & 0xF ))"; else echo NA; fi
}
arm_freq_cfg() {  # configured arm_freq (MHz) from config.txt; NA if unset
  # Fault injection (Corey 2026-11-19): with SMOKE=1, SMOKE_ARM_CFG_MHZ
  # replaces the configured clock for the Amendment 4(b) comparisons (the
  # startup guard refuses the knob without SMOKE=1). Measurement runs never set it.
  if [ "$SMOKE" = 1 ] && [ -n "$SMOKE_ARM_CFG_MHZ" ]; then echo "$SMOKE_ARM_CFG_MHZ"; return; fi
  local v; v=$(vcgencmd get_config int 2>/dev/null | awk -F= '/^arm_freq=/{print $2; exit}')
  echo "${v:-NA}"
}
clock_ok() {  # Amendment 4(b) (2026-11-17): $1 = min real ARM clock (MHz,
              # vcgencmd measure_clock arm) over a row or soak pass. OK iff
              # within 1% of the configured arm_freq. A configured freq with
              # an unsampled clock is NOT ok — we cannot prove the clock held.
  local cfg; cfg=$(arm_freq_cfg)
  [ "$cfg" = NA ] && return 0
  if [ "${1:-NA}" = NA ] || [ -z "${1:-}" ]; then return 1; fi
  awk -v m="$1" -v c="$cfg" 'BEGIN{exit !(m+0 >= 0.99*(c+0))}'
}
throttle_history() {  # bits 16-19 once at start (history, not current)
  if command -v vcgencmd >/dev/null 2>&1; then
    local v; v=$(vcgencmd get_throttled 2>/dev/null | cut -d= -f2)
    echo "$(( (${v:-0} >> 16) & 0xF ))"; else echo NA; fi
}

# ---------- load-based witness (PLAN.md §3 rule 3) ---------------------------
idle_pct() {  # /proc/stat over SAMPLE seconds -> idle percentage
  local a b
  a=$(awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; print t, $5}' /proc/stat)
  sleep "${1:-10}"
  b=$(awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; print t, $5}' /proc/stat)
  awk -v a="$a" -v b="$b" 'BEGIN{split(a,x," "); split(b,y," "); d=y[1]-x[1]; i=y[2]-x[2]; printf "%.1f", (d>0)?100*i/d:0}'
}
witness_idle() {  # >=97% idle over 10 s, up to 5 retries; rc=1 -> contam=1
  local i p
  for i in 1 2 3 4 5; do
    p=$(idle_pct 10)
    log "witness try $i: idle=${p}%"
    awk -v p="$p" 'BEGIN{exit !(p>=97)}' && return 0
  done
  return 1
}
top_consumers() {  # top -b -n 2 -d 1, SECOND sample; top-3 non-bench names
  top -b -n 2 -d 1 2>/dev/null | awk '
    /^top - /{blk++}
    blk==2 && /^[[:space:]]*[0-9]+/ {
      cmd=$NF; cpu=$(NF-3)+0   # NF-3 = %CPU (fields: ... S %CPU %MEM TIME+ COMMAND)
      if (cmd ~ /llama-bench|test-backend-ops|format_matrix|^top$|^ps$|^sleep$/) next
      print cpu, cmd
    }' | sort -rn | head -3 | awk '{printf "%s:%.1f;", $2, $1}' | sed 's/;$//'
}
ssh_sessions() { who 2>/dev/null | wc -l | tr -d ' '; }

# ---------- memory reset (Amendment 6(c), 2026-11-20) ------------------------
# Before EVERY bench launch (anchors and matrix, all arms, re-queues included):
# sync, drop_caches=3, compact_memory=1, a 20 s wait, then the existing idle
# witness. sudo -n so it can never hang on a password prompt; any failed step
# is FATAL — the reset is never skipped silently. One MEM_RESET ok line per
# launch. (raw/diag_compact.txt: first run after churn 36.0–38.0 t/s vs
# 38.6 after this reset; kernel mechanism not established, effect is.)
MEM_RESET_WAIT="${MEM_RESET_WAIT:-20}"
mem_reset() {  # rc=1 -> caller stops the run (FATAL)
  sync || { log "FATAL: mem_reset: sync failed"; return 1; }
  echo 3 | sudo -n tee /proc/sys/vm/drop_caches >/dev/null 2>&1 ||
    { log "FATAL: mem_reset: drop_caches=3 failed (sudo -n rule missing?)"; return 1; }
  echo 1 | sudo -n tee /proc/sys/vm/compact_memory >/dev/null 2>&1 ||
    { log "FATAL: mem_reset: compact_memory=1 failed (sudo -n rule missing?)"; return 1; }
  sleep "$MEM_RESET_WAIT"
  log "MEM_RESET ok (drop_caches=3, compact_memory=1, ${MEM_RESET_WAIT}s wait)"
}

# Amendment 6(c) per-row diagnostics (recorded only, no rule): kcompactd CPU
# ticks and swap-in/out page counts, each a DELTA over the row.
kc_ticks() { awk '$2 ~ /^\(kcompactd/ {t+=$14+$15} END{print t+0}' /proc/[0-9]*/stat 2>/dev/null; }
vms() { awk -v k="$1" '$1==k{print $2; exit}' /proc/vmstat; }

# ---------- bench CSV parser (csv module BY COLUMN NAME — never awk) ---------
parse_bench_csv() {  # $1=csv file; emits TSV test/avg/stddev/commit/number; rc=3 loud fail
python3 - "$1" <<'PEOF'
import csv, sys
REQ = ["avg_ts", "stddev_ts", "build_commit", "build_number"]
try:
    rows = list(csv.DictReader(open(sys.argv[1])))
except Exception as e:
    print(f"FATAL parser: unreadable CSV: {e}", file=sys.stderr); sys.exit(3)
if not rows:
    print("FATAL parser: no data rows", file=sys.stderr); sys.exit(3)
missing = [c for c in REQ if c not in rows[0]]
if missing:
    print(f"FATAL parser: missing required column(s): {missing}", file=sys.stderr); sys.exit(3)
# At pin 5aa3a6459 the CSV has NO 'test' column; the test name is encoded in
# n_prompt/n_gen (pp{N} when n_prompt>0, tg{N} otherwise). Use 'test' if a
# future pin provides it; derive otherwise; fail loudly if neither exists.
def test_name(r):
    if "test" in r and r["test"]:
        return r["test"]
    try:
        p, g = int(r["n_prompt"]), int(r["n_gen"])
    except (KeyError, ValueError):
        print("FATAL parser: no 'test' column and n_prompt/n_gen unusable", file=sys.stderr)
        sys.exit(3)
    return f"pp{p}" if p > 0 else f"tg{g}"
KNOWN = set(REQ + ["test", "n_prompt", "n_gen", "model", "size_t", "n_thread", "ngl",
    "ftype_k", "ftype_v", "tfs_z", "typical", "temp", "repeat_last_n", "repeat_penalty",
    "presence_penalty", "frequency_penalty", "mirostat", "mirostat_tau", "mirostat_eta",
    "vocab_only", "use_mmap", "use_mlock", "num_experts"])
extra = [c for c in rows[0] if c not in KNOWN]
if extra: print(f"parser note: extra columns ignored: {extra}", file=sys.stderr)
for r in rows:
    print("\t".join([test_name(r), r["avg_ts"], r["stddev_ts"], r["build_commit"], r["build_number"]]))
PEOF
}

# ---------- per-row machinery ------------------------------------------------
sha16() { sha256sum "$1" | cut -c1-16; }
MON="bench_monitor.py"  # exit code + max RSS + during-bench CPU share (os.wait4)

load_probe() {  # $1=build dir $2=model -> "repack_mib mapped_mib maxrss_mb" from a -v load run
  local bin=$1 model=$2 err rc tfile rp mp rss
  err=$(mktemp); tfile=$(mktemp)
  python3 "$MON" "$tfile" 300 -- env GGML_DISABLE_VULKAN=1 "$bin/bin/llama-bench" \
    -m "$model" -ngl 0 -p 8 -n 1 -r 1 -t "$THREADS" -v < /dev/null >/dev/null 2>"$err"; rc=$?
  read -r rc rss _rest < "$tfile" || { log "FATAL: monitor meta unreadable for $model"; return 1; }
  rp=$(grep -o "CPU_REPACK model buffer size = *[0-9.]*" "$err" | grep -o "[0-9.]*$" | head -1); rp=${rp:-0}
  mp=$(grep -o "CPU_Mapped model buffer size = *[0-9.]*" "$err" | grep -o "[0-9.]*$" | head -1); mp=${mp:-0}
  if [ "${rc:-1}" -ne 0 ]; then log "FATAL: load probe rc=$rc for $model"; rm -f "$err" "$tfile"; return 1; fi
  echo "$rp $mp ${rss:-NA}"; rm -f "$err" "$tfile"
}

run_row() {  # $1=arm $2=model $3=csv ; appends one row per test (pp/tg)
  local arm=$1 model=$2 csv=$3 attempt=${4:-1}
  local bin contam=0 rpmp rp rss t out rc f b tc th ma cons commit
  local mp mon mrc bcpu busy _wall dh nonbench requeue_reason="" tmax fmin tbits armf armfavg
  bin=$(build_of "$arm")
  [ -x "$bin/bin/llama-bench" ] || { log "FATAL: no llama-bench in $bin"; return 1; }
  rpmp=$(load_probe "$bin" "$model") || return 1
  read -r rp mp rss <<< "$rpmp"
  # Amendment 6(c) (2026-11-20): memory reset before EVERY launch (anchors and
  # matrix, all arms, re-queues included), then the witness as before.
  # Corey 2026-11-21: load_probe runs FIRST so the reset sits directly before
  # the measured launch, as in raw/diag_compact.txt — probe → reset → witness
  # → bench.
  mem_reset || return 1
  witness_idle || { contam=1; log "contam=1 (witness failed) for $arm $(basename "$model")"; }
  if [ "$SMOKE" = 1 ]; then bench_args=(-p 32 -n 8 -r 1); local bdeadline=600
  else bench_args=(-p 512 -n 128 -r 3); local bdeadline=3600; fi
  out=$(mktemp); mon=$(mktemp)
  # Amendment 6(c) diagnostics: deltas over the row (bench span).
  local kc0 si0 so0 kc1 si1 so1 kcd sid sod
  kc0=$(kc_ticks); si0=$(vms pswpin); so0=$(vms pswpout)
  python3 "$MON" "$mon" "$bdeadline" -- env GGML_DISABLE_VULKAN=1 "$bin/bin/llama-bench" -m "$model" \
    -ngl 0 "${bench_args[@]}" -t "$THREADS" -o csv < /dev/null > "$out" 2>/dev/null; rc=$?
  kc1=$(kc_ticks); si1=$(vms pswpin); so1=$(vms pswpout)
  kcd=$(awk -v a="${kc0:-0}" -v b="${kc1:-0}" 'BEGIN{print b-a}')
  sid=$(awk -v a="${si0:-0}" -v b="${si1:-0}" 'BEGIN{print b-a}')
  sod=$(awk -v a="${so0:-0}" -v b="${so1:-0}" 'BEGIN{print b-a}')
  if [ ! -s "$mon" ]; then log "FATAL: monitor produced no meta (arm $arm)"; rm -f "$out" "$mon"; return 1; fi
  read -r mrc rss bcpu busy _wall dh tmax fmin tbits armf armfavg < "$mon"
  rm -f "$mon"
  [ "${dh:-0}" = 1 ] && { log "FATAL: bench deadline ${bdeadline}s hit arm=$arm model=$(basename "$model")"; rm -f "$out"; return 1; }
  [ "${mrc:-1}" -ne 0 ] && { log "FATAL: bench rc=$mrc arm=$arm model=$(basename "$model") — never silent skip"; rm -f "$out"; return 1; }
  # Amendment 4(b) (2026-11-17): stop condition — throttle bits 0-2 set during
  # the row, or the real ARM clock more than 1% below the configured arm_freq.
  # Bit 3 (soft temperature limit) is recorded (throttle_bits column) but does
  # NOT stop the run (hand test raw/throttle_watch_2000.txt: clock held).
  # Corey 2026-11-19 (B4 attempt-2 prep): a row that hits the stop condition is
  # now WRITTEN to the CSV first (stopped=1, carrying its tmax_c/fmin_mhz/
  # throttle_bits/armfmin_mhz/armfavg_mhz diagnostics), THEN FATAL + exit —
  # attempt 1 lost the 1911 MHz row entirely (b4_matrix.csv was header-only).
  local stopped=0 stop_reason=""
  if [ "${tbits:-NA}" != NA ] && [ $(( tbits & 7 )) -ne 0 ]; then
    stopped=1; stop_reason="throttle bits 0-2 set during row ($tbits)"
  fi
  if [ "$stopped" = 0 ] && ! clock_ok "${armf:-NA}"; then
    stopped=1; stop_reason="real ARM clock ${armf:-NA} MHz more than 1% below configured $(arm_freq_cfg) MHz"
  fi
  # Amendment 3(a) (2026-11-16): the during-bench non-bench CPU share (nb =
  # busy jiffies minus the bench process's own, as a share of busy) is a
  # RECORDED DIAGNOSTIC ONLY — no contam, no re-queue. Exclusion stays the
  # original rule: witness >=97% idle before the row + any non-bench consumer
  # >2% after (post-row check below). nb is logged per row (nb= field).
  nonbench=$(awk -v b="$busy" -v c="$bcpu" 'BEGIN{if (b<=0) {print "NA"; exit} printf "%.1f", 100*(b-c)/b}')
  local parsed
  if ! parsed=$(parse_bench_csv "$out"); then
    if [ "$stopped" = 1 ]; then
      # bench CSV unreadable on a stopped row — still record the row with its
      # diagnostics (measurements NA) so the stop is visible in the CSV.
      parsed=$'NA\tNA\tNA\tNA'
    else
      log "FATAL: parser rejected bench CSV (arm $arm)"; rm -f "$out"; return 1
    fi
  fi
  t=$(date -u +%FT%TZ); tc=$(temp_c); th=$(throttle_flag); ma=$(memavail_mb)
  cons=$(top_consumers); local sshn; sshn=$(ssh_sessions)
  # post-row contamination: non-bench >2% seen -> contam=1 (recorded on THIS row), re-queue once
  local post_contam=0
  # card rule: non-bench CPU STRICTLY >2% (a 2.0 sample is not >2)
  echo "$cons" | tr ';' '\n' | awk -F: 'BEGIN{bad=0} $2+0>2.0{bad=1} END{exit !bad}' && post_contam=1
  [ $post_contam = 1 ] && { contam=1; requeue_reason="${requeue_reason:+$requeue_reason; }post-row load ($cons)"; }
  f=$(basename "$model"); b=$(stat -c%s "$model")
  local s16; s16=$(sha16 "$model")
  while IFS=$'\t' read -r test avg sd commit; do
    [ -n "$test" ] || continue
    if [ "$test" != NA ] && [ "$commit" != "$PINNED" ]; then log "FATAL: build_commit=$commit != $PINNED (arm $arm)"; rm -f "$out"; return 1; fi
    echo "$t,$arm,$f,$s16,$b,$test,$avg,$sd,$tc,$th,$ma,$rp,$mp,$rss,$contam,\"$cons ssh=$sshn\",$tmax,$fmin,$tbits,$armf,$armfavg,$stopped,$kcd,$sid,$sod" >> "$csv"
    log "ROW $arm $f $test avg=$avg sd=$sd T=$tc thr=$th mem=$ma rp=$rp mp=$mp rss=${rss}MB nb=${nonbench}% Tmax=${tmax} Fmin=${fmin}MHz ArmFmin=${armf}MHz ArmFavg=${armfavg}MHz tbits=${tbits} contam=$contam stopped=$stopped kc=$kcd pswpin=$sid pswpout=$sod"
  done <<< "$(printf '%s\n' "$parsed" | cut -f1,2,3,4)"
  rm -f "$out"
  if [ "$stopped" = 1 ]; then
    log "FATAL: $stop_reason (arm=$arm $(basename "$model")) — Amendment 4(b), run stops; row recorded with stopped=1"
    return 1
  fi
  # Post-row load flag re-queues once (Amendment 3(a): nb no longer triggers
  # this — only the post-row >2% consumer check does).
  if [ -n "$requeue_reason" ]; then
    if [ "$attempt" = 1 ]; then log "re-queue $arm $f once — $requeue_reason"; run_row "$arm" "$model" "$csv" 2; return $?; fi
    log "WARN: load persists on attempt 2 ($requeue_reason); row recorded with contam=$contam"
  fi
}

# ---------- CSV headers ------------------------------------------------------
csv_header() {  # $1=file ; comment provenance + column line
  local f=$1 a flags
  { echo "# build_commit=$PINNED host=$(hostname -s) device=$DEVICE"
    echo "# cpu: $(cpu_desc)"
    echo "# throttle_history_bits16_19=$(throttle_history)"
    # Amendment 3(c) (2026-11-16): governor recorded per run, never pinned.
    echo "# governor: $(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor 2>/dev/null || echo NA)"
    # Corey 2026-11-16: firmware provenance — vcgencmd version (first line),
    # kernel, and the configured clock limits (scaling_cur_freq does not see
    # firmware throttling; measure_clock + these lines are the reference).
    echo "# vcgencmd_version: $(vcgencmd version 2>/dev/null | head -1 | sed 's/[[:space:]]*$//' || echo NA)"
    echo "# kernel: $(uname -r)"
    echo "# arm_config: $(vcgencmd get_config int 2>/dev/null | grep -E '^arm_freq(_min)?=' | tr '\n' ' ' | sed 's/[[:space:]]*$//')"
    [ -z "$(vcgencmd get_config int 2>/dev/null | grep -E '^arm_freq(_min)?=')" ] && echo "# arm_config: arm_freq unset, arm_freq_min unset (firmware defaults)" >> "$f"
    # Corey 2026-11-05: script provenance in every CSV header
    echo "# script_sha256 format_matrix.sh=$(sha256sum "$SCRIPT_DIR/format_matrix.sh" 2>/dev/null | cut -d' ' -f1) run_matrix.sh=$(sha256sum "$SCRIPT_DIR/run_matrix.sh" 2>/dev/null | cut -d' ' -f1)"
    for a in A B C D; do
      flags=$(grep -hE "^(GGML_CPU_REPACK|GGML_LLAMAFILE|GGML_NATIVE|GGML_CPU_KLEIDIAI|GGML_VULKAN):" "$(build_of "$a")/CMakeCache.txt" 2>/dev/null | tr '\n' ' ' | tr -s ' ')
      echo "# arm $a $(basename "$(build_of "$a")"): $flags"
    done
    [ "$SMOKE" = 1 ] && [ -n "$SMOKE_ARM_CFG_MHZ" ] && echo "# SMOKE_ARM_CFG_MHZ=$SMOKE_ARM_CFG_MHZ (fault-injection override of the configured clock; SMOKE=1 only)"
    # Amendment 6(c) (2026-11-20): per-row diagnostics, deltas over the row —
    # kcompactd CPU ticks (utime+stime) and swap-in/swap-out page counts.
    # Recorded only; no rule reads them.
    echo "ts,arm,file,sha256_16,bytes,test,avg_ts,stddev_ts,temp_c,throttled,memavail_mb,repack_mib,mapped_mib,max_rss_mb,contam,top_consumers,tmax_c,fmin_mhz,throttle_bits,armfmin_mhz,armfavg_mhz,stopped,kcompactd_ticks,pswpin,pswpout"
  } > "$f"
}

# ---------- model lists ------------------------------------------------------
models_for() {  # $1=size -> newline list, FILES-filtered, shuffled with fixed seed
  local d="$MODEL_ROOT/$1"
  [ -d "$d" ] || { echo "MISSING:$d"; return; }
  local list; list=$(ls "$d"/*.gguf 2>/dev/null)
  if [ -n "${FILES:-}" ]; then
    list=$(echo "$list" | awk -F/ -v f=",${FILES}," 'index(f, "," $NF ",")>0')
  fi
  echo "$list" | python3 -c 'import random,sys; L=[x for x in sys.stdin.read().split() if x]; random.Random('"$SEED"').shuffle(L); print("\n".join(L))'
}

# ---------- phases -----------------------------------------------------------
: "${MATRIX_EST_ROW_S:=270}"   # est. seconds per core row incl. load+witness; from 2026-10-22 anchor rates (pp512 42.23/9.07 t/s, r3 + ~60 s load)

main() {
  log "=== format_matrix START device=$DEVICE SIZES=$SIZES PHASES=$PHASES SMOKE=$SMOKE CONTROL=$CONTROL SEED=$SEED FILES=${FILES:-all} SOAK_SECS=$SOAK_SECS SMOKE_ARM_CFG_MHZ=${SMOKE_ARM_CFG_MHZ:-off} ==="
  local size mlist total_rows=0
  for size in ${SIZES//,/ }; do
    mlist=$(models_for "$size"); echo "$mlist" | grep -q MISSING && { [ $DRY = 1 ] && { log "dry: $size dir missing"; continue; } || { log "FATAL: model dir missing for size $size"; exit 1; }; }
    [ -z "$mlist" ] && { log "FATAL: FILES=${FILES} matched no models in $size"; exit 1; }
    local n; n=$(echo "$mlist" | wc -l)
    if [ "$SMOKE" = 1 ]; then mlist=$(echo "$mlist" | grep -m1 Q4_0); n=1; fi
    log "models size=$size (shuffled, seed $SEED):"
    # Corey 2026-11-19: in a dry-run the model list must reach the log too,
    # not only stdout (the dry-run log is the evidence of what was planned).
    if [ "$DRY" = 1 ]; then echo "$mlist" | sed 's/^/  /' | tee -a "$LOG"
    else echo "$mlist" | sed 's/^/  /'; fi
    # core rows now count launches: arms (ARMS-filtered) x repeat_for (Amd 3(b))
    local _mf _na _rn=0
    _na=$( [ -n "$ARMS" ] && echo "$ARMS" | tr ',' ' ' | wc -w || echo 4 )
    while IFS= read -r _mf; do
      [ -n "$_mf" ] || continue
      _rn=$(( _rn + _na * $(repeat_for "$(basename "$_mf")") ))
    done <<< "$mlist"
    total_rows=$(( total_rows + _rn ))
  done

  if [ $DRY = 1 ]; then
    log "DRY-RUN: sizes=$SIZES arms=$( [ -n "$ARMS" ] && echo "$ARMS (filtered; rotation preserved)" || echo "rotated(A,B,C,D per PREREG)") phases=$PHASES"
    for size in ${SIZES//,/ }; do
      local n _r2=0 _mf2 _na2
      n=$(models_for "$size" | sed '/^$/d' | wc -l)
      _na2=$( [ -n "$ARMS" ] && echo "$ARMS" | tr ',' ' ' | wc -w || echo 4 )
      while IFS= read -r _mf2; do
        [ -n "$_mf2" ] || continue
        _r2=$(( _r2 + $(repeat_for "$(basename "$_mf2")") ))
      done <<< "$(models_for "$size")"
      log "  size $size: $n models x $_na2 arms = $(( _r2 * _na2 )) arm-launches (x2 test rows each; Amendment 3(b): decision cells x3)"
    done
    log "  estimated core hours: $(awk -v r="$total_rows" -v s="$MATRIX_EST_ROW_S" 'BEGIN{printf "%.1f h", r*s/3600}') (+soak ${SOAK_SECS}s, anchors, micro)"
    return 0
  fi

  # soak gate — revision 3 (rewritten after the b3rev abort at SOAK_SECS=30).
  # One pass is a WHOLE llama-bench pp512+tg128 run (~128 s on this board), so a
  # ceiling of "4 x SOAK_SECS" can be shorter than the two passes a plateau
  # needs, which aborted the gate by construction. Rules now:
  #   * elapsed measured AFTER each pass, so the witness line tells the truth;
  #   * time ceiling = max(4 x SOAK_SECS, 3 x last pass), applied only once at
  #     least two passes exist (a plateau needs two);
  #   * SOAK_MAX_PASSES is a hard cap, so the loop always terminates;
  #   * get_throttled bits 0-2 abort the run, and the real ARM clock must stay
  #     within 1% of the configured arm_freq (Amendment 4(b), 2026-11-17; bit 3
  #     soft-temperature-limit is recorded only — hand test at 2.0 GHz showed
  #     the clock held with bit 3 set). PLAN §3: bits 16-19 are sticky history —
  #     this Pi reads 0xe0000, so the sticky bits must never be a trigger,
  #     plus a max-temperature ceiling. throttle_flag() is deliberately NOT the
  #     trigger: it also fires when the governor idles the clock (this board
  #     sits at 1600/2400 MHz at rest, which is not throttling).
  local soak_m="$ANCHOR_DIR/hermes3b-orig-q3_k_s.gguf" T0 PASSES=0 LAST_T="" PREV_T="" EL=0 PASS_S=0 CEIL PLATEAU TB FQ HIST="" PMODE
  if [ "$SMOKE" = 1 ]; then
    log "SOAK SKIPPED (SMOKE=1: pipeline test only — thermal state is not the subject); anchors skipped, drift check runs on real sessions"
  else
  log "=== HEAT SOAK (target >=${SOAK_SECS}s load + plateau within 1 °C; ceiling max($(( SOAK_SECS*4 ))s, 3x pass) once >=2 passes; hard cap ${SOAK_MAX_PASSES} passes; abort on throttle bits 0-2 / real clock >1% below configured arm_freq / > ${SOAK_MAX_TEMP_C} °C; bit 3 recorded only) ==="
  T0=$(date +%s)
  while :; do
    local sout PASS_T0 monmeta TB_DURING ARMF_DURING
    PASS_T0=$(date +%s); monmeta=$(mktemp)
    sout=$(python3 "$MON" "$monmeta" 600 -- env GGML_DISABLE_VULKAN=1 "$(build_of A)/bin/llama-bench" -m "$soak_m" \
           -ngl 0 -p 512 -n 128 -r 1 -t "$THREADS" < /dev/null 2>&1)
    echo "$sout" | grep -q tg128 || { log "FATAL: soak run produced no result"; echo "$sout" | head -5 | tee -a "$LOG"; exit 1; }
    PASSES=$((PASSES+1)); PASS_S=$(( $(date +%s) - PASS_T0 )); EL=$(( $(date +%s) - T0 ))
    LAST_T=$(temp_c); TB=$(throttle_bits); FQ="$(freq_mhz)/$(freq_max_mhz)MHz"
    # Corey 2026-11-16: bits 0-3 are non-sticky — sampling only after the pass
    # can miss a transient dip that cleared. The monitor already OR-sampled
    # them every 2 s INSIDE the pass (meta field 9) and tracked the minimum
    # real ARM clock (field 10); OR the bits with the post-pass read.
    TB_DURING=$(awk '{print $9}' "$monmeta" 2>/dev/null)
    ARMF_DURING=$(awk '{print $10}' "$monmeta" 2>/dev/null); rm -f "$monmeta"
    [ -n "$TB_DURING" ] && [ "$TB_DURING" != NA ] && TB=$(( TB | TB_DURING ))
    HIST="$HIST $LAST_T"
    # Plateau, revision 5: this board's sensor oscillates +-2 °C pass-to-pass
    # under identical load (b3rev4: 74.3 75.5 78.2 76.0 — never two neighbours
    # within 1 °C), so a pure consecutive rule is a coin toss. Two accepted
    # shapes, both requiring real stability:
    #   pair     : |last - prev| <= 1.0 (the revision-3 rule)
    #   centered : |mean(last two) - mean(previous two)| <= 1.0, needs >=4 passes
    PMODE=$(awk -v h="$HIST" 'BEGIN{n=split(h,a," "); if(n<2){print "none"; exit}
      d=a[n]-a[n-1]; if(d<0)d=-d
      if(d<=1.0){print "pair"; exit}
      if(n>=4){m1=(a[n]+a[n-1])/2; m0=(a[n-2]+a[n-3])/2; d2=m1-m0; if(d2<0)d2=-d2
        if(d2<=1.0){print "centered"; exit}}
      print "none"}')
    PLATEAU=0; [ "$PMODE" != none ] && PLATEAU=1
    log "soak pass $PASSES temp=$LAST_T prev=${PREV_T:-none} plateau=$PLATEAU($PMODE) pass_s=${PASS_S} elapsed=${EL}s throttle_bits=$TB during_pass_bits=${TB_DURING:-NA} armfmin=${ARMF_DURING:-NA}MHz freq=$FQ"
    # Amendment 4(b) (2026-11-17): bits 0-2 or a real-clock dip >1% below the
    # configured arm_freq stop the run; bit 3 (soft temperature limit) is
    # recorded only (hand test raw/throttle_watch_2000.txt: clock held at 2.0).
    if [ "$TB" != NA ] && [ $(( TB & 7 )) -ne 0 ]; then
      log "FATAL: throttle bits 0-2 set during soak ($TB) — Amendment 4(b) stop condition"; exit 1
    fi
    if ! clock_ok "${ARMF_DURING:-NA}"; then
      log "FATAL: real ARM clock ${ARMF_DURING:-NA} MHz more than 1% below configured $(arm_freq_cfg) MHz during soak pass — Amendment 4(b)"; exit 1
    fi
    if awk -v t="$LAST_T" -v m="$SOAK_MAX_TEMP_C" 'BEGIN{exit !(t+0>m+0)}'; then
      log "FATAL: soak temp ${LAST_T} C above ceiling ${SOAK_MAX_TEMP_C} C"
      exit 1
    fi
    [ "$PLATEAU" = 1 ] && [ "$EL" -ge "$SOAK_SECS" ] && break
    # Ceiling revision 5: max(4 x SOAK_SECS, 5 x last pass), consulted only once
    # 4 passes exist — the centered rule cannot converge in fewer, and at
    # ~130 s/pass the old 3x-pass ceiling aborted before its first possible fire.
    CEIL=$(( SOAK_SECS*4 )); [ $(( 5*PASS_S )) -gt "$CEIL" ] && CEIL=$(( 5*PASS_S ))
    if [ "$PASSES" -ge 4 ] && [ "$EL" -gt "$CEIL" ]; then
      log "FATAL: no plateau after ${PASSES} passes / ${EL}s (ceiling ${CEIL}s) — abort"; exit 1
    fi
    if [ "$PASSES" -ge "$SOAK_MAX_PASSES" ]; then
      log "FATAL: soak hit the hard cap of ${SOAK_MAX_PASSES} passes without a plateau — abort"; exit 1
    fi
    PREV_T=$LAST_T
  done
  log "soak done ${EL}s/${PASSES} passes temp=$LAST_T (last pass ${PASS_S}s, throttle_bits=$TB)"
  # Corey 2026-11-16: no sleep after the soak — the first anchor must run in
  # the same thermal state as the rows that follow it.
  fi

  if run_phase anchors || run_phase matrix; then
    csv_header "$OUT_DIR/anchors.csv"; csv_header "$OUT_DIR/matrix.csv"
    # per-phase truncation (pi_bench_clean.sh pattern): fresh smoke CSVs each run
    if [ "$SMOKE" = 1 ]; then local _a; for _a in A B C D; do csv_header "$OUT_DIR/smoke_${_a}.csv"; done; fi
    # anchors FIRST (arm A)
    local a1
    if [ "$SMOKE" != 1 ]; then
      for a1 in "$ANCHOR_DIR/hermes3b-gsq-gs32-allq4.gguf" "$ANCHOR_DIR/hermes3b-orig-q3_k_s.gguf"; do
        [ -f "$a1" ] || { log "FATAL: anchor missing $a1"; exit 1; }
        run_row A "$a1" "$OUT_DIR/anchors.csv" || exit 1
      done
      # Corey 2026-11-05 item 1: check head anchors against the 2026-10-22 refs
      # BEFORE spending ~40 min on the matrix; stop if either is off by >5%.
      # Uses the LAST pp512 value per file at this point = the accepted head
      # attempt (re-queue semantics: attempt 2 replaces attempt 1).
      # Fix pass 2026-11-16: every EARLY_REF line goes through log() into the
      # run log; the accepted head values are saved to .anchor_head_accepted
      # for the final drift check; EARLY_REF_MODE=informational (Amendment
      # 3(d)) records a >5% reference miss without aborting.
      local _er_out _er_rc
      _er_out=$(python3 - "$OUT_DIR/anchors.csv" "$ANCHOR_GS32" "$ANCHOR_Q3KS" "$EARLY_REF_MODE" "$OUT_DIR/.anchor_head_accepted" <<'PEOF'
import csv, sys
rows=[r for r in csv.reader(open(sys.argv[1])) if r and not r[0].startswith('#')]
hdr,data=rows[0],rows[1:]
mode=sys.argv[4]
head={}
for r in data:
    if r[5]=='pp512': head[r[2]]=float(r[6])   # last attempt per file = accepted
refs={'hermes3b-gsq-gs32-allq4.gguf':float(sys.argv[2]),'hermes3b-orig-q3_k_s.gguf':float(sys.argv[3])}
fails=0
for f,ref in refs.items():
    v=head.get(f)
    if v is None:
        print(f"EARLY_REF {f}: no pp512 head row — FAIL"); fails+=1; continue
    d=abs(v-ref)/ref*100; ok=d<=5
    if not ok and mode=='informational':
        print(f"EARLY_REF {f}: head={v:.2f} ref={ref} diff={d:.2f}% FAIL(informational — Amendment 3(d))")
    else:
        fails+= not ok
        print(f"EARLY_REF {f}: head={v:.2f} ref={ref} diff={d:.2f}% {'PASS' if ok else 'FAIL'}")
with open(sys.argv[5],'w') as fh:   # accepted head values -> final drift check
    for f,v in sorted(head.items()): fh.write(f"{f},{v}\n")
sys.exit(1 if fails else 0)
PEOF
)
      _er_rc=$?
      while IFS= read -r _l; do [ -n "$_l" ] && log "$_l"; done <<< "$_er_out"
      if [ "$_er_rc" -ne 0 ]; then log "FATAL: EARLY_REF failed — head anchor off by >5% vs 2026-10-22 refs; aborting before matrix"; echo EARLY_REF_FAIL; exit 1; fi
    fi
    for size in ${SIZES//,/ }; do
      mlist=$(models_for "$size")
      [ "$SMOKE" = 1 ] && mlist=$(echo "$mlist" | grep -m1 Q4_0)
      local arm outcsv _f _n _i
      while IFS= read -r m; do
        [ -n "$m" ] || continue
        _f=$(basename "$m"); _n=$(repeat_for "$_f")
        log "arm order for $_f: $(arm_order_used "$_f") (launches/arm: $_n)"
        for arm in $(arm_order_used "$_f"); do
          if [ "$SMOKE" = 1 ]; then outcsv="$OUT_DIR/smoke_${arm}.csv"
            [ -f "$outcsv" ] || csv_header "$outcsv"
          else outcsv="$OUT_DIR/matrix.csv"; fi
          # Amendment 3(b): decision cells run as N INDEPENDENT launches
          # (each with its own witness + load probe + post-row check).
          for _i in $(seq 1 "$_n"); do
            [ "$_n" -gt 1 ] && log "launch $_i/$_n — $arm $_f"
            run_row "$arm" "$m" "$outcsv" || exit 1
          done
        done
      done <<< "$mlist"
    done
    # anchors LAST (arm A) + drift check vs first run and vs 2026-10-22 refs
    if [ "$SMOKE" != 1 ]; then
      for a1 in "$ANCHOR_DIR/hermes3b-gsq-gs32-allq4.gguf" "$ANCHOR_DIR/hermes3b-orig-q3_k_s.gguf"; do
        run_row A "$a1" "$OUT_DIR/anchors.csv" || exit 1
      done
    fi
    # revision-2 item 4: any anchor FAIL exits non-zero AND prints the marker.
    # Fix pass 2026-11-16: the check uses ACCEPTED rows — head = value captured
    # at EARLY_REF time (.anchor_head_accepted; last attempt per file), tail =
    # last attempt per file. modeb1 false-FAILED 13.1% drift because the old
    # code compared a contaminated, re-queued head attempt (48.09) with the
    # accepted tail (42.17); accepted-vs-accepted is 3.38%. Every ANCHOR_*
    # line goes through log(); EARLY_REF_MODE=informational (Amendment 3(d))
    # makes the REFERENCE comparisons non-fatal — ANCHOR_DRIFT (<=5%) is
    # always the control.
    local _ac_out _ac_rc
    _ac_out=$(python3 - "$OUT_DIR/anchors.csv" "$ANCHOR_GS32" "$ANCHOR_Q3KS" "$EARLY_REF_MODE" "$OUT_DIR/.anchor_head_accepted" <<'PEOF'
import csv, os, sys
rows=[r for r in csv.reader(open(sys.argv[1])) if r and not r[0].startswith('#')]
hdr,data=rows[0],rows[1:]
mode=sys.argv[4]
pp={f:[] for f in {r[2] for r in data}}
for r in data:
    if r[5]=='pp512': pp[r[2]].append(float(r[6]))
head_acc={}
if os.path.exists(sys.argv[5]):
    for l in open(sys.argv[5]):
        f,_,v=l.strip().rpartition(',')
        if f and v: head_acc[f]=float(v)
refs={'hermes3b-gsq-gs32-allq4.gguf':float(sys.argv[2]),'hermes3b-orig-q3_k_s.gguf':float(sys.argv[3])}
fails=0
for f,v in sorted(pp.items()):
    if not v: continue
    tail=v[-1]                                  # accepted tail = last attempt
    if f in head_acc: head=head_acc[f]          # accepted head = EARLY_REF sidecar
    else:
        head=v[0]; print(f"ANCHOR_CHECK {f}: NOTE no accepted-head sidecar; using first head row")
    if f in head_acc or len(v)>=2:
        drift=abs(tail-head)/((tail+head)/2)*100
        ok=drift<=5; fails+= not ok
        print(f"ANCHOR_DRIFT {f}: head={head:.2f} tail={tail:.2f} drift={drift:.2f}% {'PASS' if ok else 'FAIL'}")
    if f in refs:
        d2=abs(head-refs[f])/refs[f]*100; ok2=d2<=5
        if not ok2 and mode=='informational':
            print(f"ANCHOR_REF {f}: head={head:.2f} ref={refs[f]} diff={d2:.2f}% FAIL(informational — Amendment 3(d))")
        else:
            fails+= not ok2
            print(f"ANCHOR_REF {f}: head={head:.2f} ref={refs[f]} diff={d2:.2f}% {'PASS' if ok2 else 'FAIL'}")
sys.exit(1 if fails else 0)
PEOF
)
    _ac_rc=$?
    while IFS= read -r _l; do [ -n "$_l" ] && log "$_l"; done <<< "$_ac_out"
    if [ "$_ac_rc" -ne 0 ]; then
      log "ANCHOR_CHECK_FAILED — anchor drift/reference check failed (see ANCHOR_* lines above)"
      echo ANCHOR_CHECK_FAILED
      exit 1
    fi
  fi

  if run_phase micro; then
    echo "arm,build,type_a,batch,gflops" > "$OUT_DIR/micro.csv"
    local ab
    for ab in "A build-default" "C build-generic"; do
      set -- $ab
      local raw; raw=$(timeout 3600 "$(build_of "$1")/bin/test-backend-ops" perf -o MUL_MAT -b CPU < /dev/null 2>/dev/null) || { log "FATAL: micro run failed arm $1"; exit 1; }
      echo "$raw" | python3 -c '
import re,sys
arm=sys.argv[1]
for l in sys.stdin:
    m=re.search(r"type_a=(\w+).*?bs=\[(\d+),1\].*?([\d.]+) GFLOPS",l)
    if m and m.group(2) in ("1","512") and "m=4096" in l and "k=14336" in l:
        print(f"{arm},{'build-default' if arm=='A' else 'build-generic'},{m.group(1)},{m.group(2)},{m.group(3)}")
' "$1" >> "$OUT_DIR/micro.csv" || { log "FATAL: micro parse failed"; exit 1; }
      log "micro done arm $1"
    done
  fi

  if run_phase perf; then
    if ! command -v perf >/dev/null 2>&1; then
      log "perf phase SKIPPED: perf not installed on this host (logged reason, per card)"
    else
      log "perf phase: instructions/token on 3B Q4_0 (arm A)"
      local ip512 ip64
      ip512=$(perf stat -x, -e instructions -- env GGML_DISABLE_VULKAN=1 "$(build_of A)/bin/llama-bench" -m "$MODEL_ROOT/3b/3b-mx-Q4_0.gguf" -ngl 0 -p 512 -n 0 -r 1 -t "$THREADS" < /dev/null 2>&1 | grep -oE "^[0-9.]+,instructions" | cut -d, -f1)
      ip64=$(perf stat -x, -e instructions -- env GGML_DISABLE_VULKAN=1 "$(build_of A)/bin/llama-bench" -m "$MODEL_ROOT/3b/3b-mx-Q4_0.gguf" -ngl 0 -p 64 -n 0 -r 1 -t "$THREADS" < /dev/null 2>&1 | grep -oE "^[0-9.]+,instructions" | cut -d, -f1)
      if [ -n "$ip512" ] && [ -n "$ip64" ]; then
        echo "arm,file,insns_per_token" > "$OUT_DIR/perf.csv"
        awk -v a="$ip512" -v b="$ip64" 'BEGIN{printf "A,3b-mx-Q4_0.gguf,%.0f\n",(a-b)/448}' >> "$OUT_DIR/perf.csv"
      else log "FATAL: perf counters unreadable (perf_event_paranoid?)"; exit 1; fi
    fi
  fi

  # ---- CONTROL (Card B4 step 1, revision 4): 3 interleaved pairs with
  #      ALTERNATING order (frozen→resident, resident→frozen, frozen→resident);
  #      freeze target = HERMES_PGID (process group) or HERMES_PID (comma-
  #      separated list — Hermes is several processes); verdict is decided by
  #      the per-anchor MEANS of the three frozen vs three resident runs (≤2%);
  #      per-pair differences are printed for information only.
  if [ "$CONTROL" = 1 ]; then
    FREEZE_TARGETS=""
    if [ -n "${HERMES_PGID:-}" ]; then
      case "$HERMES_PGID" in (*[!0-9]*|'') log "FATAL: HERMES_PGID must be numeric"; exit 1;; esac
      MY_PGID=$(ps -o pgid= -p $$ | tr -d ' ')
      [ "$HERMES_PGID" = "$MY_PGID" ] && { log "FATAL: HERMES_PGID equals the script's own PGID $MY_PGID — refusing self-freeze"; exit 1; }
      kill -0 -- "-$HERMES_PGID" 2>/dev/null || { log "FATAL: no processes in PGID $HERMES_PGID"; exit 1; }
      FREEZE_TARGETS="-$HERMES_PGID"
      log "CONTROL: freeze target = process group $HERMES_PGID, members: $(ps -eo pid=,pgid=,comm= | awk -v g="$HERMES_PGID" '$2==g {printf "%s(%s) ", $1, $3}')"
    elif [ -n "${HERMES_PID:-}" ]; then
      IFS=',' read -ra _hp <<< "$HERMES_PID"
      for p in "${_hp[@]}"; do
        case "$p" in (*[!0-9]*|'') log "FATAL: bad pid '$p' in HERMES_PID"; exit 1;; esac
        [ -d "/proc/$p" ] || { log "FATAL: HERMES_PID $p not running"; exit 1; }
        c=$(cat "/proc/$p/comm" 2>/dev/null || echo "?")
        case "$c" in llama-bench|screen|init|systemd) log "FATAL: HERMES_PID $p looks wrong (comm=$c)"; exit 1;; esac
        FREEZE_TARGETS="$FREEZE_TARGETS $p"
      done
      log "CONTROL: freeze target = pids:$FREEZE_TARGETS"
    else
      log "FATAL: CONTROL=1 requires HERMES_PGID or HERMES_PID (comma-separated list)"; exit 1
    fi
    # trap BEFORE the first freeze — Hermes can never stay frozen.
    trap 'kill -CONT $FREEZE_TARGETS 2>/dev/null' EXIT INT TERM
    csv_header "$OUT_DIR/control.csv"
    : > /tmp/ctrl_frozen_all; : > /tmp/ctrl_resident_all
    local rep state order tmpf CTRL_FAIL=0
    for rep in 1 2 3; do
      if [ $(( rep % 2 )) -eq 1 ]; then order="frozen resident"; else order="resident frozen"; fi
      log "CONTROL pair $rep order: $order (alternating)"
      for state in $order; do
        if [ "$state" = frozen ]; then kill -STOP $FREEZE_TARGETS 2>/dev/null; log "control pair $rep: HERMES FROZEN"
        else kill -CONT $FREEZE_TARGETS 2>/dev/null; log "control pair $rep: HERMES resident (running)"; fi
        tmpf=$(mktemp)
        local a2
        for a2 in "$ANCHOR_DIR/hermes3b-gsq-gs32-allq4.gguf" "$ANCHOR_DIR/hermes3b-orig-q3_k_s.gguf"; do
          run_row A "$a2" "$tmpf" || { kill -CONT $FREEZE_TARGETS 2>/dev/null; log "FATAL: control row failed ($state)"; exit 1; }
        done
        [ "$state" = frozen ] && kill -CONT $FREEZE_TARGETS 2>/dev/null   # thaw ASAP
        # A re-queued row leaves BOTH attempts in tmpf; the verdict must use the
        # last (clean) attempt per model, else _all exceeds three values.
        awk -F, '!/^#/ && $1!="ts" && $6=="pp512" {v[$3]=$7} END{for (k in v) print k","v[k]}' "$tmpf" > "/tmp/ctrl_${state}_pair$rep"
        cat "/tmp/ctrl_${state}_pair$rep" >> "/tmp/ctrl_${state}_all"
        grep -v '^#' "$tmpf" | grep -v '^ts,' >> "$OUT_DIR/control.csv"
        rm -f "$tmpf"
      done
      # per-pair differences — informational only; the means decide.
      python3 - "/tmp/ctrl_frozen_pair$rep" "/tmp/ctrl_resident_pair$rep" "$rep" <<'PEOF'
import sys
def load(p):
    d={}
    for l in open(p):
        f,v=l.strip().split(","); d[f]=float(v)
    return d
fz,rs,rep=load(sys.argv[1]),load(sys.argv[2]),sys.argv[3]
for k in sorted(fz):
    if k not in rs: print(f"CONTROL pair={rep} {k}: MISSING resident value"); continue
    diff=abs(fz[k]-rs[k])/((fz[k]+rs[k])/2)*100
    print(f"CONTROL pair={rep} {k}: frozen={fz[k]:.2f} resident={rs[k]:.2f} diff={diff:.2f}% (informational; means decide)")
PEOF
    done
    kill -CONT $FREEZE_TARGETS 2>/dev/null
    # verdict: per-anchor means over the three runs of each state, <=2%.
    if python3 - /tmp/ctrl_frozen_all /tmp/ctrl_resident_all <<'PEOF'
import sys
from statistics import mean
def load(p):
    d={}
    for l in open(p):
        f,v=l.strip().split(","); d.setdefault(f,[]).append(float(v))
    return d
fz,rs=load(sys.argv[1]),load(sys.argv[2])
bad=0
for k in sorted(fz):
    if k not in rs or len(fz[k])!=3 or len(rs[k])!=3:
        print(f"CONTROL_MEAN {k}: INCOMPLETE frozen={fz.get(k)} resident={rs.get(k)}"); bad=1; continue
    mf,mr=mean(fz[k]),mean(rs[k]); diff=abs(mf-mr)/((mf+mr)/2)*100
    ok=diff<=2.0; bad+= (not ok)
    print(f"CONTROL_MEAN {k}: frozen_mean={mf:.2f} resident_mean={mr:.2f} diff={diff:.2f}% {'PASS' if ok else 'FAIL'} (frozen={fz[k]} resident={rs[k]})")
sys.exit(1 if bad else 0)
PEOF
    then log "CONTROL_VERDICT PASS (per-anchor means within 2%)"; echo CONTROL_VERDICT_PASS
    else CTRL_FAIL=1; fi
    if [ "$CTRL_FAIL" = 1 ]; then log "CONTROL_VERDICT FAIL — stop, report, do not proceed to matrix"; echo CONTROL_VERDICT_FAIL; exit 1; fi
    rm -f /tmp/ctrl_frozen_all /tmp/ctrl_resident_all /tmp/ctrl_frozen_pair? /tmp/ctrl_resident_pair?
  fi

  log "=== MATRIX_DONE ==="
  local f
  for f in anchors matrix micro perf control smoke_A smoke_B smoke_C smoke_D; do
    [ -f "$OUT_DIR/$f.csv" ] && log "$f.csv: $(grep -vc '^#\|^ts,' "$OUT_DIR/$f.csv") rows"
  done
  echo MATRIX_DONE
}
main
