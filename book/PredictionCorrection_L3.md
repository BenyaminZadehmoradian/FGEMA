<div dir="rtl">

# `PredictionCorrection_L3.v`: اصلاح حدس در layer آخر

**در یک جمله:** همان کارِ [`PredictionCorrection`](PredictionCorrection.md) است، ولی برای `Layer3` که
داده‌اش در memory بیرونی (DRAM) است، نه در جدولِ روی تراشه.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/PredictionCorrection_L3.v` (نسخه‌ی اصلی در `GEMA_Core/PredictionCorrection_L3.v`)
- فایل FGEMA: [`rtl/PredictionCorrection_L3.v`](../rtl/PredictionCorrection_L3.v)
- ۱ تغییر دارد، و آن هم فقط توضیحِ سرِ فایل است. بقیه‌ی فایل بایت به بایت همان GEMA است.
- `Layer3` دو نسخه از این ماژول دارد: `PredictionCorrection_L3_L` و `PredictionCorrection_L3_H`.
- اول فصل [PredictionCorrection.v](PredictionCorrection.md) را بخوانید. اینجا بیشتر فرق‌ها آمده‌اند.

## ۱. فرق اصلی: داده کجاست؟

در layerهای 0 تا 2 جدول در BRAM روی تراشه است. هر خانه در یک کلاک خوانده می‌شود. پس جست‌وجوی دودویی
می‌تواند هر قدم یک خانه بخواند.

در layer 3 داده در DRAM است. هر خواندن از DRAM زمان زیادی می‌برد (در مدل DRAMِ testbench، `tRCD=11` و
`tCAS=11` کلاک). اگر هر قدمِ جست‌وجو یک بار به DRAM برود، کار خیلی کند می‌شود.

راه GEMA:

1. چند خانه‌ی محدود را **تکی** از DRAM می‌خواند تا پنجره را پیدا کند.
2. کل پنجره را **یک‌جا** (burst) از DRAM به یک BRAM کوچک داخل هسته، به نام `Layer3_Array`، می‌آورد.
3. جست‌وجوی دودویی را در همان BRAM انجام می‌دهد. هر قدم یک کلاک.

مثل کتابخانه‌ای که کتاب‌ها در انبار دور هستند: اول با چند سؤال می‌فهمید کتاب در کدام قفسه است. بعد
کل آن قفسه را یک‌جا به میزتان می‌آورند. بعد روی میز خودتان می‌گردید.

![flow](fig/PredictionCorrection_L3/fig_flow.svg)

قدم 1 (پیدا کردن پنجره) کار ماژول [`MemRangeDetermination_L3`](MemRangeDetermination.md) است. این ماژول
داخل `PredictionCorrection_L3` ساخته شده است.

## ۲. ورودی‌ها و خروجی‌ها

| سیگنال | جهت | کارش |
|---|---|---|
| `Start` | ورودی | شروع اصلاح. |
| `InputData`، `Prediction` | ورودی | چیزی که دنبالش هستیم، و حدسِ layer 3. |
| `Range1`، `Range2`، `Range3`، `NRange3Sub`، `N` | ورودی | فاصله‌ها برای پیدا کردن پنجره (فصل MemRangeDetermination). |
| `MemSingleWordReadEn`، `MemSingleWordAddress` | خروجی | خواندن یک خانه از DRAM. |
| `DataReady`، `MemData` | ورودی | جوابِ یک خواندن تکی. |
| `MemBurstReadEn`، `Low_Bound`، `High_Bound` | خروجی | خواندن کل پنجره از DRAM. |
| `ArrayReady` | ورودی | «پنجره در `Layer3_Array` نوشته شد». |
| `ArrayReadEn`، `ArrayAddress1`، `ArrayData1` | خروجی/ورودی | خواندن یک خانه از `Layer3_Array`. |
| `CorrectedPrediction`، `CorrectedArrayData` | خروجی | جواب و مقدار آن. |
| `CorrectPrediction` | خروجی | «حدس از اول درست بود». |
| `Corrected`، `RangeViolation` | خروجی | پالس پایان، یا پالس «بیرون از جدول». |
| `Init` | ورودی | port است ولی استفاده نمی‌شود. `Layer3` آن را وصل نکرده است. |

پارامترها: `ADW = 66`، `DW = 42`، `AIW = 8`، `MIW = 24`. `DW` در این فایل استفاده نمی‌شود.
اینجا `AIW` پهنای شماره‌ی خانه **داخل پنجره** است و `MIW` پهنای شماره‌ی خانه در کل DRAM.

درخواست‌های DRAM به `MemoryController` در `LISA_Datapath` می‌روند. در FGEMA این درخواست‌ها از
`MC_PortPool` در `MC_Top` می‌گذرند، که DRAM را بین هسته‌ها تقسیم می‌کند.

</div>

<details>
<summary dir="rtl">کد portها (خط 31 تا 59 در PredictionCorrection_L3.v)</summary>

```verilog
module PredictionCorrection_L3 #(parameter ADW = 66, parameter DW = 42, parameter AIW = 8, parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                Start,
	 input                ArrayReady,
	 input                DataReady,
	 input      [MIW-1:0] Range1,
	 input      [MIW-1:0] Range2,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
	 input      [ADW-1:0] InputData,
	 input      [MIW-1:0] Prediction,
	 input      [ADW-1:0] MemData,
	 input      [ADW-1:0] ArrayData1,
	 output reg           ArrayReadEn,
	 output     [AIW-1:0] ArrayAddress1,
	 output               CorrectPrediction,
	 output reg           MemBurstReadEn,
	 output               MemSingleWordReadEn,
	 output     [MIW-1:0] MemSingleWordAddress,
	 output     [MIW-1:0] Low_Bound,
	 output     [MIW-1:0] High_Bound,
	 output reg [MIW-1:0] CorrectedPrediction,
	 output reg [ADW-1:0] CorrectedArrayData,
	 output reg           RangeViolation,
	 output reg           Corrected
    );
```

</details>

<div dir="rtl">

## ۳. state machine قدم به قدم

این state machine سه بیت دارد و از `PredictionCorrection` ساده‌تر است، چون کار پنجره به
`MemRangeDetermination_L3` سپرده شده است.

![fsm](fig/PredictionCorrection_L3/fig_fsm.svg)

1. **`000` (بیکار):** منتظر `Start`. اگر `Prediction > N` باشد، `RangeViolation`. وگرنه به
   `MemRangeDetermination_L3` می‌گوید شروع کن (`EnableRL`).
2. **`001` (صبر برای پنجره):** سه حالت دارد:
   - `CorrectPr`: حدس از اول درست بود. مستقیم جواب را می‌گذارد و به `111` می‌رود. خواندن burst لازم نیست.
   - `RangeVio`: پنجره بیرون از جدول است. `RangeViolation` و برگشت به `000`.
   - `RangeReady`: پنجره آماده است. خواندن burst را شروع می‌کند (`MemBurstReadEn`) و سر و ته و وسط
     پنجره را در `StartReg`، `EndReg` و `MiddleReg` می‌گذارد.
3. **`010` (صبر برای burst):** تا `ArrayReady` بیاید صبر می‌کند. بعد اولین قدم جست‌وجو را برمی‌دارد.
   در این قدم از `InitialMiddleData` استفاده می‌کند، یعنی خانه‌ای که مقدارش از قبل معلوم است.
4. **`011`:** خانه‌ی وسطِ تازه را از `Layer3_Array` می‌خواهد (`ArrayReadEn`).
5. **`100`:** مقدار آن را در `ArrayDataReg` می‌گذارد.
6. **`101`:** اگر `StopSearch` (مقدار پیدا شد یا پنجره یک خانه شد)، جواب را می‌گذارد (`LoadOut`). وگرنه یک
   قدم دیگر جست‌وجو و برگشت به `011`.
7. **`111`:** `Corrected` یک کلاک `1` می‌شود. برگشت به `000`.

نکته: در کد، انتقال `001` به `010` به شکل `3'b10` نوشته شده است. این همان `3'b010` است.

</div>

<details>
<summary dir="rtl">کد کامل state machine (خط 222 تا 303 در PredictionCorrection_L3.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin
if(Reset)
	P_State <= {3{1'b0}};
else
	P_State <= N_State;
end

always @ (P_State, Start, ArrayReady, RangeReady, StopSearch, CorrectPr, RangeVio, P_RangeVio) begin

	{ArrayReadEn,Search,RangeSel,LoadRange,EnableRL,LoadOut,ArrayDataSel,MemBurstReadEn,Corrected,RangeViolation,LoadArrayData} <= {11{1'b0}};
	
	case(P_State)
		3'b000: begin
			if(Start) begin
				if(P_RangeVio) begin
					RangeViolation <= 1'b1;
					N_State        <= 3'b000;
				end
				else begin
					N_State  <= 3'b001;
					EnableRL <= 1'b1;
				end
			end
			else
				N_State <= 3'b000;
		end
		3'b001: begin
			if(CorrectPr) begin
				LoadOut <= 1'b1;
				N_State <= 3'b111;
			end
			else if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 3'b000;
			end
			else if(RangeReady) begin
				MemBurstReadEn <= 1'b1;
				LoadRange      <= 1'b1;
				N_State        <= 3'b10;
			end
			else
				N_State <= 3'b001;
		end
		3'b010: begin
			if(ArrayReady) begin
				Search       <= 1'b1;
				ArrayDataSel <= 1'b1;
				N_State      <= 3'b011;
			end
			else
				N_State <= 3'b010;
		end
		3'b011: begin
			RangeSel    <= 1'b1;
			LoadRange   <= 1'b1;
			ArrayReadEn <= 1'b1;
			N_State     <= 3'b100;
		end
		3'b100: begin
			LoadArrayData <= 1'b1;
			N_State       <= 3'b101;
		end
		3'b101: begin
			if(StopSearch) begin
				LoadOut <= 1'b1;
				N_State <= 3'b111;
			end
			else begin
				Search      <= 1'b1;
				N_State     <= 3'b011;
			end
		end
		3'b111: begin
			Corrected <= 1'b1;
			N_State   <= 3'b000;
		end
		default: begin
			N_State <= 3'b000;
		end
	endcase

end
```

</details>

<div dir="rtl">

## ۴. جواب نهایی چطور ساخته می‌شود؟

جست‌وجو داخل پنجره است. پس شماره‌ای که پیدا می‌شود **نسبت به سرِ پنجره** است، نه نسبت به کل DRAM.
برای همین `RangeOffset` (شماره‌ی اولین خانه‌ی پنجره در DRAM) دوباره به آن اضافه می‌شود:

- اگر حدس از اول درست بود: `Prediction`.
- اگر مقدار پیدا شد (`OutSel = EqualData`): `MiddleReg + RangeOffset`.
- وگرنه: `StartReg + RangeOffset`.

مثال (عددها فرضی‌اند): پنجره از خانه‌ی 960 تا 1000 است، پس `RangeOffset = 960`. جست‌وجو داخل پنجره به
خانه‌ی 25 می‌رسد. جواب: `25 + 960 = 985`.

</div>

<details>
<summary dir="rtl">کد مسیرها (خط 150 تا 159 و 217 تا 220 در PredictionCorrection_L3.v)</summary>

```verilog
assign ArrayAddress1     = NextMiddle;
assign StartIn           = RangeSel     ? NextStart         : InitialStart;
assign EndIn             = RangeSel     ? NextEnd           : InitialEnd;
assign MiddleIn          = RangeSel     ? NextMiddle        : PredictedPos;
assign MiddleData        = ArrayDataSel ? InitialMiddleData : ArrayDataReg;
assign OutPrediction     = CorrectPr    ? Prediction        : ((OutSel ? {{(MIW-AIW){1'b0}},MiddleReg} : {{(MIW-AIW){1'b0}},StartReg}) + RangeOffset);
//assign CorrectedData     = CorrectPr    ? PredictedData[ADW-1:MIW] : ArrayData1[ADW-1:MIW];
assign CorrectedData     = CorrectPr    ? PredictedData     : ArrayDataReg;
assign CorrectPrediction = CorrectPr;
assign P_RangeVio        = (Prediction > N) ? 1'b1 : 1'b0;
```

```verilog
assign EqualData  = (&(ArrayDataReg~^InputData)) ? 1'b1 : 1'b0;
assign EqualRange = (&(StartReg~^EndReg));
assign StopSearch = EqualData | EqualRange;
assign OutSel     = EqualData;
```

</details>

<div dir="rtl">

## ۵. چرا `ip_end` ندارد؟

`PredictionCorrection` در FGEMA یک `ip_end` گرفت تا layerهای مشترک (0 تا 2) آزاد شوند. اما
`PredictionCorrection_L3` هیچ تغییری ندارد. دلیلش در `MC_Top` است: فقط layerهای 0 تا 2 بین هسته‌ها با
نوبت (`MC_LayerArbiter`) تقسیم می‌شوند. `Layer3_Array` داخل خود هسته است و مال خودش است. DRAM هم نوبتش را
در سطح هر درخواست می‌دهد (`MC_PortPool`)، نه در سطح layer. پس این فایل لازم نبود عوض شود.

## ۶. تغییرها یکی‌یکی

### تغییر 1: سرِ فایل

فقط comment است. می‌گوید کد زیر این توضیح همان GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در PredictionCorrection_L3.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// PredictionCorrection_L3.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own PredictionCorrection_L3.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

## ۷. بررسی

فایل `GEMA_Core/PredictionCorrection_L3.v` را بعد از حذف CR (پایان خط ویندوز) با `rtl/PredictionCorrection_L3.v`
مقایسه کردیم (`diff`). تنها فرق، همان ۹ خطِ تغییر 1 در اول فایل است. پس منطق این ماژول در FGEMA
بایت به بایت همان GEMA است.

</div>
