`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer3_Array_H: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer3_Array_H.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer3_Array_H.v.

module Layer3_Array_H(
  clka,
  ena,
  wea,
  addra,
  dina,
  douta
);

input clka;
input ena;
input [0 : 0] wea;
input [7 : 0] addra;
input [65 : 0] dina;
output [65 : 0] douta;

endmodule
