#!/usr/bin/env bash
# ============================================================================
# run_matrix.sh — pre-flight + launcher for format_matrix.sh (Card B3 harness)
#
# Why: format_matrix.sh measures, it does not qualify the machine. Running it
# by hand left four run-to-run variance sources uncontrolled (seen in the
# 2026-11-04/05 runs): an agent TUI eating ~0.9 of a core (witness idle 81%
# vs the 97% it requires), a start temperature of 73 °C instead of cold, the
# ondemand governor ramping 1.7->2.4 GHz mid-row, and no guard that the build
# tree is still at the pinned commit. This script qualifies the board, refuses
# loudly, and then launches. It does not change what format_matrix.sh measures.
#
# USAGE
#   run_matrix.sh check                 pre-flight only; exit 0 = board is clean
#   run_matrix.sh go [opts]             pre-flight, back up CSVs, launch in screen
#   run_matrix.sh watch                 tail the live log
#   run_matrix.sh status                verdict (RUNNING/STOPPED/DONE), row + contam counts
#   run_matrix.sh stop                  stop an in-flight run
#
# Both `check` and `go` save an INVENTORY (PLAN §3 item 3) to the repo raw/
# dir: processes, listening ports with owners (sudo ss -ltnp), running
# services, timers — names only, never arguments, tokens or environment.
#
# OPTIONS for `go` (and `check`)
#   --sizes 3b[,7b]        default 3b            --phases anchors,matrix
#   --dry-run              pass through to format_matrix.sh (no bench)
#   --force                launch despite WARNs (never bypasses a FAIL)
#   --env KEY=VAL          export into the format_matrix.sh child (repeatable;
#                          e.g. --env FILES=3b-mx-Q4_0.gguf --env ARMS=A,C
#                          --env REPEAT=6 --env EARLY_REF_MODE=informational)
#   --pin-governor         set scaling_governor=performance on all cores for the
#                          run and restore the previous governor on exit (sudo).
#                          NEVER USED (Amendment 3(c): governor recorded, not pinned)
#   --max-start-temp C     refuse to start above this (default 60)
#   --cooldown-secs N      wait up to N for the board to cool (default 900)
#   --idle-samples N       consecutive >=97% samples required (default 2)
#   --no-backup            skip the CSV/log backup step
#   --session NAME         screen session name (default matrix)
#
# Exit: 0 clean/launched, 1 refused (a FAIL was hit), 2 usage error.
# ============================================================================
set -uo pipefail
cd "$(dirname "$0")" || exit 1

SCRIPT_DIR=$PWD
PINNED=5aa3a6459                       # must match format_matrix.sh PINNED
SESSION=matrix; SIZES=3b; PHASES=anchors,matrix
FORCE=0; DRY=0; BACKUP=1; PIN=0; PINNED_NOW=0; PREV_GOV=""; PREFLIGHT_PASSED=0
MAX_START_TEMP=60; COOLDOWN_SECS=900; IDLE_SAMPLES=2
DEVICE=$(hostname -s)
PROFILE="profiles/${DEVICE}.env"
# shellcheck disable=SC1090
[ -f "$PROFILE" ] && . "$PROFILE"
OUT_DIR="${OUT_DIR:-$HOME/gsq-bench/matrix/out}"
BUILD_ROOT="${BUILD_ROOT:-$HOME/llama.cpp-pinned}"
MATRIX_FILES="${MATRIX_FILES:-$HOME/Build/Personal/GSQ-Project/hermes-work/raw/matrix_files.csv}"
RAW_DIR="${RAW_DIR:-$HOME/Build/Personal/GSQ-Project/hermes-work/raw}"
LOG="$OUT_DIR/matrix_run.log"
PIDFILE="$OUT_DIR/.matrix.pid"   # written by the screen child, removed by it too
declare -a EXTRA_ENV=()          # --env KEY=VAL passthrough to format_matrix.sh

FAILS=0; WARNS=0
ok()   { printf '  \033[32mPASS\033[0m  %s\n' "$*"; }
warn() { printf '  \033[33mWARN\033[0m  %s\n' "$*"; WARNS=$((WARNS+1)); }
fail() { printf '  \033[31mFAIL\033[0m  %s\n' "$*"; FAILS=$((FAILS+1)); }
note() { printf '        %s\n' "$*"; }

# ---------- helpers ----------------------------------------------------------
idle_pct() {  # identical formula to format_matrix.sh idle_pct()
  local a b
  a=$(awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; print t, $5}' /proc/stat)
  sleep "${1:-10}"
  b=$(awk '/^cpu /{t=0; for(i=2;i<=NF;i++) t+=$i; print t, $5}' /proc/stat)
  awk -v a="$a" -v b="$b" 'BEGIN{split(a,x," "); split(b,y," "); d=y[1]-x[1]; i=y[2]-x[2]; printf "%.1f", (d>0)?100*i/d:0}'
}
cpu_temp_c() {  # millidegrees -> whole degrees, first zone
  local m; m=$(cat /sys/class/thermal/thermal_zone0/temp 2>/dev/null) || { echo NA; return; }
  echo $(( m / 1000 ))
}
agent_pids() {  # Hermes TUI / gateway processes (the load that trips the witness)
  pgrep -f 'ui-tui/dist/entry.js|tui_gateway.entry|hermes_cli.main' 2>/dev/null | grep -v "^$$\$" || true
}
am_i_under_the_agent() {  # walk ancestors: refuse --stop-agent from inside a TUI
  local p=$PPID q
  while [ "${p:-1}" -gt 1 ]; do
    q=$(tr '\0' ' ' < /proc/$p/cmdline 2>/dev/null)
    case "$q" in *ui-tui/dist/entry.js*|*hermes_cli.main*|*tui_gateway.entry*) return 0 ;; esac
    p=$(awk '{print $4}' /proc/$p/stat 2>/dev/null); [ -n "$p" ] || break
  done
  return 1
}
run_in_flight() {  # echo a reason if something is already running
  # Deliberately NOT `pgrep -f format_matrix.sh`: that matches any process whose
  # command line merely mentions the file (an editor, a wrapper shell, a cp),
  # which produced a false "run in flight" during testing. Three precise signals:
  # the launcher's pidfile, a bench process by exact name, and the screen session.
  if [ -f "$PIDFILE" ]; then
    local p; p=$(cat "$PIDFILE" 2>/dev/null)
    if [ -n "$p" ] && [ -d "/proc/$p" ]; then echo "launcher pidfile: pid $p alive"; return; fi
  fi
  pgrep -x llama-bench        >/dev/null 2>&1 && { echo "llama-bench is running"; return; }
  screen -ls 2>/dev/null | grep -q "\.${SESSION}[[:space:]]" && { echo "screen session '$SESSION' exists"; return; }
  return 1
}

# ---------- inventory (PLAN §3 item 3, added 2026-11-16) ---------------------
# Saved by `check` and `go` before the run. NAMES ONLY — never arguments,
# tokens or environment (PLAN §2 rule 12): ps comm (no args), ss -ltnp
# (process name+pid only), systemctl unit names.
inventory() {
  local f; f="$RAW_DIR/inventory_$(date -u +%Y%m%dT%H%M%SZ).txt"
  mkdir -p "$RAW_DIR" 2>/dev/null || { warn "cannot write $RAW_DIR — inventory NOT saved"; return; }
  {
    echo "# inventory $(date -u +%FT%TZ) host=$(hostname -s) — names only: no arguments, tokens or environment (PLAN §3 item 3)"
    echo "## processes (count x command name, ps -eo comm=)"
    ps -eo comm= | sort | uniq -c | sort -rn
    echo "## listening tcp ports with owners (sudo ss -ltnp)"
    if sudo -n ss -ltnp 2>/dev/null; then :
    else echo "(sudo -n ss -ltnp unavailable — fallback: ss -ltn, no owners)"; ss -ltn 2>/dev/null; fi
    echo "## running system services"
    systemctl list-units --type=service --state=running --no-legend --plain 2>/dev/null | awk '{print $1}'
    echo "## running user services"
    systemctl --user list-units --type=service --state=running --no-legend --plain 2>/dev/null | awk '{print $1}'
    echo "## timers, system (all)"
    systemctl list-timers --all --no-legend --plain 2>/dev/null | grep -oE '[^[:space:]]+\.timer' | sort -u
    echo "## timers, user (all)"
    systemctl --user list-timers --all --no-legend --plain 2>/dev/null | grep -oE '[^[:space:]]+\.timer' | sort -u
  } > "$f" 2>/dev/null
  echo "  inventory saved: $f ($(grep -c '' "$f" 2>/dev/null || echo 0) lines)"
}

# ---------- pre-flight -------------------------------------------------------
preflight() {
  echo "== pre-flight ($(date -u +%FT%TZ)) device=$DEVICE =="

  # 0. inventory (PLAN §3 item 3) — saved to raw/ before anything else
  inventory

  # 1. nothing already running
  local why; if why=$(run_in_flight); then fail "run in flight: $why — use 'stop' or wait"; else ok "no run in flight"; fi

  # 2. profile
  if [ -f "$PROFILE" ]; then ok "device profile $PROFILE"; else fail "no device profile $PROFILE"; fi

  # 3. pinned commit (a rebuilt/moved tree silently changes every number)
  local head; head=$(git -C "$BUILD_ROOT" rev-parse --short HEAD 2>/dev/null || echo NA)
  if [ "$head" = "$PINNED" ]; then ok "build tree at pinned $PINNED"; else fail "$BUILD_ROOT is at '$head', expected $PINNED"; fi

  # 4. all four arms have a bench binary
  local arm miss=""
  for arm in A B C D; do
    case $arm in A) d=build-default;; B) d=build-norepack;; C) d=build-generic;; D) d=build-repackonly;; esac
    [ -x "$BUILD_ROOT/$d/bin/llama-bench" ] || miss="$miss $arm($d)"
  done
  if [ -z "$miss" ]; then ok "arms A B C D have bin/llama-bench"; else fail "missing bench binary for:$miss"; fi

  # 4b. Amendment 6(c) (2026-11-20): mem_reset needs passwordless sudo on both
  # /proc/sys/vm files; catch a missing sudo rule here, before anything launches.
  # Empty stdin: tee opens the files but writes nothing (no-op on these knobs).
  if echo -n | sudo -n tee /proc/sys/vm/drop_caches >/dev/null 2>&1 &&
     echo -n | sudo -n tee /proc/sys/vm/compact_memory >/dev/null 2>&1; then
    ok "sudo -n tee on /proc/sys/vm/{drop_caches,compact_memory} (mem_reset, Amendment 6(c))"
  else
    fail "sudo -n tee on /proc/sys/vm/{drop_caches,compact_memory} not available — mem_reset would be FATAL mid-run"
  fi

  # 5. model set matches the frozen rotation index
  if [ -f "$MATRIX_FILES" ]; then
    local want have missing=""
    want=$(awk -F, 'NR>1 && $1!="" {print $1}' "$MATRIX_FILES" | wc -l | tr -d ' ')
    for f in $(awk -F, 'NR>1 && $1!="" {print $1}' "$MATRIX_FILES"); do
      [ -f "$HOME/gsq-bench/models-matrix/3b/$f" ] || missing="$missing $f"
    done
    have=$(ls "$HOME/gsq-bench/models-matrix/3b/"*.gguf 2>/dev/null | wc -l | tr -d ' ')
    if [ -z "$missing" ]; then ok "all $want rotation models on disk ($have .gguf present)"; else fail "rotation models missing:$missing"; fi
  else fail "MATRIX_FILES not found: $MATRIX_FILES"; fi

  # 6. anchor models
  local a1="$HOME/gsq-bench/models/hermes3b-gsq-gs32-allq4.gguf" a2="$HOME/gsq-bench/models/hermes3b-orig-q3_k_s.gguf"
  if [ -f "$a1" ] && [ -f "$a2" ]; then ok "anchor models present"; else fail "anchor model missing ($a1 / $a2)"; fi

  # 7. disk headroom
  local free; free=$(df -BG --output=avail "$HOME" 2>/dev/null | tail -1 | tr -dc '0-9')
  if [ -n "$free" ] && [ "$free" -lt 5 ]; then warn "only ${free}G free on \$HOME"; else ok "disk free ${free:-?}G"; fi

  # 8. governor consistency (ondemand ramps 1.7->2.4 GHz mid-row: a real variance source)
  local gov cur mx
  gov=$(cat /sys/devices/system/cpu/*/cpufreq/scaling_governor 2>/dev/null | sort -u | paste -sd, -)
  cur=$(cat /sys/devices/system/cpu/*/cpufreq/scaling_cur_freq 2>/dev/null | sort -u | paste -sd, -)
  mx=$(cat /sys/devices/system/cpu/cpu0/cpufreq/cpuinfo_max_freq 2>/dev/null)
  local smax; smax=$(cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_max_freq 2>/dev/null)
  if [ -z "$gov" ]; then warn "no cpufreq sysfs — cannot verify governor"
  elif [ "$gov" = performance ]; then ok "governor=performance on all cores"
  else
    warn "governor=$gov (freq now ${cur} of max ${mx}) — ramps mid-row; pass --pin-governor to pin performance for the run"
    if [ "$PIN" = 1 ]; then
      if ! sudo -n true 2>/dev/null; then fail "--pin-governor needs passwordless sudo; not available"
      else
        local c bad=""; PREV_GOV=$gov
        for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
          echo performance | sudo tee "$c" >/dev/null 2>&1 || bad="$bad $c"
        done
        if [ -n "$bad" ]; then fail "could not pin:$bad"
        else
          PINNED_NOW=1
          ok "governor pinned to performance on all cores (the screen child restores '$gov' after the run)"
        fi
      fi
    fi
  fi
  if [ -n "$mx" ] && [ -n "$smax" ] && [ "$smax" -lt "$mx" ]; then fail "scaling_max_freq $smax < cpuinfo_max_freq $mx — the board is capped"; else ok "no frequency cap (scaling_max_freq=${smax:-NA})"; fi

  # 9. agent load
  local apids; apids=$(agent_pids)
  if [ -z "$apids" ]; then ok "no Hermes TUI/gateway processes"
  else
    fail "Hermes agent processes running (they eat ~0.9 core; witness needs 97% idle): $(echo "$apids" | tr '\n' ' ')"
    note "quit the TUI (/exit), or from a plain SSH shell: kill $(echo "$apids" | tr '\n' ' ')"
    note "this launcher is $(am_i_under_the_agent && echo 'INSIDE the agent — start a plain SSH shell to stop it' || echo 'not under the agent')"
  fi

  # 10. start temperature (a 73 °C start and a 45 °C start are not the same run)
  local t waited=0
  t=$(cpu_temp_c)
  while [ "$t" != NA ] && [ "$t" -gt "$MAX_START_TEMP" ] && [ "$waited" -lt "$COOLDOWN_SECS" ]; do
    note "board at ${t}C > ${MAX_START_TEMP}C — cooling (${waited}s waited, up to ${COOLDOWN_SECS}s)"
    sleep 30; waited=$((waited+30)); t=$(cpu_temp_c)
  done
  if [ "$t" = NA ]; then warn "cannot read cpu temperature"
  elif [ "$t" -gt "$MAX_START_TEMP" ]; then fail "board still ${t}C after ${waited}s cooldown (limit ${MAX_START_TEMP}C)"
  else ok "start temperature ${t}C (limit ${MAX_START_TEMP}C)"; fi

  # 11. idle gate — the same measurement format_matrix.sh will make per row
  local i p bad=0
  for i in $(seq 1 "$IDLE_SAMPLES"); do
    p=$(idle_pct 10)
    if awk -v p="$p" 'BEGIN{exit !(p>=97)}'; then note "sample $i: idle=${p}%"; else bad=1; note "sample $i: idle=${p}% (<97%)"; fi
  done
  if [ "$bad" = 0 ]; then ok "idle >=97% over ${IDLE_SAMPLES} consecutive 10s samples"; else fail "board not idle — the witness will flag every row"; fi

  echo "-- pre-flight: $FAILS FAIL, $WARNS WARN --"
  if [ "$FAILS" -eq 0 ]; then PREFLIGHT_PASSED=1; return 0; fi
  return 1
}

# ---------- subcommands ------------------------------------------------------
usage() { sed -n '2,40p' "$0" | sed 's/^# \{0,1\}//'; }

backup_out() {
  local stamp dest
  stamp=$(date -u +%Y%m%dT%H%M%SZ); dest="$OUT_DIR/out_bak_$stamp"
  mkdir -p "$dest" && cp -p "$OUT_DIR"/*.csv "$OUT_DIR"/*.log "$dest"/ 2>/dev/null
  # Corey 2026-11-20: the dotfiles glob missed .anchor_head_accepted, so the
  # previous session's accepted-anchor file was lost when the next run
  # overwrote it (qual4a). Back it up too.
  [ -f "$OUT_DIR/.anchor_head_accepted" ] && cp -p "$OUT_DIR/.anchor_head_accepted" "$dest"/
  echo "  backed up $(find "$dest" -maxdepth 1 -type f | wc -l | tr -d ' ') file(s) -> $dest"
}

restore_governor() {  # used by the launcher on abort, and by the screen child
  [ -n "$PREV_GOV" ] || return 0
  local c
  for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do
    echo "$PREV_GOV" | sudo tee "$c" >/dev/null 2>&1
  done
  echo "  governor restored to '$PREV_GOV'"
}

launch() {
  if [ "$DRY" != 1 ] && [ "$PREFLIGHT_PASSED" != 1 ]; then
    echo "refusing: a real run requires a passing pre-flight in the same invocation (use 'go', or --dry-run)"
    return 1
  fi
  local why; if why=$(run_in_flight); then echo "refusing: run in flight ($why)"; return 1; fi
  # Corey 2026-11-19 (B4 attempt-2 prep): a dry-run must leave out/ untouched —
  # skip the CSV backup (nothing is being overwritten), point the child's
  # artifacts at DRY_OUT_DIR, and read the LAUNCHER_EXIT line / success check
  # from the dry-run log instead of out/matrix_run.log.
  [ "$BACKUP" = 1 ] && [ "$DRY" != 1 ] && backup_out
  local ENVPRE="" DRYDIR="$SCRIPT_DIR/dryrun" CHECKLOG="$LOG"
  [ ${#EXTRA_ENV[@]} -gt 0 ] && ENVPRE="env ${EXTRA_ENV[*]} "
  [ "$DRY" = 1 ] && { ENVPRE="${ENVPRE}DRY_OUT_DIR=$DRYDIR "; CHECKLOG="$DRYDIR/matrix_run.log"; }
  echo "launching: screen -dmS $SESSION  ${ENVPRE}SIZES=$SIZES PHASES=$PHASES DRY=$DRY PIN=$PIN"
  local T0 mt started=0 i
  T0=$(date +%s)
  # Corey 2026-11-19 (B4 attempt-2 prep): the run's launcher (the screen child)
  # must exit non-zero AND record a non-zero LAUNCHER_EXIT whenever the run
  # ends with FATAL or without MATRIX_DONE — attempt 1 recorded LAUNCHER_EXIT=0
  # despite its FATAL line, which must never mislead again. Dry-runs bench
  # nothing and never print MATRIX_DONE, so they are judged on format_matrix.sh's
  # exit code alone.
  screen -dmS "$SESSION" bash -c "echo \$\$ > '$PIDFILE'; cd '$SCRIPT_DIR' && ${ENVPRE}SIZES='$SIZES' PHASES='$PHASES' bash format_matrix.sh $( [ "$DRY" = 1 ] && echo --dry-run ); FM_RC=\$?; STOP=0; [ \"\$FM_RC\" -ne 0 ] && STOP=1; grep -q FATAL '$CHECKLOG' && STOP=1; if [ '$DRY' != 1 ] && ! grep -q MATRIX_DONE '$CHECKLOG'; then STOP=1; fi; LEV=0; [ \"\$STOP\" = 1 ] && LEV=1; echo \"[\$(date -u +%FT%TZ)] LAUNCHER_EXIT=\$LEV\" >> '$CHECKLOG'; if [ -n '$PREV_GOV' ]; then for c in /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor; do echo '$PREV_GOV' | sudo tee \"\$c\" >/dev/null 2>&1; done; echo \"[\$(date -u +%FT%TZ)] governor restored to $PREV_GOV\" >> '$CHECKLOG'; fi; rm -f '$PIDFILE'; exit \$LEV"
  # A dry-run finishes in ~2 s, so "session still exists" is the wrong success
  # test. Accept either a live session or a log written at/after launch (the
  # child truncates the log, so compare mtime against the launch instant, not size).
  for i in 1 2 3 4 5 6 7 8 9 10; do
    if screen -ls 2>/dev/null | grep -q "\.${SESSION}[[:space:]]"; then started=1; break; fi
    mt=$(stat -c %Y "$CHECKLOG" 2>/dev/null || echo 0)
    [ "${mt:-0}" -ge "$T0" ] && { started=1; break; }
    sleep 1
  done
  if [ "$started" = 1 ]; then
    if screen -ls 2>/dev/null | grep -q "\.${SESSION}[[:space:]]"; then
      echo "running.  watch: $SCRIPT_DIR/run_matrix.sh watch --session $SESSION"
    else
      echo "started and already finished (fast exit — check the log)."
    fi
    echo "detach from the tail with Ctrl-C; the run keeps going."
  else
    echo "FAILED to start screen session '$SESSION'"
    [ "$PINNED_NOW" = 1 ] && restore_governor
    return 1
  fi
}

status() {
  local st; st=$(screen -ls 2>/dev/null | grep "\.${SESSION}[[:space:]]" | head -1)
  echo "session: ${st:-not running}"
  [ -f "$LOG" ] || { echo "no log at $LOG"; return; }
  echo "log: $LOG"
  # Corey 2026-11-19: verdict line — a run that ended with FATAL or without
  # MATRIX_DONE is STOPPED, whatever its LAUNCHER_EXIT line says (attempt 1's
  # was 0 despite the FATAL; new runs record a non-zero LAUNCHER_EXIT too).
  local done_n fatal_n lexit state
  done_n=$(grep -c 'MATRIX_DONE' "$LOG")
  fatal_n=$(grep -c 'FATAL' "$LOG")
  lexit=$(grep -o 'LAUNCHER_EXIT=[0-9][0-9]*' "$LOG" | tail -1 | cut -d= -f2)
  if [ -n "$st" ]; then state="RUNNING (screen session live)"
  elif [ "$fatal_n" -gt 0 ]; then state="STOPPED (FATAL line(s): $fatal_n; LAUNCHER_EXIT=${lexit:-missing})"
  elif [ -n "$lexit" ] && [ "$lexit" != 0 ]; then state="STOPPED (LAUNCHER_EXIT=$lexit, no MATRIX_DONE)"
  elif [ "$done_n" -gt 0 ] && [ "${lexit:-}" = 0 ]; then state="DONE (MATRIX_DONE, LAUNCHER_EXIT=0)"
  elif [ -n "$lexit" ]; then state="ENDED without MATRIX_DONE (LAUNCHER_EXIT=$lexit)"
  else state="unknown (no LAUNCHER_EXIT marker — interrupted, or predates the marker)"
  fi
  echo "  state:     $state"
  echo "  soak:      $(grep -c 'soak pass' "$LOG") pass line(s); $(grep -o 'soak done[^"]*' "$LOG" | tail -1)"
  echo "  rows:      $(grep -c '^\[.*\] ROW ' "$LOG") logged"
  echo "  contam=1:  $(grep -c 'contam=1' "$LOG")"
  echo "  FATAL:     $(grep -c 'FATAL' "$LOG")"
  echo "  done:      $(grep -c 'MATRIX_DONE' "$LOG") MATRIX_DONE marker(s)"
  echo "  last line: $(tail -1 "$LOG")"
  for f in "$OUT_DIR"/matrix*.csv "$OUT_DIR"/anchors.csv; do
    # Corey 2026-11-20: count CSV RECORDS properly — the CSVs carry a 12-line
    # header block (11 '#' comment lines + the column line); wc -l - 2 was
    # inflated by 11. Skip '#' lines, then subtract the column line.
    [ -f "$f" ] && echo "  $(basename "$f"): $(awk '!/^#/{n++} END{print (n>1)?n-1:0}' "$f") data row(s), mtime $(date -u -r "$f" +%FT%TZ)"
  done
}

# ---------- arg parsing ------------------------------------------------------
# Test hook: `source run_matrix.sh --source-only` loads the functions without
# running a command. Never used in normal operation.
if [ "${1:-}" = "--source-only" ]; then return 0 2>/dev/null || true; fi

CMD="${1:-}"; shift || true
while [ $# -gt 0 ]; do
  case "$1" in
    --sizes) SIZES="${2:?}"; shift 2 ;;
    --phases) PHASES="${2:?}"; shift 2 ;;
    --dry-run) DRY=1; shift ;;
    --force) FORCE=1; shift ;;
    --pin-governor) PIN=1; shift ;;
    --max-start-temp) MAX_START_TEMP="${2:?}"; shift 2 ;;
    --cooldown-secs) COOLDOWN_SECS="${2:?}"; shift 2 ;;
    --idle-samples) IDLE_SAMPLES="${2:?}"; shift 2 ;;
    --no-backup) BACKUP=0; shift ;;
    --session) SESSION="${2:?}"; shift 2 ;;
    --env) kv="${2:?}"; case "$kv" in
             [A-Za-z_][A-Za-z0-9_]*=[A-Za-z0-9_.,:/-]*) EXTRA_ENV+=("$kv") ;;
             *) echo "bad --env '$kv' (want KEY=VAL, chars A-Za-z0-9_.,:/-)"; exit 2 ;;
           esac; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "unknown option: $1"; usage; exit 2 ;;
  esac
done

case "$CMD" in
  check) preflight ;;
  go)    if [ "$DRY" = 1 ]; then
           echo "(--dry-run benches nothing, so board qualification is skipped)"
           launch
         elif preflight; then launch; else
           [ "$PINNED_NOW" = 1 ] && restore_governor && echo "(governor put back — no run started)"
           echo; echo "REFUSED — pre-flight had FAILs. Fix them, or read them as the reason your last run produced no usable rows."
           [ "$FORCE" = 1 ] && echo "(--force does not bypass a FAIL by design)"
           exit 1
         fi ;;
  watch) tail -f "$LOG" ;;
  status) status ;;
  stop)  if screen -ls 2>/dev/null | grep -q "\.${SESSION}[[:space:]]"; then
           screen -S "$SESSION" -X quit; echo "stopped session $SESSION"
         else echo "no session '$SESSION' running"; fi
         pgrep -x llama-bench >/dev/null 2>&1 && echo "note: a llama-bench process is still running (not killed)" ;;
  ""|-h|--help) usage ;;
  *) echo "unknown command: $CMD"; usage; exit 2 ;;
esac
