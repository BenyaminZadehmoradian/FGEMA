#!/usr/bin/env python3
"""Compare FGEMA's per-read results with GEMA's own output.

usage: check_results.py EXPECTED READID_RESULTS

EXPECTED lines are "read_id true false low high" as GEMA produced them; a read
GEMA did not map has "-" for low and high, so only its true/false flags count.
READID_RESULTS is the testbench's ReadId_Results_*.txt (one line per read, in
finish order). Exits 0 only if every read is present and agrees.
"""
import re
import sys

exp = {}
for line in open(sys.argv[1]):
    rid, t, f, lo, hi = line.split()
    exp[int(rid)] = (int(t), int(f), lo, hi)

got = {}
pat = re.compile(r"\s*(\d+)\s+Low = (\d+)\s+High = (\d+)\s+False = (\d+)\s+True = (\d+)")
for line in open(sys.argv[2]):
    m = pat.match(line)
    if m:
        rid, lo, hi, f, t = m.groups()
        got[int(rid)] = (int(t), int(f), lo, hi)

bad = []
for rid, (t, f, lo, hi) in sorted(exp.items()):
    g = got.get(rid)
    if g is None or g[:2] != (t, f) or (t == 1 and g[2:] != (lo, hi)):
        bad.append(rid)

mapped = sum(e[0] for e in exp.values())
print("reads %d, results %d, mapped %d, unmapped %d, mismatches %d"
      % (len(exp), len(got), mapped, len(exp) - mapped, len(bad)))
if bad or len(got) != len(exp):
    print("FAIL: first mismatching read ids: %s" % bad[:10])
    sys.exit(1)
print("PASS: every read agrees with GEMA")
