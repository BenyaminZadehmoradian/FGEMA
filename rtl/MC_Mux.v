`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Mux
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    N-to-1 multiplexer of W-bit words with a one-hot select.
//                 The owner core's word is put on a shared memory port; when
//                 nobody owns it (Select = 0) the output is 0. AND-OR form: every
//                 word is masked by its own select bit and the masked words are
//                 ORed, so no core is a fallback and there is no priority.
//                 With more than one select bit set the output is the OR of
//                 those words; the arbiters that drive Select never do that.
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Mux
	#(parameter N = 3,
	  parameter W = 8)
	 (input      [N-1:0]   Select,
	  input      [N*W-1:0] DataIn,
	  output     [W-1:0]   DataOut
    );

wire [N*W-1:0] Masked;
wire [N*W-1:0] OrChain;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Words
		assign Masked[gi*W +: W] = DataIn[gi*W +: W] & {W{Select[gi]}};
		if (gi == 0) begin : First
			assign OrChain[gi*W +: W] = Masked[gi*W +: W];
		end
		else begin : Next
			assign OrChain[gi*W +: W] = OrChain[(gi-1)*W +: W] | Masked[gi*W +: W];
		end
	end
endgenerate

assign DataOut = OrChain[(N-1)*W +: W];

endmodule
