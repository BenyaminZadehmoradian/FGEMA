<div dir="rtl">

# تغییرات `Layer1.v` در FGEMA نسبت به GEMA

**در یک جمله:** `Layer1` دومین ایستگاه E-RMI است. تغییرهایش تقریباً همان تغییرهای `Layer0` است، به‌اضافه‌ی
یک خبر تازه به نام `Pip1` که به هسته‌ی بعدی اجازه‌ی شروع می‌دهد.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer1.v`
- فایل FGEMA: [`rtl/Layer1.v`](../rtl/Layer1.v)
- ۱۷ تغییر دارد. ۳ تا اثری ندارند (فاصله‌گذاری یا `begin/end`).
- اول فصل [Layer0.v](Layer0.md) را بخوانید. اینجا فقط فرق‌ها با تفصیل آمده‌اند.

## ۱. این ماژول چه کار می‌کند؟

درست مثل `Layer0`: یک حدس با `M·x + B`، و دو واحد اصلاح برای مسیر L و H. دو فرق دارد:

- `M` و `B` آن ثابت نیستند. از memoryهای داخل `Layer0` می‌آیند، چون layer 1 مدل‌های زیادی دارد.
- memoryهای خودش (در GEMA) ضریب‌های **layer 2** را نگه می‌داشتند.

![inside](fig/Layer1/fig_inside.svg)

## ۲. FGEMA چه چیزی را عوض کرده؟

همان سه کارِ `Layer0`:

1. **memoryها بیرون رفتند:** `Layer1_DataStructure`، `Layer2_Coeff_M` و `Layer2_Coeff_B` حالا در
   `mc_top` هستند.
2. **صبر:** در state `010`، اگر `Interrupt_L1 = 1` باشد، همان‌جا می‌ماند.
3. **خبر:** `ip_start_L1` در state `001`، و `ip_end` از هر واحد اصلاح.

و یک کار تازه:

4. **`Pip1`:** در state `011` (شروع اصلاح) یک پالس یک‌کلاکی می‌فرستد.

![fsm](fig/Layer1/fig_fsm.svg)

## ۳. `Pip1` چیست؟

`mc_top` هسته‌ها را **همه با هم** راه نمی‌اندازد؛ یکی‌یکی و با فاصله راه می‌اندازد. ماژولی که این کار را
می‌کند `mc_start` است.

مثل مسابقه‌ی دوی امدادی: دونده‌ی بعدی وقتی راه می‌افتد که دونده‌ی قبلی از یک نقطه‌ی مشخص رد شده باشد. اینجا
آن نقطه این است: «هسته وارد مرحله‌ی اصلاحِ layer 1 شد». یعنی کارش با layer 0 تمام شده است.

![pip1](fig/Layer1/fig_pip1.svg)

مثال:

1. هسته‌ی 0 شروع می‌کند و layer 0 را انجام می‌دهد.
2. هسته‌ی 0 به state `011` در layer 1 می‌رسد و `Pip1` می‌فرستد.
3. `mc_start` اجازه می‌دهد هسته‌ی 1 شروع کند.
4. هسته‌ی 1 هم بعد از layer 0 خود، `Pip1` می‌فرستد و هسته‌ی 2 شروع می‌کند.

به این ترتیب هسته‌ها با فاصله به layer 0 می‌رسند، نه همه در یک لحظه.

## ۴. تغییرها یکی‌یکی

برای دیدن کد دقیق، روی «کد دقیق» بزنید.

### تغییر 1: سرِ فایل

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer1.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer1.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#17 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


### تغییر 2: portها

مثل تغییر 3 در `Layer0`:

- ورودی بی‌استفاده‌ی `Init` جای خود را به `Interrupt_L1` داده است.
- 14 memory port با پسوند `_L1` اضافه شده‌اند.
- `Search_L` و `Search_H` حذف شدند و این شش خروجی آمدند:

</div>

```verilog
output reg Pip1,
output ip_start_L_L1,
output ip_end_L_L1,
output ip_start_H_L1,
output ip_end_H_L1,
output reg ip_start_L1
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 32 تا 123 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (55 new line(s), replaces 35) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had:    #(parameter ADW       = 66,
//       - GEMA had:      parameter MIW       = 24,
//       - GEMA had:      parameter AIW       = 13,
//       - GEMA had: 	 parameter MW        = 88,
//       - GEMA had: 	 parameter BW        = 61,
//       - GEMA had: 	 parameter Precision = 6,
//       - GEMA had: 	 parameter MW_out    = 88,
//       - GEMA had: 	 parameter BW_out    = 67)
//       - GEMA had: 	(input                   Clk,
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
//       - GEMA had: 	output    Search_L,
//       - GEMA had: 	 output    Search_H
   #(parameter ADW      = 66,
	parameter MIW       = 24,
	parameter AIW       = 13,
	parameter MW        = 88,
	parameter BW        = 61,
	parameter Precision = 6,
	parameter MW_out    = 88,
	parameter BW_out    = 67)
	(input                  Clk,
	input                   Reset,
	input					Interrupt_L1,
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
	output     [AIW-1:0]    CorrectedPrediction_L,
	output     [AIW-1:0]    CorrectedPrediction_H,
	output     [MW_out-1:0] M_Out_L,
	output     [BW_out-1:0] B_Out_L,
	output     [MW_out-1:0] M_Out_H,
	output     [BW_out-1:0] B_Out_H,
	output reg              RangeViolation,
	output reg              Corrected,
	output reg              Pip1,
	output ip_start_L_L1,
	output ip_end_L_L1,
	output ip_start_H_L1,
	output ip_end_H_L1,
	output reg ip_start_L1
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">


### تغییرهای 4 و 5: سیم‌های داخلی memory حذف شدند

همان سیم‌هایی که `Layer1` را به memoryهای خودش وصل می‌کردند. حالا این سیگنال‌ها port هستند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 143 تا 148 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 : REMOVED vs GEMA (4 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [ADW-1:0]         ArrayData_L;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_L;
//       - GEMA had: wire [ADW-1:0]         ArrayData_H;
//       - GEMA had: wire [AIW-1:0]         ArrayAddress_H;
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 163 تا 172 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 : REMOVED vs GEMA (8 line(s)) — layer memory wires removed: the same signals are now module ports, so one copy of the layer memory can be shared by all cores =====
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_L;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_L;
//       - GEMA had: wire [MW_out-1:0]      NextLayer_M_H;
//       - GEMA had: wire [BW_out-1:0]      NextLayer_B_H;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_L;
//       - GEMA had: wire [AIW-1:0]         NextMB_Index_H;
//       - GEMA had: wire                   MemReadEn_L;
//       - GEMA had: wire                   MemReadEn_H;
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">


### تغییرهای 6 و 7: واحد اصلاح مسیر L

- تغییر 6: اتصال‌های memory به portهای جدید وصل شدند (مثلاً `ArrayData_L_L1`).
- تغییر 7: `.Search (Search_L)` جای خود را به `.ip_start` و `.ip_end` داده است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 212 تا 223 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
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
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 228 تا 232 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (2 new line(s), replaces 1) — stage start/end handshake reported to the management layer (mc_top); Search port replaced by the ip_start/ip_end handshake =====
//       - GEMA had: 	  .Search (Search_L));
	.ip_start (ip_start_L_L1),
	.ip_end (ip_end_L_L1));
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">


### تغییرهای 8 و 9: واحد اصلاح مسیر H و حذف سه memory

- تغییر 8: مثل تغییر 6، برای مسیر H.
- تغییر 9: مثل تغییر 7 برای مسیر H. همچنین سه memory حذف شدند: `Layer1_DataStructure`،
  `Layer2_Coeff_M` و `Layer2_Coeff_B`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 255 تا 266 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (5 new line(s), replaces 5) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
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
//===== MCGEMA CHANGE #8 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 271 تا 312 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (2 new line(s), replaces 38) — stage start/end handshake reported to the management layer (mc_top); local BRAM instance removed - the memory now lives in mc_top and is time-shared by the cores =====
//       - GEMA had: 	  .Search (Search_H));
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
	.ip_start (ip_start_H_L1),
	.ip_end (ip_end_H_L1));
//===== MCGEMA CHANGE #9 END =====
```

</details>

<div dir="rtl">


### تغییرهای 10 و 11: خروجی `M` و `B` برای layer 2

فقط اسم سیم عوض شده است، مثلاً `NextLayer_M_L` شده `NextLayer_M_L_L1`.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 333 تا 338 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_L               = NextLayer_M_L;
//       - GEMA had: assign B_Out_L               = NextLayer_B_L;
assign M_Out_L               = NextLayer_M_L_L1;
assign B_Out_L               = NextLayer_B_L_L1;
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 11 (خط 344 تا 349 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — layer memory interface promoted from internal wire to module port so the data structure can be shared between cores =====
//       - GEMA had: assign M_Out_H               = NextLayer_M_H;
//       - GEMA had: assign B_Out_H               = NextLayer_B_H;
assign M_Out_H               = NextLayer_M_H_L1;
assign B_Out_H               = NextLayer_B_H_L1;
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">


### تغییر 12: state machine

- `Interrupt_L1` به فهرست سیگنال‌هایی که state machine به آن‌ها نگاه می‌کند اضافه شده است.
- `Pip1` و `ip_start_L1` در اول هر کلاک `0` می‌شوند. پس هر دو strobe هستند و فقط یک کلاک `1` می‌مانند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 12 (خط 432 تا 437 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (2 new line(s), replaces 2) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
//       - GEMA had: 	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start, Interrupt_L1) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR,Pip1,ip_start_L1} <= {7{1'b0}};
//===== MCGEMA CHANGE #12 END =====
```

</details>

<div dir="rtl">


### تغییر 13: خبر «شروع» در state `001`

</div>

```verilog
ip_start_L1 <= 1'b1;
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 13 (خط 448 تا 450 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 START : ADDED vs GEMA (1 line(s)) — stage start/end handshake reported to the management layer (mc_top) =====
		ip_start_L1  <= 1'b1;
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">


### تغییر 14: صبر در state `010`

</div>

```verilog
if(Interrupt_L1) begin
  N_State <= 3'b010;  // stay
end else begin
  N_State <= 3'b011;  // go on
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 14 (خط 455 تا 462 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #14 START : MODIFIED vs GEMA (5 new line(s), replaces 1) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted =====
//       - GEMA had: 		N_State <= 3'b011;
		if(Interrupt_L1) begin
			N_State <= 3'b010;
		end else begin
			N_State <= 3'b011;
		end
//===== MCGEMA CHANGE #14 END =====
```

</details>

<div dir="rtl">


### تغییر 15: `Pip1` در state `011`

</div>

```verilog
3'b011: begin
  Pip1 <= 1'b1;        // new
  StartProcess <= 1'b1;
  N_State      <= 3'b100;
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 15 (خط 465 تا 467 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #15 START : ADDED vs GEMA (1 line(s)) — Pip1 pulse when layer 1 starts: tells the staggered start (mc_start) that this core is past its first memory burst, so the next core may start =====
		Pip1 <= 1'b1;
//===== MCGEMA CHANGE #15 END =====
```

</details>

<div dir="rtl">


### تغییرهای 16 و 17: `begin` و `end` بدون اثر

FGEMA دور یک شاخه‌ی `if` کلمه‌های `begin` و `end` گذاشته است. قرار بود یک خط دیگر هم داخلش برود، ولی آن
خط comment شده است. پس آن شاخه دقیقاً همان کار GEMA را می‌کند.

</div>

```verilog
// GEMA:
else if(CorrectedSig_H^CorrectedSig_L)
  N_State <= 3'b101;
// FGEMA:
else if(CorrectedSig_H^CorrectedSig_L) begin
  N_State <= 3'b101;
end
```

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 16 (خط 484 تا 487 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #16 START : MODIFIED vs GEMA (1 new line(s), replaces 1) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
//       - GEMA had: 		else if(CorrectedSig_H^CorrectedSig_L)
		else if(CorrectedSig_H^CorrectedSig_L) begin
//===== MCGEMA CHANGE #16 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 17 (خط 489 تا 491 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #17 START : ADDED vs GEMA (1 line(s)) — begin/end added around the branch (made for a request line that is commented out); behaviour unchanged =====
		end
//===== MCGEMA CHANGE #17 END =====
```

</details>

<div dir="rtl">


### تغییر 3: فقط فاصله‌گذاری

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 125 تا 127 در Layer1.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">


</div>
