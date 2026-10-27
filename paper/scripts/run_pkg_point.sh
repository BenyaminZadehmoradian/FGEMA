#!/usr/bin/env bash
# run_pkg_point.sh L E -- simulate the FGEMA package exactly as published on GitHub
# (clone in fgema-gh/, commit checked below) for one read set: L nt, E % error, 500 reads.
#
# Only the length-dependent constants of sim/tb_fgema.v change, in a copy in the run
# directory (RRNB, NInvalid, NoC, the read-set file, NumOfChunks / NInvalidBits, the
# result file names); RTL, IP wrappers, .mif, prj and the memory data are the package's.
# Read sets for lengths other than 1024 come from the project's data/reads (the package
# data files are byte-identical to those, checked separately).
# Output: runs/L<L>_e<E>/ with sim.out, ReadId_Results_*.txt and cycles.txt.
set -euo pipefail
L=$1; E=$2
NC=${NC:-4}          # number of cores (tb_fgema parameter NC; 4 = the published build)
MON=${MON:-0}        # 1 = add an observe-only channel-occupancy monitor to the TB copy
RS=${RS:-}           # V2 = use the alternative read set InexactReads_L_500_SRAM_E_V2.txt (the set GEMA's paper used for L=100 and L=756)
HERE=$(cd "$(dirname "$0")" && pwd)
PKG=$HERE/fgema-gh
READS=/home/benyamin/Desktop/MCGEMMA/data/reads
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
[ "$(git -C "$PKG" rev-parse --short HEAD)" = "6e4cdfc" ] || { echo "package clone is not at 6e4cdfc" >&2; exit 2; }
RSN=InexactReads_${L}_500_SRAM_${E}${RS:+_$RS}.txt
RSET=$READS/$RSN
[ -f "$RSET" ] || { echo "missing read set $RSET" >&2; exit 2; }

NOC=$(( (L + 20) / 21 ))
NINV=$(( NOC * 21 - L ))
RRNB=$(( 2 * L ))
bin() { local v=$1 w=$2 s=""; for ((k=w-1;k>=0;k--)); do s+=$(( (v>>k)&1 )); done; echo "$s"; }

SUF="${RS:+_$RS}"; [ "$NC" != 4 ] && SUF="${SUF}_nc$NC"; [ "$MON" = 1 ] && SUF="${SUF}_mon"
RUN=$HERE/runs/L${L}_e${E}${SUF}
rm -rf "$RUN" && mkdir -p "$RUN" && cd "$RUN"
python3 - "$PKG/sim/tb_fgema.v" tb_fgema.v "$L" "$E" "$RRNB" "$NINV" "$NOC" "$(bin $NOC 8)" "$(bin $NINV 5)" "$MON" "$RSN" <<'EOF'
import sys
src, dst, L, E, rrnb, ninv, noc, nocb, ninvb, mon, rsn = sys.argv[1:]
s = open(src).read()
rep = [
 ("localparam RRNB       = 2048;      // 1024 nt x 2 bits", "localparam RRNB       = %s;      // %s nt x 2 bits" % (rrnb, L)),
 ("localparam NInvalid   = 5;         // 49*21 - 1024 = 5 invalid nt in the first chunk", "localparam NInvalid   = %s;" % ninv),
 ("localparam NoC        = 49;        // ceil(1024/21) chunks per read", "localparam NoC        = %s;" % noc),
 ('$readmemb("InexactReads_1024_500_SRAM_2.txt", Reads);', '$readmemb("%s", Reads);' % rsn),
 ("NumOfChunks  = 8'b00110001;       //  49", "NumOfChunks  = 8'b%s;       //  %s" % (nocb, noc)),
 ("NInvalidBits = 5'b00101;          //   5", "NInvalidBits = 5'b%s;          //   %s" % (ninvb, ninv)),
 ('"GenomePosition_Results_1024_500_LISA_2.txt"', '"GenomePosition_Results_%s_500_LISA_%s.txt"' % (L, E)),
 ('"ReadId_Results_1024_500_LISA_2.txt"', '"ReadId_Results_%s_500_LISA_%s.txt"' % (L, E)),
]
for a, b in rep:
    assert s.count(a) == 1, a
    s = s.replace(a, b)
if mon == '1':
    # observe-only: per memory interface, strobes and busy clocks (a strobe was issued
    # and its Ready has not come back yet, or a strobe is issued this clock). The final
    # $stop is delayed by 1 ns so the report prints; the clock count is printed before it.
    a = '\t\t$display("ALL PASS  (%0d results, %0d clocks)", produced, ccc);\n\t\t$stop;\n'
    assert s.count(a) == 1
    s = s.replace(a, a.replace('$stop;', '#1 $stop;'))
    mon_v = """
// ---- observe-only channel monitor (paper runs, not part of the package) ----
integer mon_s[0:3], mon_b[0:3], mon_o[0:3];
integer mk;
initial for (mk = 0; mk < 4; mk = mk + 1) begin mon_s[mk] = 0; mon_b[mk] = 0; mon_o[mk] = 0; end
wire [3:0] mon_rd = {ReadTI_H, ReadTI_L, Read_H, Read_L};
wire [3:0] mon_rdy = {TIReady_H, TIReady_L, Ready_H, Ready_L};
always @(posedge Clk) if (!Reset) for (mk = 0; mk < 4; mk = mk + 1) begin
    if (mon_rd[mk] || mon_o[mk] > 0) mon_b[mk] = mon_b[mk] + 1;
    if (mon_rd[mk]) begin mon_s[mk] = mon_s[mk] + 1; mon_o[mk] = mon_o[mk] + 1; end
    if (mon_rdy[mk] && mon_o[mk] > 0) mon_o[mk] = mon_o[mk] - 1;
end
always @(produced) if (produced >= NReads)
    $display("MON clocks=%0d strobes=%0d,%0d,%0d,%0d busy=%0d,%0d,%0d,%0d", ccc,
             mon_s[0], mon_s[1], mon_s[2], mon_s[3], mon_b[0], mon_b[1], mon_b[2], mon_b[3]);
"""
    i = s.rindex('endmodule')
    s = s[:i] + mon_v + s[i:]
open(dst, 'w').write(s)
EOF
sed "s|\.\./sim/tb_fgema.v|tb_fgema.v|; s|\.\./rtl/|$PKG/rtl/|; s|\.\./sim/ip/|$PKG/sim/ip/|" "$PKG/sim/fgema.prj" > fgema.prj
grep -q "$PKG/rtl/mc_top.v" fgema.prj && grep -q '"tb_fgema.v"' fgema.prj || { echo "prj rewrite failed" >&2; exit 2; }
ln -s "$PKG"/data/unpacked/{SRAM_10M,TransformedIndex_SRAM_10M}.txt .
ln -s "$PKG"/data/unpacked/PredictionDS*_SRAM_10M.txt .
ln -s "$RSET" .
ln -s "$PKG"/sim/ip/*.mif .
# GCC >= 14 rejects ISim's generated C; the shim adds -fpermissive (see gccshim/).
export GCC_EXEC_PREFIX=/home/benyamin/Desktop/MCGEMMA/hardware/.work/gccshim/lib/gcc/
bash -c "source $ISE >/dev/null && \
  fuse -intstyle ise -prj fgema.prj -generic_top NC=$NC -L xilinxcorelib_ver -L unisims_ver -o fgema_sim.exe work.tb_fgema > fuse.log 2>&1 && \
  ./fgema_sim.exe -tclbatch $PKG/sim/isim_run.tcl > sim.out 2>&1"
grep -oE "ALL PASS  \(500 results, [0-9]+ clocks\)" sim.out | grep -oE "[0-9]+ clocks" | cut -d' ' -f1 > cycles.txt
grep "^MON" sim.out > mon.txt || true
# keep results and logs; drop the simulation build and waveform (~700 MB per run)
[ -s cycles.txt ] && rm -rf isim fgema_sim.exe isim.wdb
echo "L=$L E=$E NC=$NC cycles=$(cat cycles.txt) $(cat mon.txt)"
