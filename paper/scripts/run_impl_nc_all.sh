#!/usr/bin/env bash
# run_impl_nc_all.sh -- core-count sweep for the paper (study FGEMA, WORK-PAPER-01):
# NC = 1..8, MAP seeds 1..8 (the paper reports the highest Fmax per NC), through the project flow (xtcl impl_run.tcl), built as the
# GitHub package (6e4cdfc): top mc_pins, package UCF without its AREA_GROUPs, the
# package's four mc_top defaults (POOLLOOKAHEAD, POOLHOLDFIX, PIPEFEED, RELFIN = 1),
# MCGEMA_NO_DEBUG_PORTS, -keep_hierarchy soft. Run it in a normal terminal (it needs the
# ISE license server lic.elis.UGent.be). 6 builds at a time; about 13-15 hours for 64 builds.
# SEEDS="1 2 3 4" or P=4 override the defaults.
#   bash hardware/.work/paper-runs/run_impl_nc_all.sh
set -u
R=/home/benyamin/Desktop/MCGEMMA
X=$R/hardware/toolchains/ise14_7/tcl/xtcl
E=$R/hardware/evidence/artifacts-WORK-PAPER-01/impl_nc2
UCF=$R/hardware/evidence/artifacts-WORK-PAPER-01/impl_nc/mc_pins_nc.ucf
mkdir -p "$E"
# license check first: one quick socket test
"$X" $R/hardware/.work/FGEMA/nettest.tcl | grep -q "NETTEST OK" || { echo "license server not reachable -- stop"; exit 1; }
one() {
  local n=$1 s=$2 out=$E/nc${n}_s${s}
  [ -f "$out/impl_metrics.json" ] && { echo "nc$n s$s already done"; return; }
  rm -rf "$out"
  cd $R/hardware/toolchains/ise14_7/tcl && "$X" impl_run.tcl --out "$out" --top mc_pins --nc "$n" --seed "$s" \
     --ucf "$UCF" --define MCGEMA_NO_DEBUG_PORTS --keephier --generic POOL=1 \
     --tree-param POOLLOOKAHEAD=1 --tree-param POOLHOLDFIX=1 --tree-param PIPEFEED=1 --tree-param RELFIN=1 \
     --gc-scratch > "$E/nc${n}_s${s}.log" 2>&1
  echo "nc$n s$s: $(grep -m1 -oE '"max_freq_mhz": *[0-9.]+' "$out/impl_metrics.json" 2>/dev/null || echo FAIL)"
}
export -f one; export R X E UCF
for s in ${SEEDS:-1 2 3 4 5 6 7 8}; do for n in 8 7 6 5 4 3 2 1; do echo "$n $s"; done; done | xargs -P ${P:-6} -L 1 bash -c 'one $0 $1'
echo "done: results in $E"
