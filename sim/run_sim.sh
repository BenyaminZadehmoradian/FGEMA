#!/usr/bin/env bash
# run_sim.sh -- behavioural simulation of FGEMA (NC = 4) with ISim, ISE 14.7.
#
#   ./sim/run_sim.sh            mc_top with its debug outputs (the default build)
#   ./sim/run_sim.sh nodebug    mc_top compiled with MCGEMA_NO_DEBUG_PORTS, the
#                               same RTL that impl/build.sh implements
#
# Input: L = 1024, 2% errors, 500 reads (data/, unpacked on first use).
# The testbench prints "ALL PASS (500 results, <clocks> clocks)" once every read
# has a result; sim/check_results.py then compares each read with GEMA's own
# output (sim/expected_L1024_500_2.txt). Output goes to run_<variant>/.
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
VARIANT=${1:-debug}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
case "$VARIANT" in
    debug)   DEF="" ;;
    nodebug) DEF="-d MCGEMA_NO_DEBUG_PORTS" ;;
    *) echo "usage: $0 [debug|nodebug]" >&2; exit 2 ;;
esac
[ -f "$ROOT/data/unpacked/SRAM_10M.txt" ] || "$ROOT/data/unpack.sh"

. "$ROOT/sim/gcc14.sh"     # GCC >= 14: see that file

RUN=$ROOT/run_$VARIANT
rm -rf "$RUN" && mkdir -p "$RUN" && cd "$RUN"
ln -s "$ROOT"/data/unpacked/* .     # memory images and reads, opened by name
ln -s "$ROOT"/sim/ip/*.mif .        # ROM contents of the layer IP cores

bash -c "source $ISE >/dev/null && \
  fuse -intstyle ise $DEF -prj ../sim/fgema.prj -L xilinxcorelib_ver -L unisims_ver \
       -o fgema_sim.exe work.tb_fgema > fuse.log 2>&1 && \
  ./fgema_sim.exe -tclbatch ../sim/isim_run.tcl > sim.out 2>&1"

grep "ALL PASS" sim.out
python3 "$ROOT/sim/check_results.py" "$ROOT/sim/expected_L1024_500_2.txt" ReadId_Results_1024_500_LISA_2.txt
