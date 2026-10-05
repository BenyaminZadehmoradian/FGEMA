//============================================================================
//  PredictionCorrection_L3.v  --  MCGEMA (multi-core)
//
//  Derived from the GEMA single-core source of the same name.
//  Differences vs GEMA: 3 change block(s), 4 line(s) added/modified, 2 removed.
//
//  Every edit below is delimited by  'MCGEMA CHANGE #n START'  and
//  'MCGEMA CHANGE #n END'  markers. Anything outside those markers is
//  unchanged GEMA code. Whitespace-only differences are not marked.
//============================================================================

`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    14:07:08 11/22/2021 
// Design Name: 
// Module Name:    PredictionCorrection_L3 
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

module PredictionCorrection_L3 #(parameter ADW = 66, parameter DW = 42, parameter AIW = 8, parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                Start,
	 input                ArrayReady,
	 input                DataReady,
	 input      [MIW-1:0] Range1,
	 input      [MIW-1:0] Range2,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
	 input      [ADW-1:0] InputData,
	 input      [MIW-1:0] Prediction,
	 input      [ADW-1:0] MemData,
	 input      [ADW-1:0] ArrayData1,
	 output reg           ArrayReadEn,
	 output     [AIW-1:0] ArrayAddress1,
	 output               CorrectPrediction,
	 output reg           MemBurstReadEn,
	 output               MemSingleWordReadEn,
	 output     [MIW-1:0] MemSingleWordAddress,
	 output     [MIW-1:0] Low_Bound,
	 output     [MIW-1:0] High_Bound,
	 output reg [MIW-1:0] CorrectedPrediction,
	 output reg [ADW-1:0] CorrectedArrayData,
	 output reg           RangeViolation,
//===== MCGEMA CHANGE #1 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: output reg           Corrected
	 output reg           Corrected,
	 output reg ip_end
//===== MCGEMA CHANGE #1 END =====
    );


reg  [2:0]     P_State;
reg  [2:0]     N_State;
reg  [AIW-1:0] StartReg;
reg  [AIW-1:0] MiddleReg;
reg  [AIW-1:0] EndReg;
reg  [ADW-1:0] ArrayDataReg;	
wire [MIW-1:0] RangeOffset;
wire [MIW-1:0] OutPrediction;
wire [AIW-1:0] PredictedPos;
wire [ADW-1:0] PredictedData;
wire [ADW-1:0] InitialMiddleData;
wire [AIW-1:0] InitialStart;
wire [AIW-1:0] InitialEnd;
wire [AIW-1:0] NextStart;
wire [AIW-1:0] NextMiddle;
wire [AIW-1:0] NextEnd;
wire [AIW-1:0] StartIn;
wire [AIW-1:0] MiddleIn;
wire [AIW-1:0] EndIn;
wire [ADW-1:0] MiddleData;
wire [ADW-1:0] CorrectedData;
wire           OutSel;
wire           EqualData;
wire           EqualRange;
wire           StopSearch;
wire           CorrectPr;
wire           RangeReady;
wire           RangeVio;
wire           P_RangeVio;
reg            Search;
reg            EnableRL;
reg            LoadOut;
reg            ArrayDataSel;
reg            RangeSel;
reg            LoadRange;
reg            LoadArrayData;


MemRangeDetermination_L3 
	#(.AIW (AIW),
	  .MIW (MIW),
	  .ADW (ADW))
	MemRangeDet_L3
	(.Clk               (Clk),
	 .Reset             (Reset),
	 //.Init              (Init),
	 .EnableRL          (EnableRL),
	 .DataReady         (DataReady),
     .Prediction        (Prediction),
	 .Range1            (Range1),
	 .Range2            (Range2),
	 .Range3            (Range3),
	 .NRange3Sub        (NRange3Sub),
	 .N                 (N),
	 .InputData         (InputData),
	 .MemData           (MemData),
	 .MemSingleWordRead (MemSingleWordReadEn),
	 .CorrectPrediction (CorrectPr),
	 .RangeViolation    (RangeVio),
	 .Address           (MemSingleWordAddress),
     .Low_Bound         (Low_Bound),
     .High_Bound        (High_Bound),
     .RangeOffset       (RangeOffset),
     .StartIndex        (InitialStart),
	 .EndIndex          (InitialEnd),
	 .PredictedPos      (PredictedPos),
	 .PredictedData     (PredictedData),
	 .InitialMiddleData (InitialMiddleData),
	 .RangeReady        (RangeReady)
    );
	 
RightMost
	#(.ADW(ADW),
	  .AIW(AIW))
	IndexCons
	 (.Clk            (Clk),
	  .Reset          (Reset),
	  .Enable         (Search),
	  .ArrayData      (MiddleData),
      .InputData      (InputData),
	  .StartIndex_In  (StartReg),
	  .EndIndex_In    (EndReg),
	  .Middle_In      (MiddleReg),
	  .StartIndex_Out (NextStart),
	  .EndIndex_Out   (NextEnd),
	  .Middle         (NextMiddle));


assign ArrayAddress1     = NextMiddle;
assign StartIn           = RangeSel     ? NextStart         : InitialStart;
assign EndIn             = RangeSel     ? NextEnd           : InitialEnd;
assign MiddleIn          = RangeSel     ? NextMiddle        : PredictedPos;
assign MiddleData        = ArrayDataSel ? InitialMiddleData : ArrayDataReg;
assign OutPrediction     = CorrectPr    ? Prediction        : ((OutSel ? {{(MIW-AIW){1'b0}},MiddleReg} : {{(MIW-AIW){1'b0}},StartReg}) + RangeOffset);
//assign CorrectedData     = CorrectPr    ? PredictedData[ADW-1:MIW] : ArrayData1[ADW-1:MIW];
assign CorrectedData     = CorrectPr    ? PredictedData     : ArrayDataReg;
assign CorrectPrediction = CorrectPr;
assign P_RangeVio        = (Prediction > N) ? 1'b1 : 1'b0;

	  
always @ (posedge Clk, posedge Reset) begin
if(Reset)
	StartReg <= {AIW{1'b0}};
else if(LoadRange)
	StartReg <= StartIn;
else
	StartReg <= StartReg;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	EndReg <= {AIW{1'b0}};
else if(LoadRange)
	EndReg <= EndIn;
else
	EndReg <= EndReg;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	MiddleReg <= {AIW{1'b0}};
else if(LoadRange)
	MiddleReg <= MiddleIn;
else
	MiddleReg <= MiddleReg;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	ArrayDataReg <= {(ADW){1'b0}};
else if(LoadArrayData)
	ArrayDataReg <= ArrayData1;
else
	ArrayDataReg <= ArrayDataReg;
end
  
always @ (posedge Clk, posedge Reset) begin
if(Reset)
	CorrectedPrediction <= {MIW{1'b0}};
else if(LoadOut)
	CorrectedPrediction <= OutPrediction;
else
	CorrectedPrediction <= CorrectedPrediction;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	CorrectedArrayData <= {ADW{1'b0}};
else if(LoadOut)
	CorrectedArrayData <= CorrectedData;
else
	CorrectedArrayData <= CorrectedArrayData;
end


assign EqualData  = (&(ArrayDataReg~^InputData)) ? 1'b1 : 1'b0;
assign EqualRange = (&(StartReg~^EndReg));
assign StopSearch = EqualData | EqualRange;
assign OutSel     = EqualData;

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	P_State <= {3{1'b0}};
else
	P_State <= N_State;
end

always @ (P_State, Start, ArrayReady, RangeReady, StopSearch, CorrectPr, RangeVio, P_RangeVio) begin

//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: {ArrayReadEn,Search,RangeSel,LoadRange,EnableRL,LoadOut,ArrayDataSel,MemBurstReadEn,Correcte
	{ArrayReadEn,Search,RangeSel,LoadRange,EnableRL,LoadOut,ArrayDataSel,MemBurstReadEn,Corrected,RangeViolation,LoadArrayData,ip_end} <= {12{1'b0}};
//===== MCGEMA CHANGE #2 END =====
	
	case(P_State)
		3'b000: begin
			if(Start) begin
				if(P_RangeVio) begin
					RangeViolation <= 1'b1;
					N_State        <= 3'b000;
				end
				else begin
					N_State  <= 3'b001;
					EnableRL <= 1'b1;
				end
			end
			else
				N_State <= 3'b000;
		end
		3'b001: begin
			if(CorrectPr) begin
				LoadOut <= 1'b1;
				N_State <= 3'b111;
			end
			else if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 3'b000;
			end
			else if(RangeReady) begin
				MemBurstReadEn <= 1'b1;
				LoadRange      <= 1'b1;
				N_State        <= 3'b10;
			end
			else
				N_State <= 3'b001;
		end
		3'b010: begin
			if(ArrayReady) begin
				Search       <= 1'b1;
				ArrayDataSel <= 1'b1;
				N_State      <= 3'b011;
			end
			else
				N_State <= 3'b010;
		end
		3'b011: begin
			RangeSel    <= 1'b1;
			LoadRange   <= 1'b1;
			ArrayReadEn <= 1'b1;
			N_State     <= 3'b100;
		end
		3'b100: begin
			LoadArrayData <= 1'b1;
			N_State       <= 3'b101;
		end
		3'b101: begin
			if(StopSearch) begin
				LoadOut <= 1'b1;
				N_State <= 3'b111;
			end
			else begin
				Search      <= 1'b1;
				N_State     <= 3'b011;
			end
		end
		3'b111: begin
//===== MCGEMA CHANGE #3 START : ADDED in MCGEMA (1 line(s)) =====
//       note: stage start/end handshake reported to the CoresController
			ip_end <= 1'b1;
//===== MCGEMA CHANGE #3 END =====
			Corrected <= 1'b1;
			N_State   <= 3'b000;
		end
		default: begin
			N_State <= 3'b000;
		end
	endcase

end

endmodule