<div dir="rtl">

# `Prediction.v`: مرحله‌ی prefetching

**در یک جمله:** وقتی محدوده‌ی جست‌وجوی یک read فقط ۱ یا ۲ جا شد، `Prediction` کار را تحویل می‌گیرد، بقیه‌ی
chunkها را به دو کمک‌کار (`PredictionBlock_L` و `PredictionBlock_H`) می‌دهد، و در آخر می‌گوید read پیدا شد
(`True`) یا نه (`False`).

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Prediction.v` (کپی آن در این repo:
  [`GEMA_Core/Prediction.v`](../GEMA_Core/Prediction.v))
- فایل FGEMA: [`rtl/Prediction.v`](../rtl/Prediction.v)
- فقط **۱ تغییر** دارد: ۷ خط توضیح در سرِ فایل. بقیه‌ی فایل بایت به بایت همان GEMA است.
- اول فصل [ReadChunkHandling.v](ReadChunkHandling.md) را بخوانید. این ماژول از جایی شروع می‌کند که آن
  ماژول کار را تحویل می‌دهد.

## ۱. کِی و چرا؟

`ReadChunkHandling` بعد از هر chunk محدوده‌ی `Low` تا `High` را نگاه می‌کند. اگر این محدوده فقط ۱ یا ۲ جا
باشد و chunk آخر هم نباشد، دیگر لازم نیست چهار layer کار کنند. پس:

1. `ReadChunkHandling` یک پالس `StartDataFetching` می‌فرستد.
2. خودش به state `0111` می‌رود و آنجا `PredictionState = 1` نگه می‌دارد.
3. `Prediction` کار می‌کند تا آخر read.
4. `Prediction` پالس `PredictionDone` می‌فرستد و `ReadChunkHandling` سراغ read بعدی می‌رود.

مثل وقتی که آدرس یک خانه را تا کوچه پیدا کرده‌اید. دیگر نقشه‌ی شهر لازم نیست. فقط دو سر کوچه را نگاه می‌کنید.

در `LISA.v`، تا وقتی `PredictionState = 1` است، درخواست‌های memory هسته از `Prediction` می‌آیند، نه از
layerها. بالاترین بیت آدرس هم در این حالت `1` است:

</div>

```verilog
assign Read_L    = PredictionState ? ReadP_L                      : ReadL;
assign Address_L = PredictionState ? {{1'b1},PredictionAddress_L} : {{1'b0},AddressL};
```

<div dir="rtl">

## ۲. داخلش چیست؟

![inside](fig/Prediction/fig_inside.svg)

- **دو `PredictionBlock`:** یکی برای مسیر L (ورودی `TIAddress_L` را می‌گیرد، یعنی `LowReg` در `ReadChunkHandling`) و
  یکی برای مسیر H (ورودی `TIAddress_H`، یعنی `HighReg`). هر کدام خودش از memory می‌خواند (`ReadTI` و `ReadP`) و chunkها
  را بررسی می‌کند. کار داخل `PredictionBlock` موضوع فصل خودش است.
- **کنترل (`P_State`):** chunkها را به دو block می‌دهد و صبر می‌کند تا هر دو تمام کنند.
- **چهار register نتیجه:** `TrueReg_L`، `FalseReg_L`، `TrueReg_H`، `FalseReg_H`. با `StartDataFetching` صفر
  می‌شوند و وقتی یک block تمام شد، `True` و `False` آن را نگه می‌دارند.
- **`Low` و `High`:** جایی که هر block پیدا کرد (`OutPosition_L` و `OutPosition_H`).

هر block این خبرها را به کنترل می‌دهد:

| سیگنال | یعنی |
|---|---|
| `ReadyToFetch_x` | block آماده‌ی گرفتن chunk است. |
| `InputDataReceived_x` | block یک chunk را برداشت. |
| `PredictionDone_x` | block کارش تمام شد. همراهش `True_x` یا `False_x` می‌آید. |

(`x` یعنی `L` یا `H`.)

## ۳. state machine

![fsm](fig/Prediction/fig_fsm.svg)

| state | کار |
|---|---|
| `0000` | بیکار. با `StartDataFetching` به `0100` می‌رود. |
| `0100` | صبر تا `ReadyToFetch` دو block. اگر هر دو با هم آمدند: `0010`. اگر یکی آمد: `0101`. |
| `0101` | صبر برای `ReadyToFetch` دومی. بعد `0010`. |
| `0010` | صبر تا chunk آماده شود (`InputDataReady`). بعد به هر دو block می‌دهد (`InputDataReady_L` و `_H`) و به `0001` می‌رود. |
| `0001` | نگاه به دو block: کدام chunk را برداشت و کدام تمام شد. (پایین‌تر) |
| `0011` | یکی chunk را برداشته، صبر برای دیگری. |
| `1000` و `0111` | H تمام شده. فقط به L chunk می‌دهد (`1000`) و صبر می‌کند تا L آن را بردارد (`0111`). |
| `1010` و `1001` | L تمام شده. فقط به H chunk می‌دهد (`1010`) و صبر می‌کند تا H آن را بردارد (`1001`). |
| `1100` | `LoadOut`: در `LISA.v` جواب در registerهای `OutLow` و `OutHigh` هسته نوشته می‌شود. |
| `1101` | تصمیم آخر: `True` یا `False`. بعد `Finish` و `PredictionDone`، و برگشت به `0000`. |

stateهای `0110`، `1011`، `1110` و `1111` استفاده نشده‌اند. شاخه‌ی `default` آن‌ها را به `0000` می‌برد.

state `0001` وقتی هر دو block chunk را برداشته‌اند، چهار حالت دارد:

1. هر دو تمام شدند: `Low` و `High` و نتیجه‌ها ذخیره می‌شوند. برو به `1100`.
2. فقط L تمام شد: `Low` ذخیره می‌شود. برو به `1010` (ادامه فقط با H).
3. فقط H تمام شد: `High` ذخیره می‌شود. برو به `1000` (ادامه فقط با L).
4. هیچ‌کدام تمام نشد: برو به `0010` (chunk بعدی برای هر دو).

در حالت‌های 2، 3 و 4 یک پالس `InputDataReceived` هم به بیرون می‌رود. در `LISA.v` این پالس با پالس
`ReadChunkHandling` یکی (OR) می‌شود و یعنی «این chunk برداشته شد».

### یک مثال

فرض کنید block L بعد از chunk دوم تمام می‌شود و block H بعد از chunk سوم.

1. `0000`: `StartDataFetching` می‌آید. هر چهار register نتیجه صفر می‌شوند.
2. `0100`: هر دو block با هم `ReadyToFetch` می‌دهند. برو به `0010`.
3. `0010` و `0001`: chunk اول به هر دو داده می‌شود. هیچ‌کدام تمام نشد. برگشت به `0010`.
4. `0010` و `0001`: chunk دوم. L تمام شد. `Low` و نتیجه‌ی L ذخیره می‌شوند. برو به `1010`.
5. `1010` و `1001`: chunk سوم فقط به H داده می‌شود. H تمام شد. `High` ذخیره می‌شود. برو به `1100`.
6. `1100`: `LoadOut`.
7. `1101`: جواب آخر (بخش بعد) و `PredictionDone`.

## ۴. جواب آخر

در state `1101`:

</div>

```verilog
if (FalseReg_L & FalseReg_H)            False <= 1;  // both lanes failed
else if (~EB & TrueReg_L & TrueReg_H)   False <= 1;  // both found, but High < Low
else                                    True  <= 1;
```

<div dir="rtl">

`EB` یعنی `High >= Low`. خروجی‌ها هم این‌طور انتخاب می‌شوند:

</div>

```verilog
assign OutLow  = TrueReg_L ? Low  : High;
assign OutHigh = TrueReg_H ? High : Low;
```

<div dir="rtl">

یعنی اگر یک مسیر پیدا نکرد، جواب مسیر دیگر را برای هر دو می‌گذارد. مثال با `Low = 120` و `High = 135`:

![decide](fig/Prediction/fig_decide.svg)

پس طبق این کد، کافی است **یکی** از دو مسیر پیدا کند تا جواب `True` شود.

## ۵. FGEMA چه چیزی را عوض کرده؟

**هیچ چیز در منطق.** فقط ۷ خط comment در اول فایل آمده است. این را بررسی کردیم: اگر ۹ خط اول
`rtl/Prediction.v` را برداریم و از `GEMA_Core/Prediction.v` حرف‌های CR را پاک کنیم، `diff` هیچ فرقی نشان نمی‌دهد.

`LISA.v` در FGEMA هم این ماژول را با همان اتصال‌های GEMA می‌سازد. فرق در بیرون هسته است:

- درخواست‌های memory این ماژول (`ReadP_L`، `Burst_L` و بقیه) از `LISA` بیرون می‌روند. `MC_Top` آن‌ها را به
  `MC_PortPool` می‌دهد، که DRAM را بین هسته‌ها تقسیم می‌کند.
- chunkها (`InputData` و `InputDataReady`) از `MC_Buffer` همان هسته می‌آیند.

مدل DRAM در `sim/tb_fgema.v` همان مدل GEMA است (`tRCD = 11` و `tCAS = 11`). در اندازه‌گیری با ۴ هسته، طول read
برابر 1024 و 500 read، جواب هر 500 read با جواب GEMA یکی بود.

### تغییر 1: سرِ فایل

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Prediction.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Prediction.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Prediction.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

## ۶. کد، بخش به بخش

### parameterها

| اسم | پیش‌فرض | معنی |
|---|---|---|
| `DW` | 42 | تعداد بیت هر chunk |
| `NBNC` | 8 | تعداد بیت `NumOfRemainedChunks` |
| `ADW` | 66 | تعداد بیت داده‌ای که از memory می‌آید (`PredictionData_L/H`) |
| `NBDW` | 5 | در این فایل فقط به دو `PredictionBlock` داده می‌شود |
| `MIW` | 24 | تعداد بیت یک جا در مرجع: `Low`، `High`، آدرس‌ها |

### portها

ورودی‌ها:

- `StartDataFetching`، `TIAddress_L/H`، `NumOfRemainedChunks`: از `ReadChunkHandling`.
- `InputData` و `InputDataReady`: chunkهای read.
- `TIReady_L/H`، `PDSDataReady_L/H`، `TransformedIndex_L/H`، `PredictionData_L/H`: جواب memory.

خروجی‌ها:

- `TransformedIndexCnt_L/H`، `TIAddressReg_L/H`، `ReadTI_L/H`، `ReadP_L/H`، `Burst_L/H`، `BurstEnd_L/H`،
  `MemDataReceived_L/H`: درخواست به memory. این‌ها مستقیم از دو block می‌آیند.
- `OutLow`، `OutHigh`، `LoadOut`، `True`، `False`، `Finish`، `PredictionDone`، `InputDataReceived`: نتیجه.

`FirstWord_L` و `FirstWord_H` در فهرست portها هستند، ولی در این فایل هیچ مقداری نمی‌گیرند. `LISA.v` هم
اتصال آن‌ها را comment کرده است.

</div>

<details>
<summary dir="rtl">کد دقیق: parameterها و portها (خط 13 تا 60 در Prediction.v)</summary>

```verilog
module Prediction
	#(parameter DW     = 42,
	  parameter NBNC   = 8,
	  parameter ADW    = 66,
	  parameter NBDW   = 5,
	  parameter MIW    = 24
	  )
	 (input                 Clk,
	  input                 Reset,
	  input                 InputDataReady,
	  input                 StartDataFetching,
	  input                 TIReady_L,
	  input                 TIReady_H,
	  input                 PDSDataReady_L,
	  input                 PDSDataReady_H,
	  input      [DW-1:0]   InputData,
	  input      [NBNC-1:0] NumOfRemainedChunks,
	  input      [MIW-1:0]  TIAddress_L,
	  input      [MIW-1:0]  TIAddress_H,
	  input      [MIW-1:0]  TransformedIndex_L,
	  input      [MIW-1:0]  TransformedIndex_H,
	  input      [ADW-1:0]  PredictionData_L,
	  input      [ADW-1:0]  PredictionData_H,
	  output     [MIW-1:0]  TransformedIndexCnt_L,
	  output     [MIW-1:0]  TransformedIndexCnt_H,
	  output     [MIW-1:0]  TIAddressReg_L,
	  output     [MIW-1:0]  TIAddressReg_H,
	  output                ReadTI_L,
	  output                ReadTI_H,
	  output                ReadP_L,
	  output                ReadP_H,
	  output                Burst_L,
	  output                Burst_H,
	  output                FirstWord_L,
	  output                FirstWord_H,
	  output                BurstEnd_L,
	  output                BurstEnd_H,
	  output     [MIW-1:0]  OutLow,
	  output     [MIW-1:0]  OutHigh,
	  output reg            InputDataReceived,
	  output                MemDataReceived_L,
	  output                MemDataReceived_H,
	  output reg            LoadOut,
	  output reg            PredictionDone,
	  output reg            True,
	  output reg            False,
	  output reg            Finish
	 );
```

</details>

<details>
<summary dir="rtl">کد دقیق: registerها، سیم‌ها و assignها (خط 63 تا 96 در Prediction.v)</summary>

```verilog
reg  [3:0]     P_State;
reg  [3:0]     N_State;
reg            TrueReg_L;
reg            TrueReg_H;
reg            FalseReg_L;
reg            FalseReg_H;
reg            InputDataReady_L;
reg            InputDataReady_H;
reg            LoadL;
reg            LoadH;
reg            LoadTF_L;
reg            LoadTF_H;
reg  [MIW-1:0] Low;
reg  [MIW-1:0] High;
wire [MIW-1:0] OutPosition_L;
wire [MIW-1:0] OutPosition_H;
wire           InputDataReceived_L;
wire           InputDataReceived_H;
wire           PredictionDone_L;
wire           PredictionDone_H;
wire           ReadyToFetch_L;
wire           ReadyToFetch_H;
wire           True_L;
wire           True_H;
wire           False_L;
wire           False_H;
wire           Finish_L;
wire           Finish_H;
wire           EB;

assign EB = (High < Low) ? 1'b0 : 1'b1;

assign OutLow  = TrueReg_L ? Low  : High;
assign OutHigh = TrueReg_H ? High : Low;
```

</details>

<div dir="rtl">

### دو `PredictionBlock`

دو نمونه از یک ماژول، با یک فرق: یکی سیگنال‌های `_L` را می‌گیرد و دیگری `_H`. هر دو یک `InputData` و یک
`StartDataFetching` و یک `NumOfRemainedChunks` می‌گیرند. ولی هر کدام `InputDataReady` جدا دارد
(`InputDataReady_L` و `InputDataReady_H`)، که state machine می‌سازد.

</div>

<details>
<summary dir="rtl">کد دقیق: PredictionBlock_L (خط 98 تا 130 در Prediction.v)</summary>

```verilog
PredictionBlock
	#(.DW   (DW),
	  .NBNC (NBNC),
	  .ADW  (ADW),
	  .NBDW (NBDW),
	  .MIW  (MIW))
	PredictionBlock_L
	 (.Clk                 (Clk),
	  .Reset               (Reset),
	  .InputDataReady      (InputDataReady_L),
	  .StartDataFetching   (StartDataFetching),
	  .TIReady             (TIReady_L),
	  .PDSDataReady        (PDSDataReady_L),
	  .InputData           (InputData),
	  .TIAddress           (TIAddress_L),
	  .NumOfRemainedChunks (NumOfRemainedChunks),
	  .TransformedIndex    (TransformedIndex_L),
	  .PredictionData      (PredictionData_L),
	  .TransformedIndexCnt (TransformedIndexCnt_L),
	  .TIAddressReg        (TIAddressReg_L),
	  .OutPosition         (OutPosition_L),
	  .ReadTI              (ReadTI_L),
	  .ReadP               (ReadP_L),
	  .Burst               (Burst_L),
	  .BurstEnd            (BurstEnd_L),
	  .InputDataReceived   (InputDataReceived_L),
	  .MemDataReceived     (MemDataReceived_L),
	  .PredictionDone      (PredictionDone_L),
	  .ReadyToFetch        (ReadyToFetch_L),
	  .True                (True_L),
	  .False               (False_L),
	  .Finish              (Finish_L)
	 );
```

</details>

<details>
<summary dir="rtl">کد دقیق: PredictionBlock_H (خط 134 تا 166 در Prediction.v)</summary>

```verilog
PredictionBlock
	#(.DW   (DW),
	  .NBNC (NBNC),
	  .ADW  (ADW),
	  .NBDW (NBDW),
	  .MIW  (MIW))
	PredictionBlock_H
	 (.Clk                 (Clk),
	  .Reset               (Reset),
	  .InputDataReady      (InputDataReady_H),
	  .StartDataFetching   (StartDataFetching),
	  .TIReady             (TIReady_H),
	  .PDSDataReady        (PDSDataReady_H),
	  .InputData           (InputData),
	  .TIAddress           (TIAddress_H),
	  .NumOfRemainedChunks (NumOfRemainedChunks),
	  .TransformedIndex    (TransformedIndex_H),
	  .PredictionData      (PredictionData_H),
	  .TransformedIndexCnt (TransformedIndexCnt_H),
	  .TIAddressReg        (TIAddressReg_H),
	  .OutPosition         (OutPosition_H),
	  .ReadTI              (ReadTI_H),
	  .ReadP               (ReadP_H),
	  .Burst               (Burst_H),
	  .BurstEnd            (BurstEnd_H),
	  .InputDataReceived   (InputDataReceived_H),
	  .MemDataReceived     (MemDataReceived_H),
	  .PredictionDone      (PredictionDone_H),
	  .ReadyToFetch        (ReadyToFetch_H),
	  .True                (True_H),
	  .False               (False_H),
	  .Finish              (Finish_H)
	 );
```

</details>

<div dir="rtl">

### registerهای نتیجه

چهار register با یک الگو: با `Reset` یا `StartDataFetching` صفر می‌شوند، با `LoadTF_x` مقدار block را
می‌گیرند، و در غیر این صورت ثابت می‌مانند.

</div>

<details>
<summary dir="rtl">کد دقیق: TrueReg و FalseReg (خط 168 تا 214 در Prediction.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TrueReg_L <= 1'b0;
else if(StartDataFetching)
	TrueReg_L <= 1'b0;
else if(LoadTF_L)
	TrueReg_L <= True_L;
else
	TrueReg_L <= TrueReg_L;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	FalseReg_L <= 1'b0;
else if(StartDataFetching)
	FalseReg_L <= 1'b0;
else if(LoadTF_L)
	FalseReg_L <= False_L;
else
	FalseReg_L <= FalseReg_L;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	TrueReg_H <= 1'b0;
else if(StartDataFetching)
	TrueReg_H <= 1'b0;
else if(LoadTF_H)
	TrueReg_H <= True_H;
else
	TrueReg_H <= TrueReg_H;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	FalseReg_H <= 1'b0;
else if(StartDataFetching)
	FalseReg_H <= 1'b0;
else if(LoadTF_H)
	FalseReg_H <= False_H;
else
	FalseReg_H <= FalseReg_H;
end
```

</details>

<div dir="rtl">

### `Low` و `High`

با `LoadL` مقدار `OutPosition_L` و با `LoadH` مقدار `OutPosition_H` را می‌گیرند. `LoadL` همیشه هم‌زمان با
`LoadTF_L` می‌آید (و `LoadH` با `LoadTF_H`).

</div>

<details>
<summary dir="rtl">کد دقیق: Low و High (خط 216 تا 234 در Prediction.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Low <= {MIW{1'b0}};
else if(LoadL)
	Low <= OutPosition_L;
else
	Low <= Low;
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	High <= {MIW{1'b0}};
else if(LoadH)
	High <= OutPosition_H;
else
	High <= High;
end
```

</details>

<div dir="rtl">

### state machine

مثل `ReadChunkHandling`: یک register برای `P_State`، و یک `always` ترکیبی. در اول این `always` هر ۱۲ سیگنال
کنترلی `0` می‌شوند. پس هر کدام فقط یک clock `1` می‌ماند.

</div>

<details>
<summary dir="rtl">کد دقیق: register حالت (خط 236 تا 243 در Prediction.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	P_State <= {4{1'b0}};
else
	P_State <= N_State;

end
```

</details>

<details>
<summary dir="rtl">کد دقیق: state 0000 (خط 245 تا 256 در Prediction.v)</summary>

```verilog
always @ (P_State,StartDataFetching,InputDataReady,InputDataReceived_L,InputDataReceived_H,PredictionDone_L,PredictionDone_H,ReadyToFetch_L,ReadyToFetch_H,EB,FalseReg_H,FalseReg_L,TrueReg_H,TrueReg_L) begin

	{InputDataReceived, PredictionDone, LoadOut, True, False, Finish, LoadL, LoadH, InputDataReady_L, InputDataReady_H, LoadTF_L, LoadTF_H} <= {12{1'b0}};
	
	case(P_State)
		4'b0000: begin
			if(StartDataFetching) begin
				N_State <= 4'b0100;
			end
			else
				N_State <= 4'b0000;
		end
```

</details>

<details>
<summary dir="rtl">کد دقیق: state 0001 (خط 257 تا 303 در Prediction.v)</summary>

```verilog
		4'b0001: begin
			if(InputDataReceived_L&InputDataReceived_H) begin
				if(PredictionDone_L&PredictionDone_H) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1100;
				end
				else if(PredictionDone_L&(~PredictionDone_H)) begin
					LoadL             <= 1'b1;
					LoadTF_L          <= 1'b1;
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1010;
				end
				else if((~PredictionDone_L)&PredictionDone_H) begin
					LoadH             <= 1'b1;
					LoadTF_H          <= 1'b1;
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1000;
				end
				else begin
					InputDataReceived <= 1'b1;
					N_State           <= 4'b0010;
				end
			end
			else if(InputDataReceived_L&(~InputDataReceived_H)) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1001;
				end
				else
					N_State <= 4'b0011;
			end
			else if((~InputDataReceived_L)&InputDataReceived_H) begin
				if(PredictionDone_H) begin
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b0111;
				end
				else
					N_State <= 4'b0011;
			end
			else
				N_State <= 4'b0001;
		end
```

</details>

<details>
<summary dir="rtl">کد دقیق: stateهای 0010 و 0011 (خط 304 تا 332 در Prediction.v)</summary>

```verilog
		4'b0010: begin
			if(InputDataReady) begin
				InputDataReady_L <= 1'b1;
				InputDataReady_H <= 1'b1;
				N_State          <= 4'b0001;
			end
			else
				N_State <= 4'b0010;
		end
		4'b0011: begin
			if(InputDataReceived_L^InputDataReceived_H) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1010;
				end
				else if(PredictionDone_H) begin
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1000;
				end
				else begin
					N_State <= 4'b0010;
				end
			InputDataReceived <= 1'b1;
			end
			else
				N_State <= 4'b0011;
		end
```

</details>

<details>
<summary dir="rtl">کد دقیق: stateهای 0100 و 0101 (خط 333 تا 346 در Prediction.v)</summary>

```verilog
		4'b0100: begin
			if(ReadyToFetch_L&ReadyToFetch_H)
				N_State <= 4'b0010;
			else if(ReadyToFetch_L^ReadyToFetch_H)
				N_State <= 4'b0101;
			else
				N_State <= 4'b0100;
		end
		4'b0101: begin
			if(ReadyToFetch_L^ReadyToFetch_H)
				N_State <= 4'b0010;
			else
				N_State <= 4'b0101;
		end
```

</details>

<details>
<summary dir="rtl">کد دقیق: stateهای 0111، 1000، 1001 و 1010 (خط 347 تا 392 در Prediction.v)</summary>

```verilog
		4'b0111: begin
			if(InputDataReceived_L) begin
				if(PredictionDone_L) begin
					LoadL    <= 1'b1;
					LoadTF_L <= 1'b1;
					N_State  <= 4'b1100;
				end
				else begin
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1000;
				end
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			if(InputDataReady) begin
				InputDataReady_L <= 1'b1;
				N_State          <= 4'b0111;
			end
			else
				N_State <= 4'b1000;
		end
		4'b1001: begin
			if(InputDataReceived_H) begin
				if(PredictionDone_H) begin
					LoadH    <= 1'b1;
					LoadTF_H <= 1'b1;
					N_State  <= 4'b1100;
				end
				else begin
					InputDataReceived <= 1'b1;
					N_State           <= 4'b1010;
				end
			end
			else
				N_State <= 4'b1001;
		end
		4'b1010: begin
			if(InputDataReady) begin
				InputDataReady_H <= 1'b1;
				N_State          <= 4'b1001;
			end
			else
				N_State <= 4'b1010;
		end
```

</details>

<details>
<summary dir="rtl">کد دقیق: stateهای 1100 و 1101 و default (خط 393 تا 417 در Prediction.v)</summary>

```verilog
		4'b1100: begin
			LoadOut <= 1'b1;
			N_State <= 4'b1101;
		end
		4'b1101: begin
			if(FalseReg_L&FalseReg_H) begin
				False <= 1'b1;
			end
			else if((~EB)&TrueReg_L&TrueReg_H) begin
				False <= 1'b1;
			end
			else begin
				True <= 1'b1;
			end
			InputDataReceived <= 1'b1;
			Finish            <= 1'b1;
			PredictionDone    <= 1'b1;
			N_State           <= 4'b0000;
		end
		default: begin
			N_State <= 4'b0000;
		end
	endcase

end
```

</details>

<div dir="rtl">

</div>
