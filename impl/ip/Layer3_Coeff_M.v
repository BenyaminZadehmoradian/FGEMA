`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer3_Coeff_M: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer3_Coeff_M.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer3_Coeff_M.v.

module Layer3_Coeff_M(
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
input [16 : 0] addra;
output [87 : 0] douta;
input clkb;
input enb;
input [16 : 0] addrb;
output [87 : 0] doutb;

endmodule
