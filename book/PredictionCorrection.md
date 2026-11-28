<div dir="rtl">

# `PredictionCorrection.v`: واحد اصلاح حدس

**در یک جمله:** `PredictionCorrection` حدسِ یک layer را بررسی می‌کند و اگر غلط بود، با یک جست‌وجوی دودویی
(binary search) در یک پنجره‌ی کوچک دور حدس، جای درست را پیدا می‌کند.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/PredictionCorrection.v` (نسخه‌ی اصلی در `GEMA_Core/PredictionCorrection.v`)
- فایل FGEMA: [`rtl/PredictionCorrection.v`](../rtl/PredictionCorrection.v)
- ۴ تغییر دارد. تغییر 1 فقط توضیحِ سرِ فایل است. سه تغییر دیگر یک خروجی تازه به نام `ip_end` می‌سازند.
- این ماژول در `Layer0`، `Layer1` و `Layer2` به کار می‌رود؛ در هر کدام دو بار: یکی برای مسیر L و یکی برای مسیر H.
- اول فصل [LISA.v](LISA.md) (بخش ۱ تا ۳) را بخوانید. اصطلاح‌های layer، L و H، و handshake آنجا توضیح داده شده‌اند.

## ۱. این ماژول چه کار می‌کند؟

هر layer یک حدس می‌زند: `Prediction = M·x + B`. این حدس یک **شماره‌ی خانه** در یک جدولِ مرتب است.
حدس معمولاً نزدیک است، ولی همیشه دقیق نیست.

مثل پیدا کردن یک اسم در دفترچه‌ی تلفن:

1. حدس می‌زنید اسم در صفحه‌ی 100 است و همان صفحه را باز می‌کنید.
2. اگر اسم همان‌جا بود، تمام.
3. اگر نبود، می‌دانید اسم «کمی جلوتر» یا «کمی عقب‌تر» است. فقط چند صفحه‌ی اطراف را نگاه می‌کنید.
4. در آن چند صفحه، از وسط نصف می‌کنید، باز نصف می‌کنید، تا به صفحه‌ی درست برسید.

`PredictionCorrection` دقیقاً همین چهار قدم را در سخت‌افزار انجام می‌دهد.

![steps](fig/PredictionCorrection/fig_steps.svg)

چه کسی چه کار می‌کند:

- خواندن جدول: خود این ماژول، از طریق `ArrayAddress` و `ArrayData`. جدول در FGEMA داخل `MC_Top` است
  و بین هسته‌ها مشترک است.
- ساختن پنجره: ماژول [`MemRangeDetrmination`](MemRangeDetermination.md).
- یک قدمِ جست‌وجوی دودویی: ماژول `RightMost`.
- بقیه (ترتیب کارها): یک state machine در همین فایل.

### مثال کوچک

فرض کنید `Prediction = 100` و اندازه‌ی پنجره `Range3 = 8` باشد (این عددها فقط برای مثال‌اند).

1. ماژول خانه‌ی 100 را می‌خواند.
2. مقدار آن با `InputData` برابر نیست، و `InputData` از آن کوچک‌تر است.
3. پس جواب بین خانه‌ی 92 و 100 است. این پنجره را `MemRangeDetrmination` می‌سازد.
4. جست‌وجوی دودویی در خانه‌های 92 تا 100 جواب را پیدا می‌کند، مثلاً 97.
5. ماژول `CorrectedPrediction = 97` را بیرون می‌دهد و `Corrected` را یک کلاک `1` می‌کند.

## ۲. ورودی‌ها و خروجی‌ها

| سیگنال | جهت | کارش |
|---|---|---|
| `Start` | ورودی | شروع اصلاح. از state machineِ layer می‌آید. |
| `InputData` | ورودی | چیزی که دنبالش هستیم. |
| `Prediction` | ورودی | حدسِ layer (شماره‌ی خانه). |
| `Range3`، `NRange3Sub`، `N` | ورودی | اندازه‌ی پنجره، `N - Range3`، و شماره‌ی آخرین خانه. |
| `ArrayData` | ورودی | مقداری که از جدول خوانده شد. |
| `MemReadEn`، `ArrayAddress` | خروجی | درخواست خواندن یک خانه از جدول. |
| `ReadNext_MB`، `NextMB_Index` | خروجی | درخواست `M` و `B` برای layer بعدی. |
| `CorrectedPrediction` | خروجی | جواب درست (شماره‌ی خانه). |
| `CorrectedArrayData_Out` | خروجی | مقدار جدول در خانه‌ی جواب. |
| `Corrected` | خروجی | پالس یک‌کلاکی: «تمام شد». |
| `RangeViolation` | خروجی | پالس: «پنجره از جدول بیرون زد». |
| `ip_end` | خروجی | **تازه در FGEMA.** پالس یک‌کلاکی همراه با `Corrected`. |
| `LOrH`، `HighFeedBack`، `HighIndex` | ورودی | هماهنگی مسیر L با مسیر H (بخش ۵). |
| `Init`، `HLDataSel`، `ZeroInvalidNTs` | ورودی | port هستند، ولی state machine از آن‌ها استفاده نمی‌کند. `Init` در layerها وصل نشده است. |

پارامترها: `ADW = 66` (پهنای هر خانه‌ی جدول)، `AIW = 17` (پهنای شماره‌ی خانه)، `MIW = 24`.
layerها هنگام ساختن ماژول، `AIW` و `MIW` خودشان را می‌دهند.

</div>

<details>
<summary dir="rtl">کد portها (خط 30 تا 59 در PredictionCorrection.v)</summary>

```verilog
module PredictionCorrection #(parameter ADW = 66, parameter AIW = 17, parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                Start,
	 input                HLDataSel,
	 input                ZeroInvalidNTs,
	 input                LOrH,
	 input                HighFeedBack,
	 input      [AIW-1:0] Range3,
	 input      [AIW-1:0] NRange3Sub,
	 input      [AIW-1:0] N,
	 input      [MIW-1:0] N_L3,
	 input      [ADW-1:0] InputData,
	 input      [AIW-1:0] Prediction,
	 input      [AIW-1:0] HighIndex,
	 input      [ADW-1:0] CorrectedArrayData_In,
	 input      [ADW-1:0] ArrayData,
	 output               MemReadEn,
	 output     [AIW-1:0] ArrayAddress,
	 output     [AIW-1:0] NextMB_Index,
	 output reg           ReadNext_MB,
	 output reg [AIW-1:0] CorrectedPrediction,
	 output reg [ADW-1:0] CorrectedArrayData_Out,
	 output reg           RangeViolation,
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	 output reg ip_end,
//===== MCGEMA CHANGE #2 END =====
	 output reg           Corrected
    );
```

</details>

<div dir="rtl">

## ۳. state machine قدم به قدم

state machine چهار بیت دارد (`P_State`). هر کلاک یک state جلو می‌رود، مگر اینکه منتظر چیزی باشد.

![fsm](fig/PredictionCorrection/fig_fsm.svg)

1. **`0000` (بیکار):** منتظر `Start` است. اگر `Prediction > N` باشد، حدس از جدول بیرون است:
   `RangeViolation` می‌دهد و همان‌جا می‌ماند. وگرنه خانه‌ی `Prediction` را می‌خواند (`ReadPrediction`).
2. **`0001`:** مقدار خوانده‌شده را در `PredictedData` و `ArrayDataReg` نگه می‌دارد.
3. **`0010` (آیا حدس درست بود؟):** اگر `PredictedData` دقیقاً برابر `InputData` باشد (`CorrectPrediction`)،
   مستقیم به `1010` می‌رود. وگرنه جهت را در `SPReg` نگه می‌دارد و از `MemRangeDetrmination` پنجره می‌خواهد
   (`DetermineRange`).
4. **`0011` (صبر برای پنجره):** تا `RangeReady` بیاید صبر می‌کند. اگر پنجره بیرون از جدول باشد
   (`RangeVio`)، `RangeViolation` می‌دهد و به `0000` برمی‌گردد. وگرنه سر و تهِ پنجره را در `StartReg`،
   `EndReg` و `MiddleReg` می‌گذارد.
5. **`0101`، `0111`، `1000`، `0110` (جست‌وجو):** هر دور:
   - `RightMost` با مقایسه‌ی خانه‌ی وسط، نیمه‌ی درست را انتخاب می‌کند (`Search`).
   - خانه‌ی وسطِ تازه خوانده می‌شود (`0111`) و مقدارش در `ArrayDataReg` می‌نشیند (`1000`).
   - در `0110` دوباره بررسی می‌شود.
   - دور اول (`0101`) از `PredictedData` استفاده می‌کند، چون مقدار خانه‌ی حدس را از قبل دارد.
6. **شرط توقف (`StopSearch`):** یا مقدار پیدا شد (`EqualData`)، یا پنجره به یک خانه رسید (`EqualRange`).
   در این حالت خانه‌ی بعدی (`OutPrediction + 1`) هم خوانده می‌شود و به `1001` می‌رود.
7. **`1001`:** جواب را در خروجی‌ها می‌گذارد (`LoadOut`) و `M` و `B` layer بعدی را می‌خواهد (`ReadNext_MB`).
8. **`1010` (تمام):** `Corrected` یک کلاک `1` می‌شود. در FGEMA، `ip_end` هم در همین کلاک `1` می‌شود.
   بعد به `0000` برمی‌گردد.

نکته: هر خروجی کنترلی در اول هر کلاک `0` می‌شود و فقط در state خودش `1` است. پس همه‌ی آن‌ها strobe
یک‌کلاکی هستند.

</div>

<details>
<summary dir="rtl">کد کامل state machine (خط 280 تا 415 در PredictionCorrection.v)</summary>

```verilog

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= 4'b0000;
else
	P_State <= N_State;

end


always @ (P_State, Start, StopSearch, CorrectPrediction, RangeVio, P_RangeVio, HighReady, RangeReady) begin

	{ReadPrediction,ReadData,LoadPD,Search,LoadRange,RangeSel,ArrayDataSel,AddressSel,LoadOut,ReadNext_MB,Corrected,RangeViolation,SelNextArrayData,LoadCD,DetermineRange,LoadArrayData,LoadSP} <= {17{1'b0}};
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	ip_end <= 1'b0;
//===== MCGEMA CHANGE #3 END =====
	
	case(P_State)
	
	4'b0000: begin
		if(Start) begin
			if(P_RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				ReadPrediction <= 1'b1;
				N_State        <= 4'b0001;
			end
		end
		else
			N_State <= 4'b0000;
	end
	
	4'b0001: begin
		LoadPD        <= 1'b1;
		LoadArrayData <= 1'b1;
		N_State       <= 4'b0010;
	end
	
	4'b0010: begin
		if(CorrectPrediction) begin
			LoadOut     <= 1'b1;
			LoadCD      <= 1'b1;
			ReadNext_MB <= 1'b1;
			N_State     <= 4'b1010;
		end
		else begin
			LoadSP         <= 1'b1;
			DetermineRange <= 1'b1;
			N_State        <= 4'b0011;
		end
	end
	4'b0011: begin
		if(RangeReady) begin
			if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				LoadRange <= 1'b1;
				N_State   <= 4'b0101;
			end
		end
		else begin
			N_State <= 4'b0011;
		end
	end
	
	4'b0101: begin
		if(StopSearch) begin
			if(HighReady) begin
				SelNextArrayData <= 1'b1;
				LoadCD           <= 1'b1;
				ReadData         <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b0101;
		end
		else begin
			Search       <= 1'b1;
			ArrayDataSel <= 1'b1;
			N_State      <= 4'b0111;
		end
	end
	
	4'b0110: begin
		if(StopSearch) begin
			if(HighReady) begin
				SelNextArrayData <= 1'b1;
				LoadCD           <= 1'b1;
				ReadData         <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b0110;
		end
		else begin
			Search  <= 1'b1;
			N_State <= 4'b0111;
		end
	end
	4'b0111: begin
		AddressSel <= 1'b1;
		RangeSel   <= 1'b1;
		LoadRange  <= 1'b1;
		ReadData   <= 1'b1;
		N_State    <= 4'b1000;
	end
	4'b1000: begin
		LoadArrayData <= 1'b1;
		N_State       <= 4'b0110;
	end
	4'b1001: begin
		LoadOut     <= 1'b1;
		ReadNext_MB <= 1'b1;
		N_State     <= 4'b1010;
	end
	4'b1010: begin
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
		ip_end <= 1'b1;
//===== MCGEMA CHANGE #4 END =====
		Corrected <= 1'b1;
		N_State   <= 4'b0000;
	end
	
	default: begin
		N_State <= 4'b0000;
	end
	
	endcase


end
```

</details>

<div dir="rtl">

## ۴. جواب دقیقاً کدام خانه است؟

`OutPrediction` شماره‌ی خانه‌ای است که جست‌وجو به آن رسید:

- اگر حدس از اول درست بود: خودِ `Prediction`.
- وگرنه، اگر مقدار پیدا شد (`OutSel`): خانه‌ی وسط (`MiddleReg`).
- وگرنه: سرِ پنجره (`StartReg`).

`CorrPrediction` جواب نهایی است. برای مسیر L یک حالت خاص دارد: اگر چند شرط با هم درست باشند، جواب یک
خانه جلو می‌رود (`OutPrediction + 1`). این شرط‌ها بخش بالای خانه (بیت‌های `[ADW-1:MIW]`) و بخش پایین
آن (بیت‌های `[MIW-1:0]`) را جدا مقایسه می‌کنند، و جواب مسیر H (`HighIndex`) را هم نگاه می‌کنند.
`NextMB_Index` همین `CorrPrediction` است، یعنی `M` و `B` layer بعدی از همان خانه‌ی جواب خوانده می‌شوند.

</div>

<details>
<summary dir="rtl">کد مسیرها و مقایسه‌ها (خط 247 تا 278 در PredictionCorrection.v)</summary>

```verilog
assign StartIn       = RangeSel ? NextStart : InitialStart;
assign EndIn         = RangeSel ? NextEnd : InitialEnd;
assign MiddleIn      = RangeSel ? NextMiddle : Prediction;
assign MiddleData    = ArrayDataSel ? PredictedData : ArrayDataReg;
assign ArrayAddress  = SelNextArrayData  ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : (AddressSel ? NextMiddle : Prediction);
assign OutPrediction = CorrectPrediction ? Prediction : (OutSel ? MiddleReg : StartReg);


assign SP                 = (InputData<PredictedData) ? 1'b1 : 1'b0;
assign MemReadEn          = ReadData | ReadPrediction;
assign EqualData          = (&(ArrayDataReg~^InputData)) ? 1'b1 : 1'b0;
assign EqualRange         = (&(StartReg~^EndReg));
assign StopSearch         = EqualData | EqualRange;
assign CorrectPrediction  = (&(PredictedData~^InputData));
assign CorrectedData      = CorrectPrediction ? PredictedData : ArrayDataReg;
assign OutSel             = (&(CorrectedDataReg~^InputData)) ? 1'b1 : 1'b0;

assign P_RangeVio         = (Prediction > N) ? 1'b1 : 1'b0;
//assign NextMB_Index       = OutPrediction;

assign EqualCorrectedData = &(InputData[ADW-1:MIW]~^CorrectedDataReg[ADW-1:MIW]) ? 1'b1 : 1'b0;
assign UnEqualRange       = &(InputData[MIW-1:0]~^CorrectedDataReg[MIW-1:0])     ? 1'b0 : 1'b1;
assign Col2NBar           = (CorrectedDataReg[MIW-1:0]==N_L3)                    ? 1'b0 : 1'b1;
assign Col2ZeroBar        = (CorrectedDataReg[MIW-1:0]=={MIW{1'b0}})             ? 1'b0 : 1'b1;
assign LowHighInequality  = ~(&(OutPrediction~^HighIndex));
//assign EqualInHighData    = &(CorrectedArrayData_In[ADW-1:MIW]~^InputData[ADW-1:MIW]);                   // (LOrH&ZeroInvalidNTs&HLDataSel&(~EqualCorrectedData)&EqualInHighData&LowHighInequality)
//assign EqualInNext        = &(InputData[ADW-1:MIW]~^ArrayData[ADW-1:MIW]);
//assign OneNTDifference    = &(CorrectedDataReg[ADW-1:MIW+2]~^ArrayData[ADW-1:MIW+2]);

//assign CorrPrediction     = CorrectPrediction ? OutPrediction : (((LOrH&EqualCorrectedData&UnEqualRange&Col2NBar&Col2ZeroBar&LowHighInequality)|(LOrH&HLDataSel&EqualInNext&(~EqualCorrectedData)&OneNTDifference)) ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : OutPrediction);
assign CorrPrediction     = CorrectPrediction ? OutPrediction : (((LOrH&EqualCorrectedData&UnEqualRange&Col2NBar&Col2ZeroBar&LowHighInequality)) ? (OutPrediction + {{(AIW-1){1'b0}},{1'b1}}) : OutPrediction);
assign NextMB_Index       = CorrPrediction;
```

</details>

<div dir="rtl">

## ۵. هماهنگی مسیر L با مسیر H

هر layer دو نسخه از این ماژول دارد. در `Layer0`، `Layer1` و `Layer2` به یک شکل:

- مسیر L با `LOrH = 1` ساخته می‌شود. پس در شروع `HighReady = 0` است.
- مسیر H با `LOrH = 0` ساخته می‌شود. پس در شروع `HighReady = 1` است.
- `HighFeedBack` مسیر L به «مسیر H تمام شد یا `RangeViolation` داد» وصل است.

نتیجه: مسیر L جست‌وجویش را تا آخر می‌رود، ولی در `0101` یا `0110` صبر می‌کند تا مسیر H تمام شود. دلیلش
این است که قانون `+1` در بخش ۴ به جواب مسیر H (`HighIndex`) نیاز دارد.

</div>

<details>
<summary dir="rtl">کد <code>HighReady</code> (خط 236 تا 245 در PredictionCorrection.v)</summary>

```verilog
always @(posedge Reset, posedge Start, posedge HighFeedBack) begin
if(Reset)
	HighReady <= 1'b0;
else if(Start)
	HighReady <= ~LOrH;
else if(HighFeedBack)
	HighReady <= 1'b1;
else
	HighReady <= HighReady;
end
```

</details>

<div dir="rtl">

## ۶. FGEMA چه چیزی را عوض کرده؟

فقط یک چیز: خروجی تازه‌ی **`ip_end`**. منطق جست‌وجو دست نخورده است.

چرا لازم است؟ در FGEMA جدول هر layer (مثلاً `Layer1_DataStructure`) یک بار در `MC_Top` ساخته شده و
چند هسته از آن استفاده می‌کنند. هر بار فقط یک هسته اجازه دارد. پس `MC_Top` باید بداند یک هسته **کی**
کارش با جدول تمام شد تا نوبت را به هسته‌ی بعدی بدهد.

مثل یک اتاق مطالعه با یک کتاب مرجع: کسی که کارش تمام شد باید بگوید «تمام شد»، تا نفر بعدی وارد شود.
`ip_end` همین جمله است.

![ipend](fig/PredictionCorrection/fig_ipend.svg)

مسیر خبر در `MC_Top`:

1. هر دو مسیر L و H یک `ip_end` می‌فرستند، ولی معمولاً در دو کلاک مختلف.
2. `MC_LaneJoin` صبر می‌کند تا هر دو برسند، بعد یک پالس `Both` می‌دهد.
3. `MC_LayerArbiter` با این پالس layer را آزاد می‌کند (`Release`) و هسته‌ی بعدی می‌تواند وارد شود.

اگر یک مسیر با `RangeViolation` بیرون برود، `ip_end` نمی‌فرستد (چون به state `1010` نمی‌رسد). کامنت
`MC_Top` می‌گوید در این حالت `Finish` هسته، layer را آزاد می‌کند.

</div>

<details>
<summary dir="rtl">کد اتصال در MC_Top (خط 655 تا 681 در MC_Top.v)</summary>

```verilog
// Layers 0..2 are shared. Both lanes must end a layer before it is free; they end
// on different clocks, so the pair is joined before the arbiter sees a release.
// WORK-RELFIN-01: a core's Finish also releases any layer it still holds (a lane
// that leaves a layer through a range violation sends no ip_end); the arbiter
// ignores a release from a core that holds nothing.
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

## ۷. تغییرها یکی‌یکی

### تغییر 1: سرِ فایل

فقط comment است. می‌گوید بیرون از علامت‌ها همه‌چیز همان فایل GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در PredictionCorrection.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// PredictionCorrection.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own PredictionCorrection.v
// (MCGEMMA repo, hardware/rtl, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#4 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

### تغییر 2: port تازه‌ی `ip_end`

یک خروجی از نوع `reg` اضافه شده است. `Layer0`، `Layer1` و `Layer2` آن را به `ip_end_L_Lx` و
`ip_end_H_Lx` وصل می‌کنند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 55 تا 57 در PredictionCorrection.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	 output reg ip_end,
//===== MCGEMA CHANGE #2 END =====
```

</details>

<div dir="rtl">

### تغییر 3: `ip_end` در حالت عادی `0` است

در اول always blockِ state machine، همه‌ی خروجی‌های کنترلی `0` می‌شوند. `ip_end` هم به این فهرست
اضافه شده است. بدون این خط، `ip_end` بعد از اولین بار همیشه `1` می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 294 تا 296 در PredictionCorrection.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	ip_end <= 1'b0;
//===== MCGEMA CHANGE #3 END =====
```

</details>

<div dir="rtl">

### تغییر 4: `ip_end` در state `1010`

در همان state که `Corrected` داده می‌شود، `ip_end` هم `1` می‌شود. پس `ip_end` دقیقاً هم‌زمان با `Corrected`
است و فقط یک کلاک طول می‌کشد.

</div>

```verilog
4'b1010: begin
  ip_end    <= 1'b1;   // FGEMA
  Corrected <= 1'b1;   // GEMA
  N_State   <= 4'b0000;
end
```

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 401 تا 403 در PredictionCorrection.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (1 line(s)) — ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
		ip_end <= 1'b1;
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

## ۸. بررسی

اگر سه خطِ تازه و علامت‌ها را پاک کنید، باقی فایل خط به خط همان `GEMA_Core/PredictionCorrection.v`
است (بعد از تبدیل پایان خط CRLF به LF). این را با `diff` بررسی کردیم: تنها فرق‌ها همین ۴ تغییر هستند.

</div>
