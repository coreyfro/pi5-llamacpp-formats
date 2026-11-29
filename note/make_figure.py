#!/usr/bin/env python3
"""Figure 1 for the note: prefill speed per format, generic kernels (build C)
versus the default build (A), from the raw B4 attempt-2 CSV.

Usage: python3 -I note/make_figure.py   (run from the repo root; needs matplotlib)
Writes note/figures/pp512_by_build.png. Values as in make_tables.py: median of
launch means for Q4_0/Q3_K_S (three launches), single launch mean otherwise.
"""
import csv
import statistics
from pathlib import Path

import matplotlib
matplotlib.use('Agg')
import matplotlib.pyplot as plt

HERE = Path(__file__).resolve().parent
RAW = HERE.parent / 'raw'
OUT = HERE / 'figures' / 'pp512_by_build.png'

INK, INK2, GRID, AXIS = '#191919', '#666666', '#e7e7e7', '#c2c2c2'
GENERIC, DEFAULT = '#6aabf1', '#1757ac'   # one hue, two shades (validated)


def load():
    with open(RAW / 'b4a2_matrix.csv', newline='', encoding='utf-8') as f:
        rows = list(csv.DictReader(l for l in f if not l.startswith('#')))
    cells = {}
    for r in rows:
        if r['test'] != 'pp512':
            continue
        name = r['file'].replace('3b-mx-', '').replace('.gguf', '')
        cells.setdefault((r['arm'], name), []).append(float(r['avg_ts']))
    return {k: statistics.median(v) for k, v in cells.items()}


def main():
    v = load()
    formats = sorted({f for _, f in v}, key=lambda f: v[('A', f)])  # slowest at bottom
    y = range(len(formats))

    fig, ax = plt.subplots(figsize=(7.0, 4.6), dpi=200)
    for i, f in zip(y, formats):
        ax.plot([v[('C', f)], v[('A', f)]], [i, i], color=AXIS, linewidth=2, zorder=1,
                solid_capstyle='round')
    ax.scatter([v[('C', f)] for f in formats], list(y), s=46, color=GENERIC, zorder=2,
               edgecolors='white', linewidths=1.5, label='Generic kernels only (build C)')
    ax.scatter([v[('A', f)] for f in formats], list(y), s=46, color=DEFAULT, zorder=3,
               edgecolors='white', linewidths=1.5, label='Default build: repacking + llamafile (A)')

    for f in ('Q4_0', 'Q3_K_S'):          # selective direct labels: the two decision files
        i = formats.index(f)
        a, c = v[('A', f)], v[('C', f)]
        if abs(a - c) > 3:
            ax.annotate(f'{c:.1f}', (c, i), xytext=(0, 7), textcoords='offset points',
                        ha='center', fontsize=7.5, color=INK2)
            ax.annotate(f'{a:.1f}', (a, i), xytext=(0, 7), textcoords='offset points',
                        ha='center', fontsize=7.5, color=INK)
        else:
            ax.annotate(f'{a:.1f} in every build', (max(a, c), i), xytext=(8, -3),
                        textcoords='offset points', fontsize=7.5, color=INK2)

    ax.set_yticks(list(y))
    ax.set_yticklabels(formats, fontsize=8.5, color=INK)
    ax.set_xlim(0, 42)
    ax.set_xlabel('Prompt processing, pp512 (tokens/s), Raspberry Pi 5 at 1.8 GHz', fontsize=8.5,
                  color=INK2)
    ax.tick_params(axis='x', labelsize=8, colors=INK2, length=0)
    ax.tick_params(axis='y', length=0)
    ax.grid(axis='x', color=GRID, linewidth=0.6)
    ax.set_axisbelow(True)
    for side in ('top', 'right', 'left'):
        ax.spines[side].set_visible(False)
    ax.spines['bottom'].set_color(AXIS)
    ax.legend(loc='lower right', fontsize=7.5, frameon=False, labelcolor=INK2)
    fig.tight_layout()
    OUT.parent.mkdir(parents=True, exist_ok=True)
    fig.savefig(OUT, facecolor='white')
    print(f'[wrote {OUT.relative_to(HERE.parent)}]')


if __name__ == '__main__':
    main()
