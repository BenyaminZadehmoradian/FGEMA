//==============================================================================
//  mc_buffer.v  --  one read buffer: holds whole reads, hands them out in chunks.
//
//  A core is fed one READ at a time, and a read arrives as `chunks` pieces of
//  DW bits. The buffer collects the pieces, says when it holds a complete read,
//  and then hands them to its core one at a time.
//
//  WHAT THIS REPLACES
//  ------------------
//  The old design spread this over five things that had to agree:
//
//      buffer_memory_<i>              the storage
//      Buff<i>_Validity               a valid bit per chunk
//      Buff<i>_Condition              "a complete read is held"
//      Buff<i>_num_of_chunks_write    the fill pointer
//      core<i>_num_of_chunks_read     the drain pointer - kept in the ARBITER
//
//  The drain pointer living in the arbiter is what made the arbiter's read
//  state depend on buffer internals it did not list in its sensitivity list;
//  when the validity bit it was polling changed, nothing woke it and the design
//  froze with the read strobe stuck high. Here both pointers belong to the
//  buffer, and the outside sees only `ready` / `rd_valid` / `done`.
//
//  TWO WHOLE READS, ONE AT A TIME TO THE CORE (WORK-FEED-01 / IMP-BUF-02)
//  ----------------------------------------------------------------------
//  What the buffer owes its core is a COMPLETE read, so `ready` means exactly
//  that and nothing partial is ever handed over. That rule is unchanged.
//
//  What changed is WHEN the next read is collected. The single-slot form only
//  started filling read k+1 after the core had released read k, so every read
//  paid a full fill (chunks+1 cycles) before its `InputDataReady`. Measured
//  under ISim (WORK-PROF-02): at NC=1 the array ran 187,577 clocks against the
//  single-core oracle's 162,577 for L1024/e2/500 -- 24,995 extra, i.e. 500
//  reads x (49 chunks + 1), the whole gap. Two slots let the feed collect read
//  k+1 while the core works on read k, which is the classic ping-pong; depth
//  alone never helped (64 vs 256 gave the same count) because depth does not
//  let the next read START. Slot `rs` is the one the core sees, slot `ws` is
//  the one being filled; they differ exactly while one complete read is held.
//
//      cnt[s]      chunks taken into slot s; == `need` means COMPLETE
//      ws          slot the next chunk goes to
//      rs          slot the core is given (the OLDER read)
//      rp          drain pointer into slot rs
//
//  Invariant: ws != rs  =>  slot rs is complete (it was filled first).
//  So `ready` = complete[rs], `wr_ready` = !complete[ws], and a release flips
//  rs only when it actually gave up a complete read -- releasing a partial
//  slot (only possible with ws == rs) just restarts that slot's fill, which is
//  the single-slot behaviour and what tb_mc_buffer pins.
//
//  The unit testbenches named in this file (tb_mc_buffer, tb_mc_buffer_bounds)
//  belong to the MCGEMA project and are not part of this package.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_buffer #(
    parameter DW    = 42,               // width of one chunk
    parameter DEPTH = 64,               // most chunks a read can have
    // Pointer width, wide enough to hold DEPTH itself so that "pointer ==
    // chunks" is representable when a read fills a slot exactly. Derived
    // from DEPTH; never passed in.
    parameter AW    = (DEPTH <= 2)   ? 2 : (DEPTH <= 4)    ? 3 :
                      (DEPTH <= 8)   ? 4 : (DEPTH <= 16)   ? 5 :
                      (DEPTH <= 32)  ? 6 : (DEPTH <= 64)   ? 7 :
                      (DEPTH <= 128) ? 8 : (DEPTH <= 256)  ? 9 : 10,
    // Width of the chunk-count INPUT. Independent of AW on purpose: the caller
    // knows how wide NumOfChunks is, this module knows how deep it is, and the
    // mismatch between those two is the bug being fixed.
    parameter CW    = 8,
    // IMP-COR-01: width of the per-read identity this buffer carries through
    parameter IDW   = 16,
    // WORK-WIDEFEED-01 (F-N9): chunks per write. The fill side takes up to
    // FEEDW chunks in one wr_en: wr_data carries chunk c+j in lane j, and the
    // buffer takes min(FEEDW, chunks still missing) of them -- so the last
    // beat of a read may be partial and its unused lanes are ignored. The
    // fill therefore always starts a read at chunk 0 and advances in whole
    // beats, which keeps every beat ROW-ALIGNED: slot storage is organised as
    // rows of FEEDW chunks and a beat is one row write. The core side is
    // unchanged (one chunk per rd_en). Must be a power of two. With 1 every
    // new expression reduces to the old one (n_take = 1, last_beat = "cnt
    // == need-1", row = chunk, lane 0), so the default is the one-chunk
    // buffer this module has always been; tb_mc_buffer pins it.
    parameter FEEDW = 1
)(
    input                   Clk,
    input                   Reset,
    // IMP-BUF-01. `chunks` is the read's LENGTH; AW is the width of a POINTER
    // INTO this buffer. Tying the two together is what let NumOfChunks=196
    // arrive as 196 & 0x7F = 68: the caller sliced the value down to the
    // pointer width before it ever got here, and 68 is a perfectly ordinary
    // number that no check could recognise as wrong. The length now arrives at
    // its own width and is range-checked here, where DEPTH is known.
    input       [CW-1:0]    chunks,     // chunks in one read (NumOfChunks)

    // ---- fill side -------------------------------------------------------
    input                   wr_en,      // pulse: take this chunk
    input       [FEEDW*DW-1:0] wr_data,  // FEEDW chunks, chunk c+j in lane j
    // IMP-COR-01: which READ this chunk belongs to. Sampled once, on the
    // chunk that completes a read (the same edge that raises wr_last), and
    // held with that read until it is released.
    input       [IDW-1:0]   wr_id,
    output                  wr_ready,   // room for another chunk
    output                  wr_last,    // pulse: this chunk completes a read

    // ---- core side -------------------------------------------------------
    input                   rd_en,      // pulse: hand over the next chunk
    output      [DW-1:0]    rd_data,
    // the identity of the read currently ON OFFER (valid whenever `ready`)
    output      [IDW-1:0]   rd_id,
    output                  rd_valid,   // the next chunk is present
    output                  done,       // pulse: the last chunk just left

    // ---- control ---------------------------------------------------------
    // The core has finished with this read - drop whatever is left of it.
    //
    // NOT the same as "the last chunk was consumed". GEMA leaves a read early on
    // three of its four exits: NotFound and MemoryRangeViolation both raise
    // False and Finish from the middle of a read, and the Zero path raises True
    // and Finish from the very first chunk. Only the LastChunk path walks a read
    // to its end. A buffer that frees itself on the last chunk therefore stays
    // full of a dead read's tail, and the NEXT read is handed those leftovers as
    // its own first chunks - which is not a stall but something worse: 443
    // plausible-looking results, every one of them wrong.
    input                   release_read,
    output                  ready,      // a complete read is held for the core

    // ---- configuration handshake (IMP-BUFERR-01 / Q-BUFERR-01) -----------
    // The length is ACCEPTED, not sampled. Before this handshake existed the
    // module judged `chunks` on every cycle, which meant the idle value zero
    // read as "invalid" the moment reset fell and a simulation-only $fatal
    // fired before anything had been configured at all.
    input                   cfg_valid,  // a length is being presented
    output                  cfg_ready,  // it can be taken this cycle
    output reg              cfg_error,  // latched: the accepted length was bad
    output reg  [1:0]       cfg_error_code
);

    // error codes, stable across the interface
    localparam CFG_OK        = 2'd0;
    localparam CFG_ERR_ZERO  = 2'd1;   // a read of no chunks cannot be held
    localparam CFG_ERR_DEPTH = 2'd2;   // longer than this buffer can hold

    // FND-RSP4-09 / IMP-BUF-01: the DEPTH/CW relation is a CONTRACT, checked
    // at elaboration. `chunks > DEPTH` is only decidable when DEPTH itself is
    // representable in CW bits; a DEPTH of 256 against CW=8 makes the compare
    // silently truncate and the whole capacity guard judges the wrong number.
    // The instantiation of a module that does not exist is the one construct
    // that both iverilog and the ISE flow refuse to elaborate/implement, so a
    // bad parameter set cannot reach a netlist.
    generate
        if (DEPTH < 1 || DEPTH > (1 << CW) - 1) begin : g_bad_depth_cw
            mc_buffer_PARAM_ERROR_DEPTH_must_be_1_to_2powCW_minus_1 guard();
        end
        // WORK-WIDEFEED-01: row addressing is a shift and a mask
        if (FEEDW != 1 && FEEDW != 2 && FEEDW != 4 && FEEDW != 8) begin : g_bad_feedw
            mc_buffer_PARAM_ERROR_FEEDW_must_be_1_2_4_or_8 guard();
        end
    endgenerate

    // WORK-WIDEFEED-01: rows of FEEDW chunks (FEEDW=1: one chunk per row,
    // i.e. exactly the old DEPTH x DW arrays)
    localparam FL   = (FEEDW == 8) ? 3 : (FEEDW == 4) ? 2 : (FEEDW == 2) ? 1 : 0;
    localparam ROWS = (DEPTH + FEEDW - 1) / FEEDW;
    reg [FEEDW*DW-1:0] mem0 [0:ROWS-1]; // slot 0
    reg [FEEDW*DW-1:0] mem1 [0:ROWS-1]; // slot 1
    // IMP-COR-01: one identity per slot, captured with the read.
    reg [IDW-1:0] id0;
    reg [IDW-1:0] id1;

    reg [AW-1:0] cnt0;                  // chunks taken into slot 0
    reg [AW-1:0] cnt1;                  // chunks taken into slot 1
    reg          ws;                    // slot being filled
    reg          rs;                    // slot the core is given
    reg [AW-1:0] rp;                    // chunks of slot rs read so far (counts up from 0)

    // ---- the capacity guard (IMP-BUF-01 / IMP-BUFERR-01) -----------------
    // Two lengths this buffer cannot hold, and both used to pass silently:
    //
    //   chunks == 0        `cnt == chunks` is true before anything arrives, so
    //                      the buffer would claim to hold a read it never got.
    //
    //   chunks > DEPTH     there is no entry for the tail. Measured: at 98
    //                      chunks (L2048) the run produced 500 results whose
    //                      mapped multiset was 496 against GEMA's 490 -- one
    //                      reference record missing and seven extra. At 196
    //                      chunks (L4116) it produced zero results and the
    //                      watchdog reported STALLED.
    //
    // The judgement happens ONCE, when a length is accepted, and its verdict
    // is latched. A rejected length does not wedge the block: cfg_ready stays
    // high so a corrected length can be presented and clears the error. What a
    // rejected length does do is hold wr_ready low, so not one out-of-range
    // write is ever issued.
    wire        cfg_zero  = (chunks == {CW{1'b0}});
    wire        cfg_over  = (chunks > DEPTH[CW-1:0]);
    wire [1:0]  cfg_verdict = cfg_zero  ? CFG_ERR_ZERO :
                              cfg_over  ? CFG_ERR_DEPTH : CFG_OK;

    reg  [CW-1:0] cfg_chunks;      // the accepted length
    reg           cfg_done;        // a length has been accepted at all

    // FND-RSP4-08. A configuration is only taken while the buffer is
    // QUIESCENT: nothing being filled, nothing held, nothing draining -- with
    // two slots that is "both counts are zero". The previous revision held
    // cfg_ready at constant 1, so a new length presented mid-fill or mid-drain
    // was accepted at once -- it changed `need` under the pointers without
    // resetting or aborting them, which could complete a read early with
    // garbage, hide the held read behind an invalid config, or change the
    // meaning of done/rd_valid while the core was consuming chunks. Refusing
    // the handshake is the atomic answer: the old configuration stays whole,
    // and the host retries at the next quiescent point. (Q-CFG-LIFE-01:
    // quiescent-only is this report's engineering default; an explicit abort
    // protocol is an owner decision and stays OPEN.)
    // A REJECTED length leaves the buffer quiescent -- cfg_done=0 blocks all
    // writes -- so cfg_ready stays high and a corrected length can follow.
    assign cfg_ready = (cnt0 == {AW{1'b0}}) && (cnt1 == {AW{1'b0}});

    always @(posedge Clk) begin
        if (Reset) begin
            cfg_done       <= 1'b0;
            cfg_error      <= 1'b0;
            cfg_error_code <= CFG_OK;
            cfg_chunks     <= {CW{1'b0}};
        end else if (cfg_valid && cfg_ready) begin
            cfg_done       <= (cfg_verdict == CFG_OK);
            cfg_error      <= (cfg_verdict != CFG_OK);
            cfg_error_code <= cfg_verdict;
            cfg_chunks     <= chunks;
        end
    end

    // synthesis translate_off
    // Simulation aid only. It is NOT the error interface -- cfg_error is --
    // and it deliberately fires on the ACCEPTANCE of a bad length, never on an
    // idle or default value. The boundary test drives bad lengths on purpose
    // and passes +mcgema_allow_bad_cfg; nothing else may.
    reg bad_cfg_allowed;
    initial bad_cfg_allowed = $test$plusargs("mcgema_allow_bad_cfg");
    always @(posedge Clk) begin
        if (!Reset && cfg_valid && cfg_ready &&
            cfg_verdict != CFG_OK && !bad_cfg_allowed) begin
            $display("FATAL mc_buffer: chunks=%0d rejected, code %0d (DEPTH=%0d)",
                     chunks, cfg_verdict, DEPTH);
            // ISim P.20131013 has no $fatal (Simulator:992); the FATAL text
            // is the machine-readable failure and every judge gates on it
            $finish;
        end
    end
    // synthesis translate_on

    // WORK-LEN-01 (FND-LEN-01-BUF-AWCW). `need` is the accepted length at
    // POINTER width. The previous form, `cfg_chunks[AW-1:0]`, is a part-select
    // and is only in range while AW <= CW; for 128 < DEPTH <= 255 the derived
    // AW is 9 against CW=8, so bit 8 was read from outside an 8-bit register,
    // came back X, and `wp == need - 1` could never be true: no length was
    // ever reported held, at ANY chunk count -- the whole buffer was dead at
    // those depths, and the generate guard above (DEPTH <= 2^CW-1) did not
    // catch it because the failing relation is AW <= CW, not DEPTH <= 2^CW-1.
    // Measured under ISim: tb_mc_buffer_bounds at DEPTH=200 -> 28 FAILURE(S)
    // (every in-range case), and the L>=2048 system runs with BUFDEPTH=200
    // stalled with no progress. Going through a CW+AW-wide zero-extended copy
    // keeps the select in range for every legal (DEPTH, CW), both AW <= CW
    // (the extra high bits are zero and are dropped) and AW > CW.
    wire [CW+AW-1:0] cfg_chunks_ext = {{AW{1'b0}}, cfg_chunks};
    wire [AW-1:0]    need           = cfg_chunks_ext[AW-1:0];

    // per-slot view through the two selectors
    wire [AW-1:0] cnt_w      = ws ? cnt1 : cnt0;
    wire [AW-1:0] cnt_r      = rs ? cnt1 : cnt0;
    wire          complete_w = cfg_done && (cnt_w == need);
    wire          complete_r = cfg_done && (cnt_r == need);
    wire          take       = wr_en && cfg_done && !complete_w;

    // WORK-WIDEFEED-01: how many chunks this beat delivers. `rem` is exact
    // (cnt_w < need whenever `take`), so cnt_w + n_take never passes need and
    // never overflows AW. FEEDW=1: n_take = 1 and last_beat = (cnt_w ==
    // need-1), the original expressions.
    wire [AW-1:0] rem        = need - cnt_w;
    wire          last_beat  = (rem <= FEEDW);
    wire [AW-1:0] n_take     = last_beat ? rem : FEEDW;

    assign wr_ready = cfg_done & ~complete_w;
    assign wr_last  = take && last_beat;
    assign ready    = complete_r;
    assign rd_valid = complete_r && (rp < need);
    wire [FEEDW*DW-1:0] rd_row = rs ? mem1[rp >> FL] : mem0[rp >> FL];
    wire [AW-1:0]       rd_lane = rp & (FEEDW - 1);
    assign rd_data  = rd_row[rd_lane*DW +: DW];
    assign rd_id    = rs ? id1 : id0;
    assign done     = complete_r && rd_en && (rp == need - 1'b1);

    // A release on slot rs and a write into slot ws are independent when the
    // slots differ (one read held, the next being collected), so both are
    // honoured in the same clock. When they coincide on ONE slot -- a release
    // with nothing complete, ws == rs -- the release wins, as before: whatever
    // was written goes with the read, so a stray chunk cannot be left behind.
    wire rel_w = release_read && (ws == rs);   // the release also hits slot ws

    always @(posedge Clk) begin
        if (Reset) begin
            cnt0 <= {AW{1'b0}};
            cnt1 <= {AW{1'b0}};
            id0  <= {IDW{1'b0}};
            id1  <= {IDW{1'b0}};
            ws   <= 1'b0;
            rs   <= 1'b0;
            rp   <= {AW{1'b0}};
        end else begin
            // ---- fill into slot ws ------------------------------------
            if (take && !rel_w) begin
                // one row per beat; cnt_w is a multiple of FEEDW here
                if (ws) mem1[cnt_w >> FL] <= wr_data;
                else    mem0[cnt_w >> FL] <= wr_data;
                if (ws) cnt1 <= cnt_w + n_take;
                else    cnt0 <= cnt_w + n_take;
                // this beat completed the read: the next one goes to the
                // other slot (which is free, or the feed is refused there)
                if (last_beat) begin
                    ws <= ~ws;
                    // IMP-COR-01: stamp the completed read with its identity.
                    // Captured HERE, on the completing chunk, not at the first
                    // one: the feed can interleave chunks of different reads
                    // across buffers, so "whatever wr_id said when the slot
                    // started filling" is not necessarily this read's.
                    if (ws) id1 <= wr_id;
                    else    id0 <= wr_id;
                end
            end

            // ---- drain slot rs, but do NOT free ------------------------
            // `release_read` is the only thing that frees a slot, and it has
            // to be the only thing. Freeing here as well - "the last chunk
            // left, so we are done" - gives the buffer two owners of one
            // decision, and they disagree on the reads that run to the end:
            // the buffer frees itself, the feed starts loading the NEXT read
            // into it, and then the core's Finish arrives a few cycles later
            // and clears what the feed has already put there. Five reads came
            // back False that should have matched.
            //
            // rp runs up to `need`, not `need-1`. One past the last chunk is
            // what makes `rd_valid` fall by itself, so the last chunk cannot
            // be handed over twice while the buffer waits to be released. AW
            // is sized to hold DEPTH for exactly this reason.
            if (complete_r && rd_en && (rp < need))
                rp <= rp + 1'b1;

            // ---- release slot rs ---------------------------------------
            // Whatever is left of the read goes with it. Only a COMPLETE read
            // moves rs on to the other slot; releasing a partial slot (ws ==
            // rs by the invariant) simply restarts that slot's fill. Flipping
            // rs on an empty release would point the core at the wrong slot
            // for good.
            if (release_read) begin
                if (rs) cnt1 <= {AW{1'b0}};
                else    cnt0 <= {AW{1'b0}};
                rp <= {AW{1'b0}};
                if (complete_r) rs <= ~rs;
            end
        end
    end

endmodule
