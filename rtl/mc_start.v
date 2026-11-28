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
//  waits for `Start`.
//
//  WHAT THIS REPLACES
//  ------------------
//  A chain written one link at a time:
//
//      if (First_C1 && Tep_Input_ready_reg_c1) begin Start_C1 <= 1; First_C1 <= 0; end
//      if (First_C2 && ip_start_L1_c1)                begin Start_C2 <= 1; First_C2 <= 0; end
//      if (First_C3 && ip_start_L1_c2)                begin Start_C3 <= 1; First_C3 <= 0; end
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
    parameter N = 3
)(
    input                   Clk,
    input                   Reset,
    input                   input_ready,    // buf_ready[0]: a complete read is held in buffer 0
    input       [N-1:0]     l1_start,       // core i: layer 1 starts a chunk (ip_start_L1)
    output reg  [N-1:0]     start           // one pulse per core, ever
);

    reg [N-1:0] pending;    // not released yet
    integer i;

    // core 0 waits on its own input; core i waits on core i-1
    wire [N-1:0] trigger;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : trig
            if (g == 0) assign trigger[g] = input_ready;
            else        assign trigger[g] = l1_start[g-1];
        end
    endgenerate

    always @(posedge Clk) begin
        if (Reset) begin
            pending <= {N{1'b1}};
            start   <= {N{1'b0}};
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                start[i] <= pending[i] & trigger[i];
                if (trigger[i])
                    pending[i] <= 1'b0;
            end
        end
    end

endmodule
