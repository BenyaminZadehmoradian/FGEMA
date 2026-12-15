`timescale 1 ns / 1 ns
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (11 line(s)) — file header =====
// tb_fgema.v -- GEMA's reference testbench (hardware/rtl/LISA_TB.v, the one on GitHub,
// sha256 133fd4e1651c...) adapted to the FGEMA multicore top (MC_Top over unmodified
// GEMA cores). Rebased 2026-12-05 (study review_fgema_reftb) from the earlier tb_fgema.v,
// which was written on gema-singlecore/LISA_TB.v, a profiling copy of GEMA's testbench;
// the executable code is unchanged by the rebase.
// MC_Top options other than NC, FEEDW and POOL are set by the defaults in MC_Top.v.
// Every line outside the numbered change markers is a line of the reference, in its order
// (line endings normalized CRLF -> LF); comment-only reference lines that sat between
// lines an edit replaced follow that edit's marker. Every edit is inside a marker,
// numbered in file order; '- GEMA had:' lines quote the reference lines it replaced or
// removed. Target: L=1024 nt, 500 reads, 2% error. Default: NC=4, POOL=1, FEEDW=1.
//===== MCGEMA CHANGE #1 END =====


//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (7 new line(s), replaces 1) — new top name; NC, POOL and FEEDW as top-level parameters =====
//       - GEMA had: module LISA_TB;
module tb_fgema;

// FGEMA configuration. Override with fuse -generic_top K=V; the other MC_Top
// options (POOLANSCHK, POOLREG, POOLLOOKAHEAD, PIPE*) are MC_Top defaults.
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

localparam NReads     = 500;
integer    NR         = 500;
//localparam NReads     = 10000;
localparam KMer_Size  = 21;

//localparam RRNB       = 42;        // 21
//localparam NInvalid   = 0;
//localparam NoC        = 1;

//localparam RRNB       = 44;        // 22
//localparam NInvalid   = 20;
//localparam NoC        = 2;

//localparam RRNB       = 64;        //   32
//localparam NInvalid   = 10;
//localparam NoC        = 2;

//localparam RRNB       = 84;        //   42
//localparam NInvalid   = 0;
//localparam NoC        = 2;

//localparam RRNB       = 126;        //   63
//localparam NInvalid   = 0;
//localparam NoC        = 3;

//localparam RRNB       = 168;        //   84
//localparam NInvalid   = 0;
//localparam NoC        = 4;

//localparam RRNB       = 296;        // 148
//localparam NInvalid   = 20;
//localparam NoC        = 8;

//localparam RRNB       = 300;        //   150
//localparam NInvalid   = 18;
//localparam NoC        = 8;

//localparam RRNB       = 400;        //   200
//localparam NInvalid   = 10;
//localparam NoC        = 10;

//localparam RRNB       = 600;        //   300
//localparam NInvalid   = 15;
//localparam NoC        = 15;

//localparam RRNB       = 1000;        //   500
//localparam NInvalid   = 4;
//localparam NoC        = 24;

//localparam RRNB       = 42;        // 21
//localparam NInvalid   = 0;
//localparam NoC        = 1;

//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — read length 1024 nt =====
//       - GEMA had: localparam RRNB       = 1472;        // 736
//       - GEMA had: localparam NInvalid   = 20;
//       - GEMA had: localparam NoC        = 36;
localparam RRNB       = 2048;      // 1024 nt x 2 bits
localparam NInvalid   = 5;         // 49*21 - 1024 = 5 invalid nt in the first chunk
localparam NoC        = 49;        // ceil(1024/21) chunks per read
//===== MCGEMA CHANGE #3 END =====

//localparam RRNB       = 1512;        //   756
//localparam NInvalid   = 0;
//localparam NoC        = 36;

//localparam RRNB       = 2100;        //   1050
//localparam NInvalid   = 0;
//localparam NoC        = 50;

//localparam RRNB       = 2102;        //   1051
//localparam NInvalid   = 20;
//localparam NoC        = 51;

//localparam RRNB       = 2104;        //   1052
//localparam NInvalid   = 19;
//localparam NoC        = 51;

//localparam RRNB       = 2108;        //   1054
//localparam NInvalid   = 17;
//localparam NoC        = 51;

//localparam RRNB       = 2114;        //   1057
//localparam NInvalid   = 14;
//localparam NoC        = 51;

//localparam RRNB       = 2118;        //   1059
//localparam NInvalid   = 12;
//localparam NoC        = 51;

//localparam RRNB       = 2124;        //   1062
//localparam NInvalid   = 9;
//localparam NoC        = 51;

//localparam RRNB       = 2130;        //   1065
//localparam NInvalid   = 6;
//localparam NoC        = 51;

//localparam RRNB       = 2138;        //   1069
//localparam NInvalid   = 2;
//localparam NoC        = 51;

//localparam RRNB       = 2142;        //   1071
//localparam NInvalid   = 0;
//localparam NoC        = 51;

//localparam RRNB       = 1976;        //   988
//localparam NInvalid   = 20;
//localparam NoC        = 48;

//localparam RRNB       = 2000;        //   1000
//localparam NInvalid   = 8;
//localparam NoC        = 48;

//localparam RRNB       = 180;        //   90
//localparam NInvalid   = 15;
//localparam NoC        = 5;

//localparam RRNB       = 190;        //   95
//localparam NInvalid   = 10;
//localparam NoC        = 5;

//localparam RRNB       = 500;        //   250
//localparam NInvalid   = 2;
//localparam NoC        = 12;

//localparam RRNB       = 2048;        //   1024
//localparam NInvalid   = 5;
//localparam NoC        = 49;

//localparam RRNB       = 4096;        //   2048
//localparam NInvalid   = 10;
//localparam NoC        = 98;

//localparam RRNB       = 8192;        //   4096
//localparam NInvalid   = 20;
//localparam NoC        = 196;

//localparam RRNB       = 72;        //   36
//localparam NInvalid   = 6;
//localparam NoC        = 2;

//localparam RRNB       = 200;        //   100
//localparam NInvalid   = 5;
//localparam NoC        = 5;

//localparam RRNB       = 202;        //   101
//localparam NInvalid   = 4;
//localparam NoC        = 5;

//localparam RRNB       = 302;        //   151
//localparam NInvalid   = 17;
//localparam NoC        = 8;

//localparam RRNB       = 16422;        //   8211
//localparam NInvalid   = 0;
//localparam NoC        = 391;

//localparam RRNB       = 50;        //   25
//localparam NInvalid   = 17;
//localparam NoC        = 2;

//localparam RRNB       = 1478;        //   739
//localparam NInvalid   = 17;
//localparam NoC        = 36;

//localparam RRNB       = 8198;        //   4099
//localparam NInvalid   = 17;
//localparam NoC        = 196;

//localparam RRNB       = 324;        //   162
//localparam NInvalid   = 6;
//localparam NoC        = 8;

//localparam RRNB       = 1500;        //   750
//localparam NInvalid   = 6;
//localparam NoC        = 36;

//localparam RRNB       = 8220;        //   4110
//localparam NInvalid   = 6;
//localparam NoC        = 196;

//localparam RRNB       = 336;        //   168
//localparam NInvalid   = 0;
//localparam NoC        = 8;

//localparam RRNB       = 8232;        //   4116
//localparam NInvalid   = 0;
//localparam NoC        = 196;

//localparam RRNB       = 210;        //   105
//localparam NInvalid   = 0;
//localparam NoC        = 5;

reg             Clk;
reg             Reset;
//===== MCGEMA CHANGE #4 : REMOVED vs GEMA (1 line(s)) — MC_Top has no Start input; the management layer starts the cores =====
//       - GEMA had: reg             Start;
//===== MCGEMA CHANGE #4 END =====
reg             Ready_L;
reg             Ready_H;
//===== MCGEMA CHANGE #5 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — feed valid is combinational in the valid/ready feed =====
//       - GEMA had: reg             InputDataReady;
wire            InputDataReady;   // feed valid (MC_Top InputDataReady), driven by the feed below
//===== MCGEMA CHANGE #5 END =====
reg             TIReady_L;
reg             TIReady_H;
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (2 line(s)) — only used by GEMA's per-read memory-access log (removed) =====
//       - GEMA had: reg             MemoryAccess_L;
//       - GEMA had: reg             MemoryAccess_H;
//===== MCGEMA CHANGE #6 END =====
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
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — FEEDW chunks per transfer, driven by the feed below =====
//       - GEMA had: reg  [DW-1:0]   InputData;
wire [FEEDW*DW-1:0] InputData;    // feed data (MC_Top InputData): FEEDW chunks per transfer
//===== MCGEMA CHANGE #7 END =====
reg  [MIW-1:0]  N;
reg  [NBNR-1:0] NumOfReads;
reg  [NBNC-1:0] NumOfChunks;
reg  [NBDW-1:0] NInvalidBits;
reg  [ADW-1:0]  MemData_L;
reg  [ADW-1:0]  MemData_H;
reg  [MIW-1:0]  TransformedIndex_L;
reg  [MIW-1:0]  TransformedIndex_H;
//===== MCGEMA CHANGE #8 : REMOVED vs GEMA (2 line(s)) — GEMA's one-read feed registers; the FGEMA feed cuts chunks from Reads directly =====
//       - GEMA had: reg  [RRNB-1:0] Read_Reg;
//       - GEMA had: reg  [(KMer_Size-NInvalid)*2-1:0] TempReg;
//===== MCGEMA CHANGE #8 END =====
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
wire            Done;
//===== MCGEMA CHANGE #9 : REMOVED vs GEMA (1 line(s)) — per-core status of the single core; not used by the FGEMA test =====
//       - GEMA had: wire            Corrected;
//===== MCGEMA CHANGE #9 END =====

integer fp1, fp2, fp3, fp4, fp5, fp6, fp7, fp8, fp9, fp10, fp11, fp12, fp13, fp14, fp15, fp16, fp17;

integer i                = 0;
integer j                = 0;
//===== MCGEMA CHANGE #10 : REMOVED vs GEMA (13 line(s)) — chunk count and memory-cycle counters per read of the single core (GEMA profiling, removed) =====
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
//===== MCGEMA CHANGE #10 END =====
integer BurstCounter_L   = 0;
integer BurstCounter_H   = 0;
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (2 line(s)) — per-read cycle counter and start flag of GEMA's end block (replaced) =====
//       - GEMA had: integer counter          = 0;
//       - GEMA had: integer StartFlag        = 0;
//===== MCGEMA CHANGE #11 END =====

//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (50 new line(s), replaces 40) — MC_Top instead of LISA; its memory ports go to GEMA's memory models, its result stream to GEMA's result nets =====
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
//       - GEMA had: 	  .BurstEnd_L         (BurstEnd_L),
//       - GEMA had: 	  .BurstEnd_H         (BurstEnd_H),
//       - GEMA had: 	  .ReadTI_L           (ReadTI_L),
//       - GEMA had: 	  .ReadTI_H           (ReadTI_H),
//       - GEMA had: 	  .CorrectedChunk     (Corrected),
//       - GEMA had: 	  .Finish             (Finish),
//       - GEMA had: 	  .True               (True),
//       - GEMA had: 	  .False              (False),
//       - GEMA had: 	  .Done               (Done)
//       - GEMA had:     );
// FGEMA nets with no GEMA counterpart
reg             cfg_valid = 0;    // configuration handshake (NumOfChunks) before the first chunk
reg             cfg_done  = 0;
wire            cfg_ready;
wire [15:0]     result_id;        // which read a result answers
integer         produced  = 0;    // results received

MC_Top #(.NC(NC), .FEEDW(FEEDW), .POOL(POOL)) UUT
	 (.Clk                (Clk),
	  .Reset              (Reset),
	  .N                  (N),
	  .NumOfReads         (NumOfReads),
	  .NumOfChunks        (NumOfChunks),
	  .NInvalidBits       (NInvalidBits),
	  .CfgValid           (cfg_valid),
	  .CfgReady           (cfg_ready),
	  .InputDataReady     (InputDataReady),
	  .InputData          (InputData),
	  .InputDataReceived  (InputDataReceived),
	  .BufferEnded        ({NC{1'b0}}),
	  .ResultValid        (Finish),
	  .ResultReady        (1'b1),
	  .ResultId           (result_id),
	  .OutLow             (Low),
	  .OutHigh            (High),
	  .True               (True),
	  .False              (False),
	  .Done               (Done),
	  .ChunkCounter       (ChunkCounter),
	  .Address_L          (Address_L),
	  .Read_L             (Read_L),
	  .MemData_L          (MemData_L),
	  .Ready_L            (Ready_L),
	  .Address_H          (Address_H),
	  .Read_H             (Read_H),
	  .MemData_H          (MemData_H),
	  .Ready_H            (Ready_H),
	  .Burst_L            (Burst_L),
	  .Burst_H            (Burst_H),
	  .BurstEnd_L         (BurstEnd_L),
	  .BurstEnd_H         (BurstEnd_H),
	  .TIAddressReg_L     (TIAddress_L),
	  .ReadTI_L           (ReadTI_L),
	  .TransformedIndex_L (TransformedIndex_L),
	  .TIReady_L          (TIReady_L),
	  .TIAddressReg_H     (TIAddress_H),
	  .ReadTI_H           (ReadTI_H),
	  .TransformedIndex_H (TransformedIndex_H),
	  .TIReady_H          (TIReady_H)
    );
//===== MCGEMA CHANGE #12 END =====
	  //.FirstWord_L        (FirstWord_L),
	  //.FirstWord_H        (FirstWord_H),
	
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
	
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — input read set: L=1024, 500 reads, 2% error =====
//       - GEMA had: 	$readmemb("InexactReads_736_500_SRAM_2.txt", Reads);
    $readmemb("InexactReads_1024_500_SRAM_2.txt", Reads);
//===== MCGEMA CHANGE #13 END =====
	
	//$readmemb("InexactReads_21_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_21_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_21_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_21_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_21_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_21_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_22_500_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_25_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_25_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_32_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_32_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_32_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_32_500_SRAM_20_V2.txt", Reads);
	//$readmemb("InexactReads_32_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_32_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_36_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_36_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_42_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_42_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_42_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_42_500_SRAM_15_V2.txt", Reads);
	//$readmemb("InexactReads_42_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_42_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_63_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_63_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_63_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_63_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_63_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_63_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_84_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_84_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_84_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_84_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_84_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_84_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_100_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_100_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_100_500_SRAM_2_V2.txt", Reads);
	//$readmemb("InexactReads_100_500_SRAM_50_V2.txt", Reads);
	
	//$readmemb("InexactReads_101_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_101_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_101_1M_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_105_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_105_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_101_500_SRAM_2_V2.txt", Reads);
	//$readmemb("InexactReads_101_500_SRAM_50_V2.txt", Reads);
	
	//$readmemb("InexactReads_148_500_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_150_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_150_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_150_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_150_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_150_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_150_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_151_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_151_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_162_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_162_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_168_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_168_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_200_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_200_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_200_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_200_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_200_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_200_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_300_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_300_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_300_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_300_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_300_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_300_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_500_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_500_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_500_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_500_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_500_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_500_500_SRAM_50.txt", Reads);
	
	
	//$readmemb("InexactReads_739_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_739_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_750_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_750_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_750_500_SRAM_2_V2.txt", Reads);
	//$readmemb("InexactReads_750_500_SRAM_50_V2.txt", Reads);
	
	//$readmemb("InexactReads_756_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_756_500_SRAM_2_V2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_5_V2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_10_V2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_15_V2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_20_V2.txt", Reads);
	//$readmemb("InexactReads_756_500_SRAM_50_V2.txt", Reads);
	
	//$readmemb("InexactReads_1050_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1050_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1050_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1050_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1050_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1050_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1051_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1051_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1051_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1051_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1051_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1051_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1052_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1052_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1052_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1052_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1052_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1052_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1054_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1054_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1054_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1054_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1054_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1054_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1054_500_V2_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_1057_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1057_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1057_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1057_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1057_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1057_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1059_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1059_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1059_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1059_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1059_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1059_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1062_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1062_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1062_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1062_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1062_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1062_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1065_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1065_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1065_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1065_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1065_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1065_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1065_500_V2_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_1069_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1069_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1069_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1069_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1069_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1069_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1069_500_V2_SRAM_2.txt", Reads);
	
	//$readmemb("InexactReads_1071_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1071_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1071_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1071_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1071_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1071_500_SRAM_50.txt", Reads);
	
	//$readmemb("Reads_988_10K_SRAM.txt", Reads);
	
	//$readmemb("Reads_1000_500_1_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_2_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_3_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_4_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_5_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_6_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_7_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_8_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_9_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_10_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_11_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_12_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_13_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_14_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_15_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_16_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_17_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_18_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_19_SRAM.txt", Reads);
	//$readmemb("Reads_1000_500_20_SRAM.txt", Reads);
	
	//$readmemb("InexactReads_90_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_90_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_90_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_90_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_90_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_90_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_95_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_95_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_95_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_95_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_95_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_95_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_250_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_250_500_SRAM_5_V2.txt", Reads);
	//$readmemb("InexactReads_250_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_250_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_250_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_250_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_1024_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_1024_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_1024_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_1024_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_1024_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_1024_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_2048_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_2048_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_2048_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_2048_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_2048_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_2048_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_4096_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_4096_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_4096_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_4096_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_4096_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_4096_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_4099_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_4099_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_4110_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_4110_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_4116_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_4116_500_SRAM_5.txt", Reads);
	//$readmemb("InexactReads_4116_500_SRAM_10.txt", Reads);
	//$readmemb("InexactReads_4116_500_SRAM_15.txt", Reads);
	//$readmemb("InexactReads_4116_500_SRAM_20.txt", Reads);
	//$readmemb("InexactReads_4116_500_SRAM_50.txt", Reads);
	
	//$readmemb("InexactReads_8211_500_SRAM_2.txt", Reads);
	//$readmemb("InexactReads_8211_500_SRAM_50.txt", Reads);
	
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
	
	//fp16 = $fopen("MemoryAccess_L_21_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_22_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_25_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_32_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_36_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_42_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_84_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_90_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_95_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_100_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_100_500_LISA_50_V2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_101_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_101_1M_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_101_500_LISA_2_V2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_105_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_148_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_151_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_162_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_168_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_200_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_250_500_LISA_5_V2.txt","a");
//===== MCGEMA CHANGE #14 : REMOVED vs GEMA (2 line(s)) — files of GEMA's per-read memory-access log (removed) =====
//       - GEMA had: 	fp16 = $fopen("MemoryAccess_L_736_500_LISA_2.txt","a");
//       - GEMA had: 	fp17 = $fopen("MemoryAccess_H_736_500_LISA_2.txt","a");
//===== MCGEMA CHANGE #14 END =====
	//fp16 = $fopen("MemoryAccess_L_739_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_750_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_750_500_LISA_2_V2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_756_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_756_500_LISA_2_V2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_1000_500_LISA_10.txt","a");
	//fp16 = $fopen("MemoryAccess_L_1024_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_1054_500_LISA_V2_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_1071_500_LISA_50.txt","a");
	//fp16 = $fopen("MemoryAccess_L_2048_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_4096_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_4099_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_4110_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_4116_500_LISA_2.txt","a");
	//fp16 = $fopen("MemoryAccess_L_8211_500_LISA_50.txt","a");
	
	//fp17 = $fopen("MemoryAccess_H_21_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_22_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_25_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_32_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_36_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_42_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_84_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_90_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_95_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_100_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_100_500_LISA_50_V2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_101_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_101_1M_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_101_500_LISA_2_V2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_105_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_148_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_151_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_162_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_168_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_200_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_250_500_LISA_5_V2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_739_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_750_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_750_500_LISA_2_V2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_756_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_756_500_LISA_2_V2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_1000_500_LISA_10.txt","a");
	//fp17 = $fopen("MemoryAccess_H_1024_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_1054_500_LISA_V2_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_1071_500_LISA_50.txt","a");
	//fp17 = $fopen("MemoryAccess_H_2048_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_4096_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_4099_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_4110_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_4116_500_LISA_2.txt","a");
	//fp17 = $fopen("MemoryAccess_H_8211_500_LISA_50.txt","a");
	
	
	N            = 24'b100110001001011001111111;
//===== MCGEMA CHANGE #15 START : MODIFIED vs GEMA (3 new line(s), replaces 3) — configuration for 500 reads of 1024 nt =====
//       - GEMA had: 	NumOfReads   = 32'b00000000000000000000000111110100;
//       - GEMA had: 	NumOfChunks  = 8'b00100100;       //   36
//       - GEMA had: 	NInvalidBits = 5'b10100;          //   20
    NumOfReads   = 32'b00000000000000000000000111110100;   // 500
    NumOfChunks  = 8'b00110001;       //  49
    NInvalidBits = 5'b00101;          //   5
//===== MCGEMA CHANGE #15 END =====
	//NumOfReads   = 32'b00000000000000000010011100010000;
	
	//NumOfChunks  = 8'b00000001;       //   1
	//NumOfChunks  = 8'b00000010;       //   2
	//NumOfChunks  = 8'b00000011;       //   3
	//NumOfChunks  = 8'b00000100;       //   4
	//NumOfChunks  = 8'b00000101;       //   5
	//NumOfChunks  = 8'b00001000;       //   8
	//NumOfChunks  = 8'b00001010;       //   10
	//NumOfChunks  = 8'b00001100;       //   12
	//NumOfChunks  = 8'b00001111;       //   15
	//NumOfChunks  = 8'b00011000;       //   24
	//NumOfChunks  = 8'b00110000;       //   48
	//NumOfChunks  = 8'b00110001;       //   49
	//NumOfChunks  = 8'b00110010;       //   50
	//NumOfChunks  = 8'b00110011;       //   51
	//NumOfChunks  = 8'b01100010;       //   98
	//NumOfChunks  = 8'b11000100;       //   196

	
	//NInvalidBits = 5'b00000;          //   0
	//NInvalidBits = 5'b00010;          //   2
	//NInvalidBits = 5'b00100;          //   4
	//NInvalidBits = 5'b00101;          //   5
	//NInvalidBits = 5'b00110;          //   6
	//NInvalidBits = 5'b01000;          //   8
	//NInvalidBits = 5'b01001;          //   9
	//NInvalidBits = 5'b01010;          //   10
	//NInvalidBits = 5'b01100;          //   12
	//NInvalidBits = 5'b01110;          //   14
	//NInvalidBits = 5'b01111;          //   15
	//NInvalidBits = 5'b10001;          //   17
	//NInvalidBits = 5'b10010;          //   18
	//NInvalidBits = 5'b10011;          //   19
	
	
//===== MCGEMA CHANGE #16 : REMOVED vs GEMA (7 line(s)) — Start pulse and GEMA end-block/profiling flags; MC_Top has no Start =====
//       - GEMA had: 	#(HalfPeriod*16);
//       - GEMA had: 	Start          = 1'b1;
//       - GEMA had: 	StartFlag      = 1;
//       - GEMA had: 	MemoryAccess_L = 0;
//       - GEMA had: 	MemoryAccess_H = 0;
//       - GEMA had: 	#(HalfPeriod*3);
//       - GEMA had: 	Start = 1'b0;
//===== MCGEMA CHANGE #16 END =====
end

//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (4 line(s)) — clock counter from time 0 for the ALL PASS report (gema-singlecore's testbench had it; the reference does not) =====
reg  [31:0] ccc = 0;
always @ (posedge Clk) begin
	ccc = ccc+1;
end
//===== MCGEMA CHANGE #17 END =====

//===== MCGEMA CHANGE #18 START : MODIFIED vs GEMA (24 new line(s), replaces 57) — GEMA's end block: stop on Done kept (MC_Top Done), per-read profiling files removed, stall watchdog added =====
//       - GEMA had: always @ (posedge Clk) begin
//       - GEMA had: if(StartFlag) begin
//       - GEMA had: 	if(~Done) begin
//       - GEMA had: 		if(Finish) begin
//       - GEMA had: 			fp2 = $fopen("ClockCycles_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp2,"%0d", counter);
//       - GEMA had: 			$fclose(fp2);
//       - GEMA had: 			counter = 0;
//       - GEMA had: 			fp7 = $fopen("NumOfProcessedChunks_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp7,"%0d", r);
//       - GEMA had: 			$fclose(fp7);
//       - GEMA had: 			fp8 = $fopen("MemCyclesCnt_L_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp8,"%0d", MemCyclesCnt_L);
//       - GEMA had: 			$fclose(fp8);
//       - GEMA had: 			MemCyclesCnt_L = 0;
//       - GEMA had: 			fp9 = $fopen("MemCyclesCnt_H_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp9,"%0d", MemCyclesCnt_H);
//       - GEMA had: 			$fclose(fp9);
//       - GEMA had: 			MemCyclesCnt_H = 0;
//       - GEMA had: 			fp10 = $fopen("CPOCyclesCnt_L_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp10,"%0d", CPOCyclesCnt_L);
//       - GEMA had: 			$fclose(fp10);
//       - GEMA had: 			CPOCyclesCnt_L = 0;
//       - GEMA had: 			fp11 = $fopen("CPOCyclesCnt_H_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp11,"%0d", CPOCyclesCnt_H);
//       - GEMA had: 			$fclose(fp11);
//       - GEMA had: 			CPOCyclesCnt_H = 0;
//       - GEMA had: 			fp12 = $fopen("IPBWTCyclesCnt_L_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp12,"%0d", IPBWTCyclesCnt_L);
//       - GEMA had: 			$fclose(fp12);
//       - GEMA had: 			IPBWTCyclesCnt_L = 0;
//       - GEMA had: 			fp13 = $fopen("IPBWTCyclesCnt_H_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp13,"%0d", IPBWTCyclesCnt_H);
//       - GEMA had: 			$fclose(fp13);
//       - GEMA had: 			IPBWTCyclesCnt_H = 0;
//       - GEMA had: 			fp14 = $fopen("TICyclesCnt_L_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp14,"%0d", TICyclesCnt_L);
//       - GEMA had: 			$fclose(fp14);
//       - GEMA had: 			TICyclesCnt_L = 0;
//       - GEMA had: 			fp15 = $fopen("TICyclesCnt_H_736_500_LISA_2.txt","a");
//       - GEMA had: 			$fdisplay(fp15,"%0d", TICyclesCnt_H);
//       - GEMA had: 			$fclose(fp15);
//       - GEMA had: 			TICyclesCnt_H = 0;
//       - GEMA had: 			$fdisplay(fp16,"0");
//       - GEMA had: 			$fdisplay(fp17,"0");
//       - GEMA had: 		end
//       - GEMA had: 		else begin
//       - GEMA had: 			counter = counter + 1;
//       - GEMA had: 		end
//       - GEMA had: 	end
//       - GEMA had: 	else begin
//       - GEMA had: 		$fclose(fp16);
//       - GEMA had: 		$fclose(fp17);
//       - GEMA had: 		$stop;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: end
// End of simulation as in GEMA: stop on Done (study review_fgema_done: MC_Top's Done,
// one clock after the NReads-th result was taken), printing ccc (clocks from time 0).
always @ (posedge Clk) begin
	if (Done) begin
		if (produced == NReads) $display("ALL PASS  (%0d results, %0d clocks)", produced, ccc);
		else                    $display("FAIL: Done after %0d of %0d results", produced, NReads);
		$stop;
	end
end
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
//===== MCGEMA CHANGE #18 END =====

			//fp2 = $fopen("ClockCycles_21_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_22_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_25_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_32_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_36_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_42_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_63_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_84_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_90_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_95_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_100_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_100_500_LISA_50_V2.txt","a");
			//fp2 = $fopen("ClockCycles_101_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_101_1M_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_101_500_LISA_2_V2.txt","a");
			//fp2 = $fopen("ClockCycles_105_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_148_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_150_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_151_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_162_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_168_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_200_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_250_500_LISA_5_V2.txt","a");
			//fp2 = $fopen("ClockCycles_300_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_500_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_739_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_750_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_750_500_LISA_2_V2.txt","a");
			//fp2 = $fopen("ClockCycles_756_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_756_500_LISA_2_V2.txt","a");
			//fp2 = $fopen("ClockCycles_988_10K_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_1_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_2_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_3_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_4_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_5_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_6_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_7_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_8_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_9_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_10_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_11_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_12_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_13_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_14_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_15_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_16_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_17_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_18_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_19_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1000_500_20_LISA.txt","a");
			//fp2 = $fopen("ClockCycles_1024_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_1050_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1051_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1052_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1054_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1054_500_LISA_V2_2.txt","a");
			//fp2 = $fopen("ClockCycles_1057_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1059_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1062_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1065_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1065_500_LISA_V2_2.txt","a");
			//fp2 = $fopen("ClockCycles_1069_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_1069_500_LISA_V2_2.txt","a");
			//fp2 = $fopen("ClockCycles_1071_500_LISA_50.txt","a");
			//fp2 = $fopen("ClockCycles_2048_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_4096_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_4099_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_4110_500_LISA_2.txt","a");
			//fp2 = $fopen("ClockCycles_4116_500_LISA_2.txt","a");
			
			//fp7 = $fopen("NumOfProcessedChunks_21_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_22_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_25_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_32_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_36_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_42_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_63_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_84_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_90_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_95_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_100_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_100_500_LISA_50_V2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_101_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_101_1M_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_101_500_LISA_2_V2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_105_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_148_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_150_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_151_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_162_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_168_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_200_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_250_500_LISA_5_V2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_300_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_500_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_739_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_750_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_750_500_LISA_2_V2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_756_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_756_500_LISA_2_V2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_988_10K_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_1_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_2_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_3_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_4_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_5_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_6_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_7_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_8_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_9_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_10_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_11_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_12_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_13_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_14_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_15_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_16_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_17_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_18_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_19_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1000_500_20_LISA.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1024_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1050_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1051_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1052_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1054_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1054_500_LISA_V2_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1057_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1059_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1062_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1065_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1065_500_LISA_V2_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1069_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1069_500_LISA_V2_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_1071_500_LISA_50.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_2048_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_4096_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_4099_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_4110_500_LISA_2.txt","a");
			//fp7 = $fopen("NumOfProcessedChunks_4116_500_LISA_2.txt","a");
			
			//fp8 = $fopen("MemCyclesCnt_L_21_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_22_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_25_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_32_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_36_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_42_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_84_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_90_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_95_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_100_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_100_500_LISA_50_V2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_101_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_101_1M_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_101_500_LISA_2_V2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_105_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_148_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_151_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_162_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_168_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_200_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_250_500_LISA_5_V2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_739_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_750_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_750_500_LISA_2_V2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_756_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_756_500_LISA_2_V2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_1000_500_LISA_10.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_1024_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_1054_500_LISA_V2_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_1071_500_LISA_50.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_2048_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_4096_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_4099_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_4110_500_LISA_2.txt","a");
			//fp8 = $fopen("MemCyclesCnt_L_4116_500_LISA_2.txt","a");
			
			//fp9 = $fopen("MemCyclesCnt_H_21_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_22_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_25_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_32_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_36_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_42_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_84_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_90_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_95_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_100_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_100_500_LISA_50_V2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_101_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_101_1M_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_101_500_LISA_2_V2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_105_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_148_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_151_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_162_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_168_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_200_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_250_500_LISA_5_V2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_739_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_750_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_750_500_LISA_2_V2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_756_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_756_500_LISA_2_V2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_1000_500_LISA_10.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_1024_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_1054_500_LISA_V2_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_1071_500_LISA_50.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_2048_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_4096_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_100_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_100_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_4099_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_4110_500_LISA_2.txt","a");
			//fp9 = $fopen("MemCyclesCnt_H_4116_500_LISA_2.txt","a");
			
			//fp10 = $fopen("CPOCyclesCnt_L_21_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_22_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_25_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_32_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_36_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_42_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_84_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_90_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_95_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_100_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_100_500_LISA_50_V2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_101_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_101_1M_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_101_500_LISA_2_V2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_105_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_148_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_151_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_162_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_168_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_200_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_250_500_LISA_5_V2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_739_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_750_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_750_500_LISA_2_V2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_756_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_756_500_LISA_2_V2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_1000_500_LISA_10.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_1024_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_1054_500_LISA_V2_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_1071_500_LISA_50.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_2048_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_4096_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_4099_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_4110_500_LISA_2.txt","a");
			//fp10 = $fopen("CPOCyclesCnt_L_4116_500_LISA_2.txt","a");
			
			//fp11 = $fopen("CPOCyclesCnt_H_21_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_22_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_25_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_32_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_36_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_42_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_84_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_90_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_95_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_100_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_100_500_LISA_50_V2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_101_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_101_1M_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_101_500_LISA_2_V2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_105_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_148_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_151_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_162_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_168_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_200_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_250_500_LISA_5_V2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_739_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_750_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_750_500_LISA_2_V2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_756_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_756_500_LISA_2_V2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_1000_500_LISA_10.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_1024_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_1054_500_LISA_V2_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_1071_500_LISA_50.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_2048_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_4096_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_4099_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_4110_500_LISA_2.txt","a");
			//fp11 = $fopen("CPOCyclesCnt_H_4116_500_LISA_2.txt","a");
			
			//fp12 = $fopen("IPBWTCyclesCnt_L_21_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_22_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_25_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_32_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_36_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_42_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_84_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_90_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_95_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_100_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_100_500_LISA_50_V2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_101_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_101_1M_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_101_500_LISA_2_V2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_105_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_148_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_151_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_162_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_168_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_200_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_250_500_LISA_5_V2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_739_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_750_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_750_500_LISA_2_V2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_756_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_756_500_LISA_2_V2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_1000_500_LISA_10.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_1024_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_1054_500_LISA_V2_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_1071_500_LISA_50.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_2048_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_4096_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_4099_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_4110_500_LISA_2.txt","a");
			//fp12 = $fopen("IPBWTCyclesCnt_L_4116_500_LISA_2.txt","a");
			
			//fp13 = $fopen("IPBWTCyclesCnt_H_21_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_22_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_25_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_32_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_36_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_42_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_84_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_90_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_95_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_100_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_100_500_LISA_50_V2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_101_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_101_1M_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_101_500_LISA_2_V2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_105_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_148_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_151_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_162_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_168_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_200_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_250_500_LISA_5_V2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_739_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_750_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_750_500_LISA_2_V2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_756_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_756_500_LISA_2_V2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_1000_500_LISA_10.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_1024_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_1054_500_LISA_V2_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_1071_500_LISA_50.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_2048_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_4096_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_4099_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_4110_500_LISA_2.txt","a");
			//fp13 = $fopen("IPBWTCyclesCnt_H_4116_500_LISA_2.txt","a");
			
			//fp14 = $fopen("TICyclesCnt_L_21_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_22_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_25_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_32_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_36_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_42_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_84_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_90_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_95_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_100_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_100_500_LISA_50_V2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_101_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_101_1M_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_101_500_LISA_2_V2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_105_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_148_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_151_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_162_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_168_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_200_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_250_500_LISA_5_V2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_739_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_750_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_750_500_LISA_2_V2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_756_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_756_500_LISA_2_V2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_1000_500_LISA_10.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_1024_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_1054_500_LISA_V2_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_1071_500_LISA_50.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_2048_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_4096_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_4099_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_4110_500_LISA_2.txt","a");
			//fp14 = $fopen("TICyclesCnt_L_4116_500_LISA_2.txt","a");
			
			//fp15 = $fopen("TICyclesCnt_H_21_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_22_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_25_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_32_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_36_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_42_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_84_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_90_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_95_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_100_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_100_500_LISA_50_V2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_101_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_101_1M_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_101_500_LISA_2_V2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_105_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_148_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_151_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_162_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_168_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_200_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_250_500_LISA_5_V2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_739_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_750_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_750_500_LISA_2_V2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_756_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_756_500_LISA_2_V2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_1000_500_LISA_10.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_1024_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_1054_500_LISA_V2_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_1071_500_LISA_50.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_2048_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_4096_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_4099_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_4110_500_LISA_2.txt","a");
			//fp15 = $fopen("TICyclesCnt_H_4116_500_LISA_2.txt","a");
			



//===== MCGEMA CHANGE #19 START : MODIFIED vs GEMA (43 new line(s), replaces 55) — read feed: valid/ready handshake to MC_Top instead of GEMA's Finish/InputDataReceived feed =====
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
//       - GEMA had: 		InputData      <= Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2 -: KMer_Size*2];
//       - GEMA had: 		InputDataReady <= 1'b1;
//       - GEMA had: 		r = j;
//       - GEMA had: 		j = j + 1;
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: end
// FGEMA read feed (valid/ready to MC_Top). MC_Top chooses the core buffer; the feed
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
			cfg_valid <= 1'b1;            // held until MC_Top takes it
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
//===== MCGEMA CHANGE #19 END =====


		//InputData = Read_Reg[j*KMer_Size*2-1+(KMer_Size-NInvalid)*2:(j-1)*KMer_Size*2+(KMer_Size-NInvalid)*2];



always 
begin
    Clk = 1'b1; 
    #HalfPeriod;

    Clk = 1'b0;
    #HalfPeriod;
end


//===== MCGEMA CHANGE #20 : REMOVED vs GEMA (112 line(s)) — GEMA's per-read memory profiling (cycle counters, MemoryAccess log); reported at the one core's Finish, which MC_Top does not have =====
//       - GEMA had: always @ (MemoryAccess_L) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp16,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
//       - GEMA had: always @ (MemoryAccess_H) begin
//       - GEMA had: 	if(counter!=0) begin
//       - GEMA had: 		$fdisplay(fp17,"%0d", counter);
//       - GEMA had: 	end
//       - GEMA had: end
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
//===== MCGEMA CHANGE #20 END =====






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


//===== MCGEMA CHANGE #21 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — one result per clock with result_valid high (results can come back to back) =====
//       - GEMA had: always @(posedge Finish)
always @ (posedge Clk) if (Finish)
//===== MCGEMA CHANGE #21 END =====
begin
	//fp1 = $fopen("GenomePosition_Results_21_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_22_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_25_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_32_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_36_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_42_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_63_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_84_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_90_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_95_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_100_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_100_500_LISA_50_V2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_101_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_101_1M_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_100_500_LISA_2_V2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_105_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_148_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_150_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_151_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_162_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_168_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_200_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_250_500_LISA_5_V2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_300_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_500_500_LISA_50.txt","a");
//===== MCGEMA CHANGE #22 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — output file name follows the read set =====
//       - GEMA had: 	fp1 = $fopen("GenomePosition_Results_736_500_LISA_2.txt","a");
	fp1 = $fopen("GenomePosition_Results_1024_500_LISA_2.txt","a");
//===== MCGEMA CHANGE #22 END =====
	//fp1 = $fopen("GenomePosition_Results_739_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_750_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_750_500_LISA_2_V2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_756_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_756_500_LISA_2_V2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_988_10K_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_1_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_2_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_3_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_4_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_5_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_6_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_7_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_8_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_9_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_10_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_11_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_12_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_13_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_14_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_15_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_16_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_17_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_18_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_19_LISA.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1024_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1050_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1051_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1052_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1054_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1054_500_LISA_V2_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1057_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1059_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1062_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1065_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1065_500_LISA_V2_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1069_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1069_500_LISA_V2_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1071_500_LISA_50.txt","a");
	//fp1 = $fopen("GenomePosition_Results_2048_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_4096_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_4099_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_4110_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_4116_500_LISA_2.txt","a");
	//fp1 = $fopen("GenomePosition_Results_1000_500_20_LISA.txt","a");
	$fdisplay(fp1,"Low = %0d      High = %0d        False = %0d      True = %0d", Low, High, False, True);
	$fclose(fp1);
	//fp3 = $fopen("Low_21_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_22_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_25_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_32_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_36_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_42_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_63_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_84_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_90_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_95_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_100_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_100_500_LISA_50_V2.txt","a");
	//fp3 = $fopen("Low_101_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_101_1M_LISA_2.txt","a");
	//fp3 = $fopen("Low_101_500_LISA_2_V2.txt","a");
	//fp3 = $fopen("Low_105_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_148_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_150_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_151_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_162_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_168_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_200_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_250_500_LISA_5_V2.txt","a");
	//fp3 = $fopen("Low_300_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_500_500_LISA_50.txt","a");
//===== MCGEMA CHANGE #23 START : MODIFIED vs GEMA (4 new line(s), replaces 12) — per-read result file (read number first) for the compare; results are counted, the run stops on Done (#21) =====
//       - GEMA had: 	fp3 = $fopen("Low_736_500_LISA_2.txt","a");
//       - GEMA had: 	$fdisplay(fp3,"%0d",Low);
//       - GEMA had: 	$fclose(fp3);
//       - GEMA had: 	fp5 = $fopen("High_736_500_LISA_2.txt","a");
//       - GEMA had: 	$fdisplay(fp5,"%0d",High);
//       - GEMA had: 	$fclose(fp5);
//       - GEMA had: 	fp4 = $fopen("ValidityData_736_500_LISA_2.txt","a");
//       - GEMA had: 	$fdisplay(fp4,"%0d",True);
//       - GEMA had: 	$fclose(fp4);
//       - GEMA had: 	fp6 = $fopen("ChunkCounter_736_500_2.txt","a");
//       - GEMA had: 	$fdisplay(fp6,"%0d", ChunkCounter);
//       - GEMA had: 	$fclose(fp6);
	fp2 = $fopen("ReadId_Results_1024_500_LISA_2.txt","a");
	$fdisplay(fp2,"%0d Low = %0d      High = %0d        False = %0d      True = %0d", result_id, Low, High, False, True);
	$fclose(fp2);
	produced = produced + 1;
//===== MCGEMA CHANGE #23 END =====
	//fp3 = $fopen("Low_739_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_750_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_750_500_LISA_2_V2.txt","a");
	//fp3 = $fopen("Low_756_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_756_500_LISA_2_V2.txt","a");
	//fp3 = $fopen("Low_988_10K_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_1_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_2_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_3_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_4_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_5_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_6_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_7_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_8_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_9_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_10_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_11_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_12_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_13_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_14_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_15_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_16_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_17_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_18_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_19_LISA.txt","a");
	//fp3 = $fopen("Low_1000_500_20_LISA.txt","a");
	//fp3 = $fopen("Low_1024_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_1050_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1051_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1052_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1054_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1054_500_LISA_V2_2.txt","a");
	//fp3 = $fopen("Low_1057_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1059_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1062_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1065_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1065_500_LISA_V2_2.txt","a");
	//fp3 = $fopen("Low_1069_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_1069_500_LISA_V2_2.txt","a");
	//fp3 = $fopen("Low_1071_500_LISA_50.txt","a");
	//fp3 = $fopen("Low_2048_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_4096_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_4099_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_4110_500_LISA_2.txt","a");
	//fp3 = $fopen("Low_4116_500_LISA_2.txt","a");
	//fp5 = $fopen("High_21_500_LISA_2.txt","a");
	//fp5 = $fopen("High_22_500_LISA_2.txt","a");
	//fp5 = $fopen("High_25_500_LISA_2.txt","a");
	//fp5 = $fopen("High_32_500_LISA_2.txt","a");
	//fp5 = $fopen("High_36_500_LISA_2.txt","a");
	//fp5 = $fopen("High_42_500_LISA_2.txt","a");
	//fp5 = $fopen("High_63_500_LISA_50.txt","a");
	//fp5 = $fopen("High_84_500_LISA_50.txt","a");
	//fp5 = $fopen("High_90_500_LISA_50.txt","a");
	//fp5 = $fopen("High_95_500_LISA_2.txt","a");
	//fp5 = $fopen("High_100_500_LISA_2.txt","a");
	//fp5 = $fopen("High_100_500_LISA_50_V2.txt","a");
	//fp5 = $fopen("High_101_500_LISA_2.txt","a");
	//fp5 = $fopen("High_101_1M_LISA_2.txt","a");
	//fp5 = $fopen("High_101_500_LISA_2_V2.txt","a");
	//fp5 = $fopen("High_105_500_LISA_50.txt","a");
	//fp5 = $fopen("High_148_500_LISA_2.txt","a");
	//fp5 = $fopen("High_150_500_LISA_50.txt","a");
	//fp5 = $fopen("High_151_500_LISA_2.txt","a");
	//fp5 = $fopen("High_162_500_LISA_2.txt","a");
	//fp5 = $fopen("High_168_500_LISA_2.txt","a");
	//fp5 = $fopen("High_200_500_LISA_50.txt","a");
	//fp5 = $fopen("High_250_500_LISA_5_V2.txt","a");
	//fp5 = $fopen("High_300_500_LISA_50.txt","a");
	//fp5 = $fopen("High_500_500_LISA_50.txt","a");
	//fp5 = $fopen("High_739_500_LISA_2.txt","a");
	//fp5 = $fopen("High_750_500_LISA_2.txt","a");
	//fp5 = $fopen("High_750_500_LISA_2_V2.txt","a");
	//fp5 = $fopen("High_756_500_LISA_50.txt","a");
	//fp5 = $fopen("High_756_500_LISA_2_V2.txt","a");
	//fp5 = $fopen("High_988_10K_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_1_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_2_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_3_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_4_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_5_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_6_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_7_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_8_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_9_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_10_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_11_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_12_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_13_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_14_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_15_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_16_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_17_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_18_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_19_LISA.txt","a");
	//fp5 = $fopen("High_1000_500_20_LISA.txt","a");
	//fp5 = $fopen("High_1024_500_LISA_2.txt","a");
	//fp5 = $fopen("High_1050_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1051_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1052_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1054_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1054_500_LISA_V2_2.txt","a");
	//fp5 = $fopen("High_1057_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1059_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1062_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1065_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1065_500_LISA_V2_2.txt","a");
	//fp5 = $fopen("High_1069_500_LISA_50.txt","a");
	//fp5 = $fopen("High_1069_500_LISA_V2_2.txt","a");
	//fp5 = $fopen("High_1071_500_LISA_50.txt","a");
	//fp5 = $fopen("High_2048_500_LISA_2.txt","a");
	//fp5 = $fopen("High_4096_500_LISA_2.txt","a");
	//fp5 = $fopen("High_4099_500_LISA_2.txt","a");
	//fp5 = $fopen("High_4110_500_LISA_2.txt","a");
	//fp5 = $fopen("High_4116_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_21_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_22_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_25_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_32_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_36_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_42_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_63_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_84_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_90_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_95_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_100_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_100_500_LISA_50_V2.txt","a");
	//fp4 = $fopen("ValidityData_101_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_101_1M_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_101_500_LISA_2_V2.txt","a");
	//fp4 = $fopen("ValidityData_105_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_148_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_150_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_151_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_162_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_168_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_200_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_250_500_LISA_5_V2.txt","a");
	//fp4 = $fopen("ValidityData_300_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_500_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_739_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_750_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_750_500_LISA_2_V2.txt","a");
	//fp4 = $fopen("ValidityData_756_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_756_500_LISA_2_V2.txt","a");
	//fp4 = $fopen("ValidityData_988_10K_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_1_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_2_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_3_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_4_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_5_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_6_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_7_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_8_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_9_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_10_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_11_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_12_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_13_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_14_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_15_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_16_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_17_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_18_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_19_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1000_500_20_LISA.txt","a");
	//fp4 = $fopen("ValidityData_1024_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_1050_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1051_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1052_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1054_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1054_500_LISA_V2_2.txt","a");
	//fp4 = $fopen("ValidityData_1057_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1059_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1062_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1065_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1065_500_LISA_V2_2.txt","a");
	//fp4 = $fopen("ValidityData_1069_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_1069_500_LISA_V2_2.txt","a");
	//fp4 = $fopen("ValidityData_1071_500_LISA_50.txt","a");
	//fp4 = $fopen("ValidityData_2048_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_4096_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_4099_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_4110_500_LISA_2.txt","a");
	//fp4 = $fopen("ValidityData_4116_500_LISA_2.txt","a");
	
	//fp6 = $fopen("ChunkCounter_21_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_22_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_25_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_32_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_36_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_42_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_63_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_84_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_90_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_95_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_100_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_100_500_50_V2.txt","a");
	//fp6 = $fopen("ChunkCounter_101_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_101_1M_2.txt","a");
	//fp6 = $fopen("ChunkCounter_101_500_2_V2.txt","a");
	//fp6 = $fopen("ChunkCounter_105_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_148_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_150_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_151_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_162_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_168_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_200_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_250_500_5_V2.txt","a");
	//fp6 = $fopen("ChunkCounter_300_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_500_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_739_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_750_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_750_500_2_V2.txt","a");
	//fp6 = $fopen("ChunkCounter_756_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_756_500_2_V2.txt","a");
	//fp6 = $fopen("ChunkCounter_988_10K.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_1.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_3.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_4.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_5.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_6.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_7.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_8.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_9.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_10.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_11.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_12.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_13.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_14.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_15.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_16.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_17.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_18.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_19.txt","a");
	//fp6 = $fopen("ChunkCounter_1000_500_20.txt","a");
	//fp6 = $fopen("ChunkCounter_1024_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_1050_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1051_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1052_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1054_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1054_500_V2_2.txt","a");
	//fp6 = $fopen("ChunkCounter_1057_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1059_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1062_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1065_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1065_500_V2_2.txt","a");
	//fp6 = $fopen("ChunkCounter_1069_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_1069_500_V2_2.txt","a");
	//fp6 = $fopen("ChunkCounter_1071_500_50.txt","a");
	//fp6 = $fopen("ChunkCounter_2048_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_4096_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_4099_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_4110_500_2.txt","a");
	//fp6 = $fopen("ChunkCounter_4116_500_2.txt","a");
end

endmodule
