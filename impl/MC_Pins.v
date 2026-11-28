`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Pins
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    WORK-PINS-01: MC_Top's functional interface on real package pins
//                 (466 at FEEDW=1), so a UCF can constrain it and MAP/PAR/TRCE see
//                 real IOBs. No logic is added: every pin is wired straight to
//                 MC_Top; the memory ports and the burst sideband are exactly as
//                 MC_Top drives them (the HW<->DRAM connection is not touched).
//                 Not on pins:
//                   * N, the index size: the constant 9,999,999 of the 10M index
//                     (fixed by the data structures, not by a run).
//                   * BufferEnded: tied low, as the testbench ties it.
//                   * MC_Top's per-core debug vectors: compile with
//                     MCGEMA_NO_DEBUG_PORTS and they are not ports at all;
//                     without it they are left unconnected here.
//                   * BufferSelect and the error record detail (ErrorValid,
//                     ErrorChunks, ErrorDepth, ErrorResultCount, ConfigErrorCode)
//                     go to wires that drive nothing. ConfigError stays on a pin
//                     so a rejected length is still visible.
//
// Dependencies:   MC_Top
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments: impl/build.sh passes NC=4 POOL=1. RIDW is MC_Top's
//                      ResultCore width formula.
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Pins
	#(parameter NC    = 4,
	  parameter POOL  = 1,
	  parameter FEEDW = 1,
	  parameter RIDW  = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4)
	 (input                   Clk,
	  input                   Reset,
	  input      [31:0]       NumOfReads,
	  input      [7:0]        NumOfChunks,
	  input      [4:0]        NInvalidBits,
	  input                   CfgValid,
	  output                  CfgReady,
	  output                  ConfigError,
	  input                   ErrorAck,
	  input                   FillValid,
	  input      [FEEDW*42-1:0] FillData,
	  output                  FillReady,
	  output     [RIDW-1:0]   ResultCore,
	  output     [7:0]        ResultChunks,
	  output     [23:0]       ResultLow,
	  output     [23:0]       ResultHigh,
	  output                  ResultTrue,
	  output                  ResultFalse,
	  output                  ResultValid,
	  input                   ResultReady,
	  output     [15:0]       ResultId,
	  output                  Burst_L,
	  output                  BurstEnd_L,
	  output                  FirstWord_L,
	  output                  Burst_H,
	  output                  BurstEnd_H,
	  output                  FirstWord_H,
	  output     [24:0]       GenomeAddress_L,
	  output                  GenomeRead_L,
	  input      [65:0]       GenomeData_L,
	  input                   GenomeReady_L,
	  output     [24:0]       GenomeAddress_H,
	  output                  GenomeRead_H,
	  input      [65:0]       GenomeData_H,
	  input                   GenomeReady_H,
	  output     [23:0]       TIAddress_L,
	  output                  TIRead_L,
	  input      [23:0]       TIData_L,
	  input                   TIReady_L,
	  output     [23:0]       TIAddress_H,
	  output                  TIRead_H,
	  input      [23:0]       TIData_H,
	  input                   TIReady_H
    );

// observability outputs that do not go to pins
wire [NC-1:0] BufferSelect;
wire [1:0]    ConfigErrorCode;
wire          ErrorValid;
wire [7:0]    ErrorChunks;
wire [7:0]    ErrorDepth;
wire [31:0]   ErrorResultCount;

MC_Top
	#(.NC    (NC),
	  .POOL  (POOL),
	  .FEEDW (FEEDW))
	  Top
	 (.Clk              (Clk),
	  .Reset            (Reset),
	  .N                (24'd9999999),
	  .NumOfReads       (NumOfReads),
	  .NumOfChunks      (NumOfChunks),
	  .NInvalidBits     (NInvalidBits),
	  .FillValid        (FillValid),
	  .FillData         (FillData),
	  .FillReady        (FillReady),
	  .BufferEnded      ({NC{1'b0}}),
	  .BufferSelect     (BufferSelect),
	  .CfgValid         (CfgValid),
	  .CfgReady         (CfgReady),
	  .ConfigError      (ConfigError),
	  .ConfigErrorCode  (ConfigErrorCode),
	  .ErrorValid       (ErrorValid),
	  .ErrorAck         (ErrorAck),
	  .ErrorChunks      (ErrorChunks),
	  .ErrorDepth       (ErrorDepth),
	  .ErrorResultCount (ErrorResultCount),
	  .ResultCore       (ResultCore),
	  .ResultChunks     (ResultChunks),
	  .ResultLow        (ResultLow),
	  .ResultHigh       (ResultHigh),
	  .ResultTrue       (ResultTrue),
	  .ResultFalse      (ResultFalse),
	  .ResultValid      (ResultValid),
	  .ResultReady      (ResultReady),
	  .ResultId         (ResultId),
	  .Burst_L          (Burst_L),
	  .BurstEnd_L       (BurstEnd_L),
	  .FirstWord_L      (FirstWord_L),
	  .Burst_H          (Burst_H),
	  .BurstEnd_H       (BurstEnd_H),
	  .FirstWord_H      (FirstWord_H),
	  .GenomeAddress_L  (GenomeAddress_L),
	  .GenomeRead_L     (GenomeRead_L),
	  .GenomeData_L     (GenomeData_L),
	  .GenomeReady_L    (GenomeReady_L),
	  .GenomeAddress_H  (GenomeAddress_H),
	  .GenomeRead_H     (GenomeRead_H),
	  .GenomeData_H     (GenomeData_H),
	  .GenomeReady_H    (GenomeReady_H),
	  .TIAddress_L      (TIAddress_L),
	  .TIRead_L         (TIRead_L),
	  .TIData_L         (TIData_L),
	  .TIReady_L        (TIReady_L),
	  .TIAddress_H      (TIAddress_H),
	  .TIRead_H         (TIRead_H),
	  .TIData_H         (TIData_H),
	  .TIReady_H        (TIReady_H)
    );

endmodule
