<div dir="rtl">

# چهار فایل GEMA که FGEMA عوض نکرده است

**در یک جمله:** `LISA_Controller`، `RightMost`، `PredictionBlock` و `MemoryController` در FGEMA همان کد
GEMA هستند. فقط چند خط توضیح به سرِ هر فایل اضافه شده است.

| فایل | فایل اصلی GEMA | فایل FGEMA | تغییر |
|---|---|---|---|
| `LISA_Controller.v` | `hardware/ise-projects/gema-singlecore/LISA_Controller.v` | [rtl/LISA_Controller.v](../rtl/LISA_Controller.v) | ۱ (فقط سرِ فایل) |
| `RightMost.v` | `hardware/ise-projects/gema-singlecore/RightMost.v` | [rtl/RightMost.v](../rtl/RightMost.v) | ۱ (فقط سرِ فایل) |
| `PredictionBlock.v` | `hardware/ise-projects/gema-singlecore/PredictionBlock.v` | [rtl/PredictionBlock.v](../rtl/PredictionBlock.v) | ۱ (فقط سرِ فایل) |
| `MemoryController.v` | `hardware/ise-projects/gema-singlecore/MemoryController.v` | [rtl/MemoryController.v](../rtl/MemoryController.v) | ۱ (فقط سرِ فایل) |

- یک نسخه از فایل‌های اصلی GEMA در پوشه‌ی `GEMA_Core/` همین repo هست (با پایان خط CRLF).
- اول فصل [LISA.v](LISA.md) را بخوانید. اصطلاح‌هایی مثل layer، مسیر L و H، و prefetching آنجا توضیح داده
  شده‌اند.

## ۱. «عوض نشده» دقیقاً یعنی چه؟

در هر چهار فایل فقط **یک** علامت هست: `MCGEMA CHANGE #1`. این علامت ۷ خط توضیح (comment) است و هیچ کدی
ندارد.

این را خودمان بررسی کردیم:

1. ۹ خط اول (علامت و توضیح) را از فایل FGEMA برداشتیم.
2. از فایل `GEMA_Core/` نویسه‌های CR را پاک کردیم.
3. دو فایل را بایت‌به‌بایت مقایسه کردیم (`cmp`).

نتیجه برای هر چهار فایل: **یکسان**. پس هر فایل FGEMA دقیقاً ۹ خط از فایل GEMA بلندتر است:

| فایل | GEMA | FGEMA |
|---|---|---|
| `LISA_Controller.v` | ۱۶۸ خط | ۱۷۷ خط |
| `RightMost.v` | ۹۶ خط | ۱۰۵ خط |
| `PredictionBlock.v` | ۲۷۹ خط | ۲۸۸ خط |
| `MemoryController.v` | ۷۰۰ خط | ۷۰۹ خط |

سرِ فایل در هر چهار فایل یکی است؛ فقط اسم فایل در خط دوم فرق می‌کند. نمونه‌ی `LISA_Controller.v`:

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در LISA_Controller.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA_Controller.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA_Controller.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

**چرا FGEMA این چهار فایل را عوض نکرد؟** هیچ‌کدام از این چهار ماژول به memoryهای مشترک وصل نیست. هر
هسته نسخه‌ی خودش را دارد و کارش داخل همان هسته تمام می‌شود. پس برای چند هسته‌ای شدن، لازم نبود دست
بخورند.

این شکل نشان می‌دهد هر کدام کجای یک هسته است و هر هسته چند نسخه از آن دارد:

![where](fig/Unchanged/fig_where.svg)

- `LISA_Controller`: ۱ نسخه، داخل `LISA`.
- `MemoryController`: ۱ نسخه، داخل `LISA_Datapath`.
- `PredictionBlock`: ۲ نسخه (مسیر L و H)، داخل `Prediction`.
- `RightMost`: ۸ نسخه. هر `PredictionCorrection` یکی دارد: دو تا در هر کدام از `Layer0`، `Layer1` و
  `Layer2`، و دو تا `PredictionCorrection_L3` در `Layer3`.

## ۲. `LISA_Controller`: رهبر ارکستر layerها

### کارش چیست؟

`LISA_Controller` به چهار layer می‌گوید **کی** شروع کنند. خودش هیچ حسابی نمی‌کند.

مثل مسئول یک صف چهار ایستگاهی: به ایستگاه 0 می‌گوید «شروع کن». صبر می‌کند تا ایستگاه 0 بگوید «تمام شد».
بعد به ایستگاه 1 می‌گوید «شروع کن»، و همین‌طور تا ایستگاه 3.

### ورودی‌ها و خروجی‌ها

- `Start`: «یک تکه از read آماده است، شروع کن.» در `LISA.v` این ورودی به `StartProcess` وصل است که از
  `ReadChunkHandling` می‌آید.
- `Corrected_L0` تا `Corrected_L3`: «layer k جوابش را پیدا کرد.»
- `RangeViolation_L0` تا `RangeViolation_L3`: «layer k نتوانست جواب را در محدوده‌اش پیدا کند.»
- `Start_L0` تا `Start_L3`: به layer k می‌گوید شروع کند.
- `LoadMB_L0` تا `LoadMB_L3`: به layer k می‌گوید `M` و `B` خودش را بردارد.
- `Init`: یک پالس در لحظه‌ی شروع. در `LISA_Datapath` عددهای ثابت layer 0 (مثل `M_L0` و `B_L0`) را در
  registerها می‌گذارد.
- `Corrected` و `RangeViolation`: نتیجه‌ی نهایی، که به `ReadChunkHandling` برمی‌گردد.
- `ArrayReady_L` و `ArrayReady_H`: در فهرست خروجی‌ها هستند، ولی این ماژول هیچ‌وقت مقداری به آن‌ها
  نمی‌دهد. `rtl/LISA.v` هم آن‌ها را به جایی وصل نکرده است.

### state machine

state machine این ماژول ۱۰ state دارد، از `0000` تا `1001`. برای هر layer دو state هست:

- state اول: پالس `Start_Lk` (شروع layer k).
- state دوم: صبر تا `Corrected_Lk`. وقتی آمد، `LoadMB` برای layer بعدی و رفتن به layer بعدی.

![controller](fig/Unchanged/fig_controller.svg)

مثال یک تکه‌ی موفق:

1. state `0000`: `Start = 1` می‌آید. پالس `Init`، و رفتن به `0001`.
2. state `0001`: پالس `LoadMB_L0`.
3. state `0010`: پالس `Start_L0`. layer 0 شروع می‌کند.
4. state `0011`: چند کلاک صبر. بالاخره `Corrected_L0 = 1` می‌شود. پالس `LoadMB_L1`.
5. همین الگو برای layer 1، 2 و 3 تکرار می‌شود.
6. state `1001`: `Corrected_L3 = 1`. پالس `Corrected` و برگشت به `0000`.

اگر در هر کدام از این stateها `RangeViolation_Lk = 1` شود، ماژول پالس `RangeViolation` می‌دهد و فوراً
به `0000` برمی‌گردد. یعنی بقیه‌ی layerها اجرا نمی‌شوند.

همه‌ی خروجی‌ها **پالس یک‌کلاکی** هستند: خط اول بلوک `always` همه را `0` می‌کند و هر state فقط
آن‌هایی را که لازم دارد `1` می‌کند.

</div>

<details>
<summary dir="rtl">کد دقیق state machine (خط 58 تا 175 در LISA_Controller.v)</summary>

```verilog
reg [3:0] P_State;
reg [3:0] N_State;


always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end

always @ (P_State, Start, Corrected_L0, Corrected_L1, Corrected_L2, Corrected_L3, RangeViolation_L0, RangeViolation_L1, RangeViolation_L2, RangeViolation_L3) begin

	{Init,Start_L0,Start_L1,Start_L2,Start_L3,LoadMB_L0,LoadMB_L1,LoadMB_L2,LoadMB_L3,Corrected,RangeViolation} <= {11{1'b0}};

	case(P_State)
		4'b0000: begin
			if(Start) begin
				Init    <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			LoadMB_L0 <= 1'b1;
			N_State   <= 4'b0010;
		end
		4'b0010: begin
			Start_L0 <= 1'b1;
			if(RangeViolation_L0) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0011;
		end
		4'b0011: begin
			if(RangeViolation_L0) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L0) begin
				LoadMB_L1 <= 1'b1;
				N_State   <= 4'b0100;
			end
			else
				N_State <= 4'b0011;
		end
		4'b0100: begin
			Start_L1 <= 1'b1;
			if(RangeViolation_L1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0101;
		end
		4'b0101: begin
			if(RangeViolation_L1) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L1) begin
				LoadMB_L2 <= 1'b1;
				N_State   <= 4'b0110;
			end
			else
				N_State <= 4'b0101;
		end
		4'b0110: begin
			Start_L2 <= 1'b1;
			if(RangeViolation_L2) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b0111;
		end
		4'b0111: begin
			if(RangeViolation_L2) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L2) begin
				LoadMB_L3 <= 1'b1;
				N_State   <= 4'b1000;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			Start_L3 <= 1'b1;
			if(RangeViolation_L3) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else
				N_State  <= 4'b1001;
		end
		4'b1001: begin
			if(RangeViolation_L3) begin
				RangeViolation <= 1'b1;
				N_State        <= 4'b0000;
			end
			else if(Corrected_L3) begin
				Corrected <= 1'b1;
				N_State   <= 4'b0000;
			end
			else
				N_State <= 4'b1001;
		end
		default:
			N_State <= 4'b0000;
	endcase
end
```

</details>

<div dir="rtl">

**FGEMA با این ماژول چه می‌کند؟** خود ماژول دست نخورده است. صبر برای memory مشترک (`Interrupt_L0` تا
`Interrupt_L2`) داخل state machineهای `Layer0` تا `Layer2` اضافه شده است، نه اینجا. پس وقتی یک layer
منتظر می‌ماند، `Corrected_Lk` دیرتر می‌رسد و `LISA_Controller` فقط کمی بیشتر در state دوم آن layer
می‌ماند.

## ۳. `RightMost`: یک قدم از جست‌وجوی دودویی

### کارش چیست؟

داخل هر layer یک جدول مرتب هست. واحد اصلاح (`PredictionCorrection`) باید جای دقیق یک عدد را در این
جدول پیدا کند. روشش **جست‌وجوی دودویی** (binary search) است: مثل پیدا کردن یک کلمه در لغت‌نامه. وسط را
باز می‌کنید؛ اگر کلمه‌ی شما قبل از آن است، نیمه‌ی چپ را نگه می‌دارید، وگرنه نیمه‌ی راست را.

`RightMost` **یک قدم** از این کار را انجام می‌دهد. هر بار که `Enable = 1` باشد، محدوده را نصف می‌کند.

### ورودی‌ها و خروجی‌ها

- `StartIndex_In`، `EndIndex_In` و `Middle_In`: محدوده‌ی فعلی و وسط آن.
- `ArrayData`: عددی که در خانه‌ی وسط جدول است.
- `InputData`: عددی که دنبالش می‌گردیم (کلید).
- `StartIndex_Out`، `EndIndex_Out` و `Middle`: محدوده‌ی جدید و وسط جدید.
- parameterها: `ADW = 66` (عرض عددها) و `AIW = 8` (عرض شماره‌ی خانه‌ها). هر واحد اصلاح `AIW` خودش را به آن
  می‌دهد.

### قانون یک قدم

- اگر `ArrayData > InputData` باشد (وسط بزرگ‌تر از کلید است): به **چپ** برو.
  `Start` همان می‌ماند، `End = Middle - 1`.
- وگرنه (وسط کوچک‌تر یا **مساوی** کلید است): به **راست** برو.
  `Start = Middle`، `End` همان می‌ماند.
- وسط جدید در هر دو حالت: `(Start + End + 1) >> 1`.

![rightmost](fig/Unchanged/fig_rightmost.svg)

مثال با محدوده‌ی 0 تا 15 و وسط 8، و `ArrayData = 50`:

1. کلید 30 است. 50 بزرگ‌تر است، پس چپ: `Start = 0`، `End = 7`، `Middle = (0+7+1)>>1 = 4`.
2. کلید 70 است. 50 بزرگ‌تر نیست، پس راست: `Start = 8`، `End = 15`، `Middle = (8+15+1)>>1 = 12`.
3. کلید 50 است. باز هم راست، چون مساوی هم به راست می‌رود. خانه‌ی 8 در محدوده می‌ماند.

**چرا اسمش RightMost است؟** چون مساوی به راست می‌رود، جست‌وجو روی **راست‌ترین** خانه‌ای تمام می‌شود که
عددش از کلید بزرگ‌تر نیست.

### کد

محاسبه‌ی هر دو حالت همیشه با سیم (`assign`) انجام می‌شود. سه register (`StartIndex_Out`،
`EndIndex_Out` و `Middle`) فقط وقتی `Enable = 1` باشد مقدار جدید را می‌گیرند؛ وگرنه مقدار قبلی را نگه
می‌دارند. چند خط comment‌شده (خط 63 تا 65) نسخه‌ی قدیمی‌تری از همین منطق در خود GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق محاسبه (خط 44 تا 69 در RightMost.v)</summary>

```verilog
wire [AIW-1:0] Middle_L;
wire [AIW-1:0] Middle_R;
wire [AIW-1:0] Start_R;
wire [AIW-1:0] End_R;
wire [AIW-1:0] Start_L;
wire [AIW-1:0] End_L;
wire [AIW-1:0] MiddleIndex;
wire [AIW-1:0] StartIndex;
wire [AIW-1:0] EndIndex;


assign Start_L  = StartIndex_In;
assign End_L    = Middle_In - 1;
assign Middle_L = (Start_L + End_L + 1)>>1'b1;

assign Start_R  = Middle_In;
assign End_R    = EndIndex_In;
assign Middle_R = (Start_R + End_R + 1)>>1'b1;

//assign StartIndex_Out = (Enable) ? ((ArrayData>InputData) ? (Start_L)  : (Start_R) ) : StartIndex_In;
//assign EndIndex_Out   = (Enable) ? ((ArrayData>InputData) ? (End_L)    : (End_R)   ) : EndIndex_In;
//assign Middle         = (Enable) ? ((ArrayData>InputData) ? (Middle_L) : (Middle_R)) : Middle_In;

assign StartIndex  = (ArrayData>InputData) ? (Start_L)  : (Start_R) ;
assign EndIndex    = (ArrayData>InputData) ? (End_L)    : (End_R)   ;
assign MiddleIndex = (ArrayData>InputData) ? (Middle_L) : (Middle_R);
```

</details>

<details>
<summary dir="rtl">کد دقیق سه register (خط 72 تا 103 در RightMost.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	StartIndex_Out <= {(AIW){1'b0}};
else if(Enable)
	StartIndex_Out <= StartIndex;
else
	StartIndex_Out <= StartIndex_Out;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	EndIndex_Out <= {(AIW){1'b0}};
else if(Enable)
	EndIndex_Out <= EndIndex;
else
	EndIndex_Out <= EndIndex_Out;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Middle <= {(AIW){1'b0}};
else if(Enable)
	Middle <= MiddleIndex;
else
	Middle <= Middle;

end
```

</details>

<div dir="rtl">

## ۴. `PredictionBlock`: مقایسه‌ی read با DNA مرجع

### کارش چیست؟

وقتی E-RMI محدوده‌ی جواب را خیلی کوچک کرد، هسته وارد مرحله‌ی **prefetching** می‌شود. در این مرحله
بقیه‌ی read تکه‌به‌تکه (chunk) با DNA مرجع مقایسه می‌شود. `PredictionBlock` همین مقایسه را انجام
می‌دهد. ماژول `Prediction` دو نسخه از آن دارد: `PredictionBlock_L` و `PredictionBlock_H`.

مثل مقایسه‌ی یک جمله با متن کتاب، کلمه‌به‌کلمه: اولین کلمه‌ای که فرق کند، جواب «نه» است. اگر همه‌ی
کلمه‌ها یکی باشند، جواب «بله» است.

### داده‌ها از کجا می‌آیند؟

- **TI** (`TransformedIndex`): یک عدد از یک جدول در memory بیرونی. ماژول آن را با `ReadTI` درخواست
  می‌کند و با `TIReady` تحویل می‌گیرد.
- **کلمه‌ی DNA مرجع** (`PredictionData`، ۶۶ bit): با `ReadP` درخواست می‌شود و با `PDSDataReady` می‌رسد.
  ۴۲ bit بالای آن داده است و با chunk مقایسه می‌شود. ۲۴ bit پایین آن یک جایگاه است که از خروجی
  `OutPosition` بیرون می‌رود.
- **chunk بعدی read** (`InputData`، ۴۲ bit): با `InputDataReady` می‌رسد.

### چه وقت «نه» و چه وقت «بله»؟

سه سیم این تصمیم را می‌گیرند:

- `UnequalData`: chunk با ۴۲ bit بالای کلمه‌ی DNA برابر نیست.
- `RangeViolation`: هنوز chunk باقی مانده، ولی bitهای پایین شمارنده‌ی جایگاه (`TransformedIndexCnt`)
  صفر شده‌اند (`ZeroAddress`).
- `Inequality = UnequalData | RangeViolation`.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌های تصمیم (خط 72 تا 79 در PredictionBlock.v)</summary>

```verilog
assign OutPosition = PredictionData[MIW-1:0];

assign ZeroChunk      = ~|(NumOfRemainedChunksReg);
assign ZeroAddress    = ~|(TransformedIndexCnt[MIW-1-NBDW:0]);
assign RangeViolation = (~ZeroChunk) & ZeroAddress;
assign UnequalData    = ~(&(InputDataReg~^PredictionDataReg[ADW-1:MIW]));
assign Inequality     = UnequalData | RangeViolation;
assign BL8            = (BurstCounter==8'b00001000) ? 1'b1 : 1'b0;
```

</details>

<div dir="rtl">

### state machine قدم‌به‌قدم

1. `0000`: صبر تا `StartDataFetching`. آدرس TI را نگه می‌دارد (`LoadTIA`).
2. `0001`: تعداد chunkهای باقی‌مانده را برمی‌دارد (`LoadNC`) و TI را درخواست می‌کند (`ReadTI`).
3. `0010`: صبر تا `TIReady`. شمارنده‌ی جایگاه را پر می‌کند (`LoadTI`).
4. `0011`: اولین کلمه‌ی DNA را درخواست می‌کند (`ReadP`) و می‌گوید آماده‌ی chunk است (`ReadyToFetch`).
5. `0100`: صبر تا هر دو برسند: chunk و کلمه‌ی DNA. اگر فقط یکی رسید، به `0110` یا `0111` می‌رود تا
   دیگری هم برسد.
6. `0101`: مقایسه:
   - اگر `Inequality = 1`: پالس `False` و `Finish`، و برگشت به `0000`.
   - اگر برابر بود و chunk دیگری نمانده (`ZeroChunk`): پالس `True` و `Finish`، و برگشت به `0000`.
   - وگرنه کلمه‌ی بعدی را درخواست می‌کند و به `0100` برمی‌گردد.

نکته‌ی کلمه‌ی بعدی: درخواست‌ها در گروه‌های ۸ تایی هستند. شمارنده‌ی `BurstCounter` تعداد را می‌شمارد. وقتی
به 8 برسد (`BL8`)، درخواست با `BurstEnd` می‌رود و شمارنده صفر می‌شود؛ وگرنه با `Burst`.

مثال: read سه chunk باقی دارد.

1. chunk 1 و کلمه‌ی 1 برابرند. chunk باقی‌مانده: 2. کلمه‌ی 2 درخواست می‌شود.
2. chunk 2 و کلمه‌ی 2 برابرند. باقی‌مانده: 1. کلمه‌ی 3 درخواست می‌شود.
3. chunk 3 و کلمه‌ی 3 برابرند. باقی‌مانده: 0. پس `True`.

اگر در قدم 2 فرق داشتند، همان‌جا `False` می‌شد و کلمه‌ی 3 درخواست نمی‌شد.

</div>

<details>
<summary dir="rtl">کد دقیق state machine (خط 166 تا 286 در PredictionBlock.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= 4'b0000;
else
	P_State <= N_State;

end

always @ (P_State, StartDataFetching, TIReady, PDSDataReady, InputDataReady, Inequality, ZeroChunk, BL8) begin

	{LoadPD,LoadTI,LoadTIA,LoadI,ReadTI,ReadP,Burst,BurstEnd,IncBurstCnt,BurstRst,InputDataReceived,MemDataReceived,Dec,LoadNC,PredictionDone,Finish,True,False,ReadyToFetch} <= {19{1'b0}};
	
	case(P_State)
		4'b0000: begin
			if(StartDataFetching) begin
				LoadTIA <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			LoadNC  <= 1'b1;
			ReadTI  <= 1'b1;
			N_State <= 4'b0010;
		end
		4'b0010: begin
			if(TIReady) begin
				LoadTI   <= 1'b1;
				BurstRst <= 1'b1;
				N_State  <= 4'b0011;
			end
			else
				N_State <= 4'b0010;
		end
		4'b0011: begin
			ReadP        <= 1'b1;
			ReadyToFetch <= 1'b1;
			N_State      <= 4'b0100;
		end
		4'b0100: begin
			if(InputDataReady&PDSDataReady) begin
				LoadPD      <= 1'b1;
				LoadI       <= 1'b1;
				IncBurstCnt <= 1'b1;
				Dec         <= 1'b1;
				N_State     <= 4'b0101;
			end
			else if(PDSDataReady) begin
				LoadPD      <= 1'b1;
				Dec         <= 1'b1;
				IncBurstCnt <= 1'b1;
				N_State     <= 4'b0110;
			end
			else if(InputDataReady) begin
				LoadI   <= 1'b1;
				N_State <= 4'b0111;
			end
			else
				N_State <= 4'b0100;
		end
		4'b0101: begin
			if(Inequality) begin
				False             <= 1'b1;
				Finish            <= 1'b1;
				PredictionDone    <= 1'b1;
				InputDataReceived <= 1'b1;
				MemDataReceived   <= 1'b1;
				N_State           <= 4'b0000;
			end
			else begin
				InputDataReceived <= 1'b1;
				MemDataReceived   <= 1'b1;
				if(ZeroChunk) begin
					True           <= 1'b1;
					Finish         <= 1'b1;
					PredictionDone <= 1'b1;
					N_State        <= 4'b0000;
				end
				else begin
					if(BL8) begin
						ReadP    <= 1'b1;
						BurstRst <= 1'b1;
						BurstEnd <= 1'b1;
						N_State  <= 4'b0100;
					end
					else begin
						ReadP       <= 1'b1;
						Burst       <= 1'b1;
						N_State     <= 4'b0100;
					end
				end
			end
		end
		4'b0110: begin
			if(InputDataReady) begin
				LoadI   <= 1'b1;
				N_State <= 4'b0101;
			end
			else
				N_State <= 4'b0110;
		end
		4'b0111: begin
			if(PDSDataReady) begin
				LoadPD      <= 1'b1;
				IncBurstCnt <= 1'b1;
				Dec         <= 1'b1;
				N_State     <= 4'b0101;
			end
			else
				N_State <= 4'b0111;
		end
		default: begin
			N_State <= 4'b0000;
		end
	
	endcase


end
```

</details>

<details>
<summary dir="rtl">کد دقیق registerها (خط 82 تا 152 در PredictionBlock.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputDataReg <= {DW{1'b0}};
else if(LoadI)
	InputDataReg <= InputData;
else
	InputDataReg <= InputDataReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfRemainedChunksReg <= {NBNC{1'b0}};
else if(LoadNC)
	NumOfRemainedChunksReg <= NumOfRemainedChunks;
else if(Dec)
	NumOfRemainedChunksReg <= NumOfRemainedChunksReg - {{(NBNC-1){1'b0}},1'b1};
else
	NumOfRemainedChunksReg <= NumOfRemainedChunksReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TransformedIndexCnt <= {MIW{1'b0}};
else if(LoadTI)
	TransformedIndexCnt <= TransformedIndex - {{(MIW-1){1'b0}},1'b1};
else if(Dec)
	TransformedIndexCnt <= TransformedIndexCnt - {{(MIW-1){1'b0}},1'b1};
else
	TransformedIndexCnt <= TransformedIndexCnt;
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TIAddressReg <= {MIW{1'b0}};
else if(LoadTIA)
	TIAddressReg <= TIAddress;
else
	TIAddressReg <= TIAddressReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	PredictionDataReg <= {ADW{1'b0}};
else if(LoadPD)
	PredictionDataReg <= PredictionData;
else
	PredictionDataReg <= PredictionDataReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter <= {NBNC{1'b0}};
else if(BurstRst)
	BurstCounter <= {NBNC{1'b0}};
else if(IncBurstCnt)
	BurstCounter <= BurstCounter + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter <= BurstCounter;

end
```

</details>

<div dir="rtl">

**در FGEMA:** درخواست‌های `ReadTI` و `ReadP` از هسته بیرون می‌روند و در `MC_Top` به portهای memory
بیرونی می‌رسند (`MC_Port` برای TI و `MC_PortPool` برای DNA مرجع). `PredictionBlock` از این راه طولانی‌تر
خبر ندارد. فقط `TIReady` و `PDSDataReady` ممکن است دیرتر برسند، و state machine در stateهای صبر
(`0010`، `0100`، `0110` و `0111`) بیشتر می‌ماند.

## ۵. `MemoryController`: آوردن داده‌ی layer 3 از DRAM

### کارش چیست؟

layer 3 جدول داخل تراشه ندارد. داده‌اش را از DRAM (memory بزرگ بیرون از تراشه) می‌آورد و در buffer خودش
می‌نویسد. `MemoryController` همین آوردن را مدیریت می‌کند. یک نسخه در هر هسته هست، داخل `LISA_Datapath`.

دو state machine کاملاً جدا دارد: یکی برای مسیر L و یکی برای مسیر H. ما بررسی کردیم: اگر در کد مسیر L
همه‌ی `_L`ها را `_H` کنیم، دقیقاً کد مسیر H به دست می‌آید (فقط یک خط خالی فرق دارد). پس اینجا فقط مسیر
L را توضیح می‌دهیم.

### دو نوع خواندن

1. **خواندن پشت سر هم (burst):** با `MemBurstRead_L`. از آدرس `Low_Bound_L` تا `High_Bound_L` را
   کلمه‌به‌کلمه می‌خواند و در buffer می‌نویسد.
2. **خواندن یک کلمه:** با `MemSingleWordReadEn_L`. فقط کلمه‌ی آدرس `MemSingleWordAddress_L` را می‌خواند.

خروجی `Address_L` با سیگنال `AddressSel_L` بین این دو انتخاب می‌کند:

</div>

```verilog
assign Address_L = AddressSel_L ? MemSingleWordAddress_L : BurstAddress_L;
```

<div dir="rtl">

### خواندن پشت سر هم، قدم‌به‌قدم

![burst](fig/Unchanged/fig_burst.svg)

1. `0000`: `MemBurstRead_L` می‌آید. `BurstAddress_L = Low_Bound_L` و `WriteAddress_L = 0` می‌شود.
2. `0001`: اولین `Read_L`.
3. `0010`: صبر تا `Ready_L`. کلمه در buffer نوشته می‌شود (`Write_L`) و `WriteAddress_L` یکی زیاد می‌شود.
4. `0011` و `0100`: برای هر کلمه یک `Read_L` می‌فرستد، منتظر `Ready_L` می‌ماند و کلمه را می‌نویسد.
   کلمه‌های وسط گروه با `Burst_L = 1` می‌روند.
5. هر ۸ کلمه یک گروه است. آخر گروه `BurstEnd_L = 1` است. state `0110` گروه بعدی را شروع می‌کند.
6. وقتی آدرس به `High_Bound_L` می‌رسد (`End_L`)، کلمه‌ی آخر در state `0101` نوشته می‌شود.
7. `1111`: پالس `ArrayReady_L`. حالا layer 3 می‌تواند در buffer جست‌وجو کند.

یعنی هر کلمه **یک** درخواست جدا است، و هر درخواست **یک** `Ready` جدا جواب می‌گیرد.

### خواندن یک کلمه

1. `0000`: `MemSingleWordReadEn_L` می‌آید. `Read_L` با `AddressSel_L = 1` و `BurstEnd_L = 1`.
2. `1001`: صبر تا `Ready_L`. پالس `DataReady_L` و برگشت به `0000`.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌ها (خط 91 تا 103 در MemoryController.v)</summary>

```verilog
wire           End_L;
wire           End_H;
wire           BL8_L;
wire           BL8_H;

assign End_L   = (&(High_Bound_L~^BurstAddress_L)) | (High_Bound_L<BurstAddress_L);
assign End_H   = (&(High_Bound_H~^BurstAddress_H)) | (High_Bound_H<BurstAddress_H);

assign BL8_L = (BurstCounter_L==8'b00000111) ? 1'b1 : 1'b0;
assign BL8_H = (BurstCounter_H==8'b00000111) ? 1'b1 : 1'b0;

assign Address_L = AddressSel_L ? MemSingleWordAddress_L : BurstAddress_L;
assign Address_H = AddressSel_H ? MemSingleWordAddress_H : BurstAddress_H;
```

</details>

<details>
<summary dir="rtl">کد دقیق شمارنده‌ها و آدرس‌ها (خط 105 تا 181 در MemoryController.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteAddress_L <= {AIW{1'b0}};
else if(Load_L)
	WriteAddress_L <= {AIW{1'b0}};
else if(IncreaseW_L)
	WriteAddress_L <= WriteAddress_L + {{(AIW-1){1'b0}},{1'b1}};
else
	WriteAddress_L <= WriteAddress_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstAddress_L <= {MIW{1'b0}};
else if(Load_L)
	BurstAddress_L <= Low_Bound_L;
else if(IncreaseR_L)
	BurstAddress_L <= BurstAddress_L + {{(MIW-1){1'b0}},{1'b1}};
else
	BurstAddress_L <= BurstAddress_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteAddress_H <= {AIW{1'b0}};
else if(Load_H)
	WriteAddress_H <= {AIW{1'b0}};
else if(IncreaseW_H)
	WriteAddress_H <= WriteAddress_H + {{(AIW-1){1'b0}},{1'b1}};
else
	WriteAddress_H <= WriteAddress_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstAddress_H <= {MIW{1'b0}};
else if(Load_H)
	BurstAddress_H <= Low_Bound_H;
else if(IncreaseR_H)
	BurstAddress_H <= BurstAddress_H + {{(MIW-1){1'b0}},{1'b1}};
else
	BurstAddress_H <= BurstAddress_H;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter_L <= {NBNC{1'b0}};
else if(BurstRst_L)
	BurstCounter_L <= {NBNC{1'b0}};
else if(IncBurstCnt_L)
	BurstCounter_L <= BurstCounter_L + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter_L <= BurstCounter_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	BurstCounter_H <= {NBNC{1'b0}};
else if(BurstRst_H)
	BurstCounter_H <= {NBNC{1'b0}};
else if(IncBurstCnt_H)
	BurstCounter_H <= BurstCounter_H + {{(NBNC-1){1'b0}},{1'b1}};
else
	BurstCounter_H <= BurstCounter_H;

end
```

</details>

<details>
<summary dir="rtl">کد دقیق state machine مسیر L (خط 183 تا 329 در MemoryController.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State_L <= {4{1'b0}};
else
	P_State_L <= N_State_L;
end

always @ (P_State_L, MemBurstRead_L, MemSingleWordReadEn_L, Ready_L, End_L, BL8_L) begin

	{Writing_L,Load_L,IncreaseR_L,Read_L,Burst_L,BurstEnd_L,BurstRst_L,IncBurstCnt_L,IncreaseW_L,Write_L,DataReady_L,ArrayReady_L,AddressSel_L} <= {14{1'b0}};

	case(P_State_L)
		4'b0000: begin
			if(MemBurstRead_L) begin
				Writing_L  <= 1'b1;
				BurstRst_L <= 1'b1;
				Load_L     <= 1'b1;
				N_State_L  <= 4'b0001;
			end
			else if(MemSingleWordReadEn_L) begin
				//FirstWord_L  <= 1'b1;
				Read_L       <= 1'b1;
				AddressSel_L <= 1'b1;
				BurstEnd_L   <= 1'b1;
				N_State_L    <= 4'b1001;
			end
			else
				N_State_L <= 4'b0000;	
		end
		4'b0001: begin
			Writing_L     <= 1'b1;
			Read_L        <= 1'b1;
			IncBurstCnt_L <= 1'b1;
			if(End_L) begin
				N_State_L  <= 4'b0101;
				BurstEnd_L <= 1'b1;
			end
			else
				N_State_L <= 4'b0010;
		end
		4'b0010: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				IncreaseR_L <= 1'b1;
				Write_L     <= 1'b1;
				IncreaseW_L <= 1'b1;
				N_State_L   <= 4'b0011;
			end
			else
				N_State_L <= 4'b0010;
		end
		4'b0011: begin
			Writing_L     <= 1'b1;
			Read_L        <= 1'b1;
			Burst_L       <= 1'b1;
			IncBurstCnt_L <= 1'b1;
			IncreaseR_L   <= 1'b1;
			if(End_L) begin
				N_State_L  <= 4'b0101;
				BurstEnd_L <= 1'b1;
			end
			else begin
				N_State_L <= 4'b0100;
			end
		end
		4'b0100: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				IncreaseW_L <= 1'b1;
				Write_L     <= 1'b1;
				if(BL8_L) begin
					if(End_L) begin
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						BurstEnd_L    <= 1'b1;
						N_State_L     <= 4'b0101;
					end
					else begin
						IncreaseR_L <= 1'b1;
						Read_L      <= 1'b1;
						Burst_L     <= 1'b1;
						BurstRst_L  <= 1'b1;
						BurstEnd_L  <= 1'b1;
						N_State_L   <= 4'b0110;
					end
				end
				else begin
					if(End_L) begin
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						BurstEnd_L    <= 1'b1;
						N_State_L     <= 4'b0101;
					end
					else begin
						IncreaseR_L   <= 1'b1;
						Read_L        <= 1'b1;
						Burst_L       <= 1'b1;
						IncBurstCnt_L <= 1'b1;
						N_State_L     <= 4'b0100;
					end
				end
			end
			else
				N_State_L <= 4'b0100;
		end
		4'b0101: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				Write_L      <= 1'b1;
				BurstRst_L   <= 1'b1;
				N_State_L    <= 4'b1111;
			end
			else
				N_State_L <= 4'b0101;
		end
		4'b0110: begin
			Writing_L   <= 1'b1;
			if(Ready_L) begin
				Write_L       <= 1'b1;
				IncreaseW_L   <= 1'b1;
				Read_L        <= 1'b1;
				IncBurstCnt_L <= 1'b1;
				N_State_L     <= 4'b0010;
			end
			else
				N_State_L <= 4'b0110;
		end
		4'b1001: begin
			AddressSel_L <= 1'b1;
			if(Ready_L) begin
				DataReady_L <= 1'b1;
				N_State_L   <= 4'b0000;
			end
			else
				N_State_L   <= 4'b1001;
		end
		4'b1111: begin
			ArrayReady_L <= 1'b1;
			N_State_L    <= 4'b0000;
		end
		default:
			N_State_L <= 4'b0000;
	endcase
end
```

</details>

<div dir="rtl">

### چند نکته‌ی کوچک در کد GEMA

این‌ها در خود GEMA هستند و FGEMA به آن‌ها دست نزده است:

- خروجی‌های `FirstWord_L` و `FirstWord_H` در فهرست portها هستند، ولی هیچ‌جا مقدار نمی‌گیرند (خط‌هایشان
  comment شده است). در `LISA_Datapath` هم اتصالشان comment شده است.
- خط اول بلوک `always` سیزده سیگنال را با `{14{1'b0}}` صفر می‌کند. bit اضافه دور ریخته می‌شود و اثری
  ندارد.
- از خط 487 تا آخر فایل، دو نسخه‌ی قدیمی‌تر state machine به‌صورت comment مانده است.

### چرا برای FGEMA مهم است؟

این ماژول یک **Mealy machine** است: خروجی‌هایش به ورودی همان کلاک بستگی دارند. مثلاً در state `0100`،
در همان کلاکی که `Ready_L` را می‌بیند، `Read_L` بعدی را هم می‌فرستد. `MC_Port` در `MC_Top` دقیقاً برای
همین رفتار ساخته شده است: جوابی که روی یک لبه‌ی کلاک می‌رسد و درخواست بعدی که روی همان لبه می‌رود.
توضیحش در فصل `MC_Port` می‌آید.

همچنین `MemoryController` از اشتراک DRAM خبر ندارد. اگر DRAM مشغول هسته‌ی دیگری باشد، فقط `Ready_L`
دیرتر می‌رسد و state machine در state صبر بیشتر می‌ماند.

</div>
