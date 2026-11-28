#!/usr/bin/env bash
# build.sh -- pinned implementation of FGEMA (NC = 4) on xc7k410t-3-fbg900, ISE 14.7.
#
#   ./impl/build.sh [SEED] [UCF]
#     SEED  MAP placement seed (cost table), 1..100  (default 3: the reported run)
#     UCF   constraint file  (default impl/MC_Pins.ucf: clock period, pin standard
#           and the two placement regions of the reported run)
#
# Top: impl/MC_Pins.v, MC_Top's functional interface wired straight to package
# pins. The macro MCGEMA_NO_DEBUG_PORTS removes MC_Top's debug outputs from its
# port list. Flow: XST -> NGDBuild -> MAP -> PAR -> TRCE, with the options of the
# reported run. Output goes to impl_s<SEED>_<ucf>/ in the package root.
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
PART=xc7k410t-3-fbg900
SEED=${1:-3}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
UCF=$(readlink -f "${2:-$ROOT/impl/MC_Pins.ucf}")
OUT=$ROOT/impl_s${SEED}_$(basename "$UCF" .ucf)
rm -rf "$OUT" && mkdir -p "$OUT/ipcore_dir" "$OUT/xst/projnav.tmp"
cd "$OUT"

cp "$ROOT"/rtl/*.v "$ROOT"/impl/MC_Pins.v .
# Port-only stubs of the 11 ROM IP cores: XST needs their module headers and
# keeps them as black boxes; the netlists come from the .ngc files
# (-read_cores YES). The behavioural models for simulation are in sim/ip/.
cp "$ROOT"/impl/ip/*.v .
cp "$ROOT"/impl/ip/*.ngc ipcore_dir/
cp "$ROOT"/impl/ip/*.ngc .
cp "$UCF" top.ucf
for f in $(ls *.v | LC_ALL=C sort); do echo "verilog work \"$f\""; done > top.prj
cat > top.xst <<EOF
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
-generics {NC=4 POOL=1}
-iobuf YES
-use_dsp48 Auto
-ram_extract Yes
-rom_extract Yes
-keep_hierarchy soft
-define {MCGEMA_NO_DEBUG_PORTS}
EOF

run() { echo "== $1"; shift; bash -c "source $ISE >/dev/null && $*" ; }
run XST      "xst -intstyle ise -ifn top.xst -ofn top.syr > xst.log 2>&1"
run NGDBuild "ngdbuild -intstyle ise -dd _ngo -nt timestamp -uc top.ucf -p $PART top.ngc top.ngd > ngdbuild.log 2>&1"
run MAP      "map -intstyle ise -p $PART -w -ol high -t $SEED -xt 0 -detail -logic_opt off -register_duplication off -global_opt off -r 4 -mt off -ir off -pr off -lc off -power off -o top_map.ncd top.ngd top.pcf > map.log 2>&1"
run PAR      "par -w -intstyle ise -ol high -mt off top_map.ncd top.ncd top.pcf > par.log 2>&1"
run TRCE     "trce -intstyle ise -v 3 -s 3 -n 3 -fastpaths -xml top.twx top.ncd -o top.twr top.pcf > trce.log 2>&1"

echo
grep -E "Number of bonded IOBs|Number of Slice Registers|Number of Slice LUTs|Number of occupied Slices|RAMB36E1/FIFO36E1s|RAMB18E1/FIFO18E1s|Number of DSP48E1s" top_map.mrp | tr -s ' '
grep -E "Minimum period:|Maximum frequency|Timing errors|constraint.*not met" top.twr | head -4
echo "reports: $OUT/top_map.mrp (resources), $OUT/top.par and $OUT/top.twr (timing)"
