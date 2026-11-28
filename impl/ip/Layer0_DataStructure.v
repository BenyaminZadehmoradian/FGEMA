`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer0_DataStructure: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer0_DataStructure.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer0_DataStructure.v.

module Layer0_DataStructure(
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
output [65 : 0] douta;
input clkb;
input enb;
input [8 : 0] addrb;
output [65 : 0] doutb;

endmodule
