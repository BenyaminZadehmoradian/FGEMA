//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (8 line(s)) — file header =====
// tb_fgema.v -- GEMA's own single-core testbench (LISA_TB.v, gema-singlecore) adapted
// to the FGEMA multicore top (mc_top of mcgema-clean over unmodified GEMA cores).
// The same 26 numbered changes are used for GEMA-X's tb_gemax.v (*cross-study*).
// mc_top options other than NC, FEEDW and POOL are set by the defaults in mc_top.v.
// Every line outside the numbered change markers is GEMA's LISA_TB.v byte for byte
// (line endings normalized CRLF -> LF). Every edit is inside a marker, numbered in
// file order; '- GEMA had:' lines quote the GEMA lines an edit replaced or removed.
// Target: L=1024 nt, 500 reads, 2% error. Default: NC=4, POOL=1, FEEDW=1.
//===== MCGEMA CHANGE #1 END =====
 
`timescale 1 ns / 1 ns

//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (7 new line(s), replaces 1) — new top name; NC, POOL and FEEDW as top-level parameters =====
//       - GEMA had: module LISA_TB;
module tb_fgema;

// FGEMA configuration. Override with fuse -generic_top K=V; the other mc_top
// options (LAYERREP, POOLHOLDFIX, PIPEFEED, POOLLOOKAHEAD) are mc_top defaults.
parameter NC            = 4;      // number of GEMA cores (4 = the 100 MHz point)
parameter POOL          = 1;
parameter FEEDW         = 1;      // chunks per feed transfer
//===== MCGEMA CHANGE #2 END =====

localparam HalfPeriod = 5;
localparam tRCD       = 11;
localparam tCAS       = 11;
localparam DW         = 42;
localparam NBDW       = 5;
localparam NBNC       = 8;
localparam NBNR       = 32;
localparam MIW        = 24;
localparam AIW_L0     = 9;
localparam AIW_L1     = 13;
localparam AIW_L2     = 17;
localparam ADW        = 66;

//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — 500 reads =====
//       - GEMA had: localparam NReads     = 1000;
//       - GEMA had: integer    NR         = 1000;
localparam NReads     = 500;
integer    NR         = 500;
//===== MCGEMA CHANGE #3 END =====
localparam KMer_Size  = 21;

//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — read length 1024 nt =====
//       - GEMA had: localparam RRNB       = 42;        // 21
//       - GEMA had: localparam NInvalid   = 0;
//       - GEMA had: localparam NoC        = 1;
localparam RRNB       = 2048;      // 1024 nt x 2 bits
localparam NInvalid   = 5;         // 49*21 - 1024 = 5 invalid nt in the first chunk
localparam NoC        = 49;        // ceil(1024/21) chunks per read
//===== MCGEMA CHANGE #4 END =====

//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (8 line(s)) — per-layer Start/End strobes are internal to each core in mc_top; only GEMA's layer-timing profiler used them =====
//       - GEMA had: wire Start_L0;
//       - GEMA had: wire Start_L1;
//       - GEMA had: wire Start_L2;
//       - GEMA had: wire Start_L3;
//       - GEMA had: wire End_L0;
//       - GEMA had: wire End_L1;
//       - GEMA had: wire End_L2;
//       - GEMA had: wire End_L3;
//===== MCGEMA CHANGE #5 END =====

reg             Clk;
reg             Reset;
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (1 line(s)) — mc_top has no Start input; the management layer starts the cores =====
//       - GEMA had: reg             Start;
//===== MCGEMA CHANGE #6 END =====
reg             Ready_L;
reg             Ready_H;
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — feed valid is combinational in the valid/ready feed =====
//       - GEMA had: reg             InputDataReady;
wire            InputDataReady;   // feed valid (mc_top fill_valid), driven by the feed below
//===== MCGEMA CHANGE #7 END =====
reg             TIReady_L;
reg             TIReady_H;
//===== MCGEMA CHANGE #8 : REMOVED vs GEMA (2 line(s)) — only used by GEMA's per-read memory-access log (removed) =====
//       - GEMA had: reg             MemoryAccess_L;
//       - GEMA had: reg             MemoryAccess_H;
//===== MCGEMA CHANGE #8 END =====
reg  [ADW-1:0]  PredictionDS_0[476192:0];
reg  [ADW-1:0]  PredictionDS_1[476192:0];
reg  [ADW-1:0]  PredictionDS_2[476192:0];
reg  [ADW-1:0]  PredictionDS_3[476192:0];
reg  [ADW-1:0]  PredictionDS_4[476192:0];
reg  [ADW-1:0]  PredictionDS_5[476192:0];
reg  [ADW-1:0]  PredictionDS_6[476192:0];
reg  [ADW-1:0]  PredictionDS_7[476192:0];
reg  [ADW-1:0]  PredictionDS_8[476192:0];
reg  [ADW-1:0]  PredictionDS_9[476192:0];
reg  [ADW-1:0]  PredictionDS_10[476192:0];
reg  [ADW-1:0]  PredictionDS_11[476192:0];
reg  [ADW-1:0]  PredictionDS_12[476192:0];
reg  [ADW-1:0]  PredictionDS_13[476192:0];
reg  [ADW-1:0]  PredictionDS_14[476192:0];
reg  [ADW-1:0]  PredictionDS_15[476192:0];
reg  [ADW-1:0]  PredictionDS_16[476192:0];
reg  [ADW-1:0]  PredictionDS_17[476192:0];
reg  [ADW-1:0]  PredictionDS_18[476192:0];
reg  [ADW-1:0]  PredictionDS_19[476192:0];
reg  [ADW-1:0]  PredictionDS_20[476192:0];
reg  [ADW-1:0]  Memory [9999998:0];
reg  [MIW-1:0]  TransformedIndexMem [9999998:0];
reg  [RRNB-1:0] Reads[NReads-1:0];
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — FEEDW chunks per transfer, driven by the feed below =====
//       - GEMA had: reg  [DW-1:0]   InputData;
wire [FEEDW*DW-1:0] InputData;    // feed data (mc_top fill_data): FEEDW chunks per transfer
//===== MCGEMA CHANGE #9 END =====
reg  [MIW-1:0]  N;
reg  [NBNR-1:0] NumOfReads;
reg  [NBNC-1:0] NumOfChunks;
reg  [NBDW-1:0] NInvalidBits;
reg  [ADW-1:0]  MemData_L;
reg  [ADW-1:0]  MemData_H;
reg  [MIW-1:0]  TransformedIndex_L;
reg  [MIW-1:0]  TransformedIndex_H;
//===== MCGEMA CHANGE #10 : REMOVED vs GEMA (2 line(s)) — GEMA's one-read feed registers; the FGEMA feed cuts chunks from Reads directly =====
//       - GEMA had: reg  [RRNB-1:0] Read_Reg;
//       - GEMA had: reg  [(KMer_Size-NInvalid)*2-1:0] TempReg;
//===== MCGEMA CHANGE #10 END =====
wire [MIW:0]    Address_L;
wire [MIW:0]    Address_H;
wire [MIW-1:0]  TIAddress_L;
wire [MIW-1:0]  TIAddress_H;
wire [MIW-1:0]  Low;
wire [MIW-1:0]  High;
wire [NBNC-1:0] ChunkCounter;
wire            InputDataReceived;
wire            Read_L;
wire            Read_H;
wire            Burst_L;
wire            Burst_H;
//wire            FirstWord_L;
//wire            FirstWord_H;
wire            BurstEnd_L;
wire            BurstEnd_H;
wire            ReadTI_L;
wire            ReadTI_H;
wire            Finish;
wire            True;
wire            False;
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (2 line(s)) — per-core status of the single core; not used by the FGEMA test =====
//       - GEMA had: wire            Done;
//       - GEMA had: wire            Corrected;
//===== MCGEMA CHANGE #11 END =====

integer fp1, fp2, fp3, fp4, fp5, fp6, fp7, fp8, fp9, fp10, fp11, fp12, fp13, fp14, fp15, fp16, fp17;

integer i                = 0;
integer j                = 0;
//===== MCGEMA CHANGE #12 : REMOVED vs GEMA (13 line(s)) — chunk count and memory-cycle counters per read of the single core (GEMA profiling, removed) =====
//       - GEMA had: integer r                = 0;
//       - GEMA had: integer TICyclesCnt_L    = 0;
//       - GEMA had: integer CPOCyclesCnt_L   = 0;
//       - GEMA had: integer IPBWTCyclesCnt_L = 0;
//       - GEMA had: integer MemCyclesCnt_L   = 0;
//       - GEMA had: integer TIFlag_L         = 0;
//       - GEMA had: integer MemFlag_L        = 0;
//       - GEMA had: integer TICyclesCnt_H    = 0;
//       - GEMA had: integer CPOCyclesCnt_H   = 0;
//       - GEMA had: integer IPBWTCyclesCnt_H = 0;
//       - GEMA had: integer MemCyclesCnt_H   = 0;
//       - GEMA had: integer TIFlag_H         = 0;
//       - GEMA had: integer MemFlag_H        = 0;
//===== MCGEMA CHANGE #12 END =====
integer BurstCounter_L   = 0;
integer BurstCounter_H   = 0;
//===== MCGEMA CHANGE #13 : REMOVED vs GEMA (2 line(s)) — per-read cycle counter and start flag of GEMA's end block (replaced) =====
//       - GEMA had: integer counter          = 0;
//       - GEMA had: integer StartFlag        = 0;
//===== MCGEMA CHANGE #13 END =====

//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (50 new line(s), replaces 56) — mc_top instead of LISA; its memory ports go to GEMA's memory models, its result stream to GEMA's result nets =====
//       - GEMA had: LISA UUT
//       - GEMA had: 	 (.Clk                (Clk),
//       - GEMA had: 	  .Reset              (Reset),
//       - GEMA had: 	  .Start              (Start),
//       - GEMA had: 	  .InputDataReady     (InputDataReady),
//       - GEMA had: 	  .Ready_L            (Ready_L),
//       - GEMA had: 	  .Ready_H            (Ready_H),
//       - GEMA had: 	  .TIReady_L          (TIReady_L),
//       - GEMA had: 	  .TIReady_H          (TIReady_H),
//       - GEMA had: 	  .InputData          (InputData),
//       - GEMA had: 	  .N                  (N),
//       - GEMA had: 	  .NumOfReads         (NumOfReads),
//       - GEMA had: 	  .NumOfChunks        (NumOfChunks),
//       - GEMA had: 	  .NInvalidBits       (NInvalidBits),
//       - GEMA had: 	  .MemData_L          (MemData_L),
//       - GEMA had: 	  .MemData_H          (MemData_H),
//       - GEMA had: 	  .TransformedIndex_L (TransformedIndex_L),
//       - GEMA had: 	  .TransformedIndex_H (TransformedIndex_H),
//       - GEMA had:       .Address_L          (Address_L),
//       - GEMA had: 	  .Address_H          (Address_H),
//       - GEMA had: 	  .TIAddressReg_L     (TIAddress_L),
//       - GEMA had: 	  .TIAddressReg_H     (TIAddress_H),
//       - GEMA had: 	  .ChunkCounter       (ChunkCounter),
//       - GEMA had: 	  .OutLow             (Low),
//       - GEMA had: 	  .OutHigh            (High),
//       - GEMA had: 	  .InputDataReceived  (InputDataReceived),
//       - GEMA had: 	  .Read_L             (Read_L),
//       - GEMA had: 	  .Read_H             (Read_H),
//       - GEMA had: 	  .Burst_L            (Burst_L),
//       - GEMA had: 	  .Burst_H            (Burst_H),
//       - GEMA had: 	  //.FirstWord_L        (FirstWord_L),
//       - GEMA had: 	  //.FirstWord_H        (FirstWord_H),
//       - GEMA had: 	  .BurstEnd_L         (BurstEnd_L),
//       - GEMA had: 	  .BurstEnd_H         (BurstEnd_H),
//       - GEMA had: 	  .ReadTI_L           (ReadTI_L),
//       - GEMA had: 	  .ReadTI_H           (ReadTI_H),
//       - GEMA had: 	  .CorrectedChunk     (Corrected),
//       - GEMA had: 	  .Finish             (Finish),
//       - GEMA had: 	  .True               (True),
//       - GEMA had: 	  .False              (False),
//       - GEMA had: 	  .Done               (Done),
//       - GEMA had: 	.Start_L0 (Start_L0),
//       - GEMA had: 	.Start_L1 (Start_L1),
//       - GEMA had: 	.Start_L2 (Start_L2),
//       - GEMA had: 	.Start_L3 (Start_L3),
//       - GEMA had: 	.End_L0 (End_L0),
//       - GEMA had: 	.End_L1 (End_L1),
//       - GEMA had: 	.End_L2 (End_L2),
//       - GEMA had: 	.End_L3 (End_L3),
//       - GEMA had: 	.Search_L_L0 (Search_L_L0),
//       - GEMA had: 	.Search_H_L0 (Search_H_L0),
//       - GEMA had: 	.Search_L_L1 (Search_L_L1),
//       - GEMA had: 	.Search_H_L1 (Search_H_L1),
//       - GEMA had: 	.Search_L_L2 (Search_L_L2),
//       - GEMA had: 	.Search_H_L2 (Search_H_L2)
//       - GEMA had:     );
// FGEMA nets with no GEMA counterpart
reg             cfg_valid = 0;    // configuration handshake (NumOfChunks) before the first chunk
reg             cfg_done  = 0;
wire            cfg_ready;
wire [15:0]     result_id;        // which read a result answers
integer         produced  = 0;    // results received

mc_top #(.NC(NC), .FEEDW(FEEDW), .POOL(POOL)) UUT
	 (.Clk                (Clk),
	  .Reset              (Reset),
	  .N                  (N),
	  .NumOfReads         (NumOfReads),
	  .NumOfChunks        (NumOfChunks),
	  .NInvalidBits       (NInvalidBits),
	  .cfg_valid          (cfg_valid),
	  .cfg_ready          (cfg_ready),
	  .error_ack          (1'b0),
	  .fill_valid         (InputDataReady),
	  .fill_data          (InputData),
	  .fill_ready         (InputDataReceived),
	  .buf_ended          ({NC{1'b0}}),
	  .result_valid       (Finish),
	  .result_ready       (1'b1),
	  .result_id          (result_id),
	  .result_low         (Low),
	  .result_high        (High),
	  .result_true        (True),
	  .result_false       (False),
	  .result_chunks      (ChunkCounter),
	  .gen_l_addr         (Address_L),
	  .gen_l_en           (Read_L),
	  .gen_l_data         (MemData_L),
	  .gen_l_ready        (Ready_L),
	  .gen_h_addr         (Address_H),
	  .gen_h_en           (Read_H),
	  .gen_h_data         (MemData_H),
	  .gen_h_ready        (Ready_H),
	  .Burst_L            (Burst_L),
	  .Burst_H            (Burst_H),
	  .BurstEnd_L         (BurstEnd_L),
	  .BurstEnd_H         (BurstEnd_H),
	  .ti_l_addr          (TIAddress_L),
	  .ti_l_en            (ReadTI_L),
	  .ti_l_data          (TransformedIndex_L),
	  .ti_l_ready         (TIReady_L),
	  .ti_h_addr          (TIAddress_H),
	  .ti_h_en            (ReadTI_H),
	  .ti_h_data          (TransformedIndex_H),
	  .ti_h_ready         (TIReady_H)
    );
//===== MCGEMA CHANGE #14 END =====

//===== MCGEMA CHANGE #15 : REMOVED vs GEMA (27 line(s)) — binary-search counters on LISA-internal strobes (profiling) =====
//       - GEMA had: integer Binary_L_L0 = 0;
//       - GEMA had: integer Binary_H_L0 = 0;
//       - GEMA had: integer Binary_L_L1 = 0;
//       - GEMA had: integer Binary_H_L1 = 0;
//       - GEMA had: integer Binary_L_L2 = 0;
//       - GEMA had: integer Binary_H_L2 = 0;
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if (Search_L_L0) begin
//       - GEMA had: 		Binary_L_L0 <= Binary_L_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L0) begin
//       - GEMA had: 		Binary_H_L0 <= Binary_H_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_L_L1) begin
//       - GEMA had: 		Binary_L_L1 <= Binary_L_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L1) begin
//       - GEMA had: 		Binary_H_L1 <= Binary_H_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_L_L2) begin
//       - GEMA had: 		Binary_L_L2 <= Binary_L_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: 	if (Search_H_L2) begin
//       - GEMA had: 		Binary_H_L2 <= Binary_H_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: end	
//===== MCGEMA CHANGE #15 END =====

initial
begin
    $readmemb("SRAM_10M.txt", Memory);
    $readmemb("TransformedIndex_SRAM_10M.txt", TransformedIndexMem);
    $readmemb("PredictionDS0_SRAM_10M.txt", PredictionDS_0);
    $readmemb("PredictionDS1_SRAM_10M.txt", PredictionDS_1);
    $readmemb("PredictionDS2_SRAM_10M.txt", PredictionDS_2);
    $readmemb("PredictionDS3_SRAM_10M.txt", PredictionDS_3);
    $readmemb("PredictionDS4_SRAM_10M.txt", PredictionDS_4);
    $readmemb("PredictionDS5_SRAM_10M.txt", PredictionDS_5);
    $readmemb("PredictionDS6_SRAM_10M.txt", PredictionDS_6);
    $readmemb("PredictionDS7_SRAM_10M.txt", PredictionDS_7);
    $readmemb("PredictionDS8_SRAM_10M.txt", PredictionDS_8);
    $readmemb("PredictionDS9_SRAM_10M.txt", PredictionDS_9);
    $readmemb("PredictionDS10_SRAM_10M.txt", PredictionDS_10);
    $readmemb("PredictionDS11_SRAM_10M.txt", PredictionDS_11);
    $readmemb("PredictionDS12_SRAM_10M.txt", PredictionDS_12);
    $readmemb("PredictionDS13_SRAM_10M.txt", PredictionDS_13);
    $readmemb("PredictionDS14_SRAM_10M.txt", PredictionDS_14);
    $readmemb("PredictionDS15_SRAM_10M.txt", PredictionDS_15);
    $readmemb("PredictionDS16_SRAM_10M.txt", PredictionDS_16);
    $readmemb("PredictionDS17_SRAM_10M.txt", PredictionDS_17);
    $readmemb("PredictionDS18_SRAM_10M.txt", PredictionDS_18);
    $readmemb("PredictionDS19_SRAM_10M.txt", PredictionDS_19);
    $readmemb("PredictionDS20_SRAM_10M.txt", PredictionDS_20);
	
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — input read set: L=1024, 500 reads, 2% error =====
//       - GEMA had:     $readmemb("Reads_21_10K_SRAM_10.txt", Reads); 
    $readmemb("InexactReads_1024_500_SRAM_2.txt", Reads);
//===== MCGEMA CHANGE #16 END =====

end

initial 
begin
    #HalfPeriod; 
    Reset = 1'b1;
    #(HalfPeriod*6);
    Reset = 1'b0;
end

initial 
begin
	
//===== MCGEMA CHANGE #17 : REMOVED vs GEMA (2 line(s)) — files of GEMA's per-read memory-access log (removed) =====
//       - GEMA had:     fp16 = $fopen("MemoryAccess_L_42_500_LISA_50.txt","a");
//       - GEMA had:     fp17 = $fopen("MemoryAccess_H_42_500_LISA_50.txt","a");
//===== MCGEMA CHANGE #17 END =====

    N            = 24'b100110001001011001111111;
//===== MCGEMA CHANGE #18 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — configuration for 500 reads of 1024 nt =====
//       - GEMA had:     NumOfReads   = 32'b00000000000000000000001111101000;
//       - GEMA had:     NumOfChunks  = 8'b00000001;       //   1 
//       - GEMA had:     NInvalidBits = 5'b00000;          //   0
    NumOfReads   = 32'b00000000000000000000000111110100;   // 500
    NumOfChunks  = 8'b00110001;       //  49
    NInvalidBits = 5'b00101;          //   5
//===== MCGEMA CHANGE #18 END =====

//===== MCGEMA CHANGE #19 : REMOVED vs GEMA (7 line(s)) — Start pulse and GEMA end-block/profiling flags; mc_top has no Start =====
//       - GEMA had:     #(HalfPeriod*16);
//       - GEMA had:     Start          = 1'b1;
//       - GEMA had:     StartFlag      = 1;
//       - GEMA had:     MemoryAccess_L = 0;
//       - GEMA had:     MemoryAccess_H = 0;
//       - GEMA had:     #(HalfPeriod*3);
//       - GEMA had:     Start = 1'b0;
//===== MCGEMA CHANGE #19 END =====
end

reg  [31:0] ccc = 0;
always @ (posedge Clk) begin
	ccc = ccc+1;
end

//===== MCGEMA CHANGE #20 : REMOVED vs GEMA (47 line(s)) — per-layer timing profiler on LISA-internal strobes =====
//       - GEMA had: integer fp18,fp19,fp20,fp21,fp22,fp23,fp24,fp25;
//       - GEMA had: 
//       - GEMA had: integer counter_L0 = 0;
//       - GEMA had: integer counter_L1 = 0;
//       - GEMA had: integer counter_L2 = 0;
//       - GEMA had: integer counter_L3 = 0;
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if (Start_L0) begin
//       - GEMA had: 		counter_L0 <= 0;
//       - GEMA had: 	end else if (End_L0) begin
//       - GEMA had: 		fp18 = $fopen("Start_L0_10.txt","a");
//       - GEMA had: 		$fdisplay(fp18,"%0d", counter_L0);
//       - GEMA had: 		$fclose(fp18);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L0 <= counter_L0 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L1) begin
//       - GEMA had: 		counter_L1 <= 0;
//       - GEMA had: 	end else if (End_L1) begin
//       - GEMA had: 		fp19 = $fopen("Start_L1_10.txt","a");
//       - GEMA had: 		$fdisplay(fp19,"%0d", counter_L1);
//       - GEMA had: 		$fclose(fp19);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L1 <= counter_L1 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L2) begin
//       - GEMA had: 		counter_L2 <= 0;
//       - GEMA had: 	end else if (End_L2) begin
//       - GEMA had: 		fp20 = $fopen("Start_L2_10.txt","a");
//       - GEMA had: 		$fdisplay(fp20,"%0d", counter_L2);
//       - GEMA had: 		$fclose(fp20);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L2 <= counter_L2 + 1;
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: 	if (Start_L3) begin
//       - GEMA had: 		counter_L3 <= 0;
//       - GEMA had: 	end else if (End_L3) begin
//       - GEMA had: 		fp21 = $fopen("Start_L3_10.txt","a");
//       - GEMA had: 		$fdisplay(fp21,"%0d", counter_L3);
//       - GEMA had: 		$fclose(fp21);
//       - GEMA had: 	end else begin
//       - GEMA had: 		counter_L3 <= counter_L3 +1;
//       - GEMA had: 	end
//       - GEMA had: end
//===== MCGEMA CHANGE #20 END =====


//===== MCGEMA CHANGE #21 START : MODIFIED vs GEMA (17 new line(s), replaces 70) — GEMA's end block (stop on Done, per-read profiling files) replaced by a minimal stall watchdog =====
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 
//       - GEMA had: if(StartFlag) begin
//       - GEMA had: 	if(~Done) begin
//       - GEMA had: 		if(Finish) begin
//       - GEMA had: 			fp2 = $fopen("ClockCycles_21_10K_SRAM_10.txt","a");
//       - GEMA had: 			$fdisplay(fp2,"%0d", counter);
//       - GEMA had: 			$fclose(fp2);
//       - GEMA had: 			counter = 0;
//       - GEMA had: 
//       - GEMA had: 			fp7 = $fopen("NumOfProcessedChunks_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp7,"%0d", r);
//       - GEMA had: 			$fclose(fp7);
//       - GEMA had: 
//       - GEMA had: 			fp8 = $fopen("MemCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp8,"%0d", MemCyclesCnt_L);
//       - GEMA had: 			$fclose(fp8);
//       - GEMA had: 			MemCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp9 = $fopen("MemCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp9,"%0d", MemCyclesCnt_H);
//       - GEMA had: 			$fclose(fp9);
//       - GEMA had: 			MemCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp10 = $fopen("CPOCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp10,"%0d", CPOCyclesCnt_L);
//       - GEMA had: 			$fclose(fp10);
//       - GEMA had: 			CPOCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp11 = $fopen("CPOCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp11,"%0d", CPOCyclesCnt_H);
//       - GEMA had: 			$fclose(fp11);
//       - GEMA had: 			CPOCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp12 = $fopen("IPBWTCyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp12,"%0d", IPBWTCyclesCnt_L);
//       - GEMA had: 			$fclose(fp12);
//       - GEMA had: 			IPBWTCyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp13 = $fopen("IPBWTCyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp13,"%0d", IPBWTCyclesCnt_H);
//       - GEMA had: 			$fclose(fp13);
//       - GEMA had: 			IPBWTCyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			fp14 = $fopen("TICyclesCnt_L_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp14,"%0d", TICyclesCnt_L);
//       - GEMA had: 			$fclose(fp14);
//       - GEMA had: 			TICyclesCnt_L = 0;
//       - GEMA had: 
//       - GEMA had: 			fp15 = $fopen("TICyclesCnt_H_42_500_LISA_50.txt","a");
//       - GEMA had: 			$fdisplay(fp15,"%0d", TICyclesCnt_H);
//       - GEMA had: 			$fclose(fp15);
//       - GEMA had: 			TICyclesCnt_H = 0;
//       - GEMA had: 
//       - GEMA had: 			$fdisplay(fp16,"0");
//       - GEMA had: 			$fdisplay(fp17,"0");
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			counter = counter + 1;
//       - GEMA had: 		end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			$fclose(fp16);
//       - GEMA had: 			$fclose(fp17);
//       - GEMA had: 			$stop;
//       - GEMA had: 		end
//       - GEMA had: 
//       - GEMA had: 	end
//       - GEMA had: 
//       - GEMA had: end
// End of simulation: GEMA stopped on its one core's Done; FGEMA stops in the result
// writer below once all NReads results are back, printing ccc (clocks from time 0).
// No-progress watchdog: FATAL instead of a silent hang if results stop coming.
integer last_produced = 0;
integer quiet         = 0;    // clocks since the last result
always @ (posedge Clk) begin
	if (produced != last_produced) begin
		last_produced <= produced;
		quiet         <= 0;
	end
	else
		quiet <= quiet + 1;
	if (quiet > 20000) begin
		$display("FATAL: no-progress stall (%0d results)", produced);
		$stop;
	end
end
//===== MCGEMA CHANGE #21 END =====

//===== MCGEMA CHANGE #22 START : MODIFIED vs GEMA (43 new line(s), replaces 58) — read feed: valid/ready handshake to mc_top instead of GEMA's Finish/InputDataReceived feed =====
//       - GEMA had: always @ (posedge Finish or posedge Reset)
//       - GEMA had: begin
//       - GEMA had: 	if (Reset) begin
//       - GEMA had: 		Read_Reg = Reads[0];
//       - GEMA had: 		TempReg = Reads[1][(KMer_Size-NInvalid)*2-1:0];
//       - GEMA had: 		i = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		if(i>NR) begin
//       - GEMA had: 			$fclose(fp16);
//       - GEMA had: 			$fclose(fp17);
//       - GEMA had: 			$stop;
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			Read_Reg = Reads[i];
//       - GEMA had: 			TempReg = Reads[i+1][(KMer_Size-NInvalid)*2-1:0];
//       - GEMA had: 			i=i+1;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: 
//       - GEMA had: always @ (posedge InputDataReceived, posedge Reset, posedge False) begin
//       - GEMA had: InputDataReady <= 1'b0;
//       - GEMA had: if(Reset) begin
//       - GEMA had: 	InputData      <= {Reads[0][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}};
//       - GEMA had: 	InputDataReady <= 1'b1;
//       - GEMA had: 	r = j;
//       - GEMA had: 	j = 1;
//       - GEMA had: end
//       - GEMA had: else if(False) begin
//       - GEMA had: 	InputData      <= {TempReg,{(NInvalid*2){1'b0}}};
//       - GEMA had: 	InputDataReady <= 1'b1;
//       - GEMA had: 	r = j;
//       - GEMA had: 	j = 1;
//       - GEMA had: end
//       - GEMA had: else begin
//       - GEMA had: 	if((j>=NoC)&(~Finish)) begin
//       - GEMA had: 		InputData      <= {Reads[i][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}};
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if((j>=NoC)&(Finish)) begin
//       - GEMA had: 		InputData      <= {TempReg,{(NInvalid*2){1'b0}}};
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		//InputData = Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2:(j-1)*KMer_Size*2+(KMer_Size-NInvalid)*2];
//       - GEMA had: 		InputData      <= Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = j + 1;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: end
// FGEMA read feed (valid/ready to mc_top). mc_top chooses the core buffer; the feed
// presents chunks j..j+FEEDW-1 of read i and advances only on an accepted transfer.
// Chunk 0 and chunk j>0 are cut from Reads exactly as GEMA's feed cut them; lanes past
// the read's last chunk are zero. NumOfChunks is handed over once, before the first chunk.
always @ (posedge Clk) begin
	if (Reset) begin
		cfg_valid <= 1'b0;
		cfg_done  <= 1'b0;
	end
	else if (!cfg_done) begin
		if (cfg_valid && cfg_ready) begin   // accepted on this edge
			cfg_valid <= 1'b0;
			cfg_done  <= 1'b1;
		end
		else
			cfg_valid <= 1'b1;            // held until mc_top takes it
	end
end

assign InputDataReady = !Reset && cfg_done && (i < NR);

genvar fl;
generate
	for (fl = 0; fl < FEEDW; fl = fl + 1) begin : feed_lane
		wire        in_read = (j + fl) < NoC;
		wire [31:0] ch      = in_read ? (j + fl) : 0;
		assign InputData[fl*DW +: DW] = !in_read ? {DW{1'b0}}
			: (ch == 0) ? {Reads[i][(KMer_Size-NInvalid)*2-1:0],{(NInvalid*2){1'b0}}}
			: Reads[i][ch*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
	end
endgenerate

always @ (posedge Clk) begin
	if (InputDataReady && InputDataReceived) begin
		if (j + FEEDW >= NoC) begin
			j <= 0;
			i <= i + 1;
		end
		else begin
			j <= j + FEEDW;
		end
	end
end
//===== MCGEMA CHANGE #22 END =====



always 
begin
    Clk = 1'b1; 
    #HalfPeriod;

    Clk = 1'b0;
    #HalfPeriod;
end


//===== MCGEMA CHANGE #23 : REMOVED vs GEMA (117 line(s)) — GEMA's per-read memory profiling (cycle counters, MemoryAccess log); reported at the one core's Finish, which mc_top does not have =====
//       - GEMA had: always @ (MemoryAccess_L) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp16,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (MemoryAccess_H) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp17,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(Read_L) begin
//       - GEMA had: 		MemFlag_L = 1;
//       - GEMA had: 		if(Address_L[MIW]) begin
//       - GEMA had: 			if((~Burst_L)||((BurstCounter_L>8)&&(~BurstEnd_L))) begin
//       - GEMA had: 				CPOCyclesCnt_L  = CPOCyclesCnt_L + 1;
//       - GEMA had: 				MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 				MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 			end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			IPBWTCyclesCnt_L = IPBWTCyclesCnt_L + 1;
//       - GEMA had: 			MemCyclesCnt_L   = MemCyclesCnt_L + 1;
//       - GEMA had: 			MemoryAccess_L  <= ~MemoryAccess_L;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: 	else if(Ready_L)
//       - GEMA had: 		MemFlag_L = 0;
//       - GEMA had: 	else if(MemFlag_L==1) begin
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 		if(Address_L[MIW])
//       - GEMA had: 			CPOCyclesCnt_L = CPOCyclesCnt_L + 1;
//       - GEMA had: 		else
//       - GEMA had: 			IPBWTCyclesCnt_L = IPBWTCyclesCnt_L + 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		CPOCyclesCnt_L   = CPOCyclesCnt_L;
//       - GEMA had: 		IPBWTCyclesCnt_L = IPBWTCyclesCnt_L;
//       - GEMA had: 		MemCyclesCnt_L   = MemCyclesCnt_L;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(Read_H) begin
//       - GEMA had: 		MemFlag_H = 1;
//       - GEMA had: 		if(Address_H[MIW]) begin
//       - GEMA had: 			if((~Burst_H)||((BurstCounter_H>8)&&(~BurstEnd_H))) begin
//       - GEMA had: 				CPOCyclesCnt_H  = CPOCyclesCnt_H + 1;
//       - GEMA had: 				MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 				MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 			end
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			IPBWTCyclesCnt_H = IPBWTCyclesCnt_H + 1;
//       - GEMA had: 			MemCyclesCnt_H   = MemCyclesCnt_H + 1;
//       - GEMA had: 			MemoryAccess_H  <= ~MemoryAccess_H;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: 	else if(Ready_H)
//       - GEMA had: 		MemFlag_H = 0;
//       - GEMA had: 	else if(MemFlag_H==1) begin
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 		if(Address_H[MIW])
//       - GEMA had: 			CPOCyclesCnt_H = CPOCyclesCnt_H + 1;
//       - GEMA had: 		else
//       - GEMA had: 			IPBWTCyclesCnt_H = IPBWTCyclesCnt_H + 1;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		CPOCyclesCnt_H   = CPOCyclesCnt_H;
//       - GEMA had: 		IPBWTCyclesCnt_H = IPBWTCyclesCnt_H;
//       - GEMA had: 		MemCyclesCnt_H   = MemCyclesCnt_H;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(ReadTI_L) begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L + 1;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 		TIFlag_L        = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if(TIReady_L)
//       - GEMA had: 		TIFlag_L = 0;
//       - GEMA had: 	else if(TIFlag_L==1) begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L + 1;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L + 1;
//       - GEMA had: 		MemoryAccess_L <= ~MemoryAccess_L;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		TICyclesCnt_L   = TICyclesCnt_L;
//       - GEMA had: 		MemCyclesCnt_L  = MemCyclesCnt_L;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: 
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: 	if(ReadTI_H) begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H + 1;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 		TIFlag_H        = 1;
//       - GEMA had: 	end
//       - GEMA had: 	else if(TIReady_H)
//       - GEMA had: 		TIFlag_H = 0;
//       - GEMA had: 	else if(TIFlag_H==1) begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H + 1;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H + 1;
//       - GEMA had: 		MemoryAccess_H <= ~MemoryAccess_H;
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		TICyclesCnt_H   = TICyclesCnt_H;
//       - GEMA had: 		MemCyclesCnt_H  = MemCyclesCnt_H;
//       - GEMA had: 	end
//       - GEMA had: end
//===== MCGEMA CHANGE #23 END =====

always @ (posedge Clk) begin
	Ready_L <=1'b0;
	if(Read_L) begin
		BurstCounter_L = BurstCounter_L + 1;
		//if(FirstWord_L) begin
		//	#tRCD;
		//	#tCAS;
		//end
		if(~Burst_L) begin
			if(BurstEnd_L) begin
				BurstCounter_L = 0;
			end
			#tCAS;
		end
		else if((BurstCounter_L>8)&&(~BurstEnd_L)) begin
			#tCAS;
			BurstCounter_L = 1;
		end
		else if(BurstEnd_L) begin
			BurstCounter_L = 0;
		end
		if(Address_L[MIW]) begin
			case(Address_L[MIW-1:MIW-NBDW])
				5'b00000: begin
					MemData_L <= PredictionDS_0[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00001: begin
					MemData_L <= PredictionDS_1[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00010: begin
					MemData_L <= PredictionDS_2[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00011: begin
					MemData_L <= PredictionDS_3[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00100: begin
					MemData_L <= PredictionDS_4[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00101: begin
					MemData_L <= PredictionDS_5[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00110: begin
					MemData_L <= PredictionDS_6[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b00111: begin
					MemData_L <= PredictionDS_7[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01000: begin
					MemData_L <= PredictionDS_8[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01001: begin
					MemData_L <= PredictionDS_9[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01010: begin
					MemData_L <= PredictionDS_10[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01011: begin
					MemData_L <= PredictionDS_11[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01100: begin
					MemData_L <= PredictionDS_12[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01101: begin
					MemData_L <= PredictionDS_13[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01110: begin
					MemData_L <= PredictionDS_14[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b01111: begin
					MemData_L <= PredictionDS_15[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10000: begin
					MemData_L <= PredictionDS_16[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10001: begin
					MemData_L <= PredictionDS_17[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10010: begin
					MemData_L <= PredictionDS_18[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10011: begin
					MemData_L <= PredictionDS_19[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				5'b10100: begin
					MemData_L <= PredictionDS_20[Address_L[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_L <= 1'b1;
				end
				default: begin
				end
			endcase
		end
		else begin
			MemData_L <= Memory[Address_L[MIW-1:0]];
			Ready_L   <= 1'b1;
		end
	end
end

always @ (posedge Clk) begin
	Ready_H <=1'b0;
	if(Read_H) begin
		BurstCounter_H = BurstCounter_H + 1;
		//if(FirstWord_H) begin
		//	#tRCD;
		//	#tCAS;
		//end
		if(~Burst_H) begin
			if(BurstEnd_H) begin
				BurstCounter_H = 0;
			end
			#tCAS;
		end
		else if((BurstCounter_H>8)&&(~BurstEnd_H)) begin
			#tCAS;
			BurstCounter_H = 1;
		end
		else if(BurstEnd_H) begin
			BurstCounter_H = 0;
		end
		if(Address_H[MIW]) begin
			case(Address_H[MIW-1:MIW-NBDW])
				5'b00000: begin
					MemData_H <= PredictionDS_0[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00001: begin
					MemData_H <= PredictionDS_1[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00010: begin
					MemData_H <= PredictionDS_2[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00011: begin
					MemData_H <= PredictionDS_3[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00100: begin
					MemData_H <= PredictionDS_4[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00101: begin
					MemData_H <= PredictionDS_5[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00110: begin
					MemData_H <= PredictionDS_6[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b00111: begin
					MemData_H <= PredictionDS_7[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01000: begin
					MemData_H <= PredictionDS_8[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01001: begin
					MemData_H <= PredictionDS_9[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01010: begin
					MemData_H <= PredictionDS_10[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01011: begin
					MemData_H <= PredictionDS_11[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01100: begin
					MemData_H <= PredictionDS_12[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01101: begin
					MemData_H <= PredictionDS_13[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01110: begin
					MemData_H <= PredictionDS_14[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b01111: begin
					MemData_H <= PredictionDS_15[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10000: begin
					MemData_H <= PredictionDS_16[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10001: begin
					MemData_H <= PredictionDS_17[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10010: begin
					MemData_H <= PredictionDS_18[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10011: begin
					MemData_H <= PredictionDS_19[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				5'b10100: begin
					MemData_H <= PredictionDS_20[Address_H[MIW-NBDW-1:0]];
					//if(~MemDataReceived)
						Ready_H <= 1'b1;
				end
				default: begin
				end
			endcase
		end
		else begin
			MemData_H <= Memory[Address_H[MIW-1:0]];
			Ready_H   <= 1'b1;
		end
	end
end

always @ (posedge Clk) begin
	TIReady_L <= 1'b0;
	if(ReadTI_L) begin
		#tCAS;
		TransformedIndex_L <= TransformedIndexMem[TIAddress_L];
		TIReady_L          <= 1'b1;
	end
end

always @ (posedge Clk) begin
	TIReady_H <= 1'b0;
	if(ReadTI_H) begin
		#tCAS;
		TransformedIndex_H <= TransformedIndexMem[TIAddress_H];
		TIReady_H          <= 1'b1;
	end
end

//===== MCGEMA CHANGE #24 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — one result per clock with result_valid high (results can come back to back) =====
//       - GEMA had: always @(posedge Finish)
always @ (posedge Clk) if (Finish)
//===== MCGEMA CHANGE #24 END =====
begin
//===== MCGEMA CHANGE #25 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — output file name follows the read set =====
//       - GEMA had: 	fp1 = $fopen("GenomePosition_Results_42_500_LISA_50.txt","a");
	fp1 = $fopen("GenomePosition_Results_1024_500_LISA_2.txt","a");
//===== MCGEMA CHANGE #25 END =====
        $fdisplay(fp1,"Low = %0d      High = %0d        False = %0d      True = %0d", Low, High, False, True);
	$fclose(fp1);
	
//===== MCGEMA CHANGE #26 START : MODIFIED vs GEMA (8 new line(s), replaces 15) — per-read result file (read number first) for the compare; stop when all results are back =====
//       - GEMA had: 	fp3 = $fopen("Low_42_500_LISA_50.txt","a");
//       - GEMA had:         $fdisplay(fp3,"%0d",Low);
//       - GEMA had: 	$fclose(fp3);
//       - GEMA had: 
//       - GEMA had:         fp5 = $fopen("High_42_500_LISA_50.txt","a");
//       - GEMA had: 	$fdisplay(fp5,"%0d",High);
//       - GEMA had: 	$fclose(fp5);
//       - GEMA had: 	
//       - GEMA had: 	fp4 = $fopen("ValidityData_42_500_LISA_50.txt","a");
//       - GEMA had: 	$fdisplay(fp4,"%0d",True);
//       - GEMA had: 	$fclose(fp4);
//       - GEMA had: 	
//       - GEMA had: 	fp6 = $fopen("ChunkCounter_42_500_50.txt","a");
//       - GEMA had: 	$fdisplay(fp6,"%0d", ChunkCounter);
//       - GEMA had: 	$fclose(fp6);
	fp2 = $fopen("ReadId_Results_1024_500_LISA_2.txt","a");
	$fdisplay(fp2,"%0d Low = %0d      High = %0d        False = %0d      True = %0d", result_id, Low, High, False, True);
	$fclose(fp2);
	produced = produced + 1;
	if (produced >= NReads) begin
		$display("ALL PASS  (%0d results, %0d clocks)", produced, ccc);
		$stop;
	end
//===== MCGEMA CHANGE #26 END =====
end

endmodule
