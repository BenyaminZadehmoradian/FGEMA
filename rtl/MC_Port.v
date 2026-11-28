`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Port
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    One external memory channel shared by N requesters.
//                 GEMA's memory interface is a one-clock strobe carrying its
//                 address and burst sideband, answered later by an UNTAGGED
//                 Ready. The port arbitrates per strobe (round robin) and
//                 remembers who was issued, so each answer goes back to its
//                 requester:
//                 * a strobe that is not granted on its edge is LATCHED and
//                   replayed later; the requester just waits a little longer;
//                 * at most ONE request is in flight: the reference memory
//                   block is blocking (#tCAS, then answer), a second strobe
//                   while it is busy would be lost (two or four in flight
//                   stalled the system simulation). The in-order record of
//                   who was issued is therefore one entry, Head;
//                 * GEMA's MemoryController is a Mealy machine: it raises the
//                   NEXT strobe in the same cycle it sees Ready, so the
//                   requester whose answer pops on an edge may issue on that
//                   same edge (Freeing), and room is judged after the pop;
//                 * between strobes the port keeps presenting the address of
//                   the request in flight, because the blocking block reads
//                   Memory[Address] only after #tCAS;
//                 * each requester's last answer is held until its next one,
//                   because GEMA writes MemData into a BRAM after the Ready
//                   edge, not on it.
//                 EXCLUDE = 1 (cross-channel dispatch in MC_PortPool):
//                 PeerGrant names requesters the other channel has just granted
//                 or owns; they are not eligible here and a strobe of theirs
//                 latched here earlier is cancelled, so one request is served
//                 by exactly one channel.
//                 AnswerAddress is the address of the request being answered
//                 (read-only, nothing inside depends on it). MemAddress is not
//                 that: on an edge that pops an answer and fires a new strobe
//                 it already carries the new request's address.
//
// Dependencies:   MC_Mux
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Port
	#(parameter N       = 3,
	  parameter AW      = 25,
	  parameter DW      = 66,
	  parameter EXCLUDE = 0)
	 (input                 Clk,
	  input                 Reset,
	  input      [N*AW-1:0] ReqAddress,
	  input      [N-1:0]    ReqRead,
	  input      [N-1:0]    ReqBurst,
	  input      [N-1:0]    ReqBurstEnd,
	  input      [N-1:0]    ReqFirstWord,
	  output     [N-1:0]    ReqReady,
	  output     [N*DW-1:0] ReqData,
	  output     [AW-1:0]   MemAddress,
	  output                MemRead,
	  output                MemBurst,
	  output                MemBurstEnd,
	  output                MemFirstWord,
	  input                 MemReady,
	  input      [DW-1:0]   MemData,
	  output     [N-1:0]    Deferred,
	  input      [N-1:0]    PeerGrant,
	  output     [N-1:0]    Grant,
	  output     [AW-1:0]   AnswerAddress
    );

localparam [N-1:0] FIRST = {{N{1'b0}},1'b1};

reg  [N-1:0]    Pending;           // a strobe of this requester is latched or in flight
reg  [N-1:0]    Issued;            // ... and it has been sent to the memory
reg  [N*AW-1:0] LatchedAddress;
reg  [N-1:0]    LatchedBurst;
reg  [N-1:0]    LatchedBurstEnd;
reg  [N-1:0]    LatchedFirstWord;
reg  [N*DW-1:0] HeldData;
reg             InFlight;
reg  [N-1:0]    Head;              // one-hot: the requester in flight (requester 0 when idle)
reg  [N-1:0]    PriorityMask;      // round robin: requesters after the last one granted

wire            Pop;
wire [N-1:0]    Freeing;
wire [N-1:0]    Busy;
wire [N-1:0]    Want;
wire            Room;
wire [N-1:0]    Excluded;
wire [N-1:0]    Eligible;
wire [N-1:0]    Masked;
wire [N-1:0]    SeenMasked;
wire [N-1:0]    SeenEligible;
wire [N-1:0]    FirstMasked;
wire [N-1:0]    FirstEligible;
wire [N-1:0]    AfterGrant;
wire            Fire;
wire            Replay;
wire [N-1:0]    Latch;
wire [N-1:0]    Load;
wire [N-1:0]    Cancel;
wire [AW-1:0]   GrantReqAddress;
wire [AW-1:0]   GrantLatchedAddress;
wire            GrantReqBurst;
wire            GrantReqBurstEnd;
wire            GrantReqFirstWord;
wire            GrantLatchedBurst;
wire            GrantLatchedBurstEnd;
wire            GrantLatchedFirstWord;
wire [AW-1:0]   HeadAddress;

// the requester whose answer pops this edge is free to issue this edge
assign Pop      = MemReady & InFlight;
assign Freeing  = Head & {N{Pop}};
assign Busy     = Pending & ~Freeing;
assign Want     = (ReqRead & ~Busy) | (Pending & ~Issued & ~Freeing);
assign Room     = ~InFlight | MemReady;
assign Excluded = (EXCLUDE != 0) ? PeerGrant : {N{1'b0}};
assign Eligible = Want & {N{Room}} & ~Excluded;

// round robin: the lowest eligible requester after the last one granted,
// otherwise the lowest eligible one
assign Masked   = Eligible & PriorityMask;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Chains
		if (gi == 0) begin : First
			assign SeenMasked[gi]   = 1'b0;
			assign SeenEligible[gi] = 1'b0;
			assign AfterGrant[gi]   = 1'b0;
		end
		else begin : Next
			assign SeenMasked[gi]   = SeenMasked[gi-1]   | Masked[gi-1];
			assign SeenEligible[gi] = SeenEligible[gi-1] | Eligible[gi-1];
			assign AfterGrant[gi]   = AfterGrant[gi-1]   | Grant[gi-1];
		end
		assign FirstMasked[gi]   = Masked[gi]   & ~SeenMasked[gi];
		assign FirstEligible[gi] = Eligible[gi] & ~SeenEligible[gi];
	end
endgenerate

assign Grant    = (|Masked) ? FirstMasked : FirstEligible;
assign Fire     = |Grant;

// a granted replay uses the LATCHED request, a live grant the live one; a
// replay is judged by Busy, not Pending: on the edge a requester's answer pops
// it is still Pending but its next strobe is live
assign Replay   = |(Grant & Busy);

MC_Mux #(.N(N), .W(AW)) GrantReqAddressMux     (.Select(Grant), .DataIn(ReqAddress),       .DataOut(GrantReqAddress));
MC_Mux #(.N(N), .W(AW)) GrantLatchedAddressMux (.Select(Grant), .DataIn(LatchedAddress),   .DataOut(GrantLatchedAddress));
MC_Mux #(.N(N), .W(1))  GrantReqBurstMux       (.Select(Grant), .DataIn(ReqBurst),         .DataOut(GrantReqBurst));
MC_Mux #(.N(N), .W(1))  GrantReqBurstEndMux    (.Select(Grant), .DataIn(ReqBurstEnd),      .DataOut(GrantReqBurstEnd));
MC_Mux #(.N(N), .W(1))  GrantReqFirstWordMux   (.Select(Grant), .DataIn(ReqFirstWord),     .DataOut(GrantReqFirstWord));
MC_Mux #(.N(N), .W(1))  GrantLatchedBurstMux   (.Select(Grant), .DataIn(LatchedBurst),     .DataOut(GrantLatchedBurst));
MC_Mux #(.N(N), .W(1))  GrantLatchedBurstEndMux(.Select(Grant), .DataIn(LatchedBurstEnd),  .DataOut(GrantLatchedBurstEnd));
MC_Mux #(.N(N), .W(1))  GrantLatchedFirstWordMux(.Select(Grant), .DataIn(LatchedFirstWord), .DataOut(GrantLatchedFirstWord));
MC_Mux #(.N(N), .W(AW)) HeadAddressMux         (.Select(Head),  .DataIn(LatchedAddress),   .DataOut(HeadAddress));

// the address stays on the port for the whole transaction: between strobes
// it is the latched address of the request in flight
assign AnswerAddress = HeadAddress;
assign MemRead       = Fire;
assign MemAddress    = Fire ? (Replay ? GrantLatchedAddress : GrantReqAddress) : HeadAddress;
assign MemBurst      = Replay ? GrantLatchedBurst     : GrantReqBurst;
assign MemBurstEnd   = Replay ? GrantLatchedBurstEnd  : GrantReqBurstEnd;
assign MemFirstWord  = Replay ? GrantLatchedFirstWord : GrantReqFirstWord;

// the answer goes to the requester in flight
assign ReqReady      = Freeing;
assign Deferred      = ReqRead & ~Grant & ~Pending;

// a strobe that is not granted is latched; a live grant is latched too, so its
// answer can be attributed. EXCLUDE: a latched copy the other channel took is
// dropped and nothing is latched for it
assign Latch         = ReqRead & ~Grant & ~Busy & ~Excluded;
assign Load          = Latch | (Grant & ~Busy);
assign Cancel        = Excluded & Pending & ~Issued;

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InFlight <= 1'b0;
else if(Fire)
	InFlight <= 1'b1;
else if(Pop)
	InFlight <= 1'b0;
else
	InFlight <= InFlight;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Head <= FIRST;
else if(Fire)
	Head <= Grant;
else if(Pop)
	Head <= FIRST;
else
	Head <= Head;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PriorityMask <= {N{1'b1}};
else if(Fire)
	PriorityMask <= AfterGrant;
else
	PriorityMask <= PriorityMask;

end

generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Requesters

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Pending[gi] <= 1'b0;
		else if(Grant[gi] | Latch[gi])
			Pending[gi] <= 1'b1;
		else if(Cancel[gi] | Freeing[gi])
			Pending[gi] <= 1'b0;
		else
			Pending[gi] <= Pending[gi];

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Issued[gi] <= 1'b0;
		else if(Grant[gi])
			Issued[gi] <= 1'b1;
		else if(Latch[gi] | Freeing[gi])
			Issued[gi] <= 1'b0;
		else
			Issued[gi] <= Issued[gi];

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			LatchedAddress[gi*AW +: AW] <= {AW{1'b0}};
			LatchedBurst[gi]            <= 1'b0;
			LatchedBurstEnd[gi]         <= 1'b0;
			LatchedFirstWord[gi]        <= 1'b0;
		end
		else if(Load[gi]) begin
			LatchedAddress[gi*AW +: AW] <= ReqAddress[gi*AW +: AW];
			LatchedBurst[gi]            <= ReqBurst[gi];
			LatchedBurstEnd[gi]         <= ReqBurstEnd[gi];
			LatchedFirstWord[gi]        <= ReqFirstWord[gi];
		end
		else begin
			LatchedAddress[gi*AW +: AW] <= LatchedAddress[gi*AW +: AW];
			LatchedBurst[gi]            <= LatchedBurst[gi];
			LatchedBurstEnd[gi]         <= LatchedBurstEnd[gi];
			LatchedFirstWord[gi]        <= LatchedFirstWord[gi];
		end

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			HeldData[gi*DW +: DW] <= {DW{1'b0}};
		else if(Freeing[gi])
			HeldData[gi*DW +: DW] <= MemData;
		else
			HeldData[gi*DW +: DW] <= HeldData[gi*DW +: DW];

		end

		// live on the Ready edge, then the held copy until the next answer
		assign ReqData[gi*DW +: DW] = Freeing[gi] ? MemData : HeldData[gi*DW +: DW];

	end
endgenerate

endmodule
