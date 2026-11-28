<div dir="rtl">

# تغییرات `Layer0.v` در FGEMA نسبت به GEMA

**در یک جمله:** `Layer0` اولین ایستگاه E-RMI است. FGEMA سه memory آن را بیرون برده است، یک «صبر»
به state machine آن اضافه کرده، و خبر «شروع» و «پایان» به آن داده است. خودِ محاسبه عوض نشده است.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer0.v` (نسخه‌ی اصلی در `GEMA_Core/Layer0.v`)
- فایل FGEMA: [`rtl/Layer0.v`](../rtl/Layer0.v) (475 خط)
- ۱۹ تغییر دارد. تغییر 1 فقط توضیح است. تغییر 19 فقط یک `end` است که `if` تغییر 18 را می‌بندد.
- اول فصل‌های [LISA.v](LISA.md) و [LISA_Datapath.v](LISA_Datapath.md) را بخوانید.

## ۱. این ماژول چه کار می‌کند؟

`Layer0` اولین حدس را می‌زند و بعد آن را اصلاح می‌کند. دو بخش دارد:

1. **محاسبه‌ی حدس:** `guess = M·x + B`، یک بار برای مسیر L و یک بار برای مسیر H. چون layer 0 فقط یک مدل
   دارد، `M` و `B` آن ثابت‌اند و از `LISA_Datapath` می‌آیند (ورودی‌های `M_In_L`، `B_In_L`، `M_In_H`،
   `B_In_H`).
2. **دو واحد اصلاح:** `PredictionCorrection_L0_L` برای مسیر L و `PredictionCorrection_L0_H` برای مسیر H
   (ماژول [`PredictionCorrection`](PredictionCorrection.md)). هر کدام memory خطا را می‌گردد تا جای دقیق
   را پیدا کند.

در GEMA، `Layer0` سه memory داخل خودش داشت:

- `Layer0_DataStructure`: memory خطای layer 0.
- `Layer1_Coeff_M` و `Layer1_Coeff_B`: ضریب‌های `M` و `B` برای **layer 1**.

یعنی هر layer ضریب‌های layer بعدی را از memory می‌خواند. خروجی‌های `M_Out_L`، `B_Out_L`، `M_Out_H` و
`B_Out_H` همین ضریب‌ها هستند و به `Layer1` می‌روند.

**اندازه‌ها (از parameterهای فایل):**

- `AIW = 9`: address این layer نه bit است، پس 2<sup>9</sup> = 512 سطر را می‌تواند انتخاب کند.
- `BW = 11` و `BW_out = 61`: عرض `B` ورودی و `B` خروجی (برای layer 1).
- `MW = 88` و `MW_out = 88`: عرض `M` ورودی و خروجی.

![inside](fig/Layer0/fig_inside.svg)

## ۲. FGEMA چه چیزی را عوض کرده؟

سه کار:

1. **memoryها بیرون رفتند:** هر سه memory حالا در `MC_Top` هستند و یک نسخه برای همه‌ی هسته‌هاست. سیم‌هایشان
   port شدند (تغییرهای 3، 5 تا 8، 10، 12 تا 14).
2. **صبر:** ورودی تازه‌ی `Interrupt_L0`. در state `010` اگر `1` باشد، `Layer0` همان‌جا می‌ماند (تغییرهای 2،
   15، 18 و 19).
3. **خبر:** `ip_start_L0` در state `001`، و `ip_end` از هر واحد اصلاح (تغییرهای 4، 9، 11، 16 و 17).

ورودی `Init` دست نخورده است. در GEMA هم `Layer0` از آن استفاده نمی‌کرد (اتصالش در `LISA_Datapath` یک
comment است). `Interrupt_L0` یک port تازه است که درست بعد از `Init` آمده است.

## ۳. state machine و صبر

`Layer0` کارش را قدم‌به‌قدم انجام می‌دهد. به هر قدم یک **state** می‌گویند:

![fsm](fig/Layer0/fig_fsm.svg)

- **`000`:** منتظر `Start` است.
- **`001`:** `M·x` را حساب می‌کند (`LoadMR`). FGEMA همین‌جا `ip_start_L0` («layer 0 را می‌خواهم») را
  می‌فرستد.
- **`010`:** `B` را اضافه می‌کند (`LoadAR`). **صبر FGEMA اینجاست.**
- **`011`:** به دو واحد اصلاح می‌گوید شروع کنند (`StartProcess`). از اینجا memory خوانده می‌شود.
- **`100`:** منتظر می‌ماند تا هر دو مسیر L و H تمام شوند.
- **`101`:** یکی از دو مسیر تمام شده؛ منتظر دیگری است.

**چرا صبر در `010` است؟** چون `010` آخرین قدم **پیش از** خواندن memory است. هسته‌ای که آنجا صبر می‌کند،
هنوز به memory مشترک دست نزده است، پس مزاحم هسته‌ای که الان از آن استفاده می‌کند نمی‌شود.

**یک نکته:** در `010` سیگنال `LoadAR` («جمع را ذخیره کن») یک است. وقتی هسته آنجا می‌ماند، این کار در هر
کلاک تکرار می‌شود. این ضرری ندارد، چون ورودی‌های جمع عوض نمی‌شوند و همان عدد دوباره نوشته می‌شود.

## ۴. چه کسی می‌گوید «صبر کن»؟

داخل `MC_Top` برای layer 0 دو ماژول هست (فصل [MC_Arbiter](MC_Arbiter.md)):

- **`Arbiter_L0`** (از نوع `MC_LayerArbiter`): یک صف به ترتیب رسیدن. هر `ip_start_L0` یعنی «من را در صف
  بگذار». اولِ صف صاحب layer 0 است. بقیه‌ی هسته‌های داخل صف `Interrupt_L0 = 1` می‌گیرند.
- **`Join_L0`** (از نوع `MC_LaneJoin`): صبر می‌کند تا هم `ip_end_L_L0` و هم `ip_end_H_L0` برسند. وقتی هر
  دو رسیدند، به arbiter می‌گوید «این هسته layer 0 را آزاد کرد».

`Finish_v` (خروجی `Finish` هر هسته، یعنی «کار این read تمام شد») هم layer را آزاد می‌کند. این برای وقتی
است که یک مسیر با range violation از layer بیرون برود و `ip_end` نفرستد. `Owner_L0` به `MC_Mux`ها می‌رود:
address همان هسته‌ای که صاحب layer 0 است به memory می‌رسد.

</div>

<details>
<summary dir="rtl">کد دقیق Join_L0 و Arbiter_L0 (خط 660 تا 681 در MC_Top.v)</summary>

```verilog
MC_LaneJoin
	#(.N (NC))
	  Join_L0
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L0_v),
	  .End_L (ip_end_L_L0_v),
	  .End_H (ip_end_H_L0_v),
	  .Both  (LaneRelease_L0)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L0
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L0_v),
	  .Release (LaneRelease_L0 | Finish_v),
	  .Owner   (Owner_L0),
	  .Stall   (Interrupt_L0_v),
	  .Busy    ()
    );
```

</details>

<div dir="rtl">

**مثال با دو هسته:**

1. هسته‌ی 0 به state `001` می‌رسد و `ip_start_L0` می‌فرستد. صف خالی است، پس هسته‌ی 0 صاحب layer 0 می‌شود.
2. هسته‌ی 1 هم `ip_start_L0` می‌فرستد. پشت هسته‌ی 0 در صف می‌ایستد و `Interrupt_L0 = 1` می‌گیرد.
3. هسته‌ی 1 به `010` می‌رود و همان‌جا می‌ماند، هر چند کلاک که لازم باشد.
4. دو واحد اصلاح هسته‌ی 0 تمام می‌کنند و هر کدام یک `ip_end` می‌فرستند. `Join_L0` آزادسازی را اعلام می‌کند.
5. هسته‌ی 0 از صف بیرون می‌رود. هسته‌ی 1 اول صف است، `Interrupt_L0 = 0` می‌شود و به `011` می‌رود.

اگر هیچ هسته‌ی دیگری layer 0 را نخواهد، `Interrupt_L0` از اول `0` است و `Layer0` دقیقاً با همان تعداد
کلاک GEMA کار می‌کند.

سه memory هم در `MC_Top` ساخته شده‌اند، با اسم‌های `L0_DS`، `L0_M_Mem` و `L0_B_Mem`. اتصال‌هایشان همان
اتصال‌های GEMA است؛ فقط اسم سیم‌ها پسوند `_L0` گرفته است:

</div>

<details>
<summary dir="rtl">کد دقیق سه memory layer 0 (خط 948 تا 982 در MC_Top.v)</summary>

```verilog
Layer0_DataStructure
	  L0_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L0),
	  .addra (ArrayAddress_L_L0),
	  .douta (ArrayData_L_L0),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L0),
	  .addrb (ArrayAddress_H_L0),
	  .doutb (ArrayData_H_L0)
    );

Layer1_Coeff_M
	  L0_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_M_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_M_H_L0)
    );

Layer1_Coeff_B
	  L0_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_B_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_B_H_L0)
    );
```

</details>

<div dir="rtl">

## ۵. تغییرها یکی‌یکی

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

۷ خط توضیح در اول فایل. هیچ کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer0.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer0.v
// (MCGEMMA repo, hardware/rtl, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#19 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


### تغییر 2: ورودی صبر

یک ورودی تازه، درست بعد از `Init`:

</div>

```verilog
input Interrupt_L0,
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 43 تا 45 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	input					Interrupt_L0,
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">


### تغییر 3: memory portها

۱۴ port با پسوند `_L0` اضافه شده‌اند. همان سیم‌هایی هستند که در GEMA داخل `Layer0` بودند:

- **به memory خطا:** `ArrayAddress_L_L0`، `ArrayAddress_H_L0`، `MemReadEn_L_L0`، `MemReadEn_H_L0`
  (خروجی)؛ `ArrayData_L_L0` و `ArrayData_H_L0` (ورودی).
- **به memory ضریب‌ها:** `NextMB_Index_L_L0`، `NextMB_Index_H_L0`، `ReadNextMB_L_L0`، `ReadNextMB_H_L0`
  (خروجی)؛ `NextLayer_M_L_L0`، `NextLayer_B_L_L0`، `NextLayer_M_H_L0`، `NextLayer_B_H_L0` (ورودی).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 60 تا 77 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">


### تغییر 4: سه خروجی خبر

</div>

```verilog
output ip_end_L_L0,
output ip_end_H_L0,
output reg ip_start_L0,
```

<div dir="rtl">

- `ip_start_L0`: «می‌خواهم layer 0 را شروع کنم». درخواست به `Arbiter_L0`. یک `reg` است، چون state machine
  خودِ `Layer0` آن را می‌سازد (تغییرهای 16 و 17).
- `ip_end_L_L0` و `ip_end_H_L0`: «مسیر L (یا H) تمام شد». واحدهای اصلاح آن‌ها را می‌سازند (تغییرهای 9 و 11).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 85 تا 89 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	output ip_end_L_L0,
	output ip_end_H_L0,
	output reg ip_start_L0,
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">


### تغییرهای 5 تا 7: سیم‌های داخلی memory حذف شدند

در GEMA این سیم‌ها `Layer0` را به memoryهای خودش وصل می‌کردند. حالا همین سیگنال‌ها port هستند (تغییر 3)،
پس دیگر لازم نیست به‌صورت `wire` تعریف شوند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 108 تا 113 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (4 line(s)) — layer memory wires removed: the same signals are now module ports =====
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
<summary dir="rtl">کد دقیق تغییر 6 (خط 128 تا 137 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (8 line(s)) — layer memory wires removed: the same signals are now module ports =====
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
<summary dir="rtl">کد دقیق تغییر 7 (خط 140 تا 143 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 : REMOVED vs GEMA (2 line(s)) — layer memory wires removed: the same signals are now module ports =====
//       - GEMA had: wire                   ReadNextMB_L;
//       - GEMA had: wire                   ReadNextMB_H;
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">


### تغییرهای 8 و 9: واحد اصلاح مسیر L

- تغییر 8: پنج اتصال memory به portهای تازه وصل شدند. مثلاً `.ArrayData (ArrayData_L)` شده
  `.ArrayData (ArrayData_L_L0)`.
- تغییر 9: یک اتصال تازه، `.ip_end (ip_end_L_L0)`. واحد اصلاح وقتی کارش تمام شود، اینجا یک پالس
  یک‌کلاکی می‌فرستد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 177 تا 188 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_L),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_L),
	.ArrayData              (ArrayData_L_L0),
	.MemReadEn              (MemReadEn_L_L0),
	.ArrayAddress           (ArrayAddress_L_L0),
	.NextMB_Index           (NextMB_Index_L_L0),
	.ReadNext_MB            (ReadNextMB_L_L0),
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 192 تا 194 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_L_L0),
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">


### تغییرهای 10 و 11: واحد اصلاح مسیر H

همان دو تغییر قبلی، برای مسیر H (`ArrayData_H_L0` و غیره، و `.ip_end (ip_end_H_L0)`).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 218 تا 229 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_H),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_H),
	.ArrayData              (ArrayData_H_L0),
	.MemReadEn              (MemReadEn_H_L0),
	.ArrayAddress           (ArrayAddress_H_L0),
	.NextMB_Index           (NextMB_Index_H_L0),
	.ReadNext_MB            (ReadNextMB_H_L0),
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 233 تا 235 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_H_L0),
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


### تغییر 12: سه memory حذف شدند

نمونه‌های (instance) `Layer0_DataStructure`، `Layer1_Coeff_M` و `Layer1_Coeff_B` از `Layer0` پاک شده‌اند.
حالا در `MC_Top` با اسم‌های `L0_DS`، `L0_M_Mem` و `L0_B_Mem` ساخته می‌شوند (بخش ۴).

هر سه **dual-port** هستند: `clka`، `ena`، `addra` و `douta` درِ اول (مسیر L) هستند، و `clkb` تا `doutb`
درِ دوم (مسیر H).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 237 تا 274 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 : REMOVED vs GEMA (36 line(s)) — layer memory instance removed: the memory now lives in MC_Top and is shared by the cores =====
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
//===== MCGEMA CHANGE #12 END =====
```

</details>

<div dir="rtl">


### تغییرهای 13 و 14: `M` و `B` برای layer 1

`Layer0` عددهای `M` و `B` خوانده‌شده را به layer 1 می‌دهد. فقط اسم سیم عوض شده است، مثلاً `NextLayer_M_L`
شده `NextLayer_M_L_L0`. مقدار همان است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 295 تا 300 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L0;
assign B_Out_L               = NextLayer_B_L_L0;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 305 تا 310 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L0;
assign B_Out_H               = NextLayer_B_H_L0;
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">


### تغییرهای 15 و 16: سرِ state machine

- تغییر 15: `Interrupt_L0` به فهرست سیگنال‌هایی که state machine به آن‌ها نگاه می‌کند اضافه شد.
- تغییر 16: `ip_start_L0` اول هر کلاک `0` می‌شود. فقط در state `001` یک می‌شود (تغییر 17)، پس یک
  **strobe** است، یعنی فقط یک کلاک `1` می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 393 تا 396 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L0) begin
//===== MCGEMA CHANGE #15 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 398 تا 400 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
	ip_start_L0 <= 1'b0;
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">


### تغییر 17: خبر «شروع» در state `001`

</div>

```verilog
3'b001: begin
  LoadMR      <= 1'b1;
  ip_start_L0 <= 1'b1;   // new
  N_State     <= 3'b010;
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 17 (خط 411 تا 413 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
		ip_start_L0   <= 1'b1;
//===== MCGEMA CHANGE #17 END =====
```

</details>

<div dir="rtl">


### تغییرهای 18 و 19: صبر در state `010`

در GEMA، state `010` همیشه به `011` می‌رفت. حالا:

</div>

```verilog
3'b010: begin
  LoadAR <= 1'b1;
  if(Interrupt_L0) begin
    N_State <= 3'b010;   // stay
  end else begin
    N_State <= 3'b011;   // go on
  end
end
```

<div dir="rtl">

خط `N_State <= 3'b011;` خودِ GEMA است و دست نخورده. تغییر 18 `if` و `else` را قبل از آن گذاشته و تغییر 19
`end` را بعد از آن.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 18 (خط 418 تا 422 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #18 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
		if(Interrupt_L0) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #18 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 19 (خط 424 تا 426 در Layer0.v)</summary>

```verilog
//===== MCGEMA CHANGE #19 START : ADDED vs GEMA (1 line(s)) — closes the stall if/else of the change just above =====
		end
//===== MCGEMA CHANGE #19 END =====
```

</details>

<div dir="rtl">


## ۶. خلاصه

- محاسبه‌ی `Layer0` همان GEMA است.
- اگر خط‌های تازه را پاک کنید و خط‌های `- GEMA had:` را از comment دربیاورید، دقیقاً `GEMA_Core/Layer0.v`
  برمی‌گردد (بعد از حذف CR). این را با یک اسکریپت بررسی کردیم.
- سه memory به `MC_Top` رفتند، یک صبر و سه خبر اضافه شد.

</div>
