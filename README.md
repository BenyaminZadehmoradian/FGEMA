# FGEMA: four GEMA cores at 100 MHz

**FGEMA** (called MCGEMA in the paper) runs several GEMA cores in parallel on one FPGA.
GEMA is an exact genome read mapper built on a learned index: a four-layer
prediction model (E-RMI), a correction step, and a prefetching block that compares
the rest of the read with the reference. FGEMA adds a management layer around the
GEMA cores: read buffers, a write scheduler, a start unit, a result collector, one
shared copy of the layer memories, and a pool of memory channels.

What each core computes is GEMA's: every result is identical to GEMA's. The changes in
the GEMA core files are in its interface only (shared layer memories, stall inputs,
start/end handshakes). Every change against GEMA's source is marked inside the file
it is in.

This package holds one configuration: **4 cores** on a Xilinx Kintex-7
`xc7k410t-3-fbg900`, ISE 14.7.

## Version 2 (this version)

Version 2 replaces the RTL of version 1 (`mc_*.v`, `POOL = 1`). What changed:

* Module names are `MC_*` (`MC_Top`, `MC_Buffer`, `MC_Scheduler`, ...). Every port that
  GEMA's `LISA` also has keeps GEMA's name (`InputData`, `ChunkCounter`, `OutLow`,
  `OutHigh`, `True`, `False`, `Done`, `Address_L/H`, `Read_L/H`, `MemData_L/H`,
  `Ready_L/H`, `TIAddressReg_L/H`, `ReadTI_L/H`, `TransformedIndex_L/H`, `TIReady_L/H`,
  `Burst_L/H`, `BurstEnd_L/H`).
* `POOL = 2` (default): any DRAM channel serves any core, the core's home channel first.
* `Done` as in GEMA: one clock high when the result of the last read (`NumOfReads`)
  has been taken (`ResultValid & ResultReady`).
* Each core starts as soon as its own read buffer holds a read.
* Cut-through read buffers: a core can start on a read before the whole read is in
  its buffer.
* A result counts as delivered when the receiver takes it (`ResultReady`).
* No debug ports: `MC_Top` has only its functional ports.

| | v1 (`POOL = 1`) | **v2 (this package)** |
|---|---|---|
| Clock cycles, 500 reads of 1024 nt | 49,614 | **45,198** |
| Clock reached (post-PAR, real pins) | 100 MHz (seed 3) | **100.6 MHz (seed 1)** |

## Results at a glance

Input: read length L = 1024 nt, 2 % errors, 500 reads, 10 M-nt reference.

| | FGEMA v2, 4 cores |
|---|---|
| Clock cycles for the 500 reads | **45,198** |
| Clock (post place-and-route, real pins, MAP seed 1) | **minimum period 9.937 ns = 100.6 MHz** |
| Run time at 100 MHz | **452.0 µs** |
| Results correct | **500 of 500 reads identical to GEMA** (490 mapped, 10 not mapped) |
| Slice LUTs / Slices / RAMB36 / RAMB18 / DSP48E1 / IOB | 49,935 / 18,489 / 393 / 86 / 544 / 485 |

For reference, the original single-core GEMA takes 162,578 cycles on the same 500
reads, so four FGEMA cores take 3.60x fewer cycles. (GEMA's count was derived from its
own testbench's stop time; it was not measured with this package.)

## Files

```
rtl/        the design: 27 files
            MC_Top.v        FGEMA top: NC GEMA cores + the management layer
            MC_Buffer.v     one read buffer per core
            MC_Scheduler.v  chooses which read buffer gets the next chunk
            MC_Start.v      starts each core once its own buffer holds a read
            MC_Result.v     results leave in the order the cores finished
            MC_LayerArbiter.v, MC_LaneJoin.v, MC_Mux.v, MC_Queue.v
                            one shared copy of the layer memories (layers 0-2)
            MC_PortPool.v   the channel pool (DRAM channels 1-2)
            MC_Port.v       one external memory channel shared by N requesters
            LISA*.v, Layer0-3.v, Prediction*.v, MemRange*.v, MemoryController.v,
            ReadChunkHandling.v, RightMost.v
                            the GEMA core; every difference from GEMA's source is a
                            numbered marker inside the file
sim/        behavioural simulation (ISim)
            tb_fgema.v      GEMA's own testbench (LISA_TB.v) adapted to MC_Top; every
                            change is a numbered marker inside the file
            fgema.prj       fuse project
            isim_run.tcl    ISim batch script
            run_sim.sh      compile, run and check, in one command
            gcc14.sh        makes ISim's C compile work with GCC >= 14
            check_results.py              per-read comparison with GEMA's output
            expected_L1024_500_2.txt      GEMA's answer for every read
            ip/             CoreGen wrappers of the 11 layer-memory IP cores + ROM contents (.mif)
impl/       implementation on package pins
            MC_Pins.v       top: MC_Top's functional interface wired straight to pins
            MC_Pins.ucf     clock (PERIOD 10 ns), pin standard, placement regions
            build.sh        XST -> NGDBuild -> MAP -> PAR -> TRCE
            ip/             netlists (.ngc) of the 11 layer-memory IP cores
data/       inputs, xz-compressed (genome, transformed index, 21 prediction tables,
            the read set), sha256 lists and unpack.sh
paper/      the paper on this design (revision for ACM TRETS): LaTeX source, tables,
            data, plots, and the PDFs in paper/pdf/ (marked-up and clean)
docs/       architecture figure and one document per module. These describe version 1
            (module names mc_*, POOL = 1); the structure is the same in version 2.
```

`sim/ip/*.v` serve both flows: ISim simulates them; XST reads only their module headers
and takes the netlists from `impl/ip/*.ngc`.

## Configuration

`NC = 4` and `POOL = 2` are passed at the top: by `run_sim.sh` (`-generic_top`) in
simulation, and by the XST `-generics` in `build.sh`. Every other parameter is the
default in `MC_Top.v`.

| Parameter | Value | Meaning |
|---|---|---|
| `NC` | 4 | number of GEMA cores |
| `POOL` | 2 | any of the two DRAM channels serves any core, home channel first (1 = both lanes of a core on one channel, cores split over the two channels) |
| `BUFDEPTH` | 200 | chunks per read buffer (reads up to 4,200 nt) |
| `FEEDW` | 1 | one 42-bit chunk per feed transfer |

`tb_fgema.v` has `POOL = 1` as its own default. Run it through `run_sim.sh`, or pass
`-generic_top POOL=2` to fuse yourself.

### Memory interface

The testbench drives GEMA's own memory models, unchanged: the same signals, burst
behaviour and latency. FGEMA keeps GEMA's four memory interfaces:

| Interface | MC_Top ports | Data |
|---|---|---|
| DRAM channel 1 (L) | `Address_L`, `Read_L`, `MemData_L`, `Ready_L`, `Burst_L`, `BurstEnd_L` | IP-BWT / CPO |
| DRAM channel 2 (H) | `Address_H`, `Read_H`, `MemData_H`, `Ready_H`, `Burst_H`, `BurstEnd_H` | IP-BWT / CPO |
| IIT interface L | `TIAddressReg_L`, `ReadTI_L`, `TransformedIndex_L`, `TIReady_L` | transformed index |
| IIT interface H | `TIAddressReg_H`, `ReadTI_H`, `TransformedIndex_H`, `TIReady_H` | transformed index |

## 1. Simulation

Requirements: Linux x86-64, Xilinx ISE 14.7 at `/opt/Xilinx/14.7/ISE_DS` (edit `ISE=`
in the scripts otherwise), `xz`, `sha256sum`, `python3`, about 1.7 GB of disk for the
unpacked data and a few GB of RAM.

```bash
./sim/run_sim.sh
```

The first run unpacks `data/` into `data/unpacked/` and checks every sha256. The run
prints:

```
ALL PASS  (500 results, 45198 clocks)
reads 500, results 500, mapped 490, unmapped 10, mismatches 0
PASS: every read agrees with GEMA
```

* The testbench stops on `MC_Top`'s `Done`, as GEMA's testbench stops on its core's
  `Done`. It prints `ALL PASS` if all 500 results came back before `Done`, and
  `FAIL: Done after k of 500 results` otherwise.
* `ALL PASS` does not check the answers. `check_results.py` does: it compares every
  read in `ReadId_Results_1024_500_LISA_2.txt` with `sim/expected_L1024_500_2.txt`
  (GEMA's output). The found/not-found flags must match for every read, and Low and High
  must match for the 490 found reads.
* The cycle count is GEMA's own testbench counter `ccc` (one count per rising edge from
  time 0, 10 ns clock), printed on the edge where `Done` is high.
* fuse prints some `Port ... is not connected` warnings, and ISim prints a few
  `blk_mem_gen_v7_3 WARNING: Address ... is outside range` lines from GEMA's block
  memories. Both are expected.

## 2. Implementation

```bash
./impl/build.sh          # MAP seed 1, PERIOD 10 ns (100 MHz)
./impl/build.sh 3        # another placement seed
./impl/build.sh 1 9.5    # another clock constraint
```

What `build.sh` does:
* Top `MC_Pins` with `NC = 4`, `POOL = 2`, and the defines `MCGEMA_NO_DEBUG_PORTS` and
  `FG_DONE` (`Done` on a pin).
* XST: `-opt_mode Speed -opt_level 1 -keep_hierarchy soft`.
* MAP: `-ol high -t <seed> -logic_opt off -register_duplication off -global_opt off`.
* PAR: `-ol high`, then TRCE.
* Results go to `impl_s<seed>/`; the script prints the resource and timing summary.

`impl/MC_Pins.ucf` contains one clock constraint (`PERIOD 10 ns` on `Clk`), `Clk` on a
clock-capable pin, `LVCMOS18` on every pin, and per-channel placement regions. There is
no board, so no other pin is fixed and no pin-to-register (OFFSET) budget is set. The
reported clock is the internal register-to-register clock with every signal on a real IOB.

### Frequency per seed

Ten MAP placement seeds of the same netlist (post-PAR, TRCE). These runs used a
tighter constraint, `PERIOD 9.5 ns`, so that each run reports how far it gets; the
minimum period is the result.

| MAP seed | Minimum period | Fmax |
|---|---|---|
| **1** | **9.937 ns** | **100.634 MHz** |
| 2 | 11.183 ns | 89.421 MHz |
| 3 | 10.800 ns | 92.593 MHz |
| 4 | 10.987 ns | 91.017 MHz |
| 5 | 10.518 ns | 95.075 MHz |
| 6 | 10.115 ns | 98.863 MHz |
| 7 | 10.468 ns | 95.529 MHz |
| 8 | 10.033 ns | 99.671 MHz |
| 9 | 10.692 ns | 93.528 MHz |
| 10 | 10.639 ns | 93.994 MHz |
| median | | 94.53 MHz |

Seed 1 meets 100 MHz. The spread between seeds (89.4 to 100.6 MHz) is place-and-route
noise of the same netlist, so 100 MHz is reached with this seed, not with every seed.

### Resources (seed 1, from `top_map.mrp`)

| Resource | Used | Available | % |
|---|---|---|---|
| Slice registers | 25,120 | 508,400 | 4 % |
| Slice LUTs | 49,935 | 254,200 | 19 % |
| Occupied slices | 18,489 | 63,550 | 29 % |
| Bonded IOBs | 485 | 500 | 97 % |
| RAMB36E1 | 393 | 795 | 49 % |
| RAMB18E1 | 86 | 1,590 | 5 % |
| DSP48E1 | 544 | 1,540 | 35 % |

* **DSP48E1 (544)** are all inside the GEMA cores, 136 per core.
* **BRAM**: the model memories of layers 0-2 are **one copy**, shared by all cores, so
  the model memories use the BRAM of a single GEMA.

## Notes

* The cycle counts depend on GEMA's memory model in the testbench, which has no DRAM
  row behaviour. Keep it unchanged to compare with the numbers above.
* The CoreGen IP wrappers, netlists and `.mif` files are the same as in version 1.
