# mc_lane_join — a layer is released only when both lanes have finished

A GEMA core works on a layer with two lanes at the same time, the low lane (L) and the high lane
(H). Each lane has its own correction state machine (`PredictionCorrection`), and each one pulses
an end signal (`ip_end_L_Lk` or `ip_end_H_Lk`) when it is done. The two lanes usually finish on
different clocks. The shared layer memory may be given to the next core only after **both** lanes
are done, because the two lanes use the memory's two ports. `mc_lane_join` remembers which lane
has already ended and produces exactly one release pulse, on the clock where the second lane
ends. That pulse is the `rel` input of the layer arbiter ([mc_layer_arb](mc_layer_arb.md)), ORed
there with the core's `Finish` (`RELFIN = 1`, see "One lane never ends"). See
[Fig. 9](fig09_mc_layer_arb.png) (part b), [Fig. 35](fig35_layer0_handover.png) for a measured
example, and the source [rtl/mc_lane_join.v](../../rtl/mc_lane_join.v).

![Fig. 9. Internal structure of the layer arbiter (mc_layer_arb), with mc_lane_join and mc_mux](fig09_mc_layer_arb.png)

Releasing too early (on the first lane) would let a second core into a layer whose memory ports
the first core is still using. Never releasing would hold the layer for ever. The code comment
(`mc_lane_join.v:20-25`) notes that both errors are silent: the memory answers whoever drives it.

## Where it sits

`mc_top` has one instance per layer, all with `N = NC = 4` (Fig. 1,
[../fgema_architecture.png](../fgema_architecture.png), shared layer memories; Fig. 8):

| instance | mc_top line | clear | end_l | end_h | both → |
|---|---|---|---|---|---|
| `join_L0` | `mc_top.v:733` | `ip_start_L0_v` | `ip_end_L_L0_v` | `ip_end_H_L0_v` | `rel_L0` → `arb_L0.rel` (ORed with `relfin_v`) |
| `join_L1` | `mc_top.v:760` | `ip_start_L1_v` | `ip_end_L_L1_v` | `ip_end_H_L1_v` | `rel_L1` → `arb_L1.rel` (ORed with `relfin_v`) |
| `join_L2` | `mc_top.v:787` | `ip_start_L2_v` | `ip_end_L_L2_v` | `ip_end_H_L2_v` | `rel_L2` → `arb_L2.rel` (ORed with `relfin_v`) |
| `join_L3` | `mc_top.v:810` | `ip_start_L3_v` | `ip_end_L_L3_v` | `ip_end_H_L3_v` | `rel_L3` → `arb_L3.rel` (ORed with `Switch_end_v \| Finish_v`) |

Bit *i* of every vector belongs to core *i*. The signals come from the cores:

* `ip_start_Lk` is pulsed by the layer FSM in state `001` (`Layer0.v:411`, `Layer1.v:414`,
  `Layer2.v:413`, `Layer3.v:378`). It is also the arbiter's request.
* `ip_end_L_Lk` / `ip_end_H_Lk` (layers 0-2) are pulsed by the lane's `PredictionCorrection` in its
  last state `4'b1010` (`PredictionCorrection.v:401-403`); for layer 3 by `PredictionCorrection_L3`
  (`PredictionCorrection_L3.v:303`).

The layer-0 instance (`mc_top.v:731-738`):

```verilog
    // both lanes must finish before the layer is free; they end on different
    // clocks, so the pair is joined before the arbiter sees a release
    mc_lane_join #(.N(NC)) join_L0 (
        .Clk(Clk), .Reset(Reset),
        .clear (ip_start_L0_v),
        .end_l (ip_end_L_L0_v),
        .end_h (ip_end_H_L0_v),
        .both  (rel_L0));
```

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores; one join per core, side by side | `.N(NC)` in every instance (`NC = 4`) |

## Ports

| port | dir | width | connected to (in mc_top) | meaning |
|---|---|---|---|---|
| `Clk` | in | 1 | `Clk` | clock |
| `Reset` | in | 1 | `Reset` | synchronous reset, clears both memories |
| `clear` | in | N | `ip_start_Lk_v` | core *i* is entering the layer: forget any old lane end |
| `end_l` | in | N | `ip_end_L_Lk_v` | one-clock pulse: the low lane of core *i* finished |
| `end_h` | in | N | `ip_end_H_Lk_v` | one-clock pulse: the high lane of core *i* finished |
| `both` | out | N | `rel_Lk` → arbiter `rel` | one-clock pulse: both lanes of core *i* are now done |

## How it works

Two registers per core remember a lane end that has already been seen (`rtl/mc_lane_join.v:40-49`):

```verilog
    reg [N-1:0] seen_l;
    reg [N-1:0] seen_h;

    // both lanes are in once the pulse now completes what was already seen
    wire [N-1:0] have_l = seen_l | end_l;
    wire [N-1:0] have_h = seen_h | end_h;
    wire [N-1:0] done   = have_l & have_h;

    // one clock wide: only on the edge that completes the pair
    assign both = done & (end_l | end_h);
```

* `seen_l[i]` / `seen_h[i]`: the low / high lane of core *i* ended in an earlier clock of this pass.
* `have_l`, `have_h`: the lane has ended now or before.
* `done`: both lanes have ended.
* `both`: `done` **and** one of the end pulses is present in this clock. This makes `both` exactly
  one clock wide: it fires on the clock of the second end (or of both ends, if they come
  together), and not again later.

`both` is combinational from the end pulses, so the release reaches the arbiter in the **same**
clock as the second lane's `ip_end`. The registers are updated on the clock edge
(`rtl/mc_lane_join.v:51-67`):

```verilog
    integer i;
    always @(posedge Clk) begin
        if (Reset) begin
            seen_l <= {N{1'b0}};
            seen_h <= {N{1'b0}};
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                if (clear[i] || done[i]) begin
                    seen_l[i] <= 1'b0;
                    seen_h[i] <= 1'b0;
                end else begin
                    if (end_l[i]) seen_l[i] <= 1'b1;
                    if (end_h[i]) seen_h[i] <= 1'b1;
                end
            end
        end
    end
```

* When the pair completes (`done[i]`), both memories are cleared, ready for the next pass.
* When core *i* enters the layer again (`clear[i]`, its `ip_start`), both memories are also
  cleared. This drops a single lane end left over from an earlier pass (for example, if one lane
  had ended and the other had not).
* Otherwise an end pulse sets its memory bit.

The four cores are independent: the loop touches only bit *i* for core *i*.

## Timing example

Cycle *n* is the clock period that starts at the edge where the testbench counter `ccc` equals *n*.
The first example is measured (core 0, layer 0, package simulation, observation-only monitor not
included in the package; see [Fig. 35](fig35_layer0_handover.png)). The others follow from the code.

**High lane first, then low lane (measured).**

| cycle | inputs (core 0) | internal state at start of cycle | outputs |
|---|---|---|---|
| 442 | — | `seen_l = 0`, `seen_h = 0` | `both[0] = 0` |
| 443 | `end_h = 1` | `seen_l = 0`, `seen_h = 0` → `done = 0` | `both[0] = 0` |
| 444 | — | `seen_h = 1` | `both[0] = 0` |
| 445 | `end_l = 1` | `seen_h = 1` → `done = 1` | **`both[0] = 1`** (= `rel_L0[0]`) |
| 446 | — | `seen_l = seen_h = 0` (cleared by `done`) | `both[0] = 0`; arbiter now gives layer 0 to the next core |

**Both lanes in the same clock.** `have_l = have_h = 1`, so `both` is 1 in that clock. The
registers are never set (`done` takes priority) and stay 0.

**Low lane first.** Symmetric to the measured case: `seen_l` is set, and `both` fires with `end_h`.

**New pass while one lane end is remembered.** `clear` (the new `ip_start`) resets both bits at the
next edge, so the stale end cannot complete the new pass. If an `end_*` pulse arrived in the same
clock as `clear` without completing a pair, it would be dropped as well, because `clear` has
priority in the `if`. A core cannot end a lane in the same clock as it starts the same layer, so
this does not happen in practice (not checked by any assertion).

**One lane never ends.** `both` never fires for that pass. In the correction FSM a lane leaves
without `ip_end` only through a range violation (`PredictionCorrection.v:303-305` and `:344-346`;
likewise `PredictionCorrection_L3`). On its own, `mc_lane_join` would leave the core as owner until
it passed the same layer normally again, and if it never did (its last read) the other cores would
wait forever. mc_top closes this outside the module (WORK-RELFIN-01): with `RELFIN = 1` (package
default) the core's `Finish` is ORed into the arbiter's release, `.rel (rel_Lk | relfin_v)`
(`mc_top.v:725`, `:766`, `:793`, `:818`). A range violation always ends the read with `Finish`
(both lanes: `ReadChunkHandling` state `4'b0100` → `False` + `Finish`,
`ReadChunkHandling.v:429-434`; one lane: the layer goes on with the other lane and the read still
ends with `Finish`), so the hold lasts at most until the end of that read. The lane's remembered
`seen_*` bit is harmless: the core's next `ip_start` on this layer clears it (`clear` has
priority). A `Finish` from a core that holds no layer is ignored by mc_queue. In the monitor run,
for layers 0-2, every one of the 716 passes per layer produced a release through `both`, so no
range violation occurred in this workload; the release on `Finish` is tested by the unit bench
`sim/unit/tb_relfin.v` ([mc_layer_arb.md](mc_layer_arb.md), "Verification").

## Behaviour in this build

* `join_L0`, `join_L1`, `join_L2` are active and drive the releases of the three layer arbiters.
* `join_L3` runs in simulation, but its output only feeds `arb_L3`, whose stall is masked with
  `TAGGED = 1`. XST removes it ("Hierarchical block <join_L3> is unconnected in block <core>",
  `impl_s3_mc_pins/top.syr:7603`), together with `arb_L3` (`top.syr:7605`).
* No unused outputs, no `$display`, no simulation-only code.

## Resources

`impl_s3_mc_pins/top_map.mrp`, Section 13 (seed 3):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP |
|---|---|---|---|---|---|---|
| `join_L0` | 1 | 8 | 4 | 0 | 0 | 0 |
| `join_L1` | 0 | 8 | 4 | 0 | 0 | 0 |
| `join_L2` | 2 | 8 | 4 | 0 | 0 | 0 |
| `join_L3` | removed by XST | | | | | |
| **sum** | **3** | **24** | **12** | 0 | 0 | 0 |

The 8 registers per instance are `seen_l` and `seen_h`, 4 bits each. This sum is part of the README
row "Layer arbiters, lane joins, muxes" (132 slices / 60 registers / 558 LUTs).

## Verification

* **System simulation** (`sim/run_sim.sh`, README section 1): 500 reads, 49,614 cycles, every read
  identical to GEMA. An early release would let two cores drive one shared memory; a missing
  release would freeze the waiting cores and trigger the testbench's `FATAL: no-progress stall`
  after 20,000 clocks without a result (README section 1). Neither happens.
* The module has no self-check. There is no unit test of `mc_lane_join` itself in this package;
  the unit bench `sim/unit/tb_relfin.v` (`sim/unit/run_relfin.sh`) tests the case where it gives no
  release (a lane ended by a range violation) and `Finish` releases the layer instead
  ([mc_layer_arb.md](mc_layer_arb.md), "Verification"). The pass/release counts above come from a
  one-off monitor run made for this document, not part of the package.

## Related

* [mc_layer_arb.md](mc_layer_arb.md): consumes `both` as `rel`; also explains the whole shared-memory
  subsystem.
* [mc_mux.md](mc_mux.md): the owner muxes that switch when the release moves ownership.
* [gema_core.md](gema_core.md): where `ip_start` / `ip_end` come from in the core.
* [mc_top.md](mc_top.md).
* README: [The GEMA core files](../../README.md#the-gema-core-files) (group 3, handshakes),
  [Resources](../../README.md#resources-seed-3-from-top_mapmrp).
