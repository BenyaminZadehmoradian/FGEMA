# FGEMA: four GEMA cores at 100 MHz

**FGEMA** runs several **unmodified** GEMA cores in parallel on one FPGA.
GEMA is an exact genome read mapper built on a learned index: a four-layer
prediction model (E-RMI) followed by a correction step and a prefetching block
that compares the rest of the read with the reference. FGEMA adds a management
layer around the GEMA cores (read buffers, write scheduler, staggered start,
result collector, shared layer memories, shared memory ports and a channel pool).

The reference is GEMA's original source. To run several cores, the GEMA core needed a
few changes, all in its interface: the layer memories are moved out of the core so
that one copy can be shared, the core gets stall inputs and start/end handshakes, and
it waits in one extra state before prefetching. What the core computes is GEMA's, and
every result is identical to GEMA's. Every change against GEMA is marked inside the
file it is in, the same way as the testbench (see "The GEMA core files" below).

This package holds exactly one configuration, the one that reaches 100 MHz:
**4 cores** on a Xilinx Kintex-7 `xc7k410t-3-fbg900`, ISE 14.7. Every file in it
is used, either by the simulation or by the implementation.

![FGEMA architecture](docs/fgema_architecture.svg)

Every module is documented in its own file, with code and figures: see
[docs/modules/README.md](docs/modules/README.md).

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
                           the GEMA core; every difference from GEMA's source is a
                           numbered marker inside the file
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
docs/       fgema_architecture.svg/.png (Fig. 1) and modules/: one document per module
            (modules/README.md is the index) and the figures, SVG + PNG
            fig02 mc_pins, fig03 mc_buffer, fig04 mc_sched, fig05 mc_start, fig06 mc_result,
            fig07 mc_queue, fig08 shared layer memories, fig09 mc_layer_arb/lane_join/mux,
            fig10 mc_portpool, fig11 mc_port, fig12 the GEMA core in FGEMA (changes vs GEMA
            in orange), fig13 where the GEMA core was changed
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

No formula: the number is read directly from GEMA's own testbench clock counter,
unchanged from GEMA (`LISA_TB.v`, line 270):

```verilog
reg [31:0] ccc = 0;
always @ (posedge Clk) ccc = ccc+1;      // every rising edge, from time 0
```

The clock period is 10 ns. The clock is set to 1 at time 0, which the simulator
counts as a rising edge, so the first count is at 0 ns.

**Where counting starts and where it stops:**

| Time | What happens | `ccc` |
|---|---|---|
| 0 ns | first rising edge; `Reset` is not set yet | 1 |
| 5 ns | `Reset` goes to 1 | |
| 10, 20, 30 ns | three edges with `Reset` = 1; the design is held in reset | 2, 3, 4 |
| 35 ns | `Reset` goes to 0 | |
| **40 ns** | **first edge out of reset**: the testbench raises `cfg_valid` (it sends nothing while `Reset` is 1) | 5 |
| 50 ns on | configuration taken (`NumOfReads = 500`, `NumOfChunks = 49`), then the read feed fills the buffers, the cores start one after another and map the reads | 6 … |
| 496,130 ns | the edge on which `result_valid` carries the **500th result**: the result writer prints `ccc` and stops the simulation | **49,614** |

The stop is in the result writer, on the same rising edge:

```verilog
always @ (posedge Clk) if (Finish)       // Finish = mc_top result_valid
  ... produced = produced + 1;
  if (produced >= NReads) begin           // NReads = 500
     $display("ALL PASS  (%0d results, %0d clocks)", produced, ccc); $stop;
```

So the count runs from the edge at 0 ns to the edge that takes the 500th result,
both included: 496,130 ns / 10 ns + 1 = 49,614. Nothing is subtracted.

* 4 of these cycles come before the design leaves reset (0, 10, 20, 30 ns).
  Counted from the first edge out of reset, the batch takes 49,610 cycles (0.008 %
  less).
* GEMA's own testbench uses the same reset (5 ns to 35 ns) and the same counter,
  so GEMA's number (162,578) contains the same 4 cycles. That number was not printed
  by `ccc`: the MCGEMA tools derived it from GEMA's stop time with the same rule,
  stop time / 10 ns + 1.
* `ccc` and the result writer both run on the same edge, and Verilog does not fix
  the order of two `always` blocks on one edge. ISim runs the counter first, so the
  last edge is counted; another simulator may print one less. This is GEMA's
  testbench as written.
* Run time at 100 MHz: 49,614 × 10 ns = 496.1 µs. The testbench clock is always
  10 ns, so the cycle count does not depend on the clock the build reaches.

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
| GEMA cores, 4 × | 10,855 | 21,680 | 31,556 | 0 | 8 | 544 |
| Shared model memories (groups L0-L2), one copy | 4,110 | 60 | 10,075 | 0 | 471 | 0 |
| Layer arbiters, lane joins, muxes | 159 | 60 | 552 | 0 | 0 | 0 |
| Read buffers, 4 × | 624 | 280 | 2,425 | 1,696 | 0 | 0 |
| Channel pool (channels 1-2) | 663 | 1,256 | 1,837 | 0 | 0 | 0 |
| IIT ports, 2 × (channels 3-4) | 349 | 410 | 667 | 0 | 0 | 0 |
| Result collector | 106 | 308 | 297 | 0 | 0 | 0 |
| Write scheduler, staggered start, mc_top glue | 212 | 249 | 52 | 0 | 0 | 0 |

What the numbers say:
* **DSP48E1 (544)** are all inside the GEMA cores, 136 per core: the multipliers of
  the linear models in each core's model-index units. They grow linearly with NC.
* **BRAM (479)**: 471 hold the model: the prediction-error (PEC) tables of layers 0-2
  and the coefficients (MC) of layers 1-3. They are grouped by the layer stage that
  reads them: the "L2" group is layer 2's PEC table plus layer 3's coefficients. It is
  **one copy**, shared by all cores through the layer arbiters, so it is the BRAM of a
  single GEMA. The other 8 are 2 per core:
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

### Critical path (seed 3)

TRCE, slow corner: the worst path has **0.000 ns slack** at 10 ns. It is 9.767 ns of
data path (11 logic levels) plus 0.198 ns clock skew and 0.035 ns clock uncertainty.
Only **1.43 ns (14.7 %) is logic; 8.34 ns (85.3 %) is wiring.**

```
core 0: ReadChunkManager/InputData_H_7           the read-chunk register of core 0 (fanout 41)
  -> core 0: Layer 2, PredictionCorrection_L2_H   22-bit compare (carry chain) of the read chunk
                                                  with the predicted data -> CorrectPrediction (fanout 104)
  -> core 0: corrected-prediction mux             next model index of layer 2, high lane
  -> mc_top: mx_NextMB_Index_H_L2                 the shared-memory mux: picks the core that holds layer 2
  -> NextMB_Index_H_L2 bit 12 (fanout 25)         address bit to the shared memory of layer 3's
                                                  coefficients (L2_B_Mem = Layer3_Coeff_B, read in layer 2)
  -> L2_B_Mem: CoreGen address decoder            selects one RAMB36 of the cascade
  -> RAMB36 enable (L2_B_Mem ramloop[29])         setup at the block RAM
```

The next path (slack 0.001 ns) has the same shape and ends on an address pin of the
layer-2 prediction-error table (`L2_DS`). It runs from core 0's read chunk, through
layer 2's correction, to the shared address mux `mx_ArrayAddress_L_L2`. One address bit
then fans out to 276 BRAM pins, with a single 3.15 ns wire from core 0 to the memory.

What sets the clock:

1. **Inside one clock cycle, a GEMA core computes a layer-2 memory address from the
   read chunk and sends it to the memory.** This is GEMA's own datapath; there is no
   register between the comparison and the BRAM.
2. **FGEMA adds one mux on that path** (the shared-memory mux in mc_top), so all four
   cores can use the one copy of the layer-2 memory.
3. **The memories layer 2 reads are large**: 423 block RAMs (`L2_DS` 138 for its PEC
   table, `L2_M_Mem` 207 and `L2_B_Mem` 78 for layer 3's coefficients), spread over
   the chip. Wherever a core is placed, some of these
   BRAMs are far away, so the address and enable wires are long. That is the 85 %
   route share.

The other seeds miss 100 MHz by 0.10 to 0.14 ns:
* Seeds 1 and 4 fail on the same kind of path: a core's read chunk -> layer 2 -> shared
  layer-2 memory (`L2_M_Mem`).
* Seed 2's worst path runs from the channel pool (`chan_b`) into a read buffer (-0.140 ns).

Cutting the core-to-memory path needs a register between the core's address and the memory, which
changes when the core sees its data (a GEMA core change, outside FGEMA), or a second
copy of these memories, which the rule "model memory BRAM = GEMA's" excludes.

## The GEMA core files

Each of the 16 GEMA core files in `rtl/` is marked against GEMA's original source
(`hardware/ise-projects/gema-singlecore`) in the testbench style:

```
//===== MCGEMA CHANGE #n START : MODIFIED vs GEMA (k new line(s), replaces m) — reason =====
//       - GEMA had: <the GEMA line it replaces>
<new lines>
//===== MCGEMA CHANGE #n END =====
```

* Change #1 is the file header.
* Every other change carries its reason, and every GEMA line it replaced or removed is
  quoted in full. Whitespace-only differences are marked too, as "whitespace only".
* If you delete the new lines and un-comment the `- GEMA had:` lines, you get GEMA's
  file back byte for byte (line endings normalized CRLF -> LF). This was checked for all
  16 files.

| File | Changes | of which whitespace only |
|---|---|---|
| LISA.v | 12 | 4 |
| LISA_Datapath.v | 10 | 4 |
| Layer0.v | 13 | 2 |
| Layer1.v | 16 | 1 |
| Layer2.v | 12 | 1 |
| Layer3.v | 9 | 0 |
| Prediction.v | 21 | 0 |
| PredictionCorrection.v | 6 | 1 |
| PredictionCorrection_L3.v | 3 | 0 |
| ReadChunkHandling.v | 8 | 1 |
| MemRangeDetrmination.v | 1 | 0 |
| MemRangeDetermination_L3.v | 2 | 1 |
| LISA_Controller.v, PredictionBlock.v, MemoryController.v, RightMost.v | 0 | - |
| **total** | **113** | **15** |

What the changes do, in groups:

1. **Shared layer memories.** In GEMA each layer instantiates its own memories. Here
   the memory instances and their wires are removed from Layer0-2, and the address,
   data and read-enable signals become module ports (Layer0-2, LISA_Datapath, LISA).
   mc_top then connects one copy of the memories to all cores through the layer
   arbiters and muxes.
2. **Stall inputs.** `Interrupt_L0..L3` hold a layer's state machine in its current
   state until the shared memory is granted. `Interrupt_per` does the same before
   prefetching. In this configuration the memory ports are tagged and
   `Interrupt_L3`/`Interrupt_per` are tied low.
3. **Handshakes to the management layer.**
   * `ip_start/ip_end` per layer and lane replace GEMA's `Search` ports and per-layer
     `End` strobes.
   * `Switch_start/Switch_end` mark the change from E-RMI to prefetching.
   * `Req` raises a resource request.
   * `Pip1` tells the staggered start that layer 1 has started.
4. **One extra state.** `ReadChunkHandling` waits in a new state `4'b1001` before it
   starts prefetching (it leaves when `Interrupt_per` is low), instead of going straight
   to `4'b0111`. This costs one clock per switch to prefetching.
5. **Declarations only** (IMP-IMPLICIT-01). Nets that GEMA used without declaring them
   are declared, as the 1-bit wires Verilog already inferred.
6. `begin/end` added around branches, and commented-out GEMA lines removed. No effect.

The management layer files (`mc_*.v`) and `impl/mc_pins.v` are new; GEMA has no
counterpart of them.

The CoreGen IP cores are the following:
* **Wrappers (`sim/ip/*.v`) and ROM contents (`*.mif`):** byte-identical to GEMA's.
* **Netlists (`impl/ip/*.ngc`):** regenerated from GEMA's CoreGen settings (`.xco`). The one exception is in `Layer3_Array_L`: three
  power-estimation fields (`port_b_clock`, `port_b_enable_rate`, `port_b_write_rate`),
  which change neither function nor size.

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
* The IP wrappers, netlists and `.mif` files are byte-identical to the sources of the
  reported 100 MHz run. The RTL differs from those sources only in comments: the change
  markers against GEMA. Rebuilding with `impl/build.sh 3` after the markers were added
  gives the same result again: 100.000 MHz, 0 timing errors, same resources.
