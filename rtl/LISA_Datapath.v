//============================================================================
//  LISA_Datapath.v  --  MCGEMA (multi-core)
//
//  Derived from the GEMA single-core source of the same name.
//  Differences vs GEMA: 19 change block(s), 157 line(s) added/modified, 20 removed.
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
// Create Date:    19:07:47 11/26/2021 
// Design Name: 
// Module Name:    LISA_Datapath 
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

module LISA_Datapath
	#(parameter Precision = 6,
	parameter ADW       = 66,
	parameter DW        = 42,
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
//===== MCGEMA CHANGE #3 START : ADDED in MCGEMA (2 line(s)) =====
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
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
//===== MCGEMA CHANGE #5 START : ADDED in MCGEMA (4 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
	input					Interrupt_L3,
//===== MCGEMA CHANGE #5 END =====
	input                   Ready_L,
	input                   Ready_H,
	input                   HLDataSel,
	input                   ZeroInvalidNTs,
	input                   Init,
	input                   Start_L0,
	input                   Start_L1,
	input                   Start_L2,
	input                   Start_L3,
	input                   LoadMB_L0,
	input                   LoadMB_L1,
	input                   LoadMB_L2,
	input                   LoadMB_L3,
	input  [ADW-1:0]        InputData_L,
	input  [ADW-1:0]        InputData_H,
	input  [ADW-1:0]        MemData_L,
	input  [ADW-1:0]        MemData_H,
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
	output [MIW-1:0]    	Address_L,
	output [MIW-1:0]    	Address_H,
	output                  Read_L,
	output                  Read_H,
	output                  Burst_L,
	output                  Burst_H,
	output                  FirstWord_L,
	output                  FirstWord_H,
	output                  BurstEnd_L,
	output                  BurstEnd_H,
	output                  RangeViolation_L0,
	output                  RangeViolation_L1,
	output                  RangeViolation_L2,
	output                  RangeViolation_L3,
	output                  Corrected_L0,
	output                  Corrected_L1,
	output                  Corrected_L2,
	output                  Corrected_L3,
	output [DW-1:0]     	CorrectedArrayData,
	output [MIW-1:0]    	Next_Low,
	output [MIW-1:0]    	Next_High,
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (20 new line(s), replaces 6) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: output Search_L_L0,
//       - GEMA had: output Search_H_L0,
//       - GEMA had: output Search_L_L1,
//       - GEMA had: output Search_H_L1,
//       - GEMA had: output Search_L_L2,
//       - GEMA had: output Search_H_L2
	output 				    Pip1,
	output 				    Pip2,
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
	output ip_start_L3,
	output ip_end_L_L3,
	output ip_end_H_L3
//===== MCGEMA CHANGE #7 END =====
    );	 


reg  [MIW-1:0]    Range1_L3;
reg  [MIW-1:0]    Range2_L3;

reg  [AIW_L0-1:0] Range3_L0;
reg  [AIW_L1-1:0] Range3_L1;
reg  [AIW_L2-1:0] Range3_L2;
reg  [MIW-1:0]    Range3_L3;

reg  [AIW_L0-1:0] NRange3Sub_L0;
reg  [AIW_L1-1:0] NRange3Sub_L1;
reg  [AIW_L2-1:0] NRange3Sub_L2;
reg  [MIW-1:0]    NRange3Sub_L3;

reg  [AIW_L0-1:0] N_L0;
reg  [AIW_L1-1:0] N_L1;
reg  [AIW_L2-1:0] N_L2;
reg  [MIW-1:0]    N_L3;


reg  [MW_L0-1:0]  M_L0;
reg  [BW_L0-1:0]  B_L0;
wire [MW_L1-1:0]  M_L1_L;
wire [BW_L1-1:0]  B_L1_L;
wire [MW_L1-1:0]  M_L1_H;
wire [BW_L1-1:0]  B_L1_H;
wire [MW_L2-1:0]  M_L2_L;
wire [BW_L2-1:0]  B_L2_L;
wire [MW_L2-1:0]  M_L2_H;
wire [BW_L2-1:0]  B_L2_H;
wire [MW_L3-1:0]  M_L3_L;
wire [BW_L3-1:0]  B_L3_L;
wire [MW_L3-1:0]  M_L3_H;
wire [BW_L3-1:0]  B_L3_H;
wire [AIW_L0-1:0] Prediction_L0_L;
wire [AIW_L0-1:0] Prediction_L0_H;
wire [AIW_L1-1:0] Prediction_L1_L;
wire [AIW_L1-1:0] Prediction_L1_H;
wire [AIW_L2-1:0] Prediction_L2_L;
wire [AIW_L2-1:0] Prediction_L2_H;
wire [MIW-1:0]    Prediction_L3_L;
wire [MIW-1:0]    Prediction_L3_H;
wire [MIW-1:0]    LowBound_L;
wire [MIW-1:0]    HighBound_L;
wire [MIW-1:0]    LowBound_H;
wire [MIW-1:0]    HighBound_H;
wire [AIW_L3-1:0] WriteAddress_L;
wire [AIW_L3-1:0] WriteAddress_H;
wire [MIW-1:0]    MemSingleWordAddress_L;
wire [MIW-1:0]    MemSingleWordAddress_H;
wire              ArrayReady_L;
wire              ArrayReady_H;
wire              MemBurstReadEn_L;
wire              MemBurstReadEn_H;
wire              MemSingleWordReadEn_L;
wire              MemSingleWordReadEn_H;
wire              Writing_L;
wire              Writing_H;
wire              Write_L;
wire              Write_H;
wire              DataReady_L;
wire              DataReady_H;


assign Next_Low  = Prediction_L3_L;
assign Next_High = Prediction_L3_H;
	 
Layer0 
   #(.ADW       (ADW),
	.MIW       (MIW),
	.AIW       (AIW_L0),
	.MW        (MW_L0),
	.BW        (BW_L0),
	.Precision (Precision),
	.MW_out    (MW_L1),
	.BW_out    (BW_L1))
	L0
	(.Clk                  (Clk),
	.Reset                 (Reset),
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: //.Init                  (Init),
	.Interrupt_L0          (Interrupt_L0),
//===== MCGEMA CHANGE #8 END =====
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L0),
	.LoadMB                (LoadMB_L0),
	.Range3                (Range3_L0),
	.NRange3Sub            (NRange3Sub_L0),
	.N                     (N_L0),
	.N_L3                  (N_L3),
	.M_In_L                (M_L0),
	.B_In_L                (B_L0),
	.M_In_H                (M_L0),
	.B_In_H                (B_L0),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
//===== MCGEMA CHANGE #9 START : ADDED in MCGEMA (16 line(s)) =====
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
//===== MCGEMA CHANGE #9 END =====
	.CorrectedPrediction_L (Prediction_L0_L),
	.CorrectedPrediction_H (Prediction_L0_H),
	.M_Out_L               (M_L1_L),
	.B_Out_L               (B_L1_L),
	.M_Out_H               (M_L1_H),
	.B_Out_H               (B_L1_H),
	.RangeViolation        (RangeViolation_L0),
	.Corrected             (Corrected_L0),
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (5 new line(s), replaces 2) =====
//       note: stage start/end handshake reported to the CoresController
//       note: Search port replaced by the ip_start/ip_end handshake
//       - GEMA had: .Search_L   (Search_L_L0),
//       - GEMA had: .Search_H   (Search_H_L0)
	.ip_start_L_L0 (ip_start_L_L0),
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_start_H_L0 (ip_start_H_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_start_L0(ip_start_L0)
//===== MCGEMA CHANGE #10 END =====
	);
	 
Layer1 
   #(.ADW       (ADW),
	.MIW       (MIW),
	.AIW       (AIW_L1),
	.MW        (MW_L1),
	.BW        (BW_L1),
	.Precision (Precision),
	.MW_out    (MW_L2),
	.BW_out    (BW_L2))
	L1
	(.Clk                   (Clk),
	.Reset                 (Reset),
//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: //.Init                  (Init),
	.Interrupt_L1          (Interrupt_L1),
//===== MCGEMA CHANGE #11 END =====
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L1),
	.LoadMB                (LoadMB_L1),
	.Range3                (Range3_L1),
	.NRange3Sub            (NRange3Sub_L1),
	.N                     (N_L1),
	.N_L3                  (N_L3),
	.M_In_L                (M_L1_L),
	.B_In_L                (B_L1_L),
	.M_In_H                (M_L1_H),
	.B_In_H                (B_L1_H),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
//===== MCGEMA CHANGE #12 START : ADDED in MCGEMA (16 line(s)) =====
//       note: layer memory interface promoted from internal wire to module port so the data structure can be shared between cores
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
//===== MCGEMA CHANGE #12 END =====
	.CorrectedPrediction_L (Prediction_L1_L),
	.CorrectedPrediction_H (Prediction_L1_H),
	.M_Out_L               (M_L2_L),
	.B_Out_L               (B_L2_L),
	.M_Out_H               (M_L2_H),
	.B_Out_H               (B_L2_H),
	.RangeViolation        (RangeViolation_L1),
	.Corrected             (Corrected_L1),
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (6 new line(s), replaces 2) =====
//       note: stage start/end handshake reported to the CoresController
//       note: Search port replaced by the ip_start/ip_end handshake
//       - GEMA had: .Search_L   (Search_L_L1),
//       - GEMA had: .Search_H   (Search_H_L1)
	.Pip1					(Pip1),
	.ip_start_L_L1 (ip_start_L_L1),
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_start_H_L1 (ip_start_H_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_start_L1(ip_start_L1)
//===== MCGEMA CHANGE #13 END =====
    );
	
Layer2 
    #(.ADW     (ADW),
	.MIW       (MIW),
	.AIW       (AIW_L2),
	.MW        (MW_L2),
	.BW        (BW_L2),
	.Precision (Precision),
	.MW_out    (MW_L3),
	.BW_out    (BW_L3))
	L2
	(.Clk                  (Clk),
	.Reset                 (Reset),
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: //.Init                  (Init),
	.Interrupt_L2          (Interrupt_L2),
//===== MCGEMA CHANGE #14 END =====
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L2),
	.LoadMB                (LoadMB_L2),
	.Range3                (Range3_L2),
	.NRange3Sub            (NRange3Sub_L2),
	.N                     (N_L2),
	.N_L3                  (N_L3),
	.M_In_L                (M_L2_L),
	.B_In_L                (B_L2_L),
	.M_In_H                (M_L2_H),
	.B_In_H                (B_L2_H),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
//===== MCGEMA CHANGE #15 START : ADDED in MCGEMA (16 line(s)) =====
//       note: layer memory interface promoted from internal wire to module port so the data structure can be shared between cores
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
//===== MCGEMA CHANGE #15 END =====
	.CorrectedPrediction_L (Prediction_L2_L),
	.CorrectedPrediction_H (Prediction_L2_H),
	.M_Out_L               (M_L3_L),
	.B_Out_L               (B_L3_L),
	.M_Out_H               (M_L3_H),
	.B_Out_H               (B_L3_H),
	.RangeViolation        (RangeViolation_L2),
	.Corrected             (Corrected_L2),
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (5 new line(s), replaces 2) =====
//       note: stage start/end handshake reported to the CoresController
//       note: Search port replaced by the ip_start/ip_end handshake
//       - GEMA had: .Search_L   (Search_L_L2),
//       - GEMA had: .Search_H   (Search_H_L2)
	.ip_start_L_L2 (ip_start_L_L2),
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_start_H_L2 (ip_start_H_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L2(ip_start_L2)
//===== MCGEMA CHANGE #16 END =====
    );	

Layer3 
    #(.ADW       (ADW),
	  .AIW       (AIW_L3),
	  .MIW       (MIW),
	  .MW        (MW_L3),
	  .BW        (BW_L3),
	  .DW        (DW),
	  .Precision (Precision))
    L3
	(.Clk                    (Clk),
	 .Reset                  (Reset),
//===== MCGEMA CHANGE #17 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: //.Init                   (Init),
	.Interrupt_L3          (Interrupt_L3),
//===== MCGEMA CHANGE #17 END =====
	 .HLDataSel              (HLDataSel),
	 .Start                  (Start_L3),
	 .LoadMB                 (LoadMB_L3),
	 .ArrayReady_L           (ArrayReady_L),
	 .ArrayReady_H           (ArrayReady_H),
	 .DataReady_L            (DataReady_L),
	 .DataReady_H            (DataReady_H),
	 .Range1                 (Range1_L3),
	 .Range2                 (Range2_L3),
	 .Range3                 (Range3_L3),
	 .NRange3Sub             (NRange3Sub_L3),
	 .N                      (N_L3),
	 .M_In_L                 (M_L3_L),
	 .B_In_L                 (B_L3_L),
	 .M_In_H                 (M_L3_H),
	 .B_In_H                 (B_L3_H),
	 .InputData_L            (InputData_L),
	 .InputData_H            (InputData_H),
	 .MemData_L              (MemData_L),
	 .MemData_H              (MemData_H),
	 .WriteAddress_L         (WriteAddress_L),
	 .WriteAddress_H         (WriteAddress_H),
	 .Writing_L              (Writing_L),
	 .Writing_H              (Writing_H),
	 .Write_L                (Write_L),
	 .Write_H                (Write_H),
	 .MemBurstReadEn_L       (MemBurstReadEn_L),
	 .MemBurstReadEn_H       (MemBurstReadEn_H),
	 .MemSingleWordReadEn_L  (MemSingleWordReadEn_L),
	 .MemSingleWordReadEn_H  (MemSingleWordReadEn_H),
	 .MemSingleWordAddress_L (MemSingleWordAddress_L),
	 .MemSingleWordAddress_H (MemSingleWordAddress_H),
	 .LowBound_L             (LowBound_L),
	 .HighBound_L            (HighBound_L),
	 .LowBound_H             (LowBound_H),
	 .HighBound_H            (HighBound_H),
	 .CorrectedPrediction_L  (Prediction_L3_L),
	 .CorrectedPrediction_H  (Prediction_L3_H),
	 .CorrectedArrayData     (CorrectedArrayData),
	 .RangeViolation         (RangeViolation_L3),
//===== MCGEMA CHANGE #18 START : MODIFIED vs GEMA (5 new line(s), replaces 1) =====
//       note: stage start/end handshake reported to the CoresController
//       - GEMA had: .Corrected              (Corrected_L3)
	 .Corrected              (Corrected_L3),
	 .Pip2					 (Pip2),
	 .ip_start_L3			 (ip_start_L3),
	 .ip_end_L_L3			 (ip_end_L_L3),
	 .ip_end_H_L3			 (ip_end_H_L3)
//===== MCGEMA CHANGE #18 END =====
    );


MemoryController
   #(.MIW (MIW),
	 .AIW (AIW_L3))
	MemController
	(.Clk                    (Clk),
	 .Reset                  (Reset),
	 .MemBurstRead_L         (MemBurstReadEn_L),
	 .MemBurstRead_H         (MemBurstReadEn_H),
	 .MemSingleWordReadEn_L  (MemSingleWordReadEn_L),
	 .MemSingleWordReadEn_H  (MemSingleWordReadEn_H),
	 .MemSingleWordAddress_L (MemSingleWordAddress_L),
	 .MemSingleWordAddress_H (MemSingleWordAddress_H),
	 .Ready_L                (Ready_L),
	 .Ready_H                (Ready_H),
	 .Low_Bound_L            (LowBound_L),
	 .High_Bound_L           (HighBound_L),
	 .Low_Bound_H            (LowBound_H),
	 .High_Bound_H           (HighBound_H),
	 .Read_L                 (Read_L),
	 .Read_H                 (Read_H),
	 .Burst_L                (Burst_L),
	 .Burst_H                (Burst_H),
//===== MCGEMA CHANGE #19 START : MODIFIED vs GEMA (2 new line(s), replaces 2) =====
//       - GEMA had: //.FirstWord_L            (FirstWord_L),
//       - GEMA had: //.FirstWord_H            (FirstWord_H),
	 // .FirstWord_L            (FirstWord_L),
	 // .FirstWord_H            (FirstWord_H),
//===== MCGEMA CHANGE #19 END =====
	 .BurstEnd_L             (BurstEnd_L),
	 .BurstEnd_H             (BurstEnd_H),
	 .Writing_L              (Writing_L),
	 .Writing_H              (Writing_H),
	 .Write_L                (Write_L),
	 .Write_H                (Write_H),
	 .WriteAddress_L         (WriteAddress_L),
	 .WriteAddress_H         (WriteAddress_H),
	 .ArrayReady_L           (ArrayReady_L),
	 .ArrayReady_H           (ArrayReady_H),
	 .DataReady_L            (DataReady_L),
	 .DataReady_H            (DataReady_H),
	 .Address_L              (Address_L),
	 .Address_H              (Address_H)
    );
	 
	 
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	M_L0 <= {MW_L0{1'b0}};
else if(Init)
	M_L0 <= 88'b0000000000000000000000000000000000000000000000000000000001010101000000001010110100110100;
else
	M_L0 <= M_L0;
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	B_L0 <= {BW_L0{1'b0}};
else if(Init)
	B_L0 <= 11'b00000000000;
else
	B_L0 <= B_L0;
	
end	 
	 
	 
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range3_L0 <= {AIW_L0{1'b0}};
else if(Init)
	Range3_L0 <= 9'b000010110;
else
	Range3_L0 <= Range3_L0;
	
end	 
 
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NRange3Sub_L0 <= {AIW_L0{1'b0}};
else if(Init)
	NRange3Sub_L0 <= 9'b100111110;
else
	NRange3Sub_L0 <= NRange3Sub_L0;
	
end	 

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_L0 <= {AIW_L0{1'b0}};
else if(Init)
	N_L0 <= 9'b101010100;
else
	N_L0 <= N_L0;
	
end	 


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range3_L1 <= {AIW_L1{1'b0}};
else if(Init)
	Range3_L1 <= 13'b0000000001011;
else
	Range3_L1 <= Range3_L1;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NRange3Sub_L1 <= {AIW_L1{1'b0}};
else if(Init)
	NRange3Sub_L1 <= 13'b1100111110111;
else
	NRange3Sub_L1 <= NRange3Sub_L1;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_L1 <= {AIW_L1{1'b0}};
else if(Init)
	N_L1 <= 13'b1101000000010;
else
	N_L1 <= N_L1;

end	
	

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range3_L2 <= {AIW_L2{1'b0}};
else if(Init)
	Range3_L2 <= 17'b00000000000001000;
else
	Range3_L2 <= Range3_L2;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NRange3Sub_L2 <= {AIW_L2{1'b0}};
else if(Init)
	NRange3Sub_L2 <= 17'b10001000010111001;
else
	NRange3Sub_L2 <= NRange3Sub_L2;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_L2 <= {AIW_L2{1'b0}};
else if(Init)
	N_L2 <= 17'b10001000011000001;
else
	N_L2 <= N_L2;

end


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range1_L3 <= {MIW{1'b0}};
else if(Init)
	Range1_L3 <= 24'b000000000000000000001011;
else
	Range1_L3 <= Range1_L3;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range2_L3 <= {MIW{1'b0}};
else if(Init)
	Range2_L3 <= 24'b000000000000000000011111;
else
	Range2_L3 <= Range2_L3;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Range3_L3 <= {MIW{1'b0}};
else if(Init)
	Range3_L3 <= 24'b000000000000000001000001;
else
	Range3_L3 <= Range3_L3;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NRange3Sub_L3 <= {MIW{1'b0}};
else if(Init)
	NRange3Sub_L3 <= 24'b100110001001011000111101;
else
	NRange3Sub_L3 <= NRange3Sub_L3;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_L3 <= {MIW{1'b0}};
else if(Init)
	N_L3 <= 24'b100110001001011001111110;
else
	N_L3 <= N_L3;

end


endmodule
