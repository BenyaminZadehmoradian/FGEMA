# mc_result — result collector: results leave in the order the cores finished

The four GEMA cores finish their reads at different times and in any order. FGEMA has
one result stream on its pins, so the results of the cores must be put into one line.
`mc_result` does this. When a core finishes, it latches the core's 74-bit result (read id,
chunk count, Low, High, True, False). It remembers the finish order in an order queue
([mc_queue](mc_queue.md)). It offers the oldest result on a valid/ready stream and keeps it
there until the consumer takes it. It also tells `mc_top` which cores still have a result
waiting (`queued`), so that `mc_top` gives such a core no new read. Otherwise a second result
could overwrite the first. See [Fig. 6](fig06_mc_result.png) and the source
[rtl/mc_result.v](../../rtl/mc_result.v).

![Fig. 6. Internal structure of the result collector (mc_result)](fig06_mc_result.png)

## Where it sits

There is one instance, `results`, in `mc_top` (`mc_top.v:665`). In Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)) it is the "Result Collector" block.
On its input side are the `Finish`, `True`, `False`, `ChunkCounter`, `OutLow` and `OutHigh`
outputs of the four GEMA cores, plus the read id of the read in each core's
[mc_buffer](mc_buffer.md). Its output goes to the `result_*` pins of `mc_top` (and from
there to the package pins in [mc_pins](mc_pins.md), or to the testbench). It sends
`queued` back to the feed gate of the cores in `mc_top`.

| signal in mc_top | port of `results` | note |
|---|---|---|
| `finish_c` (= `Finish_v`, because `PIPEFIN = 0`) | `finish` | `mc_top.v:659`, `mc_top.v:667` |
| `result_payload_c` (= `result_payload`) | `payload` | packed at `mc_top.v:628-638`, passed at `mc_top.v:658` |
| `result_core` (top-level output) | `core_id` | `mc_top.v:669` |
| `result_word` | `result` | split into `result_id`, `result_chunks`, `result_low`, `result_high`, `result_true`, `result_false` at `mc_top.v:675-676` |
| `result_valid` (top-level output) | `valid` | also used by `cfg_ready` (`mc_top.v:488`) and the result counter (`mc_top.v:528`) |
| `result_ready` (top-level input) | `ready` | the testbench ties it to `1'b1` (`sim/tb_fgema.v:254`) |
| `result_queued` | `queued` | gates `InputDataReady_v` (`mc_top.v:429`) |

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores | `mc_top.v:665` (`.N(NC)`), `NC = 4` from the testbench / `build.sh` |
| `RW` | 74 | width of one core's result | `mc_top.v:665` (`.RW(RW)`); `RW = RDIW + NBNC + 2*MIW + 2` = 16 + 8 + 2·24 + 2 at `mc_top.v:91` |
| `IDW` | 3 | width of `core_id` (values 1..N, 0 = none) | default formula, `mc_result.v:48` |
| `PW` | 3 | width of one place in the queue; equals `IDW` | default, `mc_result.v:49`. It must match the `PW` that `mc_queue` derives from `N`. Both use the same formula, so they match |

Related `mc_top` parameters: `PIPEFIN = 0` (`mc_top.v:62`). With `PIPEFIN = 0` the optional
register stage `g_pipefin` (`mc_top.v:647-656`) is **not built**: `finish` and `payload`
come straight from the cores, and `finish_q` is 0.

## Ports

| port | dir | width | connected to (in mc_top / pins) | meaning |
|---|---|---|---|---|
| `Clk` | in | 1 | `Clk` | clock |
| `Reset` | in | 1 | `Reset` | synchronous, active high; resets only the queue (the payload registers have no reset) |
| `finish` | in | N = 4 | `Finish_v` of the 4 cores | core i has a result in this clock (GEMA's `Finish`) |
| `payload` | in | N·RW = 296 | `result_payload` | core i's result in bits `[i*74 +: 74]`, valid together with `finish[i]` |
| `core_id` | out | IDW = 3 | `result_core` → pin | number of the core whose result is offered, **1..4**; 0 when nothing is offered |
| `result` | out | RW = 74 | `result_word` → `result_id`, `result_chunks`, `result_low`, `result_high`, `result_true`, `result_false` → pins | the offered result |
| `valid` | out | 1 | `result_valid` → pin | a result is offered; it stays offered until it is taken |
| `ready` | in | 1 | `result_ready` ← pin | the consumer takes the offered result in this clock |
| `queued` | out | N = 4 | `result_queued` | core i still has a result inside `mc_result` (the offered one included) |

### Result format

`mc_top` packs each core's result like this (`mc_top.v:631-636`), and splits the output word
in the same order (`mc_top.v:675-676`):

| bits of the 74-bit word | width | field | source in core i | output pin |
|---|---|---|---|---|
| 73:58 | 16 (`RDIW`) | read id | `buf_rd_id` from core i's `mc_buffer` | `result_id` |
| 57:50 | 8 (`NBNC`) | chunk count | `ChunkCounter_v` | `result_chunks` |
| 49:26 | 24 (`MIW`) | Low | `OutLow_v` | `result_low` |
| 25:2 | 24 (`MIW`) | High | `OutHigh_v` | `result_high` |
| 1 | 1 | True (read found) | `True_v` | `result_true` |
| 0 | 1 | False (read not found) | `False_v` | `result_false` |

The read id is the number `mc_top` gives a read when the feed admits it. It counts from 0
in admission order (`read_seq`, `mc_top.v:384-387`). The core id is not in the word; it
comes out separately on `core_id`.

## How it works

### 1. The finish order is kept by mc_queue

`rtl/mc_result.v:74-78`
```verilog
    mc_queue #(.N(N)) order (
        .Clk(Clk), .Reset(Reset),
        .enq(finish),
        .deq(head & {N{~empty & ready}}),
        .head(head), .pos(place), .empty(empty));
```

* A core **joins** the queue when it finishes: `enq = finish`. If several cores finish in
  the same clock, mc_queue gives the lower core number the earlier place (its `rank` rule,
  see [mc_queue.md](mc_queue.md)).
* A core **leaves** when its result is taken: `deq = head & valid & ready`. Only the head
  can leave, and only on a transfer. When `ready` is 0, nothing leaves and the head stays.
* `head` (one-hot, the core at place 1), `place` (each core's place, 0 = not queued) and
  `empty` are mc_queue outputs. `waiting` is not connected here.

`finish` and `deq` are one clock wide, as mc_queue requires. `deq` is one clock per transfer:
after the edge that removes the head, `head` points at the next core. A `ready` that stays
high therefore takes one result per clock, back to back.

### 2. `queued`: who still has a result in here

`rtl/mc_result.v:81-86`
```verilog
    genvar q;
    generate
        for (q = 0; q < N; q = q + 1) begin : wait_q
            assign queued[q] = (place[q*PW +: PW] != {PW{1'b0}});
        end
    endgenerate
```

`queued[i]` is 1 from the clock after core i finishes until the clock after its result is
taken. This is the "pos[i] ≠ 0" block in Fig. 6.

`mc_top` uses it to stop the feed to that core (`rtl/mc_top.v:429`):
```verilog
    assign InputDataReady_v = buf_valid_c & ~(result_queued | finish_q);
```
A core that gets no `InputDataReady` cannot start its next read, so it cannot finish again
while its last result is still waiting. This matters because mc_queue has only **one** place
per core (see step 3 and "Behaviour in this build"). `finish_q` is 0 in this build
(`PIPEFIN = 0`, `mc_top.v:660`).

### 3. The payload is latched when the core finishes

`rtl/mc_result.v:91-97`
```verilog
    reg [RW-1:0] hold [0:N-1];
    integer i;
    always @(posedge Clk) begin
        for (i = 0; i < N; i = i + 1)
            if (finish[i])
                hold[i] <= payload[i*RW +: RW];
    end
```

`hold[i]` is one 74-bit register per core ("Payload Hold" in Fig. 6). It is written on the
clock edge where `finish[i]` is 1, because the core's outputs are valid only then. The read id
is latched on that same edge, before `mc_buffer` moves on to the next read (`release_read` is
also `Finish_v`, `mc_top.v:431`, and acts only after the edge; see the comment at
`mc_top.v:640-643`). `hold` has no reset; nothing reads it while the queue is empty.

### 4. The head is put on the output

`rtl/mc_result.v:100-114`
```verilog
    reg [IDW-1:0] sel;
    reg [RW-1:0]  out;
    always @* begin
        sel = {IDW{1'b0}};
        out = {RW{1'b0}};
        for (i = N - 1; i >= 0; i = i - 1)
            if (head[i]) begin
                sel = i[IDW-1:0] + 1'b1;    // ids are 1..N, 0 means none
                out = hold[i];
            end
    end

    assign core_id = sel;
    assign result  = out;
    assign valid   = ~empty;
```

* `head` is one-hot, so exactly one `hold[i]` is selected (the "head-select mux" in Fig. 6),
  and `core_id = i + 1` (the "Priority Encoder"). The loop runs from N−1 down to 0. If `head`
  ever had more than one bit set, the lowest core would win. mc_queue's invariant (only one
  core at place 1) means this never happens.
* When the queue is empty, `head` is 0, so `core_id = 0` and `result = 0`.
* `valid = ~empty`. All three outputs are decoded from mc_queue's place registers. None
  comes straight from `ready` or `finish`.

### 5. Simulation-only check

`rtl/mc_result.v:133-141` (inside `synthesis translate_off`)
```verilog
    integer f;
    always @(posedge Clk)
        if (!Reset)
            for (f = 0; f < N; f = f + 1)
                if (finish[f] && place[f*PW +: PW] != {PW{1'b0}}) begin
                    $display("FATAL mc_result: core %0d finished again while still queued at place %0d -- its earlier result would be silently overwritten",
                             f, place[f*PW +: PW]);
                    $finish;
                end
```

mc_queue ignores an `enq` from a core that is already queued. If that core finished again,
it would keep its one place, but `hold[i]` would be overwritten and the earlier result would
be lost without any sign. This check stops the simulation instead. It is a little stricter
than needed: it also fires if the core finishes in the same clock in which its old result
is taken. mc_queue would handle that case (leave and rejoin), but `mc_top`'s feed gate stops
it from happening anyway.

## Timing example

Fig. 30 shows a typical sequence, with `PIPEFIN = 0`. It includes two cores finishing in the
same clock, back-to-back results, one clock with `result_ready = 0`, and a departure and an
arrival in the same clock. Values change on the rising edge that starts a cycle.

![Fig. 30. Result collector timing: simultaneous finish, back-to-back results and a one-clock stall](fig30_mc_result_timing.png)

| cycle | inputs | internal state (p0,p1,p2,p3; head) | outputs | what happens at the edge that ends the cycle |
|---|---|---|---|---|
| 0 | `finish = 1010`, `ready = 1` | 0,0,0,0; head 0000 | `valid = 0`, `core_id = 0`, `queued = 0000` | cores 1 and 3 join: core 1 → place 1, core 3 → place 2 (same clock, lower number first). `hold[1]`, `hold[3]` latch |
| 1 | `finish = 0000`, `ready = 1` | 0,1,0,2; head 0010 | `valid = 1`, `core_id = 2`, `result = hold[1]`, `queued = 1010` | transfer: `deq = 0010`; core 1 leaves, core 3 moves to place 1 |
| 2 | `ready = 0` | 0,0,0,1; head 1000 | `valid = 1`, `core_id = 4`, `result = hold[3]`, `queued = 1000` | no transfer (`deq = 0`): the head is held |
| 3 | `finish = 0001`, `ready = 1` | 0,0,0,1; head 1000 | `valid = 1`, `core_id = 4`, `result = hold[3]`, `queued = 1000` | core 3 leaves and core 0 joins in the same clock. Departures are applied first, so core 0 goes to place 1. `hold[0]` latches |
| 4 | `ready = 1` | 1,0,0,0; head 0001 | `valid = 1`, `core_id = 1`, `result = hold[0]`, `queued = 0001` | transfer; queue becomes empty |
| 5 | | 0,0,0,0; head 0000 | `valid = 0`, `core_id = 0`, `result = 0`, `queued = 0000` | |

Corner cases, from the code:

* **Same-clock finish (tie).** The lower core number gets the earlier place and leaves
  first (cycle 0 above). This is a fixed order only among cores that finish in the same
  clock. Otherwise the order is the finish order.
* **Back to back.** With `ready = 1`, a result leaves on every clock while the queue is not
  empty (cycles 1, 3, 4). Four cores that finish together leave in 4 consecutive clocks.
* **Latency.** A result is offered in the clock after `finish` (cycle 0 → 1). With
  `ready = 1` and an empty queue, it is taken in that clock, so `queued[i]` is high for one
  clock.
* **Stall.** With `ready = 0` the outputs do not change (cycle 2). New finishes still join
  at the back.
* **Full.** The queue cannot overflow. Each core has at most one place, so at most N = 4
  results wait. The feed gate (`queued`) keeps a waiting core from producing a second one.
* **Empty.** `valid = 0`, `core_id = 0`, `result = 0`.

## Behaviour in this build

* **Active:** the order queue, the four `hold` registers, the output mux, `queued`, and the
  feed gate in `mc_top`.
* **Not built:** the `PIPEFIN` register stage (`g_pipefin`, `mc_top.v:647-656`), because
  `PIPEFIN = 0`. `finish_q` is tied to 0 (`mc_top.v:660`).
* **`waiting`** of the inner mc_queue is not connected (`mc_result.v:74-78`).
* **Backpressure is not used by the testbench.** `sim/tb_fgema.v` ties `result_ready` to
  `1'b1` (line 254) and takes one result per clock while `result_valid` is high (change #24,
  `sim/tb_fgema.v:1064`). In the package simulation a result is therefore always taken in
  the first clock it is offered. The `ready = 0` behaviour (cycle 2 of the example) follows
  from the code but is **not exercised** by `sim/run_sim.sh`.
* **`result_core`** is an output of `mc_top` and is on a package pin in `mc_pins`
  (`impl/mc_pins.v:60`, `122`). The testbench does not connect it; it identifies reads by
  `result_id`.
* **Other users of `result_valid` in mc_top:** `cfg_ready` is 0 while a result is offered
  (`mc_top.v:488`), so a new configuration is not accepted until the last result has left.
  `reads_done_r` counts transfers (`valid & ready`), not clocks of `valid` (`mc_top.v:528`).
* **Simulation-only:** the `FATAL mc_result` check (`mc_result.v:116-142`, `translate_off`).
* **`Finish` must be one clock wide per read.** mc_result relies on this. `Finish` comes
  from the core's state machines (`ReadChunkHandling`, `PredictionBlock`). If it stayed high
  for a second clock, the core would already be queued in that clock and the FATAL check
  would stop the simulation. The 500-read run finishes with `ALL PASS`, so this did not
  happen there.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3), instance
`mc_pins/core/results` (values are own/total):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM/FIFO | DSP48E1 |
|---|---|---|---|---|---|---|
| `mc_pins/core/results` | 107/**122** | 296/**308** | 180/**242** | 0/0 | 0/0 | 0/0 |
| `mc_pins/core/results/order` (its mc_queue) | 15/15 | 12/12 | 62/62 | 0/0 | 0/0 | 0/0 |

The total for `results` is **122 slices, 308 registers, 242 LUTs**, with no LUTRAM, BRAM or
DSP. This is the "Result collector" row of the README table. The 296 own registers are the
four 74-bit `hold` registers (4 × 74 = 296). The 12 registers of `order` are the four 3-bit
place registers.

## Verification

* **System simulation** (`sim/run_sim.sh`, see [README section 1](../../README.md#1-simulation)):
  all 500 results leave through `mc_result`. The testbench writes one line per result,
  keyed by `result_id`. `check_results.py` compares every read with GEMA's output: 500 of 500
  agree, and the last result is taken at clock 49,614. This covers the finish order, the
  payload format and the read id. It does not cover `result_ready = 0` (see above).
* **Self-check in the RTL:** the `FATAL mc_result` tripwire (step 5). It did not fire in the
  500-read run (the run ends with `ALL PASS`, not with `$finish` from the check).
* The values in Fig. 30 were checked with a small stand-alone ISim run of `mc_result` while
  this page was written. That bench is not part of the package.

## Related

* [mc_queue.md](mc_queue.md): the order queue inside, with the invariant and its proof.
* [mc_top.md](mc_top.md): where `queued` gates the feed, and where the payload is packed.
* [mc_buffer.md](mc_buffer.md): source of the read id (`rd_id`) and of `release_read`.
* [mc_pins.md](mc_pins.md): the `result_*` pins.
* [gema_core.md](gema_core.md): `Finish`, `True`, `False`, `ChunkCounter`, `OutLow`, `OutHigh`.
* [mc_layer_arb.md](mc_layer_arb.md): the other user of mc_queue.
* README: [Results at a glance](../../README.md#results-at-a-glance),
  [1. Simulation](../../README.md#1-simulation),
  [Resources](../../README.md#resources-seed-3-from-top_mapmrp).
