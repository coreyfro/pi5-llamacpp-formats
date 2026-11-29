#!/usr/bin/env python3
# ============================================================================
# bench_monitor.py — run a command, measure its exit code, max RSS, and the
# non-bench CPU share over its window (Card B3 revision items 6 & 7).
# origin: format_matrix.sh B3 revision (replaces /usr/bin/time, absent on host;
# uses os.wait4 rusage — same data source as Python's resource module).
# B3 fix pass 2026-11-16 (PLAN §3 item 4): during the same 2 s poll loop, also
# sample temperature, CPU frequency and get_throttled bits 0-3, so each row
# records max temp / min freq / any throttle bit DURING the row, not only after.
# usage: bench_monitor.py <meta_out> <deadline_s> -- cmd [args...]
# meta_out gets one line:
#   "rc maxrss_mb bench_cpu_s busy_s wall_s deadline_hit tmax_c fmin_mhz throttle_bits"
#   busy_s  = total CPU-busy seconds across all cores over the window (/proc/stat)
#   bench_cpu_s = utime+stime of the child (llama-bench spawns no children)
#   tmax_c  = hottest thermal_zone temp over the polls (NA if unreadable)
#   fmin_mhz  = min cpu0 scaling_cur_freq over the polls (NA if unreadable).
#             NOTE: with a ramping governor (ondemand) the first poll can catch
#             the ramp-up, so fmin may reflect the ramp, not a throttle dip —
#             read it together with throttle_bits.
#   throttle_bits = OR of vcgencmd get_throttled bits 0-3 over the polls
#             (bits 16-19 are sticky history — never included; NA if no vcgencmd)
#   armfmin_mhz / armfavg_mhz = min / mean of `vcgencmd measure_clock arm`
#             over the polls (Corey 2026-11-16: scaling_cur_freq does NOT see
#             firmware-level clock limits; measure_clock reports the real ARM
#             clock). NA if vcgencmd is absent or unreadable.
# Amendment 4(b) (2026-11-17) enforcement lives in format_matrix.sh, on these
# fields: a row/pass is FATAL if throttle_bits & 0b111 (bits 0 under-voltage,
# 1 frequency-capped, 2 throttled) is nonzero, or if armfmin_mhz falls more
# than 1% below the configured arm_freq. Bit 3 (soft temperature limit) is
# recorded in throttle_bits but never stops the run.
# Exit code = child's exit code.
# ============================================================================
import glob
import os
import subprocess
import sys
import time

def cpustat():
    f = open("/proc/stat").readline().split()[1:]
    v = [int(x) for x in f]
    total = sum(v)
    idle = v[4] + (v[5] if len(v) > 5 else 0)  # idle + iowait
    return total, total - idle

def sample_temp_c():
    """Hottest /sys/class/thermal/thermal_zone*/temp, Celsius; None if unreadable."""
    best = None
    for z in glob.glob("/sys/class/thermal/thermal_zone*/temp"):
        try:
            t = int(open(z).read().strip()) / 1000.0
        except (OSError, ValueError):
            continue
        if best is None or t > best:
            best = t
    return best

def sample_freq_mhz():
    """cpu0 scaling_cur_freq in MHz; None if unreadable."""
    try:
        return int(open("/sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq").read().strip()) // 1000
    except (OSError, ValueError):
        return None

def sample_throttle_bits():
    """vcgencmd get_throttled bits 0-3 only (16-19 are sticky history);
    None if vcgencmd is absent or unreadable."""
    try:
        out = subprocess.run(["vcgencmd", "get_throttled"], capture_output=True,
                             text=True, timeout=2).stdout
        return int(out.split("=")[1].strip(), 16) & 0xF
    except (OSError, ValueError, IndexError):
        return None

def sample_arm_clock_mhz():
    """Real ARM clock via `vcgencmd measure_clock arm` (Hz -> MHz); None if
    unreadable. Unlike scaling_cur_freq this reflects firmware clock limits."""
    try:
        out = subprocess.run(["vcgencmd", "measure_clock", "arm"],
                             capture_output=True, text=True, timeout=2).stdout
        return int(out.split("=")[1].strip()) // 1_000_000
    except (OSError, ValueError, IndexError):
        return None

def main():
    if len(sys.argv) < 5 or sys.argv[3] != "--":
        print("usage: bench_monitor.py <meta_out> <deadline_s> -- cmd [args...]", file=sys.stderr)
        return 2
    meta_out = sys.argv[1]
    deadline = float(sys.argv[2])
    cmd = sys.argv[4:]

    hz = os.sysconf("SC_CLK_TCK")
    _, busy0 = cpustat()
    t0 = time.time()

    pid = os.fork()
    if pid == 0:
        try:
            os.execvp(cmd[0], cmd)
        except Exception as e:  # pragma: no cover
            os._exit(127)

    deadline_hit = 0
    status = None
    ru_utime = ru_stime = ru_maxrss = 0.0
    tmax = None
    fmin = None
    tbits = 0
    have_bits = False
    armfmin = None
    armfsum = 0
    armfn = 0

    def poll_sensors():
        nonlocal tmax, fmin, tbits, have_bits, armfmin, armfsum, armfn
        t = sample_temp_c()
        if t is not None:
            tmax = t if tmax is None or t > tmax else tmax
        f = sample_freq_mhz()
        if f is not None:
            fmin = f if fmin is None or f < fmin else fmin
        b = sample_throttle_bits()
        if b is not None:
            have_bits = True
            tbits |= b
        af = sample_arm_clock_mhz()
        if af is not None:
            armfmin = af if armfmin is None or af < armfmin else armfmin
            armfsum += af
            armfn += 1

    while True:
        try:
            wpid, st, ru = os.wait4(pid, os.WNOHANG)
        except ChildProcessError:
            break  # already reaped elsewhere — treat as done
        if wpid == pid:
            status = st
            ru_utime, ru_stime = ru.ru_utime, ru.ru_stime
            ru_maxrss = ru.ru_maxrss  # KiB on Linux
            break
        if time.time() - t0 > deadline:
            deadline_hit = 1
            try:
                os.kill(pid, 9)
            except ProcessLookupError:
                pass
            try:
                _, st, ru = os.wait4(pid, 0)
                status = st
                ru_utime, ru_stime = ru.ru_utime, ru.ru_stime
                ru_maxrss = ru.ru_maxrss
            except ChildProcessError:
                status = 0
            break
        time.sleep(2.0)
        poll_sensors()  # every 2 s: temp / freq / throttle bits 0-3

    poll_sensors()  # one final sample to cover the tail of the window
    _, busy1 = cpustat()
    wall = time.time() - t0
    busy_s = (busy1 - busy0) / hz
    rc = os.waitstatus_to_exitcode(status) if status is not None else -1
    tmax_s = f"{tmax:.1f}" if tmax is not None else "NA"
    fmin_s = str(fmin) if fmin is not None else "NA"
    tbits_s = str(tbits) if have_bits else "NA"
    armfmin_s = str(armfmin) if armfmin is not None else "NA"
    armfavg_s = str(int(round(armfsum / armfn))) if armfn else "NA"
    with open(meta_out, "w") as f:
        f.write(f"{rc} {ru_maxrss // 1024} {ru_utime + ru_stime:.2f} {busy_s:.2f} {wall:.2f} {deadline_hit} {tmax_s} {fmin_s} {tbits_s} {armfmin_s} {armfavg_s}\n")
    return rc

sys.exit(main())
