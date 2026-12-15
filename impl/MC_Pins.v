`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-12-05
// Design Name:    FGEMA
// Module Name:    MC_Pins
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    Study review_fgema_combo/fmax (WORK-PAPER-01): MC_Top's functional
//                 interface on package pins, for post-PAR Fmax of the combined
//                 variants. Same idea as review_fgema_fmax's MC_Pins (WORK-PINS-01),
//                 rewritten for the current MC_Top, whose ports keep GEMA's names
//                 (InputData*, Address_*, MemData_*, TransformedIndex_*, ...).
//                 No logic is added: every pin is wired straight to MC_Top; the
//                 memory ports and the burst sideband are exactly as MC_Top drives
//                 them (the HW<->DRAM connection is not touched).
//                 Not on pins:
//                 Study review_fgema_npin (2026-12-12): N, the index size, is on
//                 pins (input [MIW-1:0] N, as in GEMA's LISA) instead of the
//                 constant 9,999,999; the testbench drives 9,999,999.
//                   * BufferEnded: tied low, as the testbench ties it.
//                   * MC_Top's per-core debug vectors: compile with
//                     MCGEMA_NO_DEBUG_PORTS and they are not ports at all.
//                 With FG_DONE defined (variants g..k), MC_Top's Done (GEMA's name,
//                 one clock after the batch) is on a pin too, so XST keeps it.
//
// Dependencies:   MC_Top
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments: fmaxbuild.sh passes NC=4 POOL=2. MIW, NBNR, NBNC, NBDW, DW,
//                      ADW and RDIW are MC_Top's defaults.
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Pins
	#(parameter NC    = 4,
	  parameter POOL  = 2,
	  parameter FEEDW = 1,
	  parameter MIW   = 24,
	  parameter NBNR  = 32,
	  parameter NBNC  = 8,
	  parameter NBDW  = 5,
	  parameter DW    = 42,
	  parameter ADW   = 66,
	  parameter RDIW  = 16)
	 (input                      Clk,
	  input                      Reset,
	  input      [NBNR-1:0]      NumOfReads,
	  input      [NBNC-1:0]      NumOfChunks,
	  input      [NBDW-1:0]      NInvalidBits,
	  input      [MIW-1:0]       N,
	  input                      InputDataReady,
	  input      [FEEDW*DW-1:0]  InputData,
	  output                     InputDataReceived,
	  input                      CfgValid,
	  output                     CfgReady,
	  output                     ConfigError,
	  output     [NBNC-1:0]      ChunkCounter,
	  output     [MIW-1:0]       OutLow,
	  output     [MIW-1:0]       OutHigh,
	  output                     True,
	  output                     False,
	  output                     ResultValid,
	  input                      ResultReady,
	  output     [RDIW-1:0]      ResultId,
	  output                     Burst_L,
	  output                     BurstEnd_L,
	  output                     Burst_H,
	  output                     BurstEnd_H,
	  output     [MIW:0]         Address_L,
	  output                     Read_L,
	  input      [ADW-1:0]       MemData_L,
	  input                      Ready_L,
	  output     [MIW:0]         Address_H,
	  output                     Read_H,
	  input      [ADW-1:0]       MemData_H,
	  input                      Ready_H,
	  output     [MIW-1:0]       TIAddressReg_L,
	  output                     ReadTI_L,
	  input      [MIW-1:0]       TransformedIndex_L,
	  input                      TIReady_L,
	  output     [MIW-1:0]       TIAddressReg_H,
	  output                     ReadTI_H,
	  input      [MIW-1:0]       TransformedIndex_H,
	  input                      TIReady_H
`ifdef FG_DONE
	 ,output                     Done
`endif
    );

MC_Top
	#(.NC    (NC),
	  .POOL  (POOL),
	  .FEEDW (FEEDW))
	  Top
	 (.Clk                (Clk),
	  .Reset              (Reset),
	  .N                  (N),
	  .NumOfReads         (NumOfReads),
	  .NumOfChunks        (NumOfChunks),
	  .NInvalidBits       (NInvalidBits),
	  .InputDataReady     (InputDataReady),
	  .InputData          (InputData),
	  .InputDataReceived  (InputDataReceived),
	  .BufferEnded        ({NC{1'b0}}),
	  .CfgValid           (CfgValid),
	  .CfgReady           (CfgReady),
	  .ConfigError        (ConfigError),
	  .ChunkCounter       (ChunkCounter),
	  .OutLow             (OutLow),
	  .OutHigh            (OutHigh),
	  .True               (True),
	  .False              (False),
	  .ResultValid        (ResultValid),
	  .ResultReady        (ResultReady),
	  .ResultId           (ResultId),
	  .Burst_L            (Burst_L),
	  .BurstEnd_L         (BurstEnd_L),
	  .Burst_H            (Burst_H),
	  .BurstEnd_H         (BurstEnd_H),
	  .Address_L          (Address_L),
	  .Read_L             (Read_L),
	  .MemData_L          (MemData_L),
	  .Ready_L            (Ready_L),
	  .Address_H          (Address_H),
	  .Read_H             (Read_H),
	  .MemData_H          (MemData_H),
	  .Ready_H            (Ready_H),
	  .TIAddressReg_L     (TIAddressReg_L),
	  .ReadTI_L           (ReadTI_L),
	  .TransformedIndex_L (TransformedIndex_L),
	  .TIReady_L          (TIReady_L),
	  .TIAddressReg_H     (TIAddressReg_H),
	  .ReadTI_H           (ReadTI_H),
	  .TransformedIndex_H (TransformedIndex_H),
	  .TIReady_H          (TIReady_H)
`ifdef FG_DONE
	 ,.Done               (Done)
`endif
    );

endmodule
