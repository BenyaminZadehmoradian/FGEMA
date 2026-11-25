# `rtl/LISA.v`: every change against GEMA's original

`LISA.v` is the top module of one GEMA core. FGEMA uses GEMA's file and changes only its
interface, so that `mc_top` can share the layer memories between cores, stall a core while
another core holds a shared layer, and see when each search stage starts and ends. This page
lists every changed line, with GEMA's line numbers and the reason for each change.

* **Reference (original):** GEMA's `LISA.v`, from the single-core GEMA project
  (`hardware/ise-projects/gema-singlecore/LISA.v`), 407 lines, CRLF line endings,
  sha256 `ad85df4fdc21c083…`.
* **FGEMA:** [`rtl/LISA.v`](../rtl/LISA.v), 836 lines with the change markers (557 without them),
  sha256 `805626758114e116…`. The same file is in the 4-core package at commit `6e4cdfc`.

## How the changes are marked, and how to check them

Every edit sits between `//===== MCGEMA CHANGE #n START` and `//===== MCGEMA CHANGE #n END`.
Inside a marker, each GEMA line that the edit replaced or removed is kept as a comment
`//       - GEMA had: <the GEMA line>`. Drop the new lines, un-comment the `GEMA had` lines
and drop the markers, and you get GEMA's file back byte for byte (after CRLF -> LF). The script
in [modules/gema_core.md, section 4](modules/gema_core.md) does this. It was run again for this
page: **identical**.

The code-only diff below compares GEMA's file with FGEMA's file after the markers and the
`GEMA had` comments are removed, ignoring whitespace (`diff -w -B`). It finds 36 GEMA lines
removed or replaced and 188 lines added (7 of them the header comment). All of them are
listed below.

## Summary

| what | count | effect on GEMA's behaviour |
|---|---|---|
| new parameters | 9 | widths only, values set by `mc_top` |
| new input ports | 5 stall inputs + 18 memory-data inputs | stall: the core waits while another core holds a shared layer |
| new output ports | 24 memory-address/enable outputs + 24 handshake outputs | read by `mc_top` |
| removed output ports | `Start_L0..L3`, `End_L0..L3`, `Search_L/H_L0..L2` (14) | used only by GEMA's testbench profiler |
| removed internal logic | 4 `End_Lk` wires and their 4 `assign`s | profiler strobes, nothing else read them |
| added internal logic | `assign Req = Corrected;`, 2 wire declarations | `Req` is a copy of an existing signal; the wires were already used without a declaration |
| changed instance connections | `LISA_Datapath`, `ReadChunkHandling`, `Prediction`, `LISA_Controller` | the new ports are passed through to the sub-modules |
| whitespace only | changes #7, #9, #11, #13 | none |

**No state machine, datapath operation, comparison, counter or memory content in `LISA.v`
is changed.** The behavioural changes of the core (the stall, the stage handshakes, the shared
memories) are made inside the sub-modules (`LISA_Datapath.v`, `Layer0..3.v`, `Prediction.v`,
`ReadChunkHandling.v`); see [modules/gema_core.md](modules/gema_core.md). `LISA.v` only connects
them to the outside.

## The changes one by one

"FGEMA" line numbers are in [`rtl/LISA.v`](../rtl/LISA.v) (with markers); "GEMA" line numbers
are in GEMA's file.

### #1 — file header (ADDED, FGEMA 1-9)

A 7-line comment block saying where the reference comes from and how the markers work.
No code.

### #2 — parameters and ports (MODIFIED, FGEMA 33-251, GEMA 24-95)

**Parameters added** (GEMA's last parameter was `BW_L3 = 74`):

| parameter | value | use |
|---|---|---|
| `MW_out_L0`, `BW_out_L0` | 88, 61 | width of `NextLayer_M/B_*_L0` |
| `MW_out_L1`, `BW_out_L1` | 88, 67 | width of `NextLayer_M/B_*_L1` |
| `MW_out_L2`, `BW_out_L2` | 88, 74 | width of `NextLayer_M/B_*_L2` |
| `AIW`, `MW_out`, `BW_out` | 9, 88, 61 | declared and set by `mc_top`, not used anywhere in `LISA.v` (no effect) |

GEMA's own parameters and their values are unchanged.

**Stall inputs added** (driven by the layer arbiters in `mc_top`):

```verilog
input Interrupt_L0, Interrupt_L1, Interrupt_L2, Interrupt_L3, Interrupt_per,
```

`Interrupt_Lk` holds the core while another core uses shared layer k. `Interrupt_per` goes to
`ReadChunkHandling`. In the published build (`TAGGED = 1`) `Interrupt_L3` and `Interrupt_per`
are tied to 0 by `mc_top`. With all five inputs at 0 the core runs with GEMA's timing.

**Layer-memory ports added, for layers 0, 1 and 2** (14 per layer, 42 in total: 6 inputs and
8 outputs per layer). In GEMA these were internal wires between each `Layerk` and its own block
RAMs. They are now ports, so one copy of the layer memory in `mc_top` serves all cores:

```verilog
input  [ADW-1:0]       ArrayData_L_Lk,    ArrayData_H_Lk,
output [AIW_Lk-1:0]    ArrayAddress_L_Lk, ArrayAddress_H_Lk,
input  [MW_out_Lk-1:0] NextLayer_M_L_Lk,  NextLayer_M_H_Lk,
input  [BW_out_Lk-1:0] NextLayer_B_L_Lk,  NextLayer_B_H_Lk,
output [AIW_Lk-1:0]    NextMB_Index_L_Lk, NextMB_Index_H_Lk,
output                 MemReadEn_L_Lk,    MemReadEn_H_Lk,
output                 ReadNextMB_L_Lk,   ReadNextMB_H_Lk,
```

Layer 3 keeps its memories inside the core, as in GEMA. The memory content is GEMA's.

**Output ports removed** (GEMA lines 82-95):

```verilog
output Start_L0, Start_L1, Start_L2, Start_L3,
output End_L0,   End_L1,   End_L2,   End_L3,
output Search_L_L0, Search_H_L0, Search_L_L1, Search_H_L1, Search_L_L2, Search_H_L2
```

`Start_Lk` stays as an internal wire (GEMA declared it twice, as a port and as a wire; the wire
declaration at FGEMA line 179 is GEMA's). `End_Lk`: see #3. `Search_*` is replaced by the
`ip_start/ip_end` handshake below.

**Handshake outputs added** (24, read by `mc_top`):

| output | meaning | used by `mc_top` |
|---|---|---|
| `ip_start_L0`, `ip_start_L1`, `ip_start_L2`, `ip_start_L3` | the core requests layer k | yes: request to the layer arbiter |
| `ip_end_L_Lk`, `ip_end_H_Lk` (k = 0..3) | the L / H search in layer k has ended | yes: releases the layer |
| `ip_start_L_Lk`, `ip_start_H_Lk` (k = 0..2) | the L / H search in layer k starts | debug output only |
| `Switch_start`, `Switch_end` | the core switches between E-RMI and prefetching | yes: layer-3 arbiter request / release |
| `Pip1` | layer 1 has started, so this core is past its first memory burst | yes: staggered start (`mc_start`) |
| `Pip2` | the same for layer 3 | debug output only |
| `Req` | `= Corrected` (see #5) | debug output only |
| `Req_p` | prefetching request from `Prediction` | debug output only |

### #3 — `End_L0..L3` removed (REMOVED, FGEMA 253-263, GEMA 97-105)

```verilog
wire End_L0; wire End_L1; wire End_L2; wire End_L3;
assign End_L0 = Corrected_L0 | RangeViolation_L0;   // and the same for L1, L2, L3
```

These were GEMA's per-layer "stage done" strobes, used only by GEMA's testbench layer profiler.
The end of a stage is now reported by `ip_end_*`.

### #4 — two wire declarations (ADDED, FGEMA 336-341, after GEMA line 177)

```verilog
wire ArrayReady_L;
wire ArrayReady_H;
```

GEMA connects `LISA_Controller`'s `ArrayReady_L/H` outputs to these names without declaring
them (Verilog then creates 1-bit implicit wires). The declaration makes this explicit; nothing
reads them, so the netlist does not change (see #12).

### #5 — `Req` (ADDED, FGEMA 343-345, after GEMA line 178)

```verilog
assign Req = Corrected;
```

A copy of GEMA's existing `Corrected` signal on a new output port, for debug.

### #6 — `LISA_Datapath` instance (MODIFIED, FGEMA 389-578, GEMA 222-283)

Connections added to the E-RMI datapath:

* `.Interrupt_L0 .. .Interrupt_L3`: the new stall inputs;
* the 42 layer-memory ports of #2, each connected to the port of the same name;
* `.Pip1`, `.Pip2` and the `ip_start/ip_end` outputs of #2, in place of GEMA's
  `.Search_L_L0 .. .Search_H_L2`.

One connection changed from commented out to connected:

```verilog
// GEMA:  //.FirstWord_L (FirstWordR_L),   //.FirstWord_H (FirstWordR_H),
// FGEMA:   .FirstWord_L (FirstWord_L),      .FirstWord_H (FirstWord_H),
```

**Note:** this does not create a working `FirstWord` signal. In GEMA the `LISA` output
`FirstWord_L/H` has no driver (its `assign` at GEMA line 192 is commented out; FGEMA line 359).
In FGEMA it is connected to the `FirstWord_L/H` outputs of `LISA_Datapath` and `Prediction`,
but neither sub-module drives them (`LISA_Datapath.v:682` keeps GEMA's connection commented
out; `Prediction.v` declares the output and never assigns it). So the net still has no driver,
as in GEMA.

### #7, #9, #11, #13 — whitespace only

Same code as GEMA with different spacing or blank lines (FGEMA 583-596, 675-684, 773-775,
832-834).

### #8 — `ReadChunkHandling` instance (MODIFIED, FGEMA 598-671, GEMA 295-329)

```verilog
.Interrupt_per (Interrupt_per),     // new stall input
.Switch_start  (Switch_start)       // new handshake output
```

GEMA's last connection `.HLDataSel (HLDataSel)` gets a comma.

### #10 — `Prediction` instance (MODIFIED, FGEMA 686-771, GEMA 338-378)

```verilog
.FirstWord_L (FirstWord_L), .FirstWord_H (FirstWord_H),   // commented out in GEMA (see the note in #6)
.Switch_end  (Switch_end),                                  // new handshake output
.Req_p       (Req_p)                                        // new handshake output
```

### #12 — `LISA_Controller` instance (MODIFIED, FGEMA 777-830, GEMA 382-403)

```verilog
.ArrayReady_L (ArrayReady_L),
.ArrayReady_H (ArrayReady_H),
```

The controller's two outputs now go to the wires declared in #4 (in GEMA they went to implicit
wires; nothing reads them in either version), plus indentation.

## Reproduce this page

```bash
tr -d '\r' < <GEMA folder>/LISA.v > gema.v
grep -vE '^//===== MCGEMA CHANGE|^//       - GEMA had:' rtl/LISA.v > fgema.v
diff -w -B gema.v fgema.v        # 36 lines '<' (GEMA), 188 lines '>' (FGEMA)
```
