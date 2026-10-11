//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA_Controller.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA_Controller.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other change: the code is GEMA's.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    15:18:54 12/08/2021 
// Design Name: 
// Module Name:    LISA_Controller 
// Project Name: 
// Target Devices: 
// Tool versions: 
// Description: 
//
// Dependencies: 
//
// Revision: 
// Revision 0.01 - File Created
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////
module LISA_Controller
	 (input      Clk,
	  input      Reset,
	  input      Start,
	  input      RangeViolation_L0,
      input      RangeViolation_L1,
      input      RangeViolation_L2,
      input      RangeViolation_L3,
	  input      Corrected_L0,
      input      Corrected_L1,
      input      Corrected_L2,
      input      Corrected_L3,
	  output reg ArrayReady_L,
	  output reg ArrayReady_H,
	  output reg Init,
	  output reg Start_L0,
	  output reg Start_L1,
	  output reg Start_L2,
	  output reg Start_L3,
	  output reg LoadMB_L0,
	  output reg LoadMB_L1,
	  output reg LoadMB_L2,
	  output reg LoadMB_L3,
	  output reg RangeViolation,
	  output reg Corrected
    );	


reg [3:0] P_State;
reg [3:0] N_State;


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end

always @ (P_State, Start, Corrected_L0, Corrected_L1, Corrected_L2, Corrected_L3, RangeViolation_L0, RangeViolation_L1, RangeViolation_L2, RangeViolation_L3) begin

	{Init,Start_L0,Start_L1,Start_L2,Start_L3,LoadMB_L0,LoadMB_L1,LoadMB_L2,LoadMB_L3,Corrected,RangeViolation} <= {11{1'b0}};

	case(P_State)
		4'b0000: begin
			if(Start) begin
				Init    <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			LoadMB_L0 <= 1'b1;
			N_State   <= 4'b0010;
		end
		4'b0010: begin
			Start_L0 <= 1'b1;
			if(RangeViolation_L0) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0011;
		end
		4'b0011: begin
			if(RangeViolation_L0) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L0) begin
				LoadMB_L1 <= 1'b1;
				N_State   <= 4'b0100;
			end
			else
				N_State <= 4'b0011;
		end
		4'b0100: begin
			Start_L1 <= 1'b1;
			if(RangeViolation_L1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0101;
		end
		4'b0101: begin
			if(RangeViolation_L1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L1) begin
				LoadMB_L2 <= 1'b1;
				N_State   <= 4'b0110;
			end
			else
				N_State <= 4'b0101;
		end
		4'b0110: begin
			Start_L2 <= 1'b1;
			if(RangeViolation_L2) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0111;
		end
		4'b0111: begin
			if(RangeViolation_L2) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L2) begin
				LoadMB_L3 <= 1'b1;
				N_State   <= 4'b1000;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			Start_L3 <= 1'b1;
			if(RangeViolation_L3) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b1001;
		end
		4'b1001: begin
			if(RangeViolation_L3) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L3) begin
				Corrected <= 1'b1;
				N_State   <= 4'b0000;
			end
			else
				N_State <= 4'b1001;
		end
		default:
			N_State <= 4'b0000;
	endcase
end

endmodule
