//==============================================================================
//  mc_layer_arb.v  --  who owns a shared layer, in request order.
//
//  A FIFO of requesters. The head owns the layer; everyone else queued is
//  stalled. Order is arrival order, so no core can be starved by a busier
//  neighbour.
//
//  Ownership moves ONLY when the owner releases (`rel`). A request and a
//  release are one-clock pulses; mc_queue keeps the order.
//
//  THIS BUILD: arb_L0, arb_L1 and arb_L2 in mc_top (and their group copies
//  when LAYERREP / L1REP > 1). Layer 3 has no arbiter: its memory accesses go
//  through the tagged mc_ports, which take every core's strobes per request.
//  (A preemptive variant for a layer-3 memory token, PREEMPT / IDLE_K / GRACE,
//  was removed on 2026-11-28 together with that token.)
//==============================================================================
`timescale 1 ns / 1 ps

module mc_layer_arb #(
    parameter N       = 3
)(
    input                   Clk,
    input                   Reset,

    input       [N-1:0]     req,        // pulse: core i wants the layer
    input       [N-1:0]     rel,        // pulse: core i is finished with it

    output      [N-1:0]     own,        // one-hot: who holds the layer
    output      [N-1:0]     stall,      // cores that asked and must wait
    output                  busy        // the layer is held by someone
);

    wire         empty;
    wire [N-1:0] head;
    wire [N-1:0] waiting;

    mc_queue #(.N(N)) order (
        .Clk(Clk), .Reset(Reset),
        .enq(req),
        .deq(rel),
        .head(head), .waiting(waiting), .pos(), .empty(empty));

    assign own   = head;
    assign stall = waiting;
    assign busy  = ~empty;

endmodule
