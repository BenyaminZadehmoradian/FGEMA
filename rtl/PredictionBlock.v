//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// PredictionBlock.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own PredictionBlock.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other change: the code is GEMA's.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
`timescale 1ns / 1ps


module PredictionBlock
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
	  input                 TIReady,
	  input                 PDSDataReady,
	  input      [DW-1:0]   InputData,
	  input      [MIW-1:0]  TIAddress,
	  input      [NBNC-1:0] NumOfRemainedChunks,
	  input      [MIW-1:0]  TransformedIndex,
	  input      [ADW-1:0]  PredictionData,
	  output reg [MIW-1:0]  TransformedIndexCnt,
	  output reg [MIW-1:0]  TIAddressReg,
	  output     [MIW-1:0]  OutPosition,
	  output reg            ReadTI,
	  output reg            ReadP,
	  output reg            Burst,
	  output reg            BurstEnd,
	  output reg            InputDataReceived,
	  output reg            MemDataReceived,
	  output reg            PredictionDone,
	  output reg            ReadyToFetch,
	  output reg            True,
	  output reg            False,
	  output reg            Finish
	 );




reg [3:0]      P_State;
reg [3:0]      N_State;
reg [DW-1:0]   InputDataReg;
reg [NBNC-1:0] NumOfRemainedChunksReg;
reg [ADW-1:0]  PredictionDataReg;
reg [NBNC-1:0] BurstCounter;
reg            LoadPD;
reg            LoadTI;
reg            LoadTIA;
reg            LoadI;
reg            LoadNC;
reg            Dec;
reg            BurstRst;
reg            IncBurstCnt;
//reg            Flag = 1'b0;
wire           UnequalData;
wire           Inequality;
wire           ZeroChunk;
wire           ZeroAddress;
wire           RangeViolation;
wire           BL8;

assign OutPosition = PredictionData[MIW-1:0];

assign ZeroChunk      = ~|(NumOfRemainedChunksReg);
assign ZeroAddress    = ~|(TransformedIndexCnt[MIW-1-NBDW:0]);
assign RangeViolation = (~ZeroChunk) & ZeroAddress;
assign UnequalData    = ~(&(InputDataReg~^PredictionDataReg[ADW-1:MIW]));
assign Inequality     = UnequalData | RangeViolation;
assign BL8            = (BurstCounter==8'b00001000) ? 1'b1 : 1'b0;


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputDataReg <= {DW{1'b0}};
else if(LoadI)
	InputDataReg <= InputData;
else
	InputDataReg <= InputDataReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfRemainedChunksReg <= {NBNC{1'b0}};
else if(LoadNC)
	NumOfRemainedChunksReg <= NumOfRemainedChunks;
else if(Dec)
	NumOfRemainedChunksReg <= NumOfRemainedChunksReg - {{(NBNC-1){1'b0}},1'b1};
else
	NumOfRemainedChunksReg <= NumOfRemainedChunksReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TransformedIndexCnt <= {MIW{1'b0}};
else if(LoadTI)
	TransformedIndexCnt <= TransformedIndex - {{(MIW-1){1'b0}},1'b1};
else if(Dec)
	TransformedIndexCnt <= TransformedIndexCnt - {{(MIW-1){1'b0}},1'b1};
else
	TransformedIndexCnt <= TransformedIndexCnt;
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TIAddressReg <= {MIW{1'b0}};
else if(LoadTIA)
	TIAddressReg <= TIAddress;
else
	TIAddressReg <= TIAddressReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PredictionDataReg <= {ADW{1'b0}};
else if(LoadPD)
	PredictionDataReg <= PredictionData;
else
	PredictionDataReg <= PredictionDataReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter <= {NBNC{1'b0}};
else if(BurstRst)
	BurstCounter <= {NBNC{1'b0}};
else if(IncBurstCnt)
	BurstCounter <= BurstCounter + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter <= BurstCounter;

end

//always @ (posedge Clk, posedge Reset) begin

//if(Reset)
//	OutPosition <= {MIW{1'b0}};
//else if(LoadOut)
//	OutPosition <= PredictionData[MIW-1:0];
//else
//	OutPosition <= OutPosition;
//
//end


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= 4'b0000;
else
	P_State <= N_State;

end

always @ (P_State, StartDataFetching, TIReady, PDSDataReady, InputDataReady, Inequality, ZeroChunk, BL8) begin

	{LoadPD,LoadTI,LoadTIA,LoadI,ReadTI,ReadP,Burst,BurstEnd,IncBurstCnt,BurstRst,InputDataReceived,MemDataReceived,Dec,LoadNC,PredictionDone,Finish,True,False,ReadyToFetch} <= {19{1'b0}};
	
	case(P_State)
		4'b0000: begin
			if(StartDataFetching) begin
				LoadTIA <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			LoadNC  <= 1'b1;
			ReadTI  <= 1'b1;
			N_State <= 4'b0010;
		end
		4'b0010: begin
			if(TIReady) begin
				LoadTI   <= 1'b1;
				BurstRst <= 1'b1;
				N_State  <= 4'b0011;
			end
			else
				N_State <= 4'b0010;
		end
		4'b0011: begin
			ReadP        <= 1'b1;
			ReadyToFetch <= 1'b1;
			N_State      <= 4'b0100;
		end
		4'b0100: begin
			if(InputDataReady&PDSDataReady) begin
				LoadPD      <= 1'b1;
				LoadI       <= 1'b1;
				IncBurstCnt <= 1'b1;
				Dec         <= 1'b1;
				N_State     <= 4'b0101;
			end
			else if(PDSDataReady) begin
				LoadPD      <= 1'b1;
				Dec         <= 1'b1;
				IncBurstCnt <= 1'b1;
				N_State     <= 4'b0110;
			end
			else if(InputDataReady) begin
				LoadI   <= 1'b1;
				N_State <= 4'b0111;
			end
			else
				N_State <= 4'b0100;
		end
		4'b0101: begin
			if(Inequality) begin
				False             <= 1'b1;
				Finish            <= 1'b1;
				PredictionDone    <= 1'b1;
				InputDataReceived <= 1'b1;
				MemDataReceived   <= 1'b1;
				N_State           <= 4'b0000;
			end
			else begin
				InputDataReceived <= 1'b1;
				MemDataReceived   <= 1'b1;
				if(ZeroChunk) begin
					True           <= 1'b1;
					Finish         <= 1'b1;
					PredictionDone <= 1'b1;
					N_State        <= 4'b0000;
				end
				else begin
					if(BL8) begin
						ReadP    <= 1'b1;
						BurstRst <= 1'b1;
						BurstEnd <= 1'b1;
						N_State  <= 4'b0100;
					end
					else begin
						ReadP       <= 1'b1;
						Burst       <= 1'b1;
						N_State     <= 4'b0100;
					end
				end
			end
		end
		4'b0110: begin
			if(InputDataReady) begin
				LoadI   <= 1'b1;
				N_State <= 4'b0101;
			end
			else
				N_State <= 4'b0110;
		end
		4'b0111: begin
			if(PDSDataReady) begin
				LoadPD      <= 1'b1;
				IncBurstCnt <= 1'b1;
				Dec         <= 1'b1;
				N_State     <= 4'b0101;
			end
			else
				N_State <= 4'b0111;
		end
		default: begin
			N_State <= 4'b0000;
		end
	
	endcase


end


endmodule