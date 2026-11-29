#!/usr/bin/env python3
"""Generate the note's tables from the raw B4 attempt-2 CSV (nothing typed by hand).

Usage: python3 -I note/make_tables.py   (run from the repo root; prints Markdown)
Values per cell: median of launch means for Q4_0/Q3_K_S (three launches,
Amendment 3(b)); the single launch mean for every other cell.
"""
import csv
import statistics
from pathlib import Path

RAW = Path(__file__).resolve().parent.parent / 'raw'
ORDER = ['Q2_K', 'Q3_K_S', 'pure-Q3_K', 'Q3_K_M', 'Q4_0', 'IQ4_NL',
         'Q4_K_S', 'pure-Q4_K', 'Q4_K_M', 'Q5_K_M', 'Q6_K', 'Q8_0']
ARMS = 'ABCD'


def short(name):
    return name.replace('3b-mx-', '').replace('.gguf', '')


def load():
    with open(RAW / 'b4a2_matrix.csv', newline='', encoding='utf-8') as f:
        rows = list(csv.DictReader(l for l in f if not l.startswith('#')))
    cells, rss = {}, {}
    for r in rows:
        key = (r['arm'], short(r['file']), r['test'])
        cells.setdefault(key, []).append(float(r['avg_ts']))
        rss[(r['arm'], short(r['file']))] = int(r['max_rss_mb'])
    with open(RAW / 'matrix_files.csv', newline='', encoding='utf-8') as f:
        files = {short(r['file']): r for r in csv.DictReader(f)}
    return cells, rss, files


def main():
    cells, rss, files = load()
    v = lambda a, f, t='pp512': statistics.median(cells[(a, f, t)])

    print('Table 1')
    print('| Format | Bits/weight | Size (GB) | pp512 A | pp512 B | pp512 C | pp512 D | tg128 A |')
    print('|---|---:|---:|---:|---:|---:|---:|---:|')
    for f in ORDER:
        m = files[f]
        print(f'| {f} | {float(m["bits_per_weight"]):.2f} | {int(m["bytes"]) / 1e9:.2f} | '
              + ' | '.join(f'{v(a, f):.1f}' for a in ARMS) + f' | {v("A", f, "tg128"):.2f} |')

    print('\nTable 2')
    print('| Format | Repack (A ÷ B) | llamafile alone (B ÷ C) | llamafile on top of repack (A ÷ D) | Peak memory (A ÷ B) |')
    print('|---|---:|---:|---:|---:|')
    for f in ORDER:
        print(f'| {f} | {v("A", f) / v("B", f):.2f} | {v("B", f) / v("C", f):.2f} | '
              f'{v("A", f) / v("D", f):.2f} | {rss[("A", f)] / rss[("B", f)]:.2f} |')

    print('\nDecode: tg128 × file size relative to Q4_0, build A')
    q4 = v('A', 'Q4_0', 'tg128') * int(files['Q4_0']['bytes'])
    for f in ORDER:
        dev = v('A', f, 'tg128') * int(files[f]['bytes']) / q4 - 1
        spread = max(v(a, f, 'tg128') for a in ARMS) / min(v(a, f, 'tg128') for a in ARMS) - 1
        print(f'{f:10s} {100 * dev:+.1f}%   decode spread across builds {100 * spread:.1f}%')


if __name__ == '__main__':
    main()
