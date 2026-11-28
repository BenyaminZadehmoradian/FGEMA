<div dir="rtl">

# `ReadChunkHandling.v`: مدیر یک read

**در یک جمله:** `ReadChunkHandling` تکه‌های (chunk) یک read را یکی‌یکی به layerها می‌دهد، بعد از هر تکه
جواب را نگاه می‌کند، و تصمیم می‌گیرد: تکه‌ی بعدی، رفتن به prefetching، یا تمام شدن read با `True` یا `False`.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/ReadChunkHandling.v` (کپی آن در این repo:
  [`GEMA_Core/ReadChunkHandling.v`](../GEMA_Core/ReadChunkHandling.v))
- فایل FGEMA: [`rtl/ReadChunkHandling.v`](../rtl/ReadChunkHandling.v)
- فقط **۱ تغییر** دارد: ۷ خط توضیح در سرِ فایل. بقیه‌ی فایل بایت به بایت همان GEMA است.
- اول فصل [LISA.v](LISA.md) را بخوانید (بخش‌های ۱ تا ۳). اصطلاح‌های layer، L و H از آنجا می‌آیند.

## ۱. این ماژول کجای هسته است؟

داخل هر هسته (`LISA`) یک نمونه از این ماژول هست، به اسم `ReadChunkManager`. کنار آن سه بخش دیگر کار
می‌کنند:

- `LISA_Datapath`: چهار layer که جست‌وجو را انجام می‌دهند.
- `LISA_Controller`: layerها را به ترتیب راه می‌اندازد. ورودی `Start` آن همان `StartProcess` همین ماژول است.
- `Prediction`: مرحله‌ی prefetching (فصل [Prediction.v](Prediction.md)).

مثل یک سرکارگر: خودش جست‌وجو نمی‌کند. کار را تکه‌تکه به کارگرها می‌دهد و نتیجه را نگاه می‌کند.

## ۲. read و chunk

هر read به چند **chunk** بریده شده است. هر chunk به اندازه‌ی `DW` بیت است (پیش‌فرض: 42 بیت). تعداد
chunkهای هر read را ورودی `NumOfChunks` می‌گوید.

جست‌وجو مثل حدس زدن یک شماره‌ی تلفن طولانی است، رقم به رقم:

1. با chunk اول، کل محدوده‌ی `0` تا `N` گشته می‌شود.
2. جواب یک محدوده‌ی کوچک‌تر است: از `Low` تا `High`.
3. chunk دوم فقط داخل همین `Low` تا `High` گشته می‌شود. محدوده باز هم کوچک‌تر می‌شود.
4. اگر محدوده فقط **۱ یا ۲ جا** شد، دیگر لازم نیست layerها کار کنند. read به `Prediction` داده می‌شود.

![chunks](fig/ReadChunkHandling/fig_chunks.svg)

ورودی layerها `InputData_L` و `InputData_H` است. هر کدام دو قسمت دارد: خودِ chunk، و یک عدد.

</div>

```verilog
InputData_L <= {Data_L, NumSec_L};   // chunk (42 bits) + number (24 bits)
InputData_H <= {Data_H, NumSec_H};
```

<div dir="rtl">

- برای chunk اول (`NumSel = 1`): عدد L برابر `0` و عدد H برابر `N` است.
- برای chunkهای بعدی (`NumSel = 0`): عدد L برابر `LowReg` و عدد H برابر `HighReg` است، یعنی جواب chunk قبلی.

42 بیت chunk به‌اضافه‌ی 24 بیت عدد (`MIW`) می‌شود 66 بیت، که همان `ADW` است.

## ۳. nucleotideهای نامعتبر در chunk اول

ممکن است انتهای chunk اول داده‌ی واقعی نداشته باشد. ورودی `NInvalidBits` می‌گوید چند nucleotide نامعتبر
است. هر nucleotide (`A`، `C`، `G` یا `T`) ۲ بیت جا می‌گیرد. پس `NInvalidBits = 2` یعنی ۴ بیت پایینی.

این ماژول دو نسخه از chunk می‌سازد:

- `MaskedInput_L`: بیت‌های نامعتبر `0` می‌شوند. کوچک‌ترین عدد ممکن.
- `MaskedInput_H`: بیت‌های نامعتبر `1` می‌شوند. بزرگ‌ترین عدد ممکن.

مسیر L با نسخه‌ی اول و مسیر H با نسخه‌ی دوم می‌گردد. یعنی L از کوچک‌ترین و H از بزرگ‌ترین مقدار ممکن
شروع می‌کند.

![mask](fig/ReadChunkHandling/fig_mask.svg)

این ماسک فقط روی chunk اول اثر دارد، چون `Data_L` فقط وقتی `FirstChunk = 1` است از `MaskedInput_L` می‌آید:

</div>

```verilog
assign Data_L = FirstChunk ? MaskedInput_L : InputDataReg;
assign Data_H = FirstChunk ? MaskedInput_H : InputDataReg;
```

<div dir="rtl">

کد برای `NInvalidBits` از `0` تا `20` حالت دارد (`20` همان `5'b10100` است). برای هر عدد دیگر، chunk
بدون تغییر می‌ماند (شاخه‌ی `default`).

## ۴. state machine

`P_State` چهار بیت است. ۹ state استفاده شده است.

![fsm](fig/ReadChunkHandling/fig_fsm.svg)

| state | کار |
|---|---|
| `0000` | بیکار. منتظر `Start`. با `Start`، `LoadInfo` می‌دهد و به `0001` می‌رود. |
| `0001` | اگر readی نمانده (`ZeroReads`): `Done` و برگشت به `0000`. وگرنه منتظر `InputDataReady` (chunk آماده). بعد `Load` و `Init`. |
| `0010` | chunk اول: `InputDataReceived`، `NumSel` و `LoadD`. یعنی محدوده‌ی `0` تا `N`. |
| `0011` | اگر شمارنده‌ی chunkها صفر است (`Zero`): `LoadOut` و رفتن به `1000`. وگرنه `StartProcess`: layerها شروع کنند. |
| `0100` | صبر تا جواب layerها. `MemoryRangeViolation`: read پیدا نشد (`False`). `Corrected`: ذخیره‌ی `Low` و `High` (`LoadLHAD`). |
| `0101` | بررسی جواب. چهار حالت دارد (پایین‌تر). |
| `0110` | chunk بعدی: `InputDataReceived`، `LoadD` و `DecC`. برگشت به `0011`. |
| `0111` | prefetching: `PredictionState = 1` تا `PredictionDone` برسد. بعد `DecR`. |
| `1000` | read پیدا شد: `True`، `Finish` و `DecR`. |

state `0101` به این ترتیب تصمیم می‌گیرد:

1. اگر `NotFound`: read پیدا نشد (`False`).
2. وگرنه اگر محدوده ۱ یا ۲ جا است (`EqualRange` یا `OneDifference`) و این chunk آخر نیست: `StartDataFetching`
   و رفتن به prefetching.
3. وگرنه اگر chunk آخر است (`LastChunk`): read پیدا شد. `LoadOut` و رفتن به `1000`.
4. وگرنه: منتظر chunk بعدی (`InputDataReady`)، بعد رفتن به `0110`.

`NotFound` یعنی یکی از این دو:

- `RangeViolation`: `LowReg > HighReg`.
- `UnequalData`: بیتی که در `MaskedInput_L` برابر `1` است، در `CorrectedADataReg` (داده‌ای که layerها در آن جا
  پیدا کردند) `0` باشد.

### یک مثال قدم به قدم

فرض کنید `NumOfReads = 2` و `NumOfChunks = 3`. محدوده تا آخر بزرگ‌تر از ۲ جا می‌ماند.

1. `0000`: `Start` می‌آید. `NumOfReadsReg = 2` می‌شود.
2. `0001`: chunk آماده است. `ChunkCounter_U = 1` و `ChunkCounter_D = 3` می‌شود.
3. `0010` و `0011`: chunk 1 با محدوده‌ی `0` تا `N` به layerها می‌رود.
4. `0100`: جواب می‌آید. `Low` و `High` ذخیره می‌شوند.
5. `0101`: `ChunkCounter_D = 3`، پس chunk آخر نیست. `ChunkCounter_U = 2` می‌شود.
6. `0110`: chunk 2 با محدوده‌ی `Low` تا `High` می‌رود. `ChunkCounter_D = 2` می‌شود.
7. دوباره `0011`، `0100` و `0101`. هنوز آخر نیست. `ChunkCounter_U = 3`، و در `0110`، `ChunkCounter_D = 1`.
8. chunk 3 جست‌وجو می‌شود. در `0101`، `LastChunk = 1` است (`ChunkCounter_D = 1`).
9. `1000`: `True`. `NumOfReadsReg = 1` می‌شود و read دوم از `0001` شروع می‌شود.

اگر در قدم 5 محدوده فقط ۱ یا ۲ جا بود، ماژول به `0111` می‌رفت و بقیه‌ی کار را `Prediction` انجام می‌داد.

نکته: state `0011` فقط وقتی `Zero` را می‌بیند که `NumOfChunks` از اول `0` باشد. در مسیرهای دیگر
`ChunkCounter_D` در `0011` حداقل `1` است.

## ۵. FGEMA چه چیزی را عوض کرده؟

**هیچ چیز در منطق.** فقط ۷ خط comment در اول فایل آمده است. این را بررسی کردیم: اگر ۹ خط اول
`rtl/ReadChunkHandling.v` را برداریم و از `GEMA_Core/ReadChunkHandling.v` حرف‌های CR را پاک کنیم، `diff` هیچ
فرقی نشان نمی‌دهد.

`LISA.v` در FGEMA هم این ماژول را دقیقاً با همان اتصال‌های GEMA می‌سازد. فرق فقط در جایی است که ورودی‌ها از
آن می‌آیند:

- `InputData` و `InputDataReady` هر هسته از `MC_Top` می‌آیند. هر هسته یک `MC_Buffer` دارد که chunkهای
  read آن را نگه می‌دارد.
- پالس `InputDataReceived` هسته (که از این ماژول یا از `Prediction` می‌آید) همان `ReadEnable` آن buffer
  است. یعنی «این chunk را برداشتم، بعدی را بده».

به همین خاطر جواب‌ها عوض نمی‌شوند. در اندازه‌گیری با ۴ هسته، طول read برابر 1024 و 500 read، جواب هر 500
read با جواب GEMA یکی بود.

### تغییر 1: سرِ فایل

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در ReadChunkHandling.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// ReadChunkHandling.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own ReadChunkHandling.v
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
| `NBDW` | 5 | تعداد بیت `NInvalidBits` |
| `NBNC` | 8 | تعداد بیت شمارنده‌ی chunkها (`NumOfChunks`) |
| `NBNR` | 32 | تعداد بیت شمارنده‌ی readها (`NumOfReads`) |
| `ADW` | 66 | تعداد بیت `InputData_L` و `InputData_H` |
| `MIW` | 24 | تعداد بیت یک جا (index) در مرجع: `N`، `Low`، `High` |

### portها

ورودی‌ها:

- `Start`، `NumOfReads`، `NumOfChunks`، `NInvalidBits`، `N`: شروع کار و اطلاعات کلی.
- `InputData` و `InputDataReady`: یک chunk، و اینکه آماده است.
- `Corrected`، `MemoryRangeViolation`، `Low`، `High`، `CorrectedArrayData`: جواب layerها.
- `PredictionDone`: `Prediction` کارش تمام شد.

خروجی‌ها:

- `InputData_L` و `InputData_H`: ورودی layerها.
- `StartProcess`: شروع layerها.
- `StartDataFetching` و `PredictionState`: رفتن به prefetching.
- `InputDataReceived`: chunk برداشته شد.
- `True`، `False`، `Finish`، `Done`، `LoadOut`: نتیجه‌ی read.
- `TIAddress_L` و `TIAddress_H` (همان `LowReg` و `HighReg`) و `NumOfRemainedChunks`: برای `Prediction`.
- `OutLow`، `OutHigh`، `ChunkCounter`، `ZeroInvalidNTs`، `HLDataSel`: برای بقیه‌ی هسته.

</div>

<details>
<summary dir="rtl">کد دقیق: parameterها و portها (خط 13 تا 55 در ReadChunkHandling.v)</summary>

```verilog
module ReadChunkHandling
	#(parameter DW     = 42,
	  parameter NBDW   = 5,
	  parameter NBNC   = 8,
	  parameter NBNR   = 32,
	  parameter ADW    = 66,
	  parameter MIW    = 24
	  )
	  (input                 Clk,
	   input                 Reset,
	   input                 Start,
	   input                 InputDataReady,
	   input                 Corrected,
	   input                 MemoryRangeViolation,
	   input                 PredictionDone,
	   input      [MIW-1:0]  N,
	   input      [NBNR-1:0] NumOfReads,
	   input      [NBNC-1:0] NumOfChunks,
	   input      [NBDW-1:0] NInvalidBits,
	   input      [DW-1:0]   InputData,
	   input      [MIW-1:0]  Low,
	   input      [MIW-1:0]  High,
	   input      [DW-1:0]   CorrectedArrayData,
	   output     [NBNC-1:0] NumOfRemainedChunks,
	   output     [MIW-1:0]  TIAddress_L,
	   output     [MIW-1:0]  TIAddress_H,
	   output     [MIW-1:0]  OutLow,
	   output     [MIW-1:0]  OutHigh,
	   output reg [ADW-1:0]  InputData_L,
	   output reg [ADW-1:0]  InputData_H,
	   output     [NBNC-1:0] ChunkCounter,
	   output reg            LoadOut,
	   output reg            StartProcess,
	   output reg            StartDataFetching,
	   output reg            InputDataReceived,
	   output reg            PredictionState,
	   output reg            Finish,
	   output reg            True,
	   output reg            False,
	   output reg            Done,
	   output                ZeroInvalidNTs,
	   output                HLDataSel
	   );
```

</details>

<div dir="rtl">

### registerها و سیم‌ها

دو شمارنده‌ی مهم:

- `ChunkCounter_U`: از `1` بالا می‌رود. شماره‌ی chunk فعلی است.
- `ChunkCounter_D`: از `NumOfChunks` پایین می‌آید. تعداد chunkهای باقی‌مانده است.

`AllValid` ساخته می‌شود ولی جایی استفاده نمی‌شود. تنها جایی که اسمش هست، یک comment است:
`HLDataSel = FirstChunk;// & (~AllValid);`.

</div>

<details>
<summary dir="rtl">کد دقیق: registerها و سیم‌ها (خط 57 تا 95 در ReadChunkHandling.v)</summary>

```verilog
reg             Load;
reg             LoadLHAD;
reg             DecC;
reg             DecR;
reg             Inc;
reg             IncLH;
reg             NumSel;
reg             LoadD;
reg             LoadInfo;
reg             Init;
reg             AllValid;
reg  [3:0]      P_State;
reg  [3:0]      N_State;
reg  [DW-1:0]   InputDataReg;
reg  [MIW-1:0]  NReg;
reg  [NBDW-1:0] NInvalidBitsReg;
reg  [NBNC-1:0] NumOfChunksReg;
reg  [NBNR-1:0] NumOfReadsReg;
reg  [MIW-1:0]  LowReg;
reg  [MIW-1:0]  HighReg;
reg  [DW-1:0]   CorrectedADataReg;
reg  [NBNC-1:0] ChunkCounter_U;
reg  [NBNC-1:0] ChunkCounter_D;
reg  [DW-1:0]   MaskedInput_L;
reg  [DW-1:0]   MaskedInput_H;
wire [DW-1:0]   Data_L;
wire [DW-1:0]   Data_H;
wire [MIW-1:0]  NumSec_L;
wire [MIW-1:0]  NumSec_H;
wire [MIW-1:0]  Difference;
wire            Zero;
wire            ZeroReads;
wire            LastChunk;
wire            NotFound;
wire            UnequalData;
wire            RangeViolation;
wire            FirstChunk;
wire            EqualRange;
wire            OneDifference;
```

</details>

<div dir="rtl">

### `assign`ها

همه‌ی تصمیم‌های کوچک اینجا ساخته می‌شوند: `EqualRange`، `OneDifference`، `NotFound`، `Zero`، `LastChunk`،
`FirstChunk` و انتخاب عدد و داده برای `InputData_L/H`.

مثال: اگر `LowReg = 120` و `HighReg = 121` باشد، `Difference = 1` و `OneDifference = 1` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق: assignها (خط 97 تا 122 در ReadChunkHandling.v)</summary>

```verilog
assign NumOfRemainedChunks   = ChunkCounter_D;
assign TIAddress_L           = LowReg;
assign TIAddress_H           = HighReg;
assign OutLow                = LowReg;
assign OutHigh               = HighReg;
assign ChunkCounter          = ChunkCounter_U;

assign EqualRange     = &(LowReg~^HighReg);
assign RangeViolation = (LowReg > HighReg) ? 1'b1 : 1'b0;
assign UnequalData    = &(MaskedInput_L~^(MaskedInput_L&CorrectedADataReg)) ? 1'b0 : 1'b1;
assign OneDifference  = (Difference == {{(MIW-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;

assign NotFound       = RangeViolation | UnequalData;
assign Zero           = ~(|(ChunkCounter_D));
assign LastChunk      = (ChunkCounter_D == {{(NBNC-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
assign ZeroReads      = ~(|(NumOfReadsReg));
assign FirstChunk     = (ChunkCounter_U == {{(NBNC-1){1'b0}},{1'b1}}) ? 1'b1 : 1'b0;
assign HLDataSel      = FirstChunk;// & (~AllValid);
assign ZeroInvalidNTs = ~(|(NInvalidBitsReg));

assign NumSec_L       = NumSel ? {MIW{1'b0}} : LowReg;
assign NumSec_H       = NumSel ? NReg        : HighReg;

assign Data_L         = FirstChunk ? MaskedInput_L : InputDataReg;
assign Data_H         = FirstChunk ? MaskedInput_H : InputDataReg;
assign Difference     = HighReg - LowReg;
```

</details>

<div dir="rtl">

### ماسک کردن chunk

یک `always` ترکیبی (بدون clock). برای هر مقدار `NInvalidBitsReg` از `0` تا `20`، تعداد `2×NInvalidBitsReg`
بیت پایینی را در نسخه‌ی L صفر و در نسخه‌ی H یک می‌کند. فقط برای `0`، `AllValid = 1` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق: ماسک (خط 125 تا 223 در ReadChunkHandling.v)</summary>

```verilog
always @ (InputDataReg, NInvalidBitsReg) begin

	MaskedInput_L <= {DW{1'b0}};
	MaskedInput_H <= {DW{1'b0}};
	AllValid      <= 1'b0;
	
	case(NInvalidBitsReg)
		5'b00000: begin
			MaskedInput_L <= InputDataReg;
			MaskedInput_H <= InputDataReg;
			AllValid      <= 1'b1;
		end
		5'b00001: begin
			MaskedInput_L <= {InputDataReg[DW-1:2],{2{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:2],{2{1'b1}}};
		end
		5'b00010: begin
			MaskedInput_L <= {InputDataReg[DW-1:4],{4{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:4],{4{1'b1}}};
		end
		5'b00011: begin
			MaskedInput_L <= {InputDataReg[DW-1:6],{6{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:6],{6{1'b1}}};
		end
		5'b00100: begin
			MaskedInput_L <= {InputDataReg[DW-1:8],{8{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:8],{8{1'b1}}};
		end
		5'b00101: begin
			MaskedInput_L <= {InputDataReg[DW-1:10],{10{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:10],{10{1'b1}}};
		end
		5'b00110: begin
			MaskedInput_L <= {InputDataReg[DW-1:12],{12{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:12],{12{1'b1}}};
		end
		5'b00111: begin
			MaskedInput_L <= {InputDataReg[DW-1:14],{14{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:14],{14{1'b1}}};
		end
		5'b01000: begin
			MaskedInput_L <= {InputDataReg[DW-1:16],{16{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:16],{16{1'b1}}};
		end
		5'b01001: begin
			MaskedInput_L <= {InputDataReg[DW-1:18],{18{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:18],{18{1'b1}}};
		end
		5'b01010: begin
			MaskedInput_L <= {InputDataReg[DW-1:20],{20{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:20],{20{1'b1}}};
		end
		5'b01011: begin
			MaskedInput_L <= {InputDataReg[DW-1:22],{22{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:22],{22{1'b1}}};
		end
		5'b01100: begin
			MaskedInput_L <= {InputDataReg[DW-1:24],{24{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:24],{24{1'b1}}};
		end
		5'b01101: begin
			MaskedInput_L <= {InputDataReg[DW-1:26],{26{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:26],{26{1'b1}}};
		end
		5'b01110: begin
			MaskedInput_L <= {InputDataReg[DW-1:28],{28{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:28],{28{1'b1}}};
		end
		5'b01111: begin
			MaskedInput_L <= {InputDataReg[DW-1:30],{30{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:30],{30{1'b1}}};
		end
		5'b10000: begin
			MaskedInput_L <= {InputDataReg[DW-1:32],{32{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:32],{32{1'b1}}};
		end
		5'b10001: begin
			MaskedInput_L <= {InputDataReg[DW-1:34],{34{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:34],{34{1'b1}}};
		end
		5'b10010: begin
			MaskedInput_L <= {InputDataReg[DW-1:36],{36{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:36],{36{1'b1}}};
		end
		5'b10011: begin
			MaskedInput_L <= {InputDataReg[DW-1:38],{38{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:38],{38{1'b1}}};
		end
		5'b10100: begin
			MaskedInput_L <= {InputDataReg[DW-1:40],{40{1'b0}}};
			MaskedInput_H <= {InputDataReg[DW-1:40],{40{1'b1}}};
		end
		default: begin
			MaskedInput_L <= InputDataReg;
			MaskedInput_H <= InputDataReg;
		end
	endcase
	
end
```

</details>

<div dir="rtl">

### `InputData_L` و `InputData_H`

دو register با clock. با `LoadD`، داده و عدد کنار هم قرار می‌گیرند.

</div>

<details>
<summary dir="rtl">کد دقیق: InputData_L و InputData_H (خط 225 تا 245 در ReadChunkHandling.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputData_L <= {ADW{1'b0}};
else if(LoadD)
	InputData_L <= {Data_L,NumSec_L};
else
	InputData_L <= InputData_L;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputData_H <= {ADW{1'b0}};
else if(LoadD)
	InputData_H <= {Data_H,NumSec_H};
else
	InputData_H <= InputData_H;

end
```

</details>

<div dir="rtl">

### registerهای ورودی

- `InputDataReg`: با `Load` یک chunk را نگه می‌دارد.
- `NumOfReadsReg`: با `LoadInfo` پر می‌شود و با `DecR` یکی کم می‌شود.
- `NInvalidBitsReg`: با `LoadInfo` پر می‌شود.
- `NReg` و `NumOfChunksReg`: هر دو شاخه‌ی `if` یک کار می‌کنند. یعنی هر clock مقدار ورودی را می‌گیرند،
  چه `LoadInfo` باشد چه نباشد.

</div>

<details>
<summary dir="rtl">کد دقیق: registerهای ورودی (خط 247 تا 302 در ReadChunkHandling.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	InputDataReg <= {DW{1'b0}};
else if(Load)
	InputDataReg <= InputData;
else
	InputDataReg <= InputDataReg;
	
end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NReg <= {MIW{1'b0}};
else if(LoadInfo)
	NReg <= N;
else 
	NReg <= N;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfReadsReg <= {NBNR{1'b0}};
else if(LoadInfo)
	NumOfReadsReg <= NumOfReads;
else if(DecR)
	NumOfReadsReg <= NumOfReadsReg - {{(NBNR-1){1'b0}},{1'b1}};
else
	NumOfReadsReg <= NumOfReadsReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfChunksReg <= {NBNC{1'b0}};
else if(LoadInfo)
	NumOfChunksReg <= NumOfChunks;
else
	NumOfChunksReg <= NumOfChunks;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NInvalidBitsReg <= {NBDW{1'b0}};
else if(LoadInfo)
	NInvalidBitsReg <= NInvalidBits;
else
	NInvalidBitsReg <= NInvalidBitsReg;

end
```

</details>

<div dir="rtl">

### شمارنده‌های chunk

- `Init`: `ChunkCounter_U = 1` و `ChunkCounter_D = NumOfChunksReg`.
- `Inc`: `ChunkCounter_U` یکی زیاد می‌شود.
- `DecC`: `ChunkCounter_D` یکی کم می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق: شمارنده‌ها (خط 304 تا 328 در ReadChunkHandling.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ChunkCounter_U <= {NBNC{1'b0}};
else if(Init)
	ChunkCounter_U <= {{(NBNC-1){1'b0}},{1'b1}};
else if(Inc)
	ChunkCounter_U <= ChunkCounter_U + {{(NBNC-1){1'b0}},{1'b1}};
else
	ChunkCounter_U <= ChunkCounter_U;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ChunkCounter_D <= {NBNC{1'b0}};
else if(Init)
	ChunkCounter_D <= NumOfChunksReg;
else if(DecC)
	ChunkCounter_D <= ChunkCounter_D - {{(NBNC-1){1'b0}},{1'b1}};
else
	ChunkCounter_D <= ChunkCounter_D;

end
```

</details>

<div dir="rtl">

### جواب layerها

با `LoadLHAD` (در state `0100`، وقتی `Corrected = 1`) سه چیز ذخیره می‌شود: `Low`، `High` و
`CorrectedArrayData`.

</div>

<details>
<summary dir="rtl">کد دقیق: LowReg، HighReg و CorrectedADataReg (خط 330 تا 361 در ReadChunkHandling.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	LowReg <= {MIW{1'b0}};
else if(LoadLHAD)
	LowReg <= Low;
else
	LowReg <= LowReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	HighReg <= {MIW{1'b0}};
else if(LoadLHAD)
	HighReg <= High;
else
	HighReg <= HighReg;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CorrectedADataReg <= {DW{1'b0}};
else if(LoadLHAD)
	CorrectedADataReg <= CorrectedArrayData;
else
	CorrectedADataReg <= CorrectedADataReg;

end
```

</details>

<div dir="rtl">

### state machine

دو بخش دارد: یک register که هر clock `N_State` را در `P_State` می‌گذارد، و یک `always` ترکیبی که state
بعدی و ۱۸ سیگنال کنترلی را می‌سازد. در اول این `always` همه‌ی ۱۸ سیگنال `0` می‌شوند. پس هر کدام فقط در
همان clockی `1` است که state آن را می‌خواهد.

</div>

<details>
<summary dir="rtl">کد دقیق: register حالت (خط 363 تا 370 در ReadChunkHandling.v)</summary>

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
<summary dir="rtl">کد دقیق: state machine (خط 372 تا 486 در ReadChunkHandling.v)</summary>

```verilog
always @ (P_State, Start, Corrected, MemoryRangeViolation, NotFound, Zero, ZeroReads, EqualRange, OneDifference, PredictionDone, InputDataReady) begin

	{StartProcess,Init,InputDataReceived,Finish,True,False,StartDataFetching,PredictionState,Done,Load,LoadLHAD,LoadD,LoadInfo,DecC,Inc,DecR,NumSel,LoadOut} <= {18{1'b0}};

	case(P_State)
		4'b0000: begin
			if(Start) begin
				LoadInfo <= 1'b1;
				N_State  <= 4'b0001;
			end
			else
				N_State <= 4'b0000;
		end
		4'b0001: begin
			if(ZeroReads) begin
				Done    <= 1'b1;
				N_State <= 4'b0000;
			end
			else begin
				if(InputDataReady) begin
					Load    <= 1'b1;
					Init    <= 1'b1;
					N_State <= 4'b0010;
				end
				else
					N_State <= 4'b0001;
			end
		end
		4'b0010: begin
			InputDataReceived <= 1'b1;
			NumSel            <= 1'b1;
			LoadD             <= 1'b1;
			N_State           <= 4'b0011;
		end
		4'b0011: begin
			if(Zero) begin
				LoadOut <= 1'b1;
				N_State <= 4'b1000;
			end
			else begin
				StartProcess <= 1'b1;
				N_State      <= 4'b0100;
			end
		end
		4'b0100: begin
			if(MemoryRangeViolation) begin
				False   <= 1'b1;
				Finish  <= 1'b1;
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else if(Corrected) begin
				LoadLHAD <= 1'b1;
				N_State  <= 4'b0101;
			end
			else
				N_State <= 4'b0100;
		end
		4'b0101: begin
			if(NotFound) begin
				False   <= 1'b1;
				Finish  <= 1'b1;
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else if((OneDifference|EqualRange)&(~LastChunk)) begin
				StartDataFetching <= 1'b1;
				PredictionState   <= 1'b1;
				Inc               <= 1'b1;
				DecC              <= 1'b1;
				N_State           <= 4'b0111;
			end
			else if(LastChunk) begin
				LoadOut <= 1'b1;
				Inc     <= 1'b1;
				DecC    <= 1'b1;
				N_State <= 4'b1000;
			end
			else begin
				if(InputDataReady) begin
					Inc     <= 1'b1;
					Load    <= 1'b1;
					N_State <= 4'b0110;
				end
				else
					N_State <= 4'b0101;
			end
		end
		4'b0110: begin
			InputDataReceived <= 1'b1;
			LoadD             <= 1'b1;
			DecC              <= 1'b1;
			N_State           <= 4'b0011;
		end
		4'b0111: begin
			PredictionState <= 1'b1;
			if (PredictionDone) begin
				DecR    <= 1'b1;
				N_State <= 4'b0001;
			end
			else
				N_State <= 4'b0111;
		end
		4'b1000: begin
			True    <= 1'b1;
			Finish  <= 1'b1;
			DecR    <= 1'b1;
			N_State <= 4'b0001;
		end
		default:
			N_State <= 4'b0000;
	
	endcase

end
```

</details>

<div dir="rtl">

</div>
