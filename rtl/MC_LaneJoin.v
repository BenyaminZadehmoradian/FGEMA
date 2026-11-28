`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_LaneJoin
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    A layer is released when BOTH its lanes have finished.
//                 A core walks a layer on two lanes, low and high, and they do
//                 not finish together: End_L and End_H are single pulses on
//                 different clocks. Per core, Seen_L / Seen_H remember a lane
//                 that already ended; Both is a one-clock pulse on the edge that
//                 completes the pair, and is the release the arbiter acts on.
//                 Clear (the core is entering the layer) forgets old ends.
//                 Why it matters: release on the FIRST lane and the next core
//                 enters while this one is still reading (two cores in a layer
//                 that serves one); release on neither and the layer is held
//                 for ever. Both failures are silent: the layer memory answers
//                 whoever asks.
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_LaneJoin
	#(parameter N = 3)
	 (input              Clk,
	  input              Reset,
	  input      [N-1:0] Clear,
	  input      [N-1:0] End_L,
	  input      [N-1:0] End_H,
	  output     [N-1:0] Both
    );

genvar gi;

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Lanes
		reg  Seen_L;
		reg  Seen_H;
		wire Have_L;
		wire Have_H;
		wire Done;

		// both lanes are in once this pulse completes what was already seen
		assign Have_L   = Seen_L | End_L[gi];
		assign Have_H   = Seen_H | End_H[gi];
		assign Done     = Have_L & Have_H;
		// one clock wide: only on the edge that completes the pair
		assign Both[gi] = Done & (End_L[gi] | End_H[gi]);

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Seen_L <= 1'b0;
		else if(Clear[gi] | Done)
			Seen_L <= 1'b0;
		else if(End_L[gi])
			Seen_L <= 1'b1;
		else
			Seen_L <= Seen_L;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Seen_H <= 1'b0;
		else if(Clear[gi] | Done)
			Seen_H <= 1'b0;
		else if(End_H[gi])
			Seen_H <= 1'b1;
		else
			Seen_H <= Seen_H;

		end
	end
endgenerate

endmodule
