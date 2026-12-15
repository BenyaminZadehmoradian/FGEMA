#!/usr/bin/env bash
# build.sh -- implementation of FGEMA (NC = 4, POOL = 2) on xc7k410t-3-fbg900, ISE 14.7.
#
#   ./impl/build.sh [SEED] [PERIOD_NS]
#     SEED       MAP placement seed (cost table), 1..100   (default 1: reaches 100 MHz)
#     PERIOD_NS  clock constraint in ns                      (default 10.0 = 100 MHz)
#
# Top: impl/MC_Pins.v, MC_Top's functional interface wired straight to package pins.
# Defines: MCGEMA_NO_DEBUG_PORTS (no debug port in MC_Pins) and FG_DONE (MC_Top's Done on
# a pin). Flow: XST -> NGDBuild -> MAP -> PAR -> TRCE, with the options of the reported
# runs. Output goes to impl_s<SEED>/ in the package root.
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
PART=xc7k410t-3-fbg900
SEED=${1:-1}
PERIOD=${2:-10.0}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
OUT=$ROOT/impl_s${SEED}
rm -rf "$OUT" && mkdir -p "$OUT/ipcore_dir" "$OUT/xst/projnav.tmp"
cd "$OUT"

cp "$ROOT"/rtl/*.v "$ROOT"/impl/MC_Pins.v .
# CoreGen wrappers of the 11 layer-memory IP cores: XST reads only their module headers;
# the netlists come from the .ngc files (-read_cores YES).
cp "$ROOT"/sim/ip/*.v .
cp "$ROOT"/impl/ip/*.ngc ipcore_dir/
cp "$ROOT"/impl/ip/*.ngc .
sed -E "s/(PERIOD \"TN_Clk\" )[0-9.]+ ns/\1$PERIOD ns/" "$ROOT/impl/MC_Pins.ucf" > top.ucf
grep -q "PERIOD \"TN_Clk\" $PERIOD ns" top.ucf || { echo "PERIOD not set in top.ucf" >&2; exit 2; }
for f in $(ls *.v | LC_ALL=C sort); do echo "verilog work \"$f\""; done > top.prj
cat > top.xst <<XST
set -tmpdir "xst/projnav.tmp"
set -xsthdpdir "xst"
run
-ifn top.prj
-ofn top
-ofmt NGC
-p $PART
-top MC_Pins
-opt_mode Speed
-opt_level 1
-read_cores YES
-sd {"ipcore_dir"}
-generics {NC=4 POOL=2}
-iobuf YES
-use_dsp48 Auto
-ram_extract Yes
-rom_extract Yes
-keep_hierarchy soft
-define {MCGEMA_NO_DEBUG_PORTS FG_DONE}
XST

run() { echo "== $1"; shift; bash -c "source $ISE >/dev/null && $*" ; }
run XST      "xst -intstyle ise -ifn top.xst -ofn top.syr > xst.log 2>&1"
run NGDBuild "ngdbuild -intstyle ise -dd _ngo -nt timestamp -uc top.ucf -p $PART top.ngc top.ngd > ngdbuild.log 2>&1"
run MAP      "map -intstyle ise -p $PART -w -ol high -t $SEED -xt 0 -detail -logic_opt off -register_duplication off -global_opt off -r 4 -mt off -ir off -pr off -lc off -power off -o top_map.ncd top.ngd top.pcf > map.log 2>&1"
run PAR      "par -w -intstyle ise -ol high -mt off top_map.ncd top.ncd top.pcf > par.log 2>&1"
run TRCE     "trce -intstyle ise -v 3 -s 3 -n 3 -fastpaths -xml top.twx top.ncd -o top.twr top.pcf > trce.log 2>&1"

echo
grep -E "Number of bonded IOBs|Number of Slice Registers|Number of Slice LUTs|Number of occupied Slices|RAMB36E1/FIFO36E1s|RAMB18E1/FIFO18E1s|Number of DSP48E1s" top_map.mrp | tr -s ' '
grep -E "Minimum period|Timing errors" top.twr | head -3
echo "reports: $OUT/top_map.mrp (resources), $OUT/top.par and $OUT/top.twr (timing)"
