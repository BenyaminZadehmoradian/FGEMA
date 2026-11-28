`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer2_Coeff_B: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer2_Coeff_B.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer2_Coeff_B.v.

module Layer2_Coeff_B(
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
input [12 : 0] addra;
output [66 : 0] douta;
input clkb;
input enb;
input [12 : 0] addrb;
output [66 : 0] doutb;

endmodule
