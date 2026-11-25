<div dir="rtl">

# تغییرات `LISA_Datapath.v` در FGEMA نسبت به GEMA

**در یک جمله:** `LISA_Datapath` همان بخش E-RMI است، یعنی چهار layer. FGEMA در این فایل هم هیچ محاسبه‌ای
را عوض نکرده است؛ فقط سیم‌هایی را که از `LISA` می‌آیند، به layerها می‌رساند.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/LISA_Datapath.v`
- فایل FGEMA: [`rtl/LISA_Datapath.v`](../rtl/LISA_Datapath.v)
- ۱۱ تغییر دارد. ۴ تای آن‌ها فقط فاصله‌گذاری است.
- پیش از این فصل، فصل [LISA.v](LISA.md) را بخوانید. اصطلاح‌ها (layer، `M` و `B`، stall، handshake) آنجا
  توضیح داده شده‌اند.

## ۱. این ماژول چه کار می‌کند؟

`LISA_Datapath` مثل یک **خط تولید** با چهار ایستگاه است. هر ایستگاه یک layer است و حدسِ ایستگاه قبلی را
دقیق‌تر می‌کند.

![inside](fig/LISA_Datapath/fig_inside.svg)

داخل آن این‌ها هست:

- **چهار layer:** `Layer0`، `Layer1`، `Layer2` و `Layer3`.
- **عددهای layer 0:** layer 0 فقط یک مدل دارد. `M` و `B` آن در memory نیستند؛ دو عدد ثابت‌اند که موقع
  شروع (سیگنال `Init`) در دو register نوشته می‌شوند (`M_L0` و `B_L0`).
- **`MemoryController`:** داده‌ی layer 3 را از DRAM می‌آورد.

مثال: برای یک chunk، layer 0 با `M` و `B` ثابت خودش حدس اول را می‌زند. این حدس به layer 1 می‌رود. layer 1
آن را دقیق‌تر می‌کند و به layer 2 می‌دهد. بعد layer 2 و در آخر layer 3.

## ۲. FGEMA چه چیزی را عوض کرده؟

در فصل LISA دیدیم که memoryها به `mc_top` رفتند و سیم‌هایشان باید از چند «در» رد شوند. **`LISA_Datapath`
دومین در است.** سیم‌ها از `LISA` وارد آن می‌شوند و از آنجا به هر layer می‌رسند.

![passthrough](fig/LISA_Datapath/fig_passthrough.svg)

سه دسته سیم از این ماژول رد می‌شوند:

1. **سیم‌های memory** (نارنجی): برای layer 0، 1 و 2، هر کدام 14 سیم.
2. **سیم‌های صبر** (قرمز): `Interrupt_L0` تا `Interrupt_L3`، یکی برای هر layer.
3. **سیم‌های خبر** (سبز): `ip_start`، `ip_end`، `Pip1` و `Pip2`، از layerها به بالا.

یک فرق کوچک با `LISA`: سیم `Interrupt_per` اینجا نمی‌آید، چون به `ReadChunkHandling` می‌رود که داخل
`LISA` است، نه داخل `LISA_Datapath`.

## ۳. تغییرها یکی‌یکی

برای دیدن کد دقیق هر تغییر، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

۷ خط توضیح در اول فایل. کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA_Datapath.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA_Datapath.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#11 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


### تغییر 2: parameterها و portها

این تغییر همان کاری را می‌کند که تغییر 2 در `LISA.v` کرد:

- **parameterهای جدید:** همان عرض‌ها (`MW_out_L0 = 88` و بقیه). دلیلش در
  [فصل LISA، بخش ۲-الف](LISA.md) آمده است.
- **ورودی‌های صبر:** چهار ورودی `Interrupt_L0` تا `Interrupt_L3`.
- **memory portها:** همان 42 port، یعنی 14 تا برای هر کدام از layer 0، 1 و 2.
- **خروجی‌های خبر:** 6 خروجی `Search_*` در GEMA حذف شدند و 20 خروجی جدید آمدند.

آن 20 خروجی جدید:

</div>

```verilog
Pip1  Pip2
// start / end of L and H, layer 0..2
ip_start_L_L0  ip_end_L_L0
ip_start_H_L0  ip_end_H_L0
ip_start_L_L1  ip_end_L_L1
ip_start_H_L1  ip_end_H_L1
ip_start_L_L2  ip_end_L_L2
ip_start_H_L2  ip_end_H_L2
// "I want layer k":
ip_start_L0  ip_start_L1
ip_start_L2  ip_start_L3
// end of layer 3:
ip_end_L_L3  ip_end_H_L3
```

<div dir="rtl">

`LISA` همین 20 خروجی را دارد، به‌اضافه‌ی چهار خروجی دیگر (`Req`، `Req_p`، `Switch_start` و `Switch_end`)
که از جای دیگری می‌آیند. معنی هر کدام در [فصل LISA، بخش ۲-ه](LISA.md) آمده است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 33 تا 231 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (136 new line(s), replaces 61) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	  parameter ADW       = 66,
//       - GEMA had: 	  parameter DW        = 42,
//       - GEMA had:       parameter AIW_L0    = 9,
//       - GEMA had: 	  parameter MW_L0     = 88,
//       - GEMA had: 	  parameter BW_L0     = 11,
//       - GEMA had: 	  parameter AIW_L1    = 13,
//       - GEMA had: 	  parameter MW_L1     = 88,
//       - GEMA had: 	  parameter BW_L1     = 61,
//       - GEMA had:       parameter AIW_L2    = 17,
//       - GEMA had: 	  parameter MW_L2     = 88,
//       - GEMA had: 	  parameter BW_L2     = 67,
//       - GEMA had: 	  parameter AIW_L3    = 8,
//       - GEMA had: 	  parameter MIW       = 24,
//       - GEMA had: 	  parameter MW_L3     = 88,
//       - GEMA had: 	  parameter BW_L3     = 74)
//       - GEMA had: 	 (input                   Clk,
//       - GEMA had: 	  input                   Reset,
//       - GEMA had: 	  input                   Ready_L,
//       - GEMA had: 	  input                   Ready_H,
//       - GEMA had: 	  input                   HLDataSel,
//       - GEMA had: 	  input                   ZeroInvalidNTs,
//       - GEMA had: 	  input                   Init,
//       - GEMA had: 	  input                   Start_L0,
//       - GEMA had: 	  input                   Start_L1,
//       - GEMA had: 	  input                   Start_L2,
//       - GEMA had: 	  input                   Start_L3,
//       - GEMA had: 	  input                   LoadMB_L0,
//       - GEMA had: 	  input                   LoadMB_L1,
//       - GEMA had: 	  input                   LoadMB_L2,
//       - GEMA had: 	  input                   LoadMB_L3,
//       - GEMA had:       input      [ADW-1:0]    InputData_L,
//       - GEMA had: 	  input      [ADW-1:0]    InputData_H,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_L,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_H,
//       - GEMA had: 	  output     [MIW-1:0]    Address_L,
//       - GEMA had: 	  output     [MIW-1:0]    Address_H,
//       - GEMA had: 	  output                  Read_L,
//       - GEMA had: 	  output                  Read_H,
//       - GEMA had: 	  output                  Burst_L,
//       - GEMA had: 	  output                  Burst_H,
//       - GEMA had: 	  output                  FirstWord_L,
//       - GEMA had: 	  output                  FirstWord_H,
//       - GEMA had: 	  output                  BurstEnd_L,
//       - GEMA had: 	  output                  BurstEnd_H,
//       - GEMA had: 	  output                  RangeViolation_L0,
//       - GEMA had:       output                  RangeViolation_L1,
//       - GEMA had:       output                  RangeViolation_L2,
//       - GEMA had:       output                  RangeViolation_L3,
//       - GEMA had: 	  output                  Corrected_L0,
//       - GEMA had: 	  output                  Corrected_L1,
//       - GEMA had: 	  output                  Corrected_L2,
//       - GEMA had: 	  output                  Corrected_L3,
//       - GEMA had: 	  output     [DW-1:0]     CorrectedArrayData,
//       - GEMA had: 	  output     [MIW-1:0]    Next_Low,
//       - GEMA had: 	  output     [MIW-1:0]    Next_High,
//       - GEMA had: 	  output Search_L_L0,
//       - GEMA had: output Search_H_L0,
//       - GEMA had: output Search_L_L1,
//       - GEMA had: output Search_H_L1,
//       - GEMA had: output Search_L_L2,
//       - GEMA had: output Search_H_L2
	parameter ADW       = 66,
	parameter DW        = 42,
	parameter AIW_L0    = 9,
	parameter MW_L0     = 88,
	parameter BW_L0     = 11,
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
	parameter AIW_L1    = 13,
	parameter MW_L1     = 88,
	parameter BW_L1     = 61,
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
	parameter AIW_L2    = 17,
	parameter MW_L2     = 88,
	parameter BW_L2     = 67,
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
	parameter AIW_L3    = 8,
	parameter MIW       = 24,
	parameter MW_L3     = 88,
	parameter BW_L3     = 74,
	parameter AIW       = 9,
	parameter MW_out    = 88,
	parameter BW_out    = 61)
	(input                  Clk,
	input                   Reset,
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
	input					Interrupt_L3,
	input                   Ready_L,
	input                   Ready_H,
	input                   HLDataSel,
	input                   ZeroInvalidNTs,
	input                   Init,
	input                   Start_L0,
	input                   Start_L1,
	input                   Start_L2,
	input                   Start_L3,
	input                   LoadMB_L0,
	input                   LoadMB_L1,
	input                   LoadMB_L2,
	input                   LoadMB_L3,
	input  [ADW-1:0]        InputData_L,
	input  [ADW-1:0]        InputData_H,
	input  [ADW-1:0]        MemData_L,
	input  [ADW-1:0]        MemData_H,
	//
	input  [ADW-1:0]        ArrayData_L_L0,
	output [AIW_L0-1:0]     ArrayAddress_L_L0,
	input  [ADW-1:0]        ArrayData_H_L0,
	output [AIW_L0-1:0]     ArrayAddress_H_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_L_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_L_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_H_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_H_L0,
	output [AIW_L0-1:0]     NextMB_Index_L_L0,
	output [AIW_L0-1:0]     NextMB_Index_H_L0,
	output                  MemReadEn_L_L0,
	output                  MemReadEn_H_L0,
	output                  ReadNextMB_L_L0,
	output                  ReadNextMB_H_L0,
	//
	input  [ADW-1:0]        ArrayData_L_L1,
	output [AIW_L1-1:0]     ArrayAddress_L_L1,
	input  [ADW-1:0]        ArrayData_H_L1,
	output [AIW_L1-1:0]     ArrayAddress_H_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_L_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_L_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_H_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_H_L1,
	output [AIW_L1-1:0]     NextMB_Index_L_L1,
	output [AIW_L1-1:0]     NextMB_Index_H_L1,
	output                  MemReadEn_L_L1,
	output                  MemReadEn_H_L1,
	output                  ReadNextMB_L_L1,
	output                  ReadNextMB_H_L1,
	//
	input  [ADW-1:0]        ArrayData_L_L2,
	output [AIW_L2-1:0]     ArrayAddress_L_L2,
	input  [ADW-1:0]        ArrayData_H_L2,
	output [AIW_L2-1:0]     ArrayAddress_H_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_L_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_L_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_H_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_H_L2,
	output [AIW_L2-1:0]     NextMB_Index_L_L2,
	output [AIW_L2-1:0]     NextMB_Index_H_L2,
	output                  MemReadEn_L_L2,
	output                  MemReadEn_H_L2,
	output                  ReadNextMB_L_L2,
	output                  ReadNextMB_H_L2,
	//
	output [MIW-1:0]    	Address_L,
	output [MIW-1:0]    	Address_H,
	output                  Read_L,
	output                  Read_H,
	output                  Burst_L,
	output                  Burst_H,
	output                  FirstWord_L,
	output                  FirstWord_H,
	output                  BurstEnd_L,
	output                  BurstEnd_H,
	output                  RangeViolation_L0,
	output                  RangeViolation_L1,
	output                  RangeViolation_L2,
	output                  RangeViolation_L3,
	output                  Corrected_L0,
	output                  Corrected_L1,
	output                  Corrected_L2,
	output                  Corrected_L3,
	output [DW-1:0]     	CorrectedArrayData,
	output [MIW-1:0]    	Next_Low,
	output [MIW-1:0]    	Next_High,
	output 				    Pip1,
	output 				    Pip2,
	output ip_start_L_L0,
	output ip_end_L_L0,
	output ip_start_H_L0,
	output ip_end_H_L0,
	output ip_start_L_L1,
	output ip_end_L_L1,
	output ip_start_H_L1,
	output ip_end_H_L1,
	output ip_start_L_L2,
	output ip_end_L_L2,
	output ip_start_H_L2,
	output ip_end_H_L2,
	output ip_start_L0,
	output ip_start_L1,
	output ip_start_L2,
	output ip_start_L3,
	output ip_end_L_L3,
	output ip_end_H_L3
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">


### تغییرهای 4، 6 و 8: اتصال‌های `Layer0`، `Layer1` و `Layer2`

این سه تغییر شبیه هم‌اند. هر کدام یک layer را به سیم‌های جدید وصل می‌کند. سه کار انجام می‌دهند:

1. **ورودی صبر:** در GEMA این خط بود: `//.Init (Init),`. یعنی یک اتصال که از اول comment شده بود و
   کاری نمی‌کرد. FGEMA جای آن را با `.Interrupt_Lk (Interrupt_Lk),` پر کرده است.
2. **سیم‌های memory:** 14 اتصال جدید، از `.ArrayData_L_Lk` تا `.ReadNextMB_H_Lk`. هر کدام به سیم همنامش
   وصل است.
3. **خبرها:** `.Search_L` و `.Search_H` حذف شدند. به جایشان `ip_start` و `ip_end` برای هر مسیر، و
   `ip_start_Lk` آمده است.

`Layer1` یک اتصال بیشتر هم دارد: `.Pip1`. با این پالس، هسته‌ی بعدی اجازه‌ی شروع می‌گیرد.

مثال، اتصال‌های `Layer0` قبل و بعد (خلاصه):

</div>

```verilog
// GEMA:
//.Init (Init),
.Search_L (Search_L_L0),
.Search_H (Search_H_L0)

// FGEMA:
.Interrupt_L0 (Interrupt_L0),
.ArrayData_L_L0 (ArrayData_L_L0),
//   ... 13 more memory wires
.ip_start_L_L0 (ip_start_L_L0),
.ip_end_L_L0 (ip_end_L_L0),
.ip_start_H_L0 (ip_start_H_L0),
.ip_end_H_L0 (ip_end_H_L0),
.ip_start_L0 (ip_start_L0)
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 320 تا 396 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : MODIFIED vs GEMA (47 new line(s), replaces 28) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	(.Clk                   (Clk),
//       - GEMA had: 	 .Reset                 (Reset),
//       - GEMA had: 	 //.Init                  (Init),
//       - GEMA had: 	 .HLDataSel             (HLDataSel),
//       - GEMA had: 	 .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	 .Start                 (Start_L0),
//       - GEMA had: 	 .LoadMB                (LoadMB_L0),
//       - GEMA had: 	 .Range3                (Range3_L0),
//       - GEMA had: 	 .NRange3Sub            (NRange3Sub_L0),
//       - GEMA had: 	 .N                     (N_L0),
//       - GEMA had: 	 .N_L3                  (N_L3),
//       - GEMA had: 	 .M_In_L                (M_L0),
//       - GEMA had: 	 .B_In_L                (B_L0),
//       - GEMA had: 	 .M_In_H                (M_L0),
//       - GEMA had: 	 .B_In_H                (B_L0),
//       - GEMA had: 	 .InputData_L           (InputData_L),
//       - GEMA had: 	 .InputData_H           (InputData_H),
//       - GEMA had: 	 .CorrectedPrediction_L (Prediction_L0_L),
//       - GEMA had: 	 .CorrectedPrediction_H (Prediction_L0_H),
//       - GEMA had: 	 .M_Out_L               (M_L1_L),
//       - GEMA had: 	 .B_Out_L               (B_L1_L),
//       - GEMA had: 	 .M_Out_H               (M_L1_H),
//       - GEMA had: 	 .B_Out_H               (B_L1_H),
//       - GEMA had: 	 .RangeViolation        (RangeViolation_L0),
//       - GEMA had: 	 .Corrected             (Corrected_L0),
//       - GEMA had: 	.Search_L   (Search_L_L0),
//       - GEMA had: 	.Search_H   (Search_H_L0)
//       - GEMA had:     );
	(.Clk                  (Clk),
	.Reset                 (Reset),
	.Interrupt_L0          (Interrupt_L0),
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L0),
	.LoadMB                (LoadMB_L0),
	.Range3                (Range3_L0),
	.NRange3Sub            (NRange3Sub_L0),
	.N                     (N_L0),
	.N_L3                  (N_L3),
	.M_In_L                (M_L0),
	.B_In_L                (B_L0),
	.M_In_H                (M_L0),
	.B_In_H                (B_L0),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
	//
	.ArrayData_L_L0 (ArrayData_L_L0),
	.ArrayAddress_L_L0 (ArrayAddress_L_L0),
	.ArrayData_H_L0 (ArrayData_H_L0),
	.ArrayAddress_H_L0 (ArrayAddress_H_L0),
	.NextLayer_M_L_L0 (NextLayer_M_L_L0),
	.NextLayer_B_L_L0 (NextLayer_B_L_L0),
	.NextLayer_M_H_L0 (NextLayer_M_H_L0),
	.NextLayer_B_H_L0 (NextLayer_B_H_L0),
	.NextMB_Index_L_L0 (NextMB_Index_L_L0),
	.NextMB_Index_H_L0 (NextMB_Index_H_L0),
	.MemReadEn_L_L0 (MemReadEn_L_L0),
	.MemReadEn_H_L0 (MemReadEn_H_L0),
	.ReadNextMB_L_L0 (ReadNextMB_L_L0),
	.ReadNextMB_H_L0 (ReadNextMB_H_L0),
	//
	.CorrectedPrediction_L (Prediction_L0_L),
	.CorrectedPrediction_H (Prediction_L0_H),
	.M_Out_L               (M_L1_L),
	.B_Out_L               (B_L1_L),
	.M_Out_H               (M_L1_H),
	.B_Out_H               (B_L1_H),
	.RangeViolation        (RangeViolation_L0),
	.Corrected             (Corrected_L0),
	.ip_start_L_L0 (ip_start_L_L0),
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_start_H_L0 (ip_start_H_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_start_L0(ip_start_L0)
	);
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 418 تا 491 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (46 new line(s), replaces 26) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	 .Reset                 (Reset),
//       - GEMA had: 	 //.Init                  (Init),
//       - GEMA had: 	 .HLDataSel             (HLDataSel),
//       - GEMA had: 	 .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	 .Start                 (Start_L1),
//       - GEMA had: 	 .LoadMB                (LoadMB_L1),
//       - GEMA had: 	 .Range3                (Range3_L1),
//       - GEMA had: 	 .NRange3Sub            (NRange3Sub_L1),
//       - GEMA had: 	 .N                     (N_L1),
//       - GEMA had: 	 .N_L3                  (N_L3),
//       - GEMA had: 	 .M_In_L                (M_L1_L),
//       - GEMA had: 	 .B_In_L                (B_L1_L),
//       - GEMA had: 	 .M_In_H                (M_L1_H),
//       - GEMA had: 	 .B_In_H                (B_L1_H),
//       - GEMA had: 	 .InputData_L           (InputData_L),
//       - GEMA had: 	 .InputData_H           (InputData_H),
//       - GEMA had: 	 .CorrectedPrediction_L (Prediction_L1_L),
//       - GEMA had: 	 .CorrectedPrediction_H (Prediction_L1_H),
//       - GEMA had: 	 .M_Out_L               (M_L2_L),
//       - GEMA had: 	 .B_Out_L               (B_L2_L),
//       - GEMA had: 	 .M_Out_H               (M_L2_H),
//       - GEMA had: 	 .B_Out_H               (B_L2_H),
//       - GEMA had: 	 .RangeViolation        (RangeViolation_L1),
//       - GEMA had: 	 .Corrected             (Corrected_L1),
//       - GEMA had: 	 	.Search_L   (Search_L_L1),
//       - GEMA had: 	.Search_H   (Search_H_L1)
	.Reset                 (Reset),
	.Interrupt_L1          (Interrupt_L1),
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L1),
	.LoadMB                (LoadMB_L1),
	.Range3                (Range3_L1),
	.NRange3Sub            (NRange3Sub_L1),
	.N                     (N_L1),
	.N_L3                  (N_L3),
	.M_In_L                (M_L1_L),
	.B_In_L                (B_L1_L),
	.M_In_H                (M_L1_H),
	.B_In_H                (B_L1_H),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
	//
	.ArrayData_L_L1 (ArrayData_L_L1),
	.ArrayAddress_L_L1 (ArrayAddress_L_L1),
	.ArrayData_H_L1 (ArrayData_H_L1),
	.ArrayAddress_H_L1 (ArrayAddress_H_L1),
	.NextLayer_M_L_L1 (NextLayer_M_L_L1),
	.NextLayer_B_L_L1 (NextLayer_B_L_L1),
	.NextLayer_M_H_L1 (NextLayer_M_H_L1),
	.NextLayer_B_H_L1 (NextLayer_B_H_L1),
	.NextMB_Index_L_L1 (NextMB_Index_L_L1),
	.NextMB_Index_H_L1 (NextMB_Index_H_L1),
	.MemReadEn_L_L1 (MemReadEn_L_L1),
	.MemReadEn_H_L1 (MemReadEn_H_L1),
	.ReadNextMB_L_L1 (ReadNextMB_L_L1),
	.ReadNextMB_H_L1 (ReadNextMB_H_L1),
	//
	.CorrectedPrediction_L (Prediction_L1_L),
	.CorrectedPrediction_H (Prediction_L1_H),
	.M_Out_L               (M_L2_L),
	.B_Out_L               (B_L2_L),
	.M_Out_H               (M_L2_H),
	.B_Out_H               (B_L2_H),
	.RangeViolation        (RangeViolation_L1),
	.Corrected             (Corrected_L1),
	.Pip1					(Pip1),
	.ip_start_L_L1 (ip_start_L_L1),
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_start_H_L1 (ip_start_H_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_start_L1(ip_start_L1)
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 514 تا 588 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (46 new line(s), replaces 27) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	(.Clk                   (Clk),
//       - GEMA had: 	 .Reset                 (Reset),
//       - GEMA had: 	 //.Init                  (Init),
//       - GEMA had: 	 .HLDataSel             (HLDataSel),
//       - GEMA had: 	 .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	 .Start                 (Start_L2),
//       - GEMA had: 	 .LoadMB                (LoadMB_L2),
//       - GEMA had: 	 .Range3                (Range3_L2),
//       - GEMA had: 	 .NRange3Sub            (NRange3Sub_L2),
//       - GEMA had: 	 .N                     (N_L2),
//       - GEMA had: 	 .N_L3                  (N_L3),
//       - GEMA had: 	 .M_In_L                (M_L2_L),
//       - GEMA had: 	 .B_In_L                (B_L2_L),
//       - GEMA had: 	 .M_In_H                (M_L2_H),
//       - GEMA had: 	 .B_In_H                (B_L2_H),
//       - GEMA had: 	 .InputData_L           (InputData_L),
//       - GEMA had: 	 .InputData_H           (InputData_H),
//       - GEMA had: 	 .CorrectedPrediction_L (Prediction_L2_L),
//       - GEMA had: 	 .CorrectedPrediction_H (Prediction_L2_H),
//       - GEMA had: 	 .M_Out_L               (M_L3_L),
//       - GEMA had: 	 .B_Out_L               (B_L3_L),
//       - GEMA had: 	 .M_Out_H               (M_L3_H),
//       - GEMA had: 	 .B_Out_H               (B_L3_H),
//       - GEMA had: 	 .RangeViolation        (RangeViolation_L2),
//       - GEMA had: 	 .Corrected             (Corrected_L2),
//       - GEMA had: 	 	.Search_L   (Search_L_L2),
//       - GEMA had: 	.Search_H   (Search_H_L2)
	(.Clk                  (Clk),
	.Reset                 (Reset),
	.Interrupt_L2          (Interrupt_L2),
	.HLDataSel             (HLDataSel),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.Start                 (Start_L2),
	.LoadMB                (LoadMB_L2),
	.Range3                (Range3_L2),
	.NRange3Sub            (NRange3Sub_L2),
	.N                     (N_L2),
	.N_L3                  (N_L3),
	.M_In_L                (M_L2_L),
	.B_In_L                (B_L2_L),
	.M_In_H                (M_L2_H),
	.B_In_H                (B_L2_H),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
	//
	.ArrayData_L_L2 (ArrayData_L_L2),
	.ArrayAddress_L_L2 (ArrayAddress_L_L2),
	.ArrayData_H_L2 (ArrayData_H_L2),
	.ArrayAddress_H_L2 (ArrayAddress_H_L2),
	.NextLayer_M_L_L2 (NextLayer_M_L_L2),
	.NextLayer_B_L_L2 (NextLayer_B_L_L2),
	.NextLayer_M_H_L2 (NextLayer_M_H_L2),
	.NextLayer_B_H_L2 (NextLayer_B_H_L2),
	.NextMB_Index_L_L2 (NextMB_Index_L_L2),
	.NextMB_Index_H_L2 (NextMB_Index_H_L2),
	.MemReadEn_L_L2 (MemReadEn_L_L2),
	.MemReadEn_H_L2 (MemReadEn_H_L2),
	.ReadNextMB_L_L2 (ReadNextMB_L_L2),
	.ReadNextMB_H_L2 (ReadNextMB_H_L2),
	//
	.CorrectedPrediction_L (Prediction_L2_L),
	.CorrectedPrediction_H (Prediction_L2_H),
	.M_Out_L               (M_L3_L),
	.B_Out_L               (B_L3_L),
	.M_Out_H               (M_L3_H),
	.B_Out_H               (B_L3_H),
	.RangeViolation        (RangeViolation_L2),
	.Corrected             (Corrected_L2),
	.ip_start_L_L2 (ip_start_L_L2),
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_start_H_L2 (ip_start_H_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L2(ip_start_L2)
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">


### تغییر 9: ورودی صبر برای `Layer3`

مثل بقیه‌ی layerها: جای `//.Init (Init),` را `.Interrupt_L3 (Interrupt_L3),` گرفته است.

یادآوری از فصل LISA: در FGEMA، `mc_top` سیگنال `Interrupt_L3` را همیشه `0` می‌کند (چون `TAGGED = 1`).
پس این سیم وصل است ولی layer 3 هیچ‌وقت صبر نمی‌کند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 602 تا 605 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
//       - GEMA had: 	 //.Init                   (Init),
	.Interrupt_L3          (Interrupt_L3),
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">


### تغییر 10: خبرهای `Layer3`

در GEMA آخرین اتصال `Layer3` این بود: `.Corrected (Corrected_L3)`. FGEMA چهار اتصال بعد از آن اضافه کرده
است:

</div>

```verilog
.Corrected (Corrected_L3),
.Pip2 (Pip2),
.ip_start_L3 (ip_start_L3),
.ip_end_L_L3 (ip_end_L_L3),
.ip_end_H_L3 (ip_end_H_L3)
```

<div dir="rtl">

layer 3 حافظه‌ی مشترک ندارد (داده‌اش از DRAM می‌آید)، پس سیم‌های memory هم ندارد. فقط خبرهایش به بالا
فرستاده می‌شوند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 646 تا 653 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	 .Corrected              (Corrected_L3)
	 .Corrected              (Corrected_L3),
	 .Pip2					 (Pip2),
	 .ip_start_L3			 (ip_start_L3),
	 .ip_end_L_L3			 (ip_end_L_L3),
	 .ip_end_H_L3			 (ip_end_H_L3)
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">


### تغییرهای 3، 5، 7 و 11: فقط فاصله‌گذاری

همان کد GEMA است؛ فقط فاصله‌ها یا خط‌های خالی فرق دارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 303 تا 318 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (7 new line(s), replaces 7) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had:      .MIW       (MIW),
//       - GEMA had:      .AIW       (AIW_L0),
//       - GEMA had: 	 .MW        (MW_L0),
//       - GEMA had: 	 .BW        (BW_L0),
//       - GEMA had: 	 .Precision (Precision),
//       - GEMA had: 	 .MW_out    (MW_L1),
//       - GEMA had: 	 .BW_out    (BW_L1))
	.MIW       (MIW),
	.AIW       (AIW_L0),
	.MW        (MW_L0),
	.BW        (BW_L0),
	.Precision (Precision),
	.MW_out    (MW_L1),
	.BW_out    (BW_L1))
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 400 تا 415 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 START : MODIFIED vs GEMA (7 new line(s), replaces 7) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	 .MIW       (MIW),
//       - GEMA had:      .AIW       (AIW_L1),
//       - GEMA had: 	 .MW        (MW_L1),
//       - GEMA had: 	 .BW        (BW_L1),
//       - GEMA had: 	 .Precision (Precision),
//       - GEMA had: 	 .MW_out    (MW_L2),
//       - GEMA had: 	 .BW_out    (BW_L2))
	.MIW       (MIW),
	.AIW       (AIW_L1),
	.MW        (MW_L1),
	.BW        (BW_L1),
	.Precision (Precision),
	.MW_out    (MW_L2),
	.BW_out    (BW_L2))
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 495 تا 512 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (8 new line(s), replaces 8) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had:     #(.ADW       (ADW),
//       - GEMA had:       .MIW       (MIW),
//       - GEMA had: 	  .AIW       (AIW_L2),
//       - GEMA had: 	  .MW        (MW_L2),
//       - GEMA had: 	  .BW        (BW_L2),
//       - GEMA had: 	  .Precision (Precision),
//       - GEMA had: 	  .MW_out    (MW_L3),
//       - GEMA had: 	  .BW_out    (BW_L3))
    #(.ADW     (ADW),
	.MIW       (MIW),
	.AIW       (AIW_L2),
	.MW        (MW_L2),
	.BW        (BW_L2),
	.Precision (Precision),
	.MW_out    (MW_L3),
	.BW_out    (BW_L3))
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 679 تا 684 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	 //.FirstWord_L            (FirstWord_L),
//       - GEMA had: 	 //.FirstWord_H            (FirstWord_H),
	 // .FirstWord_L            (FirstWord_L),
	 // .FirstWord_H            (FirstWord_H),
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


## ۴. چه چیزی عوض نشده؟

- چهار layer همان layerهای GEMA هستند (تغییرهای داخل آن‌ها در فصل خودشان آمده است).
- عددهای ثابت layer 0 (`M_L0`، `B_L0` و بقیه) همان عددهای GEMA هستند.
- `MemoryController` و همه‌ی اتصال‌هایش دست نخورده‌اند.

</div>
