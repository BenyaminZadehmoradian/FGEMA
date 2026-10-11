//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Prediction.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Prediction.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#22 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps


module Prediction
	#(parameter DW     = 42,
	  parameter NBNC   = 8,
	  parameter ADW    = 66,
	  parameter NBDW   = 5,
	  parameter MIW    = 24
	  )
	 (input                 Clk,
	  input                 Reset,
	  input                 InputDataReady,
	  input                 StartDataFetching,
	  input                 TIReady_L,
	  input                 TIReady_H,
	  input                 PDSDataReady_L,
	  input                 PDSDataReady_H,
	  input      [DW-1:0]   InputData,
	  input      [NBNC-1:0] NumOfRemainedChunks,
	  input      [MIW-1:0]  TIAddress_L,
	  input      [MIW-1:0]  TIAddress_H,
	  input      [MIW-1:0]  TransformedIndex_L,
	  input      [MIW-1:0]  TransformedIndex_H,
	  input      [ADW-1:0]  PredictionData_L,
	  input      [ADW-1:0]  PredictionData_H,
	  output     [MIW-1:0]  TransformedIndexCnt_L,
	  output     [MIW-1:0]  TransformedIndexCnt_H,
	  output     [MIW-1:0]  TIAddressReg_L,
	  output     [MIW-1:0]  TIAddressReg_H,
	  output                ReadTI_L,
	  output                ReadTI_H,
	  output                ReadP_L,
	  output                ReadP_H,
	  output                Burst_L,
	  output                Burst_H,
	  output                FirstWord_L,
	  output                FirstWord_H,
	  output                BurstEnd_L,
	  output                BurstEnd_H,
	  output     [MIW-1:0]  OutLow,
	  output     [MIW-1:0]  OutHigh,
	  output reg            InputDataReceived,
	  output                MemDataReceived_L,
	  output                MemDataReceived_H,
	  output reg            LoadOut,
	  output reg            PredictionDone,
	  output reg            True,
	  output reg            False,
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (3 new line(s), replaces 1) — stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 	  output reg            Finish
	  output reg            Finish,
	  output reg            Switch_end,
	  output reg Req_p
//===== MCGEMA CHANGE #2 END =====
	 );


reg  [3:0]     P_State;
reg  [3:0]     N_State;
reg            TrueReg_L;
reg            TrueReg_H;
reg            FalseReg_L;
reg            FalseReg_H;
reg            InputDataReady_L;
reg            InputDataReady_H;
reg            LoadL;
reg            LoadH;
reg            LoadTF_L;
reg            LoadTF_H;
reg  [MIW-1:0] Low;
reg  [MIW-1:0] High;
wire [MIW-1:0] OutPosition_L;
wire [MIW-1:0] OutPosition_H;
wire           InputDataReceived_L;
wire           InputDataReceived_H;
wire           PredictionDone_L;
wire           PredictionDone_H;
wire           ReadyToFetch_L;
wire           ReadyToFetch_H;
wire           True_L;
wire           True_H;
wire           False_L;
wire           False_H;
wire           Finish_L;
wire           Finish_H;
wire           EB;

assign EB = (High < Low) ? 1'b0 : 1'b1;

assign OutLow  = TrueReg_L ? Low  : High;
assign OutHigh = TrueReg_H ? High : Low;

PredictionBlock
	#(.DW   (DW),
	  .NBNC (NBNC),
	  .ADW  (ADW),
	  .NBDW (NBDW),
	  .MIW  (MIW))
	PredictionBlock_L
	 (.Clk                 (Clk),
	  .Reset               (Reset),
	  .InputDataReady      (InputDataReady_L),
	  .StartDataFetching   (StartDataFetching),
	  .TIReady             (TIReady_L),
	  .PDSDataReady        (PDSDataReady_L),
	  .InputData           (InputData),
	  .TIAddress           (TIAddress_L),
	  .NumOfRemainedChunks (NumOfRemainedChunks),
	  .TransformedIndex    (TransformedIndex_L),
	  .PredictionData      (PredictionData_L),
	  .TransformedIndexCnt (TransformedIndexCnt_L),
	  .TIAddressReg        (TIAddressReg_L),
	  .OutPosition         (OutPosition_L),
	  .ReadTI              (ReadTI_L),
	  .ReadP               (ReadP_L),
	  .Burst               (Burst_L),
	  .BurstEnd            (BurstEnd_L),
	  .InputDataReceived   (InputDataReceived_L),
	  .MemDataReceived     (MemDataReceived_L),
	  .PredictionDone      (PredictionDone_L),
	  .ReadyToFetch        (ReadyToFetch_L),
	  .True                (True_L),
	  .False               (False_L),
	  .Finish              (Finish_L)
	 );



PredictionBlock
	#(.DW   (DW),
	  .NBNC (NBNC),
	  .ADW  (ADW),
	  .NBDW (NBDW),
	  .MIW  (MIW))
	PredictionBlock_H
	 (.Clk                 (Clk),
	  .Reset               (Reset),
	  .InputDataReady      (InputDataReady_H),
	  .StartDataFetching   (StartDataFetching),
	  .TIReady             (TIReady_H),
	  .PDSDataReady        (PDSDataReady_H),
	  .InputData           (InputData),
	  .TIAddress           (TIAddress_H),
	  .NumOfRemainedChunks (NumOfRemainedChunks),
	  .TransformedIndex    (TransformedIndex_H),
	  .PredictionData      (PredictionData_H),
	  .TransformedIndexCnt (TransformedIndexCnt_H),
	  .TIAddressReg        (TIAddressReg_H),
	  .OutPosition         (OutPosition_H),
	  .ReadTI              (ReadTI_H),
	  .ReadP               (ReadP_H),
	  .Burst               (Burst_H),
	  .BurstEnd            (BurstEnd_H),
	  .InputDataReceived   (InputDataReceived_H),
	  .MemDataReceived     (MemDataReceived_H),
	  .PredictionDone      (PredictionDone_H),
	  .ReadyToFetch        (ReadyToFetch_H),
	  .True                (True_H),
	  .False               (False_H),
	  .Finish              (Finish_H)
	 );

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TrueReg_L <= 1'b0;
else if(StartDataFetching)
	TrueReg_L <= 1'b0;
else if(LoadTF_L)
	TrueReg_L <= True_L;
else
	TrueReg_L <= TrueReg_L;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	FalseReg_L <= 1'b0;
else if(StartDataFetching)
	FalseReg_L <= 1'b0;
else if(LoadTF_L)
	FalseReg_L <= False_L;
else
	FalseReg_L <= FalseReg_L;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TrueReg_H <= 1'b0;
else if(StartDataFetching)
	TrueReg_H <= 1'b0;
else if(LoadTF_H)
	TrueReg_H <= True_H;
else
	TrueReg_H <= TrueReg_H;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	FalseReg_H <= 1'b0;
else if(StartDataFetching)
	FalseReg_H <= 1'b0;
else if(LoadTF_H)
	FalseReg_H <= False_H;
else
	FalseReg_H <= FalseReg_H;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Low <= {MIW{1'b0}};
else if(LoadL)
	Low <= OutPosition_L;
else
	Low <= Low;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	High <= {MIW{1'b0}};
else if(LoadH)
	High <= OutPosition_H;
else
	High <= High;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end

always @ (P_State,StartDataFetching,InputDataReady,InputDataReceived_L,InputDataReceived_H,PredictionDone_L,PredictionDone_H,ReadyToFetch_L,ReadyToFetch_H,EB,FalseReg_H,FalseReg_L,TrueReg_H,TrueReg_L) begin

//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 	{InputDataReceived, PredictionDone, LoadOut, True, False, Finish, LoadL, LoadH, InputDataReady_L, InputDataReady_H, LoadTF_L, LoadTF_H} <= {12{1'b0}};
	{InputDataReceived, PredictionDone, LoadOut, True, False, Finish, LoadL, LoadH, InputDataReady_L, InputDataReady_H, LoadTF_L, LoadTF_H, Switch_end, Req_p} <= {14{1'b0}};
//===== MCGEMA CHANGE #3 END =====
	
	case(P_State)
		4'b0000: begin
			if(StartDataFetching) begin
				N_State <= 4'b0100;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			if(InputDataReceived_L&InputDataReceived_H) begin
				if(PredictionDone_L&PredictionDone_H) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1100;
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (1 new line(s), replaces 2) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
//       - GEMA had: 				end
//       - GEMA had: 				else if(PredictionDone_L&(~PredictionDone_H)) begin
				end else if(PredictionDone_L&(~PredictionDone_H)) begin
//===== MCGEMA CHANGE #4 END =====
					LoadL             <= 1'b1;
					LoadTF_L          <= 1'b1;
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1010;
//===== MCGEMA CHANGE #5 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 				end
//       - GEMA had: 				else if((~PredictionDone_L)&PredictionDone_H) begin
					Req_p <= 1'b1;
				end else if((~PredictionDone_L)&PredictionDone_H) begin
//===== MCGEMA CHANGE #5 END =====
					LoadH             <= 1'b1;
					LoadTF_H          <= 1'b1;
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1000;
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 				end
//       - GEMA had: 				else begin
					Req_p <= 1'b1;
				end else begin
//===== MCGEMA CHANGE #6 END =====
					InputDataReceived <= 1'b1;
					N_State           <= 4'b0010;
//===== MCGEMA CHANGE #7 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
					Req_p <= 1'b1;
//===== MCGEMA CHANGE #7 END =====
				end
			end
			else if(InputDataReceived_L&(~InputDataReceived_H)) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1001;
				end
				else
					N_State <= 4'b0011;
			end
			else if((~InputDataReceived_L)&InputDataReceived_H) begin
				if(PredictionDone_H) begin
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b0111;
				end
				else
					N_State <= 4'b0011;
			end
			else
				N_State <= 4'b0001;
		end
		4'b0010: begin
			if(InputDataReady) begin
				InputDataReady_L <= 1'b1;
				InputDataReady_H <= 1'b1;
				N_State          <= 4'b0001;
			end
			else
				N_State <= 4'b0010;
		end
		4'b0011: begin
			if(InputDataReceived_L^InputDataReceived_H) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1010;
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 				end
//       - GEMA had: 				else if(PredictionDone_H) begin
					//Req_p <= 1'b1;
				end else if(PredictionDone_H) begin
//===== MCGEMA CHANGE #8 END =====
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1000;
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 				end
//       - GEMA had: 				else begin
					//Req_p <= 1'b1;
				end else begin
//===== MCGEMA CHANGE #9 END =====
					N_State <= 4'b0010;
//===== MCGEMA CHANGE #10 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
					//Req_p <= 1'b1;
//===== MCGEMA CHANGE #10 END =====
				end
			InputDataReceived <= 1'b1;
//===== MCGEMA CHANGE #11 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
			Req_p <= 1'b1;
//===== MCGEMA CHANGE #11 END =====
			end
			else
				N_State <= 4'b0011;
		end
		4'b0100: begin
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
//       - GEMA had: 			if(ReadyToFetch_L&ReadyToFetch_H)
			if(ReadyToFetch_L&ReadyToFetch_H) begin
//===== MCGEMA CHANGE #12 END =====
				N_State <= 4'b0010;
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 			else if(ReadyToFetch_L^ReadyToFetch_H)
				//Req_p <= 1'b1;
			end else if(ReadyToFetch_L^ReadyToFetch_H) begin
//===== MCGEMA CHANGE #13 END =====
				N_State <= 4'b0101;
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
//       - GEMA had: 			else
			end else begin
//===== MCGEMA CHANGE #14 END =====
				N_State <= 4'b0100;
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (1 line(s)) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
			end
//===== MCGEMA CHANGE #15 END =====
		end
		4'b0101: begin
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
//       - GEMA had: 			if(ReadyToFetch_L^ReadyToFetch_H)
			if(ReadyToFetch_L^ReadyToFetch_H) begin
//===== MCGEMA CHANGE #16 END =====
				N_State <= 4'b0010;
//===== MCGEMA CHANGE #17 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 			else
				//Req_p <= 1'b1;
			end else begin
//===== MCGEMA CHANGE #17 END =====
				N_State <= 4'b0101;
//===== MCGEMA CHANGE #18 START : ADDED vs GEMA (1 line(s)) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
			end
//===== MCGEMA CHANGE #18 END =====
		end
		4'b0111: begin
			if(InputDataReceived_L) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1100;
				end
				else begin
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1000;
//===== MCGEMA CHANGE #19 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
					Req_p <= 1'b1;
//===== MCGEMA CHANGE #19 END =====
				end
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			if(InputDataReady) begin
				InputDataReady_L <= 1'b1;
				N_State          <= 4'b0111;
			end
			else
				N_State <= 4'b1000;
		end
		4'b1001: begin
			if(InputDataReceived_H) begin
				if(PredictionDone_H) begin
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1100;
				end
				else begin
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1010;
//===== MCGEMA CHANGE #20 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
					Req_p <= 1'b1;
//===== MCGEMA CHANGE #20 END =====
				end
			end
			else
				N_State <= 4'b1001;
		end
		4'b1010: begin
			if(InputDataReady) begin
				InputDataReady_H <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b1010;
		end
		4'b1100: begin
			LoadOut <= 1'b1;
			N_State <= 4'b1101;
		end
		4'b1101: begin
			if(FalseReg_L&FalseReg_H) begin
				False <= 1'b1;
			end
			else if((~EB)&TrueReg_L&TrueReg_H) begin
				False <= 1'b1;
			end
			else begin
				True <= 1'b1;
			end
//===== MCGEMA CHANGE #21 START : ADDED vs GEMA (2 line(s)) — stage-switch handshake (E-RMI <-> prefetching) =====
	
			Switch_end        <= 1'b1;
//===== MCGEMA CHANGE #21 END =====
			InputDataReceived <= 1'b1;
//===== MCGEMA CHANGE #22 START : ADDED vs GEMA (1 line(s)) — resource request raised toward the management layer (mc_top) =====
			Req_p <= 1'b1;
//===== MCGEMA CHANGE #22 END =====
			Finish            <= 1'b1;
			PredictionDone    <= 1'b1;
			N_State           <= 4'b0000;
		end
		default: begin
			N_State <= 4'b0000;
		end
	endcase

end

endmodule