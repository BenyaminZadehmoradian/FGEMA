# mc_portpool — channel pool: both lanes of a core on one DRAM channel, duplicate requests merged

Each GEMA core has two memory lanes, L (low) and H (high), that read the genome / IP-BWT / CPO
data. In GEMA, lane L always uses DRAM channel 1 (L) and lane H always uses DRAM channel 2 (H).
The two lanes of a core very often ask for the **same word in the same cycle** (75.8 % of genome
requests at four cores, 89.4 % at one core, measured in study WORK-LANESHARE-01 and quoted in
the file header, `rtl/mc_portpool.v:56-58`). While the two lanes sit on two different channels
that duplicate cannot be dropped usefully: removing the H copy from channel 2 does not shorten the
queue on channel 1 that the core is waiting for (`rtl/mc_portpool.v:61-65`). `mc_portpool`
therefore puts **both lanes of a core on the same channel** (cores 0-1 on DRAM channel 1, cores
2-3 on DRAM channel 2) and, when the two lanes ask for the same word with the same burst sideband,
sends **one** request and gives the answer to both lanes. The channels themselves, their signals and
their timing are exactly GEMA's (README, "Memory interface"). It is built from two ordinary
[mc_port](mc_port.md) instances, one per channel. See [Fig. 10](fig10_mc_portpool.png) and the source
[rtl/mc_portpool.v](../../rtl/mc_portpool.v).

![Fig. 10. Internal structure of the channel pool (mc_portpool), DRAM channels 1-2](fig10_mc_portpool.png)

## Where it sits

One instance, `g_pool.pool`, in `rtl/mc_top.v:1022-1040` (inside `generate if (POOL)`,
`rtl/mc_top.v:1021`). It is built because the build passes `POOL = 1` (testbench
`sim/tb_fgema.v:21,239`, implementation `impl/build.sh:46`; the mc_top default is 0). In
[Fig. 1](../fgema_architecture.png) it is the channel pool between the GEMA cores and DRAM channels 1-2.

Its requesters are the 4 GEMA cores (`cores[gi].core`, `rtl/mc_top.v:1533`), which drive
`Address_L/H`, `Read_L/H`, `Burst_L/H`, `BurstEnd_L/H` (`rtl/mc_top.v:1612-1627`) and receive
`Ready_L/H`, `MemData_L/H` (`rtl/mc_top.v:1543-1553`). With `PIPEANS = 0` the answer buses go
straight to the cores (`rtl/mc_top.v:1468-1473`). On the other side it drives the mc_top memory
pins of DRAM channels 1 and 2, which `impl/mc_pins.v` wires straight to package pins and the
testbench connects to GEMA's unchanged memory model.

| signal in mc_top | port | note |
|---|---|---|
| `Address_L_v` [4×25] | `l_addr` | from the cores |
| `Read_L_v` [4] | `l_read` | |
| `Burst_L_v` [4] | `l_burst` | |
| `BurstEnd_L_v` [4] | `l_bend` | |
| `pool_l_ready` -> `Ready_L_v` (`mc_top.v:1052`) | `l_ready` | to the cores |
| `pool_l_data` -> `MemData_L_v` (`mc_top.v:1053`) | `l_data` | |
| `Address_H_v`, `Read_H_v`, `Burst_H_v`, `BurstEnd_H_v` | `h_addr`, `h_read`, `h_burst`, `h_bend` | from the cores |
| `pool_h_ready` -> `Ready_H_v` (`mc_top.v:1096`) | `h_ready` | to the cores (`LANEMERGE = 0` branch) |
| `pool_h_data` -> `MemData_H_v` (`mc_top.v:1097`) | `h_data` | |
| `pool_a_addr/read/burst/bend/first` -> `gen_l_addr`, `gen_l_en`, `Burst_L`, `BurstEnd_L`, `FirstWord_L` (`mc_top.v:1055-1059`) | `a_addr`, `a_read`, `a_burst`, `a_bend`, `a_first` | DRAM channel 1 (L) pins |
| `gen_l_ready`, `gen_l_data` | `a_ready`, `a_data` | from DRAM channel 1 |
| `pool_b_*` -> `gen_h_addr`, `gen_h_en`, `Burst_H`, `BurstEnd_H`, `FirstWord_H` (`mc_top.v:1060-1064`) | `b_addr`, `b_read`, `b_burst`, `b_bend`, `b_first` | DRAM channel 2 (H) pins |
| `gen_h_ready`, `gen_h_data` | `b_ready`, `b_data` | from DRAM channel 2 |
| `pool_hit` | `merged_o` | not read anywhere in mc_top |

With `POOL = 1` the two genome ports `port_gen_l` / `port_gen_h` (`rtl/mc_top.v:884`, `943`) are still
in the RTL, but their `c_read` and `m_ready` are tied to 0 (`rtl/mc_top.v:893,916,941,952`) and the
pin muxes above select the pool, so they have no effect; they do not appear in the MAP report.
The IIT interfaces L and H ("IIT Interface L/H" in Fig. 1) do not go through the pool; they use
their own [mc_port](mc_port.md) instances.

## Parameters

| parameter | value in this build | meaning | where it is set |
|---|---|---|---|
| `N` | 4 | number of cores | `NC`, `mc_top.v:1022` |
| `AW` | 25 | address width (`MIW+1`; the top bit selects the prediction tables in GEMA's memory model) | `mc_top.v:1022` |
| `DW` | 66 | data width (`ADW`) | `mc_top.v:1022` |
| `QUIET` | 4 | passed to mc_port; only used by the untagged branch, **no effect** (ports are tagged) | `PORT_QUIET` |
| `MAXOUT` | 1 | requests in flight per channel port | `PORT_MAXOUT`, `mc_top.v:41` |
| `LOCK` | 0 | burst lock in the channel ports: **off** | `PORT_LOCK`, `mc_top.v:56` |
| `MERGE` | 2 | 0 = never merge, 1 = only stand-alone single-word reads, 2 = burst words too | `POOLMERGE`, `mc_top.v:45` (module default 1) |
| `ANSCHK` | 1 | 1 = the merged answer is recognised by comparing the answered address with the held one | `POOLANSCHK`, `mc_top.v:46` |
| `RANDFIRST` | 0 | passed to mc_port, **off** | `PORTRANDFIRST` |
| `REQREG` | 0 | register stage on all request inputs: **not built** | `POOLREG` |
| `BENDINJ` | 0 | BurstEnd injection in mc_port: **not built** (forbidden on the frozen DRAM interface, `mc_port.v:106-108`) | `BENDINJ` |
| `XDISPATCH` | 0 | cross-channel dispatch (any channel serves any core): **not built**; static split is used | `(POOL >= 2) ? POOL - 1 : 0`, `mc_top.v:1025` |
| `LOOKAHEAD` | 1 | an un-merged H request is offered to the channel port from a register, one cycle after its strobe | `POOLLOOKAHEAD`, `mc_top.v:48` |
| `BANKAWARE` | 0 | row-hit tie-break in mc_port: **not built** | `BANKAWARE` |
| `BUBPROBE` | 0 | simulation-only event trace: **not built** | module default |
| `HOLDFIX` | 1 | how the H lane's data word is held after a merge (see below) | `POOLHOLDFIX`, `mc_top.v:49` |
| `GRANTDUP` | 0 | duplicated grant decode in mc_port: **not built** | `POOLGRANTDUP` |

Local parameters: `R = 2*N = 8` requesters per channel port (`mc_portpool.v:275`); per core `g`:
`RL = 2g`, `RH = 2g+1`, `SPLIT = (N+1)/2 = 2`, `ONA = (g < SPLIT)` (`mc_portpool.v:338-339,345-346`);
`CHK = 1` (`mc_portpool.v:445`).

## Ports

| port | dir | width | connected to | meaning |
|---|---|---|---|---|
| `Clk`, `Reset` | in | 1 | `Clk`, `Reset` | clock, asynchronous active-high reset of the pool registers (the mc_port registers reset synchronously) |
| `l_addr` | in | N×AW = 100 | `Address_L_v` | L-lane address of every core |
| `l_read` | in | N | `Read_L_v` | L-lane one-cycle read strobe |
| `l_burst`, `l_bend` | in | N | `Burst_L_v`, `BurstEnd_L_v` | L-lane burst sideband (GEMA's `Burst_L`, `BurstEnd_L`) |
| `l_ready` | out | N | `Ready_L_v` | L-lane Ready (one cycle per answered word) |
| `l_data` | out | N×DW = 264 | `MemData_L_v` | L-lane word, live on Ready and held until the next Ready |
| `h_addr`, `h_read`, `h_burst`, `h_bend` | in | 100, 4, 4, 4 | `Address_H_v`, `Read_H_v`, `Burst_H_v`, `BurstEnd_H_v` | same for the H lane |
| `h_ready`, `h_data` | out | 4, 264 | `Ready_H_v`, `MemData_H_v` | same for the H lane |
| `a_addr` | out | AW = 25 | pin `gen_l_addr` | DRAM channel 1 (L) address |
| `a_read` | out | 1 | pin `gen_l_en` | channel 1 read strobe |
| `a_burst`, `a_bend` | out | 1 | pins `Burst_L`, `BurstEnd_L` | channel 1 burst sideband |
| `a_first` | out | 1 | pin `FirstWord_L` | always 0 (`c_first` tied 0, `mc_portpool.v:659`) |
| `a_ready`, `a_data` | in | 1, 66 | pins `gen_l_ready`, `gen_l_data` | channel 1 answer |
| `b_*` | | | pins `gen_h_*`, `Burst_H`, `BurstEnd_H`, `FirstWord_H` | same for DRAM channel 2 (H) |
| `merged_o` | out | N | `pool_hit` (unused) | 1 in the cycle a merged answer is delivered (`mine`) |

## How it works

The pool has three parts (Fig. 10): one **lane-pair unit** per core (merge compare, merge record,
H request register, answer match, H word hold, H ready/data mux), a **requester map** that decides
which channel port sees which lane, and the two channel ports `chan_a` and `chan_b`.

### 1. Requester mapping and channel split

Each channel port is an `mc_port` with `R = 8` requesters. Core `g` owns requester `RL = 2g` (its L
lane) and `RH = 2g+1` (its H lane) in **both** ports:

`rtl/mc_portpool.v:338-339`
```verilog
            localparam integer RL = 2*g;      // low lane requester
            localparam integer RH = 2*g + 1;  // high lane requester
```

Which port actually sees them is fixed by `SPLIT`:

`rtl/mc_portpool.v:354-355`
```verilog
            localparam integer SPLIT = (N + 1) / 2;
            localparam integer ONA   = (g < SPLIT) ? 1 : 0;
```

`rtl/mc_portpool.v:570-573`
```verilog
                assign q_read_a[RL] = ONA ? il_read[g] : 1'b0;
                assign q_read_b[RL] = ONA ? 1'b0 : il_read[g];
                assign q_read_a[RH] = ONA ? h_req : 1'b0;
                assign q_read_b[RH] = ONA ? 1'b0 : h_req;
```

With `N = 4`, `SPLIT = 2`: cores 0 and 1 (requesters 0-3) strobe only `chan_a` = DRAM channel 1 (L),
cores 2 and 3 (requesters 4-7) strobe only `chan_b` = DRAM channel 2 (H). Each channel therefore
carries both lanes of two cores. The other four requester slots of each port never strobe.
Address and sideband go to both ports (`mc_portpool.v:574-581`); only the strobe selects the port.
The file header (`mc_portpool.v:69-74`) and the comment in mc_top (`mc_top.v:1013-1019`) say the
same: two contiguous halves (`SPLIT = (N+1)/2`), not even/odd, as README says (cores 0-1 on
channel 1, cores 2-3 on channel 2).

### 2. The merge condition

`rtl/mc_portpool.v:382-387`
```verilog
            wire same = (MERGE != 0)
                     && il_read[g] && ih_read[g]
                     && (il_addr[g*AW +: AW] == ih_addr[g*AW +: AW])
                     && (il_burst[g] == ih_burst[g])
                     && (il_bend[g]  == ih_bend[g])
                     && ((MERGE > 1) || (!il_burst[g] && il_bend[g]));
```

A pair is merged when both lanes of core `g` strobe in the **same cycle**, with the **same 25-bit
address** and the **same `Burst` and `BurstEnd` bits**. With `MERGE = 2` burst words qualify too
(the last term is true). `il_*`/`ih_*` are the inputs themselves, because `REQREG = 0`
(`mc_portpool.v:327-332`). Merging burst words is legal because GEMA's MemoryController issues one
strobe **per word** and waits for one Ready per word (states `0001`, `0011`, `0100` of
`rtl/MemoryController.v:213-290`), so a burst is a sequence of ordinary word requests; if every word
of a burst is merged the H lane simply never appears on the channel (`mc_portpool.v:361-372`).
Merged words still go to the memory with their own address, `Burst` and `BurstEnd`, from the L lane.

There is no "was the L strobe granted?" term: a strobe that is not granted is latched and replayed
by the tagged port, never dropped (`mc_portpool.v:390-404`). `take = same` (`mc_portpool.v:404`).

### 3. Merge record: `pend`, `hold`

`rtl/mc_portpool.v:458-459`
```verilog
            wire accept = take && (!pend[g] || mine);
            wire h_offer = ih_read[g] && !(accept || (pend[g] && !mine));
```

* `pend[g]` (1 bit per core) = "the H lane of core g is waiting for a word that was merged into the
  L lane's request".
* `hold[g]` (25 bits) = the address of that merged request.
* `accept` = start a new merge. It may fire while a merge is still pending **if that merge completes
  on this edge** (`mine`). This matters because the two lanes run in lockstep and GEMA's
  MemoryController raises the next strobe in the same cycle as the previous Ready (state `0100`,
  `rtl/MemoryController.v:249-285`); without the `|| mine` term the new H strobe was suppressed
  without being recorded and the design deadlocked (`mc_portpool.v:448-457`).
* `h_offer` = the H request must go to the channel itself: the H lane strobes and its word is not
  being fetched for it by the L lane. The `pend && !mine` term never blocks a real strobe, because a
  GEMA lane does not strobe again before its Ready.

`rtl/mc_portpool.v:631-649`
```verilog
            always @(posedge Clk, posedge Reset) begin
                if (Reset) begin
                    pend[g]   <= 1'b0;
                    hold[g]   <= {AW{1'b0}};
                    mvalid[g] <= 1'b0;
                    mhold[g]  <= {DW{1'b0}};
                end else begin
                    if (accept) begin
                        pend[g] <= 1'b1;
                        hold[g] <= il_addr[g*AW +: AW];
                    end else if (mine)
                        pend[g] <= 1'b0;
                    if (mine) begin
                        mhold[g]  <= l_data_g;
                        mvalid[g] <= 1'b1;
                    end else if (h_ready_g)
                        mvalid[g] <= 1'b0;
                end
            end
```

### 4. The H request register (`LOOKAHEAD = 1`)

`rtl/mc_portpool.v:469-483`
```verilog
                reg          hq_v, hq_burst, hq_bend;
                reg [AW-1:0] hq_addr;
                always @(posedge Clk, posedge Reset) begin
                    if (Reset) begin
                        hq_v <= 1'b0; hq_burst <= 1'b0; hq_bend <= 1'b0; hq_addr <= {AW{1'b0}};
                    end else begin
                        hq_v <= h_offer;
                        if (ih_read[g]) begin
                            hq_addr  <= ih_addr[g*AW +: AW];
                            hq_burst <= ih_burst[g];
                            hq_bend  <= ih_bend[g];
                        end
                    end
                end
                assign h_req = hq_v; assign h_qaddr = hq_addr;
```

An H request that is **not** merged reaches the channel port one cycle after its strobe, from
`hq_v`/`hq_addr`/`hq_burst`/`hq_bend`. The address compare above then only loads registers and is no
longer on the path into the port's grant and `m_addr` mux (timing; `mc_portpool.v:204-216`). The L
lane always goes to the port on its own strobe edge. Merged pairs cost no extra cycle. If the H
lane strobes in the same cycle as its own L lane (the usual case), the extra cycle is usually
hidden, because with `MAXOUT = 1` the channel cannot take the H request before the L answer anyway
(Fig. 40 b).

The L-lane strobe therefore still runs, in the clock it is raised, into the channel port's
candidate and grant logic. In this package's seed-3 build (`RELFIN = 1`) that is the worst path of
the design: core 3's read chunk → layer 3's `MemRangeDet_L3` compare → `MemBurstReadEn_L` / `ReadL`
(GEMA's own core logic) → `Read_L_v[3]` → `chan_b` candidate / round-robin grant (`grant_o`,
fanout 56) → clock enable of `chan_b` `g_tagged.p_addr_104`; 9.960 ns, 18 logic levels, 84.2 %
wiring, slack 0.000 ns (`impl_s3_mc_pins/top.twr:38-120`; README, "Critical path (seed 3)"). It is
the pool's share of the general problem: a shared structure at the end of a one-clock core path.
Registering the L strobe as well would delay every L request by one cycle.

### 5. How the H lane gets the merged word: `mine`, H Ready/Data mux, word hold

`rtl/mc_portpool.v:445-446`
```verilog
            localparam integer CHK = (ANSCHK != 0 || MAXOUT != 1) ? 1 : 0;
            wire mine = pend[g] && l_ready_g && (!CHK || (ansaddr == hold[g]));
```

`mine` = "the answer delivered to the L lane now is the merged one": a merge is pending, the L lane
gets its Ready, and the address the port is answering (`ans_addr` = the head of the port's in-flight
FIFO, see [mc_port](mc_port.md)) equals `hold[g]`. `l_ready_g`, `l_data_g`, `h_ready_g`, `h_data_g`,
`ansaddr` are the lane's port outputs of the core's channel (`ONA ? chan_a : chan_b`,
`mc_portpool.v:428-443`).

`rtl/mc_portpool.v:587-601`
```verilog
            assign h_ready[g] = pend[g] ? mine : h_ready_g;
            // the merged word has to be HELD after Ready -- GEMA writes MemData
            // into a BRAM port after the edge, not on it -- but the port's own
            // answer must win in the cycle it lands
            // WORK-HOLDFIX-01: HOLDFIX=1 switches to the merged word only on the
            // edge it lands (mine implies pend), else holds the lane's own last
            wire [DW-1:0] h_data_fnd =
                  pend[g]                     ? l_data_g
                : (mvalid[g] && !h_ready_g)   ? mhold[g]
                                              : h_data_g;
            wire [DW-1:0] h_data_fix =
                  mine                        ? l_data_g
                : (mvalid[g] && !h_ready_g)   ? mhold[g]
                                              : h_data_g;
            assign h_data[g*DW +: DW] = (HOLDFIX != 0) ? h_data_fix : h_data_fnd;
```

* **H Ready.** While a merge is pending, the H lane's Ready is `mine`, so both lanes see Ready in
  the same cycle. Otherwise it is the port's own Ready for requester `RH`.
* **H data, `HOLDFIX = 1` (built).** On the `mine` edge the H lane sees the L lane's live word. After
  that it sees `mhold[g]` (the merged word, captured on `mine`, valid while `mvalid[g]`) until the
  H lane's next own Ready, which clears `mvalid`. If its last answer was its own, it sees the port's
  held word for `RH`. GEMA writes `MemData` into a BRAM **after** the Ready edge, so the word must
  stay stable until the next Ready.
* `h_data_fnd` (`HOLDFIX = 0`) is in the RTL but not selected.
* `merged_o[g] = mine` (`mc_portpool.v:602`).

### 6. The two channel ports

`rtl/mc_portpool.v:653-667` (`chan_b` is the same at `:660-675`)
```verilog
    mc_port #(.N(R), .AW(AW), .DW(DW), .PREEMPT(1), .HAS_BURST(1), .QUIET(QUIET),
              .TAGGED(1), .MAXOUT(MAXOUT), .LOCK(LOCK), .RANDFIRST(RANDFIRST),
              .BENDINJ(BENDINJ), .PAIR((XDISPATCH != 0) ? 3 : 0), .BANKAWARE(BANKAWARE),
              .GRANTDUP(GRANTDUP)) chan_a (
        .Clk(Clk), .Reset(Reset), .own({R{1'b0}}),
        .c_addr(q_addr_a), .c_read(q_read_a), .c_burst(q_burst_a), .c_bend(q_bend_a),
        .c_first({R{1'b0}}),
        .c_ready(a_cready), .c_data(a_cdata),
        .m_addr(a_addr), .m_read(a_read), .m_burst(a_burst), .m_bend(a_bend), .m_first(a_first),
        .m_ready(a_ready), .m_data(a_data),
        .no_token(a_nt), .idle(a_idle),
        // WORK-XDISPATCH-01: chan_a leads and only avoids what chan_b owns
        .peer_cand({R{1'b1}}), .peer_grant((XDISPATCH != 0) ? own_b : {R{1'b0}}),
        .cand_o(a_cand), .grant_o(a_grant),
        .ans_addr(a_ansaddr));
```

Tagged, 8 requesters, `MAXOUT = 1`, `LOCK = 0`, `PAIR = 0`. Each port arbitrates the strobes of its
four live requesters round-robin, keeps exactly one request in flight on its channel, holds the
address for the whole transaction, routes the untagged Ready back to the requester at the head of
its in-flight FIFO and holds each requester's last word. See [mc_port.md](mc_port.md).
`c_first` is tied 0, so `FirstWord_L/H` are always 0 (the code comment says GEMA leaves `FirstWord`
undriven, `mc_portpool.v:283`; GEMA's testbench does not read it, `sim/tb_fgema.v:135-136,770-773`).

### 7. Cost when L and H differ

When the two lanes ask for different words, both requests now queue on the same channel and are
served one after the other (one in flight, `MAXOUT = 1`). In Fig. 40 b the H answer arrives two
cycles after the L answer, where two separate channels would have answered both at once. The file
header states this trade-off: 24 % of pairs at four cores are serialised, 76 % are saved
(`mc_portpool.v:87-92`). Two cores also share one channel, so their bursts can interleave on the
channel's single `BurstCounter` in GEMA's memory model (`LOCK = 0`); this changes only when `#tCAS`
is paid, never the data, because the model returns `Memory[Address]` on every path
(`sim/tb_fgema.v:766-786,899-900`; `rtl/mc_port.v:89-94`).

## Timing example

Convention: "edge n" is the n-th rising clock edge; a value listed for edge n is what the flops
and GEMA's memory model sample at that edge. GEMA's memory model (`sim/tb_fgema.v:766-786`) takes a
strobe at edge n; a random read (`Burst = 0`) waits `tCAS` = 11 ns, then reads `Memory[Address]` and
raises Ready, which is seen at edge n+2; a burst word without `tCAS` is answered at edge n+1.

**(a) Merged pair, random read** (core 0 on channel 1, nothing else on the channel), [Fig. 40](fig40_pool_merge_timing.png) a:

| edge | inputs | internal state (after the edge) | outputs |
|---|---|---|---|
| 1 | `l_read = h_read = 1`, both address X, `Burst = 0`, `BurstEnd = 1` | `same = accept = 1`, `h_offer = 0`; chan_a grants RL = 0; -> `pend = 1`, `hold = X`, chan_a `nout = 1` | `gen_l_en = 1`, `gen_l_addr = X` |
| 2 | - | memory model in `#tCAS` | `gen_l_en = 0`, `gen_l_addr = X` (held) |
| 3 | `gen_l_ready = 1`, `gen_l_data = D(X)` | chan_a pops RL; `mine = 1` -> `pend = 0`, `mhold = D(X)`, `mvalid = 1` | `l_ready = h_ready = 1`, `l_data = h_data = D(X)`, `merged_o[0] = 1` |
| 4 + | - | - | `l_data` = chan_a's held word, `h_data = mhold` = D(X), until each lane's next Ready |

**(b) Unmerged pair** (L asks X, H asks Y), [Fig. 40](fig40_pool_merge_timing.png) b:

| edge | inputs | internal state (after the edge) | outputs |
|---|---|---|---|
| 1 | `l_read = h_read = 1`, X / Y | `same = 0`, `h_offer = 1`; chan_a grants RL; -> `hq_v = 1`, `hq_addr = Y` | `gen_l_en = 1`, `gen_l_addr = X` |
| 2 | chan_a sees `c_read[RH] = hq_v = 1` | no room (`MAXOUT = 1`) -> latched: `pending[1] = 1`, `issued[1] = 0`, `p_addr[1] = Y` | `gen_l_addr = X` (held) |
| 3 | `gen_l_ready = 1`, D(X) | RL pops; replay of RH granted on the same edge | `l_ready = 1`; `gen_l_en = 1`, `gen_l_addr = Y` |
| 4 | - | - | `gen_l_addr = Y` (held) |
| 5 | `gen_l_ready = 1`, D(Y) | RH pops | `h_ready = 1`, `h_data = D(Y)` |

![Fig. 40. Channel pool: a merged L/H pair vs an unmerged pair on one channel](fig40_pool_merge_timing.png)

**(c) Back-to-back merged burst words**, as GEMA's MemoryController issues them ([Fig. 42](fig42_pool_burst_timing.png)):
A0 (state `0001`, `Burst = 0`) is merged at edge 1 and answered at edge 3. A1 (state `0011`,
`Burst = 1`) comes one cycle later, at edge 4, with `pend = 0`, and is answered at edge 5. From
state `0100` on, each next pair arrives on the previous Ready edge: at edges 5, 6, 7 `mine` and
`accept` are both 1, `pend` stays 1, `hold` takes the new address, and chan_a grants the new L strobe
on the same edge its previous answer pops. Both lanes get one word per cycle with one channel
request per word. (Assumed in the figure: the channel's `BurstCounter` stays below 9, so A1-A4 pay no
`tCAS`.)

![Fig. 42. Channel pool: merged burst words](fig42_pool_burst_timing.png)

**Corner cases**

* *Two cores on one channel.* Cores 0 and 1 share chan_a's four requesters; the port's round-robin
  pointer decides who goes first, and the loser is latched and replayed (see
  [mc_port](mc_port.md), Fig. 41). A core's merged pair counts as one requester (RL).
* *H strobes alone* (L does not strobe in that cycle): `same = 0`, the H request goes out from
  `hq_v` one cycle later (the `LOOKAHEAD` cost).
* *Same address, different sideband* (e.g. one lane `Burst = 1`, the other `Burst = 0`): not
  merged; both requests go to the channel.
* *Merge completes and a non-matching pair arrives on the same edge*: `accept = 0`, `pend` clears
  on `mine`, `h_offer = 1` sends H via `hq_v`.

## Behaviour in this build

* Built: static split (`g_st`), `MERGE = 2`, `LOOKAHEAD = 1` (`g_la`), `HOLDFIX = 1`, `ANSCHK = 1`,
  two tagged mc_ports with `MAXOUT = 1`, `LOCK = 0`.
* Not built (generate branches or constant-folded): `g_reqreg` (`REQREG = 0`), `g_xd` (cross
  dispatch), `g_bub` (trace), the `h_data_fnd` mux choice, the XDISPATCH checks. With
  `XDISPATCH = 0` the registers `srcl_b`/`srch_b` (`mc_portpool.v:416-424`) have no load.
* Constant outputs: `a_first = b_first = 0`.
* Unused in mc_top: `merged_o` (`pool_hit`). Inside the pool, the ports' `no_token`, `idle`,
  `cand_o`, `grant_o` are left on dummy wires (`a_nt`, `a_idle`, `a_cand`, `a_grant`, ...; `a_grant`
  and `b_grant` are read only by the unbuilt `g_xd` / `g_bub` code).
* With MAXOUT = 1 the `ans_addr == hold` compare is always true when `pend & l_ready_g` is true
  (`mc_portpool.v:119-129`); `ANSCHK = 1` keeps it anyway.
* Simulation-only checks: the four `FATAL mc_portpool(xdispatch)` checks (`mc_portpool.v:690-706`)
  are inactive (`XDISPATCH = 0`). The FATAL checks inside both mc_ports are active (see
  [mc_port](mc_port.md)).

## Measured effect (study numbers, not reproduced by this package)

From the MCGEMA study WORK-POOL-01 (L = 1024 nt, 2 % errors, 500 reads, `POOLMERGE = 2`,
per-read PASS), comparing four cores with and without the pool:

* memory requests: **-44.7 %** (also in the file header, `mc_portpool.v:41`);
* cycles at NC = 4: **54,056 -> 45,609**;
* per read length: L = 21: -2.2 %, L = 2100: -26.6 %, L = 4116: -25.8 %.

These runs used the study's own option set, which is not necessarily this package's (this package
was not used to re-run the no-pool case). This package's build, with the pool, gives **49,614**
cycles (README, section 1). The file header marks its own numbers the same way
(`mc_portpool.v:35-39`): they are historical figures from the MCGEMA study, not re-measured in this
package; its cycle row 54,056 -> 46,021 for NC = 4 (`mc_portpool.v:43`) is from a combined run with
other options, and the pool alone gave 45,609. The header lines 17-19 (pool slower than no pool)
are for the first version, `MERGE = 1`, not for this build. The header also states that a burst is
one strobe per word, each with its own Ready, so `MERGE = 2` merges burst words too
(`mc_portpool.v:21-27`), and that the burst lock of mc_port is disabled in this build
(`LOCK = PORT_LOCK = 0`, `mc_portpool.v:99-100`).

## Resources

MAP report of the seed-3 build (`impl_s3_mc_pins/top_map.mrp`, Section 13), instance
`mc_pins/core/g_pool.pool` (totals include both channel ports):

| instance | Slices | Slice Reg | LUTs | LUTRAM | BRAM/FIFO | DSP48E1 |
|---|---|---|---|---|---|---|
| `g_pool.pool` (total) | **645** | **1,256** | **1,828** | 0 | 0 | 0 |
| of which pool's own logic | 186 | 484 | 379 | 0 | 0 | 0 |
| of which `chan_a` | 195 | 386 | 650 | 0 | 0 | 0 |
| of which `chan_b` | 264 | 386 | 799 | 0 | 0 | 0 |

The 484 own registers match the code exactly: per core `pend` 1 + `hold` 25 + `mhold` 66 +
`mvalid` 1 + `hq_v`/`hq_burst`/`hq_bend` 3 + `hq_addr` 25 = 121, × 4 cores = 484.

## Verification

* System simulation `sim/run_sim.sh`: 500 reads of 1024 nt, every read compared with GEMA's
  answer by `sim/check_results.py`; 49,614 cycles, 500/500 identical (README, section 1). The pool
  carries every genome / IP-BWT / CPO access of all four cores in this run.
* The RTL self-checks active in this build are those of the two mc_ports (strobe while in flight,
  answer with nothing in flight; see [mc_port](mc_port.md)).
* The file header mentions a unit bench (6 of 6) and per-read gates at other core counts and read
  lengths; it says itself that these benches belong to the MCGEMA project and are **not** part of
  this package (`mc_portpool.v:5-8`).

## Related

* [mc_port.md](mc_port.md) — the channel ports `chan_a` / `chan_b`
* [gema_core.md](gema_core.md) — the lanes' memory controller (requester side)
* [mc_top.md](mc_top.md), [mc_pins.md](mc_pins.md) — instance and pins
* [README: Configuration, Memory interface](../../README.md#configuration),
  [README: Resources](../../README.md#resources-seed-3-from-top_mapmrp)
