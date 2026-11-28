<div dir="rtl">

# تغییرات `LISA_Datapath.v` در FGEMA نسبت به GEMA

**در یک جمله:** `LISA_Datapath` همان بخش E-RMI است، یعنی چهار layer. FGEMA در این فایل هم هیچ محاسبه‌ای
را عوض نکرده و هیچ خطی از GEMA را برنداشته است؛ فقط سیم‌هایی را که از `LISA` می‌آیند، به `Layer0`،
`Layer1` و `Layer2` می‌رساند.

- فایل اصلی GEMA: `GEMA_Core/LISA_Datapath.v` (۵۳۷ خط؛ از repo MCGEMMA، پوشه‌ی `hardware/rtl`)
- فایل FGEMA: [`rtl/LISA_Datapath.v`](../rtl/LISA_Datapath.v) (۷۰۲ خط، با علامت‌ها)
- ۱۶ تغییر دارد. همه از نوع `ADDED vs GEMA` هستند؛ هیچ خط `- GEMA had:` در فایل نیست.
- پیش از این فصل، فصل [LISA.v](LISA.md) را بخوانید. اصطلاح‌ها (layer، lane، `M` و `B`، stall، handshake)
  آنجا توضیح داده شده‌اند.

## ۱. این ماژول چه کار می‌کند؟

`LISA_Datapath` مثل یک **خط تولید** با چهار ایستگاه است. هر ایستگاه یک layer است و حدسِ ایستگاه قبلی را
دقیق‌تر می‌کند.

![inside](fig/LISA_Datapath/fig_inside.svg)

داخل آن این‌ها هست:

- **چهار layer:** `Layer0` (اسم نمونه `L0`)، `Layer1` (`L1`)، `Layer2` (`L2`) و `Layer3` (`L3`).
- **عددهای layer 0:** layer 0 فقط یک مدل دارد. `M` و `B` آن در memory نیستند؛ دو عدد ثابت‌اند که موقع
  شروع (سیگنال `Init`) در دو register نوشته می‌شوند (`M_L0` و `B_L0`). عددهای ثابت دیگر هر layer
  (`Range3_Lk`، `NRange3Sub_Lk`، `N_Lk` و برای layer 3 `Range1_L3` و `Range2_L3`) هم همین‌طورند.
- **`MemoryController`** (اسم نمونه `MemController`): داده‌ی layer 3 را از DRAM می‌آورد
  ([Unchanged.md](Unchanged.md)).

مثال: برای یک chunk، layer 0 با `M` و `B` ثابت خودش حدس اول را می‌زند. این حدس و `M` و `B` مدلِ بعدی به
layer 1 می‌روند (سیم‌های `M_L1_L`، `B_L1_L` و …). layer 1 آن را دقیق‌تر می‌کند و به layer 2 می‌دهد. بعد
layer 2 و در آخر layer 3. خروجی layer 3 (`Prediction_L3_L/H`) همان `Next_Low` و `Next_High` است.

## ۲. FGEMA چه چیزی را عوض کرده؟

در فصل LISA دیدیم که memoryهای layer 0 تا 2 به `MC_Top` رفتند و سیم‌هایشان باید از چند «در» رد شوند.
**`LISA_Datapath` دومین در است.** سیم‌ها از `LISA` وارد آن می‌شوند و از آنجا به هر layer می‌رسند.

![passthrough](fig/LISA_Datapath/fig_passthrough.svg)

سه دسته سیم از این ماژول رد می‌شوند:

1. **سیم‌های memory** (نارنجی): برای layer 0، 1 و 2، هر کدام 14 سیم.
2. **سیم‌های صبر** (قرمز): `Interrupt_L0`، `Interrupt_L1` و `Interrupt_L2`، یکی برای هر layer.
3. **سیم‌های خبر** (سبز): برای هر layer سه تا، از layer به بالا: `ip_start_Lk`، `ip_end_L_Lk` و
   `ip_end_H_Lk`.

`Layer3` و `MemoryController` هیچ سیم تازه‌ای ندارند. نمونه‌هایشان در این فایل عیناً همان GEMA است. دلیلش
در [فصل LISA، بخش ۳-ب](LISA.md) آمده است: DRAM در `MC_Top` با port تقسیم می‌شود و هسته صبر نمی‌کند.

فایل دو بخش دارد:

- **سرِ ماژول** (تغییرهای 2 تا 7): parameterها و portهای تازه، همان‌هایی که `LISA.v` دارد.
- **نمونه‌های سه layer** (تغییرهای 8 تا 16): برای هر layer سه تغییر، به یک الگو.

| layer | صبر | memory | خبر |
|---|---|---|---|
| `Layer0` | تغییر 8 | تغییر 9 | تغییر 10 |
| `Layer1` | تغییر 11 | تغییر 12 | تغییر 13 |
| `Layer2` | تغییر 14 | تغییر 15 | تغییر 16 |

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
// (MCGEMMA repo, hardware/rtl, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#16 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

### تغییرهای 2، 3 و 4: عرض `M` و `B`

همان شش parameter که `LISA.v` دارد: `MW_out_L0 = 88`، `BW_out_L0 = 61`، `MW_out_L1 = 88`،
`BW_out_L1 = 67`، `MW_out_L2 = 88` و `BW_out_L2 = 74`. دلیلش در [فصل LISA، بخش ۳-الف](LISA.md) آمده است.

`LISA` این parameterها را به `LISA_Datapath` نمی‌دهد، پس این‌جا همین پیش‌فرض‌ها به کار می‌روند. خودِ
layerها عرض portهایشان را از parameter `MW_out` و `BW_out` خودشان می‌گیرند، که `LISA_Datapath` آن‌ها را
از GEMA برابر `MW_L1`، `BW_L1` و … می‌دهد. همه‌ی این عددها با هم برابرند.

تغییر 4 فقط دو خط دارد؛ برخلاف تغییرهای 2 و 3، خط `//` آخر را ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 38 تا 42 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
//===== MCGEMA CHANGE #2 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 46 تا 50 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
//===== MCGEMA CHANGE #3 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 54 تا 57 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (2 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

### تغییر 5: ورودی‌های صبر

سه ورودی `Interrupt_L0` تا `Interrupt_L2`، بعد از `Reset`. هر کدام بی‌تغییر به layer همنامش می‌رود
(تغییرهای 8، 11 و 14).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 64 تا 68 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">

### تغییر 6: memory portها

همان 42 port که در `LISA.v` هست؛ 14 تا برای هر کدام از layer 0، 1 و 2. جدول معنی‌شان در
[فصل LISA، بخش ۳-الف](LISA.md) آمده است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 86 تا 133 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 START : ADDED vs GEMA (46 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

### تغییر 7: خروجی‌های خبر

همان 9 خروجی `LISA.v`: شش `ip_end_L/H_Lk` و سه `ip_start_Lk`. این‌ها پیش از آخرین خروجی GEMA
(`Next_High`) آمده‌اند. معنی هر کدام در [فصل LISA، بخش ۳-ج](LISA.md) آمده است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 154 تا 164 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : ADDED vs GEMA (9 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	output ip_end_L_L0,
	output ip_end_H_L0,
	output ip_end_L_L1,
	output ip_end_H_L1,
	output ip_end_L_L2,
	output ip_end_H_L2,
	output ip_start_L0,
	output ip_start_L1,
	output ip_start_L2,
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">

### تغییرهای 8 تا 16: اتصال‌های `Layer0`، `Layer1` و `Layer2`

برای هر layer سه تغییر هست و هر سه یک الگو دارند:

1. **صبر (1 خط):** `.Interrupt_Lk (Interrupt_Lk),`. این خط درست بعد از `//.Init (Init),` آمده است. آن خط
   در خود GEMA هم comment بود و همان‌طور مانده است.
2. **memory (16 خط):** 14 اتصال، از `.ArrayData_L_Lk` تا `.ReadNextMB_H_Lk`، به‌اضافه‌ی دو خط `//`. هر
   port به سیمِ همنامش وصل است. این تکه بعد از `.InputData_H` آمده است.
3. **خبر (3 خط):** `.ip_end_L_Lk`، `.ip_end_H_Lk` و `.ip_start_Lk`. این تکه بعد از `.RangeViolation` و
   پیش از آخرین اتصال GEMA (`.Corrected`) آمده است.

مثال، اتصال‌های تازه‌ی `Layer0` (خلاصه):

</div>

```verilog
//.Init                  (Init),   // GEMA, still commented
.Interrupt_L0          (Interrupt_L0),
.ArrayData_L_L0 (ArrayData_L_L0),
//   ... 13 more memory wires
.ip_end_L_L0 (ip_end_L_L0),
.ip_end_H_L0 (ip_end_H_L0),
.ip_start_L0(ip_start_L0),
```

<div dir="rtl">

داخل هر layer چه می‌شود (کجا صبر می‌کند و کی خبر می‌دهد) در فصل‌های [Layer0.v](Layer0.md)،
[Layer1.v](Layer1.md) و [Layer2.v](Layer2.md) آمده است.

نمونه‌ی `Layer3` (خط 424 تا 477) و نمونه‌ی `MemoryController` (خط 480 تا 518) هیچ تغییری ندارند.

#### `Layer0`

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 248 تا 250 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	.Interrupt_L0          (Interrupt_L0),
//===== MCGEMA CHANGE #8 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 265 تا 282 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #9 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 290 تا 294 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_start_L0(ip_start_L0),
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

#### `Layer1`

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 311 تا 313 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	.Interrupt_L1          (Interrupt_L1),
//===== MCGEMA CHANGE #11 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 328 تا 345 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #12 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 353 تا 357 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_start_L1(ip_start_L1),
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">

#### `Layer2`

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 374 تا 376 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : ADDED vs GEMA (1 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	.Interrupt_L2          (Interrupt_L2),
//===== MCGEMA CHANGE #14 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 391 تا 408 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (16 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #15 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 416 تا 420 در LISA_Datapath.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : ADDED vs GEMA (3 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L2(ip_start_L2),
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">

## ۴. بررسی دوباره

مثل فصل LISA: اگر همه‌ی بلوک‌های علامت‌خورده را پاک کنید، دقیقاً فایل GEMA برمی‌گردد. خروجی خالی یعنی
یکسان:

</div>

```bash
sed '/MCGEMA CHANGE #[0-9]* START/,/MCGEMA CHANGE #[0-9]* END/d' rtl/LISA_Datapath.v \
  | diff - <(tr -d '\r' < GEMA_Core/LISA_Datapath.v)
```

<div dir="rtl">

## ۵. خلاصه

- `LISA_Datapath.v` فقط port و اتصال اضافه کرده است: 6 parameter، 3 ورودی صبر، 42 memory port و 9 خروجی
  خبر، و برای هر کدام از `Layer0` تا `Layer2` سه تکه اتصال.
- `Layer3`، `MemoryController` و همه‌ی registerهای عددهای ثابت (`M_L0`، `B_L0`، `Range3_Lk` و …) همان GEMA
  هستند.

</div>
