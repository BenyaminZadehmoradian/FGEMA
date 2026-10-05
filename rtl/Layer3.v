//============================================================================
//  Layer3.v  --  MCGEMA (multi-core)
//
//  Derived from the GEMA single-core source of the same name.
//  Differences vs GEMA: 10 change block(s), 18 line(s) added/modified, 8 removed.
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
// Create Date:    14:35:19 11/13/2021 
// Design Name: 
// Module Name:    Layer3 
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

module Layer3 
   #(parameter  ADW       = 66,
	 parameter  AIW       = 8,
	 parameter  MIW       = 24,
	 parameter  MW        = 88,
	 parameter  BW        = 74,
	 parameter  DW        = 42,
	 parameter  Precision = 6)
	(input                   Clk,
	 input                   Reset,
//===== MCGEMA CHANGE #1 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: input                   Init,
	 input					 Interrupt_L3,
//===== MCGEMA CHANGE #1 END =====
	 input                   HLDataSel,
	 input                   Start,
	 input                   LoadMB,
	 input                   ArrayReady_L,
	 input                   ArrayReady_H,
	 input                   DataReady_L,
	 input                   DataReady_H,
	 input      [MIW-1:0]    Range1,
	 input      [MIW-1:0]    Range2,
	 input      [MIW-1:0]    Range3,
	 input      [MIW-1:0]    NRange3Sub,
	 input      [MIW-1:0]    N,
	 input      [MW-1 :0]    M_In_L,
	 input      [BW-1 :0]    B_In_L,
	 input      [MW-1 :0]    M_In_H,
	 input      [BW-1 :0]    B_In_H,
	 input      [ADW-1:0]    InputData_L,
	 input      [ADW-1:0]    InputData_H,
	 input      [ADW-1:0]    MemData_L,
	 input      [ADW-1:0]    MemData_H,
	 input      [AIW-1:0]    WriteAddress_L,
	 input      [AIW-1:0]    WriteAddress_H,
	 input                   Writing_L,
	 input                   Writing_H,
	 input                   Write_L,
	 input                   Write_H,
	 output                  MemBurstReadEn_L,
	 output                  MemBurstReadEn_H,
	 output                  MemSingleWordReadEn_L,
	 output                  MemSingleWordReadEn_H,
	 output     [MIW-1:0]    MemSingleWordAddress_L,
	 output     [MIW-1:0]    MemSingleWordAddress_H,
	 output     [MIW-1:0]    LowBound_L,
	 output     [MIW-1:0]    HighBound_L,
	 output     [MIW-1:0]    LowBound_H,
	 output     [MIW-1:0]    HighBound_H,
	 output     [MIW-1:0]    CorrectedPrediction_L,
	 output     [MIW-1:0]    CorrectedPrediction_H,
	 output     [DW-1:0]     CorrectedArrayData,
	 output reg              RangeViolation,
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (5 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: output reg              Corrected
	 output reg              Corrected,
	 output reg				 Pip2,
	 output reg ip_start_L3,
	 output ip_end_L_L3,
	 output ip_end_H_L3
//===== MCGEMA CHANGE #2 END =====
    );

	
reg  [2:0]             P_State;
reg  [2:0]             N_State;
reg  [MW-1:0]          M_L;
reg  [BW-1:0]          B_L; 
reg  [MW-1:0]          M_H;
reg  [BW-1:0]          B_H;
reg  [MW+ADW:0]      MultResultReg_L;
reg  [MW+ADW:0]      MultResultReg_H;
reg  [BW-1:0]          AdderResultReg_L;
reg  [BW-1:0]          AdderResultReg_H;
reg                    StartProcess;
reg                    LoadMR;
reg                    LoadAR;
reg                    ViolationFlag = 1'b0;
wire [MW:0]            MultIn_L;
wire [MW:0]            MultIn_H;
wire [ADW-1:0]         ArrayData1_L;
wire [ADW-1:0]         ArrayData1_H;
wire [AIW-1:0]         ArrayAddress1_L;
wire [AIW-1:0]         ArrayAddress1_H;
wire [AIW-1:0]         ReadAddress1_L;
wire [AIW-1:0]         ReadAddress1_H;
wire [MIW-1:0]         CorrectedOutput_L;
wire [MIW-1:0]         CorrectedOutput_H;
wire [ADW-1:0]         CorrectedArrayData_L;
wire [ADW-1:0]         CorrectedArrayData_H;
wire [MW+ADW:0]        MultResult_L;
wire [BW-1:0]          AdderIn1_L;
wire [BW-1:0]          AdderIn2_L;
wire [MW+ADW:0]        MultResult_H;
wire [BW-1:0]          AdderIn1_H;
wire [BW-1:0]          AdderIn2_H;
wire [BW-1:0]          AdderResult_L;
wire [BW-1:0]          AdderResult_H;
wire [MIW-1:0]         Prediction_L;
wire [MIW-1:0]         Prediction_H;
wire [MIW-1:0]         Low_Bound_L;
wire [MIW-1:0]         High_Bound_L;
wire [MIW-1:0]         Low_Bound_H;
wire [MIW-1:0]         High_Bound_H;
wire                   CorrectPrediction_L;
wire                   ArrayReadEn_L;
wire                   ArrayEn_L;
wire                   CorrectPrediction_H;
wire                   ArrayReadEn_H;
wire                   ArrayEn_H;
wire                   CorrectedSig_L;
wire                   CorrectedSig_H;
wire                   RangeViolation_L;
wire                   RangeViolation_H;
wire                   Carry_L;
wire                   Carry_H;
wire                   UnEqualData;


PredictionCorrection_L3
	#(.ADW (ADW),
	  .DW  (DW),
	  .AIW (AIW),
	  .MIW (MIW))
	PredictionCorrection_L3_L
	(.Clk                  (Clk),
	 .Reset                (Reset),
//===== MCGEMA CHANGE #3 : REMOVED vs GEMA (1 line(s)) =====
//       - was: //.Init                 (Init),
//===== MCGEMA CHANGE #3 END =====
	 .Start                (StartProcess),
	 .ArrayReady           (ArrayReady_L),
	 .DataReady            (DataReady_L),
	 .Range1               (Range1),
	 .Range2               (Range2),
	 .Range3               (Range3),
	 .NRange3Sub           (NRange3Sub),
	 .N                    (N),
	 .InputData            (InputData_L),
	 .Prediction           (Prediction_L),
	 .MemData              (MemData_L),
	 .ArrayData1           (ArrayData1_L),
	 .ArrayReadEn          (ArrayReadEn_L),
	 .ArrayAddress1        (ReadAddress1_L),
	 .CorrectPrediction    (CorrectPrediction_L),
	 .MemBurstReadEn       (MemBurstReadEn_L),
	 .MemSingleWordReadEn  (MemSingleWordReadEn_L),
	 .MemSingleWordAddress (MemSingleWordAddress_L),
	 .Low_Bound            (Low_Bound_L),
	 .High_Bound           (High_Bound_L),
	 .CorrectedPrediction  (CorrectedOutput_L),
	 .CorrectedArrayData   (CorrectedArrayData_L),
	 .RangeViolation       (RangeViolation_L),
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: .Corrected            (CorrectedSig_L)
	 .Corrected            (CorrectedSig_L),
	 .ip_end			   (ip_end_L_L3)
//===== MCGEMA CHANGE #4 END =====
    );


PredictionCorrection_L3
	#(.ADW (ADW),
	  .DW  (DW),
	  .AIW (AIW),
	  .MIW (MIW))
	PredictionCorrection_L3_H
	(.Clk                  (Clk),
	 .Reset                (Reset),
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (1 line(s)) =====
//       - was: //.Init                 (Init),
//===== MCGEMA CHANGE #5 END =====
	 .Start                (StartProcess),
	 .ArrayReady           (ArrayReady_H),
	 .DataReady            (DataReady_H),
	 .Range1               (Range1),
	 .Range2               (Range2),
	 .Range3               (Range3),
	 .NRange3Sub           (NRange3Sub),
	 .N                    (N),
	 .InputData            (InputData_H),
	 .Prediction           (Prediction_H),
	 .MemData              (MemData_H),
	 .ArrayData1           (ArrayData1_H),
	 .ArrayReadEn          (ArrayReadEn_H),
	 .ArrayAddress1        (ReadAddress1_H),
	 .CorrectPrediction    (CorrectPrediction_H),
	 .MemBurstReadEn       (MemBurstReadEn_H),
	 .MemSingleWordReadEn  (MemSingleWordReadEn_H),
	 .MemSingleWordAddress (MemSingleWordAddress_H),
	 .Low_Bound            (Low_Bound_H),
	 .High_Bound           (High_Bound_H),
	 .CorrectedPrediction  (CorrectedOutput_H),
	 .CorrectedArrayData   (CorrectedArrayData_H),
	 .RangeViolation       (RangeViolation_H),
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: .Corrected            (CorrectedSig_H)
	 .Corrected            (CorrectedSig_H),
	 .ip_end			   (ip_end_H_L3)
//===== MCGEMA CHANGE #6 END =====
    );



Layer3_Array_L Layer3_DS_L(
  .clka  (Clk),
  .ena   (ArrayEn_L),
  .wea   (Write_L),
  .addra (ArrayAddress1_L),
  .dina  (MemData_L),
  .douta (ArrayData1_L)
);

Layer3_Array_H Layer3_DS_H(
  .clka  (Clk),
  .ena   (ArrayEn_H),
  .wea   (Write_H),
  .addra (ArrayAddress1_H),
  .dina  (MemData_H),
  .douta (ArrayData1_H)
);


assign MultIn_L     = {1'b0,M_L};
assign AdderIn1_L   = {{(BW-ADW-1-Precision){1'b0}},MultResultReg_L[MW+ADW:MW-Precision]};
assign AdderIn2_L   = B_L;
assign Prediction_L = AdderResultReg_L[MIW+Precision-1:Precision];

assign MultIn_H     = {1'b0,M_H};
assign AdderIn1_H   = {{(BW-ADW-1-Precision){1'b0}},MultResultReg_H[MW+ADW:MW-Precision]};
assign AdderIn2_H   = B_H;
assign Prediction_H = AdderResultReg_H[MIW+Precision-1:Precision];

assign MultResult_L            = InputData_L * MultIn_L;
assign MultResult_H            = InputData_H * MultIn_H;
assign {Carry_L,AdderResult_L} = AdderIn1_L  + AdderIn2_L;
assign {Carry_H,AdderResult_H} = AdderIn1_H  + AdderIn2_H;	
	
assign LowBound_L            = Low_Bound_L;
assign HighBound_L           = High_Bound_L;
assign LowBound_H            = Low_Bound_H;
assign HighBound_H           = High_Bound_H;
//assign UnEqualData           = &(InputData_L[ADW-1:MIW]~^CorrectedArrayData_L)? 1'b0 : 1'b1;
assign UnEqualData           = &(InputData_L~^CorrectedArrayData_L)? 1'b0 : 1'b1;
assign CorrectedPrediction_L = (HLDataSel|UnEqualData) ? (CorrectedOutput_L + {{(MIW-1){1'b0}},{1'b1}}) : CorrectedOutput_L;
assign CorrectedPrediction_H = CorrectedOutput_H;
assign ArrayAddress1_L       = Writing_L ? WriteAddress_L : ReadAddress1_L;
assign ArrayAddress1_H       = Writing_H ? WriteAddress_H : ReadAddress1_H;
assign ArrayEn_L             = ArrayReadEn_L|Writing_L;
assign ArrayEn_H             = ArrayReadEn_H|Writing_H;
//assign CorrectedArrayData    = HLDataSel ? CorrectedArrayData_H : CorrectedArrayData_L;
assign CorrectedArrayData    = CorrectedArrayData_H[ADW-1:MIW];


always @ (posedge Clk, posedge Reset) begin
if(Reset)
	MultResultReg_L <= {(MW+ADW){1'b0}};
else if(LoadMR)
	MultResultReg_L <= MultResult_L;
else
	MultResultReg_L <= MultResultReg_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	MultResultReg_H <= {(MW+ADW){1'b0}};
else if(LoadMR)
	MultResultReg_H <= MultResult_H;
else
	MultResultReg_H <= MultResultReg_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	AdderResultReg_L <= {BW{1'b0}};
else if(LoadAR)
	AdderResultReg_L <= AdderResult_L;
else
	AdderResultReg_L <= AdderResultReg_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	AdderResultReg_H <= {BW{1'b0}};
else if(LoadAR)
	AdderResultReg_H <= AdderResult_H;
else
	AdderResultReg_H <= AdderResultReg_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	M_L <= {MW{1'b0}};
else if(LoadMB)
	M_L <= M_In_L;
else
	M_L <= M_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	M_H <= {MW{1'b0}};
else if(LoadMB)
	M_H <= M_In_H;
else
	M_H <= M_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	B_L <= {BW{1'b0}};
else if(LoadMB)
	B_L <= B_In_L;
else
	B_L <= B_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	B_H <= {BW{1'b0}};
else if(LoadMB)
	B_H <= B_In_H;
else
	B_H <= B_H;
end

always @(posedge Clk, posedge Reset) begin
if(Reset)
	P_State <= 3'b000;
else
	P_State <= N_State;
end

//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (2 new line(s), replaces 2) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start
//       - GEMA had: {Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L3) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,Pip2,ip_start_L3} <= {6{1'b0}};
//===== MCGEMA CHANGE #7 END =====
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
		N_State <= 3'b010;
//===== MCGEMA CHANGE #8 START : ADDED in MCGEMA (1 line(s)) =====
//       note: stage start/end handshake reported to the CoresController
		ip_start_L3  <= 1'b1;
//===== MCGEMA CHANGE #8 END =====
	end
	3'b010: begin
		LoadAR  <= 1'b1;
//===== MCGEMA CHANGE #9 START : ADDED in MCGEMA (4 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
		Pip2 <= 1'b1; //change
		if(Interrupt_L3) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #9 END =====
			N_State <= 3'b011;
//===== MCGEMA CHANGE #10 START : ADDED in MCGEMA (1 line(s)) =====
		end
//===== MCGEMA CHANGE #10 END =====
	end
	3'b011: begin
		StartProcess <= 1'b1;
		N_State      <= 3'b100;
	end
	3'b100: begin
		if(RangeViolation_L&RangeViolation_H) begin
			RangeViolation <= 1'b1;
			N_State        <= 3'b000;
		end
		else if(RangeViolation_L^RangeViolation_H) begin
			ViolationFlag <= 1'b1;
			N_State       <= 3'b101;
		end
		else if(CorrectedSig_H&CorrectedSig_L) begin
			Corrected <= 1'b1;
			N_State   <= 3'b000;
		end
		else if(CorrectedSig_H^CorrectedSig_L)
			N_State <= 3'b101;
		else
			N_State <= 3'b100;
	end
	3'b101: begin
		if(RangeViolation_L^RangeViolation_H) begin
			RangeViolation <= 1'b1;
			ViolationFlag  <= 1'b0;
			N_State        <= 3'b000;
		end
		else if(CorrectedSig_H^CorrectedSig_L) begin
			if(ViolationFlag) begin
				RangeViolation <= 1'b1;
				ViolationFlag  <= 1'b0;
				N_State        <= 3'b000;
			end
			else begin
				Corrected <= 1'b1;
				N_State   <= 3'b000;
			end
		end
		else
			N_State <= 3'b101;
	end
	default:
		N_State <= 3'b000;
	endcase
end

endmodule