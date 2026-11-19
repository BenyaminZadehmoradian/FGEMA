# Running FGEMA in the ISE 14.7 GUI (Project Navigator)

`impl/build.sh` and `sim/run_sim.sh` are the reference flows. This page gives the same
build, setting by setting, for ISE Project Navigator. With these settings the GUI build
reproduces the reported run exactly: seed 3, 0 timing errors, 10.000 ns, and the same
resources as `top_map.mrp` (47,815 LUTs, 17,576 slices, 393 RAMB36, 86 RAMB18,
544 DSP48E1, 466 IOBs).

`<repo>` below is the folder of this repository.

## 1. Prepare

```bash
cd <repo>/data && ./unpack.sh          # needed for simulation only; checks every sha256
source /opt/Xilinx/14.7/ISE_DS/settings64.sh
ise &
```

## 2. Create the project

**File → New Project**

* Name and location: any folder, for example a folder next to `<repo>`.
* Top-level source type: **HDL**.
* Project settings:

  | Field | Value |
  |---|---|
  | Family | Kintex7 |
  | Device | XC7K410T |
  | Package | **FBG900** (not FFG900) |
  | Speed | -3 |
  | Synthesis Tool | XST (VHDL/Verilog) |
  | Simulator | ISim (VHDL/Verilog) |
  | Preferred Language | Verilog |

## 3. Add the sources

**Project → Add Source**:

* all 27 files in `rtl/`;
* `impl/mc_pins.v`;
* the 11 wrappers `sim/ip/*.v` (XST reads only their module headers);
* `impl/mc_pins.ucf`.

Copy the 11 netlists `impl/ip/*.ngc` into the project folder **and** into a folder
`ipcore_dir` inside it. XST and NGDBuild take the layer memories from these netlists.

In the Design panel (View: **Implementation**), right-click `mc_pins` → **Set as Top Module**.

## 4. Synthesis options

Right-click **Synthesize - XST** → **Process Properties**. Set **Property display level**
to **Advanced** first, otherwise some fields are hidden.

| Category / field | Value | `build.sh` |
|---|---|---|
| Synthesis Options → Optimization Goal | Speed | `-opt_mode Speed` |
| Synthesis Options → Optimization Effort | Normal | `-opt_level 1` |
| Synthesis Options → Keep Hierarchy | Soft | `-keep_hierarchy soft` |
| Synthesis Options → **Generics, Parameters** | **`NC=4 POOL=1`** | `-generics {NC=4 POOL=1}` |
| Synthesis Options → **Verilog Macros** | **`MCGEMA_NO_DEBUG_PORTS`** | `-define {MCGEMA_NO_DEBUG_PORTS}` |
| Synthesis Options → Cores Search Directories | `ipcore_dir` | `-sd {"ipcore_dir"}` |
| Synthesis Options → Read Cores | Yes | `-read_cores YES` |
| HDL Options → RAM Extraction / ROM Extraction | Yes | `-ram_extract Yes -rom_extract Yes` |
| Xilinx Specific Options → Add I/O Buffers | Yes | `-iobuf YES` |
| Xilinx Specific Options → Use DSP Block | Auto | `-use_dsp48 Auto` |

Leave every other field at its default.

## 5. Implementation options

**Translate** (right-click → Process Properties): defaults.

**Map** (right-click → Process Properties, display level Advanced):

| Field | Value | `build.sh` |
|---|---|---|
| Placer Effort Level | High | `-ol high` |
| Placer Extra Effort | None | `-xt 0` |
| Starting Placer Cost Table (1-100) | **3** (the placement seed) | `-t 3` |
| Combinatorial Logic Optimization | **off** | `-logic_opt off` |
| Register Duplication | Off | `-register_duplication off` |
| Global Optimization | Off | `-global_opt off` |
| Register Ordering | 4 | `-r 4` |
| Enable Multi-Threading | Off | `-mt off` |
| Pack I/O Registers/Latches into IOBs | Off | `-pr off` |
| LUT Combining | Off | `-lc off` |
| Power Reduction | Off | `-power off` |
| Generate Detailed MAP Report | checked | `-detail` |

**Place & Route**: Place & Route Effort Level (Overall) **High** (`-ol high`),
Enable Multi-Threading **Off**.

## 6. Run

Double-click **Implement Design** (it runs synthesis first), then
**Generate Post-Place & Route Static Timing**. The whole run takes about an hour.

Before waiting for MAP, check that the generics and the macro reached XST:

```bash
cd <project folder>
grep -E "generics|define" mc_pins.xst   # both lines must be present
grep -m1 "<mc_top" mc_pins.syr          # Elaborating module <mc_top(NC=4,POOL=1,FEEDW=1)>
```

## 7. Check the result

```bash
grep -A4 "^Timing summary" mc_pins.twr
grep -E "Number of Slice LUTs:|Number of occupied Slices|RAMB36E1|RAMB18E1|DSP48E1s|bonded IOBs" mc_pins_map.mrp
cat mc_pins.cmd_log                     # the exact command lines ISE ran
```

Expected for seed 3: `Timing errors: 0`, `Minimum period is 10.000ns`, and the resources
listed at the top of this page. Compare `mc_pins.cmd_log` with the commands in
`impl/build.sh`: the MAP and PAR lines must carry the same options.

Other placement seeds (Map → Starting Placer Cost Table) land within about 1-2 % of
100 MHz; see "Frequency per seed" in the README.

## 8. Settings that change the result

These three mistakes were each seen in GUI builds of this package; each one gives a
different design or placement, so the numbers no longer match the reported run:

| Symptom | Cause | Fix |
|---|---|---|
| `-p xc7k410t-ffg900-3` in `mc_pins.cmd_log` | wrong package | Design Properties → Package **FBG900** |
| `map ... -logic_opt on`, "Running physical synthesis" in the MAP log | Combinatorial Logic Optimization checked | uncheck it |
| `<mc_top(NC=4,POOL=0,...)>` in `mc_pins.syr`; no `-generics` line in `mc_pins.xst` | generics not entered (display level was not Advanced) | set `NC=4 POOL=1` and `MCGEMA_NO_DEBUG_PORTS` as in section 4 |

After changing a setting, use **Project → Cleanup Project Files** (or right-click
Implement Design → **Rerun All**) so synthesis runs again.

### Expected warnings

* NGDBuild 452 `logical net ... has no driver` (`Done_v`, `CorrectedPrediction_L`,
  `CorrectedArrayData_H` of layers 0-2 in every core) and NGDBuild 478
  `Reset_BUFGP drives no clock pins`.
* MAP `LIT:702 PAD symbol ... is not constrained (LOC)`: there is no board, only `Clk`
  has a pin location.
* PAR 288 `... RAMD_O has no load`: unused read ports of the read-buffer LUT RAMs.

## 9. Simulation in the GUI (optional)

`./sim/run_sim.sh` does this in one command and also checks every read. In the GUI:

1. Switch the Design panel View to **Simulation**, add `sim/tb_fgema.v` and set
   `tb_fgema` as top.
2. ISim opens the memory images and read set by name from the project folder: link or
   copy `data/unpacked/*` and `sim/ip/*.mif` into the project folder.
3. Simulate Behavioral Model → Process Properties: Simulation Run Time `all`. For the RTL
   that is implemented, add `MCGEMA_NO_DEBUG_PORTS` under Verilog Macros (the result is
   the same either way).
4. Expected console output: `ALL PASS  (500 results, 49614 clocks)`. Then check every
   read against GEMA:

   ```bash
   python3 <repo>/sim/check_results.py <repo>/sim/expected_L1024_500_2.txt ReadId_Results_1024_500_LISA_2.txt
   ```

   It must print `mismatches 0` and `PASS: every read agrees with GEMA`.
