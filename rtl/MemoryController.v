//============================================================================
//  MemoryController.v  --  MCGEMA (multi-core)
//
//  byte-identical to the GEMA version - reused unchanged.
//
//  Kept here only so the multi-core project is self-contained;
//  no MCGEMA change markers appear below.
//============================================================================

`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date:    13:52:28 12/06/2021 
// Design Name: 
// Module Name:    RangeDetermination 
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

module MemoryController
	#(parameter MIW  = 24,
	  parameter AIW  = 8,
	  parameter NBNC = 8)
	(input                Clk,
	 input                Reset,
	 input                MemBurstRead_L,
	 input                MemBurstRead_H,
	 input                MemSingleWordReadEn_L,
	 input                MemSingleWordReadEn_H,
	 input      [MIW-1:0] MemSingleWordAddress_L,
	 input      [MIW-1:0] MemSingleWordAddress_H,
	 input                Ready_L,
	 input                Ready_H,
	 input      [MIW-1:0] Low_Bound_L,
	 input      [MIW-1:0] High_Bound_L,
	 input      [MIW-1:0] Low_Bound_H,
	 input      [MIW-1:0] High_Bound_H,
	 output reg           Read_L,
	 output reg           Read_H,
	 output reg           Burst_L,
	 output reg           Burst_H,
	 output reg           FirstWord_L,
	 output reg           FirstWord_H,
	 output reg           BurstEnd_L,
	 output reg           BurstEnd_H,
	 output reg           Writing_L,
	 output reg           Writing_H,
	 output reg           Write_L,
	 output reg           Write_H,
	 output reg [AIW-1:0] WriteAddress_L,
	 output reg [AIW-1:0] WriteAddress_H,
	 output reg           ArrayReady_L,
	 output reg           ArrayReady_H,
	 output reg           DataReady_L,
	 output reg           DataReady_H,
	 output     [MIW-1:0] Address_L,
	 output     [MIW-1:0] Address_H
    );

reg [3:0]      P_State_L;
reg [3:0]      N_State_L;
reg [3:0]      P_State_H;
reg [3:0]      N_State_H;
reg [MIW-1:0]  BurstAddress_L;
reg [MIW-1:0]  BurstAddress_H;
reg [NBNC-1:0] BurstCounter_L;
reg [NBNC-1:0] BurstCounter_H;
reg            IncBurstCnt_L;
reg            IncBurstCnt_H;
reg            BurstRst_L;
reg            BurstRst_H;
reg            Load_L;
reg            Load_H;
reg            IncreaseR_L;
reg            IncreaseW_L;
reg            AddressSel_L;
reg            IncreaseR_H;
reg            IncreaseW_H;
reg            AddressSel_H;
wire           End_L;
wire           End_H;
wire           BL8_L;
wire           BL8_H;

assign End_L   = (&(High_Bound_L~^BurstAddress_L)) | (High_Bound_L<BurstAddress_L);
assign End_H   = (&(High_Bound_H~^BurstAddress_H)) | (High_Bound_H<BurstAddress_H);

assign BL8_L = (BurstCounter_L==8'b00000111) ? 1'b1 : 1'b0;
assign BL8_H = (BurstCounter_H==8'b00000111) ? 1'b1 : 1'b0;

assign Address_L = AddressSel_L ? MemSingleWordAddress_L : BurstAddress_L;
assign Address_H = AddressSel_H ? MemSingleWordAddress_H : BurstAddress_H;

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteAddress_L <= {AIW{1'b0}};
else if(Load_L)
	WriteAddress_L <= {AIW{1'b0}};
else if(IncreaseW_L)
	WriteAddress_L <= WriteAddress_L + {{(AIW-1){1'b0}},{1'b1}};
else
	WriteAddress_L <= WriteAddress_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstAddress_L <= {MIW{1'b0}};
else if(Load_L)
	BurstAddress_L <= Low_Bound_L;
else if(IncreaseR_L)
	BurstAddress_L <= BurstAddress_L + {{(MIW-1){1'b0}},{1'b1}};
else
	BurstAddress_L <= BurstAddress_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteAddress_H <= {AIW{1'b0}};
else if(Load_H)
	WriteAddress_H <= {AIW{1'b0}};
else if(IncreaseW_H)
	WriteAddress_H <= WriteAddress_H + {{(AIW-1){1'b0}},{1'b1}};
else
	WriteAddress_H <= WriteAddress_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstAddress_H <= {MIW{1'b0}};
else if(Load_H)
	BurstAddress_H <= Low_Bound_H;
else if(IncreaseR_H)
	BurstAddress_H <= BurstAddress_H + {{(MIW-1){1'b0}},{1'b1}};
else
	BurstAddress_H <= BurstAddress_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter_L <= {NBNC{1'b0}};
else if(BurstRst_L)
	BurstCounter_L <= {NBNC{1'b0}};
else if(IncBurstCnt_L)
	BurstCounter_L <= BurstCounter_L + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter_L <= BurstCounter_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter_H <= {NBNC{1'b0}};
else if(BurstRst_H)
	BurstCounter_H <= {NBNC{1'b0}};
else if(IncBurstCnt_H)
	BurstCounter_H <= BurstCounter_H + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter_H <= BurstCounter_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State_L <= {4{1'b0}};
else
	P_State_L <= N_State_L;
end

always @ (P_State_L, MemBurstRead_L, MemSingleWordReadEn_L, Ready_L, End_L, BL8_L) begin

	{Writing_L,Load_L,IncreaseR_L,Read_L,Burst_L,BurstEnd_L,BurstRst_L,IncBurstCnt_L,IncreaseW_L,Write_L,DataReady_L,ArrayReady_L,AddressSel_L} <= {14{1'b0}};

	case(P_State_L)
		4'b0000: begin
			if(MemBurstRead_L) begin
				Writing_L  <= 1'b1;
				BurstRst_L <= 1'b1;
				Load_L     <= 1'b1;
				N_State_L  <= 4'b0001;
			end
			else if(MemSingleWordReadEn_L) begin
				//FirstWord_L  <= 1'b1;
				Read_L       <= 1'b1;
				AddressSel_L <= 1'b1;
				BurstEnd_L   <= 1'b1;
				N_State_L    <= 4'b1001;
			end
			else
				N_State_L <= 4'b0000;	
		end
		4'b0001: begin
			Writing_L     <= 1'b1;
			Read_L        <= 1'b1;
			IncBurstCnt_L <= 1'b1;
			if(End_L) begin
				N_State_L  <= 4'b0101;
				BurstEnd_L <= 1'b1;
			end
			else
				N_State_L <= 4'b0010;
		end
		4'b0010: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				IncreaseR_L <= 1'b1;
				Write_L     <= 1'b1;
				IncreaseW_L <= 1'b1;
				N_State_L   <= 4'b0011;
			end
			else
				N_State_L <= 4'b0010;
		end
		4'b0011: begin
			Writing_L     <= 1'b1;
			Read_L        <= 1'b1;
			Burst_L       <= 1'b1;
			IncBurstCnt_L <= 1'b1;
			IncreaseR_L   <= 1'b1;
			if(End_L) begin
				N_State_L  <= 4'b0101;
				BurstEnd_L <= 1'b1;
			end
			else begin
				N_State_L <= 4'b0100;
			end
		end
		4'b0100: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				IncreaseW_L <= 1'b1;
				Write_L     <= 1'b1;
				if(BL8_L) begin
					if(End_L) begin
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						BurstEnd_L    <= 1'b1;
						N_State_L     <= 4'b0101;
					end
					else begin
						IncreaseR_L <= 1'b1;
						Read_L      <= 1'b1;
						Burst_L     <= 1'b1;
						BurstRst_L  <= 1'b1;
						BurstEnd_L  <= 1'b1;
						N_State_L   <= 4'b0110;
					end
				end
				else begin
					if(End_L) begin
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						BurstEnd_L    <= 1'b1;
						N_State_L     <= 4'b0101;
					end
					else begin
						IncreaseR_L   <= 1'b1;
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						N_State_L     <= 4'b0100;
					end
				end
			end
			else
				N_State_L <= 4'b0100;
		end
		4'b0101: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				Write_L      <= 1'b1;
				BurstRst_L   <= 1'b1;
				N_State_L    <= 4'b1111;
			end
			else
				N_State_L <= 4'b0101;
		end
		4'b0110: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				Write_L       <= 1'b1;
				IncreaseW_L   <= 1'b1;
				Read_L        <= 1'b1;
				IncBurstCnt_L <= 1'b1;
				N_State_L     <= 4'b0010;
			end
			else
				N_State_L <= 4'b0110;
		end
		4'b1001: begin
			AddressSel_L <= 1'b1;
			if(Ready_L) begin
				DataReady_L <= 1'b1;
				N_State_L   <= 4'b0000;
			end
			else
				N_State_L   <= 4'b1001;
		end
		4'b1111: begin
			ArrayReady_L <= 1'b1;
			N_State_L    <= 4'b0000;
		end
		default:
			N_State_L <= 4'b0000;
	endcase
end



always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State_H <= {4{1'b0}};
else
	P_State_H <= N_State_H;

end

always @ (P_State_H, MemBurstRead_H, MemSingleWordReadEn_H, Ready_H, End_H, BL8_H) begin

	{Writing_H,Load_H,IncreaseR_H,Read_H,Burst_H,BurstEnd_H,BurstRst_H,IncBurstCnt_H,IncreaseW_H,Write_H,DataReady_H,ArrayReady_H,AddressSel_H} <= {14{1'b0}};

	case(P_State_H)
		4'b0000: begin
			if(MemBurstRead_H) begin
				Writing_H  <= 1'b1;
				BurstRst_H <= 1'b1;
				Load_H     <= 1'b1;
				N_State_H  <= 4'b0001;
			end
			else if(MemSingleWordReadEn_H) begin
				//FirstWord_H  <= 1'b1;
				Read_H       <= 1'b1;
				AddressSel_H <= 1'b1;
				BurstEnd_H   <= 1'b1;
				N_State_H    <= 4'b1001;
			end
			else
				N_State_H <= 4'b0000;	
		end
		4'b0001: begin
			Writing_H     <= 1'b1;
			Read_H        <= 1'b1;
			IncBurstCnt_H <= 1'b1;
			if(End_H) begin
				N_State_H  <= 4'b0101;
				BurstEnd_H <= 1'b1;
			end
			else
				N_State_H <= 4'b0010;
		end
		4'b0010: begin
			Writing_H   <= 1'b1;
			if(Ready_H) begin
				IncreaseR_H <= 1'b1;
				Write_H     <= 1'b1;
				IncreaseW_H <= 1'b1;
				N_State_H   <= 4'b0011;
			end
			else
				N_State_H <= 4'b0010;
		end
		4'b0011: begin
			Writing_H     <= 1'b1;
			Read_H        <= 1'b1;
			Burst_H       <= 1'b1;
			IncBurstCnt_H <= 1'b1;
			IncreaseR_H   <= 1'b1;
			if(End_H) begin
				N_State_H  <= 4'b0101;
				BurstEnd_H <= 1'b1;
			end
			else begin
				N_State_H <= 4'b0100;
			end
		end
		4'b0100: begin
			Writing_H   <= 1'b1;
			if(Ready_H) begin
				IncreaseW_H <= 1'b1;
				Write_H     <= 1'b1;
				if(BL8_H) begin
					if(End_H) begin
						Read_H        <= 1'b1;
						Burst_H       <= 1'b1;
						IncBurstCnt_H <= 1'b1;
						BurstEnd_H    <= 1'b1;
						N_State_H     <= 4'b0101;
					end
					else begin
						IncreaseR_H <= 1'b1;
						Read_H      <= 1'b1;
						Burst_H     <= 1'b1;
						BurstRst_H  <= 1'b1;
						BurstEnd_H  <= 1'b1;
						N_State_H   <= 4'b0110;
					end
				end
				else begin
					if(End_H) begin
						Read_H        <= 1'b1;
						Burst_H       <= 1'b1;
						IncBurstCnt_H <= 1'b1;
						BurstEnd_H    <= 1'b1;
						N_State_H     <= 4'b0101;
					end
					else begin
						IncreaseR_H   <= 1'b1;
						Read_H        <= 1'b1;
						Burst_H       <= 1'b1;
						IncBurstCnt_H <= 1'b1;
						N_State_H     <= 4'b0100;
					end
				end
			end
			else
				N_State_H <= 4'b0100;
		end
		4'b0101: begin
			Writing_H   <= 1'b1;
			if(Ready_H) begin
				Write_H      <= 1'b1;
				BurstRst_H   <= 1'b1;
				N_State_H    <= 4'b1111;
			end
			else
				N_State_H <= 4'b0101;
		end
		4'b0110: begin
			Writing_H   <= 1'b1;
			if(Ready_H) begin
				Write_H       <= 1'b1;
				IncreaseW_H   <= 1'b1;
				Read_H        <= 1'b1;
				IncBurstCnt_H <= 1'b1;
				N_State_H     <= 4'b0010;
			end
			else
				N_State_H <= 4'b0110;
		end
		4'b1001: begin
			AddressSel_H <= 1'b1;
			if(Ready_H) begin
				DataReady_H <= 1'b1;
				N_State_H   <= 4'b0000;
			end
			else
				N_State_H   <= 4'b1001;
		end
		4'b1111: begin
			ArrayReady_H <= 1'b1;
			N_State_H    <= 4'b0000;
		end
		default:
			N_State_H <= 4'b0000;
	endcase
end






//always @ (P_State_L, MemBurstRead_L, MemSingleWordReadEn_L, Ready_L, End_L, BL8_L) begin
//
//	{Writing_L,Load_L,IncreaseR_L,Read_L,Burst_L,FirstWord_L,BurstEnd_L,BurstRst_L,IncBurstCnt_L,IncreaseW_L,Write_L,DataReady_L,ArrayReady_L,AddressSel_L} <= {14{1'b0}};
//
//	case(P_State_L)
//		4'b0000: begin
//			if(MemBurstRead_L) begin
//				Writing_L  <= 1'b1;
//				BurstRst_L <= 1'b1;
//				Load_L     <= 1'b1;
//				N_State_L  <= 4'b0001;
//			end
//			else if(MemSingleWordReadEn_L) begin
//				//FirstWord_L  <= 1'b1;
//				Read_L       <= 1'b1;
//				AddressSel_L <= 1'b1;
//				BurstEnd_L   <= 1'b1;
//				N_State_L    <= 4'b1001;
//			end
//			else
//				N_State_L <= 4'b0000;	
//		end
//		4'b0001: begin
//			Writing_L     <= 1'b1;
//			Read_L        <= 1'b1;
//			IncreaseR_L   <= 1'b1;   //
//			IncBurstCnt_L <= 1'b1;
//			if(End_L) begin
//				N_State_L  <= 4'b0101;
//				BurstEnd_L <= 1'b1;
//			end
//			else
//				N_State_L <= 4'b0010;
//		end
//		4'b0010: begin
//			Writing_L   <= 1'b1;
//			if(Ready_L) begin
//				Write_L       <= 1'b1;
//				IncreaseW_L   <= 1'b1;
//				Read_L        <= 1'b1;
//				Burst_L       <= 1'b1;
//				IncBurstCnt_L <= 1'b1;
//				IncreaseR_L   <= 1'b1;
//				N_State_L     <= 4'b0100;
//			end
//			else
//				N_State_L <= 4'b0010;
//		end
//		4'b0100: begin
//			Writing_L   <= 1'b1;
//			if(Ready_L) begin
//				IncreaseW_L <= 1'b1;
//				Write_L     <= 1'b1;
//				if(BL8_L) begin
//					if(End_L) begin
//						Read_L        <= 1'b1;
//						Burst_L       <= 1'b1;
//						IncBurstCnt_L <= 1'b1;
//						BurstEnd_L    <= 1'b1;
//						N_State_L     <= 4'b0101;
//					end
//					else begin
//						IncreaseR_L <= 1'b1;
//						Read_L      <= 1'b1;
//						Burst_L     <= 1'b1;
//						BurstRst_L  <= 1'b1;
//						BurstEnd_L  <= 1'b1;
//						N_State_L   <= 4'b0110;
//					end
//				end
//				else begin
//					if(End_L) begin
//						Read_L        <= 1'b1;
//						Burst_L       <= 1'b1;
//						IncBurstCnt_L <= 1'b1;
//						BurstEnd_L    <= 1'b1;
//						N_State_L     <= 4'b0101;
//					end
//					else begin
//						Read_L        <= 1'b1;
//						Burst_L       <= 1'b1;
//						IncreaseR_L   <= 1'b1;
//						IncBurstCnt_L <= 1'b1;
//						N_State_L     <= 4'b0100;
//					end
//				end
//			end
//			else
//				N_State_L <= 4'b0100;
//		end
//		4'b0101: begin
//			Writing_L   <= 1'b1;
//			if(Ready_L) begin
//				Write_L      <= 1'b1;
//				BurstRst_L   <= 1'b1;
//				N_State_L    <= 4'b1111;
//			end
//			else
//				N_State_L <= 4'b0101;
//		end
//		4'b0110: begin
//			Writing_L   <= 1'b1;
//			if(Ready_L) begin
//				Write_L       <= 1'b1;
//				IncreaseW_L   <= 1'b1;
//				Read_L        <= 1'b1;
//				IncreaseR_L   <= 1'b1;
//				IncBurstCnt_L <= 1'b1;
//				N_State_L     <= 4'b0100;
//			end
//			else
//				N_State_L <= 4'b0110;
//		end
//		4'b1001: begin
//			AddressSel_L <= 1'b1;
//			if(Ready_L) begin
//				DataReady_L <= 1'b1;
//				N_State_L   <= 4'b0000;
//			end
//			else
//				N_State_L   <= 4'b1001;
//		end
//		4'b1111: begin
//			ArrayReady_L <= 1'b1;
//			N_State_L    <= 4'b0000;
//		end
//		default:
//			N_State_L <= 4'b0000;
//	endcase
//end




//always @ (P_State_H, MemBurstRead_H, MemSingleWordReadEn_H, Ready_H, End_H) begin
//
//	{Writing_H,Load_H,IncreaseR_H,Read_H,Burst_H,FirstWord_H,BurstEnd_H,IncreaseW_H,Write_H,DataReady_H,ArrayReady_H,AddressSel_H} <= {12{1'b0}};
//
//	case(P_State_H)
//		4'b0000: begin
//			if(MemBurstRead_H) begin
//				Writing_H <= 1'b1;
//				Load_H    <= 1'b1;
//				N_State_H <= 4'b0001;
//			end
//			else if(MemSingleWordReadEn_H) begin
//				FirstWord_H  <= 1'b1;
//				Read_H       <= 1'b1;
//				AddressSel_H <= 1'b1;
//				N_State_H    <= 4'b0100;
//			end
//			else
//				N_State_H <= 4'b0000;	
//		end
//		4'b0001: begin
//			Writing_H   <= 1'b1;
//			IncreaseR_H <= 1'b1;
//			Read_H      <= 1'b1;
//		if(End_H) begin
//			N_State_H  <= 4'b0011;
//			BurstEnd_H <= 1'b1;
//		end
//		else
//			N_State_H <= 4'b0010;
//		end
//		4'b0010: begin
//			Writing_H   <= 1'b1;
//			if(Ready_H) begin
//				IncreaseW_H <= 1'b1;
//				Write_H     <= 1'b1;
//				if(End_H) begin
//					Read_H     <= 1'b1;
//					Burst_H    <= 1'b1;
//					BurstEnd_H <= 1'b1;
//					N_State_H  <= 4'b0011;
//				end
//				else begin
//					IncreaseR_H <= 1'b1;
//					Read_H      <= 1'b1;
//					Burst_H     <= 1'b1;
//					N_State_H   <= 4'b0010;
//				end
//			end
//			else
//				N_State_H <= 4'b0010;
//		end
//		4'b0011: begin
//			Writing_H   <= 1'b1;
//			if(Ready_H) begin
//				Write_H      <= 1'b1;
//				N_State_H    <= 4'b0101;
//			end
//			else
//				N_State_H <= 4'b0011;
//		end
//		4'b0100: begin
//			AddressSel_H <= 1'b1;
//			if(Ready_H) begin
//				DataReady_H <= 1'b1;
//				if(MemSingleWordReadEn_H) begin
//					Read_H       <= 1'b1;
//					BurstEnd_H   <= 1'b1;
//					N_State_H    <= 4'b0100;
//				end
//				else
//					N_State_H   <= 4'b0000;
//			end
//			else
//				N_State_H   <= 4'b0100;
//		end
//		4'b0101: begin
//			ArrayReady_H <= 1'b1;
//			N_State_H    <= 4'b0000;
//		end
//		default:
//			N_State_H <= 4'b0000;
//	endcase
//end




endmodule
