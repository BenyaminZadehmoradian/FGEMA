<div dir="rtl">

# تغییرات `Layer0.v` در FGEMA نسبت به GEMA

**در یک جمله:** `Layer0` اولین ایستگاه E-RMI است. FGEMA سه memory آن را بیرون برده است، یک «صبر»
به state machine آن اضافه کرده، و یک خبر «شروع» به آن داده است. خودِ محاسبه عوض نشده است.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer0.v`
- فایل FGEMA: [`rtl/Layer0.v`](../rtl/Layer0.v)
- ۱۴ تغییر دارد. ۲ تا فقط فاصله‌گذاری است.
- اول فصل‌های [LISA.v](LISA.md) و [LISA_Datapath.v](LISA_Datapath.md) را بخوانید.

## ۱. این ماژول چه کار می‌کند؟

`Layer0` اولین حدس را می‌زند و بعد آن را اصلاح می‌کند. سه بخش دارد:

1. **محاسبه‌ی حدس:** `guess = M·x + B`. چون layer 0 فقط یک مدل دارد، `M` و `B` آن ثابت‌اند (فصل
   LISA_Datapath).
2. **دو واحد اصلاح:** یکی برای مسیر L و یکی برای مسیر H. اسم ماژولش `PredictionCorrection` است. هر کدام
   memory خطا را می‌گردد تا جای دقیق را پیدا کند.
3. **سه memory** (در GEMA): memory خطا، memory `M` و memory `B`. دو تای آخر ضریب‌های layer 1 را دارند.

![inside](fig/Layer0/fig_inside.svg)

## ۲. FGEMA چه چیزی را عوض کرده؟

سه کار:

1. **memoryها بیرون رفتند:** هر سه memory از `Layer0` حذف شدند. حالا در `mc_top` هستند و همه‌ی
   هسته‌ها از آن‌ها استفاده می‌کنند. سیم‌هایشان port شدند (تغییرهای 3، 5 تا 11).
2. **صبر:** اگر هسته‌ی دیگری layer 0 را در دست داشته باشد، `Layer0` صبر می‌کند (تغییرهای 12 و 14).
3. **خبر:** `Layer0` خبر می‌دهد «می‌خواهم شروع کنم» (`ip_start_L0`) و هر واحد اصلاح خبر می‌دهد «تمام
   شد» (`ip_end`) (تغییرهای 8، 9 و 13).

## ۳. state machine و صبر

`Layer0` کارش را قدم‌به‌قدم انجام می‌دهد. به هر قدم یک **state** می‌گویند:

![fsm](fig/Layer0/fig_fsm.svg)

- **`000`:** منتظر `Start` است.
- **`001`:** `M·x` را حساب می‌کند. در FGEMA همین‌جا خبر `ip_start_L0` («layer 0 را می‌خواهم») هم
  فرستاده می‌شود.
- **`010`:** `B` را اضافه می‌کند. **صبر FGEMA اینجاست.**
- **`011`:** به دو واحد اصلاح می‌گوید شروع کنند. از این‌جا memory خوانده می‌شود.
- **`100`:** منتظر می‌ماند تا هر دو مسیر L و H تمام شوند.
- **`101`:** یکی از دو مسیر تمام شده؛ منتظر دیگری است.

**چرا صبر در `010` است؟** چون `010` آخرین قدم **پیش از** خواندن memory است. هسته‌ای که آنجا صبر می‌کند،
هنوز به memory مشترک دست نزده است، پس مزاحم هسته‌ای که الان از آن استفاده می‌کند نمی‌شود.

**مثال:**

1. هسته‌ی 0 در layer 0 کار می‌کند.
2. هسته‌ی 1 به state `001` می‌رسد و `ip_start_L0` می‌فرستد.
3. `mc_top` جواب می‌دهد `Interrupt_L0 = 1`.
4. هسته‌ی 1 به `010` می‌رود و همان‌جا می‌ماند، هر چند کلاک که لازم باشد.
5. هسته‌ی 0 تمام می‌کند. `Interrupt_L0` صفر می‌شود و هسته‌ی 1 به `011` می‌رود.

اگر هیچ هسته‌ی دیگری layer 0 را نخواهد، `Interrupt_L0` از اول `0` است و `Layer0` دقیقاً با همان تعداد
کلاک GEMA کار می‌کند.

**یک نکته:** در `010` سیگنال `LoadAR` («جمع را ذخیره کن») یک است. وقتی هسته آنجا می‌ماند، این کار در هر
کلاک تکرار می‌شود. این ضرری ندارد، چون ورودی‌های جمع عوض نمی‌شوند و همان عدد دوباره نوشته می‌شود.

## ۴. تغییرها یکی‌یکی

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

۷ خط توضیح. کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer0.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer0.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#14 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


### تغییر 3: portها

سه کار انجام می‌دهد:

- **ورودی `Init` جای خود را به `Interrupt_L0` داده است.** در GEMA ورودی `Init` در `Layer0` استفاده
  نمی‌شد (اتصالش در `LISA_Datapath` comment بود). FGEMA همان جای خالی را برای ورودی صبر به کار برده است.
- **14 memory port** اضافه شده‌اند. همان‌هایی که در فصل LISA آمده‌اند، با پسوند `_L0`.
- **`Search_L` و `Search_H` حذف شدند.** به جایشان پنج خروجی خبر آمدند:

</div>

```verilog
output ip_start_L_L0,
output ip_end_L_L0,
output ip_start_H_L0,
output ip_end_H_L0,
output reg ip_start_L0
```

<div dir="rtl">

خروجی آخر (`ip_start_L0`) یک `reg` است، چون state machine خودِ `Layer0` آن را می‌سازد (تغییر 13).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 51 تا 123 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : MODIFIED vs GEMA (45 new line(s), replaces 26) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	 input                   Reset,
//       - GEMA had: 	 input                   Init,
//       - GEMA had: 	 input                   HLDataSel,
//       - GEMA had: 	 input                   ZeroInvalidNTs,
//       - GEMA had: 	 input                   Start,
//       - GEMA had: 	 input                   LoadMB,
//       - GEMA had: 	 input      [AIW-1:0]    Range3,
//       - GEMA had: 	 input      [AIW-1:0]    NRange3Sub,
//       - GEMA had: 	 input      [AIW-1:0]    N,
//       - GEMA had: 	 input      [MIW-1:0]    N_L3,
//       - GEMA had: 	 input      [MW-1 :0]    M_In_L,
//       - GEMA had: 	 input      [BW-1 :0]    B_In_L,
//       - GEMA had: 	 input      [MW-1 :0]    M_In_H,
//       - GEMA had: 	 input      [BW-1 :0]    B_In_H,
//       - GEMA had: 	 input      [ADW-1:0]    InputData_L,
//       - GEMA had: 	 input      [ADW-1:0]    InputData_H,
//       - GEMA had: 	 output     [AIW-1:0]    CorrectedPrediction_L,
//       - GEMA had: 	 output     [AIW-1:0]    CorrectedPrediction_H,
//       - GEMA had: 	 output     [MW_out-1:0] M_Out_L,
//       - GEMA had: 	 output     [BW_out-1:0] B_Out_L,
//       - GEMA had: 	 output     [MW_out-1:0] M_Out_H,
//       - GEMA had: 	 output     [BW_out-1:0] B_Out_H,
//       - GEMA had: 	 output reg              RangeViolation,
//       - GEMA had: 	 output reg              Corrected,
//       - GEMA had: 	 output    Search_L,
//       - GEMA had: 	 output    Search_H
	input                   Reset,
	input					Interrupt_L0,
	input                   HLDataSel,
	input                   ZeroInvalidNTs,
	input                   Start,
	input                   LoadMB,
	input      [AIW-1:0]    Range3,
	input      [AIW-1:0]    NRange3Sub,
	input      [AIW-1:0]    N,
	input      [MIW-1:0]    N_L3,
	input      [MW-1 :0]    M_In_L,
	input      [BW-1 :0]    B_In_L,
	input      [MW-1 :0]    M_In_H,
	input      [BW-1 :0]    B_In_H,
	input      [ADW-1:0]    InputData_L,
	input      [ADW-1:0]    InputData_H,
	//
	input  [ADW-1:0]        ArrayData_L_L0,
	output [AIW-1:0]        ArrayAddress_L_L0,
	input  [ADW-1:0]        ArrayData_H_L0,
	output [AIW-1:0]        ArrayAddress_H_L0,
	input  [MW_out-1:0]     NextLayer_M_L_L0,
	input  [BW_out-1:0]     NextLayer_B_L_L0,
	input  [MW_out-1:0]     NextLayer_M_H_L0,
	input  [BW_out-1:0]     NextLayer_B_H_L0,
	output [AIW-1:0]        NextMB_Index_L_L0,
	output [AIW-1:0]        NextMB_Index_H_L0,
	output                  MemReadEn_L_L0,
	output                  MemReadEn_H_L0,
	output                  ReadNextMB_L_L0,
	output                  ReadNextMB_H_L0,
	//
	output     [AIW-1:0]    CorrectedPrediction_L,
	output     [AIW-1:0]    CorrectedPrediction_H,
	output     [MW_out-1:0] M_Out_L,
	output     [BW_out-1:0] B_Out_L,
	output     [MW_out-1:0] M_Out_H,
	output     [BW_out-1:0] B_Out_H,
	output reg              RangeViolation,
	output reg              Corrected,
	output ip_start_L_L0,
	output ip_end_L_L0,
	output ip_start_H_L0,
	output ip_end_H_L0,
	output reg ip_start_L0
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">


### تغییرهای 5، 6 و 7: سیم‌های داخلی memory حذف شدند

در GEMA این سیم‌ها `Layer0` را به memoryهای خودش وصل می‌کردند:

</div>

```verilog
wire [ADW-1:0]    ArrayData_L;
wire [AIW-1:0]    ArrayAddress_L;
wire [MW_out-1:0] NextLayer_M_L;
wire [BW_out-1:0] NextLayer_B_L;
wire [AIW-1:0]    NextMB_Index_L;
wire              MemReadEn_L;
wire              ReadNextMB_L;
// ... and the same for _H
```

<div dir="rtl">

حالا همین سیگنال‌ها port هستند (تغییر 3)، پس این سیم‌های داخلی لازم نیستند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 143 تا 148 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (4 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [ADW-1:0]         ArrayData_L;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_L;
//       - GEMA had: wire [ADW-1:0]         ArrayData_H;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_H;
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 163 تا 172 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (8 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_L;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_L;
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_H;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_H;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_L;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_H;
//       - GEMA had: wire                   MemReadEn_L;
//       - GEMA had: wire                   MemReadEn_H;
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 175 تا 178 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 : REMOVED vs GEMA (2 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire                   ReadNextMB_L;
//       - GEMA had: wire                   ReadNextMB_H;
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">


### تغییر 8: واحد اصلاح مسیر L

دو کار:

- اتصال‌های memory به portهای جدید وصل شده‌اند. مثلاً `.ArrayData (ArrayData_L)` شده
  `.ArrayData (ArrayData_L_L0)`.
- `.Search (Search_L)` حذف شده و دو خبر جای آن آمده‌اند: `.ip_start (ip_start_L_L0)` و
  `.ip_end (ip_end_L_L0)`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 196 تا 250 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (27 new line(s), replaces 26) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	 (.Clk                    (Clk),
//       - GEMA had: 	  .Reset                  (Reset),
//       - GEMA had: 	  //.Init                   (Init),
//       - GEMA had: 	  .Start                  (StartProcess),
//       - GEMA had: 	  .HLDataSel              (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs         (ZeroInvalidNTs),
//       - GEMA had: 	  .LOrH                   (LowBlock),
//       - GEMA had: 	  .HighFeedBack           (HighFeedBack),
//       - GEMA had: 	  .Range3                 (Range3),
//       - GEMA had: 	  .NRange3Sub             (NRange3Sub),
//       - GEMA had: 	  .N                      (N),
//       - GEMA had: 	  .N_L3                   (N_L3),
//       - GEMA had: 	  .InputData              (InputData_L),
//       - GEMA had: 	  .Prediction             (Prediction_L),
//       - GEMA had: 	  .HighIndex              (CorrectedOutput_H),
//       - GEMA had: 	  .CorrectedArrayData_In  (CorrectedArrayData_H),
//       - GEMA had: 	  .ArrayData              (ArrayData_L),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_L),
//       - GEMA had: 	  .CorrectedPrediction    (CorrectedOutput_L),
//       - GEMA had: 	  .CorrectedArrayData_Out (CorrectedArrayData_L),
//       - GEMA had: 	  .RangeViolation         (RangeViolation_L),
//       - GEMA had: 	  .Corrected              (CorrectedSig_L),
//       - GEMA had: 	  .Search (Search_L));
	(.Clk                    (Clk),
	.Reset                  (Reset),
	//.Init                   (Init),
	.Start                  (StartProcess),
	.HLDataSel              (HLDataSel),
	.ZeroInvalidNTs         (ZeroInvalidNTs),
	.LOrH                   (LowBlock),
	.HighFeedBack           (HighFeedBack),
	.Range3                 (Range3),
	.NRange3Sub             (NRange3Sub),
	.N                      (N),
	.N_L3                   (N_L3),
	.InputData              (InputData_L),
	.Prediction             (Prediction_L),
	.HighIndex              (CorrectedOutput_H),
	.CorrectedArrayData_In  (CorrectedArrayData_H),
	.ArrayData              (ArrayData_L_L0),
	.MemReadEn              (MemReadEn_L_L0),
	.ArrayAddress           (ArrayAddress_L_L0),
	.NextMB_Index           (NextMB_Index_L_L0),
	.ReadNext_MB            (ReadNextMB_L_L0),
	.CorrectedPrediction    (CorrectedOutput_L),
	.CorrectedArrayData_Out (CorrectedArrayData_L),
	.RangeViolation         (RangeViolation_L),
	.Corrected              (CorrectedSig_L),
	.ip_start (ip_start_L_L0),
	.ip_end (ip_end_L_L0));
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">


### تغییر 9: واحد اصلاح مسیر H و حذف سه memory

- همان تغییرهای 8، این بار برای مسیر H.
- **سه memory از `Layer0` حذف شدند:** `Layer0_DataStructure` (memory خطا)، `Layer1_Coeff_M` و
  `Layer1_Coeff_B`. همین سه memory (همان IP coreهای GEMA) یک بار در `mc_top` ساخته شده‌اند.

مثال، یکی از این سه در GEMA:

</div>

```verilog
Layer1_Coeff_M L1_M_Mem(
  .clka  (Clk),
  .ena   (ReadNextMB_L),
  .addra (NextMB_Index_L),
  .douta (NextLayer_M_L),
  .clkb  (Clk),
  .enb   (ReadNextMB_H),
  .addrb (NextMB_Index_H),
  .doutb (NextLayer_M_H)
);
```

<div dir="rtl">

`clka`، `ena`، `addra` و `douta` درِ اول (مسیر L) هستند، و `clkb` تا `doutb` درِ دوم (مسیر H). به این
memory با دو در، **dual-port** می‌گویند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 257 تا 347 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (27 new line(s), replaces 62) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores =====
//       - GEMA had: 	 (.Clk                    (Clk),
//       - GEMA had: 	  .Reset                  (Reset),
//       - GEMA had: 	  //.Init                   (Init),
//       - GEMA had: 	  .Start                  (StartProcess),
//       - GEMA had: 	  .HLDataSel              (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs         (ZeroInvalidNTs),
//       - GEMA had: 	  .LOrH                   (HighBlock),
//       - GEMA had: 	  .HighFeedBack           (LowFeedBack),
//       - GEMA had: 	  .Range3                 (Range3),
//       - GEMA had: 	  .NRange3Sub             (NRange3Sub),
//       - GEMA had: 	  .N                      (N),
//       - GEMA had: 	  .N_L3                   (N_L3),
//       - GEMA had: 	  .InputData              (InputData_H),
//       - GEMA had: 	  .Prediction             (Prediction_H),
//       - GEMA had: 	  .HighIndex              (ZeroSig),
//       - GEMA had: 	  .CorrectedArrayData_In  (DataZeroSig),
//       - GEMA had: 	  .ArrayData              (ArrayData_H),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_H),
//       - GEMA had: 	  .CorrectedPrediction    (CorrectedOutput_H),
//       - GEMA had: 	  .CorrectedArrayData_Out (CorrectedArrayData_H),
//       - GEMA had: 	  .RangeViolation         (RangeViolation_H),
//       - GEMA had: 	  .Corrected              (CorrectedSig_H),
//       - GEMA had: 	  .Search (Search_H));
//       - GEMA had: 
//       - GEMA had: 	
//       - GEMA had: Layer0_DataStructure Layer0_DS(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (MemReadEn_L),
//       - GEMA had:   .addra (ArrayAddress_L),
//       - GEMA had:   .douta (ArrayData_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (MemReadEn_H),
//       - GEMA had:   .addrb (ArrayAddress_H),
//       - GEMA had:   .doutb (ArrayData_H)
//       - GEMA had: );
//       - GEMA had: 
//       - GEMA had: Layer1_Coeff_M L1_M_Mem(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (ReadNextMB_L),
//       - GEMA had:   .addra (NextMB_Index_L),
//       - GEMA had:   .douta (NextLayer_M_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (ReadNextMB_H),
//       - GEMA had:   .addrb (NextMB_Index_H),
//       - GEMA had:   .doutb (NextLayer_M_H)
//       - GEMA had: );
//       - GEMA had: 	
//       - GEMA had: 	
//       - GEMA had: Layer1_Coeff_B L1_B_Mem(
//       - GEMA had:   .clka  (Clk),
//       - GEMA had:   .ena   (ReadNextMB_L),
//       - GEMA had:   .addra (NextMB_Index_L),
//       - GEMA had:   .douta (NextLayer_B_L),
//       - GEMA had:   .clkb  (Clk),
//       - GEMA had:   .enb   (ReadNextMB_H),
//       - GEMA had:   .addrb (NextMB_Index_H),
//       - GEMA had:   .doutb (NextLayer_B_H)
//       - GEMA had: );
//       - GEMA had: 	
	(.Clk                    (Clk),
	.Reset                  (Reset),
	//.Init                   (Init),
	.Start                  (StartProcess),
	.HLDataSel              (HLDataSel),
	.ZeroInvalidNTs         (ZeroInvalidNTs),
	.LOrH                   (HighBlock),
	.HighFeedBack           (LowFeedBack),
	.Range3                 (Range3),
	.NRange3Sub             (NRange3Sub),
	.N                      (N),
	.N_L3                   (N_L3),
	.InputData              (InputData_H),
	.Prediction             (Prediction_H),
	.HighIndex              (ZeroSig),
	.CorrectedArrayData_In  (DataZeroSig),
	.ArrayData              (ArrayData_H_L0),
	.MemReadEn              (MemReadEn_H_L0),
	.ArrayAddress           (ArrayAddress_H_L0),
	.NextMB_Index           (NextMB_Index_H_L0),
	.ReadNext_MB            (ReadNextMB_H_L0),
	.CorrectedPrediction    (CorrectedOutput_H),
	.CorrectedArrayData_Out (CorrectedArrayData_H),
	.RangeViolation         (RangeViolation_H),
	.Corrected              (CorrectedSig_H),
	.ip_start (ip_start_H_L0),
	.ip_end (ip_end_H_L0));	
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">


### تغییرهای 10 و 11: خروجی `M` و `B` برای layer 1

`Layer0` عددهای `M` و `B` خوانده‌شده را به layer 1 می‌دهد. فقط اسم سیم عوض شده است:

</div>

```verilog
// GEMA:
assign M_Out_L = NextLayer_M_L;
// FGEMA:
assign M_Out_L = NextLayer_M_L_L0;
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 368 تا 373 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L0;
assign B_Out_L               = NextLayer_B_L_L0;
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 378 تا 383 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L0;
assign B_Out_H               = NextLayer_B_H_L0;
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


### تغییر 12: state machine به `Interrupt_L0` گوش می‌دهد

دو چیز اضافه شده است:

- `Interrupt_L0` به فهرست سیگنال‌هایی اضافه شده که state machine به آن‌ها نگاه می‌کند.
- `ip_start_L0` در اول هر کلاک `0` می‌شود. فقط در state `001` یک می‌شود (تغییر 13)، پس یک **strobe**
  است، یعنی فقط یک کلاک `1` می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 466 تا 471 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
//       - GEMA had: 	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L0) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,ip_start_L0} <= {6{1'b0}};
//===== MCGEMA CHANGE #12 END =====
```

</details>

<div dir="rtl">


### تغییر 13: خبر «شروع»

در state `001` یک خط اضافه شده است:

</div>

```verilog
ip_start_L0 <= 1'b1;
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 482 تا 484 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_start_L0   <= 1'b1;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">


### تغییر 14: صبر در state `010`

</div>

```verilog
// GEMA:
N_State <= 3'b011;

// FGEMA:
if(Interrupt_L0) begin
  N_State <= 3'b010;  // stay
end else begin
  N_State <= 3'b011;  // go on
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 489 تا 496 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
//       - GEMA had: 		N_State <= 3'b011;
		if(Interrupt_L0) begin
			N_State <= 3'b010;
		end else begin
			N_State <= 3'b011;
		end
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">


### تغییرهای 2 و 4: فقط فاصله‌گذاری

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 32 تا 49 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (8 new line(s), replaces 8) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had:    #(parameter ADW       = 66,
//       - GEMA had:      parameter MIW       = 24,
//       - GEMA had:      parameter AIW       = 9,
//       - GEMA had: 	 parameter MW        = 88,
//       - GEMA had: 	 parameter BW        = 11,
//       - GEMA had: 	 parameter Precision = 6,
//       - GEMA had: 	 parameter MW_out    = 88,
//       - GEMA had: 	 parameter BW_out    = 61)
   #(parameter ADW      = 66,
	parameter MIW       = 24,
	parameter AIW       = 9,
	parameter MW        = 88,
	parameter BW        = 11,
	parameter Precision = 6,
	parameter MW_out    = 88,
	parameter BW_out    = 61)
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 125 تا 127 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">


</div>
