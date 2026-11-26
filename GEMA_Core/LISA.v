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
	  parameter AIW_L1    = 13,
	  parameter MW_L1     = 88,
	  parameter BW_L1     = 61,
      parameter AIW_L2    = 17,
	  parameter MW_L2     = 88,
	  parameter BW_L2     = 67,
	  parameter AIW_L3    = 8,
	  parameter MIW       = 24,
	  parameter MW_L3     = 88,
	  parameter BW_L3     = 74)
	 (input                   Clk,
	  input                   Reset,
	  input                   Start,
	  input                   InputDataReady,
	  input                   Ready_L,
	  input                   Ready_H,
	  input                   TIReady_L,
	  input                   TIReady_H,
	  input      [DW-1:0]     InputData,
	  input      [MIW-1:0]    N,
	  input      [NBNR-1:0]   NumOfReads,
	  input      [NBNC-1:0]   NumOfChunks,
	  input      [NBDW-1:0]   NInvalidBits,
	  input      [ADW-1:0]    MemData_L,
	  input      [ADW-1:0]    MemData_H,
	  input      [MIW-1:0]    TransformedIndex_L,
	  input      [MIW-1:0]    TransformedIndex_H,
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
	  output                  Done
    );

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
	 (.Clk                (Clk),
	  .Reset              (Reset),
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
	  .Address_L          (AddressL),
	  .Address_H          (AddressH),
	  .Read_L             (ReadL),
	  .Read_H             (ReadH),
	  .Burst_L            (BurstR_L),
	  .Burst_H            (BurstR_H),
	  //.FirstWord_L        (FirstWordR_L),
	  //.FirstWord_H        (FirstWordR_H),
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
	  .Next_High          (High)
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
	   .HLDataSel             (HLDataSel)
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
	  //.FirstWord_L           (FirstWordP_L),
	  //.FirstWord_H           (FirstWordP_H),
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
	  .Finish                (Finish_P)
	 );

	 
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


endmodule
