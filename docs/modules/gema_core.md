# gema_core — The GEMA core in FGEMA and every change against GEMA

FGEMA runs `NC = 4` copies of the GEMA core (`LISA` and the 15 files below it). The core
computes exactly what GEMA computes. To share one copy of the layer memories among the cores,
the core needed a few interface changes: the layer memories moved out of the core, the layers
got stall inputs, the core reports when it starts and ends a stage, and `ReadChunkHandling`
waits in one extra state before it starts prefetching. This page describes the core briefly,
then lists **every** change against GEMA's original source, file by file, and shows how you
can check the list yourself. The reference is GEMA's own source
(`hardware/ise-projects/gema-singlecore`), not an earlier MCGEMA version. Fig. 12 shows the
core with the changes in orange; Fig. 13 shows which files changed and in which way.
The top source is [rtl/LISA.v](../../rtl/LISA.v).

![Fig. 12. The GEMA core as used in FGEMA (one of NC)](fig12_gema_core.png)

[Fig. 12](fig12_gema_core.png): the GEMA core as used in FGEMA.

![Fig. 13. Where the GEMA core was changed for FGEMA](fig13_core_changes.png)

[Fig. 13](fig13_core_changes.png): the 16 core files, the number of changes in each, and the kind of change.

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
between E-RMI (layer 3) and prefetching (`LISA.v:351-362`).

The core uses GEMA's four memory interfaces unchanged: DRAM channel 1 (L) and DRAM channel 2 (H)
(`Address_L/H`, `MemData_L/H`, `Burst_L/H`, `BurstEnd_L/H`, `FirstWord_L/H`), and IIT
interface L and IIT interface H (`TIAddressReg_L/H`, `TransformedIndex_L/H`), drawn as
channels 1-4 in Fig. 1. In FGEMA these core ports go to the channel pool and the IIT ports
([mc_portpool.md](mc_portpool.md), [mc_port.md](mc_port.md)), not straight to pins.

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
mc_top, once for all cores (`mc_top.v:1181-1270`, see [mc_layer_arb.md](mc_layer_arb.md) and
Fig. 8). `Layer3_Array_L/H` stay inside every core (2 BRAM per core).

## Where it sits

mc_top instantiates the core `NC` times in one generate loop, `mc_top.v:1553-1684`
(instance `cores[gi].core`, `LISA` at `mc_top.v:1556`). See Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)). GEMA's own ports (feed, result,
memory channels) are connected as described in [mc_top.md](mc_top.md). The ports that are
**new** against GEMA are connected as follows:

| signal in mc_top | core port | source / sink in mc_top | used in this build? |
|---|---|---|---|
| `Interrupt_L0_v[gi]` | `Interrupt_L0` | `stall_L0_sh` of `arb_L0` (`mc_top.v:773`) | yes |
| `Interrupt_L1_v[gi]` | `Interrupt_L1` | `stall_L1_sh` of `arb_L1` (`mc_top.v:800`) | yes |
| `Interrupt_L2_v[gi]` | `Interrupt_L2` | `.stall` of `arb_L2` (`mc_top.v:821`) | yes |
| `Interrupt_L3_v[gi]` | `Interrupt_L3` | `0` because `TAGGED = 1` (`mc_top.v:855`) | tied to 0 |
| `Interrupt_per_v[gi]` | `Interrupt_per` | `= Interrupt_L3_v` (`mc_top.v:859`) | tied to 0 |
| `ip_start_L0_v` .. `ip_start_L2_v` | `ip_start_L0..L2` | `.req` of `arb_Lk` and `.clear` of `join_Lk` (`mc_top.v:756, 758`, ...) | yes |
| `ip_start_L3_v` | `ip_start_L3` | `.req` of `arb_L3` (with `Switch_start_v`) and `.clear` of `join_L3` (`mc_top.v:833, 840`) | yes (arbiter stall masked) |
| `ip_end_L_Lk_v`, `ip_end_H_Lk_v` (k = 0..3) | `ip_end_L_Lk`, `ip_end_H_Lk` | `.end_l/.end_h` of `join_Lk` (`mc_top.v:757-758`, ...) | yes |
| `Switch_start_v` | `Switch_start` | `.req` of `arb_L3` (`mc_top.v:848`) | arbiter stall masked |
| `Switch_end_v` | `Switch_end` | `.rel` of `arb_L3` (`mc_top.v:849`) | arbiter stall masked |
| `Pip1_v` | `Pip1` | `.pip1` of `mc_start` (`mc_top.v:673`) | yes |
| `Start_v[gi]` | `Start` (GEMA port) | `.start` of `mc_start` (`mc_top.v:682`) | yes |
| `ArrayAddress_*_Lk_v`, `MemReadEn_*_Lk_v`, `NextMB_Index_*_Lk_v`, `ReadNextMB_*_Lk_v` (k = 0..2) | same names | the shared-memory muxes `mx_*` (`mc_mux`) | yes |
| `ArrayData_*_Lk`, `NextLayer_M/B_*_Lk` (k = 0..2) | same names | outputs of the shared memories | yes |
| `Pip2_v`, `Req_v`, `Req_p_v`, `ip_start_L_Lk_v`, `ip_start_H_Lk_v` (k = 0..2) | same names | mc_top debug outputs only | no |

The `*_v` debug outputs exist only without `MCGEMA_NO_DEBUG_PORTS` (`mc_top.v:106`); the
implementation defines the macro, so there they are unconnected internal wires.

## Parameters

`LISA` keeps all of GEMA's parameters and values. Change #2 of `LISA.v` adds width parameters
for the new memory ports. mc_top passes its own copies (`mc_top.v:65-92`), which have the same
values as the `LISA` defaults, so nothing is overridden in this build.

| parameter | value | meaning | note |
|---|---|---|---|
| `Precision` | 6 | fraction bits of the linear models | GEMA |
| `ADW`, `DW` | 66, 42 | array-data width, chunk width | GEMA |
| `NBDW`, `NBNC`, `NBNR` | 5, 8, 32 | widths of invalid-bit count, chunk count, read count | GEMA |
| `AIW_L0..L3`, `MIW` | 9, 13, 17, 8, 24 | index widths per layer, genome index width | GEMA |
| `MW_Lk`, `BW_Lk` | 88; 11, 61, 67, 74 | coefficient widths per layer | GEMA |
| `MW_out_L0..L2`, `BW_out_L0..L2` | 88; 61, 67, 74 | widths of the new `NextLayer_M/B_*` ports | new in `LISA.v` (CHANGE #2) |
| `AIW`, `MW_out`, `BW_out` | 9, 88, 61 | declared (`LISA.v:133-135`) and set by mc_top, but not used anywhere in `LISA.v`: no effect | new in `LISA.v` (CHANGE #2) |

No parameter selects GEMA or FGEMA behaviour inside the core; every change is always built.

## Ports

GEMA's ports are unchanged except these (computed from the reconstructed GEMA file and the FGEMA
file; checked with the script in section 4):

| change | ports |
|---|---|
| added inputs | `Interrupt_L0`, `Interrupt_L1`, `Interrupt_L2`, `Interrupt_L3`, `Interrupt_per` |
| added memory ports (k = 0, 1, 2) | inputs `ArrayData_L_Lk`, `ArrayData_H_Lk`, `NextLayer_M_L_Lk`, `NextLayer_B_L_Lk`, `NextLayer_M_H_Lk`, `NextLayer_B_H_Lk`; outputs `ArrayAddress_L_Lk`, `ArrayAddress_H_Lk`, `NextMB_Index_L_Lk`, `NextMB_Index_H_Lk`, `MemReadEn_L_Lk`, `MemReadEn_H_Lk`, `ReadNextMB_L_Lk`, `ReadNextMB_H_Lk` |
| added handshake outputs | `ip_start_L0`, `ip_start_L1`, `ip_start_L2`, `ip_start_L3`, `ip_end_L_Lk`, `ip_end_H_Lk` (k = 0..3), `ip_start_L_Lk`, `ip_start_H_Lk` (k = 0..2), `Switch_start`, `Switch_end`, `Req`, `Req_p`, `Pip1`, `Pip2` |
| removed outputs | `Start_L0..L3`, `End_L0..L3`, `Search_L_L0`, `Search_H_L0`, `Search_L_L1`, `Search_H_L1`, `Search_L_L2`, `Search_H_L2` (all were used only by GEMA's testbench profiler) |

Inside the core, `Layer0..Layer2` also lose an unused `Init` input (in GEMA its connection in
`LISA_Datapath` was already commented out), and in `Layer3` the unused `Init` input is replaced by
`Interrupt_L3`. `PredictionCorrection` loses its `Search` output (now an internal `reg`).

## 2. Every change against GEMA

### Counting and reading the tables

Every change is a marker block in the file:

```
//===== MCGEMA CHANGE #n START : MODIFIED vs GEMA (k new line(s), replaces m) — reason =====
//       - GEMA had: <the GEMA line it replaces>
<new lines>
//===== MCGEMA CHANGE #n END =====
```

`ADDED` blocks have only new lines; `REMOVED` blocks (written `#n : REMOVED`, without
`START`) have only `- GEMA had:` lines. Change #1 of every file is the file header (an `ADDED`
comment block, lines 1-9). The tables below were generated from the markers by a script that parses them the same way as
the checker in section 4 and also counts GEMA's line numbers:
"lines in rtl file" runs from the `START` line to the `END` line of the block;
"GEMA lines replaced" are the line numbers in GEMA's original file that the `- GEMA had:` lines
reproduce (for `ADDED` blocks: the GEMA line after which the new lines sit). The reason column
is the marker text, unchanged.

Summary (without the header block):

| file | changes | ADDED | MODIFIED | REMOVED | of which whitespace only |
|---|---|---|---|---|---|
| LISA.v | 12 | 2 | 7 | 3 | 4 |
| LISA_Datapath.v | 10 | 0 | 10 | 0 | 4 |
| Layer0.v | 13 | 1 | 8 | 4 | 2 |
| Layer1.v | 16 | 3 | 10 | 3 | 1 |
| Layer2.v | 12 | 1 | 7 | 4 | 1 |
| Layer3.v | 9 | 1 | 6 | 2 | 0 |
| Prediction.v | 21 | 9 | 12 | 0 | 0 |
| PredictionCorrection.v | 6 | 2 | 4 | 0 | 1 |
| PredictionCorrection_L3.v | 3 | 1 | 2 | 0 | 0 |
| MemRangeDetrmination.v | 1 | 1 | 0 | 0 | 0 |
| MemRangeDetermination_L3.v | 2 | 1 | 1 | 0 | 1 |
| ReadChunkHandling.v | 8 | 3 | 5 | 0 | 1 |
| **total (12 files)** | **113** | **25** | **72** | **16** | **15** |

This matches the table in [README "The GEMA core files"](../../README.md#the-gema-core-files).

### LISA.v (core top)

Every changed line of `LISA.v`, explained in Persian with examples and figures, is in
[book/LISA.md](../../book/LISA.md).

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 33-251 | 24-95 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); stage-switch handshake (E-RMI <-> prefetching) |
| 3 | REMOVED | 253-263 | 97-105 | per-layer End_L0..L3 strobes removed with their ports; only GEMA's testbench layer profiler used them, the end of a stage is now reported by the ip_end handshake |
| 4 | ADDED | 336-341 | none (added after GEMA line 177) | IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change |
| 5 | ADDED | 343-345 | none (added after GEMA line 178) | resource request toward the management layer (mc_top): Req follows Corrected |
| 6 | MODIFIED | 389-578 | 222-283 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top) |
| 7 | MODIFIED | 583-596 | 288-293 | whitespace only: same code as GEMA, different spacing or blank lines |
| 8 | MODIFIED | 598-671 | 295-329 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage-switch handshake (E-RMI <-> prefetching) |
| 9 | MODIFIED | 675-684 | 333-336 | whitespace only: same code as GEMA, different spacing or blank lines |
| 10 | MODIFIED | 686-771 | 338-378 | stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) |
| 11 | REMOVED | 773-775 | 380 | whitespace only: same code as GEMA, different spacing or blank lines |
| 12 | MODIFIED | 777-830 | 382-403 | controller instance: its ArrayReady_L/H outputs now go to declared nets (IMP-IMPLICIT-01, nothing reads them), plus indentation |
| 13 | REMOVED | 832-834 | 405 | whitespace only: same code as GEMA, different spacing or blank lines |

In short: new ports (#2), GEMA's profiler strobes `End_L0..L3` removed (#3), the controller's
dangling `ArrayReady_L/H` outputs declared (#4, #12), `Req` added (#5), the new ports passed to
`LISA_Datapath` (#6), `ReadChunkHandling` (#8) and `Prediction` (#10).

### LISA_Datapath.v (E-RMI)

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 33-231 | 24-84 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top) |
| 3 | MODIFIED | 303-318 | 156-162 | whitespace only: same code as GEMA, different spacing or blank lines |
| 4 | MODIFIED | 320-396 | 164-191 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 5 | MODIFIED | 400-415 | 195-201 | whitespace only: same code as GEMA, different spacing or blank lines |
| 6 | MODIFIED | 418-491 | 204-229 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 7 | MODIFIED | 495-512 | 233-240 | whitespace only: same code as GEMA, different spacing or blank lines |
| 8 | MODIFIED | 514-588 | 242-268 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 9 | MODIFIED | 602-605 | 282 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 10 | MODIFIED | 646-653 | 323 | stage start/end handshake reported to the management layer (mc_top) |
| 11 | MODIFIED | 679-684 | 349-350 | whitespace only: same code as GEMA, different spacing or blank lines |

In short: the new ports (#2), and the layer instances pass them through: `Interrupt_Lk`,
the memory ports and `ip_start/ip_end` instead of `Search` (#4, #6, #8 for layers 0-2;
#9, #10 for layer 3).

### Layer0.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 32-49 | 23-30 | whitespace only: same code as GEMA, different spacing or blank lines |
| 3 | MODIFIED | 51-123 | 32-57 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 4 | REMOVED | 125-127 | 59 | whitespace only: same code as GEMA, different spacing or blank lines |
| 5 | REMOVED | 143-148 | 75-78 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 6 | REMOVED | 163-172 | 93-100 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 7 | REMOVED | 175-178 | 103-104 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 8 | MODIFIED | 196-250 | 122-147 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 9 | MODIFIED | 257-347 | 154-215 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores |
| 10 | MODIFIED | 368-373 | 236-237 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 11 | MODIFIED | 378-383 | 242-243 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 12 | MODIFIED | 466-471 | 326-327 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) |
| 13 | ADDED | 482-484 | none (added after GEMA line 337) | stage start/end handshake reported to the management layer (mc_top) |
| 14 | MODIFIED | 489-496 | 342 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |

### Layer1.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 32-123 | 23-57 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 3 | REMOVED | 125-127 | 59 | whitespace only: same code as GEMA, different spacing or blank lines |
| 4 | REMOVED | 143-148 | 75-78 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 5 | REMOVED | 163-172 | 93-100 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 6 | MODIFIED | 212-223 | 140-144 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 7 | MODIFIED | 228-232 | 149 | stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 8 | MODIFIED | 255-266 | 172-176 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 9 | MODIFIED | 271-312 | 181-218 | stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores |
| 10 | MODIFIED | 333-338 | 239-240 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 11 | MODIFIED | 344-349 | 246-247 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 12 | MODIFIED | 432-437 | 330-331 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) |
| 13 | ADDED | 448-450 | none (added after GEMA line 341) | stage start/end handshake reported to the management layer (mc_top) |
| 14 | MODIFIED | 455-462 | 346 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 15 | ADDED | 465-467 | none (added after GEMA line 348) | Pip1 pulse when layer 1 starts: tells the staggered start (mc_start) that this core is past its first memory burst, so the next core may start |
| 16 | MODIFIED | 484-487 | 365 | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 17 | ADDED | 489-491 | none (added after GEMA line 366) | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |

### Layer2.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 32-125 | 23-59 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 3 | REMOVED | 141-146 | 75-78 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 4 | REMOVED | 161-171 | 93-101 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 5 | REMOVED | 174-177 | 104-105 | layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores |
| 6 | REMOVED | 188-190 | 116 | whitespace only: same code as GEMA, different spacing or blank lines |
| 7 | MODIFIED | 197-250 | 123-148 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake |
| 8 | MODIFIED | 257-345 | 155-215 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores |
| 9 | MODIFIED | 366-371 | 236-237 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 10 | MODIFIED | 377-382 | 243-244 | layer memory interface promoted from internal wire to module port so the data structure can be shared between cores |
| 11 | MODIFIED | 466-471 | 328-329 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) |
| 12 | ADDED | 482-484 | none (added after GEMA line 339) | stage start/end handshake reported to the management layer (mc_top) |
| 13 | MODIFIED | 489-496 | 344 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |

`Layer0`, `Layer1` and `Layer2` change in the same way: the port list (memory ports,
`Interrupt_Lk`, `ip_start/ip_end`, `Init` and `Search_L/H` gone), the internal memory wires
and the three memory instances removed, the `PredictionCorrection` connections renamed to the
ports, and the stall and `ip_start_Lk` in the state machine. `Layer1` also gets `Pip1`.

### Layer3.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 41-44 | 32 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 3 | MODIFIED | 85-92 | 73 | stage start/end handshake reported to the management layer (mc_top) |
| 4 | REMOVED | 159-161 | 140 | a commented-out GEMA line removed; no effect |
| 5 | MODIFIED | 185-189 | 164 | stage start/end handshake reported to the management layer (mc_top) |
| 6 | REMOVED | 201-203 | 176 | a commented-out GEMA line removed; no effect |
| 7 | MODIFIED | 227-231 | 200 | stage start/end handshake reported to the management layer (mc_top) |
| 8 | MODIFIED | 365-370 | 334-335 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) |
| 9 | ADDED | 382-384 | none (added after GEMA line 346) | stage start/end handshake reported to the management layer (mc_top) |
| 10 | MODIFIED | 388-396 | 350 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |

`Layer3` keeps its memories (`Layer3_DS_L/H`). It gets `Interrupt_L3` in place of the unused
`Init` (#2), `Pip2`, `ip_start_L3`, `ip_end_L/H_L3` (#3, #5, #7, #9), and the same hold in
state `3'b010` (#10).

### Prediction.v (prefetching)

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 59-64 | 50 | stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) |
| 3 | MODIFIED | 252-255 | 238 | stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) |
| 4 | MODIFIED | 273-277 | 256-257 | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 5 | MODIFIED | 282-287 | 262-263 | resource request raised toward the management layer (mc_top) |
| 6 | MODIFIED | 292-297 | 268-269 | resource request raised toward the management layer (mc_top) |
| 7 | ADDED | 300-302 | none (added after GEMA line 271) | resource request raised toward the management layer (mc_top) |
| 8 | MODIFIED | 341-346 | 310-311 | resource request raised toward the management layer (mc_top) |
| 9 | MODIFIED | 350-355 | 315-316 | resource request raised toward the management layer (mc_top) |
| 10 | ADDED | 357-359 | none (added after GEMA line 317) | resource request raised toward the management layer (mc_top) |
| 11 | ADDED | 362-364 | none (added after GEMA line 319) | resource request raised toward the management layer (mc_top) |
| 12 | MODIFIED | 370-373 | 325 | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 13 | MODIFIED | 375-379 | 327 | resource request raised toward the management layer (mc_top) |
| 14 | MODIFIED | 381-384 | 329 | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 15 | ADDED | 386-388 | none (added after GEMA line 330) | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 16 | MODIFIED | 391-394 | 333 | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 17 | MODIFIED | 396-400 | 335 | resource request raised toward the management layer (mc_top) |
| 18 | ADDED | 402-404 | none (added after GEMA line 336) | begin/end added around the branch (made for a request line that is commented out); behaviour unchanged |
| 19 | ADDED | 416-418 | none (added after GEMA line 347) | resource request raised toward the management layer (mc_top) |
| 20 | ADDED | 442-444 | none (added after GEMA line 370) | resource request raised toward the management layer (mc_top) |
| 21 | ADDED | 472-475 | none (added after GEMA line 397) | stage-switch handshake (E-RMI <-> prefetching) |
| 22 | ADDED | 477-479 | none (added after GEMA line 398) | resource request raised toward the management layer (mc_top) |

All 21 changes add the two outputs `Switch_end` and `Req_p` or put `begin/end` around branches
for `Req_p` lines (several of them commented out). No state transition changes.

### PredictionCorrection.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 56-60 | 47 | stage start/end handshake reported to the management layer (mc_top) |
| 3 | MODIFIED | 105-108 | 92 | Search becomes an internal reg: in GEMA it was an output port, which the ip_start/ip_end handshake replaces |
| 4 | MODIFIED | 298-301 | 282 | stage start/end handshake reported to the management layer (mc_top) |
| 5 | ADDED | 307-309 | none (added after GEMA line 287) | stage start/end handshake reported to the management layer (mc_top) |
| 6 | MODIFIED | 388-393 | 366-367 | whitespace only: same code as GEMA, different spacing or blank lines |
| 7 | ADDED | 413-415 | none (added after GEMA line 386) | stage start/end handshake reported to the management layer (mc_top) |

### PredictionCorrection_L3.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | MODIFIED | 58-62 | 49 | stage start/end handshake reported to the management layer (mc_top) |
| 3 | MODIFIED | 235-238 | 222 | stage start/end handshake reported to the management layer (mc_top) |
| 4 | ADDED | 302-304 | none (added after GEMA line 285) | stage start/end handshake reported to the management layer (mc_top) |

### ReadChunkHandling.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 24-26 | none (added after GEMA line 14) | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 3 | MODIFIED | 57-61 | 45 | stage-switch handshake (E-RMI <-> prefetching) |
| 4 | MODIFIED | 379-382 | 363 | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 5 | MODIFIED | 384-387 | 365 | stage-switch handshake (E-RMI <-> prefetching) |
| 6 | MODIFIED | 451-456 | 429 | stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) |
| 7 | MODIFIED | 460-464 | 433 | goes to the new wait state 4'b1001 (next change) instead of straight to 4'b0111, the prefetching state |
| 8 | ADDED | 488-499 | none (added after GEMA line 456) | stall input from the management layer (mc_top): core waits here until the shared layer resource is granted |
| 9 | ADDED | 501-503 | none (added after GEMA line 457) | whitespace only: same code as GEMA, different spacing or blank lines |

### MemRangeDetrmination.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 61-67 | none (added after GEMA line 51) | IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change |

### MemRangeDetermination_L3.v

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |
| 2 | ADDED | 93-102 | none (added after GEMA line 83) | IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change |
| 3 | MODIFIED | 154-157 | 135 | whitespace only: same code as GEMA, different spacing or blank lines |

## 3. What the changes do

The changes fall into the five groups of Fig. 13. Code is quoted exactly; the `- GEMA had:`
lines are GEMA's code.

### (a) Layer memories moved out to ports

In GEMA every layer holds its own memories. For example `Layer0` instantiated the layer-0
prediction-error table and the layer-1 coefficients. In FGEMA these instances are kept only as
`- GEMA had:` comments, `rtl/Layer0.v:286-295`:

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

The same memory, with the same ports, now sits once in mc_top, `rtl/mc_top.v:1181-1185`:

```verilog
    Layer0_DataStructure L0_DS (
        .clka (Clk), .ena (MemReadEn_L_L0), .addra (ArrayAddress_L_L0),
        .douta (ArrayData_L_L0),
        .clkb (Clk), .enb (MemReadEn_H_L0), .addrb (ArrayAddress_H_L0),
        .doutb (ArrayData_H_L0));
```

The wires that connected the memory inside the layer become ports with a layer suffix
(`ArrayData_L` → `ArrayData_L_L0`, `NextLayer_M_L` → `NextLayer_M_L_L0`, ...); the wire
declarations are removed (Layer0 #5-#7) and the `PredictionCorrection` connections are renamed
(Layer0 #8, #9). The `PredictionCorrection` units themselves are unchanged in this respect: they
still drive `ArrayAddress`, `MemReadEn`, `NextMB_Index`, `ReadNext_MB` and read `ArrayData`
exactly as in GEMA. The memory latency seen by the core is the IP's own read latency plus the
mc_top mux on the address path ([mc_mux.md](mc_mux.md)); there is no register in between
(see the critical path in [README](../../README.md#critical-path-seed-3)).

### (b) Stall inputs `Interrupt_L0..L3` and `Interrupt_per`

Because one memory copy serves all cores, a core may only start a layer's correction when it
owns that layer's memory. Each layer state machine therefore holds in state `3'b010` while its
`Interrupt_Lk` is 1 ([Fig. 46](fig46_layer_fsm.png)). `rtl/Layer0.v:466-496`:

```verilog
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
//       - GEMA had: 	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L0) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,ip_start_L0} <= {6{1'b0}};
//===== MCGEMA CHANGE #12 END =====
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
//===== MCGEMA CHANGE #13 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_start_L0   <= 1'b1;
//===== MCGEMA CHANGE #13 END =====
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadAR  <= 1'b1;
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
//       - GEMA had: 		N_State <= 3'b011;
		if(Interrupt_L0) begin
			N_State <= 3'b010;
		end else begin
			N_State <= 3'b011;
		end
//===== MCGEMA CHANGE #14 END =====
```

The states are: `3'b000` idle; `3'b001` load the product `M·x` (`LoadMR`); `3'b010` load the
sum (`LoadAR`); `3'b011` start the two `PredictionCorrection` units (`StartProcess`);
`3'b100` wait until both lanes are corrected or out of range; `3'b101` one lane is done, wait for
the other. The hold is placed in `3'b010`, **before** `StartProcess`, so a waiting core has not
touched the shared memory yet. While the state holds, `LoadAR` stays 1 and reloads
`AdderResultReg_L/H` from inputs that do not change (`MultResultReg` and `B` load only on
`LoadMR`/`LoadMB`), so the held value is the same. `Layer1.v:455-462`, `Layer2.v:489-496` and
`Layer3.v:388-396` are the same code with `Interrupt_L1/L2/L3`.

`ReadChunkHandling` gets `Interrupt_per` for the same purpose before prefetching (group (d)).

In this build (`TAGGED = 1`) mc_top ties `Interrupt_L3` and `Interrupt_per` to 0,
`rtl/mc_top.v:855-859`:

```verilog
    assign Interrupt_L3_v = (TAGGED != 0) ? {NC{1'b0}} : arb_L3_stall;

    // The prefetch stage waits on the same token, at ReadChunkHandling state
    // 4'b1001. With TAGGED=1 there is no token and both stalls are 0.
    assign Interrupt_per_v = Interrupt_L3_v;
```

So only `Interrupt_L0`, `Interrupt_L1` and `Interrupt_L2` can ever be 1. The DRAM and IIT
channels are shared through tagged ports instead ([mc_portpool.md](mc_portpool.md),
[mc_port.md](mc_port.md)).

### (c) Handshakes: `ip_start`/`ip_end`, `Switch_start`/`Switch_end`, `Req`, `Pip1`

* **`ip_start_Lk`** (k = 0..3): a one-clock pulse in state `3'b001` of layer k (Layer0 #13
  above). It is the request to `mc_layer_arb arb_Lk` (`.req`) and clears `mc_lane_join join_Lk`.
  The arbiter takes it at the next edge, so its stall is valid while the layer sits in `3'b010`.
* **`ip_end_L_Lk`, `ip_end_H_Lk`**: one pulse per lane from the lane's correction unit, in its last
  state, the same clock as `Corrected`. `rtl/PredictionCorrection.v:412-418`:

```verilog
	4'b1010: begin
//===== MCGEMA CHANGE #7 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_end <= 1'b1;
//===== MCGEMA CHANGE #7 END =====
		Corrected <= 1'b1;
		N_State   <= 4'b0000;
	end
```

  `PredictionCorrection_L3.v:301-306` does the same in its state `3'b111`. mc_top joins the two
  lanes (`join_Lk`) and releases the layer when both have ended ([mc_lane_join.md](mc_lane_join.md)),
  or, for layers 0-2 with `RELFIN = 1`, at the latest on the core's `Finish` (a lane that leaves
  through a range violation sends no `ip_end`; see "Behaviour in this build").
  These replace GEMA's `Search_L/H` outputs and `End_Lk` strobes, which only GEMA's testbench
  profiler used (LISA #3: `- GEMA had: assign End_L0 = Corrected_L0 | RangeViolation_L0;`).
* **`ip_start_L_Lk`, `ip_start_H_Lk`** (k = 0..2) are the `ip_start` outputs of the correction
  units. The only line that would set them is commented out (`PredictionCorrection.v:308`,
  `//ip_start   <= 1'b1;`), so they are always 0. They go only to mc_top debug outputs.
* **`Switch_start`** (ReadChunkHandling #3, #5, #6) is 1 in state `4'b0101` on the branch that goes
  to prefetching, in place of GEMA's `StartDataFetching` there. **`Switch_end`** (Prediction #2,
  #3, #21) is 1 in the last prefetch state `4'b1101`, the clock that also sets `Finish`. mc_top uses
  them as request and release of `arb_L3` (`mc_top.v:848-849`). With `TAGGED = 1` that arbiter's
  stall is masked (group (b)), so they have no effect on the core in this build.
* **`Req`** is `Corrected` (`rtl/LISA.v:343-345`):

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — resource request toward the management layer (mc_top): Req follows Corrected =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #5 END =====
```

  **`Req_p`** is set in several prefetch states (Prediction #5-#7, #11, #19, #20, #22; the copies
  in #8-#10, #13, #17 are commented out). Both go only to mc_top debug outputs.
* **`Pip1`** is a one-clock pulse in state `3'b011` of layer 1, `rtl/Layer1.v:465-467`:

```verilog
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (1 line(s)) — Pip1 pulse when layer 1 starts: tells the staggered start (mc_start) that this core is past its first memory burst, so the next core may start =====
		Pip1 <= 1'b1;
//===== MCGEMA CHANGE #15 END =====
```

  `mc_start` releases core i+1 on `Pip1` of core i ([mc_start.md](mc_start.md)). **`Pip2`** is the
  same idea for layer 3 (`Layer3.v:390`, set in `3'b010`); mc_top does not use it.

### (d) The extra wait state `4'b1001` in ReadChunkHandling

GEMA goes from `4'b0101` ("decide") straight to the prefetching state `4'b0111` and raises
`StartDataFetching` on the way. FGEMA goes to a new state `4'b1001` first and raises
`StartDataFetching` only when it leaves it ([Fig. 45](fig45_rch_states.png)).
`rtl/ReadChunkHandling.v:451-464`:

```verilog
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (3 new line(s), replaces 1) — stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 				StartDataFetching <= 1'b1;
				//Req_p <= 1'b1;
				Switch_start      <= 1'b1;
				//StartDataFetching <= 1'b1;
//===== MCGEMA CHANGE #6 END =====
				PredictionState   <= 1'b1;
				Inc               <= 1'b1;
				DecC              <= 1'b1;
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — goes to the new wait state 4'b1001 (next change) instead of straight to 4'b0111, the prefetching state =====
//       - GEMA had: 				N_State           <= 4'b0111;
				//N_State           <= 4'b0111;
				N_State           <= 4'b1001;
//===== MCGEMA CHANGE #7 END =====
```

`rtl/ReadChunkHandling.v:488-499`:

```verilog
//===== MCGEMA CHANGE #8 START : ADDED vs GEMA (10 line(s)) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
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
`4'b0000`). `Interrupt_per` is tied to 0 in mc_top because `TAGGED = 1` (`mc_top.v:859`), so the
state is passed in exactly one clock: every switch to prefetching costs one clock more than in
GEMA, and `Prediction` starts one clock later ([Fig. 47](fig47_switch_timing.png)). In that one
clock `PredictionState` is 0 (it is set in `4'b0101` on this branch and in `4'b0111`, not in
`4'b1001`), so the core's DRAM outputs show the E-RMI side (`LISA.v:351-362`) for one clock
instead of the prefetch side. E-RMI has finished the chunk at that point (`Corrected` was seen
in `4'b0100`); that this clock carries no memory request is our reading of the code and is
covered only by the system simulation (500/500 reads equal to GEMA), not by a separate check.

### (e) Changes with no effect on the netlist

* **IMP-IMPLICIT-01 declarations.** Nets that GEMA used without declaring them (Verilog then
  creates a 1-bit wire) are declared as 1-bit wires: `ArrayReady_L/H` in `LISA.v` (#4, used in
  #12), `S3`, `B3` in `MemRangeDetrmination.v` (#2), `B1`, `B2` in `MemRangeDetermination_L3.v`
  (#2). `rtl/MemRangeDetrmination.v:61-67`:

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (5 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01. Same as CHANGE #2 of MemRangeDetermination_L3.v: `assign S3`/`assign B3` below drive
// names that were never declared. Both right-hand sides are `? 1'b1 : 1'b0`,
// so a 1-bit wire is exactly what was already being inferred.
wire           S3;
wire           B3;
//===== MCGEMA CHANGE #2 END =====
```

* **`begin/end` around branches** (Layer1 #16, #17; Prediction #4, #12, #14-#16, #18): made to hold
  a `Req`/`Req_p` line that is now commented out; the branch does the same thing.
* **Commented-out GEMA lines removed** (Layer3 #4, #6: `//.Init (Init),`).
* **Whitespace only** (15 changes, marked "whitespace only"): different indentation or blank lines.
* `PredictionCorrection.v` #3 turns GEMA's commented-out `//reg Search;` into `reg Search;`,
  because `Search` is no longer an output; it is still assigned and read by nothing outside.

### A small inconsistency in the changed code (no functional effect)

* `Layer3.v:369` sets seven signals from a 6-bit constant:
  `{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,Pip2,ip_start_L3} <= {6{1'b0}};`.
  Verilog zero-extends the right side, so all seven are 0, as intended.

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

* Active: the memory ports (a), `Interrupt_L0..L2` (b), `ip_start_L0..L3`, `ip_end_*`, `Pip1` (c),
  and the state `4'b1001` (one clock per switch to prefetching) (d).
* Tied off: `Interrupt_L3` and `Interrupt_per` are 0 (`TAGGED = 1`, `mc_top.v:855, 859`). The
  `Interrupt_L3` hold in `Layer3` and the `Interrupt_per` loop in `4'b1001` are built but never
  taken.
* No effect: `Switch_start`/`Switch_end` drive `arb_L3`, whose stall is masked.
* Constant 0: `ip_start_L_Lk`, `ip_start_H_Lk` (k = 0..2), see (c).
* Only debug outputs: `Pip2`, `Req`, `Req_p`, `ip_start_L_Lk`, `ip_start_H_Lk`. They are removed
  from the port list with `MCGEMA_NO_DEBUG_PORTS` (the implementation).
* Not driven to anything in GEMA either: `Done`, `ZeroInvalidNTs` and parts of
  `CorrectedPrediction_L` have no load (MAP `INFO:LIT:243` lines in `top_map.mrp`); this is GEMA's
  design, not a change.
* `ip_end` and range violations: `PredictionCorrection` raises `ip_end` only on its `Corrected`
  exit (`4'b1010`), not on its two `RangeViolation` exits (`PredictionCorrection.v:311` and `:345`,
  both go straight to `4'b0000`); likewise `PredictionCorrection_L3` (`:244`, `:261`). Such a pass
  gives no lane-join release, so on its own the core would keep the layer. A range violation
  always ends the read with `Finish` (both lanes: `ReadChunkHandling` state `4'b0100` → `False` +
  `Finish`, `ReadChunkHandling.v:429-434`; one lane: the layer goes on with the other lane and the
  read still ends with `Finish`). mc_top therefore also releases layers 0-2 on `Finish`
  (`RELFIN = 1`, WORK-RELFIN-01, `mc_top.v:746`), outside the core; the core files are unchanged.
  See [mc_lane_join.md](mc_lane_join.md) and [mc_layer_arb.md](mc_layer_arb.md). The 500-read run
  has no range violation, so it is the same with and without this release; the case is covered by
  the unit test `sim/unit/tb_relfin.v`.
* No `$display`, `translate_off` or other simulation-only code was added to the core files.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 (seed 3), values are the hierarchical totals of
each instance:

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
  gives GEMA's file byte for byte, for all 16 files (section 4).
* **The behaviour is GEMA's.** `sim/run_sim.sh` simulates mc_top with the four cores on GEMA's
  memory models and compares every read with GEMA's output: 49,614 cycles, 500 of 500 reads
  identical to GEMA (490 mapped, 10 not mapped); see [README section 1](../../README.md#1-simulation).
  There is no unit test of the core alone in this package.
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

Run it as `python3 restore_gema.py rtl <path to gema-singlecore>`. Result (2026-10-17, this
package against `hardware/ise-projects/gema-singlecore`): **IDENTICAL for all 16 files.** As a
negative test, changing one character of `ReadChunkHandling.v` outside a marker made that file
`DIFFERENT`.

## 5. The unchanged files

`LISA_Controller.v`, `PredictionBlock.v`, `MemoryController.v` and `RightMost.v` carry only the
header block (change #1, lines 1-9). After it, every line is GEMA's (checked by the script above).

| # | kind | lines in rtl file | GEMA lines replaced | reason |
|---|---|---|---|---|
| 1 | ADDED | 1-9 | none (added after GEMA line 0) | file header |

The same single header row applies to `PredictionBlock.v`, `MemoryController.v` and `RightMost.v`.

## 6. IP cores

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
* [mc_start.md](mc_start.md): `Start` and `Pip1`.
* [mc_buffer.md](mc_buffer.md): the read feed (`InputData`, `InputDataReady`, `InputDataReceived`).
* [mc_result.md](mc_result.md): `Finish`, `True`, `False`, `OutLow`, `OutHigh`.
* [mc_portpool.md](mc_portpool.md), [mc_port.md](mc_port.md): DRAM channels 1-2 and IIT interfaces L/H.
* [../../README.md](../../README.md): [The GEMA core files](../../README.md#the-gema-core-files),
  [Critical path](../../README.md#critical-path-seed-3), [Simulation](../../README.md#1-simulation).
