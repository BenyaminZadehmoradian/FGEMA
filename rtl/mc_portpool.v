//==============================================================================
//  STATUS: CORRECT and the largest measured win in the project. POOL=1 in this
//  build (set by sim/tb_fgema.v and impl/build.sh; mc_top's own default is 0).
//
//  Unit bench: 6 of 6 (N = 1, 2, 4, 8, a short N=2, and MERGE=0). The unit
//  benches belong to the MCGEMA project and are not part of this package.
//  Full per-read gate: PASS (semantic and per-read) at every core count and
//  every read length tried, 21 through 6,300 nucleotides.
//
//  WHAT CHANGED SINCE THE FIRST VERSION
//  ------------------------------------
//  The first version merged only STANDALONE single-word reads (MERGE=1) and it
//  was slower than not pooling at all: putting both lanes of a core on one
//  channel serialises all of that core's traffic, and merging 8.2% of the
//  requests cannot pay for it.
//
//      read length 21   : 23,773 cycles vs 21,522   +10.46%
//      read length 1024 : 58,652 cycles vs 54,056    +8.50%
//      read length 4116 : 136,369 cycles vs 132,880  +2.63%
//
//  The reason only 8.2% could be merged was a comment in mc_port saying a burst
//  is one strobe answered by many readies. That comment is WRONG. Reading
//  MemoryController: a burst is one strobe PER WORD, each waiting for its own
//  Ready (states 0001, 0011, 0100), and BurstEnd marks the end of each
//  eight-word group, not the end of the transfer. Burst words are therefore
//  mergeable like any other, which is MERGE=2 -- and 81.6% of the duplicate
//  pairs are inside a burst.
//
//  MERGE=2 needed one more fix before it worked: `accept` must also fire on the
//  edge a merge completes, because the two lanes run in perfect lockstep and
//  the controller is a Mealy machine, so the next pair arrives on the answer
//  edge (see BACK-TO-BACK MERGES below). Without it the design deadlocked at
//  its first read while the unit bench passed.
//
//  MEASURED, at four cores, per-read PASS, against the same design without the
//  pool (L=1024, e=2, 500 reads) -- historical figures, measured in the MCGEMA
//  study, not re-measured in this package. The cycle row is from a combined run
//  with other options; the pool alone gave 45,609 cycles at L1024 NC4
//  (WORK-POOL-01). This package's full configuration gives 49,614.
//
//      requests to memory : -44.7%
//      channel occupancy  : 92.5% -> 72.4%
//      cycles             : 54,056 -> 46,021   -14.9%
//      at eight cores     : 47,019 -> 29,480   -37.3%
//
//  COST: the two channel ports now have R = 2*NC requesters each instead of NC,
//  so their arbitration is twice as wide. At eight cores that costs about 12
//  MHz (87.1 -> 75.2 post-PAR TRCE). ANSCHK=0 is the lever aimed at that.
//
//==============================================================================
//  mc_portpool.v  --  both lanes of a core on ONE channel, so the duplicate
//                     request they make can actually be dropped.
//
//  THE MEASUREMENT THIS COMES FROM
//  -------------------------------
//  A core's low and high lane ask for the SAME word in the SAME cycle for 89.4%
//  of every genome request the design makes at one core, 75.8% at four
//  (WORK-LANESHARE-01). Both channels run ~92.5% busy and carry that word
//  twice.
//
//  Dropping the duplicate was built and measured on its own (mc_lanemerge) and
//  gained nothing: with the low lane nailed to one channel and the high lane to
//  the other, taking a request off the high channel does not shorten the low
//  channel's queue, and the merged high request then waits behind the low
//  channel instead of being served beside it.
//
//  WHAT CHANGES HERE
//  -----------------
//  Which channel a lane uses. Today lane L always uses channel A and lane H
//  always channel B. Here both lanes of a core use the SAME channel, and the
//  cores are split in two CONTIGUOUS halves (SPLIT = (N+1)/2, see below): at
//  NC=4 cores 0-1 on A (DRAM channel 1) and cores 2-3 on B (DRAM channel 2),
//  not even/odd. Now the duplicate really is one
//  request, and the saving lands on the queue the core is actually waiting for.
//
//      per channel today          37,315 requests
//      per channel with this      ~23,200
//
//  WHAT DOES NOT CHANGE
//  --------------------
//  The memory. Still exactly two channels, the same two the reference GEMA has,
//  the same reference blocking block behind each, the same latency, the same
//  per-channel burst counter, not one byte of the model touched. The reference
//  testbench is what says this is allowed: both channels read exactly the same
//  22 arrays, and none of them is private to a lane.
//
//  THE COST, STATED HONESTLY
//  -------------------------
//  When the two lanes want DIFFERENT words -- 24% of the time at four cores --
//  they now queue behind each other on one channel instead of being served side
//  by side. Whether the 76% saving beats the 24% serialisation is a question
//  for measurement, not for argument, which is why the unit bench comes first.
//
//  HOW IT IS BUILT
//  ---------------
//  Not a new arbiter. Two ordinary mc_port instances, each with 2N requesters
//  (requester r = core*2 + lane), each with the in-order record and the
//  single-request-in-flight rule (MAXOUT=1) that nine unit tests already cover
//  (MCGEMA project benches, not in this package). mc_port also has a burst
//  lock, but it is disabled in this build (LOCK = PORT_LOCK = 0).
//  This module only decides which requesters each channel sees, and folds the
//  duplicate pair into one.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_portpool #(
    parameter N       = 4,
    parameter AW      = 25,
    parameter DW      = 66,
    parameter QUIET   = 4,
    parameter MAXOUT  = 1,
    parameter LOCK    = 0,
    parameter MERGE   = 1,       // 0 = keep both lanes' requests separate
    // WORK-POOLPATH-01 / A6: how the merged answer is recognised.
    //
    //   1 = compare the delivered address against the one held (the original)
    //   0 = trust the port's own per-requester Ready
    //
    // Both are correct while MAXOUT is 1, and 1 is what was measured; 0 exists
    // because the comparison is the pool's longest path. `ans_addr` is an
    // R-way, AW-wide multiplexer inside mc_port (R = 2*NC, so sixteen entries
    // at eight cores) whose output is compared per core and then feeds BOTH a
    // GEMA input (h_ready) and a port input (q_read via accept) in the same
    // cycle. Dropping it removes a wide mux and a wide comparator from that
    // path. It is sound only because a MAXOUT=1 requester has exactly one
    // request outstanding: while pend[g] is set, the low lane's in-flight
    // request IS the merged one, so its Ready cannot belong to anything else.
    // With MAXOUT > 1 that no longer holds and the comparison is required,
    // which is why the guard below keeps it whenever MAXOUT != 1.
    parameter ANSCHK  = 1,
    // N1 (WORK-RANDFIRST-01): passed straight down to both channel ports.
    parameter RANDFIRST = 0,
    // WORK-POOLREG-01 (F-N5): 1 = one register stage on the REQUEST side.
    //
    // Measured (post-PAR TRCE, NC=8, POOL=1, ARRAYDUP=1, 14.42 ns, 20 levels):
    // the worst path runs from inside a core (ReadChunkHandling ->
    // PredictionState -> Address_H) straight into this module's l_addr==h_addr
    // compare, then the channel port's grant and its m_addr mux. With REQREG=1
    // every request input (both lanes' address, strobe, Burst, BurstEnd) is
    // registered here first, so the core's logic and the compare/grant sit in
    // different cycles.
    //
    // Why this is protocol-safe: the pool and both ports then see EXACTLY the
    // cores' request streams delayed by one clock -- nothing is dropped,
    // reordered or merged differently, because the strobe travels with its own
    // address and sideband. Answers (Ready/data) are NOT delayed. A core never
    // strobes again before its Ready (it asserts one), so the delayed strobe of
    // its NEXT request always reaches the pool at least one edge after the
    // previous answer popped: the Mealy "next strobe on the answer edge" case
    // that needed `accept` to fire on the merge-completion edge becomes the
    // plain `!pend` case one edge later. Cost: +1 cycle per request, and
    // N*(2*AW+6) flip-flops. 0 = the pool exactly as it was (wires only).
    //
    // MEASURED (L=1024 e=2, per-read PASS; NC=8 POOL=1 ARRAYDUP=1 seed 1):
    // cycles 29,374 -> 32,125 (+9.4%), NC=4 45,784 -> 54,178 (+18.3%);
    // post-PAR 69.33 -> 77.34 MHz (+11.5%), the pool leaves the worst paths.
    // Net run time at NC=8 -2.0%, inside placement noise. Kept OFF.
    parameter REQREG = 0,
    // WORK-BENDINJ-01 (F-N13): passed straight down to both channel ports --
    // BurstEnd injection against the shared per-channel burst counter
    // (0 = off, 1 = every burst word that would pay #tCAS, 2 = only those the
    // requester alone would not have paid). See mc_port.
    parameter BENDINJ = 0,
    // WORK-XDISPATCH-01 (mc_top POOL=2). 0 = the static split above: a core's
    // two requesters are nailed to ONE channel (contiguous halves, SPLIT). 1 =
    // CROSS-CHANNEL DISPATCH: both channel ports see all 2N requesters, and a
    // request goes to whichever channel grants it first. Legal for the same
    // reason the pool is: both harness channels read the same arrays.
    //
    //   * exclusive  -- chan_a arbitrates first; chan_b runs mc_port PAIR=3
    //                   ("exclude") with peer_grant = chan_a's grant this edge
    //                   | the requesters chan_a owns (in flight there). chan_a
    //                   excludes what chan_b owns. A strobe both ports latched
    //                   is CANCELLED in the port that did not win it, so a
    //                   request reaches DRAM exactly once, on exactly one
    //                   channel, with its own address and sideband.
    //   * owned-by   -- own_a / own_b: set on a grant, cleared on its answer.
    //   * affinity   -- once a requester's strobe with BurstEnd=0 is granted
    //                   on a channel, its following Burst=1 words are offered
    //                   ONLY to that channel until a BurstEnd=1 word is granted,
    //                   so a channel's burst counter never sees half a group.
    //                   A Burst=0 strobe starts a new group and may go to
    //                   either. A high lane whose word was folded into the low
    //                   lane's inherits the low lane's channel.
    //   * the L/H fold (MERGE) happens before dispatch, exactly as before.
    //
    // Answers come back on whichever channel served the request; the lane's
    // word is taken from that channel and held from it until the next answer.
    // 0 builds exactly the previous logic (constant-folded).
    //
    // Two dispatch policies (both exclusive, both with affinity):
    //   1 = HOME FIRST, STEAL LATE. Each requester keeps the static split's
    //       channel as its home and its strobe goes there on the strobe edge,
    //       exactly as with 0. Only if home did NOT grant it on that edge is a
    //       copy offered to the other channel, one cycle later (from a pool
    //       register, with its own address/sideband); whichever channel grants
    //       first serves it and the other drops its latched copy.
    //   2 = OPEN. Both channels see every strobe on its edge; chan_a leads.
    //       Measured first (L1024 NC4: 46,648 vs 45,784 cycles, +1.9%): chan_a
    //       grabs nearly everything (91% busy vs 41%) because it always has
    //       room on its pop edge, so bursts pile onto one channel. Kept for
    //       the record.
    parameter XDISPATCH = 0,
    // WORK-LOOKAHEAD-01 (mc_top POOLLOOKAHEAD). The measured NC=8 critical path
    // (WORK-POOLREG-01) ran core -> Address_H -> the l_addr==h_addr compare ->
    // h_offer -> channel grant (fan-out 306) -> m_addr. With 1 the compare no
    // longer feeds the grant: a high-lane request is offered to the channel
    // ports from a pool register ONE cycle after its strobe, and only if it was
    // NOT folded into the low lane's (the fold decision is taken on the strobe
    // edge and only loads registers -- pend/hold on the answer side, hq_v on
    // the request side). The grant is then a function of request-valid bits
    // and the port's registered round-robin pointer only; the only live core
    // address that reaches m_addr is the low lane's. Cost: +1 cycle on every
    // high-lane request that is NOT merged. Merged pairs cost nothing: the low
    // lane goes out on its strobe edge as before. 0 = the pool as it was.
    parameter LOOKAHEAD = 0,
    // WORK-BANKAWARE-01: passed straight down to both channel ports -- a
    // one-deep FR-FCFS row-hit tie-break with an age cap (see mc_port).
    // Arbitration order only; 0 = off.
    parameter BANKAWARE = 0,
    // WORK-BUBBLE-01 / WORK-HOLDFIX-01: a PASSIVE per-lane event trace for
    // simulation (synthesis never sees it). 1 = print one BUB line per core per
    // edge with any lane event. Changes no signal; 0 = nothing printed. (Not the
    // last parameter on purpose: the flow's --top-param fallback can only
    // rewrite a default that is followed by a comma on the same line.)
    parameter BUBPROBE = 0,
    // WORK-HOLDFIX-01 (FORMAL-FND-01). With 0, while a merge is pending the
    // high lane is shown the LOW lane's held word; on the edge an un-merged
    // high-lane answer pops and a new merge is accepted, the high lane's word
    // therefore changes one cycle after its Ready. With 1 the high lane is
    // shown the merged word only on the edge the merged answer lands (`mine`)
    // and otherwise its own last word -- the held merged word (mhold) if its
    // last answer was a merge, the port's held word if it was its own -- until
    // its next Ready. Data path only; no request or Ready changes.
    parameter HOLDFIX = 0,
    // WORK-GRANTDUP-01: passed straight down to both channel ports (see mc_port).
    parameter GRANTDUP = 0
)(
    input                   Clk,
    input                   Reset,

    input       [N*AW-1:0]  l_addr,
    input       [N-1:0]     l_read,
    input       [N-1:0]     l_burst,
    input       [N-1:0]     l_bend,
    output      [N-1:0]     l_ready,
    output      [N*DW-1:0]  l_data,

    input       [N*AW-1:0]  h_addr,
    input       [N-1:0]     h_read,
    input       [N-1:0]     h_burst,
    input       [N-1:0]     h_bend,
    output      [N-1:0]     h_ready,
    output      [N*DW-1:0]  h_data,

    output      [AW-1:0]    a_addr,
    output                  a_read,
    output                  a_burst,
    output                  a_bend,
    output                  a_first,
    input                   a_ready,
    input       [DW-1:0]    a_data,

    output      [AW-1:0]    b_addr,
    output                  b_read,
    output                  b_burst,
    output                  b_bend,
    output                  b_first,
    input                   b_ready,
    input       [DW-1:0]    b_data,

    output      [N-1:0]     merged_o
);

    localparam R = 2*N;          // requesters per channel port

    // ---- the duplicate pair ------------------------------------------------
    // With MERGE=1: standalone single-word reads only; with MERGE=2 (what this
    // build uses, POOLMERGE=2) burst words are merged too -- see `same` below.
    // For MERGE=1, Burst=0 alone is not enough: the first
    // word of a burst also carries Burst=0 and it is the strobe that starts the
    // memory's burst counter. BurstEnd=1 with Burst=0 is a standalone read.
    // (FirstWord cannot be used: GEMA leaves it undriven, so it reads as X.)
    wire [N-1:0] pairable;
    reg  [N-1:0] pend;
    reg  [AW-1:0] hold  [0:N-1];
    reg  [DW-1:0] mhold [0:N-1];
    reg  [N-1:0]  mvalid;

    // ---- per-requester request vectors for the two channels ----------------
    wire [R*AW-1:0] q_addr;
    wire [R-1:0]    q_read_a, q_read_b, q_burst, q_bend;
    // WORK-XDISPATCH-01: what each channel port sees (the late copy of a
    // stolen request carries its own address); equal to q_* otherwise
    wire [R*AW-1:0] q_addr_a, q_addr_b;
    wire [R-1:0]    q_burst_a, q_burst_b, q_bend_a, q_bend_b;
    wire [R-1:0]    a_cready, b_cready;
    wire [R*DW-1:0] a_cdata,  b_cdata;
    wire [R-1:0]    a_nt, b_nt, a_cand, b_cand, a_grant, b_grant;
    wire            a_idle, b_idle;
    wire [AW-1:0]   a_ansaddr, b_ansaddr;
    // WORK-XDISPATCH-01: which requester has a request in flight on which
    // channel (all zero when XDISPATCH=0)
    wire [R-1:0]    own_a, own_b;

    // ---- WORK-POOLREG-01: the request side, optionally registered ---------
    wire [N*AW-1:0] il_addr, ih_addr;
    wire [N-1:0]    il_read, il_burst, il_bend, ih_read, ih_burst, ih_bend;
    generate
        if (REQREG != 0) begin : g_reqreg
            reg [N*AW-1:0] r_l_addr, r_h_addr;
            reg [N-1:0]    r_l_read, r_l_burst, r_l_bend, r_h_read, r_h_burst, r_h_bend;
            always @(posedge Clk, posedge Reset) begin
                if (Reset) begin
                    r_l_addr <= {(N*AW){1'b0}}; r_h_addr <= {(N*AW){1'b0}};
                    r_l_read <= {N{1'b0}}; r_l_burst <= {N{1'b0}}; r_l_bend <= {N{1'b0}};
                    r_h_read <= {N{1'b0}}; r_h_burst <= {N{1'b0}}; r_h_bend <= {N{1'b0}};
                end else begin
                    r_l_addr <= l_addr; r_l_read <= l_read; r_l_burst <= l_burst; r_l_bend <= l_bend;
                    r_h_addr <= h_addr; r_h_read <= h_read; r_h_burst <= h_burst; r_h_bend <= h_bend;
                end
            end
            assign il_addr = r_l_addr; assign il_read = r_l_read;
            assign il_burst = r_l_burst; assign il_bend = r_l_bend;
            assign ih_addr = r_h_addr; assign ih_read = r_h_read;
            assign ih_burst = r_h_burst; assign ih_bend = r_h_bend;
        end else begin : g_noreqreg
            assign il_addr = l_addr; assign il_read = l_read;
            assign il_burst = l_burst; assign il_bend = l_bend;
            assign ih_addr = h_addr; assign ih_read = h_read;
            assign ih_burst = h_burst; assign ih_bend = h_bend;
        end
    endgenerate

    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : core
            localparam integer RL = 2*g;      // low lane requester
            localparam integer RH = 2*g + 1;  // high lane requester
            // WORK-NCOPT-01 / A2: which channel this core uses.
            //
            // The cores are split into two CONTIGUOUS halves, not by parity.
            // SPLIT names the first core that belongs to channel B; cores below
            // it use channel A. Rounding it UP puts the extra core on A when NC
            // is odd (one channel then carries one core more, which is
            // unavoidable). At NC=4 (this build): cores 0,1 on A and cores 2,3
            // on B. At NC=3: cores 0,1 on A and core 2 on B; parity (even on A,
            // odd on B) would give the same 2:1 counts but different members
            // (cores 0,2 on A, core 1 on B). Parity and halving always agree on
            // the counts; they differ in WHICH cores share a channel, and that
            // matters because
            // neighbouring cores are placed near each other, so halving keeps a
            // channel's traffic physically local.
            localparam integer SPLIT = (N + 1) / 2;
            localparam integer ONA   = (g < SPLIT) ? 1 : 0;

            // MERGE = 1 : standalone single-word reads only.
            // MERGE = 2 : burst words too, as long as the two lanes agree on
            //             the address AND on both sideband bits.
            //
            // Merging burst words was ruled out earlier on the strength of a
            // comment in mc_port saying a burst is one strobe answered by many
            // readies. Reading the controller says otherwise: a burst is one
            // strobe PER WORD, each waiting for its own Ready (states 0001,
            // 0011, 0100 of MemoryController), and BurstEnd marks the end of
            // each eight-word group rather than the end of the transfer. The
            // port's own unit test proves it: it counts strobes and answers and
            // requires them equal, bursts included, and it passes.
            //
            // Suppressing a lane's burst word is therefore not obviously a
            // half-merged burst: if EVERY word is suppressed on that lane, the
            // channel never sees the burst at all and its counter is untouched.
            //
            // MEASURED OUTCOME: MERGE=2 passes this module's unit bench at
            // N = 1, 2, 4 and 8, including a case where the two lanes start a
            // burst together and then diverge. It first deadlocked the full
            // design at its first read; the cause was `accept`, not the burst
            // merge (see BACK-TO-BACK MERGES). With that fixed MERGE=2 passes
            // the per-read gate everywhere and is what mc_top instantiates
            // (POOLMERGE=2); this module's own default stays 1 so the unit
            // bench keeps exercising both.
            wire same = (MERGE != 0)
                     && il_read[g] && ih_read[g]
                     && (il_addr[g*AW +: AW] == ih_addr[g*AW +: AW])
                     && (il_burst[g] == ih_burst[g])
                     && (il_bend[g]  == ih_bend[g])
                     && ((MERGE > 1) || (!il_burst[g] && il_bend[g]));
            assign pairable[g] = same;

            // NOTE the absence of a "was the low strobe granted?" test here.
            // mc_lanemerge had one, because there the two lanes sat on two
            // different ports and the test could not feed back. Here both lanes
            // are on the SAME port, so no_token[low] depends on c_read[high],
            // which would depend on no_token[low): a combinational loop. It
            // hung ISim outright at N=1 and N=2 with no simulation time
            // advancing at all, while N=4 and N=8 happened to settle -- the
            // nastiest shape of bug, and the unit bench found it in minutes.
            //
            // The test was never needed: with tagged ports a strobe that is not
            // granted is LATCHED and replayed, not dropped, so its answer
            // always arrives. (A strobe dropped for `busy` would mean the core
            // issued two requests at once, which the protocol forbids and
            // mc_port asserts against.)
            wire take = same;

            // ---- where this core's answers come from -----------------------
            // WORK-XDISPATCH-01: with XDISPATCH=1 either channel may answer
            // either lane -- never both, the exclusive dispatch below sees to
            // that. The word must stay on the lane after Ready (GEMA writes
            // MemData into a BRAM after the edge), so srcl_b/srch_b remember
            // which channel answered last and the held word is taken from it.
            // With XDISPATCH=0 the static channel is used and srcl_b/srch_b are
            // unused (written as parameter-selected expressions in this scope,
            // not in a nested generate: ISim 14.7 fuse SIGSEGVs in static
            // elaboration on the nested-generate form at N >= 2).
            reg srcl_b, srch_b;
            always @(posedge Clk, posedge Reset) begin
                if (Reset) begin
                    srcl_b <= 1'b0; srch_b <= 1'b0;
                end else begin
                    if (b_cready[RL]) srcl_b <= 1'b1; else if (a_cready[RL]) srcl_b <= 1'b0;
                    if (b_cready[RH]) srch_b <= 1'b1; else if (a_cready[RH]) srch_b <= 1'b0;
                end
            end
            // the low lane always goes out; the high lane is withheld only
            // while its word is being fetched for it, and not on the edge that
            // fetch completes (GEMA raises the next strobe on the Ready edge)
            wire l_ready_g = (XDISPATCH != 0) ? (a_cready[RL] | b_cready[RL])
                           : (ONA ? a_cready[RL] : b_cready[RL]);
            wire h_ready_g = (XDISPATCH != 0) ? (a_cready[RH] | b_cready[RH])
                           : (ONA ? a_cready[RH] : b_cready[RH]);
            wire [DW-1:0] l_data_g = (XDISPATCH != 0)
                           ? (a_cready[RL] ? a_cdata[RL*DW +: DW]
                            : b_cready[RL] ? b_cdata[RL*DW +: DW]
                            : srcl_b       ? b_cdata[RL*DW +: DW] : a_cdata[RL*DW +: DW])
                           : (ONA ? a_cdata[RL*DW +: DW] : b_cdata[RL*DW +: DW]);
            wire [DW-1:0] h_data_g = (XDISPATCH != 0)
                           ? (a_cready[RH] ? a_cdata[RH*DW +: DW]
                            : b_cready[RH] ? b_cdata[RH*DW +: DW]
                            : srch_b       ? b_cdata[RH*DW +: DW] : a_cdata[RH*DW +: DW])
                           : (ONA ? a_cdata[RH*DW +: DW] : b_cdata[RH*DW +: DW]);
            wire [AW-1:0] ansaddr  = (XDISPATCH != 0) ? (b_cready[RL] ? b_ansaddr : a_ansaddr)
                           : (ONA ? a_ansaddr : b_ansaddr);

            localparam integer CHK = (ANSCHK != 0 || MAXOUT != 1) ? 1 : 0;
            wire mine = pend[g] && l_ready_g && (!CHK || (ansaddr == hold[g]));

            // BACK-TO-BACK MERGES. A trace of the real core (WORK-BURSTTRACE-01)
            // shows the two lanes in perfect lockstep -- same address, same
            // cycle, same sideband, word after word -- and the controller is a
            // Mealy machine, so the next strobe rides on the answer edge. An
            // earlier version latched `take` only in the cycle no merge was
            // pending; on the edge one merge completed AND the next arrived it
            // suppressed the new high strobe without recording it, and the high
            // lane waited for ever. That is what deadlocked the full design
            // while the unit bench -- which waited for both answers before
            // issuing the next pair -- passed.
            wire accept = take && (!pend[g] || mine);
            wire h_offer = ih_read[g] && !(accept || (pend[g] && !mine));

            // ---- the high lane's request as the channel ports see it --------
            wire          h_req, h_qburst, h_qbend;
            wire [AW-1:0] h_qaddr;
            if (LOOKAHEAD != 0) begin : g_la
                // WORK-LOOKAHEAD-01: the fold decision (address compare) only
                // loads registers. An unfolded high-lane strobe is offered one
                // cycle later from here; the port latches and replays it like
                // any other if it is not granted at once.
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
                assign h_qburst = hq_burst; assign h_qbend = hq_bend;
            end else begin : g_nola
                assign h_req = h_offer; assign h_qaddr = ih_addr[g*AW +: AW];
                assign h_qburst = ih_burst[g]; assign h_qbend = ih_bend[g];
            end

            assign q_addr[RL*AW +: AW] = il_addr[g*AW +: AW];
            assign q_addr[RH*AW +: AW] = h_qaddr;
            assign q_burst[RL] = il_burst[g];
            assign q_burst[RH] = h_qburst;
            assign q_bend[RL]  = il_bend[g];
            assign q_bend[RH]  = h_qbend;

            // ---- which channel may see each lane's request ------------------
            if (XDISPATCH != 0) begin : g_xd
                // owned-by: in flight on A / on B (set on the grant, cleared
                // on the answer; a same-edge re-grant wins)
                reg oaL, obL, oaH, obH;
                // burst-group affinity: a group is open (v) on channel B (b)
                reg avL, abL, avH, abH;
                // XDISPATCH=1: the late copy offered to the non-home channel
                reg          ltL_v, ltL_b, ltL_e, ltH_v, ltH_b, ltH_e;
                reg [AW-1:0] ltL_a, ltH_a;
                wire gaL = a_grant[RL], gbL = b_grant[RL];
                wire gaH = a_grant[RH], gbH = b_grant[RH];
                // the low lane's grant of a strobe the high lane was folded
                // into: the high lane's group continues on that channel
                wire inh = (accept || (pend[g] && !mine)) && (gaL || gbL);
                // a Burst=1 word of an open group may go only where its group is
                wire rL = il_burst[g] && avL;
                wire rH = h_qburst    && avH;
                wire homeL = ONA ? gaL : gbL;
                wire homeH = ONA ? gaH : gbH;
                always @(posedge Clk, posedge Reset) begin
                    if (Reset) begin
                        oaL <= 1'b0; obL <= 1'b0; oaH <= 1'b0; obH <= 1'b0;
                        avL <= 1'b0; abL <= 1'b0; avH <= 1'b0; abH <= 1'b0;
                        ltL_v <= 1'b0; ltL_b <= 1'b0; ltL_e <= 1'b0; ltL_a <= {AW{1'b0}};
                        ltH_v <= 1'b0; ltH_b <= 1'b0; ltH_e <= 1'b0; ltH_a <= {AW{1'b0}};
                    end else begin
                        if (gaL) oaL <= 1'b1; else if (a_cready[RL]) oaL <= 1'b0;
                        if (gbL) obL <= 1'b1; else if (b_cready[RL]) obL <= 1'b0;
                        if (gaH) oaH <= 1'b1; else if (a_cready[RH]) oaH <= 1'b0;
                        if (gbH) obH <= 1'b1; else if (b_cready[RH]) obH <= 1'b0;
                        if (gaL)      begin avL <= !a_bend; abL <= 1'b0; end
                        else if (gbL) begin avL <= !b_bend; abL <= 1'b1; end
                        if (gaH)      begin avH <= !a_bend; abH <= 1'b0; end
                        else if (gbH) begin avH <= !b_bend; abH <= 1'b1; end
                        else if (inh) begin avH <= !(gaL ? a_bend : b_bend); abH <= gbL; end
                        // steal offer: a free (not affinity-bound) strobe that
                        // its home channel did not grant on its own edge
                        ltL_v <= (XDISPATCH == 1) && il_read[g] && !rL && !homeL;
                        ltH_v <= (XDISPATCH == 1) && h_req      && !rH && !homeH;
                        if (il_read[g]) begin ltL_a <= il_addr[g*AW +: AW]; ltL_b <= il_burst[g]; ltL_e <= il_bend[g]; end
                        if (h_req)      begin ltH_a <= h_qaddr; ltH_b <= h_qburst; ltH_e <= h_qbend; end
                    end
                end
                assign own_a[RL] = oaL; assign own_b[RL] = obL;
                assign own_a[RH] = oaH; assign own_b[RH] = obH;
                // live strobe: to its group's channel if bound; otherwise to
                // home (policy 1) or to both (policy 2). Late copy: non-home.
                wire lA = rL ? !abL : ((XDISPATCH == 1) ? (ONA != 0) : 1'b1);
                wire lB = rL ?  abL : ((XDISPATCH == 1) ? (ONA == 0) : 1'b1);
                wire hA = rH ? !abH : ((XDISPATCH == 1) ? (ONA != 0) : 1'b1);
                wire hB = rH ?  abH : ((XDISPATCH == 1) ? (ONA == 0) : 1'b1);
                wire sLA = ltL_v && (ONA == 0), sLB = ltL_v && (ONA != 0);
                wire sHA = ltH_v && (ONA == 0), sHB = ltH_v && (ONA != 0);
                assign q_read_a[RL] = (il_read[g] & lA) | sLA;
                assign q_read_b[RL] = (il_read[g] & lB) | sLB;
                assign q_read_a[RH] = (h_req & hA) | sHA;
                assign q_read_b[RH] = (h_req & hB) | sHB;
                assign q_addr_a[RL*AW +: AW] = sLA ? ltL_a : il_addr[g*AW +: AW];
                assign q_addr_b[RL*AW +: AW] = sLB ? ltL_a : il_addr[g*AW +: AW];
                assign q_addr_a[RH*AW +: AW] = sHA ? ltH_a : h_qaddr;
                assign q_addr_b[RH*AW +: AW] = sHB ? ltH_a : h_qaddr;
                assign q_burst_a[RL] = sLA ? ltL_b : il_burst[g];
                assign q_burst_b[RL] = sLB ? ltL_b : il_burst[g];
                assign q_burst_a[RH] = sHA ? ltH_b : h_qburst;
                assign q_burst_b[RH] = sHB ? ltH_b : h_qburst;
                assign q_bend_a[RL]  = sLA ? ltL_e : il_bend[g];
                assign q_bend_b[RL]  = sLB ? ltL_e : il_bend[g];
                assign q_bend_a[RH]  = sHA ? ltH_e : h_qbend;
                assign q_bend_b[RH]  = sHB ? ltH_e : h_qbend;
            end else begin : g_st
                assign own_a[RL] = 1'b0; assign own_b[RL] = 1'b0;
                assign own_a[RH] = 1'b0; assign own_b[RH] = 1'b0;
                assign q_read_a[RL] = ONA ? il_read[g] : 1'b0;
                assign q_read_b[RL] = ONA ? 1'b0 : il_read[g];
                assign q_read_a[RH] = ONA ? h_req : 1'b0;
                assign q_read_b[RH] = ONA ? 1'b0 : h_req;
                assign q_addr_a[RL*AW +: AW] = q_addr[RL*AW +: AW];
                assign q_addr_b[RL*AW +: AW] = q_addr[RL*AW +: AW];
                assign q_addr_a[RH*AW +: AW] = q_addr[RH*AW +: AW];
                assign q_addr_b[RH*AW +: AW] = q_addr[RH*AW +: AW];
                assign q_burst_a[RL] = q_burst[RL]; assign q_burst_b[RL] = q_burst[RL];
                assign q_burst_a[RH] = q_burst[RH]; assign q_burst_b[RH] = q_burst[RH];
                assign q_bend_a[RL]  = q_bend[RL];  assign q_bend_b[RL]  = q_bend[RL];
                assign q_bend_a[RH]  = q_bend[RH];  assign q_bend_b[RH]  = q_bend[RH];
            end

            assign l_ready[g] = l_ready_g;
            assign l_data[g*DW +: DW] = l_data_g;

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
            assign merged_o[g] = mine;

            // synthesis translate_off
            // WORK-BUBBLE-01 / WORK-HOLDFIX-01: passive trace, BUBPROBE=1 only.
            // BUB cyc core | L: read burst bend ready grant | H: read burst bend
            // ready grant | accept pend mine h_ready_g | addr-MSB L H (1 = the
            // prediction-DS/CPO region) | x1 x2: the two h_data rules differ in
            // the cycle right after a high-lane Ready (x1) / at all (x2).
            if (BUBPROBE != 0) begin : g_bub
                integer bcyc;
                reg     hr_prev;
                initial begin bcyc = 0; hr_prev = 1'b0; end
                wire lg = a_grant[RL] | b_grant[RL];
                wire hg = a_grant[RH] | b_grant[RH];
                wire x2 = (h_data_fnd !== h_data_fix);
                wire x1 = x2 && hr_prev && !h_ready[g];
                always @(posedge Clk) if (!Reset) begin
                    bcyc = bcyc + 1;
                    if (l_read[g] | l_ready_g | lg | h_read[g] | h_ready[g] | hg | x2)
                        $display("BUB %0d %0d %b%b%b%b%b %b%b%b%b%b %b%b%b%b %b%b %b%b", bcyc, g,
                                 l_read[g], l_burst[g], l_bend[g], l_ready_g, lg,
                                 h_read[g], h_burst[g], h_bend[g], h_ready[g], hg,
                                 accept, pend[g], mine, h_ready_g,
                                 l_addr[g*AW + AW - 1], h_addr[g*AW + AW - 1], x1, x2);
                    hr_prev = h_ready[g];
                end
            end
            // synthesis translate_on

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
        end
    endgenerate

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

    mc_port #(.N(R), .AW(AW), .DW(DW), .PREEMPT(1), .HAS_BURST(1), .QUIET(QUIET),
              .TAGGED(1), .MAXOUT(MAXOUT), .LOCK(LOCK), .RANDFIRST(RANDFIRST),
              .BENDINJ(BENDINJ), .PAIR((XDISPATCH != 0) ? 3 : 0), .BANKAWARE(BANKAWARE),
              .GRANTDUP(GRANTDUP)) chan_b (
        .Clk(Clk), .Reset(Reset), .own({R{1'b0}}),
        .c_addr(q_addr_b), .c_read(q_read_b), .c_burst(q_burst_b), .c_bend(q_bend_b),
        .c_first({R{1'b0}}),
        .c_ready(b_cready), .c_data(b_cdata),
        .m_addr(b_addr), .m_read(b_read), .m_burst(b_burst), .m_bend(b_bend), .m_first(b_first),
        .m_ready(b_ready), .m_data(b_data),
        .no_token(b_nt), .idle(b_idle),
        // WORK-XDISPATCH-01: chan_b avoids chan_a's grant this edge and
        // whatever chan_a owns
        .peer_cand({R{1'b1}}), .peer_grant((XDISPATCH != 0) ? (a_grant | own_a) : {R{1'b0}}),
        .cand_o(b_cand), .grant_o(b_grant),
        .ans_addr(b_ansaddr));

    // synthesis translate_off
    // WORK-XDISPATCH-01: the exclusive-dispatch invariants, checked every edge.
    // A request served twice would still return the right word (every strobe
    // carries its address), so the gate could never see it -- only this can.
    integer xq;
    always @(posedge Clk) if (!Reset && XDISPATCH != 0) begin
        for (xq = 0; xq < R; xq = xq + 1) begin
            if (a_grant[xq] && b_grant[xq]) begin
                $display("FATAL mc_portpool(xdispatch): requester %0d granted on BOTH channels", xq); $finish;
            end
            if ((a_grant[xq] && own_b[xq]) || (b_grant[xq] && own_a[xq])) begin
                $display("FATAL mc_portpool(xdispatch): requester %0d granted while in flight on the other channel", xq); $finish;
            end
            if (a_cready[xq] && b_cready[xq]) begin
                $display("FATAL mc_portpool(xdispatch): requester %0d answered by BOTH channels", xq); $finish;
            end
            if (own_a[xq] && own_b[xq]) begin
                $display("FATAL mc_portpool(xdispatch): requester %0d owned by both channels", xq); $finish;
            end
        end
    end
    // synthesis translate_on

endmodule
