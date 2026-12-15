#!/usr/bin/env python3
"""make_data.py -- data files (data/*.csv) and table bodies (tables/*.tex) of the FGEMA paper.

Inputs (produced by scripts/run_pkg_point.sh on the GitHub package, commit 6e4cdfc,
and by the project's ISE flow for GEMA):
  RUNS/L<L>_e<E>/                      FGEMA, four cores (cycles.txt, ReadId_Results_*)
  RUNS/L<L>_e2_nc<N>_mon/ (N != 4), RUNS/L<L>_e2_mon/ (N = 4)   core-count sweep + channel monitor
  RUNS/L<L>_e2_pool0_mon/              the same with POOL=0
  SWEEP*/L<L>_e<E>/point.json + oracle/ GEMA (GEMA's own testbench, gema-singlecore)
  GEMA_LONG/L<L>_e<E>/                 GEMA for 1071-4116 nt (sim_run.tcl --closure oracle-gs;
                                       clocks from the stop time, as for the sweep points)
Everything is recomputed from these files; nothing is typed by hand except the values
quoted from other papers (marked in the table files) and the per-seed frequencies below,
read from the timing reports listed next to them.
"""
import csv
import glob
import json
import os
import re
import statistics

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RUNS = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/fgema_pkg/runs'   # study FGEMA, WORK-PAPER-01
SWEEPS = ['/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/sweep_fix',
          '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/sweep']
GEMA_LONG = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/gema_long'
GEMA_V2 = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/gema_v2'
# read sets for which GEMA's paper used the alternative file InexactReads_L_500_SRAM_E_V2.txt
# (with it, GEMA's own testbench reproduces the printed values; the plain file does not)
V2 = {(756, 2), (756, 10), (756, 50), (100, 2), (100, 50)}
T_NS = 10.0                       # 100 MHz, the reported build
READS = 500
# post-PAR Fmax (MHz) per MAP seed. The core-count sweep of the package build (study FGEMA,
# WORK-PAPER-01, hardware/.work/paper-runs/run_impl_nc_all.sh) is read from IMPL_NC/nc<N>_s<S>/
# impl_metrics.json when it exists; until then the earlier pinned builds are used:
# hardware/evidence/artifacts-WORK-PINS-01/impl/g1p_n3_s*, g1p_n4_s*, g1p_s* (NC=6), seeds 1..4.
IMPL_NC = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/impl_nc2'
FMAX_OLD = {3: {1: 92.251, 2: 100.040, 3: 94.233, 4: 90.449},
            4: {1: 99.010, 2: 98.619, 3: 100.000, 4: 98.892},
            6: {1: 90.179, 2: 91.920, 3: 84.660, 4: 95.611}}


def fmax_seeds(n):
    """{seed: Fmax} for n cores: the WORK-PAPER-01 sweep if any build of it exists, else FMAX_OLD."""
    out = {}
    for d in glob.glob(os.path.join(IMPL_NC, 'nc%d_s*' % n)):
        try:
            f = json.load(open(os.path.join(d, 'impl_metrics.json')))['timing']['max_freq_mhz']
        except Exception:
            continue
        if f:
            out[int(d.rsplit('_s', 1)[1])] = float(f)
    return out or FMAX_OLD.get(n, {})


PAT = re.compile(r'\s*(?:(\d+)\s+)?Low = (\d+)\s+High = (\d+)\s+False = (\d+)\s+True = (\d+)')


def parse(path, with_id):
    out, n = {}, 0
    for line in open(path):
        m = PAT.match(line)
        if m:
            rid = int(m.group(1)) if with_id else n
            n += 1
            out[rid] = (int(m.group(5)), int(m.group(4)), int(m.group(2)), int(m.group(3)))
    return out


def sweep_dir(L, E):
    for s in SWEEPS:
        d = os.path.join(s, 'L%d_e%d' % (L, E))
        try:
            json.load(open(os.path.join(d, 'point.json')))
            return d
        except Exception:
            pass
    return None


def gema_run(L, E):
    """GEMA clocks (whole batch from t = 0) and its result file for one read set."""
    d = None if (L, E) in V2 else sweep_dir(L, E)
    if d:
        pj = json.load(open(os.path.join(d, 'point.json')))
        return pj['runs']['oracle']['clocks'], os.path.join(
            d, 'oracle', 'GenomePosition_Results_%d_500_LISA_%d.txt' % (L, E))
    d = os.path.join(GEMA_V2 if (L, E) in V2 else GEMA_LONG, 'L%d_e%d' % (L, E))
    m = re.findall(r'Stopped at time : (\d+) (ns|us|ms)', open(os.path.join(d, 'isim.log'), errors='replace').read())
    v, u = m[-1]
    ns = int(v) * {'ns': 1, 'us': 1000, 'ms': 1000000}[u]
    return int(ns / T_NS) + 1, os.path.join(d, 'GenomePosition_Results_%d_500_LISA_%d.txt' % (L, E))


def cycles(run):
    try:
        return int(open(os.path.join(run, 'cycles.txt')).read())
    except Exception:
        return None


def mon(run):
    try:
        line = open(os.path.join(run, 'mon.txt')).read()
    except Exception:
        return None
    m = re.search(r'clocks=(\d+) strobes=([\d,]+) busy=([\d,]+)', line)
    return int(m.group(1)), [int(x) for x in m.group(2).split(',')], [int(x) for x in m.group(3).split(',')]


# ---------------------------------------------------------------- main points
MAIN = [(L, e) for L in (21, 32, 42, 95, 250, 756, 1024, 1071, 2048, 4096, 4116) for e in (2, 10, 50)]
COMP = [(L, e) for L in (36, 100, 101, 105, 151, 168) for e in (2, 50)]
rows = []
for L, E in MAIN + COMP:
    g_cyc, g_file = gema_run(L, E)
    run = os.path.join(RUNS, 'L%d_e%d%s' % (L, E, '_V2' if (L, E) in V2 else ''))
    f_cyc = cycles(run)
    g = parse(g_file, False)
    f = parse(os.path.join(run, 'ReadId_Results_%d_500_LISA_%d.txt' % (L, E)), True)
    bad = [i for i, (t, fa, lo, hi) in g.items()
           if i not in f or f[i][:2] != (t, fa) or (t == 1 and f[i][2:] != (lo, hi))]
    nt = READS * L
    rows.append(dict(L=L, E=E, gema_cycles=g_cyc, fgema_cycles=f_cyc,
                     gema_cpnt=g_cyc / nt, fgema_cpnt=f_cyc / nt, speedup=g_cyc / f_cyc,
                     gema_mbps=nt / (g_cyc * T_NS) * 1e3, fgema_mbps=nt / (f_cyc * T_NS) * 1e3,
                     gema_mapped=sum(v[0] for v in g.values()), fgema_mapped=sum(v[0] for v in f.values()),
                     results=len(f), mismatches=len(bad), mismatch_reads=';'.join(map(str, bad))))

os.makedirs(os.path.join(ROOT, 'data'), exist_ok=True)
os.makedirs(os.path.join(ROOT, 'tables'), exist_ok=True)
with open(os.path.join(ROOT, 'data', 'points.csv'), 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(rows[0].keys()))
    w.writeheader()
    for r in rows:
        w.writerow({k: ('%.4f' % v if isinstance(v, float) else v) for k, v in r.items()})
by = {(r['L'], r['E']): r for r in rows}

# per-error series for the plots (L on x)
for E in (2, 10, 50):
    with open(os.path.join(ROOT, 'data', 'speedup_e%d.csv' % E), 'w') as fh:
        fh.write('L speedup gema_mbps fgema_mbps\n')
        for L in sorted({L for L, _ in MAIN}):
            r = by[(L, E)]
            fh.write('%d %.4f %.3f %.3f\n' % (L, r['speedup'], r['gema_mbps'], r['fgema_mbps']))

# ---------------------------------------------------------------- core-count sweep
nc_rows = []
for L in (21, 250, 1024):
    for N in range(1, 9):
        run = os.path.join(RUNS, 'L%d_e2%s_mon' % (L, '' if N == 4 else '_nc%d' % N))
        m = mon(run)
        if not m:
            continue
        clk, s, b = m
        g_cyc = by[(L, 2)]['gema_cycles']
        fs = fmax_seeds(N)
        fm = list(fs.values())
        nc_rows.append(dict(L=L, NC=N, cycles=clk, speedup=g_cyc / clk,
                            ch1_busy=b[0] / clk, ch2_busy=b[1] / clk, busy_max=max(b[0], b[1]) / clk,
                            dram_requests=s[0] + s[1], iit_requests=s[2] + s[3],
                            fmax_seeds=len(fm),
                            fmax_best=max(fm) if fm else None,
                            fmax_best_seed=max(fs, key=fs.get) if fs else None,
                            time_us_best=clk / max(fm) if fm else None))
with open(os.path.join(ROOT, 'data', 'ncsweep.csv'), 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(nc_rows[0].keys()))
    w.writeheader()
    for r in nc_rows:
        w.writerow({k: ('' if v is None else ('%.4f' % v if isinstance(v, float) else v)) for k, v in r.items()})
for L in (21, 250, 1024):
    with open(os.path.join(ROOT, 'data', 'nc_L%d.csv' % L), 'w') as fh:
        fh.write('NC cycles speedup busy\n')
        for r in nc_rows:
            if r['L'] == L:
                fh.write('%d %d %.4f %.4f\n' % (r['NC'], r['cycles'], r['speedup'], r['busy_max']))

# ---------------------------------------------------------------- channel pool on/off
pool = []
for L in (21, 250, 1024):
    on = mon(os.path.join(RUNS, 'L%d_e2_mon' % L))
    off = mon(os.path.join(RUNS, 'L%d_e2_pool0_mon' % L))
    if on and off:
        pool.append(dict(L=L, req_off=off[1][0] + off[1][1], req_on=on[1][0] + on[1][1],
                         cyc_off=off[0], cyc_on=on[0]))
with open(os.path.join(ROOT, 'data', 'pool.csv'), 'w', newline='') as fh:
    w = csv.DictWriter(fh, fieldnames=list(pool[0].keys()))
    w.writeheader()
    w.writerows(pool)

# ---------------------------------------------------------------- tables
def f3(x):
    return '%.3f' % x


# Table: average clock cycles per NT (layout of GEMA+ Table 3: rotated group labels)
LS = (21, 32, 42, 95, 250, 756, 1024, 1071, 2048, 4096, 4116)
ROT = '\\multirow{3}{*}{\\rotatebox[origin=c]{90}{\\scriptsize\\textbf{\\shortstack{%s}}}}'
t = []
# look of the MCGEMA TRETS Table 2: GEMA first, bold labels, thick group/label lines
for key, name in (('gema_cpnt', 'GEMA \\cite{sharei2024gema}$^{*}$'), ('fgema_cpnt', 'MCGEMA\\\\(4 cores)')):
    for k, E in enumerate((2, 10, 50)):
        lead = (ROT % name) + ' & ' + (ROT % 'Error\\\\Percentage') if k == 0 else ' & '
        t.append('%s & \\textbf{%d\\%%} & %s \\\\ %s' % (lead, E, ' & '.join(f3(by[(L, E)][key]) for L in LS),
                                         '\\Xcline{3-3}{1.3pt}\\cline{4-14}' if k < 2 else '\\Xhline{1.3pt}'))
# revision: the submitted three-core rows stay, struck out (values of the submitted Table 2),
# between GEMA and the new rows; the new rows are marked \new
OLD = {2: [2.798, 3.472, 1.965, 1.465, 0.547, 0.358, 0.340],
       10: [2.794, 3.478, 1.930, 1.458, 0.536, 0.348, 0.330],
       50: [2.748, 3.423, 1.839, 1.402, 0.486, 0.298, 0.282]}
oldt = []
for k, E in enumerate((2, 10, 50)):
    lead = (ROT % '\\old{MCGEMA}\\\\\\old{(3 cores)}') + ' & ' + (ROT % 'Error\\\\Percentage') if k == 0 else ' & '
    vals = ['\\old{%s}' % f3(v) for v in OLD[E]] + ['--'] * (len(LS) - len(OLD[E]))
    oldt.append('%s & \\old{\\textbf{%d\\%%}} & %s \\\\ %s' % (lead, E, ' & '.join(vals),
                '\\Xcline{3-3}{1.3pt}\\cline{4-14}' if k < 2 else '\\Xhline{1.3pt}'))
open(os.path.join(ROOT, 'tables', 'tab_cpnt_rows.tex'), 'w').write('\n'.join(t) + '\n')   # clean version
t = t[:3] + oldt + [re.sub(r'(?<=& )([0-9.]+)(?= )', lambda mm: '\\new{%s}' % mm.group(1), x) for x in t[3:]]
open(os.path.join(ROOT, 'tables', 'tab_cpnt_rows_rev.tex'), 'w').write('\n'.join(t) + '\n')   # marked version

# Table: speedup per length and error (rotated error label, as above)
t = []
for k, E in enumerate((2, 10, 50)):
    lead = (ROT % 'Error\\\\Percentage') if k == 0 else ''
    t.append('%s & %d\\%% & %s \\\\ %s' % (lead, E, ' & '.join('%.2f' % by[(L, E)]['speedup'] for L in LS),
                                     '\\cline{2-13}' if k < 2 else '\\hline'))
avg = [statistics.mean(by[(L, E)]['speedup'] for E in (2, 10, 50)) for L in LS]
t.append('\\multicolumn{2}{l|}{Average} & %s \\\\' % ' & '.join('%.2f' % a for a in avg))
open(os.path.join(ROOT, 'tables', 'tab_speedup_rows.tex'), 'w').write('\n'.join(t) + '\n')

# Table: core-count sweep (L=1024 and L=21, 2% error)
t = []
for N in range(1, 9):
    r1 = [r for r in nc_rows if r['L'] == 1024 and r['NC'] == N][0]
    r2 = [r for r in nc_rows if r['L'] == 21 and r['NC'] == N][0]
    r3 = [r for r in nc_rows if r['L'] == 250 and r['NC'] == N][0]
    fm = ('%.1f' % r1['fmax_best']) if r1['fmax_best'] else '--'
    tm = ('%.0f' % r1['time_us_best']) if r1['time_us_best'] else '--'
    t.append('%d & %s & %.2f & %.0f\\%% & %s & %.2f & %.0f\\%% & %s & %.2f & %.0f\\%% & %s & %s \\\\' % (
        N, '{:,}'.format(r2['cycles']), r2['speedup'], 100 * r2['busy_max'],
        '{:,}'.format(r3['cycles']), r3['speedup'], 100 * r3['busy_max'],
        '{:,}'.format(r1['cycles']), r1['speedup'], 100 * r1['busy_max'], fm, tm))
open(os.path.join(ROOT, 'tables', 'tab_nc_rows.tex'), 'w').write('\n'.join(t) + '\n')

# summary numbers used in the text (one file, \newcommand per number)
s21 = statistics.mean(by[(21, E)]['speedup'] for E in (2, 10, 50))
s1024 = statistics.mean(by[(1024, E)]['speedup'] for E in (2, 10, 50))
allspd = [r['speedup'] for r in rows]
mism = sum(r['mismatches'] for r in rows)
cmds = {
    'SpdTwentyOne': '%.2f' % s21, 'SpdTenTwentyFour': '%.2f' % s1024,
    'SpdFourOneOneSix': '%.2f' % statistics.mean(by[(4116, E)]['speedup'] for E in (2, 10, 50)),
    'NumMainSets': str(len(MAIN)),
    'SpdMin': '%.2f' % min(allspd), 'SpdMax': '%.2f' % max(allspd),
    'SpdMeanMain': '%.2f' % statistics.mean(by[k]['speedup'] for k in MAIN),
    'NumPoints': str(len(rows)), 'NumReadsTotal': '{:,}'.format(READS * len(rows)),
    'NumMismatch': str(mism),
    'CycOneCoreTwentyOne': '{:,}'.format([r for r in nc_rows if r['L'] == 21 and r['NC'] == 1][0]['cycles']),
    'CycOneCoreTenTwentyFour': '{:,}'.format([r for r in nc_rows if r['L'] == 1024 and r['NC'] == 1][0]['cycles']),
    'BusyEightTenTwentyFour': '%.0f' % (100 * [r for r in nc_rows if r['L'] == 1024 and r['NC'] == 8][0]['busy_max']),
    **{'FmaxBest' + w: ('%.1f' % r['fmax_best']) for w, n in (('One', 1), ('Two', 2), ('Three', 3), ('Four', 4), ('Five', 5), ('Six', 6), ('Seven', 7), ('Eight', 8))
       for r in nc_rows if r['L'] == 1024 and r['NC'] == n and r['fmax_best']},
    **{'TimeBest' + w: ('%.0f' % r['time_us_best']) for w, n in (('One', 1), ('Two', 2), ('Three', 3), ('Four', 4), ('Five', 5), ('Six', 6), ('Seven', 7), ('Eight', 8))
       for r in nc_rows if r['L'] == 1024 and r['NC'] == n and r['time_us_best']},
    'FmaxSeeds': str(max(r['fmax_seeds'] for r in nc_rows)),
    'BusyEightTwentyOne': '%.0f' % (100 * [r for r in nc_rows if r['L'] == 21 and r['NC'] == 8][0]['busy_max']),
}
with open(os.path.join(ROOT, 'tables', 'numbers.tex'), 'w') as fh:
    fh.write('%% generated by scripts/make_data.py -- do not edit\n')
    for k, v in cmds.items():
        fh.write('\\newcommand{\\%s}{%s}\n' % (k, v))
print('points', len(rows), 'mismatches', mism, [(r['L'], r['E'], r['mismatch_reads']) for r in rows if r['mismatches']])
print('speedup range %.2f-%.2f, mean(main) %s, L21 %.2f, L1024 %.2f' % (min(allspd), max(allspd), cmds['SpdMeanMain'], s21, s1024))

# ---------------------------------------------------------------- comparison table rows (ours)
RL = (36, 42, 95, 100, 101, 105, 151, 168, 756, 1071, 4116)
with open(os.path.join(ROOT, 'tables', 'tab_sota_ours.tex'), 'w') as fh:
    fh.write('%% generated by scripts/make_data.py -- throughput at 100 MHz, 500 reads per set\n')
    for key, name in (('fgema_mbps', 'NEWMC'), ('gema_mbps', 'GEMAMEAS')):
        for E in (2, 50):
            fh.write('\\newcommand{\\%s%s}{%s}\n' % (name, 'Two' if E == 2 else 'Fifty',
                     ' & '.join('\\new{%.2f}' % by[(L, E)][key] for L in RL)))
