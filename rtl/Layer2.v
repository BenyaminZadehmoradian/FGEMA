//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer2.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer2.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#13 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    14:07:08 11/22/2021 
// Design Name: 
// Module Name:    Layer0 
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

module Layer2 
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (55 new line(s), replaces 37) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had:     #(parameter ADW       = 66,
//       - GEMA had:       parameter MIW       = 24,
//       - GEMA had: 	  parameter AIW       = 17,
//       - GEMA had: 	  parameter MW        = 88,
//       - GEMA had: 	  parameter BW        = 67,
//       - GEMA had: 	  parameter Precision = 6,
//       - GEMA had: 	  parameter MW_out    = 88,
//       - GEMA had: 	  parameter BW_out    = 74)
//       - GEMA had: 	 (input                   Clk,
//       - GEMA had: 	  input                   Reset,
//       - GEMA had: 	  input                   Init,
//       - GEMA had: 	  input                   HLDataSel,
//       - GEMA had: 	  input                   ZeroInvalidNTs,
//       - GEMA had: 	  input                   Start,
//       - GEMA had: 	  input                   LoadMB,
//       - GEMA had: 	  input      [AIW-1:0]    Range3,
//       - GEMA had: 	  input      [AIW-1:0]    NRange3Sub,
//       - GEMA had: 	  input      [AIW-1:0]    N,
//       - GEMA had: 	  input      [MIW-1:0]    N_L3,
//       - GEMA had: 	  input      [MW-1 :0]    M_In_L,
//       - GEMA had: 	  input      [BW-1 :0]    B_In_L,
//       - GEMA had: 	  input      [MW-1 :0]    M_In_H,
//       - GEMA had: 	  input      [BW-1 :0]    B_In_H,
//       - GEMA had: 	  input      [ADW-1:0]    InputData_L,
//       - GEMA had: 	  input      [ADW-1:0]    InputData_H,
//       - GEMA had: 	  output     [AIW-1:0]    CorrectedPrediction_L,
//       - GEMA had: 	  output     [AIW-1:0]    CorrectedPrediction_H,
//       - GEMA had: 	  output     [MW_out-1:0] M_Out_L,
//       - GEMA had: 	  output     [BW_out-1:0] B_Out_L,
//       - GEMA had: 	  output     [MW_out-1:0] M_Out_H,
//       - GEMA had: 	  output     [BW_out-1:0] B_Out_H,
//       - GEMA had: 	  output reg              RangeViolation,
//       - GEMA had: 	  output reg              Corrected,
//       - GEMA had: 	output    Search_L,
//       - GEMA had: 	 output    Search_H
//       - GEMA had:      );
//       - GEMA had: 
	#(parameter ADW     = 66,
	parameter MIW       = 24,
	parameter AIW       = 17,
	parameter MW        = 88,
	parameter BW        = 67,
	parameter Precision = 6,
	parameter MW_out    = 88,
	parameter BW_out    = 74)
	(input                   Clk,
	input                   Reset,
	input					Interrupt_L2,
	input                   HLDataSel,
	input                   ZeroInvalidNTs,
	input                   Start,
	input                   LoadMB,
	input      [AIW-1:0]    Range3,
	input      [AIW-1:0]    NRange3Sub,
	input      [AIW-1:0]    N,
	input      [MIW-1:0]    N_L3,
	input      [MW-1 :0]    M_In_L,
	input      [BW-1 :0]    B_In_L,
	input      [MW-1 :0]    M_In_H,
	input      [BW-1 :0]    B_In_H,
	input      [ADW-1:0]    InputData_L,
	input      [ADW-1:0]    InputData_H,
	//
	input [ADW-1:0]         ArrayData_L_L2,
	output [AIW-1:0]        ArrayAddress_L_L2,
	input [ADW-1:0]         ArrayData_H_L2,
	output [AIW-1:0]        ArrayAddress_H_L2,
	input [MW_out-1:0]      NextLayer_M_L_L2,
	input [BW_out-1:0]      NextLayer_B_L_L2,
	input [MW_out-1:0]      NextLayer_M_H_L2,
	input [BW_out-1:0]      NextLayer_B_H_L2,
	output [AIW-1:0]        NextMB_Index_L_L2,
	output [AIW-1:0]        NextMB_Index_H_L2,
	output                  MemReadEn_L_L2,
	output                  MemReadEn_H_L2,
	output                  ReadNextMB_L_L2,
	output                  ReadNextMB_H_L2,
	//
	output     [AIW-1:0]    CorrectedPrediction_L,
	output     [AIW-1:0]    CorrectedPrediction_H,
	output     [MW_out-1:0] M_Out_L,
	output     [BW_out-1:0] B_Out_L,
	output     [MW_out-1:0] M_Out_H,
	output     [BW_out-1:0] B_Out_H,
	output reg              RangeViolation,
	output reg              Corrected,
	output ip_start_L_L2,
	output ip_end_L_L2,
	output ip_start_H_L2,
	output ip_end_H_L2,
	output reg ip_start_L2
    );
//===== MCGEMA CHANGE #2 END =====

reg  [2:0]             P_State;
reg  [2:0]             N_State;
reg  [MW-1:0]          M_L;
reg  [BW-1:0]          B_L; 
reg  [MW-1:0]          M_H;
reg  [BW-1:0]          B_H;
reg  [MW+ADW-1:0]      MultResultReg_L;
reg  [MW+ADW-1:0]      MultResultReg_H;
reg  [BW-1:0]          AdderResultReg_L;
reg  [BW-1:0]          AdderResultReg_H;
reg                    ViolationFlag;
reg                    StartProcess;
reg                    LoadMR;
reg                    LoadAR;
//===== MCGEMA CHANGE #3 : REMOVED vs GEMA (4 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [ADW-1:0]         ArrayData_L;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_L;
//       - GEMA had: wire [ADW-1:0]         ArrayData_H;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_H;
//===== MCGEMA CHANGE #3 END =====
wire [AIW-1:0]         CorrectedOutput_L;
wire [AIW-1:0]         CorrectedOutput_H;
wire [ADW-1:0]         CorrectedArrayData_L;
wire [ADW-1:0]         CorrectedArrayData_H;
wire [MW+ADW-1:0]      MultResult_L;
wire [BW-1:0]          AdderIn1_L;
wire [BW-1:0]          AdderIn2_L;
wire [MW+ADW-1:0]      MultResult_H;
wire [BW-1:0]          AdderIn1_H;
wire [BW-1:0]          AdderIn2_H;
wire [BW-1:0]          AdderResult_L;
wire [BW-1:0]          AdderResult_H;
wire [AIW-1:0]         Prediction_L;
wire [AIW-1:0]         Prediction_H;
//===== MCGEMA CHANGE #4 : REMOVED vs GEMA (9 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_L;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_L;
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_H;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_H;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_L;
//       - GEMA had: wire [AIW-1:0]         MB_Index_L;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_H;
//       - GEMA had: wire                   MemReadEn_L;
//       - GEMA had: wire                   MemReadEn_H;
//===== MCGEMA CHANGE #4 END =====
wire                   CorrectedSig_L;
wire                   CorrectedSig_H;
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (2 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire                   ReadNextMB_L;
//       - GEMA had: wire                   ReadNextMB_H;
//===== MCGEMA CHANGE #5 END =====
wire                   Carry_L;
wire                   Carry_H;
wire                   RangeViolation_L;
wire                   RangeViolation_H;
wire                   LowBlock;
wire                   HighBlock;
wire                   HighFeedBack;
wire                   LowFeedBack;
wire [AIW-1:0]         ZeroSig;
wire [ADW-1:0]         DataZeroSig;
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #6 END =====
	 
PredictionCorrection 
	#(.ADW(ADW),
	  .AIW(AIW),
	  .MIW(MIW))
	PredictionCorrection_L2_L
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (26 new line(s), replaces 26) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	 (.Clk                   (Clk),
//       - GEMA had: 	  .Reset                 (Reset),
//       - GEMA had: 	  //.Init                  (Init),
//       - GEMA had: 	  .Start                 (StartProcess),
//       - GEMA had: 	  .HLDataSel             (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	  .LOrH                  (LowBlock),
//       - GEMA had: 	  .HighFeedBack          (HighFeedBack),
//       - GEMA had: 	  .Range3                (Range3),
//       - GEMA had: 	  .NRange3Sub            (NRange3Sub),
//       - GEMA had: 	  .N                     (N),
//       - GEMA had: 	  .N_L3                  (N_L3),
//       - GEMA had: 	  .InputData             (InputData_L),
//       - GEMA had: 	  .Prediction            (Prediction_L),
//       - GEMA had: 	  .HighIndex             (CorrectedOutput_H),
//       - GEMA had: 	  .CorrectedArrayData_In (CorrectedArrayData_H),
//       - GEMA had: 	  .ArrayData             (ArrayData_L),
//       - GEMA had: 	  .MemReadEn             (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress          (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index          (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB           (ReadNextMB_L),
//       - GEMA had: 	  .CorrectedPrediction   (CorrectedOutput_L),
//       - GEMA had: 	  .CorrectedArrayData_Out(CorrectedArrayData_L),
//       - GEMA had: 	  .RangeViolation        (RangeViolation_L),
//       - GEMA had: 	  .Corrected             (CorrectedSig_L),
//       - GEMA had: 	  .Search (Search_L));
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.Start                 (StartProcess),
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.LOrH                  (LowBlock),
	.HighFeedBack          (HighFeedBack),
	.Range3                (Range3),
	.NRange3Sub            (NRange3Sub),
	.N                     (N),
	.N_L3                  (N_L3),
	.InputData             (InputData_L),
	.Prediction            (Prediction_L),
	.HighIndex             (CorrectedOutput_H),
	.CorrectedArrayData_In (CorrectedArrayData_H),
	.ArrayData             (ArrayData_L_L2),
	.MemReadEn             (MemReadEn_L_L2),
	.ArrayAddress          (ArrayAddress_L_L2),
	.NextMB_Index          (NextMB_Index_L_L2),
	.ReadNext_MB           (ReadNextMB_L_L2),
	.CorrectedPrediction   (CorrectedOutput_L),
	.CorrectedArrayData_Out(CorrectedArrayData_L),
	.RangeViolation        (RangeViolation_L),
	.Corrected             (CorrectedSig_L),
	.ip_start (ip_start_L_L2),
	.ip_end (ip_end_L_L2));
//===== MCGEMA CHANGE #7 END =====
	  
PredictionCorrection 
	#(.ADW(ADW),
	  .AIW(AIW),
	  .MIW(MIW))
	PredictionCorrection_L2_H
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (26 new line(s), replaces 61) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores =====
//       - GEMA had: 	 (.Clk                   (Clk),
//       - GEMA had: 	  .Reset                 (Reset),
//       - GEMA had: 	  //.Init                  (Init),
//       - GEMA had: 	  .Start                 (StartProcess),
//       - GEMA had: 	  .HLDataSel             (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	  .LOrH                  (HighBlock),
//       - GEMA had: 	  .HighFeedBack          (LowFeedBack),
//       - GEMA had: 	  .Range3                (Range3),
//       - GEMA had: 	  .NRange3Sub            (NRange3Sub),
//       - GEMA had: 	  .N                     (N),
//       - GEMA had: 	  .N_L3                  (N_L3),
//       - GEMA had: 	  .InputData             (InputData_H),
//       - GEMA had: 	  .Prediction            (Prediction_H),
//       - GEMA had: 	  .HighIndex             (ZeroSig),
//       - GEMA had: 	  .CorrectedArrayData_In (DataZeroSig),
//       - GEMA had: 	  .ArrayData             (ArrayData_H),
//       - GEMA had: 	  .MemReadEn             (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress          (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index          (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB           (ReadNextMB_H),
//       - GEMA had: 	  .CorrectedPrediction   (CorrectedOutput_H),
//       - GEMA had: 	  .CorrectedArrayData_Out(CorrectedArrayData_H),
//       - GEMA had: 	  .RangeViolation        (RangeViolation_H),
//       - GEMA had: 	  .Corrected             (CorrectedSig_H),
//       - GEMA had: 	  .Search (Search_H));
//       - GEMA had: 	
//       - GEMA had: Layer2_DataStructure Layer2_DS(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (MemReadEn_L),
//       - GEMA had:   .addra (ArrayAddress_L),
//       - GEMA had:   .douta (ArrayData_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (MemReadEn_H),
//       - GEMA had:   .addrb (ArrayAddress_H),
//       - GEMA had:   .doutb (ArrayData_H)
//       - GEMA had: );
//       - GEMA had: 	
//       - GEMA had: Layer3_Coeff_M L3_M_Mem(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (ReadNextMB_L),
//       - GEMA had:   .addra (NextMB_Index_L),
//       - GEMA had:   .douta (NextLayer_M_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (ReadNextMB_H),
//       - GEMA had:   .addrb (NextMB_Index_H),
//       - GEMA had:   .doutb (NextLayer_M_H)
//       - GEMA had: );
//       - GEMA had: 	
//       - GEMA had: Layer3_Coeff_B L3_B_Mem(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (ReadNextMB_L),
//       - GEMA had:   .addra (NextMB_Index_L),
//       - GEMA had:   .douta (NextLayer_B_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (ReadNextMB_H),
//       - GEMA had:   .addrb (NextMB_Index_H),
//       - GEMA had:   .doutb (NextLayer_B_H)
//       - GEMA had: );
//       - GEMA had: 
//       - GEMA had: 
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.Start                 (StartProcess),
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.LOrH                  (HighBlock),
	.HighFeedBack          (LowFeedBack),
	.Range3                (Range3),
	.NRange3Sub            (NRange3Sub),
	.N                     (N),
	.N_L3                  (N_L3),
	.InputData             (InputData_H),
	.Prediction            (Prediction_H),
	.HighIndex             (ZeroSig),
	.CorrectedArrayData_In (DataZeroSig),
	.ArrayData             (ArrayData_H_L2),
	.MemReadEn             (MemReadEn_H_L2),
	.ArrayAddress          (ArrayAddress_H_L2),
	.NextMB_Index          (NextMB_Index_H_L2),
	.ReadNext_MB           (ReadNextMB_H_L2),
	.CorrectedPrediction   (CorrectedOutput_H),
	.CorrectedArrayData_Out(CorrectedArrayData_H),
	.RangeViolation        (RangeViolation_H),
	.Corrected             (CorrectedSig_H),
	.ip_start (ip_start_H_L2),
	.ip_end (ip_end_H_L2));
//===== MCGEMA CHANGE #8 END =====

assign LowBlock     = {1'b1};
assign HighBlock    = {1'b0};
assign HighFeedBack = CorrectedSig_H | RangeViolation_H;
assign LowFeedBack  = {1'b1};
assign ZeroSig      = {AIW{1'b0}};
assign DataZeroSig  = {ADW{1'b0}};
	
assign MultResult_L            = InputData_L * M_L;
assign MultResult_H            = InputData_H * M_H;
assign {Carry_L,AdderResult_L} = AdderIn1_L  + AdderIn2_L;
assign {Carry_H,AdderResult_H} = AdderIn1_H  + AdderIn2_H;


assign CorrectedPrediction_L = CorrectedOutput_L;
assign CorrectedPrediction_H = CorrectedOutput_H;

assign AdderIn1_L            = {{1'b0},MultResultReg_L[MW+BW-Precision-2:MW-Precision]};
assign AdderIn2_L            = B_L;
assign Prediction_L          = AdderResultReg_L[AIW+Precision-1:Precision];
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L2;
assign B_Out_L               = NextLayer_B_L_L2;
//===== MCGEMA CHANGE #9 END =====
//assign MultIn_L              = {1'b0,M_L};

assign AdderIn1_H            = {{1'b0},MultResultReg_H[MW+BW-Precision-2:MW-Precision]};
assign AdderIn2_H            = B_H;
assign Prediction_H          = AdderResultReg_H[AIW+Precision-1:Precision];
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L2;
assign B_Out_H               = NextLayer_B_H_L2;
//===== MCGEMA CHANGE #10 END =====
//assign MultIn_H              = {1'b0,M_H};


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

//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
//       - GEMA had: 	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L2) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,ip_start_L2} <= {6{1'b0}};
//===== MCGEMA CHANGE #11 END =====
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
//===== MCGEMA CHANGE #12 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_start_L2  <= 1'b1;
//===== MCGEMA CHANGE #12 END =====
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadAR  <= 1'b1;
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
//       - GEMA had: 		N_State <= 3'b011;
		if(Interrupt_L2) begin
			N_State <= 3'b010;
		end else begin
			N_State <= 3'b011;
		end
//===== MCGEMA CHANGE #13 END =====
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