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
//  clocks, no Fmax gain over 8 seeds), lane pairing (PAIR), random-first
//  arbitration (RANDFIRST: 49,551 vs 49,556) and BurstEnd injection (BENDINJ,
//  forbidden: it changes BurstEnd on the frozen hardware <-> DRAM interface).
//==============================================================================
`timescale 1 ns / 1 ps

module mc_port #(
    parameter N       = 3,              // number of cores
    parameter AW      = 25,             // address width
    parameter DW      = 66,             // data width
    // WORK-XDISPATCH-01 (mc_portpool, mc_top POOL=2). EXCLUDE=1: `peer_grant`
    // names requesters the OTHER channel has just granted or owns; they are not
    // eligible here, and a strobe of theirs this port latched earlier is
    // cancelled, so one request is served by exactly one channel.
    parameter EXCLUDE = 0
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

    // WORK-XDISPATCH-01 (EXCLUDE=1 only; tie low otherwise)
    input       [N-1:0]     peer_grant, // requesters the other channel granted or owns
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
    // WORK-XDISPATCH-01 (EXCLUDE=1): requesters the other channel took
    wire [N-1:0]  xcl   = (EXCLUDE != 0) ? peer_grant : {N{1'b0}};
    wire [N-1:0]  elig  = want & {N{room}} & ~xcl;

    wire [N-1:0]  pool  = elig;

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

    wire [N-1:0]  grant = any ? ({{(N-1){1'b0}}, 1'b1} << choice) : {N{1'b0}};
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
    assign m_bend  = g_pend ? g_pbend  : g_cbend;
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
                // WORK-XDISPATCH-01 (EXCLUDE=1): the other channel took it --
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


    // live on the Ready edge, then the held copy until the next
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : lanes
            assign c_data[g*DW +: DW] = c_ready[g] ? m_data : hold[g];
        end
    endgenerate

endmodule
