<div dir="rtl">

# `Layer3.v` در FGEMA: بدون تغییر نسبت به GEMA

**در یک جمله:** `Layer3` آخرین ایستگاه E-RMI است و جای دقیق را پیدا می‌کند. داده‌اش را از DRAM می‌آورد،
نه از memory داخل تراشه. FGEMA در این فایل هیچ کدی را عوض نکرده است.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/Layer3.v` (نسخه‌ی اصلی در `GEMA_Core/Layer3.v`)
- فایل FGEMA: [`rtl/Layer3.v`](../rtl/Layer3.v)
- ۱ تغییر دارد: فقط ۷ خط توضیح در اول فایل (تغییر 1). بقیه‌ی فایل بایت‌به‌بایت همان GEMA است.
- اول فصل‌های [LISA.v](LISA.md) و [Layer0.v](Layer0.md) را بخوانید.

## ۱. این ماژول چه کار می‌کند؟

سه layer قبلی هر کدام **محدوده** را کوچک‌تر کردند. `Layer3` حالا جای **دقیق** را در DNA مرجع پیدا می‌کند،
برای مسیر L و مسیر H.

مثل دایره‌المعارف: سه layer اول جلد، فصل و صفحه را پیدا کردند. `Layer3` روی همان صفحه خط دقیق را پیدا
می‌کند. ولی این صفحه داخل تراشه نیست؛ باید از DRAM (حافظه‌ی بزرگ بیرون تراشه) آورده شود.

بخش‌های `Layer3`:

1. **حدس:** `guess = M·x + B`، مثل layerهای دیگر. `M` و `B` از `Layer2` می‌آیند.
2. **دو واحد اصلاح:** `PredictionCorrection_L3`، یکی برای L و یکی برای H. این‌ها با DRAM کار می‌کنند.
3. **دو buffer کوچک:** `Layer3_Array_L` و `Layer3_Array_H`. هر کدام 256 کلمه‌ی 66 bitی است (address
   هشت bitی، `AIW = 8`). تکه‌ای از DRAM اینجا کپی می‌شود.
4. **state machine:** همان شش state layerهای دیگر.

![inside](fig/Layer3/fig_inside.svg)

`Layer3` خودش مستقیم به DRAM وصل نیست. ماژول `MemoryController` (در `LISA_Datapath`) درخواست‌های آن را
به DRAM می‌برد و کلمه‌هایی را که برمی‌گردند در buffer می‌نویسد.

## ۲. یک مسیر (L یا H) چطور کار می‌کند؟

هر `PredictionCorrection_L3` سه قدم دارد:

![steps](fig/Layer3/fig_steps.svg)

1. **بررسی حدس:** کلمه‌ی جای حدس‌زده‌شده را از DRAM می‌خواند (`MemSingleWordReadEn`، با
   `MemSingleWordAddress`). اگر همان چیزی بود که دنبالش می‌گردیم، کار تمام است. اگر نه، چند کلمه‌ی دیگر را
   در فاصله‌های `Range1` و `Range2` از حدس می‌خواند تا بفهمد جواب در کدام پنجره است. نتیجه دو عدد است:
   `LowBound` و `HighBound`.
2. **کپی پنجره:** با `MemBurstReadEn` از `MemoryController` می‌خواهد همه‌ی کلمه‌های بین `LowBound` و
   `HighBound` را پشت سر هم (burst) بخواند. `MemoryController` آن‌ها را در `Layer3_Array` می‌نویسد و
   در آخر `ArrayReady` را `1` می‌کند.
3. **جست‌وجو در پنجره:** جست‌وجوی دودویی (binary search) داخل buffer، با ماژول `RightMost`. وقتی کلمه‌ی
   برابر پیدا شود یا ابتدا و انتهای محدوده یکی شوند، جواب آماده است.

**مثال (عددها فقط برای توضیح‌اند):**

1. حدس مسیر L عدد 5000 است.
2. کلمه‌ی 5000 از DRAM خوانده می‌شود. برابر نیست.
3. با چند خواندن دیگر معلوم می‌شود جواب بین 4990 و 5010 است.
4. این 21 کلمه از DRAM به `Layer3_Array_L` کپی می‌شوند (سطر 0 تا 20).
5. جست‌وجوی دودویی در همین 21 سطر جواب را پیدا می‌کند، مثلاً سطر 7.
6. جواب نهایی: `4990 + 7 = 4997` (`StartReg` یا `MiddleReg` به‌اضافه‌ی `RangeOffset`، که همان ابتدای پنجره است).

چرا buffer؟ جست‌وجوی دودویی کلمه‌ها را به ترتیب نامنظم می‌خواند. خواندن یک کلمه از buffer داخل تراشه سریع
است، ولی هر خواندن از DRAM انتظار دارد. پس یک بار پنجره پشت سر هم کپی می‌شود و جست‌وجو داخل تراشه انجام
می‌شود.

## ۳. state machine

همان شش state `Layer0`، ولی **بدون** صبر FGEMA:

![fsm](fig/Layer3/fig_fsm.svg)

- **`000`:** منتظر `Start`.
- **`001`:** `M·x` (`LoadMR`).
- **`010`:** `+ B` (`LoadAR`). اینجا هیچ `if` تازه‌ای نیست.
- **`011`:** شروع دو واحد اصلاح (`StartProcess`).
- **`100`:** منتظر L و H.
- **`101`:** یکی تمام شده، منتظر دیگری.

## ۴. چرا FGEMA اینجا چیزی عوض نکرده؟

در `Layer0` تا `Layer2`، FGEMA memoryها را بیرون برد تا همه‌ی هسته‌ها یک نسخه داشته باشند. بعد مجبور شد
«صبر» و «خبر» اضافه کند تا دو هسته هم‌زمان از یک memory استفاده نکنند.

`Layer3` چیزی برای مشترک کردن ندارد:

- **buffer‌ها:** محتوای `Layer3_Array_L/H` مال همان read است و برای هر هسته فرق می‌کند. پس هر هسته
  buffer خودش را دارد و آن‌ها داخل `Layer3` ماندند.
- **DRAM:** مشترک است، ولی نوبت آن **بیرون** از `Layer3` گرفته می‌شود. داخل `MC_Top`، ماژول
  `MC_PortPool` دو کانال دارد و هر کانال یک `MC_Port`. `MC_Port` بین درخواست‌ها یکی‌یکی (round robin)
  نوبت می‌دهد و به خاطر می‌سپارد هر جواب مال کیست. درخواستی که نوبت نگرفت نگه داشته می‌شود و بعداً فرستاده
  می‌شود؛ هسته فقط کمی بیشتر منتظر `DataReady` یا `ArrayReady` می‌ماند.

پس `Layer3` همان انتظاری را می‌کشد که در GEMA هم می‌کشید: منتظر جواب DRAM. فقط این انتظار ممکن است کمی
طولانی‌تر شود. برای همین ورودی صبر یا خروجی خبر لازم ندارد. توضیح داخل `MC_LayerArbiter.v` هم همین را
می‌گوید: arbiter فقط برای layerهای 0 تا 2 ساخته شده و layer 3 arbiter ندارد.

**نتیجه‌ی اندازه‌گیری‌شده:** با 4 هسته، طول read برابر 1024 و 500 read، FGEMA در 49,556 کلاک تمام می‌کند و
جواب هر 500 read برابر جواب GEMA است (500/500). مدل DRAM در `sim/tb_fgema.v` همان مدل خود GEMA است
(`tRCD = 11`، `tCAS = 11`).

## ۵. کد، بخش به بخش

کد این بخش‌ها همان GEMA است. برای دیدن، روی «کد دقیق» بزنید.

### portها

- ورودی‌های حدس: `M_In_L/H`، `B_In_L/H`، `InputData_L/H`.
- ورودی‌های محدوده: `Range1`، `Range2`، `Range3`، `NRange3Sub`، `N`.
- از `MemoryController`: `MemData_L/H` (کلمه‌ی آمده از DRAM)، `DataReady_L/H` (یک کلمه رسید)،
  `ArrayReady_L/H` (پنجره کپی شد)، `WriteAddress_L/H`، `Writing_L/H`، `Write_L/H` (نوشتن در buffer).
- به `MemoryController`: `MemSingleWordReadEn_L/H` و `MemSingleWordAddress_L/H` (خواندن یک کلمه)،
  `MemBurstReadEn_L/H` و `LowBound_L/H`، `HighBound_L/H` (خواندن پنجره).
- خروجی‌ها: `CorrectedPrediction_L/H` (جای دقیق، 24 bit چون `MIW = 24`)، `CorrectedArrayData`،
  `RangeViolation`، `Corrected`.

نکته: ورودی `Init` در لیست هست ولی داخل ماژول به چیزی وصل نیست (در دو واحد اصلاح comment شده است).

</div>

<details>
<summary dir="rtl">کد دقیق portها (خط 31 تا 83 در Layer3.v)</summary>

```verilog
module Layer3 
   #(parameter  ADW       = 66,
	 parameter  AIW       = 8,
	 parameter  MIW       = 24,
	 parameter  MW        = 88,
	 parameter  BW        = 74,
	 parameter  DW        = 42,
	 parameter  Precision = 6)
	(input                   Clk,
	 input                   Reset,
	 input                   Init,
	 input                   HLDataSel,
	 input                   Start,
	 input                   LoadMB,
	 input                   ArrayReady_L,
	 input                   ArrayReady_H,
	 input                   DataReady_L,
	 input                   DataReady_H,
	 input      [MIW-1:0]    Range1,
	 input      [MIW-1:0]    Range2,
	 input      [MIW-1:0]    Range3,
	 input      [MIW-1:0]    NRange3Sub,
	 input      [MIW-1:0]    N,
	 input      [MW-1 :0]    M_In_L,
	 input      [BW-1 :0]    B_In_L,
	 input      [MW-1 :0]    M_In_H,
	 input      [BW-1 :0]    B_In_H,
	 input      [ADW-1:0]    InputData_L,
	 input      [ADW-1:0]    InputData_H,
	 input      [ADW-1:0]    MemData_L,
	 input      [ADW-1:0]    MemData_H,
	 input      [AIW-1:0]    WriteAddress_L,
	 input      [AIW-1:0]    WriteAddress_H,
	 input                   Writing_L,
	 input                   Writing_H,
	 input                   Write_L,
	 input                   Write_H,
	 output                  MemBurstReadEn_L,
	 output                  MemBurstReadEn_H,
	 output                  MemSingleWordReadEn_L,
	 output                  MemSingleWordReadEn_H,
	 output     [MIW-1:0]    MemSingleWordAddress_L,
	 output     [MIW-1:0]    MemSingleWordAddress_H,
	 output     [MIW-1:0]    LowBound_L,
	 output     [MIW-1:0]    HighBound_L,
	 output     [MIW-1:0]    LowBound_H,
	 output     [MIW-1:0]    HighBound_H,
	 output     [MIW-1:0]    CorrectedPrediction_L,
	 output     [MIW-1:0]    CorrectedPrediction_H,
	 output     [DW-1:0]     CorrectedArrayData,
	 output reg              RangeViolation,
	 output reg              Corrected
    );
```

</details>

<div dir="rtl">


### دو واحد اصلاح

دو نمونه از `PredictionCorrection_L3`، با اسم‌های `PredictionCorrection_L3_L` و `PredictionCorrection_L3_H`.
هر دو `StartProcess` را از state machine می‌گیرند.

</div>

<details>
<summary dir="rtl">کد دقیق واحد اصلاح L (خط 141 تا 174 در Layer3.v)</summary>

```verilog
PredictionCorrection_L3
	#(.ADW (ADW),
	  .DW  (DW),
	  .AIW (AIW),
	  .MIW (MIW))
	PredictionCorrection_L3_L
	(.Clk                  (Clk),
	 .Reset                (Reset),
	 //.Init                 (Init),
	 .Start                (StartProcess),
	 .ArrayReady           (ArrayReady_L),
	 .DataReady            (DataReady_L),
	 .Range1               (Range1),
	 .Range2               (Range2),
	 .Range3               (Range3),
	 .NRange3Sub           (NRange3Sub),
	 .N                    (N),
	 .InputData            (InputData_L),
	 .Prediction           (Prediction_L),
	 .MemData              (MemData_L),
	 .ArrayData1           (ArrayData1_L),
	 .ArrayReadEn          (ArrayReadEn_L),
	 .ArrayAddress1        (ReadAddress1_L),
	 .CorrectPrediction    (CorrectPrediction_L),
	 .MemBurstReadEn       (MemBurstReadEn_L),
	 .MemSingleWordReadEn  (MemSingleWordReadEn_L),
	 .MemSingleWordAddress (MemSingleWordAddress_L),
	 .Low_Bound            (Low_Bound_L),
	 .High_Bound           (High_Bound_L),
	 .CorrectedPrediction  (CorrectedOutput_L),
	 .CorrectedArrayData   (CorrectedArrayData_L),
	 .RangeViolation       (RangeViolation_L),
	 .Corrected            (CorrectedSig_L)
    );
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق واحد اصلاح H (خط 177 تا 210 در Layer3.v)</summary>

```verilog
PredictionCorrection_L3
	#(.ADW (ADW),
	  .DW  (DW),
	  .AIW (AIW),
	  .MIW (MIW))
	PredictionCorrection_L3_H
	(.Clk                  (Clk),
	 .Reset                (Reset),
	 //.Init                 (Init),
	 .Start                (StartProcess),
	 .ArrayReady           (ArrayReady_H),
	 .DataReady            (DataReady_H),
	 .Range1               (Range1),
	 .Range2               (Range2),
	 .Range3               (Range3),
	 .NRange3Sub           (NRange3Sub),
	 .N                    (N),
	 .InputData            (InputData_H),
	 .Prediction           (Prediction_H),
	 .MemData              (MemData_H),
	 .ArrayData1           (ArrayData1_H),
	 .ArrayReadEn          (ArrayReadEn_H),
	 .ArrayAddress1        (ReadAddress1_H),
	 .CorrectPrediction    (CorrectPrediction_H),
	 .MemBurstReadEn       (MemBurstReadEn_H),
	 .MemSingleWordReadEn  (MemSingleWordReadEn_H),
	 .MemSingleWordAddress (MemSingleWordAddress_H),
	 .Low_Bound            (Low_Bound_H),
	 .High_Bound           (High_Bound_H),
	 .CorrectedPrediction  (CorrectedOutput_H),
	 .CorrectedArrayData   (CorrectedArrayData_H),
	 .RangeViolation       (RangeViolation_H),
	 .Corrected            (CorrectedSig_H)
    );
```

</details>

<div dir="rtl">


### دو buffer

هر buffer یک port دارد. همان port هم برای نوشتن (از DRAM) و هم برای خواندن (جست‌وجو) است.

</div>

<details>
<summary dir="rtl">کد دقیق دو buffer (خط 214 تا 230 در Layer3.v)</summary>

```verilog
Layer3_Array_L Layer3_DS_L(
  .clka  (Clk),
  .ena   (ArrayEn_L),
  .wea   (Write_L),
  .addra (ArrayAddress1_L),
  .dina  (MemData_L),
  .douta (ArrayData1_L)
);

Layer3_Array_H Layer3_DS_H(
  .clka  (Clk),
  .ena   (ArrayEn_H),
  .wea   (Write_H),
  .addra (ArrayAddress1_H),
  .dina  (MemData_H),
  .douta (ArrayData1_H)
);
```

</details>

<div dir="rtl">


کدام address به buffer برسد؟ وقتی `Writing` برابر `1` است، address نوشتن (`WriteAddress`)؛ وگرنه address
جست‌وجو (`ReadAddress1`). buffer وقتی روشن است (`ArrayEn`) که یا در حال نوشتن باشد یا واحد اصلاح بخواهد
بخواند:

</div>

```verilog
assign ArrayAddress1_L = Writing_L ? WriteAddress_L : ReadAddress1_L;
assign ArrayEn_L       = ArrayReadEn_L|Writing_L;
```

<div dir="rtl">

### حدس: ضرب و جمع

مثل layerهای دیگر، با یک فرق کوچک: `M` با یک bit صفر در جلو ضرب می‌شود (`MultIn = {1'b0, M}`). پس
حاصل‌ضرب یک bit پهن‌تر است (`MW+ADW+1` bit).

</div>

<details>
<summary dir="rtl">کد دقیق ضرب و جمع (خط 233 تا 246 در Layer3.v)</summary>

```verilog
assign MultIn_L     = {1'b0,M_L};
assign AdderIn1_L   = {{(BW-ADW-1-Precision){1'b0}},MultResultReg_L[MW+ADW:MW-Precision]};
assign AdderIn2_L   = B_L;
assign Prediction_L = AdderResultReg_L[MIW+Precision-1:Precision];

assign MultIn_H     = {1'b0,M_H};
assign AdderIn1_H   = {{(BW-ADW-1-Precision){1'b0}},MultResultReg_H[MW+ADW:MW-Precision]};
assign AdderIn2_H   = B_H;
assign Prediction_H = AdderResultReg_H[MIW+Precision-1:Precision];

assign MultResult_L            = InputData_L * MultIn_L;
assign MultResult_H            = InputData_H * MultIn_H;
assign {Carry_L,AdderResult_L} = AdderIn1_L  + AdderIn2_L;
assign {Carry_H,AdderResult_H} = AdderIn1_H  + AdderIn2_H;	
```

</details>

<div dir="rtl">


### خروجی‌ها

دو خط مهم‌اند:

- **`CorrectedPrediction_L`:** اگر `HLDataSel = 1` باشد، یا داده‌ی پیدا‌شده در مسیر L با `InputData_L`
  برابر نباشد (`UnEqualData = 1`)، یکی به جواب L اضافه می‌شود. وگرنه همان جواب می‌ماند.
- **`CorrectedArrayData`:** bitهای 65 تا 24 از داده‌ی مسیر H، یعنی 42 bit (`DW = 42`).

مثال: اگر جواب مسیر L عدد 4997 باشد و `UnEqualData = 1`، خروجی 4998 می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق خروجی‌ها (خط 248 تا 261 در Layer3.v)</summary>

```verilog
assign LowBound_L            = Low_Bound_L;
assign HighBound_L           = High_Bound_L;
assign LowBound_H            = Low_Bound_H;
assign HighBound_H           = High_Bound_H;
//assign UnEqualData           = &(InputData_L[ADW-1:MIW]~^CorrectedArrayData_L)? 1'b0 : 1'b1;
assign UnEqualData           = &(InputData_L~^CorrectedArrayData_L)? 1'b0 : 1'b1;
assign CorrectedPrediction_L = (HLDataSel|UnEqualData) ? (CorrectedOutput_L + {{(MIW-1){1'b0}},{1'b1}}) : CorrectedOutput_L;
assign CorrectedPrediction_H = CorrectedOutput_H;
assign ArrayAddress1_L       = Writing_L ? WriteAddress_L : ReadAddress1_L;
assign ArrayAddress1_H       = Writing_H ? WriteAddress_H : ReadAddress1_H;
assign ArrayEn_L             = ArrayReadEn_L|Writing_L;
assign ArrayEn_H             = ArrayReadEn_H|Writing_H;
//assign CorrectedArrayData    = HLDataSel ? CorrectedArrayData_H : CorrectedArrayData_L;
assign CorrectedArrayData    = CorrectedArrayData_H[ADW-1:MIW];
```

</details>

<div dir="rtl">


### registerها

هشت register، همه با یک الگو: با `Reset` صفر می‌شوند، با سیگنال بار (`LoadMR`، `LoadAR` یا `LoadMB`)
مقدار تازه می‌گیرند، و در بقیه‌ی کلاک‌ها همان مقدار را نگه می‌دارند.

- `MultResultReg_L/H` با `LoadMR` (حاصل `M·x`)
- `AdderResultReg_L/H` با `LoadAR` (حاصل `+ B`)
- `M_L/H` و `B_L/H` با `LoadMB` (ضریب‌ها از `Layer2`)

</div>

<details>
<summary dir="rtl">کد دقیق registerها (خط 264 تا 334 در Layer3.v)</summary>

```verilog
always @ (posedge Clk, posedge Reset) begin
if(Reset)
	MultResultReg_L <= {(MW+ADW){1'b0}};
else if(LoadMR)
	MultResultReg_L <= MultResult_L;
else
	MultResultReg_L <= MultResultReg_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	MultResultReg_H <= {(MW+ADW){1'b0}};
else if(LoadMR)
	MultResultReg_H <= MultResult_H;
else
	MultResultReg_H <= MultResultReg_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	AdderResultReg_L <= {BW{1'b0}};
else if(LoadAR)
	AdderResultReg_L <= AdderResult_L;
else
	AdderResultReg_L <= AdderResultReg_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	AdderResultReg_H <= {BW{1'b0}};
else if(LoadAR)
	AdderResultReg_H <= AdderResult_H;
else
	AdderResultReg_H <= AdderResultReg_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	M_L <= {MW{1'b0}};
else if(LoadMB)
	M_L <= M_In_L;
else
	M_L <= M_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	M_H <= {MW{1'b0}};
else if(LoadMB)
	M_H <= M_In_H;
else
	M_H <= M_H;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	B_L <= {BW{1'b0}};
else if(LoadMB)
	B_L <= B_In_L;
else
	B_L <= B_L;
end

always @ (posedge Clk, posedge Reset) begin
if(Reset)
	B_H <= {BW{1'b0}};
else if(LoadMB)
	B_H <= B_In_H;
else
	B_H <= B_H;
end
```

</details>

<div dir="rtl">


### state machine

دو بخش دارد: یک register برای state فعلی (`P_State`)، و یک بلوک که state بعدی (`N_State`) و سیگنال‌های
کنترل را می‌سازد. فهرست سیگنال‌های بلوک دوم `Interrupt` ندارد (در `Layer2` فرق دارد، فصل
[Layer2.v](Layer2.md)).

</div>

<details>
<summary dir="rtl">کد دقیق register state (خط 336 تا 341 در Layer3.v)</summary>

```verilog
always @(posedge Clk, posedge Reset) begin
if(Reset)
	P_State <= 3'b000;
else
	P_State <= N_State;
end
```

</details>

<div dir="rtl">


</div>

<details>
<summary dir="rtl">کد دقیق state machine (خط 343 تا 406 در Layer3.v)</summary>

```verilog
always @ (P_State, CorrectedSig_L, CorrectedSig_H, RangeViolation_L, RangeViolation_H, Start) begin
	{Corrected,RangeViolation,StartProcess,LoadMR,LoadAR} <= {5{1'b0}};
	
	case(P_State)
	3'b000: begin
		if(Start)
			N_State <= 3'b001;
		else
			N_State <= 3'b000;
	end
	3'b001: begin
		LoadMR  <= 1'b1;
		N_State <= 3'b010;
	end
	3'b010: begin
		LoadAR  <= 1'b1;
		N_State <= 3'b011;
	end
	3'b011: begin
		StartProcess <= 1'b1;
		N_State      <= 3'b100;
	end
	3'b100: begin
		if(RangeViolation_L&RangeViolation_H) begin
			RangeViolation <= 1'b1;
			N_State        <= 3'b000;
		end
		else if(RangeViolation_L^RangeViolation_H) begin
			ViolationFlag <= 1'b1;
			N_State       <= 3'b101;
		end
		else if(CorrectedSig_H&CorrectedSig_L) begin
			Corrected <= 1'b1;
			N_State   <= 3'b000;
		end
		else if(CorrectedSig_H^CorrectedSig_L)
			N_State <= 3'b101;
		else
			N_State <= 3'b100;
	end
	3'b101: begin
		if(RangeViolation_L^RangeViolation_H) begin
			RangeViolation <= 1'b1;
			ViolationFlag  <= 1'b0;
			N_State        <= 3'b000;
		end
		else if(CorrectedSig_H^CorrectedSig_L) begin
			if(ViolationFlag) begin
				RangeViolation <= 1'b1;
				ViolationFlag  <= 1'b0;
				N_State        <= 3'b000;
			end
			else begin
				Corrected <= 1'b1;
				N_State   <= 3'b000;
			end
		end
		else
			N_State <= 3'b101;
	end
	default:
		N_State <= 3'b000;
	endcase
end
```

</details>

<div dir="rtl">


## ۶. تنها تغییر: سرِ فایل

۷ خط توضیح در اول فایل اضافه شده است. می‌گوید کد زیر آن همان GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در Layer3.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// Layer3.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own Layer3.v
// (GEMA_Core/ in this repo, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. No other changes.
// The code below this header is identical to GEMA.
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">


**بررسی:** اگر این ۹ خط را حذف کنید و پایان خط‌های `GEMA_Core/Layer3.v` را از CRLF به LF تبدیل کنید، دو
فایل یکی هستند (با `diff` بررسی شد).

</div>
