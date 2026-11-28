<div dir="rtl">

# `MC_Top.v`: نقشه‌ی کل لایه‌ی مدیریت FGEMA

**در یک جمله:** `MC_Top` چند هسته‌ی GEMA (`LISA`) را کنار هم می‌گذارد، memoryهای layer 0 تا 2 را بین
آن‌ها مشترک می‌کند، و readها را به هسته‌ها و جواب‌ها را به بیرون می‌رساند.

- فایل اصلی GEMA: ندارد. این فایل کد تازه‌ی FGEMA است (به سبک کد GEMA نوشته شده).
- فایل FGEMA: [`rtl/MC_Top.v`](../rtl/MC_Top.v) (۱۳۹۲ خط)
- علامت `MCGEMA CHANGE` ندارد، چون فایل GEMA نیست. به‌جایش هر بخش را یکی‌یکی توضیح می‌دهیم.
- اول فصل [LISA.v](LISA.md) را بخوانید: memory مشترک، صبر (`Interrupt`) و خبر (`ip_start` و `ip_end`)
  آنجا توضیح داده شده‌اند.

## ۱. `MC_Top` چه کار می‌کند؟

یک آشپزخانه را تصور کنید با چند آشپز (هسته‌ها). هر آشپز وسایل خودش را دارد، ولی **یک** یخچال مشترک
هست (memoryهای layer). یک نفر سفارش‌ها را بین آشپزها پخش می‌کند، یک نفر نوبت یخچال را می‌دهد، و یک نفر
غذاهای آماده را به ترتیب بیرون می‌برد.

`MC_Top` خودش تقریباً هیچ کاری نمی‌کند. فقط این آدم‌ها (ماژول‌های `MC_*`) را به هم وصل می‌کند و چند
register کوچک خودش را دارد.

![map](fig/MC_Top/fig_map.svg)

ماژول‌هایی که داخل `MC_Top` هستند:

| ماژول | تعداد | کار |
|---|---|---|
| `LISA` | `NC` | خود هسته‌ی GEMA |
| `MC_Scheduler` | ۱ | انتخاب buffer بعدی برای read تازه |
| `MC_Buffer` | `NC` | نگه داشتن readها برای هر هسته |
| `MC_Start` | ۱ | راه انداختن هسته‌ها یکی‌یکی |
| `MC_LaneJoin` | ۳ | «هر دو مسیر L و H این layer را تمام کردند» |
| `MC_LayerArbiter` | ۳ | نوبت‌دهی layer 0، 1 و 2 |
| `MC_Mux` | ۲۴ | رساندن آدرسِ هسته‌ی صاحب نوبت به memory |
| memory layer (IP) | ۹ | جدول‌ها و ضریب‌های layer 0 تا 2، هر کدام یک نسخه |
| `MC_Port` | ۲ | memory بیرونی TI، یکی برای مسیر L و یکی برای H |
| `MC_PortPool` | ۱ | memory بیرونی DNA مرجع، با دو کانال |
| `MC_Result` | ۱ | بیرون دادن جواب‌ها به ترتیب تمام شدن |

`MC_Queue` مستقیم اینجا نیست. داخل هر `MC_LayerArbiter` و داخل `MC_Result` به کار رفته است.

## ۲. parameterها

| parameter | پیش‌فرض | معنی |
|---|---|---|
| `NC` | `4` | تعداد هسته‌ها |
| `BUFDEPTH` | `200` | بیشترین تعداد chunk یک read در هر buffer |
| `FEEDW` | `1` | چند chunk در هر کلاک وارد `FillData` می‌شود |
| `POOL` | `1` | نوع اشتراک کانال‌های DNA مرجع (بخش ۷) |
| `POOLANSCHK` | `1` | `MC_PortPool` جواب مشترک را با مقایسه‌ی آدرس می‌شناسد؛ `0` این مقایسه را حذف می‌کند |
| `POOLREG` | `0` | `1` یعنی یک register روی درخواست‌های `MC_PortPool` |
| `POOLLOOKAHEAD` | `1` | `1` یعنی `MC_PortPool` نوبت را فقط از bitهای valid می‌دهد |
| `PIPEANS` | `0` | `1` یعنی جواب‌های memory بیرونی یک کلاک دیرتر به هسته می‌رسند |
| `PIPEFEED` | `1` | `1` یعنی chunkها یک کلاک دیرتر به هسته می‌رسند |
| `PIPEFIN` | `0` | `1` یعنی جواب هسته یک کلاک دیرتر به `MC_Result` می‌رسد؛ `2` آزاد کردن buffer را هم دیر می‌کند |
| `RDIW` | `16` | عرض شماره‌ی read |
| `RW` | `RDIW + NBNC + 2*MIW + 2` | عرض جواب یک هسته (با پیش‌فرض‌ها: 74 bit) |
| `RIDW` | از روی `NC` | عرض شماره‌ی هسته (با `NC = 4`: 3 bit) |

بقیه‌ی parameterها (`ADW`، `DW`، `MIW`، `AIW_L0`، `MW_L0`، `BW_out_L0` و …) همان عددهای GEMA هستند و
بی‌تغییر به هر `LISA` داده می‌شوند. معنی‌شان در فصل [LISA.v](LISA.md) آمده است.

**چرا `RIDW` برای 4 هسته 3 bit است، نه 2؟** چون در `MC_Result` عدد `0` یعنی «هیچ جوابی نیست». پس
شماره‌ی هسته‌ها باید جای یک عدد اضافه داشته باشد.

</div>

<details>
<summary dir="rtl">کد دقیق parameterها (خط 50 تا 88 در MC_Top.v)</summary>

```verilog
module MC_Top
	#(parameter NC            = 4,
	  parameter BUFDEPTH      = 200,
	  parameter FEEDW         = 1,
	  parameter POOL          = 1,
	  parameter POOLANSCHK    = 1,
	  parameter POOLREG       = 0,
	  parameter POOLLOOKAHEAD = 1,
	  parameter PIPEANS       = 0,
	  parameter PIPEFEED      = 1,
	  parameter PIPEFIN       = 0,
	  parameter Precision     = 6,
	  parameter ADW           = 66,
	  parameter DW            = 42,
	  parameter NBDW          = 5,
	  parameter NBNC          = 8,
	  parameter NBNR          = 32,
	  parameter AIW_L0        = 9,
	  parameter MW_L0         = 88,
	  parameter BW_L0         = 11,
	  parameter MW_out_L0     = 88,
	  parameter BW_out_L0     = 61,
	  parameter AIW_L1        = 13,
	  parameter MW_L1         = 88,
	  parameter BW_L1         = 61,
	  parameter MW_out_L1     = 88,
	  parameter BW_out_L1     = 67,
	  parameter AIW_L2        = 17,
	  parameter MW_L2         = 88,
	  parameter BW_L2         = 67,
	  parameter MW_out_L2     = 88,
	  parameter BW_out_L2     = 74,
	  parameter AIW_L3        = 8,
	  parameter MIW           = 24,
	  parameter MW_L3         = 88,
	  parameter BW_L3         = 74,
	  parameter RDIW          = 16,
	  parameter RW            = RDIW + NBNC + 2*MIW + 2,
	  parameter RIDW          = (NC < 2) ? 1 : (NC < 4) ? 2 : (NC < 8) ? 3 : 4)
```

</details>

<div dir="rtl">

## ۳. portها

portهای `MC_Top` شش گروه‌اند:

1. **تنظیم (configuration):** `N`، `NumOfReads`، `NumOfChunks` و `NInvalidBits`. با `CfgValid` و
   `CfgReady` تحویل داده می‌شوند.
2. **ورود readها:** `FillValid`، `FillData` و `FillReady`. همچنین `BufferEnded` («برای این buffer دیگر
   read نمی‌آید») و `BufferSelect` («chunk بعدی به کدام buffer می‌رود»).
3. **خروج جواب‌ها:** `ResultValid` و `ResultReady`، به‌اضافه‌ی `ResultId`، `ResultCore`، `ResultChunks`،
   `ResultLow`، `ResultHigh`، `ResultTrue` و `ResultFalse`.
4. **خطای تنظیم:** `ConfigError`، `ConfigErrorCode`، `ErrorValid`، `ErrorAck`، `ErrorChunks`،
   `ErrorDepth` و `ErrorResultCount`.
5. **memory بیرونی:** `Genome*_L` و `Genome*_H` برای DNA مرجع، `TI*_L` و `TI*_H` برای جدول TI، و
   `Burst_*`، `BurstEnd_*` و `FirstWord_*`.
6. **خروجی‌های debug:** ۲۴ خروجی با پسوند `_v`، هر کدام یک bit (یا یک عدد) برای هر هسته. اگر macro
   `MCGEMA_NO_DEBUG_PORTS` تعریف شود، این‌ها port نیستند و سیم داخلی با همان اسم می‌شوند.

نکته‌ی مهم درباره‌ی اسم‌ها: `Genome*_L` و `Genome*_H` اسم **کانال A و کانال B** هستند، نه مسیر L و H یک
هسته. بخش ۷ را ببینید.

</div>

<details>
<summary dir="rtl">کد دقیق portها (خط 89 تا 193 در MC_Top.v)</summary>

```verilog
	 (input                      Clk,
	  input                      Reset,
	  input      [MIW-1:0]       N,
	  input      [NBNR-1:0]      NumOfReads,
	  input      [NBNC-1:0]      NumOfChunks,
	  input      [NBDW-1:0]      NInvalidBits,
`ifndef MCGEMA_NO_DEBUG_PORTS
	  output     [NC*NBNC-1:0]   ChunkCounter_v,
	  output     [NC*MIW-1:0]    OutLow_v,
	  output     [NC*MIW-1:0]    OutHigh_v,
	  output     [NC-1:0]        InputDataReceived_v,
	  output     [NC-1:0]        Burst_L_v,
	  output     [NC-1:0]        Burst_H_v,
	  output     [NC-1:0]        FirstWord_L_v,
	  output     [NC-1:0]        FirstWord_H_v,
	  output     [NC-1:0]        BurstEnd_L_v,
	  output     [NC-1:0]        BurstEnd_H_v,
	  output     [NC-1:0]        CorrectedChunk_v,
	  output     [NC-1:0]        Finish_v,
	  output     [NC-1:0]        True_v,
	  output     [NC-1:0]        False_v,
	  output     [NC-1:0]        Done_v,
	  output     [NC-1:0]        ip_end_L_L0_v,
	  output     [NC-1:0]        ip_end_H_L0_v,
	  output     [NC-1:0]        ip_end_L_L1_v,
	  output     [NC-1:0]        ip_end_H_L1_v,
	  output     [NC-1:0]        ip_end_L_L2_v,
	  output     [NC-1:0]        ip_end_H_L2_v,
	  output     [NC-1:0]        ip_start_L0_v,
	  output     [NC-1:0]        ip_start_L1_v,
	  output     [NC-1:0]        ip_start_L2_v,
`endif
	  input                      FillValid,
	  input      [FEEDW*DW-1:0]  FillData,
	  output                     FillReady,
	  input      [NC-1:0]        BufferEnded,
	  output     [NC-1:0]        BufferSelect,
	  input                      CfgValid,
	  output                     CfgReady,
	  output                     ConfigError,
	  output     [1:0]           ConfigErrorCode,
	  output reg                 ErrorValid,
	  input                      ErrorAck,
	  output reg [NBNC-1:0]      ErrorChunks,
	  output     [NBNC-1:0]      ErrorDepth,
	  output reg [NBNR-1:0]      ErrorResultCount,
	  output     [RIDW-1:0]      ResultCore,
	  output     [NBNC-1:0]      ResultChunks,
	  output     [MIW-1:0]       ResultLow,
	  output     [MIW-1:0]       ResultHigh,
	  output                     ResultTrue,
	  output                     ResultFalse,
	  output                     ResultValid,
	  input                      ResultReady,
	  output     [RDIW-1:0]      ResultId,
	  output                     Burst_L,
	  output                     BurstEnd_L,
	  output                     FirstWord_L,
	  output                     Burst_H,
	  output                     BurstEnd_H,
	  output                     FirstWord_H,
	  output     [MIW:0]         GenomeAddress_L,
	  output                     GenomeRead_L,
	  input      [ADW-1:0]       GenomeData_L,
	  input                      GenomeReady_L,
	  output     [MIW:0]         GenomeAddress_H,
	  output                     GenomeRead_H,
	  input      [ADW-1:0]       GenomeData_H,
	  input                      GenomeReady_H,
	  output     [MIW-1:0]       TIAddress_L,
	  output                     TIRead_L,
	  input      [MIW-1:0]       TIData_L,
	  input                      TIReady_L,
	  output     [MIW-1:0]       TIAddress_H,
	  output                     TIRead_H,
	  input      [MIW-1:0]       TIData_H,
	  input                      TIReady_H
    );

`ifdef MCGEMA_NO_DEBUG_PORTS
wire [NC*NBNC-1:0]   ChunkCounter_v;
wire [NC*MIW-1:0]    OutLow_v;
wire [NC*MIW-1:0]    OutHigh_v;
wire [NC-1:0]        InputDataReceived_v;
wire [NC-1:0]        Burst_L_v;
wire [NC-1:0]        Burst_H_v;
wire [NC-1:0]        FirstWord_L_v;
wire [NC-1:0]        FirstWord_H_v;
wire [NC-1:0]        BurstEnd_L_v;
wire [NC-1:0]        BurstEnd_H_v;
wire [NC-1:0]        CorrectedChunk_v;
wire [NC-1:0]        Finish_v;
wire [NC-1:0]        True_v;
wire [NC-1:0]        False_v;
wire [NC-1:0]        Done_v;
wire [NC-1:0]        ip_end_L_L0_v;
wire [NC-1:0]        ip_end_H_L0_v;
wire [NC-1:0]        ip_end_L_L1_v;
wire [NC-1:0]        ip_end_H_L1_v;
wire [NC-1:0]        ip_end_L_L2_v;
wire [NC-1:0]        ip_end_H_L2_v;
wire [NC-1:0]        ip_start_L0_v;
wire [NC-1:0]        ip_start_L1_v;
wire [NC-1:0]        ip_start_L2_v;
`endif
```

</details>

<div dir="rtl">

## ۴. سه نوع سیم برای هر هسته

توضیح سرِ فایل سیم‌های هسته را سه دسته می‌کند:

- **gema:** سیم‌های خود هسته، مثل `Start`، `InputData`، `Finish`. هر هسته یک نسخه دارد. همه در یک بردار
  بلند کنار هم گذاشته شده‌اند. مثلاً `Finish_v[2]` مال هسته‌ی 2 است.
- **layer:** سیم‌های memoryهای مشترک. اینجا هر هسته نسخه‌ی خودش را **ندارد**:
  - آدرسِ هر هسته وارد یک `MC_Mux` می‌شود و فقط آدرسِ صاحب نوبت به memory می‌رسد.
  - جواب memory به **همه‌ی** هسته‌ها می‌رسد (یک سیم برای همه).
- **ctrl:** خبرها و صبرها: `ip_start`، `ip_end` و `Interrupt`. هر هسته یک نسخه دارد و این‌ها
  arbiterها را می‌رانند.

مثال با بردارها: `ArrayAddress_L_L0_v` عرض `NC*AIW_L0` دارد. با `NC = 4` و `AIW_L0 = 9` یعنی 36 bit. bitهای
0 تا 8 آدرس هسته‌ی 0 است، bitهای 9 تا 17 آدرس هسته‌ی 1، و همین‌طور. در Verilog این تکه با
`[gi*AIW_L0 +: AIW_L0]` برداشته می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق سیم‌های داخلی (خط 195 تا 340 در MC_Top.v)</summary>

```verilog
// the shared layer buses: one set for all cores
wire [ADW-1:0]        ArrayData_L_L0;
wire [AIW_L0-1:0]     ArrayAddress_L_L0;
wire [ADW-1:0]        ArrayData_H_L0;
wire [AIW_L0-1:0]     ArrayAddress_H_L0;
wire [MW_out_L0-1:0]  NextLayer_M_L_L0;
wire [BW_out_L0-1:0]  NextLayer_B_L_L0;
wire [MW_out_L0-1:0]  NextLayer_M_H_L0;
wire [BW_out_L0-1:0]  NextLayer_B_H_L0;
wire [AIW_L0-1:0]     NextMB_Index_L_L0;
wire [AIW_L0-1:0]     NextMB_Index_H_L0;
wire                  MemReadEn_L_L0;
wire                  MemReadEn_H_L0;
wire                  ReadNextMB_L_L0;
wire                  ReadNextMB_H_L0;
wire [ADW-1:0]        ArrayData_L_L1;
wire [AIW_L1-1:0]     ArrayAddress_L_L1;
wire [ADW-1:0]        ArrayData_H_L1;
wire [AIW_L1-1:0]     ArrayAddress_H_L1;
wire [MW_out_L1-1:0]  NextLayer_M_L_L1;
wire [BW_out_L1-1:0]  NextLayer_B_L_L1;
wire [MW_out_L1-1:0]  NextLayer_M_H_L1;
wire [BW_out_L1-1:0]  NextLayer_B_H_L1;
wire [AIW_L1-1:0]     NextMB_Index_L_L1;
wire [AIW_L1-1:0]     NextMB_Index_H_L1;
wire                  MemReadEn_L_L1;
wire                  MemReadEn_H_L1;
wire                  ReadNextMB_L_L1;
wire                  ReadNextMB_H_L1;
wire [ADW-1:0]        ArrayData_L_L2;
wire [AIW_L2-1:0]     ArrayAddress_L_L2;
wire [ADW-1:0]        ArrayData_H_L2;
wire [AIW_L2-1:0]     ArrayAddress_H_L2;
wire [MW_out_L2-1:0]  NextLayer_M_L_L2;
wire [BW_out_L2-1:0]  NextLayer_B_L_L2;
wire [MW_out_L2-1:0]  NextLayer_M_H_L2;
wire [BW_out_L2-1:0]  NextLayer_B_H_L2;
wire [AIW_L2-1:0]     NextMB_Index_L_L2;
wire [AIW_L2-1:0]     NextMB_Index_H_L2;
wire                  MemReadEn_L_L2;
wire                  MemReadEn_H_L2;
wire                  ReadNextMB_L_L2;
wire                  ReadNextMB_H_L2;

// each core's layer outputs, before the owner mux picks one
wire [NC*AIW_L0-1:0]  ArrayAddress_L_L0_v;
wire [NC*AIW_L0-1:0]  ArrayAddress_H_L0_v;
wire [NC*AIW_L0-1:0]  NextMB_Index_L_L0_v;
wire [NC*AIW_L0-1:0]  NextMB_Index_H_L0_v;
wire [NC-1:0]         MemReadEn_L_L0_v;
wire [NC-1:0]         MemReadEn_H_L0_v;
wire [NC-1:0]         ReadNextMB_L_L0_v;
wire [NC-1:0]         ReadNextMB_H_L0_v;
wire [NC*AIW_L1-1:0]  ArrayAddress_L_L1_v;
wire [NC*AIW_L1-1:0]  ArrayAddress_H_L1_v;
wire [NC*AIW_L1-1:0]  NextMB_Index_L_L1_v;
wire [NC*AIW_L1-1:0]  NextMB_Index_H_L1_v;
wire [NC-1:0]         MemReadEn_L_L1_v;
wire [NC-1:0]         MemReadEn_H_L1_v;
wire [NC-1:0]         ReadNextMB_L_L1_v;
wire [NC-1:0]         ReadNextMB_H_L1_v;
wire [NC*AIW_L2-1:0]  ArrayAddress_L_L2_v;
wire [NC*AIW_L2-1:0]  ArrayAddress_H_L2_v;
wire [NC*AIW_L2-1:0]  NextMB_Index_L_L2_v;
wire [NC*AIW_L2-1:0]  NextMB_Index_H_L2_v;
wire [NC-1:0]         MemReadEn_L_L2_v;
wire [NC-1:0]         MemReadEn_H_L2_v;
wire [NC-1:0]         ReadNextMB_L_L2_v;
wire [NC-1:0]         ReadNextMB_H_L2_v;

// the feed side and the stall lines
wire [NC-1:0]         Start_v;
wire [NC*DW-1:0]      InputData_v;
wire [NC-1:0]         InputDataReady_v;
wire [NC-1:0]         Interrupt_L0_v;
wire [NC-1:0]         Interrupt_L1_v;
wire [NC-1:0]         Interrupt_L2_v;

// the external memory requests and answers, per core
wire [NC*(MIW+1)-1:0] Address_L_v;
wire [NC-1:0]         Read_L_v;
wire [NC*ADW-1:0]     MemData_L_v;
wire [NC-1:0]         Ready_L_v;
wire [NC*(MIW+1)-1:0] Address_H_v;
wire [NC-1:0]         Read_H_v;
wire [NC*ADW-1:0]     MemData_H_v;
wire [NC-1:0]         Ready_H_v;
wire [NC*MIW-1:0]     TIAddressReg_L_v;
wire [NC-1:0]         ReadTI_L_v;
wire [NC*MIW-1:0]     TransformedIndex_L_v;
wire [NC-1:0]         TIReady_L_v;
wire [NC*MIW-1:0]     TIAddressReg_H_v;
wire [NC-1:0]         ReadTI_H_v;
wire [NC*MIW-1:0]     TransformedIndex_H_v;
wire [NC-1:0]         TIReady_H_v;

// the answers as the cores see them (PIPEANS)
wire [NC-1:0]         Ready_L_In;
wire [NC-1:0]         Ready_H_In;
wire [NC-1:0]         TIReady_L_In;
wire [NC-1:0]         TIReady_H_In;
wire [NC*ADW-1:0]     MemData_L_In;
wire [NC*ADW-1:0]     MemData_H_In;
wire [NC*MIW-1:0]     TransformedIndex_L_In;
wire [NC*MIW-1:0]     TransformedIndex_H_In;

// buffers, scheduler and result path
wire [NC-1:0]         ResultQueued;
wire [NC-1:0]         FinishInFlight;
wire [NC-1:0]         BufferWriteReady;
wire [NC-1:0]         BufferWriteLast;
wire [NC*RDIW-1:0]    BufferReadId;
wire [NC-1:0]         BufferReady;
wire [NC*DW-1:0]      BufferData;
wire [NC-1:0]         BufferValid;
wire [NC-1:0]         FeedValid;
wire                  SchedulerValid;
wire [NC-1:0]         BufferRelease;
wire [NC-1:0]         BufferCfgError;
wire [2*NC-1:0]       BufferCfgCode;
wire [NC-1:0]         BufferCfgReady;
wire [2*NC+1:0]       CfgCodeChain;
wire                  CfgAccept;
wire                  CfgBadLength;
wire [NC*RW-1:0]      CorePayload;
wire [NC*RW-1:0]      ResultPayload;
wire [NC-1:0]         ResultFinish;
wire [RW-1:0]         ResultWord;

// layer ownership
wire [NC-1:0]         Owner_L0;
wire [NC-1:0]         Owner_L1;
wire [NC-1:0]         Owner_L2;
wire [NC-1:0]         LaneRelease_L0;
wire [NC-1:0]         LaneRelease_L1;
wire [NC-1:0]         LaneRelease_L2;

// read numbering, completed-result count and the ACCEPTED configuration
reg  [RDIW-1:0]       ReadSeq;
reg  [NBNR-1:0]       ReadsDone;
reg  [MIW-1:0]        N_Q;
reg  [NBNR-1:0]       NumOfReads_Q;
reg  [NBNC-1:0]       NumOfChunks_Q;
reg  [NBDW-1:0]       NInvalidBits_Q;

genvar gi;
```

</details>

<div dir="rtl">

## ۵. registerهای خود `MC_Top`

### ۵-الف. شماره‌ی read (`ReadSeq`)

هر read که **کامل** وارد یک buffer شد، یک شماره می‌گیرد. buffer در آخرین chunk یک read پالس
`BufferWriteLast` می‌دهد و `ReadSeq` یکی زیاد می‌شود. این شماره همراه read در buffer می‌ماند و آخر کار
به‌صورت `ResultId` بیرون می‌آید. پس می‌شود فهمید هر جواب مال کدام read است، حتی اگر جواب‌ها به ترتیب
دیگری برسند.

</div>

<details>
<summary dir="rtl">کد دقیق ReadSeq (خط 342 تا 354 در MC_Top.v)</summary>

```verilog
// IMP-COR-01: reads are numbered in the order the feed ADMITS them. BufferWriteLast
// is one pulse per whole read on whichever buffer took it; the scheduler gives a
// chunk to exactly one buffer per clock, so the pulses never coincide.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadSeq <= {RDIW{1'b0}};
else if(|BufferWriteLast)
	ReadSeq <= ReadSeq + {{(RDIW-1){1'b0}},{1'b1}};
else
	ReadSeq <= ReadSeq;

end
```

</details>

<div dir="rtl">

### ۵-ب. تنظیم پذیرفته‌شده

`CfgAccept = CfgValid & CfgReady`. در همین کلاک چهار عدد تنظیم در چهار register با پسوند `_Q` نوشته
می‌شوند. هسته‌ها **فقط** همین registerها را می‌بینند، نه ورودی خام را. پس اگر بیرون یک تنظیم ردشده
بگذارد، هسته‌ها عوض نمی‌شوند.

`CfgReady` فقط وقتی `1` است که:

- همه‌ی bufferها آماده باشند (`&BufferCfgReady`)،
- خطای قبلی منتظر `ErrorAck` نباشد (`~ErrorValid`)،
- و هیچ جوابی در `MC_Result` منتظر نباشد (`~ResultValid`).

</div>

<details>
<summary dir="rtl">کد دقیق تنظیم و CfgReady (خط 356 تا 415 در MC_Top.v)</summary>

```verilog
// FND-RSP5-CFG-CORE-01: the configuration is latched atomically on CfgAccept and
// the cores read ONLY these registers (inside ReadChunkHandling the value is
// re-sampled every clock, so a refused configuration on the raw input would change
// the core's length while the buffers kept the old one). The buffers latch their
// own copy of NumOfChunks on the same edge, so after it the copies are equal.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	N_Q <= {MIW{1'b0}};
else if(CfgAccept)
	N_Q <= N;
else
	N_Q <= N_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfReads_Q <= {NBNR{1'b0}};
else if(CfgAccept)
	NumOfReads_Q <= NumOfReads;
else
	NumOfReads_Q <= NumOfReads_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NumOfChunks_Q <= {NBNC{1'b0}};
else if(CfgAccept)
	NumOfChunks_Q <= NumOfChunks;
else
	NumOfChunks_Q <= NumOfChunks_Q;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	NInvalidBits_Q <= {NBDW{1'b0}};
else if(CfgAccept)
	NInvalidBits_Q <= NInvalidBits;
else
	NInvalidBits_Q <= NInvalidBits_Q;

end

// FND-RSP4-08: acceptance is atomic across the array: every buffer takes the new
// length on the same clock or none does. CfgReady is high only while every buffer
// is quiescent, no rejected configuration waits for ErrorAck and no result is in
// flight (ResultValid is MC_Result's not-empty flag).
assign CfgReady  = (&BufferCfgReady) & ~ErrorValid & ~ResultValid;
assign CfgAccept = CfgValid & CfgReady;

// IMP-BUFERR-01: the verdict recomputed from the bounds the buffers enforce
// (0 chunks, more than BUFDEPTH); the testbench checks both copies agree.
assign CfgBadLength = (NumOfChunks == {NBNC{1'b0}}) | (NumOfChunks > BUFDEPTH[NBNC-1:0]);
assign ErrorDepth   = BUFDEPTH[NBNC-1:0];
```

</details>

<div dir="rtl">

### ۵-ج. شمارنده‌ی جواب‌ها و رکورد خطا

- `ReadsDone`: تعداد جواب‌هایی که واقعاً تحویل داده شده‌اند (هر کلاک که `ResultValid & ResultReady`).
- اگر طول read بد باشد (`CfgBadLength`: صفر chunk، یا بیشتر از `BUFDEPTH`)، در لحظه‌ی پذیرش:
  - `ErrorValid = 1` می‌شود و تا `ErrorAck` می‌ماند،
  - `ErrorChunks` طول بد را نگه می‌دارد،
  - `ErrorResultCount` عکسی از `ReadsDone` در آن لحظه است.
- `ErrorDepth` همیشه `BUFDEPTH` است، تا بیرون بداند حد چقدر است.
- `ConfigErrorCode` کدِ کم‌شماره‌ترین bufferی است که طول را رد کرده، و اگر هیچ‌کدام رد نکرده باشد `0`.
  در `MC_Buffer`، کد 1 یعنی «طول صفر» و کد 2 یعنی «خیلی بلند». این انتخاب با یک زنجیره (`CfgCodeChain`)
  در یک `generate` ساخته شده است: از buffer آخر به اول، هر buffer که خطا دارد کد خودش را جای کد بعدی
  می‌گذارد.

</div>

<details>
<summary dir="rtl">کد دقیق ReadsDone، رکورد خطا و ConfigErrorCode (خط 417 تا 478 در MC_Top.v)</summary>

```verilog
// count TRANSFERS, not cycles of ResultValid: the head is held until taken
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ReadsDone <= {NBNR{1'b0}};
else if(ResultValid & ResultReady)
	ReadsDone <= ReadsDone + {{(NBNR-1){1'b0}},{1'b1}};
else
	ReadsDone <= ReadsDone;

end

// The terminal config-error record, held until ErrorAck. A rejected length ends
// the batch. ErrorResultCount is a SNAPSHOT of the completed-result count (since
// Reset) when the bad length was accepted, not a read id (Q-RID-SCOPE-01). It is
// exact: CfgReady contains ~ResultValid, so no result completes on that edge.
// CfgReady is low while the record stands, so ErrorAck never races a new one.
always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorValid <= 1'b0;
else if(CfgAccept & CfgBadLength)
	ErrorValid <= 1'b1;
else if(ErrorAck)
	ErrorValid <= 1'b0;
else
	ErrorValid <= ErrorValid;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorChunks <= {NBNC{1'b0}};
else if(CfgAccept & CfgBadLength)
	ErrorChunks <= NumOfChunks;
else
	ErrorChunks <= ErrorChunks;

end

always @ (posedge Clk, posedge Reset) begin

if(Reset)
	ErrorResultCount <= {NBNR{1'b0}};
else if(CfgAccept & CfgBadLength)
	ErrorResultCount <= ReadsDone;
else
	ErrorResultCount <= ErrorResultCount;

end

// ConfigErrorCode: the code of the lowest-numbered buffer that rejected its
// length, zero when none did
assign ConfigError = |BufferCfgError;
assign CfgCodeChain[2*NC+1:2*NC] = 2'b00;
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : CfgCodes
		assign CfgCodeChain[2*gi+1:2*gi] = BufferCfgError[gi] ? BufferCfgCode[2*gi+1:2*gi] : CfgCodeChain[2*gi+3:2*gi+2];
	end
endgenerate
assign ConfigErrorCode = CfgCodeChain[1:0];
```

</details>

<div dir="rtl">

## ۶. مسیر read: از `FillData` تا هسته و تا جواب

![feed](fig/MC_Top/fig_feed.svg)

### ۶-الف. `MC_Scheduler` و `MC_Buffer`

- `MC_Scheduler` با `BufferSelect` (یک‌داغ، one-hot) می‌گوید chunk بعدی به کدام buffer برود. روی یک
  buffer **می‌ماند** تا یک read کامل بگیرد (`Advance`، که OR همه‌ی `BufferWriteLast`هاست)، بعد به buffer
  بعدی که جا دارد می‌رود. پس readها نوبتی بین هسته‌ها پخش می‌شوند.
- `FillReady = SchedulerValid`: یعنی bufferی هست که جا دارد.
- هر هسته یک `MC_Buffer` دارد با دو جا (slot): هسته از یکی می‌خواند و read بعدی در دیگری جمع می‌شود.
  `Ready` فقط وقتی `1` است که یک read **کامل** آماده باشد.
- هسته با `InputDataReceived` می‌گوید chunk را گرفت (`ReadEnable` buffer).
- buffer با `Finish` هسته آزاد می‌شود (`ReleaseRead`)، نه با آخرین chunk. چون GEMA ممکن است یک read را
  زودتر رها کند.

مثال با `NC = 4`: read 0 به buffer 0 می‌رود، read 1 به buffer 1، read 2 به buffer 2، read 3 به buffer 3، و
read 4 دوباره به buffer 0، در slot دوم آن (اگر جا داشته باشد).

</div>

<details>
<summary dir="rtl">کد دقیق MC_Scheduler (خط 525 تا 538 در MC_Top.v)</summary>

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

<details>
<summary dir="rtl">کد دقیق bufferها (خط 540 تا 576 در MC_Top.v)</summary>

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

### ۶-ب. `PIPEFEED`: یک register روی راه chunk

با `PIPEFEED = 1` (پیش‌فرض)، chunk و valid آن یک کلاک دیرتر به هسته می‌رسند. نکته‌ی ظریف: valid ثبت‌شده
در کلاکی که هسته `InputDataReceived` می‌دهد پاک می‌شود (`BufferValid & ~InputDataReceived_v`). بدون این،
هسته chunk قدیمی را که همین الان گرفته بود دوباره می‌گرفت.

</div>

<details>
<summary dir="rtl">کد دقیق PIPEFEED (خط 480 تا 514 در MC_Top.v)</summary>

```verilog
// WORK-FLOORPIPE-01 (PIPEFEED): the chunk and its valid reach the core one clock
// later. The registered valid is CLEARED on the core's InputDataReceived pulse:
// without that the core re-took the stale chunk just acknowledged (the first gate
// run failed at L=1024 NC=8). With the clear the core sees 0 for one clock.
generate
	if (PIPEFEED) begin : FeedPipe
		reg [NC*DW-1:0] BufferData_Q;
		reg [NC-1:0]    BufferValid_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			BufferData_Q <= {(NC*DW){1'b0}};
		else
			BufferData_Q <= BufferData;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			BufferValid_Q <= {NC{1'b0}};
		else
			BufferValid_Q <= BufferValid & ~InputDataReceived_v;

		end

		assign InputData_v = BufferData_Q;
		assign FeedValid   = BufferValid_Q;
	end
	else begin : FeedDirect
		assign InputData_v = BufferData;
		assign FeedValid   = BufferValid;
	end
endgenerate
```

</details>

<div dir="rtl">

### ۶-ج. کِی هسته chunk می‌گیرد؟

</div>

```verilog
assign InputDataReady_v = FeedValid & ~(ResultQueued | FinishInFlight);
```

<div dir="rtl">

یعنی هسته chunk می‌گیرد اگر chunk آماده باشد **و** جواب قبلی‌اش هنوز در `MC_Result` منتظر نباشد.
`MC_Result` برای هر هسته فقط یک جا دارد. پس هسته‌ای که جواب قبلی‌اش هنوز بیرون نرفته، نباید read تازه
شروع کند؛ وگرنه ممکن بود دو بار تمام کند.

</div>

<details>
<summary dir="rtl">کد دقیق InputDataReady، BufferRelease و FillReady (خط 516 تا 523 در MC_Top.v)</summary>

```verilog
// IMP-OUT-01: MC_Result holds ONE place per core, so the feed to a core is withheld
// while its previous result still waits there: it cannot begin, so it cannot
// finish twice. With PIPEFIN the result reaches the queue one clock later;
// FinishInFlight covers that clock (zero when PIPEFIN = 0).
assign InputDataReady_v = FeedValid & ~(ResultQueued | FinishInFlight);
// WORK-PIPEFIN-02: the buffer release, raw or registered
assign BufferRelease    = (PIPEFIN >= 2) ? FinishInFlight : Finish_v;
assign FillReady        = SchedulerValid;
```

</details>

<div dir="rtl">

### ۶-د. `MC_Start`: راه انداختن یکی‌یکی

- هسته‌ی 0 وقتی شروع می‌کند که buffer 0 یک read کامل دارد (`BufferReady[0]`).
- هسته‌ی `i` وقتی شروع می‌کند که هسته‌ی `i-1` وارد layer 1 شد (`ip_start_L1_v[i-1]`).

هر هسته فقط **یک** پالس `Start` لازم دارد. بعد از هر read، `ReadChunkHandling` به state `0001` برمی‌گردد
(صبر برای `InputDataReady`)، نه به state بیکار.

مثال: هسته‌ی 0 شروع می‌کند و layer 0 را می‌گذراند. وقتی به layer 1 رسید، هسته‌ی 1 شروع می‌کند. وقتی هسته‌ی
1 به layer 1 رسید، هسته‌ی 2 شروع می‌کند. پس هسته‌ها با فاصله به layer 0 می‌رسند، نه همه با هم.

</div>

<details>
<summary dir="rtl">کد دقیق MC_Start (خط 578 تا 588 در MC_Top.v)</summary>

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

### ۶-ه. جواب‌ها: `MC_Result`

جواب هر هسته یک بسته (payload) است:

</div>

```text
{ ReadId (16) | ChunkCounter (8) | OutLow (24) | OutHigh (24) | True (1) | False (1) }  = 74 bit
```

<div dir="rtl">

- `ReadId` از buffer همان هسته می‌آید: شماره‌ی readی که هسته رویش کار کرده.
- `MC_Result` بسته را در لحظه‌ی `Finish` نگه می‌دارد و بسته‌ها را **به ترتیب تمام شدن** بیرون می‌دهد.
- جلوی صف تا `ResultReady = 1` نشود همان‌جا می‌ماند.
- خط آخر بسته را دوباره به `ResultId`، `ResultChunks`، `ResultLow`، `ResultHigh`، `ResultTrue` و
  `ResultFalse` باز می‌کند. `ResultCore` شماره‌ی هسته است.

با `PIPEFIN = 1` بسته و `Finish` یک کلاک دیرتر به `MC_Result` می‌رسند. در آن یک کلاک، `FinishInFlight`
جای `ResultQueued` را پر می‌کند تا هسته read تازه نگیرد.

</div>

<details>
<summary dir="rtl">کد دقیق بسته‌ها (خط 590 تا 599 در MC_Top.v)</summary>

```verilog
// results leave in finish order
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : Payloads
		assign CorePayload[gi*RW +: RW] = {BufferReadId[gi*RDIW +: RDIW],
		                                   ChunkCounter_v[gi*NBNC +: NBNC],
		                                   OutLow_v[gi*MIW +: MIW],
		                                   OutHigh_v[gi*MIW +: MIW],
		                                   True_v[gi], False_v[gi]};
	end
endgenerate
```

</details>

<details>
<summary dir="rtl">کد دقیق PIPEFIN و MC_Result (خط 601 تا 653 در MC_Top.v)</summary>

```verilog
// WORK-PIPEFIN-01: optional register between the cores and the queue. The payload
// is captured on the same edge as Finish, so the read id is the one the buffer held
// when the core finished (ReleaseRead moves the buffer on only after that edge).
generate
	if (PIPEFIN) begin : FinishPipe
		reg [NC*RW-1:0] CorePayload_Q;
		reg [NC-1:0]    Finish_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			CorePayload_Q <= {(NC*RW){1'b0}};
		else
			CorePayload_Q <= CorePayload;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Finish_Q <= {NC{1'b0}};
		else
			Finish_Q <= Finish_v;

		end

		assign ResultPayload  = CorePayload_Q;
		assign ResultFinish   = Finish_Q;
		assign FinishInFlight = Finish_Q;
	end
	else begin : FinishDirect
		assign ResultPayload  = CorePayload;
		assign ResultFinish   = Finish_v;
		assign FinishInFlight = {NC{1'b0}};
	end
endgenerate

MC_Result
	#(.N  (NC),
	  .RW (RW))
	  Results
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Finish  (ResultFinish),
	  .Payload (ResultPayload),
	  .CoreId  (ResultCore),
	  .Result  (ResultWord),
	  .Valid   (ResultValid),
	  .Ready   (ResultReady),
	  .Queued  (ResultQueued)
    );

assign {ResultId, ResultChunks, ResultLow, ResultHigh, ResultTrue, ResultFalse} = ResultWord;
```

</details>

<div dir="rtl">

## ۷. memoryهای مشترک layer 0 تا 2

![layer](fig/MC_Top/fig_layer.svg)

### ۷-الف. چرا فقط نوبت کافی نیست، و هسته باید صبر کند؟

یک هسته هر دو port یک memory را با هم استفاده می‌کند: port A برای مسیر L و port B برای مسیر H. state
machine هسته هم انتظار دارد جواب memory **دقیقاً** چند کلاک بعد برسد. اگر هسته‌ای بدون نوبت آدرس بدهد،
آدرسش به memory نمی‌رسد، ولی جوابِ آدرسِ صاحب نوبت را می‌خواند و نمی‌فهمد که اشتباه است. برای همین هسته
بی‌نوبت باید در `Interrupt_Lk` **صبر** کند.

### ۷-ب. سه ماژول برای هر layer

برای هر layer k (0، 1 و 2) این سه کار انجام می‌شود:

1. **`MC_LayerArbiter`:** درخواست با `ip_start_Lk` می‌آید. هسته‌ها به ترتیب رسیدن در صف می‌ایستند. اولِ
   صف صاحب نوبت است (`Owner_Lk`، یک‌داغ) و بقیه `Interrupt_Lk = 1` می‌گیرند.
2. **`MC_LaneJoin`:** مسیر L و H یک layer را در یک کلاک تمام نمی‌کنند. این ماژول صبر می‌کند تا **هر دو**
   `ip_end_L_Lk` و `ip_end_H_Lk` بیایند، بعد یک پالس `LaneRelease_Lk` می‌دهد. `ip_start_Lk` پایان‌های
   قدیمی را پاک می‌کند.
3. **آزاد شدن:** `Release = LaneRelease_Lk | Finish_v`. یعنی `Finish` هسته هم هر layerی را که هنوز نگه
   داشته آزاد می‌کند. چرا؟ مسیری که با range violation از layer بیرون می‌رود `ip_end` نمی‌فرستد.

مثال در layer 1:

1. هسته‌ی 0 و هسته‌ی 2 هر دو `ip_start_L1` می‌دهند؛ اول هسته‌ی 0 رسیده است.
2. `Owner_L1 = 0001`. هسته‌ی 2 با `Interrupt_L1 = 1` منتظر می‌ماند.
3. مسیر L هسته‌ی 0 تمام می‌شود (`ip_end_L_L1`). هنوز آزاد نیست.
4. مسیر H هم تمام می‌شود. `MC_LaneJoin` پالس می‌دهد و arbiter نوبت را به هسته‌ی 2 می‌دهد.
5. `Owner_L1 = 0100` و `Interrupt_L1` هسته‌ی 2 صفر می‌شود.

</div>

<details>
<summary dir="rtl">کد دقیق LaneJoin و LayerArbiter (خط 655 تا 727 در MC_Top.v)</summary>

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

MC_LaneJoin
	#(.N (NC))
	  Join_L1
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L1_v),
	  .End_L (ip_end_L_L1_v),
	  .End_H (ip_end_H_L1_v),
	  .Both  (LaneRelease_L1)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L1
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L1_v),
	  .Release (LaneRelease_L1 | Finish_v),
	  .Owner   (Owner_L1),
	  .Stall   (Interrupt_L1_v),
	  .Busy    ()
    );

MC_LaneJoin
	#(.N (NC))
	  Join_L2
	 (.Clk   (Clk),
	  .Reset (Reset),
	  .Clear (ip_start_L2_v),
	  .End_L (ip_end_L_L2_v),
	  .End_H (ip_end_H_L2_v),
	  .Both  (LaneRelease_L2)
    );

MC_LayerArbiter
	#(.N (NC))
	  Arbiter_L2
	 (.Clk     (Clk),
	  .Reset   (Reset),
	  .Request (ip_start_L2_v),
	  .Release (LaneRelease_L2 | Finish_v),
	  .Owner   (Owner_L2),
	  .Stall   (Interrupt_L2_v),
	  .Busy    ()
    );
```

</details>

<div dir="rtl">

### ۷-ج. `MC_Mux`: آدرس صاحب نوبت

برای هر layer هشت سیگنال از هسته به memory می‌رود: `ArrayAddress` (L و H)، `NextMB_Index` (L و H)،
`MemReadEn` (L و H) و `ReadNextMB` (L و H). هر کدام یک `MC_Mux` دارد: ۸ تا برای هر layer، ۲۴ تا روی هم.

`Select` هر mux همان `Owner_Lk` است. اگر هیچ‌کس صاحب نوبت نباشد، خروجی `0` است. پس enable memory هم `0`
است و memory چیزی نمی‌خواند.

</div>

<details>
<summary dir="rtl">کد دقیق ۲۴ mux (خط 729 تا 944 در MC_Top.v)</summary>

```verilog
// the owning core's word reaches the layer memory; nobody owning drives zero
MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_ArrayAddress_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ArrayAddress_L_L0_v),
	  .DataOut (ArrayAddress_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_ArrayAddress_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ArrayAddress_H_L0_v),
	  .DataOut (ArrayAddress_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_NextMB_Index_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (NextMB_Index_L_L0_v),
	  .DataOut (NextMB_Index_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L0))
	  Mux_NextMB_Index_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (NextMB_Index_H_L0_v),
	  .DataOut (NextMB_Index_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (MemReadEn_L_L0_v),
	  .DataOut (MemReadEn_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (MemReadEn_H_L0_v),
	  .DataOut (MemReadEn_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ReadNextMB_L_L0_v),
	  .DataOut (ReadNextMB_L_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L0
	 (.Select  (Owner_L0),
	  .DataIn  (ReadNextMB_H_L0_v),
	  .DataOut (ReadNextMB_H_L0)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_ArrayAddress_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ArrayAddress_L_L1_v),
	  .DataOut (ArrayAddress_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_ArrayAddress_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ArrayAddress_H_L1_v),
	  .DataOut (ArrayAddress_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_NextMB_Index_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (NextMB_Index_L_L1_v),
	  .DataOut (NextMB_Index_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L1))
	  Mux_NextMB_Index_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (NextMB_Index_H_L1_v),
	  .DataOut (NextMB_Index_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (MemReadEn_L_L1_v),
	  .DataOut (MemReadEn_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (MemReadEn_H_L1_v),
	  .DataOut (MemReadEn_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ReadNextMB_L_L1_v),
	  .DataOut (ReadNextMB_L_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L1
	 (.Select  (Owner_L1),
	  .DataIn  (ReadNextMB_H_L1_v),
	  .DataOut (ReadNextMB_H_L1)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_ArrayAddress_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ArrayAddress_L_L2_v),
	  .DataOut (ArrayAddress_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_ArrayAddress_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ArrayAddress_H_L2_v),
	  .DataOut (ArrayAddress_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_NextMB_Index_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (NextMB_Index_L_L2_v),
	  .DataOut (NextMB_Index_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (AIW_L2))
	  Mux_NextMB_Index_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (NextMB_Index_H_L2_v),
	  .DataOut (NextMB_Index_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (MemReadEn_L_L2_v),
	  .DataOut (MemReadEn_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_MemReadEn_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (MemReadEn_H_L2_v),
	  .DataOut (MemReadEn_H_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_L_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ReadNextMB_L_L2_v),
	  .DataOut (ReadNextMB_L_L2)
    );

MC_Mux
	#(.N (NC),
	  .W (1))
	  Mux_ReadNextMB_H_L2
	 (.Select  (Owner_L2),
	  .DataIn  (ReadNextMB_H_L2_v),
	  .DataOut (ReadNextMB_H_L2)
    );
```

</details>

<div dir="rtl">

### ۷-د. نه memory، هر کدام فقط یک نسخه

هر layer سه memory دارد: جدول خودش (`DataStructure`) و دو ضریب layer بعدی (`Coeff_M` و `Coeff_B`). این
همان چیزی است که در GEMA داخل `Layer0`، `Layer1` و `Layer2` بود:

| layer | جدول | ضریب‌های layer بعد |
|---|---|---|
| 0 | `Layer0_DataStructure` | `Layer1_Coeff_M`، `Layer1_Coeff_B` |
| 1 | `Layer1_DataStructure` | `Layer2_Coeff_M`، `Layer2_Coeff_B` |
| 2 | `Layer2_DataStructure` | `Layer3_Coeff_M`، `Layer3_Coeff_B` |

مهم: هر memory **یک** نسخه دارد، هر چقدر هم `NC` بزرگ باشد. توضیح سرِ فایل می‌گوید یک نسخه برای هر
هسته، با سه هسته، 49% از تراشه را می‌گرفت.

layer 3 مشترک نیست: هر هسته `MemoryController` و buffer خودش را دارد و داده را از memory بیرونی می‌آورد
(فصل [فایل‌های عوض‌نشده](Unchanged.md)).

</div>

<details>
<summary dir="rtl">کد دقیق نه memory (خط 946 تا 1054 در MC_Top.v)</summary>

```verilog
// The shared layer memories: one copy each, whatever NC is. Dual port: A carries
// the low lane, B the high lane, because ONE core walks both at once.
Layer0_DataStructure
	  L0_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L0),
	  .addra (ArrayAddress_L_L0),
	  .douta (ArrayData_L_L0),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L0),
	  .addrb (ArrayAddress_H_L0),
	  .doutb (ArrayData_H_L0)
    );

Layer1_Coeff_M
	  L0_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_M_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_M_H_L0)
    );

Layer1_Coeff_B
	  L0_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L0),
	  .addra (NextMB_Index_L_L0),
	  .douta (NextLayer_B_L_L0),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L0),
	  .addrb (NextMB_Index_H_L0),
	  .doutb (NextLayer_B_H_L0)
    );

Layer1_DataStructure
	  L1_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L1),
	  .addra (ArrayAddress_L_L1),
	  .douta (ArrayData_L_L1),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L1),
	  .addrb (ArrayAddress_H_L1),
	  .doutb (ArrayData_H_L1)
    );

Layer2_Coeff_M
	  L1_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L1),
	  .addra (NextMB_Index_L_L1),
	  .douta (NextLayer_M_L_L1),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L1),
	  .addrb (NextMB_Index_H_L1),
	  .doutb (NextLayer_M_H_L1)
    );

Layer2_Coeff_B
	  L1_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L1),
	  .addra (NextMB_Index_L_L1),
	  .douta (NextLayer_B_L_L1),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L1),
	  .addrb (NextMB_Index_H_L1),
	  .doutb (NextLayer_B_H_L1)
    );

Layer2_DataStructure
	  L2_DS
	 (.clka  (Clk),
	  .ena   (MemReadEn_L_L2),
	  .addra (ArrayAddress_L_L2),
	  .douta (ArrayData_L_L2),
	  .clkb  (Clk),
	  .enb   (MemReadEn_H_L2),
	  .addrb (ArrayAddress_H_L2),
	  .doutb (ArrayData_H_L2)
    );

Layer3_Coeff_M
	  L2_M_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L2),
	  .addra (NextMB_Index_L_L2),
	  .douta (NextLayer_M_L_L2),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L2),
	  .addrb (NextMB_Index_H_L2),
	  .doutb (NextLayer_M_H_L2)
    );

Layer3_Coeff_B
	  L2_B_Mem
	 (.clka  (Clk),
	  .ena   (ReadNextMB_L_L2),
	  .addra (NextMB_Index_L_L2),
	  .douta (NextLayer_B_L_L2),
	  .clkb  (Clk),
	  .enb   (ReadNextMB_H_L2),
	  .addrb (NextMB_Index_H_L2),
	  .doutb (NextLayer_B_H_L2)
    );
```

</details>

<div dir="rtl">

## ۸. memory بیرونی: TI و DNA مرجع

همه‌ی هسته‌ها memory بیرونی مشترک دارند. ولی اینجا هسته منتظر نوبت نمی‌ماند (`Interrupt` ندارد). به‌جایش
هر درخواست جدا نوبت می‌گیرد، و جواب طبق ترتیب درخواست‌ها به صاحبش برمی‌گردد. اگر درخواستی نوبت نگیرد،
نگه داشته می‌شود و بعداً فرستاده می‌شود؛ هسته فقط `Ready` را دیرتر می‌بیند.

### ۸-الف. جدول TI: دو `MC_Port`

- `Port_TI_L`: درخواست‌های TI مسیر L **همه‌ی** هسته‌ها، به `TIAddress_L`.
- `Port_TI_H`: درخواست‌های TI مسیر H همه‌ی هسته‌ها، به `TIAddress_H`.

درخواست TI همیشه یک کلمه است، پس `ReqBurst = 0` و `ReqBurstEnd = 1` ثابت داده شده‌اند.

</div>

<details>
<summary dir="rtl">کد دقیق دو MC_Port برای TI (خط 1056 تا 1110 در MC_Top.v)</summary>

```verilog
// The external memory ports take each core's strobes per request and route the
// answers back by issue order. The index (TI) streams: one port per lane.
MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_L
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_L_v),
	  .ReqRead       (ReadTI_L_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_L_v),
	  .ReqData       (TransformedIndex_L_v),
	  .MemAddress    (TIAddress_L),
	  .MemRead       (TIRead_L),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_L),
	  .MemData       (TIData_L),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );

MC_Port
	#(.N  (NC),
	  .AW (MIW),
	  .DW (MIW))
	  Port_TI_H
	 (.Clk           (Clk),
	  .Reset         (Reset),
	  .ReqAddress    (TIAddressReg_H_v),
	  .ReqRead       (ReadTI_H_v),
	  .ReqBurst      ({NC{1'b0}}),
	  .ReqBurstEnd   ({NC{1'b1}}),
	  .ReqFirstWord  ({NC{1'b0}}),
	  .ReqReady      (TIReady_H_v),
	  .ReqData       (TransformedIndex_H_v),
	  .MemAddress    (TIAddress_H),
	  .MemRead       (TIRead_H),
	  .MemBurst      (),
	  .MemBurstEnd   (),
	  .MemFirstWord  (),
	  .MemReady      (TIReady_H),
	  .MemData       (TIData_H),
	  .Deferred      (),
	  .PeerGrant     ({NC{1'b0}}),
	  .Grant         (),
	  .AnswerAddress ()
    );
```

</details>

<div dir="rtl">

### ۸-ب. DNA مرجع: `MC_PortPool`

![pool](fig/MC_Top/fig_pool.svg)

دو کانال هست: کانال A (pinهای `Genome*_L`) و کانال B (pinهای `Genome*_H`). پشت هر کانال همان memory است.

- **`POOL = 1` (پیش‌فرض):** هسته‌های `0` تا `(NC+1)/2 - 1` روی کانال A هستند و بقیه روی کانال B. هر دو
  مسیر L و H یک هسته روی **یک** کانال‌اند. با `NC = 4`: هسته‌های 0 و 1 روی A، هسته‌های 2 و 3 روی B.
- **ادغام (MERGE):** اگر مسیر L و H یک هسته در یک کلاک **همان** کلمه را بخواهند، فقط یک درخواست می‌رود و
  جواب به هر دو مسیر داده می‌شود.
- **`POOL = 2`:** درخواست اول به کانال خودش می‌رود. اگر همان‌جا نوبت نگرفت، به کانال دیگر هم پیشنهاد
  می‌شود (پارامتر `XDISPATCH = POOL - 1` در `MC_PortPool`).

</div>

<details>
<summary dir="rtl">کد دقیق MC_PortPool (خط 1112 تا 1156 در MC_Top.v)</summary>

```verilog
// The genome streams (WORK-POOL-01). POOL=1: cores 0 .. (NC+1)/2-1 use channel A,
// the rest channel B, both lanes of a core on the same one, so a word both lanes
// ask for in the same cycle is fetched once. POOL=2: a request goes to its home
// channel first and, if not taken on its edge, to the other one. The memory does
// not change: two channels, the same block behind each. Measured at NC=4, L=1024:
// one port per lane (old POOL=0) 55,919 clocks against 49,556.
MC_PortPool
	#(.N         (NC),
	  .AW        (MIW+1),
	  .DW        (ADW),
	  .ANSCHK    (POOLANSCHK),
	  .REQREG    (POOLREG),
	  .XDISPATCH (POOL - 1),
	  .LOOKAHEAD (POOLLOOKAHEAD))
	  Pool
	 (.Clk         (Clk),
	  .Reset       (Reset),
	  .Address_L   (Address_L_v),
	  .Read_L      (Read_L_v),
	  .Burst_L     (Burst_L_v),
	  .BurstEnd_L  (BurstEnd_L_v),
	  .Ready_L     (Ready_L_v),
	  .Data_L      (MemData_L_v),
	  .Address_H   (Address_H_v),
	  .Read_H      (Read_H_v),
	  .Burst_H     (Burst_H_v),
	  .BurstEnd_H  (BurstEnd_H_v),
	  .Ready_H     (Ready_H_v),
	  .Data_H      (MemData_H_v),
	  .Address_A   (GenomeAddress_L),
	  .Read_A      (GenomeRead_L),
	  .Burst_A     (Burst_L),
	  .BurstEnd_A  (BurstEnd_L),
	  .FirstWord_A (FirstWord_L),
	  .Ready_A     (GenomeReady_L),
	  .Data_A      (GenomeData_L),
	  .Address_B   (GenomeAddress_H),
	  .Read_B      (GenomeRead_H),
	  .Burst_B     (Burst_H),
	  .BurstEnd_B  (BurstEnd_H),
	  .FirstWord_B (FirstWord_H),
	  .Ready_B     (GenomeReady_H),
	  .Data_B      (GenomeData_H),
	  .Merged      ()
    );
```

</details>

<div dir="rtl">

### ۸-ج. `PIPEANS`: یک register روی جواب‌ها

با `PIPEANS = 1` همه‌ی جواب‌های memory بیرونی (`Ready`، `MemData`، `TIReady` و `TransformedIndex`) یک
کلاک دیرتر به هسته می‌رسند. portها و memory هیچ فرقی نمی‌بینند. پیش‌فرض `0` است: جواب مستقیم به هسته
می‌رود.

</div>

<details>
<summary dir="rtl">کد دقیق PIPEANS (خط 1158 تا 1262 در MC_Top.v)</summary>

```verilog
// WORK-FLOORPIPE-01 (PIPEANS): the cores see every memory answer one clock later;
// the ports and the memories see nothing different.
generate
	if (PIPEANS) begin : AnswerPipe
		reg [NC-1:0] Ready_L_Q;
		reg [NC-1:0] Ready_H_Q;
		reg [NC-1:0] TIReady_L_Q;
		reg [NC-1:0] TIReady_H_Q;
		reg [NC*ADW-1:0] MemData_L_Q;
		reg [NC*ADW-1:0] MemData_H_Q;
		reg [NC*MIW-1:0] TransformedIndex_L_Q;
		reg [NC*MIW-1:0] TransformedIndex_H_Q;

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Ready_L_Q <= {(NC){1'b0}};
		else
			Ready_L_Q <= Ready_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			Ready_H_Q <= {(NC){1'b0}};
		else
			Ready_H_Q <= Ready_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TIReady_L_Q <= {(NC){1'b0}};
		else
			TIReady_L_Q <= TIReady_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TIReady_H_Q <= {(NC){1'b0}};
		else
			TIReady_H_Q <= TIReady_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MemData_L_Q <= {(NC*ADW){1'b0}};
		else
			MemData_L_Q <= MemData_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			MemData_H_Q <= {(NC*ADW){1'b0}};
		else
			MemData_H_Q <= MemData_H_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TransformedIndex_L_Q <= {(NC*MIW){1'b0}};
		else
			TransformedIndex_L_Q <= TransformedIndex_L_v;

		end

		always @ (posedge Clk, posedge Reset) begin

		if(Reset)
			TransformedIndex_H_Q <= {(NC*MIW){1'b0}};
		else
			TransformedIndex_H_Q <= TransformedIndex_H_v;

		end

		assign Ready_L_In = Ready_L_Q;
		assign Ready_H_In = Ready_H_Q;
		assign TIReady_L_In = TIReady_L_Q;
		assign TIReady_H_In = TIReady_H_Q;
		assign MemData_L_In = MemData_L_Q;
		assign MemData_H_In = MemData_H_Q;
		assign TransformedIndex_L_In = TransformedIndex_L_Q;
		assign TransformedIndex_H_In = TransformedIndex_H_Q;
	end
	else begin : AnswerDirect
		assign Ready_L_In = Ready_L_v;
		assign Ready_H_In = Ready_H_v;
		assign TIReady_L_In = TIReady_L_v;
		assign TIReady_H_In = TIReady_H_v;
		assign MemData_L_In = MemData_L_v;
		assign MemData_H_In = MemData_H_v;
		assign TransformedIndex_L_In = TransformedIndex_L_v;
		assign TransformedIndex_H_In = TransformedIndex_H_v;
	end
endgenerate
```

</details>

<div dir="rtl">

## ۹. خود هسته‌ها

آخر فایل یک `generate` است که `NC` نسخه از `LISA` می‌سازد. اسم هر نسخه `cores[i].core` است.

به هر هسته این‌ها داده می‌شود:

- **مخصوص خودش:** تکه‌ی خودش از هر بردار، مثل `Start_v[gi]`، `InputData_v[gi*DW +: DW]` و
  `Interrupt_L0_v[gi]`.
- **مشترک برای همه:** جواب memoryهای layer، مثل `ArrayData_L_L0` و `NextLayer_M_L_L0`.
- **تنظیم پذیرفته‌شده:** `N_Q`، `NumOfReads_Q`، `NumOfChunks_Q` و `NInvalidBits_Q`.

و از هر هسته این‌ها بیرون می‌آید: آدرس‌های layer (به muxها)، درخواست‌های memory بیرونی (به portها)، خبرها
(`ip_start` و `ip_end`، به arbiterها) و جواب (`Finish`، `True`، `False`، `OutLow`، `OutHigh`، به
`MC_Result`).

</div>

<details>
<summary dir="rtl">کد دقیق هسته‌ها (خط 1264 تا 1392 در MC_Top.v)</summary>

```verilog
// the GEMA cores (unchanged LISA); scripts refer to them as cores[i].core
generate
	for (gi = 0; gi < NC; gi = gi + 1) begin : cores
		LISA
			#(.Precision (Precision),
			  .ADW       (ADW),
			  .DW        (DW),
			  .NBDW      (NBDW),
			  .NBNC      (NBNC),
			  .NBNR      (NBNR),
			  .AIW_L0    (AIW_L0),
			  .MW_L0     (MW_L0),
			  .BW_L0     (BW_L0),
			  .MW_out_L0 (MW_out_L0),
			  .BW_out_L0 (BW_out_L0),
			  .AIW_L1    (AIW_L1),
			  .MW_L1     (MW_L1),
			  .BW_L1     (BW_L1),
			  .MW_out_L1 (MW_out_L1),
			  .BW_out_L1 (BW_out_L1),
			  .AIW_L2    (AIW_L2),
			  .MW_L2     (MW_L2),
			  .BW_L2     (BW_L2),
			  .MW_out_L2 (MW_out_L2),
			  .BW_out_L2 (BW_out_L2),
			  .AIW_L3    (AIW_L3),
			  .MIW       (MIW),
			  .MW_L3     (MW_L3),
			  .BW_L3     (BW_L3))
			  core
			 (.Clk                (Clk),
			  .Reset              (Reset),
			  .Interrupt_L0       (Interrupt_L0_v[gi]),
			  .Interrupt_L1       (Interrupt_L1_v[gi]),
			  .Interrupt_L2       (Interrupt_L2_v[gi]),
			  .Start              (Start_v[gi]),
			  .InputDataReady     (InputDataReady_v[gi]),
			  .Ready_L            (Ready_L_In[gi]),
			  .Ready_H            (Ready_H_In[gi]),
			  .TIReady_L          (TIReady_L_In[gi]),
			  .TIReady_H          (TIReady_H_In[gi]),
			  .InputData          (InputData_v[gi*DW +: DW]),
			  .N                  (N_Q),
			  .NumOfReads         (NumOfReads_Q),
			  .NumOfChunks        (NumOfChunks_Q),
			  .NInvalidBits       (NInvalidBits_Q),
			  .MemData_L          (MemData_L_In[gi*ADW +: ADW]),
			  .MemData_H          (MemData_H_In[gi*ADW +: ADW]),
			  .TransformedIndex_L (TransformedIndex_L_In[gi*MIW +: MIW]),
			  .TransformedIndex_H (TransformedIndex_H_In[gi*MIW +: MIW]),
			  .ArrayData_L_L0     (ArrayData_L_L0),
			  .ArrayAddress_L_L0  (ArrayAddress_L_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .ArrayData_H_L0     (ArrayData_H_L0),
			  .ArrayAddress_H_L0  (ArrayAddress_H_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .NextLayer_M_L_L0   (NextLayer_M_L_L0),
			  .NextLayer_B_L_L0   (NextLayer_B_L_L0),
			  .NextLayer_M_H_L0   (NextLayer_M_H_L0),
			  .NextLayer_B_H_L0   (NextLayer_B_H_L0),
			  .NextMB_Index_L_L0  (NextMB_Index_L_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .NextMB_Index_H_L0  (NextMB_Index_H_L0_v[gi*AIW_L0 +: AIW_L0]),
			  .MemReadEn_L_L0     (MemReadEn_L_L0_v[gi]),
			  .MemReadEn_H_L0     (MemReadEn_H_L0_v[gi]),
			  .ReadNextMB_L_L0    (ReadNextMB_L_L0_v[gi]),
			  .ReadNextMB_H_L0    (ReadNextMB_H_L0_v[gi]),
			  .ArrayData_L_L1     (ArrayData_L_L1),
			  .ArrayAddress_L_L1  (ArrayAddress_L_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .ArrayData_H_L1     (ArrayData_H_L1),
			  .ArrayAddress_H_L1  (ArrayAddress_H_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .NextLayer_M_L_L1   (NextLayer_M_L_L1),
			  .NextLayer_B_L_L1   (NextLayer_B_L_L1),
			  .NextLayer_M_H_L1   (NextLayer_M_H_L1),
			  .NextLayer_B_H_L1   (NextLayer_B_H_L1),
			  .NextMB_Index_L_L1  (NextMB_Index_L_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .NextMB_Index_H_L1  (NextMB_Index_H_L1_v[gi*AIW_L1 +: AIW_L1]),
			  .MemReadEn_L_L1     (MemReadEn_L_L1_v[gi]),
			  .MemReadEn_H_L1     (MemReadEn_H_L1_v[gi]),
			  .ReadNextMB_L_L1    (ReadNextMB_L_L1_v[gi]),
			  .ReadNextMB_H_L1    (ReadNextMB_H_L1_v[gi]),
			  .ArrayData_L_L2     (ArrayData_L_L2),
			  .ArrayAddress_L_L2  (ArrayAddress_L_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .ArrayData_H_L2     (ArrayData_H_L2),
			  .ArrayAddress_H_L2  (ArrayAddress_H_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .NextLayer_M_L_L2   (NextLayer_M_L_L2),
			  .NextLayer_B_L_L2   (NextLayer_B_L_L2),
			  .NextLayer_M_H_L2   (NextLayer_M_H_L2),
			  .NextLayer_B_H_L2   (NextLayer_B_H_L2),
			  .NextMB_Index_L_L2  (NextMB_Index_L_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .NextMB_Index_H_L2  (NextMB_Index_H_L2_v[gi*AIW_L2 +: AIW_L2]),
			  .MemReadEn_L_L2     (MemReadEn_L_L2_v[gi]),
			  .MemReadEn_H_L2     (MemReadEn_H_L2_v[gi]),
			  .ReadNextMB_L_L2    (ReadNextMB_L_L2_v[gi]),
			  .ReadNextMB_H_L2    (ReadNextMB_H_L2_v[gi]),
			  .Address_L          (Address_L_v[gi*(MIW+1) +: (MIW+1)]),
			  .Address_H          (Address_H_v[gi*(MIW+1) +: (MIW+1)]),
			  .TIAddressReg_L     (TIAddressReg_L_v[gi*MIW +: MIW]),
			  .TIAddressReg_H     (TIAddressReg_H_v[gi*MIW +: MIW]),
			  .ChunkCounter       (ChunkCounter_v[gi*NBNC +: NBNC]),
			  .OutLow             (OutLow_v[gi*MIW +: MIW]),
			  .OutHigh            (OutHigh_v[gi*MIW +: MIW]),
			  .InputDataReceived  (InputDataReceived_v[gi]),
			  .Read_L             (Read_L_v[gi]),
			  .Read_H             (Read_H_v[gi]),
			  .Burst_L            (Burst_L_v[gi]),
			  .Burst_H            (Burst_H_v[gi]),
			  .FirstWord_L        (FirstWord_L_v[gi]),
			  .FirstWord_H        (FirstWord_H_v[gi]),
			  .BurstEnd_L         (BurstEnd_L_v[gi]),
			  .BurstEnd_H         (BurstEnd_H_v[gi]),
			  .ReadTI_L           (ReadTI_L_v[gi]),
			  .ReadTI_H           (ReadTI_H_v[gi]),
			  .CorrectedChunk     (CorrectedChunk_v[gi]),
			  .Finish             (Finish_v[gi]),
			  .True               (True_v[gi]),
			  .False              (False_v[gi]),
			  .Done               (Done_v[gi]),
			  .ip_end_L_L0        (ip_end_L_L0_v[gi]),
			  .ip_end_H_L0        (ip_end_H_L0_v[gi]),
			  .ip_end_L_L1        (ip_end_L_L1_v[gi]),
			  .ip_end_H_L1        (ip_end_H_L1_v[gi]),
			  .ip_end_L_L2        (ip_end_L_L2_v[gi]),
			  .ip_end_H_L2        (ip_end_H_L2_v[gi]),
			  .ip_start_L0        (ip_start_L0_v[gi]),
			  .ip_start_L1        (ip_start_L1_v[gi]),
			  .ip_start_L2        (ip_start_L2_v[gi])
		    );
	end
endgenerate

endmodule
```

</details>

<div dir="rtl">

## ۱۰. همه با هم، با یک read

1. بیرون تنظیم را می‌دهد. `CfgAccept`، و registerهای `_Q` پر می‌شوند.
2. chunkهای read 0 با `FillData` می‌آیند. `MC_Scheduler` آن‌ها را به buffer 0 می‌فرستد.
3. read کامل است: `BufferWriteLast`، و `ReadSeq` یکی زیاد می‌شود. `MC_Start` هسته‌ی 0 را راه می‌اندازد.
4. هسته‌ی 0 به layer 0 می‌رسد: `ip_start_L0`. اگر کسی دیگر layer 0 را نگه نداشته باشد، صاحبش می‌شود.
5. هر دو مسیر layer 0 را تمام می‌کنند و layer 0 آزاد می‌شود. همین برای layer 1 و 2 تکرار می‌شود.
6. layer 3 و prefetching از memory بیرونی و از طریق `MC_PortPool` و `MC_Port`ها می‌خوانند.
7. هسته `Finish` می‌دهد. buffer آزاد می‌شود و بسته وارد `MC_Result` می‌شود.
8. `ResultValid = 1`. وقتی بیرون `ResultReady` داد، جواب می‌رود و `ReadsDone` یکی زیاد می‌شود.

## ۱۱. چه اندازه‌گیری شده است؟

در simulation با `NC = 4`، طول read `L = 1024` و 500 read، FGEMA به **49,556 کلاک** نیاز دارد و جواب
**همه‌ی** readها برابر جواب GEMA است (500 از 500). مدل DRAM در `sim/tb_fgema.v` همان مدل خود GEMA است
(`tRCD = 11` و `tCAS = 11`).

</div>
