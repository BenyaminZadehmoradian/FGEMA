<div dir="rtl">

# ساخت FGEMA روی FPGA: `MC_Pins.v`، `MC_Pins.ucf`، `build.sh` و `impl/ip/`

**در یک جمله:** این فایل‌ها کد Verilog را به یک طرح واقعی روی تراشه‌ی `xc7k410t-3-fbg900` تبدیل می‌کنند:
با ISE 14.7 و پنج ابزار پشت سر هم (XST، NGDBuild، MAP، PAR و TRCE).

- فایل اصلی GEMA: معادل ندارد. این فایل‌ها کد تازه‌ی FGEMA هستند.
- فایل‌های FGEMA: [`impl/MC_Pins.v`](../impl/MC_Pins.v)، [`impl/MC_Pins.ucf`](../impl/MC_Pins.ucf)،
  [`impl/build.sh`](../impl/build.sh) و پوشه‌ی [`impl/ip/`](../impl/ip/)
- تعداد تغییر: صفر. کد تازه است، پس علامت `MCGEMA CHANGE` ندارد.
- آزمایش همین طرح در شبیه‌سازی، در فصل [Simulation](Simulation.md) آمده است.

## ۱. «ساخت روی FPGA» یعنی چه؟

FPGA تراشه‌ای است پر از قطعه‌های کوچک و خالی: LUT، register، DSP و BRAM. کد Verilog فقط یک **دستور ساخت**
است. باید یک نفر بگوید هر قطعه چه کار کند و کجای تراشه بنشیند.

مثل ساختن یک خانه از روی نقشه:

1. **XST** نقشه را می‌خواند و فهرست مصالح می‌سازد (چه gateهایی لازم است). خروجی: `top.ngc`.
2. **NGDBuild** همه‌ی تکه‌ها را کنار هم می‌گذارد. memoryهای آماده (`.ngc`) و قیدها (`.ucf`) هم اینجا اضافه
   می‌شوند.
3. **MAP** تصمیم می‌گیرد هر تکه در کدام نوع قطعه‌ی تراشه برود.
4. **PAR** جای دقیق هر قطعه را انتخاب می‌کند (place) و سیم‌ها را می‌کشد (route).
5. **TRCE** زمان‌بندی را بررسی می‌کند: آیا سیگنال‌ها در یک کلاک به مقصد می‌رسند؟

![flow](fig/Build/fig_flow.svg)

اسکریپت `build.sh` همین پنج قدم را با گزینه‌های ثابت اجرا می‌کند.

## ۲. `MC_Pins.v`: هر سیم به یک پایه

### کارش چیست؟

`MC_Top` ورودی و خروجی دارد، ولی یک تراشه‌ی واقعی فقط **پایه** (pin) دارد. `MC_Pins` لایه‌ی نازکی دور
`MC_Top` است که هر port آن را مستقیم به یک پایه‌ی بسته‌ی تراشه وصل می‌کند.

- هیچ منطقی اضافه نمی‌کند. فقط یک instance از `MC_Top` دارد، به اسم `Top`.
- با `FEEDW=1`، روی هم **466** پایه دارد. این عدد در توضیح بالای فایل آمده است.
- چون هر سیگنال به یک پایه‌ی واقعی می‌رسد، ابزارها IOB واقعی می‌بینند و UCF می‌تواند آن را قید بزند.

![pins](fig/Build/fig_pins.svg)

### parameterها

| parameter | پیش‌فرض | معنی |
|---|---|---|
| `NC` | `4` | تعداد هسته‌های GEMA |
| `POOL` | `1` | نحوه‌ی تقسیم دو کانال DRAM بین هسته‌ها (به `MC_Top` می‌رود) |
| `FEEDW` | `1` | چند chunk در هر انتقال feed |
| `RIDW` | فرمول | عرض شماره‌ی هسته در `ResultCore` |

فرمول `RIDW` همان فرمول `MC_Top` است:

</div>

```verilog
parameter RIDW = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4
```

<div dir="rtl">

مثال: با `NC = 4`، شرط `NC < 4` غلط است و `NC < 8` درست. پس `RIDW = 3`.

`build.sh` مقدارهای `NC=4` و `POOL=1` را صریح به XST می‌دهد (`-generics`).

### portها، گروه به گروه

| گروه | ورودی | خروجی |
|---|---|---|
| کلاک و reset | `Clk`، `Reset` | |
| پیکربندی | `NumOfReads[31:0]`، `NumOfChunks[7:0]`، `NInvalidBits[4:0]`، `CfgValid`، `ErrorAck` | `CfgReady`، `ConfigError` |
| ورود readها | `FillValid`، `FillData[41:0]` | `FillReady` |
| جواب‌ها | `ResultReady` | `ResultCore[2:0]`، `ResultChunks[7:0]`، `ResultLow[23:0]`، `ResultHigh[23:0]`، `ResultTrue`، `ResultFalse`، `ResultValid`، `ResultId[15:0]` |
| DRAM ژنوم (L و H) | `GenomeData_*[65:0]`، `GenomeReady_*` | `GenomeAddress_*[24:0]`، `GenomeRead_*` |
| burst (L و H) | | `Burst_*`، `BurstEnd_*`، `FirstWord_*` |
| جدول TI (L و H) | `TIData_*[23:0]`، `TIReady_*` | `TIAddress_*[23:0]`، `TIRead_*` |

`*` یعنی دو نسخه: یکی با `_L` و یکی با `_H`.

جمع پایه‌ها (با `NC = 4` و `FEEDW = 1`):

- ورودی‌ها: `1+1+32+8+5+1+1+1+42+1` (کنترل، پیکربندی، feed و `ResultReady`) برابر 93،
  به‌اضافه‌ی `2 × (66+1)` برای DRAM و `2 × (24+1)` برای TI. یعنی `93 + 134 + 50 = 277`.
- خروجی‌ها: `3` (پیکربندی و feed)، `3+8+24+24+3+16 = 78` (جواب)، `6` (burst)، `2 × 26` (آدرس DRAM) و
  `2 × 25` (آدرس TI). یعنی `3 + 78 + 6 + 52 + 50 = 189`.
- روی هم: `277 + 189 = 466`.

</div>

<details>
<summary dir="rtl">کد دقیق parameterها و portها (خط 37 تا 85 در MC_Pins.v)</summary>

```verilog
module MC_Pins
	#(parameter NC    = 4,
	  parameter POOL  = 1,
	  parameter FEEDW = 1,
	  parameter RIDW  = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4)
	 (input                   Clk,
	  input                   Reset,
	  input      [31:0]       NumOfReads,
	  input      [7:0]        NumOfChunks,
	  input      [4:0]        NInvalidBits,
	  input                   CfgValid,
	  output                  CfgReady,
	  output                  ConfigError,
	  input                   ErrorAck,
	  input                   FillValid,
	  input      [FEEDW*42-1:0] FillData,
	  output                  FillReady,
	  output     [RIDW-1:0]   ResultCore,
	  output     [7:0]        ResultChunks,
	  output     [23:0]       ResultLow,
	  output     [23:0]       ResultHigh,
	  output                  ResultTrue,
	  output                  ResultFalse,
	  output                  ResultValid,
	  input                   ResultReady,
	  output     [15:0]       ResultId,
	  output                  Burst_L,
	  output                  BurstEnd_L,
	  output                  FirstWord_L,
	  output                  Burst_H,
	  output                  BurstEnd_H,
	  output                  FirstWord_H,
	  output     [24:0]       GenomeAddress_L,
	  output                  GenomeRead_L,
	  input      [65:0]       GenomeData_L,
	  input                   GenomeReady_L,
	  output     [24:0]       GenomeAddress_H,
	  output                  GenomeRead_H,
	  input      [65:0]       GenomeData_H,
	  input                   GenomeReady_H,
	  output     [23:0]       TIAddress_L,
	  output                  TIRead_L,
	  input      [23:0]       TIData_L,
	  input                   TIReady_L,
	  output     [23:0]       TIAddress_H,
	  output                  TIRead_H,
	  input      [23:0]       TIData_H,
	  input                   TIReady_H
    );
```

</details>

<div dir="rtl">

### چه چیزهایی به پایه نمی‌رسند؟

توضیح بالای فایل این‌ها را فهرست کرده است:

1. **`N`** (اندازه‌ی index): به پایه نمی‌رود. همیشه ثابت `24'd9999999` است، چون اندازه‌ی index را
   ساختمان‌داده‌ها تعیین می‌کنند، نه یک run.
2. **`BufferEnded`**: به `0` بسته شده است، همان‌طور که testbench آن را می‌بندد.
3. **خروجی‌های debug هر هسته** (مثل `OutLow_v`): اگر ماکروی `MCGEMA_NO_DEBUG_PORTS` تعریف شود، اصلاً port
   نیستند. `build.sh` این ماکرو را تعریف می‌کند.
4. **`BufferSelect` و جزئیات خطا** (`ErrorValid`، `ErrorChunks`، `ErrorDepth`، `ErrorResultCount`،
   `ConfigErrorCode`): به سیم‌هایی می‌روند که به هیچ جا وصل نیستند. ولی خود `ConfigError` روی پایه مانده است تا
   اگر طول read رد شد، دیده شود.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌های بدون پایه (خط 87 تا 93 در MC_Pins.v)</summary>

```verilog
// observability outputs that do not go to pins
wire [NC-1:0] BufferSelect;
wire [1:0]    ConfigErrorCode;
wire          ErrorValid;
wire [7:0]    ErrorChunks;
wire [7:0]    ErrorDepth;
wire [31:0]   ErrorResultCount;
```

</details>

<div dir="rtl">

### اتصال به `MC_Top`

همه‌ی فایل همین یک instance است. هر port با همان اسم به port هم‌نام `MC_Top` می‌رود. فقط `N` و
`BufferEnded` مقدار ثابت می‌گیرند.

اسم instance مهم است: `Top`. فایل UCF هسته‌ها را با مسیر `Top/cores[0].core` پیدا می‌کند. `cores` اسم
`generate` داخل `MC_Top` است و `core` اسم هر `LISA`.

</div>

<details>
<summary dir="rtl">کد دقیق instance از MC_Top (خط 95 تا 151 در MC_Pins.v)</summary>

```verilog
MC_Top
	#(.NC    (NC),
	  .POOL  (POOL),
	  .FEEDW (FEEDW))
	  Top
	 (.Clk              (Clk),
	  .Reset            (Reset),
	  .N                (24'd9999999),
	  .NumOfReads       (NumOfReads),
	  .NumOfChunks      (NumOfChunks),
	  .NInvalidBits     (NInvalidBits),
	  .FillValid        (FillValid),
	  .FillData         (FillData),
	  .FillReady        (FillReady),
	  .BufferEnded      ({NC{1'b0}}),
	  .BufferSelect     (BufferSelect),
	  .CfgValid         (CfgValid),
	  .CfgReady         (CfgReady),
	  .ConfigError      (ConfigError),
	  .ConfigErrorCode  (ConfigErrorCode),
	  .ErrorValid       (ErrorValid),
	  .ErrorAck         (ErrorAck),
	  .ErrorChunks      (ErrorChunks),
	  .ErrorDepth       (ErrorDepth),
	  .ErrorResultCount (ErrorResultCount),
	  .ResultCore       (ResultCore),
	  .ResultChunks     (ResultChunks),
	  .ResultLow        (ResultLow),
	  .ResultHigh       (ResultHigh),
	  .ResultTrue       (ResultTrue),
	  .ResultFalse      (ResultFalse),
	  .ResultValid      (ResultValid),
	  .ResultReady      (ResultReady),
	  .ResultId         (ResultId),
	  .Burst_L          (Burst_L),
	  .BurstEnd_L       (BurstEnd_L),
	  .FirstWord_L      (FirstWord_L),
	  .Burst_H          (Burst_H),
	  .BurstEnd_H       (BurstEnd_H),
	  .FirstWord_H      (FirstWord_H),
	  .GenomeAddress_L  (GenomeAddress_L),
	  .GenomeRead_L     (GenomeRead_L),
	  .GenomeData_L     (GenomeData_L),
	  .GenomeReady_L    (GenomeReady_L),
	  .GenomeAddress_H  (GenomeAddress_H),
	  .GenomeRead_H     (GenomeRead_H),
	  .GenomeData_H     (GenomeData_H),
	  .GenomeReady_H    (GenomeReady_H),
	  .TIAddress_L      (TIAddress_L),
	  .TIRead_L         (TIRead_L),
	  .TIData_L         (TIData_L),
	  .TIReady_L        (TIReady_L),
	  .TIAddress_H      (TIAddress_H),
	  .TIRead_H         (TIRead_H),
	  .TIData_H         (TIData_H),
	  .TIReady_H        (TIReady_H)
    );
```

</details>

<div dir="rtl">

## ۳. `impl/ip/`: memoryهای جعبه‌سیاه

### این ۱۱ فایل چه هستند؟

جدول‌های GEMA (ضریب‌های `M` و `B` و ساختمان‌داده‌ی هر layer) در memoryهای آماده‌ی Xilinx هستند. این
memoryها با CoreGen ساخته شده‌اند. هر کدام در `impl/ip/` دو فایل دارد:

- **`X.v`**: فقط portها. داخلش هیچ منطقی نیست.
- **`X.ngc`**: خود memory به‌صورت netlist آماده، همراه با محتوایش.

مثل یک پریز و دستگاهی که بعداً به آن وصل می‌شود: XST فقط پریز را می‌بیند و آن را **جعبه‌سیاه** (black box)
نگه می‌دارد. بعد از XST، دستگاه واقعی (`.ngc`) در همان جا قرار می‌گیرد. گزینه‌ی `-read_cores YES` در XST
همین را می‌خواهد.

برای شبیه‌سازی از این stubها استفاده نمی‌شود. آنجا مدل رفتاری کامل در `sim/ip/` است (فصل
[Simulation](Simulation.md)).

| memory | portها | آدرس | داده | کجا استفاده می‌شود |
|---|---|---|---|---|
| `Layer0_DataStructure` | دو port خواندنی | 9 بیت | 66 بیت | `MC_Top` (مشترک) |
| `Layer1_Coeff_M` | دو port خواندنی | 9 بیت | 88 بیت | `MC_Top` (مشترک) |
| `Layer1_Coeff_B` | دو port خواندنی | 9 بیت | 61 بیت | `MC_Top` (مشترک) |
| `Layer1_DataStructure` | دو port خواندنی | 13 بیت | 66 بیت | `MC_Top` (مشترک) |
| `Layer2_Coeff_M` | دو port خواندنی | 13 بیت | 88 بیت | `MC_Top` (مشترک) |
| `Layer2_Coeff_B` | دو port خواندنی | 13 بیت | 67 بیت | `MC_Top` (مشترک) |
| `Layer2_DataStructure` | دو port خواندنی | 17 بیت | 66 بیت | `MC_Top` (مشترک) |
| `Layer3_Coeff_M` | دو port خواندنی | 17 بیت | 88 بیت | `MC_Top` (مشترک) |
| `Layer3_Coeff_B` | دو port خواندنی | 17 بیت | 74 بیت | `MC_Top` (مشترک) |
| `Layer3_Array_L` | یک port با نوشتن (`wea`، `dina`) | 8 بیت | 66 بیت | داخل `Layer3.v` هر هسته |
| `Layer3_Array_H` | یک port با نوشتن (`wea`، `dina`) | 8 بیت | 66 بیت | داخل `Layer3.v` هر هسته |

دو نکته:

- ۹ memory اول هر کدام **یک بار** در `MC_Top` ساخته می‌شوند و همه‌ی هسته‌ها از آن‌ها می‌خوانند. port A برای
  مسیر L است و port B برای مسیر H.
- دو memory آخر memory خواندنیِ تنها نیستند. `Layer3.v` داده‌ای را که از DRAM می‌آید (`MemData_L` و
  `MemData_H`) در آن‌ها می‌نویسد. هر هسته نسخه‌ی خودش را دارد.

مثال stub یک memory دو-portی:

</div>

<details>
<summary dir="rtl">کد دقیق Layer0_DataStructure.v (خط 1 تا 26)</summary>

```verilog
`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer0_DataStructure: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer0_DataStructure.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer0_DataStructure.v.

module Layer0_DataStructure(
  clka,
  ena,
  addra,
  douta,
  clkb,
  enb,
  addrb,
  doutb
);

input clka;
input ena;
input [8 : 0] addra;
output [65 : 0] douta;
input clkb;
input enb;
input [8 : 0] addrb;
output [65 : 0] doutb;

endmodule
```

</details>

<div dir="rtl">

و stub یک memory یک-portی با نوشتن:

</div>

<details>
<summary dir="rtl">کد دقیق Layer3_Array_H.v (خط 1 تا 22)</summary>

```verilog
`timescale 1ns/1ps
// Synthesis stub of the CoreGen ROM Layer3_Array_H: ports only. XST keeps it as a
// black box and fills it from impl/ip/Layer3_Array_H.ngc (-read_cores YES).
// The behavioural model for simulation is sim/ip/Layer3_Array_H.v.

module Layer3_Array_H(
  clka,
  ena,
  wea,
  addra,
  dina,
  douta
);

input clka;
input ena;
input [0 : 0] wea;
input [7 : 0] addra;
input [65 : 0] dina;
output [65 : 0] douta;

endmodule
```

</details>

<div dir="rtl">

## ۴. `MC_Pins.ucf`: قیدها

UCF به ابزارها می‌گوید طرح باید چه شرط‌هایی را رعایت کند. توضیح اول فایل می‌گوید این همان فایل قید ساخت
100 MHz با `NC = 4` و seed برابر 3 است.

### کلاک

</div>

<details>
<summary dir="rtl">کد دقیق قید کلاک (خط 1 تا 9 در MC_Pins.ucf)</summary>

```text
# MC_Pins.ucf -- the exact constraint file of the reported 100 MHz FGEMA build
# (NC=4, MAP seed 3): one 10 ns clock period, the clock on a clock-capable pin,
# LVCMOS18 on every pin (no other pin placement: there is no board), and two
# placement regions, one per pair of cores (cores 0-1 bottom half, 2-3 top half).
# The regions are written for NC=4.
NET "Clk" TNM_NET = "TN_Clk";
TIMESPEC TS_Clk = PERIOD "TN_Clk" 10.0 ns HIGH 50 %;
NET "Clk" LOC = "AD23";   # IO_L12P_T1_MRCC_12
NET "Clk" IOSTANDARD = LVCMOS18;
```

</details>

<div dir="rtl">

- `PERIOD ... 10.0 ns`: هر کلاک 10 نانوثانیه است، یعنی 100 MHz. TRCE بررسی می‌کند که هر مسیر در این زمان
  تمام شود.
- `LOC = "AD23"`: پایه‌ی کلاک. comment کنار آن می‌گوید `MRCC` است، یعنی پایه‌ای که برای کلاک ساخته شده است.

### استاندارد پایه‌ها

همه‌ی پایه‌ها `LVCMOS18` هستند (1.8 ولت). جای دیگر پایه‌ها مشخص نشده است، چون بُردی در کار نیست و ابزار
خودش جایشان را انتخاب می‌کند. `<*>` یعنی همه‌ی بیت‌های یک bus.

</div>

<details>
<summary dir="rtl">کد دقیق استاندارد پایه‌ها (خط 10 تا 51 در MC_Pins.ucf)</summary>

```text
NET "Reset" IOSTANDARD = LVCMOS18;
NET "NumOfReads<*>" IOSTANDARD = LVCMOS18;
NET "NumOfChunks<*>" IOSTANDARD = LVCMOS18;
NET "NInvalidBits<*>" IOSTANDARD = LVCMOS18;
NET "CfgValid" IOSTANDARD = LVCMOS18;
NET "CfgReady" IOSTANDARD = LVCMOS18;
NET "ConfigError" IOSTANDARD = LVCMOS18;
NET "ErrorAck" IOSTANDARD = LVCMOS18;
NET "FillValid" IOSTANDARD = LVCMOS18;
NET "FillData<*>" IOSTANDARD = LVCMOS18;
NET "FillReady" IOSTANDARD = LVCMOS18;
NET "ResultCore<*>" IOSTANDARD = LVCMOS18;
NET "ResultChunks<*>" IOSTANDARD = LVCMOS18;
NET "ResultLow<*>" IOSTANDARD = LVCMOS18;
NET "ResultHigh<*>" IOSTANDARD = LVCMOS18;
NET "ResultTrue" IOSTANDARD = LVCMOS18;
NET "ResultFalse" IOSTANDARD = LVCMOS18;
NET "ResultValid" IOSTANDARD = LVCMOS18;
NET "ResultReady" IOSTANDARD = LVCMOS18;
NET "ResultId<*>" IOSTANDARD = LVCMOS18;
NET "Burst_L" IOSTANDARD = LVCMOS18;
NET "BurstEnd_L" IOSTANDARD = LVCMOS18;
NET "FirstWord_L" IOSTANDARD = LVCMOS18;
NET "Burst_H" IOSTANDARD = LVCMOS18;
NET "BurstEnd_H" IOSTANDARD = LVCMOS18;
NET "FirstWord_H" IOSTANDARD = LVCMOS18;
NET "GenomeAddress_L<*>" IOSTANDARD = LVCMOS18;
NET "GenomeRead_L" IOSTANDARD = LVCMOS18;
NET "GenomeData_L<*>" IOSTANDARD = LVCMOS18;
NET "GenomeReady_L" IOSTANDARD = LVCMOS18;
NET "GenomeAddress_H<*>" IOSTANDARD = LVCMOS18;
NET "GenomeRead_H" IOSTANDARD = LVCMOS18;
NET "GenomeData_H<*>" IOSTANDARD = LVCMOS18;
NET "GenomeReady_H" IOSTANDARD = LVCMOS18;
NET "TIAddress_L<*>" IOSTANDARD = LVCMOS18;
NET "TIRead_L" IOSTANDARD = LVCMOS18;
NET "TIData_L<*>" IOSTANDARD = LVCMOS18;
NET "TIReady_L" IOSTANDARD = LVCMOS18;
NET "TIAddress_H<*>" IOSTANDARD = LVCMOS18;
NET "TIRead_H" IOSTANDARD = LVCMOS18;
NET "TIData_H<*>" IOSTANDARD = LVCMOS18;
NET "TIReady_H" IOSTANDARD = LVCMOS18;
```

</details>

<div dir="rtl">

### دو ناحیه‌ی جاگذاری (`AREA_GROUP`)

UCF هسته‌ها را دو به دو در دو نیمه‌ی تراشه می‌گذارد. مثل دو اتاق: هسته‌های 0 و 1 در اتاق پایین، هسته‌های
2 و 3 در اتاق بالا. این‌طوری هر هسته تکه‌هایش را نزدیک هم نگه می‌دارد.

| ناحیه | هسته‌ها | SLICE | DSP48 | RAMB36 | RAMB18 |
|---|---|---|---|---|---|
| `AG_slot0` | 0 و 1 | `X36Y0:X161Y174` | `X0Y0:X10Y69` | `X0Y0:X9Y34` | `X0Y0:X9Y69` |
| `AG_slot1` | 2 و 3 | `X36Y175:X161Y349` | `X0Y70:X10Y139` | `X0Y35:X9Y69` | `X0Y70:X9Y139` |

فقط `Top/cores[i].core` در این ناحیه‌ها قرار می‌گیرد. بقیه‌ی `MC_Top` (مثلاً memoryهای مشترک و
arbiterها) در هیچ ناحیه‌ای قید نخورده‌اند. توضیح فایل می‌گوید این ناحیه‌ها برای `NC = 4` نوشته شده‌اند.

![regions](fig/Build/fig_regions.svg)

</div>

<details>
<summary dir="rtl">کد دقیق دو ناحیه (خط 53 تا 64 در MC_Pins.ucf)</summary>

```text
INST "Top/cores[0].core" AREA_GROUP = "AG_slot0";
INST "Top/cores[1].core" AREA_GROUP = "AG_slot0";
AREA_GROUP "AG_slot0" RANGE = SLICE_X36Y0:SLICE_X161Y174;
AREA_GROUP "AG_slot0" RANGE = DSP48_X0Y0:DSP48_X10Y69;
AREA_GROUP "AG_slot0" RANGE = RAMB36_X0Y0:RAMB36_X9Y34;
AREA_GROUP "AG_slot0" RANGE = RAMB18_X0Y0:RAMB18_X9Y69;
INST "Top/cores[2].core" AREA_GROUP = "AG_slot1";
INST "Top/cores[3].core" AREA_GROUP = "AG_slot1";
AREA_GROUP "AG_slot1" RANGE = SLICE_X36Y175:SLICE_X161Y349;
AREA_GROUP "AG_slot1" RANGE = DSP48_X0Y70:DSP48_X10Y139;
AREA_GROUP "AG_slot1" RANGE = RAMB36_X0Y35:RAMB36_X9Y69;
AREA_GROUP "AG_slot1" RANGE = RAMB18_X0Y70:RAMB18_X9Y139;
```

</details>

<div dir="rtl">

## ۵. `build.sh`: قدم به قدم

### طرز استفاده

</div>

```text
./impl/build.sh [SEED] [UCF]
```

<div dir="rtl">

- `SEED`: عدد seed برای MAP، از 1 تا 100. پیش‌فرض: `3`.
- `UCF`: فایل قید. پیش‌فرض: `impl/MC_Pins.ucf`.
- خروجی در پوشه‌ی `impl_s<SEED>_<ucf>/` کنار repo ساخته می‌شود. مثلاً با پیش‌فرض‌ها: `impl_s3_MC_Pins/`.
- ISE 14.7 باید در `/opt/Xilinx/14.7/ISE_DS` باشد. اگر جای دیگری است، خط `ISE=` را عوض کنید.

seed چیست؟ MAP برای جاگذاری از یک نقطه‌ی شروع تصادفی استفاده می‌کند. seed آن نقطه‌ی شروع را ثابت می‌کند تا
هر بار همان نتیجه بیاید. seed دیگر یعنی یک جاگذاری دیگر.

</div>

<details>
<summary dir="rtl">کد دقیق سرِ اسکریپت و ورودی‌ها (خط 1 تا 20 در build.sh)</summary>

```bash
#!/usr/bin/env bash
# build.sh -- pinned implementation of FGEMA (NC = 4) on xc7k410t-3-fbg900, ISE 14.7.
#
#   ./impl/build.sh [SEED] [UCF]
#     SEED  MAP placement seed (cost table), 1..100  (default 3: the reported run)
#     UCF   constraint file  (default impl/MC_Pins.ucf: clock period, pin standard
#           and the two placement regions of the reported run)
#
# Top: impl/MC_Pins.v, MC_Top's functional interface wired straight to package
# pins. The macro MCGEMA_NO_DEBUG_PORTS removes MC_Top's debug outputs from its
# port list. Flow: XST -> NGDBuild -> MAP -> PAR -> TRCE, with the options of the
# reported run. Output goes to impl_s<SEED>_<ucf>/ in the package root.
# Needs ISE 14.7 at /opt/Xilinx/14.7/ISE_DS (edit ISE= below otherwise).
set -euo pipefail
ISE=/opt/Xilinx/14.7/ISE_DS/settings64.sh
PART=xc7k410t-3-fbg900
SEED=${1:-3}
ROOT=$(cd "$(dirname "$0")/.." && pwd)
UCF=$(readlink -f "${2:-$ROOT/impl/MC_Pins.ucf}")
OUT=$ROOT/impl_s${SEED}_$(basename "$UCF" .ucf)
```

</details>

<div dir="rtl">

### قدم ۱: آماده کردن پوشه

1. پوشه‌ی خروجی پاک و دوباره ساخته می‌شود (`rm -rf` و `mkdir -p`).
2. همه‌ی `rtl/*.v` و `impl/MC_Pins.v` کپی می‌شوند.
3. stubهای `impl/ip/*.v` کپی می‌شوند، و `impl/ip/*.ngc` هم در `ipcore_dir/` و هم در خود پوشه.
4. UCF با اسم `top.ucf` کپی می‌شود.
5. فایل `top.prj` ساخته می‌شود: فهرست همه‌ی فایل‌های `.v`، به ترتیب الفبا.

</div>

<details>
<summary dir="rtl">کد دقیق آماده کردن پوشه (خط 21 تا 32 در build.sh)</summary>

```bash
rm -rf "$OUT" && mkdir -p "$OUT/ipcore_dir" "$OUT/xst/projnav.tmp"
cd "$OUT"

cp "$ROOT"/rtl/*.v "$ROOT"/impl/MC_Pins.v .
# Port-only stubs of the 11 ROM IP cores: XST needs their module headers and
# keeps them as black boxes; the netlists come from the .ngc files
# (-read_cores YES). The behavioural models for simulation are in sim/ip/.
cp "$ROOT"/impl/ip/*.v .
cp "$ROOT"/impl/ip/*.ngc ipcore_dir/
cp "$ROOT"/impl/ip/*.ngc .
cp "$UCF" top.ucf
for f in $(ls *.v | LC_ALL=C sort); do echo "verilog work \"$f\""; done > top.prj
```

</details>

<div dir="rtl">

### قدم ۲: گزینه‌های XST

فایل `top.xst` گزینه‌های XST را نگه می‌دارد. مهم‌ترین‌ها:

| گزینه | معنی |
|---|---|
| `-p xc7k410t-3-fbg900` | تراشه‌ی هدف |
| `-top MC_Pins` | ماژول بالایی |
| `-opt_mode Speed`، `-opt_level 1` | بهینه‌سازی برای سرعت |
| `-read_cores YES`، `-sd {"ipcore_dir"}` | memoryهای جعبه‌سیاه را از `.ngc`های پوشه‌ی `ipcore_dir` بخوان |
| `-generics {NC=4 POOL=1}` | مقدار parameterهای `MC_Pins` |
| `-iobuf YES` | برای هر port بالایی buffer ورودی/خروجی بگذار (همان IOBها) |
| `-use_dsp48 Auto` | XST خودش تصمیم بگیرد کجا DSP بگذارد |
| `-ram_extract Yes`، `-rom_extract Yes` | memoryهای نوشته‌شده در Verilog را به RAM و ROM تبدیل کن |
| `-keep_hierarchy soft` | مرز ماژول‌ها را تا حد امکان نگه دار |
| `-define {MCGEMA_NO_DEBUG_PORTS}` | portهای debug در `MC_Top` ساخته نشوند |

</div>

<details>
<summary dir="rtl">کد دقیق فایل top.xst (خط 33 تا 53 در build.sh)</summary>

```bash
cat > top.xst <<EOF
set -tmpdir "xst/projnav.tmp"
set -xsthdpdir "xst"
run
-ifn top.prj
-ofn top
-ofmt NGC
-p $PART
-top MC_Pins
-opt_mode Speed
-opt_level 1
-read_cores YES
-sd {"ipcore_dir"}
-generics {NC=4 POOL=1}
-iobuf YES
-use_dsp48 Auto
-ram_extract Yes
-rom_extract Yes
-keep_hierarchy soft
-define {MCGEMA_NO_DEBUG_PORTS}
EOF
```

</details>

<div dir="rtl">

### قدم ۳: اجرای پنج ابزار

تابع کوچک `run` هر بار تنظیمات ISE را `source` می‌کند و یک ابزار را اجرا می‌کند. log هر ابزار در فایل
خودش می‌ماند (مثلاً `xst.log` و `map.log`). چون اسکریپت `set -euo pipefail` دارد، اگر یکی خطا بدهد، بقیه
اجرا نمی‌شوند.

- **NGDBuild** با `-uc top.ucf` قیدها را می‌خواند و `top.ngd` می‌سازد.
- **MAP** با `-t $SEED` seed را می‌گیرد. `-ol high` یعنی تلاش زیاد. چند بهینه‌سازی خاموش است، مثل
  `-logic_opt off`، `-register_duplication off`، `-global_opt off` و `-mt off` (بدون چند-thread).
  این‌ها همان گزینه‌های run گزارش‌شده هستند.
- **PAR** هم با `-ol high` اجرا می‌شود و `top.ncd` را می‌سازد.
- **TRCE** گزارش زمان‌بندی `top.twr` را می‌نویسد.

</div>

<details>
<summary dir="rtl">کد دقیق اجرای ابزارها (خط 55 تا 60 در build.sh)</summary>

```bash
run() { echo "== $1"; shift; bash -c "source $ISE >/dev/null && $*" ; }
run XST      "xst -intstyle ise -ifn top.xst -ofn top.syr > xst.log 2>&1"
run NGDBuild "ngdbuild -intstyle ise -dd _ngo -nt timestamp -uc top.ucf -p $PART top.ngc top.ngd > ngdbuild.log 2>&1"
run MAP      "map -intstyle ise -p $PART -w -ol high -t $SEED -xt 0 -detail -logic_opt off -register_duplication off -global_opt off -r 4 -mt off -ir off -pr off -lc off -power off -o top_map.ncd top.ngd top.pcf > map.log 2>&1"
run PAR      "par -w -intstyle ise -ol high -mt off top_map.ncd top.ncd top.pcf > par.log 2>&1"
run TRCE     "trce -intstyle ise -v 3 -s 3 -n 3 -fastpaths -xml top.twx top.ncd -o top.twr top.pcf > trce.log 2>&1"
```

</details>

<div dir="rtl">

### قدم ۴: خلاصه

در آخر چند خط از گزارش‌ها چاپ می‌شود:

- از `top_map.mrp`: تعداد IOB، register، LUT، slice، BRAM و DSP.
- از `top.twr`: کمترین دوره‌ی کلاک، بیشترین فرکانس و خطاهای زمان‌بندی.

</div>

<details>
<summary dir="rtl">کد دقیق خلاصه‌ی آخر (خط 62 تا 65 در build.sh)</summary>

```bash
echo
grep -E "Number of bonded IOBs|Number of Slice Registers|Number of Slice LUTs|Number of occupied Slices|RAMB36E1/FIFO36E1s|RAMB18E1/FIFO18E1s|Number of DSP48E1s" top_map.mrp | tr -s ' '
grep -E "Minimum period:|Maximum frequency|Timing errors|constraint.*not met" top.twr | head -4
echo "reports: $OUT/top_map.mrp (resources), $OUT/top.par and $OUT/top.twr (timing)"
```

</details>

<div dir="rtl">

## ۶. خلاصه

1. `MC_Pins.v` هر port از `MC_Top` را به یک پایه می‌برد (466 پایه) و منطقی اضافه نمی‌کند.
2. `impl/ip/` برای هر memory یک stub (فقط port) و یک netlist آماده (`.ngc`) دارد.
3. `MC_Pins.ucf` کلاک 10 ns، استاندارد `LVCMOS18` و دو ناحیه برای هسته‌ها را تعیین می‌کند.
4. `build.sh` پنج ابزار ISE را با گزینه‌های ثابت اجرا می‌کند و خلاصه‌ی منابع و زمان‌بندی را چاپ می‌کند.

این فصل عدد منابع یا فرکانس به‌دست‌آمده را نمی‌آورد. آن عددها در گزارش‌هایی هستند که `build.sh` می‌سازد،
نه در خود کد.

</div>
