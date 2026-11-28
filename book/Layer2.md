<div dir="rtl">

# تغییرات `Layer2.v` در FGEMA نسبت به GEMA

**در یک جمله:** `Layer2` سومین ایستگاه E-RMI است. FGEMA همان سه کارِ `Layer0` و `Layer1` را با آن کرده
است: memoryها را بیرون برده، یک «صبر» گذاشته، و خبر «شروع» و «پایان» اضافه کرده است. خودِ محاسبه عوض نشده
است.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer2.v` (نسخه‌ی اصلی در `GEMA_Core/Layer2.v`)
- فایل FGEMA: [`rtl/Layer2.v`](../rtl/Layer2.v)
- ۱۹ تغییر دارد. تغییر 1 فقط توضیح است. تغییر 19 فقط یک `end` است که `if` تغییر 18 را می‌بندد.
- اول فصل‌های [Layer0.v](Layer0.md) و [Layer1.v](Layer1.md) را بخوانید. اینجا فرق‌ها با تفصیل آمده‌اند.

## ۱. این ماژول چه کار می‌کند؟

مثل دو layer قبلی، دو کار دارد:

1. **حدس:** `guess = M·x + B`، یک بار برای مسیر L و یک بار برای مسیر H.
2. **اصلاح:** دو واحد `PredictionCorrection` (یکی برای L، یکی برای H). هر کدام memory خطای layer 2 را
   می‌گردد تا جای دقیق را پیدا کند.

`M` و `B` این layer از `Layer1` می‌آیند (ورودی‌های `M_In_L`، `B_In_L`، `M_In_H`، `B_In_H`).

در GEMA، `Layer2` سه memory داخل خودش داشت:

- `Layer2_DataStructure`: memory خطای layer 2.
- `Layer3_Coeff_M` و `Layer3_Coeff_B`: ضریب‌های `M` و `B` برای **layer 3**.

یعنی هر layer، ضریب‌های layer بعدی را از memory می‌خواند و به آن می‌دهد. خروجی‌های `M_Out_L`، `B_Out_L`،
`M_Out_H` و `B_Out_H` همین ضریب‌ها هستند و به `Layer3` می‌روند.

**اندازه‌ها (از parameterهای فایل):**

- `AIW = 17`: address این layer هفده bit است، پس 2<sup>17</sup> = 131072 سطر را می‌تواند انتخاب کند.
- `BW = 67` و `BW_out = 74`: عرض `B` ورودی و `B` خروجی (برای layer 3).
- `MW = 88` و `MW_out = 88`: عرض `M` ورودی و خروجی.

![inside](fig/Layer2/fig_inside.svg)

## ۲. FGEMA چه چیزی را عوض کرده؟

سه کار:

1. **memoryها بیرون رفتند:** هر سه memory حالا در `MC_Top` هستند و یک نسخه برای همه‌ی هسته‌هاست. سیم‌هایشان
   port شدند (تغییرهای 3، 5 تا 8، 10، 12 تا 14).
2. **صبر:** ورودی تازه‌ی `Interrupt_L2`. در state `010` اگر `1` باشد، `Layer2` همان‌جا می‌ماند (تغییرهای 2،
   15، 18 و 19).
3. **خبر:** `ip_start_L2` در state `001`، و `ip_end` از هر واحد اصلاح (تغییرهای 4، 9، 11، 16 و 17).

دو فرق کوچک با `Layer1`:

- هر دو `Init` را **نگه داشته‌اند** و `Interrupt_Lk` را بعد از آن **اضافه** کرده‌اند.
- خبر `ip_start_L1` در `Layer1` هسته‌ی بعدی را راه می‌اندازد (`MC_Start`)؛ `ip_start_L2` این کار را نمی‌کند.
  خروجی‌های `ip_start_L_L2` و `ip_start_H_L2` را هم ندارد؛ فقط `ip_start_L2` برای کل layer.

## ۳. state machine و صبر

همان شش state `Layer0` و `Layer1`:

![fsm](fig/Layer2/fig_fsm.svg)

- **`000`:** منتظر `Start`.
- **`001`:** `M·x` را حساب می‌کند (`LoadMR`). FGEMA همین‌جا `ip_start_L2` را می‌فرستد.
- **`010`:** `B` را اضافه می‌کند (`LoadAR`). **صبر FGEMA اینجاست.**
- **`011`:** به دو واحد اصلاح می‌گوید شروع کنند (`StartProcess`). از اینجا memory خوانده می‌شود.
- **`100`:** منتظر نتیجه‌ی L و H.
- **`101`:** یکی تمام شده، منتظر دیگری.

صبر قبل از `011` است، یعنی **پیش از** دست زدن به memory مشترک. هسته‌ای که صبر می‌کند مزاحم هسته‌ی دیگر
نمی‌شود.

## ۴. چه کسی می‌گوید «صبر کن»؟

داخل `MC_Top` برای layer 2 دو ماژول هست:

- **`Arbiter_L2`** (از نوع `MC_LayerArbiter`): یک صف به ترتیب رسیدن. هر `ip_start_L2` یعنی «من را در صف
  بگذار». اولِ صف صاحب layer 2 است. بقیه‌ی هسته‌های داخل صف `Interrupt_L2 = 1` می‌گیرند.
- **`Join_L2`** (از نوع `MC_LaneJoin`): صبر می‌کند تا هم `ip_end_L_L2` و هم `ip_end_H_L2` برسند. وقتی
  هر دو رسیدند، به arbiter می‌گوید «این هسته layer 2 را آزاد کرد».

![handshake](fig/Layer2/fig_handshake.svg)

این اتصال‌ها در `rtl/MC_Top.v` این‌طور نوشته شده‌اند:

</div>

```verilog
MC_LaneJoin #(.N (NC)) Join_L2
 (.Clear (ip_start_L2_v),
  .End_L (ip_end_L_L2_v),
  .End_H (ip_end_H_L2_v),
  .Both  (LaneRelease_L2));

MC_LayerArbiter #(.N (NC)) Arbiter_L2
 (.Request (ip_start_L2_v),
  .Release (LaneRelease_L2 | Finish_v),
  .Owner   (Owner_L2),
  .Stall   (Interrupt_L2_v));
```

<div dir="rtl">

(`Clk`، `Reset` و `Busy` برای کوتاهی حذف شده‌اند.) `Finish_v` خروجی `Finish` هر هسته است، یعنی «کار این read تمام شد». آن هم layer را آزاد می‌کند. `Owner_L2` به `MC_Mux`ها می‌رود: address همان هسته‌ای که
صاحب layer است به memory می‌رسد.

**مثال با دو هسته:**

1. هسته‌ی 0 به state `001` می‌رسد و `ip_start_L2` می‌فرستد. صف خالی است، پس هسته‌ی 0 صاحب layer 2 می‌شود.
2. هسته‌ی 1 هم `ip_start_L2` می‌فرستد. پشت هسته‌ی 0 در صف می‌ایستد و `Interrupt_L2 = 1` می‌گیرد.
3. هسته‌ی 1 در state `010` می‌ماند.
4. دو واحد اصلاح هسته‌ی 0 تمام می‌کنند و هر کدام یک `ip_end` می‌فرستند. `Join_L2` آزادسازی را اعلام می‌کند.
5. هسته‌ی 0 از صف بیرون می‌رود. هسته‌ی 1 اول صف است، `Interrupt_L2 = 0` می‌شود و به `011` می‌رود.

اگر فقط یک هسته layer 2 را بخواهد، صبری پیش نمی‌آید و `Layer2` درست مثل GEMA کار می‌کند.

## ۵. تغییرها یکی‌یکی

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

۷ خط توضیح در اول فایل. هیچ کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer2.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer2.v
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
input Interrupt_L2,
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 43 تا 45 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	input					Interrupt_L2,
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">


### تغییر 3: memory portها

۱۴ port با پسوند `_L2` اضافه شده‌اند. همان سیم‌هایی هستند که در GEMA داخل `Layer2` بودند:

- **به memory خطا:** `ArrayAddress_L_L2`، `ArrayAddress_H_L2`، `MemReadEn_L_L2`، `MemReadEn_H_L2`
  (خروجی)؛ `ArrayData_L_L2` و `ArrayData_H_L2` (ورودی).
- **به memory ضریب‌ها:** `NextMB_Index_L_L2`، `NextMB_Index_H_L2`، `ReadNextMB_L_L2`، `ReadNextMB_H_L2`
  (خروجی)؛ `NextLayer_M_L_L2`، `NextLayer_B_L_L2`، `NextLayer_M_H_L2`، `NextLayer_B_H_L2` (ورودی).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 60 تا 77 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	//
	input [ADW-1:0]         ArrayData_L_L2,
	output [AIW-1:0]        ArrayAddress_L_L2,
	input [ADW-1:0]         ArrayData_H_L2,
	output [AIW-1:0]        ArrayAddress_H_L2,
	input [MW_out-1:0]      NextLayer_M_L_L2,
	input [BW_out-1:0]      NextLayer_B_L_L2,
	input [MW_out-1:0]      NextLayer_M_H_L2,
	input [BW_out-1:0]      NextLayer_B_H_L2,
	output [AIW-1:0]        NextMB_Index_L_L2,
	output [AIW-1:0]        NextMB_Index_H_L2,
	output                  MemReadEn_L_L2,
	output                  MemReadEn_H_L2,
	output                  ReadNextMB_L_L2,
	output                  ReadNextMB_H_L2,
	//
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">


### تغییر 4: سه خروجی خبر

</div>

```verilog
output ip_end_L_L2,
output ip_end_H_L2,
output reg ip_start_L2,
```

<div dir="rtl">

- `ip_start_L2`: «می‌خواهم layer 2 را شروع کنم». درخواست به `Arbiter_L2`.
- `ip_end_L_L2` و `ip_end_H_L2`: «مسیر L (یا H) تمام شد».

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 85 تا 89 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	output ip_end_L_L2,
	output ip_end_H_L2,
	output reg ip_start_L2,
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">


### تغییرهای 5 تا 7: سیم‌های داخلی memory حذف شدند

این سیگنال‌ها حالا port هستند (تغییر 3)، پس دیگر لازم نیست به‌صورت `wire` تعریف شوند.

یک نکته در تغییر 6: GEMA سیمی به نام `MB_Index_L` داشت که هیچ‌جای فایل از آن استفاده نمی‌شد. FGEMA آن را هم
حذف کرده است. اثری ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 108 تا 113 در Layer2.v)</summary>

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
<summary dir="rtl">کد دقیق تغییر 6 (خط 128 تا 138 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 : REMOVED vs GEMA (9 line(s)) — layer memory wires removed: the same signals are now module ports =====
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_L;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_L;
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_H;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_H;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_L;
//       - GEMA had: wire [AIW-1:0]         MB_Index_L;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_H;
//       - GEMA had: wire                   MemReadEn_L;
//       - GEMA had: wire                   MemReadEn_H;
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 141 تا 144 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 : REMOVED vs GEMA (2 line(s)) — layer memory wires removed: the same signals are now module ports =====
//       - GEMA had: wire                   ReadNextMB_L;
//       - GEMA had: wire                   ReadNextMB_H;
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">


### تغییرهای 8 و 9: واحد اصلاح مسیر L

- تغییر 8: پنج اتصال memory به portهای تازه وصل شدند (مثلاً `ArrayData_L` شده `ArrayData_L_L2`).
- تغییر 9: یک اتصال تازه، `.ip_end (ip_end_L_L2)`. واحد اصلاح وقتی کارش تمام شود، اینجا یک پالس می‌فرستد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 178 تا 189 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData             (ArrayData_L),
//       - GEMA had: 	  .MemReadEn             (MemReadEn_L),
//       - GEMA had: 	  .ArrayAddress          (ArrayAddress_L),
//       - GEMA had: 	  .NextMB_Index          (NextMB_Index_L),
//       - GEMA had: 	  .ReadNext_MB           (ReadNextMB_L),
	.ArrayData             (ArrayData_L_L2),
	.MemReadEn             (MemReadEn_L_L2),
	.ArrayAddress          (ArrayAddress_L_L2),
	.NextMB_Index          (NextMB_Index_L_L2),
	.ReadNext_MB           (ReadNextMB_L_L2),
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 193 تا 195 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_L_L2),
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">


### تغییرهای 10 و 11: واحد اصلاح مسیر H

همان دو تغییر قبلی، برای مسیر H.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 219 تا 230 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: 	  .ArrayData             (ArrayData_H),
//       - GEMA had: 	  .MemReadEn             (MemReadEn_H),
//       - GEMA had: 	  .ArrayAddress          (ArrayAddress_H),
//       - GEMA had: 	  .NextMB_Index          (NextMB_Index_H),
//       - GEMA had: 	  .ReadNext_MB           (ReadNextMB_H),
	.ArrayData             (ArrayData_H_L2),
	.MemReadEn             (MemReadEn_H_L2),
	.ArrayAddress          (ArrayAddress_H_L2),
	.NextMB_Index          (NextMB_Index_H_L2),
	.ReadNext_MB           (ReadNextMB_H_L2),
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 234 تا 236 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end (ip_end_H_L2),
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


### تغییر 12: سه memory حذف شدند

نمونه‌های (instance) `Layer2_DataStructure`، `Layer3_Coeff_M` و `Layer3_Coeff_B` از `Layer2` پاک شده‌اند.
حالا در `MC_Top` با اسم‌های `L2_DS`، `L2_M_Mem` و `L2_B_Mem` ساخته می‌شوند، با همان اتصال‌ها.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 238 تا 274 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 : REMOVED vs GEMA (35 line(s)) — layer memory instance removed: the memory now lives in MC_Top and is shared by the cores =====
//       - GEMA had: 	
//       - GEMA had: Layer2_DataStructure Layer2_DS(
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
//       - GEMA had: Layer3_Coeff_M L3_M_Mem(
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
//       - GEMA had: Layer3_Coeff_B L3_B_Mem(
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
//       - GEMA had: 
//===== MCGEMA CHANGE #12 END =====
```

</details>

<div dir="rtl">


### تغییرهای 13 و 14: `M` و `B` برای layer 3

فقط اسم سیم عوض شده است، مثلاً `NextLayer_M_L` شده `NextLayer_M_L_L2`. مقدار همان است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 295 تا 300 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L2;
assign B_Out_L               = NextLayer_B_L_L2;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 306 تا 311 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L2;
assign B_Out_H               = NextLayer_B_H_L2;
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">


### تغییرهای 15 و 16: سرِ state machine

- تغییر 15: `Interrupt_L2` به فهرست سیگنال‌هایی که state machine به آن‌ها نگاه می‌کند اضافه شد.
- تغییر 16: `ip_start_L2` اول هر کلاک `0` می‌شود. پس فقط در state `001` و فقط یک کلاک `1` است (یک strobe).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 395 تا 398 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L2) begin
//===== MCGEMA CHANGE #15 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 400 تا 402 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
	ip_start_L2 <= 1'b0;
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">


### تغییر 17: خبر «شروع» در state `001`

</div>

```verilog
3'b001: begin
  LoadMR      <= 1'b1;
  ip_start_L2 <= 1'b1;   // new
  N_State     <= 3'b010;
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 17 (خط 413 تا 415 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (1 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top =====
		ip_start_L2  <= 1'b1;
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
  if(Interrupt_L2) begin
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
<summary dir="rtl">کد دقیق تغییر 18 (خط 420 تا 424 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #18 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
		if(Interrupt_L2) begin
			N_State <= 3'b010;
		end else begin
//===== MCGEMA CHANGE #18 END =====
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق تغییر 19 (خط 426 تا 428 در Layer2.v)</summary>

```verilog
//===== MCGEMA CHANGE #19 START : ADDED vs GEMA (1 line(s)) — closes the stall if/else of the change just above =====
		end
//===== MCGEMA CHANGE #19 END =====
```

</details>

<div dir="rtl">


## ۶. خلاصه

- محاسبه‌ی `Layer2` همان GEMA است.
- اگر خط‌های تازه را پاک کنید و خط‌های `- GEMA had:` را از comment دربیاورید، دقیقاً `GEMA_Core/Layer2.v`
  برمی‌گردد (بعد از حذف CR). این را با یک اسکریپت بررسی کردیم.
- سه memory به `MC_Top` رفتند، یک صبر و سه خبر اضافه شد.

</div>
