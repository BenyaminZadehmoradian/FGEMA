//==============================================================================
//  mc_port.v  --  the external memory port, switched to the token holder.
//
//  NOT arbitrated per read. GEMA's memory interface is a one-clock strobe
//  carrying its address and burst control in the same cycle, answered later
//  by an untagged Ready - so a switch is the only shape that fits, and it
//  must be transparent in both directions.
//
//  PREEMPT = 0  (default, historical behaviour)
//  ------------------------------------------
//  A pure mux. A read strobed without the token is simply LOST: `no_token`
//  counts it and the core waits for an answer that never comes. That is why
//  ownership had to span a core's whole layer-3 stage.
//
//  PREEMPT = 1  (episode arbitration, RSP-008 experiment)
//  ------------------------------------------------------
//  Measured motivation: the layer-3/memory token is held 94% of the time but
//  only 35% of that is real port traffic; 4,358 cycles per core in the L168
//  run are "idle AFTER the last access" -- pure compute in
//  MemRangeDetermination_L3 states 1000..1011 while the port sits unused.
//
//  To make that time reclaimable the port must survive losing the token, so
//  a request issued WITHOUT ownership is no longer dropped: it is LATCHED
//  and REPLAYED the moment the token comes back. The core cannot tell the
//  difference -- it is waiting for DataReady either way and simply waits
//  longer. One pending slot per core is enough because a core has at most
//  one outstanding request per stream (it waits for its Ready before
//  issuing the next; a burst is one strobe PER WORD, each answered by its
//  own Ready, with BurstEnd marking the end of each eight-word group).
//
//  What the port tells the arbiter (`idle`) is the safety interlock:
//  ownership may only move when there is NO transaction in flight and NO
//  burst open. Moving it mid-flight would deliver an untagged response to
//  the wrong core -- the exact hazard that tagging (IMP-MEM-01) exists to
//  remove, and which this change deliberately does NOT rely on.
//
//  THIS BUILD: mc_top instantiates the port with TAGGED=1, MAXOUT=1 and
//  LOCK=0 (PORT_LOCK), i.e. the tagged branch (g_tagged) with one request in
//  flight and no burst lock; the PREEMPT branches are not built. Unit benches
//  named below (tb_mc_port_*) and sim_run.tcl belong to the MCGEMA project,
//  not to this package.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_port #(
    parameter N       = 3,              // number of cores
    parameter AW      = 25,             // address width
    parameter DW      = 66,             // data width
    parameter PREEMPT = 0,              // 1 = latch/replay + idle interlock
    parameter HAS_BURST = 1,            // this stream carries burst sideband
    parameter QUIET   = 4,              // cycles of total port silence before idle
    // IMP-MEM-02 (DIAGNOSTIC, NON-VERBATIM). TAGGED=1 replaces "one owner
    // holds the port until its answer returns" with per-cycle arbitration of
    // strobes and an in-order record of who was issued, so answers are routed
    // back by issue order and up to MAXOUT requests may be in flight at once.
    // WORK-MEM-05 (owner, 2026-09-06): the pipelined harness memory was
    // removed, so the only sound depth against the reference blocking block
    // is MAXOUT=1 -- one request in flight, which the suspended block can
    // never miss. sim_run.tcl refuses any larger PORT_MAXOUT.
    // The defaults below (TAGGED=0, MAXOUT=4) are overridden by mc_top, which
    // passes TAGGED=1 and MAXOUT=PORT_MAXOUT=1 in this build.
    parameter TAGGED  = 0,
    parameter MAXOUT  = 4,
    // WORK-ARB-02 (lane pairing, TAGGED only). GEMA drives its Low and High
    // lanes as a pair and a core proceeds only when BOTH answers are back;
    // two ports arbitrating independently hand a core one lane now and the
    // other a round later (measured: 34.9% of core time at NC=8 spent with
    // exactly one lane answered, 2.2% at NC=1). PAIR=1 makes this port the
    // LEADER: among eligible cores it prefers those also eligible on the peer
    // port (`peer_cand`). PAIR=2 makes it the FOLLOWER: if the leader's grant
    // (`peer_grant`) is eligible here it is taken as-is, else own arbitration.
    // LOCK=0 drops the burst lock (data-safe under tags: every strobe carries
    // its address and each lane holds its own word; the lock only shaped the
    // reference model's ninth-word timing). Both default to the old behaviour;
    // mc_top overrides LOCK with PORT_LOCK=0 (no burst lock) in this build.
    parameter PAIR    = 0,
    parameter LOCK    = 1,
    // N1 (WORK-RANDFIRST-01). A RANDOM read blocks the core that issued it for a
    // whole tCAS -- the reference memory pays #tCAS per word outside a burst --
    // while a burst word is throughput: the core is streaming and the next word
    // is already useful a cycle later. Measured at L=1024: random reads are
    // 18.5% of requests but 67.1% of memory stalls (WORK-RANDREAD-01). The
    // arbiter is blind to that distinction today. With RANDFIRST=1 a pending
    // random read is preferred over burst traffic; when none is pending the
    // pool is unchanged, so bursts cannot starve while randoms are rare.
    // Arbitration order changes timing only -- every answer still carries its
    // tag -- so correctness is unaffected and the per-read gate proves it.
    parameter RANDFIRST = 0,
    // F-N13 (WORK-BENDINJ-01). The reference memory keeps ONE BurstCounter
    // per channel: every accepted strobe increments it; a Burst=0 word resets
    // it only if BurstEnd=1 (and always pays #tCAS); a Burst=1 word with the
    // count past 8 and no BurstEnd pays #tCAS and sets it to 1; a BurstEnd
    // word resets it to 0. BurstEnd carries no data meaning -- MemData is
    // Mem[Address] on every path. This port is the ONLY driver of its
    // channel, so it can mirror that counter exactly from its own strobes.
    //   0 = off: m_bend is the requester's own bit (bit-for-bit as before)
    //   1 = force BurstEnd=1 on every Burst=1 strobe that would otherwise be
    //       the one to pay #tCAS (count past 8, no BurstEnd) -- the memory
    //       then resets its counter instead of suspending
    //   2 = the same, but only when the REQUESTER's own private counter (the
    //       counter it would have alone on a channel, as in the single-core
    //       reference) would NOT have paid #tCAS on this word: undoes only the
    //       cost of interleaving several requesters on one shared counter
    // The requesters never see m_bend; answers and data are untouched. Only
    // meaningful with HAS_BURST=1 (ignored otherwise).
    // NOTE 2026-09-26 (owner): BENDINJ gives BurstEnd a new meaning on the
    // frozen hardware<->DRAM interface and is FORBIDDEN; it stays only so the
    // published numbers remain reproducible. Do not combine it with anything.
    parameter BENDINJ = 0,
    // LOCK = 2 (WORK-GROUPLOCK-01, TAGGED + HAS_BURST only). An honest group
    // lock: nothing the port sends to the memory is changed, only WHO may
    // strobe. When a requester fires a strobe WITHOUT BurstEnd (the Burst=0
    // head of a GEMA group or any Burst=1 word), the channel is held for that
    // requester until the first of:
    //   - its own strobe carrying BurstEnd (the group is complete),
    //   - GL_CAP of its strobes since the hold began (so any other requester
    //     waits at most GL_CAP words),
    //   - an edge on which it has nothing in flight and does not strobe (it
    //     skipped an edge: holding on would only idle the channel).
    // The first two release AFTER that strobe, so the group stays contiguous
    // on the channel's shared BurstCounter. LOCK=1 differs in three ways: it
    // starts only on a Burst=1 word (so another requester slips in between a
    // group's Burst=0 head and its second word), it releases on the holder's
    // next Burst=0 strobe, and it has no word cap.
    parameter GL_CAP  = 8,
    // LOCK = 3 (WORK-GROUPLOCK-01, measured variant): the same group lock, but
    // the holder may skip up to GL_SLACK consecutive edges before the hold is
    // released. Measured motivation: under LOCK=2 at L=1024 only ~35% of a
    // holder's burst words are strobed on its own answer edge -- GEMA's burst
    // stream has 1..6-cycle bubbles -- so the skip rule breaks most groups.
    // The price is channel edges left idle while other requesters wait.
    parameter GL_SLACK = 3,
    // WORK-BANKAWARE-01 (TAGGED only). 1 = a one-deep FR-FCFS tie-break: a
    // shadow table of the DRAM row each bank would have open (open-page
    // policy, updated from this port's own strobes) and, among the eligible
    // requesters, preference for those whose next address hits it. A
    // requester that has been eligible and not granted for BA_AGE edges is
    // served before any row-hit preference, so nobody starves. The address
    // map is the one WORK-ROWPROBE-01 states: a 66-bit word padded to 8 B,
    // 8 KB page, 16 banks, row:bank:column -> column = addr[BA_COLW-1:0],
    // bank = addr[BA_COLW+BA_BANKW-1:BA_COLW], row = the bits above. Only the
    // arbitration ORDER changes; every answer still carries its tag, and the
    // frozen reference memory does not charge for rows, so a cycle change of
    // about zero is expected -- its value is measured by the row probe.
    parameter BANKAWARE = 0,
    parameter BA_AGE    = 16,
    parameter BA_COLW   = 10,
    parameter BA_BANKW  = 4,
    // WORK-GRANTDUP-01 (TAGGED only, ignored with PAIR=2). Post-PAR at NC=8 the
    // channel grant decode drives ~306 loads (Mmux_g_tagged.grant17 in
    // artifacts-WORK-ARRAYDUP-01/impl/dup1_nc8) and sits on the critical path
    // into the m_addr multiplexer. GRANTDUP=k builds k EXTRA copies of the
    // round-robin pointer `cur` (KEEP / no equivalent-register removal) and of
    // the grant decode behind it, each copy feeding its own group of consumers:
    //   1 = copy 1 drives the per-requester latch side (pending/issued/p_addr)
    //   2 = as 1, and copy 2 drives the upper half of the m_addr multiplexer
    // Copy 0 (the original) keeps the rest. All copies are updated exactly as
    // `cur` is and see the same eligible set, so they are equal on every edge
    // (a simulation check below says so): cycles cannot change. 0 = as before.
    parameter GRANTDUP  = 0
)(
    input                   Clk,
    input                   Reset,
    input       [N-1:0]     own,
    input       [N*AW-1:0]  c_addr,
    input       [N-1:0]     c_read,
    input       [N-1:0]     c_burst,
    input       [N-1:0]     c_bend,
    input       [N-1:0]     c_first,
    output      [N-1:0]     c_ready,
    output      [N*DW-1:0]  c_data,

    output      [AW-1:0]    m_addr,
    output                  m_read,
    output                  m_burst,
    output                  m_bend,
    output                  m_first,
    input                   m_ready,
    input       [DW-1:0]    m_data,

    output      [N-1:0]     no_token,   // dropped (PREEMPT=0) / deferred (=1)
    output                  idle,       // safe to move ownership this cycle

    // WORK-ARB-02 lane pairing (TAGGED only; tie peer_cand high, peer_grant
    // low and leave the outputs on dummy wires when unpaired)
    input       [N-1:0]     peer_cand,  // the peer port's eligible set this edge
    input       [N-1:0]     peer_grant, // the leader's grant this edge (follower)
    output      [N-1:0]     cand_o,     // this port's eligible set this edge
    output      [N-1:0]     grant_o,    // this port's grant this edge

    // WORK-LANESHARE-01 (read-only, TAGGED only). The address of the request
    // this port is currently answering, i.e. the one at the head of the
    // in-order record. Nothing inside the port reads it and no behaviour
    // depends on it; it exists because the interface answers with an UNTAGGED
    // Ready, so anything outside the port that wants to know which request an
    // answer belongs to cannot work it out. m_addr is NOT that answer: on a
    // cycle that both pops an answer and fires a new strobe, m_addr already
    // carries the NEW request's address. Tied to zero in the untagged modes.
    output      [AW-1:0]    ans_addr
);

    // ---- the owner's live request ------------------------------------------
    wire [AW-1:0] own_addr;
    wire          own_read, own_burst, own_bend, own_first;
    mc_mux #(.N(N), .W(AW)) mx_addr  (.sel(own), .din(c_addr),  .dout(own_addr));
    mc_mux #(.N(N), .W(1))  mx_read  (.sel(own), .din(c_read),  .dout(own_read));
    mc_mux #(.N(N), .W(1))  mx_burst (.sel(own), .din(c_burst), .dout(own_burst));
    mc_mux #(.N(N), .W(1))  mx_bend  (.sel(own), .din(c_bend),  .dout(own_bend));
    mc_mux #(.N(N), .W(1))  mx_first (.sel(own), .din(c_first), .dout(own_first));

    localparam SW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5;

    // WORK-BENDINJ-01: the BurstEnd each mode would drive, and who is strobing
    // (one-hot; only read by BENDINJ=2). m_bend itself is assigned below the
    // mode generate.
    wire          m_bend_raw;
    wire [N-1:0]  who_oh;

    generate
    if (TAGGED != 0) begin : g_tagged
        // ---- who may issue THIS cycle -------------------------------------
        // A core competes with a live strobe when it has nothing pending, or
        // with a latched replay it has not yet been granted. `own` from the
        // layer arbiter is not consulted: with tags there is no token.
        reg  [N-1:0]  pending;          // a strobe was latched, not yet answered
        reg  [N-1:0]  issued;           // ... and it has been sent to the memory
        // the in-order record of who was issued: declared here because the
        // eligibility logic just below READS it (Verilog-2001: a use before
        // the declaration is an elaboration error, whatever ISim tolerates)
        reg  [SW-1:0] fifo [0:N-1];
        reg  [SW:0]   nout;             // in flight (<= N: one per core)
        // Each core's last answer, held until its next one. GEMA does not
        // consume MemData only on the Ready edge: Layer3 wires it straight
        // into a BRAM write port and the controller strobes that write AFTER
        // Ready. With one owner the shared bus simply stayed still between
        // answers; with tagged answers landing every cycle, the word a core
        // was about to write had already been replaced by another core's --
        // the first tagged gate runs finished, were faster, and were WRONG.
        reg  [DW-1:0] hold [0:N-1];
        reg  [AW-1:0] p_addr [0:N-1];
        reg  [N-1:0]  p_burst, p_bend, p_first;
        integer i;

        // GEMA's memory controller is a MEALY machine at this port: it drives
        // the NEXT Read_* combinationally in the same cycle it sees Ready_*,
        // so on the edge an answer is delivered the same core's next strobe
        // is already high. The reference block accepts it on that edge (it
        // has just resumed from #tCAS). A port that still counted that core
        // as in flight on that edge would refuse the strobe -- and the core,
        // which knows nothing of refusal, would move on to wait for an answer
        // that never comes. The first run of this mode did exactly that.
        // So: the core whose answer pops THIS edge is free to issue THIS edge.
        wire          pop_now  = m_ready && (nout != {(SW+1){1'b0}});
        wire [N-1:0]  freeing  = pop_now ? ({{(N-1){1'b0}}, 1'b1} << fifo[0]) : {N{1'b0}};
        wire [N-1:0]  busy     = pending & ~freeing;
        wire [N-1:0]  want     = (c_read & ~busy) | (pending & ~issued & ~freeing);

        // ---- the burst lock ----------------------------------------------
        // The memory's burst counter is per-port state (the reference block
        // keeps ONE BurstCounter per port), so words of two cores' bursts may
        // not interleave: from a strobe with Burst and not BurstEnd until that
        // same core strobes BurstEnd, it alone may issue on this port.
        reg          blk_v;
        reg [SW-1:0] blk_id;
        reg [7:0]    blk_n;             // LOCK=2/3: holder strobes since the hold began
        reg [7:0]    blk_idle;          // LOCK=3: consecutive skipped edges in the hold

        // ---- the in-order record of who was issued --------------------------
        // room is judged AFTER this edge's pop: the answer leaving now frees
        // its slot for the strobe arriving now (at MAXOUT=1 that is the
        // difference between zero-gap reads and a one-cycle bubble per read)
        wire [SW:0]   nout_ap = nout - (pop_now ? {{SW{1'b0}}, 1'b1} : {(SW+1){1'b0}});

        // WORK-GROUPLOCK-01: under LOCK=2 the hold is released IN THE SAME EDGE
        // the holder skips (nothing in flight after this edge's pop, and the
        // holder does not want to strobe), so the edge is not lost to the
        // other requesters. While locked only the holder can have a request in
        // flight, so nout_ap == 0 means the holder's own answer has come back.
        wire [N-1:0] blk_oh    = {{(N-1){1'b0}}, 1'b1} << blk_id;
        wire         skip_now  = (nout_ap == {(SW+1){1'b0}}) && !(|(want & blk_oh));
        wire         hold_live = blk_v && !(skip_now && ((LOCK != 3) || (blk_idle >= GL_SLACK)));
        wire         locked    = (LOCK >= 2) ? hold_live : (LOCK != 0 && blk_v);
        wire [N-1:0] blk_mask  = locked ? blk_oh : {N{1'b1}};
        wire [N-1:0] cand = want & blk_mask;
        // FND-ARB-N1-01: `MAXOUT[SW:0]` truncated the limit to SW+1 bits, so
        // any MAXOUT >= 2^(SW+1) read as ZERO and `room` was never true: at
        // N=1 (SW=1) MAXOUT=4 hung the first single-core gate run under the
        // pipelined memory (zero reads issued, no-progress watchdog), and N=3
        // with MAXOUT=8 would have hung the same way. The limit is clamped to
        // N as an integer and compared at full width.
        localparam integer MAXOUT_EFF = (MAXOUT > N) ? N : MAXOUT;
        wire          room  = (nout_ap < MAXOUT_EFF);
        // the eligible set: wants, not locked out, and there is room
        // WORK-XDISPATCH-01: PAIR=3 is EXCLUDE -- `peer_grant` names requesters
        // the OTHER channel has just granted or owns, and they are not eligible
        // here; a strobe of theirs this port latched earlier is cancelled
        // below, so one request is served by exactly one channel. PAIR=3 never
        // follows and never prefers (mc_portpool ties peer_cand high).
        wire [N-1:0]  xcl   = (PAIR == 3) ? peer_grant : {N{1'b0}};
        wire [N-1:0]  elig  = cand & {N{room}} & ~xcl;
        assign cand_o = elig;

        // ---- WORK-ARB-02: the pool to arbitrate over ---------------------------
        // leader (PAIR=1) and follower (PAIR=2) both prefer cores that are
        // eligible on BOTH lanes; with PAIR=0 the pool is simply `elig`.
        wire [N-1:0]  pref  = elig & peer_cand;
        wire [N-1:0]  paired = (PAIR != 0 && (|pref)) ? pref : elig;
        // N1: among whatever the pairing rule left, prefer the requesters whose
        // current strobe is NOT part of a burst.
        wire [N-1:0]  rnd   = paired & ~c_burst;
        wire [N-1:0]  pool0 = (RANDFIRST != 0 && (|rnd)) ? rnd : paired;

        // ---- WORK-BANKAWARE-01: prefer a requester that hits an open row -----
        // pool = pool0 unless BANKAWARE: then the aged requesters first (eligible
        // and not granted for BA_AGE edges), else those whose next address hits
        // the row the shadow table says is open in its bank, else pool0.
        wire [N-1:0]  pool;
        wire [N-1:0]  grant_fwd;        // `grant`, declared further down
        if (BANKAWARE != 0) begin : g_ba
            localparam integer NB  = 1 << BA_BANKW;
            localparam integer RWB = AW - BA_COLW - BA_BANKW;
            reg  [RWB-1:0] orow [0:NB-1];
            reg  [NB-1:0]  oval;
            reg  [7:0]     age  [0:N-1];
            reg  [N-1:0]   hit, aged;
            reg  [AW-1:0]  ra;
            integer bi;
            always @* begin
                hit = {N{1'b0}}; aged = {N{1'b0}}; ra = {AW{1'b0}};
                for (bi = 0; bi < N; bi = bi + 1) begin
                    // the address this requester would strobe: its latched
                    // replay when busy (as the m_addr mux below), else live
                    ra = busy[bi] ? p_addr[bi] : c_addr[bi*AW +: AW];
                    hit[bi]  = oval[ra[BA_COLW +: BA_BANKW]]
                            && (orow[ra[BA_COLW +: BA_BANKW]] == ra[AW-1 -: RWB]);
                    aged[bi] = (age[bi] >= BA_AGE);
                end
            end
            wire [N-1:0] p_aged = pool0 & aged;
            wire [N-1:0] p_hit  = pool0 & hit;
            assign pool = (|p_aged) ? p_aged : ((|p_hit) ? p_hit : pool0);
            always @(posedge Clk) begin
                if (Reset) begin
                    oval <= {NB{1'b0}};
                    for (bi = 0; bi < NB; bi = bi + 1) orow[bi] <= {RWB{1'b0}};
                    for (bi = 0; bi < N;  bi = bi + 1) age[bi]  <= 8'd0;
                end else begin
                    // open-page shadow: every strobe leaves its row open
                    if (m_read) begin
                        oval[m_addr[BA_COLW +: BA_BANKW]] <= 1'b1;
                        orow[m_addr[BA_COLW +: BA_BANKW]] <= m_addr[AW-1 -: RWB];
                    end
                    // age = edges spent wanting to strobe and not granted
                    for (bi = 0; bi < N; bi = bi + 1)
                        age[bi] <= (want[bi] && !grant_fwd[bi]) ? ((age[bi] == 8'hFF) ? 8'hFF : age[bi] + 8'd1) : 8'd0;
                end
            end
        end else begin : g_noba
            assign pool = pool0;
        end

        // ---- rotate + fixed priority encode over the pool (as mc_sched) ------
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

        // the follower takes the leader's grant whenever that core is eligible
        // here too; otherwise it arbitrates on its own
        wire [N-1:0]  follow_g = peer_grant & elig;
        wire          follow   = (PAIR == 2) && (|follow_g);
        wire [N-1:0]  grant = follow ? follow_g
                            : (any ? ({{(N-1){1'b0}}, 1'b1} << choice) : {N{1'b0}});
        wire          fire  = |grant;
        assign grant_o = grant;
        assign grant_fwd = grant;
        // index of the granted core, for the record and the fairness pointer
        reg  [SW-1:0] choice_f; integer kf;
        always @* begin
            choice_f = {SW{1'b0}};
            for (kf = N - 1; kf >= 0; kf = kf - 1) if (grant[kf]) choice_f = kf;
        end
        wire          pop   = pop_now;
        wire [SW-1:0] head  = fifo[0];
        wire [N-1:0]  head_oh = freeing;

        // ---- WORK-GRANTDUP-01: duplicated pointer + grant decode -------------
        // grant_lat feeds the per-requester latch logic, grant_hi the upper
        // half of the m_addr multiplexer; both are `grant` when GRANTDUP=0.
        localparam integer AH = AW / 2;   // m_addr[AH-1:0] low, [AW-1:AH] high
        wire [N-1:0]  grant_lat, grant_hi;
        if (GRANTDUP != 0 && PAIR != 2) begin : g_gdup
            wire [GRANTDUP*N-1:0] dg_flat;
            genvar gd;
            for (gd = 1; gd <= GRANTDUP; gd = gd + 1) begin : cp
                (* KEEP = "TRUE", EQUIVALENT_REGISTER_REMOVAL = "NO" *) reg [SW-1:0] dcur;
                wire [N-1:0]  drot = dbl[dcur +: N];
                reg  [SW-1:0] doff; reg dany; integer dk;
                always @* begin
                    dany = 1'b0; doff = {SW{1'b0}};
                    for (dk = N - 1; dk >= 0; dk = dk - 1) if (drot[dk]) begin dany = 1'b1; doff = dk; end
                end
                wire [SW:0]   dsum    = {1'b0, dcur} + {1'b0, doff};
                wire [SW:0]   dwrap   = dsum - N[SW:0];
                wire [SW-1:0] dchoice = (dsum >= N) ? dwrap[SW-1:0] : dsum[SW-1:0];
                assign dg_flat[(gd-1)*N +: N] = dany ? ({{(N-1){1'b0}}, 1'b1} << dchoice) : {N{1'b0}};
                // updated exactly as `cur`: with PAIR != 2, fire == any and
                // choice_f == choice, so every copy holds cur's value
                always @(posedge Clk) begin
                    if (Reset)     dcur <= {SW{1'b0}};
                    else if (dany) dcur <= (dchoice == N - 1) ? {SW{1'b0}} : dchoice + 1'b1;
                end
            end
            assign grant_lat = dg_flat[0 +: N];
            assign grant_hi  = (GRANTDUP >= 2) ? dg_flat[(GRANTDUP >= 2 ? N : 0) +: N] : grant;
            // synthesis translate_off
            integer gq;
            always @(posedge Clk) if (!Reset)
                for (gq = 0; gq < GRANTDUP; gq = gq + 1)
                    if (dg_flat[gq*N +: N] !== grant) begin
                        $display("FATAL mc_port(GRANTDUP): grant copy %0d = %b differs from grant %b", gq + 1, dg_flat[gq*N +: N], grant);
                        $finish;
                    end
            // synthesis translate_on
        end else begin : g_nogdup
            assign grant_lat = grant;
            assign grant_hi  = grant;
        end

        // ---- what goes out on the port this cycle -------------------------
        // a granted core's replay uses the LATCHED request; a live grant its
        // live one. Either way the memory samples it on this edge.
        // "is this grant a REPLAY?" is judged by `busy`, not `pending`: on the
        // edge a core's answer pops it is still `pending` in the register but
        // its NEXT strobe is live, and driving the latched address for it sent
        // the memory the previous request's address -- 5 of 20 Mealy reads
        // came back with the wrong word at N=3 (fewer at N=4, where more of
        // those strobes were deferred and correctly replayed from the latch).
        wire g_pend = |(grant & busy);
        wire [N*AW-1:0] p_addr_flat;
        genvar gg;
        for (gg = 0; gg < N; gg = gg + 1) begin : flat
            assign p_addr_flat[gg*AW +: AW] = p_addr[gg];
        end
        wire [AW-1:0] g_caddr, g_paddr;
        wire g_cread, g_cburst, g_cbend, g_cfirst, g_pburst, g_pbend, g_pfirst;
        mc_mux #(.N(N), .W(AW)) mx_ca (.sel(grant), .din(c_addr),      .dout(g_caddr));
        mc_mux #(.N(N), .W(AW)) mx_pa (.sel(grant), .din(p_addr_flat), .dout(g_paddr));
        mc_mux #(.N(N), .W(1))  mx_cb (.sel(grant), .din(c_burst),     .dout(g_cburst));
        mc_mux #(.N(N), .W(1))  mx_ce (.sel(grant), .din(c_bend),      .dout(g_cbend));
        mc_mux #(.N(N), .W(1))  mx_cf (.sel(grant), .din(c_first),     .dout(g_cfirst));
        mc_mux #(.N(N), .W(1))  mx_pb (.sel(grant), .din(p_burst),     .dout(g_pburst));
        mc_mux #(.N(N), .W(1))  mx_pe (.sel(grant), .din(p_bend),      .dout(g_pbend));
        mc_mux #(.N(N), .W(1))  mx_pf (.sel(grant), .din(p_first),     .dout(g_pfirst));

        // WORK-ARB-01: the address must stay on the port for the WHOLE
        // transaction, not just the strobe cycle. The reference blocking block
        // reads MemData <= Memory[Address] only AFTER its #tCAS suspension, so
        // with the pipelined memory (which captures the address on the strobe)
        // a one-cycle address was enough, but on the frozen blocking block it
        // handed the memory address 0 for every random read -- caught by
        // tb_mc_port_blocking before any gate run. Between strobes the port
        // therefore presents the latched address of the request at the head
        // of the record (the one in flight). With MAXOUT=1 that is the only
        // request the block can be serving.
        wire [AW-1:0] head_addr = p_addr[fifo[0]];
        assign ans_addr = head_addr;
        assign m_read  = fire;
        // WORK-GRANTDUP-01: with GRANTDUP >= 2 the upper address half is
        // selected by its own grant copy (same value, separate net)
        wire [AW-1:0] g_addr_sel;
        if (GRANTDUP >= 2 && PAIR != 2) begin : g_ahi
            wire [N*(AW-AH)-1:0] c_hi_flat, p_hi_flat;
            genvar gh;
            for (gh = 0; gh < N; gh = gh + 1) begin : hf
                assign c_hi_flat[gh*(AW-AH) +: AW-AH] = c_addr[gh*AW + AH +: AW-AH];
                assign p_hi_flat[gh*(AW-AH) +: AW-AH] = p_addr[gh][AW-1:AH];
            end
            wire [AW-AH-1:0] g_caddr_h, g_paddr_h;
            mc_mux #(.N(N), .W(AW-AH)) mx_cah (.sel(grant_hi), .din(c_hi_flat), .dout(g_caddr_h));
            mc_mux #(.N(N), .W(AW-AH)) mx_pah (.sel(grant_hi), .din(p_hi_flat), .dout(g_paddr_h));
            wire g_pend_h = |(grant_hi & busy);
            assign g_addr_sel = {(g_pend_h ? g_paddr_h : g_caddr_h),
                                 (g_pend ? g_paddr[AH-1:0] : g_caddr[AH-1:0])};
        end else begin : g_alo
            assign g_addr_sel = g_pend ? g_paddr : g_caddr;
        end
        assign m_addr  = fire ? g_addr_sel : head_addr;
        assign m_burst = g_pend ? g_pburst : g_cburst;
        assign m_bend_raw = g_pend ? g_pbend  : g_cbend;
        assign who_oh  = grant;
        assign m_first = g_pend ? g_pfirst : g_cfirst;

        // the answer goes to whoever is at the head of the record
        assign c_ready  = head_oh & {N{pop}};
        assign no_token = c_read & ~grant & ~pending;   // deferred this cycle
        assign idle     = 1'b0;                          // no token to rotate

        always @(posedge Clk) begin
            if (Reset) begin
                pending <= {N{1'b0}}; issued <= {N{1'b0}};
                p_burst <= {N{1'b0}}; p_bend <= {N{1'b0}}; p_first <= {N{1'b0}};
                for (i = 0; i < N; i = i + 1) begin p_addr[i] <= {AW{1'b0}}; fifo[i] <= {SW{1'b0}}; hold[i] <= {DW{1'b0}}; end
                blk_v <= 1'b0; blk_id <= {SW{1'b0}}; blk_n <= 8'd0; blk_idle <= 8'd0;
                cur   <= {SW{1'b0}};
                nout  <= {(SW+1){1'b0}};
            end else begin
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
                // burst lock (LOCK=1; disabled in this build, LOCK=0). NOTE:
                // the original explanation here said GEMA's controller asserts
                // BurstEnd in states that send no strobe; MemoryController does
                // not -- BurstEnd_L always rides on a Read_L strobe (on End_L,
                // the last word, and on BL8_L, the end of each eight-word
                // group). The history below is kept as recorded. A lock that waited for a
                // `bend` strobe held the port for ever; with two ports, two
                // cores held each other's and the gate run stalled at 13
                // results (L1024) and 25 (L4116). The lock therefore ends
                // exactly when the reference's counter logic would treat the
                // burst as over: on the holder's next strobe that is bend or
                // NOT burst, or when the holder has nothing in flight and sends
                // nothing (the 9th-word #tCAS gap keeps one request in flight,
                // so a genuine burst never looks idle).
                if (HAS_BURST != 0 && LOCK >= 2) begin
                    // LOCK=3: count the holder's consecutive skipped edges
                    if (fire || !blk_v)             blk_idle <= 8'd0;
                    else if (skip_now && hold_live) blk_idle <= blk_idle + 8'd1;
                    // WORK-GROUPLOCK-01. While hold_live, only the holder can
                    // fire. A fire on a free channel starts a hold unless it
                    // already carries BurstEnd; the holder's BurstEnd strobe or
                    // its GL_CAP-th strobe ends it; a skipped edge ended it
                    // combinationally above (hold_live low) and is recorded here.
                    if (fire) begin
                        if (hold_live) begin
                            if (m_bend_raw || (blk_n >= GL_CAP - 1)) blk_v <= 1'b0;
                            else                                      blk_n <= blk_n + 8'd1;
                        end else if (!m_bend_raw) begin
                            blk_v <= 1'b1; blk_id <= choice_f; blk_n <= 8'd1; blk_idle <= 8'd0;
                        end else begin
                            blk_v <= 1'b0;
                        end
                    end else if (blk_v && !hold_live) begin
                        blk_v <= 1'b0;
                    end
                end else if (HAS_BURST != 0) begin
                    if (fire) begin
                        if (m_burst && !m_bend_raw) begin blk_v <= 1'b1; blk_id <= choice_f; end
                        else                    begin blk_v <= 1'b0; end
                    end else if (blk_v && (nout_ap == {(SW+1){1'b0}})) begin
                        blk_v <= 1'b0;
                    end
                end
            end
        end

        // synthesis translate_off
        integer q;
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
        // synthesis translate_on
    end else if (PREEMPT == 0) begin : g_plain
        // ---- historical: pure mux, unowned strobes are lost ---------------
        assign m_addr   = own_addr;
        assign m_read   = own_read;
        assign m_burst  = own_burst;
        assign m_bend_raw = own_bend;
        assign who_oh   = own;
        assign m_first  = own_first;
        assign c_ready  = own & {N{m_ready}};
        assign no_token = c_read & ~own;
        assign idle     = 1'b0;          // never preempt
        assign cand_o   = {N{1'b0}};
        assign grant_o  = {N{1'b0}};
        assign ans_addr = {AW{1'b0}};
    end else begin : g_preempt
        // ---- one pending slot per core, latched on a tokenless strobe -----
        reg  [N-1:0]  pending;
        reg  [AW-1:0] p_addr  [0:N-1];
        reg  [N-1:0]  p_burst, p_bend, p_first;
        integer i;

        wire [N-1:0]    miss = c_read & ~own;   // strobed without the token
        wire [N*AW-1:0] p_addr_flat;
        genvar gg;
        for (gg = 0; gg < N; gg = gg + 1) begin : flat
            assign p_addr_flat[gg*AW +: AW] = p_addr[gg];
        end

        // the owner's pending request replays as soon as it owns again
        wire [AW-1:0] rep_addr;
        wire          rep_pend, rep_burst, rep_bend, rep_first;
        mc_mux #(.N(N), .W(AW)) mx_paddr (.sel(own), .din(p_addr_flat), .dout(rep_addr));
        mc_mux #(.N(N), .W(1))  mx_ppend (.sel(own), .din(pending),     .dout(rep_pend));
        mc_mux #(.N(N), .W(1))  mx_pburst(.sel(own), .din(p_burst),     .dout(rep_burst));
        mc_mux #(.N(N), .W(1))  mx_pbend (.sel(own), .din(p_bend),      .dout(rep_bend));
        mc_mux #(.N(N), .W(1))  mx_pfirst(.sel(own), .din(p_first),     .dout(rep_first));

        // `issued` separates "strobe sent" from "answer received". The
        // address must stay stable for the WHOLE transaction, not just the
        // strobe cycle: the memory model samples the address AFTER its #tCAS
        // delay (see mc_port's history and the smoke test's memory comment),
        // so a replay that presented its address for one cycle and then let
        // the mux fall back to the core's live address handed the memory the
        // wrong question. Measured: that defect corrupted L1024 results while
        // still producing exactly 500 of them.
        reg [N-1:0] issued;
        always @(posedge Clk) begin
            if (Reset) begin
                pending <= {N{1'b0}};
                issued  <= {N{1'b0}};
                p_burst <= {N{1'b0}};
                p_bend  <= {N{1'b0}};
                p_first <= {N{1'b0}};
                for (i = 0; i < N; i = i + 1) p_addr[i] <= {AW{1'b0}};
            end else begin
                for (i = 0; i < N; i = i + 1) begin
                    if (miss[i] && !pending[i]) begin
                        pending[i] <= 1'b1;
                        issued[i]  <= 1'b0;
                        p_addr[i]  <= c_addr[i*AW +: AW];
                        p_burst[i] <= c_burst[i];
                        p_bend[i]  <= c_bend[i];
                        p_first[i] <= c_first[i];
                    end else if (own[i] && pending[i] && !issued[i]) begin
                        issued[i]  <= 1'b1;     // strobe goes out this cycle
                    end else if (own[i] && pending[i] && issued[i] && m_ready) begin
                        pending[i] <= 1'b0;     // answered: release the hold
                        issued[i]  <= 1'b0;
                    end
                end
            end
        end

        wire rep_issued;
        mc_mux #(.N(N), .W(1)) mx_piss (.sel(own), .din(issued), .dout(rep_issued));

        // the port drives the owner's live strobe, or its replayed one. The
        // strobe is ONE cycle (rep_pend & ~rep_issued); the ADDRESS is held
        // for as long as the replay is outstanding.
        assign m_read  = own_read | (rep_pend & ~rep_issued);
        assign m_addr  = rep_pend ? rep_addr  : own_addr;
        assign m_burst = rep_pend ? rep_burst : own_burst;
        assign m_bend_raw = rep_pend ? rep_bend  : own_bend;
        assign who_oh  = own;
        assign m_first = rep_pend ? rep_first : own_first;
        assign c_ready = own & {N{m_ready}};
        // a deferred request is not an error any more, but it is still
        // counted so the gate can see how often the interlock fired
        assign no_token = miss;

        // ---- the interlock: TOTAL port silence ----------------------------
        // An earlier version tracked "in flight" as strobe-until-answer plus a
        // burst flag. That was not enough and the gate caught it: a burst is
        // a run of strobes (one PER WORD, each answered by its own Ready), so
        // the in-flight flag cleared between words and ownership could rotate
        // in the middle of the run -- delivering the tail of core A's burst
        // to core B. (An earlier version of this comment said a burst answers
        // ONE strobe with MANY readies; that is wrong, see MemoryController
        // states 0001/0011/0100.) The symptom was the nastiest kind: exactly 500 results,
        // all plausible, mapped multiset WRONG, and only on the burst-heavy
        // L1024 workload.
        //
        // Untagged responses cannot be attributed, so the only sound rule is
        // to move ownership when the port has been COMPLETELY silent -- no
        // strobe and no answer -- for QUIET consecutive cycles, and nothing is
        // pending. Any read or any ready restarts the count, so a streaming
        // burst can never look idle. This is deliberately conservative: it
        // trades some of the reclaimable tail for a rule that does not depend
        // on guessing the protocol's shape.
        reg [7:0] quiet_cnt;
        always @(posedge Clk) begin
            if (Reset)                     quiet_cnt <= 8'd0;
            else if (m_read || m_ready)    quiet_cnt <= 8'd0;
            else if (quiet_cnt != 8'hFF)   quiet_cnt <= quiet_cnt + 8'd1;
        end
        assign idle = (quiet_cnt >= QUIET[7:0]) & ~m_read & ~m_ready
                      & ~(|pending);
        assign cand_o  = {N{1'b0}};
        assign grant_o = {N{1'b0}};
        assign ans_addr = {AW{1'b0}};

        // synthesis translate_off
        // THE ASSUMPTION THE SINGLE PENDING SLOT RESTS ON.
        //
        // `if (miss[i] && !pending[i])` means a SECOND tokenless strobe from a
        // core that already has one latched is thrown away -- the same silent
        // drop that PREEMPT=0 does to every tokenless read, which is the whole
        // thing this mode exists to stop doing. One slot is enough only while
        // a core really does have at most one outstanding request per stream:
        // it waits for its Ready before issuing the next, and that holds
        // inside a burst too (one strobe per word, each with its own Ready).
        //
        // That is a property of the GEMA core, not of this module, so nothing
        // here enforces it -- and if a future core pipelines two requests, the
        // second vanishes and the run produces a plausible wrong answer rather
        // than an error. This design has already been bitten twice by exactly
        // that failure mode, so the assumption states itself out loud.
        integer q;
        always @(posedge Clk)
            if (!Reset)
                for (q = 0; q < N; q = q + 1)
                    if (miss[q] && pending[q]) begin
                        $display("FATAL mc_port: core %0d strobed a second read while one was still pending -- the single replay slot would silently drop it",
                                 q);
                        $finish;
                    end
        // synthesis translate_on
    end
    endgenerate

    // ---- WORK-BENDINJ-01: BurstEnd injection (F-N13) -------------------------
    // `bcnt` mirrors the reference block's BurstCounter for this channel,
    // saturated at 8: only "count after this strobe > 8", i.e. "count before
    // >= 8", is ever tested, and min(count, 8) preserves that predicate under
    // every update rule. It is updated on every strobe this port sends
    // (m_read), which is every strobe the block accepts: MAXOUT=1 never sends
    // one while the block is suspended (tb_mc_port_burst2: fired == accepted).
    generate
    if (BENDINJ != 0 && HAS_BURST != 0) begin : g_bendinj
        reg  [3:0]    bcnt;                       // shared (channel) counter
        wire          b_tcas = m_read && m_burst && !m_bend_raw && (bcnt >= 4'd8);
        wire          own_ok;                     // BENDINJ=2: requester alone would not pay
        if (BENDINJ == 2) begin : g_own
            reg  [3:0] ocnt [0:N-1];              // per-requester private counters
            reg  [3:0] w_cnt; integer oi;
            always @* begin
                w_cnt = 4'd0;
                for (oi = 0; oi < N; oi = oi + 1) if (who_oh[oi]) w_cnt = ocnt[oi];
            end
            assign own_ok = (w_cnt < 4'd8);
            always @(posedge Clk) begin
                if (Reset) begin
                    for (oi = 0; oi < N; oi = oi + 1) ocnt[oi] <= 4'd0;
                end else if (m_read) begin
                    for (oi = 0; oi < N; oi = oi + 1) if (who_oh[oi]) begin
                        if (!m_burst)                             ocnt[oi] <= m_bend_raw ? 4'd0 : ((ocnt[oi] >= 4'd8) ? 4'd8 : ocnt[oi] + 4'd1);
                        else if (ocnt[oi] >= 4'd8 && !m_bend_raw) ocnt[oi] <= 4'd1;
                        else if (m_bend_raw)                      ocnt[oi] <= 4'd0;
                        else                                      ocnt[oi] <= ocnt[oi] + 4'd1;
                    end
                end
            end
        end else begin : g_all
            assign own_ok = 1'b1;
        end
        wire inj = b_tcas && own_ok;
        assign m_bend = m_bend_raw | inj;
        always @(posedge Clk) begin
            if (Reset)             bcnt <= 4'd0;
            else if (m_read) begin
                // the block's rules, applied to what it actually receives (m_bend)
                if (!m_burst)                          bcnt <= m_bend ? 4'd0 : ((bcnt >= 4'd8) ? 4'd8 : bcnt + 4'd1);
                else if (bcnt >= 4'd8 && !m_bend)      bcnt <= 4'd1;   // pays #tCAS
                else if (m_bend)                       bcnt <= 4'd0;
                else                                   bcnt <= bcnt + 4'd1;
            end
        end
        // synthesis translate_off
        // passive counts for the report: burst words that would have paid
        // #tCAS (b_tcas) and how many of them were injected
        integer n_btcas, n_inj;
        initial begin n_btcas = 0; n_inj = 0; end
        always @(posedge Clk) if (!Reset) begin
            if (b_tcas) n_btcas = n_btcas + 1;
            if (inj)    n_inj   = n_inj + 1;
        end
        // synthesis translate_on
    end else begin : g_nobendinj
        assign m_bend = m_bend_raw;
    end
    endgenerate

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

endmodule
