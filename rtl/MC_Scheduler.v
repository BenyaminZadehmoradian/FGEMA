`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Scheduler
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    Chooses which of N read buffers gets the next chunk.
//                 Each buffer collects whole reads, so the scheduler STAYS on a
//                 buffer until it has taken a complete read (Advance) or has no
//                 room (WriteReady low), then moves to the nearest next buffer
//                 with room. A buffer whose stream has ended is skipped for good.
//                 Advance is needed because a two-slot buffer keeps WriteReady
//                 high after a whole read; without it one core would get two
//                 reads in a row while the others wait for their first.
//                 Select is ONE-HOT: no buffer codes to assign or decode.
//                 "Nearest usable after Current" = rotate the usable vector by
//                 Current, take the lowest set bit (offset), add it back with one
//                 wrap. Offset 0 means stay.
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Scheduler
	#(parameter N  = 3,
	  parameter SW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5)
	 (input                Clk,
	  input                Reset,
	  input      [N-1:0]   WriteReady,
	  input      [N-1:0]   Ended,
	  input                Advance,
	  output     [N-1:0]   Select,
	  output               Valid,
	  output               AllEnded
    );

reg  [SW-1:0]       Current;

wire [N-1:0]        Usable;
wire [2*N-1:0]      Doubled;
wire [N-1:0]        Rotated;
wire [(N+1)*SW-1:0] OffChain;
wire [SW-1:0]       Offset;
wire                Any;
wire [SW:0]         Sum;
wire [SW:0]         Wrap;
wire [SW-1:0]       Choice;
wire [SW-1:0]       ChoiceNext;

assign Usable  = WriteReady & ~Ended;

// Rotated[k] = Usable[(Current + k) mod N]: candidates in preference order
assign Doubled = {Usable, Usable};
assign Rotated = Doubled[Current +: N];

// lowest set bit of Rotated: OffChain slice k holds the smallest set index >= k
assign OffChain[N*SW +: SW] = {SW{1'b0}};

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Offsets
		localparam [SW-1:0] K = gi;
		assign OffChain[gi*SW +: SW] = Rotated[gi] ? K : OffChain[(gi+1)*SW +: SW];
	end
endgenerate

assign Offset = OffChain[0 +: SW];
assign Any    = |Rotated;

// add the offset back with one wrap (Current + Offset < 2N always)
assign Sum    = {1'b0, Current} + {1'b0, Offset};
assign Wrap   = Sum - N[SW:0];
assign Choice = (Sum >= N) ? Wrap[SW-1:0] : Sum[SW-1:0];

// where to look FIRST next time: the chosen buffer, or the one after it when
// this chunk completed a read there
assign ChoiceNext = (Choice == N - 1) ? {SW{1'b0}} : Choice + 1'b1;

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Current <= {SW{1'b0}};
else if(Any && Advance)
	Current <= ChoiceNext;
else if(Any)
	Current <= Choice;
else
	Current <= Current;

end

assign Select   = Any ? ({{(N-1){1'b0}}, 1'b1} << Choice) : {N{1'b0}};
assign Valid    = Any;
assign AllEnded = &Ended;

endmodule
