<div dir="rtl">

# رساندن readها به هسته‌ها: `MC_Buffer`، `MC_Scheduler` و `MC_Start`

**در یک جمله:** این سه ماژول readها را از بیرون می‌گیرند، به هر هسته یک read کامل می‌دهند، و هسته‌ها را
یکی‌یکی و با فاصله راه می‌اندازند.

- فایل اصلی GEMA: ندارد. این سه فایل کد تازه‌ی FGEMA هستند (لایه‌ی مدیریت). GEMA تک‌هسته‌ای بود و به
  این‌ها نیاز نداشت.
- فایل‌های FGEMA: [`rtl/MC_Buffer.v`](../rtl/MC_Buffer.v)، [`rtl/MC_Scheduler.v`](../rtl/MC_Scheduler.v)،
  [`rtl/MC_Start.v`](../rtl/MC_Start.v)
- تعداد تغییر: صفر. چون کد تازه است، هیچ علامت `MCGEMA CHANGE` ندارد. به سبک کدنویسی GEMA نوشته شده
  است: هر `always` فقط یک register را می‌نویسد.
- اول فصل [LISA.v](LISA.md) را بخوانید (read، chunk، `MC_Top`، صبر و خبر).

## ۱. تصویر کلی

یک read (تکه‌ی DNA) یکجا وارد هسته نمی‌شود. به تکه‌های کوچک‌تری به نام **chunk** بریده می‌شود. هر chunk
`DW = 42` bit است. `NumOfChunks` می‌گوید هر read چند chunk دارد.

مسیر یک read این است:

1. chunkها از بیرون روی `FillData` می‌آیند (در آزمایش، testbench آن‌ها را می‌فرستد).
2. `MC_Scheduler` تصمیم می‌گیرد این chunk به **buffer** کدام هسته برود.
3. هر هسته یک `MC_Buffer` دارد. buffer آن‌قدر chunk جمع می‌کند تا یک read **کامل** شود.
4. هسته read را chunk به chunk از buffer خودش برمی‌دارد.
5. وقتی کار هسته با read تمام شد (`Finish`)، buffer آن read را دور می‌اندازد.
6. `MC_Start` فقط یک کار دارد: به هر هسته **یک بار** اجازه‌ی شروع بدهد، آن هم با فاصله.

![path](fig/MC_Feed/fig_path.svg)

مثل یک رستوران: آشپزخانه (بیرون) غذا می‌فرستد. گارسون (`MC_Scheduler`) تصمیم می‌گیرد هر بشقاب سر کدام
میز برود. هر میز یک سینی دارد (`MC_Buffer`). مشتری (هسته) فقط وقتی شروع به خوردن می‌کند که همه‌ی
غذای سفارشش روی سینی باشد.

## ۲. `MC_Buffer`: انبار readهای یک هسته

### ۲-۱. چه کار می‌کند؟

- chunkهای یک read را جمع می‌کند.
- فقط وقتی read **کامل** شد، به هسته می‌گوید «آماده است» (`Ready`). نصفه‌ی read را هرگز نمی‌دهد.
- دو جا (slot) دارد. وقتی هسته روی read شماره‌ی k کار می‌کند، read شماره‌ی k+1 در جای دیگر جمع می‌شود.

به این روش **ping-pong** می‌گویند: مثل دو سینی. مشتری از یک سینی می‌خورد و گارسون سینی دیگر را پر می‌کند.

![pingpong](fig/MC_Feed/fig_pingpong.svg)

توضیح سرِ فایل دلیلش را می‌گوید: با یک slot، هر read قبل از `InputDataReady` باید یک پر شدن کامل
(chunks+1 کلاک) صبر می‌کرد. بزرگ‌تر کردن buffer هم کمکی نکرد، چون باز هم read بعدی نمی‌توانست **شروع** شود.

### ۲-۲. parameterها

| parameter | پیش‌فرض در فایل | مقداری که `MC_Top` می‌دهد | معنی |
|---|---|---|---|
| `DW` | 42 | `DW` = 42 | عرض یک chunk (bit) |
| `DEPTH` | 64 | `BUFDEPTH` = 200 | بیشترین تعداد chunk یک read |
| `AW` | از `DEPTH` حساب می‌شود | (حساب‌شده) | عرض شمارنده‌ها |
| `CW` | 8 | `NBNC` = 8 | عرض `Chunks` |
| `IDW` | 16 | `RDIW` = 16 | عرض شماره‌ی read |
| `FEEDW` | 1 | `FEEDW` = 1 | چند chunk در هر کلاک نوشته شود |

`AW` طوری انتخاب می‌شود که خود عدد `DEPTH` هم جا شود. مثال: `DEPTH = 200` است، پس `AW = 9` (چون
`200 <= 256`). وقتی slot پر است، شمارنده دقیقاً برابر تعداد chunkها است، نه یکی کمتر.

نکته: اینجا `AW = 9` از `CW = 8` بزرگ‌تر است. برای همین `Need` از یک نسخه‌ی پهن‌تر (`CfgChunksExt`) گرفته
می‌شود تا انتخاب bitها از محدوده بیرون نزند.

</div>

<details>
<summary dir="rtl">کد دقیق parameterها و portها (خط 63 تا 92 در MC_Buffer.v)</summary>

```verilog
module MC_Buffer
	#(parameter DW    = 42,
	  parameter DEPTH = 64,
	  parameter AW    = (DEPTH <= 2)   ? 2 : (DEPTH <= 4)    ? 3 :
	                    (DEPTH <= 8)   ? 4 : (DEPTH <= 16)   ? 5 :
	                    (DEPTH <= 32)  ? 6 : (DEPTH <= 64)   ? 7 :
	                    (DEPTH <= 128) ? 8 : (DEPTH <= 256)  ? 9 : 10,
	  parameter CW    = 8,
	  parameter IDW   = 16,
	  parameter FEEDW = 1)
	 (input                     Clk,
	  input                     Reset,
	  input      [CW-1:0]       Chunks,
	  input                     WriteEnable,
	  input      [FEEDW*DW-1:0] WriteData,
	  input      [IDW-1:0]      WriteId,
	  output                    WriteReady,
	  output                    WriteLast,
	  input                     ReadEnable,
	  output     [DW-1:0]       ReadData,
	  output     [IDW-1:0]      ReadId,
	  output                    ReadValid,
	  output                    Done,
	  input                     ReleaseRead,
	  output                    Ready,
	  input                     CfgValid,
	  output                    CfgReady,
	  output reg                CfgError,
	  output reg [1:0]          CfgErrorCode
    );
```

</details>

<div dir="rtl">

### ۲-۳. portها

**طول read (یک بار برای کل کار):**

- `Chunks`: هر read چند chunk دارد.
- `CfgValid` / `CfgReady`: دست دادن. طول فقط وقتی گرفته می‌شود که هر دو `1` باشند.
- `CfgError` و `CfgErrorCode`: اگر طول قبول نشد. کد `1` یعنی صفر، کد `2` یعنی بیشتر از `DEPTH`.

**سمت نوشتن (از بیرون):**

- `WriteEnable` و `WriteData`: یک chunk تازه.
- `WriteId`: شماره‌ی read. روی chunk آخر ثبت می‌شود و همراه read می‌ماند (`ReadId`).
- `WriteReady`: «جا دارم».
- `WriteLast`: پالس یک‌کلاکی: «این chunk، read را کامل کرد».

**سمت خواندن (هسته):**

- `ReadEnable`: هسته یک chunk برداشت. در `MC_Top` این همان `InputDataReceived` هسته است.
- `ReadData`، `ReadValid`: chunk فعلی و اینکه معتبر است.
- `Ready`: یک read کامل اینجاست.
- `Done`: پالس روی برداشتن آخرین chunk. (`MC_Top` به آن وصل نیست.)
- `ReleaseRead`: «کار با این read تمام شد». فقط همین سیگنال یک slot را آزاد می‌کند.

### ۲-۴. registerها

- `Count0` و `Count1`: چند chunk در slot 0 و slot 1 هست. اگر برابر `Need` باشد، آن slot **کامل** است.
- `WriteSlot`: chunk بعدی به کدام slot می‌رود.
- `ReadSlot`: هسته کدام slot را می‌بیند (read قدیمی‌تر).
- `ReadPointer`: هسته تا کجای slot را خوانده است.
- `CfgChunks` و `CfgDone`: طول قبول‌شده، و اینکه طولی قبول شده است.

یک قاعده همیشه برقرار است: اگر `WriteSlot` و `ReadSlot` فرق داشته باشند، slot `ReadSlot` کامل است.

### ۲-۵. بررسی طول

سه حالت دارد:

- `Chunks = 0`: رد می‌شود (کد 1). اگر قبول می‌شد، slot خالی فوراً «کامل» دیده می‌شد.
- `Chunks > DEPTH`: رد می‌شود (کد 2). انتهای read جایی برای ماندن نداشت.
- بقیه: قبول.

`CfgReady` فقط وقتی `1` است که هر دو slot خالی باشند. پس طول هیچ‌وقت وسط کار عوض نمی‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق بررسی طول (خط 133 تا 141 در MC_Buffer.v)</summary>

```verilog
// ---- length check and handshake ----
assign CfgZero    = (Chunks == {CW{1'b0}});
assign CfgOver    = (Chunks > DEPTH[CW-1:0]);
assign CfgVerdict = CfgZero ? CFG_ERR_ZERO : CfgOver ? CFG_ERR_DEPTH : CFG_OK;
assign CfgReady   = (Count0 == {AW{1'b0}}) && (Count1 == {AW{1'b0}});
assign CfgAccept  = CfgValid && CfgReady;

assign CfgChunksExt = {{AW{1'b0}}, CfgChunks};
assign Need         = CfgChunksExt[AW-1:0];
```

</details>

<div dir="rtl">

### ۲-۶. سیم‌های ترکیبی (`assign`ها)

این خط‌ها کل منطق buffer هستند. registerها فقط نتیجه را نگه می‌دارند.

- `WriteCount` و `ReadCount`: شمارنده‌ی slot نوشتن و slot خواندن.
- `WriteComplete` و `ReadComplete`: آیا آن slot کامل است.
- `Take`: chunk آمده، طول قبول شده، و slot نوشتن هنوز جا دارد.
- `Remaining`، `LastBeat`، `NumTake`: چند chunk مانده، آیا این آخری است، این بار چند chunk گرفته می‌شود.
- `ReleaseW`: آزادسازی وقتی هنوز چیزی کامل نیست (`WriteSlot == ReadSlot`). این حالت بر نوشتن برنده
  می‌شود، تا chunk سرگردانی جا نماند.
- `Fill`: نوشتن واقعی (`Take` و نه `ReleaseW`).
- `Drain`: هسته یک chunk از read کامل برمی‌دارد.

خروجی‌ها: `Ready = ReadComplete`. `ReadValid` وقتی `ReadPointer` به `Need` برسد خودش `0` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌های ترکیبی (خط 143 تا 169 در MC_Buffer.v)</summary>

```verilog
// ---- per-slot view through the two selectors ----
assign WriteCount    = WriteSlot ? Count1 : Count0;
assign ReadCount     = ReadSlot  ? Count1 : Count0;
assign WriteComplete = CfgDone && (WriteCount == Need);
assign ReadComplete  = CfgDone && (ReadCount == Need);
assign Take          = WriteEnable && CfgDone && !WriteComplete;

// chunks this beat delivers (WriteCount < Need whenever Take, so no overflow)
assign Remaining = Need - WriteCount;
assign LastBeat  = (Remaining <= FEEDW);
assign NumTake   = LastBeat ? Remaining : FEEDW;

// a release with nothing complete (WriteSlot == ReadSlot) also hits the slot
// being filled and wins over the write, so no stray chunk is left behind
assign ReleaseW = ReleaseRead && (WriteSlot == ReadSlot);
assign Fill     = Take && !ReleaseW;
assign Drain    = ReadComplete && ReadEnable && (ReadPointer < Need);

assign WriteReady = CfgDone & ~WriteComplete;
assign WriteLast  = Take && LastBeat;
assign Ready      = ReadComplete;
assign ReadValid  = ReadComplete && (ReadPointer < Need);
assign ReadRow    = ReadSlot ? SlotMem1[ReadPointer >> FL] : SlotMem0[ReadPointer >> FL];
assign ReadLane   = ReadPointer & (FEEDW - 1);
assign ReadData   = ReadRow[ReadLane*DW +: DW];
assign ReadId     = ReadSlot ? SlotId1 : SlotId0;
assign Done       = ReadComplete && ReadEnable && (ReadPointer == Need - 1'b1);
```

</details>

<div dir="rtl">

### ۲-۷. `always`ها یکی‌یکی

**پیکربندی (۴ `always`):** روی `CfgAccept`، طول (`CfgChunks`)، نتیجه (`CfgDone`) و خطا (`CfgError`،
`CfgErrorCode`) ثبت می‌شوند. تا پیکربندی بعدی ثابت می‌مانند.

</div>

<details>
<summary dir="rtl">کد دقیق پیکربندی (خط 171 تا 214 در MC_Buffer.v)</summary>

```verilog
// ---- configuration ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgDone <= 1'b0;
else if(CfgAccept)
	CfgDone <= (CfgVerdict == CFG_OK);
else
	CfgDone <= CfgDone;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgError <= 1'b0;
else if(CfgAccept)
	CfgError <= (CfgVerdict != CFG_OK);
else
	CfgError <= CfgError;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgErrorCode <= CFG_OK;
else if(CfgAccept)
	CfgErrorCode <= CfgVerdict;
else
	CfgErrorCode <= CfgErrorCode;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	CfgChunks <= {CW{1'b0}};
else if(CfgAccept)
	CfgChunks <= Chunks;
else
	CfgChunks <= CfgChunks;

end
```

</details>

<div dir="rtl">

**حافظه‌ی slotها (۲ `always`):** روی `Fill`، chunk در ردیف `WriteCount` از slot نوشتن ذخیره می‌شود. این دو
`always` reset ندارند، چون فقط داده نگه می‌دارند.

</div>

<details>
<summary dir="rtl">کد دقیق حافظه‌ی slotها (خط 216 تا 229 در MC_Buffer.v)</summary>

```verilog
// ---- slot storage: one row per beat (WriteCount is a multiple of FEEDW) ----
always @ (posedge Clk) begin

if(Fill && !WriteSlot)
	SlotMem0[WriteCount >> FL] <= WriteData;

end

always @ (posedge Clk) begin

if(Fill && WriteSlot)
	SlotMem1[WriteCount >> FL] <= WriteData;

end
```

</details>

<div dir="rtl">

**شماره‌ی read (۲ `always`):** روی chunk آخر (`Fill && LastBeat`)، `WriteId` در `SlotId0` یا `SlotId1`
ثبت می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق شماره‌ی read (خط 231 تا 252 در MC_Buffer.v)</summary>

```verilog
// ---- read identity, stamped on the beat that completes the read ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	SlotId0 <= {IDW{1'b0}};
else if(Fill && LastBeat && !WriteSlot)
	SlotId0 <= WriteId;
else
	SlotId0 <= SlotId0;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	SlotId1 <= {IDW{1'b0}};
else if(Fill && LastBeat && WriteSlot)
	SlotId1 <= WriteId;
else
	SlotId1 <= SlotId1;

end
```

</details>

<div dir="rtl">

**شمارنده‌ها (۲ `always`):** `ReleaseRead` شمارنده‌ی slot خواندن را صفر می‌کند. این بر `Fill` برنده است.
در غیر این صورت، `Fill` به شمارنده‌ی slot نوشتن `NumTake` اضافه می‌کند.

</div>

<details>
<summary dir="rtl">کد دقیق شمارنده‌ها (خط 254 تا 279 در MC_Buffer.v)</summary>

```verilog
// ---- fill counts: a release of the slot wins over a fill ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Count0 <= {AW{1'b0}};
else if(ReleaseRead && !ReadSlot)
	Count0 <= {AW{1'b0}};
else if(Fill && !WriteSlot)
	Count0 <= WriteCount + NumTake;
else
	Count0 <= Count0;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Count1 <= {AW{1'b0}};
else if(ReleaseRead && ReadSlot)
	Count1 <= {AW{1'b0}};
else if(Fill && WriteSlot)
	Count1 <= WriteCount + NumTake;
else
	Count1 <= Count1;

end
```

</details>

<div dir="rtl">

**اشاره‌گر slotها (۲ `always`):**

- `WriteSlot` روی chunk آخر یک read عوض می‌شود.
- `ReadSlot` فقط وقتی عوض می‌شود که `ReleaseRead` یک read **کامل** را آزاد کند. اگر slot نیمه‌پر آزاد شود،
  `ReadSlot` همان‌جا می‌ماند و پر شدن آن slot از اول شروع می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق اشاره‌گر slotها (خط 281 تا 302 در MC_Buffer.v)</summary>

```verilog
// ---- slot pointers ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	WriteSlot <= 1'b0;
else if(Fill && LastBeat)
	WriteSlot <= ~WriteSlot;
else
	WriteSlot <= WriteSlot;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadSlot <= 1'b0;
else if(ReleaseRead && ReadComplete)
	ReadSlot <= ~ReadSlot;
else
	ReadSlot <= ReadSlot;

end
```

</details>

<div dir="rtl">

**اشاره‌گر خواندن (۱ `always`):** با هر `Drain` یکی جلو می‌رود. خودش چیزی را آزاد نمی‌کند. فقط
`ReleaseRead` آن را صفر می‌کند.

</div>

<details>
<summary dir="rtl">کد دقیق اشاره‌گر خواندن (خط 304 تا 316 در MC_Buffer.v)</summary>

```verilog
// ---- drain pointer: counts up, never frees; only the release clears it ----
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadPointer <= {AW{1'b0}};
else if(ReleaseRead)
	ReadPointer <= {AW{1'b0}};
else if(Drain)
	ReadPointer <= ReadPointer + {{(AW-1){1'b0}},1'b1};
else
	ReadPointer <= ReadPointer;

end
```

</details>

<div dir="rtl">

### ۲-۸. یک مثال کامل

فرض کنید هر read سه chunk دارد (`Need = 3`) و `FEEDW = 1` است.

1. پیکربندی: `Chunks = 3` قبول می‌شود. `CfgDone = 1`. `WriteReady = 1`.
2. سه کلاک پشت سر هم chunk می‌آید. `Count0` می‌شود 1، 2، 3.
3. روی chunk سوم: `LastBeat = 1`، `WriteLast` یک پالس می‌دهد، `SlotId0` شماره‌ی read را می‌گیرد و
   `WriteSlot` می‌شود 1.
4. حالا `ReadSlot = 0` و `Count0 = 3 = Need`. پس `Ready = 1` و `ReadValid = 1`.
5. هسته سه بار `ReadEnable` می‌دهد. `ReadPointer` می‌شود 1، 2، 3. در 3، `ReadValid` خودش `0` می‌شود.
6. در همین مدت، read بعدی در slot 1 جمع می‌شود.
7. هسته تمام می‌کند و `ReleaseRead` می‌آید. `Count0 = 0`، `ReadPointer = 0`، `ReadSlot = 1`.
8. اگر slot 1 کامل باشد، هسته بلافاصله read بعدی را می‌بیند.

### ۲-۹. چرا آزادسازی فقط با `ReleaseRead`؟

GEMA گاهی یک read را **زودتر** رها می‌کند: در `NotFound`، `MemoryRangeViolation` و `Zero`. پس «آخرین chunk
خوانده شد» با «کار read تمام شد» یکی نیست.

توضیح سرِ فایل می‌گوید: وقتی آزادسازی روی آخرین chunk بود، read بعدی بار می‌شد و بعد `Finish` دیرتر آن
را پاک می‌کرد. برای همین `MC_Top` سیگنال `Finish` هسته را به `ReleaseRead` وصل می‌کند.

### ۲-۱۰. اتصال در `MC_Top`

برای هر هسته یک `MC_Buffer` ساخته می‌شود (`generate`):

- `WriteEnable = FillValid & BufferSelect[gi]`: فقط buffer انتخاب‌شده می‌نویسد.
- `WriteId = ReadSeq`: شمارنده‌ی readها در `MC_Top`. با هر `WriteLast` یکی زیاد می‌شود.
- `ReadEnable = InputDataReceived_v[gi]`: پالس هسته.
- `ReleaseRead = BufferRelease[gi]`: همان `Finish_v` (یا نسخه‌ی register‌شده‌اش، اگر `PIPEFIN >= 2`).
- `CfgValid = CfgAccept`: همه‌ی bufferها طول را در **یک** کلاک می‌گیرند.

</div>

<details>
<summary dir="rtl">کد دقیق اتصال bufferها (خط 540 تا 576 در MC_Top.v)</summary>

```verilog
// one buffer per core: two slots of whole reads (WORK-FEED-01); Ready means a
// COMPLETE read. Chunks is the WHOLE NumOfChunks (IMP-BUF-01: a truncated copy let
// out-of-range lengths through: 196 chunks arrived as 68 and the run stalled).
// CfgValid is the GATED valid. The release is Finish, not False: Finish fires on
// every exit of a read, False on two of four, and releasing on False left the
// Zero path's chunks for the next read (443 wrong results).
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : Buffers
		MC_Buffer
			#(.DW    (DW),
			  .DEPTH (BUFDEPTH),
			  .CW    (NBNC),
			  .IDW   (RDIW),
			  .FEEDW (FEEDW))
			  Buffer
			 (.Clk          (Clk),
			  .Reset        (Reset),
			  .Chunks       (NumOfChunks),
			  .WriteEnable  (FillValid & BufferSelect[gi]),
			  .WriteData    (FillData),
			  .WriteId      (ReadSeq),
			  .WriteReady   (BufferWriteReady[gi]),
			  .WriteLast    (BufferWriteLast[gi]),
			  .ReadEnable   (InputDataReceived_v[gi]),
			  .ReadData     (BufferData[gi*DW +: DW]),
			  .ReadId       (BufferReadId[gi*RDIW +: RDIW]),
			  .ReadValid    (BufferValid[gi]),
			  .Done         (),
			  .ReleaseRead  (BufferRelease[gi]),
			  .Ready        (BufferReady[gi]),
			  .CfgValid     (CfgAccept),
			  .CfgReady     (BufferCfgReady[gi]),
			  .CfgError     (BufferCfgError[gi]),
			  .CfgErrorCode (BufferCfgCode[gi*2 +: 2])
		    );
	end
endgenerate
```

</details>

<div dir="rtl">

یک نکته در `MC_Top`: هسته `InputDataReady` را فقط وقتی می‌بیند که جواب قبلی‌اش هنوز در `MC_Result`
منتظر نباشد. `MC_Result` برای هر هسته فقط یک جا دارد.

</div>

<details>
<summary dir="rtl">کد دقیق (خط 520 تا 523 در MC_Top.v)</summary>

```verilog
assign InputDataReady_v = FeedValid & ~(ResultQueued | FinishInFlight);
// WORK-PIPEFIN-02: the buffer release, raw or registered
assign BufferRelease    = (PIPEFIN >= 2) ? FinishInFlight : Finish_v;
assign FillReady        = SchedulerValid;
```

</details>

<div dir="rtl">

## ۳. `MC_Scheduler`: گارسونی که بشقاب‌ها را پخش می‌کند

### ۳-۱. چه کار می‌کند؟

از بین N buffer، یکی را برای chunk بعدی انتخاب می‌کند. دو قاعده دارد:

1. **روی یک buffer می‌ماند** تا یک read کامل به آن بدهد (`Advance`)، یا آن buffer جا نداشته باشد.
2. بعد به **نزدیک‌ترین buffer بعدی** می‌رود که جا دارد.

bufferی که `Ended` آن `1` است رد می‌شود (جریان readهایش تمام شده است).

چرا `Advance` لازم است؟ buffer دو slot دارد. بعد از یک read کامل، هنوز `WriteReady = 1` است. بدون
`Advance`، یک هسته دو read پشت سر هم می‌گرفت و بقیه برای اولین read خود منتظر می‌ماندند.

### ۳-۲. parameterها و portها

- `N`: تعداد buffer (پیش‌فرض 3؛ `MC_Top` می‌دهد `NC`، که پیش‌فرض آن 4 است).
- `SW`: عرض شماره‌ی buffer، از `N` حساب می‌شود.
- ورودی‌ها: `WriteReady` (از هر buffer)، `Ended`، `Advance`.
- خروجی‌ها:
  - `Select`: **one-hot**. یعنی دقیقاً یک bit `1` است (یا هیچ‌کدام). کد عددی ندارد که decode شود.
  - `Valid`: bufferی برای نوشتن پیدا شد.
  - `AllEnded`: همه‌ی جریان‌ها تمام شده‌اند. (`MC_Top` به آن وصل نیست.)

</div>

<details>
<summary dir="rtl">کد دقیق parameterها و portها (خط 32 تا 43 در MC_Scheduler.v)</summary>

```verilog
module MC_Scheduler
	#(parameter N  = 3,
	  parameter SW = (N < 2) ? 1 : (N < 4) ? 2 : (N < 8) ? 3 : (N < 16) ? 4 : 5)
	 (input                Clk,
	  input                Reset,
	  input      [N-1:0]   WriteReady,
	  input      [N-1:0]   Ended,
	  input                Advance,
	  output     [N-1:0]   Select,
	  output               Valid,
	  output               AllEnded
    );
```

</details>

<div dir="rtl">

### ۳-۳. «نزدیک‌ترین buffer بعد از `Current`» چطور پیدا می‌شود؟

با یک ترفند چرخاندن:

1. `Usable = WriteReady & ~Ended`: کدام bufferها قابل استفاده‌اند.
2. `Usable` دو بار کنار هم گذاشته می‌شود (`Doubled`). از جای `Current`، N bit برداشته می‌شود (`Rotated`).
   حالا `Rotated[0]` خود `Current` است، `Rotated[1]` بعدی، و همین‌طور تا آخر.
3. پایین‌ترین bit یک در `Rotated` پیدا می‌شود (`Offset`). صفر یعنی «همین‌جا بمان».
4. `Choice = Current + Offset`، و اگر از N گذشت، N کم می‌شود.

![rotate](fig/MC_Feed/fig_rotate.svg)

مثال با `N = 4` و `Current = 2`:

1. `Usable`: buffer 0 = 1، buffer 1 = 1، buffer 2 = 0، buffer 3 = 1.
2. ترتیب نگاه کردن: 2، 3، 0، 1. پس `Rotated` = 0، 1، 1، 1.
3. اولین `1` در جای 1 است. `Offset = 1`.
4. `Choice = 2 + 1 = 3`. `Select = 1000` (فقط buffer 3).

</div>

<details>
<summary dir="rtl">کد دقیق چرخاندن و پیدا کردن (خط 58 تا 85 در MC_Scheduler.v)</summary>

```verilog
assign Usable  = WriteReady & ~Ended;

// Rotated[k] = Usable[(Current + k) mod N]: candidates in preference order
assign Doubled = {Usable, Usable};
assign Rotated = Doubled[Current +: N];

// lowest set bit of Rotated: OffChain slice k holds the smallest set index >= k
assign OffChain[N*SW +: SW] = {SW{1'b0}};

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Offsets
		localparam [SW-1:0] K = gi;
		assign OffChain[gi*SW +: SW] = Rotated[gi] ? K : OffChain[(gi+1)*SW +: SW];
	end
endgenerate

assign Offset = OffChain[0 +: SW];
assign Any    = |Rotated;

// add the offset back with one wrap (Current + Offset < 2N always)
assign Sum    = {1'b0, Current} + {1'b0, Offset};
assign Wrap   = Sum - N[SW:0];
assign Choice = (Sum >= N) ? Wrap[SW-1:0] : Sum[SW-1:0];

// where to look FIRST next time: the chosen buffer, or the one after it when
// this chunk completed a read there
assign ChoiceNext = (Choice == N - 1) ? {SW{1'b0}} : Choice + 1'b1;
```

</details>

<div dir="rtl">

**بلوک `generate` (اسمش `Offsets`):** یک زنجیره می‌سازد. تکه‌ی k از `OffChain` کوچک‌ترین جای یک را
نگه می‌دارد که از k کمتر نیست. از آخر شروع می‌شود (صفر) و رو به عقب پر می‌شود. پس `OffChain[0]` همان
`Offset` است.

### ۳-۴. register `Current`

- اگر bufferی پیدا شد و همین chunk یک read را کامل کرد (`Advance`)، دفعه‌ی بعد از buffer **بعدی**
  شروع می‌کند (`ChoiceNext`).
- اگر فقط bufferی پیدا شد، روی `Choice` می‌ماند.
- اگر هیچ bufferی جا نداشت، همان‌جا می‌ماند.

مثال بالا: chunk به buffer 3 رفت. اگر این chunk آخرِ read بود، `Current = 0` می‌شود (بعد از 3، دور به 0
برمی‌گردد).

</div>

<details>
<summary dir="rtl">کد دقیق `Current` و خروجی‌ها (خط 87 تا 102 در MC_Scheduler.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	Current <= {SW{1'b0}};
else if(Any && Advance)
	Current <= ChoiceNext;
else if(Any)
	Current <= Choice;
else
	Current <= Current;

end

assign Select   = Any ? ({{(N-1){1'b0}}, 1'b1} << Choice) : {N{1'b0}};
assign Valid    = Any;
assign AllEnded = &Ended;
```

</details>

<div dir="rtl">

### ۳-۵. اتصال در `MC_Top`

- `WriteReady` از همه‌ی bufferها می‌آید.
- `Ended` همان ورودی `BufferEnded` از بیرون است.
- `Advance = |BufferWriteLast`: هر وقت یکی از bufferها read را کامل کرد. چون در هر کلاک فقط یک buffer
  می‌نویسد، این پالس‌ها هم‌زمان نمی‌شوند.
- `Select` همان خروجی `BufferSelect` است و `Valid` می‌شود `FillReady`. یعنی بیرون فقط وقتی chunk می‌فرستد
  که bufferی جا داشته باشد.

</div>

<details>
<summary dir="rtl">کد دقیق (خط 525 تا 538 در MC_Top.v)</summary>

```verilog
// the scheduler deals whole reads to the cores in turn: only the selected buffer
// is written, so the OR of the WriteLast pulses is "a whole read is in"
MC_Scheduler
	#(.N (NC))
	  Scheduler
	 (.Clk        (Clk),
	  .Reset      (Reset),
	  .WriteReady (BufferWriteReady),
	  .Ended      (BufferEnded),
	  .Advance    (|BufferWriteLast),
	  .Select     (BufferSelect),
	  .Valid      (SchedulerValid),
	  .AllEnded   ()
    );
```

</details>

<div dir="rtl">

## ۴. `MC_Start`: راه انداختن هسته‌ها یکی‌یکی

### ۴-۱. چه کار می‌کند؟

به هر هسته یک پالس `Start` می‌دهد، ولی نه هم‌زمان:

- هسته‌ی 0 وقتی شروع می‌کند که buffer آن یک read کامل دارد (`InputReady`).
- هسته‌ی i وقتی شروع می‌کند که هسته‌ی i-1 به layer 1 برسد (`Start_L1[i-1]`).

به این ترتیب هسته‌ها با فاصله وارد memory می‌شوند و در اولین دسترسی به هم نمی‌خورند.

![start](fig/MC_Feed/fig_start.svg)

### ۴-۲. portها

- `N`: تعداد هسته (پیش‌فرض 3؛ `MC_Top` می‌دهد `NC`).
- `InputReady`: در `MC_Top` همان `BufferReady[0]` است. فقط buffer 0 به اینجا می‌رسد.
- `Start_L1`: در `MC_Top` همان `ip_start_L1_v` است. این پالس را `Layer1` در state `001` می‌فرستد:
  «می‌خواهم وارد layer 1 شوم». یعنی هسته کارش با layer 0 تمام شده است.
- `Start`: یک پالس برای هر هسته.

### ۴-۳. بلوک `generate` (اسمش `Cores`)

برای هر هسته سه چیز ساخته می‌شود:

1. **`Trigger`:** برای هسته‌ی 0 `InputReady`، برای بقیه `Start_L1` هسته‌ی قبلی.
2. **`Pending`:** بعد از reset `1` است. با اولین `Trigger` به `0` می‌رود و دیگر برنمی‌گردد.
3. **`Start`:** برابر `Pending & Trigger`، یک کلاک بعد. پس فقط **یک بار** و فقط یک کلاک `1` می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق MC_Start (خط 31 تا 75 در MC_Start.v)</summary>

```verilog
module MC_Start
	#(parameter N = 3)
	 (input                Clk,
	  input                Reset,
	  input                InputReady,
	  input      [N-1:0]   Start_L1,
	  output reg [N-1:0]   Start
    );

reg  [N-1:0] Pending;
wire [N-1:0] Trigger;

genvar gi;
generate
	for (gi = 0; gi < N; gi = gi + 1) begin : Cores
		if (gi == 0) begin : First
			assign Trigger[gi] = InputReady;
		end
		else begin : Next
			assign Trigger[gi] = Start_L1[gi-1];
		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Pending[gi] <= 1'b1;
		else if(Trigger[gi])
			Pending[gi] <= 1'b0;
		else
			Pending[gi] <= Pending[gi];

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Start[gi] <= 1'b0;
		else
			Start[gi] <= Pending[gi] & Trigger[gi];

		end
	end
endgenerate

endmodule
```

</details>

<div dir="rtl">

### ۴-۴. چرا یک پالس برای هر هسته کافی است؟

بعد از تمام شدن یک read، `ReadChunkHandling` در GEMA به state `4'b0001` برمی‌گردد. آنجا منتظر
`InputDataReady` است. به state `4'b0000` (بی‌کار) برنمی‌گردد. فقط `4'b0000` منتظر `Start` است. پس هسته
بعد از اولین شروع، خودش read بعدی را برمی‌دارد.

توضیح سرِ فایل یک چیز دیگر هم می‌گوید: این بلوک برای هر هسته با `generate` ساخته می‌شود. زنجیره‌ی قدیمیِ
دست‌نویس، `Start` هسته‌ی چهارم را هرگز نمی‌داد.

مثال با چهار هسته:

1. buffer 0 یک read کامل دارد. یک کلاک بعد `Start[0] = 1`.
2. هسته‌ی 0 layer 0 را می‌گذراند و `ip_start_L1` می‌فرستد. یک کلاک بعد `Start[1] = 1`.
3. هسته‌ی 1 به layer 1 می‌رسد. `Start[2] = 1`.
4. هسته‌ی 2 به layer 1 می‌رسد. `Start[3] = 1`.
5. از این به بعد، `ip_start_L1` هسته‌ها کاری نمی‌کند، چون همه‌ی `Pending`ها `0` هستند.

### ۴-۵. اتصال در `MC_Top`

</div>

<details>
<summary dir="rtl">کد دقیق (خط 578 تا 588 در MC_Top.v)</summary>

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

## ۵. جمع‌بندی

- `MC_Scheduler` هر read را **کامل** به یک buffer می‌دهد و بعد سراغ buffer بعدی می‌رود.
- `MC_Buffer` دو slot دارد: یکی برای هسته، یکی برای read بعدی. فقط `Finish` هسته یک slot را آزاد می‌کند.
- `MC_Start` هسته‌ها را با فاصله راه می‌اندازد، هر کدام فقط یک بار.

با `NC = 4`، طول read `L = 1024` و 500 read، FGEMA در 49,556 کلاک تمام می‌کند و جواب هر 500 read با
جواب GEMA یکی است (500/500).

فصل بعد: [MC_Arbiter.md](MC_Arbiter.md)، نوبت‌دهی memoryهای مشترک.

</div>
