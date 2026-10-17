//==============================================================================
//  mc_pins.v  --  WORK-PINS-01: mc_top on real package pins.
//
//  mc_system.v (part of the MCGEMA project, not included in this package)
//  measures mc_top behind four pins (an LFSR in, an XOR out), so
//  its numbers say nothing about whether mc_top fits the package or what its
//  pad paths cost. This wrapper puts mc_top's FUNCTIONAL interface on pins and
//  nothing else, so a UCF can constrain it and MAP/PAR/TRCE see real IOBs.
//
//  WHAT IS ON PINS (466 at FEEDW=1)
//  ---------------------------------
//    Clk, Reset
//    configuration   NumOfReads, NumOfChunks, NInvalidBits, cfg_valid/ready,
//                    config_error, error_ack
//    read feed       fill_valid, fill_data, fill_ready
//    results         result_*  (valid/ready, id, core, chunks, low, high,
//                    true, false)
//    memories        the four memory ports and the burst sideband, exactly
//                    as mc_top drives them (the HW<->DRAM connection is not
//                    touched: no register, no adapter, same signals)
//
//  WHAT IS NOT
//  -----------
//    * N, the index size, is the constant 9,999,999 of the 10M index (it is
//      fixed by the data structures, not by a run).
//    * buf_ended is tied low, as the testbench ties it.
//    * mc_top's per-core debug vectors: compile with MCGEMA_NO_DEBUG_PORTS
//      and they are not ports at all. Without the macro they exist and are
//      left unconnected here, so they still never reach a pin.
//    * buf_sel and the error record detail (error_valid, error_chunks,
//      error_depth, error_result_count, config_error_code) are observability;
//      they go to wires that drive nothing. config_error stays on a pin so a
//      rejected length is still visible.
//
//  No logic is added: every pin is wired straight to mc_top.
//==============================================================================
`timescale 1 ns / 1 ps
module mc_pins #(
    parameter NC    = 4,
    parameter POOL  = 0,         // impl/build.sh passes POOL=1 (and NC=4)
    parameter FEEDW = 1,
    // the same formula mc_top uses for its result_core width
    parameter RIDW  = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4
)(
    input                     Clk,
    input                     Reset,

    input       [31:0]        NumOfReads,
    input       [7:0]         NumOfChunks,
    input       [4:0]         NInvalidBits,
    input                     cfg_valid,
    output                    cfg_ready,
    output                    config_error,
    input                     error_ack,

    input                     fill_valid,
    input       [FEEDW*42-1:0] fill_data,
    output                    fill_ready,

    output      [RIDW-1:0]    result_core,
    output      [7:0]         result_chunks,
    output      [23:0]        result_low,
    output      [23:0]        result_high,
    output                    result_true,
    output                    result_false,
    output                    result_valid,
    input                     result_ready,
    output      [15:0]        result_id,

    output                    Burst_L,
    output                    BurstEnd_L,
    output                    FirstWord_L,
    output                    Burst_H,
    output                    BurstEnd_H,
    output                    FirstWord_H,
    output      [24:0]        gen_l_addr,
    output                    gen_l_en,
    input       [65:0]        gen_l_data,
    input                     gen_l_ready,
    output      [24:0]        gen_h_addr,
    output                    gen_h_en,
    input       [65:0]        gen_h_data,
    input                     gen_h_ready,
    output      [23:0]        ti_l_addr,
    output                    ti_l_en,
    input       [23:0]        ti_l_data,
    input                     ti_l_ready,
    output      [23:0]        ti_h_addr,
    output                    ti_h_en,
    input       [23:0]        ti_h_data,
    input                     ti_h_ready
);
    // observability outputs that do not go to pins
    wire [NC-1:0] buf_sel;
    wire [1:0]    config_error_code;
    wire          error_valid;
    wire [7:0]    error_chunks;
    wire [7:0]    error_depth;
    wire [31:0]   error_result_count;

    mc_top #(.NC(NC), .POOL(POOL), .FEEDW(FEEDW)) core (
        .Clk                (Clk),
        .Reset              (Reset),
        .N                  (24'd9999999),
        .NumOfReads         (NumOfReads),
        .NumOfChunks        (NumOfChunks),
        .NInvalidBits       (NInvalidBits),
        .fill_valid         (fill_valid),
        .fill_data          (fill_data),
        .fill_ready         (fill_ready),
        .buf_ended          ({NC{1'b0}}),
        .buf_sel            (buf_sel),
        .cfg_valid          (cfg_valid),
        .cfg_ready          (cfg_ready),
        .config_error       (config_error),
        .config_error_code  (config_error_code),
        .error_valid        (error_valid),
        .error_ack          (error_ack),
        .error_chunks       (error_chunks),
        .error_depth        (error_depth),
        .error_result_count (error_result_count),
        .result_core        (result_core),
        .result_chunks      (result_chunks),
        .result_low         (result_low),
        .result_high        (result_high),
        .result_true        (result_true),
        .result_false       (result_false),
        .result_valid       (result_valid),
        .result_ready       (result_ready),
        .result_id          (result_id),
        .Burst_L            (Burst_L),
        .BurstEnd_L         (BurstEnd_L),
        .FirstWord_L        (FirstWord_L),
        .Burst_H            (Burst_H),
        .BurstEnd_H         (BurstEnd_H),
        .FirstWord_H        (FirstWord_H),
        .gen_l_addr         (gen_l_addr),
        .gen_l_en           (gen_l_en),
        .gen_l_data         (gen_l_data),
        .gen_l_ready        (gen_l_ready),
        .gen_h_addr         (gen_h_addr),
        .gen_h_en           (gen_h_en),
        .gen_h_data         (gen_h_data),
        .gen_h_ready        (gen_h_ready),
        .ti_l_addr          (ti_l_addr),
        .ti_l_en            (ti_l_en),
        .ti_l_data          (ti_l_data),
        .ti_l_ready         (ti_l_ready),
        .ti_h_addr          (ti_h_addr),
        .ti_h_en            (ti_h_en),
        .ti_h_data          (ti_h_data),
        .ti_h_ready         (ti_h_ready));
endmodule
