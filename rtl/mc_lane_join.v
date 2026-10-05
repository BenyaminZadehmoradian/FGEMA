//==============================================================================
//  mc_lane_join.v  --  a layer is released when BOTH its lanes have finished.
//
//  A core walks a layer on two lanes, low and high, and they do not finish
//  together. The layer is only free once both are done, so `ip_end_L` and
//  `ip_end_H` - each a single pulse, on different clocks - have to be combined
//  into the one release the arbiter acts on.
//
//  The old design did this with a `flag_L<k>_c<i>` register per core per layer
//  remembering that one lane had already ended, spread through a 669-line
//  ownership block:
//
//      end else if (ip_end_L_L0_c1) begin
//          if (ip_end_H_L0_c1)      begin ... release ... end
//          else if (flag_L0_c1)     begin ... release ... end
//          else                     flag_L0_c1 = 1;
//
//  Same idea, stated once instead of 4 layers x N cores times.
//
//  WHY IT MATTERS
//  --------------
//  Release on the FIRST lane and the next core enters while this one is still
//  reading - two cores in a layer that serves one. Release on neither and the
//  layer is held for ever. Both failures are silent: the layer memory answers
//  whoever asks.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_lane_join #(
    parameter N = 3
)(
    input                   Clk,
    input                   Reset,
    input       [N-1:0]     clear,      // this core is entering: forget old ends
    input       [N-1:0]     end_l,      // pulse: the low lane finished
    input       [N-1:0]     end_h,      // pulse: the high lane finished
    output      [N-1:0]     both        // pulse: both lanes are now done
);

    reg [N-1:0] seen_l;
    reg [N-1:0] seen_h;

    // both lanes are in once the pulse now completes what was already seen
    wire [N-1:0] have_l = seen_l | end_l;
    wire [N-1:0] have_h = seen_h | end_h;
    wire [N-1:0] done   = have_l & have_h;

    // one clock wide: only on the edge that completes the pair
    assign both = done & (end_l | end_h);

    integer i;
    always @(posedge Clk) begin
        if (Reset) begin
            seen_l <= {N{1'b0}};
            seen_h <= {N{1'b0}};
        end else begin
            for (i = 0; i < N; i = i + 1) begin
                if (clear[i] || done[i]) begin
                    seen_l[i] <= 1'b0;
                    seen_h[i] <= 1'b0;
                end else begin
                    if (end_l[i]) seen_l[i] <= 1'b1;
                    if (end_h[i]) seen_h[i] <= 1'b1;
                end
            end
        end
    end

endmodule
