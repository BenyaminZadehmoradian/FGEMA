//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// RightMost.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own RightMost.v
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
// Create Date:    15:50:45 11/04/2021 
// Design Name: 
// Module Name:    RightMost 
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
module RightMost #(parameter ADW = 66, parameter AIW = 8)
	(input                Clk,
	 input                Reset,
	 input                Enable,
	 input      [ADW-1:0] ArrayData,
     input      [ADW-1:0] InputData,
	 input      [AIW-1:0] StartIndex_In,
	 input      [AIW-1:0] EndIndex_In,
	 input      [AIW-1:0] Middle_In,
	 output reg [AIW-1:0] StartIndex_Out,
	 output reg [AIW-1:0] EndIndex_Out,
	 output reg [AIW-1:0] Middle
    );

wire [AIW-1:0] Middle_L;
wire [AIW-1:0] Middle_R;
wire [AIW-1:0] Start_R;
wire [AIW-1:0] End_R;
wire [AIW-1:0] Start_L;
wire [AIW-1:0] End_L;
wire [AIW-1:0] MiddleIndex;
wire [AIW-1:0] StartIndex;
wire [AIW-1:0] EndIndex;


assign Start_L  = StartIndex_In;
assign End_L    = Middle_In - 1;
assign Middle_L = (Start_L + End_L + 1)>>1'b1;

assign Start_R  = Middle_In;
assign End_R    = EndIndex_In;
assign Middle_R = (Start_R + End_R + 1)>>1'b1;

//assign StartIndex_Out = (Enable) ? ((ArrayData>InputData) ? (Start_L)  : (Start_R) ) : StartIndex_In;
//assign EndIndex_Out   = (Enable) ? ((ArrayData>InputData) ? (End_L)    : (End_R)   ) : EndIndex_In;
//assign Middle         = (Enable) ? ((ArrayData>InputData) ? (Middle_L) : (Middle_R)) : Middle_In;

assign StartIndex  = (ArrayData>InputData) ? (Start_L)  : (Start_R) ;
assign EndIndex    = (ArrayData>InputData) ? (End_L)    : (End_R)   ;
assign MiddleIndex = (ArrayData>InputData) ? (Middle_L) : (Middle_R);


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	StartIndex_Out <= {(AIW){1'b0}};
else if(Enable)
	StartIndex_Out <= StartIndex;
else
	StartIndex_Out <= StartIndex_Out;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	EndIndex_Out <= {(AIW){1'b0}};
else if(Enable)
	EndIndex_Out <= EndIndex;
else
	EndIndex_Out <= EndIndex_Out;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Middle <= {(AIW){1'b0}};
else if(Enable)
	Middle <= MiddleIndex;
else
	Middle <= Middle;

end

endmodule
