# mc_mux — the owner's word out of a packed per-core vector

A shared layer memory has one address input per port, but four cores drive an address towards
it. Exactly one core owns the layer at a time ([mc_layer_arb](mc_layer_arb.md)), and its address
and read enable are the ones the memory must see. `mc_mux` picks that core's word out of a packed
vector that holds one word per core, using the arbiter's one-hot `own` vector as the select. When
nobody owns the layer, the output is zero, so the memory sees "no read". The mux is built as an
AND-OR (every word masked by its own select bit, then ORed), not as a priority chain. In simulation
it stops with `FATAL` if the select ever has more than one bit set. See
[Fig. 9](fig09_mc_layer_arb.png) (part c), [Fig. 8](fig08_shared_layers.png) for where the 24 muxes
sit, and the source [rtl/mc_mux.v](../../rtl/mc_mux.v).

![Fig. 9. Internal structure of the layer arbiter (mc_layer_arb), with mc_lane_join and mc_mux](fig09_mc_layer_arb.png)

## Where it sits

`mc_top` instantiates **24** `mc_mux`: 8 per shared layer group (L0, L1, L2), at
`mc_top.v:1114-1161`. Each one takes the packed per-core bus `<signal>_v` from the cores (core *i*
in bits `[i*W +: W]`) and drives the single bus of the same name into the shared memory ports
(Fig. 1, [../fgema_architecture.png](../fgema_architecture.png), shared layer memories):

| instance | mc_top line | W | sel | din (from cores) | dout → memory pin |
|---|---|---|---|---|---|
| `mx_ArrayAddress_L_L0` | 1114 | 9 (`AIW_L0`) | `own_L0_sh` | `ArrayAddress_L_L0_v` | `L0_DS.addra` |
| `mx_ArrayAddress_H_L0` | 1116 | 9 | `own_L0_sh` | `ArrayAddress_H_L0_v` | `L0_DS.addrb` |
| `mx_NextMB_Index_L_L0` | 1118 | 9 | `own_L0_sh` | `NextMB_Index_L_L0_v` | `L0_M_Mem.addra`, `L0_B_Mem.addra` |
| `mx_NextMB_Index_H_L0` | 1120 | 9 | `own_L0_sh` | `NextMB_Index_H_L0_v` | `L0_M_Mem.addrb`, `L0_B_Mem.addrb` |
| `mx_MemReadEn_L_L0` | 1122 | 1 | `own_L0_sh` | `MemReadEn_L_L0_v` | `L0_DS.ena` |
| `mx_MemReadEn_H_L0` | 1124 | 1 | `own_L0_sh` | `MemReadEn_H_L0_v` | `L0_DS.enb` |
| `mx_ReadNextMB_L_L0` | 1126 | 1 | `own_L0_sh` | `ReadNextMB_L_L0_v` | `L0_M_Mem.ena`, `L0_B_Mem.ena` |
| `mx_ReadNextMB_H_L0` | 1128 | 1 | `own_L0_sh` | `ReadNextMB_H_L0_v` | `L0_M_Mem.enb`, `L0_B_Mem.enb` |
| `mx_ArrayAddress_L_L1` | 1130 | 13 (`AIW_L1`) | `own_L1_sh` | `ArrayAddress_L_L1_v` | `L1_DS.addra` |
| `mx_ArrayAddress_H_L1` | 1132 | 13 | `own_L1_sh` | `ArrayAddress_H_L1_v` | `L1_DS.addrb` |
| `mx_NextMB_Index_L_L1` | 1134 | 13 | `own_L1_sh` | `NextMB_Index_L_L1_v` | `L1_M_Mem.addra`, `L1_B_Mem.addra` |
| `mx_NextMB_Index_H_L1` | 1136 | 13 | `own_L1_sh` | `NextMB_Index_H_L1_v` | `L1_M_Mem.addrb`, `L1_B_Mem.addrb` |
| `mx_MemReadEn_L_L1` | 1138 | 1 | `own_L1_sh` | `MemReadEn_L_L1_v` | `L1_DS.ena` |
| `mx_MemReadEn_H_L1` | 1140 | 1 | `own_L1_sh` | `MemReadEn_H_L1_v` | `L1_DS.enb` |
| `mx_ReadNextMB_L_L1` | 1142 | 1 | `own_L1_sh` | `ReadNextMB_L_L1_v` | `L1_M_Mem.ena`, `L1_B_Mem.ena` |
| `mx_ReadNextMB_H_L1` | 1144 | 1 | `own_L1_sh` | `ReadNextMB_H_L1_v` | `L1_M_Mem.enb`, `L1_B_Mem.enb` |
| `mx_ArrayAddress_L_L2` | 1146 | 17 (`AIW_L2`) | `own_L2` | `ArrayAddress_L_L2_v` | `L2_DS.addra` |
| `mx_ArrayAddress_H_L2` | 1148 | 17 | `own_L2` | `ArrayAddress_H_L2_v` | `L2_DS.addrb` |
| `mx_NextMB_Index_L_L2` | 1150 | 17 | `own_L2` | `NextMB_Index_L_L2_v` | `L2_M_Mem.addra`, `L2_B_Mem.addra` (via `_q`, a wire here) |
| `mx_NextMB_Index_H_L2` | 1152 | 17 | `own_L2` | `NextMB_Index_H_L2_v` | `L2_M_Mem.addrb`, `L2_B_Mem.addrb` (via `_q`) |
| `mx_MemReadEn_L_L2` | 1154 | 1 | `own_L2` | `MemReadEn_L_L2_v` | `L2_DS.ena` |
| `mx_MemReadEn_H_L2` | 1156 | 1 | `own_L2` | `MemReadEn_H_L2_v` | `L2_DS.enb` |
| `mx_ReadNextMB_L_L2` | 1158 | 1 | `own_L2` | `ReadNextMB_L_L2_v` | `L2_M_Mem.ena`, `L2_B_Mem.ena` (via `_q`) |
| `mx_ReadNextMB_H_L2` | 1160 | 1 | `own_L2` | `ReadNextMB_H_L2_v` | `L2_M_Mem.enb`, `L2_B_Mem.enb` (via `_q`) |

All have `N = NC = 4`. The `_q` signals of the layer-2 coefficient memories are plain wires in this
build (`LAYERREG = 0`, `g_noaddrreg`, `mc_top.v:1511-1516`). The memory instances are at
`mc_top.v:1169-1257`. Only addresses and enables go through muxes: the read data of each port is
one bus wired to every core.

Two typical instances (`mc_top.v:1113-1115` and `:1152-1153`):

```verilog
    // the owning core's word reaches the memory; nobody owning drives zero
    mc_mux #(.N(NC), .W(AIW_L0)) mx_ArrayAddress_L_L0 (
        .sel(own_L0_sh), .din(ArrayAddress_L_L0_v), .dout(ArrayAddress_L_L0));
```

```verilog
    mc_mux #(.N(NC), .W(AIW_L2)) mx_NextMB_Index_H_L2 (
        .sel(own_L2), .din(NextMB_Index_H_L2_v), .dout(NextMB_Index_H_L2));
```

**Other `mc_mux` instances.** The same module is used inside the memory ports
([mc_port](mc_port.md), `mc_port.v:195-199`, `:444-451`, `:477-478`, `:627-631`, `:670`), where the
select is a port grant or the layer-3 `own`. The replicated layer-0/1 groups of `mc_top`
(`mc_top.v:1298-1313`, `:1387-1402`) also contain `mc_mux` instances, but they are built only for
`LAYERREP > 1` / `L1REP > 1` and do not exist in this build.

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores (words in `din`, bits in `sel`) | `.N(NC)` in every instance |
| `W` | 9, 13, 17 or 1 | width of one word | `.W(AIW_L0)` = 9, `.W(AIW_L1)` = 13, `.W(AIW_L2)` = 17 (`mc_top.v:69, 74, 79`), or `.W(1)` for enables |

## Ports

| port | dir | width | connected to (in mc_top) | meaning |
|---|---|---|---|---|
| `sel` | in | N | `own_L0_sh`, `own_L1_sh` or `own_L2` (arbiter `own`) | one-hot (or zero): the owner core |
| `din` | in | N×W | `<signal>_v` from the four cores | every core's word, core *i* in `[i*W +: W]` |
| `dout` | out | W | shared memory address or enable | the owner's word, or 0 if nobody owns |

The module is purely combinational: no clock, no reset.

## How it works

Mask every word with its own select bit (`rtl/mc_mux.v:50-57`):

```verilog
    // every core's word, masked by its own select bit
    wire [N*W-1:0] masked;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : mask
            assign masked[g*W +: W] = din[g*W +: W] & {W{sel[g]}};
        end
    endgenerate
```

Then OR the N masked words (`rtl/mc_mux.v:59-69`):

```verilog
    // OR across the N words (the loop is an OR tree, not a chain: no term
    // depends on another)
    reg [W-1:0] acc;
    integer i;
    always @* begin
        acc = {W{1'b0}};
        for (i = 0; i < N; i = i + 1)
            acc = acc | masked[i*W +: W];
    end

    assign dout = acc;
```

* `masked`: core *g*'s word if `sel[g] = 1`, otherwise zero.
* `acc`: the OR of all masked words. With a one-hot `sel` this is the owner's word. With
  `sel = 0` it is zero.
* Each output bit depends on 8 signals (4 data bits and 4 select bits). In the seed-3 netlist
  every output bit is two LUTs: the timing report shows them as `acc<k>_SW0` and `acc<k>`
  (see "Critical path" below). The LUT counts in "Resources" (2 per output bit) agree with this.

**Why zero when nobody owns, and why AND-OR.** The header comment (`mc_mux.v:9-37`) explains that
this replaces 37 hand-written chains of the form `ip_L0_c1 ? a_c1 : ip_L0_c2 ? a_c2 : a_c3`. In those
chains the last core was the fallback: it was driven at the memory whenever nobody owned the layer,
and a fourth core could never be selected. The AND-OR form has no ordering and no fallback.

**Simulation check** (`rtl/mc_mux.v:71-85`):

```verilog
    // synthesis translate_off
    // The contract the AND-OR form relies on. `sel` is driven by registers
    // that change on the clock edge, so a sample one time unit later sees
    // the settled value, never a delta-cycle glitch.
    integer ones, b;
    always @(sel) begin
        #1;
        ones = 0;
        for (b = 0; b < N; b = b + 1) if (sel[b] === 1'b1) ones = ones + 1;
        if (ones > 1) begin
            $display("FATAL mc_mux: sel=%b is not one-hot (%0d bits set)", sel, ones);
            $finish;
        end
    end
    // synthesis translate_on
```

On every change of `sel` it waits 1 ns (the `timescale` unit) and counts the bits that are 1. More
than one stops the simulation. The comment says `sel` comes from registers. In `mc_top` it is the
arbiter's `own`, which is a decode of the queue's place registers (`head[g] = (p[g] == 1)`,
`mc_queue.v:139`): combinational logic after registers, so it is settled well within 1 ns of the
edge in a zero-delay simulation.

## Critical path

The README ("Critical path (seed 3)") shows that the two worst paths of the 100 MHz build end in the
layer-2 shared memories and pass through a layer-2 owner mux. From `impl_s3_mc_pins/top.twr`:

* **Worst path, slack 0.000 ns** (`top.twr:38-99`): core 0 read chunk → layer-2 high-lane correction
  (22-bit compare, `CorrectPrediction`, fanout 104) → next model index → **`mx_NextMB_Index_H_L2`** →
  `NextMB_Index_H_L2<12>` (fanout 25) → CoreGen decoder of `L2_B_Mem` → RAMB36 enable. The rows of
  the mux (`top.twr:82-88`):

  ```
      SLICE_X112Y168.B3        net (fanout=1)        1.226   core/NextMB_Index_H_L2_v<12>
      SLICE_X112Y168.B         Tilo                  0.043   ...
                                                             core/mx_NextMB_Index_H_L2/acc<12>_SW0
      SLICE_X112Y168.A4        net (fanout=1)        0.224   core/mx_NextMB_Index_H_L2/N8
      SLICE_X112Y168.A         Tilo                  0.043   ...
                                                             core/mx_NextMB_Index_H_L2/acc<12>
      SLICE_X127Y200.A4        net (fanout=25)       1.930   core/NextMB_Index_H_L2<12>
  ```

* **Next path, slack 0.001 ns** (`top.twr:428-477`): core 0 read chunk → layer-2 low-lane correction
  → `ArrayAddress_L_L2_v<3>` → **`mx_ArrayAddress_L_L2`** → `ArrayAddress_L_L2<3>` with **fanout 276**
  straight to RAMB36 address pins of `L2_DS` (`top.twr:466-472`). The wire from core 0 to the mux is
  3.146 ns.

Why these muxes are on the critical path:

1. **No register between the core and the memory.** Inside one clock, GEMA's core compares the read
   chunk with the predicted data, picks the next address and sends it to the memory (README point 1).
   `mc_mux` is combinational and sits on this same path (README point 2). Its own delay is small:
   two LUTs and the short wire between them, 0.043 + 0.224 + 0.043 = 0.310 ns on the worst path.
2. **The mux joins four cores at one place.** All four cores' address bits must meet in the mux, and
   the mux output must then reach the memory. The cores are placed in two regions (cores 0-1 bottom,
   cores 2-3 top; README "Implementation"), so at least one side of the mux is far from a core. On
   the worst path the wires into and out of the mux are 1.226 ns and 1.930 ns; on the next path the
   wire into it alone is 3.146 ns.
3. **The layer-2 memories are large.** `L2_DS` (138 BRAM), `L2_M_Mem` (207) and `L2_B_Mem` (78) are
   spread over the chip, so each mux output bit drives many far BRAM pins (fanout 276 for an
   `L2_DS` address bit). The layer-0/1 muxes drive much smaller memories (6 and 42 BRAM) and do not
   appear among the worst paths.

The README lists the two ways to cut the path, both outside FGEMA's rules for this build: a register
between the core's address and the memory (a GEMA core change, because GEMA expects the data one
clock after the address; `mc_top` has this as `LAYERREG = 2`, used only with a modified core), or a
second copy of the memories (excluded by "model memory BRAM = GEMA's").

## Timing example

`mc_mux` has no state; `dout` follows `sel` and `din` in the same clock. Measured values of
`mx_ArrayAddress_L_L0` around a hand-over (package simulation, observation-only monitor not in the
package; cycle *n* = period starting at the edge where `ccc = n`; see
[Fig. 35](fig35_layer0_handover.png)):

| cycle | `sel` (= `own_L0_sh`) | `din` word of the owner | `dout` (`ArrayAddress_L_L0`) | `MemReadEn_L_L0` |
|---|---|---|---|---|
| 63 | `0000` (nobody owns) | — | 0 | 0 |
| 64 | `0001` | core 0: 0 | 0 | 0 |
| 65 | `0001` | core 0: 6 | 6 | 1 |
| 443 | `0001` | core 0: 246 | 246 | 1 |
| 445 | `0001` | core 0: 224 | 224 | 0 |
| 446 | `0010` (core 1 granted) | core 1: 309 | 309 | 0 |
| 447 | `0010` | core 1: 309 | 309 | 1 |

Corner cases:

* **`sel = 0`**: `dout = 0` (cycle 63). The enable outputs are 0 as well, so the memory does no read.
* **Owner not reading**: the owner's address is still driven (cycles 445, 446), with enable 0; the
  memory ignores it.
* **Two-hot `sel`**: the output would be the OR of two words. It cannot happen with the arbiter as
  `sel` driver; in simulation it stops with `FATAL mc_mux` (never printed in the package run, which
  ends with `ALL PASS`).

## Behaviour in this build

* All 24 `mc_top` instances are active.
* Only addresses and enables are muxed; the read data of each memory port is broadcast to all cores.
* Simulation-only code: the one-hot check between `synthesis translate_off` / `translate_on`
  (`mc_mux.v:71-85`). XST does not see it.
* No output is left unused.

## Resources

`impl_s3_mc_pins/top_map.mrp`, Section 13 (seed 3). No registers, LUTRAM, BRAM or DSP.

| instances | W | LUTs each | LUTs | Slices |
|---|---|---|---|---|
| `mx_ArrayAddress_{L,H}_L0`, `mx_NextMB_Index_{L,H}_L0` | 9 | 18 | 72 | 6 + 4 + 7 + 4 = 21 |
| `mx_ArrayAddress_{L,H}_L1`, `mx_NextMB_Index_{L,H}_L1` | 13 | 26 | 104 | 0 + 0 + 4 + 7 = 11 |
| `mx_ArrayAddress_{L,H}_L2`, `mx_NextMB_Index_{L,H}_L2` | 17 | 34 | 136 | 2 + 10 + 10 + 8 = 30 |
| 12 enable muxes (`mx_MemReadEn_*`, `mx_ReadNextMB_*`) | 1 | 2 | 24 | 7 |
| **24 instances** | | | **336** | **69** |

Slices are counted where MAP placed the LUTs; a mux whose LUTs share slices with the memory logic
can show 0 slices (e.g. `mx_ArrayAddress_L_L1`, 26 LUTs, 0 slices). The 336 LUTs and 69 slices
are part of the README row "Layer arbiters, lane joins, muxes" (159 / 60 / 552), together with the
arbiters ([mc_layer_arb](mc_layer_arb.md), 86 / 36 / 192) and the lane joins
([mc_lane_join](mc_lane_join.md), 4 / 24 / 24).

## Verification

* **System simulation** (`sim/run_sim.sh`, README section 1): 500 reads, 49,614 cycles, every read
  identical to GEMA. A wrong word at a shared memory would change a core's model index and its result.
* **Self-check:** the `FATAL mc_mux` one-hot check above, active in every simulation of the package.
* There is no separate unit test of `mc_mux` in this package.

## Related

* [mc_layer_arb.md](mc_layer_arb.md): drives `sel`; also explains the shared-memory subsystem.
* [mc_lane_join.md](mc_lane_join.md): the release that moves `sel` to the next core.
* [mc_port.md](mc_port.md): other `mc_mux` instances, inside the memory ports.
* [gema_core.md](gema_core.md): where the addresses and enables come from.
* [mc_top.md](mc_top.md), [mc_pins.md](mc_pins.md).
* README: [Critical path](../../README.md#critical-path-seed-3),
  [Resources](../../README.md#resources-seed-3-from-top_mapmrp),
  [Configuration](../../README.md#configuration).
