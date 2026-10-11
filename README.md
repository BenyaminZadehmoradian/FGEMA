# FGEMA: four unmodified GEMA cores at 100 MHz

**FGEMA** runs several **unmodified** GEMA cores in parallel on one FPGA.
GEMA is an exact genome read mapper built on a learned index: a four-layer
prediction model (E-RMI) followed by a correction step and a prefetching block
that compares the rest of the read with the reference. FGEMA adds a management
layer around the GEMA cores (read buffers, write scheduler, staggered start,
result collector, shared layer memories, shared memory ports and a channel pool).
**No line of the GEMA core is changed.**

This package holds exactly one configuration, the one that reaches 100 MHz:
**4 cores** on a Xilinx Kintex-7 `xc7k410t-3-fbg900`, ISE 14.7. Every file in it
is used, either by the simulation or by the implementation.

![FGEMA architecture](docs/fgema_architecture.svg)

## Results at a glance

Input: read length L = 1024 nt, 2 % errors, 500 reads, 10 M-nt reference.

| | FGEMA, 4 cores |
|---|---|
| Clock (post place-and-route, real pins, MAP seed 3) | **100.000 MHz, 0 timing errors** |
| Clock cycles for the 500 reads | **49,614** |
| Run time at 100 MHz | **496.1 µs** |
| Results correct | **500 of 500 reads identical to GEMA** (490 mapped, 10 not mapped) |
| Slice LUTs / Slices / RAMB36 / RAMB18 / DSP48E1 / IOB | 47,596 / 17,121 / 393 / 86 / 544 / 466 |

For reference, the original single-core GEMA takes 162,578 cycles on the same
500 reads with its own testbench, so four FGEMA cores are 3.28× faster in cycles.
(That count is derived from GEMA's stop time; it was not measured with this package.)

## Files

```
rtl/        the design: 27 files
            mc_top.v       FGEMA top: NC GEMA cores + the management layer (generated)
            mc_*.v         management layer: mc_buffer (read buffer per core), mc_sched
                           (write scheduler), mc_start (staggered start), mc_result
                           (result collector), mc_layer_arb / mc_lane_join / mc_mux
                           (one shared copy of the layer memories), mc_portpool
                           (channel pool, DRAM channels 1-2), mc_port (IIT ports,
                           channels 3-4), mc_queue
            LISA*.v, Layer0-3.v, Prediction*.v, MemRange*.v, MemoryController.v,
            ReadChunkHandling.v, RightMost.v
                           the GEMA core, unmodified
sim/        behavioural simulation (ISim)
            tb_fgema.v     GEMA's own testbench adapted to mc_top (26 numbered changes)
            fgema.prj      fuse project
            isim_run.tcl   ISim batch script
            run_sim.sh     compile, run and check, in one command
            check_results.py   per-read comparison with GEMA's output
            expected_L1024_500_2.txt   GEMA's answer for every read
            ip/            CoreGen wrappers of the 11 layer-memory IP cores + ROM contents (.mif)
impl/       implementation on package pins
            mc_pins.v      top: mc_top's functional interface wired straight to pins
            mc_pins.ucf    the exact constraints of the reported run
            build.sh       XST -> NGDBuild -> MAP -> PAR -> TRCE with the reported options
            ip/            netlists (.ngc) of the 11 layer-memory IP cores
data/       inputs, xz-compressed (genome, transformed index, 21 prediction tables,
            the read set), sha256 lists and unpack.sh
docs/       fgema_architecture.svg
```

`sim/ip/*.v` serve both flows: ISim simulates them, XST reads only their module
headers and takes the netlists from `impl/ip/*.ngc`.

## Configuration

`NC = 4` and `POOL = 1` are passed at the top: by `tb_fgema` in simulation, and by
the XST `-generics` in `build.sh`. Every other option is the default in `mc_top.v`:

| Parameter | Value | Meaning |
|---|---|---|
| `NC` | 4 | number of GEMA cores |
| `POOL` | 1 | channel pool: both lanes (L and H) of a core use the same DRAM channel, so a word both lanes ask for in the same cycle is read once. Cores 0-1 use channel 1, cores 2-3 use channel 2 |
| `POOLMERGE` | 2 | the merge also covers words inside bursts |
| `POOLHOLDFIX` | 1 | a merged word is held on the H lane until its own next Ready |
| `POOLLOOKAHEAD` | 1 | channel grant computed from valid bits only (timing) |
| `PIPEFEED` | 1 | one register stage on the chunk feed into the cores (timing) |
| `LAYERREP`, `L1REP` | 1 | **one** shared copy of the layer-0/1/2 memories, so the model memories use exactly the BRAM of one GEMA |
| `FEEDW` | 1 | one 42-bit chunk per feed transfer |
| `BUFDEPTH` | 200 | chunks per read buffer (reads up to 4,200 nt) |

### Memory interface

The testbench drives GEMA's own memory models, unchanged: four channels, the same
signals, burst behaviour and latency (tRCD = tCAS = 11 ns at a 10 ns clock).

| Channel | mc_top pins | Data | Used by |
|---|---|---|---|
| 1 | `gen_l_*`, `Burst_L`, `BurstEnd_L` | IP-BWT / CPO | both lanes of cores 0 and 1 (channel pool) |
| 2 | `gen_h_*`, `Burst_H`, `BurstEnd_H` | IP-BWT / CPO | both lanes of cores 2 and 3 (channel pool) |
| 3 | `ti_l_*` | IIT | the L lane of every core (switched) |
| 4 | `ti_h_*` | IIT | the H lane of every core (switched) |

The pin names come from GEMA, where channel 1 carried only the L lane and channel 2
only the H lane. With `POOL = 1` each of them carries both lanes of two cores.

## 1. Simulation

Requirements: Linux x86-64, Xilinx ISE 14.7 at `/opt/Xilinx/14.7/ISE_DS` (edit `ISE=`
in the scripts otherwise), `xz`, `sha256sum`, `python3`, about 1.7 GB of disk for the
unpacked data and a few GB of RAM.

```bash
./sim/run_sim.sh            # mc_top with its debug outputs
./sim/run_sim.sh nodebug    # mc_top with MCGEMA_NO_DEBUG_PORTS: the RTL that impl/ implements
```

The first run unpacks `data/` into `data/unpacked/` and checks every sha256. Each
run takes about a minute and prints:

```
ALL PASS  (500 results, 49614 clocks)
reads 500, results 500, mapped 490, unmapped 10, mismatches 0
PASS: every read agrees with GEMA
```

Both variants give exactly this output. `MCGEMA_NO_DEBUG_PORTS` only removes the
per-core debug outputs from mc_top's port list; the testbench does not use them.

* `ALL PASS` means every read produced a result. It does **not** check the answers.
  If no result arrives for 20,000 clocks (200 µs) the testbench prints
  `FATAL: no-progress stall` instead of hanging.
* `check_results.py` checks the answers. It compares every read in
  `ReadId_Results_1024_500_LISA_2.txt` with `sim/expected_L1024_500_2.txt` (GEMA's
  output, `read True False Low High`). For every read the found/not-found flags must
  match. For the 490 found reads, Low and High must also match. For the 10 reads
  GEMA does not find, GEMA does not define Low and High (`-`).
* fuse prints some `Port ... is not connected` warnings, and ISim prints a few
  `blk_mem_gen_v7_3 WARNING: Address ... is outside range` lines from GEMA's block
  memories. Both are expected.

### How the cycle count is measured

The count is GEMA's own testbench clock counter `ccc`, unchanged from GEMA:
`ccc = ccc + 1` on **every rising clock edge from simulation time 0**. The
testbench prints it when the **500th result** has been written. It therefore
covers the whole batch:

1. reset (high from 5 ns to 35 ns, three clocks);
2. the configuration handshake (`NumOfReads = 500`, `NumOfChunks = 49`);
3. filling the read buffers;
4. mapping all 500 reads on the four cores;
5. the last result leaving the result collector.

Nothing is subtracted. The simulation stops at 496,130 ns, so 49,614 cycles × 10 ns = 496.1 µs.

## 2. Implementation

```bash
./impl/build.sh       # MAP seed 3, the reported run (about an hour)
./impl/build.sh 1     # another placement seed
```

What `build.sh` does:
* Top `mc_pins` with `NC = 4`, `POOL = 1` and `MCGEMA_NO_DEBUG_PORTS`, so no debug
  signal exists in the netlist.
* XST: `-opt_mode Speed -opt_level 1 -keep_hierarchy soft`.
* MAP: `-ol high -t <seed> -logic_opt off -register_duplication off -global_opt off`.
* PAR: `-ol high`, then TRCE.
* Results go to `impl_s<seed>_mc_pins/`, and the script prints the resource and timing summary.

`impl/mc_pins.ucf` contains:
* one clock constraint, `PERIOD 10 ns` on `Clk`;
* `Clk` on pin AD23, a clock-capable (MRCC) pin;
* `LVCMOS18` on every pin;
* two placement regions, cores 0-1 in the bottom half and cores 2-3 in the top half.

There is no board, so no other pin is fixed and no pin-to-register (OFFSET) budget
is set. The reported clock is the internal register-to-register clock with every
signal on a real IOB.

### Frequency per seed

Four placement seeds of the same netlist and constraints (post-PAR, TRCE):

| MAP seed | Minimum period | Fmax | Timing errors (setup / hold) |
|---|---|---|---|
| 1 | 10.100 ns | 99.010 MHz | 2 / 0 |
| 2 | 10.140 ns | 98.619 MHz | 118 / 0 |
| **3** | **10.000 ns** | **100.000 MHz** | **0 / 0** |
| 4 | 10.112 ns | 98.892 MHz | 8 / 0 |
| median | | 98.95 MHz | |

Seed 3 meets 100 MHz with no timing error, and `build.sh 3` reproduces it exactly
(same period, same resources). The other seeds land 1.0 to 1.4 % short. Place-and-route
noise between seeds is of that size, so 100 MHz is reached with this seed, not with
every seed.

### Resources (seed 3, from `top_map.mrp`)

| Resource | Used | Available | % |
|---|---|---|---|
| Slice registers | 24,319 | 508,400 | 4 % |
| Slice LUTs | 47,596 | 254,200 | 18 % |
| &nbsp;&nbsp;of which logic | 44,199 | | |
| &nbsp;&nbsp;of which memory (LUTRAM) | 1,696 | 90,600 | 1 % |
| Occupied slices | 17,121 | 63,550 | 26 % |
| Bonded IOBs | 466 | 500 | 93 % |
| RAMB36E1 | 393 | 795 | 49 % |
| RAMB18E1 | 86 | 1,590 | 5 % |
| DSP48E1 | 544 | 1,540 | 35 % |
| BUFG | 2 | 32 | 6 % |

Where they go (MAP "Utilization by Hierarchy"; BRAM counts RAMB36 and RAMB18 blocks
together, 393 + 86 = 479):

| Block | Slices | Registers | LUTs | LUTRAM | BRAM | DSP |
|---|---|---|---|---|---|---|
| GEMA cores, 4 × (unmodified) | 10,855 | 21,680 | 31,556 | 0 | 8 | 544 |
| Layer memories L0-L2, one shared copy | 4,110 | 60 | 10,075 | 0 | 471 | 0 |
| Layer arbiters, lane joins, muxes | 159 | 60 | 552 | 0 | 0 | 0 |
| Read buffers, 4 × | 624 | 280 | 2,425 | 1,696 | 0 | 0 |
| Channel pool (channels 1-2) | 663 | 1,256 | 1,837 | 0 | 0 | 0 |
| IIT ports, 2 × (channels 3-4) | 349 | 410 | 667 | 0 | 0 | 0 |
| Result collector | 106 | 308 | 297 | 0 | 0 | 0 |
| Write scheduler, staggered start, mc_top glue | 212 | 249 | 52 | 0 | 0 | 0 |

What the numbers say:
* **DSP48E1 (544)** are all inside the GEMA cores, 136 per core: the multipliers of
  the linear models in each core's model-index units. They grow linearly with NC.
* **BRAM (479)**: 471 hold the model of layers 0 to 2 (coefficients and
  prediction-error tables). It is **one copy**, shared by all cores through the layer
  arbiters, so it is the BRAM of a single GEMA. The other 8 are 2 per core:
  `Layer3_DS_L/H`, working buffers without initial contents that hold the data each
  core fetches from DRAM for layer 3.
* **LUTs** of the layer memories (10,075) are the output multiplexers of the large
  block-memory cascades generated by CoreGen.
* **LUTRAM (1,696)** is the storage of the four read buffers (424 each).
* **IOB (466)**: every functional mc_top signal is on a pin: configuration, read feed,
  result stream and the four memory channels. This is 93 % of the package; the
  debug outputs would not fit, which is why the macro removes them.
* The **management layer** (everything except the cores and the layer memories) is
  about 2,100 slices, 12 % of the design.

## The testbench: GEMA's LISA_TB.v and its 26 numbered changes

`sim/tb_fgema.v` starts from GEMA's own single-core testbench (`LISA_TB.v`, 903
lines). Every line outside the change markers is that file byte for byte (line
endings normalized from CRLF to LF). Every edit is inside a marker:

```
//===== MCGEMA CHANGE #n START : MODIFIED vs GEMA (k new line(s), replaces m) — reason =====
//       - GEMA had: <the GEMA line it replaces>
<new lines>
//===== MCGEMA CHANGE #n END =====
```

`ADDED vs GEMA` marks pure additions. `REMOVED vs GEMA` has only the `- GEMA had:`
lines. If you delete the new lines and un-comment every `- GEMA had:` line, you get
GEMA's `LISA_TB.v` back exactly (checked: 903 of 903 lines identical).

Unchanged from GEMA: the memory models of all four channels, data loading, clock
(10 ns), reset and the clock counter `ccc`. The testbench is written for rising clock
edges only and adds no hand-tuned delays.

| # | Kind | GEMA lines | Reason |
|---|---|---|---|
| 1 | ADDED | - | file header |
| 2 | MODIFIED | 4 | top renamed `tb_fgema`; `NC`, `POOL`, `FEEDW` as top-level parameters |
| 3 | MODIFIED | 19-20 | 500 reads |
| 4 | MODIFIED | 23-25 | read length 1024 nt |
| 5 | REMOVED | 27-34 | per-layer Start/End strobes are internal to each core; only GEMA's layer-timing profiler used them |
| 6 | REMOVED | 38 | mc_top has no Start input; the management layer starts the cores |
| 7 | MODIFIED | 41 | feed valid becomes a wire of the valid/ready feed |
| 8 | REMOVED | 44-45 | used only by GEMA's per-read memory-access log |
| 9 | MODIFIED | 70 | feed data: `FEEDW` chunks per transfer |
| 10 | REMOVED | 79-80 | GEMA's one-read feed registers; the feed cuts chunks from `Reads` directly |
| 11 | REMOVED | 102-103 | single-core status, not used |
| 12 | REMOVED | 109-121 | per-read chunk and memory-cycle counters of the single core (profiling) |
| 13 | REMOVED | 124-125 | per-read cycle counter and start flag of GEMA's end block |
| 14 | MODIFIED | 127-182 | `mc_top` instead of `LISA`: memory ports to GEMA's memory models, result stream to GEMA's result nets |
| 15 | REMOVED | 184-210 | binary-search counters on core-internal strobes (profiling) |
| 16 | MODIFIED | 238 | read set: L = 1024, 500 reads, 2 % errors |
| 17 | REMOVED | 253-254 | files of the memory-access log |
| 18 | MODIFIED | 257-259 | configuration for 500 reads of 1024 nt |
| 19 | REMOVED | 261-267 | Start pulse and end-block/profiling flags |
| 20 | REMOVED | 275-321 | per-layer timing profiler on core-internal strobes |
| 21 | MODIFIED | 324-393 | GEMA's end block (stop on the core's `Done`, profiling files) replaced by a no-progress watchdog |
| 22 | MODIFIED | 395-452 | read feed: configuration handshake, then a valid/ready feed, instead of GEMA's Finish/InputDataReceived feed |
| 23 | REMOVED | 466-582 | per-read memory profiling written at the single core's `Finish` |
| 24 | MODIFIED | 880 | result writer takes one result per clock while `result_valid` is high (results can come back to back) |
| 25 | MODIFIED | 882 | result file name follows the read set |
| 26 | MODIFIED | 886-900 | per-read result file (read number first) for the comparison; stop and print `ccc` when all results are back |

## Notes

* The cycle counts depend on GEMA's memory model in the testbench, which has no DRAM
  row behaviour. Keep it unchanged to compare with the numbers above.
* `mc_top.v` is produced by the FGEMA generator. In this copy three defaults are set
  to the reported configuration (`POOLHOLDFIX = 1`, `PIPEFEED = 1`,
  `POOLLOOKAHEAD = 1`); everything else is the generator's default.
* Every RTL file, IP wrapper, netlist and `.mif` in this package is byte-identical to
  the sources of the reported 100 MHz run.
