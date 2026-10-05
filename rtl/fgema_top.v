//============================================================================
//  fgema_top.v  --  FGEMA system top, best configuration ("arm g").
//
//  A thin wrapper: it instantiates mc_top (NC unmodified GEMA cores plus the
//  FGEMA management layer) with the arm-g parameters as fixed defaults and
//  exposes only the functional ports. It contains no logic of its own.
//
//    arm g = POOL=1  FEEDW=4  LAYERREP=NC/2  POOLHOLDFIX=1  PIPEFEED=1
//            POOLLOOKAHEAD=1, best at NC=6
//
//  Every parameter can still be overridden at instantiation (or with
//  fuse -generic_top through tb_fgema). Every mc_top parameter not listed
//  here keeps its mc_top default.
//
//  Notes
//    * FEEDW is the width of the read feed (chunks per fill transfer). FEEDW=4
//      is a property of the simulation harness; the implementation runs of the
//      FGEMA study were built with FEEDW=1.
//    * LAYERREP must divide NC (use an even NC with LAYERREP=NC/2).
//    * mc_top also has per-core debug outputs (ChunkCounter_v, ...); they are
//      left unconnected here, exactly as in the testbench tb_fgema.
//============================================================================
`timescale 1 ns / 1 ns

module fgema_top #(
    parameter NC            = 6,
    parameter POOL          = 1,
    parameter FEEDW         = 4,
    parameter LAYERREP      = NC/2,
    parameter POOLHOLDFIX   = 1,
    parameter PIPEFEED      = 1,
    parameter POOLLOOKAHEAD = 1,
    // GEMA data-path widths (must match the frozen GEMA core; do not change)
    parameter DW    = 42,
    parameter ADW   = 66,
    parameter MIW   = 24,
    parameter NBDW  = 5,
    parameter NBNC  = 8,
    parameter NBNR  = 32,
    parameter RDIW  = 16,
    parameter RIDW  = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4
)(
    input                   Clk,
    input                   Reset,
    // batch configuration
    input       [MIW-1:0]   N,
    input       [NBNR-1:0]  NumOfReads,
    input       [NBNC-1:0]  NumOfChunks,
    input       [NBDW-1:0]  NInvalidBits,
    input                   cfg_valid,
    output                  cfg_ready,
    output                  config_error,
    output      [1:0]       config_error_code,
    output                  error_valid,
    input                   error_ack,
    output      [NBNC-1:0]  error_chunks,
    output      [NBNC-1:0]  error_depth,
    output      [NBNR-1:0]  error_result_count,
    // read feed
    input                   fill_valid,
    input  [FEEDW*DW-1:0]   fill_data,
    output                  fill_ready,
    input       [NC-1:0]    buf_ended,
    output      [NC-1:0]    buf_sel,
    // results
    output      [RIDW-1:0]  result_core,
    output      [NBNC-1:0]  result_chunks,
    output      [MIW-1:0]   result_low,
    output      [MIW-1:0]   result_high,
    output                  result_true,
    output                  result_false,
    output                  result_valid,
    input                   result_ready,
    output      [RDIW-1:0]  result_id,
    // external memory: genome / prediction data, two channels (L, H)
    output                  Burst_L,
    output                  BurstEnd_L,
    output                  FirstWord_L,
    output                  Burst_H,
    output                  BurstEnd_H,
    output                  FirstWord_H,
    output      [MIW:0]     gen_l_addr,
    output                  gen_l_en,
    input       [ADW-1:0]   gen_l_data,
    input                   gen_l_ready,
    output      [MIW:0]     gen_h_addr,
    output                  gen_h_en,
    input       [ADW-1:0]   gen_h_data,
    input                   gen_h_ready,
    // external memory: transformed index, two channels (L, H)
    output      [MIW-1:0]   ti_l_addr,
    output                  ti_l_en,
    input       [MIW-1:0]   ti_l_data,
    input                   ti_l_ready,
    output      [MIW-1:0]   ti_h_addr,
    output                  ti_h_en,
    input       [MIW-1:0]   ti_h_data,
    input                   ti_h_ready
);

    mc_top #(
        .NC(NC),
        .POOL(POOL),
        .FEEDW(FEEDW),
        .LAYERREP(LAYERREP),
        .POOLHOLDFIX(POOLHOLDFIX),
        .PIPEFEED(PIPEFEED),
        .POOLLOOKAHEAD(POOLLOOKAHEAD)
    ) mc (
        .Clk(Clk), .Reset(Reset),
        .N(N), .NumOfReads(NumOfReads),
        .NumOfChunks(NumOfChunks), .NInvalidBits(NInvalidBits),
        .cfg_valid(cfg_valid), .cfg_ready(cfg_ready),
        .config_error(config_error), .config_error_code(config_error_code),
        .error_valid(error_valid), .error_ack(error_ack),
        .error_chunks(error_chunks), .error_depth(error_depth),
        .error_result_count(error_result_count),
        .fill_valid(fill_valid), .fill_data(fill_data),
        .fill_ready(fill_ready), .buf_ended(buf_ended), .buf_sel(buf_sel),
        .result_core(result_core), .result_chunks(result_chunks),
        .result_low(result_low), .result_high(result_high),
        .result_true(result_true), .result_false(result_false),
        .result_valid(result_valid), .result_ready(result_ready),
        .result_id(result_id),
        .Burst_L(Burst_L), .BurstEnd_L(BurstEnd_L), .FirstWord_L(FirstWord_L),
        .Burst_H(Burst_H), .BurstEnd_H(BurstEnd_H), .FirstWord_H(FirstWord_H),
        .gen_l_addr(gen_l_addr), .gen_l_en(gen_l_en),
        .gen_l_data(gen_l_data), .gen_l_ready(gen_l_ready),
        .gen_h_addr(gen_h_addr), .gen_h_en(gen_h_en),
        .gen_h_data(gen_h_data), .gen_h_ready(gen_h_ready),
        .ti_l_addr(ti_l_addr), .ti_l_en(ti_l_en),
        .ti_l_data(ti_l_data), .ti_l_ready(ti_l_ready),
        .ti_h_addr(ti_h_addr), .ti_h_en(ti_h_en),
        .ti_h_data(ti_h_data), .ti_h_ready(ti_h_ready)
    );

endmodule
