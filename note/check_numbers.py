#!/usr/bin/env python3
"""End check: every number in note/note.md must either be derived from the raw
B4 attempt-2 data (computed here, at the precision printed) or appear in the
CONSTANTS list below with its source. Prints anything unaccounted for.

Usage: python3 -I note/check_numbers.py   (run from the repo root; exit 1 if anything is flagged)
"""
import csv
import math
import re
import statistics
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
RAW = HERE.parent / 'raw'

# Numbers that do not come from the B4 attempt-2 CSV, each with its source.
CONSTANTS = {
    # protocol and setup (PREREGISTRATION.md, Amendments 3-6, MODE_B.md, raw/b4a2_* headers)
    '512': 'pp512 prompt', '128': 'tg128', '3': 'repetitions/launches', '4': 'threads, builds',
    '0': '-ngl 0', '12': 'files', '1800': 'MHz', '1.8': 'GHz', '2.0': 'GHz (Amendment 4)',
    '2.4': 'GHz stock', '25': '% below stock (1800/2400)', '16': 'KB pages / weights per group',
    '97': '% idle witness', '10': 's witness; GB/s issue title; % rule', '2': '% post-row; fast paths',
    '20': 's reset wait; % smaller file', '5': '% anchor drift; agent probability', '1': '% clock stop',
    '6': 'amendments; 6-bit scales; ~6% decode', '8': 'GB memory', '3.21': 'billion parameters',
    '256': 'superblock', '32': 'Q4_0 block', '64': 'Graviton3 cores', '5.5': 'hours (05:59-11:30)',
    '2026': 'year', '2025': 'firmware year', '11': 'month', '29': 'day', '21': 'day', '02': 'day',
    '05': 'day', '6.18.50': 'kernel', '15': 'minute check', '50': 'unused guard',
    # decision rule and predictions (PREREGISTRATION.md)
    '2.5': 'threshold', '1.5': 'threshold', '2.4': 'Corey R_C low', '3.1': 'Corey R_C high',
    '2.3': 'Hermes R_C low', '4.5': 'Hermes R_C/R_A low', '2.2': 'Corey g high',
    '1.3': 'Hermes g low', '4.7': 'Corey R_A low; earlier 4.7x', '5.3': 'Corey R_A high',
    '5.9': 'Hermes R_A high', '3.2': 'Arm paper', '±10': 'decode rule',
    # October campaign (bench/csv/clean_pi_cpu.csv)
    '10.5281': 'DOI prefix (Zenodo)', '42.5': 'Q4_0 3B stock', '38.59': "Corey's hand reproduction 2026-11-29 (raw: ~/repro_15min.txt)", '4.69': '42.50/9.07', '4.76': '8B 17.50/3.68',
    # pitfalls (raw/char_*, raw/b4_diag_watch.txt, raw/diag_compact.txt, raw/qual4*, rehearsal b3rev6)
    '84': '°C', '87': '°C', '75': 'PWM', '255': 'PWM max', '80': '°C', '55': 'MHz steps',
    '1.80': 'GHz min observed', '2.6': '% rehearsal control', '36.0': 'diag', '38.0': 'diag',
    '38.7': 'diag', '1.7': 'GiB repacked (repack_mib 1723.36 / 1024)', '7': '% first-run slowdown',
    '7.9': 'GiB MemTotal 8,255,824 kB (reports/qual4.md)',
    '90': '% log share', '9.5': '% Q3_K_M decode', '4.20': 'bits/weight Q3_K_M',
}


def fmt_all(x):
    out = set()
    for d in (0, 1, 2, 3, 4):
        out.add(f'{x:.{d}f}')
    out.add(f'{int(round(x)):,}')
    return out


def derived():
    with open(RAW / 'b4a2_matrix.csv', newline='', encoding='utf-8') as f:
        rows = list(csv.DictReader(l for l in f if not l.startswith('#')))
    with open(RAW / 'b4a2_anchors.csv', newline='', encoding='utf-8') as f:
        anchors = list(csv.DictReader(l for l in f if not l.startswith('#')))
    with open(RAW / 'matrix_files.csv', newline='', encoding='utf-8') as f:
        files = {r['file'].replace('3b-mx-', '').replace('.gguf', ''): r for r in csv.DictReader(f)}
    cells, rss, pswp = {}, {}, set()
    for r in rows:
        n = r['file'].replace('3b-mx-', '').replace('.gguf', '')
        cells.setdefault((r['arm'], n, r['test']), []).append(float(r['avg_ts']))
        rss[(r['arm'], n)] = int(r['max_rss_mb'])
        pswp.add(int(r['pswpout']))
    v = {k: statistics.median(x) for k, x in cells.items()}
    vals = set()
    add = lambda x: vals.update(fmt_all(x))
    for k, x in v.items():
        add(x)
    for n, m in files.items():
        add(float(m['bits_per_weight'])); add(int(m['bytes']) / 1e9)
    names = sorted(files)
    for n in names:
        for a, b in (('A', 'B'), ('B', 'C'), ('A', 'D'), ('D', 'C'), ('A', 'C')):
            add(v[(a, n, 'pp512')] / v[(b, n, 'pp512')])
        add(rss[('A', n)] / rss[('B', n)])
        for a in 'ABCD':
            add(v[(a, n, 'pp512')] / v[(a, 'Q4_0', 'pp512')])
            add(v[(a, 'Q4_0', 'pp512')] / v[(a, n, 'pp512')])
        q4 = v[('A', 'Q4_0', 'tg128')] * int(files['Q4_0']['bytes'])
        add(100 * abs(v[('A', n, 'tg128')] * int(files[n]['bytes']) / q4 - 1))
        tg = [v[(a, n, 'tg128')] for a in 'ABCD']
        add(100 * (max(tg) / min(tg) - 1))
    for k, m in rss.items():
        add(m); add(m / 1024)                                   # max_rss_mb is MiB (ru_maxrss // 1024)
    for p in pswp:
        add(p)
    # decision quantities and intervals
    lo = lambda a, n: min(cells[(a, n, 'pp512')]); hi = lambda a, n: max(cells[(a, n, 'pp512')])
    for a in 'ABC':
        add(lo(a, 'Q4_0') / hi(a, 'Q3_K_S')); add(hi(a, 'Q4_0') / lo(a, 'Q3_K_S'))
    ra = v[('A', 'Q4_0', 'pp512')] / v[('A', 'Q3_K_S', 'pp512')]
    g = v[('A', 'Q4_0', 'pp512')] / v[('C', 'Q4_0', 'pp512')]
    add(100 * math.log(g) / math.log(ra)); add(100 * (1 - math.log(g) / math.log(ra)))
    add(v[('A', 'Q4_0', 'tg128')] * int(files['Q4_0']['bytes']) / 1e9)
    add(100 * (1 - int(files['Q3_K_S']['bytes']) / int(files['Q4_0']['bytes'])))
    add(100 * (v[('A', 'Q3_K_S', 'tg128')] / v[('A', 'Q4_0', 'tg128')] - 1))
    for r in anchors:
        add(float(r['tmax_c']))
    vals.update({'68', '136', '76.5', '0.10', '0.02', '8.15'})  # run summary lines (raw/b4a2_summary.txt)
    return vals


def main():
    text = (HERE / 'note.md').read_text(encoding='utf-8')
    text = re.sub(r'\d{4}-\d{2}-\d{2}', ' ', text)            # dates
    text = re.sub(r'(?m)^(#+) [\d.]+ ', r'\1 ', text)          # section numbers in headings
    text = re.sub(r'§[\d.]+', ' ', text)                       # section references
    text = re.sub(r'```.*?```', ' ', text, flags=re.S)        # the reproduction snippet
    allowed = derived() | set(CONSTANTS)
    nums = re.findall(r'(?<![\w.#])(±?\d{1,3}(?:,\d{3})+|±?\d+(?:\.\d+)*)(?![\w])', text)
    flagged = sorted({n for n in nums if n not in allowed and n.lstrip('±') not in allowed},
                     key=lambda s: float(s.lstrip('±').replace(',', '').split('.')[0] or 0))
    print(f'{len(nums)} numbers checked; {len(flagged)} not accounted for')
    for n in flagged:
        print('  UNACCOUNTED:', n)
    sys.exit(1 if flagged else 0)


if __name__ == '__main__':
    main()
