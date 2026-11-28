# mc_start — staggered start: releases the four cores one after another

A GEMA core waits in its idle state until its `Start` input is pulsed once. If all four
cores were started on the same clock, their first memory accesses would arrive together.
`mc_start` releases them one after another instead:

* core 0 as soon as its read buffer holds a complete read;
* core *i* (*i* ≥ 1) when core *i*−1 reaches layer 1 of the model, i.e. its first `ip_start_L1`
  pulse (layer 1 has started a chunk).

Each core gets exactly **one** `Start` pulse in the whole run. After that the core takes its
next read by itself (see "Why one pulse is enough" below). An optional extra delay per core
(`STAGGER`) exists but is 0 in this build. A repeat-start path (`rearm`) exists but is tied off
in mc_top. See [Fig. 5](fig05_mc_start.png) and the source
[rtl/mc_start.v](../../rtl/mc_start.v).

![Fig. 5. Internal structure of the staggered start (mc_start)](fig05_mc_start.png)

## Where it sits

There is one instance, `starter`, in mc_top (`mc_top.v:647-660`). In Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)) it is the "Staggered Start" block.
It reads the `ready` outputs of the [read buffers](mc_buffer.md) and the `ip_start_L1` outputs of
the [GEMA cores](gema_core.md). It drives the cores' `Start` inputs. None of its ports
reaches the package pins.

| signal in mc_top | port | note |
|---|---|---|
| `buf_ready[0]` | `input_ready` | `mc_top.v:649`: buffer 0 holds a complete read |
| `ip_start_L1_v` | `l1_start` | `mc_top.v:650`; from each core's `ip_start_L1` output (`mc_top.v:1642`), the same signal that requests layer 1 from `arb_L1` |
| `{NC{1'b0}}` | `rearm` | `mc_top.v:657`: **tied off** (reason in the comment at `mc_top.v:651-656`) |
| `buf_ready` | `ready` | `mc_top.v:658`; only used by the repeat-start path, which is dead here |
| `Start_v` | `start` | `mc_top.v:659`; to each core's `Start` (`mc_top.v:1541`) |
| (open) | `armed` | `mc_top.v:660`, not connected |

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores | `mc_top.v:647` (`.N(NC)`), `NC = 4` from the testbench / `build.sh` |
| `STAGGER` | 0 | extra delay of core *i*'s release: *i* × `STAGGER` clocks after its trigger. **0 = no delay**: the `hold` countdown is loaded with 0 and never runs | `.STAGGER(STAGGER)`, `STAGGER = 0` at `mc_top.v:52` |

The comment at `mc_top.v:52` describes the parameter as it works: it delays core *i*'s
**one-time** start by *i* × `STAGGER` cycles. In `mc_start.v` (comment at lines 45-66, code at
109-129), `STAGGER` delays the **first** release; an earlier version that held the repeat start
was unreachable (comment at lines 45-50).

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock; synchronous reset |
| `input_ready` | in | 1 | `buf_ready[0]` | trigger of core 0: its buffer holds a complete read |
| `l1_start` | in | 4 | `ip_start_L1_v` | core *i* pulses `ip_start_L1` when its layer 1 starts a chunk |
| `rearm` | in | 4 | 0 | (repeat path) core *i* ended a read; start it again |
| `ready` | in | 4 | `buf_ready` | (repeat path) buffer *i* holds the next read |
| `start` | out | 4 | `Start_v` → core `Start` | registered, one-clock pulse per core |
| `armed` | out | 4 | open | `pending \| again`: core still waiting to be released |

## How it works

### Trigger chain

`rtl/mc_start.v:90-98`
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

`rtl/mc_start.v:100-135`
```verilog
    always @(posedge Clk) begin
        if (Reset) begin
            pending  <= {N{1'b1}};
            again    <= {N{1'b0}};
            start    <= {N{1'b0}};
            hold_run <= {N{1'b0}};
            for (h = 0; h < N; h = h + 1)
                hold[h] <= (STAGGER == 0) ? 16'd0 : (h * STAGGER);
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                // the trigger is a pulse, so latch it; the countdown then runs
                // on the clock whether or not the pulse is still there
                if (pending[i] & trigger[i])
                    hold_run[i] <= 1'b1;
                // first release: staggered behind the core in front, and then
                // held a further i*STAGGER cycles (N2)
                if (pending[i] & (trigger[i] | hold_run[i]) & (hold[i] == 16'd0)) begin
                    start[i]   <= 1'b1;
                    pending[i] <= 1'b0;
                // every read after that: as soon as the buffer has one
                // (unused in this build: rearm is tied to 0, so `again` never sets)
                end else if (again[i] & ready[i]) begin
                    start[i] <= 1'b1;
                    again[i] <= 1'b0;
                end else begin
                    start[i] <= 1'b0;
                end
                // one count per CYCLE once the trigger has been seen
                if (pending[i] & (trigger[i] | hold_run[i]) & (hold[i] != 16'd0))
                    hold[i] <= hold[i] - 16'd1;
                // a read that ended puts the core back in line
                if (rearm[i])
                    again[i] <= 1'b1;
            end
        end
    end
```

(Fig. 5, "Release Slice, core i", four copies.) The registers per core are:

* `pending[i]`: 1 from reset until core *i* has been released ("PENDING" state in Fig. 5).
* `hold_run[i]`: latches the trigger. `l1_start` is a one-clock pulse, so a countdown that has to
  run for several clocks needs the trigger kept.
* `hold[i]`: 16-bit countdown, loaded at reset with *i* × `STAGGER`. It goes down by 1 per
  clock once the trigger has been seen.
* `start[i]`: the output register. It is 1 for exactly one clock, the clock after the release
  condition is met, and 0 otherwise (the `else` branch).
* `again[i]`: the repeat path. It is set by `rearm[i]`, and then gives a new `start` when
  `ready[i]` is high.

The release condition is `pending & (trigger | hold_run) & (hold == 0)`. With `STAGGER = 0`,
`hold` is 0 from reset, so this is `pending & trigger`. Core *i* is released in the cycle its
trigger is high, and its `Start` is high one clock later.

With `STAGGER` > 0 (not this build), core *i* would wait *i* × `STAGGER` extra clocks after its
trigger. Its `Start` would then come *i* × `STAGGER` + 1 clocks after the trigger cycle.

`rtl/mc_start.v:137`
```verilog
    assign armed = pending | again;
```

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
reaches zero (`ZeroReads`, `ReadChunkHandling.v:398-400`). That is why mc_top ties `rearm` to 0:

`rtl/mc_top.v:651-657`
```verilog
        // Tied off, deliberately. The external Start is a ONE-TIME release:
        // it feeds ReadChunkHandling, which then drives StartProcess into the
        // controller for every chunk on its own. `Controller.P_State = 0000`
        // is waiting for StartProcess, an internal signal - not for this.
        // Re-pulsing Start here would restart a core mid-read. The reference
        // fires its Start_C<i> exactly once too.
        .rearm       ({NC{1'b0}}),
```

Note that the release of core *i* ≥ 1 does **not** check its own buffer. A started core waits
in `4'b0001` until `InputDataReady` arrives. In the reported run cores 1-3 are started before
their buffers hold a read (next section).

## Timing example

The reported simulation (ISim, `tb_fgema`, NC = 4, L = 1024; cycle numbers are the testbench
counter `ccc`). All values were read from a VCD of the run.

![Fig. 26. Staggered start of the four cores (mc_start, STAGGER = 0)](fig26_start_chain.png)

| cycle | inputs | internal state | outputs |
|---|---|---|---|
| 2-54 | `input_ready` = 0, `l1_start` = 0000 | `pending` = 1111, `hold_run` = 0000, `hold[*]` = 0 | `start` = 0000 |
| 55 | `input_ready` = 1 (buffer 0 complete) | release condition for core 0 | `start` = 0000 |
| 56 | – | `pending` = 1110, `hold_run` = 0001 | `start` = 0001: core 0 `Start` |
| 57 | – | – | `start` = 0000 |
| 92 | `l1_start[0]` = 1 (core 0, first layer-1 chunk) | release condition for core 1 | – |
| 93 | – | `pending` = 1100, `hold_run` = 0011 | `start` = 0010: core 1 `Start` |
| 104 | – (buffer 1 complete) | – | core 1 gets `InputDataReady` from 105 |
| 143 | `l1_start[1]` = 1 | release condition for core 2 | – |
| 144 | – | `pending` = 1000 | `start` = 0100: core 2 `Start` (buffer 2 ready at 153) |
| 189 | `l1_start[2]` = 1 | release condition for core 3 | – |
| 190 | – | `pending` = 0000, `hold_run` = 1111 | `start` = 1000: core 3 `Start` (buffer 3 ready at 202) |
| 279, … | `l1_start[0]` pulses again (next layer-1 chunks) | `pending` = 0000: no effect | `start` = 0000 for the rest of the run |

The core starts are spread over 56 → 93 → 144 → 190: 37, 51 and 46 clocks apart. The gap is the
time from a core's `Start` to its first layer-1 chunk: loading chunk 0 and running layer 0.

**Corner cases** (from the code):

* *Trigger while `pending` = 0*: ignored. `hold_run` is only set and the release only fires
  while `pending` is 1.
* *Two cores' triggers in the same cycle*: each slice is independent, so both are released
  together. With this chain it would need core *i*−1's `ip_start_L1` and core *j*−1's `ip_start_L1` in the
  same cycle while both are pending; it did not happen in the reported run.
* *Repeat path* (`again`): dead, because `rearm` = 0. `again` stays 0 from reset, so the
  `else if (again[i] & ready[i])` branch never fires, and `ready` has no effect.

## Behaviour in this build

* **Active:** the trigger chain, `pending`, `hold_run`, `start`.
* **Inactive because `STAGGER = 0`:** the `hold` countdown. It is loaded with 0 and the
  decrement condition `hold != 0` is never true.
* **Dead because `rearm` = 0** (`mc_top.v:657`): `again`, and with it the `ready` input.
* **Unused:** `l1_start[3]` (no core after core 3), and the output `armed` (open at `mc_top.v:660`).
* No simulation-only check in this module.
* **Comments in `mc_start.v`** match the build (they were corrected; no code token changed):
  * The header (lines 8-16) says that one `Start` per core is enough, because
    `ReadChunkHandling` goes back to `4'b0001` after a read, and that mc_top ties `rearm` to 0,
    so the repeat path is kept but unused (see "Why one pulse is enough"). The port comments
    say the same: `rearm` "tied to 0 in mc_top" (line 73), `start` "one pulse per core, ever"
    (line 75).
  * The port comment of `input_ready` (line 71) says `buf_ready[0]`: a complete read is held in
    buffer 0.
  * The reference count of 45,784 cycles for `STAGGER = 0` (lines 48-56) is marked as coming from
    an older MCGEMA configuration; this package gives 49,614 cycles (lines 57-58).
* The comment in mc_top above the starter (`mc_top.v:644`) also says core 0 goes "when buffer 0
  holds a whole read", matching `buf_ready[0]`.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3), row
`mc_pins/core/starter` (one instance, no sub-blocks):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP48E1 |
|---|---|---|---|---|---|---|
| `starter` | 2 | 12 | 8 | 0 | 0 | 0 |

The 12 registers fit `pending`, `hold_run` and `start` (4 bits each). `again` (always 0) and
the 4 × 16-bit `hold` counters (always 0) are constants in this build and do not appear as
registers. This explanation is inferred from the count; the netlist was not inspected. The
README line "Write scheduler, staggered start, mc_top glue" includes these numbers.

## Verification

* **System simulation:** `./sim/run_sim.sh` (500 reads, 49,614 cycles, all results identical
  to GEMA). If a core were never started, its buffer would never drain, and the testbench
  would stop with `FATAL: no-progress stall` or miss results. The run releases all four cores,
  at cycles 56, 95, 146 and 192, as Fig. 26 shows.
* There is no self-check in `mc_start.v`. The `STAGGER` > 0 and `rearm` paths are not
  exercised by anything in this package.

## Related

* [mc_buffer.md](mc_buffer.md): source of `ready` / `input_ready`; Fig. 25 shows core 0
  taking its first chunk after `Start`.
* [gema_core.md](gema_core.md): the core's `Start`, `ip_start_L1` and `ReadChunkHandling` states.
* [mc_top.md](mc_top.md): instantiation and the `rearm` tie-off.
* [mc_sched.md](mc_sched.md): fills the buffers in the order 0, 1, 2, 3, the same order as
  the start chain.
* [../../README.md](../../README.md): "The GEMA core files" (group 3, "`ip_start_Lk`"), "1. Simulation".
