//==============================================================================
//  mc_result.v  --  results leave in the order the cores finished.
//
//  Cores finish out of order and their results must be emitted in finish order.
//  This is the SAME problem as a layer's ownership order (mc_layer_arb; the
//  memory service order also used it before tagged ports -- in this build,
//  TAGGED=1, mc_port orders memory itself), so it is the same
//  module: mc_result is a thin shell around mc_queue that latches each core's
//  payload when it finishes and hands the payloads out from the head.
//
//  WHAT THIS REPLACES
//  ------------------
//  ~147 lines in Top.v that enumerated every pair of cores twice:
//
//      if ((turn_c2 == 2'b01) && (turn_c3 == 2'b10) ||
//          (turn_c3 == 2'b01) && (turn_c2 == 2'b10)) turn_c1 = 2'b11;
//      else if ...
//
//  once to work out a finishing core's place, and again to serve the head. Both
//  halves are counting, and counting does not care how many cores there are.
//  Two things that code could not represent:
//
//    * a fourth place - `turn_c<i>` was two bits, so place 4 wrapped to 0,
//      which is the encoding for "not queued": the core vanished from its own
//      queue.
//    * a fourth core id - `Core` was two bits carrying 01/10/11, and the
//      testbench dispatches on it to decide which READ a result belongs to.
//
//  Here both widths come from N.
//
//  IMP-OUT-01 (WORK-RTL-02): READY/VALID AT THE OUTPUT
//  --------------------------------------------------
//  `valid` used to be a fire-and-forget pulse train: whoever was downstream
//  had to take a result on the cycle it appeared. Now the head is HELD until
//  `ready` is high -- the queue only dequeues on a transfer (valid & ready).
//  A stalled consumer therefore stalls the queue, and that turns the silent
//  assumption below ("a core cannot finish twice while queued") from a fact
//  about timing into something the design must ENFORCE: `queued[i]` says
//  core i's result is still waiting, and mc_top withholds the next read from
//  a core while it is set. The translate_off check stays as the tripwire.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_result #(
    parameter N   = 3,                  // number of cores
    parameter RW  = 64,                 // width of one core's result payload
    // Core id wide enough for 1..N, with 0 meaning "no result this cycle".
    parameter IDW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5,
    parameter PW  = IDW
)(
    input                   Clk,
    input                   Reset,

    input       [N-1:0]     finish,     // pulse: core i has a result ready
    input       [N*RW-1:0]  payload,    // core i's result, valid with finish[i]

    output      [IDW-1:0]   core_id,    // 1..N, or 0 when nothing is emitted
    output      [RW-1:0]    result,
    output                  valid,      // a result is on offer (held until ready)
    input                   ready,      // the consumer takes it this cycle
    output      [N-1:0]     queued      // core i's result is still waiting here
);

    // ---- the order queue -------------------------------------------------
    wire [N-1:0]    head;
    wire [N*PW-1:0] place;
    wire            empty;

    // A core joins when it finishes and leaves the moment its result is
    // TAKEN (valid & ready). Both are one clock wide, which is what mc_queue
    // requires: a level here would advance the queue on every clock it
    // stayed high -- and `head & ~empty & ready` is exactly one clock per
    // transfer, because the head changes the clock after it leaves.
    mc_queue #(.N(N)) order (
        .Clk(Clk), .Reset(Reset),
        .enq(finish),
        .deq(head & {N{~empty & ready}}),
        .head(head), .pos(place), .empty(empty));

    // still waiting: any core with a place, the head included
    genvar q;
    generate
        for (q = 0; q < N; q = q + 1) begin : wait_q
            assign queued[q] = (place[q*PW +: PW] != {PW{1'b0}});
        end
    endgenerate

    // ---- payload hold ----------------------------------------------------
    // Latched on finish, because the core's outputs are valid only then. The
    // old design latched into six separate `*_c<i>_reg` registers per core.
    reg [RW-1:0] hold [0:N-1];
    integer i;
    always @(posedge Clk) begin
        for (i = 0; i < N; i = i + 1)
            if (finish[i])
                hold[i] <= payload[i*RW +: RW];
    end

    // ---- emit the head ---------------------------------------------------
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

    // synthesis translate_off
    // AN ASSUMPTION NOTHING WAS CHECKING.
    //
    // mc_queue deliberately ignores a core that is already queued -- entering
    // twice would give it two places and the one it left behind would never
    // be filled. That rule is right for the queue. Here it has a second
    // consequence nobody wrote down: if a core finishes AGAIN while its
    // previous result is still waiting to be emitted, the queue keeps the one
    // place, `hold[i]` is overwritten by the new payload, and the earlier
    // result is gone. No signal reports it and the counts still add up.
    //
    // Without backpressure it could not happen -- a read takes thousands of
    // cycles and the queue drained one result per clock. With `ready`
    // (IMP-OUT-01) the queue can stall arbitrarily long, so mc_top now holds
    // a core's next read back while `queued[i]` is set; this check is the
    // tripwire that the hold is really there, and it fails loudly rather
    // than losing a result that still looks like a complete run.
    integer f;
    always @(posedge Clk)
        if (!Reset)
            for (f = 0; f < N; f = f + 1)
                if (finish[f] && place[f*PW +: PW] != {PW{1'b0}}) begin
                    $display("FATAL mc_result: core %0d finished again while still queued at place %0d -- its earlier result would be silently overwritten",
                             f, place[f*PW +: PW]);
                    $finish;
                end
    // synthesis translate_on

endmodule
