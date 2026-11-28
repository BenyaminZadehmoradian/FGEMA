<div dir="rtl">

# تغییرات `Layer1.v` در FGEMA نسبت به GEMA

**در یک جمله:** `Layer1` دومین ایستگاه E-RMI است. تغییرهایش همان تغییرهای `Layer0` است: memoryها بیرون
رفتند، یک «صبر» آمد، و خبر «شروع» و «پایان» اضافه شد. خبر «شروع» آن (`ip_start_L1`) یک کار دیگر هم دارد:
به `MC_Start` می‌گوید هسته‌ی بعدی را راه بیندازد.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer1.v` (نسخه‌ی اصلی در `GEMA_Core/Layer1.v`)
- فایل FGEMA: [`rtl/Layer1.v`](../rtl/Layer1.v) (477 خط)
- ۱۸ تغییر دارد. تغییر 1 فقط توضیح است. تغییر 18 فقط یک `end` است که `if` تغییر 17 را می‌بندد.
- اول فصل [Layer0.v](Layer0.md) را بخوانید. اینجا فرق‌ها با تفصیل آمده‌اند.

## ۱. این ماژول چه کار می‌کند؟

درست مثل `Layer0`: یک حدس با `M·x + B`، و دو واحد اصلاح (`PredictionCorrection_L1_L` و
`PredictionCorrection_L1_H`) برای مسیر L و H. دو فرق دارد:

- `M` و `B` آن ثابت نیستند، چون layer 1 مدل‌های زیادی دارد. از خروجی‌های `M_Out_*` و `B_Out_*` در `Layer0`
  می‌آیند، یعنی از memoryهای `L0_M_Mem` و `L0_B_Mem` در `MC_Top`.
- memoryهای خودش (در GEMA) ضریب‌های **layer 2** را نگه می‌داشتند: `Layer1_DataStructure` (memory خطای
  layer 1)، `Layer2_Coeff_M` و `Layer2_Coeff_B`.

**اندازه‌ها (از parameterهای فایل):**

- `AIW = 13`: address این layer سیزده bit است، پس 2<sup>13</sup> = 8192 سطر را می‌تواند انتخاب کند.
- `BW = 61` و `BW_out = 67`: عرض `B` ورودی و `B` خروجی (برای layer 2).
- `MW = 88` و `MW_out = 88`: عرض `M` ورودی و خروجی.

جمع‌کننده‌ی `Layer1` با `Layer0` کمی فرق دارد (عرض `BW`، و `B` بدون sign extension). این فرق مال خودِ GEMA
است و FGEMA به آن دست نزده است.

![inside](fig/Layer1/fig_inside.svg)

## ۲. FGEMA چه چیزی را عوض کرده؟

همان سه کارِ `Layer0`:

1. **memoryها بیرون رفتند:** هر سه memory حالا در `MC_Top` هستند، با اسم‌های `L1_DS`، `L1_M_Mem` و
   `L1_B_Mem`. سیم‌هایشان port شدند (تغییرهای 3، 5، 6، 7، 9، 11 تا 13).
2. **صبر:** ورودی تازه‌ی `Interrupt_L1`. در state `010` اگر `1` باشد، `Layer1` همان‌جا می‌ماند (تغییرهای
   2، 14، 17 و 18).
3. **خبر:** `ip_start_L1` در state `001`، و `ip_end` از هر واحد اصلاح (تغییرهای 4، 8، 10، 15 و 16).

مثل `Layer0`، ورودی بی‌استفاده‌ی `Init` دست نخورده است و `Interrupt_L1` درست بعد از آن آمده است.

**چرا یک تغییر کمتر از `Layer0`؟** `Layer0` تغییری دارد (شماره‌ی 7) که سیم‌های `ReadNextMB_L` و
`ReadNextMB_H` را حذف می‌کند. `Layer1` چنین تغییری ندارد. در GEMA، `Layer1` کنار این دو سیم دو سیم دیگر هم
داشت (`ReadMBBar_L` و `ReadMBBar_H`). FGEMA هر چهار خط را همان‌طور نگه داشته است. حالا هیچ‌چیز به این
چهار سیم وصل نیست، چون واحدهای اصلاح به `ReadNextMB_L_L1` و `ReadNextMB_H_L1` وصل‌اند (تغییرهای 7 و 9).
اثری ندارند.

## ۳. state machine و صبر

همان شش state `Layer0`:

![fsm](fig/Layer1/fig_fsm.svg)

- **`000`:** منتظر `Start`.
- **`001`:** `M·x` را حساب می‌کند (`LoadMR`). FGEMA همین‌جا `ip_start_L1` را می‌فرستد.
- **`010`:** `B` را اضافه می‌کند (`LoadAR`). **صبر FGEMA اینجاست.**
- **`011`:** به دو واحد اصلاح می‌گوید شروع کنند (`StartProcess`). از اینجا memory خوانده می‌شود.
- **`100`:** منتظر نتیجه‌ی L و H.
- **`101`:** یکی تمام شده، منتظر دیگری.

صبر را `Arbiter_L1` می‌دهد و آزادسازی را `Join_L1`، درست مثل layer 0 (فصل [Layer0.v](Layer0.md)، بخش ۴):

</div>

<details>
<summary dir="rtl">کد دقیق Join_L1 و Arbiter_L1 (خط 683 تا 704 در MC_Top.v)</summary>

```verilog
MC_LaneJoin
	#(.N (NC))
	  Join_L1
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L1_v),
	  .End_L (ip_end_L_L1_v),
	  .End_H (ip_end_H_L1_v),
	  .Both  (LaneRelease_L1)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L1
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L1_v),
	  .Release (LaneRelease_L1 | Finish_v),
	  .Owner   (Owner_L1),
	  .Stall   (Interrupt_L1_v),
	  .Busy    ()
    );
```

</details>

<div dir="rtl">

## ۴. `ip_start_L1` و راه انداختن هسته‌ی بعدی

`MC_Top` هسته‌ها را **همه با هم** راه نمی‌اندازد؛ یکی‌یکی و با فاصله راه می‌اندازد. ماژولی که این کار را
می‌کند `MC_Start` است (فصل [MC_Feed](MC_Feed.md)، بخش ۴).

`MC_Start` برای این کار سیگنال تازه‌ای نمی‌خواهد. از همان `ip_start_L1` استفاده می‌کند:

</div>

<details>
<summary dir="rtl">کد دقیق MC_Start (خط 578 تا 588 در MC_Top.v)</summary>

```verilog
// the staggered start: core 0 when buffer 0 holds a whole read, every later core
// when the one before it reaches layer 1, so they do not hit memory together
MC_Start
	#(.N (NC))
	  Starter
	 (.Clk        (Clk),
	  .Reset      (Reset),
	  .InputReady (BufferReady[0]),
	  .Start_L1   (ip_start_L1_v),
	  .Start      (Start_v)
    );
```

</details>

<div dir="rtl">

- هسته‌ی 0 وقتی شروع می‌کند که buffer 0 یک read کامل دارد (`BufferReady[0]`).
- هسته‌ی `i` وقتی شروع می‌کند که هسته‌ی `i-1` اولین `ip_start_L1` خود را بفرستد، یعنی layer 0 را
  گذرانده و به layer 1 رسیده باشد.

مثل مسابقه‌ی دوی امدادی: دونده‌ی بعدی وقتی راه می‌افتد که دونده‌ی قبلی از یک نقطه‌ی مشخص رد شده باشد.

![start](fig/Layer1/fig_start.svg)

مثال با چهار هسته:

1. هسته‌ی 0 شروع می‌کند و layer 0 را انجام می‌دهد.
2. هسته‌ی 0 به state `001` در layer 1 می‌رسد و `ip_start_L1` می‌فرستد.
3. یک کلاک بعد `MC_Start` به هسته‌ی 1 پالس `Start` می‌دهد.
4. هسته‌ی 1 هم بعد از layer 0 خود `ip_start_L1` می‌فرستد و هسته‌ی 2 شروع می‌کند. بعد هسته‌ی 3.

به این ترتیب هسته‌ها با فاصله به layer 0 می‌رسند، نه همه در یک لحظه. هر هسته فقط **یک بار** `Start`
می‌گیرد. `ip_start_L1`های بعدی برای `MC_Start` اثری ندارند و فقط درخواست به `Arbiter_L1` هستند.

## ۵. تغییرها یکی‌یکی

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

۷ خط توضیح در اول فایل. هیچ کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer1.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer1.v
// (MCGEMMA repo, hardware/rtl, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#18 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


### تغییر 2: ورودی صبر

یک ورودی تازه، درست بعد از `Init`:

</div>

```verilog
input Interrupt_L1,
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 43 تا 45 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	input					Interrupt_L1,
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">


### تغییر 3: memory portها

۱۴ port با پسوند `_L1`، مثل تغییر 3 در `Layer0`:

- **به memory خطا:** `ArrayAddress_L_L1`، `ArrayAddress_H_L1`، `MemReadEn_L_L1`، `MemReadEn_H_L1`
  (خروجی)؛ `ArrayData_L_L1` و `ArrayData_H_L1` (ورودی).
- **به memory ضریب‌ها:** `NextMB_Index_L_L1`، `NextMB_Index_H_L1`، `ReadNextMB_L_L1`، `ReadNextMB_H_L1`
  (خروجی)؛ `NextLayer_M_L_L1`، `NextLayer_B_L_L1`، `NextLayer_M_H_L1`، `NextLayer_B_H_L1` (ورودی).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 60 تا 77 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	//
	input [ADW-1:0]         ArrayData_L_L1,
	output [AIW-1:0]        ArrayAddress_L_L1,
	input [ADW-1:0]         ArrayData_H_L1,
	output [AIW-1:0]        ArrayAddress_H_L1,
	input [MW_out-1:0]      NextLayer_M_L_L1,
	input [BW_out-1:0]      NextLayer_B_L_L1,
	input [MW_out-1:0]      NextLayer_M_H_L1,
	input [BW_out-1:0]      NextLayer_B_H_L1,
	output [AIW-1:0]        NextMB_Index_L_L1,
	output [AIW-1:0]        NextMB_Index_H_L1,
	output                  MemReadEn_L_L1,
	output                  MemReadEn_H_L1,
	output                  ReadNextMB_L_L1,
	output                  ReadNextMB_H_L1,
	//
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">


### تغییر 4: سه خروجی خبر

</div>

```verilog
output ip_end_L_L1,
output ip_end_H_L1,
output reg ip_start_L1,
```

<div dir="rtl">

- `ip_start_L1`: «می‌خواهم layer 1 را شروع کنم». درخواست به `Arbiter_L1`، و برای `MC_Start` علامت
  راه انداختن هسته‌ی بعدی (بخش ۴).
- `ip_end_L_L1` و `ip_end_H_L1`: «مسیر L (یا H) تمام شد».

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 85 تا 89 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	output ip_end_L_L1,
	output ip_end_H_L1,
	output reg ip_start_L1,
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">


### تغییرهای 5 و 6: سیم‌های داخلی memory حذف شدند

این سیگنال‌ها حالا port هستند (تغییر 3). `ReadNextMB_L` و `ReadNextMB_H` در این فهرست نیستند (بخش ۲).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 108 تا 113 در Layer1.v)</summary>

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
<summary dir="rtl">کد دقیق تغییر 6 (خط 128 تا 137 در Layer1.v)</summary>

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


### تغییرهای 7 و 8: واحد اصلاح مسیر L

- تغییر 7: پنج اتصال memory به portهای تازه وصل شدند (مثلاً `ArrayData_L` شده `ArrayData_L_L1`).
- تغییر 8: یک اتصال تازه، `.ip_end (ip_end_L_L1)`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 177 تا 188 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_L),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_L),
	  .ArrayData              (ArrayData_L_L1),
	  .MemReadEn              (MemReadEn_L_L1),
	  .ArrayAddress           (ArrayAddress_L_L1),
	  .NextMB_Index           (NextMB_Index_L_L1),
	  .ReadNext_MB            (ReadNextMB_L_L1),
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 192 تا 194 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_L_L1),
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">


### تغییرهای 9 و 10: واحد اصلاح مسیر H

همان دو تغییر قبلی، برای مسیر H.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 218 تا 229 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData              (ArrayData_H),
//       - GEMA had: 	  .MemReadEn              (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress           (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index           (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB            (ReadNextMB_H),
	  .ArrayData              (ArrayData_H_L1),
	  .MemReadEn              (MemReadEn_H_L1),
	  .ArrayAddress           (ArrayAddress_H_L1),
	  .NextMB_Index           (NextMB_Index_H_L1),
	  .ReadNext_MB            (ReadNextMB_H_L1),
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 233 تا 235 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_H_L1),
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">


### تغییر 11: سه memory حذف شدند

نمونه‌های `Layer1_DataStructure`، `Layer2_Coeff_M` و `Layer2_Coeff_B` از `Layer1` پاک شده‌اند. حالا در
`MC_Top` با اسم‌های `L1_DS`، `L1_M_Mem` و `L1_B_Mem` ساخته می‌شوند، با همان اتصال‌ها.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 237 تا 275 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (37 line(s)) — layer memory instance removed: the memory now lives in MC_Top and is shared by the cores =====
//       - GEMA had: 
//       - GEMA had: 	
//       - GEMA had: Layer1_DataStructure Layer1_DS(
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
//       - GEMA had: 	
//       - GEMA had: Layer2_Coeff_M L2_M_Mem(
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
//       - GEMA had: Layer2_Coeff_B L2_B_Mem(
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
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


### تغییرهای 12 و 13: `M` و `B` برای layer 2

فقط اسم سیم عوض شده است، مثلاً `NextLayer_M_L` شده `NextLayer_M_L_L1`. خط comment شده‌ی
`//assign MultIn_L` بعد از تغییر 12 (و `//assign MultIn_H` بعد از تغییر 13) مال خودِ GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 296 تا 301 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L1;
assign B_Out_L               = NextLayer_B_L_L1;
//===== MCGEMA CHANGE #12 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 307 تا 312 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L1;
assign B_Out_H               = NextLayer_B_H_L1;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">


### تغییرهای 14 و 15: سرِ state machine

- تغییر 14: `Interrupt_L1` به فهرست سیگنال‌هایی که state machine به آن‌ها نگاه می‌کند اضافه شد.
- تغییر 15: `ip_start_L1` اول هر کلاک `0` می‌شود. پس فقط در state `001` و فقط یک کلاک `1` است (یک strobe).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 395 تا 398 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L1) begin
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 400 تا 402 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
	ip_start_L1 <= 1'b0;
//===== MCGEMA CHANGE #15 END =====
```

</details>

<div dir="rtl">


### تغییر 16: خبر «شروع» در state `001`

</div>

```verilog
3'b001: begin
  LoadMR      <= 1'b1;
  ip_start_L1 <= 1'b1;   // new
  N_State     <= 3'b010;
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 413 تا 415 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
		ip_start_L1  <= 1'b1;
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">


### تغییرهای 17 و 18: صبر در state `010`

مثل تغییرهای 18 و 19 در `Layer0`:

</div>

```verilog
3'b010: begin
  LoadAR <= 1'b1;
  if(Interrupt_L1) begin
    N_State <= 3'b010;   // stay
  end else begin
    N_State <= 3'b011;   // go on
  end
end
```

<div dir="rtl">

خط `N_State <= 3'b011;` خودِ GEMA است و دست نخورده.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 17 (خط 420 تا 424 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
		if(Interrupt_L1) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #17 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 18 (خط 426 تا 428 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #18 START : ADDED vs GEMA (1 line(s)) — closes the stall if/else of the change just above =====
	end
//===== MCGEMA CHANGE #18 END =====
```

</details>

<div dir="rtl">


## ۶. خلاصه

- محاسبه‌ی `Layer1` همان GEMA است.
- اگر خط‌های تازه را پاک کنید و خط‌های `- GEMA had:` را از comment دربیاورید، دقیقاً `GEMA_Core/Layer1.v`
  برمی‌گردد (بعد از حذف CR). این را با یک اسکریپت بررسی کردیم.
- سه memory به `MC_Top` رفتند، یک صبر و سه خبر اضافه شد.
- `ip_start_L1` دو کار دارد: درخواست به `Arbiter_L1`، و راه انداختن هسته‌ی بعدی در `MC_Start`.

</div>
