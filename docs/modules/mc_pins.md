# mc_pins — implementation top: mc_top's functional interface on package pins

`mc_pins` is the top module of the implementation run. It contains one `mc_top` and nothing else:
every functional port of `mc_top` (configuration, read feed, result stream and the four memory
interfaces) is wired straight to a package pin, two inputs are tied to constants, and the
observability outputs are left on wires that drive nothing. No logic is added. FGEMA needs it so that
MAP, PAR and TRCE see real IOBs: the reported 100 MHz is reached with all 466 functional signals on
pins of the `xc7k410t-3-fbg900`, not with `mc_top` hidden behind a few test pins. It is used only by
the implementation (`impl/build.sh`); the simulation instantiates `mc_top` directly. See
[Fig. 2](fig02_mc_pins.png), the source [impl/mc_pins.v](../../impl/mc_pins.v) and the constraints
[impl/mc_pins.ucf](../../impl/mc_pins.ucf).

![Fig. 2. mc_top on package pins (mc_pins), the implementation top](fig02_mc_pins.png)

## Where it sits

`mc_pins` is the XST top (`-top mc_pins`, [impl/build.sh:41](../../impl/build.sh)). It has one
instance, `core`, of `mc_top` ([impl/mc_pins.v:101](../../impl/mc_pins.v)). Because of that instance
name, every `mc_top` instance appears under `core/` in the netlist and in the UCF
(`core/cores[0].core` ... `core/cores[3].core`), and as `mc_pins/core` in the MAP report. The
architecture inside `core` is [Fig. 1](../fgema_architecture.png), described in [mc_top.md](mc_top.md).

| Pin / constant in mc_pins | mc_top port |
|---|---|
| `Clk`, `Reset` | `Clk`, `Reset` |
| constant `24'd9999999` | `N` |
| `NumOfReads`, `NumOfChunks`, `NInvalidBits`, `cfg_valid`, `error_ack` | same names |
| `cfg_ready`, `config_error` | same names |
| `fill_valid`, `fill_data`, `fill_ready` | same names |
| constant `{NC{1'b0}}` | `buf_ended` |
| `result_*` (9 signals) | same names |
| `gen_l_*`, `gen_h_*`, `ti_l_*`, `ti_h_*`, `Burst_*`, `BurstEnd_*`, `FirstWord_*` | same names |
| wires `buf_sel`, `config_error_code`, `error_valid`, `error_chunks`, `error_depth`, `error_result_count` (no load) | same names |

## Parameters

| Parameter | Value in this build | Meaning | Where set |
|---|---|---|---|
| `NC` | 4 | number of GEMA cores, passed to mc_top | default 4; also `-generics {NC=4 POOL=1}` in build.sh:46 |
| `POOL` | 1 | channel pool on/off, passed to mc_top | **default 0** in mc_pins.v; the build sets 1 through the generics. Synthesizing `mc_pins` without the generics would build POOL = 0, which is not the reported design |
| `FEEDW` | 1 | chunks per fill transfer; sets the width of `fill_data` (42 × FEEDW) | default |
| `RIDW` | 3 | width of `result_core`, same formula as in mc_top (`NC < 8` gives 3) | derived |

mc_pins passes only `NC`, `POOL` and `FEEDW` to mc_top (line 101). Every other mc_top parameter is
mc_top's default, including `RELFIN` = 1 (see [mc_top.md](mc_top.md#parameters)). The comment on
`POOL` (line 40) says that `impl/build.sh` passes `POOL=1`.

`impl/mc_pins.v:38-44`

```verilog
module mc_pins #(
    parameter NC    = 4,
    parameter POOL  = 0,         // impl/build.sh passes POOL=1 (and NC=4)
    parameter FEEDW = 1,
    // the same formula mc_top uses for its result_core width
    parameter RIDW  = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4
)(
```

## Ports

All ports are LVCMOS18 package pins (UCF lines 9-51). Widths at NC = 4, FEEDW = 1. The groups are
the ones drawn in Fig. 2.

| Group | Port | Dir | Width | mc_top port | Meaning |
|---|---|---|---|---|---|
| Clock / reset (2) | `Clk` | in | 1 | `Clk` | 10 ns clock, pin AD23 |
| | `Reset` | in | 1 | `Reset` | synchronous reset |
| Configuration (49) | `NumOfReads` | in | 32 | `NumOfReads` | reads in the batch |
| | `NumOfChunks` | in | 8 | `NumOfChunks` | chunks per read |
| | `NInvalidBits` | in | 5 | `NInvalidBits` | invalid bits of the first chunk |
| | `cfg_valid` | in | 1 | `cfg_valid` | configuration presented |
| | `cfg_ready` | out | 1 | `cfg_ready` | configuration taken on `cfg_valid && cfg_ready` |
| | `config_error` | out | 1 | `config_error` | a rejected length (kept on a pin so it stays visible) |
| | `error_ack` | in | 1 | `error_ack` | clears the error record |
| Read feed (44) | `fill_valid` | in | 1 | `fill_valid` | chunk valid |
| | `fill_data` | in | 42 | `fill_data` | one chunk |
| | `fill_ready` | out | 1 | `fill_ready` | chunk accepted on `fill_valid && fill_ready` |
| Results (79) | `result_valid` | out | 1 | `result_valid` | a result is on offer |
| | `result_ready` | in | 1 | `result_ready` | consumer takes it |
| | `result_id` | out | 16 | `result_id` | read number |
| | `result_core` | out | 3 | `result_core` | core 1..4 |
| | `result_chunks` | out | 8 | `result_chunks` | the core's chunk counter |
| | `result_low`, `result_high` | out | 24 + 24 | same | GEMA's Low, High |
| | `result_true`, `result_false` | out | 1 + 1 | same | GEMA's True, False |
| DRAM channel 1 (L) (93) | `gen_l_addr`, `gen_l_en` | out | 25 + 1 | same | address and read strobe |
| | `gen_l_data`, `gen_l_ready` | in | 66 + 1 | same | data word and ready |
| DRAM channel 2 (H) (93) | `gen_h_addr`, `gen_h_en`, `gen_h_data`, `gen_h_ready` | out, out, in, in | 25, 1, 66, 1 | same | as channel 1 |
| IIT interface L (50) | `ti_l_addr`, `ti_l_en`, `ti_l_data`, `ti_l_ready` | out, out, in, in | 24, 1, 24, 1 | same | "IIT Interface L" in Fig. 1 |
| IIT interface H (50) | `ti_h_addr`, `ti_h_en`, `ti_h_data`, `ti_h_ready` | out, out, in, in | 24, 1, 24, 1 | same | "IIT Interface H" in Fig. 1 |
| Burst sideband (6) | `Burst_L`, `BurstEnd_L`, `FirstWord_L`, `Burst_H`, `BurstEnd_H`, `FirstWord_H` | out | 1 each | same | GEMA's burst signals of channels 1 and 2 |

### Pin count

| Group | Pins | in / out |
|---|---|---|
| Clock / reset | 2 | 2 / 0 |
| Configuration | 49 | 47 / 2 |
| Read feed | 44 | 43 / 1 |
| Results | 79 | 1 / 78 |
| DRAM channel 1 (L) | 93 | 67 / 26 |
| DRAM channel 2 (H) | 93 | 67 / 26 |
| IIT interface L | 50 | 25 / 25 |
| IIT interface H | 50 | 25 / 25 |
| Burst sideband | 6 | 0 / 6 |
| **Total** | **466** | **277 / 189** |

The memory side is 292 pins (93 + 93 + 50 + 50 + 6). The pad report of the seed-3 build
(`impl_s3_mc_pins/top_pad.csv`) lists exactly 466 LVCMOS18 IOBs: 277 inputs and 189 outputs. MAP
reports 466 of 500 bonded IOBs (93 %). With `FEEDW` = 2 the feed alone would need 42 more pins.

### Tie-offs

`impl/mc_pins.v:101-112`

```verilog
    mc_top #(.NC(NC), .POOL(POOL), .FEEDW(FEEDW)) core (
        .Clk                (Clk),
        .Reset              (Reset),
        .N                  (24'd9999999),
        .NumOfReads         (NumOfReads),
        .NumOfChunks        (NumOfChunks),
        .NInvalidBits       (NInvalidBits),
        .fill_valid         (fill_valid),
        .fill_data          (fill_data),
        .fill_ready         (fill_ready),
        .buf_ended          ({NC{1'b0}}),
        .buf_sel            (buf_sel),
```

* `N` = 9,999,999: the index size of the 10 M-nt reference. It is fixed by the data structures, not
  by a run (header comment, lines 23-24). The testbench drives the same value
  (`24'b100110001001011001111111`, `sim/tb_fgema.v:363`). With a constant `N`, XST removes the
  constant bits of mc_top's `cfg_N_q` register (warnings Xst:1710 / Xst:1895 in `top.syr`).
* `buf_ended` = 0: "no more reads for this buffer" is never raised, as in the testbench.

### Outputs that go nowhere

`impl/mc_pins.v:93-99`

```verilog
    // observability outputs that do not go to pins
    wire [NC-1:0] buf_sel;
    wire [1:0]    config_error_code;
    wire          error_valid;
    wire [7:0]    error_chunks;
    wire [7:0]    error_depth;
    wire [31:0]   error_result_count;
```

`buf_sel` and the error-record details are observability. They are connected to these wires
(lines 111, 115, 116 and 118-120) and nothing reads the wires, so the logic that only feeds them can be removed by
synthesis. `config_error` stays on a pin.

The 39 per-core debug vectors of mc_top are not ports at all: `build.sh` defines
`MCGEMA_NO_DEBUG_PORTS` (build.sh:52), which turns them into internal wires of mc_top. Without the
macro they would be mc_top outputs that mc_pins leaves unconnected (header comment, lines 26-28);
they would still never reach a pin. They are 368 bits at NC = 4, which would not fit next to the 466
functional pins in a 500-IOB package.

## How it works

There is nothing to compute: mc_pins is a port list and one instance. The header states the rule:

`impl/mc_pins.v:35-35`

```verilog
//  No logic is added: every pin is wired straight to mc_top.
```

What makes the run meaningful is the constraint file and the build script.

### The UCF, line by line

`impl/mc_pins.ucf` is the exact constraint file of the reported run (64 lines):

`impl/mc_pins.ucf:1-10`

```text
# mc_pins.ucf -- the exact constraint file of the reported 100 MHz FGEMA build
# (NC=4, MAP seed 3): one 10 ns clock period, the clock on a clock-capable pin,
# LVCMOS18 on every pin (no other pin placement: there is no board), and two
# placement regions, one per pair of cores (cores 0-1 bottom half, 2-3 top half).
# The regions are written for NC=4.
NET "Clk" TNM_NET = "TN_Clk";
TIMESPEC TS_Clk = PERIOD "TN_Clk" 10.0 ns HIGH 50 %;
NET "Clk" LOC = "AD23";   # IO_L12P_T1_MRCC_12
NET "Clk" IOSTANDARD = LVCMOS18;
NET "Reset" IOSTANDARD = LVCMOS18;
```

* **Lines 1-5**: comments. They state the content and that the placement regions are written for NC = 4.
* **Line 6** puts the `Clk` net in a timing group `TN_Clk`.
* **Line 7** is the only timing constraint: `PERIOD` 10.0 ns, 50 % duty cycle, on every
  register-to-register path clocked by `Clk`. TRCE reports it as `TS_Clk = PERIOD TIMEGRP "TN_Clk"
  10 ns HIGH 50%` (`top.twr:28`).
* **Line 8** places `Clk` on pin AD23, `IO_L12P_T1_MRCC_12`, a multi-region clock-capable pin of bank 12.
  The pad report shows it as the only `LOCATED` pin; the other 465 are `UNLOCATED` (placed by the tools).
  MAP puts it on a global buffer (`Clk_BUFGP`).
* **Lines 9-51** set `IOSTANDARD = LVCMOS18` on every port, one line per port or bus (`<*>` = all bits).
  No drive strength or slew rate is given, so the defaults apply (the pad report shows 12 mA, SLOW for
  outputs).

| UCF lines | Ports |
|---|---|
| 9-10 | `Clk`, `Reset` |
| 11-17 | `NumOfReads<*>`, `NumOfChunks<*>`, `NInvalidBits<*>`, `cfg_valid`, `cfg_ready`, `config_error`, `error_ack` |
| 18-20 | `fill_valid`, `fill_data<*>`, `fill_ready` |
| 21-29 | `result_core<*>`, `result_chunks<*>`, `result_low<*>`, `result_high<*>`, `result_true`, `result_false`, `result_valid`, `result_ready`, `result_id<*>` |
| 30-35 | `Burst_L`, `BurstEnd_L`, `FirstWord_L`, `Burst_H`, `BurstEnd_H`, `FirstWord_H` |
| 36-39 | `gen_l_addr<*>`, `gen_l_en`, `gen_l_data<*>`, `gen_l_ready` |
| 40-43 | `gen_h_addr<*>`, `gen_h_en`, `gen_h_data<*>`, `gen_h_ready` |
| 44-47 | `ti_l_addr<*>`, `ti_l_en`, `ti_l_data<*>`, `ti_l_ready` |
| 48-51 | `ti_h_addr<*>`, `ti_h_en`, `ti_h_data<*>`, `ti_h_ready` |

* **Line 52** is empty.

`impl/mc_pins.ucf:53-64`

```text
INST "core/cores[0].core" AREA_GROUP = "AG_slot0";
INST "core/cores[1].core" AREA_GROUP = "AG_slot0";
AREA_GROUP "AG_slot0" RANGE = SLICE_X36Y0:SLICE_X161Y174;
AREA_GROUP "AG_slot0" RANGE = DSP48_X0Y0:DSP48_X10Y69;
AREA_GROUP "AG_slot0" RANGE = RAMB36_X0Y0:RAMB36_X9Y34;
AREA_GROUP "AG_slot0" RANGE = RAMB18_X0Y0:RAMB18_X9Y69;
INST "core/cores[2].core" AREA_GROUP = "AG_slot1";
INST "core/cores[3].core" AREA_GROUP = "AG_slot1";
AREA_GROUP "AG_slot1" RANGE = SLICE_X36Y175:SLICE_X161Y349;
AREA_GROUP "AG_slot1" RANGE = DSP48_X0Y70:DSP48_X10Y139;
AREA_GROUP "AG_slot1" RANGE = RAMB36_X0Y35:RAMB36_X9Y69;
AREA_GROUP "AG_slot1" RANGE = RAMB18_X0Y70:RAMB18_X9Y139;
```

* **Lines 53-54** put cores 0 and 1 (`core/cores[0].core`, `core/cores[1].core`, the `LISA` instances
  of [mc_top.v:1556](../../rtl/mc_top.v)) into area group `AG_slot0`.
* **Lines 55-58** give `AG_slot0` the bottom half of the device: slices X36-X161, rows Y0-Y174; DSP48
  X0-X10, Y0-Y69; RAMB36 X0-X9, Y0-Y34; RAMB18 X0-X9, Y0-Y69.
* **Lines 59-64** do the same for cores 2 and 3 in `AG_slot1`, the top half (slice rows Y175-Y349,
  DSP48 Y70-Y139, RAMB36 Y35-Y69, RAMB18 Y70-Y139).
* Only the four cores are constrained. The shared layer memories, the arbiters and muxes, the buffers,
  the pool and the ports have no area group and are placed freely. The pairing matches the channel pool,
  which puts cores 0-1 on DRAM channel 1 and cores 2-3 on DRAM channel 2 (README, "Configuration").

What the UCF does **not** contain: no `LOC` for any pin except `Clk`, no `OFFSET IN/OUT` (pin-to-register)
constraints and no I/O timing. There is no board, so pin positions and I/O budgets would be invented.
The reported clock is therefore the internal register-to-register clock with every signal on a real
IOB (README, section 2). TRCE analyses only `TS_Clk`; paths without a constraint, such as the
pad-to-register paths, are not reported (INFO:Timing:2752, `top.twr:18-20`).

MAP's per-group summary for the seed-3 build (`top_map.mrp`, "Area Group" sections):

| Area group | Cores | Occupied slices | Slice Reg | Slice LUTs | RAMB36 | DSP48E1 |
|---|---|---|---|---|---|---|
| `AG_slot0` | 0, 1 | 5,923 of 22,050 | 10,966 | 16,186 | 4 | 272 |
| `AG_slot1` | 2, 3 | 5,810 of 22,050 | 10,929 | 15,561 | 4 | 272 |

The 4 RAMB36 per group are the cores' own `Layer3_DS_L/H` buffers (2 per core, README "Resources").

### How build.sh uses mc_pins and the UCF

`impl/build.sh:17-31`

```bash
SEED=${1:-3}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
UCF=$(readlink -f "${2:-$ROOT/impl/mc_pins.ucf}")
OUT=$ROOT/impl_s${SEED}_$(basename "$UCF" .ucf)
rm -rf "$OUT" && mkdir -p "$OUT/ipcore_dir" "$OUT/xst/projnav.tmp"
cd "$OUT"

cp "$ROOT"/rtl/*.v "$ROOT"/impl/mc_pins.v .
# CoreGen wrappers of the 11 ROM IP cores: XST needs their module headers; the
# netlists themselves come from the .ngc files (-read_cores YES). The same
# wrappers serve the simulation, so they live in sim/ip/.
cp "$ROOT"/sim/ip/*.v .
cp "$ROOT"/impl/ip/*.ngc ipcore_dir/
cp "$ROOT"/impl/ip/*.ngc .
cp "$UCF" top.ucf
```

* `./impl/build.sh [SEED] [UCF]`: the first argument is the MAP seed (default 3), the second an
  alternative UCF (default `impl/mc_pins.ucf`).
* The output directory is `impl_s<SEED>_<ucf name>`, so the reported run is `impl_s3_mc_pins/`.
* `mc_pins.v` is copied next to the RTL and the IP wrappers; the UCF is copied as `top.ucf`.
* XST: `-top mc_pins`, `-generics {NC=4 POOL=1}`, `-define {MCGEMA_NO_DEBUG_PORTS}`, `-iobuf YES`
  (IO buffers inserted on every port), `-keep_hierarchy soft` (build.sh:41-52).
* NGDBuild reads the UCF (`-uc top.ucf`, build.sh:57). MAP (seed, `-ol high`, logic/register/global
  optimisation off), PAR (`-ol high`) and TRCE follow (build.sh:58-60). The script then prints the
  resource and timing lines (build.sh:63-64).

## Timing example

mc_pins has no state and no timing of its own: every pin is the mc_top port of the same name, through
an IOB. The cycle-level behaviour at these pins is the behaviour of mc_top's ports, shown in
[mc_top.md](mc_top.md#timing-example) (Fig. 20 and Fig. 21: configuration handshake, read feed,
result stream). The pads add delay outside the `PERIOD` constraint, which is not budgeted (no OFFSET
constraints).

## Behaviour in this build

* Active: the mc_top instance with NC = 4, POOL = 1, FEEDW = 1, without debug ports.
* Tied off: `N` = 9,999,999, `buf_ended` = 0.
* Unused outputs of mc_top: `buf_sel`, `config_error_code`, `error_valid`, `error_chunks`, `error_depth`,
  `error_result_count`.
* Not used in simulation: the testbench instantiates `mc_top`, not `mc_pins`. `./sim/run_sim.sh nodebug`
  simulates mc_top with the same macro, i.e. the RTL inside mc_pins.
* The header comment refers to `mc_system.v` (a wrapper with an LFSR input and an XOR output) as the
  reason this wrapper exists, and says itself that `mc_system.v` is part of the MCGEMA project, not of
  this package (`mc_pins.v:4-5`).

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed-3 build):

| Instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM/FIFO | DSP48E1 |
|---|---|---|---|---|---|---|
| `mc_pins/` (own / total) | 0 / 17,531 | 0 / 24,301 | 0 / 47,680 | 0 / 1,696 | 0 / 479 | 0 / 544 |

mc_pins itself uses nothing: all of it is `mc_pins/core` (mc_top). From the device summary of the same
report: 466 of 500 bonded IOBs (93 %), 2 of 32 BUFG: `Clk_BUFGP` and `Reset_BUFGP` (XST also put the
high-fanout `Reset` input on a global buffer; it appears in MAP's control-set table).

## Verification

* The netlist that mc_pins produces is the one that meets the 100 MHz `PERIOD` with 0 timing errors at
  MAP seed 3 (README, section 2, "Frequency per seed"). `./impl/build.sh 3` reproduces it.
* Functionally, the RTL under mc_pins (mc_top with `MCGEMA_NO_DEBUG_PORTS`) is checked by
  `./sim/run_sim.sh nodebug`: `ALL PASS (500 results, 49614 clocks)` and 500 of 500 reads identical to GEMA.
* mc_pins itself is not simulated: it contains no logic, only wiring and two constants (the testbench
  drives the same two constants). There is no post-route (timing) simulation in this package.

## Related

* [mc_top.md](mc_top.md) — what is inside `core`
* [mc_portpool.md](mc_portpool.md), [mc_port.md](mc_port.md) — what drives the memory pins
* [mc_buffer.md](mc_buffer.md), [mc_sched.md](mc_sched.md), [mc_result.md](mc_result.md) — the feed and result pins
* README: [2. Implementation](../../README.md#2-implementation), [Frequency per seed](../../README.md#frequency-per-seed),
  [Resources](../../README.md#resources-seed-3-from-top_mapmrp), [Critical path](../../README.md#critical-path-seed-3),
  [Memory interface](../../README.md#memory-interface)
