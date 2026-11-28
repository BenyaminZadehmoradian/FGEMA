# mc_queue — order queue: one place per core, served in arrival order

`mc_queue` remembers the order in which cores asked for something. FGEMA needs this in two
places. First, results must leave in the order the cores finished ([mc_result](mc_result.md)).
Second, a shared layer memory must be given to the cores in the order they asked for it
([mc_layer_arb](mc_layer_arb.md)). The queue holds one small register per core, its
**place**: 0 means "not in the queue", 1 is the head, 2 is next, and so on. A core can be in
the queue only once. Cores can leave from any place, and several cores can join or leave in
the same clock. The design keeps one rule true at all times: the places in use are exactly
1, 2, ..., k, each held by one core, where k is the number of queued cores. See
[Fig. 7](fig07_mc_queue.png) and the source [rtl/mc_queue.v](../../rtl/mc_queue.v).

![Fig. 7. Internal structure of the order queue (mc_queue)](fig07_mc_queue.png)

## Where it sits

`mc_queue` is not instantiated by `mc_top` directly. It is used inside two other modules:

| parent | instance in mc_top | mc_queue instance | enq | deq | outputs used |
|---|---|---|---|---|---|
| [mc_result](mc_result.md) | `results` (`mc_top.v:700`) | `order` (`mc_result.v:74`) | `finish` | `head & {N{~empty & ready}}` | `head`, `pos`, `empty` |
| [mc_layer_arb](mc_layer_arb.md) | `arb_L0` (`mc_top.v:740`), `arb_L1` (`:790`), `arb_L2` (`:815`), `arb_L3` (`:845`) | `order` (`mc_layer_arb.v:66`) | `req \| rot` | `rel \| rot` | `head` (→ `own`), `waiting` (→ `stall`), `empty` (→ `busy`) |

So the RTL of this build contains **5** instances, all with `N = NC = 4`. The replicated
arbiters of `LAYERREP > 1` / `L1REP > 1` (`mc_top.v:1262`, `mc_top.v:1351`) are not built,
because both parameters are 1. In the implemented netlist, XST removes `arb_L3` together
with its queue, because no output of `arb_L3` drives logic in this build ("Hierarchical block
<arb_L3> is unconnected in block <core>. It will be removed from the design.",
`impl_s3_mc_pins/top.syr:7605`). The netlist therefore has **4** mc_queue instances. In
simulation all 5 run. The file header (`mc_queue.v:4-9`) says the same: the queue orders layer
ownership and result order, the memory ports do not use it with `TAGGED = 1`, and four instances
remain in the netlist (mc_result, arb_L0, arb_L1, arb_L2).

In Fig. 1 ([../fgema_architecture.png](../fgema_architecture.png)) mc_queue is inside the
"Result Collector" and "Layer Arbiter + Mux" blocks.

How the parents use the signals:

| mc_queue port | in mc_result | in mc_layer_arb |
|---|---|---|
| `enq` | `finish` (core finished a read) | `req \| rot` (core asks for the layer; or rotation) |
| `deq` | `head & {N{~empty & ready}}` (head's result taken) | `rel \| rot` (core releases the layer; or rotation). For `arb_L0..L2`, `rel` = `rel_Lk \| relfin_v`: the lane join's release or, with `RELFIN = 1`, the core's `Finish` |
| `head` | selects the offered result | `own`: who holds the layer |
| `waiting` | not connected | `stall`: cores that must wait (`Interrupt_L0..L2_v` in mc_top) |
| `pos` | `place`, gives `queued` | not connected |
| `empty` | `valid = ~empty` | `busy = ~empty` (not connected in mc_top) |

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores (entries) | `.N(N)` in `mc_result.v:74` and `mc_layer_arb.v:66`; both parents get `N = NC = 4` from mc_top |
| `PW` | 3 | bits per place: holds 0 (not queued) up to N | derived from `N` by the default formula `mc_queue.v:48`; never passed in |

`PW` is 1, 2, 3, 4 or 5 for N < 2, < 4, < 8, < 16, otherwise. That is enough room for the
largest place N: 3 bits hold 0..7 and N = 4. (mc_top only allows NC from 1 to 8,
`mc_top.v:248-252`.)

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk` | in | 1 | `Clk` | clock |
| `Reset` | in | 1 | `Reset` | synchronous, active high: all places become 0 (empty queue) |
| `enq` | in | N = 4 | see table above | core i asks to join the back. One-clock pulse |
| `deq` | in | N = 4 | see table above | core i leaves its place, wherever it is. One-clock pulse |
| `head` | out | N = 4 | see table above | one-hot: the core at place 1; all 0 when empty |
| `waiting` | out | N = 4 | see table above | queued but not the head |
| `pos` | out | N·PW = 12 | see table above | the place of every core, `pos[i*3 +: 3]` for core i; 0 = not queued |
| `empty` | out | 1 | see table above | no core is queued |

All ports connect to other FGEMA modules; none reaches a package pin.

## How it works

### State

`rtl/mc_queue.v:60-67`
```verilog
    reg [PW-1:0] p  [0:N-1];
    reg [PW-1:0] np [0:N-1];
    // One bit wider than a place can ever be. `remain + rank + 1` is bounded
    // by N because a joining core is never counted in `remain`, but the sum is
    // formed before that argument is available to the adder, so it is given
    // room rather than relying on the bound.
    reg [PW+1:0] ahead, remain, rank, place;
    integer i, j;
```

* `p[i]` is the only state: the place of core i ("Place Registers" in Fig. 7). With N = 4 and
  PW = 3 that is 12 flip-flops.
* `np[i]` (next place), `ahead`, `remain`, `rank` and `place` are written with blocking
  assignments inside the clocked block and are always written before they are read. They are
  intermediate values, not registers. (The MAP report confirms it: 12 registers per instance,
  see "Resources".)

### Step 1: who really leaves, who really joins

`rtl/mc_queue.v:71-84`
```verilog
    wire [N-1:0] queued_now;
    genvar gq;
    generate
        for (gq = 0; gq < N; gq = gq + 1) begin : now
            assign queued_now[gq] = (p[gq] != {PW{1'b0}});
        end
    endgenerate

    // a deq only counts if the core is in the queue at all
    wire [N-1:0] leaving = deq & queued_now;
    // a core joins if it is not queued, or is leaving its place this cycle --
    // which is what a rotated core does: out of the front and onto the back
    // in one clock
    wire [N-1:0] joining = enq & (~queued_now | deq);
```

Both are computed from the **current** places only ("Leave / Join Filter" in Fig. 7):

* `leaving[i]`: core i asked to leave **and** is in the queue. A `deq` for a core that is not
  queued is ignored.
* `joining[i]`: core i asked to join **and** either is not queued, or is leaving in the same
  clock. An `enq` from a core that is queued and stays is ignored, so a core never holds two
  places. `deq` + `enq` of the same queued core is a **rotation**: it leaves its place and
  joins at the back in one clock (used by mc_layer_arb's `rot`).

### Step 2: departures

`rtl/mc_queue.v:107-119`
```verilog
            remain = {(PW+2){1'b0}};
            for (i = 0; i < N; i = i + 1) begin
                if (leaving[i] || p[i] == {PW{1'b0}}) begin
                    np[i] = {PW{1'b0}};
                end else begin
                    ahead = {(PW+2){1'b0}};
                    for (j = 0; j < N; j = j + 1)
                        if (leaving[j] && p[j] < p[i])
                            ahead = ahead + 1'b1;
                    np[i] = p[i] - ahead[PW-1:0];
                    remain = remain + 1'b1;      // survivors, for the arrivals
                end
            end
```

("Departures" in Fig. 7.)

* A leaving core and a core that is not queued get `np = 0`.
* Every other core (a **survivor**) moves up by `ahead`, the number of leaving cores with a
  smaller place than its own. Cores in front of a leaving core do not move. Only the cores
  behind it move up. A core can therefore leave from the middle of the queue, not only from
  the head.
* `remain` counts the survivors.
* Every comparison reads only the old `p`, never an `np` written in the same loop. So the
  N·N comparisons do not depend on each other. The logic is one compare level plus a small
  adder per core, not a chain N stages deep. The source comment (`mc_queue.v:96-106`) gives
  the reason for this form: an earlier sequential version measured 9.241 ns at N = 8. The
  comment marks this as a historical MCGEMA figure, not re-measured in this package, and notes
  that four instances survive synthesis in this build.

### Step 3: arrivals

`rtl/mc_queue.v:125-131`
```verilog
            rank = {(PW+2){1'b0}};
            for (i = 0; i < N; i = i + 1)
                if (joining[i]) begin
                    place = remain + rank + 1'b1;
                    np[i] = place[PW-1:0];
                    rank  = rank + 1'b1;
                end
```

("Arrivals" in Fig. 7.) Joining cores are placed behind all survivors, in core-number order.
`rank` is the number of lower-numbered cores that join in the same clock. So the first joiner
gets `remain + 1`, the next `remain + 2`, and so on. **Ties go to the lower core number.**
Because this runs after step 2, departures are applied before arrivals. A core that leaves
the head and joins again in the same clock lands at the back, behind everyone who stayed.

### Step 4: register update and outputs

`rtl/mc_queue.v:86-90` and `rtl/mc_queue.v:133-134`
```verilog
    always @(posedge Clk) begin
        if (Reset) begin
            for (i = 0; i < N; i = i + 1)
                p[i] <= {PW{1'b0}};
        end else begin
```
```verilog
            for (i = 0; i < N; i = i + 1)
                p[i] <= np[i];
```

`p` has a single writer: this block. Reset empties the queue.

`rtl/mc_queue.v:141-155`
```verilog
    wire [N-1:0] queued;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : expose
            assign head[g]         = (p[g] == {{(PW-1){1'b0}}, 1'b1});
            assign queued[g]       = (p[g] != {PW{1'b0}});
            assign pos[g*PW +: PW] = p[g];
        end
    endgenerate

    assign empty   = ~(|queued);
    // Everyone who is in line but not at the front. A layer arbiter turns this
    // straight into stall lines; a service queue uses it to know who is still
    // owed a turn.
    assign waiting = queued & ~head;
```

("Output Decode" in Fig. 7.) All outputs are decoded from the registers `p` only. None
depends combinationally on `enq` or `deq`. A request therefore shows up on the outputs in
the clock after it is made.

### The invariant, and why the code keeps it

**Invariant.** After every clock edge: if k cores have a non-zero place, their places are
exactly 1, 2, ..., k, each used by one core. (Source comment, `mc_queue.v:17-20`.)

**Consequences.** `head` is one-hot or zero: exactly one core has place 1 whenever k ≥ 1.
`empty` is equivalent to k = 0. The order of the places is the service order.

**Proof by induction over clock edges**, using only the code above:

1. *After reset* every `p[i]` is 0, so k = 0 and the statement holds.
2. *Assume it holds before an edge*: the queued set S has k cores with places 1..k, all
   different. Let L = the set of `leaving` cores. By its definition L ⊆ S.
3. *Survivors.* R = S \ L, and `remain` = |R| = k − |L|. Take a survivor i with place p. The
   places 1..p−1 are each held by exactly one core of S. Each of those cores is either a
   survivor or a leaver. If r−1 of them are survivors, then `ahead` = (p−1) − (r−1) = p − r,
   so `np[i]` = p − `ahead` = r. So the survivor with the r-th smallest place gets place r.
   The survivors get exactly 1..`remain`, all different, in their old order.
4. *Joiners are not survivors.* `joining[i]` needs `~queued_now[i] | deq[i]`. A joiner that
   is not queued is not in S. A joiner that is queued has `deq[i]` = 1, so it is in L. Either
   way it is not in R. So the arrival loop never overwrites a survivor's `np`.
5. *Joiners.* With J = the `joining` cores, the arrival loop gives them `remain + 1`, ...,
   `remain + |J|`, in core order, one each, because `rank` goes up by one per joiner.
6. *Everyone else* (not queued and not joining, or leaving and not joining) keeps `np = 0`
   from step 2.
7. The new non-zero places are 1..`remain` (R) followed by `remain`+1..`remain`+|J| (J).
   These are exactly 1..k' with k' = |R| + |J|, each used once. Because R and J are disjoint
   sets of cores, k' ≤ N. The largest place, N = 4, fits in PW = 3 bits (and `place` is
   PW+2 bits wide, so the sum cannot overflow before it is cut to PW bits). ∎

The proof shows what each rule is for. If cores leaving from the middle were not handled
(step 3), two cores could end up on one place. If a queued core could join twice (step 4),
it would hold two places and leave a hole. If simultaneous joiners had no `rank` (step 5),
they would land on the same place.

**About "pulse" inputs.** The source says `enq` and `deq` must be one clock wide
(`mc_queue.v:35-37`). From the code: a held `enq` alone is harmless (after the first clock
the core is queued and the `enq` is ignored). A held `deq` alone is harmless too (after the
first clock the core is not queued). But `deq` and `enq` of the same core held together
rotate that core to the back on **every** clock. Both parents give pulses. In mc_result,
`deq = head & ready` is one clock per transfer, because the head changes after the edge.

## Timing example

Fig. 31 works out two clock edges from the formulas, for N = 4.

![Fig. 31. Order queue state updates: rotation, departure from the middle, simultaneous arrivals, ignored requests](fig31_mc_queue_steps.png)

Step A shows a rotation, a departure from the middle and a new arrival in one edge. Step B
(the next edge) shows a departure from the middle and two requests that are ignored.

| edge | inputs (core 0..3) | p before (p0,p1,p2,p3) | leaving / joining | survivors → new place | arrivals → place | p after | order after (head first) |
|---|---|---|---|---|---|---|---|
| A | `deq = 1,0,1,0`, `enq = 0,1,1,0` | 2,0,1,3 (order 2, 0, 3) | leaving {0, 2}; joining {1, 2} (core 2: queued and leaving) | core 3: 3 − 2 = 1; `remain` = 1 | core 1: 1+0+1 = 2; core 2: 1+1+1 = 3 | 0,2,3,1 | 3, 1, 2 |
| B | `deq = 1,1,0,0`, `enq = 0,0,0,1` | 0,2,3,1 | leaving {1} (deq[0] ignored: core 0 not queued); joining {} (enq[3] ignored: core 3 queued, not leaving) | core 2: 3 − 1 = 2; core 3: 1 − 0 = 1; `remain` = 2 | none | 0,0,2,1 | 3, 2 |

More cases, from the code:

* **Two cores join an empty queue together** (as in mc_result, Fig. 30, cycle 0): `remain`
  = 0, the lower core gets place 1 and the other place 2.
* **The head leaves and another core joins in the same clock**: departures first, so with
  no other survivor the joiner gets place 1 at once (Fig. 30, cycle 3).
* **The only queued core rotates**: it leaves, `remain` = 0, it joins at place 1 and stays
  the head.
* **Full queue** (all N cores queued): a further `enq` without `deq` is ignored. The queue
  cannot overflow.
* **Empty queue**: `head = 0`, `waiting = 0`, `empty = 1`. A `deq` is ignored.

## Behaviour in this build

* **In mc_result** (1 instance): every part is active. `waiting` is not connected.
* **In mc_layer_arb, layers 0-2** (`arb_L0..L2`): `PREEMPT = 0` (the default of
  mc_layer_arb; mc_top does not override it for these), so `rot = 0`. The queue sees
  `enq = req` and `deq = rel` only, and rotation never happens. `pos` and `busy` are not
  connected. `rel` is `rel_Lk | relfin_v` (`mc_top.v:743`, `:793`, `:818`): with `RELFIN = 1` a
  core's `Finish` is also a `deq`. A core that holds no layer is not queued, so its `Finish` is
  dropped by `leaving = deq & queued_now` (`mc_queue.v:80`) and changes nothing; this is what makes
  the release on `Finish` safe ([mc_layer_arb.md](mc_layer_arb.md)).
* **In mc_layer_arb, layer 3** (`arb_L3`): this one has `PREEMPT = 1` (`mc_top.v:36`,
  `mc_top.v:822`), so rotations can happen in simulation. Its `rel` includes `Finish_v`
  (`mc_top.v:826`), so a core can leave from the middle. With `TAGGED = 1` its stall output
  is masked (`mc_top.v:832`). XST removes the whole instance in the implementation
  (`top.syr:7605`).
* No `$display` and no simulation-only code in this module.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3). The
mc_queue instances of the netlist (own = total, since mc_queue has no sub-blocks):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM/FIFO | DSP48E1 |
|---|---|---|---|---|---|---|
| `mc_pins/core/results/order` | 15 | 12 | 62 | 0 | 0 | 0 |
| `mc_pins/core/arb_L0/order` | 24 | 12 | 70 | 0 | 0 | 0 |
| `mc_pins/core/arb_L1/order` | 24 | 12 | 70 | 0 | 0 | 0 |
| `mc_pins/core/arb_L2/order` | 23 | 12 | 70 | 0 | 0 | 0 |
| **sum of the 4 instances** | **86** | **48** | **272** | 0 | 0 | 0 |

Each instance has 12 registers, the four 3-bit places `p[0..3]`. `arb_L3/order` is not in
the report (removed by XST). The slice sum is only a guide: MAP can pack logic of different
instances into one slice.

## Verification

* **System simulation** (`sim/run_sim.sh`, [README section 1](../../README.md#1-simulation)):
  all five instances run. mc_result's queue sets the order of all 500 results. The four
  arbiter queues give the shared layer memories to the cores. 500 of 500 reads agree with
  GEMA, in 49,614 clocks. A broken queue would show up as wrong or missing results, or as a
  stall that the testbench watchdog reports.
* mc_queue has **no self-check** of its own (no assertion of the invariant in the RTL). The
  invariant is argued above from the code. mc_result's `FATAL` check covers one consequence
  (a core finishing again while queued).
* The two steps of Fig. 31 were checked with a small stand-alone ISim run while this page
  was written. That bench is not part of the package.

## Related

* [mc_result.md](mc_result.md): queue of finished cores, result order.
* [mc_layer_arb.md](mc_layer_arb.md): queue of cores asking for a shared layer (with
  rotation on layer 3).
* [mc_lane_join.md](mc_lane_join.md): makes the `rel` pulse that leaves the arbiter queue.
* [mc_top.md](mc_top.md): the instances of the parents.
* README: [Files](../../README.md#files), [Resources](../../README.md#resources-seed-3-from-top_mapmrp).
