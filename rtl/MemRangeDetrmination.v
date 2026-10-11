//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// MemRangeDetrmination.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own MemRangeDetrmination.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#2 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    21:39:15 11/05/2021 
// Design Name: 
// Module Name:    MemRangeDetrmination 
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
module MemRangeDetrmination #(parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                DetermineRange,
	 input                SP,
	 input      [MIW-1:0] Prediction,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
     output reg [MIW-1:0] Low_Bound,
     output reg [MIW-1:0] High_Bound,
	 output               RangeViolation,
	 output reg           RangeReady
    );

reg  [2:0]     P_State;
reg  [2:0]     N_State;
reg            LoadLH;
reg            LoadOut;
reg            LoadP; 
reg            LoadLHB;
reg  [MIW-1:0] Low_B;
reg  [MIW-1:0] High_B;
reg  [MIW-1:0] PredictionReg;
reg  [MIW-1:0] LBReg;
reg  [MIW-1:0] HBReg;
wire [MIW-1:0] LB;
wire [MIW-1:0] HB;
wire [MIW-1:0] L_Bound;
wire [MIW-1:0] H_Bound;
wire           RangeVio;
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (5 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01. Same as CHANGE #2 of MemRangeDetermination_L3.v: `assign S3`/`assign B3` below drive
// names that were never declared. Both right-hand sides are `? 1'b1 : 1'b0`,
// so a 1-bit wire is exactly what was already being inferred.
wire           S3;
wire           B3;
//===== MCGEMA CHANGE #2 END =====

assign RangeViolation = ((L_Bound>N) | (H_Bound>N)) ? 1'b1 : 1'b0;

//assign Range3 = {{(MIW-ERW){1'b0}},7'b1000100};
//assign NRange3Sub = 24'b100110001001011000111011;     // N - Range3 = 24'b100110001001011000111011
assign S3     = (PredictionReg <= Range3) ? 1'b1 : 1'b0;
assign B3     = (PredictionReg > NRange3Sub) ? 1'b1 : 1'b0;
//assign Low_B  = Prediction - Range3;
//assign High_B = Prediction + Range3;

assign LB  = S3 ? (B3 ? ({MIW{1'bZ}}) : ({{(MIW-1){1'b0}},1'b0})) : (Low_B);
assign HB  = B3 ? (S3 ? ({MIW{1'bZ}}) : N) : (High_B);  // N = 24'b100110001001011001111111

assign L_Bound  = SP ? LBReg         : Prediction;
assign H_Bound  = SP ? Prediction    : HBReg;


always @ (posedge Reset, posedge Clk) begin

if(Reset)
	PredictionReg <= {MIW{1'b0}};
else if(LoadP)
	PredictionReg <= Prediction;
else
	PredictionReg <= PredictionReg;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	Low_B <= {MIW{1'b0}};
else if(LoadLH)
	Low_B <= PredictionReg - Range3;
else
	Low_B <= Low_B;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	High_B <= {MIW{1'b0}};
else if(LoadLH)
	High_B <= PredictionReg + Range3;
else
	High_B <= High_B;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	LBReg <= {MIW{1'b0}};
else if(LoadLHB)
	LBReg <= LB;
else
	LBReg <= LBReg;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	HBReg <= {MIW{1'b0}};
else if(LoadLHB)
	HBReg <= HB;
else
	HBReg <= HBReg;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	Low_Bound <= {MIW{1'b0}};
else if(LoadOut)
	Low_Bound <= L_Bound;
else
	Low_Bound <= Low_Bound;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	High_Bound <= {MIW{1'b0}};
else if(LoadOut)
	High_Bound <= H_Bound;
else
	High_Bound <= High_Bound;

end

always @ (posedge Reset, posedge Clk) begin

if(Reset)
	P_State <= 3'b000;
else
	P_State <= N_State;

end

always @ (P_State, DetermineRange) begin
	
	{RangeReady,LoadLH,LoadOut,LoadP,LoadLHB} <= {5{1'b0}};
	
	case(P_State)
	
	3'b000: begin
		if(DetermineRange) begin
			LoadP  <= 1'b1;
			N_State <= 3'b001;
		end
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadLH  <= 1'b1;
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadLHB <= 1'b1;
		N_State <= 3'b011;
	end
	3'b011: begin
		LoadOut <= 1'b1;
		N_State <= 3'b100;
	end
	3'b100: begin
		RangeReady <= 1'b1;
		N_State    <= 3'b000;
	end
	default:
		N_State <= 3'b000;
	endcase

end


endmodule
