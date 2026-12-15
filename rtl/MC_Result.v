`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Result
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    Results leave in the order the cores finished.
//                 Cores finish out of order; their results must be emitted in
//                 finish order. That is the same problem as a layer's ownership
//                 order, so it is the same module: a thin shell around MC_Queue
//                 that latches each core's Payload when it finishes and hands the
//                 payloads out from the head. The place width comes from N, so a
//                 4th place cannot wrap to 0 (0 means "not queued").
//
//                 Ready/valid at the output: the head is HELD until Ready is high;
//                 the queue only dequeues on a transfer (Valid & Ready). A stalled
//                 consumer stalls the queue, so "a core cannot finish twice while
//                 queued" must be ENFORCED: Queued[i] says core i's result is
//                 still waiting here, and the top withholds the next read from a
//                 core while it is set.
//                 Study review_fgema_finish variant e (2026-12-05): Taken[i] is
//                 also an output: core i's result leaves on this clock, so the
//                 top may hand core i its next read on the same clock instead of
//                 one clock later (it cannot finish again before it is gone).
//
// Dependencies:   MC_Queue
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments: IDW = width of 1..N, 0 meaning none; PW = IDW (place width).
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Result
	#(parameter N   = 3,
	  parameter RW  = 64,
	  parameter IDW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5,
	  parameter PW  = IDW)
	 (input                 Clk,
	  input                 Reset,
	  input      [N-1:0]    Finish,
	  input      [N*RW-1:0] Payload,
	  output     [RW-1:0]   Result,
	  output                Valid,
	  input                 Ready,
	  output     [N-1:0]    Queued,
	  output     [N-1:0]    Taken
    );

wire [N-1:0]     Head;
wire [N*PW-1:0]  Place;
wire             Empty;
wire [N*RW-1:0]  ResultChain;

// A core joins when it finishes and leaves the moment its result is TAKEN.
// Both are one clock wide, as MC_Queue requires: Head & Ready is one clock per
// transfer, because the head changes the clock after it leaves.
assign Taken = Head & {N{~Empty & Ready}};

MC_Queue #(.N(N)) Order
	(.Clk(Clk),
	 .Reset(Reset),
	 .Enqueue(Finish),
	 .Dequeue(Taken),
	 .Head(Head),
	 .Waiting(),
	 .Position(Place),
	 .Empty(Empty));

genvar gi;

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		reg [RW-1:0] Hold;

		// still waiting: any core with a place, the head included
		assign Queued[gi] = (Place[gi*PW +: PW] != {PW{1'b0}}) ? 1'b1 : 1'b0;

		// latched on Finish: the core's outputs are valid only then
		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Hold <= {RW{1'b0}};
		else if(Finish[gi])
			Hold <= Payload[gi*RW +: RW];
		else
			Hold <= Hold;

		end

		// emit the head; the lowest-numbered head wins (Head is one-hot)
		if (gi == N-1) begin : Last
			assign ResultChain[gi*RW +: RW]   = (Head[gi]) ? Hold       : {RW{1'b0}};
		end
		else begin : Next
			assign ResultChain[gi*RW +: RW]   = (Head[gi]) ? Hold       : ResultChain[(gi+1)*RW +: RW];
		end
	end
endgenerate

assign Result = ResultChain[RW-1:0];
assign Valid  = ~Empty;

endmodule
