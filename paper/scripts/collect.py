#!/usr/bin/env python3
"""collect.py -- table of GEMA vs FGEMA (GitHub package) for every paper point.

GEMA   : the project's oracle run (GEMA's own testbench, gema-singlecore), from
         evidence/artifacts-WORK-PAPER-01/sweep/L<L>_e<E>/point.json and its result file.
FGEMA  : runs/L<L>_e<E>/ from run_pkg_point.sh (package commit 6e4cdfc).
Per read: found/not-found must agree for every read, Low/High for every found read
(GEMA leaves Low/High undefined for a read it does not find).
Writes results.json and prints a table.
"""
import json
import os
import re

HERE = os.path.dirname(os.path.abspath(__file__))
SWEEP0 = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/sweep'
SWEEPFIX = '/home/benyamin/Desktop/MCGEMMA/hardware/evidence/artifacts-WORK-PAPER-01/sweep_fix'
PAT = re.compile(r'\s*(?:(\d+)\s+)?Low = (\d+)\s+High = (\d+)\s+False = (\d+)\s+True = (\d+)')


def parse(path, with_id):
    out = {}
    n = 0
    for line in open(path):
        m = PAT.match(line)
        if not m:
            continue
        rid = int(m.group(1)) if with_id else n
        n += 1
        out[rid] = (int(m.group(5)), int(m.group(4)), int(m.group(2)), int(m.group(3)))
    return out


points = [(L, e) for L in (21, 32, 42, 95, 250, 756, 1024) for e in (2, 10, 50)] + \
         [(L, e) for L in (36, 100, 101, 105, 151, 168) for e in (2, 50)]
rows = []
for L, E in points:
    r = dict(L=L, E=E)
    SWEEP = SWEEPFIX if os.path.exists(os.path.join(SWEEPFIX, 'L%d_e%d' % (L, E), 'point.json')) else SWEEP0
    pj = os.path.join(SWEEP, 'L%d_e%d' % (L, E), 'point.json')
    try:
        d = json.load(open(pj))
    except Exception:
        d = None
    if d:
        o = d['runs'].get('oracle', {})
        r['gema_cycles'] = o.get('clocks')
        r['gema_cycles_source'] = o.get('clocks_source')
        r['harness_fgema_cycles'] = d['runs'].get('candidate', {}).get('clocks')
    gfile = os.path.join(SWEEP, 'L%d_e%d' % (L, E), 'oracle', 'GenomePosition_Results_%d_500_LISA_%d.txt' % (L, E))
    run = os.path.join(HERE, 'runs', 'L%d_e%d' % (L, E))
    cf = os.path.join(run, 'cycles.txt')
    if os.path.exists(cf) and open(cf).read().strip():
        r['fgema_cycles'] = int(open(cf).read())
    ffile = os.path.join(run, 'ReadId_Results_%d_500_LISA_%d.txt' % (L, E))
    if os.path.exists(gfile) and os.path.exists(ffile):
        g = parse(gfile, False)
        f = parse(ffile, True)
        bad = [i for i, (t, fa, lo, hi) in g.items()
               if i not in f or f[i][:2] != (t, fa) or (t == 1 and f[i][2:] != (lo, hi))]
        r['reads'] = len(g)
        r['fgema_results'] = len(f)
        r['mapped'] = sum(v[0] for v in g.values())
        r['mismatches'] = len(bad) + (len(g) != 500) + (len(f) != 500)
    if r.get('gema_cycles') and r.get('fgema_cycles'):
        r['speedup_cycles'] = r['gema_cycles'] / r['fgema_cycles']
        r['gema_cpnt'] = r['gema_cycles'] / (500.0 * L)
        r['fgema_cpnt'] = r['fgema_cycles'] / (500.0 * L)
    rows.append(r)

json.dump(rows, open(os.path.join(HERE, 'results.json'), 'w'), indent=1)
fmt = '%5s %3s %9s %9s %9s %7s %7s %7s %5s %5s'
print(fmt % ('L', 'E', 'GEMA', 'FGEMA', 'harness', 'spd', 'G/nt', 'F/nt', 'map', 'mism'))
for r in rows:
    g = lambda k, f='%s': (f % r[k]) if r.get(k) is not None else '-'
    print(fmt % (r['L'], r['E'], g('gema_cycles'), g('fgema_cycles'), g('harness_fgema_cycles'),
                 g('speedup_cycles', '%.3f'), g('gema_cpnt', '%.3f'), g('fgema_cpnt', '%.3f'),
                 g('mapped'), g('mismatches')))
