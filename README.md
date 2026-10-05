# FGEMA: minimal test package

**FGEMA** runs several **unmodified** GEMA cores in parallel on one FPGA.
GEMA is an FPGA exact genome mapper built on a learned index: a hierarchical
prediction model (layers 0 to 3) followed by a correction step. FGEMA adds a
management layer around the frozen GEMA cores: read buffers and feed, a core
scheduler, start and result collection, tagged shared memory ports, and a
channel pool that merges duplicate memory requests. No line of the GEMA core is
changed.

This package contains only what you need to simulate the whole FGEMA system
with Xilinx ISim (ISE 14.7) on one input set: L = 1024 nt, 500 reads, 2 % error.
The default top is the best configuration, **arm g at NC = 6 cores**:

```
POOL=1  FEEDW=4  LAYERREP=NC/2  POOLHOLDFIX=1  PIPEFEED=1  POOLLOOKAHEAD=1
```

## Files

```
rtl/   all RTL of the system, flat (42 .v + 11 .mif)
       fgema_top.v       optional wrapper for your own design: mc_top with the arm-g
                         parameters as defaults, NC=6 (the testbench instantiates mc_top directly)
       mc_*.v            FGEMA management layer (mc_top is generated; mc_buffer, mc_sched,
                         mc_start, mc_result, mc_port, mc_portpool, mc_queue, ...)
       LISA*.v, Layer*.v, Prediction*.v, MemRange*.v, MemoryController.v,
       ReadChunkHandling.v, RightMost.v
                         the frozen GEMA core
       Layer*_*.v, L1_M_Mem.v + *.mif
                         CoreGen block-memory wrappers (behavioural, XilinxCoreLib)
                         and their ROM initialisation files
tb/    tb_fgema.v        the whole-system testbench: GEMA's own single-core testbench
                         (LISA_TB.v) adapted to mc_top, with GEMA's reference memory
                         model unchanged (two channels, 8-word bursts, tCAS 11 ns at a
                         10 ns clock); every edit is a numbered change (see below)
       fgema.prj         fuse project file (paths relative to tb/)
       isim_run.tcl      ISim batch script (run all; quit)
       expected_L1024_500_2.txt
                         expected answer per read, from single-core GEMA
data/  *.txt.xz          the inputs: genome (SRAM_10M), transformed index, 21 prediction
                         tables, and the read set InexactReads_1024_500_SRAM_2
       SHA256SUMS.xz.txt sha256 of the compressed files
       SHA256SUMS.txt    sha256 of the unpacked files
       unpack.sh         unpacks into data/unpacked/ and checks both lists
```

## Requirements

* Linux x86-64 with **Xilinx ISE 14.7** (ISim P.20131013). The commands below
  assume `/opt/Xilinx/14.7/ISE_DS`; change the path if yours is elsewhere.
* `xz` and `sha256sum`.
* Disk: about 1.7 GB for the unpacked data. RAM: about 3 GB for fuse; the
  simulation loads the whole genome into memory, so allow several GB.

## Run

From the package root. Source the ISE settings only inside a subshell
(`bash -c '...'`), because they can break other tools in your shell.

```bash
# 1. unpack the inputs and check every sha256 (fails on any mismatch)
./data/unpack.sh

# 2. a fresh run directory: ISim reads the .mif and data files from the
#    current directory and APPENDS to its result files, so always start clean
rm -rf run && mkdir run && cd run
ln -s ../rtl/*.mif .
ln -s ../data/unpacked/* .

# 3. compile and run (default: arm g, NC=6). Takes about 1 minute each.
bash -c 'source /opt/Xilinx/14.7/ISE_DS/settings64.sh >/dev/null &&
  fuse -intstyle ise -incremental -prj ../tb/fgema.prj \
       -L xilinxcorelib_ver -L unisims_ver -o fgema_sim.exe work.tb_fgema &&
  ./fgema_sim.exe -tclbatch ../tb/isim_run.tcl' | tee sim.out

# 4. check the answers against single-core GEMA
awk '{ if ($13==1) print $1, $13, $10, $4, $7; else print $1, $13, $10, "-", "-" }' \
    ReadId_Results_1024_500_LISA_2.txt | sort -n \
  | diff - ../tb/expected_L1024_500_2.txt && echo "RESULTS PASS"
```

fuse prints a few `HDLCompiler:1016 Port ... is not connected` warnings
(unused debug ports and GEMA's own unconnected `Init` pins). They are expected.
The simulation also prints a few `blk_mem_gen_v7_3 WARNING: Address ... is
outside range` lines from GEMA's own block memories; they are expected too.

## Expected result

The simulation ends with

```
ALL PASS  (500 results, 36139 clocks)
```

and step 4 prints `RESULTS PASS`.

* `ALL PASS` means all 500 reads produced a result. If results stop coming
  for 180 us of simulated time, the testbench prints `FATAL: no-progress stall`
  instead of hanging. The clock count is GEMA's own clock counter (`ccc`, every
  clock from time 0) at the clock the last result comes back: the measured run
  time of the batch in cycles.
* `ALL PASS` does **not** check the answers. Step 4 does. The testbench writes
  `GenomePosition_Results_1024_500_LISA_2.txt` (one line per result, in
  completion order) and `ReadId_Results_1024_500_LISA_2.txt` (the same lines
  with the read number, 0..499, in front). Step 4 compares every read with
  `tb/expected_L1024_500_2.txt`, which holds the answers of the original
  single-core GEMA for the same reads, as `read True False Low High`. The
  found/not-found decision must match for every read, and Low/High must match
  for every mapped read (490 of 500). For a not-found read (10 of 500),
  Low/High are residue that GEMA does not define, so they are written as `-`.
  Any difference is printed by `diff` and `RESULTS PASS` does not appear.

## Changing NC and the other parameters

`NC` and the arm-g parameters are parameters of `tb_fgema`, passed down to
`mc_top`. Override them at compile time with `-generic_top K=V` (one per
parameter) and use a fresh run directory. Keep `LAYERREP` a divisor of `NC`.

Example: the published 4-core baseline with the channel pool only
(`POOL=1`, everything else at the mc_top default):

```bash
bash -c 'source /opt/Xilinx/14.7/ISE_DS/settings64.sh >/dev/null &&
  fuse -intstyle ise -incremental -prj ../tb/fgema.prj \
       -L xilinxcorelib_ver -L unisims_ver \
       -generic_top NC=4 -generic_top POOL=1 -generic_top FEEDW=1 \
       -generic_top LAYERREP=1 -generic_top POOLHOLDFIX=0 \
       -generic_top PIPEFEED=0 -generic_top POOLLOOKAHEAD=0 \
       -o fgema_sim.exe work.tb_fgema &&
  ./fgema_sim.exe -tclbatch ../tb/isim_run.tcl' | tee sim.out
```

Expected: `ALL PASS  (500 results, 45784 clocks)` and `RESULTS PASS`.

For arm g at another even core count, override only `NC`; `LAYERREP`
follows as `NC/2`. Example: `-generic_top NC=8` gives
`ALL PASS  (500 results, 29957 clocks)` and `RESULTS PASS`.
NC can be 1 to 8 (for NC=1 set `LAYERREP=1`).
In your own design, instantiate `fgema_top` and set `NC` there.

## Notes

* `FEEDW` (chunks per feed transfer) belongs to the testbench feed. The FGEMA
  implementation runs were built with `FEEDW=1`.
* Cycle counts are measured against GEMA's reference memory model inside
  `tb_fgema.v`. That model has no DRAM row behaviour. Do not change it if you
  want numbers comparable with the ones above.
* `mc_top.v` was produced by the FGEMA generators.

## The testbench: GEMA's LISA_TB.v and the numbered changes

`tb/tb_fgema.v` starts from GEMA's own single-core testbench,
`hardware/ise-projects/gema-singlecore/LISA_TB.v` of the MCGEMA repository
(903 lines). Every line outside the change markers is that file byte for byte
(only the line endings are normalized from CRLF to LF). Every edit sits inside

```
//===== MCGEMA CHANGE #n START : MODIFIED vs GEMA (k new line(s), replaces m) — reason =====
//       - GEMA had: <the GEMA line it replaces>
<new lines>
//===== MCGEMA CHANGE #n END =====
```

(`ADDED vs GEMA` for pure additions, `REMOVED vs GEMA` with only the
`- GEMA had:` lines for pure removals). The changes are numbered 1 to 26 in
file order, without gaps or nesting. Removing the new lines and un-commenting
the `- GEMA had:` lines gives GEMA's LISA_TB.v back exactly.

The GEMA memory blocks (genome/prediction channels L and H, transformed-index
L and H), the data loading, the reset, the clock and GEMA's clock counter are
unchanged. Things the multicore system does not need were left out: GEMA's
single-core profiling, which measures one core between its `Finish` pulses and
reads strobes internal to the core, and everything the MCGEMA gate harness had
added for analysis (edge counters, occupancy and row probes, debug prints, the
idle-core check).

| # | Kind | GEMA lines | Reason |
|---|------|-----------|--------|
| 1 | ADDED | - | file header |
| 2 | MODIFIED | 4 | top renamed `tb_fgema`; `NC` and the arm-g parameters as top-level parameters (`-generic_top`) |
| 3 | MODIFIED | 19-20 | 500 reads (`NReads`, `NR`) |
| 4 | MODIFIED | 23-25 | read length 1024 nt: `RRNB=2048`, `NInvalid=5`, `NoC=49` |
| 5 | REMOVED | 27-34 | per-layer `Start_Lx`/`End_Lx` strobes are internal to each core; only GEMA's layer timer used them |
| 6 | REMOVED | 38 | `Start`: mc_top has no Start input, the management layer starts the cores |
| 7 | MODIFIED | 41 | `InputDataReady` becomes a wire: the feed's valid (mc_top `fill_valid`) |
| 8 | REMOVED | 44-45 | `MemoryAccess_L/H`: only for GEMA's per-read memory-access log |
| 9 | MODIFIED | 70 | `InputData` becomes a `FEEDW*DW` wire: the feed's data (mc_top `fill_data`) |
| 10 | REMOVED | 79-80 | `Read_Reg`, `TempReg`: GEMA's one-read feed registers |
| 11 | REMOVED | 102-103 | `Done`, `Corrected`: single-core status, not used |
| 12 | REMOVED | 109-121 | `r` and the per-read memory-cycle counters (GEMA profiling) |
| 13 | REMOVED | 124-125 | `counter`, `StartFlag` of GEMA's end block |
| 14 | MODIFIED | 127-182 | `mc_top` instead of `LISA`: memory ports to GEMA's memory models, feed to `InputData*`, results to GEMA's `Finish/Low/High/True/False/ChunkCounter` nets |
| 15 | REMOVED | 184-210 | binary-search counters on LISA-internal strobes (profiling) |
| 16 | MODIFIED | 238 | read set `InexactReads_1024_500_SRAM_2.txt` |
| 17 | REMOVED | 253-254 | files of GEMA's memory-access log |
| 18 | MODIFIED | 257-259 | `NumOfReads=500`, `NumOfChunks=49`, `NInvalidBits=5` |
| 19 | REMOVED | 261-267 | the Start pulse and the profiling flags |
| 20 | REMOVED | 275-321 | per-layer timing profiler on LISA-internal strobes |
| 21 | MODIFIED | 324-393 | GEMA's end block (stop on the core's `Done`, per-read profiling files) replaced by a minimal no-progress watchdog (FATAL instead of a silent hang) |
| 22 | MODIFIED | 395-452 | read feed: configuration handshake, then a valid/ready feed of `FEEDW` chunks per transfer (chunks cut from `Reads` as GEMA cut them) |
| 23 | REMOVED | 466-582 | GEMA's per-read memory profiling (cycle counters, memory-access log), written at the one core's `Finish` |
| 24 | MODIFIED | 880 | result writer samples `Finish` (= `result_valid`) every clock, because results can come back to back |
| 25 | MODIFIED | 882 | result file name follows the read set |
| 26 | MODIFIED | 886-900 | `ReadId_Results` file (read number first) for the per-read compare, replacing GEMA's four single-value files; stop and print the clock count when all 500 results are back |

The old MCGEMA gate harness also widened `Reads` by one chunk of headroom for
the last-chunk part-select. This feed never selects past bit `RRNB-1`
(chunk 48 ends at bit 2047), so that change is not needed and was left out;
the output files are byte-identical to the gate harness's at NC=6.
