`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_PortPool
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    The channel pool: N cores, each with a low (_L) and a high
//                 (_H) lane, share two memory channels (_A, _B), one MC_Port
//                 each with 2N requesters. Cores 0..SPLIT-1 are on channel A,
//                 the rest on channel B (contiguous halves keep a channel's
//                 traffic physically local).
//                 MERGE: when both lanes of a core strobe the same address with
//                 the same Burst and BurstEnd, only the low lane's request goes
//                 out and its answer is delivered to both lanes. A burst is one
//                 strobe PER WORD, each answered by its own Ready (BurstEnd ends
//                 an eight-word group, not the transfer), so burst words merge
//                 like any other. The lanes run in lockstep and the controller
//                 is a Mealy machine, so the next pair arrives on the edge the
//                 merged answer lands: Accept must also fire on that edge
//                 (BACK-TO-BACK MERGES), or the high lane waits for ever.
//                 There is no "was the low strobe granted?" test: both lanes
//                 are on the same port, so it would be a combinational loop;
//                 an ungranted strobe is latched and replayed, never dropped.
//                 The merged word is held after Ready (GEMA writes MemData into
//                 a BRAM after the edge): on the landing edge the live word,
//                 then MergeData until the high lane's next own Ready.
//                 The merged answer is recognised by the low lane's Ready alone
//                 (sound: one request in flight per requester).
//                 XDISPATCH: 1 = cross-channel dispatch. A free strobe goes to
//                 its home channel, or straight to the other one when home
//                 cannot issue on this edge and the other can; if the channel
//                 it went to does not grant it, it is offered to the other
//                 channel one cycle later from a register (steal late).
//                 Exclusive: channel B (EXCLUDE) avoids what A owns and every
//                 requester A could grant on this edge (from registered state
//                 only, so B does not wait for A's arbitration), A avoids what
//                 B owns, and a latched copy in the losing port is cancelled,
//                 so a request reaches DRAM exactly once. Owned:
//                 set on a grant, cleared on its answer. Affinity: after a
//                 grant with BurstEnd = 0 the following Burst = 1 words go only
//                 to that channel until a BurstEnd = 1 word is granted; a high
//                 lane folded into the low lane inherits its channel. The
//                 answer comes from the channel that served it and is held
//                 from that channel (FromB) until the next one.
//                 Removed 2026-11-29 (NC=3/4/5, L=101..4096, no gain anywhere):
//                 the answer-address compare ANSCHK (no clock effect), the
//                 request register REQREG (+3,311..+12,998 clocks) and the
//                 registered high-lane offer LOOKAHEAD (+56..+1,435 clocks).
//
// Dependencies:   MC_Port, MC_Mux
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_PortPool
	#(parameter N         = 4,
	  parameter AW        = 25,
	  parameter DW        = 66,
	  parameter XDISPATCH = 0)
	 (input                 Clk,
	  input                 Reset,
	  input      [N*AW-1:0] Address_L,
	  input      [N-1:0]    Read_L,
	  input      [N-1:0]    Burst_L,
	  input      [N-1:0]    BurstEnd_L,
	  output     [N-1:0]    Ready_L,
	  output     [N*DW-1:0] Data_L,
	  input      [N*AW-1:0] Address_H,
	  input      [N-1:0]    Read_H,
	  input      [N-1:0]    Burst_H,
	  input      [N-1:0]    BurstEnd_H,
	  output     [N-1:0]    Ready_H,
	  output     [N*DW-1:0] Data_H,
	  output     [AW-1:0]   Address_A,
	  output                Read_A,
	  output                Burst_A,
	  output                BurstEnd_A,
	  input                 Ready_A,
	  input      [DW-1:0]   Data_A,
	  output     [AW-1:0]   Address_B,
	  output                Read_B,
	  output                Burst_B,
	  output                BurstEnd_B,
	  input                 Ready_B,
	  input      [DW-1:0]   Data_B,
	  output     [N-1:0]    Merged
    );

localparam R = 2*N;                // requesters per channel port (2g = low lane, 2g+1 = high lane)

// per-requester request vectors as each channel port sees them
wire [R*AW-1:0] ReqAddress_A;
wire [R*AW-1:0] ReqAddress_B;
wire [R-1:0]    ReqRead_A;
wire [R-1:0]    ReqRead_B;
wire [R-1:0]    ReqBurst_A;
wire [R-1:0]    ReqBurst_B;
wire [R-1:0]    ReqBurstEnd_A;
wire [R-1:0]    ReqBurstEnd_B;
wire [R-1:0]    ReqReady_A;
wire [R-1:0]    ReqReady_B;
wire [R*DW-1:0] ReqData_A;
wire [R*DW-1:0] ReqData_B;
wire [R-1:0]    Grant_A;
wire [R-1:0]    Grant_B;
// XDISPATCH: which requester has a request in flight on which channel
wire [R-1:0]    Owned_A;
wire [R-1:0]    Owned_B;
// what channel A could grant this edge, from registers only
wire [R-1:0]    StealOffer_A;       // the late copies offered to channel A (registered)
wire [R-1:0]    Waiting_A;          // latched in channel A, not yet issued
wire            CanIssue_A;
wire            CanIssue_B;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores

		localparam integer RL    = 2*gi;        // low lane requester
		localparam integer RH    = 2*gi + 1;    // high lane requester
		localparam integer SPLIT = (N + 1) / 2; // first core on channel B
		localparam integer ONA   = (gi < SPLIT) ? 1 : 0;

		reg           FromB_L;          // the lane's last answer came from channel B
		reg           FromB_H;
		reg           MergePending;     // the high lane is folded into the low lane's request
		reg           MergeValid;       // MergeData holds the high lane's word
		reg  [DW-1:0] MergeData;

		wire          Same;
		wire          LaneReady_L;
		wire          LaneReady_H;
		wire [DW-1:0] LaneData_L;
		wire [DW-1:0] LaneData_H;
		wire          MergeDone;        // the merged answer lands this edge
		wire          Accept;
		wire          Offer_H;

		assign Same = Read_L[gi] & Read_H[gi]
		            & (Address_L[gi*AW +: AW] == Address_H[gi*AW +: AW])
		            & (Burst_L[gi]    == Burst_H[gi])
		            & (BurstEnd_L[gi] == BurstEnd_H[gi]);

		// where this core's answers come from (XDISPATCH: either channel, never both)
		assign LaneReady_L = (XDISPATCH != 0) ? (ReqReady_A[RL] | ReqReady_B[RL])
		                   : (ONA ? ReqReady_A[RL] : ReqReady_B[RL]);
		assign LaneReady_H = (XDISPATCH != 0) ? (ReqReady_A[RH] | ReqReady_B[RH])
		                   : (ONA ? ReqReady_A[RH] : ReqReady_B[RH]);
		assign LaneData_L  = (XDISPATCH != 0)
		                   ? (ReqReady_A[RL] ? ReqData_A[RL*DW +: DW]
		                    : ReqReady_B[RL] ? ReqData_B[RL*DW +: DW]
		                    : FromB_L        ? ReqData_B[RL*DW +: DW] : ReqData_A[RL*DW +: DW])
		                   : (ONA ? ReqData_A[RL*DW +: DW] : ReqData_B[RL*DW +: DW]);
		assign LaneData_H  = (XDISPATCH != 0)
		                   ? (ReqReady_A[RH] ? ReqData_A[RH*DW +: DW]
		                    : ReqReady_B[RH] ? ReqData_B[RH*DW +: DW]
		                    : FromB_H        ? ReqData_B[RH*DW +: DW] : ReqData_A[RH*DW +: DW])
		                   : (ONA ? ReqData_A[RH*DW +: DW] : ReqData_B[RH*DW +: DW]);

		assign MergeDone = MergePending & LaneReady_L;
		// BACK-TO-BACK MERGES: a new pair is accepted on the edge the last one completes
		assign Accept    = Same & (~MergePending | MergeDone);
		// the high lane is withheld while its word is fetched for it, but not on
		// the edge that fetch completes
		assign Offer_H   = Read_H[gi] & ~(Accept | (MergePending & ~MergeDone));

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			FromB_L <= 1'b0;
		else if(ReqReady_B[RL])
			FromB_L <= 1'b1;
		else if(ReqReady_A[RL])
			FromB_L <= 1'b0;
		else
			FromB_L <= FromB_L;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			FromB_H <= 1'b0;
		else if(ReqReady_B[RH])
			FromB_H <= 1'b1;
		else if(ReqReady_A[RH])
			FromB_H <= 1'b0;
		else
			FromB_H <= FromB_H;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergePending <= 1'b0;
		else if(Accept)
			MergePending <= 1'b1;
		else if(MergeDone)
			MergePending <= 1'b0;
		else
			MergePending <= MergePending;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergeValid <= 1'b0;
		else if(MergeDone)
			MergeValid <= 1'b1;
		else if(LaneReady_H)
			MergeValid <= 1'b0;
		else
			MergeValid <= MergeValid;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MergeData <= {DW{1'b0}};
		else if(MergeDone)
			MergeData <= LaneData_L;
		else
			MergeData <= MergeData;

		end

		if (XDISPATCH != 0) begin : CrossDispatch

			reg          OwnA_L;            // in flight on channel A / B
			reg          OwnB_L;
			reg          OwnA_H;
			reg          OwnB_H;
			reg          GroupOpen_L;       // a burst group is open ...
			reg          GroupOnB_L;        // ... on channel B (else A)
			reg          GroupOpen_H;
			reg          GroupOnB_H;
			reg          StealRead_L;       // the late copy offered to the other channel
			reg [AW-1:0] StealAddress_L;
			reg          StealBurst_L;
			reg          StealBurstEnd_L;
			reg          StealRead_H;
			reg [AW-1:0] StealAddress_H;
			reg          StealBurst_H;
			reg          StealBurstEnd_H;

			wire         GrantA_L;
			wire         GrantB_L;
			wire         GrantA_H;
			wire         GrantB_H;
			wire         Inherit_H;
			wire         Bound_L;
			wire         Bound_H;
			wire         SentGrant_L;
			wire         SentGrant_H;
			wire         ToA_L;
			wire         ToB_L;
			wire         ToA_H;
			wire         ToB_H;
			wire         StealToA_L;
			wire         StealToB_L;
			wire         StealToA_H;
			wire         StealToB_H;
			wire         SendA_L;           // where the live strobe goes (1 = channel A)
			wire         SendA_H;
			reg          StealOnA_L;        // the late copy goes to the channel the strobe did not
			reg          StealOnA_H;

			assign GrantA_L    = Grant_A[RL];
			assign GrantB_L    = Grant_B[RL];
			assign GrantA_H    = Grant_A[RH];
			assign GrantB_H    = Grant_B[RH];
			// the low lane's grant of a strobe the high lane was folded into:
			// the high lane's group continues on that channel
			assign Inherit_H   = (Accept | (MergePending & ~MergeDone)) & (GrantA_L | GrantB_L);
			// a Burst = 1 word of an open group may go only where its group is
			assign Bound_L     = Burst_L[gi] & GroupOpen_L;
			assign Bound_H     = Burst_H[gi]    & GroupOpen_H;
			// a free strobe goes to its home channel, or straight to the other one when
			// home cannot issue on this edge and the other can (study review_fgema_poolbal,
			// 2026-12-02: -0.4 .. -1.8 % clocks at NC=3/4/5, L=1024)
			assign SendA_L     = Bound_L ? ~GroupOnB_L
			                   : (ONA != 0) ? ~(~CanIssue_A & CanIssue_B) : (CanIssue_A & ~CanIssue_B);
			assign SendA_H     = Bound_H ? ~GroupOnB_H
			                   : (ONA != 0) ? ~(~CanIssue_A & CanIssue_B) : (CanIssue_A & ~CanIssue_B);
			assign SentGrant_L = SendA_L ? GrantA_L : GrantB_L;
			assign SentGrant_H = SendA_H ? GrantA_H : GrantB_H;
			assign ToA_L       =  SendA_L;
			assign ToB_L       = ~SendA_L;
			assign ToA_H       =  SendA_H;
			assign ToB_H       = ~SendA_H;
			assign StealToA_L  = StealRead_L &  StealOnA_L;
			assign StealToB_L  = StealRead_L & ~StealOnA_L;
			assign StealToA_H  = StealRead_H &  StealOnA_H;
			assign StealToB_H  = StealRead_H & ~StealOnA_H;

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealOnA_L <= 1'b0;
			else if(Read_L[gi])
				StealOnA_L <= ~SendA_L;
			else
				StealOnA_L <= StealOnA_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealOnA_H <= 1'b0;
			else if(Offer_H)
				StealOnA_H <= ~SendA_H;
			else
				StealOnA_H <= StealOnA_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnA_L <= 1'b0;
			else if(GrantA_L)
				OwnA_L <= 1'b1;
			else if(ReqReady_A[RL])
				OwnA_L <= 1'b0;
			else
				OwnA_L <= OwnA_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnB_L <= 1'b0;
			else if(GrantB_L)
				OwnB_L <= 1'b1;
			else if(ReqReady_B[RL])
				OwnB_L <= 1'b0;
			else
				OwnB_L <= OwnB_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnA_H <= 1'b0;
			else if(GrantA_H)
				OwnA_H <= 1'b1;
			else if(ReqReady_A[RH])
				OwnA_H <= 1'b0;
			else
				OwnA_H <= OwnA_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				OwnB_H <= 1'b0;
			else if(GrantB_H)
				OwnB_H <= 1'b1;
			else if(ReqReady_B[RH])
				OwnB_H <= 1'b0;
			else
				OwnB_H <= OwnB_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				GroupOpen_L <= 1'b0;
				GroupOnB_L  <= 1'b0;
			end
			else if(GrantA_L) begin
				GroupOpen_L <= ~BurstEnd_A;
				GroupOnB_L  <= 1'b0;
			end
			else if(GrantB_L) begin
				GroupOpen_L <= ~BurstEnd_B;
				GroupOnB_L  <= 1'b1;
			end
			else begin
				GroupOpen_L <= GroupOpen_L;
				GroupOnB_L  <= GroupOnB_L;
			end

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				GroupOpen_H <= 1'b0;
				GroupOnB_H  <= 1'b0;
			end
			else if(GrantA_H) begin
				GroupOpen_H <= ~BurstEnd_A;
				GroupOnB_H  <= 1'b0;
			end
			else if(GrantB_H) begin
				GroupOpen_H <= ~BurstEnd_B;
				GroupOnB_H  <= 1'b1;
			end
			else if(Inherit_H) begin
				GroupOpen_H <= ~(GrantA_L ? BurstEnd_A : BurstEnd_B);
				GroupOnB_H  <= GrantB_L;
			end
			else begin
				GroupOpen_H <= GroupOpen_H;
				GroupOnB_H  <= GroupOnB_H;
			end

			end

			// steal offer: a free (not group-bound) strobe that the channel it
			// went to did not grant on its own edge
			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_L <= 1'b0;
			else
				StealRead_L <= Read_L[gi] & ~Bound_L & ~SentGrant_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_H <= 1'b0;
			else
				StealRead_H <= Offer_H & ~Bound_H & ~SentGrant_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				StealAddress_L  <= {AW{1'b0}};
				StealBurst_L    <= 1'b0;
				StealBurstEnd_L <= 1'b0;
			end
			else if(Read_L[gi]) begin
				StealAddress_L  <= Address_L[gi*AW +: AW];
				StealBurst_L    <= Burst_L[gi];
				StealBurstEnd_L <= BurstEnd_L[gi];
			end
			else begin
				StealAddress_L  <= StealAddress_L;
				StealBurst_L    <= StealBurst_L;
				StealBurstEnd_L <= StealBurstEnd_L;
			end

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				StealAddress_H  <= {AW{1'b0}};
				StealBurst_H    <= 1'b0;
				StealBurstEnd_H <= 1'b0;
			end
			else if(Offer_H) begin
				StealAddress_H  <= Address_H[gi*AW +: AW];
				StealBurst_H    <= Burst_H[gi];
				StealBurstEnd_H <= BurstEnd_H[gi];
			end
			else begin
				StealAddress_H  <= StealAddress_H;
				StealBurst_H    <= StealBurst_H;
				StealBurstEnd_H <= StealBurstEnd_H;
			end

			end

			assign Owned_A[RL] = OwnA_L;
			assign Owned_B[RL] = OwnB_L;
			assign Owned_A[RH] = OwnA_H;
			assign Owned_B[RH] = OwnB_H;
			assign StealOffer_A[RL] = StealToA_L;
			assign StealOffer_A[RH] = StealToA_H;

			// live strobe: to its group's channel if bound, otherwise home;
			// the late copy: to the non-home channel
			assign ReqRead_A[RL] = (Read_L[gi] & ToA_L) | StealToA_L;
			assign ReqRead_B[RL] = (Read_L[gi] & ToB_L) | StealToB_L;
			assign ReqRead_A[RH] = (Offer_H    & ToA_H) | StealToA_H;
			assign ReqRead_B[RH] = (Offer_H    & ToB_H) | StealToB_H;
			assign ReqAddress_A[RL*AW +: AW] = StealToA_L ? StealAddress_L : Address_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = StealToB_L ? StealAddress_L : Address_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = StealToA_H ? StealAddress_H : Address_H[gi*AW +: AW];
			assign ReqAddress_B[RH*AW +: AW] = StealToB_H ? StealAddress_H : Address_H[gi*AW +: AW];
			assign ReqBurst_A[RL]    = StealToA_L ? StealBurst_L    : Burst_L[gi];
			assign ReqBurst_B[RL]    = StealToB_L ? StealBurst_L    : Burst_L[gi];
			assign ReqBurst_A[RH]    = StealToA_H ? StealBurst_H    : Burst_H[gi];
			assign ReqBurst_B[RH]    = StealToB_H ? StealBurst_H    : Burst_H[gi];
			assign ReqBurstEnd_A[RL] = StealToA_L ? StealBurstEnd_L : BurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = StealToB_L ? StealBurstEnd_L : BurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = StealToA_H ? StealBurstEnd_H : BurstEnd_H[gi];
			assign ReqBurstEnd_B[RH] = StealToB_H ? StealBurstEnd_H : BurstEnd_H[gi];
		end
		else begin : StaticSplit
			assign Owned_A[RL] = 1'b0;
			assign Owned_B[RL] = 1'b0;
			assign Owned_A[RH] = 1'b0;
			assign Owned_B[RH] = 1'b0;
			assign StealOffer_A[RL] = 1'b0;
			assign StealOffer_A[RH] = 1'b0;
			assign ReqRead_A[RL] = ONA ? Read_L[gi] : 1'b0;
			assign ReqRead_B[RL] = ONA ? 1'b0 : Read_L[gi];
			assign ReqRead_A[RH] = ONA ? Offer_H : 1'b0;
			assign ReqRead_B[RH] = ONA ? 1'b0 : Offer_H;
			assign ReqAddress_A[RL*AW +: AW] = Address_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = Address_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = Address_H[gi*AW +: AW];
			assign ReqAddress_B[RH*AW +: AW] = Address_H[gi*AW +: AW];
			assign ReqBurst_A[RL]    = Burst_L[gi];
			assign ReqBurst_B[RL]    = Burst_L[gi];
			assign ReqBurst_A[RH]    = Burst_H[gi];
			assign ReqBurst_B[RH]    = Burst_H[gi];
			assign ReqBurstEnd_A[RL] = BurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = BurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = BurstEnd_H[gi];
			assign ReqBurstEnd_B[RH] = BurstEnd_H[gi];
		end

		assign Ready_L[gi]           = LaneReady_L;
		assign Data_L[gi*DW +: DW]   = LaneData_L;
		assign Ready_H[gi]           = MergePending ? MergeDone : LaneReady_H;
		// the merged word only on the edge it lands, then the held copy until
		// the high lane's own next Ready
		assign Data_H[gi*DW +: DW]   = MergeDone                   ? LaneData_L
		                             : (MergeValid & ~LaneReady_H) ? MergeData
		                                                           : LaneData_H;
		assign Merged[gi]            = MergeDone;

	end
endgenerate

// channel A arbitrates first and only avoids what channel B owns
MC_Port #(.N(R), .AW(AW), .DW(DW), .EXCLUDE(XDISPATCH)) ChannelA
	(.Clk(Clk),
	 .Reset(Reset),
	 .ReqAddress(ReqAddress_A),
	 .ReqRead(ReqRead_A),
	 .ReqBurst(ReqBurst_A),
	 .ReqBurstEnd(ReqBurstEnd_A),
	 .ReqReady(ReqReady_A),
	 .ReqData(ReqData_A),
	 .MemAddress(Address_A),
	 .MemRead(Read_A),
	 .MemBurst(Burst_A),
	 .MemBurstEnd(BurstEnd_A),
	 .MemReady(Ready_A),
	 .MemData(Data_A),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? Owned_B : {R{1'b0}}),
	 .Grant(Grant_A),
	 .Waiting(Waiting_A),
	 .CanIssue(CanIssue_A));

// channel B avoids whatever channel A owns and, instead of channel A's grant on
// this edge (that waited for A's whole arbitration: the critical path at
// POOL=2, 2026-12-01, study review_fgema_reqreg), B avoids every requester A COULD grant this
// edge: A can issue and holds a latched copy of it, or its late copy is offered
// to A. A strobe live at A is never pending at B (one request per requester),
// so this covers every grant of A. B then never takes what A might; at worst a
// steal waits one clock, when A could issue but chose another requester.
wire [R-1:0] PeerGrant_B = Owned_A | ({R{CanIssue_A}} & (Waiting_A | StealOffer_A));

MC_Port #(.N(R), .AW(AW), .DW(DW), .EXCLUDE(XDISPATCH)) ChannelB
	(.Clk(Clk),
	 .Reset(Reset),
	 .ReqAddress(ReqAddress_B),
	 .ReqRead(ReqRead_B),
	 .ReqBurst(ReqBurst_B),
	 .ReqBurstEnd(ReqBurstEnd_B),
	 .ReqReady(ReqReady_B),
	 .ReqData(ReqData_B),
	 .MemAddress(Address_B),
	 .MemRead(Read_B),
	 .MemBurst(Burst_B),
	 .MemBurstEnd(BurstEnd_B),
	 .MemReady(Ready_B),
	 .MemData(Data_B),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? PeerGrant_B : {R{1'b0}}),
	 .Grant(Grant_B),
	 .Waiting(),
	 .CanIssue(CanIssue_B));

endmodule
