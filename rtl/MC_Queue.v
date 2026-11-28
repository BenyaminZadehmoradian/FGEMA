`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Queue
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    N-deep order queue, one place per core. Used for who owns a
//                 shared layer (inside each MC_LayerArbiter) and for the order
//                 results leave in (MC_Result). The memory port is NOT ordered
//                 by it.
//
//                 Invariant: the non-zero positions are exactly 1..k, each held
//                 by one core, where k is the number of queued cores. To keep it:
//                 * a core leaves at ITS OWN position and only the cores BEHIND
//                   it move up (moving up "everyone not the head" is right only
//                   when the head leaves; otherwise two cores share a place);
//                 * a core that is already queued does not re-enter (it would
//                   hold two places and one would never be filled);
//                 * departures are applied before arrivals, so a core can leave
//                   and rejoin the back in the same cycle (a served core does).
//
//                 Enqueue and Dequeue are PULSES, one clock wide. A level would
//                 advance the queue on every clock it stays high.
//
//                 A core's new place is its old place minus the departures
//                 strictly ahead of it, all judged against the same old state,
//                 so the N*N comparisons are independent (depth = compare plus
//                 adder chain, not an N-stage decrement chain). Arrivals go to
//                 the back of what is left, in index order: Rank = joiners with
//                 a lower index this cycle, so no two land on the same place.
//                 Sums are PW+2 bits wide: formed before the bound (<= N) holds.
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments: PW is derived from N, never passed in (a parameter, not a
//                      localparam, because port widths cannot see the body).
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Queue
	#(parameter N  = 3,
	  parameter PW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5)
	 (input                 Clk,
	  input                 Reset,
	  input      [N-1:0]    Enqueue,
	  input      [N-1:0]    Dequeue,
	  output     [N-1:0]    Head,
	  output     [N-1:0]    Waiting,
	  output reg [N*PW-1:0] Position,
	  output                Empty
    );

wire [N-1:0]          Queued;
wire [N-1:0]          Leaving;
wire [N-1:0]          Joining;
wire [N-1:0]          Survive;
wire [N*N*(PW+2)-1:0] AheadChain;
wire [N*(PW+2)-1:0]   RemainChain;
wire [N*(PW+2)-1:0]   Rank;
wire [PW+1:0]         Remain;
wire [N*PW-1:0]       NextPosition;

genvar gi;
genvar gj;

// ---- who is leaving and who is joining, both judged against the current state
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		assign Queued[gi]  = (Position[gi*PW +: PW] != {PW{1'b0}}) ? 1'b1 : 1'b0;
		assign Head[gi]    = (Position[gi*PW +: PW] == {{(PW-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
	end
endgenerate

// a Dequeue counts only if the core is queued at all
assign Leaving = Dequeue & Queued;
// a core joins if it is not queued, or leaves its place this cycle (front to back)
assign Joining = Enqueue & (~Queued | Dequeue);
assign Survive = Queued & ~Leaving;

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Places
		// departures strictly ahead of core gi
		for (gj = 0; gj < N; gj = gj + 1) begin : Ahead
			if (gj == 0) begin : First
				assign AheadChain[(gi*N+gj)*(PW+2) +: PW+2] =
					{{(PW+1){1'b0}},{(Leaving[gj] & (Position[gj*PW +: PW] < Position[gi*PW +: PW]))}};
			end
			else begin : Next
				assign AheadChain[(gi*N+gj)*(PW+2) +: PW+2] = AheadChain[(gi*N+gj-1)*(PW+2) +: PW+2] +
					{{(PW+1){1'b0}},{(Leaving[gj] & (Position[gj*PW +: PW] < Position[gi*PW +: PW]))}};
			end
		end

		// survivors (for the arrivals) and joiners with a lower index (the rank)
		if (gi == 0) begin : First
			assign RemainChain[gi*(PW+2) +: PW+2] = {{(PW+1){1'b0}},{Survive[gi]}};
			assign Rank[gi*(PW+2) +: PW+2]        = {(PW+2){1'b0}};
		end
		else begin : Next
			assign RemainChain[gi*(PW+2) +: PW+2] = RemainChain[(gi-1)*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{Survive[gi]}};
			assign Rank[gi*(PW+2) +: PW+2]        = Rank[(gi-1)*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{Joining[gi-1]}};
		end
	end
endgenerate

assign Remain = RemainChain[(N-1)*(PW+2) +: PW+2];

// ---- next place: joiners at the back, survivors move up, the rest leave
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Next
		wire [PW+1:0] Place;
		assign Place = Remain + Rank[gi*(PW+2) +: PW+2] + {{(PW+1){1'b0}},{1'b1}};
		assign NextPosition[gi*PW +: PW] = (Joining[gi]) ? Place[PW-1:0] :
		                                   (Survive[gi]) ? (Position[gi*PW +: PW] - AheadChain[(gi*N+N-1)*(PW+2) +: PW]) :
		                                                   {PW{1'b0}};
	end
endgenerate

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Position <= {(N*PW){1'b0}};
else
	Position <= NextPosition;

end

assign Empty   = ~(|Queued);
// in line but not at the front: an arbiter turns this into stall lines
assign Waiting = Queued & ~Head;

endmodule
