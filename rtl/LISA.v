//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA.v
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
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (145 new line(s), replaces 72) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); stage-switch handshake (E-RMI <-> prefetching) =====
//       - GEMA had: 	  parameter ADW       = 66,
//       - GEMA had: 	  parameter DW        = 42,
//       - GEMA had: 	  parameter NBDW      = 5,
//       - GEMA had: 	  parameter NBNC      = 8,
//       - GEMA had: 	  parameter NBNR      = 32,
//       - GEMA had:       parameter AIW_L0    = 9,
//       - GEMA had: 	  parameter MW_L0     = 88,
//       - GEMA had: 	  parameter BW_L0     = 11,
//       - GEMA had: 	  parameter AIW_L1    = 13,
//       - GEMA had: 	  parameter MW_L1     = 88,
//       - GEMA had: 	  parameter BW_L1     = 61,
//       - GEMA had:       parameter AIW_L2    = 17,
//       - GEMA had: 	  parameter MW_L2     = 88,
//       - GEMA had: 	  parameter BW_L2     = 67,
//       - GEMA had: 	  parameter AIW_L3    = 8,
//       - GEMA had: 	  parameter MIW       = 24,
//       - GEMA had: 	  parameter MW_L3     = 88,
//       - GEMA had: 	  parameter BW_L3     = 74)
//       - GEMA had: 	 (input                   Clk,
//       - GEMA had: 	  input                   Reset,
//       - GEMA had: 	  input                   Start,
//       - GEMA had: 	  input                   InputDataReady,
//       - GEMA had: 	  input                   Ready_L,
//       - GEMA had: 	  input                   Ready_H,
//       - GEMA had: 	  input                   TIReady_L,
//       - GEMA had: 	  input                   TIReady_H,
//       - GEMA had: 	  input      [DW-1:0]     InputData,
//       - GEMA had: 	  input      [MIW-1:0]    N,
//       - GEMA had: 	  input      [NBNR-1:0]   NumOfReads,
//       - GEMA had: 	  input      [NBNC-1:0]   NumOfChunks,
//       - GEMA had: 	  input      [NBDW-1:0]   NInvalidBits,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_L,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_H,
//       - GEMA had: 	  input      [MIW-1:0]    TransformedIndex_L,
//       - GEMA had: 	  input      [MIW-1:0]    TransformedIndex_H,
//       - GEMA had:       output     [MIW:0]      Address_L,
//       - GEMA had: 	  output     [MIW:0]      Address_H,
//       - GEMA had: 	  output     [MIW-1:0]    TIAddressReg_L,
//       - GEMA had: 	  output     [MIW-1:0]    TIAddressReg_H,
//       - GEMA had: 	  output     [NBNC-1:0]   ChunkCounter,
//       - GEMA had: 	  output reg [MIW-1:0]    OutLow,
//       - GEMA had: 	  output reg [MIW-1:0]    OutHigh,
//       - GEMA had: 	  output                  InputDataReceived,
//       - GEMA had: 	  output                  Read_L,
//       - GEMA had: 	  output                  Read_H,
//       - GEMA had: 	  output                  Burst_L,
//       - GEMA had: 	  output                  Burst_H,
//       - GEMA had: 	  output                  FirstWord_L,
//       - GEMA had: 	  output                  FirstWord_H,
//       - GEMA had: 	  output                  BurstEnd_L,
//       - GEMA had: 	  output                  BurstEnd_H,
//       - GEMA had: 	  output                  ReadTI_L,
//       - GEMA had: 	  output                  ReadTI_H,
//       - GEMA had: 	  output                  CorrectedChunk,
//       - GEMA had: 	  output                  Finish,
//       - GEMA had: 	  output                  True,
//       - GEMA had: 	  output                  False,
//       - GEMA had: 	  output                  Done,
//       - GEMA had: 	output Start_L0,
//       - GEMA had: 	output Start_L1,
//       - GEMA had: 	output Start_L2,
//       - GEMA had: 	output Start_L3,
//       - GEMA had: 	output End_L0,
//       - GEMA had: 	output End_L1,
//       - GEMA had: 	output End_L2,
//       - GEMA had: 	output End_L3,
//       - GEMA had: 		  output Search_L_L0,
//       - GEMA had: output Search_H_L0,
//       - GEMA had: output Search_L_L1,
//       - GEMA had: output Search_H_L1,
//       - GEMA had: output Search_L_L2,
//       - GEMA had: output Search_H_L2
	parameter ADW       = 66,
	parameter DW        = 42,
	parameter NBDW      = 5,
	parameter NBNC      = 8,
	parameter NBNR      = 32,
	parameter AIW_L0    = 9,
	parameter MW_L0     = 88,
	parameter BW_L0     = 11,
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
	parameter AIW_L1    = 13,
	parameter MW_L1     = 88,
	parameter BW_L1     = 61,
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
	parameter AIW_L2    = 17,
	parameter MW_L2     = 88,
	parameter BW_L2     = 67,
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
	//
	parameter AIW_L3    = 8,
	parameter MIW       = 24,
	parameter MW_L3     = 88,
	parameter BW_L3     = 74,
	parameter AIW       = 9,
	parameter MW_out    = 88,
	parameter BW_out    = 61)
	(input                  Clk,
	input                   Reset,
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
	input					Interrupt_L3,
	input					Interrupt_per,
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
//===== MCGEMA CHANGE #2 END =====
    );
//===== MCGEMA CHANGE #3 : REMOVED vs GEMA (9 line(s)) — per-layer End_L0..L3 strobes removed with their ports; only GEMA's testbench layer profiler used them, the end of a stage is now reported by the ip_end handshake =====
//       - GEMA had: 
//       - GEMA had: wire End_L0;
//       - GEMA had: wire End_L1;
//       - GEMA had: wire End_L2;
//       - GEMA had: wire End_L3;
//       - GEMA had: assign End_L0 = Corrected_L0 | RangeViolation_L0;
//       - GEMA had: assign End_L1 = Corrected_L1 | RangeViolation_L1;
//       - GEMA had: assign End_L2 = Corrected_L2 | RangeViolation_L2;
//       - GEMA had: assign End_L3 = Corrected_L3 | RangeViolation_L3;
//===== MCGEMA CHANGE #3 END =====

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
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (4 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01: see CHANGE #12 (controller instance). Declared before use, as Verilog-2001
// requires and as every other net in this file already is.
wire              ArrayReady_L;
wire              ArrayReady_H;
//===== MCGEMA CHANGE #4 END =====

//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — resource request toward the management layer (mc_top): Req follows Corrected =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #5 END =====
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
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (126 new line(s), replaces 62) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	  .ADW       (ADW),
//       - GEMA had: 	  .DW        (DW),
//       - GEMA had:       .AIW_L0    (AIW_L0),
//       - GEMA had: 	  .MW_L0     (MW_L0),
//       - GEMA had: 	  .BW_L0     (BW_L0),
//       - GEMA had: 	  .AIW_L1    (AIW_L1),
//       - GEMA had: 	  .MW_L1     (MW_L1),
//       - GEMA had: 	  .BW_L1     (BW_L1),
//       - GEMA had:       .AIW_L2    (AIW_L2),
//       - GEMA had: 	  .MW_L2     (MW_L2),
//       - GEMA had: 	  .BW_L2     (BW_L2),
//       - GEMA had: 	  .AIW_L3    (AIW_L3),
//       - GEMA had: 	  .MIW       (MIW),
//       - GEMA had: 	  .MW_L3     (MW_L3),
//       - GEMA had: 	  .BW_L3     (BW_L3))
//       - GEMA had: 	  Datapath
//       - GEMA had: 	 (.Clk                (Clk),
//       - GEMA had: 	  .Reset              (Reset),
//       - GEMA had: 	  .Ready_L            (Ready_L),
//       - GEMA had: 	  .Ready_H            (Ready_H),
//       - GEMA had: 	  .HLDataSel          (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs     (ZeroInvalidNTs),
//       - GEMA had: 	  .Init               (Init),
//       - GEMA had: 	  .Start_L0           (Start_L0),
//       - GEMA had: 	  .Start_L1           (Start_L1),
//       - GEMA had: 	  .Start_L2           (Start_L2),
//       - GEMA had: 	  .Start_L3           (Start_L3),
//       - GEMA had: 	  .LoadMB_L0          (LoadMB_L0),
//       - GEMA had: 	  .LoadMB_L1          (LoadMB_L1),
//       - GEMA had: 	  .LoadMB_L2          (LoadMB_L2),
//       - GEMA had: 	  .LoadMB_L3          (LoadMB_L3),
//       - GEMA had: 	  .InputData_L        (InputData_L),
//       - GEMA had: 	  .InputData_H        (InputData_H),
//       - GEMA had: 	  .MemData_L          (MemData_L),
//       - GEMA had: 	  .MemData_H          (MemData_H),
//       - GEMA had: 	  .Address_L          (AddressL),
//       - GEMA had: 	  .Address_H          (AddressH),
//       - GEMA had: 	  .Read_L             (ReadL),
//       - GEMA had: 	  .Read_H             (ReadH),
//       - GEMA had: 	  .Burst_L            (BurstR_L),
//       - GEMA had: 	  .Burst_H            (BurstR_H),
//       - GEMA had: 	  //.FirstWord_L        (FirstWordR_L),
//       - GEMA had: 	  //.FirstWord_H        (FirstWordR_H),
//       - GEMA had: 	  .BurstEnd_L         (BurstEndR_L),
//       - GEMA had: 	  .BurstEnd_H         (BurstEndR_H),
//       - GEMA had: 	  .RangeViolation_L0  (RangeViolation_L0),
//       - GEMA had:       .RangeViolation_L1  (RangeViolation_L1),
//       - GEMA had:       .RangeViolation_L2  (RangeViolation_L2),
//       - GEMA had:       .RangeViolation_L3  (RangeViolation_L3),
//       - GEMA had: 	  .Corrected_L0       (Corrected_L0),
//       - GEMA had: 	  .Corrected_L1       (Corrected_L1),
//       - GEMA had: 	  .Corrected_L2       (Corrected_L2),
//       - GEMA had: 	  .Corrected_L3       (Corrected_L3),
//       - GEMA had: 	  .CorrectedArrayData (CorrectedArrayData),
//       - GEMA had: 	  .Next_Low           (Low),
//       - GEMA had: 	  .Next_High          (High),
//       - GEMA had: 	.Search_L_L0 (Search_L_L0),
//       - GEMA had: 	.Search_H_L0 (Search_H_L0),
//       - GEMA had: 	.Search_L_L1 (Search_L_L1),
//       - GEMA had: 	.Search_H_L1 (Search_H_L1),
//       - GEMA had: 	.Search_L_L2 (Search_L_L2),
//       - GEMA had: 	.Search_H_L2 (Search_H_L2)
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
	.Interrupt_L0       (Interrupt_L0),
	.Interrupt_L1       (Interrupt_L1),
	.Interrupt_L2       (Interrupt_L2),
	.Interrupt_L3       (Interrupt_L3),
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
	.Address_L          (AddressL),
	.Address_H          (AddressH),
	.Read_L             (ReadL),
	.Read_H             (ReadH),
	.Burst_L            (BurstR_L),
	.Burst_H            (BurstR_H),
	.FirstWord_L		(FirstWord_L),
	.FirstWord_H		(FirstWord_H),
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
//===== MCGEMA CHANGE #6 END =====
    );

ReadChunkHandling
	#(.DW   (DW),
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (6 new line(s), replaces 6) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	  .NBDW (NBDW),
//       - GEMA had: 	  .NBNC (NBNC),
//       - GEMA had: 	  .NBNR (NBNR),
//       - GEMA had: 	  .ADW  (ADW),
//       - GEMA had: 	  .MIW  (MIW)
//       - GEMA had: 	  )
	.NBDW (NBDW),
	.NBNC (NBNC),
	.NBNR (NBNR),
	.ADW  (ADW),
	.MIW  (MIW)
	)
//===== MCGEMA CHANGE #7 END =====
	ReadChunkManager
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (37 new line(s), replaces 35) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage-switch handshake (E-RMI <-> prefetching) =====
//       - GEMA had: 	  (.Clk                   (Clk),
//       - GEMA had: 	   .Reset                 (Reset),
//       - GEMA had: 	   .Start                 (Start),
//       - GEMA had: 	   .InputDataReady        (InputDataReady),
//       - GEMA had: 	   .Corrected             (Corrected),
//       - GEMA had: 	   .MemoryRangeViolation  (RangeViolation),
//       - GEMA had: 	   .PredictionDone        (PredictionDone),
//       - GEMA had: 	   .N                     (N),
//       - GEMA had: 	   .NumOfReads            (NumOfReads),
//       - GEMA had: 	   .NumOfChunks           (NumOfChunks),
//       - GEMA had: 	   .NInvalidBits          (NInvalidBits),
//       - GEMA had: 	   .InputData             (InputData),
//       - GEMA had: 	   .Low                   (Low),
//       - GEMA had: 	   .High                  (High),
//       - GEMA had: 	   .CorrectedArrayData    (CorrectedArrayData),
//       - GEMA had: 	   .NumOfRemainedChunks   (NumOfRemainedChunks),
//       - GEMA had: 	   .TIAddress_L           (TIAddress_L),
//       - GEMA had: 	   .TIAddress_H           (TIAddress_H),
//       - GEMA had: 	   .OutLow                (Low_R),
//       - GEMA had: 	   .OutHigh               (High_R),
//       - GEMA had: 	   .InputData_L           (InputData_L),
//       - GEMA had: 	   .InputData_H           (InputData_H),
//       - GEMA had: 	   .ChunkCounter          (ChunkCounter),
//       - GEMA had: 	   .LoadOut               (LoadOut_R),
//       - GEMA had: 	   .StartProcess          (StartProcess),
//       - GEMA had: 	   .StartDataFetching     (StartDataFetching),
//       - GEMA had: 	   .InputDataReceived     (InputDataReceived_R),
//       - GEMA had: 	   .PredictionState       (PredictionState),
//       - GEMA had: 	   .Finish                (Finish_R),
//       - GEMA had: 	   .True                  (True_R),
//       - GEMA had: 	   .False                 (False_R),
//       - GEMA had: 	   .Done                  (Done),
//       - GEMA had: 	   .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	   .HLDataSel             (HLDataSel)
//       - GEMA had: 	   );
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.Start                 (Start),
	.Interrupt_per		   (Interrupt_per),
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
	.HLDataSel             (HLDataSel),
	.Switch_start          (Switch_start)
	);
//===== MCGEMA CHANGE #8 END =====

Prediction
	#(.DW   (DW),
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (4 new line(s), replaces 4) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	  .NBNC (NBNC),
//       - GEMA had: 	  .ADW  (ADW),
//       - GEMA had: 	  .NBDW (NBDW),
//       - GEMA had: 	  .MIW  (MIW))
	.NBNC (NBNC),
	.ADW  (ADW),
	.NBDW (NBDW),
	.MIW  (MIW))
//===== MCGEMA CHANGE #9 END =====
	Predictor
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (43 new line(s), replaces 41) — stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 	 (.Clk                   (Clk),
//       - GEMA had: 	  .Reset                 (Reset),
//       - GEMA had: 	  .InputDataReady        (InputDataReady),
//       - GEMA had: 	  .StartDataFetching     (StartDataFetching),
//       - GEMA had: 	  .TIReady_L             (TIReady_L),
//       - GEMA had: 	  .TIReady_H             (TIReady_H),
//       - GEMA had: 	  .PDSDataReady_L        (Ready_L),
//       - GEMA had: 	  .PDSDataReady_H        (Ready_H),
//       - GEMA had: 	  .InputData             (InputData),
//       - GEMA had: 	  .NumOfRemainedChunks   (NumOfRemainedChunks),
//       - GEMA had: 	  .TIAddress_L           (TIAddress_L),
//       - GEMA had: 	  .TIAddress_H           (TIAddress_H),
//       - GEMA had: 	  .TransformedIndex_L    (TransformedIndex_L),
//       - GEMA had: 	  .TransformedIndex_H    (TransformedIndex_H),
//       - GEMA had: 	  .PredictionData_L      (MemData_L),
//       - GEMA had: 	  .PredictionData_H      (MemData_H),
//       - GEMA had: 	  .TransformedIndexCnt_L (PredictionAddress_L),
//       - GEMA had: 	  .TransformedIndexCnt_H (PredictionAddress_H),
//       - GEMA had: 	  .TIAddressReg_L        (TIAddressReg_L),
//       - GEMA had: 	  .TIAddressReg_H        (TIAddressReg_H),
//       - GEMA had: 	  .ReadTI_L              (ReadTI_L),
//       - GEMA had: 	  .ReadTI_H              (ReadTI_H),
//       - GEMA had: 	  .ReadP_L               (ReadP_L),
//       - GEMA had: 	  .ReadP_H               (ReadP_H),
//       - GEMA had: 	  .Burst_L               (BurstP_L),
//       - GEMA had: 	  .Burst_H               (BurstP_H),
//       - GEMA had: 	  //.FirstWord_L           (FirstWordP_L),
//       - GEMA had: 	  //.FirstWord_H           (FirstWordP_H),
//       - GEMA had: 	  .BurstEnd_L            (BurstEndP_L),
//       - GEMA had: 	  .BurstEnd_H            (BurstEndP_H),
//       - GEMA had: 	  .OutLow                (Low_P),
//       - GEMA had: 	  .OutHigh               (High_P),
//       - GEMA had: 	  .InputDataReceived     (InputDataReceived_P),
//       - GEMA had: 	  .MemDataReceived_L     (MemDataReceived_L),
//       - GEMA had: 	  .MemDataReceived_H     (MemDataReceived_H),
//       - GEMA had: 	  .LoadOut               (LoadOut_P),
//       - GEMA had: 	  .PredictionDone        (PredictionDone),
//       - GEMA had: 	  .True                  (True_P),
//       - GEMA had: 	  .False                 (False_P),
//       - GEMA had: 	  .Finish                (Finish_P)
//       - GEMA had: 	 );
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
	.FirstWord_L		   (FirstWord_L),
	.FirstWord_H		   (FirstWord_H),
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
	.Finish                (Finish_P),
	.Switch_end            (Switch_end),
	.Req_p				   (Req_p)
	);
//===== MCGEMA CHANGE #10 END =====

//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	 
//===== MCGEMA CHANGE #11 END =====
LISA_Controller Controller
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (30 new line(s), replaces 22) — controller instance: its ArrayReady_L/H outputs now go to declared nets (IMP-IMPLICIT-01, nothing reads them), plus indentation =====
//       - GEMA had: 	 (.Clk               (Clk),
//       - GEMA had: 	  .Reset             (Reset),
//       - GEMA had: 	  .Start             (StartProcess),
//       - GEMA had: 	  .RangeViolation_L0 (RangeViolation_L0),
//       - GEMA had:       .RangeViolation_L1 (RangeViolation_L1),
//       - GEMA had:       .RangeViolation_L2 (RangeViolation_L2),
//       - GEMA had:       .RangeViolation_L3 (RangeViolation_L3),
//       - GEMA had: 	  .Corrected_L0      (Corrected_L0),
//       - GEMA had:       .Corrected_L1      (Corrected_L1),
//       - GEMA had:       .Corrected_L2      (Corrected_L2),
//       - GEMA had:       .Corrected_L3      (Corrected_L3),
//       - GEMA had: 	  .Init              (Init),
//       - GEMA had: 	  .Start_L0          (Start_L0),
//       - GEMA had: 	  .Start_L1          (Start_L1),
//       - GEMA had: 	  .Start_L2          (Start_L2),
//       - GEMA had: 	  .Start_L3          (Start_L3),
//       - GEMA had: 	  .LoadMB_L0         (LoadMB_L0),
//       - GEMA had: 	  .LoadMB_L1         (LoadMB_L1),
//       - GEMA had: 	  .LoadMB_L2         (LoadMB_L2),
//       - GEMA had: 	  .LoadMB_L3         (LoadMB_L3),
//       - GEMA had: 	  .RangeViolation    (RangeViolation),
//       - GEMA had: 	  .Corrected         (Corrected)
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
	// IMP-IMPLICIT-01 (CHANGE #4 declares these): both are OUTPUTS of
	// LISA_Controller that nothing in LISA reads. LISA_Datapath has its own
	// ArrayReady_L, driven by MemoryController -- a DIFFERENT net with the
	// same name one level down. Leaving these undeclared made a dangling
	// output look like an ordinary connection; the declaration says plainly
	// that the controller drives them and no one listens.
	.ArrayReady_L	   (ArrayReady_L),
	.ArrayReady_H	   (ArrayReady_H),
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
//===== MCGEMA CHANGE #12 END =====
    );	
//===== MCGEMA CHANGE #13 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #13 END =====

endmodule
