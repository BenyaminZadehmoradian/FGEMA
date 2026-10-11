//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// MemRangeDetermination_L3.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own MemRangeDetermination_L3.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#3 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    21:39:15 11/05/2021 
// Design Name: 
// Module Name:    MemRangeDetrmination_L3 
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

module MemRangeDetermination_L3 #(parameter AIW = 8, parameter MIW = 24, parameter ADW = 66)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                EnableRL,
	 input                DataReady,
     input      [MIW-1:0] Prediction,
	 input      [MIW-1:0] Range1,
	 input      [MIW-1:0] Range2,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
	 input      [ADW-1:0] InputData,
	 input      [ADW-1:0] MemData,
	 output reg           MemSingleWordRead,
	 output reg           CorrectPrediction,
	 output reg           RangeViolation,
	 output     [MIW-1:0] Address,
     output reg [MIW-1:0] Low_Bound,
     output reg [MIW-1:0] High_Bound,
     output reg [MIW-1:0] RangeOffset,
     output reg [AIW-1:0] StartIndex,
	 output reg [AIW-1:0] EndIndex,
	 output reg [AIW-1:0] PredictedPos,
	 output reg [ADW-1:0] PredictedData,
	 output reg [ADW-1:0] InitialMiddleData,
	 output reg           RangeReady
    );
	 
reg  [3:0]     P_State;
reg  [3:0]     N_State;
reg  [ADW-1:0] Range1Data;
reg  [ADW-1:0] Range2Data;
reg  [MIW-1:0] MiddleRangeAddReg1;
reg  [MIW-1:0] MiddleRangeAddReg2;
reg  [MIW-1:0] AddressReg1;
reg  [MIW-1:0] AddressReg2;
reg  [AIW-1:0] StartReg;
reg  [AIW-1:0] EndReg;
reg  [MIW-1:0] LowReg;
reg  [MIW-1:0] HighReg;
wire [MIW-1:0] Low_B;
wire [MIW-1:0] High_B;
wire [MIW-1:0] LB;
wire [MIW-1:0] HB;
wire [MIW-1:0] LB1;
wire [MIW-1:0] HB1;
wire [MIW-1:0] LB2;
wire [MIW-1:0] HB2;
wire [MIW-1:0] MiddleRangeAdd1;
wire [MIW-1:0] MiddleRangeAdd2;
wire [MIW-1:0] Address1;
wire [MIW-1:0] Address2;
wire [MIW-1:0] MiddleI;
wire [MIW-1:0] AS;
wire [AIW-1:0] StartI;
wire [AIW-1:0] EndI;
wire [ADW-1:0] MiddleData;
wire           SP;
wire           S3;
wire           B3;
wire           S1;
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (8 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01. B1 and B2 were driven by `assign` without ever being
// declared, so Verilog created them implicitly. Their siblings S1/S2/S3/B3
// three lines away ARE declared -- the two were simply missed. An implicit
// net is a 1-bit wire and both right-hand sides are `? 1'b1 : 1'b0`, so
// these declarations cannot change a netlist; they only stop the tool from
// having to guess, and stop the next undeclared name from hiding among them.
wire           B1;
wire           B2;
//===== MCGEMA CHANGE #2 END =====
wire           S2;
wire           H1;
wire           H2;
wire           CorrectPr;
wire           RangeVio;
wire           RangeVio1;
wire           RangeVio2;
reg            LoadP;
reg            LoadR1;
reg            LoadR2;
reg            PredictionSel;
reg            RangeSel;
reg            LoadOut;
reg            LoadMRA;
reg            LoadAdd;
reg            LoadLH;
reg            LoadSE;



assign RangeVio  = ((Low_Bound>N) | (High_Bound>N)) ? 1'b1 : 1'b0;
assign RangeVio1 = (AddressReg1 > N) ? 1'b1 : 1'b0;
assign RangeVio2 = (AddressReg2 > N) ? 1'b1 : 1'b0;


assign SP     = (InputData<PredictedData) ? 1'b1 : 1'b0;
assign S3     = (Prediction <= Range3)    ? 1'b1 : 1'b0;
assign B3     = (Prediction > NRange3Sub) ? 1'b1 : 1'b0;

assign MiddleRangeAdd1 = (SP)  ? (LB1) : (HB1);
assign MiddleRangeAdd2 = (SP)  ? (LB2) : (HB2);
assign Address1        = (B3)  ? (LB1) : (S3 ? (HB1) : (MiddleRangeAddReg1));
assign Address2        = (S3)  ? (HB2) : (B3 ? (LB2) : (MiddleRangeAddReg2));

assign Address = PredictionSel ? Prediction : (RangeSel ? AddressReg1 : AddressReg2);

assign LB1 = Prediction - Range1;
assign LB2 = Prediction - Range2;
assign LB  = Prediction - Range3;
assign HB1 = Prediction + Range1;
assign HB2 = Prediction + Range2;
assign HB  = Prediction + Range3;

assign S1 = (Range1Data>=InputData) ? 1'b1 : 1'b0;
assign B1 = (Range1Data<InputData)  ? 1'b1 : 1'b0;
assign S2 = (Range2Data>=InputData) ? 1'b1 : 1'b0;
assign B2 = (Range2Data<InputData)  ? 1'b1 : 1'b0;

assign Low_B      = B3 ? (SP ? ((B1&B2) ? (LB1)        : ((S1&B2)?LB2        :LB        )) : Prediction   ):(S3 ? (SP ? {MIW{1'b0}}  :((S1&S2)?Prediction   :((B1&S2)?HB1       :HB2       ))) : (SP ? ((B1&B2)? LB1       :((S1&B2)?LB2       :LB        )) : ((S1&S2)? Prediction   :((B1&S2)?HB1       :HB2       ))));
assign High_B     = B3 ? (SP ? ((B1&B2) ? (Prediction) : ((S1&B2)?LB1        :LB2       )) : N            ):(S3 ? (SP ? Prediction   :((S1&S2)?HB1          :((B1&S2)?HB2       :HB        ))) : (SP ? ((B1&B2)? Prediction:((S1&B2)?LB1       :LB2       )) : ((S1&S2)? HB1          :((B1&S2)?HB2       :HB        ))));
assign MiddleData = B3 ? (SP ? ((B1&B2) ? (Range1Data) : ((S1&B2)?Range2Data :Range2Data)) : PredictedData):(S3 ? (SP ? PredictedData:((S1&S2)?PredictedData:((B1&S2)?Range1Data:Range2Data))) : (SP ? ((B1&B2)? Range1Data:((S1&B2)?Range2Data:Range2Data)) : ((S1&S2)? PredictedData:((B1&S2)?Range1Data:Range2Data))));
//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: assign MiddleI    = B3 ? (SP ? ((B1&B2) ? (StartReg)     : ((S1&B2)?StartReg     :EndReg      )) : StartReg       ):(S3 ? (SP ? EndReg         :((S1&S2)?StartReg       :((B1&S2)?StartReg    :StartReg    ))) : (SP ? ((B1&B2)? StartReg    :((S1&B2)?StartReg    :EndReg      )) : ((S1&S2)? StartReg       :((B1&S2)?StartReg    :StartReg    ))));
assign MiddleI    = B3 ? (SP ? ((B1&B2) ? (StartReg)   : ((S1&B2)?StartReg   :EndReg    )) : StartReg     ):(S3 ? (SP ? EndReg       :((S1&S2)?StartReg     :((B1&S2)?StartReg  :StartReg  ))) : (SP ? ((B1&B2)? StartReg  :((S1&B2)?StartReg  :EndReg    )) : ((S1&S2)? StartReg     :((B1&S2)?StartReg  :StartReg  ))));
//===== MCGEMA CHANGE #3 END =====

assign CorrectPr         = (&(PredictedData~^InputData));
//assign CorrectPrediction =  CorrectPr;

assign AS           = HighReg - LowReg; // + {{(MIW-1){1'b0}},1'b1};
//assign PP           = Prediction - Low_B;
assign StartI       = {AIW{1'b0}};
assign EndI         = AS[AIW-1:0];


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PredictedData <= {ADW{1'b0}};
else if(LoadP)
	PredictedData <= MemData;
else
	PredictedData <= PredictedData;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	MiddleRangeAddReg1 <= {MIW{1'b0}};
else if(LoadMRA)
	MiddleRangeAddReg1 <= MiddleRangeAdd1;
else
	MiddleRangeAddReg1 <= MiddleRangeAddReg1;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	MiddleRangeAddReg2 <= {MIW{1'b0}};
else if(LoadMRA)
	MiddleRangeAddReg2 <= MiddleRangeAdd2;
else
	MiddleRangeAddReg2 <= MiddleRangeAddReg2;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	AddressReg1 <= {MIW{1'b0}};
else if(LoadAdd)
	AddressReg1 <= Address1;
else
	AddressReg1 <= AddressReg1;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	AddressReg2 <= {MIW{1'b0}};
else if(LoadAdd)
	AddressReg2 <= Address2;
else
	AddressReg2 <= AddressReg2;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range1Data <= {ADW{1'b0}};
else if(LoadR1)
	Range1Data <= MemData;
else
	Range1Data <= Range1Data;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range2Data <= {ADW{1'b0}};
else if(LoadR2)
	Range2Data <= MemData;
else
	Range2Data <= Range2Data;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	LowReg <= {MIW{1'b0}};
else if(LoadLH)
	LowReg <= Low_B;
else
	LowReg <= LowReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	HighReg <= {MIW{1'b0}};
else if(LoadLH)
	HighReg <= High_B;
else
	HighReg <= HighReg;

end

always @ (posedge Clk or posedge Reset) begin
if(Reset)
	StartReg <= {AIW{1'bZ}};
else if(LoadSE)
	StartReg <= StartI;
else
	StartReg <= StartReg;
end

always @ (posedge Clk or posedge Reset) begin
if(Reset)
	EndReg <= {AIW{1'bZ}};
else if(LoadSE)
	EndReg <= EndI;
else
	EndReg <= EndReg;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Low_Bound <= {MIW{1'b0}};
else if(LoadLH)
	Low_Bound <= Low_B;
else
	Low_Bound <= Low_Bound;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	High_Bound <= {MIW{1'b0}};
else if(LoadLH)
	High_Bound <= High_B;
else
	High_Bound <= High_Bound;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	RangeOffset <= {MIW{1'b0}};
else if(LoadLH)
	RangeOffset <= Low_B;
else
	RangeOffset <= RangeOffset;

end


always @ (posedge Clk or posedge Reset) begin
if(Reset)
	StartIndex <= {AIW{1'bZ}};
else if(LoadSE)
	StartIndex <= StartI;
else
	StartIndex <= StartIndex;
end

always @ (posedge Clk or posedge Reset) begin
if(Reset)
	EndIndex <= {AIW{1'bZ}};
else if(LoadSE)
	EndIndex <= EndI;
else
	EndIndex <= EndIndex;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PredictedPos <= {AIW{1'b0}};
else if(LoadOut)
	PredictedPos <= MiddleI;
else
	PredictedPos <= PredictedPos;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InitialMiddleData <= {ADW{1'bZ}};
else if(LoadOut)
	InitialMiddleData <= MiddleData;
else
	InitialMiddleData <= InitialMiddleData;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end

always @ (P_State, EnableRL, DataReady, CorrectPr, RangeVio, RangeVio1, RangeVio2) begin

	{MemSingleWordRead,PredictionSel,RangeSel,LoadP,LoadR1,LoadR2,LoadOut,RangeReady,RangeViolation,CorrectPrediction,LoadMRA,LoadAdd,LoadLH,LoadSE} <= {14{1'b0}};
	
	case(P_State)
		4'b0000: begin
			if(EnableRL) begin
				PredictionSel     <= 1'b1;
				MemSingleWordRead <= 1'b1;
				N_State           <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			PredictionSel <= 1'b1;
			if(DataReady) begin
				LoadP   <= 1'b1;
				N_State <= 4'b0010;
			end
			else
				N_State <= 4'b0001;
		end
		4'b0010: begin
			if(CorrectPr) begin
				LoadLH  <= 1'b1;
				N_State <= 4'b1001;
			end
			else begin
				LoadMRA <= 1'b1;
				N_State <= 4'b0011;
			end
		end
		4'b0011: begin
			LoadAdd <= 1'b1;
			N_State <= 4'b0100;
		end
		4'b0100: begin
			if(RangeVio1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				RangeSel          <= 1'b1;
				MemSingleWordRead <= 1'b1;
				N_State           <= 4'b0101;
			end
		end
		4'b0101: begin
			RangeSel <= 1'b1;
			if(DataReady) begin
				LoadR1 <= 1'b1;
				if(RangeVio2) begin
					RangeViolation <= 1'b1;
					N_State        <= 4'b0000;
				end
				else begin
					N_State <= 4'b0110;
				end
			end
			else
				N_State <= 4'b0101;
		end
		4'b0110: begin
			MemSingleWordRead <= 1'b1;
			N_State           <= 4'b0111;
		end
		4'b0111: begin
			if(DataReady) begin
				LoadR2  <= 1'b1;
				N_State <= 4'b1000;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			LoadLH <= 1'b1;
			N_State <= 4'b1001;
		end
		4'b1001: begin
			LoadSE  <= 1'b1;
			N_State <= 4'b1010;
		end
		4'b1010: begin
			LoadOut <= 1'b1;
			N_State <= 4'b1011;
		end
		4'b1011: begin
			if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				if(CorrectPr) begin
					CorrectPrediction <= 1'b1;
				end
				RangeReady <= 1'b1;
				N_State    <= 4'b0000;
			end
		end
		default: begin
			N_State <= 4'b0000;
		end
		endcase
end

endmodule
