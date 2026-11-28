//==============================================================================
//  mc_port.v  --  one external memory channel, shared by N requesters.
//
//  GEMA's memory interface is a one-clock strobe carrying its address and
//  burst control in the same cycle, answered later by an UNTAGGED Ready. The
//  port therefore arbitrates per strobe and keeps an in-order record of who
//  was issued, so each answer goes back to the requester it belongs to:
//
//    * a strobe that is not granted on its edge is LATCHED and replayed later;
//      the requester cannot tell the difference, it simply waits for its Ready
//      a little longer;
//    * at most ONE request is in flight: the reference memory block is
//      blocking (it suspends for #tCAS and then answers), so a second strobe
//      while it is busy would be lost -- measured: two or four in flight stall
//      the system simulation;
//    * between strobes the port keeps presenting the address of the request
//      in flight, because the block reads Memory[Address] only after #tCAS;
//    * each requester's last answer is held until its next one, because GEMA
//      consumes MemData after the Ready edge, not on it.
//
//  Removed 2026-11-28 (each measured at NC = 4, L = 1024, 500 reads): the
//  untagged token modes (PREEMPT, QUIET, TAGGED = 0), more than one request in
//  flight (MAXOUT), the burst locks (LOCK 1/2/3, GL_CAP, GL_SLACK, HAS_BURST:
//  49,614 clocks without a lock, 50,097..59,286 with one), the bank-aware
//  tie-break (BANKAWARE) and the duplicated grant decode (GRANTDUP: same
//  clocks, no Fmax gain over 8 seeds).
//==============================================================================
`timescale 1 ns / 1 ps

module mc_port #(
    parameter N       = 3,              // number of cores
    parameter AW      = 25,             // address width
    parameter DW      = 66,             // data width
    // WORK-ARB-02 (lane pairing). GEMA drives its Low and High
    // lanes as a pair and a core proceeds only when BOTH answers are back;
    // two ports arbitrating independently hand a core one lane now and the
    // other a round later (measured: 34.9% of core time at NC=8 spent with
    // exactly one lane answered, 2.2% at NC=1). PAIR=1 makes this port the
    // LEADER: among eligible cores it prefers those also eligible on the peer
    // port (`peer_cand`). PAIR=2 makes it the FOLLOWER: if the leader's grant
    // (`peer_grant`) is eligible here it is taken as-is, else own arbitration.
    parameter PAIR    = 0,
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
    // The requesters never see m_bend; answers and data are untouched. mc_top
    // passes it to the genome ports only.
    // NOTE 2026-09-26 (owner): BENDINJ gives BurstEnd a new meaning on the
    // frozen hardware<->DRAM interface and is FORBIDDEN; it stays only so the
    // published numbers remain reproducible. Do not combine it with anything.
    parameter BENDINJ = 0
)(
    input                   Clk,
    input                   Reset,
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

    output      [N-1:0]     no_token,   // strobed, not granted, nothing latched yet

    // WORK-ARB-02 lane pairing (tie peer_cand high, peer_grant
    // low and leave the outputs on dummy wires when unpaired)
    input       [N-1:0]     peer_cand,  // the peer port's eligible set this edge
    input       [N-1:0]     peer_grant, // the leader's grant this edge (follower)
    output      [N-1:0]     cand_o,     // this port's eligible set this edge
    output      [N-1:0]     grant_o,    // this port's grant this edge

    // WORK-LANESHARE-01 (read-only). The address of the request
    // this port is currently answering, i.e. the one at the head of the
    // in-order record. Nothing inside the port reads it and no behaviour
    // depends on it; it exists because the interface answers with an UNTAGGED
    // Ready, so anything outside the port that wants to know which request an
    // answer belongs to cannot work it out. m_addr is NOT that answer: on a
    // cycle that both pops an answer and fires a new strobe, m_addr already
    // carries the NEW request's address.
    output      [AW-1:0]    ans_addr
);

    localparam SW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5;

    // WORK-BENDINJ-01: the BurstEnd the port drives, and who is strobing
    // (one-hot; only read by BENDINJ=2). m_bend itself is assigned below.
    wire          m_bend_raw;
    wire [N-1:0]  who_oh;

    // ---- who may issue THIS cycle -------------------------------------
    // A core competes with a live strobe when it has nothing pending, or
    // with a latched replay it has not yet been granted.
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

    // ---- the in-order record of who was issued --------------------------
    // room is judged AFTER this edge's pop: the answer leaving now frees
    // its slot for the strobe arriving now (with one in flight that is the
    // difference between zero-gap reads and a one-cycle bubble per read)
    wire [SW:0]   nout_ap = nout - (pop_now ? {{SW{1'b0}}, 1'b1} : {(SW+1){1'b0}});

    // one request in flight: a strobe may fire only when nothing else is
    // (after this edge's pop)
    wire          room  = (nout_ap == {(SW+1){1'b0}});
    // the eligible set: wants, and there is room
    // WORK-XDISPATCH-01: PAIR=3 is EXCLUDE -- `peer_grant` names requesters
    // the OTHER channel has just granted or owns, and they are not eligible
    // here; a strobe of theirs this port latched earlier is cancelled
    // below, so one request is served by exactly one channel. PAIR=3 never
    // follows and never prefers (mc_portpool ties peer_cand high).
    wire [N-1:0]  xcl   = (PAIR == 3) ? peer_grant : {N{1'b0}};
    wire [N-1:0]  elig  = want & {N{room}} & ~xcl;
    assign cand_o = elig;

    // ---- WORK-ARB-02: the pool to arbitrate over ---------------------------
    // leader (PAIR=1) and follower (PAIR=2) both prefer cores that are
    // eligible on BOTH lanes; with PAIR=0 the pool is simply `elig`.
    wire [N-1:0]  pref  = elig & peer_cand;
    wire [N-1:0]  paired = (PAIR != 0 && (|pref)) ? pref : elig;
    // N1: among whatever the pairing rule left, prefer the requesters whose
    // current strobe is NOT part of a burst.
    wire [N-1:0]  rnd   = paired & ~c_burst;
    wire [N-1:0]  pool  = (RANDFIRST != 0 && (|rnd)) ? rnd : paired;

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
    // index of the granted core, for the record and the fairness pointer
    reg  [SW-1:0] choice_f; integer kf;
    always @* begin
        choice_f = {SW{1'b0}};
        for (kf = N - 1; kf >= 0; kf = kf - 1) if (grant[kf]) choice_f = kf;
    end
    wire          pop   = pop_now;
    wire [SW-1:0] head  = fifo[0];
    wire [N-1:0]  head_oh = freeing;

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
    generate
    genvar gg;
    for (gg = 0; gg < N; gg = gg + 1) begin : flat
        assign p_addr_flat[gg*AW +: AW] = p_addr[gg];
    end
    endgenerate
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
    // of the record (the one in flight). With one in flight that is the only
    // request the block can be serving.
    wire [AW-1:0] head_addr = p_addr[fifo[0]];
    assign ans_addr = head_addr;
    assign m_read  = fire;
    wire [AW-1:0] g_addr_sel = g_pend ? g_paddr : g_caddr;
    assign m_addr  = fire ? g_addr_sel : head_addr;
    assign m_burst = g_pend ? g_pburst : g_cburst;
    assign m_bend_raw = g_pend ? g_pbend  : g_cbend;
    assign who_oh  = grant;
    assign m_first = g_pend ? g_pfirst : g_cfirst;

    // the answer goes to whoever is at the head of the record
    assign c_ready  = head_oh & {N{pop}};
    assign no_token = c_read & ~grant & ~pending;   // deferred this cycle

    always @(posedge Clk) begin
        if (Reset) begin
            pending <= {N{1'b0}}; issued <= {N{1'b0}};
            p_burst <= {N{1'b0}}; p_bend <= {N{1'b0}}; p_first <= {N{1'b0}};
            for (i = 0; i < N; i = i + 1) begin p_addr[i] <= {AW{1'b0}}; fifo[i] <= {SW{1'b0}}; hold[i] <= {DW{1'b0}}; end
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
                if (c_read[i] && !grant[i] && !busy[i] && !xcl[i]) begin
                    pending[i] <= 1'b1; issued[i] <= 1'b0;
                    p_addr[i]  <= c_addr[i*AW +: AW];
                    p_burst[i] <= c_burst[i]; p_bend[i] <= c_bend[i]; p_first[i] <= c_first[i];
                end
                if (grant[i]) begin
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
        end
    end

    // ---- WORK-BENDINJ-01: BurstEnd injection (F-N13) -------------------------
    // `bcnt` mirrors the reference block's BurstCounter for this channel,
    // saturated at 8: only "count after this strobe > 8", i.e. "count before
    // >= 8", is ever tested, and min(count, 8) preserves that predicate under
    // every update rule. It is updated on every strobe this port sends
    // (m_read), which is every strobe the block accepts: with one request in
    // flight the port never sends
    // one while the block is suspended (tb_mc_port_burst2: fired == accepted).
    generate
    if (BENDINJ != 0) begin : g_bendinj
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
    end else begin : g_nobendinj
        assign m_bend = m_bend_raw;
    end
    endgenerate

    // live on the Ready edge, then the held copy until the next
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : lanes
            assign c_data[g*DW +: DW] = c_ready[g] ? m_data : hold[g];
        end
    endgenerate

endmodule
