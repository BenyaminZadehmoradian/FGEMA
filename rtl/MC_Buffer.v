`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:
// Engineer:
//
// Create Date:    2026-11-28
// Design Name:    FGEMA
// Module Name:    MC_Buffer
// Project Name:   FGEMA (multi-core GEMA)
// Target Devices: xc7k410t-3-fbg900
// Tool versions:  ISE 14.7
// Description:    One read buffer: collects whole reads (Chunks pieces of DW bits)
//                 and hands them to its core one chunk at a time.
//
//                 Two slots (ping-pong): slot ReadSlot is the one the core sees,
//                 slot WriteSlot is being filled, so read k+1 is collected while
//                 the core works on read k. Measured: one slot cost every read a
//                 full fill (chunks+1 cycles) before InputDataReady; depth alone
//                 never helped because it does not let the next read START.
//                   Count0/1     chunks taken into slot 0/1; == Need is COMPLETE
//                   WriteSlot    slot the next chunk goes to
//                   ReadSlot     slot the core is given (the OLDER read)
//                   ReadPointer  drain pointer into slot ReadSlot
//                 Invariant: WriteSlot != ReadSlot => slot ReadSlot is complete.
//                 Ready = complete[ReadSlot], WriteReady = !complete[WriteSlot].
//
//                 Study review_fgema_onechunk variant c (2026-12-05): CUT-THROUGH.
//                 A chunk is handed over as soon as it is in (ReadPointer <
//                 ReadCount); the core does not wait for the whole read. Ready =
//                 the read slot has at least one chunk. A core can leave a read
//                 (Finish) before its last chunks have arrived; that release sets
//                 Discard: the slot keeps counting the late chunks (never shown
//                 to the core) and is freed on the read's last beat, so they are
//                 not taken for the next read. ReadId is stamped on every beat
//                 (WriteId is constant within a read), so it is valid before the
//                 read is complete.
//                 (Old rule, variant a:) Ready means a COMPLETE read; nothing partial is handed over.
//                 Only ReleaseRead frees a slot (GEMA leaves a read early on
//                 NotFound, MemoryRangeViolation and Zero, so "last chunk read"
//                 is not "read finished"; freeing on the last chunk let the next
//                 read be loaded and then cleared by the late Finish). A release
//                 moves ReadSlot on only when it gave up a complete read; a
//                 release of a partial slot (WriteSlot == ReadSlot) restarts
//                 that slot's fill. ReadPointer runs up to Need (one past the
//                 last chunk) so ReadValid falls by itself.
//
//                 Length handshake: Chunks is judged ONCE, when accepted
//                 (CfgValid & CfgReady), and the verdict is latched. Zero length
//                 (would read as complete at once) and length > DEPTH (no entry
//                 for the tail; measured wrong results / stalls) are rejected:
//                 CfgError, WriteReady held
//                 low. A length is taken only while the buffer is quiescent
//                 (both counts zero), so it never changes under the pointers.
//
//                 FEEDW chunks per write beat: WriteData carries chunk c+j in
//                 lane j; the buffer takes min(FEEDW, chunks missing). Storage is
//                 rows of FEEDW chunks, a beat is one row write (FEEDW power of
//                 two; FEEDW=1 is the one-chunk buffer). The core side reads one
//                 chunk per ReadEnable. WriteId is captured on the beat that
//                 completes a read and held with it (ReadId).
//
//                 AW holds DEPTH itself (pointer == Need when a slot is full).
//                 Need goes through a CW+AW-wide copy so the select stays in
//                 range when AW > CW (128 < DEPTH <= 255 at CW=8).
//
// Dependencies:   none
//
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
//
//////////////////////////////////////////////////////////////////////////////////
module MC_Buffer
	#(parameter DW    = 42,
	  parameter DEPTH = 64,
	  parameter AW    = (DEPTH <= 2)   ? 2 : (DEPTH <= 4)    ? 3 :
	                    (DEPTH <= 8)   ? 4 : (DEPTH <= 16)   ? 5 :
	                    (DEPTH <= 32)  ? 6 : (DEPTH <= 64)   ? 7 :
	                    (DEPTH <= 128) ? 8 : (DEPTH <= 256)  ? 9 : 10,
	  parameter CW    = 8,
	  parameter IDW   = 16,
	  parameter FEEDW = 1)
	 (input                     Clk,
	  input                     Reset,
	  input      [CW-1:0]       Chunks,
	  input                     WriteEnable,
	  input      [FEEDW*DW-1:0] WriteData,
	  input      [IDW-1:0]      WriteId,
	  output                    WriteReady,
	  output                    WriteLast,
	  input                     ReadEnable,
	  output     [DW-1:0]       ReadData,
	  output     [IDW-1:0]      ReadId,
	  output                    ReadValid,
	  output                    Done,
	  input                     ReleaseRead,
	  output                    Ready,
	  input                     CfgValid,
	  output                    CfgReady,
	  output reg                CfgError
    );

localparam CFG_OK        = 2'b00;
localparam CFG_ERR_ZERO  = 2'b01;
localparam CFG_ERR_DEPTH = 2'b10;

localparam FL   = (FEEDW == 8) ? 3 : (FEEDW == 4) ? 2 : (FEEDW == 2) ? 1 : 0;
localparam ROWS = (DEPTH + FEEDW - 1) / FEEDW;

reg [FEEDW*DW-1:0] SlotMem0 [0:ROWS-1];
reg [FEEDW*DW-1:0] SlotMem1 [0:ROWS-1];
reg [IDW-1:0]      SlotId0;
reg [IDW-1:0]      SlotId1;
reg [AW-1:0]       Count0;
reg [AW-1:0]       Count1;
reg                WriteSlot;
reg                ReadSlot;
reg [AW-1:0]       ReadPointer;
reg [CW-1:0]       CfgChunks;
reg                CfgDone;
reg                Discard;

wire               CfgZero;
wire               CfgOver;
wire [1:0]         CfgVerdict;
wire               CfgAccept;
wire [CW+AW-1:0]   CfgChunksExt;
wire [AW-1:0]      Need;
wire [AW-1:0]      WriteCount;
wire [AW-1:0]      ReadCount;
wire               WriteComplete;
wire               ReadComplete;
wire               Take;
wire [AW-1:0]      Remaining;
wire               LastBeat;
wire [AW-1:0]      NumTake;
wire               Fill;
wire               PartRel;
wire               Avail;
wire               Drain;
wire [FEEDW*DW-1:0] ReadRow;
wire [AW-1:0]      ReadLane;

// ---- length check and handshake ----
assign CfgZero    = (Chunks == {CW{1'b0}});
assign CfgOver    = (Chunks > DEPTH[CW-1:0]);
assign CfgVerdict = CfgZero ? CFG_ERR_ZERO : CfgOver ? CFG_ERR_DEPTH : CFG_OK;
assign CfgReady   = (Count0 == {AW{1'b0}}) && (Count1 == {AW{1'b0}});
assign CfgAccept  = CfgValid && CfgReady;

assign CfgChunksExt = {{AW{1'b0}}, CfgChunks};
assign Need         = CfgChunksExt[AW-1:0];

// ---- per-slot view through the two selectors ----
assign WriteCount    = WriteSlot ? Count1 : Count0;
assign ReadCount     = ReadSlot  ? Count1 : Count0;
assign WriteComplete = CfgDone && (WriteCount == Need);
assign ReadComplete  = CfgDone && (ReadCount == Need);
assign Take          = WriteEnable && CfgDone && !WriteComplete;

// chunks this beat delivers (WriteCount < Need whenever Take, so no overflow)
assign Remaining = Need - WriteCount;
assign LastBeat  = (Remaining <= FEEDW);
assign NumTake   = LastBeat ? Remaining : FEEDW;

// a release of a read whose chunks are still arriving (then WriteSlot == ReadSlot)
assign PartRel  = ReleaseRead && !ReadComplete;
assign Fill     = Take;
// a chunk is shown as soon as it is in, never from a slot being discarded
assign Avail    = CfgDone && !Discard && (ReadPointer < ReadCount);
assign Drain    = Avail && ReadEnable;

assign WriteReady = CfgDone & ~WriteComplete;
assign WriteLast  = Take && LastBeat;
assign Ready      = CfgDone && !Discard && (ReadCount != {AW{1'b0}});
assign ReadValid  = Avail;
assign ReadRow    = ReadSlot ? SlotMem1[ReadPointer >> FL] : SlotMem0[ReadPointer >> FL];
assign ReadLane   = ReadPointer & (FEEDW - 1);
assign ReadData   = ReadRow[ReadLane*DW +: DW];
assign ReadId     = ReadSlot ? SlotId1 : SlotId0;
assign Done       = Avail && ReadEnable && (ReadPointer == Need - 1'b1);

// ---- configuration ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgDone <= 1'b0;
else if(CfgAccept)
	CfgDone <= (CfgVerdict == CFG_OK);
else
	CfgDone <= CfgDone;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgError <= 1'b0;
else if(CfgAccept)
	CfgError <= (CfgVerdict != CFG_OK);
else
	CfgError <= CfgError;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgChunks <= {CW{1'b0}};
else if(CfgAccept)
	CfgChunks <= Chunks;
else
	CfgChunks <= CfgChunks;

end

// ---- slot storage: one row per beat (WriteCount is a multiple of FEEDW) ----
always @ (posedge Clk) begin

if(Fill && !WriteSlot)
	SlotMem0[WriteCount >> FL] <= WriteData;

end

always @ (posedge Clk) begin

if(Fill && WriteSlot)
	SlotMem1[WriteCount >> FL] <= WriteData;

end

// ---- read identity, stamped on the beat that completes the read ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	SlotId0 <= {IDW{1'b0}};
else if(Fill && !WriteSlot)
	SlotId0 <= WriteId;
else
	SlotId0 <= SlotId0;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	SlotId1 <= {IDW{1'b0}};
else if(Fill && WriteSlot)
	SlotId1 <= WriteId;
else
	SlotId1 <= SlotId1;

end

// ---- fill counts: a release of the slot wins over a fill ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Count0 <= {AW{1'b0}};
else if(ReleaseRead && ReadComplete && !ReadSlot)
	Count0 <= {AW{1'b0}};
else if(Fill && !WriteSlot && LastBeat && (Discard || PartRel))
	Count0 <= {AW{1'b0}};
else if(Fill && !WriteSlot)
	Count0 <= WriteCount + NumTake;
else
	Count0 <= Count0;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Count1 <= {AW{1'b0}};
else if(ReleaseRead && ReadComplete && ReadSlot)
	Count1 <= {AW{1'b0}};
else if(Fill && WriteSlot && LastBeat && (Discard || PartRel))
	Count1 <= {AW{1'b0}};
else if(Fill && WriteSlot)
	Count1 <= WriteCount + NumTake;
else
	Count1 <= Count1;

end

// ---- discard: the core left a read before all its chunks arrived ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Discard <= 1'b0;
else if(Fill && LastBeat)
	Discard <= 1'b0;
else if(PartRel)
	Discard <= 1'b1;
else
	Discard <= Discard;

end

// ---- slot pointers ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteSlot <= 1'b0;
else if(Fill && LastBeat && !Discard && !PartRel)
	WriteSlot <= ~WriteSlot;
else
	WriteSlot <= WriteSlot;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadSlot <= 1'b0;
else if(ReleaseRead && ReadComplete)
	ReadSlot <= ~ReadSlot;
else
	ReadSlot <= ReadSlot;

end

// ---- drain pointer: counts up, never frees; only the release clears it ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadPointer <= {AW{1'b0}};
else if(ReleaseRead)
	ReadPointer <= {AW{1'b0}};
else if(Drain)
	ReadPointer <= ReadPointer + {{(AW-1){1'b0}},1'b1};
else
	ReadPointer <= ReadPointer;

end

endmodule
