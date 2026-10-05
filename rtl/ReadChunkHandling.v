//============================================================================
//  ReadChunkHandling.v  --  MCGEMA (multi-core)
//
//  Derived from the GEMA single-core source of the same name.
//  Differences vs GEMA: 8 change block(s), 21 line(s) added/modified, 5 removed.
//
//  Every edit below is delimited by  'MCGEMA CHANGE #n START'  and
//  'MCGEMA CHANGE #n END'  markers. Anything outside those markers is
//  unchanged GEMA code. Whitespace-only differences are not marked.
//============================================================================

`timescale 1ns / 1ps


module ReadChunkHandling
	#(parameter DW     = 42,
	  parameter NBDW   = 5,
	  parameter NBNC   = 8,
	  parameter NBNR   = 32,
	  parameter ADW    = 66,
	  parameter MIW    = 24
	  )
	  (input                 Clk,
	   input                 Reset,
	   input                 Start,
//===== MCGEMA CHANGE #1 START : ADDED in MCGEMA (1 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
	   input                 Interrupt_per,
//===== MCGEMA CHANGE #1 END =====
	   input                 InputDataReady,
	   input                 Corrected,
	   input                 MemoryRangeViolation,
	   input                 PredictionDone,
	   input      [MIW-1:0]  N,
	   input      [NBNR-1:0] NumOfReads,
	   input      [NBNC-1:0] NumOfChunks,
	   input      [NBDW-1:0] NInvalidBits,
	   input      [DW-1:0]   InputData,
	   input      [MIW-1:0]  Low,
	   input      [MIW-1:0]  High,
	   input      [DW-1:0]   CorrectedArrayData,
	   output     [NBNC-1:0] NumOfRemainedChunks,
	   output     [MIW-1:0]  TIAddress_L,
	   output     [MIW-1:0]  TIAddress_H,
	   output     [MIW-1:0]  OutLow,
	   output     [MIW-1:0]  OutHigh,
	   output reg [ADW-1:0]  InputData_L,
	   output reg [ADW-1:0]  InputData_H,
	   output     [NBNC-1:0] ChunkCounter,
	   output reg            LoadOut,
	   output reg            StartProcess,
	   output reg            StartDataFetching,
	   output reg            InputDataReceived,
	   output reg            PredictionState,
	   output reg            Finish,
	   output reg            True,
	   output reg            False,
	   output reg            Done,
	   output                ZeroInvalidNTs,
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       - GEMA had: output                HLDataSel
	   output                HLDataSel,
	   output reg Switch_start
//===== MCGEMA CHANGE #2 END =====
	   );

reg             Load;
reg             LoadLHAD;
reg             DecC;
reg             DecR;
reg             Inc;
reg             IncLH;
reg             NumSel;
reg             LoadD;
reg             LoadInfo;
reg             Init;
reg             AllValid;
reg  [3:0]      P_State;
reg  [3:0]      N_State;
reg  [DW-1:0]   InputDataReg;
reg  [MIW-1:0]  NReg;
reg  [NBDW-1:0] NInvalidBitsReg;
reg  [NBNC-1:0] NumOfChunksReg;
reg  [NBNR-1:0] NumOfReadsReg;
reg  [MIW-1:0]  LowReg;
reg  [MIW-1:0]  HighReg;
reg  [DW-1:0]   CorrectedADataReg;
reg  [NBNC-1:0] ChunkCounter_U;
reg  [NBNC-1:0] ChunkCounter_D;
reg  [DW-1:0]   MaskedInput_L;
reg  [DW-1:0]   MaskedInput_H;
wire [DW-1:0]   Data_L;
wire [DW-1:0]   Data_H;
wire [MIW-1:0]  NumSec_L;
wire [MIW-1:0]  NumSec_H;
wire [MIW-1:0]  Difference;
wire            Zero;
wire            ZeroReads;
wire            LastChunk;
wire            NotFound;
wire            UnequalData;
wire            RangeViolation;
wire            FirstChunk;
wire            EqualRange;
wire            OneDifference;

assign NumOfRemainedChunks   = ChunkCounter_D;
assign TIAddress_L           = LowReg;
assign TIAddress_H           = HighReg;
assign OutLow                = LowReg;
assign OutHigh               = HighReg;
assign ChunkCounter          = ChunkCounter_U;

assign EqualRange     = &(LowReg~^HighReg);
assign RangeViolation = (LowReg > HighReg) ? 1'b1 : 1'b0;
assign UnequalData    = &(MaskedInput_L~^(MaskedInput_L&CorrectedADataReg)) ? 1'b0 : 1'b1;
assign OneDifference  = (Difference == {{(MIW-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;

assign NotFound       = RangeViolation | UnequalData;
assign Zero           = ~(|(ChunkCounter_D));
assign LastChunk      = (ChunkCounter_D == {{(NBNC-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
assign ZeroReads      = ~(|(NumOfReadsReg));
assign FirstChunk     = (ChunkCounter_U == {{(NBNC-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
assign HLDataSel      = FirstChunk;// & (~AllValid);
assign ZeroInvalidNTs = ~(|(NInvalidBitsReg));

assign NumSec_L       = NumSel ? {MIW{1'b0}} : LowReg;
assign NumSec_H       = NumSel ? NReg        : HighReg;

assign Data_L         = FirstChunk ? MaskedInput_L : InputDataReg;
assign Data_H         = FirstChunk ? MaskedInput_H : InputDataReg;
assign Difference     = HighReg - LowReg;


always @ (InputDataReg, NInvalidBitsReg) begin

	MaskedInput_L <= {DW{1'b0}};
	MaskedInput_H <= {DW{1'b0}};
	AllValid      <= 1'b0;
	
	case(NInvalidBitsReg)
		5'b00000: begin
			MaskedInput_L <= InputDataReg;
			MaskedInput_H <= InputDataReg;
			AllValid      <= 1'b1;
		end
		5'b00001: begin
			MaskedInput_L <= {InputDataReg[DW-1:2],{2{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:2],{2{1'b1}}};
		end
		5'b00010: begin
			MaskedInput_L <= {InputDataReg[DW-1:4],{4{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:4],{4{1'b1}}};
		end
		5'b00011: begin
			MaskedInput_L <= {InputDataReg[DW-1:6],{6{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:6],{6{1'b1}}};
		end
		5'b00100: begin
			MaskedInput_L <= {InputDataReg[DW-1:8],{8{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:8],{8{1'b1}}};
		end
		5'b00101: begin
			MaskedInput_L <= {InputDataReg[DW-1:10],{10{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:10],{10{1'b1}}};
		end
		5'b00110: begin
			MaskedInput_L <= {InputDataReg[DW-1:12],{12{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:12],{12{1'b1}}};
		end
		5'b00111: begin
			MaskedInput_L <= {InputDataReg[DW-1:14],{14{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:14],{14{1'b1}}};
		end
		5'b01000: begin
			MaskedInput_L <= {InputDataReg[DW-1:16],{16{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:16],{16{1'b1}}};
		end
		5'b01001: begin
			MaskedInput_L <= {InputDataReg[DW-1:18],{18{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:18],{18{1'b1}}};
		end
		5'b01010: begin
			MaskedInput_L <= {InputDataReg[DW-1:20],{20{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:20],{20{1'b1}}};
		end
		5'b01011: begin
			MaskedInput_L <= {InputDataReg[DW-1:22],{22{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:22],{22{1'b1}}};
		end
		5'b01100: begin
			MaskedInput_L <= {InputDataReg[DW-1:24],{24{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:24],{24{1'b1}}};
		end
		5'b01101: begin
			MaskedInput_L <= {InputDataReg[DW-1:26],{26{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:26],{26{1'b1}}};
		end
		5'b01110: begin
			MaskedInput_L <= {InputDataReg[DW-1:28],{28{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:28],{28{1'b1}}};
		end
		5'b01111: begin
			MaskedInput_L <= {InputDataReg[DW-1:30],{30{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:30],{30{1'b1}}};
		end
		5'b10000: begin
			MaskedInput_L <= {InputDataReg[DW-1:32],{32{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:32],{32{1'b1}}};
		end
		5'b10001: begin
			MaskedInput_L <= {InputDataReg[DW-1:34],{34{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:34],{34{1'b1}}};
		end
		5'b10010: begin
			MaskedInput_L <= {InputDataReg[DW-1:36],{36{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:36],{36{1'b1}}};
		end
		5'b10011: begin
			MaskedInput_L <= {InputDataReg[DW-1:38],{38{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:38],{38{1'b1}}};
		end
		5'b10100: begin
			MaskedInput_L <= {InputDataReg[DW-1:40],{40{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:40],{40{1'b1}}};
		end
		default: begin
			MaskedInput_L <= InputDataReg;
			MaskedInput_H <= InputDataReg;
		end
	endcase
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputData_L <= {ADW{1'b0}};
else if(LoadD)
	InputData_L <= {Data_L,NumSec_L};
else
	InputData_L <= InputData_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputData_H <= {ADW{1'b0}};
else if(LoadD)
	InputData_H <= {Data_H,NumSec_H};
else
	InputData_H <= InputData_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputDataReg <= {DW{1'b0}};
else if(Load)
	InputDataReg <= InputData;
else
	InputDataReg <= InputDataReg;
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NReg <= {MIW{1'b0}};
else if(LoadInfo)
	NReg <= N;
else 
	NReg <= N;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfReadsReg <= {NBNR{1'b0}};
else if(LoadInfo)
	NumOfReadsReg <= NumOfReads;
else if(DecR)
	NumOfReadsReg <= NumOfReadsReg - {{(NBNR-1){1'b0}},{1'b1}};
else
	NumOfReadsReg <= NumOfReadsReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfChunksReg <= {NBNC{1'b0}};
else if(LoadInfo)
	NumOfChunksReg <= NumOfChunks;
else
	NumOfChunksReg <= NumOfChunks;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NInvalidBitsReg <= {NBDW{1'b0}};
else if(LoadInfo)
	NInvalidBitsReg <= NInvalidBits;
else
	NInvalidBitsReg <= NInvalidBitsReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ChunkCounter_U <= {NBNC{1'b0}};
else if(Init)
	ChunkCounter_U <= {{(NBNC-1){1'b0}},{1'b1}};
else if(Inc)
	ChunkCounter_U <= ChunkCounter_U + {{(NBNC-1){1'b0}},{1'b1}};
else
	ChunkCounter_U <= ChunkCounter_U;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ChunkCounter_D <= {NBNC{1'b0}};
else if(Init)
	ChunkCounter_D <= NumOfChunksReg;
else if(DecC)
	ChunkCounter_D <= ChunkCounter_D - {{(NBNC-1){1'b0}},{1'b1}};
else
	ChunkCounter_D <= ChunkCounter_D;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	LowReg <= {MIW{1'b0}};
else if(LoadLHAD)
	LowReg <= Low;
else
	LowReg <= LowReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	HighReg <= {MIW{1'b0}};
else if(LoadLHAD)
	HighReg <= High;
else
	HighReg <= HighReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CorrectedADataReg <= {DW{1'b0}};
else if(LoadLHAD)
	CorrectedADataReg <= CorrectedArrayData;
else
	CorrectedADataReg <= CorrectedADataReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end

//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
//       - GEMA had: always @ (P_State, Start, Corrected, MemoryRangeViolation, NotFound, Zero, ZeroReads, EqualR
always @ (P_State, Start, Corrected, MemoryRangeViolation, NotFound, Zero, ZeroReads, EqualRange, OneDifference, PredictionDone, InputDataReady, Interrupt_per) begin
//===== MCGEMA CHANGE #3 END =====

//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (1 new line(s), replaces 1) =====
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       - GEMA had: {StartProcess,Init,InputDataReceived,Finish,True,False,StartDataFetching,PredictionState,Don
	{StartProcess,Init,InputDataReceived,Finish,True,False,StartDataFetching,PredictionState,Done,Load,LoadLHAD,LoadD,LoadInfo,DecC,Inc,DecR,NumSel,LoadOut,Switch_start} <= {19{1'b0}};
//===== MCGEMA CHANGE #4 END =====

	case(P_State)
		4'b0000: begin
			if(Start) begin
				LoadInfo <= 1'b1;
				N_State  <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			if(ZeroReads) begin
				Done    <= 1'b1;
				N_State <= 4'b0000;
			end
			else begin
				if(InputDataReady) begin
					Load    <= 1'b1;
					Init    <= 1'b1;
					N_State <= 4'b0010;
				end
				else
					N_State <= 4'b0001;
			end
		end
		4'b0010: begin
			InputDataReceived <= 1'b1;
			NumSel            <= 1'b1;
			LoadD             <= 1'b1;
			N_State           <= 4'b0011;
		end
		4'b0011: begin
			if(Zero) begin
				LoadOut <= 1'b1;
				N_State <= 4'b1000;
			end
			else begin
				StartProcess <= 1'b1;
				N_State      <= 4'b0100;
			end
		end
		4'b0100: begin
			if(MemoryRangeViolation) begin
				False   <= 1'b1;
				Finish  <= 1'b1;
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else if(Corrected) begin
				LoadLHAD <= 1'b1;
				N_State  <= 4'b0101;
			end
			else
				N_State <= 4'b0100;
		end
		4'b0101: begin
			if(NotFound) begin
				False   <= 1'b1;
				Finish  <= 1'b1;
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else if((OneDifference|EqualRange)&(~LastChunk)) begin
//===== MCGEMA CHANGE #5 START : MODIFIED vs GEMA (3 new line(s), replaces 1) =====
//       note: stage-switch handshake (E-RMI <-> prefetching)
//       note: resource request raised toward the CoresController
//       - GEMA had: StartDataFetching <= 1'b1;
				//Req_p <= 1'b1;
				Switch_start      <= 1'b1;
				//StartDataFetching <= 1'b1;
//===== MCGEMA CHANGE #5 END =====
				PredictionState   <= 1'b1;
				Inc               <= 1'b1;
				DecC              <= 1'b1;
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (2 new line(s), replaces 1) =====
//       - GEMA had: N_State           <= 4'b0111;
				//N_State           <= 4'b0111;
				N_State           <= 4'b1001;
//===== MCGEMA CHANGE #6 END =====
			end
			else if(LastChunk) begin
				LoadOut <= 1'b1;
				Inc     <= 1'b1;
				DecC    <= 1'b1;
				N_State <= 4'b1000;
			end
			else begin
				if(InputDataReady) begin
					Inc     <= 1'b1;
					Load    <= 1'b1;
					N_State <= 4'b0110;
				end
				else
					N_State <= 4'b0101;
			end
		end
		4'b0110: begin
			InputDataReceived <= 1'b1;
			LoadD             <= 1'b1;
			DecC              <= 1'b1;
			N_State           <= 4'b0011;
		end
//===== MCGEMA CHANGE #7 START : ADDED in MCGEMA (10 line(s)) =====
//       note: stall input from CoresController: core waits here until the shared layer resource is granted
		///////////////////////////////////////
		4'b1001: begin
			if (Interrupt_per) begin
				N_State           <= 4'b1001;
			end else begin
				StartDataFetching <= 1'b1;
				N_State           <= 4'b0111;
			end
		end
		///////////////////////////////////////
//===== MCGEMA CHANGE #7 END =====
		4'b0111: begin
//===== MCGEMA CHANGE #8 START : ADDED in MCGEMA (1 line(s)) =====
			
//===== MCGEMA CHANGE #8 END =====
			PredictionState <= 1'b1;
			if (PredictionDone) begin
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			True    <= 1'b1;
			Finish  <= 1'b1;
			DecR    <= 1'b1;
			N_State <= 4'b0001;
		end
		default:
			N_State <= 4'b0000;
	
	endcase

end


endmodule