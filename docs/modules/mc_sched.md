# mc_sched — write scheduler: which read buffer gets the next chunk

All four read buffers share one read feed (`fill_valid`, `fill_data`). In every cycle exactly
one buffer, or none, may take the chunk on the feed. `mc_sched` makes that choice. It keeps a
pointer `cur` to the buffer it prefers. It stays on that buffer while the buffer has room, and
it moves on when the buffer has taken the **last chunk of a read** (`advance`) or has no room.
"Moving on" means: take the nearest buffer after `cur` that has room (rotating priority). Reads
are therefore dealt out round robin, one whole read per buffer. Its output `valid` is mc_top's
`fill_ready`: the feed only moves on when some buffer can take the chunk. See
[Fig. 4](fig04_mc_sched.png) and the source [rtl/mc_sched.v](../../rtl/mc_sched.v).

![Fig. 4. Internal structure of the write scheduler (mc_sched)](fig04_mc_sched.png)

## Where it sits

There is one instance, `sched`, in mc_top (`mc_top.v:464-471`). In Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)) it is the "Write Scheduler" between
the read feed and the four read buffers. It is purely a control block: no chunk data passes
through it.

| signal in mc_top | port | note |
|---|---|---|
| `buf_wr_ready` | `wr_ready` | `mc_top.v:466`; bit *i* = `wr_ready` of [mc_buffer](mc_buffer.md) *i* |
| `buf_ended` (top-level input) | `ended` | `mc_top.v:467`; tied to 0 by the testbench (`tb_fgema.v:252`) and inside mc_pins |
| `\|buf_wr_last` | `advance` | `mc_top.v:468`; OR of the four buffers' `wr_last` |
| `buf_sel` (top-level output) | `sel` | `mc_top.v:469`; drives `wr_en = fill_valid & buf_sel[bi]` of each buffer (`mc_top.v:619`) |
| `sched_valid` → `fill_ready` (top-level output) | `valid` | `mc_top.v:470`, `mc_top.v:473` |
| (open) | `all_ended` | `mc_top.v:471`, not connected |

Only the selected buffer can be written, so at most one `wr_last` is high in a cycle. Its OR
is "the selected buffer just took a whole read" (comment at `mc_top.v:461-463`).

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of buffers (= cores) | `mc_top.v:464` (`.N(NC)`), `NC = 4` from the testbench / `build.sh` |
| `SW` | 3 | width of `cur`, `off`, `choice` | derived at `mc_sched.v:43`: `N < 8` → 3. (For N = 4, two bits would be enough; values above 3 never occur.) |

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock; synchronous reset (`cur` ← 0) |
| `wr_ready` | in | 4 | `buf_wr_ready` | buffer *i* can take a chunk now |
| `ended` | in | 4 | `buf_ended` (0 in this build) | buffer *i* gets no more reads; it is skipped for good |
| `advance` | in | 1 | `\|buf_wr_last` | the selected buffer just took the last chunk of a read |
| `sel` | out | 4 | `buf_sel` | one-hot: the buffer that takes the chunk this cycle; 0 if none |
| `valid` | out | 1 | `fill_ready` (pin) | some buffer can take a chunk (`any`) |
| `all_ended` | out | 1 | open | `&ended` |

## How it works

Everything is combinational except the 3-bit register `cur` (Fig. 4, from left to right).

**1. Usable mask** (Fig. 4, "Usable Mask").

`rtl/mc_sched.v:57`
```verilog
    wire [N-1:0] usable = wr_ready & ~ended;
```
A buffer is usable if it has room and its stream has not ended. Here `ended` = 0, so
`usable = wr_ready`.

**2. Rotate by `cur`** (Fig. 4, "Rotate by cur").

`rtl/mc_sched.v:63-64`
```verilog
    wire [2*N-1:0] dbl = {usable, usable};
    wire [N-1:0]   rot = dbl[cur +: N];
```
`rot[k] = usable[(cur + k) mod N]`. Bit 0 of `rot` is `cur` itself, bit 1 the next buffer, and
so on, with wrap-around.

**3. Priority encoder** (Fig. 4, "Priority Encoder").

`rtl/mc_sched.v:69-80`
```verilog
    reg  [SW-1:0] off;
    reg           any;
    integer k;
    always @* begin
        any = 1'b0;
        off = {SW{1'b0}};
        for (k = N - 1; k >= 0; k = k - 1)
            if (rot[k]) begin
                any = 1'b1;
                off = k;
            end
    end
```
The loop runs downwards, so the last assignment is the **lowest** set bit of `rot`. `off` is
the distance from `cur` to the nearest usable buffer (0 means "stay on `cur`"). `any` = 1 if
any buffer is usable.

**4. Add back and wrap** (Fig. 4, "Add + Wrap").

`rtl/mc_sched.v:83-85`
```verilog
    wire [SW:0]   sum    = {1'b0, cur} + {1'b0, off};
    wire [SW:0]   wrap   = sum - N[SW:0];
    wire [SW-1:0] choice = (sum >= N) ? wrap[SW-1:0] : sum[SW-1:0];
```
`choice = (cur + off) mod N`, done with one compare and one subtraction (`cur + off < 2N`
always holds).

**5. Next `cur`** (Fig. 4, MUX, "+1 mod N" and "cur register").

`rtl/mc_sched.v:89-96`
```verilog
    wire [SW-1:0] choice_next = (choice == N - 1) ? {SW{1'b0}} : choice + 1'b1;

    always @(posedge Clk) begin
        if (Reset)
            cur <= {SW{1'b0}};
        else if (any)
            cur <= advance ? choice_next : choice;
    end
```
* No buffer usable (`any` = 0): `cur` keeps its value.
* The chosen buffer took the last chunk of a read (`advance` = 1): next time, start looking at
  the buffer **after** it.
* Otherwise: stay on the chosen buffer, so the rest of the read goes to the same buffer.

**6. Outputs** (Fig. 4, "One-Hot Decoder").

`rtl/mc_sched.v:98-100`
```verilog
    assign sel       = any ? ({{(N-1){1'b0}}, 1'b1} << choice) : {N{1'b0}};
    assign valid     = any;
    assign all_ended = &ended;
```
`sel` is one-hot, so there is no buffer code that could be decoded wrongly (the header,
`mc_sched.v:9-24`, explains which bugs this replaced). `sel` and `valid` are combinational
from `wr_ready` and `cur`. They change in the same cycle as `wr_ready`, while `cur` follows
one clock later.

Why `advance` is needed: a two-slot [mc_buffer](mc_buffer.md) still has room after it has taken
one complete read (its second slot is free). "Stay while there is room" alone would give the
same buffer two reads in a row while the other cores wait for their first read. `advance`
moves the pointer on after every read (header, `mc_sched.v:26-31`).

### Worked example, 4 buffers

The rows below follow the code. Bits are written `usable[3:0]` and `rot[3:0]`.

| case | `cur` | `usable` | `rot` | `off` | `choice` | `sel` | `advance` | next `cur` |
|---|---|---|---|---|---|---|---|---|
| A: stay inside a read | 0 | 1111 | 1111 | 0 | 0 | 0001 | 0 | 0 |
| B: last chunk of a read | 0 | 1111 | 1111 | 0 | 0 | 0001 | 1 | 1 |
| C: skip a full buffer | 2 | 1001 | 0110 | 1 | 3 | 1000 | 0 | 3 |
| D: wrap around | 3 | 0101 | 1010 | 1 | 0 | 0001 | 0 | 0 |
| E: last chunk at buffer 3 | 3 | 1111 | 1111 | 0 | 3 | 1000 | 1 | 0 |
| F: nothing usable | 1 | 0000 | 0000 | 0 | – | 0000 (`valid`=0) | – | 1 (held) |
| G: `cur` itself not usable | 1 | 0100 | 0010 | 1 | 2 | 0100 | 0 | 2 |

Case C in detail: `rot[k] = usable[(2 + k) mod 4]`, so `rot[0]` = `usable[2]` = 0, `rot[1]` =
`usable[3]` = 1, `rot[2]` = `usable[0]` = 1, `rot[3]` = `usable[1]` = 0. The lowest set bit is bit 1,
so `off` = 1 and `choice` = 2 + 1 = 3. Case D: `rot[0]` = `usable[3]` = 0 and `rot[1]` = `usable[0]` = 1,
so `off` = 1, `sum` = 3 + 1 = 4 ≥ 4, and `choice` = `wrap` = 0.

### Ties

There is no tie in the usual sense. When several buffers are usable, the nearest one after `cur`
(in the order `cur`, `cur`+1, … mod 4) wins, and `cur` itself wins if it is usable. While a
buffer is in the middle of a read it is never left, as long as it has room. If the pointer had
moved away in the middle of a read, the remaining chunks would go to another buffer. This
cannot happen in the reported configuration, see the next section.

## Timing example

From the reported simulation (ISim, `tb_fgema`, NC = 4, L = 1024, 49 chunks per read; cycle
numbers are the testbench counter `ccc`). Fig. 25 in [mc_buffer.md](mc_buffer.md) shows the
cycle-level signals around cycles 54-55 and 435-437.

| cycles | `usable` | `cur` | `sel` | what happens |
|---|---|---|---|---|
| 6-54 | 1111 | 0 | 0001 | read 0 into buffer 0; `advance` in 54 |
| 55-103 | 1111 | 1 | 0010 | read 1 into buffer 1; `advance` in 103 |
| 104-152 | 1111 | 2 | 0100 | read 2 into buffer 2 |
| 153-201 | 1111 | 3 | 1000 | read 3 into buffer 3; `advance` in 201, `cur` wraps to 0 |
| 202-397 | … | 0,1,2,3 | … | reads 4-7 into the second slots of buffers 0-3 (last `advance` in 397) |
| 398-435 | 0000 | 0 | 0000 | every buffer holds two complete reads: `valid` = `fill_ready` = 0, the feed waits |
| 435 | 0000 | 0 | 0000 | core 1 raises `Finish` |
| 436-484 | 0010, then 0110 from 461 | 0 in 436, then 1 | 0010 | buffer 1 has room again from 436; `sel` follows at once and `cur` becomes 1 one clock later. Read 8 goes into buffer 1 (first chunk written in 436). Core 2 finished in 460, so buffer 2 is usable from 461, but the scheduler stays on buffer 1 (`off` = 0) until its read is complete |
| 484 | 0110 | 1 | 0010 | `advance`: `choice_next` = 2 |
| 485-533 | 0100, then 1100 from 507 | 2 | 0100 | read 9 into buffer 2; core 3 finished in 506 |
| 534-582 | 1000 | 3 | 1000 | read 10 into buffer 3 |
| 583 | 0000 | 0 | 0000 | idle again until the next `Finish` |

The rows for cycles 6-201, 398-437, 461-487 and 531-585 were checked cycle by cycle in the
VCD. The 202-397 row is summarised from the `wr_last` pulses (250, 299, 348, 397).

In the reported run the feed offered a chunk (`fill_valid` = 1) but no buffer had room in
24,541 cycles. The 24,500 chunk writes (500 reads × 49) are spread over cycles 6 to 49,046.
So after the first eight reads the feed runs only as fast as the cores free slots.

**Corner cases:**

* *Selected buffer becomes full in the middle of a read*: this cannot happen with these
  buffers. `wr_ready` falls only when the slot being filled is complete, i.e. exactly on the
  read's last chunk, which also raises `advance`. So a read is never split across buffers.
* *All buffers full*: `valid` = 0, `sel` = 0, `cur` is held; the feed does not move on
  (`fill_ready` = 0).
* *Back-to-back reads*: `advance` and the next selection meet without a gap. The last chunk
  of read *k* is written in cycle *t*, and the first chunk of read *k*+1 goes to the next
  usable buffer in cycle *t*+1 (cycles 54 → 55, 103 → 104 above).

## Behaviour in this build

* **`ended` is constant 0**: the testbench ties `buf_ended` to `{NC{1'b0}}` (`tb_fgema.v:252`),
  and `impl/mc_pins.v` does the same (its header, `mc_pins.v:26`). So no buffer is ever skipped
  for good, and `usable = wr_ready`.
* **`all_ended`** is left open in mc_top (`mc_top.v:471`).
* **`buf_sel`** is an mc_top output. The testbench does not connect it, and mc_pins wires it to
  an internal wire that drives nothing (`mc_pins.v:30-32`, `mc_pins.v:94`). Fig. 4 draws
  `ended`/`buf_ended` and `sel`/`buf_sel` in red as "pins". In this build neither of them
  reaches a package pin.
* `cur` is 3 bits wide, but only the values 0-3 occur (N = 4).
* There is no simulation-only check in this module.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3), row
`mc_pins/core/sched` (one instance, no sub-blocks):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP48E1 |
|---|---|---|---|---|---|---|
| `sched` | 2 | 2 | 10 | 0 | 0 | 0 |

Two registers, not three: bit 2 of `cur` is never set for N = 4 (presumably removed as a
constant by synthesis; not checked in the netlist). The README line "Write scheduler, staggered
start, mc_top glue" (224 / 249 / 64) is the sum of `sched`, `starter` and mc_top's own logic
(220 + 2 + 2 slices, 235 + 2 + 12 registers, 46 + 10 + 8 LUTs).

## Verification

* **System simulation:** `./sim/run_sim.sh` (500 reads of 1024 nt, 49,614 cycles). Every
  chunk is routed by `sel`. A wrong choice would put a chunk into the wrong buffer or split a
  read, and the read would map wrongly. `check_results.py` finds all 500 reads identical to
  GEMA.
* There is no self-check in `mc_sched.v`. The `ended` path (skipping a buffer for good) is
  not exercised, because `buf_ended` is 0 everywhere in this package.

## Related

* [mc_buffer.md](mc_buffer.md): source of `wr_ready` and `wr_last`; receives `wr_en`.
  Fig. 25 shows the handshake.
* [mc_top.md](mc_top.md): instantiation, `fill_ready`, `read_seq`.
* [mc_pins.md](mc_pins.md): `buf_ended` tied low, `buf_sel` unconnected.
* [mc_start.md](mc_start.md): starts the cores once their buffers hold reads.
* [../../README.md](../../README.md): "Configuration", "1. Simulation".
