//==============================================================================
//  mc_sched.v  --  which buffer gets the next chunk.
//
//  Reads arrive one chunk at a time and each buffer collects whole reads, so
//  the scheduler STAYS on a buffer until that buffer has taken a complete read
//  (`advance`) or has no room (`wr_ready` low), then moves to the next one with
//  room. A buffer whose stream has ended is skipped for good.
//
//  WHAT THIS REPLACES
//  ------------------
//  A `buffer_count` register carrying hand-assigned codes, decoded by a case
//  statement somewhere else. The two had to agree about which code meant which
//  buffer, and three separate times they did not:
//
//    * buffers 1..3 were 000/001/010 and 011 was taken by a "start" slot, so
//      buffer 4 had to be 100 - and the pass that completed the assignment run
//      gave it 010 instead, pointing it at buffer 3.
//    * the selector was two bits wide, so 100 could never appear on it at all
//      and the decoder's arm for buffer 4 was unreachable.
//    * a cloned case arm kept its template's label, so two arms answered to
//      010 and the second was dead code.
//
//  None of those can happen here: `sel` is ONE-HOT. There is no code to assign,
//  no width to get wrong, and no decoder to disagree with.
//
//  WORK-FEED-01. With the two-slot mc_buffer a buffer keeps `wr_ready` high
//  after it has taken a whole read (its second slot is free), so "stay while
//  there is room" alone would hand the same core two reads in a row while the
//  others wait for their first. `advance` -- the selected buffer just took the
//  last chunk of a read -- moves the scheduler on, so reads are dealt round
//  robin as before and every core gets its first read as early as possible.
//
//  WORK-RTL-02. The "nearest usable buffer after cur" search is a ROTATE then
//  a fixed priority encode, not N modulo operations on a variable: the usable
//  vector is rotated by `cur`, the lowest set bit of the rotated vector is the
//  offset, and the offset is added back with a single wrap. Same choice as the
//  loop it replaces, bit for bit, without the `%` on a variable operand.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_sched #(
    parameter N  = 3,
    parameter SW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5
)(
    input                   Clk,
    input                   Reset,

    input       [N-1:0]     wr_ready,   // buffer i has room for another chunk
    input       [N-1:0]     ended,      // no more reads will ever go to buffer i
    input                   advance,    // the selected buffer just completed a read

    output      [N-1:0]     sel,        // one-hot: fill this buffer
    output                  valid,      // some buffer can take a chunk
    output                  all_ended   // every buffer's stream has ended
);

    wire [N-1:0] usable = wr_ready & ~ended;

    reg  [SW-1:0] cur;

    // rot[k] = usable[(cur + k) mod N]: the candidates in preference order,
    // starting with cur itself at k = 0
    wire [2*N-1:0] dbl = {usable, usable};
    wire [N-1:0]   rot = dbl[cur +: N];

    // lowest set bit of rot = the smallest offset with a usable buffer.
    // Walking downwards leaves the SMALLEST one assigned, which is what
    // "nearest after cur" means; offset 0 means "stay".
    reg  [SW-1:0] off;
    reg           any;
    integer k;
    always @* begin
        any = 1'b0;
        off = {SW{1'b0}};
        for (k = N - 1; k >= 0; k = k - 1)
            if (rot[k]) begin
                any = 1'b1;
                off = k;
            end
    end

    // add the offset back with one wrap (cur + off < 2N always)
    wire [SW:0]   sum    = {1'b0, cur} + {1'b0, off};
    wire [SW:0]   wrap   = sum - N[SW:0];
    wire [SW-1:0] choice = (sum >= N) ? wrap[SW-1:0] : sum[SW-1:0];

    // where to look FIRST next time: the chosen buffer, or -- when this chunk
    // completed a read there -- the one after it
    wire [SW-1:0] choice_next = (choice == N - 1) ? {SW{1'b0}} : choice + 1'b1;

    always @(posedge Clk) begin
        if (Reset)
            cur <= {SW{1'b0}};
        else if (any)
            cur <= advance ? choice_next : choice;
    end

    assign sel       = any ? ({{(N-1){1'b0}}, 1'b1} << choice) : {N{1'b0}};
    assign valid     = any;
    assign all_ended = &ended;

endmodule
