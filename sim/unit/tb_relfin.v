`timescale 1ns/1ps
// Unit check of WORK-RELFIN-01 on mc_layer_arb (as arb_L0..L2 are built in mc_top):
// core 0 takes the layer and leaves it through a range violation (no lane end, so
// rel_L = 0); core 1 waits. With RELFIN=1 core 0's Finish must hand the layer to core 1.
// A Finish from a core that holds nothing must change nothing.
module tb_relfin;
  reg Clk = 0, Reset = 1; always #5 Clk = ~Clk;
  reg [3:0] req = 0, rel_l = 0, fin = 0;
  parameter RELFIN = 1;
  wire [3:0] relfin_v = (RELFIN != 0) ? fin : 4'b0;
  wire [3:0] own, stall;
  mc_layer_arb #(.N(4)) arb (.Clk(Clk), .Reset(Reset), .req(req), .rel(rel_l | relfin_v),
      .port_idle(1'b0), .own(own), .stall(stall), .busy(), .rotated());
  integer err = 0;
  initial begin
    repeat (3) @(posedge Clk); #1 Reset = 0;
    req = 4'b0001; @(posedge Clk); #1 req = 0; @(posedge Clk); #1;            // core 0 takes the layer
    if (own !== 4'b0001) begin err=err+1; $display("FAIL own=%b (want 0001)", own); end
    req = 4'b0010; @(posedge Clk); #1 req = 0; @(posedge Clk); #1;            // core 1 asks, must wait
    if (own !== 4'b0001 || stall[1] !== 1'b1) begin err=err+1; $display("FAIL core1 not stalled own=%b stall=%b", own, stall); end
    repeat (5) @(posedge Clk); #1;                      // range violation: no lane end
    if (own !== 4'b0001) begin err=err+1; $display("FAIL layer moved without release own=%b", own); end
    fin = 4'b0100; @(posedge Clk); #1 fin = 0; @(posedge Clk); #1;            // core 2 finishes, holds nothing
    if (own !== 4'b0001 || stall[1] !== 1'b1) begin err=err+1; $display("FAIL foreign Finish changed state own=%b", own); end
    fin = 4'b0001; @(posedge Clk); #1 fin = 0; @(posedge Clk); #1;            // core 0 finishes its read
    if (own !== 4'b0010 || stall[1] !== 1'b0) begin err=err+1; $display("FAIL hand-over own=%b stall=%b (want own 0010)", own, stall); end
    if (err == 0) $display("RELFIN UNIT PASS (RELFIN=%0d)", RELFIN); else $display("RELFIN UNIT FAIL %0d", err);
    $finish;
  end
endmodule
