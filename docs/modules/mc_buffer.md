# mc_buffer — read buffer: holds whole reads and hands them to one core, chunk by chunk

A GEMA core works on one read at a time and takes the read as a series of 42-bit
*chunks* (49 chunks for a 1024-nt read). In GEMA the testbench gives the core these chunks
directly. In FGEMA one read feed serves four cores, so each core gets its own buffer.
`mc_buffer` collects the chunks of a read from the feed. It tells the core when it holds a
**complete** read. Then it hands the chunks over one at a time, when the core asks for them.
It has **two slots** (ping-pong), so the feed can fill the next read while the core still
works on the current one. It also checks the read length (`NumOfChunks`) against its
capacity when the length is configured. It carries a 16-bit read number with every read, so
that the result can be matched to its read. See [Fig. 3](fig03_mc_buffer.png) and the
source [rtl/mc_buffer.v](../../rtl/mc_buffer.v).

![Fig. 3. Internal structure of the read buffer (mc_buffer), one per core](fig03_mc_buffer.png)

## Where it sits

There are `NC = 4` instances, `bufs[0].buf_i` … `bufs[3].buf_i`, made by the generate loop
at `mc_top.v:573-615` (instance line `mc_top.v:576`). In Fig. 1
([../fgema_architecture.png](../fgema_architecture.png)) they are the four "Read Buffer"
blocks between the read feed and the cores.

* **Fill side.** The read feed (`fill_valid`, `fill_data`; testbench or package pins) is
  shared by all buffers. [mc_sched](mc_sched.md) picks the buffer that is written (`buf_sel`).
  Only that buffer sees `wr_en` = 1.
* **Core side.** Buffer *i* feeds GEMA core *i*. In this build the data and the valid go
  through one register stage (`PIPEFEED = 1`, see "What the core sees" below).
* **Release.** The core's `Finish` frees the slot (`PIPEFIN = 0`, so `release_v = Finish_v`,
  `mc_top.v:431`).
* **Read number.** `rd_id` goes into the result payload (`mc_top.v:632`), and from there to
  [mc_result](mc_result.md).

| signal in mc_top | port | note |
|---|---|---|
| `NumOfChunks` (top-level input) | `chunks` | the raw input, `mc_top.v:590`; the cores get the latched copy `cfg_NumOfChunks_q` |
| `fill_valid & buf_sel[bi]` | `wr_en` | `mc_top.v:591` |
| `fill_data` (top-level input) | `wr_data` | `mc_top.v:592`, shared by all four buffers |
| `read_seq` | `wr_id` | `mc_top.v:593`; counter at `mc_top.v:384-388`, +1 on every `|buf_wr_last` |
| `buf_wr_ready[bi]` | `wr_ready` | to `mc_sched.wr_ready` (`mc_top.v:438`) |
| `buf_wr_last[bi]` | `wr_last` | OR-ed into `mc_sched.advance` (`mc_top.v:440`) and `read_seq` |
| `cfg_accept` | `cfg_valid` | `mc_top.v:597`; `cfg_accept = cfg_valid && cfg_ready` (`mc_top.v:489`) |
| `buf_cfg_ready[bi]` | `cfg_ready` | AND-ed into `mc_top.cfg_ready` (`mc_top.v:488`) |
| `buf_cfg_error[bi]`, `buf_cfg_code[2bi+:2]` | `cfg_error`, `cfg_error_code` | OR / first-error into `config_error`, `config_error_code` (`mc_top.v:561-571`) |
| `InputDataReceived_v[bi]` | `rd_en` | from core *bi* (`mc_top.v:1584`) |
| `buf_data[bi*42+:42]` | `rd_data` | to the `PIPEFEED` register `fd_q` (`mc_top.v:405`) |
| `buf_rd_id[bi*16+:16]` | `rd_id` | result payload (`mc_top.v:632`) |
| `buf_valid[bi]` | `rd_valid` | to the `PIPEFEED` register `fv_q` (`mc_top.v:406`) |
| `buf_done[bi]` | `done` | **not used** in mc_top (the wire is driven and read by nothing) |
| `release_v[bi]` (= `Finish_v[bi]`) | `release_read` | `mc_top.v:612` |
| `buf_ready[bi]` | `ready` | to [mc_start](mc_start.md): `input_ready` (buffer 0 only) and `ready` (all) |

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `DW` | 42 | bits per chunk | `mc_top.v:576` (`.DW(DW)`), `DW = 42` at `mc_top.v:66` |
| `DEPTH` | 200 | most chunks one read may have (one slot holds 200 chunks; 4,200 nt per the README) | `.DEPTH(BUFDEPTH)`, `BUFDEPTH = 200` at `mc_top.v:34` |
| `AW` | 9 | width of the counters `cnt0`, `cnt1`, `rp`; wide enough to hold `DEPTH` itself | derived at `mc_buffer.v:62-65`, never passed in |
| `CW` | 8 | width of the `chunks` input | `.CW(NBNC)`, `NBNC = 8` at `mc_top.v:68` |
| `IDW` | 16 | width of the read number | `.IDW(RDIW)`, `RDIW = 16` at `mc_top.v:90` |
| `FEEDW` | 1 | chunks per write beat | `.FEEDW(FEEDW)`, `FEEDW = 1` at `mc_top.v:35` and in `tb_fgema` |
| `FL`, `ROWS` (localparams) | 0, 200 | row-address shift and rows per slot | `mc_buffer.v:146-147` |

With `FEEDW = 1` every wide-feed expression reduces to the one-chunk case: one row is one
chunk, `n_take` is always 1, and `last_beat` is `cnt_w == need - 1` (`mc_buffer.v:257-263`
says so). The `FEEDW > 1` row/lane logic is built, but it is the identity in this build.

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock; synchronous reset |
| `chunks` | in | 8 | `NumOfChunks` (pin) | read length in chunks; judged only on a configuration transfer |
| `wr_en` | in | 1 | `fill_valid & buf_sel[i]` | write the chunk on `wr_data` into this buffer this cycle |
| `wr_data` | in | 42 | `fill_data` (pin) | one chunk (`FEEDW*DW` bits) |
| `wr_id` | in | 16 | `read_seq` | read number; sampled on the chunk that completes a read |
| `wr_ready` | out | 1 | `mc_sched.wr_ready[i]` | a length is configured and the slot being filled is not complete |
| `wr_last` | out | 1 | `mc_sched.advance` (OR), `read_seq` | pulse: this write completes a read |
| `rd_en` | in | 1 | core `InputDataReceived` | the core has taken the chunk on offer; move to the next |
| `rd_data` | out | 42 | `fd_q` → core `InputData` | the chunk on offer: `mem[rs][rp]`, read without a clock |
| `rd_id` | out | 16 | result payload | read number of the read on offer |
| `rd_valid` | out | 1 | `fv_q` → core `InputDataReady` | a complete read is held and not all of it was handed over |
| `done` | out | 1 | unused | pulse: the last chunk of the read is being taken |
| `release_read` | in | 1 | core `Finish` | the core is done with this read; free its slot |
| `ready` | out | 1 | `mc_start` | a complete read is held for the core |
| `cfg_valid` | in | 1 | `cfg_accept` | a length is being transferred (already gated by mc_top) |
| `cfg_ready` | out | 1 | AND into `mc_top.cfg_ready` | both slots are empty |
| `cfg_error` | out | 1 | OR into `config_error` (pin) | latched: the accepted length was 0 or > `DEPTH` |
| `cfg_error_code` | out | 2 | `config_error_code` | 0 = OK, 1 = zero length, 2 = longer than `DEPTH` |

## How it works

### Storage: two slots

`rtl/mc_buffer.v:146-158`
```verilog
    localparam FL   = (FEEDW == 8) ? 3 : (FEEDW == 4) ? 2 : (FEEDW == 2) ? 1 : 0;
    localparam ROWS = (DEPTH + FEEDW - 1) / FEEDW;
    reg [FEEDW*DW-1:0] mem0 [0:ROWS-1]; // slot 0
    reg [FEEDW*DW-1:0] mem1 [0:ROWS-1]; // slot 1
    // IMP-COR-01: one identity per slot, captured with the read.
    reg [IDW-1:0] id0;
    reg [IDW-1:0] id1;

    reg [AW-1:0] cnt0;                  // chunks taken into slot 0
    reg [AW-1:0] cnt1;                  // chunks taken into slot 1
    reg          ws;                    // slot being filled
    reg          rs;                    // slot the core is given
    reg [AW-1:0] rp;                    // chunks of slot rs read so far (counts up from 0)
```

Each slot (`mem0`, `mem1`) holds one whole read: 200 rows × 42 bits, chunk *c* in row *c*
(Fig. 3, "Two-Slot Storage"). The registers are:

* `cnt0`, `cnt1`: how many chunks are in slot 0 / slot 1. A slot is **complete** when its
  count equals `need`, the configured length.
* `ws` ("write slot"): the slot the next chunk goes to.
* `rs` ("read slot"): the slot whose read is offered to the core. This is always the older read.
* `rp` ("read pointer"): the index of the next chunk to hand over from slot `rs`, that is the
  number of chunks of slot `rs` read so far. It counts up from 0 (declaration comment at
  `mc_buffer.v:158`, increment at `mc_buffer.v:327-328`).
* `id0`, `id1`: the read number of the read in each slot.

The file's header states the invariant (`mc_buffer.v:45`): if `ws != rs`, then slot `rs`
is complete (it was filled first). So `ws == rs` means "nothing complete, or both complete".

The read port (`rd_data`) is combinational: `mem[rs][rp]` is on the output in the same
cycle (`mc_buffer.v:269-271`). An asynchronous read like this cannot be a block RAM. That is
why the storage is LUT RAM (see Resources).

### Length configuration and capacity check

`rtl/mc_buffer.v:178-181`
```verilog
    wire        cfg_zero  = (chunks == {CW{1'b0}});
    wire        cfg_over  = (chunks > DEPTH[CW-1:0]);
    wire [1:0]  cfg_verdict = cfg_zero  ? CFG_ERR_ZERO :
                              cfg_over  ? CFG_ERR_DEPTH : CFG_OK;
```

`rtl/mc_buffer.v:200-214`
```verilog
    assign cfg_ready = (cnt0 == {AW{1'b0}}) && (cnt1 == {AW{1'b0}});

    always @(posedge Clk) begin
        if (Reset) begin
            cfg_done       <= 1'b0;
            cfg_error      <= 1'b0;
            cfg_error_code <= CFG_OK;
            cfg_chunks     <= {CW{1'b0}};
        end else if (cfg_valid && cfg_ready) begin
            cfg_done       <= (cfg_verdict == CFG_OK);
            cfg_error      <= (cfg_verdict != CFG_OK);
            cfg_error_code <= cfg_verdict;
            cfg_chunks     <= chunks;
        end
    end
```

(Fig. 3, "Length Config & Capacity Guard".) The length is judged **once**, when it is
transferred (`cfg_valid && cfg_ready`), not on every cycle:

* `cfg_ready` is high only while both slots are empty (both counts 0). A new length can
  never change `need` under a read that is being filled or drained.
* A good length (1 … 200) sets `cfg_done` = 1. `cfg_chunks` keeps the length.
* A length of 0 or more than 200 sets `cfg_error` and `cfg_error_code`, and leaves
  `cfg_done` = 0. Because `wr_ready = cfg_done & ~complete_w`, the buffer then refuses every
  write. Its counts stay 0, so `cfg_ready` stays high and a corrected length can be sent.
* mc_top drives `cfg_valid` with `cfg_accept`, which already contains the AND of all four
  `cfg_ready` outputs (`mc_top.v:488-489`). All four buffers therefore take the same length
  on the same clock (see [mc_top.md](mc_top.md) for the full configuration handshake and
  the error record).

The length is used at counter width through a zero-extended copy, so the part-select is
legal for every `AW`/`CW` pair:

`rtl/mc_buffer.v:247-248`
```verilog
    wire [CW+AW-1:0] cfg_chunks_ext = {{AW{1'b0}}, cfg_chunks};
    wire [AW-1:0]    need           = cfg_chunks_ext[AW-1:0];
```

In the reported run the testbench sends `NumOfChunks = 49` once. mc_top accepts it in cycle
5 (`cfg_accept` = 1; the testbench counter `ccc` = 5), and the first chunk is written in cycle 6.

`DEPTH` must be 1 … 2^CW−1 (here 1 … 255) and `FEEDW` 1, 2, 4 or 8; the module does not check
this itself. This build uses `DEPTH = 200`, `CW = 8`, `FEEDW = 1`.

### Write control (fill side)

`rtl/mc_buffer.v:251-267`
```verilog
    wire [AW-1:0] cnt_w      = ws ? cnt1 : cnt0;
    wire [AW-1:0] cnt_r      = rs ? cnt1 : cnt0;
    wire          complete_w = cfg_done && (cnt_w == need);
    wire          complete_r = cfg_done && (cnt_r == need);
    wire          take       = wr_en && cfg_done && !complete_w;

    // WORK-WIDEFEED-01: how many chunks this beat delivers. `rem` is exact
    // (cnt_w < need whenever `take`), so cnt_w + n_take never passes need and
    // never overflows AW. FEEDW=1: n_take = 1 and last_beat = (cnt_w ==
    // need-1), the original expressions.
    wire [AW-1:0] rem        = need - cnt_w;
    wire          last_beat  = (rem <= FEEDW);
    wire [AW-1:0] n_take     = last_beat ? rem : FEEDW;

    assign wr_ready = cfg_done & ~complete_w;
    assign wr_last  = take && last_beat;
    assign ready    = complete_r;
```

`rtl/mc_buffer.v:293-311`
```verilog
            if (take && !rel_w) begin
                // one row per beat; cnt_w is a multiple of FEEDW here
                if (ws) mem1[cnt_w >> FL] <= wr_data;
                else    mem0[cnt_w >> FL] <= wr_data;
                if (ws) cnt1 <= cnt_w + n_take;
                else    cnt0 <= cnt_w + n_take;
                // this beat completed the read: the next one goes to the
                // other slot (which is free, or the feed is refused there)
                if (last_beat) begin
                    ws <= ~ws;
                    // IMP-COR-01: stamp the completed read with its identity.
                    // Captured HERE, on the completing chunk, not at the first
                    // one: the feed can interleave chunks of different reads
                    // across buffers, so "whatever wr_id said when the slot
                    // started filling" is not necessarily this read's.
                    if (ws) id1 <= wr_id;
                    else    id0 <= wr_id;
                end
            end
```

(Fig. 3, "Write Control".) A write is taken (`take`) when this buffer is selected, a length is
configured, and slot `ws` is not yet complete. The chunk goes to row `cnt_w` of slot `ws`,
and the count goes up by one. On the last chunk of a read (`last_beat`):

* `wr_last` pulses (combinationally, in the same cycle as the write);
* `ws` flips, so the next read goes to the other slot;
* the slot's read number is taken from `wr_id`. `wr_id` is mc_top's `read_seq`. It still
  holds this read's number in that cycle, because `read_seq` counts up on the same edge
  (`mc_top.v:384-388`). Reads are therefore numbered 0, 1, 2 … in the order the feed delivers
  them.

`wr_ready` is low when slot `ws` is complete. With the invariant this happens only when
both slots hold a complete read. In that case the scheduler skips this buffer.

### Read control (core side)

`rtl/mc_buffer.v:268-273`
```verilog
    assign rd_valid = complete_r && (rp < need);
    wire [FEEDW*DW-1:0] rd_row = rs ? mem1[rp >> FL] : mem0[rp >> FL];
    wire [AW-1:0]       rd_lane = rp & (FEEDW - 1);
    assign rd_data  = rd_row[rd_lane*DW +: DW];
    assign rd_id    = rs ? id1 : id0;
    assign done     = complete_r && rd_en && (rp == need - 1'b1);
```

`rtl/mc_buffer.v:327-328`
```verilog
            if (complete_r && rd_en && (rp < need))
                rp <= rp + 1'b1;
```

(Fig. 3, "Read Control" and the output MUX.) The core is offered chunk `rp` of slot `rs`, and
only once that slot is complete: `ready` = `complete_r`. Each `rd_en` (the core's
`InputDataReceived` pulse) moves `rp` on by one. `rp` can reach `need` (one past the last
chunk). Then `rd_valid` falls by itself, so the last chunk cannot be handed out twice while
the buffer waits for the release. Taking the last chunk does **not** free the slot (comment at
`mc_buffer.v:313-326`).

### Release

`rtl/mc_buffer.v:280`
```verilog
    wire rel_w = release_read && (ws == rs);   // the release also hits slot ws
```

`rtl/mc_buffer.v:336-341`
```verilog
            if (release_read) begin
                if (rs) cnt1 <= {AW{1'b0}};
                else    cnt0 <= {AW{1'b0}};
                rp <= {AW{1'b0}};
                if (complete_r) rs <= ~rs;
            end
```

(Fig. 3, "Release Logic".) `release_read` is the only thing that frees a slot. It is the
core's `Finish`. GEMA raises `Finish` on every way a read can end, also on the early exits
where the core does not use all chunks (comment at `mc_buffer.v:114-123`). On a release:

* the count of slot `rs` is cleared, so the slot is empty, and `rp` goes back to 0;
* if slot `rs` was complete, `rs` flips to the other slot. That slot holds the next read
  if the feed has already completed it;
* if slot `rs` was not complete (only possible with `ws == rs`), `rs` stays. This is a
  partial slot. Its fill simply starts again.

Two actions can fall on one clock:

* **Release and write on different slots** (`ws != rs`): both happen. The write goes into
  slot `ws`, and the release clears slot `rs`.
* **Release and write on the same slot** (`ws == rs`, so `rel_w` = 1): the write is
  dropped (`take && !rel_w`, line 310), and the release clears the slot. No stray chunk can
  stay behind.
* **Release and `rd_en` in the same cycle**: the release is later in the `always` block,
  so `rp <= 0` wins over `rp <= rp + 1`. This happens on **every** read in the reported
  run (see below).

### What the core sees (mc_top `PIPEFEED` register and feed gate)

The buffer outputs do not go to the core directly. mc_top adds a register stage
(`PIPEFEED = 1`) and a gate:

`rtl/mc_top.v:400-414`
```verilog
    generate
        if (PIPEFEED) begin : g_pipefeed
            reg [NC*DW-1:0] fd_q;
            reg [NC-1:0]    fv_q;
            always @(posedge Clk) begin
                fd_q <= buf_data;
                if (Reset) fv_q <= {NC{1'b0}}; else fv_q <= buf_valid & ~InputDataReceived_v;
            end
            assign buf_data_c  = fd_q;
            assign buf_valid_c = fv_q;
        end else begin : g_nopipefeed
            assign buf_data_c  = buf_data;
            assign buf_valid_c = buf_valid;
        end
    endgenerate
```

`rtl/mc_top.v:429`
```verilog
    assign InputDataReady_v = buf_valid_c & ~(result_queued | finish_q);
```

* `fd_q` (the core's `InputData`) is `rd_data` one clock late. `fv_q` is `rd_valid` one
  clock late, **cleared** in the cycle after the core's `InputDataReceived`. Without the
  clear, the core would see the chunk it just took as still valid for one more clock.
* `InputDataReady` is `fv_q`, except while the core's previous result is still waiting in
  [mc_result](mc_result.md) (`result_queued`). `finish_q` is 0 because `PIPEFIN = 0`.

The core takes chunks in two places. Both use the same handshake: the core loads
`InputData` in a cycle where it sees `InputDataReady` = 1, and raises `InputDataReceived` (=
`rd_en`) in the next cycle.

* E-RMI part, `ReadChunkHandling.v`: state `4'b0001` loads the first chunk of a read
  (`Load`, `ReadChunkHandling.v:397-411`). State `4'b0010` raises `InputDataReceived`
  (`ReadChunkHandling.v:412-417`). States `4'b0101` / `4'b0110` do the same for later chunks.
* Prefetching part, `PredictionBlock.v` (two copies, L and H, in `Prediction.v`): state
  `4'b0100` / `4'b0110` loads a chunk (`LoadI`). State `4'b0101` raises
  `InputDataReceived`, and on the last compared chunk raises `Finish` in the **same** cycle
  (`PredictionBlock.v:228-259`).

The core's `InputDataReceived` is the OR of the two (`LISA.v:252`). So a core takes at most
one chunk every three clocks: load, acknowledge, then one clock with `fv_q` = 0.

After a read ends, `ReadChunkHandling` goes back to state `4'b0001` (not `4'b0000`) and
waits for `InputDataReady`. That is why the core needs `Start` only once (see
[mc_start](mc_start.md)).

## Timing example

Fig. 25 shows two windows of the reported simulation (ISim, `tb_fgema`, NC = 4, L = 1024,
49 chunks per read). All values except the rows marked `*` were read from a VCD of that run.
Rows marked `*` are internal registers whose value follows from the RTL and the simulated
ports. Cycle numbers are the testbench counter `ccc` (README, "How the cycle count is
measured").

![Fig. 25. Read buffer, write scheduler and core handshakes, cycle by cycle](fig25_buffer_handshake.png)

**(a) First read into buffer 0, core 0 takes chunk 0** (Fig. 25a). The feed writes buffer 0
in every cycle from 6 to 54 (49 chunks).

| cycle | inputs | internal state (buffer 0) | outputs / core 0 |
|---|---|---|---|
| 53 | `wr_en`=1 | `cnt0`=47, `ws`=0 | `wr_ready`=1, `ready`=0 |
| 54 | `wr_en`=1 (chunk 48) | `cnt0`=48 = `need`−1 | `wr_last`=1, so mc_sched advances |
| 55 | `wr_en`=0 (sched now selects buffer 1) | `cnt0`=49 = `need`, `ws`=1, `rs`=0, `rp`=0 | `ready`=1, `rd_valid`=1; `fv_q`=0 |
| 56 | – | – | `fv_q`=1 (`InputDataReady`=1); mc_start's `start[0]`=1; core 0 in `0000` |
| 57 | – | – | core 0 in `0001`, sees `InputDataReady`: `Load` (chunk 0 from `fd_q`) |
| 58 | `rd_en`=1 | `rp` 0 → 1 at the end of the cycle | core 0 in `0010`: `InputDataReceived`=1 |
| 59 | – | `rp`=1 | `fv_q`=0 (cleared by the acknowledge); core 0 in `0011` |
| 60 | – | – | `fv_q`=1 again, `fd_q` = chunk 1 |

**(b) Release and hand-over in buffer 1** (Fig. 25b). Buffer 1 holds read 1 in slot 0
(filled in cycles 55-103) and read 5 in slot 1 (cycles 251-299). Both slots are complete,
so `wr_ready[1]` = 0 and the scheduler is idle.

| cycle | inputs | internal state (buffer 1) | outputs / core 1 |
|---|---|---|---|
| 435 | `release_read`=1 and `rd_en`=1 (prefetch end: `Finish` and `InputDataReceived` together) | `rs`=0, `ws`=0, `cnt0`=`cnt1`=49 | `rd_id`=1, `wr_ready`=0 |
| 436 | – | `cnt0`=0, `rp`=0, `rs`=1 | `rd_id`=5, `rd_valid`=1, `wr_ready`=1; `fv_q`=0; `result_queued[1]`=1; mc_sched selects buffer 1 (`fill_ready`=1) |
| 437 | `wr_en`=1 | `cnt0`=1 (refill of slot 0 started at 436) | `fv_q`=1, `InputDataReady`=1; core 1 in `0001`: `Load` chunk 0 of read 5 |
| 438 | `rd_en`=1 | `rp` 0 → 1 | core 1 in `0010` |
| 484 | `wr_en`=1 (last chunk) | `cnt0` 48 → 49 | `wr_last`=1 |

From `Finish` (435) to the first chunk of the next read in the core (`Load` at 437) takes two
clocks. The next read was already complete in the other slot.

**Corner cases** (from the code):

* *Both slots full*: `wr_ready` = 0; the scheduler skips the buffer. In the reported run all
  four buffers are full from cycle 398 until the first release at 435 (Fig. 25b).
* *Release with no complete read* (`ws == rs`, partial slot): the slot is cleared, `rs` stays,
  and a write in the same cycle is dropped. This did not happen in the reported run.
* *Release while the other slot is still being filled*: `rs` flips to a slot that is not
  complete yet. Then `ready` = `rd_valid` = 0 until its last chunk arrives, and the core waits
  in `0001`.
* *rd_en after the last chunk*: `rp` stays at `need` and `rd_valid` stays 0.
* *Bad length*: with `chunks` = 0 or > 200 the buffer latches `cfg_error`, takes no write,
  and the simulation stops with `FATAL mc_buffer: ...` (below).

### Measured in the reported run

From a VCD of the whole run (49,614 cycles, the same `ALL PASS` and `check_results.py`
PASS as in the README):

* 24,500 chunks written (500 reads × 49), the last one in cycle 49,046.
* All 500 releases came from the prefetching path, with `InputDataReceived` in the same
  cycle as `Finish`. So in this run `fv_q` was always 0 in the cycle after `Finish`.
* No release ever met a partial slot, and no release fell on a cycle in which the same
  buffer was written.
* Every release except the last four found the next read already complete in the other
  slot. The last four are the last read of each core: no next read exists.
* Per read, a core acknowledged 18 to 49 chunks (mean 48.7) before `Finish`. The remaining
  chunks are dropped by the release.

## Behaviour in this build

* **Active:** two-slot storage, write/read/release control, the read number, the one-time
  length check.
* **Identity logic:** the `FEEDW > 1` row/lane logic (`FEEDW = 1`).
* **Unused output:** `done` (`buf_done` is read by nothing in mc_top).
* **`cfg_error`** reaches the package pin `config_error`. **`cfg_error_code`** reaches
  mc_top's `config_error_code`, which mc_pins leaves unconnected (see [mc_pins.md](mc_pins.md)).
* **Simulation-only check** (`mc_buffer.v:216-233`, inside `synthesis translate_off`): if a
  bad length is accepted and the plusarg `+mcgema_allow_bad_cfg` is not given, the buffer
  prints `FATAL mc_buffer: chunks=<n> rejected, code <c> (DEPTH=200)` and calls `$finish`.
* **Size and number of slots do not limit this run** (measured 2026-11-28, ISim, `tb_fgema`,
  NC = 4, L = 1024, 500 reads, every read equal to GEMA):
  * `BUFDEPTH` = 255 instead of 200 gives the same 49,614 clocks. `DEPTH` only sets the longest
    read a slot can take; L = 1024 has far fewer chunks than 200.
  * A probe counted the clocks each core waits in `ReadChunkHandling` state `4'b0001` with
    `InputDataReady` = 0, i.e. waiting for its buffer: 120, 137, 119 and 149 clocks for cores
    0-3 over the whole run of 49,614 clocks (≤ 0.3 %). So the second slot already hides the feed; a third slot or more memories
    cannot save more than these clocks.
* The comments mention the unit testbenches `tb_mc_buffer` and `tb_mc_buffer_bounds`. As the
  header says (`mc_buffer.v:51-52`), they belong to the MCGEMA project and are **not** in this
  package.

## Resources

From `impl_s3_mc_pins/top_map.mrp`, Section 13 "Utilization by Hierarchy" (seed 3), rows
`mc_pins/core/bufs[0..3].buf_i` (no sub-blocks, so own = total):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM | DSP48E1 |
|---|---|---|---|---|---|---|
| `bufs[0].buf_i` | 159 | 70 | 604 | 424 | 0 | 0 |
| `bufs[1].buf_i` | 158 | 70 | 599 | 424 | 0 | 0 |
| `bufs[2].buf_i` | 154 | 70 | 604 | 424 | 0 | 0 |
| `bufs[3].buf_i` | 167 | 70 | 609 | 424 | 0 | 0 |
| **sum of the 4 buffers** | **638** | **280** | **2,416** | **1,696** | **0** | **0** |

This matches the README line "Read buffers, 4 ×". The LUTs include the LUTRAM (MAP's LUT
column counts all LUTs). Each buffer stores 2 × 200 × 42 = 16,800 bits in 424 LUTRAM LUTs.
The code declares 73 register bits per buffer (`cnt0`, `cnt1`, `rp` 9 each; `ws`, `rs`; `id0`,
`id1` 16 each; `cfg_chunks` 8; `cfg_done`, `cfg_error`, `cfg_error_code` 2). MAP reports 70.
Which three bits synthesis merged or removed was not checked.

## Verification

* **System simulation:** `./sim/run_sim.sh` runs `tb_fgema` (GEMA's testbench adapted to
  mc_top) with 500 reads of 1024 nt. Every chunk of every read passes through these buffers.
  The run prints `ALL PASS (500 results, 49614 clocks)`. `check_results.py` then finds every
  read identical to GEMA (490 mapped with equal Low/High, 10 not mapped). A buffer error, such
  as a wrong chunk, a lost read or a wrong read number, would show up as a mismatch or a
  missing result.
* **Self-check in the RTL:** the simulation-only `FATAL mc_buffer` on an accepted bad length
  (not triggered in the reported run, which uses 49 chunks).
* The bad-length path and the partial-slot release are **not** exercised by the package's
  simulation. No unit testbench for `mc_buffer` is in this package.

## Related

* [mc_top.md](mc_top.md): instantiation, configuration handshake, `PIPEFEED`, feed gate.
* [mc_sched.md](mc_sched.md): chooses which buffer is written (`wr_ready`, `wr_last`).
* [mc_start.md](mc_start.md): uses `ready` to start the cores.
* [mc_result.md](mc_result.md): carries `rd_id` with the result; its `queued` gates the feed.
* [gema_core.md](gema_core.md): the core side of the handshake (`InputDataReady`,
  `InputDataReceived`, `Finish`).
* [mc_pins.md](mc_pins.md): which buffer-related mc_top ports reach package pins.
* [../../README.md](../../README.md): "Configuration" (`BUFDEPTH`, `FEEDW`, `PIPEFEED`),
  "1. Simulation", "Resources".
