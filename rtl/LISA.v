//============================================================================
//  LISA.v  --  MCGEMA (multi-core)
//
//  Derived from the GEMA single-core source of the same name.
//  Differences vs GEMA: 20 change block(s), 171 line(s) added/modified, 38 removed.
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
// Create Date:    18:08:16 12/08/2021 
// Design Name: 
// Module Name:    LISA 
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

module LISA
	#(parameter Precision = 6,
	parameter ADW       = 66,
	parameter DW        = 42,
	parameter NBDW      = 5,
	parameter NBNC      = 8,
	parameter NBNR      = 32,
	parameter AIW_L0    = 9,
	parameter MW_L0     = 88,
	parameter BW_L0     = 11,
//===== MCGEMA CHANGE #1 START : ADDED in MCGEMA (3 line(s)) =====
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
//===== MCGEMA CHANGE #1 END =====
	parameter AIW_L1    = 13,
	parameter MW_L1     = 88,
	parameter BW_L1     = 61,
//===== MCGEMA CHANGE #2 START : ADDED in MCGEMA (3 line(s)) =====
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
//===== MCGEMA CHANGE #2 END =====
	parameter AIW_L2    = 17,
	parameter MW_L2     = 88,
	parameter BW_L2     = 67,
//===== MCGEMA CHANGE #3 START : ADDED in MCGEMA (3 line(s)) =====
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
	//
//===== MCGEMA CHANGE #3 END =====
	parameter AIW_L3    = 8,
	parameter MIW       = 24,
	parameter MW_L3     = 88,
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (4 new line(s), replaces 1) =====
//       - GEMA had: parameter BW_L3     = 74)
	parameter BW_L3     = 74,
	parameter AIW       = 9,
	parameter MW_out    = 88,
	parameter BW_out    = 61)
//===== MCGEMA CHANGE #4 END =====
	(input                  Clk,
	input                   Reset,
//===== MCGEMA CHANGE #5 START : ADDED in MCGEMA (5 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
	input					Interrupt_L3,
	input					Interrupt_per,
//===== MCGEMA CHANGE #5 END =====
	input                   Start,
	input                   InputDataReady,
	input                   Ready_L,
	input                   Ready_H,
	input                   TIReady_L,
	input                   TIReady_H,
	input  [DW-1:0]     	InputData,
	input  [MIW-1:0]    	N,
	input  [NBNR-1:0]   	NumOfReads,
	input  [NBNC-1:0]   	NumOfChunks,
	input  [NBDW-1:0]   	NInvalidBits,
	input  [ADW-1:0]    	MemData_L,
	input  [ADW-1:0]    	MemData_H,
	input  [MIW-1:0]    	TransformedIndex_L,
	input  [MIW-1:0]    	TransformedIndex_H,
//===== MCGEMA CHANGE #6 START : ADDED in MCGEMA (46 line(s)) =====
//       note: layer memory interface promoted from internal wire to module port so the data structure can be shared between cores
	//
	input  [ADW-1:0]        ArrayData_L_L0,
	output [AIW_L0-1:0]     ArrayAddress_L_L0,
	input  [ADW-1:0]        ArrayData_H_L0,
	output [AIW_L0-1:0]     ArrayAddress_H_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_L_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_L_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_H_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_H_L0,
	output [AIW_L0-1:0]     NextMB_Index_L_L0,
	output [AIW_L0-1:0]     NextMB_Index_H_L0,
	output                  MemReadEn_L_L0,
	output                  MemReadEn_H_L0,
	output                  ReadNextMB_L_L0,
	output                  ReadNextMB_H_L0,
	//
	input  [ADW-1:0]        ArrayData_L_L1,
	output [AIW_L1-1:0]     ArrayAddress_L_L1,
	input  [ADW-1:0]        ArrayData_H_L1,
	output [AIW_L1-1:0]     ArrayAddress_H_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_L_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_L_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_H_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_H_L1,
	output [AIW_L1-1:0]     NextMB_Index_L_L1,
	output [AIW_L1-1:0]     NextMB_Index_H_L1,
	output                  MemReadEn_L_L1,
	output                  MemReadEn_H_L1,
	output                  ReadNextMB_L_L1,
	output                  ReadNextMB_H_L1,
	//
	input  [ADW-1:0]        ArrayData_L_L2,
	output [AIW_L2-1:0]     ArrayAddress_L_L2,
	input  [ADW-1:0]        ArrayData_H_L2,
	output [AIW_L2-1:0]     ArrayAddress_H_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_L_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_L_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_H_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_H_L2,
	output [AIW_L2-1:0]     NextMB_Index_L_L2,
	output [AIW_L2-1:0]     NextMB_Index_H_L2,
	output                  MemReadEn_L_L2,
	output                  MemReadEn_H_L2,
	output                  ReadNextMB_L_L2,
	output                  ReadNextMB_H_L2,
	//
//===== MCGEMA CHANGE #6 END =====
	output     [MIW:0]      Address_L, 
	output     [MIW:0]      Address_H,
	output     [MIW-1:0]    TIAddressReg_L,
	output     [MIW-1:0]    TIAddressReg_H,
	output     [NBNC-1:0]   ChunkCounter, 
	output reg [MIW-1:0]    OutLow, 
	output reg [MIW-1:0]    OutHigh,
	output                  InputDataReceived,
	output                  Read_L,
	output                  Read_H,
	output                  Burst_L,
	output                  Burst_H,
	output                  FirstWord_L,
	output                  FirstWord_H,
	output                  BurstEnd_L,
	output                  BurstEnd_H,
	output                  ReadTI_L,
	output                  ReadTI_H,
	output                  CorrectedChunk,
	output                  Finish, 
	output                  True, 
	output                  False,  
	output                  Done, 
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (24 new line(s), replaces 14) =====
//       note: stage start/end handshake reported to the CoresController
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       - GEMA had: output Start_L0,
//       - GEMA had: output Start_L1,
//       - GEMA had: output Start_L2,
//       - GEMA had: output Start_L3,
//       - GEMA had: output End_L0,
//       - GEMA had: output End_L1,
//       - ... and 8 more removed line(s) (see CHANGES.md)
	output				    Pip1,   
	output				    Pip2,
	output ip_start_L_L0,
	output ip_end_L_L0,
	output ip_start_H_L0,
	output ip_end_H_L0,
	output ip_start_L_L1,
	output ip_end_L_L1,
	output ip_start_H_L1,
	output ip_end_H_L1,
	output ip_start_L_L2,
	output ip_end_L_L2,
	output ip_start_H_L2,
	output ip_end_H_L2,
	output ip_start_L0,
	output ip_start_L1,
	output ip_start_L2,
	output Req,
	output Switch_start,
	output Switch_end,
	output Req_p,
	output ip_start_L3,
	output ip_end_L_L3,
	output ip_end_H_L3
//===== MCGEMA CHANGE #7 END =====
    );
//===== MCGEMA CHANGE #8 : REMOVED vs GEMA (9 line(s)) =====
//       - was: wire End_L0;
//       - was: wire End_L1;
//       - was: wire End_L2;
//       - ... (see CHANGES.md for the full removed block)
//===== MCGEMA CHANGE #8 END =====

wire Init;
wire Start_L0;
wire Start_L1;
wire Start_L2;
wire Start_L3;
wire LoadMB_L0;
wire LoadMB_L1;
wire LoadMB_L2;
wire LoadMB_L3;
wire Corrected_L0;
wire Corrected_L1;
wire Corrected_L2;
wire Corrected_L3;
wire RangeViolation_L0;
wire RangeViolation_L1;
wire RangeViolation_L2;
wire RangeViolation_L3;
wire Corrected;
wire RangeViolation;
wire StartProcess;
wire HLDataSel;
wire ZeroInvalidNTs;
wire PredictionDone;
wire StartDataFetching;
wire InputDataReceived_P;
wire InputDataReceived_R;
wire MemDataReceived_L;
wire MemDataReceived_H;
wire True_R;
wire True_P;
wire False_R;
wire False_P;
wire Finish_R;
wire Finish_P;
wire PredictionState;
wire ReadL;
wire ReadH;
wire ReadP_L;
wire ReadP_H;
wire BurstR_L;
wire BurstR_H;
//wire FirstWordR_L;
//wire FirstWordR_H;
wire BurstEndR_L;
wire BurstEndR_H;
wire BurstP_L;
wire BurstP_H;
//wire FirstWordP_L;
//wire FirstWordP_H;
wire BurstEndP_L;
wire BurstEndP_H;
wire LoadOut_R;
wire LoadOut_P;
wire [MIW-1:0]  Low;
wire [MIW-1:0]  High;
wire [ADW-1:0]  InputData_L;
wire [ADW-1:0]  InputData_H;
wire [DW-1:0]   CorrectedArrayData;
wire [NBNC-1:0] NumOfRemainedChunks;
wire [MIW-1:0]  PredictionAddress_L;
wire [MIW-1:0]  PredictionAddress_H;
wire [MIW-1:0]  AddressL;
wire [MIW-1:0]  AddressH;
wire [MIW-1:0]  TIAddress_L;
wire [MIW-1:0]  TIAddress_H;
wire [MIW-1:0]  Low_P;
wire [MIW-1:0]  High_P;
wire [MIW-1:0]  Low_R;
wire [MIW-1:0]  High_R;
wire [MIW-1:0]  OutL;
wire [MIW-1:0]  OutH;
//===== MCGEMA CHANGE #53 START : ADDED in MCGEMA (2 line(s)) =====
// IMP-IMPLICIT-01: see CHANGE #19. Declared before use, as Verilog-2001
// requires and as every other net in this file already is.
wire              ArrayReady_L;
wire              ArrayReady_H;
//===== MCGEMA CHANGE #53 END =====

//===== MCGEMA CHANGE #9 START : ADDED in MCGEMA (1 line(s)) =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #9 END =====
assign CorrectedChunk    = Corrected;
assign InputDataReceived = InputDataReceived_P | InputDataReceived_R;
assign True              = True_R              | True_P;
assign False             = False_R             | False_P;
assign Finish            = Finish_R            | Finish_P;
assign OutL              = PredictionState ? Low_P                        : Low_R;
assign OutH              = PredictionState ? High_P                       : High_R;
assign Read_L            = PredictionState ? ReadP_L                      : ReadL;
assign Read_H            = PredictionState ? ReadP_H                      : ReadH;
assign Address_L         = PredictionState ? {{1'b1},PredictionAddress_L} : {{1'b0},AddressL};
assign Address_H         = PredictionState ? {{1'b1},PredictionAddress_H} : {{1'b0},AddressH};
assign Burst_L           = PredictionState ? BurstP_L                     : BurstR_L;
assign Burst_H           = PredictionState ? BurstP_H                     : BurstR_H;
//assign FirstWord_L       = PredictionState ? FirstWordP_L                 : FirstWordR_L;
//assign FirstWord_H       = PredictionState ? FirstWordP_H                 : FirstWordR_H;
assign BurstEnd_L        = PredictionState ? BurstEndP_L                  : BurstEndR_L;
assign BurstEnd_H        = PredictionState ? BurstEndP_H                  : BurstEndR_H;


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	OutHigh <= {MIW{1'b0}};
else if (LoadOut_R|LoadOut_P)
	OutHigh <= OutH;
else
	OutHigh <= OutHigh;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	OutLow <= {MIW{1'b0}};
else if (LoadOut_R|LoadOut_P)
	OutLow <= OutL;
else
	OutLow <= OutLow;

end

LISA_Datapath
	#(.Precision (Precision),
	.ADW       (ADW),
	.DW        (DW),
	.AIW_L0    (AIW_L0),
	.MW_L0     (MW_L0),
	.BW_L0     (BW_L0),
	.AIW_L1    (AIW_L1),
	.MW_L1     (MW_L1),
	.BW_L1     (BW_L1),
	.AIW_L2    (AIW_L2),
	.MW_L2     (MW_L2),
	.BW_L2     (BW_L2),
	.AIW_L3    (AIW_L3),
	.MIW       (MIW),
	.MW_L3     (MW_L3),
	.BW_L3     (BW_L3))
	Datapath
	(.Clk               (Clk),
	.Reset              (Reset),
//===== MCGEMA CHANGE #10 START : ADDED in MCGEMA (4 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
	.Interrupt_L0       (Interrupt_L0),
	.Interrupt_L1       (Interrupt_L1),
	.Interrupt_L2       (Interrupt_L2),
	.Interrupt_L3       (Interrupt_L3),
//===== MCGEMA CHANGE #10 END =====
	.Ready_L            (Ready_L),
	.Ready_H            (Ready_H),
	.HLDataSel          (HLDataSel),
	.ZeroInvalidNTs     (ZeroInvalidNTs),
	.Init               (Init),
	.Start_L0           (Start_L0),
	.Start_L1           (Start_L1),
	.Start_L2           (Start_L2),
	.Start_L3           (Start_L3),
	.LoadMB_L0          (LoadMB_L0),
	.LoadMB_L1          (LoadMB_L1),
	.LoadMB_L2          (LoadMB_L2),
	.LoadMB_L3          (LoadMB_L3),
	.InputData_L        (InputData_L),
	.InputData_H        (InputData_H),
	.MemData_L          (MemData_L),
	.MemData_H          (MemData_H),
//===== MCGEMA CHANGE #11 START : ADDED in MCGEMA (46 line(s)) =====
//       note: layer memory interface promoted from internal wire to module port so the data structure can be shared between cores
	//
	.ArrayData_L_L0 (ArrayData_L_L0),
	.ArrayAddress_L_L0 (ArrayAddress_L_L0),
	.ArrayData_H_L0 (ArrayData_H_L0),
	.ArrayAddress_H_L0 (ArrayAddress_H_L0),
	.NextLayer_M_L_L0 (NextLayer_M_L_L0),
	.NextLayer_B_L_L0 (NextLayer_B_L_L0),
	.NextLayer_M_H_L0 (NextLayer_M_H_L0),
	.NextLayer_B_H_L0 (NextLayer_B_H_L0),
	.NextMB_Index_L_L0 (NextMB_Index_L_L0),
	.NextMB_Index_H_L0 (NextMB_Index_H_L0),
	.MemReadEn_L_L0 (MemReadEn_L_L0),
	.MemReadEn_H_L0 (MemReadEn_H_L0),
	.ReadNextMB_L_L0 (ReadNextMB_L_L0),
	.ReadNextMB_H_L0 (ReadNextMB_H_L0),
	//
	.ArrayData_L_L1 (ArrayData_L_L1),
	.ArrayAddress_L_L1 (ArrayAddress_L_L1),
	.ArrayData_H_L1 (ArrayData_H_L1),
	.ArrayAddress_H_L1 (ArrayAddress_H_L1),
	.NextLayer_M_L_L1 (NextLayer_M_L_L1),
	.NextLayer_B_L_L1 (NextLayer_B_L_L1),
	.NextLayer_M_H_L1 (NextLayer_M_H_L1),
	.NextLayer_B_H_L1 (NextLayer_B_H_L1),
	.NextMB_Index_L_L1 (NextMB_Index_L_L1),
	.NextMB_Index_H_L1 (NextMB_Index_H_L1),
	.MemReadEn_L_L1 (MemReadEn_L_L1),
	.MemReadEn_H_L1 (MemReadEn_H_L1),
	.ReadNextMB_L_L1 (ReadNextMB_L_L1),
	.ReadNextMB_H_L1 (ReadNextMB_H_L1),
	//
	.ArrayData_L_L2 (ArrayData_L_L2),
	.ArrayAddress_L_L2 (ArrayAddress_L_L2),
	.ArrayData_H_L2 (ArrayData_H_L2),
	.ArrayAddress_H_L2 (ArrayAddress_H_L2),
	.NextLayer_M_L_L2 (NextLayer_M_L_L2),
	.NextLayer_B_L_L2 (NextLayer_B_L_L2),
	.NextLayer_M_H_L2 (NextLayer_M_H_L2),
	.NextLayer_B_H_L2 (NextLayer_B_H_L2),
	.NextMB_Index_L_L2 (NextMB_Index_L_L2),
	.NextMB_Index_H_L2 (NextMB_Index_H_L2),
	.MemReadEn_L_L2 (MemReadEn_L_L2),
	.MemReadEn_H_L2 (MemReadEn_H_L2),
	.ReadNextMB_L_L2 (ReadNextMB_L_L2),
	.ReadNextMB_H_L2 (ReadNextMB_H_L2),
	//
//===== MCGEMA CHANGE #11 END =====
	.Address_L          (AddressL),
	.Address_H          (AddressH),
	.Read_L             (ReadL),
	.Read_H             (ReadH),
	.Burst_L            (BurstR_L),
	.Burst_H            (BurstR_H),
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) =====
//       - GEMA had: //.FirstWord_L        (FirstWordR_L),
//       - GEMA had: //.FirstWord_H        (FirstWordR_H),
	.FirstWord_L		(FirstWord_L),
	.FirstWord_H		(FirstWord_H),
//===== MCGEMA CHANGE #12 END =====
	.BurstEnd_L         (BurstEndR_L),
	.BurstEnd_H         (BurstEndR_H),
	.RangeViolation_L0  (RangeViolation_L0),
	.RangeViolation_L1  (RangeViolation_L1),
	.RangeViolation_L2  (RangeViolation_L2),
	.RangeViolation_L3  (RangeViolation_L3),
	.Corrected_L0       (Corrected_L0),
	.Corrected_L1       (Corrected_L1),
	.Corrected_L2       (Corrected_L2),
	.Corrected_L3       (Corrected_L3),
	.CorrectedArrayData (CorrectedArrayData),
	.Next_Low           (Low),
	.Next_High          (High),
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (20 new line(s), replaces 6) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: .Search_L_L0 (Search_L_L0),
//       - GEMA had: .Search_H_L0 (Search_H_L0),
//       - GEMA had: .Search_L_L1 (Search_L_L1),
//       - GEMA had: .Search_H_L1 (Search_H_L1),
//       - GEMA had: .Search_L_L2 (Search_L_L2),
//       - GEMA had: .Search_H_L2 (Search_H_L2)
	.Pip1				(Pip1),
	.Pip2	       	    (Pip2),
	.ip_start_L_L0 (ip_start_L_L0),
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_start_H_L0 (ip_start_H_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_start_L_L1 (ip_start_L_L1),
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_start_H_L1 (ip_start_H_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_start_L_L2 (ip_start_L_L2),
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_start_H_L2 (ip_start_H_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L0 (ip_start_L0),
	.ip_start_L1 (ip_start_L1),
	.ip_start_L2 (ip_start_L2),
	.ip_start_L3			 (ip_start_L3),
	.ip_end_L_L3			 (ip_end_L_L3),
	.ip_end_H_L3			 (ip_end_H_L3)
//===== MCGEMA CHANGE #13 END =====
    );

ReadChunkHandling
	#(.DW   (DW),
	.NBDW (NBDW),
	.NBNC (NBNC),
	.NBNR (NBNR),
	.ADW  (ADW),
	.MIW  (MIW)
	)
	ReadChunkManager
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.Start                 (Start),
//===== MCGEMA CHANGE #14 START : ADDED in MCGEMA (1 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
	.Interrupt_per		   (Interrupt_per),
//===== MCGEMA CHANGE #14 END =====
	.InputDataReady        (InputDataReady),
	.Corrected             (Corrected),
	.MemoryRangeViolation  (RangeViolation),
	.PredictionDone        (PredictionDone),
	.N                     (N),
	.NumOfReads            (NumOfReads),
	.NumOfChunks           (NumOfChunks),
	.NInvalidBits          (NInvalidBits),
	.InputData             (InputData),
	.Low                   (Low),
	.High                  (High),
	.CorrectedArrayData    (CorrectedArrayData),
	.NumOfRemainedChunks   (NumOfRemainedChunks),
	.TIAddress_L           (TIAddress_L),
	.TIAddress_H           (TIAddress_H),
	.OutLow                (Low_R),
	.OutHigh               (High_R),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
	.ChunkCounter          (ChunkCounter),
	.LoadOut               (LoadOut_R),
	.StartProcess          (StartProcess),
	.StartDataFetching     (StartDataFetching),
	.InputDataReceived     (InputDataReceived_R),
	.PredictionState       (PredictionState),
	.Finish                (Finish_R),
	.True                  (True_R),
	.False                 (False_R),
	.Done                  (Done),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
//===== MCGEMA CHANGE #15 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       - GEMA had: .HLDataSel             (HLDataSel)
	.HLDataSel             (HLDataSel),
	.Switch_start          (Switch_start)
//===== MCGEMA CHANGE #15 END =====
	);

Prediction
	#(.DW   (DW),
	.NBNC (NBNC),
	.ADW  (ADW),
	.NBDW (NBDW),
	.MIW  (MIW))
	Predictor
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.InputDataReady        (InputDataReady),
	.StartDataFetching     (StartDataFetching),
	.TIReady_L             (TIReady_L),
	.TIReady_H             (TIReady_H),
	.PDSDataReady_L        (Ready_L),
	.PDSDataReady_H        (Ready_H),
	.InputData             (InputData),
	.NumOfRemainedChunks   (NumOfRemainedChunks),
	.TIAddress_L           (TIAddress_L),
	.TIAddress_H           (TIAddress_H),
	.TransformedIndex_L    (TransformedIndex_L),
	.TransformedIndex_H    (TransformedIndex_H),
	.PredictionData_L      (MemData_L),
	.PredictionData_H      (MemData_H),
	.TransformedIndexCnt_L (PredictionAddress_L),
	.TransformedIndexCnt_H (PredictionAddress_H),
	.TIAddressReg_L        (TIAddressReg_L),
	.TIAddressReg_H        (TIAddressReg_H),
	.ReadTI_L              (ReadTI_L),
	.ReadTI_H              (ReadTI_H),
	.ReadP_L               (ReadP_L),
	.ReadP_H               (ReadP_H),
	.Burst_L               (BurstP_L),
	.Burst_H               (BurstP_H),
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (2 new line(s), replaces 2) =====
//       - GEMA had: //.FirstWord_L           (FirstWordP_L),
//       - GEMA had: //.FirstWord_H           (FirstWordP_H),
	.FirstWord_L		   (FirstWord_L),
	.FirstWord_H		   (FirstWord_H),
//===== MCGEMA CHANGE #16 END =====
	.BurstEnd_L            (BurstEndP_L),
	.BurstEnd_H            (BurstEndP_H),
	.OutLow                (Low_P),
	.OutHigh               (High_P),
	.InputDataReceived     (InputDataReceived_P),
	.MemDataReceived_L     (MemDataReceived_L),
	.MemDataReceived_H     (MemDataReceived_H),
	.LoadOut               (LoadOut_P),
	.PredictionDone        (PredictionDone),
	.True                  (True_P),
	.False                 (False_P),
//===== MCGEMA CHANGE #17 START : MODIFIED vs GEMA (3 new line(s), replaces 1) =====
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       note: resource request raised toward the CoresController
//       - GEMA had: .Finish                (Finish_P)
	.Finish                (Finish_P),
	.Switch_end            (Switch_end),
	.Req_p				   (Req_p)
//===== MCGEMA CHANGE #17 END =====
	);
//===== MCGEMA CHANGE #18 : REMOVED vs GEMA (1 line(s)) =====
//===== MCGEMA CHANGE #18 END =====

LISA_Controller Controller
	(.Clk               (Clk),
	.Reset             (Reset),
	.Start             (StartProcess),
	.RangeViolation_L0 (RangeViolation_L0),
	.RangeViolation_L1 (RangeViolation_L1),
	.RangeViolation_L2 (RangeViolation_L2),
	.RangeViolation_L3 (RangeViolation_L3),
	.Corrected_L0      (Corrected_L0),
	.Corrected_L1      (Corrected_L1),
	.Corrected_L2      (Corrected_L2),
	.Corrected_L3      (Corrected_L3),
//===== MCGEMA CHANGE #19 START : ADDED in MCGEMA (2 line(s)) =====
	// IMP-IMPLICIT-01 (CHANGE #53 declares these): both are OUTPUTS of
	// LISA_Controller that nothing in LISA reads. LISA_Datapath has its own
	// ArrayReady_L, driven by MemoryController -- a DIFFERENT net with the
	// same name one level down. Leaving these undeclared made a dangling
	// output look like an ordinary connection; the declaration says plainly
	// that the controller drives them and no one listens.
	.ArrayReady_L	   (ArrayReady_L),
	.ArrayReady_H	   (ArrayReady_H),
//===== MCGEMA CHANGE #19 END =====
	.Init              (Init),
	.Start_L0          (Start_L0),
	.Start_L1          (Start_L1),
	.Start_L2          (Start_L2),
	.Start_L3          (Start_L3),
	.LoadMB_L0         (LoadMB_L0),
	.LoadMB_L1         (LoadMB_L1),
	.LoadMB_L2         (LoadMB_L2),
	.LoadMB_L3         (LoadMB_L3),
	.RangeViolation    (RangeViolation),
	.Corrected         (Corrected)
    );	

//===== MCGEMA CHANGE #20 : REMOVED vs GEMA (1 line(s)) =====
//===== MCGEMA CHANGE #20 END =====
endmodule
