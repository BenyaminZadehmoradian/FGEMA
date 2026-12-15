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
// Description:    Starts each core once, when its own buffer first holds a
//                 complete read (InputReady[i]). The buffer is complete only
//                 after the configuration is accepted, so NumOfReads is valid
//                 when the core loads it. Study review_fgema_start variant b:
//                 no chain between cores (the old rule waited for core i-1 to
//                 reach layer 1).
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
	  input      [N-1:0]   InputReady,
	  output reg [N-1:0]   Start
    );

reg  [N-1:0] Pending;
wire [N-1:0] Trigger;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		assign Trigger[gi] = InputReady[gi];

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
