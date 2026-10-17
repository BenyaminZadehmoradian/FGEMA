# mc_port — tagged memory port: N requesters share one GEMA memory interface

`mc_port` lets several requesters (GEMA lanes) share one memory interface that was designed for a
single GEMA lane. GEMA's interface is a one-cycle read strobe that carries its address and burst
sideband in the same cycle, answered later by a Ready **without any tag** saying which request it
belongs to. In the configuration built here (`TAGGED = 1`) the port arbitrates the strobes every
cycle (round-robin), latches a strobe that loses and replays it later, sends **one request at a time**
to the memory (`MAXOUT = 1`), keeps an in-order record of who was issued (the "tag FIFO"), and
routes each Ready and data word back to that requester, holding the word until the requester's next
Ready. FGEMA uses it for the IIT interfaces L and H, and twice inside the channel pool for DRAM
channels 1 and 2. See [Fig. 11](fig11_mc_port.png) and the source [rtl/mc_port.v](../../rtl/mc_port.v).

![Fig. 11. Internal structure of the tagged memory port (mc_port)](fig11_mc_port.png)

## Where it sits

Six instances exist in the RTL; **four are active** in this build:

| instance | mc_top line | N | AW / DW | HAS_BURST | serves | drives |
|---|---|---|---|---|---|---|
| `port_ti_l` | `mc_top.v:974-1002` | 4 (= NC) | 24 / 24 | 0 | L lane of every core, transformed index (IIT) reads | IIT interface L (pins `ti_l_*`, "IIT Interface L" in Fig. 1) |
| `port_ti_h` | `mc_top.v:1005-1033` | 4 | 24 / 24 | 0 | H lane of every core, IIT reads | IIT interface H (pins `ti_h_*`, "IIT Interface H" in Fig. 1) |
| `g_pool.pool/chan_a` | `mc_portpool.v:653-667` | 8 (= 2·NC) | 25 / 66 | 1 | both lanes of cores 0-1 | DRAM channel 1 (L) (pins `gen_l_*`, `Burst_L`, `BurstEnd_L`, `FirstWord_L`) |
| `g_pool.pool/chan_b` | `mc_portpool.v:669-684` | 8 | 25 / 66 | 1 | both lanes of cores 2-3 | DRAM channel 2 (H) (pins `gen_h_*`, `Burst_H`, `BurstEnd_H`, `FirstWord_H`) |
| `port_gen_l`, `port_gen_h` | `mc_top.v:907-935`, `943-971` | 4 | 25 / 66 | 1 | - | nothing: with `POOL = 1` their `c_read` and `m_ready` are tied 0 (`mc_top.v:916, 927, 952, 963`) and the pin muxes select the pool (`mc_top.v:1075-1087`); they are absent from the MAP report |

The pool instances are described from the pool's side in [mc_portpool.md](mc_portpool.md). Below,
`port_ti_l` is the example; `port_ti_h` is the same with `_H` / `ti_h_*`. In
[Fig. 1](../fgema_architecture.png) the IIT ports are the two ports to "IIT Interface L" and "IIT Interface H".

`port_ti_l` connections (`rtl/mc_top.v:980-1002`):

| signal in mc_top | port | note |
|---|---|---|
| `own_L3` | `own` | layer-3 token from mc_layer_arb; **ignored** in the tagged branch |
| `TIAddressReg_L_v` [4×24] | `c_addr` | from the cores (`mc_top.v:1637`) |
| `ReadTI_L_v` [4] | `c_read` | from the cores (`mc_top.v:1651`) |
| `{NC{1'b0}}`, `{NC{1'b1}}`, `{NC{1'b0}}` | `c_burst`, `c_bend`, `c_first` | constants (IIT reads have no burst) |
| `TIReady_L_v` -> `TIReady_L_c` (`mc_top.v:1493`) | `c_ready` | to the cores' `TIReady_L` (`mc_top.v:1568`) |
| `TransformedIndex_L_v` -> `TransformedIndex_L_c` (`mc_top.v:1497`) | `c_data` | to the cores (`mc_top.v:1577`) |
| pin `ti_l_addr`, `ti_l_en` | `m_addr`, `m_read` | to IIT interface L |
| `ti_l_burst_unused`, `ti_l_bend_unused`, `ti_l_first_unused` | `m_burst`, `m_bend`, `m_first` | left open |
| pin `ti_l_ready`, `ti_l_data` | `m_ready`, `m_data` | from IIT interface L |
| `ti_l_no_token`, `ti_l_cand`, `ti_l_grant`, `ti_l_ansaddr` | `no_token`, `cand_o`, `grant_o`, `ans_addr` | not read anywhere |
| `ti_l_idle` | `idle` | constant 0; goes into `mem_port_idle` (`mc_top.v:741`) |
| `{NC{1'b1}}`, `{NC{1'b0}}` | `peer_cand`, `peer_grant` | pairing unused |

## Parameters

| parameter | value in this build (IIT / pool) | meaning | where it is set |
|---|---|---|---|
| `N` | 4 / 8 | number of requesters | `NC` (`mc_top.v:974`) / `R = 2*NC` (`mc_portpool.v:653`) |
| `AW` | 24 / 25 | address width | `MIW` / `MIW+1` |
| `DW` | 24 / 66 | data width | `MIW` / `ADW` |
| `PREEMPT` | 1 / 1 | selects the untagged branch `g_preempt` vs `g_plain`; **no effect** when `TAGGED = 1` | mc_top `PREEMPT` / pool constant |
| `HAS_BURST` | 0 / 1 | the stream carries `Burst` / `BurstEnd`; only enables the burst-lock bookkeeping (dead with `LOCK = 0`) | mc_top / pool |
| `QUIET` | 4 | idle interlock of the untagged branch: **no effect** | `PORT_QUIET` |
| `TAGGED` | 1 | builds the tagged branch `g_tagged` (module default 0) | `mc_top.v:40` |
| `MAXOUT` | 1 | requests in flight on the memory (module default 4) | `PORT_MAXOUT`, `mc_top.v:41` |
| `PAIR` | 0 | lane pairing between two ports: **off** | `PAIR` / pool (`XDISPATCH = 0`) |
| `LOCK` | 0 | burst lock: **off** (module default 1) | `PORT_LOCK`, `mc_top.v:56` |
| `RANDFIRST` | 0 | prefer non-burst strobes: **off** | `PORTRANDFIRST` |
| `BENDINJ` | 0 | BurstEnd injection: **not built** (forbidden on the frozen DRAM interface, `mc_port.v:106-108`) | mc_top / pool |
| `GL_CAP`, `GL_SLACK` | 8, 3 | only for `LOCK = 2/3`: **no effect** | module default |
| `BANKAWARE`, `BA_AGE`, `BA_COLW`, `BA_BANKW` | 0, 16, 10, 4 | row-hit tie-break: **not built** | default / pool |
| `GRANTDUP` | 0 | duplicated grant decode: **not built** | default / pool |

Local parameters: `SW`, the width of a requester index, is
`(N<2)?1:(N<4)?2:(N<8)?3:(N<16)?4:5` (`mc_port.v:211`), so `SW = 3` for N = 4 and `SW = 4` for
N = 8; `MAXOUT_EFF = min(MAXOUT, N) = 1` (`mc_port.v:291`).

## Ports

| port | dir | width | connected to (IIT L / pool) | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock; synchronous active-high reset |
| `own` | in | N | `own_L3` / 0 | layer token; ignored when `TAGGED = 1` |
| `c_addr` | in | N×AW | `TIAddressReg_L_v` / `q_addr_a` | address of each requester |
| `c_read` | in | N | `ReadTI_L_v` / `q_read_a` | one-cycle read strobe of each requester |
| `c_burst`, `c_bend`, `c_first` | in | N | constants / `q_burst_a`, `q_bend_a`, 0 | burst sideband of each requester |
| `c_ready` | out | N | `TIReady_L_v` / `a_cready` | Ready to the requester whose answer this is |
| `c_data` | out | N×DW | `TransformedIndex_L_v` / `a_cdata` | each requester's word: live on its Ready, then held |
| `m_addr` | out | AW | `ti_l_addr` / `gen_l_addr` | memory address (held during a transaction) |
| `m_read` | out | 1 | `ti_l_en` / `gen_l_en` | memory read strobe |
| `m_burst`, `m_bend`, `m_first` | out | 1 | open / `Burst_L`, `BurstEnd_L`, `FirstWord_L` | sideband of the strobed request |
| `m_ready`, `m_data` | in | 1, DW | `ti_l_ready`, `ti_l_data` / `gen_l_ready`, `gen_l_data` | memory answer (untagged) |
| `no_token` | out | N | unused | strobes deferred this cycle (diagnostic) |
| `idle` | out | 1 | `ti_l_idle` / unused | constant 0 in the tagged branch |
| `peer_cand`, `peer_grant` | in | N | all 1 / all 0 | pairing inputs, unused (`PAIR = 0`) |
| `cand_o`, `grant_o` | out | N | unused | eligible set / grant (diagnostic; the pool reads `grant_o` only in unbuilt code) |
| `ans_addr` | out | AW | unused / `a_ansaddr` | address of the request being answered (head of the FIFO); the pool's `mine` compare uses it |

## How it works

Everything below is the `g_tagged` generate branch (`rtl/mc_port.v:220-606`).

### 1. Replay latches: `pending`, `issued`, `p_*`

`rtl/mc_port.v:225-226`, `239-241`
```verilog
        reg  [N-1:0]  pending;          // a strobe was latched, not yet answered
        reg  [N-1:0]  issued;           // ... and it has been sent to the memory
        reg  [DW-1:0] hold [0:N-1];
        reg  [AW-1:0] p_addr [0:N-1];
        reg  [N-1:0]  p_burst, p_bend, p_first;
```

Per requester `r`: `pending[r]` = it has a request the port knows about and that is not answered
yet; `issued[r]` = that request has been sent to the memory; `p_addr[r]`, `p_burst[r]`,
`p_bend[r]`, `p_first[r]` = a copy of that request (address and sideband). `pending & ~issued` is a
latched strobe waiting for replay; `pending & issued` is the request in flight.

### 2. Eligibility

`rtl/mc_port.v:253-256`
```verilog
        wire          pop_now  = m_ready && (nout != {(SW+1){1'b0}});
        wire [N-1:0]  freeing  = pop_now ? ({{(N-1){1'b0}}, 1'b1} << fifo[0]) : {N{1'b0}};
        wire [N-1:0]  busy     = pending & ~freeing;
        wire [N-1:0]  want     = (c_read & ~busy) | (pending & ~issued & ~freeing);
```

* `pop_now`: the memory answers this cycle (and something is in flight).
* `freeing`: one-hot of the requester at the head of the FIFO, i.e. the one being answered now.
  That requester counts as free **on this edge**, because GEMA's controller raises its next strobe
  in the same cycle as Ready (Mealy, e.g. state `0100` of `rtl/MemoryController.v:249-285`); refusing
  that strobe would lose it (`mc_port.v:244-252`).
* `busy`: has a request pending that is not being answered now.
* `want`: a live strobe from a requester that is not busy, or a latched strobe not yet sent.

`rtl/mc_port.v:272`, `291-292`, `299-300`
```verilog
        wire [SW:0]   nout_ap = nout - (pop_now ? {{SW{1'b0}}, 1'b1} : {(SW+1){1'b0}});
        localparam integer MAXOUT_EFF = (MAXOUT > N) ? N : MAXOUT;
        wire          room  = (nout_ap < MAXOUT_EFF);
        wire [N-1:0]  xcl   = (PAIR == 3) ? peer_grant : {N{1'b0}};
        wire [N-1:0]  elig  = cand & {N{room}} & ~xcl;
```

`nout` counts requests in flight; `nout_ap` is that count after this edge's answer leaves. With
`MAXOUT = 1`, `room` is true only when nothing is in flight or the one in flight is answered on this
edge, so a new strobe can go out on the answer edge with no gap. `cand = want & blk_mask` and
`blk_mask` is all ones because the lock is off (section 6). `xcl = 0` (`PAIR = 0`). So
`elig = want & room`.

### 3. Round-robin grant

`rtl/mc_port.v:363-373`, `379-381`
```verilog
        reg  [SW-1:0] cur;
        wire [2*N-1:0] dbl = {pool, pool};
        wire [N-1:0]   rot = dbl[cur +: N];
        reg  [SW-1:0] off; reg any; integer kk;
        always @* begin
            any = 1'b0; off = {SW{1'b0}};
            for (kk = N - 1; kk >= 0; kk = kk - 1) if (rot[kk]) begin any = 1'b1; off = kk; end
        end
        wire [SW:0]   sum    = {1'b0, cur} + {1'b0, off};
        wire [SW:0]   wrap   = sum - N[SW:0];
        wire [SW-1:0] choice = (sum >= N) ? wrap[SW-1:0] : sum[SW-1:0];
        wire [N-1:0]  grant = follow ? follow_g
                            : (any ? ({{(N-1){1'b0}}, 1'b1} << choice) : {N{1'b0}});
        wire          fire  = |grant;
```

`pool` equals `elig` here (no pairing, `RANDFIRST = 0`, `BANKAWARE = 0`: `mc_port.v:306-311,349`;
`follow = 0`). The eligible set is rotated by the pointer `cur`, the lowest set bit after the
rotation wins, and `choice` is its requester index. `grant` is one-hot or zero, so at most one
strobe goes to the memory per cycle. After a grant, `cur` moves to the requester after the winner
(`mc_port.v:546`), so ties are served in turn.

### 4. Memory request mux and the held address

`rtl/mc_port.v:446`, `473-475`, `495-499`
```verilog
        wire g_pend = |(grant & busy);
        wire [AW-1:0] head_addr = p_addr[fifo[0]];
        assign ans_addr = head_addr;
        assign m_read  = fire;
        assign m_addr  = fire ? g_addr_sel : head_addr;
        assign m_burst = g_pend ? g_pburst : g_cburst;
        assign m_bend_raw = g_pend ? g_pbend  : g_cbend;
        assign who_oh  = grant;
        assign m_first = g_pend ? g_pfirst : g_cfirst;
```

`g_addr_sel = g_pend ? g_paddr : g_caddr` (`mc_port.v:493`). The granted request goes out with its
**latched** copy if it is a replay (`busy`), otherwise with the **live** inputs; the `mc_mux`
instances `mx_ca`, `mx_pa`, ... (`mc_port.v:454-461`) select by the one-hot `grant` and output 0 when
nothing is granted. Between strobes `m_addr` shows `head_addr`, the address of the request in flight.
This is needed because GEMA's memory model reads `Memory[Address]` only **after** its `#tCAS` wait
(`sim/tb_fgema.v:778,899` and `1047-1048`), not on the strobe edge (`mc_port.v:463-472`).
`m_bend = m_bend_raw` because `BENDINJ = 0` (`mc_port.v:814-816`).

### 5. In-flight tag FIFO, answer routing and word hold

`rtl/mc_port.v:230-231`
```verilog
        reg  [SW-1:0] fifo [0:N-1];
        reg  [SW:0]   nout;             // in flight (<= N: one per core)
```

`rtl/mc_port.v:502-504`
```verilog
        assign c_ready  = head_oh & {N{pop}};
        assign no_token = c_read & ~grant & ~pending;   // deferred this cycle
        assign idle     = 1'b0;                          // no token to rotate
```

`rtl/mc_port.v:515-546`
```verilog
                // answered: the head leaves (FIRST, so a same-edge re-issue by
                // the same core below overrides it), and its word is held
                if (pop) begin
                    pending[head] <= 1'b0; issued[head] <= 1'b0;
                    hold[head]    <= m_data;
                end
                // latch every strobe that was not granted this cycle
                for (i = 0; i < N; i = i + 1) begin
                    // WORK-XDISPATCH-01 (PAIR=3): the other channel took it --
                    // drop a latched, not-yet-issued copy, and latch nothing
                    if (xcl[i] && pending[i] && !issued[i]) pending[i] <= 1'b0;
                    // WORK-GRANTDUP-01: grant_lat == grant (a separate copy when GRANTDUP != 0)
                    if (c_read[i] && !grant_lat[i] && !busy[i] && !xcl[i]) begin
                        pending[i] <= 1'b1; issued[i] <= 1'b0;
                        p_addr[i]  <= c_addr[i*AW +: AW];
                        p_burst[i] <= c_burst[i]; p_bend[i] <= c_bend[i]; p_first[i] <= c_first[i];
                    end
                    if (grant_lat[i]) begin
                        // a live grant is tracked too, so its answer can be attributed
                        pending[i] <= 1'b1; issued[i] <= 1'b1;
                        if (!busy[i]) begin
                            p_addr[i]  <= c_addr[i*AW +: AW];
                            p_burst[i] <= c_burst[i]; p_bend[i] <= c_bend[i]; p_first[i] <= c_first[i];
                        end
                    end
                end
                // the record: shift on pop, append on fire
                if (pop) for (i = 0; i < N - 1; i = i + 1) fifo[i] <= fifo[i+1];
                if (fire) fifo[pop ? nout - 1'b1 : nout] <= choice_f;
                nout <= nout + (fire ? 1'b1 : 1'b0) - (pop ? 1'b1 : 1'b0);
                // fairness: look first at the core after the one just served
                if (fire) cur <= (choice_f == N - 1) ? {SW{1'b0}} : choice_f + 1'b1;
```

`rtl/mc_port.v:819-829`
```verilog
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : lanes
            if (TAGGED != 0) begin : held
                // live on the Ready edge, then the held copy until the next
                assign c_data[g*DW +: DW] = c_ready[g] ? m_data : g_tagged.hold[g];
            end else begin : bcast
                assign c_data[g*DW +: DW] = m_data;
            end
        end
    endgenerate
```

Step by step, on each rising edge:

1. **Answer.** If `pop` (`= pop_now`), the requester at the head of the FIFO (`head = fifo[0]`)
   gets `c_ready` in this cycle (combinational from `m_ready`) and the live `m_data` on `c_data`.
   On the edge, `pending`/`issued` of that requester clear and `hold[head] <= m_data`. From then
   on `c_data[head]` shows `hold[head]` until its next Ready, because GEMA writes the word into a
   BRAM after Ready, and other requesters' answers keep arriving on the shared `m_data`
   (`mc_port.v:232-238`).
2. **Latch.** A live strobe that is not granted and whose requester is not busy is copied into
   `p_*` with `pending = 1`, `issued = 0`. The pop clause comes first in the code, so a requester
   answered on this edge that strobes again on this edge is latched again (the later non-blocking
   assignment wins).
3. **Issue.** The granted requester is marked `pending = issued = 1`; a live grant also stores its
   request in `p_*` (so `head_addr` can hold it on the port).
4. **Record.** On `pop` the FIFO shifts by one; on `fire` the granted index `choice_f` is appended
   at position `nout` (or `nout-1` if the head left on the same edge). `nout` counts up on `fire`,
   down on `pop`. With `MAXOUT = 1`, `nout` is 0 or 1 and only `fifo[0]` matters.

Because the memory answers in order and only one request is in flight, the head of the FIFO is
always the requester the untagged Ready belongs to.

### 6. Burst lock: off (`LOCK = 0`)

`rtl/mc_port.v:282-284`
```verilog
        wire         locked    = (LOCK >= 2) ? hold_live : (LOCK != 0 && blk_v);
        wire [N-1:0] blk_mask  = locked ? blk_oh : {N{1'b1}};
        wire [N-1:0] cand = want & blk_mask;
```

With `LOCK = 0`, `locked = 0` and every requester may strobe on any edge, including in the middle of
another requester's burst. The registers `blk_v`/`blk_id` are still updated for `HAS_BURST = 1`
(`mc_port.v:582-589`) but nothing reads them, so they have no effect (and for the IIT ports,
`HAS_BURST = 0`, that code is not built). The comment at `mc_port.v:72-74` gives the reason it is
safe: every strobe carries its own address and each requester holds its own word; the lock only
shaped the timing of the model's `BurstCounter`. The same comment notes that mc_top overrides the
module default `LOCK = 1` with `PORT_LOCK = 0` in this build (`mc_port.v:75`).

### 7. How GEMA's memory protocol is preserved

GEMA's protocol, as its MemoryController drives it and its testbench memory model answers it
(`rtl/MemoryController.v:191-320`, `sim/tb_fgema.v:766-903` for channel 1, `1044-1060` for the
IIT interfaces):

* **One strobe per word.** A single read is one strobe with `Burst = 0`, `BurstEnd = 1`; a burst is
  one strobe per word (first word `Burst = 0`, then `Burst = 1`), each waiting for its own Ready;
  `BurstEnd` marks the end of a group of 8 (`BL8_L`). The port sends at most one strobe per cycle
  (`grant` one-hot) and each strobe carries its own address and sideband in the same cycle, taken
  from the live inputs or from the replay copy.
* **One Ready per word.** Each word gets exactly one `c_ready`, to the requester that issued it
  (`c_ready = head_oh & pop`).
* **The memory is never strobed while busy.** GEMA's model is a blocking `always` block: during
  `#tCAS` it does not see clock edges, so a strobe in that time would be lost. `MAXOUT = 1` keeps one
  request in flight; the next strobe goes out on the answer edge, when the model is waiting again.
* **Address stable for the whole transaction** (`head_addr`), because the model reads the address
  after `#tCAS`.
* **Data stable after Ready** until the requester's next Ready (`hold`).
* **The Mealy next strobe on the Ready edge is accepted** (`freeing`).
* **Sideband unchanged.** `Burst`, `BurstEnd` go out as the requester drove them (`BENDINJ = 0`).
  `FirstWord` is driven 0 in this build (the pool ties `c_first` to 0). With `LOCK = 0` the words
  of two requesters' bursts may interleave on one channel, and the model keeps one `BurstCounter`
  per channel; that changes only when `#tCAS` is paid, not the data (`mc_port.v:89-94`).

A requester sees exactly GEMA's handshake, only with a variable wait before its Ready.

### 8. The untagged branches (not built)

With `TAGGED = 0` the port is a switch controlled by the layer-3 token `own`: `g_plain`
(`PREEMPT = 0`, `mc_port.v:607-620`) is a pure mux in which a strobe without the token is lost;
`g_preempt` (`PREEMPT = 1`, `mc_port.v:621-754`) latches such a strobe and replays it when the token
comes back, and reports `idle` after `QUIET` silent cycles so the token may move. Neither is built in
FGEMA's configuration; the file header (`mc_port.v:1-35`) describes these modes, and its note
"THIS BUILD" (`mc_port.v:37-41`) says that mc_top builds the tagged branch instead (`TAGGED = 1`,
`MAXOUT = 1`, `LOCK = 0`). The comment on `TAGGED`/`MAXOUT` (`mc_port.v:60-61`) says the same about
the module defaults.

## Timing example

Convention: "edge n" is the n-th rising clock edge; a value for edge n is what is sampled at that
edge. `port_ti_l`, requesters r0 (core 0) and r1 (core 1). Every IIT read waits `tCAS` = 11 ns in
GEMA's model (`sim/tb_fgema.v:1044-1051`), so a strobe taken at edge n is answered at edge n+2.
See [Fig. 41](fig41_mc_port_timing.png).

| edge | inputs | internal state (after the edge) | outputs |
|---|---|---|---|
| 1 | `c_read[0]` (A), `c_read[1]` (B): tie | `cur = 0` -> grant r0 (live); r1 latched: `pending[1] = 1`, `issued[1] = 0`, `p_addr[1] = B`; `fifo[0] = 0`, `nout = 1`, `cur = 1` | `ti_l_en = 1`, `ti_l_addr = A`; `no_token[1] = 1` |
| 2 | - | `want[1] = 1` but `room = 0` (`nout_ap = 1`) | `ti_l_en = 0`, `ti_l_addr = A` (held) |
| 3 | `ti_l_ready = 1`, D(A); `c_read[0]` (A2, assumed sent on its Ready edge) | pop r0: `hold[0] = D(A)`; r1's replay granted (`cur = 1`); r0's A2 latched (`pending[0] = 1`, `issued[0] = 0`); `fifo[0] = 1`, `nout = 1`, `cur = 2` | `c_ready[0] = 1`, `c_data[0] = D(A)`; `ti_l_en = 1`, `ti_l_addr = B` (from `p_addr[1]`); `no_token[0] = 1` |
| 4 | - | - | `ti_l_addr = B` (held), `c_data[0] = hold[0]` |
| 5 | `ti_l_ready = 1`, D(B) | pop r1: `hold[1] = D(B)`; r0's replay granted; `fifo[0] = 0`, `cur = 1` | `c_ready[1] = 1`, `c_data[1] = D(B)`; `ti_l_en = 1`, `ti_l_addr = A2` |
| 7 | `ti_l_ready = 1`, D(A2) | pop r0 | `c_ready[0] = 1`, `c_data[0] = D(A2)` |

![Fig. 41. mc_port: tie, replay latch, in-flight tag FIFO and answer routing](fig41_mc_port_timing.png)

**Corner cases**

* *Back to back from one requester.* A requester whose answer pops on edge n may strobe on edge n
  and, if it wins the grant, is issued on edge n with no idle cycle (`freeing`, `nout_ap`). For DRAM
  channels 1/2 this gives one burst word per cycle (Fig. 42 in [mc_portpool.md](mc_portpool.md)).
* *Tie.* The requester at or after `cur` (cyclically) wins; the others are latched, not lost.
* *FIFO full.* With `MAXOUT = 1` the "FIFO" holds one entry: while a request is in flight no
  other strobe is issued (`room = 0`), they are latched.
* *Empty.* With `nout = 0`, a stray `m_ready` is not popped (`pop_now` needs `nout != 0`) and the
  simulation check below stops the run.
* *Burst words of two requesters.* With `LOCK = 0` they may interleave on the channel.

## Behaviour in this build

* Built: `g_tagged` with `g_noba` (no bank-aware), `g_nogdup`, `g_alo` (no grant duplication),
  `g_nobendinj`, and the `held` data branch.
* Not built: `g_plain`, `g_preempt`, `g_ba`, `g_gdup`, `g_ahi`, `g_bendinj`, the `LOCK >= 2`
  bookkeeping. `follow` (PAIR = 2) and `xcl` (PAIR = 3) are constant 0.
* No effect: `own` input, `PREEMPT`, `QUIET`, `blk_v`/`blk_id` (lock off), `no_token`, `cand_o`,
  `grant_o`, `idle` (constant 0). `idle` of the IIT ports feeds `mem_port_idle` (`mc_top.v:741`),
  so that signal is constant 0 in this build.
* IIT ports: `c_burst = 0`, `c_bend = 1`, `c_first = 0` (constants), `m_burst`, `m_bend`, `m_first`
  open; `ans_addr` unused. Pool ports: `c_first = 0`, so `FirstWord_L/H` = 0.
* Simulation-only checks (`translate_off`, `mc_port.v:593-606`), active in all four ports:

`rtl/mc_port.v:595-605`
```verilog
        always @(posedge Clk) if (!Reset) begin
            for (q = 0; q < N; q = q + 1)
                if (c_read[q] && pending[q] && issued[q] && !freeing[q]) begin
                    $display("FATAL mc_port(tagged): core %0d strobed while its previous request is still in flight -- the GEMA core never does this; the record would misattribute the answer", q);
                    $finish;
                end
            if (m_ready && nout == 0) begin
                $display("FATAL mc_port(tagged): an answer arrived with nothing in flight -- the memory behind this port answered a request that was never issued");
                $finish;
            end
        end
```

## Resources

MAP report of the seed-3 build (`impl_s3_mc_pins/top_map.mrp`, Section 13), totals per instance:

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM/FIFO | DSP48E1 |
|---|---|---|---|---|---|---|
| `core/port_ti_l` | 182 | 205 | 329 | 0 | 0 | 0 |
| `core/port_ti_h` | 201 | 205 | 333 | 0 | 0 | 0 |
| **IIT ports, sum** | **383** | **410** | **662** | 0 | 0 | 0 |
| `core/g_pool.pool/chan_a` | 195 | 386 | 650 | 0 | 0 | 0 |
| `core/g_pool.pool/chan_b` | 264 | 386 | 799 | 0 | 0 | 0 |
| **all four mc_port instances** | **842** | **1,182** | **2,111** | 0 | 0 | 0 |

The IIT sum matches README ("IIT ports, 2 ×"). The two pool ports are also counted in the pool's
total in README ("Channel pool", 645 / 1,256 / 1,828). `port_gen_l` / `port_gen_h` do not appear
(they have no effect and are trimmed).

## Verification

* System simulation `sim/run_sim.sh`: 500 reads of 1024 nt, 49,614 cycles, every read compared with
  GEMA's answer by `sim/check_results.py` (500/500 identical, README section 1). All IIT reads and
  all genome / IP-BWT / CPO reads of the four cores go through these four ports in that run.
* The two `FATAL` checks above run during that simulation and did not fire (the run completes with
  `ALL PASS`).
* Unit benches named in the comments (`tb_mc_port_blocking`, `tb_mc_port_burst2`) and `sim_run.tcl`
  belong to the MCGEMA project and are **not** part of this package, as the header says
  (`mc_port.v:39-41`).

## Related

* [mc_portpool.md](mc_portpool.md) — uses two mc_ports for DRAM channels 1-2
* [mc_mux.md](mc_mux.md) — the one-hot mux used for the request and grant selection
* [gema_core.md](gema_core.md) — the requesters (MemoryController, IIT reads)
* [mc_layer_arb.md](mc_layer_arb.md) — source of `own_L3`, ignored here
* [mc_top.md](mc_top.md), [mc_pins.md](mc_pins.md)
* [README: Memory interface](../../README.md#memory-interface),
  [README: Resources](../../README.md#resources-seed-3-from-top_mapmrp)
