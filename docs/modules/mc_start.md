# mc_start — staggered start: releases the four cores one after another

A GEMA core waits in its idle state until its `Start` input is pulsed once. If all four
cores were started on the same clock, their first memory accesses would arrive together.
`mc_start` releases them one after another instead:

* core 0 as soon as its read buffer holds a complete read;
* core *i* (*i* ≥ 1) when core *i*−1 reaches layer 1 of the model, i.e. its first `ip_start_L1`
  pulse (layer 1 has started a chunk).

Each core gets exactly **one** `Start` pulse in the whole run. After that the core takes its
next read by itself (see "Why one pulse is enough" below). See [Fig. 5](fig05_mc_start.png) and
the source [rtl/mc_start.v](../../rtl/mc_start.v).

![Fig. 5. Internal structure of the staggered start (mc_start)](fig05_mc_start.png)

Until 2026-11-28 the module also had an extra per-core delay (`STAGGER`) and a repeat-start path
(`rearm`, `ready`, `again`, `armed`). Both were removed:

* The repeat path was dead: mc_top tied `rearm` to 0, so `again` never set, `ready` had no effect
  and `armed` was not connected.
* `STAGGER` was 0 in the build, and a larger value does not help. Measured (ISim, `tb_fgema`,
  NC = 4, L = 1024, 500 reads, every read equal to GEMA in each run): `STAGGER` = 0 → 49,614
  clocks, 4 → 49,614, 16 → 49,661, 64 → 49,735. The trigger chain already spreads the cores
  (next sections); holding them longer only delays the run.

## Where it sits

There is one instance, `starter`, in mc_top (`mc_top.v:621-625`). In Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)) it is the "Staggered Start" block.
It reads the `ready` output of [read buffer](mc_buffer.md) 0 and the `ip_start_L1` outputs of
the [GEMA cores](gema_core.md). It drives the cores' `Start` inputs. None of its ports
reaches the package pins.

| signal in mc_top | port | note |
|---|---|---|
| `buf_ready[0]` | `input_ready` | `mc_top.v:623`: buffer 0 holds a complete read |
| `ip_start_L1_v` | `l1_start` | `mc_top.v:624`; from each core's `ip_start_L1` output (`mc_top.v:1607`), the same signal that requests layer 1 from `arb_L1` |
| `Start_v` | `start` | `mc_top.v:625`; to each core's `Start` (`mc_top.v:1506`) |

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores | `mc_top.v:621` (`.N(NC)`), `NC = 4` from the testbench / `build.sh` |

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock; synchronous reset |
| `input_ready` | in | 1 | `buf_ready[0]` | trigger of core 0: its buffer holds a complete read |
| `l1_start` | in | 4 | `ip_start_L1_v` | core *i* pulses `ip_start_L1` when its layer 1 starts a chunk |
| `start` | out | 4 | `Start_v` → core `Start` | registered, one-clock pulse per core |

## How it works

### Trigger chain

`rtl/mc_start.v:46-54`
```verilog
    // core 0 waits on its own input; core i waits on core i-1
    wire [N-1:0] trigger;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : trig
            if (g == 0) assign trigger[g] = input_ready;
            else        assign trigger[g] = l1_start[g-1];
        end
    endgenerate
```

(Fig. 5, "Trigger Chain": wiring only.) `trigger[0]` = buffer 0 ready, `trigger[1]` =
`ip_start_L1[0]`, `trigger[2]` = `ip_start_L1[1]`, `trigger[3]` = `ip_start_L1[2]`. `ip_start_L1[3]` is not used.

`ip_start_L1` comes from layer 1 of the core: it is the layer's request to `arb_L1`, one of the
GEMA core changes (change #16 in `Layer1.v`). Until 2026-11-28 `mc_start` used a separate signal
(`Pip1`, later `L1_SearchStart`, set two states later in `3'b011`); it was removed because
`ip_start_L1` gives the same result (49,614 clocks, 500/500 reads equal to GEMA), with every core
started two clocks earlier.

`rtl/Layer1.v:411-417`
```verilog
	3'b001: begin
		LoadMR  <= 1'b1;
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in mc_top =====
		ip_start_L1  <= 1'b1;
//===== MCGEMA CHANGE #16 END =====
		N_State <= 3'b010;
	end
```

`ip_start_L1` is cleared at the top of the same combinational block (`Layer1.v:401`). So it is
a **one-clock pulse for every layer-1 chunk**, not a level. Only
the first pulse matters here, because `pending` is cleared at the release.

### Release slice (one per core)

`rtl/mc_start.v:56-67`
```verilog
    always @(posedge Clk) begin
        if (Reset) begin
            pending <= {N{1'b1}};
            start   <= {N{1'b0}};
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                start[i] <= pending[i] & trigger[i];
                if (trigger[i])
                    pending[i] <= 1'b0;
            end
        end
    end
```

(Fig. 5, "Release Slice, core i", four copies.) The registers per core are:

* `pending[i]`: 1 from reset until core *i* has been released ("PENDING" state in Fig. 5).
* `start[i]`: the output register. It is 1 for exactly one clock, the clock after the cycle in
  which `pending[i]` and `trigger[i]` are both 1, and 0 otherwise.

Core *i* is released in the cycle its trigger is high, and its `Start` is high one clock later.
The trigger is a one-clock pulse, so no latch is needed: the release happens in the pulse cycle.

### Why one pulse is enough

`Start` enters the core's `ReadChunkHandling` (`LISA.v:431`). It is only looked at in the
idle state `4'b0000`:

`rtl/ReadChunkHandling.v:389-396`
```verilog
		4'b0000: begin
			if(Start) begin
				LoadInfo <= 1'b1;
				N_State  <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
```

When a read ends (`Finish`), the state machine goes to `4'b0001`, not to `4'b0000`
(`ReadChunkHandling.v:433, 447, 500, 509`). In `4'b0001` it waits for `InputDataReady` from
its buffer and starts the next read alone. It returns to `4'b0000` only when its read counter
reaches zero (`ZeroReads`, `ReadChunkHandling.v:398-400`). A second `Start` is therefore never
needed, and pulsing it again would restart a core mid-read.

Note that the release of core *i* ≥ 1 does **not** check its own buffer. A started core waits
in `4'b0001` until `InputDataReady` arrives. In the reported run cores 1-3 are started before
their buffers hold a read (next section).

## Timing example

The reported simulation (ISim, `tb_fgema`, NC = 4, L = 1024; cycle numbers are the testbench
counter `ccc`). All values were read from a VCD of the run.

![Fig. 26. Staggered start of the four cores (mc_start)](fig26_start_chain.png)

| cycle | inputs | internal state | outputs |
|---|---|---|---|
| 2-54 | `input_ready` = 0, `l1_start` = 0000 | `pending` = 1111 | `start` = 0000 |
| 55 | `input_ready` = 1 (buffer 0 complete) | release condition for core 0 | `start` = 0000 |
| 56 | – | `pending` = 1110 | `start` = 0001: core 0 `Start` |
| 57 | – | – | `start` = 0000 |
| 92 | `l1_start[0]` = 1 (core 0, first layer-1 chunk) | release condition for core 1 | – |
| 93 | – | `pending` = 1100 | `start` = 0010: core 1 `Start` |
| 104 | – (buffer 1 complete) | – | core 1 gets `InputDataReady` from 105 |
| 143 | `l1_start[1]` = 1 | release condition for core 2 | – |
| 144 | – | `pending` = 1000 | `start` = 0100: core 2 `Start` (buffer 2 ready at 153) |
| 189 | `l1_start[2]` = 1 | release condition for core 3 | – |
| 190 | – | `pending` = 0000 | `start` = 1000: core 3 `Start` (buffer 3 ready at 202) |
| 279, … | `l1_start[0]` pulses again (next layer-1 chunks) | `pending` = 0000: no effect | `start` = 0000 for the rest of the run |

The core starts are spread over 56 → 93 → 144 → 190: 37, 51 and 46 clocks apart. The gap is the
time from a core's `Start` to its first layer-1 chunk: loading chunk 0 and running layer 0.

**Corner cases** (from the code):

* *Trigger while `pending` = 0*: ignored; `start` stays 0.
* *Two cores' triggers in the same cycle*: each slice is independent, so both are released
  together. With this chain it would need core *i*−1's `ip_start_L1` and core *j*−1's `ip_start_L1` in the
  same cycle while both are pending; it did not happen in the reported run.

## Behaviour in this build

* **Active:** the trigger chain, `pending`, `start`.
* **Unused:** `l1_start[3]` (no core after core 3).
* No simulation-only check in this module.
* The comment in mc_top above the starter (`mc_top.v:618`) says core 0 goes "when buffer 0
  holds a whole read", matching `buf_ready[0]`.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3), row
`mc_pins/core/starter` (one instance, no sub-blocks). This implementation was made **before**
the 2026-11-28 cleanup, when the module still had the `hold_run` latch:

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP48E1 |
|---|---|---|---|---|---|---|
| `starter` | 2 | 12 | 8 | 0 | 0 | 0 |

The 12 registers fit `pending`, `hold_run` and `start` (4 bits each). The current module has
only `pending` and `start` (8 bits); it has not been implemented again. The README line "Write
scheduler, staggered start, mc_top glue" includes these numbers.

## Verification

* **System simulation:** `./sim/run_sim.sh` (500 reads, 49,614 cycles, all results identical
  to GEMA). If a core were never started, its buffer would never drain, and the testbench
  would stop with `FATAL: no-progress stall` or miss results. The run releases all four cores,
  at cycles 56, 93, 144 and 190, as Fig. 26 shows.
* There is no self-check in `mc_start.v`.

## Related

* [mc_buffer.md](mc_buffer.md): source of `input_ready`; Fig. 25 shows core 0 taking its first
  chunk after `Start`.
* [gema_core.md](gema_core.md): the core's `Start`, `ip_start_L1` and `ReadChunkHandling` states.
* [mc_top.md](mc_top.md): instantiation.
* [mc_sched.md](mc_sched.md): fills the buffers in the order 0, 1, 2, 3, the same order as
  the start chain.
* [../../README.md](../../README.md): "The GEMA core files" (group 3, "`ip_start_Lk`"), "1. Simulation".
