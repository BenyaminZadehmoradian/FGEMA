//==============================================================================
//  mc_start.v  --  release the cores one after another, not all at once.
//
//  Core 0 starts as soon as its own input is ready. Every later core waits for
//  the one before it to reach pipeline stage 1, so the cores enter the memory
//  system spread out instead of colliding on their first access.
//
//  ONE Start per core is enough. After a read ends, GEMA's ReadChunkHandling
//  goes back to state 4'b0001 (waiting for InputDataReady), not to its idle
//  state 4'b0000, so it picks up the next read on its own; only state 4'b0000
//  waits for `Start`. mc_top therefore ties `rearm` to zero and the repeat-start
//  path below (`again`) is never used in this build.
//
//  (An earlier version of this comment claimed the core needed a new Start for
//  every read and that `rearm` supplied it; that was wrong -- a re-pulsed Start
//  would restart a core mid-read. The repeat path is kept, unused.)
//
//  WHAT THIS REPLACES
//  ------------------
//  A chain written one link at a time:
//
//      if (First_C1 && Tep_Input_ready_reg_c1) begin Start_C1 <= 1; First_C1 <= 0; end
//      if (First_C2 && L1_SearchStart_c1)                begin Start_C2 <= 1; First_C2 <= 0; end
//      if (First_C3 && L1_SearchStart_c2)                begin Start_C3 <= 1; First_C3 <= 0; end
//
//  Adding a core means adding a link, and the fourth link was never written.
//  `Start_C4` was declared, wired, connected all the way through - and assigned
//  by nothing, so core 4 was never released. Measured over a whole run:
//
//      core 1: hasdata=161  started=1  finished=161
//      core 4: hasdata=1    started=0  finished=0
//
//  A driver that does not exist has no name for a naming pass to widen, which
//  is why every symmetry check called the design clean.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_start #(
    parameter N = 3,
    // N2 (WORK-STAGGER-01). Measured on the profiler's own gauge at L=1024:
    // more than one core is asking for the memory path 47% of cycles at four
    // cores and 65.8% at eight, so the cores are in phase and their random
    // probes arrive together.
    //
    // The first version of this parameter held the core's REPEAT start. That
    // was unreachable: `rearm` is tied to zero in mc_top (a re-pulsed Start
    // would restart a core mid-read), so `again` never sets and the countdown
    // was never loaded. Three points at NC=4 measured 45,784 cycles for
    // STAGGER = 0, 4 and 16 -- identical to the cycle, which is what a dead
    // gate looks like.
    //
    // STAGGER now holds the FIRST release, which is the only release there is:
    // core i waits i*STAGGER CYCLES after its trigger (core i-1 reaching
    // pipeline stage 1) before it goes. That widens the phase offset the
    // trigger chain already gives. STAGGER=0 is the design as it was, bit for
    // bit -- and it has to reproduce 45,784 exactly, which is the self-check.
    // (45,784 is from an older MCGEMA configuration; this package's build gives
    // 49,614 cycles with STAGGER=0.)
    //
    // The second version counted the wrong thing. `trigger` is l1_search_start of the core
    // in front, and Layer1 drives L1_SearchStart as a ONE-CYCLE PULSE per layer-1 search
    // (Layer1.v: it is cleared in the same default assignment as StartProcess).
    // Gating the decrement on `trigger` therefore spent one count per SEARCH,
    // not per cycle, so STAGGER=4 held a core for four of its predecessor's
    // layer-1 searches -- hundreds of cycles, not four. `hold_run` latches the
    // trigger so the countdown runs on the clock, which is what N2 asked for.
    parameter STAGGER = 0
)(
    input                   Clk,
    input                   Reset,
    input                   input_ready,    // buf_ready[0]: a complete read is held in buffer 0
    input       [N-1:0]     l1_search_start,           // core i has reached pipeline stage 1
    input       [N-1:0]     rearm,          // this core ended a read: start it again (tied to 0 in mc_top)
    input       [N-1:0]     ready,          // ...once its buffer holds the next one
    output reg  [N-1:0]     start,          // one pulse per core, ever
    output      [N-1:0]     armed           // still waiting to be released
);

    reg [N-1:0] pending;    // waiting for the staggered first release
    reg [N-1:0] again;      // waiting for a repeat start, after the first read
    integer i;

    // N2: a per-core countdown, loaded at Reset and spent once, on the way to
    // the core's single release. Width is generous on purpose -- STAGGER is a
    // build-time constant and the counter only has to hold (N-1)*STAGGER.
    reg [15:0] hold [0:N-1];
    reg [N-1:0] hold_run;   // trigger seen; the countdown is running on the clock
    integer h;

    // core 0 waits on its own input; core i waits on core i-1
    wire [N-1:0] trigger;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : trig
            if (g == 0) assign trigger[g] = input_ready;
            else        assign trigger[g] = l1_search_start[g-1];
        end
    endgenerate

    always @(posedge Clk) begin
        if (Reset) begin
            pending  <= {N{1'b1}};
            again    <= {N{1'b0}};
            start    <= {N{1'b0}};
            hold_run <= {N{1'b0}};
            for (h = 0; h < N; h = h + 1)
                hold[h] <= (STAGGER == 0) ? 16'd0 : (h * STAGGER);
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                // the trigger is a pulse, so latch it; the countdown then runs
                // on the clock whether or not the pulse is still there
                if (pending[i] & trigger[i])
                    hold_run[i] <= 1'b1;
                // first release: staggered behind the core in front, and then
                // held a further i*STAGGER cycles (N2)
                if (pending[i] & (trigger[i] | hold_run[i]) & (hold[i] == 16'd0)) begin
                    start[i]   <= 1'b1;
                    pending[i] <= 1'b0;
                // every read after that: as soon as the buffer has one
                // (unused in this build: rearm is tied to 0, so `again` never sets)
                end else if (again[i] & ready[i]) begin
                    start[i] <= 1'b1;
                    again[i] <= 1'b0;
                end else begin
                    start[i] <= 1'b0;
                end
                // one count per CYCLE once the trigger has been seen
                if (pending[i] & (trigger[i] | hold_run[i]) & (hold[i] != 16'd0))
                    hold[i] <= hold[i] - 16'd1;
                // a read that ended puts the core back in line
                if (rearm[i])
                    again[i] <= 1'b1;
            end
        end
    end

    assign armed = pending | again;

endmodule
