# gema_core — The GEMA core in FGEMA and every change against GEMA

FGEMA runs `NC = 4` copies of the GEMA core (`LISA` and the 15 files below it). The core
computes exactly what GEMA computes. To share one copy of the layer memories among the cores,
the core needed a few interface changes: the layer memories moved out of the core, the layers
got stall inputs, the core reports when it starts and ends a stage, and `ReadChunkHandling`
waits in one extra state before it starts prefetching. This page describes the core briefly,
then lists **every** change against GEMA's original source, file by file, and shows how you
can check the list yourself.

The reference is GEMA's original source, [GEMA_Core/](../../GEMA_Core/) in this repository
(2022-2023; the same files as `hardware/rtl/` of the MCGEMMA repository). It is **not** `hardware/ise-projects/gema-singlecore/`: that copy was
changed on 2025-02-21 for a layer-timing profiler (outputs `Start_L0..L3`, `End_L0..L3`,
`Search_*`) and is therefore not GEMA's original. Fig. 12 shows the core with the changes in
orange; Fig. 13 shows which files changed and in which way. The top source is
[rtl/LISA.v](../../rtl/LISA.v). A Persian walk-through of every change, with examples and
figures, is in [book/](../../book/README.md).

![Fig. 12. The GEMA core as used in FGEMA (one of NC)](fig12_gema_core.png)

[Fig. 12](fig12_gema_core.png): the GEMA core as used in FGEMA.

![Fig. 13. Where the GEMA core was changed for FGEMA](fig13_core_changes.png)

[Fig. 13](fig13_core_changes.png): the core files and the kind of change. The counts in the
figure date from before the 2026-11-28 clean-up; the counts in section 2 below are current.

## 1. GEMA's core in brief

GEMA maps one read at a time. A read is cut into 42-bit chunks (`DW = 42`, 21 nucleotides).
For each chunk the core runs two steps:

1. **E-RMI** (the learned index, `LISA_Datapath`): four layers, `Layer0` to `Layer3`. Each layer
   computes a prediction `M·x + B` with DSP multipliers (the "MIC" boxes in Fig. 12; registers
   `MultResultReg_L/H` and `AdderResultReg_L/H` in `Layer0.v`) and then corrects it with a
   `PredictionCorrection` unit (the "PEC" boxes). The correction reads the layer's
   prediction-error table (`ArrayData`), finds the right index, and reads the coefficients
   `M`, `B` of the next layer at that index (`NextMB_Index`, `NextLayer_M/B`). Layers 0-2 keep
   their tables in block RAM ("PMM" in Fig. 12). Layer 3 ("PML") gets its data from DRAM through
   `MemoryController`, in bursts, into two small working buffers `Layer3_DS_L/H`.
   Every layer works on two lanes at once, **L** (low bound) and **H** (high bound) of the
   range of matching positions; each lane has its own `PredictionCorrection` unit and its own
   port of the dual-port memories.
2. **Prefetching** (`Prediction`, with two `PredictionBlock`s, one per lane): when the range
   is narrow enough (`OneDifference | EqualRange`) and chunks remain, the rest of the read is
   compared with the reference fetched from DRAM and the IIT interfaces, instead of running
   E-RMI for every remaining chunk.

`ReadChunkHandling` (instance `ReadChunkManager`) is the read-level state machine: it takes
chunks from the read feed, starts E-RMI per chunk (`StartProcess`), decides after each chunk
(found / not found / next chunk / prefetch), starts prefetching (`StartDataFetching`) and
reports the result (`Finish`, `True`, `False`, `OutLow`, `OutHigh`). `LISA_Controller`
(instance `Controller`) steps the four layers in order (`Start_L0..L3`, `LoadMB_L0..L3`).
`PredictionState` (set by `ReadChunkHandling`) switches the DRAM channel outputs of the core
between E-RMI (layer 3) and prefetching (`LISA.v:256-263`).

The core uses GEMA's four memory interfaces unchanged: DRAM channel 1 (L) and DRAM channel 2 (H)
(`Address_L/H`, `MemData_L/H`, `Burst_L/H`, `BurstEnd_L/H`), and IIT interface L and IIT
interface H (`TIAddressReg_L/H`, `TransformedIndex_L/H`), drawn as channels 1-4 in Fig. 1. In
FGEMA these core ports go to the channel pool and the IIT ports
([mc_portpool.md](mc_portpool.md), [mc_port.md](mc_port.md)), not straight to pins.
`FirstWord_L/H` are outputs of `LISA` that GEMA never drives (its connections are commented out
in GEMA's `LISA.v`); FGEMA keeps them exactly so.

### Hierarchy (instance names as in the MAP report)

```
LISA                         (rtl/LISA.v)            instance mc_top: cores[i].core
├── Controller               LISA_Controller.v
├── Datapath                 LISA_Datapath.v         E-RMI
│   ├── L0, L1, L2           Layer0.v, Layer1.v, Layer2.v
│   │   └── PredictionCorrection_Lk_L / _H   PredictionCorrection.v
│   │       ├── MemRangeDet  MemRangeDetrmination.v
│   │       └── IndexCons    RightMost.v
│   ├── L3                   Layer3.v                (+ Layer3_DS_L/H: Layer3_Array_L/H IP, 1 BRAM each)
│   │   └── PredictionCorrection_L3_L / _H   PredictionCorrection_L3.v
│   │       ├── MemRangeDet_L3  MemRangeDetermination_L3.v
│   │       └── IndexCons    RightMost.v
│   └── MemController        MemoryController.v      layer-3 DRAM bursts
├── ReadChunkManager         ReadChunkHandling.v
└── Predictor                Prediction.v            prefetching
    └── PredictionBlock_L / _H   PredictionBlock.v
```

What moved out: in GEMA, `Layer0` instantiated `Layer0_DataStructure`, `Layer1_Coeff_M` and
`Layer1_Coeff_B`; `Layer1` instantiated `Layer1_DataStructure`, `Layer2_Coeff_M/B`; `Layer2`
instantiated `Layer2_DataStructure`, `Layer3_Coeff_M/B`. These nine IP instances are now in
mc_top, once for all cores (`mc_top.v:1123-1211`, see [mc_layer_arb.md](mc_layer_arb.md) and
Fig. 8). `Layer3_Array_L/H` stay inside every core (2 BRAM per core).

## Where it sits

mc_top instantiates the core `NC` times in one generate loop, `mc_top.v:1497-1615`
(instance `cores[gi].core`, `LISA` at `mc_top.v:1498`). See Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)). GEMA's own ports (feed, result,
memory channels) are connected as described in [mc_top.md](mc_top.md). The ports that are
**new** against GEMA are connected as follows:

| signal in mc_top | core port | source / sink in mc_top | used in this build? |
|---|---|---|---|
| `Interrupt_L0_v[gi]` | `Interrupt_L0` | `stall_L0_sh` of `arb_L0` (`mc_top.v:715`) | yes |
| `Interrupt_L1_v[gi]` | `Interrupt_L1` | `stall_L1_sh` of `arb_L1` (`mc_top.v:742`) | yes |
| `Interrupt_L2_v[gi]` | `Interrupt_L2` | `.stall` of `arb_L2` (`mc_top.v:763`) | yes |
| `Interrupt_L3_v[gi]` | `Interrupt_L3` | `0` because `TAGGED = 1` (`mc_top.v:797`) | tied to 0 |
| `Interrupt_per_v[gi]` | `Interrupt_per` | `= Interrupt_L3_v` (`mc_top.v:801`) | tied to 0 |
| `ip_start_L0_v` .. `ip_start_L2_v` | `ip_start_L0..L2` | `.req` of `arb_Lk` and `.clear` of `join_Lk` (`mc_top.v:698, 707`, ...); `ip_start_L1_v` also releases the next core in `mc_start` (`.l1_start`, `mc_top.v:624`) | yes |
| `ip_start_L3_v` | `ip_start_L3` | `.req` of `arb_L3` (with `Switch_start_v`) and `.clear` of `join_L3` (`mc_top.v:775, 790`) | yes (arbiter stall masked) |
| `ip_end_L_Lk_v`, `ip_end_H_Lk_v` (k = 0..3) | `ip_end_L_Lk`, `ip_end_H_Lk` | `.end_l/.end_h` of `join_Lk` (`mc_top.v:699`, ...) | yes |
| `Switch_start_v` | `Switch_start` | `.req` of `arb_L3` (`mc_top.v:790`) | arbiter stall masked |
| `Switch_end_v` | `Switch_end` | `.rel` of `arb_L3` (`mc_top.v:791`) | arbiter stall masked |
| `Start_v[gi]` | `Start` (GEMA port) | `.start` of `mc_start` (`mc_top.v:625`) | yes |
| `ArrayAddress_*_Lk_v`, `MemReadEn_*_Lk_v`, `NextMB_Index_*_Lk_v`, `ReadNextMB_*_Lk_v` (k = 0..2) | same names | the shared-memory muxes `mx_*` (`mc_mux`) | yes |
| `ArrayData_*_Lk`, `NextLayer_M/B_*_Lk` (k = 0..2) | same names | outputs of the shared memories | yes |

Every new port has a user in mc_top. Signals that had none were removed on 2026-11-28 (see
"Removed in the 2026-11-28 clean-up" below). The `*_v` debug outputs of mc_top exist only
without `MCGEMA_NO_DEBUG_PORTS` (`mc_top.v:102`); the implementation defines the macro.

## Parameters

`LISA` keeps all of GEMA's parameters and values. It adds the width parameters
`MW_out_L0..L2` and `BW_out_L0..L2` for the new `NextLayer_M/B_*` memory ports. mc_top passes
its own copies (`mc_top.v:64-88`), which have the same values as the `LISA` defaults, so
nothing is overridden in this build.

| parameter | value | meaning | note |
|---|---|---|---|
| `Precision` | 6 | fraction bits of the linear models | GEMA |
| `ADW`, `DW` | 66, 42 | array-data width, chunk width | GEMA |
| `NBDW`, `NBNC`, `NBNR` | 5, 8, 32 | widths of invalid-bit count, chunk count, read count | GEMA |
| `AIW_L0..L3`, `MIW` | 9, 13, 17, 8, 24 | index widths per layer, genome index width | GEMA |
| `MW_Lk`, `BW_Lk` | 88; 11, 61, 67, 74 | coefficient widths per layer | GEMA |
| `MW_out_L0..L2`, `BW_out_L0..L2` | 88; 61, 67, 74 | widths of the new `NextLayer_M/B_*` ports | new in `LISA.v` and `LISA_Datapath.v` |

No parameter selects GEMA or FGEMA behaviour inside the core; every change is always built.

## Ports

GEMA's ports are all kept, with the same names and widths. These are added:

| change | ports |
|---|---|
| added inputs | `Interrupt_L0`, `Interrupt_L1`, `Interrupt_L2`, `Interrupt_L3`, `Interrupt_per` |
| added memory ports (k = 0, 1, 2) | inputs `ArrayData_L_Lk`, `ArrayData_H_Lk`, `NextLayer_M_L_Lk`, `NextLayer_B_L_Lk`, `NextLayer_M_H_Lk`, `NextLayer_B_H_Lk`; outputs `ArrayAddress_L_Lk`, `ArrayAddress_H_Lk`, `NextMB_Index_L_Lk`, `NextMB_Index_H_Lk`, `MemReadEn_L_Lk`, `MemReadEn_H_Lk`, `ReadNextMB_L_Lk`, `ReadNextMB_H_Lk` |
| added report outputs | `ip_start_L0`, `ip_start_L1`, `ip_start_L2`, `ip_start_L3`, `ip_end_L_Lk`, `ip_end_H_Lk` (k = 0..3), `Switch_start`, `Switch_end` |
| removed | none |

Inside the core, every layer keeps GEMA's unused `Init` input (its connection in `LISA_Datapath`
is commented out in GEMA, and stays so); `Interrupt_Lk` is added next to it. `PredictionCorrection` and `PredictionCorrection_L3` get the output `ip_end`.

## 2. Every change against GEMA

### Counting and reading the tables

Every change is a marker block in the file, placed only around what changed: a GEMA line is
never edited just to make room for a new item (a new port goes in front of GEMA's last port, so
GEMA's line keeps its text; a new signal gets its own reset line instead of joining GEMA's reset
list). A line is `MODIFIED` only when its content really changes (a renamed net, a sensitivity
list, a new next state).

```
//===== MCGEMA CHANGE #n START : MODIFIED vs GEMA (k new line(s), replaces m) — reason =====
//       - GEMA had: <the GEMA line it replaces>
<new lines>
//===== MCGEMA CHANGE #n END =====
```

`ADDED` blocks have only new lines; `REMOVED` blocks (written `#n : REMOVED`, without
`START`) have only `- GEMA had:` lines. Change #1 of every file is the file header (an `ADDED`
comment block, lines 1-9). Differences in whitespace only (indentation, blank lines) are not
changes: those lines carry GEMA's exact text, so they need no marker. The tables below are
generated from the markers: "lines in rtl file" runs from the `START` line to the `END` line of
the block; "GEMA lines replaced" are the line numbers in GEMA's original file that the
`- GEMA had:` lines reproduce (for `ADDED` blocks: the GEMA line after which the new lines sit).
The reason column is the marker text, unchanged.

Summary (without the header block; the six files not listed have no change at all):

| file | changes | ADDED | MODIFIED | REMOVED |
|---|---|---|---|---|
| LISA.v | 12 | 12 | 0 | 0 |
| LISA_Datapath.v | 17 | 17 | 0 | 0 |
| Layer0.v | 18 | 9 | 5 | 4 |
| Layer1.v | 17 | 9 | 5 | 3 |
| Layer2.v | 18 | 9 | 5 | 4 |
| Layer3.v | 9 | 8 | 1 | 0 |
| Prediction.v | 3 | 3 | 0 | 0 |
| PredictionCorrection.v | 3 | 3 | 0 | 0 |
| PredictionCorrection_L3.v | 3 | 3 | 0 | 0 |
| ReadChunkHandling.v | 7 | 4 | 3 | 0 |
| **total (10 files)** | **107** | **77** | **19** | **11** |

### LISA.v (core top)

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 41-45 | none (added after GEMA line 31) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 3 | ADDED | 49-53 | none (added after GEMA line 34) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 4 | ADDED | 57-61 | none (added after GEMA line 37) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 5 | ADDED | 68-74 | none (added after GEMA line 43) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 6 | ADDED | 90-137 | none (added after GEMA line 58) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 7 | ADDED | 160-175 | none (added after GEMA line 80) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it; stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 8 | ADDED | 312-317 | none (added after GEMA line 216) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 9 | ADDED | 335-382 | none (added after GEMA line 233) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 10 | ADDED | 403-416 | none (added after GEMA line 253) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 11 | ADDED | 432-434 | none (added after GEMA line 268) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 12 | ADDED | 465-467 | none (added after GEMA line 298) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 13 | ADDED | 517-519 | none (added after GEMA line 347) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |

In short: the new ports (#2-#7), and the new ports passed to `LISA_Datapath` (#8-#10),
`ReadChunkHandling` (#11, #12) and `Prediction` (#13).

### LISA_Datapath.v (E-RMI)

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 38-42 | none (added after GEMA line 28) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 3 | ADDED | 46-50 | none (added after GEMA line 31) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 4 | ADDED | 54-57 | none (added after GEMA line 34) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 5 | ADDED | 64-69 | none (added after GEMA line 40) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 6 | ADDED | 87-134 | none (added after GEMA line 57) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 7 | ADDED | 155-168 | none (added after GEMA line 77) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 8 | ADDED | 252-254 | none (added after GEMA line 160) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 9 | ADDED | 269-286 | none (added after GEMA line 174) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 10 | ADDED | 294-298 | none (added after GEMA line 181) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 11 | ADDED | 315-317 | none (added after GEMA line 197) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 12 | ADDED | 332-349 | none (added after GEMA line 211) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 13 | ADDED | 357-361 | none (added after GEMA line 218) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 14 | ADDED | 378-380 | none (added after GEMA line 234) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 15 | ADDED | 395-412 | none (added after GEMA line 248) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 16 | ADDED | 420-424 | none (added after GEMA line 255) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 17 | ADDED | 440-442 | none (added after GEMA line 270) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 18 | ADDED | 483-487 | none (added after GEMA line 310) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |

In short: the new ports (#2-#7), and the layer instances pass them through: `Interrupt_Lk`, the
memory ports, `ip_start_Lk` and `ip_end` (#8-#16 for layers 0-2, #17, #18 for layer 3).

### Layer0.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 43-45 | none (added after GEMA line 33) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 3 | ADDED | 60-77 | none (added after GEMA line 47) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 4 | ADDED | 85-89 | none (added after GEMA line 54) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 5 | REMOVED | 108-113 | 73-76 | layer memory wires removed: the same signals are now module ports |
| 6 | REMOVED | 128-137 | 91-98 | layer memory wires removed: the same signals are now module ports |
| 7 | REMOVED | 140-143 | 101-102 | layer memory wires removed: the same signals are now module ports |
| 8 | MODIFIED | 177-188 | 136-140 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 9 | ADDED | 192-194 | none (added after GEMA line 143) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 10 | MODIFIED | 218-229 | 167-171 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 11 | ADDED | 233-235 | none (added after GEMA line 174) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 12 | REMOVED | 237-274 | 176-211 | layer memory instance removed: the memory now lives in mc_top and is shared by the cores |
| 13 | MODIFIED | 295-300 | 232-233 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 14 | MODIFIED | 305-310 | 238-239 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 15 | MODIFIED | 393-396 | 322 | stall input from mc_top: the core waits here while another core holds the shared layer |
| 16 | ADDED | 398-400 | none (added after GEMA line 323) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 17 | ADDED | 411-413 | none (added after GEMA line 333) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 18 | ADDED | 418-422 | none (added after GEMA line 337) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 19 | ADDED | 424-426 | none (added after GEMA line 338) | closes the stall if/else of the change just above |

### Layer1.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 43-45 | none (added after GEMA line 33) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 3 | ADDED | 60-77 | none (added after GEMA line 47) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 4 | ADDED | 85-89 | none (added after GEMA line 54) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 5 | REMOVED | 108-113 | 73-76 | layer memory wires removed: the same signals are now module ports |
| 6 | REMOVED | 128-137 | 91-98 | layer memory wires removed: the same signals are now module ports |
| 7 | MODIFIED | 177-188 | 138-142 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 8 | ADDED | 192-194 | none (added after GEMA line 145) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 9 | MODIFIED | 218-229 | 169-173 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 10 | ADDED | 233-235 | none (added after GEMA line 176) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 11 | REMOVED | 237-275 | 178-214 | layer memory instance removed: the memory now lives in mc_top and is shared by the cores |
| 12 | MODIFIED | 296-301 | 235-236 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 13 | MODIFIED | 307-312 | 242-243 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 14 | MODIFIED | 395-398 | 326 | stall input from mc_top: the core waits here while another core holds the shared layer |
| 15 | ADDED | 400-402 | none (added after GEMA line 327) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 16 | ADDED | 413-415 | none (added after GEMA line 337) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 17 | ADDED | 420-424 | none (added after GEMA line 341) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 18 | ADDED | 426-428 | none (added after GEMA line 342) | closes the stall if/else of the change just above |

### Layer2.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 43-45 | none (added after GEMA line 33) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 3 | ADDED | 60-77 | none (added after GEMA line 47) | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 4 | ADDED | 85-89 | none (added after GEMA line 54) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 5 | REMOVED | 108-113 | 73-76 | layer memory wires removed: the same signals are now module ports |
| 6 | REMOVED | 128-138 | 91-99 | layer memory wires removed: the same signals are now module ports |
| 7 | REMOVED | 141-144 | 102-103 | layer memory wires removed: the same signals are now module ports |
| 8 | MODIFIED | 178-189 | 137-141 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 9 | ADDED | 193-195 | none (added after GEMA line 144) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 10 | MODIFIED | 219-230 | 168-172 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 11 | ADDED | 234-236 | none (added after GEMA line 175) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 12 | REMOVED | 238-274 | 177-211 | layer memory instance removed: the memory now lives in mc_top and is shared by the cores |
| 13 | MODIFIED | 295-300 | 232-233 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 14 | MODIFIED | 306-311 | 239-240 | layer memory moved out to mc_top so that all cores share one copy; its signals become ports |
| 15 | MODIFIED | 395-398 | 324 | stall input from mc_top: the core waits here while another core holds the shared layer |
| 16 | ADDED | 400-402 | none (added after GEMA line 325) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 17 | ADDED | 413-415 | none (added after GEMA line 335) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 18 | ADDED | 420-424 | none (added after GEMA line 339) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 19 | ADDED | 426-428 | none (added after GEMA line 340) | closes the stall if/else of the change just above |

`Layer0`, `Layer1` and `Layer2` change in the same way: the port list (memory ports,
`Interrupt_Lk`, `ip_start_Lk`, `ip_end_L/H_Lk`), the internal memory wires and the three memory
instances removed, the `PredictionCorrection` connections renamed to the ports, and the stall
and `ip_start_Lk` in the state machine. The three files have the same changes in the same order
and with the same reasons (Layer1 has one wire block less to remove, because GEMA's Layer1 has
one wire block less).

### Layer3.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 42-44 | none (added after GEMA line 32) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 3 | ADDED | 85-89 | none (added after GEMA line 72) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top; ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 4 | ADDED | 181-183 | none (added after GEMA line 163) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 5 | ADDED | 220-222 | none (added after GEMA line 199) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 6 | MODIFIED | 357-360 | 334 | stall input from mc_top: the core waits here while another core holds the shared layer |
| 7 | ADDED | 362-364 | none (added after GEMA line 335) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 8 | ADDED | 376-378 | none (added after GEMA line 346) | ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top |
| 9 | ADDED | 382-386 | none (added after GEMA line 349) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 10 | ADDED | 388-390 | none (added after GEMA line 350) | closes the stall if/else of the change just above |

`Layer3` keeps its memories (`Layer3_DS_L/H`). It gets `Interrupt_L3` next to GEMA's unused
`Init` (#2), `ip_start_L3` and `ip_end_L/H_L3` (#3-#5, #7, #8), and the same hold in state
`3'b010` (#6, #9, #10).

### Prediction.v (prefetching)

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 59-61 | none (added after GEMA line 49) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 3 | ADDED | 251-253 | none (added after GEMA line 238) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 4 | ADDED | 413-416 | none (added after GEMA line 397) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |

The three changes add one output, `Switch_end`, set in the last prefetch state. No state
transition changes.

### PredictionCorrection.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 55-57 | none (added after GEMA line 45) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 3 | ADDED | 294-296 | none (added after GEMA line 281) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 4 | ADDED | 401-403 | none (added after GEMA line 385) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |

### PredictionCorrection_L3.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 58-60 | none (added after GEMA line 48) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 3 | ADDED | 235-237 | none (added after GEMA line 222) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |
| 4 | ADDED | 301-303 | none (added after GEMA line 285) | ip_end: one-clock pulse when this lane is corrected; mc_top releases the layer when both lanes have sent it |

### ReadChunkHandling.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 24-26 | none (added after GEMA line 14) | stall input from mc_top: the core waits here while another core holds the shared layer |
| 3 | ADDED | 57-59 | none (added after GEMA line 44) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 4 | MODIFIED | 378-381 | 363 | stall input from mc_top: the core waits here while another core holds the shared layer |
| 5 | ADDED | 384-386 | none (added after GEMA line 365) | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 6 | MODIFIED | 450-453 | 429 | stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter |
| 7 | MODIFIED | 457-460 | 433 | goes to the new wait state 4'b1001 (next change) instead of straight to the prefetching state 4'b0111 |
| 8 | ADDED | 484-495 | none (added after GEMA line 456) | new wait state 4'b1001 before prefetching: it holds while Interrupt_per = 1 (stall from mc_top), then starts data fetching and goes to 4'b0111 as GEMA does |

## 3. What the changes do

Code is quoted exactly; the `- GEMA had:` lines are GEMA's code.

### (a) Layer memories moved out to ports

In GEMA every layer holds its own memories. For example `Layer0` instantiated the layer-0
prediction-error table and the layer-1 coefficients. In FGEMA these instances are kept only as
`- GEMA had:` comments (Layer0 #12),
`rtl/Layer0.v:240-249`:

```verilog
//       - GEMA had: Layer0_DataStructure Layer0_DS(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (MemReadEn_L),
//       - GEMA had:   .addra (ArrayAddress_L),
//       - GEMA had:   .douta (ArrayData_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (MemReadEn_H),
//       - GEMA had:   .addrb (ArrayAddress_H),
//       - GEMA had:   .doutb (ArrayData_H)
//       - GEMA had: );
```

The same memory, with the same ports, now sits once in mc_top,
`rtl/mc_top.v:1123-1127`:

```verilog
    Layer0_DataStructure L0_DS (
        .clka (Clk), .ena (MemReadEn_L_L0), .addra (ArrayAddress_L_L0),
        .douta (ArrayData_L_L0),
        .clkb (Clk), .enb (MemReadEn_H_L0), .addrb (ArrayAddress_H_L0),
        .doutb (ArrayData_H_L0));
```

The wires that connected the memory inside the layer become ports with a layer suffix
(`ArrayData_L` becomes `ArrayData_L_L0`, `NextLayer_M_L` becomes `NextLayer_M_L_L0`, ...); the
wire declarations are removed (Layer0 #5-#7) and the `PredictionCorrection` connections are
renamed (Layer0 #8, #10, #13, #14). The `PredictionCorrection` units themselves are unchanged in this
respect: they still drive `ArrayAddress`, `MemReadEn`, `NextMB_Index`, `ReadNext_MB` and read
`ArrayData` exactly as in GEMA. The memory latency seen by the core is the IP's own read latency
plus the mc_top mux on the address path ([mc_mux.md](mc_mux.md)); there is no register in between
(see the critical path in [README](../../README.md#critical-path-seed-3)).

### (b) Stall inputs `Interrupt_L0..L3` and `Interrupt_per`

Because one memory copy serves all cores, a core may only start a layer's correction when it
owns that layer's memory. Each layer state machine therefore holds in state `3'b010` while its
`Interrupt_Lk` is 1 ([Fig. 46](fig46_layer_fsm.png)).
`rtl/Layer0.v:393-426`:

```verilog
//===== MCGEMA CHANGE #15 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from mc_top: the core waits here while another core holds the shared layer =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L0) begin
//===== MCGEMA CHANGE #15 END =====
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top =====
	ip_start_L0 <= 1'b0;
//===== MCGEMA CHANGE #16 END =====
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top =====
		ip_start_L0   <= 1'b1;
//===== MCGEMA CHANGE #17 END =====
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadAR  <= 1'b1;
//===== MCGEMA CHANGE #18 START : ADDED vs GEMA (3 line(s)) — stall input from mc_top: the core waits here while another core holds the shared layer =====
		if(Interrupt_L0) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #18 END =====
		N_State <= 3'b011;
//===== MCGEMA CHANGE #19 START : ADDED vs GEMA (1 line(s)) — closes the stall if/else of the change just above =====
		end
//===== MCGEMA CHANGE #19 END =====
```

The states are: `3'b000` idle; `3'b001` load the product `M·x` (`LoadMR`); `3'b010` load the
sum (`LoadAR`); `3'b011` start the two `PredictionCorrection` units (`StartProcess`);
`3'b100` wait until both lanes are corrected or out of range; `3'b101` one lane is done, wait for
the other. The hold is placed in `3'b010`, **before** `StartProcess`, so a waiting core has not
touched the shared memory yet. While the state holds, `LoadAR` stays 1 and reloads
`AdderResultReg_L/H` from inputs that do not change (`MultResultReg` and `B` load only on
`LoadMR`/`LoadMB`), so the held value is the same. `Layer1.v` (#14-#18), `Layer2.v` (#15-#19)
and `Layer3.v` (#6-#10) are the same code with `Interrupt_L1/L2/L3`.

`ReadChunkHandling` gets `Interrupt_per` for the same purpose before prefetching (group (d)).

In this build (`TAGGED = 1`) mc_top ties `Interrupt_L3` and `Interrupt_per` to 0,
`rtl/mc_top.v:797-801`:

```verilog
    assign Interrupt_L3_v = (TAGGED != 0) ? {NC{1'b0}} : arb_L3_stall;

    // The prefetch stage waits on the same token, at ReadChunkHandling state
    // 4'b1001. With TAGGED=1 there is no token and both stalls are 0.
    assign Interrupt_per_v = Interrupt_L3_v;
```

So only `Interrupt_L0`, `Interrupt_L1` and `Interrupt_L2` can ever be 1. The DRAM and IIT
channels are shared through tagged ports instead ([mc_portpool.md](mc_portpool.md),
[mc_port.md](mc_port.md)).

### (c) Reports to mc_top: `ip_start`/`ip_end`, `Switch_start`/`Switch_end`

* **`ip_start_Lk`** (k = 0..3): a one-clock pulse in state `3'b001` of layer k (Layer0 #17
  above). Every chunk passes `3'b001` in every layer (`3'b000` goes to `3'b001` on `Start`), so
  the pulse comes once per layer per chunk. It is the request to `mc_layer_arb arb_Lk` (`.req`)
  and clears `mc_lane_join join_Lk`. The arbiter takes it at the next edge, so its stall is
  valid while the layer sits in `3'b010`. `ip_start_L1` has a second user: `mc_start` releases
  core i+1 on the first `ip_start_L1` of core i ([mc_start.md](mc_start.md)).
* **`ip_end_L_Lk`, `ip_end_H_Lk`**: one pulse per lane from the lane's correction unit, in its
  last state, the same clock as `Corrected` (PredictionCorrection #4,
  `rtl/PredictionCorrection.v:401-403`; PredictionCorrection_L3 #4).
  mc_top joins the two lanes (`join_Lk`) and releases the layer when both have ended
  ([mc_lane_join.md](mc_lane_join.md)), or, for layers 0-2 with `RELFIN = 1`, at the latest on
  the core's `Finish` (a lane that leaves through a range violation sends no `ip_end`; see
  "Behaviour in this build").
* **`Switch_start`** (ReadChunkHandling #3, #5, #6) is 1 in state `4'b0101` on the branch that
  goes to prefetching, in place of GEMA's `StartDataFetching` there. **`Switch_end`**
  (Prediction #2-#4) is 1 in the last prefetch state `4'b1101`, the clock that also sets
  `Finish`. mc_top uses them as request and release of `arb_L3` (`mc_top.v:790-791`). With
  `TAGGED = 1` that arbiter's stall is masked (group (b)), so they have no effect on the core in
  this build.

### (d) The extra wait state `4'b1001` in ReadChunkHandling

GEMA goes from `4'b0101` ("decide") straight to the prefetching state `4'b0111` and raises
`StartDataFetching` on the way. FGEMA goes to a new state `4'b1001` first and raises
`StartDataFetching` only when it leaves it ([Fig. 45](fig45_rch_states.png)).
`rtl/ReadChunkHandling.v:450-460`:

```verilog
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stage-switch report (E-RMI <-> prefetching) to mc_top, used by the layer 3 arbiter =====
//       - GEMA had: 				StartDataFetching <= 1'b1;
				Switch_start      <= 1'b1;
//===== MCGEMA CHANGE #6 END =====
				PredictionState   <= 1'b1;
				Inc               <= 1'b1;
				DecC              <= 1'b1;
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — goes to the new wait state 4'b1001 (next change) instead of straight to the prefetching state 4'b0111 =====
//       - GEMA had: 				N_State           <= 4'b0111;
				N_State           <= 4'b1001;
//===== MCGEMA CHANGE #7 END =====
```

`rtl/ReadChunkHandling.v:484-495`:

```verilog
//===== MCGEMA CHANGE #8 START : ADDED vs GEMA (10 line(s)) — new wait state 4'b1001 before prefetching: it holds while Interrupt_per = 1 (stall from mc_top), then starts data fetching and goes to 4'b0111 as GEMA does =====
		///////////////////////////////////////
		4'b1001: begin
			if (Interrupt_per) begin
				N_State           <= 4'b1001;
			end else begin
				StartDataFetching <= 1'b1;
				N_State           <= 4'b0111;
			end
		end
		///////////////////////////////////////
//===== MCGEMA CHANGE #8 END =====
```

`4'b1001` was not used by GEMA's `ReadChunkHandling` (its `default` branch sent it to
`4'b0000`). `Interrupt_per` is tied to 0 in mc_top because `TAGGED = 1` (`mc_top.v:801`), so the
state is passed in exactly one clock: every switch to prefetching costs one clock more than in
GEMA, and `Prediction` starts one clock later ([Fig. 47](fig47_switch_timing.png)). In that one
clock `PredictionState` is 0 (it is set in `4'b0101` on this branch and in `4'b0111`, not in
`4'b1001`), so the core's DRAM outputs show the E-RMI side (`LISA.v:256-263`) for one clock
instead of the prefetch side. E-RMI has finished the chunk at that point (`Corrected` was seen
in `4'b0100`); that this clock carries no memory request is our reading of the code and is
covered only by the system simulation (500/500 reads equal to GEMA), not by a separate check.

### Removed in the 2026-11-28 clean-up

These existed in FGEMA before 2026-11-28 and are gone, because nothing used them or because
they only differed from GEMA in form. The simulation result is unchanged (section
"Verification"): same 49,614 clocks, 500 of 500 reads equal to GEMA.

* The parameters `AIW`, `MW_out`, `BW_out` of `LISA` and `LISA_Datapath` (and mc_top's copies):
  declared, never used.
* `ip_start` of `PredictionCorrection` and its outputs `ip_start_L_Lk`, `ip_start_H_Lk`
  (k = 0..2) up to mc_top: the only line that set it was commented out, so it was always 0. Do
  not confuse it with the layer's `ip_start_Lk` above, which is used.
* `Pip2` of `Layer3`, `Req` of `LISA` and `Req_p` of `Prediction`: read only by mc_top debug
  outputs. With `Req_p` also went the `begin/end` that FGEMA had put around branches for its
  (mostly commented-out) assignments, so those branches are GEMA's text again.
* The connection of `LISA_Controller`'s `ArrayReady_L/H` outputs and their wire declarations in
  `LISA`: GEMA leaves these outputs unconnected and nothing reads them.
* The declarations of the implicit nets `S3`, `B3` (`MemRangeDetrmination.v`) and `B1`, `B2`
  (`MemRangeDetermination_L3.v`): Verilog creates the same 1-bit wires without them, so these two
  files are GEMA's again.
* The connection of `FirstWord_L/H` in `LISA`: GEMA has it commented out; FGEMA had joined two
  outputs that never become 1 on one net.
* Whitespace-only differences: the lines carry GEMA's exact text.
* `Pip1` (later `L1_SearchStart`), a pulse in state `3'b011` of `Layer1`, and its ports in `LISA`
  and `LISA_Datapath`: `mc_start` now uses the layer's own `ip_start_L1` (state `3'b001`) instead.
  The simulation gives the same 49,614 clocks and 500 of 500 reads equal to GEMA with either
  signal, so the extra signal is not needed.
* GEMA lines that FGEMA had edited only to make room (a comma for a new port, a longer reset
  list, `Init` replaced by `Interrupt_Lk`) carry GEMA's text again; the new items are added next
  to them.
* The reset line of `Layer3` set seven signals from a 6-bit constant; it is GEMA's line again.

## Timing example

**Layer stall (k = 0..2).** Core 1 asks for layer 0 while core 0 still owns it.

| cycle | inputs | core 1 layer-0 state | outputs of core 1 |
|---|---|---|---|
| t0 | `Start` from `LISA_Controller` | `3'b000` → | - |
| t0+1 | - | `3'b001` | `LoadMR`, `ip_start_L0` = 1 (request) |
| t0+2 ... | `Interrupt_L0` = 1 (core 0 is head of `arb_L0`) | `3'b010` (held) | `LoadAR` = 1 every clock |
| t | core 0's second lane: `ip_end` (its correction state `4'b1010`); `join_L0.both` = 1 | `3'b010` | `LoadAR` |
| t+1 | `arb_L0` queue updated; core 1 is head; `Interrupt_L0` = 0 | `3'b010` → `3'b011` | `LoadAR` |
| t+2 | - | `3'b011` | `StartProcess` to `PredictionCorrection_L0_L/H`; they read the shared memory from here on |
| ... | - | `3'b100` / `3'b101` | `Corrected` when both lanes end; `ip_end_L_L0`/`ip_end_H_L0` pulses release layer 0 |

If nobody owns the layer, `Interrupt_L0` is already 0 in `3'b010` and the layer runs exactly
as in GEMA (no extra clock). Timing of the arbiter and lane join is described in
[mc_layer_arb.md](mc_layer_arb.md) and [mc_lane_join.md](mc_lane_join.md).

**Switch to prefetching** ([Fig. 47](fig47_switch_timing.png)): n = the clock in which
`ReadChunkManager` is in `4'b0101` and `(OneDifference|EqualRange) & ~LastChunk` holds.

| cycle | GEMA: state / outputs | FGEMA: state / outputs |
|---|---|---|
| n | `4'b0101` / `StartDataFetching`, `PredictionState`, `Inc`, `DecC` | `4'b0101` / `Switch_start`, `PredictionState`, `Inc`, `DecC` |
| n+1 | `4'b0111` / `PredictionState`; `Predictor` in `4'b0100` | `4'b1001` / `StartDataFetching` (`Interrupt_per` = 0); `PredictionState` = 0; `Predictor` still `4'b0000` |
| n+2 | `4'b0111` | `4'b0111` / `PredictionState`; `Predictor` in `4'b0100` |

From n+2 on, FGEMA is GEMA shifted by one clock.

![Fig. 45. ReadChunkHandling state machine](fig45_rch_states.png)

[Fig. 45](fig45_rch_states.png): ReadChunkHandling state machine, GEMA's states and the added
wait state `4'b1001` (orange).

![Fig. 46. The layer state machine and where Interrupt_Lk holds it](fig46_layer_fsm.png)

[Fig. 46](fig46_layer_fsm.png): the layer state machine and the handshake with mc_top.

![Fig. 47. Switch from E-RMI to prefetching: GEMA versus FGEMA](fig47_switch_timing.png)

[Fig. 47](fig47_switch_timing.png): switch from E-RMI to prefetching, GEMA versus FGEMA.

## Behaviour in this build

* Active: the memory ports (a), `Interrupt_L0..L2` (b), `ip_start_L0..L3`, `ip_end_*` (c), and the state `4'b1001` (one clock per switch to prefetching) (d).
* Tied off: `Interrupt_L3` and `Interrupt_per` are 0 (`TAGGED = 1`, `mc_top.v:797, 801`). The
  `Interrupt_L3` hold in `Layer3` and the `Interrupt_per` loop in `4'b1001` are built but never
  taken.
* No effect: `Switch_start`/`Switch_end` drive `arb_L3`, whose stall is masked.
* Not driven to anything in GEMA either: `Done`, `ZeroInvalidNTs`, `FirstWord_L/H` and parts of
  `CorrectedPrediction_L` have no driver or no load; this is GEMA's design, not a change.
* `ip_end` and range violations: `PredictionCorrection` raises `ip_end` only on its `Corrected`
  exit (`4'b1010`), not on its two `RangeViolation` exits (`PredictionCorrection.v:303` and
  `:337`, both go straight to `4'b0000`); likewise `PredictionCorrection_L3` (`:243`, `:260`).
  Such a pass gives no lane-join release, so on its own the core would keep the layer. A range
  violation always ends the read with `Finish` (both lanes: `ReadChunkHandling` state `4'b0100`
  → `False` + `Finish`; one lane: the layer goes on with the other lane and the read still ends
  with `Finish`). mc_top therefore also releases layers 0-2 on `Finish` (`RELFIN = 1`,
  WORK-RELFIN-01, `mc_top.v:688`), outside the core; the core files are unchanged. See
  [mc_lane_join.md](mc_lane_join.md) and [mc_layer_arb.md](mc_layer_arb.md). The 500-read run
  has no range violation, so it is the same with and without this release; the case is covered
  by the unit test `sim/unit/tb_relfin.v`.
* No `$display`, `translate_off` or other simulation-only code was added to the core files.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 (seed 3), values are the hierarchical totals of
each instance. This build predates the 2026-11-28 clean-up; the clean-up removed only logic
without a load in the implementation (which already left out the debug outputs), so the
counts are expected to stay the same, but they were not rebuilt.

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP48E1 |
|---|---|---|---|---|---|---|
| `cores[0].core` | 2,857 | 5,419 | 7,962 | 0 | 2 | 136 |
| `cores[1].core` | 2,636 | 5,419 | 7,917 | 0 | 2 | 136 |
| `cores[2].core` | 2,921 | 5,420 | 8,005 | 0 | 2 | 136 |
| `cores[3].core` | 2,705 | 5,420 | 7,954 | 0 | 2 | 136 |
| **sum of the 4 cores** | **11,119** | **21,678** | **31,838** | **0** | **8** | **544** |

Inside `cores[0].core`: `Datapath` 2,584 / 4,668 / 7,343 / 0 / 2 / 136 (of which `L0` 442
slices and 32 DSP, `L1` 475 and 34, `L2` 541 and 34, `L3` 1,067 slices, 36 DSP and the 2 BRAM
`Layer3_DS_L/H`, `MemController` 58 slices), `ReadChunkManager` 106 / 341 / 258, `Predictor`
114 / 358 / 238, `Controller` 13 / 4 / 18 (slices / registers / LUTs). The shared layer memories
(471 BRAM) are not part of the cores; they are counted in [mc_layer_arb.md](mc_layer_arb.md)
and in the README table.

## Verification

* **The markers are exact.** Removing the new lines and un-commenting the `- GEMA had:` lines
  gives GEMA's original file (`GEMA_Core/`) byte for byte, for all 16 files (section 4).
* **The behaviour is GEMA's.** `sim/run_sim.sh` simulates mc_top with the four cores on GEMA's
  memory models and compares every read with GEMA's output. After the 2026-11-28 clean-up, both
  `./sim/run_sim.sh` and `./sim/run_sim.sh nodebug` print `ALL PASS (500 results, 49614 clocks)`
  (the same clock count as before the clean-up) and 500 of 500 reads identical to GEMA (490
  mapped, 10 not mapped); see [README section 1](../../README.md#1-simulation). There is no unit
  test of the core alone in this package.
* The core files contain no self-checks.

## 4. Check the markers yourself

This script removes the new lines, un-comments the `- GEMA had:` lines, and compares the
result with GEMA's file (GEMA's files have CRLF line endings, so CR LF is turned into LF first):

```python
import re, sys, pathlib
HAD = "//       - GEMA had:"
def restore(text):
    out, inside = [], False
    for l in text.split("\n"):
        if re.match(r"//===== MCGEMA CHANGE #\d+ (START )?:", l): inside = True;  continue
        if re.match(r"//===== MCGEMA CHANGE #\d+ END", l):        inside = False; continue
        if not inside:           out.append(l)              # GEMA line, untouched
        elif l.startswith(HAD):  out.append(l[len(HAD)+1:]) # un-comment the GEMA line
    return "\n".join(out)                                   # new lines are dropped

rtl, gema = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
for f in ["LISA.v", "LISA_Controller.v", "LISA_Datapath.v", "Layer0.v", "Layer1.v",
          "Layer2.v", "Layer3.v", "Prediction.v", "PredictionBlock.v",
          "PredictionCorrection.v", "PredictionCorrection_L3.v", "MemRangeDetrmination.v",
          "MemRangeDetermination_L3.v", "MemoryController.v", "ReadChunkHandling.v",
          "RightMost.v"]:
    mine = restore((rtl / f).read_bytes().decode("utf-8")).encode("utf-8")
    ref  = (gema / f).read_bytes().replace(b"\r\n", b"\n")
    print(("IDENTICAL " if mine == ref else "DIFFERENT ") + f)
```

Run it as `python3 restore_gema.py rtl GEMA_Core`. Result (2026-11-28): **IDENTICAL for all 16
files.**

## 5. The unchanged files

`LISA_Controller.v`, `PredictionBlock.v`, `MemoryController.v`, `RightMost.v`,
`MemRangeDetrmination.v` and `MemRangeDetermination_L3.v` carry only the header block
(change #1, lines 1-9). After it, every line is GEMA's (checked by the script above).

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |

The same single header row applies to the other five files.

## 6. IP cores

GEMA's original source (`GEMA_Core/`) holds no IP cores; GEMA's IP cores exist only in
its ISE project, `hardware/ise-projects/gema-singlecore/ipcore_dir`, which is therefore the
reference for this section (the 2025 profiler change touched no IP file).

| file | in this package | against GEMA (`gema-singlecore/ipcore_dir`) |
|---|---|---|
| CoreGen wrappers `sim/ip/*.v` (11) | `Layer0_DataStructure`, `Layer1_Coeff_M/B`, `Layer1_DataStructure`, `Layer2_Coeff_M/B`, `Layer2_DataStructure`, `Layer3_Coeff_M/B`, `Layer3_Array_L/H` | byte-identical (checked with `cmp`) |
| ROM contents `sim/ip/*.mif` (9) | all except `Layer3_Array_L/H`, which have no initial contents | byte-identical (checked with `cmp`) |
| netlists `impl/ip/*.ngc` (11) | as above | not byte-identical: regenerated from GEMA's CoreGen settings (`.xco`) |

The netlists were regenerated with CoreGen. The one setting that differs from GEMA's `.xco` is in
`Layer3_Array_L`: three power-estimation fields. GEMA's
`gema-singlecore/ipcore_dir/Layer3_Array_L.xco` has `port_b_clock=100`, `port_b_enable_rate=100`,
`port_b_write_rate=50`; the `.xco` of the MCGEMA ISE projects (e.g.
`ise-projects/mcgema-multicore/ipcore_dir/Layer3_Array_L.xco`) has `0`, `0`, `0`, and otherwise
differs only in the date and CRC lines. These fields feed only power estimation; they change
neither function nor size. The `.xco` used for `impl/ip` is not shipped in this package, so
which of these files produced the netlists is taken from the README, not re-checked here.

## Related

* [mc_top.md](mc_top.md): the core instances and all their connections.
* [mc_layer_arb.md](mc_layer_arb.md), [mc_lane_join.md](mc_lane_join.md), [mc_mux.md](mc_mux.md):
  the shared layer memories, `Interrupt_L0..L2`, `ip_start`/`ip_end`.
* [mc_start.md](mc_start.md): `Start` and `ip_start_L1`.
* [mc_buffer.md](mc_buffer.md): the read feed (`InputData`, `InputDataReady`, `InputDataReceived`).
* [mc_result.md](mc_result.md): `Finish`, `True`, `False`, `OutLow`, `OutHigh`.
* [mc_portpool.md](mc_portpool.md), [mc_port.md](mc_port.md): DRAM channels 1-2 and IIT interfaces L/H.
* [../../README.md](../../README.md): [The GEMA core files](../../README.md#the-gema-core-files),
  [Critical path](../../README.md#critical-path-seed-3), [Simulation](../../README.md#1-simulation).
