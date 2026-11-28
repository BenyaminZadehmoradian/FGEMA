#!/usr/bin/env bash
# run_relfin.sh -- unit check of the layer-release fix (RELFIN, MC_Top) on MC_LayerArbiter.
#
#   ./sim/unit/run_relfin.sh
#
# A core that leaves a layer through a range violation sends no ip_end, so the layer
# arbiter never sees a release from that pass. With RELFIN=1 MC_Top also releases on the
# core's Finish. The system test never produces a range violation, so this bench drives
# the arbiter directly: core 0 takes the layer and never releases it, core 1 waits, then
# core 2 (holding nothing) and core 0 finish. Expected:
#   RELFIN=1 -> "RELFIN UNIT PASS"              (the layer goes to core 1)
#   RELFIN=0 -> one FAIL line on the hand-over  (the old behaviour: core 1 waits forever)
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
. "$ROOT/sim/gcc14.sh"     # GCC >= 14: see that file
RUN=$ROOT/run_unit_relfin
rm -rf "$RUN" && mkdir -p "$RUN" && cd "$RUN"
printf 'verilog work "%s"\nverilog work "%s"\nverilog work "%s"\n' \
    "$ROOT/rtl/MC_Queue.v" "$ROOT/rtl/MC_LayerArbiter.v" "$ROOT/sim/unit/tb_relfin.v" > relfin.prj
printf 'run all\nquit\n' > run.tcl
for v in 1 0; do
    echo "== RELFIN=$v"
    bash -c "source $ISE >/dev/null && \
      fuse -intstyle ise -prj relfin.prj -generic_top RELFIN=$v -o relfin$v.exe work.tb_relfin > fuse$v.log 2>&1 && \
      ./relfin$v.exe -tclbatch run.tcl" | grep -E "RELFIN UNIT|FAIL"
done
