//==============================================================================
//  mc_queue.v  --  an N-deep order queue, one place per core.
//
//  MCGEMA uses it for two kinds of order: who owns a shared layer (one queue
//  inside each mc_layer_arb) and the order results leave in (mc_result). The
//  memory port is NOT ordered by it in this build: with TAGGED=1, mc_port
//  arbitrates strobes itself, the layer-3 arbiter's outputs are unused and
//  synthesis removes it, so four instances remain in the netlist (mc_result,
//  arb_L0, arb_L1, arb_L2). The old design kept these orders as loose `turn_*` registers
//  written from four different places, and they drifted:
//
//      queue=1,1,0,1     three cores holding position 1
//      queue=0,0,0,0     then no cores at all, with work still pending
//
//  Here the queue is one module with one writer and a stated invariant.
//
//  THE INVARIANT
//  -------------
//      the non-zero positions are exactly 1..k, each held by one core,
//      where k is the number of queued cores.
//
//  Everything below exists to keep that true:
//
//    * a core leaves at ITS OWN position, and only the cores BEHIND it move up.
//      `if (pos[j] > 1)` - move up everyone who is not the head - is right only
//      when the head is the one leaving. It usually is; when it was not, two
//      cores ended up sharing a place and the design stopped.
//
//    * a core that is already queued does not re-enter. Re-entering would give
//      it two places, and the one it left behind would never be filled.
//
//    * departures are applied before arrivals, so a core can leave and rejoin
//      the back in the same cycle - which is what a served core does.
//
//  `enq` and `deq` are PULSES, one clock wide. A level here is what ground the
//  old queue down: its delivery block ran every clock the ready line was high
//  and advanced the queue every one of them.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_queue #(
    parameter N = 3,                    // number of cores
    // Width of a place: 0 (not queued) through N (the back of a full queue).
    // A parameter rather than a localparam because Verilog-2001 port widths
    // cannot see anything declared in the module body - and a constant
    // function declared before the port list is not legal either. Derived
    // from N, never passed in.
    parameter PW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5
)(
    input                   Clk,
    input                   Reset,
    input       [N-1:0]     enq,        // pulse: this core joins the back
    input       [N-1:0]     deq,        // pulse: this core leaves its place
    output      [N-1:0]     head,       // one-hot: the core at place 1
    output      [N-1:0]     waiting,    // in the queue but not the head
    output      [N*PW-1:0]  pos,        // every core's place, 0 = not queued
    output                  empty
);

    reg [PW-1:0] p  [0:N-1];
    reg [PW-1:0] np [0:N-1];
    // One bit wider than a place can ever be. `remain + rank + 1` is bounded
    // by N because a joining core is never counted in `remain`, but the sum is
    // formed before that argument is available to the adder, so it is given
    // room rather than relying on the bound.
    reg [PW+1:0] ahead, remain, rank, place;
    integer i, j;

    // ---- who is actually leaving, and who is actually joining --------------
    // Both judged against the CURRENT state, so neither depends on the other.
    wire [N-1:0] queued_now;
    genvar gq;
    generate
        for (gq = 0; gq < N; gq = gq + 1) begin : now
            assign queued_now[gq] = (p[gq] != {PW{1'b0}});
        end
    endgenerate

    // a deq only counts if the core is in the queue at all
    wire [N-1:0] leaving = deq & queued_now;
    // a core joins if it is not queued, or is leaving its place this cycle --
    // which is what a rotated core does: out of the front and onto the back
    // in one clock
    wire [N-1:0] joining = enq & (~queued_now | deq);

    always @(posedge Clk) begin
        if (Reset) begin
            for (i = 0; i < N; i = i + 1)
                p[i] <= {PW{1'b0}};
        end else begin
            // ---- departures: every place judged against the SAME old state -
            // A core's new place is its old place minus the number of
            // departures strictly ahead of it. That is the same answer the
            // earlier version reached, but it is reached in one step.
            //
            // The earlier version walked the departures one at a time and let
            // each one decrement the array the next one would read. Correct,
            // but every iteration DEPENDED on the previous one's writes, so
            // synthesis had to build the loop as a chain: N stages deep, each
            // an N-wide compare-and-decrement. Measured on 7k410t at N=8 that
            // came to 904 LUTs and a 9.241 ns minimum period -- 92% of a 10 ns
            // clock, in a module instantiated five times (historical MCGEMA
            // figure, not re-measured in this package; four instances survive
            // synthesis in this build, see the header). Reading only `p`
            // makes all N*N comparisons independent, so the depth is a
            // comparison plus an adder tree.
            remain = {(PW+2){1'b0}};
            for (i = 0; i < N; i = i + 1) begin
                if (leaving[i] || p[i] == {PW{1'b0}}) begin
                    np[i] = {PW{1'b0}};
                end else begin
                    ahead = {(PW+2){1'b0}};
                    for (j = 0; j < N; j = j + 1)
                        if (leaving[j] && p[j] < p[i])
                            ahead = ahead + 1'b1;
                    np[i] = p[i] - ahead[PW-1:0];
                    remain = remain + 1'b1;      // survivors, for the arrivals
                end
            end

            // ---- arrivals: at the back of whatever is left, in index order -
            // `rank` is how many lower-numbered cores joined in this same
            // cycle, so simultaneous joiners get consecutive places and no two
            // ever land on the same one.
            rank = {(PW+2){1'b0}};
            for (i = 0; i < N; i = i + 1)
                if (joining[i]) begin
                    place = remain + rank + 1'b1;
                    np[i] = place[PW-1:0];
                    rank  = rank + 1'b1;
                end

            for (i = 0; i < N; i = i + 1)
                p[i] <= np[i];
        end
    end

    // Pure combinational, one assign per core. An `always @*` that walks the
    // array with a loop variable retriggers on its own index and spins: the
    // simulation hung rather than reporting anything.
    wire [N-1:0] queued;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : expose
            assign head[g]         = (p[g] == {{(PW-1){1'b0}}, 1'b1});
            assign queued[g]       = (p[g] != {PW{1'b0}});
            assign pos[g*PW +: PW] = p[g];
        end
    endgenerate

    assign empty   = ~(|queued);
    // Everyone who is in line but not at the front. A layer arbiter turns this
    // straight into stall lines; a service queue uses it to know who is still
    // owed a turn.
    assign waiting = queued & ~head;

endmodule
