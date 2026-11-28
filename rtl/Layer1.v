//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer1.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer1.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#17 below.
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

module Layer1 
   #(parameter ADW       = 66,
     parameter MIW       = 24,
     parameter AIW       = 13,
	 parameter MW        = 88,
	 parameter BW        = 61,
	 parameter Precision = 6,
	 parameter MW_out    = 88,
	 parameter BW_out    = 67)
	(input                   Clk,
	 input                   Reset,
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from mc_top: the core waits here while another core holds the shared layer =====
//       - GEMA had: 	 input                   Init,
	input					Interrupt_L1,
//===== MCGEMA CHANGE #2 END =====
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
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to mc_top so that all cores share one copy; its signals become ports =====
	//
	input [ADW-1:0]         ArrayData_L_L1,
	output [AIW-1:0]        ArrayAddress_L_L1,
	input [ADW-1:0]         ArrayData_H_L1,
	output [AIW-1:0]        ArrayAddress_H_L1,
	input [MW_out-1:0]      NextLayer_M_L_L1,
	input [BW_out-1:0]      NextLayer_B_L_L1,
	input [MW_out-1:0]      NextLayer_M_H_L1,
	input [BW_out-1:0]      NextLayer_B_H_L1,
	output [AIW-1:0]        NextMB_Index_L_L1,
	output [AIW-1:0]        NextMB_Index_H_L1,
	output                  MemReadEn_L_L1,
	output                  MemReadEn_H_L1,
	output                  ReadNextMB_L_L1,
	output                  ReadNextMB_H_L1,
	//
//===== MCGEMA CHANGE #3 END =====
	 output     [AIW-1:0]    CorrectedPrediction_L,
	 output     [AIW-1:0]    CorrectedPrediction_H,
	 output     [MW_out-1:0] M_Out_L,
	 output     [BW_out-1:0] B_Out_L,
	 output     [MW_out-1:0] M_Out_H,
	 output     [BW_out-1:0] B_Out_H,
	 output reg              RangeViolation,
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stage start/end report to mc_top (ip_start / ip_end), used by the layer arbiters; L1_SearchStart: one-clock pulse when layer 1 starts its search; mc_start uses it for the staggered start of the next core =====
//       - GEMA had: 	 output reg              Corrected
	output reg              Corrected,
	output reg              L1_SearchStart,
	output ip_end_L_L1,
	output ip_end_H_L1,
	output reg ip_start_L1
//===== MCGEMA CHANGE #4 END =====
    );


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
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (4 line(s)) — layer memory wires removed: the same signals are now module ports =====
//       - GEMA had: wire [ADW-1:0]         ArrayData_L;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_L;
//       - GEMA had: wire [ADW-1:0]         ArrayData_H;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_H;
//===== MCGEMA CHANGE #5 END =====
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
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (8 line(s)) — layer memory wires removed: the same signals are now module ports =====
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_L;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_L;
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_H;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_H;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_L;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_H;
//       - GEMA had: wire                   MemReadEn_L;
//       - GEMA had: wire                   MemReadEn_H;
//===== MCGEMA CHANGE #6 END =====
wire                   CorrectedSig_L;
wire                   CorrectedSig_H;
wire                   ReadNextMB_L;
wire                   ReadNextMB_H;
wire                   ReadMBBar_L;
wire                   ReadMBBar_H;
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

	 
PredictionCorrection 
	#(.ADW(ADW),
	  .AIW(AIW),
	  .MIW(MIW))
	PredictionCorrection_L1_L
	 (.Clk                    (Clk),
	  .Reset                  (Reset),
	  //.Init                   (Init),
	  .Start                  (StartProcess),
	  .HLDataSel              (HLDataSel),
	  .ZeroInvalidNTs         (ZeroInvalidNTs),
	  .LOrH                   (LowBlock),
	  .HighFeedBack           (HighFeedBack),
	  .Range3                 (Range3),
	  .NRange3Sub             (NRange3Sub),
	  .N                      (N),
	  .N_L3                   (N_L3),
	  .InputData              (InputData_L),
	  .Prediction             (Prediction_L),
	  .HighIndex              (CorrectedOutput_H),
	  .CorrectedArrayData_In  (CorrectedArrayData_H),
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to mc_top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_L),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_L),
	  .ArrayData              (ArrayData_L_L1),
	  .MemReadEn              (MemReadEn_L_L1),
	  .ArrayAddress           (ArrayAddress_L_L1),
	  .NextMB_Index           (NextMB_Index_L_L1),
	  .ReadNext_MB            (ReadNextMB_L_L1),
//===== MCGEMA CHANGE #7 END =====
	  .CorrectedPrediction    (CorrectedOutput_L),
	  .CorrectedArrayData_Out (CorrectedArrayData_L),
	  .RangeViolation         (RangeViolation_L),
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — stage start/end report to mc_top (ip_start / ip_end), used by the layer arbiters =====
//       - GEMA had: 	  .Corrected              (CorrectedSig_L));
	  .Corrected              (CorrectedSig_L),
	.ip_end (ip_end_L_L1));
//===== MCGEMA CHANGE #8 END =====
	  
PredictionCorrection 
	#(.ADW(ADW),
	  .AIW(AIW),
	  .MIW(MIW))
	PredictionCorrection_L1_H
	 (.Clk                    (Clk),
	  .Reset                  (Reset),
	  //.Init                   (Init),
	  .Start                  (StartProcess),
	  .HLDataSel              (HLDataSel),
	  .ZeroInvalidNTs         (ZeroInvalidNTs),
	  .LOrH                   (HighBlock),
	  .HighFeedBack           (LowFeedBack),
	  .Range3                 (Range3),
	  .NRange3Sub             (NRange3Sub),
	  .N                      (N),
	  .N_L3                   (N_L3),
	  .InputData              (InputData_H),
	  .Prediction             (Prediction_H),
	  .HighIndex              (ZeroSig),
	  .CorrectedArrayData_In  (DataZeroSig),
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to mc_top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_H),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_H),
	  .ArrayData              (ArrayData_H_L1),
	  .MemReadEn              (MemReadEn_H_L1),
	  .ArrayAddress           (ArrayAddress_H_L1),
	  .NextMB_Index           (NextMB_Index_H_L1),
	  .ReadNext_MB            (ReadNextMB_H_L1),
//===== MCGEMA CHANGE #9 END =====
	  .CorrectedPrediction    (CorrectedOutput_H),
	  .CorrectedArrayData_Out (CorrectedArrayData_H),
	  .RangeViolation         (RangeViolation_H),
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (2 new line(s), replaces 38) — layer memory instance removed: the memory now lives in mc_top and is shared by the cores; stage start/end report to mc_top (ip_start / ip_end), used by the layer arbiters =====
//       - GEMA had: 	  .Corrected              (CorrectedSig_H));
//       - GEMA had: 
//       - GEMA had: 	
//       - GEMA had: Layer1_DataStructure Layer1_DS(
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
//       - GEMA had: 	
//       - GEMA had: Layer2_Coeff_M L2_M_Mem(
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
//       - GEMA had: 	
//       - GEMA had: Layer2_Coeff_B L2_B_Mem(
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
	  .Corrected              (CorrectedSig_H),
	.ip_end (ip_end_H_L1));
//===== MCGEMA CHANGE #10 END =====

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
//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to mc_top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L1;
assign B_Out_L               = NextLayer_B_L_L1;
//===== MCGEMA CHANGE #11 END =====
//assign MultIn_L              = {1'b0,M_L};

assign AdderIn1_H            = {{1'b0},MultResultReg_H[MW+BW-Precision-2:MW-Precision]};
assign AdderIn2_H            = B_H;
assign Prediction_H          = AdderResultReg_H[AIW+Precision-1:Precision];
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to mc_top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L1;
assign B_Out_H               = NextLayer_B_H_L1;
//===== MCGEMA CHANGE #12 END =====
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

//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — stall input from mc_top: the core waits here while another core holds the shared layer; stage start/end report to mc_top (ip_start / ip_end), used by the layer arbiters; L1_SearchStart: one-clock pulse when layer 1 starts its search; mc_start uses it for the staggered start of the next core =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
//       - GEMA had: 	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L1) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,L1_SearchStart,ip_start_L1} <= {7{1'b0}};
//===== MCGEMA CHANGE #13 END =====
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
//===== MCGEMA CHANGE #14 START : ADDED vs GEMA (1 line(s)) — stage start/end report to mc_top (ip_start / ip_end), used by the layer arbiters =====
		ip_start_L1  <= 1'b1;
//===== MCGEMA CHANGE #14 END =====
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadAR  <= 1'b1;
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (3 line(s)) — stall input from mc_top: the core waits here while another core holds the shared layer =====
		if(Interrupt_L1) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #15 END =====
		N_State <= 3'b011;
	end
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — closes the stall if/else of the change just above =====
	end
//===== MCGEMA CHANGE #16 END =====
	3'b011: begin
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (1 line(s)) — L1_SearchStart: one-clock pulse when layer 1 starts its search; mc_start uses it for the staggered start of the next core =====
		L1_SearchStart <= 1'b1;
//===== MCGEMA CHANGE #17 END =====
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