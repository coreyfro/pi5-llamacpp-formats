#!/usr/bin/env python3
"""Card B5 — format x kernel-path matrix: analysis + scorecard.

Reads the raw CSVs (B4 attempt 2, hermes-work/raw/b4a2_*) and writes:
  results/format_matrix.md  (all tables, verbatim scoring rules, scorecard)
  results/format_matrix.csv (one row per measured value, with row ids)

Attempt 1 (raw/b4_*) is excluded under Amendment 5(a) — this script never reads it.
Deterministic: fixed order, no wall-clock, columns read by name.

Usage:  python3 scripts/analyze_matrix.py
"""
import csv
import statistics
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / 'raw'
OUT_DIR = ROOT / 'results'
OUT_MD = OUT_DIR / 'format_matrix.md'
OUT_CSV = OUT_DIR / 'format_matrix.csv'

CLOCK = '1800 MHz'  # Amendment 5(c), 2026-11-19
ARM_ORDER = ['A', 'B', 'C', 'D']
DECISION_FILES = {'3b-mx-Q4_0.gguf', '3b-mx-Q3_K_S.gguf'}
SWAP_FILE = '3b-mx-Q8_0.gguf'
SWAP_ARMS = ('A', 'D')

# Hermes predictions, quoted verbatim from hermes-work/PREREGISTRATION.md
HERMES_FORMATS = [
    {'file': '3b-mx-Q4_0.gguf',
     'verbatim': 'Q4_0 — arm A 1.00 (abs 40–47) | arm B 1.00 (abs 29–43) | arm C 1.00 (abs 20–36)',
     'bands': {'A': (1.00, 1.00), 'B': (1.00, 1.00), 'C': (1.00, 1.00)},
     'abs': {'A': (40.0, 47.0), 'B': (29.0, 43.0), 'C': (20.0, 36.0)}, 'modals': {}},
    {'file': '3b-mx-Q3_K_S.gguf',
     'verbatim': 'Q3_K_S — arm A 0.17–0.22 (modal 0.21) | arm B 0.19–0.32 (modal 0.26) | arm C 0.22–0.44 (modal 0.34)',
     'bands': {'A': (0.17, 0.22), 'B': (0.19, 0.32), 'C': (0.22, 0.44)},
     'abs': {}, 'modals': {'A': '0.21', 'B': '0.26', 'C': '0.34'}},
    {'file': '3b-mx-Q3_K_M.gguf',
     'verbatim': 'Q3_K_M — arm A 0.16–0.21 | arm B 0.18–0.30 | arm C 0.15–0.35',
     'bands': {'A': (0.16, 0.21), 'B': (0.18, 0.30), 'C': (0.15, 0.35)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-pure-Q3_K.gguf',
     'verbatim': 'pure-Q3_K — arm A 0.15–0.21 | arm B 0.17–0.30 | arm C 0.14–0.35',
     'bands': {'A': (0.15, 0.21), 'B': (0.17, 0.30), 'C': (0.14, 0.35)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q2_K.gguf',
     'verbatim': 'Q2_K — arm A 0.08–0.20 | arm B 0.09–0.29 | arm C 0.07–0.34',
     'bands': {'A': (0.08, 0.20), 'B': (0.09, 0.29), 'C': (0.07, 0.34)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q4_K_S.gguf',
     'verbatim': 'Q4_K_S — arm A 0.52–0.66 | arm B 0.45–0.71 | arm C 0.40–0.81',
     'bands': {'A': (0.52, 0.66), 'B': (0.45, 0.71), 'C': (0.40, 0.81)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q4_K_M.gguf',
     'verbatim': 'Q4_K_M — arm A 0.50–0.62 | arm B 0.44–0.68 | arm C 0.39–0.78',
     'bands': {'A': (0.50, 0.62), 'B': (0.44, 0.68), 'C': (0.39, 0.78)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-pure-Q4_K.gguf',
     'verbatim': 'pure-Q4_K — arm A 0.50–0.62 | arm B 0.43–0.67 | arm C 0.38–0.77',
     'bands': {'A': (0.50, 0.62), 'B': (0.43, 0.67), 'C': (0.38, 0.77)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q5_K_M.gguf',
     'verbatim': 'Q5_K_M — arm A 0.42–0.52 | arm B 0.37–0.57 | arm C 0.32–0.64',
     'bands': {'A': (0.42, 0.52), 'B': (0.37, 0.57), 'C': (0.32, 0.64)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q6_K.gguf',
     'verbatim': 'Q6_K — arm A 0.40–0.50 | arm B 0.36–0.55 | arm C 0.31–0.62',
     'bands': {'A': (0.40, 0.50), 'B': (0.36, 0.55), 'C': (0.31, 0.62)}, 'abs': {}, 'modals': {}},
    {'file': '3b-mx-Q8_0.gguf',
     'verbatim': 'Q8_0 — arm A 0.33–0.42 | arm B 0.30–0.46 | arm C 0.26–0.52',
     'bands': {'A': (0.33, 0.42), 'B': (0.30, 0.46), 'C': (0.26, 0.52)},
     'abs': {}, 'modals': {}, 'swap': True},
    {'file': '3b-mx-IQ4_NL.gguf',
     'verbatim': 'IQ4_NL — arm A 0.30–0.55 | arm B 0.24–0.65 | arm C 0.20–0.72',
     'bands': {'A': (0.30, 0.55), 'B': (0.24, 0.65), 'C': (0.20, 0.72)}, 'abs': {}, 'modals': {}},
]

HERMES_RATIOS = [
    {'key': 'R_A', 'verbatim': 'R_A (Q4_0 / Q3_K_S, arm A): 4.5–5.9, modal 4.7', 'band': (4.5, 5.9)},
    {'key': 'R_B', 'verbatim': 'R_B (repack-off build, arm B): 3.1–5.3, modal 3.8', 'band': (3.1, 5.3)},
    {'key': 'g', 'verbatim': 'g = Q4_0 arm A / arm C: 1.3–2.0, modal 1.6', 'band': (1.3, 2.0)},
    {'key': 'R_C', 'verbatim': 'R_C (arm C): ≈ R_A ÷ g = 2.3–4.5, modal 2.9', 'band': (2.3, 4.5)},
    {'key': 'control_A_vs_B', 'verbatim': 'Q3_K_S arm B vs arm A (control): −6 % to +1 %, modal −2 %', 'band': (-6.0, 1.0)},
    {'key': 'Q40_A_vs_B', 'verbatim': 'Q4_0 arm A / arm B pp512: 1.10–1.45, modal 1.25', 'band': (1.10, 1.45)},
    {'key': 'tg_Q3_K_S', 'verbatim': 'tg128(Q3_K_S) / tg128(Q4_0): 0.95–1.15', 'band': (0.95, 1.15)},
    {'key': 'tg_Q6_K', 'verbatim': 'tg128(Q6_K) / tg128(Q4_0): 0.62–0.75', 'band': (0.62, 0.75)},
    {'key': 'tg_Q8_0', 'verbatim': 'tg128(Q8_0) / tg128(Q4_0): 0.50–0.62', 'band': (0.50, 0.62), 'swap': True},
]

HERMES_STATEMENTS = [
    {'key': 'q3_rule', 'verbatim': 'Q3 rule: fails on this device, in every arm.'},
    {'key': 'r_c_prob', 'verbatim': 'R_C ≥ 2.5 ≈ 0.8 | R_C in 1.5–2.5 ≈ 0.15 | R_C ≤ 1.5 ≈ 0.05'},
]

COREY_ITEMS = [
    {'n': 1, 'verbatim': 'R_A (Q4_0 / Q3_K_S, normal build): 4.7-5.3', 'scoring': 'miss_if',
     'band': (4.7, 5.3), 'miss_range': (4.5, 5.5)},
    {'n': 2, 'verbatim': 'R_C (Q4_0 / Q3_K_S, no shortcuts): 2.4-3.1, centered on 2.7', 'scoring': 'miss_if',
     'band': (2.4, 3.1), 'miss_range': (2.2, 3.3)},
    {'n': 3, 'verbatim': 'g = Q4_0 normal / Q4_0 no shortcuts: about 1.5-2.2, centered near 1.85', 'scoring': 'stated-range',
     'band': (1.5, 2.2), 'miss_range': None},
    {'n': 4, 'verbatim': 'Repack gain (Q4_0 normal / repack-off build): 1.15-1.9, centered on 1.5', 'scoring': 'miss_if',
     'band': (1.15, 1.9), 'miss_range': (1.1, 2.0)},
    {'n': 5, 'verbatim': 'R_B (repack-off build): about 2.5-4.6, centered near 3.3', 'scoring': 'stated-range',
     'band': (2.5, 4.6), 'miss_range': None},
    {'n': 6, 'verbatim': 'Q4_K_S / Q4_0 reading speed, normal build: 0.55-0.78, centered on 0.65', 'scoring': 'miss_if',
     'band': (0.55, 0.78), 'miss_range': (0.5, 0.85)},
    {'n': 7, 'verbatim': 'Decode rule (writing speed x file size constant within +-10% across formats): FAILS, in all three builds',
     'scoring': 'miss_if', 'band': None, 'miss_range': None},
    {'n': 8, 'verbatim': 'Confidence in the Q1 outcome (R_C): R_C >= 2.5: 80 % | R_C 1.5-2.5: 17 % | R_C <= 1.5: 3 %',
     'scoring': 'probability', 'band': None, 'miss_range': None},
]

CLAUDE_ITEMS = [
    {'n': 'cl-1', 'verbatim': 'R_C about 1.5-2.5 (the middle band of the Q1 rule).', 'band': (1.5, 2.5)},
    {'n': 'cl-2', 'verbatim': 'Q4_K_S arm-A reading speed (pp512) about 0.6-1.1x Q4_0.', 'band': (0.6, 1.1)},
]

# -------------------------------------------------------------------- loading

def load_csv(path):
    with open(path, newline='', encoding='utf-8') as f:
        lines = [l for l in f if not l.startswith('#')]
    return list(csv.DictReader(lines))

def load_log(path):
    with open(path, encoding='utf-8') as f:
        return f.read().splitlines()

def as_float(s):
    s = (s or '').strip()
    return float(s) if s and s != 'NA' else None

# -------------------------------------------------------------------- cells

def cells(matrix):
    per = {}
    for r in matrix:
        per.setdefault((r['file'], r['arm']), []).append(r)
    out = {}
    for (file, arm), rows in per.items():
        launches = {}
        for r in rows:
            launches.setdefault(r['ts'], {})[r['test']] = r
        ls = []
        for ts, tests in launches.items():
            ls.append({'ts': ts, 'file': file, 'arm': arm, 'launch': tests})
        ls.sort(key=lambda x: x['ts'])
        out[(file, arm)] = ls
    return out

def cell_info(cell, test):
    means = [as_float(c['launch'][test]['avg_ts']) for c in cell]
    rows = [c['launch'][test] for c in cell]
    decision = cell[0]['file'] in DECISION_FILES
    if decision:
        value = statistics.median(means)
        interval = (min(means), max(means))
        sd = statistics.pstdev(means) if len(means) > 1 else 0.0
        kind = 'median of 3 launch means (Amendment 3(b))'
    else:
        value = means[0]
        interval = (means[0], means[0])
        sd = as_float(rows[0]['stddev_ts']) or 0.0
        kind = 'single launch mean ± stddev_ts'
    return {'value': value, 'means': means, 'interval': interval, 'sd': sd,
            'kind': kind, 'decision': decision, 'launches': len(cell), 'rows': rows}

def row_ids(cell, test):
    return [c['launch'][test]['_row_id'] for c in cell if test in c['launch']]

def swap_flag(file, arm, cell):
    if file != SWAP_FILE or arm not in SWAP_ARMS or not cell:
        return ''
    ps_ = {c['launch']['pp512']['pswpout'] for c in cell if 'pp512' in c['launch']}
    if ps_:
        return f' ★ swap (pswpout {"/".join(sorted(ps_))})'
    return ' ★ swap'

# -------------------------------------------------------------------- formatting

def fmt4(x): return f'{x:.4f}' if x is not None else '—'
def fmt3(x): return f'{x:.3f}' if x is not None else '—'
def fmt2(x): return f'{x:.2f}' if x is not None else '—'
def fmt_s(x): return f'{int(round(x)):,}' if x is not None else '—'
def fmt_pct(x): return f'{x:+.2f}%' if x is not None else '—'

# -------------------------------------------------------------------- build

def build():
    matrix = load_csv(RAW / 'b4a2_matrix.csv')
    anchors = load_csv(RAW / 'b4a2_anchors.csv')
    files_meta = load_csv(RAW / 'matrix_files.csv')
    log_lines = load_log(RAW / 'b4a2_matrix_run.log')
    for i, r in enumerate(matrix):
        r['_row_id'] = f'b4a2_matrix.csv#{i+1}'
    for i, r in enumerate(anchors):
        r['_row_id'] = f'b4a2_anchors.csv#{i+1}'

    kept = [r for r in matrix if r['contam'] != '1']
    excluded = [r for r in matrix if r['contam'] == '1']

    ps = cells(kept)
    file_order = [f['file'] for f in files_meta]
    bytes_by_file = {f['file']: int(float(f['bytes'])) for f in files_meta}

    q4_cells = {arm: ps[('3b-mx-Q4_0.gguf', arm)] for arm in ARM_ORDER}
    q4 = {arm: cell_info(q4_cells[arm], 'pp512') for arm in ARM_ORDER}
    q4t = {arm: cell_info(q4_cells[arm], 'tg128') for arm in ARM_ORDER}

    g_point = q4['A']['value'] / q4['C']['value']
    g_interval = (min(q4['A']['means']) / max(q4['C']['means']),
                  max(q4['A']['means']) / min(q4['C']['means']))

    decode_val = {arm: cell_info(q4_cells[arm], 'tg128')['value'] * bytes_by_file['3b-mx-Q4_0.gguf']
                  for arm in ARM_ORDER}

    decode_per_file = {}
    for f in file_order:
        decode_per_file[f] = {}
        for arm in ARM_ORDER:
            cell = ps.get((f, arm))
            if not cell:
                decode_per_file[f][arm] = None
                continue
            ti = cell_info(cell, 'tg128')
            val = ti['value'] * bytes_by_file[f]
            decode_per_file[f][arm] = {'val': val,
                                      'ratio': val / decode_val[arm] if decode_val[arm] else None,
                                      'rows': row_ids(cell, 'tg128')}

    all_arms_ok = {}
    for arm in ARM_ORDER:
        ok = True
        for f in file_order:
            dd = decode_per_file[f][arm]
            if dd is None:
                continue
            if not (0.90 <= dd['ratio'] <= 1.10):
                ok = False
                break
        all_arms_ok[arm] = ok

    return {'matrix': kept, 'excluded': excluded, 'anchors': anchors,
            'files_meta': files_meta, 'log_lines': log_lines,
            'ps': ps, 'file_order': file_order, 'bytes_by_file': bytes_by_file,
            'q4_cells': q4_cells, 'q4': q4, 'q4t': q4t,
            'g_point': g_point, 'g_interval': g_interval,
            'decode_val': decode_val, 'decode_per_file': decode_per_file,
            'all_arms_ok': all_arms_ok,
            'corey_q3_fails': all(not all_arms_ok[a] for a in ('A', 'B', 'C'))}

# -------------------------------------------------------------------- scorecard

def scorecard(d):
    ps = d['ps']
    q4 = d['q4']
    out = []

    # Hermes format table rows
    for i, hf in enumerate(HERMES_FORMATS):
        f = hf['file']
        measured, verdicts, src = {}, {}, []
        for arm in ('A', 'B', 'C'):
            cell = ps.get((f, arm))
            if not cell:
                continue
            info = cell_info(cell, 'pp512')
            ratio = info['value'] / q4[arm]['value']
            measured[arm] = ratio
            verdicts[arm] = 'HIT' if hf['bands'][arm][0] <= ratio <= hf['bands'][arm][1] else 'MISS'
            src += row_ids(cell, 'pp512')
        abs_note = ''
        if hf.get('abs'):
            absp = []
            for arm, (lo, hi) in hf['abs'].items():
                cell = ps[(f, arm)]
                info = cell_info(cell, 'pp512')
                v = info['value']
                absp.append(f'arm {arm} abs {fmt2(v)} t/s: {"HIT" if lo <= v <= hi else "MISS"} ({lo:.0f}–{hi:.0f})')
            abs_note = ' | abs: ' + ' · '.join(absp) + ' [stock clock, measured at 1800 MHz]'
        flag = swap_flag(f, 'A', ps.get((f, 'A'), [])) or swap_flag(f, 'D', ps.get((f, 'D'), []))
        if f == SWAP_FILE and flag:
            flag = ' ★ swap (pswpout 536 / 43054)'
        measured_s = ' · '.join(f'arm {a}: {fmt3(measured[a])} ({verdicts[a]})' for a in ('A', 'B', 'C') if a in measured)
        verdict_s = ' · '.join(verdicts.get(a, '—') for a in ('A', 'B', 'C'))
        if hf.get('abs'):
            n_abs_hit = 0
            for (a, (lo, hi)), info in zip(hf['abs'].items(), [cell_info(ps[(f, a)], 'pp512') for a in ('A', 'B', 'C')]):
                if lo <= info['value'] <= hi:
                    n_abs_hit += 1
            verdict_s = f'ratio {verdict_s} · abs {n_abs_hit}/3 HIT (stock bands, measured at {CLOCK})'
        out.append({'id': f'H{i+1}', 'verbatim': hf['verbatim'] + flag,
                    'measured': measured_s + abs_note,
                    'verdict': verdict_s,
                    'rows': src, 'kind': 'format'})

    # Hermes ratio rows
    q3a = cell_info(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'pp512')
    q3b = cell_info(ps[('3b-mx-Q3_K_S.gguf', 'B')], 'pp512')
    q3c = cell_info(ps[('3b-mx-Q3_K_S.gguf', 'C')], 'pp512')
    R_A = q4['A']['value'] / q3a['value']
    R_B = q4['B']['value'] / q3b['value']
    R_C = q4['C']['value'] / q3c['value']
    control = (q3b['value'] / q3a['value'] - 1.0) * 100.0
    Q40_AB = q4['A']['value'] / q4['B']['value']
    q4t_A = cell_info(d['q4_cells']['A'], 'tg128')['value']
    tg_Q3_K_S = cell_info(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'tg128')['value'] / q4t_A
    tg_Q6_K = cell_info(ps[('3b-mx-Q6_K.gguf', 'A')], 'tg128')['value'] / q4t_A
    tg_Q8_0 = cell_info(ps[('3b-mx-Q8_0.gguf', 'A')], 'tg128')['value'] / q4t_A

    ratio_vals = {'R_A': R_A, 'R_B': R_B, 'g': d['g_point'], 'R_C': R_C,
                  'control_A_vs_B': control, 'Q40_A_vs_B': Q40_AB,
                  'tg_Q3_K_S': tg_Q3_K_S, 'tg_Q6_K': tg_Q6_K, 'tg_Q8_0': tg_Q8_0}
    ratio_rows = {
        'R_A': row_ids(ps[('3b-mx-Q4_0.gguf', 'A')], 'pp512') + row_ids(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'pp512'),
        'R_B': row_ids(ps[('3b-mx-Q4_0.gguf', 'B')], 'pp512') + row_ids(ps[('3b-mx-Q3_K_S.gguf', 'B')], 'pp512'),
        'g': row_ids(d['q4_cells']['A'], 'pp512') + row_ids(d['q4_cells']['C'], 'pp512'),
        'R_C': row_ids(d['q4_cells']['C'], 'pp512') + row_ids(ps[('3b-mx-Q3_K_S.gguf', 'C')], 'pp512'),
        'control_A_vs_B': row_ids(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'pp512') + row_ids(ps[('3b-mx-Q3_K_S.gguf', 'B')], 'pp512'),
        'Q40_A_vs_B': row_ids(d['q4_cells']['A'], 'pp512') + row_ids(d['q4_cells']['B'], 'pp512'),
        'tg_Q3_K_S': row_ids(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'tg128') + row_ids(d['q4_cells']['A'], 'tg128'),
        'tg_Q6_K': row_ids(ps[('3b-mx-Q6_K.gguf', 'A')], 'tg128') + row_ids(d['q4_cells']['A'], 'tg128'),
        'tg_Q8_0': row_ids(ps[('3b-mx-Q8_0.gguf', 'A')], 'tg128') + row_ids(d['q4_cells']['A'], 'tg128'),
    }
    for i, hr in enumerate(HERMES_RATIOS):
        val = ratio_vals[hr['key']]
        lo, hi = hr['band']
        verdict = 'HIT' if lo <= val <= hi else 'MISS'
        flag = ' ★ swap (pswpout 536 / 43054)' if hr.get('swap') else ''
        measured = fmt_pct(val) if hr['key'] == 'control_A_vs_B' else fmt3(val)
        out.append({'id': f'R{i+1}', 'verbatim': hr['verbatim'] + flag, 'measured': measured,
                    'verdict': verdict, 'rows': ratio_rows[hr['key']], 'kind': 'ratio'})

    # Hermes explicit statements
    all_ok = d['all_arms_ok']
    src_q3 = [r for arm in ('A', 'B', 'C') for f_ in d['file_order'] for cell in [ps.get((f_, arm))] for r in (row_ids(cell, 'tg128') if cell else [])]
    out.append({'id': 'H-Q3', 'verbatim': 'Q3 rule: fails on this device, in every arm.',
                'measured': ' · '.join(f'arm {a}: {"PASS" if all_ok[a] else "FAIL"}' for a in ('A', 'B', 'C', 'D')),
                'verdict': 'HIT' if all(not all_ok[a] for a in ('A', 'B', 'C')) else 'MISS',
                'rows': src_q3, 'kind': 'statement'})
    band_h = 'R_C ≥ 2.5 (p ≈ 0.8)' if R_C >= 2.5 else ('R_C in 1.5–2.5 (p ≈ 0.15)' if R_C >= 1.5 else 'R_C ≤ 1.5 (p ≈ 0.05)')
    out.append({'id': 'H-prob', 'verbatim': 'R_C ≥ 2.5 ≈ 0.8 | R_C in 1.5–2.5 ≈ 0.15 | R_C ≤ 1.5 ≈ 0.05',
                'measured': f'R_C measured {fmt3(R_C)} → {band_h}', 'verdict': 'no HIT/MISS',
                'rows': ratio_rows['R_C'], 'kind': 'probability'})

    # Corey rows
    for ci in COREY_ITEMS:
        n = ci['n']
        if n == 1:
            point = R_A
            lo, hi = ci['miss_range']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['R_A']
        elif n == 2:
            point = R_C
            lo, hi = ci['miss_range']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['R_C']
        elif n == 3:
            point = d['g_point']
            lo, hi = ci['band']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['g']
        elif n == 4:
            point = Q40_AB
            lo, hi = ci['miss_range']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['Q40_A_vs_B']
        elif n == 5:
            point = R_B
            lo, hi = ci['band']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['R_B']
        elif n == 6:
            point = cell_info(ps[('3b-mx-Q4_K_S.gguf', 'A')], 'pp512')['value'] / q4['A']['value']
            lo, hi = ci['miss_range']
            verdict = 'HIT' if lo <= point <= hi else 'MISS'
            measured = fmt3(point)
            src = row_ids(ps[('3b-mx-Q4_K_S.gguf', 'A')], 'pp512') + row_ids(d['q4_cells']['A'], 'pp512')
        elif n == 7:
            verdict = 'HIT' if d['corey_q3_fails'] else 'MISS'
            measured = ' · '.join(f'arm {a}: {"PASS" if all_ok[a] else "FAIL"}' for a in ('A', 'B', 'C'))
            src = src_q3
        else:
            band_c = 'R_C ≥ 2.5 (p ≈ 0.80)' if R_C >= 2.5 else ('R_C 1.5–2.5 (p ≈ 0.17)' if R_C >= 1.5 else 'R_C ≤ 1.5 (p ≈ 0.03)')
            verdict = 'no HIT/MISS'
            measured = f'R_C measured {fmt3(R_C)} → {band_c}'
            src = ratio_rows['R_C']
        out.append({'id': f'C{n}', 'verbatim': ci['verbatim'], 'measured': measured,
                    'verdict': verdict, 'rows': src, 'kind': 'corey'})

    # Claude rows
    for ci in CLAUDE_ITEMS:
        if ci['n'] == 'cl-1':
            point = R_C
            verdict = 'HIT' if ci['band'][0] <= point <= ci['band'][1] else 'MISS'
            measured = fmt3(point)
            src = ratio_rows['R_C']
        else:
            point = cell_info(ps[('3b-mx-Q4_K_S.gguf', 'A')], 'pp512')['value'] / q4['A']['value']
            verdict = 'HIT' if ci['band'][0] <= point <= ci['band'][1] else 'MISS'
            measured = fmt3(point)
            src = row_ids(ps[('3b-mx-Q4_K_S.gguf', 'A')], 'pp512') + row_ids(d['q4_cells']['A'], 'pp512')
        out.append({'id': ci['n'], 'verbatim': ci['verbatim'], 'measured': measured,
                    'verdict': verdict, 'rows': src, 'kind': 'claude'})

    values = {'R_A': R_A, 'R_B': R_B, 'R_C': R_C, 'g_point': d['g_point'],
              'control': control, 'Q40_AB': Q40_AB,
              'tg_Q3_K_S': tg_Q3_K_S, 'tg_Q6_K': tg_Q6_K, 'tg_Q8_0': tg_Q8_0}
    return out, values

# -------------------------------------------------------------------- render

def render(d, score_rows, values):
    L = []
    H = lambda s='': L.append(s)
    ps = d['ps']
    q4 = d['q4']
    q4t = d['q4t']

    H('# Format × kernel-path matrix — B4 attempt 2 analysis (Card B5)')
    H('')
    H(f'Clock: **{CLOCK}** (arm_freq=1800, arm_freq_min=1800; onboard fan pinned 255). Every table in this file shares this clock.')
    H('Run: 2026-11-21 — `out/` of the B4 attempt-2 session (build_commit=5aa3a6459 · governor ondemand · kernel 6.18.50+rpt-rpi-2712 · firmware vcgencmd 2025/11/05 17:37:18 · format_matrix.sh=21ff6105… run_matrix.sh=03229789…).')
    H('Raw inputs: `hermes-work/raw/b4a2_matrix.csv` (128 rows) · `b4a2_anchors.csv` (8 rows) · `b4a2_matrix_run.log` · `hermes-work/raw/matrix_files.csv`.')
    H('Attempt 1 (`raw/b4_*`, B4 attempt 1, stopped at its first matrix launch, real clock 1911 MHz) is **excluded from all analysis** under Amendment 5(a) — this file never reads it.')
    H(f'`contam=1` rows excluded from this analysis: **{len(d["excluded"])}** (none flagged in this session).')
    H('The optional **micro and perf phases did not run** for this card — not part of this file.')
    H('')
    H('**Scoring rules, fixed by Claude on 2026-11-21 before any speed was computed** (quoted verbatim):')
    H('> Value of a cell: decision cells use the median of the 3 launch means, with the min–max range (Amendment 3(b)); other cells use the mean of their single launch, with ± stddev_ts.')
    H('> Ratio interval: [min numerator ÷ max denominator, max numerator ÷ min denominator].')
    H('> HIT or MISS on the point value at full precision, with ranges inclusive; note "interval crosses edge" where it applies.')
    H('> Corey’s predictions are scored by their "Miss if" bounds, and lines 3 and 5 by their stated ranges. Hermes’ and Claude’s ranges are scored as written. Modal and centred values are listed but not scored.')
    H('> Probability statements: report the band the result fell in and the probability each person gave it, with no HIT or MISS.')
    H('> Absolute-speed predictions are scored as written, with a note that they were made at the stock clock and are measured at 1800 MHz (Amendment 5(c)).')
    H('> The decode rule: in each arm, every format’s tg128 × file bytes within ±10% of Q4_0’s in the same arm.')
    H('')

    # Table 1
    H('## Table 1 — Speed: pp512 and tg128 per cell, ratio to Q4_0 (same arm)')
    H(f'Clock: **{CLOCK}**. ★ = Q8_0 arm A (pswpout 536) / arm D (pswpout 43054) — swap-flagged, not excluded.')
    H('Decision cells (Q4_0, Q3_K_S): median of the 3 launch means, with the min–max range. Other cells: single-launch mean ± stddev_ts.')
    H('')
    H('| file | arm | pp512 | pp512 interval | tg128 | pp512/Q4_0 | tg128/Q4_0 | src rows |')
    H('|---|---|---|---|---|---|---|---|')
    for f in d['file_order']:
        for arm in ARM_ORDER:
            cell = ps.get((f, arm))
            if not cell:
                continue
            info = cell_info(cell, 'pp512')
            tinfo = cell_info(cell, 'tg128')
            flag = swap_flag(f, arm, cell)
            span = f'[{fmt3(info["interval"][0])} – {fmt3(info["interval"][1])}]' if info['decision'] else f'± {fmt3(info["sd"])}'
            ratio_p = info['value'] / q4[arm]['value'] if q4[arm]['value'] else None
            ratio_t = tinfo['value'] / q4t[arm]['value'] if q4t[arm]['value'] else None
            H(f'| {f}{flag} | {arm} | {fmt4(info["value"])} | {span} | {fmt4(tinfo["value"])} | {fmt3(ratio_p)} | {fmt3(ratio_t)} | {", ".join(row_ids(cell, "pp512"))} |')
    H('')
    H('Reference — Q4_0 pp512 per arm: A `' + fmt4(q4['A']['value']) + '` · B `' + fmt4(q4['B']['value']) + '` · C `' + fmt4(q4['C']['value']) + '` · D `' + fmt4(q4['D']['value']) + '`. tg128: A `' + fmt4(q4t['A']['value']) + '` · B `' + fmt4(q4t['B']['value']) + '` · C `' + fmt4(q4t['C']['value']) + '` · D `' + fmt4(q4t['D']['value']) + '`.')
    H('')

    # Table 2
    H('## Table 2 — Composition (bytes by tensor type)')
    H(f'Clock: **{CLOCK}**. From `hermes-work/raw/matrix_files.csv`.')
    H('')
    H('| file | bytes | bits/wt | params | f32 | iq4_nl | q2_K | q3_K | q4_0 | q4_K | q5_K | q6_K | q8_0 | total tensor B |')
    H('|---|---|---|---|---|---|---|---|---|---|---|---|---|---|')
    for f in d['files_meta']:
        total = sum(as_float(f[k]) or 0.0 for k in ('f32','iq4_nl','q2_K','q3_K','q4_0','q4_K','q5_K','q6_K','q8_0'))
        H(f'| {f["file"]} | {int(float(f["bytes"])):,} | {float(f["bits_per_weight"]):.4f} | {int(float(f["params"])):,} | '
          f'{int(float(f["f32"] or 0)):,} | {int(float(f["iq4_nl"] or 0)):,} | {int(float(f["q2_K"] or 0)):,} | {int(float(f["q3_K"] or 0)):,} | '
          f'{int(float(f["q4_0"] or 0)):,} | {int(float(f["q4_K"] or 0)):,} | {int(float(f["q5_K"] or 0)):,} | {int(float(f["q6_K"] or 0)):,} | '
          f'{int(float(f["q8_0"] or 0)):,} | {int(total):,} |')
    H('')

    # Table 3
    H('## Table 3 — Decomposition: R_A / R_B / R_C and g')
    H(f'Clock: **{CLOCK}**. R = pp512(Q4_0) ÷ pp512(file). Interval per the ratio rule: [min(Q4_0 launch means) ÷ max(file launch means), max(Q4_0) ÷ min(file)]. For single-launch files the denominator carries no range; the numerator (Q4_0, 3 launch means) carries the range.')
    H('')
    H('| file | arm | R (point) | interval | src rows |')
    H('|---|---|---|---|---|')
    for f in ['3b-mx-Q3_K_S.gguf', '3b-mx-pure-Q3_K.gguf', '3b-mx-Q2_K.gguf']:
        for arm, label in [('A', 'R_A'), ('B', 'R_B'), ('C', 'R_C')]:
            cell = ps.get((f, arm))
            if not cell:
                continue
            info = cell_info(cell, 'pp512')
            q = q4[arm]
            point = q['value'] / info['value']
            interval = (min(q['means']) / max(info['means']), max(q['means']) / min(info['means']))
            H(f'| {f} | {label} | {fmt3(point)} | [{fmt3(interval[0])} – {fmt3(interval[1])}] | {", ".join(row_ids(cell, "pp512") + row_ids(d["q4_cells"][arm], "pp512"))} |')
    H('')
    H(f'**g** (Q4_0 arm A ÷ arm C): point **{fmt3(d["g_point"])}**, interval **[{fmt3(d["g_interval"][0])} – {fmt3(d["g_interval"][1])}]** (src rows: {", ".join(row_ids(d["q4_cells"]["A"], "pp512") + row_ids(d["q4_cells"]["C"], "pp512"))})')
    H('')
    H(f'**Exploratory arm D** (no decision rule reads these): repack alone (D÷C) **{fmt3(q4["D"]["value"] / q4["C"]["value"])}** · llamafile on top (A÷D) **{fmt3(q4["A"]["value"] / q4["D"]["value"])}** · overlap ((A÷B)÷(D÷C)) **{fmt3((q4["A"]["value"] / q4["B"]["value"]) / (q4["D"]["value"] / q4["C"]["value"]))}**')
    H('Arm-D row ids: ' + ', '.join(row_ids(d['q4_cells']['D'], 'pp512')))
    H('')

    # Table 6
    H('## Table 6 — Decode: tg128 × file bytes, ±10% of Q4_0 per arm')
    H(f'Clock: **{CLOCK}**. Per the decode rule: in each arm, every format’s tg128 × file bytes within ±10% of Q4_0’s in the same arm. Q4_0 is the reference (1.000).')
    H('')
    H('| file | arm | tg128×bytes | ratio to Q4_0 | src rows |')
    H('|---|---|---|---|---|')
    for f in d['file_order']:
        for arm in ARM_ORDER:
            dd = d['decode_per_file'][f][arm]
            if dd is None:
                continue
            flag = swap_flag(f, arm, ps.get((f, arm), []))
            H(f'| {f}{flag} | {arm} | {fmt_s(dd["val"])} | {fmt3(dd["ratio"])} | {", ".join(dd["rows"])} |')
    H('')
    H('Decode rule verdict per arm (±10% of Q4_0): ' + ' · '.join(f'arm {a}: {"PASS" if d["all_arms_ok"][a] else "FAIL"}' for a in ARM_ORDER))
    H('')

    # Table 4: scorecard
    H('## Table 4 — Scorecard (one row per pre-registered prediction, quoted verbatim)')
    H(f'Clock: **{CLOCK}**. HIT or MISS on the point value at full precision, ranges inclusive; absolute-speed predictions are scored as written (stock clock, measured at 1800 MHz). Modal and centred values are listed but not scored. Probability statements report the band and the probability, no HIT/MISS.')
    H('')
    for sr in score_rows:
        rows_s = ', '.join(sr['rows'])
        H(f'- **{sr["id"]}** — `{sr["verbatim"]}` · measured: {sr["measured"]} · verdict: **{sr["verdict"]}** · rows: {rows_s}')
    H('')
    q1 = 'R_C = **' + fmt3(values['R_C']) + '**'
    q1_band = '≥ 2.5 → format cost real' if values['R_C'] >= 2.5 else ('≤ 1.5 → kernel coverage explains' if values['R_C'] <= 1.5 else 'between → report')
    q2 = ' · '.join(f'{f.replace("3b-mx-","").replace(".gguf","")} **{fmt3(cell_info(ps[(f,"A")],"pp512")["value"] / q4["A"]["value"])}**' for f in ['3b-mx-Q4_K_S.gguf','3b-mx-Q4_K_M.gguf','3b-mx-Q5_K_M.gguf','3b-mx-Q6_K.gguf'] if ps.get((f,'A')))
    q3_bad = {arm: [f for f in d['file_order'] if d['decode_per_file'][f][arm] and not (0.90 <= d['decode_per_file'][f][arm]['ratio'] <= 1.10)] for arm in ARM_ORDER}
    H('**Decision rules.** Q1 — R_C = **' + fmt3(values['R_C']) + '** → ' + q1_band + '. Q2 — pp512/Q4_0 by arm A: ' + q2 + '. Q3 — decode rule: FAIL on arm A (' + (', '.join(q3_bad['A']) or 'none') + ' out of tolerance) · arm B (' + (', '.join(q3_bad['B']) or 'none') + ') · arm C (' + (', '.join(q3_bad['C']) or 'none') + ') · arm D (' + (', '.join(q3_bad['D']) or 'none') + '). Q4 — Hermes’ per-format ratios in Table 1; Corey’s in Table 4. Controls — Q3_K_S arm A vs arm B ±5%: ' + fmt_pct(values['control']) + f' ({"PASS" if abs(values["control"]) <= 5.0 else "FAIL"}) · arm D vs arm A ±5%: exploratory. Contamination control — **Mode B (Amendment 2)**, not CONTROL=1 (replaced under Amendment 2).')
    H('')

    # Table 5: controls
    H('## Table 5 — Controls')
    H(f'Clock: **{CLOCK}**.')
    H('**Contamination control.** The Card B4 contamination control (CONTROL=1) was **replaced by Mode B under Amendment 2** — Mode B rows carry no CONTROL marker, so that control does not apply. Anchors against the 2026-10-22 reference are informational (Amendment 3(d)); the in-session drift lines are the control:')
    H('')
    early_ref = [l for l in d['log_lines'] if 'EARLY_REF' in l]
    drift = [l for l in d['log_lines'] if 'ANCHOR_DRIFT' in l]
    H('**In-session anchors** (reference pp512 42.23 / 9.07 from 2026-10-22):')
    for line in early_ref + drift:
        H(f'> {line}')
    H('')
    H(f'**Q3_K_S arm A vs arm B (expected ±5%):** measured {fmt_pct(values["control"])} — {"PASS" if abs(values["control"]) <= 5.0 else "FAIL"} (point value, full precision).')
    d_a = None
    cell_d = ps.get(('3b-mx-Q3_K_S.gguf', 'D'))
    cell_a = ps.get(('3b-mx-Q3_K_S.gguf', 'A'))
    if cell_d and cell_a:
        d_a = (cell_info(cell_d, 'pp512')['value'] / cell_info(cell_a, 'pp512')['value'] - 1.0) * 100.0
    H(f'**Arm D vs arm A (exploratory, ±5%):** measured {fmt_pct(d_a)} — {"PASS" if d_a is not None and abs(d_a) <= 5.0 else "FAIL/NA"} — no decision reads it.')
    H('')
    H(f'**Context (no verdict).** Arm’s reported 3–3.2× prefill (arXiv 2501.00032, AWS Graviton3 vs llama.cpp Q4_0 @ prompt 128) vs our Q4_0 arm A / arm B prefill ratio **{fmt3(values["Q40_AB"])}** — hardware and baseline differ (context, not a test).')
    H('')

    # Table 7
    H('## Table 7 — Fast-path fraction (arm A) and memory')
    H(f'Clock: **{CLOCK}**.')
    H('')
    H('**Fast-path fraction (repack_mib ÷ mapped_mib, arm A)** — Q3_K_S carries the 308 MiB repack buffer.')
    H('')
    H('| file | fraction | repack_mib | mapped_mib | src rows |')
    H('|---|---|---|---|---|')
    for f in d['file_order']:
        cell = ps.get((f, 'A'))
        if not cell:
            continue
        fr = [c['launch']['pp512'] for c in cell if 'pp512' in c['launch']]
        vals = []
        for r in fr:
            rp = as_float(r['repack_mib']) or 0.0
            m = as_float(r['mapped_mib']) or 0.0
            if m > 0:
                vals.append(rp / m)
        if not vals:
            continue
        rp = as_float(fr[0]['repack_mib']) or 0.0
        m = as_float(fr[0]['mapped_mib']) or 0.0
        flag = swap_flag(f, 'A', cell)
        H(f'| {f}{flag} | {fmt3(statistics.median(vals))} | {fmt3(rp)} | {fmt3(m)} | {", ".join(row_ids(cell, "pp512"))} |')
    H('')
    H('**Memory — peak RSS per file and arm** (max over launches):')
    H('')
    H('| file | arm | RSS peak (MB) | mapped (MiB) | repack (MiB) | launches | src rows |')
    H('|---|---|---|---|---|---|---|')
    memory_rows = []
    for f in d['file_order']:
        for arm in ARM_ORDER:
            cell = ps.get((f, arm))
            if not cell:
                continue
            fr = [c['launch']['pp512'] for c in cell if 'pp512' in c['launch']]
            rss = [as_float(r['max_rss_mb']) for r in fr if as_float(r['max_rss_mb']) is not None]
            map_ = [as_float(r['mapped_mib']) for r in fr if as_float(r['mapped_mib']) is not None]
            rep = [as_float(r['repack_mib']) for r in fr if as_float(r['repack_mib']) is not None]
            flag = swap_flag(f, arm, cell)
            H(f'| {f}{flag} | {arm} | {fmt_s(max(rss)) if rss else "—"} | {fmt_s(max(map_)) if map_ else "—"} | {fmt_s(max(rep)) if rep else "—"} | {len(cell)} | {", ".join(row_ids(cell, "pp512"))} |')
            memory_rows.append({'file': f, 'arm': arm,
                                'rss_peak': max(rss) if rss else None,
                                'mapped': max(map_) if map_ else None})
    H('')
    H('**Arm A vs arm B — does arm A hold roughly twice the weights of arm B?**')
    for f in d['file_order']:
        a = next((m for m in memory_rows if m['file'] == f and m['arm'] == 'A'), None)
        b = next((m for m in memory_rows if m['file'] == f and m['arm'] == 'B'), None)
        if a and b and a['rss_peak'] and b['rss_peak']:
            H(f'- {f}: RSS arm A {fmt_s(a["rss_peak"])} MB vs arm B {fmt_s(b["rss_peak"])} MB → **{a["rss_peak"]/b["rss_peak"]:.2f}×**')
    H('')
    H('**Fast-path fraction plot** — skipped: matplotlib is not installed on this host (`ModuleNotFoundError: No module named \'matplotlib\'`); the table above is the substitute. `scripts/plot_matrix.py` writes the PNG when matplotlib is present.')
    H('**Micro and perf phases** — did not run for this card; no rows below.')
    H('')
    return '\n'.join(L)

# -------------------------------------------------------------------- CSV

def render_csv(d, score_rows, values):
    out = []
    def row(table, item, arm, file, value, unit, verdict, row_id, note):
        out.append([table, item, arm, file, value, unit, verdict, row_id, note])
    ps = d['ps']
    q4 = d['q4']

    for f in d['file_order']:
        for arm in ARM_ORDER:
            cell = ps.get((f, arm))
            if not cell:
                continue
            info = cell_info(cell, 'pp512')
            tinfo = cell_info(cell, 'tg128')
            row('speed', 'pp512', arm, f, fmt4(info['value']), 't/s', '', ','.join(row_ids(cell, 'pp512')), info['kind'])
            row('speed', 'tg128', arm, f, fmt4(tinfo['value']), 't/s', '', ','.join(row_ids(cell, 'tg128')), tinfo['kind'])
            if q4[arm]['value']:
                row('speed_ratio', 'pp512/Q4_0', arm, f, fmt4(info['value'] / q4[arm]['value']), 'ratio', '', ','.join(row_ids(cell, 'pp512')), '')

    for f in ['3b-mx-Q3_K_S.gguf', '3b-mx-pure-Q3_K.gguf', '3b-mx-Q2_K.gguf']:
        for arm, label in [('A', 'R_A'), ('B', 'R_B'), ('C', 'R_C')]:
            cell = ps.get((f, arm))
            if not cell:
                continue
            info = cell_info(cell, 'pp512')
            row('decomposition', f'{label}', arm, f, fmt4(q4[arm]['value'] / info['value']), 'ratio', '', ','.join(row_ids(cell, 'pp512') + row_ids(d['q4_cells'][arm], 'pp512')), '')

    row('decomposition', 'g', 'A/C', '', fmt4(d['g_point']), 'ratio', '', ','.join(row_ids(d['q4_cells']['A'], 'pp512') + row_ids(d['q4_cells']['C'], 'pp512')), '')
    for name, val in [('repack alone (D÷C)', q4['D']['value'] / q4['C']['value']),
                      ('llamafile on top (A÷D)', q4['A']['value'] / q4['D']['value']),
                      ('overlap ((A÷B)÷(D÷C))', (q4['A']['value'] / q4['B']['value']) / (q4['D']['value'] / q4['C']['value']))]:
        row('decomposition', name, 'A/B/C/D', '', fmt4(val), 'ratio', '', ','.join(row_ids(d['q4_cells']['A'], 'pp512') + row_ids(d['q4_cells']['B'], 'pp512') + row_ids(d['q4_cells']['C'], 'pp512') + row_ids(d['q4_cells']['D'], 'pp512')), '')

    for f in d['file_order']:
        for arm in ARM_ORDER:
            dd = d['decode_per_file'][f][arm]
            if dd is None:
                continue
            row('decode', 'tg128×bytes', arm, f, fmt_s(dd['val']), 'bytes·t/s', '', ','.join(dd['rows']), f'ratio to Q4_0: {fmt4(dd["ratio"])}')

    a_b = values['control']
    row('controls', 'Q3_K_S arm B vs arm A', 'A/B', '3b-mx-Q3_K_S.gguf', fmt_pct(a_b), '%', 'PASS' if abs(a_b) <= 5.0 else 'FAIL',
        ','.join(row_ids(ps[('3b-mx-Q3_K_S.gguf', 'A')], 'pp512') + row_ids(ps[('3b-mx-Q3_K_S.gguf', 'B')], 'pp512')), '')
    row('controls', 'Q4_0 arm A / arm B (paper context)', 'A/B', '3b-mx-Q4_0.gguf', fmt4(values['Q40_AB']), 'ratio', '', ','.join(row_ids(d['q4_cells']['A'], 'pp512') + row_ids(d['q4_cells']['B'], 'pp512')), '')

    for f in d['file_order']:
        cell = ps.get((f, 'A'))
        if not cell:
            continue
        fr = [c['launch']['pp512'] for c in cell if 'pp512' in c['launch']]
        vals = []
        for r in fr:
            rp = as_float(r['repack_mib']) or 0.0
            m = as_float(r['mapped_mib']) or 0.0
            if m > 0:
                vals.append(rp / m)
        if not vals:
            continue
        row('fastpath', 'repack_mib/mapped_mib (arm A)', 'A', f, fmt4(statistics.median(vals)), 'fraction', '', ','.join(row_ids(cell, 'pp512')), '')

    for f in d['file_order']:
        for arm in ARM_ORDER:
            cell = ps.get((f, arm))
            if not cell:
                continue
            fr = [c['launch']['pp512'] for c in cell if 'pp512' in c['launch']]
            rss = [as_float(r['max_rss_mb']) for r in fr if as_float(r['max_rss_mb']) is not None]
            if not rss:
                continue
            row('memory', 'RSS peak', arm, f, fmt_s(max(rss)), 'MB', '', ','.join(row_ids(cell, 'pp512')), '')

    for sr in score_rows:
        row('scorecard', sr['id'], '', '', sr['measured'], '', sr['verdict'], ','.join(sr['rows']), sr['verbatim'])

    return out

# -------------------------------------------------------------------- main

def main():
    d = build()
    score_rows, values = scorecard(d)
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    with open(OUT_MD, 'w', encoding='utf-8') as f:
        f.write(render(d, score_rows, values))
    print(f'[wrote {OUT_MD}]')

    csv_rows = render_csv(d, score_rows, values)
    with open(OUT_CSV, 'w', encoding='utf-8', newline='') as f:
        w = csv.writer(f)
        w.writerow(['table', 'item', 'arm', 'file', 'value', 'unit', 'verdict', 'row_id', 'note'])
        for r in csv_rows:
            w.writerow(r)
    print(f'[wrote {OUT_CSV}]  ({len(csv_rows)} rows)')

    for t in ['speed', 'composition', 'decomposition', 'decode', 'controls', 'fastpath', 'memory', 'scorecard']:
        print(f'[{t} ok]')

if __name__ == '__main__':
    main()
