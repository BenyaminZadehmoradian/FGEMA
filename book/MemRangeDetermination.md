<div dir="rtl">

# `MemRangeDetrmination.v` و `MemRangeDetermination_L3.v`: ساختن پنجره‌ی جست‌وجو

**در یک جمله:** وقتی حدسِ یک layer دقیق نیست، این دو ماژول یک **پنجره**ی کوچک دور حدس می‌سازند، یعنی
اولین و آخرین خانه‌ای که جواب حتماً بین آن‌هاست؛ اولی برای layerهای 0 تا 2، دومی برای layer 3.

- فایل‌های اصلی GEMA: `hardware/ise-projects/gema-singlecore/MemRangeDetrmination.v` و
  `hardware/ise-projects/gema-singlecore/MemRangeDetermination_L3.v` (نسخه‌ی اصلی در `GEMA_Core/`)
- فایل‌های FGEMA: [`rtl/MemRangeDetrmination.v`](../rtl/MemRangeDetrmination.v) و
  [`rtl/MemRangeDetermination_L3.v`](../rtl/MemRangeDetermination_L3.v)
- هر کدام ۱ تغییر دارد، و آن هم فقط توضیحِ سرِ فایل است. بقیه‌ی هر دو فایل بایت به بایت همان GEMA است.
- `MemRangeDetrmination` داخل [`PredictionCorrection`](PredictionCorrection.md) ساخته می‌شود.
  `MemRangeDetermination_L3` داخل [`PredictionCorrection_L3`](PredictionCorrection_L3.md).
- نکته‌ی اسم: در اسم فایل اول یک «e» جا افتاده است (`Detrmination`). این اسم از GEMA آمده و FGEMA آن را
  عوض نکرده است.

## ۱. پنجره یعنی چه؟

جدول مرتب است. حدس `Prediction` نزدیک جواب است، ولی ممکن است چند خانه جلوتر یا عقب‌تر باشد. GEMA یک
فاصله‌ی حداکثر به نام `Range3` دارد: جواب حداکثر `Range3` خانه با حدس فاصله دارد.

پس جواب در `[Prediction - Range3, Prediction + Range3]` است. یک چیز دیگر هم معلوم است: مقدار خانه‌ی حدس
(`PredictedData`). با مقایسه‌ی آن با `InputData` می‌فهمیم جواب **کدام طرف** است:

- اگر `InputData < PredictedData` باشد (`SP = 1`): جواب در نیمه‌ی پایین است، `[Prediction - Range3, Prediction]`.
- وگرنه (`SP = 0`): جواب در نیمه‌ی بالا است، `[Prediction, Prediction + Range3]`.

![window](fig/MemRangeDetermination/fig_window.svg)

### دو لبه‌ی جدول

پنجره نباید از جدول بیرون بزند:

- اگر حدس نزدیک اول جدول باشد (`Prediction <= Range3`، سیگنال `S3`)، سرِ پایین پنجره `0` می‌شود.
- اگر حدس نزدیک آخر جدول باشد (`Prediction > NRange3Sub`، سیگنال `B3`)، سرِ بالای پنجره `N` می‌شود.
  ورودی `NRange3Sub` همان `N - Range3` است (comment داخل کد هم همین را می‌گوید).

## ۲. `MemRangeDetrmination` (layerهای 0 تا 2)

### کارش

یک ورودی `DetermineRange` می‌گیرد، چهار کلاک بعد `RangeReady` می‌دهد، و `Low_Bound` و `High_Bound` را
بیرون می‌دهد. خروجی `RangeViolation` می‌گوید پنجره از `N` بیرون زده است.

### مثال

فرض کنید `N = 1000`، `Range3 = 8` (عددها فرضی‌اند).

1. `Prediction = 100`، و `SP = 1`. پنجره: `[92, 100]`.
2. `Prediction = 100`، و `SP = 0`. پنجره: `[100, 108]`.
3. `Prediction = 5`، و `SP = 1`. چون `5 <= 8`، سرِ پایین `0` می‌شود. پنجره: `[0, 5]`.
4. `Prediction = 995`، و `SP = 0`. چون `995 > 992`، سرِ بالا `N` می‌شود. پنجره: `[995, 1000]`.

### portها و پارامتر

| سیگنال | جهت | کارش |
|---|---|---|
| `DetermineRange` | ورودی | شروع. |
| `SP` | ورودی | طرف جواب: `1` یعنی پایین. |
| `Prediction` | ورودی | حدس. |
| `Range3`، `NRange3Sub`، `N` | ورودی | فاصله‌ی حداکثر، `N - Range3`، آخرین خانه. |
| `Low_Bound`، `High_Bound` | خروجی | سر و تهِ پنجره. |
| `RangeReady` | خروجی | پالس یک‌کلاکی: «پنجره آماده است». |
| `RangeViolation` | خروجی | `1` اگر یک سرِ نیمه‌ی انتخاب‌شده (`L_Bound` یا `H_Bound`) بزرگ‌تر از `N` باشد. |

پارامتر `MIW = 24` پهنای همه‌ی عددهاست. `PredictionCorrection` آن را با `MIW = AIW` می‌سازد، یعنی با
پهنای شماره‌ی خانه در همان layer.

</div>

<details>
<summary dir="rtl">کد portها (خط 30 تا 43 در MemRangeDetrmination.v)</summary>

```verilog
module MemRangeDetrmination #(parameter MIW = 24)
	(input                Clk,
	 input                Reset,
	 input                DetermineRange,
	 input                SP,
	 input      [MIW-1:0] Prediction,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
     output reg [MIW-1:0] Low_Bound,
     output reg [MIW-1:0] High_Bound,
	 output               RangeViolation,
	 output reg           RangeReady
    );
```

</details>

<div dir="rtl">

### محاسبه

همه‌ی منطق در چند `assign` است:

- `S3` و `B3`: آیا حدس نزدیک لبه است؟
- `LB` و `HB`: سر پایین و بالای کل پنجره، با در نظر گرفتن لبه‌ها.
- `L_Bound` و `H_Bound`: نیمه‌ای که `SP` انتخاب می‌کند. یک سرِ آن همیشه خودِ `Prediction` است.

یک حالت عجیب: اگر `S3` و `B3` **هر دو** `1` باشند (پنجره از هر دو طرف جدول بیرون بزند)، کد برای `LB` و `HB`
مقدار `Z` می‌گذارد، نه یک عدد معنی‌دار. این از GEMA آمده و FGEMA به آن دست نزده است.

`S3` و `B3` در فایل تعریف نشده‌اند (`wire` ندارند). Verilog آن‌ها را خودش سیم یک‌بیتی فرض می‌کند، که
همان چیزی است که لازم است.

</div>

<details>
<summary dir="rtl">کد محاسبه (خط 62 تا 75 در MemRangeDetrmination.v)</summary>

```verilog
assign RangeViolation = ((L_Bound>N) | (H_Bound>N)) ? 1'b1 : 1'b0;

//assign Range3 = {{(MIW-ERW){1'b0}},7'b1000100};
//assign NRange3Sub = 24'b100110001001011000111011;     // N - Range3 = 24'b100110001001011000111011
assign S3     = (PredictionReg <= Range3) ? 1'b1 : 1'b0;
assign B3     = (PredictionReg > NRange3Sub) ? 1'b1 : 1'b0;
//assign Low_B  = Prediction - Range3;
//assign High_B = Prediction + Range3;

assign LB  = S3 ? (B3 ? ({MIW{1'bZ}}) : ({{(MIW-1){1'b0}},1'b0})) : (Low_B);
assign HB  = B3 ? (S3 ? ({MIW{1'bZ}}) : N) : (High_B);  // N = 24'b100110001001011001111111

assign L_Bound  = SP ? LBReg         : Prediction;
assign H_Bound  = SP ? Prediction    : HBReg;
```

</details>

<div dir="rtl">

### state machine

پنج state، پشت سر هم، بدون شاخه:

1. **`000`:** منتظر `DetermineRange`. بعد `Prediction` را در `PredictionReg` نگه می‌دارد (`LoadP`).
2. **`001`:** `Low_B = PredictionReg - Range3` و `High_B = PredictionReg + Range3` را حساب می‌کند (`LoadLH`).
3. **`010`:** `LB` و `HB` را (با لبه‌ها) در `LBReg` و `HBReg` می‌گذارد (`LoadLHB`).
4. **`011`:** نیمه‌ی انتخاب‌شده را در `Low_Bound` و `High_Bound` می‌گذارد (`LoadOut`).
5. **`100`:** `RangeReady` را یک کلاک `1` می‌کند. برگشت به `000`.

![fsm](fig/MemRangeDetermination/fig_fsm.svg)

</div>

<details>
<summary dir="rtl">کد state machine (خط 164 تا 198 در MemRangeDetrmination.v)</summary>

```verilog
always @ (P_State, DetermineRange) begin
	
	{RangeReady,LoadLH,LoadOut,LoadP,LoadLHB} <= {5{1'b0}};
	
	case(P_State)
	
	3'b000: begin
		if(DetermineRange) begin
			LoadP  <= 1'b1;
			N_State <= 3'b001;
		end
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadLH  <= 1'b1;
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadLHB <= 1'b1;
		N_State <= 3'b011;
	end
	3'b011: begin
		LoadOut <= 1'b1;
		N_State <= 3'b100;
	end
	3'b100: begin
		RangeReady <= 1'b1;
		N_State    <= 3'b000;
	end
	default:
		N_State <= 3'b000;
	endcase

end
```

</details>

<div dir="rtl">

## ۳. `MemRangeDetermination_L3` (layer 3)

### چرا یک نسخه‌ی جدا؟

در layer 3 داده در DRAM است. دو مشکل پیش می‌آید:

- مقدار خانه‌ی حدس (`PredictedData`) را باید خودِ این ماژول از DRAM بخواند.
- پنجره‌ی کامل (`Range3`) ممکن است بزرگ باشد، و کل آن باید با burst از DRAM آورده شود.

پس این نسخه اول با **دو خواندن آزمایشی** (probe) پنجره را کوچک‌تر می‌کند. برای این کار دو فاصله‌ی کوچک‌تر
هم دارد: `Range1` و `Range2`. منطق کد فرض می‌کند `Range1 < Range2 < Range3`.

### پنجره چطور کوچک می‌شود؟

حالت `SP = 0` (جواب بالای حدس است). دو خانه خوانده می‌شود: `Prediction + Range1` و `Prediction + Range2`.
مقدار این دو خانه `Range1Data` و `Range2Data` است. بعد:

| نتیجه‌ی مقایسه | پنجره |
|---|---|
| `Range1Data >= InputData` (`S1`) و `Range2Data >= InputData` (`S2`) | `[P, P + Range1]` |
| `Range1Data < InputData` (`B1`) و `S2` | `[P + Range1, P + Range2]` |
| بقیه (هر دو کوچک‌تر) | `[P + Range2, P + Range3]` |

حالت `SP = 1` آینه‌ی همین است: خانه‌های `P - Range1` و `P - Range2` خوانده می‌شوند، و پنجره یکی از
`[P - Range1, P]`، `[P - Range2, P - Range1]` یا `[P - Range3, P - Range2]` است.

![probes](fig/MemRangeDetermination/fig_probes.svg)

مثال (عددها فرضی‌اند): `P = 1000`، `Range1 = 4`، `Range2 = 16`، `Range3 = 64`، و `SP = 0`.

1. خانه‌ی 1004 خوانده می‌شود. مقدارش از `InputData` کوچک‌تر است (`B1`).
2. خانه‌ی 1016 خوانده می‌شود. مقدارش از `InputData` بزرگ‌تر است (`S2`).
3. پس پنجره `[1004, 1016]` است: 13 خانه به‌جای 65 خانه‌ی `[1000, 1064]`.

لبه‌ها: اگر حدس نزدیک اول جدول باشد (`S3`)، خواندن‌های آزمایشی همیشه بالای حدس‌اند و برای `SP = 1` پنجره
`[0, P]` است. اگر نزدیک آخر باشد (`B3`)، خواندن‌ها پایین حدس‌اند و برای `SP = 0` پنجره `[P, N]` است.

### خروجی‌های اضافه برای جست‌وجو

این ماژول علاوه بر `Low_Bound` و `High_Bound` چند چیز دیگر هم به `PredictionCorrection_L3` می‌دهد:

- `RangeOffset`: همان `Low_Bound`، یعنی شماره‌ی اولین خانه‌ی پنجره در DRAM.
- `StartIndex = 0` و `EndIndex = High - Low`: سر و ته پنجره، ولی این بار **داخل** `Layer3_Array`.
  `EndIndex` فقط `AIW` بیت پایینِ این تفاضل است.
- `PredictedPos` و `InitialMiddleData`: جست‌وجوی دودویی از کدام خانه شروع کند و مقدارش چیست. همیشه یک لبه‌ی
  پنجره انتخاب می‌شود که مقدارش **از قبل معلوم است** (خانه‌ی حدس یا یکی از دو خانه‌ی آزمایشی). پس برای
  اولین قدم خواندن تازه لازم نیست.
- `CorrectPrediction`: پالس، اگر خانه‌ی حدس دقیقاً همان `InputData` بود.
- `MemSingleWordRead` و `Address`: درخواستِ خواندن تکی از DRAM. `Address` بین خانه‌ی حدس و دو خانه‌ی
  آزمایشی انتخاب می‌شود (`PredictionSel` و `RangeSel`).

پارامترها: `AIW = 8` (شماره‌ی خانه داخل پنجره)، `MIW = 24` (شماره‌ی خانه در DRAM)، `ADW = 66` (پهنای هر خانه).
`Init` یک port است که استفاده نمی‌شود.

</div>

<details>
<summary dir="rtl">کد portها (خط 31 تا 58 در MemRangeDetermination_L3.v)</summary>

```verilog
module MemRangeDetermination_L3 #(parameter AIW = 8, parameter MIW = 24, parameter ADW = 66)
	(input                Clk,
	 input                Reset,
	 input                Init,
	 input                EnableRL,
	 input                DataReady,
     input      [MIW-1:0] Prediction,
	 input      [MIW-1:0] Range1,
	 input      [MIW-1:0] Range2,
	 input      [MIW-1:0] Range3,
	 input      [MIW-1:0] NRange3Sub,
	 input      [MIW-1:0] N,
	 input      [ADW-1:0] InputData,
	 input      [ADW-1:0] MemData,
	 output reg           MemSingleWordRead,
	 output reg           CorrectPrediction,
	 output reg           RangeViolation,
	 output     [MIW-1:0] Address,
     output reg [MIW-1:0] Low_Bound,
     output reg [MIW-1:0] High_Bound,
     output reg [MIW-1:0] RangeOffset,
     output reg [AIW-1:0] StartIndex,
	 output reg [AIW-1:0] EndIndex,
	 output reg [AIW-1:0] PredictedPos,
	 output reg [ADW-1:0] PredictedData,
	 output reg [ADW-1:0] InitialMiddleData,
	 output reg           RangeReady
    );
```

</details>

<details>
<summary dir="rtl">کد محاسبه‌ی پنجره (خط 113 تا 152 در MemRangeDetermination_L3.v)</summary>

```verilog
assign RangeVio  = ((Low_Bound>N) | (High_Bound>N)) ? 1'b1 : 1'b0;
assign RangeVio1 = (AddressReg1 > N) ? 1'b1 : 1'b0;
assign RangeVio2 = (AddressReg2 > N) ? 1'b1 : 1'b0;


assign SP     = (InputData<PredictedData) ? 1'b1 : 1'b0;
assign S3     = (Prediction <= Range3)    ? 1'b1 : 1'b0;
assign B3     = (Prediction > NRange3Sub) ? 1'b1 : 1'b0;

assign MiddleRangeAdd1 = (SP)  ? (LB1) : (HB1);
assign MiddleRangeAdd2 = (SP)  ? (LB2) : (HB2);
assign Address1        = (B3)  ? (LB1) : (S3 ? (HB1) : (MiddleRangeAddReg1));
assign Address2        = (S3)  ? (HB2) : (B3 ? (LB2) : (MiddleRangeAddReg2));

assign Address = PredictionSel ? Prediction : (RangeSel ? AddressReg1 : AddressReg2);

assign LB1 = Prediction - Range1;
assign LB2 = Prediction - Range2;
assign LB  = Prediction - Range3;
assign HB1 = Prediction + Range1;
assign HB2 = Prediction + Range2;
assign HB  = Prediction + Range3;

assign S1 = (Range1Data>=InputData) ? 1'b1 : 1'b0;
assign B1 = (Range1Data<InputData)  ? 1'b1 : 1'b0;
assign S2 = (Range2Data>=InputData) ? 1'b1 : 1'b0;
assign B2 = (Range2Data<InputData)  ? 1'b1 : 1'b0;

assign Low_B      = B3 ? (SP ? ((B1&B2) ? (LB1)        : ((S1&B2)?LB2        :LB        )) : Prediction   ):(S3 ? (SP ? {MIW{1'b0}}  :((S1&S2)?Prediction   :((B1&S2)?HB1       :HB2       ))) : (SP ? ((B1&B2)? LB1       :((S1&B2)?LB2       :LB        )) : ((S1&S2)? Prediction   :((B1&S2)?HB1       :HB2       ))));
assign High_B     = B3 ? (SP ? ((B1&B2) ? (Prediction) : ((S1&B2)?LB1        :LB2       )) : N            ):(S3 ? (SP ? Prediction   :((S1&S2)?HB1          :((B1&S2)?HB2       :HB        ))) : (SP ? ((B1&B2)? Prediction:((S1&B2)?LB1       :LB2       )) : ((S1&S2)? HB1          :((B1&S2)?HB2       :HB        ))));
assign MiddleData = B3 ? (SP ? ((B1&B2) ? (Range1Data) : ((S1&B2)?Range2Data :Range2Data)) : PredictedData):(S3 ? (SP ? PredictedData:((S1&S2)?PredictedData:((B1&S2)?Range1Data:Range2Data))) : (SP ? ((B1&B2)? Range1Data:((S1&B2)?Range2Data:Range2Data)) : ((S1&S2)? PredictedData:((B1&S2)?Range1Data:Range2Data))));
assign MiddleI    = B3 ? (SP ? ((B1&B2) ? (StartReg)     : ((S1&B2)?StartReg     :EndReg      )) : StartReg       ):(S3 ? (SP ? EndReg         :((S1&S2)?StartReg       :((B1&S2)?StartReg    :StartReg    ))) : (SP ? ((B1&B2)? StartReg    :((S1&B2)?StartReg    :EndReg      )) : ((S1&S2)? StartReg       :((B1&S2)?StartReg    :StartReg    ))));

assign CorrectPr         = (&(PredictedData~^InputData));
//assign CorrectPrediction =  CorrectPr;

assign AS           = HighReg - LowReg; // + {{(MIW-1){1'b0}},1'b1};
//assign PP           = Prediction - Low_B;
assign StartI       = {AIW{1'b0}};
assign EndI         = AS[AIW-1:0];
```

</details>

<div dir="rtl">

### state machine

چهار بیت، دوازده state. هر خواندن DRAM دو state دارد: یکی درخواست (`MemSingleWordRead`)، یکی صبر
تا `DataReady`.

1. **`0000`:** منتظر `EnableRL`. خانه‌ی حدس را از DRAM می‌خواهد.
2. **`0001`:** صبر برای `DataReady`. مقدار را در `PredictedData` می‌گذارد (`LoadP`).
3. **`0010`:** اگر حدس دقیق بود (`CorrectPr`)، خواندن‌های آزمایشی را رد می‌کند: پنجره را می‌گذارد (`LoadLH`) و به `1001` می‌رود. وگرنه نشانی‌های آزمایشی را
   حساب می‌کند (`LoadMRA`).
4. **`0011`:** نشانی‌ها را در `AddressReg1` و `AddressReg2` می‌گذارد (`LoadAdd`).
5. **`0100`:** اگر نشانی اول از `N` بزرگ‌تر باشد (`RangeVio1`)، `RangeViolation`. وگرنه خواندن اول را
   می‌خواهد.
6. **`0101`:** صبر. مقدار را در `Range1Data` می‌گذارد. اگر نشانی دوم از `N` بزرگ‌تر باشد (`RangeVio2`)،
   `RangeViolation`.
7. **`0110` و `0111`:** خواندن دوم و صبر. مقدار در `Range2Data`.
8. **`1000`:** پنجره را در `Low_Bound`، `High_Bound` و `RangeOffset` می‌گذارد (`LoadLH`).
9. **`1001`:** `StartIndex` و `EndIndex` را می‌گذارد (`LoadSE`).
10. **`1010`:** `PredictedPos` و `InitialMiddleData` را می‌گذارد (`LoadOut`).
11. **`1011`:** اگر پنجره از `N` بیرون باشد (`RangeVio`)، `RangeViolation`. وگرنه `RangeReady`، و اگر حدس
    دقیق بود، `CorrectPrediction` هم. برگشت به `0000`.

یک جزئیات: چند register (`StartReg`، `EndReg`، `StartIndex`، `EndIndex`، `InitialMiddleData`) در Reset
مقدار `Z` می‌گیرند، نه `0`. این هم از GEMA آمده است. این مقدارها قبل از استفاده با `LoadSE` یا `LoadOut`
پر می‌شوند.

![fsm_l3](fig/MemRangeDetermination/fig_fsm_l3.svg)

</div>

<details>
<summary dir="rtl">کد state machine (خط 355 تا 459 در MemRangeDetermination_L3.v)</summary>

```verilog
always @ (P_State, EnableRL, DataReady, CorrectPr, RangeVio, RangeVio1, RangeVio2) begin

	{MemSingleWordRead,PredictionSel,RangeSel,LoadP,LoadR1,LoadR2,LoadOut,RangeReady,RangeViolation,CorrectPrediction,LoadMRA,LoadAdd,LoadLH,LoadSE} <= {14{1'b0}};
	
	case(P_State)
		4'b0000: begin
			if(EnableRL) begin
				PredictionSel     <= 1'b1;
				MemSingleWordRead <= 1'b1;
				N_State           <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			PredictionSel <= 1'b1;
			if(DataReady) begin
				LoadP   <= 1'b1;
				N_State <= 4'b0010;
			end
			else
				N_State <= 4'b0001;
		end
		4'b0010: begin
			if(CorrectPr) begin
				LoadLH  <= 1'b1;
				N_State <= 4'b1001;
			end
			else begin
				LoadMRA <= 1'b1;
				N_State <= 4'b0011;
			end
		end
		4'b0011: begin
			LoadAdd <= 1'b1;
			N_State <= 4'b0100;
		end
		4'b0100: begin
			if(RangeVio1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				RangeSel          <= 1'b1;
				MemSingleWordRead <= 1'b1;
				N_State           <= 4'b0101;
			end
		end
		4'b0101: begin
			RangeSel <= 1'b1;
			if(DataReady) begin
				LoadR1 <= 1'b1;
				if(RangeVio2) begin
					RangeViolation <= 1'b1;
					N_State        <= 4'b0000;
				end
				else begin
					N_State <= 4'b0110;
				end
			end
			else
				N_State <= 4'b0101;
		end
		4'b0110: begin
			MemSingleWordRead <= 1'b1;
			N_State           <= 4'b0111;
		end
		4'b0111: begin
			if(DataReady) begin
				LoadR2  <= 1'b1;
				N_State <= 4'b1000;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			LoadLH <= 1'b1;
			N_State <= 4'b1001;
		end
		4'b1001: begin
			LoadSE  <= 1'b1;
			N_State <= 4'b1010;
		end
		4'b1010: begin
			LoadOut <= 1'b1;
			N_State <= 4'b1011;
		end
		4'b1011: begin
			if(RangeVio) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else begin
				if(CorrectPr) begin
					CorrectPrediction <= 1'b1;
				end
				RangeReady <= 1'b1;
				N_State    <= 4'b0000;
			end
		end
		default: begin
			N_State <= 4'b0000;
		end
		endcase
end
```

</details>

<div dir="rtl">

## ۴. FGEMA چه چیزی را عوض کرده؟

هیچ چیز در منطق. هر دو فایل فقط یک توضیح در سرِ فایل گرفته‌اند (تغییر 1).

چرا لازم نبود؟ این دو ماژول فقط با سیم‌های ماژولِ بالای خودشان کار دارند. خودشان هیچ memory یا
DRAMی را مستقیم نمی‌خوانند:

- `MemRangeDetrmination` اصلاً memory نمی‌خواند. مقدار `SP` را از `PredictionCorrection` می‌گیرد.
- `MemRangeDetermination_L3` فقط درخواست می‌دهد (`MemSingleWordRead`) و منتظر `DataReady` می‌ماند.
  اگر در FGEMA جواب DRAM دیرتر برسد (چون هسته‌های دیگر هم DRAM را می‌خواهند)، این ماژول فقط بیشتر در
  state صبر می‌ماند. پس بدون تغییر درست کار می‌کند.

همه‌ی تغییرهای لازم برای چند هسته در ماژول‌های بالاتر (مثل `PredictionCorrection` با `ip_end`) و در `MC_Top`
انجام شده است. در اندازه‌گیری با `NC = 4`، read به طول `L = 1024` و 500 read، جواب FGEMA برای هر 500 read
با جواب GEMA برابر بود.

## ۵. تغییرها یکی‌یکی

### `MemRangeDetrmination.v`، تغییر 1: سرِ فایل

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در MemRangeDetrmination.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// MemRangeDetrmination.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own MemRangeDetrmination.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

### `MemRangeDetermination_L3.v`، تغییر 1: سرِ فایل

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در MemRangeDetermination_L3.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// MemRangeDetermination_L3.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own MemRangeDetermination_L3.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

## ۶. بررسی

هر دو فایلِ `GEMA_Core/` را بعد از حذف CR (پایان خط ویندوز) با فایل‌های `rtl/` مقایسه کردیم (`diff`). تنها
فرق در هر کدام، همان ۹ خطِ تغییر 1 در اول فایل است. پس منطق هر دو ماژول بایت به بایت همان GEMA است.

</div>
