//==============================================================================
//  mc_layer_arb.v  --  who owns a shared layer, in request order.
//
//  A FIFO of requesters. The head owns the layer; everyone else queued is
//  stalled. Order is arrival order, so no core can be starved by a busier
//  neighbour.
//
//  PREEMPT = 0  (default, historical behaviour)
//  -------------------------------------------
//  Ownership moves ONLY when the owner releases (`rel`). For the layer that
//  also carries the external memory port this is very coarse: the owner
//  keeps the port across its whole layer-3 stage, including the pure-compute
//  tail after its last read.
//
//  PREEMPT = 1  (episode arbitration, RSP-008 experiment)
//  ------------------------------------------------------
//  The head is ROTATED to the back when all of the following hold:
//      * the port says `port_idle` -- nothing in flight, no burst open,
//        nothing pending (mc_port's interlock; moving ownership at any other
//        moment would misroute an untagged response);
//      * it has been idle for IDLE_K consecutive cycles;
//      * somebody else is waiting.
//
//  IDLE_K is the whole trick. The measured tail (idle AFTER a core's last
//  access, ~12 cycles per tenure) is reclaimable; the measured gap (idle
//  BETWEEN two accesses of the same episode, ~2 cycles) is NOT -- the owner
//  still needs the port and taking it away would cost more than it saves.
//  A threshold separates them without needing to see the future.
//
//  Rotation is deq+enq of the same core in one cycle: mc_queue removes it,
//  compacts, then appends it at the back. It keeps its request alive (its
//  read is latched in mc_port and replays when it owns again) and FIFO order
//  guarantees it comes back, so nothing is lost and nobody starves.
//
//  THIS BUILD: arb_L0, arb_L1 and arb_L2 are built with PREEMPT=0. The
//  layer-3 / memory-port arbiter (arb_L3) is instantiated in mc_top, but with
//  TAGGED=1 its outputs are unused and synthesis removes it; mc_port arbitrates
//  the memory strobes itself.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_layer_arb #(
    parameter N       = 3,
    parameter PREEMPT = 0,
    parameter IDLE_K  = 4,
    parameter GRACE   = 0       // min cycles a new owner is safe from rotation
)(
    input                   Clk,
    input                   Reset,

    input       [N-1:0]     req,        // pulse: core i wants the layer
    input       [N-1:0]     rel,        // pulse: core i is finished with it
    input                   port_idle,  // mc_port interlock (PREEMPT only)

    output      [N-1:0]     own,        // one-hot: who holds the layer
    output      [N-1:0]     stall,      // cores that asked and must wait
    output                  busy,       // the layer is held by someone
    output                  rotated     // a preemption happened this cycle
);

    wire         empty;
    wire [N-1:0] head;
    wire [N-1:0] waiting;
    wire [N-1:0] rot;

    mc_queue #(.N(N)) order (
        .Clk(Clk), .Reset(Reset),
        .enq(req | rot),            // rotation re-enters at the back
        .deq(rel | rot),            // ... after leaving its place
        .head(head), .waiting(waiting), .pos(), .empty(empty));

    generate
    if (PREEMPT == 0) begin : g_static
        assign rot     = {N{1'b0}};
        assign rotated = 1'b0;
    end else begin : g_rotate
        // How long the port has been quiet with somebody waiting.
        //
        // WORK-RTL-02: with IDLE_K == 0 -- the measured best setting, and the
        // generator's default since Q-PERF-DEFAULT-01 -- the test below is
        // `idle_cnt >= 0`, which is true on every cycle whatever the counter
        // holds. The counter is then DEAD: an 8-bit register per layer, four
        // layers per core group, feeding a tautology. Synthesis would have to
        // prove that for itself; saying it here means the netlist never
        // contains it, and a reader is not left wondering what it gates.
        wire idle_long;
        if (IDLE_K == 0) begin : g_nowait
            assign idle_long = 1'b1;
        end else begin : g_wait
            reg [7:0] idle_cnt;
            always @(posedge Clk) begin
                if (Reset)                      idle_cnt <= 8'd0;
                else if (!port_idle || empty)   idle_cnt <= 8'd0;
                else if (idle_cnt != 8'hFF)     idle_cnt <= idle_cnt + 8'd1;
            end
            assign idle_long = (idle_cnt >= IDLE_K[7:0]);
        end
        // A newly granted owner needs a moment to REACH the port. Without a
        // grace period the token is handed on again the very next cycle --
        // `port_idle` is still true, because the new owner has not had time to
        // strobe anything -- so with N cores the token spins round the queue
        // once every N cycles and the core that wanted it keeps missing. The
        // measured symptom is deferrals: reads latched and replayed rather than
        // served, 538 of them at L168 with no grace at all.
        //
        // GRACE stops the spin: after a rotation nothing may rotate again for
        // GRACE cycles, which is long enough for the new owner to issue. It
        // costs nothing when the new owner is genuinely idle too, because the
        // token was worthless in those cycles anyway.
        reg [7:0] grace_cnt;
        wire fire = port_idle && idle_long && (|waiting)
                    && !(|rel)                // never fight a real release
                    && (grace_cnt == 8'd0);
        always @(posedge Clk) begin
            if (Reset)                   grace_cnt <= 8'd0;
            else if (fire)               grace_cnt <= GRACE[7:0];
            else if (grace_cnt != 8'd0)  grace_cnt <= grace_cnt - 8'd1;
        end
        assign rot     = fire ? head : {N{1'b0}};
        assign rotated = fire;
    end
    endgenerate

    assign own   = head;
    assign stall = waiting;
    assign busy  = ~empty;

endmodule
