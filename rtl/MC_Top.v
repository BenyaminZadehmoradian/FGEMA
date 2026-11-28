`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Top
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    NC GEMA cores (LISA) sharing the layer memories. Only wires the
//                 MC_* blocks and holds a few registers of its own (accepted
//                 configuration, read numbering, config-error record, optional
//                 pipeline registers).
//                 Three kinds of core port, wired three ways:
//                   gema   the core's own interface: one per core, a packed vector.
//                   layer  the shared layer memories (L0..L2). Not per core: each
//                          core's address goes into a mux picked by the layer's
//                          owner, the memory's answer is broadcast to all cores.
//                          A private copy per core would cost 49% of the device
//                          at three cores.
//                   ctrl   the sharing protocol ip_start / ip_end / Interrupt,
//                          per core, driving the layer arbiters.
//                 A core must be STALLED, not just arbitrated: one core uses BOTH
//                 ports of a layer BRAM (one per lane) and its FSM counts on the
//                 fixed read latency; a core that misses the port would silently
//                 read the owner's word. So it waits at Interrupt_L<k> until it
//                 owns the layer. Layer 3 is not shared (each core has its own);
//                 the external memories are reached through tagged ports.
//                 Parameters: POOL 1 = both lanes of a core on one channel, cores
//                 split over the two channels; 2 = any channel serves any core,
//                 home channel first. POOLANSCHK 0 drops the answer address
//                 compare, POOLREG 1 registers the pool requests, POOLLOOKAHEAD 1
//                 grants from valid bits only. PIPEANS 1 registers the memory
//                 answers into the cores, PIPEFEED 1 the chunk feed, PIPEFIN 1 the
//                 result path into MC_Result (2: also the buffer release).
//                 MCGEMA_NO_DEBUG_PORTS turns the per-core debug outputs (*_v)
//                 into internal wires of the same names.
//
// Dependencies:   LISA, MC_Buffer, MC_Scheduler, MC_Start, MC_Result, MC_LaneJoin,
//                 MC_LayerArbiter, MC_Port, MC_PortPool, MC_Mux, layer IP cores
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments: RW = width of one core's result payload, RIDW = core id
//                      width.
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Top
	#(parameter NC            = 4,
	  parameter BUFDEPTH      = 200,
	  parameter FEEDW         = 1,
	  parameter POOL          = 1,
	  parameter POOLANSCHK    = 1,
	  parameter POOLREG       = 0,
	  parameter POOLLOOKAHEAD = 1,
	  parameter PIPEANS       = 0,
	  parameter PIPEFEED      = 1,
	  parameter PIPEFIN       = 0,
	  parameter Precision     = 6,
	  parameter ADW           = 66,
	  parameter DW            = 42,
	  parameter NBDW          = 5,
	  parameter NBNC          = 8,
	  parameter NBNR          = 32,
	  parameter AIW_L0        = 9,
	  parameter MW_L0         = 88,
	  parameter BW_L0         = 11,
	  parameter MW_out_L0     = 88,
	  parameter BW_out_L0     = 61,
	  parameter AIW_L1        = 13,
	  parameter MW_L1         = 88,
	  parameter BW_L1         = 61,
	  parameter MW_out_L1     = 88,
	  parameter BW_out_L1     = 67,
	  parameter AIW_L2        = 17,
	  parameter MW_L2         = 88,
	  parameter BW_L2         = 67,
	  parameter MW_out_L2     = 88,
	  parameter BW_out_L2     = 74,
	  parameter AIW_L3        = 8,
	  parameter MIW           = 24,
	  parameter MW_L3         = 88,
	  parameter BW_L3         = 74,
	  parameter RDIW          = 16,
	  parameter RW            = RDIW + NBNC + 2*MIW + 2,
	  parameter RIDW          = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4)
	 (input                      Clk,
	  input                      Reset,
	  input      [MIW-1:0]       N,
	  input      [NBNR-1:0]      NumOfReads,
	  input      [NBNC-1:0]      NumOfChunks,
	  input      [NBDW-1:0]      NInvalidBits,
`ifndef MCGEMA_NO_DEBUG_PORTS
	  output     [NC*NBNC-1:0]   ChunkCounter_v,
	  output     [NC*MIW-1:0]    OutLow_v,
	  output     [NC*MIW-1:0]    OutHigh_v,
	  output     [NC-1:0]        InputDataReceived_v,
	  output     [NC-1:0]        Burst_L_v,
	  output     [NC-1:0]        Burst_H_v,
	  output     [NC-1:0]        FirstWord_L_v,
	  output     [NC-1:0]        FirstWord_H_v,
	  output     [NC-1:0]        BurstEnd_L_v,
	  output     [NC-1:0]        BurstEnd_H_v,
	  output     [NC-1:0]        CorrectedChunk_v,
	  output     [NC-1:0]        Finish_v,
	  output     [NC-1:0]        True_v,
	  output     [NC-1:0]        False_v,
	  output     [NC-1:0]        Done_v,
	  output     [NC-1:0]        ip_end_L_L0_v,
	  output     [NC-1:0]        ip_end_H_L0_v,
	  output     [NC-1:0]        ip_end_L_L1_v,
	  output     [NC-1:0]        ip_end_H_L1_v,
	  output     [NC-1:0]        ip_end_L_L2_v,
	  output     [NC-1:0]        ip_end_H_L2_v,
	  output     [NC-1:0]        ip_start_L0_v,
	  output     [NC-1:0]        ip_start_L1_v,
	  output     [NC-1:0]        ip_start_L2_v,
`endif
	  input                      FillValid,
	  input      [FEEDW*DW-1:0]  FillData,
	  output                     FillReady,
	  input      [NC-1:0]        BufferEnded,
	  output     [NC-1:0]        BufferSelect,
	  input                      CfgValid,
	  output                     CfgReady,
	  output                     ConfigError,
	  output     [1:0]           ConfigErrorCode,
	  output reg                 ErrorValid,
	  input                      ErrorAck,
	  output reg [NBNC-1:0]      ErrorChunks,
	  output     [NBNC-1:0]      ErrorDepth,
	  output reg [NBNR-1:0]      ErrorResultCount,
	  output     [RIDW-1:0]      ResultCore,
	  output     [NBNC-1:0]      ResultChunks,
	  output     [MIW-1:0]       ResultLow,
	  output     [MIW-1:0]       ResultHigh,
	  output                     ResultTrue,
	  output                     ResultFalse,
	  output                     ResultValid,
	  input                      ResultReady,
	  output     [RDIW-1:0]      ResultId,
	  output                     Burst_L,
	  output                     BurstEnd_L,
	  output                     FirstWord_L,
	  output                     Burst_H,
	  output                     BurstEnd_H,
	  output                     FirstWord_H,
	  output     [MIW:0]         GenomeAddress_L,
	  output                     GenomeRead_L,
	  input      [ADW-1:0]       GenomeData_L,
	  input                      GenomeReady_L,
	  output     [MIW:0]         GenomeAddress_H,
	  output                     GenomeRead_H,
	  input      [ADW-1:0]       GenomeData_H,
	  input                      GenomeReady_H,
	  output     [MIW-1:0]       TIAddress_L,
	  output                     TIRead_L,
	  input      [MIW-1:0]       TIData_L,
	  input                      TIReady_L,
	  output     [MIW-1:0]       TIAddress_H,
	  output                     TIRead_H,
	  input      [MIW-1:0]       TIData_H,
	  input                      TIReady_H
    );

`ifdef MCGEMA_NO_DEBUG_PORTS
wire [NC*NBNC-1:0]   ChunkCounter_v;
wire [NC*MIW-1:0]    OutLow_v;
wire [NC*MIW-1:0]    OutHigh_v;
wire [NC-1:0]        InputDataReceived_v;
wire [NC-1:0]        Burst_L_v;
wire [NC-1:0]        Burst_H_v;
wire [NC-1:0]        FirstWord_L_v;
wire [NC-1:0]        FirstWord_H_v;
wire [NC-1:0]        BurstEnd_L_v;
wire [NC-1:0]        BurstEnd_H_v;
wire [NC-1:0]        CorrectedChunk_v;
wire [NC-1:0]        Finish_v;
wire [NC-1:0]        True_v;
wire [NC-1:0]        False_v;
wire [NC-1:0]        Done_v;
wire [NC-1:0]        ip_end_L_L0_v;
wire [NC-1:0]        ip_end_H_L0_v;
wire [NC-1:0]        ip_end_L_L1_v;
wire [NC-1:0]        ip_end_H_L1_v;
wire [NC-1:0]        ip_end_L_L2_v;
wire [NC-1:0]        ip_end_H_L2_v;
wire [NC-1:0]        ip_start_L0_v;
wire [NC-1:0]        ip_start_L1_v;
wire [NC-1:0]        ip_start_L2_v;
`endif

// the shared layer buses: one set for all cores
wire [ADW-1:0]        ArrayData_L_L0;
wire [AIW_L0-1:0]     ArrayAddress_L_L0;
wire [ADW-1:0]        ArrayData_H_L0;
wire [AIW_L0-1:0]     ArrayAddress_H_L0;
wire [MW_out_L0-1:0]  NextLayer_M_L_L0;
wire [BW_out_L0-1:0]  NextLayer_B_L_L0;
wire [MW_out_L0-1:0]  NextLayer_M_H_L0;
wire [BW_out_L0-1:0]  NextLayer_B_H_L0;
wire [AIW_L0-1:0]     NextMB_Index_L_L0;
wire [AIW_L0-1:0]     NextMB_Index_H_L0;
wire                  MemReadEn_L_L0;
wire                  MemReadEn_H_L0;
wire                  ReadNextMB_L_L0;
wire                  ReadNextMB_H_L0;
wire [ADW-1:0]        ArrayData_L_L1;
wire [AIW_L1-1:0]     ArrayAddress_L_L1;
wire [ADW-1:0]        ArrayData_H_L1;
wire [AIW_L1-1:0]     ArrayAddress_H_L1;
wire [MW_out_L1-1:0]  NextLayer_M_L_L1;
wire [BW_out_L1-1:0]  NextLayer_B_L_L1;
wire [MW_out_L1-1:0]  NextLayer_M_H_L1;
wire [BW_out_L1-1:0]  NextLayer_B_H_L1;
wire [AIW_L1-1:0]     NextMB_Index_L_L1;
wire [AIW_L1-1:0]     NextMB_Index_H_L1;
wire                  MemReadEn_L_L1;
wire                  MemReadEn_H_L1;
wire                  ReadNextMB_L_L1;
wire                  ReadNextMB_H_L1;
wire [ADW-1:0]        ArrayData_L_L2;
wire [AIW_L2-1:0]     ArrayAddress_L_L2;
wire [ADW-1:0]        ArrayData_H_L2;
wire [AIW_L2-1:0]     ArrayAddress_H_L2;
wire [MW_out_L2-1:0]  NextLayer_M_L_L2;
wire [BW_out_L2-1:0]  NextLayer_B_L_L2;
wire [MW_out_L2-1:0]  NextLayer_M_H_L2;
wire [BW_out_L2-1:0]  NextLayer_B_H_L2;
wire [AIW_L2-1:0]     NextMB_Index_L_L2;
wire [AIW_L2-1:0]     NextMB_Index_H_L2;
wire                  MemReadEn_L_L2;
wire                  MemReadEn_H_L2;
wire                  ReadNextMB_L_L2;
wire                  ReadNextMB_H_L2;

// each core's layer outputs, before the owner mux picks one
wire [NC*AIW_L0-1:0]  ArrayAddress_L_L0_v;
wire [NC*AIW_L0-1:0]  ArrayAddress_H_L0_v;
wire [NC*AIW_L0-1:0]  NextMB_Index_L_L0_v;
wire [NC*AIW_L0-1:0]  NextMB_Index_H_L0_v;
wire [NC-1:0]         MemReadEn_L_L0_v;
wire [NC-1:0]         MemReadEn_H_L0_v;
wire [NC-1:0]         ReadNextMB_L_L0_v;
wire [NC-1:0]         ReadNextMB_H_L0_v;
wire [NC*AIW_L1-1:0]  ArrayAddress_L_L1_v;
wire [NC*AIW_L1-1:0]  ArrayAddress_H_L1_v;
wire [NC*AIW_L1-1:0]  NextMB_Index_L_L1_v;
wire [NC*AIW_L1-1:0]  NextMB_Index_H_L1_v;
wire [NC-1:0]         MemReadEn_L_L1_v;
wire [NC-1:0]         MemReadEn_H_L1_v;
wire [NC-1:0]         ReadNextMB_L_L1_v;
wire [NC-1:0]         ReadNextMB_H_L1_v;
wire [NC*AIW_L2-1:0]  ArrayAddress_L_L2_v;
wire [NC*AIW_L2-1:0]  ArrayAddress_H_L2_v;
wire [NC*AIW_L2-1:0]  NextMB_Index_L_L2_v;
wire [NC*AIW_L2-1:0]  NextMB_Index_H_L2_v;
wire [NC-1:0]         MemReadEn_L_L2_v;
wire [NC-1:0]         MemReadEn_H_L2_v;
wire [NC-1:0]         ReadNextMB_L_L2_v;
wire [NC-1:0]         ReadNextMB_H_L2_v;

// the feed side and the stall lines
wire [NC-1:0]         Start_v;
wire [NC*DW-1:0]      InputData_v;
wire [NC-1:0]         InputDataReady_v;
wire [NC-1:0]         Interrupt_L0_v;
wire [NC-1:0]         Interrupt_L1_v;
wire [NC-1:0]         Interrupt_L2_v;

// the external memory requests and answers, per core
wire [NC*(MIW+1)-1:0] Address_L_v;
wire [NC-1:0]         Read_L_v;
wire [NC*ADW-1:0]     MemData_L_v;
wire [NC-1:0]         Ready_L_v;
wire [NC*(MIW+1)-1:0] Address_H_v;
wire [NC-1:0]         Read_H_v;
wire [NC*ADW-1:0]     MemData_H_v;
wire [NC-1:0]         Ready_H_v;
wire [NC*MIW-1:0]     TIAddressReg_L_v;
wire [NC-1:0]         ReadTI_L_v;
wire [NC*MIW-1:0]     TransformedIndex_L_v;
wire [NC-1:0]         TIReady_L_v;
wire [NC*MIW-1:0]     TIAddressReg_H_v;
wire [NC-1:0]         ReadTI_H_v;
wire [NC*MIW-1:0]     TransformedIndex_H_v;
wire [NC-1:0]         TIReady_H_v;

// the answers as the cores see them (PIPEANS)
wire [NC-1:0]         Ready_L_In;
wire [NC-1:0]         Ready_H_In;
wire [NC-1:0]         TIReady_L_In;
wire [NC-1:0]         TIReady_H_In;
wire [NC*ADW-1:0]     MemData_L_In;
wire [NC*ADW-1:0]     MemData_H_In;
wire [NC*MIW-1:0]     TransformedIndex_L_In;
wire [NC*MIW-1:0]     TransformedIndex_H_In;

// buffers, scheduler and result path
wire [NC-1:0]         ResultQueued;
wire [NC-1:0]         FinishInFlight;
wire [NC-1:0]         BufferWriteReady;
wire [NC-1:0]         BufferWriteLast;
wire [NC*RDIW-1:0]    BufferReadId;
wire [NC-1:0]         BufferReady;
wire [NC*DW-1:0]      BufferData;
wire [NC-1:0]         BufferValid;
wire [NC-1:0]         FeedValid;
wire                  SchedulerValid;
wire [NC-1:0]         BufferRelease;
wire [NC-1:0]         BufferCfgError;
wire [2*NC-1:0]       BufferCfgCode;
wire [NC-1:0]         BufferCfgReady;
wire [2*NC+1:0]       CfgCodeChain;
wire                  CfgAccept;
wire                  CfgBadLength;
wire [NC*RW-1:0]      CorePayload;
wire [NC*RW-1:0]      ResultPayload;
wire [NC-1:0]         ResultFinish;
wire [RW-1:0]         ResultWord;

// layer ownership
wire [NC-1:0]         Owner_L0;
wire [NC-1:0]         Owner_L1;
wire [NC-1:0]         Owner_L2;
wire [NC-1:0]         LaneRelease_L0;
wire [NC-1:0]         LaneRelease_L1;
wire [NC-1:0]         LaneRelease_L2;

// read numbering, completed-result count and the ACCEPTED configuration
reg  [RDIW-1:0]       ReadSeq;
reg  [NBNR-1:0]       ReadsDone;
reg  [MIW-1:0]        N_Q;
reg  [NBNR-1:0]       NumOfReads_Q;
reg  [NBNC-1:0]       NumOfChunks_Q;
reg  [NBDW-1:0]       NInvalidBits_Q;

genvar gi;

// IMP-COR-01: reads are numbered in the order the feed ADMITS them. BufferWriteLast
// is one pulse per whole read on whichever buffer took it; the scheduler gives a
// chunk to exactly one buffer per clock, so the pulses never coincide.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadSeq <= {RDIW{1'b0}};
else if(|BufferWriteLast)
	ReadSeq <= ReadSeq + {{(RDIW-1){1'b0}},{1'b1}};
else
	ReadSeq <= ReadSeq;

end

// FND-RSP5-CFG-CORE-01: the configuration is latched atomically on CfgAccept and
// the cores read ONLY these registers (inside ReadChunkHandling the value is
// re-sampled every clock, so a refused configuration on the raw input would change
// the core's length while the buffers kept the old one). The buffers latch their
// own copy of NumOfChunks on the same edge, so after it the copies are equal.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_Q <= {MIW{1'b0}};
else if(CfgAccept)
	N_Q <= N;
else
	N_Q <= N_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfReads_Q <= {NBNR{1'b0}};
else if(CfgAccept)
	NumOfReads_Q <= NumOfReads;
else
	NumOfReads_Q <= NumOfReads_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfChunks_Q <= {NBNC{1'b0}};
else if(CfgAccept)
	NumOfChunks_Q <= NumOfChunks;
else
	NumOfChunks_Q <= NumOfChunks_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NInvalidBits_Q <= {NBDW{1'b0}};
else if(CfgAccept)
	NInvalidBits_Q <= NInvalidBits;
else
	NInvalidBits_Q <= NInvalidBits_Q;

end

// FND-RSP4-08: acceptance is atomic across the array: every buffer takes the new
// length on the same clock or none does. CfgReady is high only while every buffer
// is quiescent, no rejected configuration waits for ErrorAck and no result is in
// flight (ResultValid is MC_Result's not-empty flag).
assign CfgReady  = (&BufferCfgReady) & ~ErrorValid & ~ResultValid;
assign CfgAccept = CfgValid & CfgReady;

// IMP-BUFERR-01: the verdict recomputed from the bounds the buffers enforce
// (0 chunks, more than BUFDEPTH); the testbench checks both copies agree.
assign CfgBadLength = (NumOfChunks == {NBNC{1'b0}}) | (NumOfChunks > BUFDEPTH[NBNC-1:0]);
assign ErrorDepth   = BUFDEPTH[NBNC-1:0];

// count TRANSFERS, not cycles of ResultValid: the head is held until taken
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadsDone <= {NBNR{1'b0}};
else if(ResultValid & ResultReady)
	ReadsDone <= ReadsDone + {{(NBNR-1){1'b0}},{1'b1}};
else
	ReadsDone <= ReadsDone;

end

// The terminal config-error record, held until ErrorAck. A rejected length ends
// the batch. ErrorResultCount is a SNAPSHOT of the completed-result count (since
// Reset) when the bad length was accepted, not a read id (Q-RID-SCOPE-01). It is
// exact: CfgReady contains ~ResultValid, so no result completes on that edge.
// CfgReady is low while the record stands, so ErrorAck never races a new one.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorValid <= 1'b0;
else if(CfgAccept & CfgBadLength)
	ErrorValid <= 1'b1;
else if(ErrorAck)
	ErrorValid <= 1'b0;
else
	ErrorValid <= ErrorValid;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorChunks <= {NBNC{1'b0}};
else if(CfgAccept & CfgBadLength)
	ErrorChunks <= NumOfChunks;
else
	ErrorChunks <= ErrorChunks;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorResultCount <= {NBNR{1'b0}};
else if(CfgAccept & CfgBadLength)
	ErrorResultCount <= ReadsDone;
else
	ErrorResultCount <= ErrorResultCount;

end

// ConfigErrorCode: the code of the lowest-numbered buffer that rejected its
// length, zero when none did
assign ConfigError = |BufferCfgError;
assign CfgCodeChain[2*NC+1:2*NC] = 2'b00;
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : CfgCodes
		assign CfgCodeChain[2*gi+1:2*gi] = BufferCfgError[gi] ? BufferCfgCode[2*gi+1:2*gi] : CfgCodeChain[2*gi+3:2*gi+2];
	end
endgenerate
assign ConfigErrorCode = CfgCodeChain[1:0];

// WORK-FLOORPIPE-01 (PIPEFEED): the chunk and its valid reach the core one clock
// later. The registered valid is CLEARED on the core's InputDataReceived pulse:
// without that the core re-took the stale chunk just acknowledged (the first gate
// run failed at L=1024 NC=8). With the clear the core sees 0 for one clock.
generate
	if (PIPEFEED) begin : FeedPipe
		reg [NC*DW-1:0] BufferData_Q;
		reg [NC-1:0]    BufferValid_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			BufferData_Q <= {(NC*DW){1'b0}};
		else
			BufferData_Q <= BufferData;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			BufferValid_Q <= {NC{1'b0}};
		else
			BufferValid_Q <= BufferValid & ~InputDataReceived_v;

		end

		assign InputData_v = BufferData_Q;
		assign FeedValid   = BufferValid_Q;
	end
	else begin : FeedDirect
		assign InputData_v = BufferData;
		assign FeedValid   = BufferValid;
	end
endgenerate

// IMP-OUT-01: MC_Result holds ONE place per core, so the feed to a core is withheld
// while its previous result still waits there: it cannot begin, so it cannot
// finish twice. With PIPEFIN the result reaches the queue one clock later;
// FinishInFlight covers that clock (zero when PIPEFIN = 0).
assign InputDataReady_v = FeedValid & ~(ResultQueued | FinishInFlight);
// WORK-PIPEFIN-02: the buffer release, raw or registered
assign BufferRelease    = (PIPEFIN >= 2) ? FinishInFlight : Finish_v;
assign FillReady        = SchedulerValid;

// the scheduler deals whole reads to the cores in turn: only the selected buffer
// is written, so the OR of the WriteLast pulses is "a whole read is in"
MC_Scheduler
	#(.N (NC))
	  Scheduler
	 (.Clk        (Clk),
	  .Reset      (Reset),
	  .WriteReady (BufferWriteReady),
	  .Ended      (BufferEnded),
	  .Advance    (|BufferWriteLast),
	  .Select     (BufferSelect),
	  .Valid      (SchedulerValid),
	  .AllEnded   ()
    );

// one buffer per core: two slots of whole reads (WORK-FEED-01); Ready means a
// COMPLETE read. Chunks is the WHOLE NumOfChunks (IMP-BUF-01: a truncated copy let
// out-of-range lengths through: 196 chunks arrived as 68 and the run stalled).
// CfgValid is the GATED valid. The release is Finish, not False: Finish fires on
// every exit of a read, False on two of four, and releasing on False left the
// Zero path's chunks for the next read (443 wrong results).
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : Buffers
		MC_Buffer
			#(.DW    (DW),
			  .DEPTH (BUFDEPTH),
			  .CW    (NBNC),
			  .IDW   (RDIW),
			  .FEEDW (FEEDW))
			  Buffer
			 (.Clk          (Clk),
			  .Reset        (Reset),
			  .Chunks       (NumOfChunks),
			  .WriteEnable  (FillValid & BufferSelect[gi]),
			  .WriteData    (FillData),
			  .WriteId      (ReadSeq),
			  .WriteReady   (BufferWriteReady[gi]),
			  .WriteLast    (BufferWriteLast[gi]),
			  .ReadEnable   (InputDataReceived_v[gi]),
			  .ReadData     (BufferData[gi*DW +: DW]),
			  .ReadId       (BufferReadId[gi*RDIW +: RDIW]),
			  .ReadValid    (BufferValid[gi]),
			  .Done         (),
			  .ReleaseRead  (BufferRelease[gi]),
			  .Ready        (BufferReady[gi]),
			  .CfgValid     (CfgAccept),
			  .CfgReady     (BufferCfgReady[gi]),
			  .CfgError     (BufferCfgError[gi]),
			  .CfgErrorCode (BufferCfgCode[gi*2 +: 2])
		    );
	end
endgenerate

// the staggered start: core 0 when buffer 0 holds a whole read, every later core
// when the one before it reaches layer 1, so they do not hit memory together
MC_Start
	#(.N (NC))
	  Starter
	 (.Clk        (Clk),
	  .Reset      (Reset),
	  .InputReady (BufferReady[0]),
	  .Start_L1   (ip_start_L1_v),
	  .Start      (Start_v)
    );

// results leave in finish order
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : Payloads
		assign CorePayload[gi*RW +: RW] = {BufferReadId[gi*RDIW +: RDIW],
		                                   ChunkCounter_v[gi*NBNC +: NBNC],
		                                   OutLow_v[gi*MIW +: MIW],
		                                   OutHigh_v[gi*MIW +: MIW],
		                                   True_v[gi], False_v[gi]};
	end
endgenerate

// WORK-PIPEFIN-01: optional register between the cores and the queue. The payload
// is captured on the same edge as Finish, so the read id is the one the buffer held
// when the core finished (ReleaseRead moves the buffer on only after that edge).
generate
	if (PIPEFIN) begin : FinishPipe
		reg [NC*RW-1:0] CorePayload_Q;
		reg [NC-1:0]    Finish_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			CorePayload_Q <= {(NC*RW){1'b0}};
		else
			CorePayload_Q <= CorePayload;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Finish_Q <= {NC{1'b0}};
		else
			Finish_Q <= Finish_v;

		end

		assign ResultPayload  = CorePayload_Q;
		assign ResultFinish   = Finish_Q;
		assign FinishInFlight = Finish_Q;
	end
	else begin : FinishDirect
		assign ResultPayload  = CorePayload;
		assign ResultFinish   = Finish_v;
		assign FinishInFlight = {NC{1'b0}};
	end
endgenerate

MC_Result
	#(.N  (NC),
	  .RW (RW))
	  Results
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Finish  (ResultFinish),
	  .Payload (ResultPayload),
	  .CoreId  (ResultCore),
	  .Result  (ResultWord),
	  .Valid   (ResultValid),
	  .Ready   (ResultReady),
	  .Queued  (ResultQueued)
    );

assign {ResultId, ResultChunks, ResultLow, ResultHigh, ResultTrue, ResultFalse} = ResultWord;

// Layers 0..2 are shared. Both lanes must end a layer before it is free; they end
// on different clocks, so the pair is joined before the arbiter sees a release.
// WORK-RELFIN-01: a core's Finish also releases any layer it still holds (a lane
// that leaves a layer through a range violation sends no ip_end); the arbiter
// ignores a release from a core that holds nothing.
MC_LaneJoin
	#(.N (NC))
	  Join_L0
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L0_v),
	  .End_L (ip_end_L_L0_v),
	  .End_H (ip_end_H_L0_v),
	  .Both  (LaneRelease_L0)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L0
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L0_v),
	  .Release (LaneRelease_L0 | Finish_v),
	  .Owner   (Owner_L0),
	  .Stall   (Interrupt_L0_v),
	  .Busy    ()
    );

MC_LaneJoin
	#(.N (NC))
	  Join_L1
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L1_v),
	  .End_L (ip_end_L_L1_v),
	  .End_H (ip_end_H_L1_v),
	  .Both  (LaneRelease_L1)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L1
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L1_v),
	  .Release (LaneRelease_L1 | Finish_v),
	  .Owner   (Owner_L1),
	  .Stall   (Interrupt_L1_v),
	  .Busy    ()
    );

MC_LaneJoin
	#(.N (NC))
	  Join_L2
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L2_v),
	  .End_L (ip_end_L_L2_v),
	  .End_H (ip_end_H_L2_v),
	  .Both  (LaneRelease_L2)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L2
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L2_v),
	  .Release (LaneRelease_L2 | Finish_v),
	  .Owner   (Owner_L2),
	  .Stall   (Interrupt_L2_v),
	  .Busy    ()
    );

// the owning core's word reaches the layer memory; nobody owning drives zero
MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_ArrayAddress_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ArrayAddress_L_L0_v),
	  .DataOut (ArrayAddress_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_ArrayAddress_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ArrayAddress_H_L0_v),
	  .DataOut (ArrayAddress_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_NextMB_Index_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (NextMB_Index_L_L0_v),
	  .DataOut (NextMB_Index_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_NextMB_Index_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (NextMB_Index_H_L0_v),
	  .DataOut (NextMB_Index_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (MemReadEn_L_L0_v),
	  .DataOut (MemReadEn_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (MemReadEn_H_L0_v),
	  .DataOut (MemReadEn_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ReadNextMB_L_L0_v),
	  .DataOut (ReadNextMB_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ReadNextMB_H_L0_v),
	  .DataOut (ReadNextMB_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_ArrayAddress_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ArrayAddress_L_L1_v),
	  .DataOut (ArrayAddress_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_ArrayAddress_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ArrayAddress_H_L1_v),
	  .DataOut (ArrayAddress_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_NextMB_Index_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (NextMB_Index_L_L1_v),
	  .DataOut (NextMB_Index_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_NextMB_Index_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (NextMB_Index_H_L1_v),
	  .DataOut (NextMB_Index_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (MemReadEn_L_L1_v),
	  .DataOut (MemReadEn_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (MemReadEn_H_L1_v),
	  .DataOut (MemReadEn_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ReadNextMB_L_L1_v),
	  .DataOut (ReadNextMB_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ReadNextMB_H_L1_v),
	  .DataOut (ReadNextMB_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_ArrayAddress_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ArrayAddress_L_L2_v),
	  .DataOut (ArrayAddress_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_ArrayAddress_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ArrayAddress_H_L2_v),
	  .DataOut (ArrayAddress_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_NextMB_Index_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (NextMB_Index_L_L2_v),
	  .DataOut (NextMB_Index_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_NextMB_Index_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (NextMB_Index_H_L2_v),
	  .DataOut (NextMB_Index_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (MemReadEn_L_L2_v),
	  .DataOut (MemReadEn_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (MemReadEn_H_L2_v),
	  .DataOut (MemReadEn_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ReadNextMB_L_L2_v),
	  .DataOut (ReadNextMB_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ReadNextMB_H_L2_v),
	  .DataOut (ReadNextMB_H_L2)
    );

// The shared layer memories: one copy each, whatever NC is. Dual port: A carries
// the low lane, B the high lane, because ONE core walks both at once.
Layer0_DataStructure
	  L0_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L0),
	  .addra (ArrayAddress_L_L0),
	  .douta (ArrayData_L_L0),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L0),
	  .addrb (ArrayAddress_H_L0),
	  .doutb (ArrayData_H_L0)
    );

Layer1_Coeff_M
	  L0_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_M_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_M_H_L0)
    );

Layer1_Coeff_B
	  L0_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_B_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_B_H_L0)
    );

Layer1_DataStructure
	  L1_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L1),
	  .addra (ArrayAddress_L_L1),
	  .douta (ArrayData_L_L1),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L1),
	  .addrb (ArrayAddress_H_L1),
	  .doutb (ArrayData_H_L1)
    );

Layer2_Coeff_M
	  L1_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L1),
	  .addra (NextMB_Index_L_L1),
	  .douta (NextLayer_M_L_L1),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L1),
	  .addrb (NextMB_Index_H_L1),
	  .doutb (NextLayer_M_H_L1)
    );

Layer2_Coeff_B
	  L1_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L1),
	  .addra (NextMB_Index_L_L1),
	  .douta (NextLayer_B_L_L1),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L1),
	  .addrb (NextMB_Index_H_L1),
	  .doutb (NextLayer_B_H_L1)
    );

Layer2_DataStructure
	  L2_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L2),
	  .addra (ArrayAddress_L_L2),
	  .douta (ArrayData_L_L2),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L2),
	  .addrb (ArrayAddress_H_L2),
	  .doutb (ArrayData_H_L2)
    );

Layer3_Coeff_M
	  L2_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L2),
	  .addra (NextMB_Index_L_L2),
	  .douta (NextLayer_M_L_L2),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L2),
	  .addrb (NextMB_Index_H_L2),
	  .doutb (NextLayer_M_H_L2)
    );

Layer3_Coeff_B
	  L2_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L2),
	  .addra (NextMB_Index_L_L2),
	  .douta (NextLayer_B_L_L2),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L2),
	  .addrb (NextMB_Index_H_L2),
	  .doutb (NextLayer_B_H_L2)
    );

// The external memory ports take each core's strobes per request and route the
// answers back by issue order. The index (TI) streams: one port per lane.
MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_L
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_L_v),
	  .ReqRead       (ReadTI_L_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_L_v),
	  .ReqData       (TransformedIndex_L_v),
	  .MemAddress    (TIAddress_L),
	  .MemRead       (TIRead_L),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_L),
	  .MemData       (TIData_L),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );

MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_H
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_H_v),
	  .ReqRead       (ReadTI_H_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_H_v),
	  .ReqData       (TransformedIndex_H_v),
	  .MemAddress    (TIAddress_H),
	  .MemRead       (TIRead_H),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_H),
	  .MemData       (TIData_H),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );

// The genome streams (WORK-POOL-01). POOL=1: cores 0 .. (NC+1)/2-1 use channel A,
// the rest channel B, both lanes of a core on the same one, so a word both lanes
// ask for in the same cycle is fetched once. POOL=2: a request goes to its home
// channel first and, if not taken on its edge, to the other one. The memory does
// not change: two channels, the same block behind each. Measured at NC=4, L=1024:
// one port per lane (old POOL=0) 55,919 clocks against 49,556.
MC_PortPool
	#(.N         (NC),
	  .AW        (MIW+1),
	  .DW        (ADW),
	  .ANSCHK    (POOLANSCHK),
	  .REQREG    (POOLREG),
	  .XDISPATCH (POOL - 1),
	  .LOOKAHEAD (POOLLOOKAHEAD))
	  Pool
	 (.Clk         (Clk),
	  .Reset       (Reset),
	  .Address_L   (Address_L_v),
	  .Read_L      (Read_L_v),
	  .Burst_L     (Burst_L_v),
	  .BurstEnd_L  (BurstEnd_L_v),
	  .Ready_L     (Ready_L_v),
	  .Data_L      (MemData_L_v),
	  .Address_H   (Address_H_v),
	  .Read_H      (Read_H_v),
	  .Burst_H     (Burst_H_v),
	  .BurstEnd_H  (BurstEnd_H_v),
	  .Ready_H     (Ready_H_v),
	  .Data_H      (MemData_H_v),
	  .Address_A   (GenomeAddress_L),
	  .Read_A      (GenomeRead_L),
	  .Burst_A     (Burst_L),
	  .BurstEnd_A  (BurstEnd_L),
	  .FirstWord_A (FirstWord_L),
	  .Ready_A     (GenomeReady_L),
	  .Data_A      (GenomeData_L),
	  .Address_B   (GenomeAddress_H),
	  .Read_B      (GenomeRead_H),
	  .Burst_B     (Burst_H),
	  .BurstEnd_B  (BurstEnd_H),
	  .FirstWord_B (FirstWord_H),
	  .Ready_B     (GenomeReady_H),
	  .Data_B      (GenomeData_H),
	  .Merged      ()
    );

// WORK-FLOORPIPE-01 (PIPEANS): the cores see every memory answer one clock later;
// the ports and the memories see nothing different.
generate
	if (PIPEANS) begin : AnswerPipe
		reg [NC-1:0] Ready_L_Q;
		reg [NC-1:0] Ready_H_Q;
		reg [NC-1:0] TIReady_L_Q;
		reg [NC-1:0] TIReady_H_Q;
		reg [NC*ADW-1:0] MemData_L_Q;
		reg [NC*ADW-1:0] MemData_H_Q;
		reg [NC*MIW-1:0] TransformedIndex_L_Q;
		reg [NC*MIW-1:0] TransformedIndex_H_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Ready_L_Q <= {(NC){1'b0}};
		else
			Ready_L_Q <= Ready_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Ready_H_Q <= {(NC){1'b0}};
		else
			Ready_H_Q <= Ready_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TIReady_L_Q <= {(NC){1'b0}};
		else
			TIReady_L_Q <= TIReady_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TIReady_H_Q <= {(NC){1'b0}};
		else
			TIReady_H_Q <= TIReady_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MemData_L_Q <= {(NC*ADW){1'b0}};
		else
			MemData_L_Q <= MemData_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MemData_H_Q <= {(NC*ADW){1'b0}};
		else
			MemData_H_Q <= MemData_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TransformedIndex_L_Q <= {(NC*MIW){1'b0}};
		else
			TransformedIndex_L_Q <= TransformedIndex_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TransformedIndex_H_Q <= {(NC*MIW){1'b0}};
		else
			TransformedIndex_H_Q <= TransformedIndex_H_v;

		end

		assign Ready_L_In = Ready_L_Q;
		assign Ready_H_In = Ready_H_Q;
		assign TIReady_L_In = TIReady_L_Q;
		assign TIReady_H_In = TIReady_H_Q;
		assign MemData_L_In = MemData_L_Q;
		assign MemData_H_In = MemData_H_Q;
		assign TransformedIndex_L_In = TransformedIndex_L_Q;
		assign TransformedIndex_H_In = TransformedIndex_H_Q;
	end
	else begin : AnswerDirect
		assign Ready_L_In = Ready_L_v;
		assign Ready_H_In = Ready_H_v;
		assign TIReady_L_In = TIReady_L_v;
		assign TIReady_H_In = TIReady_H_v;
		assign MemData_L_In = MemData_L_v;
		assign MemData_H_In = MemData_H_v;
		assign TransformedIndex_L_In = TransformedIndex_L_v;
		assign TransformedIndex_H_In = TransformedIndex_H_v;
	end
endgenerate

// the GEMA cores (unchanged LISA); scripts refer to them as cores[i].core
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : cores
		LISA
			#(.Precision (Precision),
			  .ADW       (ADW),
			  .DW        (DW),
			  .NBDW      (NBDW),
			  .NBNC      (NBNC),
			  .NBNR      (NBNR),
			  .AIW_L0    (AIW_L0),
			  .MW_L0     (MW_L0),
			  .BW_L0     (BW_L0),
			  .MW_out_L0 (MW_out_L0),
			  .BW_out_L0 (BW_out_L0),
			  .AIW_L1    (AIW_L1),
			  .MW_L1     (MW_L1),
			  .BW_L1     (BW_L1),
			  .MW_out_L1 (MW_out_L1),
			  .BW_out_L1 (BW_out_L1),
			  .AIW_L2    (AIW_L2),
			  .MW_L2     (MW_L2),
			  .BW_L2     (BW_L2),
			  .MW_out_L2 (MW_out_L2),
			  .BW_out_L2 (BW_out_L2),
			  .AIW_L3    (AIW_L3),
			  .MIW       (MIW),
			  .MW_L3     (MW_L3),
			  .BW_L3     (BW_L3))
			  core
			 (.Clk                (Clk),
			  .Reset              (Reset),
			  .Interrupt_L0       (Interrupt_L0_v[gi]),
			  .Interrupt_L1       (Interrupt_L1_v[gi]),
			  .Interrupt_L2       (Interrupt_L2_v[gi]),
			  .Start              (Start_v[gi]),
			  .InputDataReady     (InputDataReady_v[gi]),
			  .Ready_L            (Ready_L_In[gi]),
			  .Ready_H            (Ready_H_In[gi]),
			  .TIReady_L          (TIReady_L_In[gi]),
			  .TIReady_H          (TIReady_H_In[gi]),
			  .InputData          (InputData_v[gi*DW +: DW]),
			  .N                  (N_Q),
			  .NumOfReads         (NumOfReads_Q),
			  .NumOfChunks        (NumOfChunks_Q),
			  .NInvalidBits       (NInvalidBits_Q),
			  .MemData_L          (MemData_L_In[gi*ADW +: ADW]),
			  .MemData_H          (MemData_H_In[gi*ADW +: ADW]),
			  .TransformedIndex_L (TransformedIndex_L_In[gi*MIW +: MIW]),
			  .TransformedIndex_H (TransformedIndex_H_In[gi*MIW +: MIW]),
			  .ArrayData_L_L0     (ArrayData_L_L0),
			  .ArrayAddress_L_L0  (ArrayAddress_L_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .ArrayData_H_L0     (ArrayData_H_L0),
			  .ArrayAddress_H_L0  (ArrayAddress_H_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .NextLayer_M_L_L0   (NextLayer_M_L_L0),
			  .NextLayer_B_L_L0   (NextLayer_B_L_L0),
			  .NextLayer_M_H_L0   (NextLayer_M_H_L0),
			  .NextLayer_B_H_L0   (NextLayer_B_H_L0),
			  .NextMB_Index_L_L0  (NextMB_Index_L_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .NextMB_Index_H_L0  (NextMB_Index_H_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .MemReadEn_L_L0     (MemReadEn_L_L0_v[gi]),
			  .MemReadEn_H_L0     (MemReadEn_H_L0_v[gi]),
			  .ReadNextMB_L_L0    (ReadNextMB_L_L0_v[gi]),
			  .ReadNextMB_H_L0    (ReadNextMB_H_L0_v[gi]),
			  .ArrayData_L_L1     (ArrayData_L_L1),
			  .ArrayAddress_L_L1  (ArrayAddress_L_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .ArrayData_H_L1     (ArrayData_H_L1),
			  .ArrayAddress_H_L1  (ArrayAddress_H_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .NextLayer_M_L_L1   (NextLayer_M_L_L1),
			  .NextLayer_B_L_L1   (NextLayer_B_L_L1),
			  .NextLayer_M_H_L1   (NextLayer_M_H_L1),
			  .NextLayer_B_H_L1   (NextLayer_B_H_L1),
			  .NextMB_Index_L_L1  (NextMB_Index_L_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .NextMB_Index_H_L1  (NextMB_Index_H_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .MemReadEn_L_L1     (MemReadEn_L_L1_v[gi]),
			  .MemReadEn_H_L1     (MemReadEn_H_L1_v[gi]),
			  .ReadNextMB_L_L1    (ReadNextMB_L_L1_v[gi]),
			  .ReadNextMB_H_L1    (ReadNextMB_H_L1_v[gi]),
			  .ArrayData_L_L2     (ArrayData_L_L2),
			  .ArrayAddress_L_L2  (ArrayAddress_L_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .ArrayData_H_L2     (ArrayData_H_L2),
			  .ArrayAddress_H_L2  (ArrayAddress_H_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .NextLayer_M_L_L2   (NextLayer_M_L_L2),
			  .NextLayer_B_L_L2   (NextLayer_B_L_L2),
			  .NextLayer_M_H_L2   (NextLayer_M_H_L2),
			  .NextLayer_B_H_L2   (NextLayer_B_H_L2),
			  .NextMB_Index_L_L2  (NextMB_Index_L_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .NextMB_Index_H_L2  (NextMB_Index_H_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .MemReadEn_L_L2     (MemReadEn_L_L2_v[gi]),
			  .MemReadEn_H_L2     (MemReadEn_H_L2_v[gi]),
			  .ReadNextMB_L_L2    (ReadNextMB_L_L2_v[gi]),
			  .ReadNextMB_H_L2    (ReadNextMB_H_L2_v[gi]),
			  .Address_L          (Address_L_v[gi*(MIW+1) +: (MIW+1)]),
			  .Address_H          (Address_H_v[gi*(MIW+1) +: (MIW+1)]),
			  .TIAddressReg_L     (TIAddressReg_L_v[gi*MIW +: MIW]),
			  .TIAddressReg_H     (TIAddressReg_H_v[gi*MIW +: MIW]),
			  .ChunkCounter       (ChunkCounter_v[gi*NBNC +: NBNC]),
			  .OutLow             (OutLow_v[gi*MIW +: MIW]),
			  .OutHigh            (OutHigh_v[gi*MIW +: MIW]),
			  .InputDataReceived  (InputDataReceived_v[gi]),
			  .Read_L             (Read_L_v[gi]),
			  .Read_H             (Read_H_v[gi]),
			  .Burst_L            (Burst_L_v[gi]),
			  .Burst_H            (Burst_H_v[gi]),
			  .FirstWord_L        (FirstWord_L_v[gi]),
			  .FirstWord_H        (FirstWord_H_v[gi]),
			  .BurstEnd_L         (BurstEnd_L_v[gi]),
			  .BurstEnd_H         (BurstEnd_H_v[gi]),
			  .ReadTI_L           (ReadTI_L_v[gi]),
			  .ReadTI_H           (ReadTI_H_v[gi]),
			  .CorrectedChunk     (CorrectedChunk_v[gi]),
			  .Finish             (Finish_v[gi]),
			  .True               (True_v[gi]),
			  .False              (False_v[gi]),
			  .Done               (Done_v[gi]),
			  .ip_end_L_L0        (ip_end_L_L0_v[gi]),
			  .ip_end_H_L0        (ip_end_H_L0_v[gi]),
			  .ip_end_L_L1        (ip_end_L_L1_v[gi]),
			  .ip_end_H_L1        (ip_end_H_L1_v[gi]),
			  .ip_end_L_L2        (ip_end_L_L2_v[gi]),
			  .ip_end_H_L2        (ip_end_H_L2_v[gi]),
			  .ip_start_L0        (ip_start_L0_v[gi]),
			  .ip_start_L1        (ip_start_L1_v[gi]),
			  .ip_start_L2        (ip_start_L2_v[gi])
		    );
	end
endgenerate

endmodule
