`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Start
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    Releases the N cores one after another, not all at once.
//                 Core 0 starts when a complete read is held in its buffer
//                 (InputReady); core i waits until core i-1 reaches layer 1
//                 (Start_L1[i-1]), so the cores enter the memory system spread
//                 out instead of colliding on their first access.
//                 One Start pulse per core is enough: after a read ends, GEMA's
//                 ReadChunkHandling returns to 4'b0001 (waiting for
//                 InputDataReady), not to idle 4'b0000, which is the only state
//                 that waits for Start.
//                 Generated per core, so every core has its trigger (the old
//                 hand-written chain never drove the fourth core's start).
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Start
	#(parameter N = 3)
	 (input                Clk,
	  input                Reset,
	  input                InputReady,
	  input      [N-1:0]   Start_L1,
	  output reg [N-1:0]   Start
    );

reg  [N-1:0] Pending;
wire [N-1:0] Trigger;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		if (gi == 0) begin : First
			assign Trigger[gi] = InputReady;
		end
		else begin : Next
			assign Trigger[gi] = Start_L1[gi-1];
		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Pending[gi] <= 1'b1;
		else if(Trigger[gi])
			Pending[gi] <= 1'b0;
		else
			Pending[gi] <= Pending[gi];

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Start[gi] <= 1'b0;
		else
			Start[gi] <= Pending[gi] & Trigger[gi];

		end
	end
endgenerate

endmodule
