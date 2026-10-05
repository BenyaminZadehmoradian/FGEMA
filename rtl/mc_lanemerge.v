//==============================================================================
//  STATUS: CORRECT, and measured to be NOT WORTH ENABLING. LANEMERGE stays 0.
//
//  This module now passes everything: its own unit bench at N = 1, 3 and 4 and
//  as a pass-through, and the full per-read gate at read lengths 21, 1024 and
//  4116. It took seven versions to get there. It buys nothing:
//
//      read length 21   : 21,371 cycles vs 21,522   -0.70%
//      read length 1024 : 54,163 cycles vs 54,056   +0.20%
//      read length 4116 : 133,179 cycles vs 132,880 +0.23%
//
//  Slightly FASTER on short reads, slightly SLOWER on long ones. That is the
//  outcome the analysis predicted before a line was written, and it is the
//  reason the default is off: with the two memory channels nailed one to each
//  lane, removing a request from the high channel does not shorten the low
//  channel's queue, and a merged high request now waits on the low channel
//  instead of being served beside it. The saving needs the channels pooled so
//  either can serve either lane, and pooling was ruled out -- owner, 2026-09-13:
//  "Dram را تغییر نده".
//
//  THE SEVEN VERSIONS, because each failure says something true
//  ------------------------------------------------------------
//    1. merged bursts, cleared on the first ready
//         -> stall. A burst is ONE strobe answered by MANY readies.
//    2. single-word requests only
//         -> passed at 21 and 1024, 0.85% and 0.44% faster, and FAILED at 4116
//            with 2 wrong reads in 500. The best argument in this project for
//            judging on per-read comparison rather than on speed.
//    3. matched the answer against the channel's m_addr
//         -> hung. m_addr already carries the NEXT request on a cycle that
//            both answers one and issues another.
//    4. mc_port grew ans_addr, the address of the request it is answering,
//       from the head of its own in-order record
//         -> identical to version 2 to the cycle, so mis-attribution was never
//            the bug. ans_addr is kept: read-only, behaviour-neutral, and the
//            tag this untagged interface never had.
//    5. also held the merged word after Ready
//         -> 17% fewer cycles and all three lengths wrong. Holding alone is not
//            enough; the live answer has to win in its own cycle.
//    6. let the port's answer win in the cycle it lands, and excluded the first
//       word of a burst using First
//         -> unit bench passed, full design deadlocked at its first read.
//            FirstWord is COMMENTED OUT in GEMA (LISA.v), so the net is
//            undriven and reads as X, and an X in this expression poisons
//            everything downstream. The bench drove First explicitly and so
//            could not see it.
//    7. use BurstEnd instead, which IS driven: Burst=0 AND BurstEnd=1 is a
//       standalone read, neither the start of a burst nor inside one
//         -> correct everywhere, and worth nothing.
//
//  Version 6 is the second lesson: a unit bench that drives a signal the real
//  design leaves floating will pass while the design hangs. The bench records
//  that gap next to its Mealy parameter.
//==============================================================================
//==============================================================================
//  mc_lanemerge.v  --  one memory transaction for two lanes that want the same
//                      word in the same cycle.
//
//  WHY IT EXISTS
//  -------------
//  Each GEMA core walks a low and a high index of the same search range, and
//  each index has its own memory lane. Measured on the profiler (WORK-LANESHARE-01,
//  read length 1024, 500 reads, 2% error):
//
//    reuse within ONE lane .................... 1.4% to 3.6%   (nothing to win)
//    reuse across the two lanes of one core ... 47.1%          (the whole prize)
//    ... and it is the same 47.1% at NC=1, 2 and 4, so none of it is between
//        cores: at one core there is no other core to share with.
//    a window of depth ONE catches 45.1% of it, depth 16 only 46.4%, so no
//        cache is needed.
//    of 35,764 cycles where both lanes strobe, 33,395 are at the SAME address:
//        89.4% of every genome request the design makes.
//
//  So the two lanes do not merely revisit each other's data -- they ask for the
//  same word at the same instant. That is a request to merge, not a cache to
//  build. Nothing is stored, nothing can go stale.
//
//  WHAT IT DOES NOT DO
//  -------------------
//  It does not touch the memory. There are still exactly two channels, the same
//  two the reference GEMA has, each still driven only by its own lane. A merged
//  request goes out on the LOW channel because that is the lane that owns it;
//  the high channel simply sees one request fewer. Owner instruction, 2026-09-13:
//  "Dram را تغییر نده".
//
//  BURSTS ARE EXCLUDED, AND THE REASON IS IN mc_port
//  -------------------------------------------------
//  A burst is ONE strobe answered by MANY readies -- mc_port says so in its own
//  comment, and it is why that module needs a silence interlock rather than an
//  in-flight flag. A first version of this module merged bursts too, cleared
//  its pending flag on the first ready, and the high lane then waited for ever
//  for the rest of the words. The gate caught it as a no-progress stall.
//
//  Merging a burst correctly means mirroring every ready of that burst to the
//  other lane and knowing exactly when the burst ends, which the port itself
//  only approximates by waiting for silence. Rather than guess at that, this
//  module merges ONLY single-word requests, where one strobe is answered by
//  exactly one ready and nothing can be left half delivered.
//
//  The cost of that decision is most of the prize: of the 33,395 same-address
//  cycles at NC=1, 27,267 involve a burst, so only 6,128 -- about 8% of all
//  genome requests -- are merged here. Extending this to bursts is the work
//  that remains, and it needs GEMA's burst-termination protocol pinned down
//  first.
//
//  PROTOCOL
//  --------
//  A request is a ONE-CYCLE strobe carrying its address and burst control, not
//  a level held until Ready. So the merge is decided in the strobe cycle and
//  remembered: while a merge is pending for core k the high port is told
//  nothing, and the low port's answer is handed to both lanes in the same
//  cycle it arrives.
//
//  A strobe that the port does not grant this cycle is DROPPED, not queued
//  (mc_port with PREEMPT=0 raises no_token for it and the core strobes again
//  later). A merge must therefore not be remembered for a strobe that was
//  dropped: doing so masks the high lane for ever and the core never finishes.
//  That is what l_no_token is for, and it is the second bug this module had.
//==============================================================================
`timescale 1 ns / 1 ps

module mc_lanemerge #(
    parameter N  = 4,
    parameter AW = 25,
    parameter DW = 66
)(
    input                   Clk,
    input                   Reset,

    // from the cores, untouched
    input       [N*AW-1:0]  l_addr,
    input       [N-1:0]     l_read,
    input       [N-1:0]     l_burst,
    input       [N-1:0]     l_bend,
    input       [N*AW-1:0]  h_addr,
    input       [N-1:0]     h_read,
    input       [N-1:0]     h_burst,
    input       [N-1:0]     h_bend,

    // to the high port: the same requests, minus the merged ones
    output      [N-1:0]     h_read_o,

    // the low port dropped this core's strobe this cycle (PREEMPT=0)
    input       [N-1:0]     l_no_token,

    // the address the low channel is actually serving this cycle. A burst holds
    // it for the whole burst, so it is what tells a merged single-word answer
    // apart from a burst word streaming to the same core.
    input       [AW-1:0]    l_maddr,

    // the low port's answer, and the high lane's answer as the ports made it
    input       [N-1:0]     l_ready_p,
    input       [N*DW-1:0]  l_data_p,
    input       [N-1:0]     h_ready_p,
    input       [N*DW-1:0]  h_data_p,

    // what the cores see
    output      [N-1:0]     h_ready_o,
    output      [N*DW-1:0]  h_data_o,

    // one pulse per merged transaction, for the profiler
    output      [N-1:0]     merged_o
);

    // A pair is mergeable when both lanes are asking, for the same word, with
    // the same burst sideband. The sideband test is what keeps a burst whole.
    wire [N-1:0]  same;
    reg  [N-1:0]  pend;
    reg  [AW-1:0] hold [0:N-1];   // the address this core's merge is waiting for

    // THE WORD HAS TO BE HELD, NOT JUST PULSED.
    // mc_port says it in its own comment: GEMA does not consume MemData only on
    // the Ready edge -- Layer3 wires it into a BRAM write port and the
    // controller strobes that write AFTER Ready. That is why mc_port keeps a
    // `hold` register per core. A merged answer needs the same treatment: if
    // the high lane's data reverts to the high port's stale held word the cycle
    // after Ready, the core writes the stale word. Rare, workload dependent,
    // and exactly the 2-wrong-reads-in-500 the gate found at read length 4116.
    reg  [DW-1:0] mhold [0:N-1];
    reg  [N-1:0]  mvalid;

    genvar g;
    generate
        for (g = 0; g < N; g = g + 1) begin : lane
            // Standalone single-word reads only.
            //
            // Burst=0 alone is NOT enough: the FIRST word of a burst also
            // carries Burst=0, and it is the strobe that starts the memory's
            // per-channel burst counter. Merging it suppressed the high
            // channel's strobe, that counter never started, and every later
            // word came back one position out -- the unit test reports it as
            // the high lane receiving the word of the address below.
            //
            // The obvious guard, First, cannot be used: in GEMA the assignment
            // to FirstWord is COMMENTED OUT (LISA.v), so the net is undriven
            // and reads as X. Putting it in this expression turned `same` into
            // X and deadlocked the whole design at its first read, while the
            // unit bench -- which drives First explicitly -- passed. That gap
            // between bench and design is recorded in the bench as well.
            //
            // BurstEnd is genuinely driven (MemoryController) and marks the
            // last word, so Burst=0 AND BurstEnd=1 is a standalone read: not
            // the start of a burst, not inside one.
            assign same[g] = l_read[g] && h_read[g]
                          && (l_addr[g*AW +: AW] == h_addr[g*AW +: AW])
                          && !l_burst[g] && !h_burst[g]
                          && l_bend[g]  && h_bend[g];

            // A merge is only worth remembering if the low strobe was actually
            // taken. If it was dropped, both lanes strobe again next time and
            // nothing has been lost.
            wire take = same[g] && !l_no_token[g];

            // withhold the high request while this word is being fetched by the
            // low lane, and hand the low lane's answer to both
            wire mine = pend[g] && l_ready_p[g] && (l_maddr == hold[g]);
            // The strobe is withheld while a merge is in flight -- but NOT on
            // the edge the merge completes. GEMA's controller is a Mealy
            // machine here: it raises the next strobe in the same cycle it
            // sees Ready. Testing `pend` alone swallowed that strobe and the
            // whole design deadlocked at the first read.
            assign h_read_o[g]  = h_read[g] && !(take || (pend[g] && !mine));

            // The answer belongs to THIS merge only if the channel is serving
            // the very address the merge is waiting for. Without this test a
            // burst word streaming to the same core is mistaken for the merged
            // single-word answer -- measured as 2 wrong reads in 500 at read
            // length 4116, which the correctness gate rejected.

            assign h_ready_o[g] = pend[g] ? mine : h_ready_p[g];
            // While the merge is in flight: the low channel's word. After it:
            // the merged word, but ONLY until the high port delivers a real
            // answer -- and the port's own answer wins in the cycle it lands,
            // not the cycle after. mvalid is a register, so testing it alone
            // showed the stale merged word on the very edge the core samples
            // its next answer; the unit test caught that as the high lane
            // receiving a word from several transactions ago.
            assign h_data_o[g*DW +: DW] =
                  pend[g]                       ? l_data_p[g*DW +: DW]
                : (mvalid[g] && !h_ready_p[g])  ? mhold[g]
                                                : h_data_p[g*DW +: DW];
            assign merged_o[g]  = mine;

            always @(posedge Clk, posedge Reset) begin
                if (Reset) begin
                    pend[g]   <= 1'b0;
                    hold[g]   <= {AW{1'b0}};
                    mvalid[g] <= 1'b0;
                    mhold[g]  <= {DW{1'b0}};
                end
                else begin
                    if (pend[g])
                        pend[g] <= !mine;           // held until ITS answer lands
                    else begin
                        pend[g] <= take;
                        if (take) hold[g] <= l_addr[g*AW +: AW];
                    end
                    // keep the merged word until the high port answers for real
                    if (mine) begin
                        mhold[g]  <= l_data_p[g*DW +: DW];
                        mvalid[g] <= 1'b1;
                    end
                    else if (h_ready_p[g])
                        mvalid[g] <= 1'b0;
                end
            end
        end
    endgenerate

    // The invariant that matters with a strobe protocol: while a merge is
    // pending the core is waiting for that answer, so it must not strobe the
    // high lane again. If it did, the strobe would be swallowed and the core
    // would wait for ever -- better to stop and say so than to hang.
    // synthesis translate_off
    integer ck;
    always @(posedge Clk) if (!Reset) begin
        for (ck = 0; ck < N; ck = ck + 1)
            if (pend[ck] && h_read[ck] && !l_ready_p[ck]) begin
                $display("FATAL: mc_lanemerge core %0d strobed the high lane while a merge was pending", ck);
                $finish;
            end
    end
    // synthesis translate_on

endmodule
