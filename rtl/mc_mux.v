//==============================================================================
//  mc_mux.v  --  pick the owning core's word out of a packed per-core vector.
//
//  A shared layer memory has one address port and N cores driving addresses at
//  it. Exactly one of them owns the layer, and its address is the one the
//  memory must see. The answer comes back on a single bus and is broadcast to
//  every core - only the owner is looking at it.
//
//  WHAT THIS REPLACES
//  ------------------
//  37 hand-written selector chains of the form
//
//      assign ArrayAddress_L_L0 = ip_L0_c1 ? ArrayAddress_L_L0_c1 :
//                                 ip_L0_c2 ? ArrayAddress_L_L0_c2 :
//                                            ArrayAddress_L_L0_c3;
//
//  one per shared signal, each needing a new arm per core. The last arm being
//  a bare fallback rather than a test is what made them quietly wrong when a
//  fourth core existed: core 4's address could never be selected, and core 3's
//  was driven at the memory whenever nobody owned the layer.
//
//  ZERO WHEN NOBODY OWNS
//  ---------------------
//  Deliberate. The fallback-to-the-last-core version drives a real address at
//  a memory that nobody asked to read, and the answer lands on a bus other
//  cores are broadcasting from. Driving zero says "no access" honestly.
//
//  WORK-RTL-02: AND-OR, NOT A PRIORITY CHAIN
//  ----------------------------------------
//  `sel` is one-hot (or zero) by contract -- in mc_top every driver is a layer
//  arbiter's `own`, i.e. mc_queue's `head`, a decode of its place registers
//  (head = p==1); inside mc_port's tagged branch it is the port's one-hot
//  `grant` -- so the word is the OR of every input masked by its own
//  select bit: N AND gates and one OR tree per output bit, no ordering, no
//  chain that grows with N and no arm that silently wins a two-hot `sel`.
//  The old walk-down loop encoded a priority nobody relied on; a two-hot
//  `sel` there picked the lowest core and said nothing. Here it is CHECKED:
//  in simulation a `sel` with more than one bit set is FATAL, sampled a
//  time unit after it changes so an edge is never judged mid-settling.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_mux #(
    parameter N = 3,
    parameter W = 8
)(
    input       [N-1:0]     sel,        // one-hot: the owner
    input       [N*W-1:0]   din,        // every core's word
    output      [W-1:0]     dout
);

    // every core's word, masked by its own select bit
    wire [N*W-1:0] masked;
    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : mask
            assign masked[g*W +: W] = din[g*W +: W] & {W{sel[g]}};
        end
    endgenerate

    // OR across the N words (the loop is an OR tree, not a chain: no term
    // depends on another)
    reg [W-1:0] acc;
    integer i;
    always @* begin
        acc = {W{1'b0}};
        for (i = 0; i < N; i = i + 1)
            acc = acc | masked[i*W +: W];
    end

    assign dout = acc;

    // synthesis translate_off
    // The contract the AND-OR form relies on. `sel` is not itself a register:
    // it is a decode of registers (mc_queue's place registers, head = p==1)
    // or, in mc_port, a combinational grant. Either way it settles within the
    // time step of the clock edge, so a sample one time unit later sees the
    // settled value, never a delta-cycle glitch.
    integer ones, b;
    always @(sel) begin
        #1;
        ones = 0;
        for (b = 0; b < N; b = b + 1) if (sel[b] === 1'b1) ones = ones + 1;
        if (ones > 1) begin
            $display("FATAL mc_mux: sel=%b is not one-hot (%0d bits set)", sel, ones);
            $finish;
        end
    end
    // synthesis translate_on

endmodule
