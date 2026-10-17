# mc_layer_arb — who owns a shared layer memory, in request order

FGEMA keeps **one** copy of GEMA's layer memories and lets four GEMA cores share it.
`mc_layer_arb` decides which core may use a layer at a given time. It keeps the cores that asked
for the layer in a first-in, first-out queue ([mc_queue](mc_queue.md)). The core at the head of
the queue **owns** the layer: its addresses reach the memory through the owner muxes
([mc_mux](mc_mux.md)). Every other queued core is **stalled**: the arbiter raises its
`Interrupt_Lk` input, and the core's layer state machine waits in place. A core leaves the
queue when it **releases** the layer, which happens when both of its lanes have finished
([mc_lane_join](mc_lane_join.md)). Because the order is arrival order, no core can be starved
by a busier neighbour. For the layer-3 instance the module can also take the layer away from an
idle owner ("rotation", `PREEMPT = 1`). See [Fig. 9](fig09_mc_layer_arb.png) (part a),
[Fig. 8](fig08_shared_layers.png) for the whole subsystem, [Fig. 35](fig35_layer0_handover.png)
for a measured hand-over, and the source [rtl/mc_layer_arb.v](../../rtl/mc_layer_arb.v).

![Fig. 9. Internal structure of the layer arbiter (mc_layer_arb), with mc_lane_join and mc_mux](fig09_mc_layer_arb.png)

## Shared layer memories

This section explains the whole subsystem the arbiter belongs to (Fig. 8).

![Fig. 8. One shared copy of the layer memories: arbiters, lane joins and muxes](fig08_shared_layers.png)

### What is shared

In GEMA, each layer module (`Layer0.v` .. `Layer2.v`) instantiates its own block memories. In
FGEMA these instances were moved out of the cores into `mc_top` (README, "The GEMA core files",
group 1), so that one copy serves all cores. The memories are grouped by the layer **stage**
that reads them. The "L2" group, for example, is layer 2's prediction-error table plus
layer 3's coefficients, which layer 2 reads to prepare layer 3.

| group | instance (mc_top line) | CoreGen IP core | content | BRAM (seed 3) |
|---|---|---|---|---|
| L0 | `L0_DS` (`mc_top.v:1169`) | `Layer0_DataStructure` | layer-0 prediction-error (PEC) table | 2 |
| L0 | `L0_M_Mem` (`:1175`) | `Layer1_Coeff_M` | layer-1 slope coefficients | 3 |
| L0 | `L0_B_Mem` (`:1181`) | `Layer1_Coeff_B` | layer-1 intercept coefficients | 1 |
| L1 | `L1_DS` (`:1187`) | `Layer1_DataStructure` | layer-1 PEC table | 14 |
| L1 | `L1_M_Mem` (`:1229`) | `Layer2_Coeff_M` | layer-2 slope coefficients | 21 |
| L1 | `L1_B_Mem` (`:1235`) | `Layer2_Coeff_B` | layer-2 intercept coefficients | 7 |
| L2 | `L2_DS` (`:1241`) | `Layer2_DataStructure` | layer-2 PEC table | 138 |
| L2 | `L2_M_Mem` (`:1247`) | `Layer3_Coeff_M` | layer-3 slope coefficients | 207 |
| L2 | `L2_B_Mem` (`:1253`) | `Layer3_Coeff_B` | layer-3 intercept coefficients | 78 |
| | | | **total, one copy** | **6 + 42 + 423 = 471** |

BRAM counts are the "BRAM/FIFO" totals of these instances in
`impl_s3_mc_pins/top_map.mrp`, Section 13 (RAMB36 and RAMB18 counted together, as in the README).
There is **one copy** because `LAYERREP = 1` and `L1REP = 1`; the replicated copies of
`mc_top.v:1262-1437` are not built, and the README rule "model memory BRAM = GEMA's" excludes
them. Layer 3 has no shared BRAM: its PEC data comes from DRAM through the memory ports, and
each core keeps two small working buffers of its own (`Layer3_DS_L/H`, 2 BRAM per core, README
"Resources").

Each memory is a dual-port, read-only block RAM with one clock. Port A carries the core's
**low lane** (L) and port B its **high lane** (H) (`mc_top.v:1163-1167`):

```verilog
    // ---- the shared layer memories -------------------------------------
    // One copy each, whatever NC is. Dual port: the A side carries the low
    // lane and the B side the high lane, because ONE core walks both at once.
    // That is also why a core has to be stalled rather than arbitrated
    // transparently - the two ports are already spoken for.
```

The read data (`ArrayData_*`, `NextLayer_M/B_*`) is one bus per port, wired to the matching
input of **every** core (`mc_top.v:1567-1616`). Only the owner uses it; the others are not
reading at that time.

### Why a whole layer is granted to one core

A finer scheme (grant one memory access at a time) does not fit GEMA's core, for two reasons
that come from the code:

1. **Both ports are already in use by one core.** A GEMA layer runs two lanes at once, low and
   high (two `PredictionCorrection` instances per layer, `Layer0.v:191` and `:252`), and they use
   ports A and B of the same memory. There is no free port left for a second core.
2. **GEMA expects the data exactly one clock after the address.** The core has no "wait for
   data" input on these memories. Its correction state machine raises the read in one state and
   loads the answer in the next (`rtl/PredictionCorrection.v:396-406`):

   ```verilog
   	4'b0111: begin
   		AddressSel <= 1'b1;
   		RangeSel   <= 1'b1;
   		LoadRange  <= 1'b1;
   		ReadData   <= 1'b1;
   		N_State    <= 4'b1000;
   	end
   	4'b1000: begin
   		LoadArrayData <= 1'b1;
   		N_State       <= 4'b0110;
   	end
   ```

   `ReadData` drives the memory enable (`assign MemReadEn = ReadData | ReadPrediction;`,
   `PredictionCorrection.v:261`). If another core could take the port between these two states,
   the owner would load the wrong word. Stalling a core only **before** it starts a layer (where
   GEMA's FSM already has a safe state) avoids touching this timing.

So a core gets the whole layer, both ports, from the start of its layer stage until both of its
lanes have finished.

### Request, wait, release

**Request (`ip_start_Lk`).** Each layer FSM pulses `ip_start_Lk` for one clock in state `001`,
the first state after `Start`. This is an MCGEMA change in the core. In `rtl/Layer0.v:482-496`:

```verilog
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

The same pair of changes is in `Layer1.v:448-462` (CHANGE #13/#14), `Layer2.v:482-496`
(CHANGE #12/#13) and `Layer3.v:382-396` (CHANGE #9/#10). `ip_start_Lk` goes to the arbiter's
`req` input and to the lane join's `clear` input.

**Wait (`Interrupt_Lk`).** In the next clock the FSM is in state `010`. The arbiter's `stall`
output for this core drives `Interrupt_Lk`. While it is 1, the FSM stays in `010`; GEMA went
straight to `011` (`StartProcess`), where the layer's memory reads begin. The request is
registered in the queue on the same clock edge that moves the FSM from `001` to `010`, so the
stall is already valid in state `010`. When the core is alone, `stall` is 0 and the FSM goes
`001 → 010 → 011` exactly as in GEMA: **an uncontested request costs no clock.**

**Release (both lanes' `ip_end`).** Each lane's `PredictionCorrection` pulses `ip_end` in its
last state `4'b1010` (`PredictionCorrection.v:412-414`, MCGEMA CHANGE #7). The two lanes end on
different clocks. [mc_lane_join](mc_lane_join.md) remembers the first end and gives one release
pulse `rel_Lk` when the second end arrives. That pulse dequeues the core.

**Layer 3.** `arb_L3` is built with `PREEMPT = 1`; it is described below. With `TAGGED = 1` its
stall is masked, so no core ever waits on it.

### Measured cost of sharing

Measured in the MCGEMA study WORK-LVTBRAM-01, not in this package: at NC = 4, L = 1024 the
cores waited 4,889 core-cycles for layer 0 with the shared copy, and 3,491 core-cycles with
private layer-0 copies; the private copies changed the total cycle count by -0.97 %. Private
copies need extra BRAM, which the rule "model memory BRAM = GEMA's" excludes (README,
"Critical path", last paragraph).

For orientation only: while writing this document, the package simulation (`sim/run_sim.sh`
configuration, 49,614 cycles) was run once more with an extra observation-only monitor on the
mc_top signals. The monitor is not part of the package. It counted, summed over the four cores,
**3,378** core-cycles with `Interrupt_L0` = 1, **15** with `Interrupt_L1` = 1 and **0** with
`Interrupt_L2` = 1, out of 4 × 49,614 = 198,456 core-cycles. Each layer was requested 716 times
and released 716 times. The study's absolute numbers come from the study's own setup and are not
reproduced by this package.

## Where it sits

`mc_top` has four instances, one per layer, all with `N = NC = 4` (Fig. 1,
[../fgema_architecture.png](../fgema_architecture.png): "shared layer memories"):

| instance | mc_top line | parameters | req | rel | port_idle | own → | stall → |
|---|---|---|---|---|---|---|---|
| `arb_L0` | `mc_top.v:756` | `N=4`, `PREEMPT=0` (default) | `ip_start_L0_v` | `rel_L0` (join_L0) | `1'b0` | `own_L0_sh` → 8 `mx_*_L0` muxes | `stall_L0_sh` → `Interrupt_L0_v` (`:766`) |
| `arb_L1` | `mc_top.v:783` | `N=4`, `PREEMPT=0` | `ip_start_L1_v` | `rel_L1` (join_L1) | `1'b0` | `own_L1_sh` → 8 `mx_*_L1` muxes | `stall_L1_sh` → `Interrupt_L1_v` (`:793`) |
| `arb_L2` | `mc_top.v:808` | `N=4`, `PREEMPT=0` | `ip_start_L2_v` | `rel_L2` (join_L2) | `1'b0` | `own_L2` → 8 `mx_*_L2` muxes | `Interrupt_L2_v` (direct) |
| `arb_L3` | `mc_top.v:837` | `N=4`, `PREEMPT=1`, `IDLE_K=0`, `GRACE=ARB_GRACE=4` | `ip_start_L3_v \| Switch_start_v` | `rel_L3 \| Switch_end_v \| Finish_v` | `mem_port_idle` (`:739`) | `own_L3` → `.own` of the 4 memory ports | `arb_L3_stall`, masked (`:847`) |

`busy` and `rotated` are left open in all four instances. Bit *i* of every vector belongs to
core *i* (`cores[i].core`, `mc_top.v:1543`).

The layer-0 and layer-3 wiring (`mc_top.v:745-766` and `:831-850`):

```verilog
    // both lanes must finish before the layer is free; they end on different
    // clocks, so the pair is joined before the arbiter sees a release
    mc_lane_join #(.N(NC)) join_L0 (
        .Clk(Clk), .Reset(Reset),
        .clear (ip_start_L0_v),
        .end_l (ip_end_L_L0_v),
        .end_h (ip_end_H_L0_v),
        .both  (rel_L0));

    wire [NC-1:0] own_L0_sh, stall_L0_sh;   // the single shared copy's arbiter
    wire [NC-1:0] own_L0_rep, stall_L0_rep; // WORK-LVTBRAM-01 group arbiters
    mc_layer_arb #(.N(NC)) arb_L0 (
        .Clk(Clk), .Reset(Reset),
        .req   (ip_start_L0_v),
        .rel   (rel_L0),
        .port_idle (1'b0),
        .own   (own_L0_sh),
        .stall (stall_L0_sh),
        .busy  (),
        .rotated ());
    assign own_L0          = (LAYERREP > 1) ? own_L0_rep   : own_L0_sh;
    assign Interrupt_L0_v  = (LAYERREP > 1) ? stall_L0_rep : stall_L0_sh;
```

```verilog
    // IMP-MEM-02: with TAGGED ports there is no layer-3 token, so the arbiter's
    // stall must not freeze anyone -- the ports themselves queue a strobe the
    // memory cannot take this cycle and replay it. The arbiter is still
    // instantiated (its own/rel bookkeeping is harmless) but its stall is
    // masked; with TAGGED=0 this is the wire it always was.
    wire [NC-1:0] arb_L3_stall;
    mc_layer_arb #(.N(NC), .PREEMPT(PREEMPT), .IDLE_K(IDLE_K),
                   .GRACE(ARB_GRACE)) arb_L3 (
        .Clk(Clk), .Reset(Reset),
        .req   (ip_start_L3_v | Switch_start_v),
        .rel   (rel_L3 | Switch_end_v | Finish_v),
        .port_idle (mem_port_idle),
        .own   (own_L3),
        .stall (arb_L3_stall),
        .busy  (),
        .rotated ());
    assign Interrupt_L3_v = (TAGGED != 0) ? {NC{1'b0}} : arb_L3_stall;

    // The prefetch stage waits on the same token, at ReadChunkManager 1001.
    assign Interrupt_per_v = Interrupt_L3_v;
```

`Interrupt_per` is the stall of the extra wait state `4'b1001` before prefetching
(`ReadChunkHandling.v:490-492`); it is the same masked wire, so it is also always 0 here.

Replicated arbiters (`mc_top.v:1273`, `:1362`) exist only for `LAYERREP > 1` / `L1REP > 1` and are
not built.

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores (queue places) | `.N(NC)` in every instance; `NC = 4` from the testbench / `build.sh` |
| `PREEMPT` | 0 for `arb_L0..L2`; **1** for `arb_L3` | 1 = rotate an idle owner to the back (logic `g_rotate`) | module default 0 (`mc_layer_arb.v:39`); `arb_L3` gets `mc_top` `PREEMPT = 1` (`mc_top.v:35`) |
| `IDLE_K` | 0 for `arb_L3` (unused elsewhere) | extra idle cycles before a rotation; 0 means "rotate at once", so the idle counter is **not built** (`g_nowait`) | `mc_top.v:36` |
| `GRACE` | 4 for `arb_L3` (module default 0, unused for L0-L2) | cycles after a rotation during which no new rotation may happen | `ARB_GRACE = 4`, `mc_top.v:37` |

For `arb_L0..L2` only `N` matters; `IDLE_K` and `GRACE` belong to `g_rotate`, which is not
generated when `PREEMPT = 0`. In the implemented netlist **`arb_L3` does not exist at all**:
with `TAGGED = 1` its stall is masked and its `own` is not used by the tagged ports, so XST
removes it ("Hierarchical block <arb_L3> is unconnected in block <core>",
`impl_s3_mc_pins/top.syr:7605`). Its `PREEMPT`/`GRACE` logic runs only in simulation.

## Ports

| port | dir | width | connected to (in mc_top) | meaning |
|---|---|---|---|---|
| `Clk` | in | 1 | `Clk` | clock |
| `Reset` | in | 1 | `Reset` | synchronous reset (empties the queue) |
| `req` | in | N | `ip_start_Lk_v`; L3: `ip_start_L3_v \| Switch_start_v` | one-clock pulse: core *i* wants the layer |
| `rel` | in | N | `rel_Lk` from `join_Lk`; L3: `rel_L3 \| Switch_end_v \| Finish_v` | one-clock pulse: core *i* is finished with it |
| `port_idle` | in | 1 | L0-L2: `1'b0`; L3: `mem_port_idle` | "nothing in flight on any memory port" (used only when `PREEMPT = 1`) |
| `own` | out | N | `own_L0_sh`, `own_L1_sh`, `own_L2`, `own_L3` | one-hot (or all zero): the core that holds the layer |
| `stall` | out | N | `Interrupt_L0_v`, `Interrupt_L1_v`, `Interrupt_L2_v`; L3: `arb_L3_stall` (masked) | cores that asked and must wait |
| `busy` | out | 1 | open | some core holds the layer |
| `rotated` | out | 1 | open | a rotation happened this clock (PREEMPT only) |

## How it works

### The queue

All state is in one [mc_queue](mc_queue.md) instance called `order` (`rtl/mc_layer_arb.v:56-65`):

```verilog
    wire         empty;
    wire [N-1:0] head;
    wire [N-1:0] waiting;
    wire [N-1:0] rot;

    mc_queue #(.N(N)) order (
        .Clk(Clk), .Reset(Reset),
        .enq(req | rot),            // rotation re-enters at the back
        .deq(rel | rot),            // ... after leaving its place
        .head(head), .waiting(waiting), .pos(), .empty(empty));
```

`mc_queue` keeps a place register `p[i]` per core (0 = not queued, 1 = head, 2.. = waiting).
On each clock edge it first removes the cores that leave (`deq`), then appends the cores that join
(`enq`) at the back, lower core index first. A core that is already queued cannot join again,
and a `deq` from a core that is not queued is ignored. `head` is "place = 1"; `waiting` is
"queued and not head". Both are decoded from the place registers, so they change only on a
clock edge (details in [mc_queue.md](mc_queue.md)).

The outputs are just renamed (`rtl/mc_layer_arb.v:119-121`):

```verilog
    assign own   = head;
    assign stall = waiting;
    assign busy  = ~empty;
```

So, for `PREEMPT = 0`:

* a request in clock *t* puts the core in the queue at the edge that ends clock *t*;
* from clock *t+1* the core is either the owner (`own[i] = 1`, `stall[i] = 0`) or waiting
  (`stall[i] = 1`);
* a release in clock *t* removes it at the end of clock *t*; the next queued core is the owner
  from clock *t+1*;
* when nobody is queued, `own` is all zero, and the owner muxes drive zero at the memories
  ([mc_mux](mc_mux.md)).

### Static mode (`PREEMPT = 0`, layers 0-2)

`rtl/mc_layer_arb.v:68-70`:

```verilog
    if (PREEMPT == 0) begin : g_static
        assign rot     = {N{1'b0}};
        assign rotated = 1'b0;
```

Ownership moves only on a release. This is the mode of `arb_L0`, `arb_L1` and `arb_L2`.

### Rotation (`PREEMPT = 1`, layer 3 only)

For `arb_L3` the head can be moved to the back of the queue while it is idle on the memory
ports. The idle test with `IDLE_K = 0` is a constant (`rtl/mc_layer_arb.v:81-84`):

```verilog
        wire idle_long;
        if (IDLE_K == 0) begin : g_nowait
            assign idle_long = 1'b1;
        end else begin : g_wait
```

The 8-bit counter `idle_cnt` of `g_wait` (`:85-91`) is therefore not built. The rotation
condition and the grace counter (`rtl/mc_layer_arb.v:105-115`):

```verilog
        reg [7:0] grace_cnt;
        wire fire = port_idle && idle_long && (|waiting)
                    && !(|rel)                // never fight a real release
                    && (grace_cnt == 8'd0);
        always @(posedge Clk) begin
            if (Reset)                   grace_cnt <= 8'd0;
            else if (fire)               grace_cnt <= GRACE[7:0];
            else if (grace_cnt != 8'd0)  grace_cnt <= grace_cnt - 8'd1;
        end
        assign rot     = fire ? head : {N{1'b0}};
        assign rotated = fire;
```

* `fire` is 1 when all four memory ports report idle (`port_idle = mem_port_idle`,
  `mc_top.v:739`), another core is waiting, no core releases in this clock, and `grace_cnt` is 0.
* `rot = head` is then fed to both `enq` and `deq` of the queue. `mc_queue` lets a core that
  leaves join again in the same clock, so the head moves to the back and the next core becomes
  the owner.
* `grace_cnt` is loaded with `GRACE = 4` on a rotation and counts down to 0. During these 4
  clocks no new rotation can happen, which gives the new owner time to use the port (the code
  comment at `:93-104` explains the problem it prevents).

In this build `arb_L3` has no effect on the design: its stall is masked (`TAGGED = 1`,
`mc_top.v:847`), and its `own` goes only to the `.own` inputs of the memory ports, which the
tagged ports do not use (XST removes it, see Parameters). The memory ports arbitrate every
request themselves ([mc_port](mc_port.md), [mc_portpool](mc_portpool.md)).

## Timing example

Cycle *n* is the clock period that starts at the rising edge where the testbench counter `ccc`
equals *n* (README, "How the cycle count is measured"). The values below are from the package
simulation, printed by the observation-only monitor mentioned above. Bit *i* = core *i*.

**Uncontested request (core 0, first layer-0 pass of the run).**

| cycle | inputs | internal state | outputs | core 0 Layer0 `P_State` |
|---|---|---|---|---|
| 63 | `req = 0001` | queue empty | `own = 0000`, `stall = 0000` | `001` (pulses `ip_start_L0`) |
| 64 | — | core 0 at place 1 | `own = 0001`, `stall = 0000` | `010`, `Interrupt_L0 = 0` |
| 65 | — | — | `own = 0001` | `011` (`StartProcess`); first read, `MemReadEn_L/H_L0 = 1` |

The FSM passes `010` in one clock, as in GEMA: no clock is lost.

**Contested request: core 1 asks while core 0 owns layer 0** ([Fig. 35](fig35_layer0_handover.png)).

| cycle | inputs | internal state | outputs | core 0 / core 1 `P_State` |
|---|---|---|---|---|
| 442 | — | core 0 at place 1 | `own = 0001`, `stall = 0000` | `100` / `000` |
| 443 | `req = 0010`; core 0 `ip_end_H` | core 0's join remembers H (`seen_h[0]`) | `own = 0001`, `stall = 0000` | `100` / `001` |
| 444 | — | core 0 place 1, core 1 place 2 | `own = 0001`, **`stall = 0010`** | `101` / `010` (held) |
| 445 | core 0 `ip_end_L` → **`rel = 0001`** | core 0 leaves at this edge | `own = 0001`, `stall = 0010` | `101` / `010` (held) |
| 446 | — | core 1 at place 1 | **`own = 0010`**, `stall = 0000` | `000` / `010` |
| 447 | — | — | `own = 0010` | `000` / `011`; core 1's first read (`MemReadEn_L/H_L0 = 1`, address 309) |

Core 1 waits two clocks (444, 445). Core 0's last read was in 443, core 1's first read in 447, so
the memory is unused for three clocks during the hand-over: one for core 0's lanes to finish,
one for the queue register, one for core 1's FSM to leave state `010`.

**Corner cases (from the code).**

* **Two requests in the same clock.** Both join; the lower core index gets the lower place
  (`rank` loop in `mc_queue.v:119-125`). If the queue was empty, the lower index becomes the
  owner and the other waits.
* **Release and a new request in the same clock.** Departures are applied before arrivals, so
  the requester can become the owner in the next clock with no gap.
* **A request from a core that is already queued** is ignored (`joining = enq & (~queued_now |
  deq)`, `mc_queue.v:80`). It would only happen if a core started a layer again without having
  released it.
* **A release from a core that is not queued** is ignored (`leaving = deq & queued_now`,
  `mc_queue.v:76`).
* **Lost release.** A lane of `PredictionCorrection` that exits through a range violation
  (states `4'b0000` and `4'b0011`, `PredictionCorrection.v:310-312` and `:344-346`) does not pulse
  `ip_end`. If that happened, the core would stay the owner until it completes a later pass of
  the same layer, and other cores would wait. In the monitor run every one of the 716 requests per
  layer (layers 0-2) was followed by a release before the same core asked again, so this path did
  not occur in this workload. The package has no check for it.
* **Rotation (L3 only)** cannot happen in the same clock as a real release (`!(|rel)`), and not
  within 4 clocks of the previous rotation.

## Behaviour in this build

* Active: `arb_L0`, `arb_L1`, `arb_L2` in static FIFO mode. Their `stall` outputs hold the cores
  in state `010` of `Layer0/1/2.v`; their `own` outputs select the owner muxes.
* `arb_L3`: simulated, but its stall is masked by `TAGGED = 1` (`mc_top.v:847`), and
  `Interrupt_per_v` is the same zero wire (`:850`). It is removed in the netlist
  (`top.syr:7605`); so is `join_L3` (`top.syr:7603`). In simulation the masked `arb_L3_stall`
  was 1 for 76,953 core-cycles (monitor count). This only shows what the masked signal does; it is
  not the cost a `TAGGED = 0` build would have, because there the stall would change the schedule.
* `busy` and `rotated` are unconnected in every instance.
* `own_L0` and `own_L1` (`mc_top.v:765`, `:792`) select between the shared and the replicated
  arbiters but are read nowhere; the layer-0/1 muxes use `own_L0_sh` / `own_L1_sh` directly
  (`mc_top.v:1114-1145`). With `LAYERREP = L1REP = 1` they are equal, so this has no effect here.
* No `$display` or simulation-only check in this module. The one-hot property of `own` is
  checked in simulation by every [mc_mux](mc_mux.md) it drives.

## Resources

`impl_s3_mc_pins/top_map.mrp`, Section 13 (seed 3), totals of the instances:

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP |
|---|---|---|---|---|---|---|
| `arb_L0` (all in `order`) | 29 | 12 | 65 | 0 | 0 | 0 |
| `arb_L1` | 29 | 12 | 64 | 0 | 0 | 0 |
| `arb_L2` | 28 | 12 | 63 | 0 | 0 | 0 |
| `arb_L3` | removed by XST | | | | | |
| **sum** | **86** | **36** | **192** | 0 | 0 | 0 |

The 12 registers per arbiter are the queue's four 3-bit place registers. The README row "Layer
arbiters, lane joins, muxes" (159 / 60 / 552) is this sum plus the three lane joins
([mc_lane_join](mc_lane_join.md)) and the 24 owner muxes ([mc_mux](mc_mux.md)). The shared memories
themselves (group L0-L2) are 4,110 slices, 60 registers, 10,075 LUTs and 471 BRAM (README,
"Resources").

## Verification

* **System simulation** (`sim/run_sim.sh`, README section 1): 500 reads, 49,614 cycles, every
  read identical to GEMA (`sim/check_results.py`). A wrong owner would put another core's address
  on a shared memory, so the per-read compare covers the arbiters indirectly.
* **In the RTL:** the owner muxes stop the simulation with `FATAL mc_mux` if `own` ever has more
  than one bit set (`mc_mux.v:71-85`). The arbiter itself has no self-check.
* There is no separate unit test of `mc_layer_arb` in this package. The counts quoted above
  (waits, 716 requests and releases, no lost release) come from a one-off monitor run made for this
  document; the monitor is not in the package.

## Related

* [mc_queue.md](mc_queue.md): the order queue inside the arbiter.
* [mc_lane_join.md](mc_lane_join.md): turns the two lane ends into one release.
* [mc_mux.md](mc_mux.md): the owner muxes driven by `own`.
* [gema_core.md](gema_core.md): the `Interrupt_Lk` and `ip_start/ip_end` changes in the core.
* [mc_port.md](mc_port.md), [mc_portpool.md](mc_portpool.md): the tagged memory ports that make the
  layer-3 token unnecessary.
* [mc_top.md](mc_top.md): where everything is instantiated.
* README: [Configuration](../../README.md#configuration),
  [Resources](../../README.md#resources-seed-3-from-top_mapmrp),
  [Critical path](../../README.md#critical-path-seed-3),
  [The GEMA core files](../../README.md#the-gema-core-files).
