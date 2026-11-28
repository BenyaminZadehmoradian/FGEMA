`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_LayerArbiter
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    Who owns a shared layer, in request order. A FIFO of
//                 requesters (MC_Queue): the head owns the layer, every other
//                 queued core is stalled. Order is arrival order, so no core
//                 can be starved by a busier neighbour.
//                 Ownership moves ONLY when the owner releases. Request and
//                 Release are one-clock pulses.
//                 Built for layers 0..2; layer 3 has no arbiter, its memory
//                 accesses go through the tagged memory ports.
//
// Dependencies:   MC_Queue
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_LayerArbiter
	#(parameter N = 3)
	 (input              Clk,
	  input              Reset,
	  input      [N-1:0] Request,
	  input      [N-1:0] Release,
	  output     [N-1:0] Owner,
	  output     [N-1:0] Stall,
	  output             Busy
    );

wire         Empty;
wire [N-1:0] Head;
wire [N-1:0] Waiting;

MC_Queue #(.N(N)) Order
	(.Clk(Clk),
	 .Reset(Reset),
	 .Enqueue(Request),
	 .Dequeue(Release),
	 .Head(Head),
	 .Waiting(Waiting),
	 .Position(),
	 .Empty(Empty));

assign Owner = Head;
assign Stall = Waiting;
assign Busy  = ~Empty;

endmodule
