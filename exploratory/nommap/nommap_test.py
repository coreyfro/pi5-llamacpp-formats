#!/usr/bin/env python3
"""Exploratory: does --no-mmap remove repacking's ~1.9x peak-memory cost? Not pre-registered."""
import csv, io, os, subprocess, sys, threading, time
H = os.path.expanduser('~')
BUILDS = {'default (repack on)': f'{H}/llama.cpp-pinned/build-default/bin/llama-bench',
          'no repack':           f'{H}/llama.cpp-pinned/build-norepack/bin/llama-bench'}
FILES = {'Q4_0': f'{H}/gsq-bench/models-matrix/3b/3b-mx-Q4_0.gguf',
         'Q8_0': f'{H}/gsq-bench/models-matrix/3b/3b-mx-Q8_0.gguf'}

def meminfo(key):
    for line in open('/proc/meminfo'):
        if line.startswith(key + ':'):
            return int(line.split()[1]) // 1024          # MiB
def vmstat(key):
    for line in open('/proc/vmstat'):
        if line.startswith(key + ' '):
            return int(line.split()[1])
def reset():                                             # same reset as the measured run
    subprocess.run(['sync'], check=True)
    for knob, val in (('drop_caches', '3'), ('compact_memory', '1')):
        subprocess.run(['sudo', '-n', 'tee', f'/proc/sys/vm/{knob}'], input=val, text=True,
                       stdout=subprocess.DEVNULL, check=True)
    time.sleep(10)

help_txt = subprocess.run([BUILDS['default (repack on)'], '--help'], capture_output=True, text=True)
if '-mmp' not in help_txt.stdout + help_txt.stderr:
    sys.exit('this llama-bench has no -mmp flag; stop and tell Claude')

print('file  | build               | mmap | pp512 t/s | peak RSS MiB | system memory taken MiB | swap-outs')
for fname, fpath in FILES.items():
    for bname, bpath in BUILDS.items():
        for mmp in ('1', '0'):
            reset()
            base, so0, low, done = meminfo('MemAvailable'), vmstat('pswpout'), [], threading.Event()
            def sample():
                while not done.is_set():
                    low.append(meminfo('MemAvailable')); time.sleep(0.5)
            t = threading.Thread(target=sample); t.start()
            p = subprocess.Popen([bpath, '-m', fpath, '-ngl', '0', '-p', '512', '-n', '0', '-r', '1',
                                  '-t', '4', '-mmp', mmp, '-o', 'csv'], stdout=subprocess.PIPE,
                                 stderr=subprocess.DEVNULL, text=True,
                                 env=dict(os.environ, GGML_DISABLE_VULKAN='1'))
            out = p.stdout.read()
            _, status, ru = os.wait4(p.pid, 0)
            done.set(); t.join()
            rows = list(csv.DictReader(io.StringIO(out)))
            pp = float(rows[0]['avg_ts']) if rows and status == 0 else float('nan')
            print(f'{fname:5} | {bname:19} | {"on " if mmp == "1" else "off"}  | {pp:9.1f} | '
                  f'{ru.ru_maxrss // 1024:12d} | {base - min(low + [base]):23d} | {vmstat("pswpout") - so0}',
                  flush=True)
