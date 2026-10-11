//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// PredictionCorrection.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own PredictionCorrection.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#7 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    14:07:08 11/22/2021 
// Design Name: 
// Module Name:    Layer2 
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
module PredictionCorrection #(parameter ADW = 66, parameter AIW = 17, parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                Start,
	 input                HLDataSel,
	 input                ZeroInvalidNTs,
	 input                LOrH,
	 input                HighFeedBack,
	 input      [AIW-1:0] Range3,
	 input      [AIW-1:0] NRange3Sub,
	 input      [AIW-1:0] N,
	 input      [MIW-1:0] N_L3,
	 input      [ADW-1:0] InputData,
	 input      [AIW-1:0] Prediction,
	 input      [AIW-1:0] HighIndex,
	 input      [ADW-1:0] CorrectedArrayData_In,
	 input      [ADW-1:0] ArrayData,
	 output               MemReadEn,
	 output     [AIW-1:0] ArrayAddress,
	 output     [AIW-1:0] NextMB_Index,
	 output reg           ReadNext_MB,
	 output reg [AIW-1:0] CorrectedPrediction,
	 output reg [ADW-1:0] CorrectedArrayData_Out,
	 output reg           RangeViolation,
	 output reg           Corrected,
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	 output reg Search
	 output reg ip_start,
	 output reg ip_end
//===== MCGEMA CHANGE #2 END =====
    );


reg  [3:0]     P_State;
reg  [3:0]     N_State;
reg  [ADW-1:0] PredictedData;
reg  [ADW-1:0] CorrectedDataReg;
reg  [AIW-1:0] StartReg;
reg  [AIW-1:0] EndReg;
reg  [AIW-1:0] MiddleReg;
reg  [ADW-1:0] ArrayDataReg;
wire [AIW-1:0] InitialStart;
wire [AIW-1:0] InitialEnd;
wire [AIW-1:0] StartIn;
wire [AIW-1:0] EndIn;
wire [AIW-1:0] MiddleIn;
wire [AIW-1:0] NextStart;
wire [AIW-1:0] NextEnd;
wire [AIW-1:0] NextMiddle;
wire [ADW-1:0] MiddleData;
wire [ADW-1:0] CorrectedData;
wire [AIW-1:0] OutPrediction;
wire [AIW-1:0] CorrPrediction;
wire           SP;
wire           OutSel;
wire           EqualData;
wire           EqualRange;
wire           StopSearch;
wire           CorrectPrediction;
wire           RangeVio;
wire           P_RangeVio;
wire           EqualCorrectedData;
wire           UnEqualRange;
wire           Col2NBar;
wire           Col2ZeroBar;
wire           LowHighInequality;
wire           EqualInHighData;
wire           EqualInNext;
wire           OneNTDifference;
wire           NextCol2OneBar;
wire           RangeReady;
reg            ReadPrediction;
reg            ReadData;
reg            LoadPD;
//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — Search becomes an internal reg: in GEMA it was an output port, which the ip_start/ip_end handshake replaces =====
//       - GEMA had: //reg            Search;
reg            Search;
//===== MCGEMA CHANGE #3 END =====
reg            LoadRange;
reg            RangeSel;
reg            ArrayDataSel;
reg            AddressSel;
reg            LoadOut;
reg            HighReady;
reg            SelNextArrayData;
reg            LoadCD;
reg            DetermineRange;
reg            LoadArrayData;
reg            SPReg;
reg            LoadSP;


MemRangeDetrmination 
	#(.MIW(AIW))
	MemRangeDet
	(.Clk             (Clk),
	 .Reset           (Reset),
	 .DetermineRange  (DetermineRange),
	 .SP              (SP),
     .Prediction      (Prediction),
	 .Range3          (Range3),
	 .NRange3Sub      (NRange3Sub),
	 .N               (N),
     .Low_Bound       (InitialStart),
     .High_Bound      (InitialEnd),
	 .RangeViolation  (RangeVio),
	 .RangeReady      (RangeReady));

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
	 
always @(posedge Clk, posedge Reset) begin

if(Reset)
	PredictedData <= {ADW{1'b0}};
else if(LoadPD)
	PredictedData <= ArrayData;
else
	PredictedData <= PredictedData;

end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	SPReg <= 1'b0;
else if(LoadSP)
	SPReg <= SP;
else
	SPReg <= SPReg;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	ArrayDataReg <= {ADW{1'b0}};
else if(LoadArrayData)
	ArrayDataReg <= ArrayData;
else
	ArrayDataReg <= ArrayDataReg;

end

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
	CorrectedArrayData_Out <= {ADW{1'b0}};
else if(LoadOut)
	CorrectedArrayData_Out <= CorrectedData;
else
	CorrectedArrayData_Out <= CorrectedArrayData_Out;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	CorrectedDataReg <= {ADW{1'b0}};
else if(LoadCD)
	CorrectedDataReg <= CorrectedData;
else
	CorrectedDataReg <= CorrectedDataReg;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	CorrectedPrediction <= {AIW{1'b0}};
else if(LoadOut)
	CorrectedPrediction <= CorrPrediction;
else
	CorrectedPrediction <= CorrectedPrediction;
end

always @(posedge Reset, posedge Start, posedge HighFeedBack) begin
if(Reset)
	HighReady <= 1'b0;
else if(Start)
	HighReady <= ~LOrH;
else if(HighFeedBack)
	HighReady <= 1'b1;
else
	HighReady <= HighReady;
end

assign StartIn       = RangeSel ? NextStart : InitialStart;
assign EndIn         = RangeSel ? NextEnd : InitialEnd;
assign MiddleIn      = RangeSel ? NextMiddle : Prediction;
assign MiddleData    = ArrayDataSel ? PredictedData : ArrayDataReg;
assign ArrayAddress  = SelNextArrayData  ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : (AddressSel ? NextMiddle : Prediction);
assign OutPrediction = CorrectPrediction ? Prediction : (OutSel ? MiddleReg : StartReg);


assign SP                 = (InputData<PredictedData) ? 1'b1 : 1'b0;
assign MemReadEn          = ReadData | ReadPrediction;
assign EqualData          = (&(ArrayDataReg~^InputData)) ? 1'b1 : 1'b0;
assign EqualRange         = (&(StartReg~^EndReg));
assign StopSearch         = EqualData | EqualRange;
assign CorrectPrediction  = (&(PredictedData~^InputData));
assign CorrectedData      = CorrectPrediction ? PredictedData : ArrayDataReg;
assign OutSel             = (&(CorrectedDataReg~^InputData)) ? 1'b1 : 1'b0;

assign P_RangeVio         = (Prediction > N) ? 1'b1 : 1'b0;
//assign NextMB_Index       = OutPrediction;

assign EqualCorrectedData = &(InputData[ADW-1:MIW]~^CorrectedDataReg[ADW-1:MIW]) ? 1'b1 : 1'b0;
assign UnEqualRange       = &(InputData[MIW-1:0]~^CorrectedDataReg[MIW-1:0])     ? 1'b0 : 1'b1;
assign Col2NBar           = (CorrectedDataReg[MIW-1:0]==N_L3)                    ? 1'b0 : 1'b1;
assign Col2ZeroBar        = (CorrectedDataReg[MIW-1:0]=={MIW{1'b0}})             ? 1'b0 : 1'b1;
assign LowHighInequality  = ~(&(OutPrediction~^HighIndex));
//assign EqualInHighData    = &(CorrectedArrayData_In[ADW-1:MIW]~^InputData[ADW-1:MIW]);                   // (LOrH&ZeroInvalidNTs&HLDataSel&(~EqualCorrectedData)&EqualInHighData&LowHighInequality)
//assign EqualInNext        = &(InputData[ADW-1:MIW]~^ArrayData[ADW-1:MIW]);
//assign OneNTDifference    = &(CorrectedDataReg[ADW-1:MIW+2]~^ArrayData[ADW-1:MIW+2]);

//assign CorrPrediction     = CorrectPrediction ? OutPrediction : (((LOrH&EqualCorrectedData&UnEqualRange&Col2NBar&Col2ZeroBar&LowHighInequality)|(LOrH&HLDataSel&EqualInNext&(~EqualCorrectedData)&OneNTDifference)) ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : OutPrediction);
assign CorrPrediction     = CorrectPrediction ? OutPrediction : (((LOrH&EqualCorrectedData&UnEqualRange&Col2NBar&Col2ZeroBar&LowHighInequality)) ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : OutPrediction);
assign NextMB_Index       = CorrPrediction;


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= 4'b0000;
else
	P_State <= N_State;

end


always @ (P_State, Start, StopSearch, CorrectPrediction, RangeVio, P_RangeVio, HighReady, RangeReady) begin

//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	{ReadPrediction,ReadData,LoadPD,Search,LoadRange,RangeSel,ArrayDataSel,AddressSel,LoadOut,ReadNext_MB,Corrected,RangeViolation,SelNextArrayData,LoadCD,DetermineRange,LoadArrayData,LoadSP} <= {17{1'b0}};
	{ReadPrediction,ReadData,LoadPD,Search,LoadRange,RangeSel,ArrayDataSel,AddressSel,LoadOut,ReadNext_MB,Corrected,RangeViolation,SelNextArrayData,LoadCD,DetermineRange,LoadArrayData,LoadSP,ip_start,ip_end} <= {19{1'b0}};
//===== MCGEMA CHANGE #4 END =====
	
	case(P_State)
	
	4'b0000: begin
		if(Start) begin
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
			//ip_start   <= 1'b1;
//===== MCGEMA CHANGE #5 END =====
			if(P_RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				ReadPrediction <= 1'b1;
				N_State        <= 4'b0001;
			end
		end
		else
			N_State <= 4'b0000;
	end
	
	4'b0001: begin
		LoadPD        <= 1'b1;
		LoadArrayData <= 1'b1;
		N_State       <= 4'b0010;
	end
	
	4'b0010: begin
		if(CorrectPrediction) begin
			LoadOut     <= 1'b1;
			LoadCD      <= 1'b1;
			ReadNext_MB <= 1'b1;
			N_State     <= 4'b1010;
		end
		else begin
			LoadSP         <= 1'b1;
			DetermineRange <= 1'b1;
			N_State        <= 4'b0011;
		end
	end
	4'b0011: begin
		if(RangeReady) begin
			if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				LoadRange <= 1'b1;
				N_State   <= 4'b0101;
			end
		end
		else begin
			N_State <= 4'b0011;
		end
	end
	
	4'b0101: begin
		if(StopSearch) begin
			if(HighReady) begin
				SelNextArrayData <= 1'b1;
				LoadCD           <= 1'b1;
				ReadData         <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b0101;
		end
		else begin
			Search       <= 1'b1;
			ArrayDataSel <= 1'b1;
			N_State      <= 4'b0111;
		end
	end
	
	4'b0110: begin
		if(StopSearch) begin
			if(HighReady) begin
				SelNextArrayData <= 1'b1;
				LoadCD           <= 1'b1;
				ReadData         <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b0110;
		end
		else begin
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 			Search  <= 1'b1;
//       - GEMA had: 			N_State <= 4'b0111;
			Search   <= 1'b1;
			N_State  <= 4'b0111;
//===== MCGEMA CHANGE #6 END =====
		end
	end
	4'b0111: begin
		AddressSel <= 1'b1;
		RangeSel   <= 1'b1;
		LoadRange  <= 1'b1;
		ReadData   <= 1'b1;
		N_State    <= 4'b1000;
	end
	4'b1000: begin
		LoadArrayData <= 1'b1;
		N_State       <= 4'b0110;
	end
	4'b1001: begin
		LoadOut     <= 1'b1;
		ReadNext_MB <= 1'b1;
		N_State     <= 4'b1010;
	end
	4'b1010: begin
//===== MCGEMA CHANGE #7 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_end <= 1'b1;
//===== MCGEMA CHANGE #7 END =====
		Corrected <= 1'b1;
		N_State   <= 4'b0000;
	end
	
	default: begin
		N_State <= 4'b0000;
	end
	
	endcase


end

endmodule
