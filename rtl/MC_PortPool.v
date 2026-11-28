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
//                 ANSCHK: 1 = the merged answer is recognised by comparing the
//                 answered address with the one held; 0 = trust the port's
//                 per-requester Ready (sound: one request in flight per
//                 requester; removes a wide mux and compare from the longest
//                 path).
//                 REQREG: 1 = one register stage on the request side (address,
//                 strobe, Burst, BurstEnd of both lanes); answers are not
//                 delayed. Protocol-safe because a core never strobes again
//                 before its Ready. Measured +9.4% cycles at NC=8, kept off.
//                 XDISPATCH: 1 = cross-channel dispatch. Each requester keeps
//                 its home channel (home first) and is offered to the other
//                 channel one cycle later from a register only if home did not
//                 grant it (steal late). Exclusive: channel A arbitrates first,
//                 channel B (EXCLUDE) avoids A's grant and what A owns, A
//                 avoids what B owns, and a latched copy in the losing port is
//                 cancelled, so a request reaches DRAM exactly once. Owned:
//                 set on a grant, cleared on its answer. Affinity: after a
//                 grant with BurstEnd = 0 the following Burst = 1 words go only
//                 to that channel until a BurstEnd = 1 word is granted; a high
//                 lane folded into the low lane inherits its channel. The
//                 answer comes from the channel that served it and is held
//                 from that channel (FromB) until the next one.
//                 LOOKAHEAD: 1 = the L/H compare no longer feeds the grant: an
//                 unfolded high-lane strobe is offered one cycle later from a
//                 register (+1 cycle per unmerged high-lane request; merged
//                 pairs cost nothing).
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
	  parameter ANSCHK    = 1,
	  parameter REQREG    = 0,
	  parameter XDISPATCH = 0,
	  parameter LOOKAHEAD = 0)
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
	  output                FirstWord_A,
	  input                 Ready_A,
	  input      [DW-1:0]   Data_A,
	  output     [AW-1:0]   Address_B,
	  output                Read_B,
	  output                Burst_B,
	  output                BurstEnd_B,
	  output                FirstWord_B,
	  input                 Ready_B,
	  input      [DW-1:0]   Data_B,
	  output     [N-1:0]    Merged
    );

localparam R = 2*N;                // requesters per channel port (2g = low lane, 2g+1 = high lane)

// the request side as the pool sees it (registered when REQREG = 1)
wire [N*AW-1:0] PoolAddress_L;
wire [N-1:0]    PoolRead_L;
wire [N-1:0]    PoolBurst_L;
wire [N-1:0]    PoolBurstEnd_L;
wire [N*AW-1:0] PoolAddress_H;
wire [N-1:0]    PoolRead_H;
wire [N-1:0]    PoolBurst_H;
wire [N-1:0]    PoolBurstEnd_H;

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
wire [AW-1:0]   AnswerAddress_A;
wire [AW-1:0]   AnswerAddress_B;
// XDISPATCH: which requester has a request in flight on which channel
wire [R-1:0]    Owned_A;
wire [R-1:0]    Owned_B;

generate
	if (REQREG != 0) begin : RequestRegister

		reg [N*AW-1:0] Address_L_Q;
		reg [N-1:0]    Read_L_Q;
		reg [N-1:0]    Burst_L_Q;
		reg [N-1:0]    BurstEnd_L_Q;
		reg [N*AW-1:0] Address_H_Q;
		reg [N-1:0]    Read_H_Q;
		reg [N-1:0]    Burst_H_Q;
		reg [N-1:0]    BurstEnd_H_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			Address_L_Q  <= {(N*AW){1'b0}};
			Read_L_Q     <= {N{1'b0}};
			Burst_L_Q    <= {N{1'b0}};
			BurstEnd_L_Q <= {N{1'b0}};
		end
		else begin
			Address_L_Q  <= Address_L;
			Read_L_Q     <= Read_L;
			Burst_L_Q    <= Burst_L;
			BurstEnd_L_Q <= BurstEnd_L;
		end

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset) begin
			Address_H_Q  <= {(N*AW){1'b0}};
			Read_H_Q     <= {N{1'b0}};
			Burst_H_Q    <= {N{1'b0}};
			BurstEnd_H_Q <= {N{1'b0}};
		end
		else begin
			Address_H_Q  <= Address_H;
			Read_H_Q     <= Read_H;
			Burst_H_Q    <= Burst_H;
			BurstEnd_H_Q <= BurstEnd_H;
		end

		end

		assign PoolAddress_L  = Address_L_Q;
		assign PoolRead_L     = Read_L_Q;
		assign PoolBurst_L    = Burst_L_Q;
		assign PoolBurstEnd_L = BurstEnd_L_Q;
		assign PoolAddress_H  = Address_H_Q;
		assign PoolRead_H     = Read_H_Q;
		assign PoolBurst_H    = Burst_H_Q;
		assign PoolBurstEnd_H = BurstEnd_H_Q;
	end
	else begin : NoRequestRegister
		assign PoolAddress_L  = Address_L;
		assign PoolRead_L     = Read_L;
		assign PoolBurst_L    = Burst_L;
		assign PoolBurstEnd_L = BurstEnd_L;
		assign PoolAddress_H  = Address_H;
		assign PoolRead_H     = Read_H;
		assign PoolBurst_H    = Burst_H;
		assign PoolBurstEnd_H = BurstEnd_H;
	end
endgenerate

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores

		localparam integer RL    = 2*gi;        // low lane requester
		localparam integer RH    = 2*gi + 1;    // high lane requester
		localparam integer SPLIT = (N + 1) / 2; // first core on channel B
		localparam integer ONA   = (gi < SPLIT) ? 1 : 0;
		localparam integer CHK   = (ANSCHK != 0) ? 1 : 0;

		reg           FromB_L;          // the lane's last answer came from channel B
		reg           FromB_H;
		reg           MergePending;     // the high lane is folded into the low lane's request
		reg  [AW-1:0] MergeAddress;
		reg           MergeValid;       // MergeData holds the high lane's word
		reg  [DW-1:0] MergeData;

		wire          Same;
		wire          LaneReady_L;
		wire          LaneReady_H;
		wire [DW-1:0] LaneData_L;
		wire [DW-1:0] LaneData_H;
		wire [AW-1:0] AnswerAddress;
		wire          MergeDone;        // the merged answer lands this edge
		wire          Accept;
		wire          Offer_H;
		wire          OfferRead_H;      // the high lane's request as the ports see it
		wire [AW-1:0] OfferAddress_H;
		wire          OfferBurst_H;
		wire          OfferBurstEnd_H;

		assign Same = PoolRead_L[gi] & PoolRead_H[gi]
		            & (PoolAddress_L[gi*AW +: AW] == PoolAddress_H[gi*AW +: AW])
		            & (PoolBurst_L[gi]    == PoolBurst_H[gi])
		            & (PoolBurstEnd_L[gi] == PoolBurstEnd_H[gi]);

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
		assign AnswerAddress = (XDISPATCH != 0) ? (ReqReady_B[RL] ? AnswerAddress_B : AnswerAddress_A)
		                     : (ONA ? AnswerAddress_A : AnswerAddress_B);

		assign MergeDone = MergePending & LaneReady_L & ((CHK == 0) | (AnswerAddress == MergeAddress));
		// BACK-TO-BACK MERGES: a new pair is accepted on the edge the last one completes
		assign Accept    = Same & (~MergePending | MergeDone);
		// the high lane is withheld while its word is fetched for it, but not on
		// the edge that fetch completes
		assign Offer_H   = PoolRead_H[gi] & ~(Accept | (MergePending & ~MergeDone));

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
			MergeAddress <= {AW{1'b0}};
		else if(Accept)
			MergeAddress <= PoolAddress_L[gi*AW +: AW];
		else
			MergeAddress <= MergeAddress;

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

		if (LOOKAHEAD != 0) begin : LookAhead

			// the fold decision only loads registers; an unfolded high-lane
			// strobe is offered one cycle later from here
			reg          LookRead_H;
			reg [AW-1:0] LookAddress_H;
			reg          LookBurst_H;
			reg          LookBurstEnd_H;

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				LookRead_H <= 1'b0;
			else
				LookRead_H <= Offer_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				LookAddress_H  <= {AW{1'b0}};
				LookBurst_H    <= 1'b0;
				LookBurstEnd_H <= 1'b0;
			end
			else if(PoolRead_H[gi]) begin
				LookAddress_H  <= PoolAddress_H[gi*AW +: AW];
				LookBurst_H    <= PoolBurst_H[gi];
				LookBurstEnd_H <= PoolBurstEnd_H[gi];
			end
			else begin
				LookAddress_H  <= LookAddress_H;
				LookBurst_H    <= LookBurst_H;
				LookBurstEnd_H <= LookBurstEnd_H;
			end

			end

			assign OfferRead_H     = LookRead_H;
			assign OfferAddress_H  = LookAddress_H;
			assign OfferBurst_H    = LookBurst_H;
			assign OfferBurstEnd_H = LookBurstEnd_H;
		end
		else begin : NoLookAhead
			assign OfferRead_H     = Offer_H;
			assign OfferAddress_H  = PoolAddress_H[gi*AW +: AW];
			assign OfferBurst_H    = PoolBurst_H[gi];
			assign OfferBurstEnd_H = PoolBurstEnd_H[gi];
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
			reg          StealRead_L;       // the late copy offered to the non-home channel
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
			wire         HomeGrant_L;
			wire         HomeGrant_H;
			wire         ToA_L;
			wire         ToB_L;
			wire         ToA_H;
			wire         ToB_H;
			wire         StealToA_L;
			wire         StealToB_L;
			wire         StealToA_H;
			wire         StealToB_H;

			assign GrantA_L    = Grant_A[RL];
			assign GrantB_L    = Grant_B[RL];
			assign GrantA_H    = Grant_A[RH];
			assign GrantB_H    = Grant_B[RH];
			// the low lane's grant of a strobe the high lane was folded into:
			// the high lane's group continues on that channel
			assign Inherit_H   = (Accept | (MergePending & ~MergeDone)) & (GrantA_L | GrantB_L);
			// a Burst = 1 word of an open group may go only where its group is
			assign Bound_L     = PoolBurst_L[gi] & GroupOpen_L;
			assign Bound_H     = OfferBurst_H    & GroupOpen_H;
			assign HomeGrant_L = ONA ? GrantA_L : GrantB_L;
			assign HomeGrant_H = ONA ? GrantA_H : GrantB_H;
			assign ToA_L       = Bound_L ? ~GroupOnB_L : (ONA != 0);
			assign ToB_L       = Bound_L ?  GroupOnB_L : (ONA == 0);
			assign ToA_H       = Bound_H ? ~GroupOnB_H : (ONA != 0);
			assign ToB_H       = Bound_H ?  GroupOnB_H : (ONA == 0);
			assign StealToA_L  = StealRead_L & (ONA == 0);
			assign StealToB_L  = StealRead_L & (ONA != 0);
			assign StealToA_H  = StealRead_H & (ONA == 0);
			assign StealToB_H  = StealRead_H & (ONA != 0);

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

			// steal offer: a free (not group-bound) strobe that its home
			// channel did not grant on its own edge
			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_L <= 1'b0;
			else
				StealRead_L <= PoolRead_L[gi] & ~Bound_L & ~HomeGrant_L;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset)
				StealRead_H <= 1'b0;
			else
				StealRead_H <= OfferRead_H & ~Bound_H & ~HomeGrant_H;

			end

			always @ (posedge Clk, posedge Reset) begin

			if(Reset) begin
				StealAddress_L  <= {AW{1'b0}};
				StealBurst_L    <= 1'b0;
				StealBurstEnd_L <= 1'b0;
			end
			else if(PoolRead_L[gi]) begin
				StealAddress_L  <= PoolAddress_L[gi*AW +: AW];
				StealBurst_L    <= PoolBurst_L[gi];
				StealBurstEnd_L <= PoolBurstEnd_L[gi];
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
			else if(OfferRead_H) begin
				StealAddress_H  <= OfferAddress_H;
				StealBurst_H    <= OfferBurst_H;
				StealBurstEnd_H <= OfferBurstEnd_H;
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

			// live strobe: to its group's channel if bound, otherwise home;
			// the late copy: to the non-home channel
			assign ReqRead_A[RL] = (PoolRead_L[gi] & ToA_L) | StealToA_L;
			assign ReqRead_B[RL] = (PoolRead_L[gi] & ToB_L) | StealToB_L;
			assign ReqRead_A[RH] = (OfferRead_H    & ToA_H) | StealToA_H;
			assign ReqRead_B[RH] = (OfferRead_H    & ToB_H) | StealToB_H;
			assign ReqAddress_A[RL*AW +: AW] = StealToA_L ? StealAddress_L : PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = StealToB_L ? StealAddress_L : PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = StealToA_H ? StealAddress_H : OfferAddress_H;
			assign ReqAddress_B[RH*AW +: AW] = StealToB_H ? StealAddress_H : OfferAddress_H;
			assign ReqBurst_A[RL]    = StealToA_L ? StealBurst_L    : PoolBurst_L[gi];
			assign ReqBurst_B[RL]    = StealToB_L ? StealBurst_L    : PoolBurst_L[gi];
			assign ReqBurst_A[RH]    = StealToA_H ? StealBurst_H    : OfferBurst_H;
			assign ReqBurst_B[RH]    = StealToB_H ? StealBurst_H    : OfferBurst_H;
			assign ReqBurstEnd_A[RL] = StealToA_L ? StealBurstEnd_L : PoolBurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = StealToB_L ? StealBurstEnd_L : PoolBurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = StealToA_H ? StealBurstEnd_H : OfferBurstEnd_H;
			assign ReqBurstEnd_B[RH] = StealToB_H ? StealBurstEnd_H : OfferBurstEnd_H;
		end
		else begin : StaticSplit
			assign Owned_A[RL] = 1'b0;
			assign Owned_B[RL] = 1'b0;
			assign Owned_A[RH] = 1'b0;
			assign Owned_B[RH] = 1'b0;
			assign ReqRead_A[RL] = ONA ? PoolRead_L[gi] : 1'b0;
			assign ReqRead_B[RL] = ONA ? 1'b0 : PoolRead_L[gi];
			assign ReqRead_A[RH] = ONA ? OfferRead_H : 1'b0;
			assign ReqRead_B[RH] = ONA ? 1'b0 : OfferRead_H;
			assign ReqAddress_A[RL*AW +: AW] = PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_B[RL*AW +: AW] = PoolAddress_L[gi*AW +: AW];
			assign ReqAddress_A[RH*AW +: AW] = OfferAddress_H;
			assign ReqAddress_B[RH*AW +: AW] = OfferAddress_H;
			assign ReqBurst_A[RL]    = PoolBurst_L[gi];
			assign ReqBurst_B[RL]    = PoolBurst_L[gi];
			assign ReqBurst_A[RH]    = OfferBurst_H;
			assign ReqBurst_B[RH]    = OfferBurst_H;
			assign ReqBurstEnd_A[RL] = PoolBurstEnd_L[gi];
			assign ReqBurstEnd_B[RL] = PoolBurstEnd_L[gi];
			assign ReqBurstEnd_A[RH] = OfferBurstEnd_H;
			assign ReqBurstEnd_B[RH] = OfferBurstEnd_H;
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
	 .ReqFirstWord({R{1'b0}}),
	 .ReqReady(ReqReady_A),
	 .ReqData(ReqData_A),
	 .MemAddress(Address_A),
	 .MemRead(Read_A),
	 .MemBurst(Burst_A),
	 .MemBurstEnd(BurstEnd_A),
	 .MemFirstWord(FirstWord_A),
	 .MemReady(Ready_A),
	 .MemData(Data_A),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? Owned_B : {R{1'b0}}),
	 .Grant(Grant_A),
	 .AnswerAddress(AnswerAddress_A));

// channel B avoids channel A's grant this edge and whatever channel A owns
MC_Port #(.N(R), .AW(AW), .DW(DW), .EXCLUDE(XDISPATCH)) ChannelB
	(.Clk(Clk),
	 .Reset(Reset),
	 .ReqAddress(ReqAddress_B),
	 .ReqRead(ReqRead_B),
	 .ReqBurst(ReqBurst_B),
	 .ReqBurstEnd(ReqBurstEnd_B),
	 .ReqFirstWord({R{1'b0}}),
	 .ReqReady(ReqReady_B),
	 .ReqData(ReqData_B),
	 .MemAddress(Address_B),
	 .MemRead(Read_B),
	 .MemBurst(Burst_B),
	 .MemBurstEnd(BurstEnd_B),
	 .MemFirstWord(FirstWord_B),
	 .MemReady(Ready_B),
	 .MemData(Data_B),
	 .Deferred(),
	 .PeerGrant((XDISPATCH != 0) ? (Grant_A | Owned_A) : {R{1'b0}}),
	 .Grant(Grant_B),
	 .AnswerAddress(AnswerAddress_B));

endmodule
