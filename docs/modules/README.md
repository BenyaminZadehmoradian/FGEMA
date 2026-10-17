# FGEMA module documentation

One file per module. Each explains what the module does, where it sits in `mc_top`, its
parameters and ports, how it works (with the code quoted at exact line numbers), a cycle-level
example, what is active or unused in this build, its resources in the seed-3 implementation, and
how it is verified. Start with [mc_top.md](mc_top.md); the package overview is
[../../README.md](../../README.md), and the architecture figure is
[Fig. 1](../fgema_architecture.png).

| Module | Role | Document | Figures |
|---|---|---|---|
| `mc_top` | FGEMA top: 4 GEMA cores + management layer | [mc_top.md](mc_top.md) | [Fig. 1](../fgema_architecture.png), [Fig. 20](fig20_read_lifecycle.png), [Fig. 21](fig21_mc_top_timing.png) |
| `mc_pins` | implementation top: mc_top on package pins, UCF | [mc_pins.md](mc_pins.md) | [Fig. 2](fig02_mc_pins.png) |
| `mc_buffer` | read buffer, one per core (two slots) | [mc_buffer.md](mc_buffer.md) | [Fig. 3](fig03_mc_buffer.png), [Fig. 25](fig25_buffer_handshake.png) |
| `mc_sched` | write scheduler: which buffer takes the next fill | [mc_sched.md](mc_sched.md) | [Fig. 4](fig04_mc_sched.png) |
| `mc_start` | staggered start of the cores | [mc_start.md](mc_start.md) | [Fig. 5](fig05_mc_start.png), [Fig. 26](fig26_start_chain.png) |
| `mc_result` | result collector, finish order | [mc_result.md](mc_result.md) | [Fig. 6](fig06_mc_result.png), [Fig. 30](fig30_mc_result_timing.png) |
| `mc_queue` | order queue (in mc_result and mc_layer_arb) | [mc_queue.md](mc_queue.md) | [Fig. 7](fig07_mc_queue.png), [Fig. 31](fig31_mc_queue_steps.png) |
| `mc_layer_arb` | layer arbiter; the shared layer memories | [mc_layer_arb.md](mc_layer_arb.md) | [Fig. 8](fig08_shared_layers.png), [Fig. 9](fig09_mc_layer_arb.png), [Fig. 35](fig35_layer0_handover.png) |
| `mc_lane_join` | joins the L and H lane ends of a layer | [mc_lane_join.md](mc_lane_join.md) | [Fig. 9](fig09_mc_layer_arb.png) |
| `mc_mux` | one-hot mux: the owner core drives a shared memory | [mc_mux.md](mc_mux.md) | [Fig. 9](fig09_mc_layer_arb.png) |
| `mc_portpool` | channel pool for DRAM channels 1-2, merges L/H duplicates | [mc_portpool.md](mc_portpool.md) | [Fig. 10](fig10_mc_portpool.png), [Fig. 40](fig40_pool_merge_timing.png), [Fig. 42](fig42_pool_burst_timing.png) |
| `mc_port` | tagged memory port (IIT interfaces, and inside the pool) | [mc_port.md](mc_port.md) | [Fig. 11](fig11_mc_port.png), [Fig. 41](fig41_mc_port_timing.png) |
| GEMA core | the core in FGEMA and all 113 changes against GEMA | [gema_core.md](gema_core.md) | [Fig. 12](fig12_gema_core.png), [Fig. 13](fig13_core_changes.png), [Fig. 45](fig45_rch_states.png), [Fig. 46](fig46_layer_fsm.png), [Fig. 47](fig47_switch_timing.png) |

## Notes common to all documents

- **Configuration** everywhere is the reported 100 MHz build: NC = 4, POOL = 1, FEEDW = 1,
  TAGGED = 1, RELFIN = 1 (a core's `Finish` also releases the layers it holds), other parameters
  as in `rtl/mc_top.v` (see the README, "Configuration").
- **Memory naming.** GEMA's paper describes two DRAM channels (L and H). GEMA's RTL and testbench
  have four separate memory interfaces: DRAM channel 1 (L) and DRAM channel 2 (H) for IP-BWT/CPO,
  and the IIT interfaces L and H ("IIT Interface L/H" in Fig. 1). FGEMA keeps these
  interfaces exactly as GEMA's testbench has them.
- **Cycle numbers in the timing figures** come from runs of this package's testbench with an extra
  probe that only observes signals (kept outside the package); each of those runs still ends with
  `ALL PASS (500 results, 49614 clocks)`. Rows derived from the RTL rather than simulated are
  marked in each document.
- **Code comments.** The RTL comments that were older than the code have been corrected (code
  tokens unchanged), and the documents describe the corrected comments. Where a comment still names
  a test or tool of the MCGEMA project that is not in this package, the document says so.
- **Not exercised by the package testbench:** `result_ready = 0` (back-pressure), `buf_ended ≠ 0`,
  the configuration error path, and a range violation inside a layer. The last case, the layer
  release on `Finish` (`RELFIN`), is covered by the unit test `sim/unit/tb_relfin.v`
  (`sim/unit/run_relfin.sh`), not by the system test (see [mc_layer_arb.md](mc_layer_arb.md)).
