`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer1_Coeff_B: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer1_Coeff_B.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer1_Coeff_B.v.

module Layer1_Coeff_B(
  clka,
  ena,
  addra,
  douta,
  clkb,
  enb,
  addrb,
  doutb
);

input clka;
input ena;
input [8 : 0] addra;
output [60 : 0] douta;
input clkb;
input enb;
input [8 : 0] addrb;
output [60 : 0] doutb;

endmodule
