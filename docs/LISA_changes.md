<div dir="rtl">

# تغییرات `rtl/LISA.v` نسبت به نسخه‌ی اصلی GEMA

`LISA.v` ماژول top یک GEMA core است. FGEMA همان فایل GEMA را به کار می‌برد و فقط interface آن را
تغییر می‌دهد، به سه دلیل:

- `mc_top` بتواند layer memoryها را بین coreها share کند؛
- وقتی یک core دیگر یک layer مشترک را در اختیار دارد، این core را stall کند؛
- ببیند هر search stage کی شروع و کی تمام می‌شود.

این صفحه تک‌تک خط‌های تغییرکرده را همراه با شماره‌خط‌های GEMA و دلیل هر تغییر آورده است.

* **مرجع (نسخه‌ی اصلی):** فایل `LISA.v` از پروژه‌ی single-core خود GEMA
  (`hardware/ise-projects/gema-singlecore/LISA.v`). این فایل ۴۰۷ خط دارد، line endingهایش CRLF است
  و sha256 آن `ad85df4fdc21c083…` است.
* **FGEMA:** فایل [`rtl/LISA.v`](../rtl/LISA.v). با change markerها ۸۳۶ خط دارد و بدون آن‌ها ۵۵۷ خط.
  sha256 آن `805626758114e116…` است. همین فایل در 4-core package، در commit `6e4cdfc`، هم هست.

## تغییرها چطور علامت خورده‌اند و چطور می‌شود بررسی‌شان کرد

هر edit بین `//===== MCGEMA CHANGE #n START` و `//===== MCGEMA CHANGE #n END` قرار دارد. داخل هر
marker، هر خطی از GEMA که edit جایگزین یا حذف کرده، به شکل comment
`//       - GEMA had: <خط GEMA>` نگه داشته شده است.

اگر خط‌های جدید را حذف کنید، خط‌های `GEMA had` را uncomment کنید و markerها را بردارید، فایل GEMA
byte به byte برمی‌گردد (بعد از تبدیل CRLF به LF). اسکریپت
[modules/gema_core.md، بخش ۴](modules/gema_core.md) دقیقاً همین کار را می‌کند. این بررسی برای همین
صفحه دوباره اجرا شد و نتیجه **identical** بود.

برای فهرست کردن تغییرها، فایل GEMA با فایل FGEMA مقایسه شد. پیش از مقایسه، markerها و commentهای
`GEMA had` از فایل FGEMA حذف شدند و whitespace هم نادیده گرفته شد (`diff -w -B`). نتیجه: ۳۶ خط GEMA
حذف یا جایگزین شده و ۱۸۸ خط اضافه شده است (۷ خط از این ۱۸۸ خط، comment سرِ فایل است). همه‌ی این
خط‌ها در ادامه آمده‌اند.

## خلاصه

| چه چیزی | تعداد | اثر روی رفتار GEMA |
|---|---|---|
| parameterهای جدید | ۹ | فقط عرض سیگنال‌ها. مقدارها را `mc_top` تعیین می‌کند |
| input portهای جدید | ۵ stall input + ۱۸ memory-data input | stall: core منتظر می‌ماند تا core دیگری layer مشترک را رها کند |
| output portهای جدید | ۲۴ memory-address/enable output + ۲۴ handshake output | `mc_top` آن‌ها را می‌خواند |
| output portهای حذف‌شده | `Start_L0..L3`، `End_L0..L3`، `Search_L/H_L0..L2` (۱۴ تا) | فقط testbench profiler خود GEMA از آن‌ها استفاده می‌کرد |
| منطق داخلی حذف‌شده | ۴ wire به نام `End_Lk` و ۴ `assign` آن‌ها | profiler strobe بودند و هیچ چیز دیگری آن‌ها را نمی‌خواند |
| منطق داخلی اضافه‌شده | `assign Req = Corrected;` و ۲ wire declaration | `Req` کپی یک سیگنال موجود است. این دو wire قبلاً هم بدون declaration استفاده می‌شدند |
| اتصال‌های instance که تغییر کرده‌اند | `LISA_Datapath`، `ReadChunkHandling`، `Prediction`، `LISA_Controller` | portهای جدید به sub-moduleها پاس داده می‌شوند |
| فقط whitespace | تغییرهای #7، #9، #11، #13 | هیچ |

**داخل `LISA.v` هیچ state machine، عملیات datapath، comparison، counter یا محتوای حافظه‌ای تغییر
نکرده است.** تغییرهای رفتاری core، یعنی stall، stage handshakeها و shared memoryها، داخل
sub-moduleها انجام شده‌اند: `LISA_Datapath.v`، `Layer0..3.v`، `Prediction.v` و
`ReadChunkHandling.v`. جزئیات آن‌ها در [modules/gema_core.md](modules/gema_core.md) است. `LISA.v`
فقط این sub-moduleها را به بیرون وصل می‌کند.

## تغییرها یکی‌یکی

شماره‌خط‌های «FGEMA» مربوط به [`rtl/LISA.v`](../rtl/LISA.v) با markerها هستند. شماره‌خط‌های «GEMA»
مربوط به فایل اصلی GEMA هستند.

هر کد زیر، خط‌به‌خط و بدون هیچ تغییری، از [`rtl/LISA.v`](../rtl/LISA.v) کپی شده است، همراه با
markerها و خط‌های `GEMA had`. خط‌هایی که با `//       - GEMA had:` شروع می‌شوند، کد اصلی GEMA
هستند که حذف یا جایگزین شده‌اند. بقیه‌ی خط‌های داخل marker، کد FGEMA هستند.

### #1: سرِ فایل (ADDED، FGEMA 1-9)

یک comment block هفت‌خطی که می‌گوید مرجع از کجا آمده و markerها چطور کار می‌کنند. کدی ندارد.

کد دقیق تغییر #1 در `rtl/LISA.v`، خط‌های 1 تا 9:

</div>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA.v
// (hardware/ise-projects/gema-singlecore) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#13 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

<div dir="rtl">

### #2: parameterها و portها (MODIFIED، FGEMA 33-251، GEMA 24-95)

**parameterهای اضافه‌شده** (در GEMA آخرین parameter، `BW_L3 = 74` بود):

| parameter | مقدار | کاربرد |
|---|---|---|
| `MW_out_L0`، `BW_out_L0` | 88، 61 | عرض `NextLayer_M/B_*_L0` |
| `MW_out_L1`، `BW_out_L1` | 88، 67 | عرض `NextLayer_M/B_*_L1` |
| `MW_out_L2`، `BW_out_L2` | 88، 74 | عرض `NextLayer_M/B_*_L2` |
| `AIW`، `MW_out`، `BW_out` | 9، 88، 61 | declare شده‌اند و `mc_top` مقدارشان را می‌دهد، ولی هیچ جای `LISA.v` استفاده نمی‌شوند (بی‌اثر) |

parameterهای خود GEMA و مقدارهایشان تغییر نکرده‌اند.

**stall inputهای اضافه‌شده** (layer arbiterهای `mc_top` آن‌ها را drive می‌کنند):

</div>

```verilog
input Interrupt_L0, Interrupt_L1, Interrupt_L2, Interrupt_L3, Interrupt_per,
```

<div dir="rtl">

- `Interrupt_Lk` این core را نگه می‌دارد، تا وقتی که core دیگری از shared layer k استفاده می‌کند.
- `Interrupt_per` به `ReadChunkHandling` می‌رود.
- در published build (`TAGGED = 1`)، `mc_top` سیگنال‌های `Interrupt_L3` و `Interrupt_per` را به 0
  وصل کرده است.
- وقتی هر پنج input صفر باشند، core دقیقاً با timing خود GEMA کار می‌کند.

**memory portهای اضافه‌شده برای layerهای 0، 1 و 2:** برای هر layer ۱۴ port (۶ input و ۸ output)،
روی هم ۴۲ port. در GEMA این‌ها wireهای داخلی بین هر `Layerk` و block RAMهای خودش بودند. حالا port
شده‌اند تا یک نسخه از layer memory در `mc_top` به همه‌ی coreها سرویس بدهد:

</div>

```verilog
input  [ADW-1:0]       ArrayData_L_Lk,    ArrayData_H_Lk,
output [AIW_Lk-1:0]    ArrayAddress_L_Lk, ArrayAddress_H_Lk,
input  [MW_out_Lk-1:0] NextLayer_M_L_Lk,  NextLayer_M_H_Lk,
input  [BW_out_Lk-1:0] NextLayer_B_L_Lk,  NextLayer_B_H_Lk,
output [AIW_Lk-1:0]    NextMB_Index_L_Lk, NextMB_Index_H_Lk,
output                 MemReadEn_L_Lk,    MemReadEn_H_Lk,
output                 ReadNextMB_L_Lk,   ReadNextMB_H_Lk,
```

<div dir="rtl">

layer 3 مثل GEMA حافظه‌هایش را داخل core نگه می‌دارد. محتوای همه‌ی حافظه‌ها همان محتوای GEMA است.

**output portهای حذف‌شده** (GEMA، خط‌های 82-95):

</div>

```verilog
output Start_L0, Start_L1, Start_L2, Start_L3,
output End_L0,   End_L1,   End_L2,   End_L3,
output Search_L_L0, Search_H_L0, Search_L_L1, Search_H_L1, Search_L_L2, Search_H_L2
```

<div dir="rtl">

- `Start_Lk` به‌صورت یک wire داخلی باقی می‌ماند. GEMA آن را دو بار declare کرده بود، یک بار به‌عنوان
  port و یک بار به‌عنوان wire. wire declaration در خط 179 FGEMA همان خط GEMA است.
- `End_Lk`: بخش #3 را ببینید.
- `Search_*` با handshake `ip_start/ip_end` در جدول زیر جایگزین شده است.

**handshake outputهای اضافه‌شده** (۲۴ تا، که `mc_top` آن‌ها را می‌خواند):

| output | معنا | آیا `mc_top` از آن استفاده می‌کند |
|---|---|---|
| `ip_start_L0`، `ip_start_L1`، `ip_start_L2`، `ip_start_L3` | core، layer k را درخواست می‌کند | بله: request به layer arbiter |
| `ip_end_L_Lk`، `ip_end_H_Lk` (k = 0..3) | search سمت L یا H در layer k تمام شده است | بله: layer را آزاد می‌کند |
| `ip_start_L_Lk`، `ip_start_H_Lk` (k = 0..2) | search سمت L یا H در layer k شروع می‌شود | فقط debug output |
| `Switch_start`، `Switch_end` | core بین E-RMI و prefetching جابه‌جا می‌شود | بله: request و release به layer-3 arbiter |
| `Pip1` | layer 1 شروع شده، پس این core از اولین memory burst خود گذشته است | بله: staggered start (`mc_start`) |
| `Pip2` | همان معنا، برای layer 3 | فقط debug output |
| `Req` | برابر `Corrected` (بخش #5 را ببینید) | فقط debug output |
| `Req_p` | prefetching request از `Prediction` | فقط debug output |

کد دقیق تغییر #2 در `rtl/LISA.v`، خط‌های 33 تا 251:

</div>

```verilog
//===== MCGEMA CHANGE #2 START : MODIFIED vs GEMA (145 new line(s), replaces 72) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top); stage-switch handshake (E-RMI <-> prefetching) =====
//       - GEMA had: 	  parameter ADW       = 66,
//       - GEMA had: 	  parameter DW        = 42,
//       - GEMA had: 	  parameter NBDW      = 5,
//       - GEMA had: 	  parameter NBNC      = 8,
//       - GEMA had: 	  parameter NBNR      = 32,
//       - GEMA had:       parameter AIW_L0    = 9,
//       - GEMA had: 	  parameter MW_L0     = 88,
//       - GEMA had: 	  parameter BW_L0     = 11,
//       - GEMA had: 	  parameter AIW_L1    = 13,
//       - GEMA had: 	  parameter MW_L1     = 88,
//       - GEMA had: 	  parameter BW_L1     = 61,
//       - GEMA had:       parameter AIW_L2    = 17,
//       - GEMA had: 	  parameter MW_L2     = 88,
//       - GEMA had: 	  parameter BW_L2     = 67,
//       - GEMA had: 	  parameter AIW_L3    = 8,
//       - GEMA had: 	  parameter MIW       = 24,
//       - GEMA had: 	  parameter MW_L3     = 88,
//       - GEMA had: 	  parameter BW_L3     = 74)
//       - GEMA had: 	 (input                   Clk,
//       - GEMA had: 	  input                   Reset,
//       - GEMA had: 	  input                   Start,
//       - GEMA had: 	  input                   InputDataReady,
//       - GEMA had: 	  input                   Ready_L,
//       - GEMA had: 	  input                   Ready_H,
//       - GEMA had: 	  input                   TIReady_L,
//       - GEMA had: 	  input                   TIReady_H,
//       - GEMA had: 	  input      [DW-1:0]     InputData,
//       - GEMA had: 	  input      [MIW-1:0]    N,
//       - GEMA had: 	  input      [NBNR-1:0]   NumOfReads,
//       - GEMA had: 	  input      [NBNC-1:0]   NumOfChunks,
//       - GEMA had: 	  input      [NBDW-1:0]   NInvalidBits,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_L,
//       - GEMA had: 	  input      [ADW-1:0]    MemData_H,
//       - GEMA had: 	  input      [MIW-1:0]    TransformedIndex_L,
//       - GEMA had: 	  input      [MIW-1:0]    TransformedIndex_H,
//       - GEMA had:       output     [MIW:0]      Address_L,
//       - GEMA had: 	  output     [MIW:0]      Address_H,
//       - GEMA had: 	  output     [MIW-1:0]    TIAddressReg_L,
//       - GEMA had: 	  output     [MIW-1:0]    TIAddressReg_H,
//       - GEMA had: 	  output     [NBNC-1:0]   ChunkCounter,
//       - GEMA had: 	  output reg [MIW-1:0]    OutLow,
//       - GEMA had: 	  output reg [MIW-1:0]    OutHigh,
//       - GEMA had: 	  output                  InputDataReceived,
//       - GEMA had: 	  output                  Read_L,
//       - GEMA had: 	  output                  Read_H,
//       - GEMA had: 	  output                  Burst_L,
//       - GEMA had: 	  output                  Burst_H,
//       - GEMA had: 	  output                  FirstWord_L,
//       - GEMA had: 	  output                  FirstWord_H,
//       - GEMA had: 	  output                  BurstEnd_L,
//       - GEMA had: 	  output                  BurstEnd_H,
//       - GEMA had: 	  output                  ReadTI_L,
//       - GEMA had: 	  output                  ReadTI_H,
//       - GEMA had: 	  output                  CorrectedChunk,
//       - GEMA had: 	  output                  Finish,
//       - GEMA had: 	  output                  True,
//       - GEMA had: 	  output                  False,
//       - GEMA had: 	  output                  Done,
//       - GEMA had: 	output Start_L0,
//       - GEMA had: 	output Start_L1,
//       - GEMA had: 	output Start_L2,
//       - GEMA had: 	output Start_L3,
//       - GEMA had: 	output End_L0,
//       - GEMA had: 	output End_L1,
//       - GEMA had: 	output End_L2,
//       - GEMA had: 	output End_L3,
//       - GEMA had: 		  output Search_L_L0,
//       - GEMA had: output Search_H_L0,
//       - GEMA had: output Search_L_L1,
//       - GEMA had: output Search_H_L1,
//       - GEMA had: output Search_L_L2,
//       - GEMA had: output Search_H_L2
	parameter ADW       = 66,
	parameter DW        = 42,
	parameter NBDW      = 5,
	parameter NBNC      = 8,
	parameter NBNR      = 32,
	parameter AIW_L0    = 9,
	parameter MW_L0     = 88,
	parameter BW_L0     = 11,
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
	parameter AIW_L1    = 13,
	parameter MW_L1     = 88,
	parameter BW_L1     = 61,
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
	parameter AIW_L2    = 17,
	parameter MW_L2     = 88,
	parameter BW_L2     = 67,
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
	//
	parameter AIW_L3    = 8,
	parameter MIW       = 24,
	parameter MW_L3     = 88,
	parameter BW_L3     = 74,
	parameter AIW       = 9,
	parameter MW_out    = 88,
	parameter BW_out    = 61)
	(input                  Clk,
	input                   Reset,
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
	input					Interrupt_L3,
	input					Interrupt_per,
	input                   Start,
	input                   InputDataReady,
	input                   Ready_L,
	input                   Ready_H,
	input                   TIReady_L,
	input                   TIReady_H,
	input  [DW-1:0]     	InputData,
	input  [MIW-1:0]    	N,
	input  [NBNR-1:0]   	NumOfReads,
	input  [NBNC-1:0]   	NumOfChunks,
	input  [NBDW-1:0]   	NInvalidBits,
	input  [ADW-1:0]    	MemData_L,
	input  [ADW-1:0]    	MemData_H,
	input  [MIW-1:0]    	TransformedIndex_L,
	input  [MIW-1:0]    	TransformedIndex_H,
	//
	input  [ADW-1:0]        ArrayData_L_L0,
	output [AIW_L0-1:0]     ArrayAddress_L_L0,
	input  [ADW-1:0]        ArrayData_H_L0,
	output [AIW_L0-1:0]     ArrayAddress_H_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_L_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_L_L0,
	input  [MW_out_L0-1:0]  NextLayer_M_H_L0,
	input  [BW_out_L0-1:0]  NextLayer_B_H_L0,
	output [AIW_L0-1:0]     NextMB_Index_L_L0,
	output [AIW_L0-1:0]     NextMB_Index_H_L0,
	output                  MemReadEn_L_L0,
	output                  MemReadEn_H_L0,
	output                  ReadNextMB_L_L0,
	output                  ReadNextMB_H_L0,
	//
	input  [ADW-1:0]        ArrayData_L_L1,
	output [AIW_L1-1:0]     ArrayAddress_L_L1,
	input  [ADW-1:0]        ArrayData_H_L1,
	output [AIW_L1-1:0]     ArrayAddress_H_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_L_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_L_L1,
	input  [MW_out_L1-1:0]  NextLayer_M_H_L1,
	input  [BW_out_L1-1:0]  NextLayer_B_H_L1,
	output [AIW_L1-1:0]     NextMB_Index_L_L1,
	output [AIW_L1-1:0]     NextMB_Index_H_L1,
	output                  MemReadEn_L_L1,
	output                  MemReadEn_H_L1,
	output                  ReadNextMB_L_L1,
	output                  ReadNextMB_H_L1,
	//
	input  [ADW-1:0]        ArrayData_L_L2,
	output [AIW_L2-1:0]     ArrayAddress_L_L2,
	input  [ADW-1:0]        ArrayData_H_L2,
	output [AIW_L2-1:0]     ArrayAddress_H_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_L_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_L_L2,
	input  [MW_out_L2-1:0]  NextLayer_M_H_L2,
	input  [BW_out_L2-1:0]  NextLayer_B_H_L2,
	output [AIW_L2-1:0]     NextMB_Index_L_L2,
	output [AIW_L2-1:0]     NextMB_Index_H_L2,
	output                  MemReadEn_L_L2,
	output                  MemReadEn_H_L2,
	output                  ReadNextMB_L_L2,
	output                  ReadNextMB_H_L2,
	//
	output     [MIW:0]      Address_L, 
	output     [MIW:0]      Address_H,
	output     [MIW-1:0]    TIAddressReg_L,
	output     [MIW-1:0]    TIAddressReg_H,
	output     [NBNC-1:0]   ChunkCounter, 
	output reg [MIW-1:0]    OutLow, 
	output reg [MIW-1:0]    OutHigh,
	output                  InputDataReceived,
	output                  Read_L,
	output                  Read_H,
	output                  Burst_L,
	output                  Burst_H,
	output                  FirstWord_L,
	output                  FirstWord_H,
	output                  BurstEnd_L,
	output                  BurstEnd_H,
	output                  ReadTI_L,
	output                  ReadTI_H,
	output                  CorrectedChunk,
	output                  Finish, 
	output                  True, 
	output                  False,  
	output                  Done, 
	output				    Pip1,   
	output				    Pip2,
	output ip_start_L_L0,
	output ip_end_L_L0,
	output ip_start_H_L0,
	output ip_end_H_L0,
	output ip_start_L_L1,
	output ip_end_L_L1,
	output ip_start_H_L1,
	output ip_end_H_L1,
	output ip_start_L_L2,
	output ip_end_L_L2,
	output ip_start_H_L2,
	output ip_end_H_L2,
	output ip_start_L0,
	output ip_start_L1,
	output ip_start_L2,
	output Req,
	output Switch_start,
	output Switch_end,
	output Req_p,
	output ip_start_L3,
	output ip_end_L_L3,
	output ip_end_H_L3
//===== MCGEMA CHANGE #2 END =====
```

<div dir="rtl">

### #3: حذف `End_L0..L3` (REMOVED، FGEMA 253-263، GEMA 97-105)

</div>

```verilog
wire End_L0; wire End_L1; wire End_L2; wire End_L3;
assign End_L0 = Corrected_L0 | RangeViolation_L0;   // and the same for L1, L2, L3
```

<div dir="rtl">

این‌ها strobeهای «stage تمام شد» برای هر layer در GEMA بودند و فقط layer profiler تست‌بنچ GEMA از
آن‌ها استفاده می‌کرد. حالا پایان هر stage با `ip_end_*` گزارش می‌شود.

کد دقیق تغییر #3 در `rtl/LISA.v`، خط‌های 253 تا 263:

</div>

```verilog
//===== MCGEMA CHANGE #3 : REMOVED vs GEMA (9 line(s)) — per-layer End_L0..L3 strobes removed with their ports; only GEMA's testbench layer profiler used them, the end of a stage is now reported by the ip_end handshake =====
//       - GEMA had: 
//       - GEMA had: wire End_L0;
//       - GEMA had: wire End_L1;
//       - GEMA had: wire End_L2;
//       - GEMA had: wire End_L3;
//       - GEMA had: assign End_L0 = Corrected_L0 | RangeViolation_L0;
//       - GEMA had: assign End_L1 = Corrected_L1 | RangeViolation_L1;
//       - GEMA had: assign End_L2 = Corrected_L2 | RangeViolation_L2;
//       - GEMA had: assign End_L3 = Corrected_L3 | RangeViolation_L3;
//===== MCGEMA CHANGE #3 END =====
```

<div dir="rtl">

### #4: دو wire declaration (ADDED، FGEMA 336-341، بعد از خط 177 GEMA)

</div>

```verilog
wire ArrayReady_L;
wire ArrayReady_H;
```

<div dir="rtl">

GEMA خروجی‌های `ArrayReady_L/H` از `LISA_Controller` را بدون declaration به این نام‌ها وصل می‌کرد.
در این حالت Verilog خودش implicit wireهای یک‌بیتی می‌سازد. این declaration همان را صریح می‌کند. هیچ
چیزی این دو سیگنال را نمی‌خواند، پس netlist تغییری نمی‌کند (بخش #12 را ببینید).

کد دقیق تغییر #4 در `rtl/LISA.v`، خط‌های 336 تا 341:

</div>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (4 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01: see CHANGE #12 (controller instance). Declared before use, as Verilog-2001
// requires and as every other net in this file already is.
wire              ArrayReady_L;
wire              ArrayReady_H;
//===== MCGEMA CHANGE #4 END =====
```

<div dir="rtl">

### #5: سیگنال `Req` (ADDED، FGEMA 343-345، بعد از خط 178 GEMA)

</div>

```verilog
assign Req = Corrected;
```

<div dir="rtl">

کپی سیگنال `Corrected` که در GEMA از قبل وجود داشت، روی یک output port جدید، برای debug.

کد دقیق تغییر #5 در `rtl/LISA.v`، خط‌های 343 تا 345:

</div>

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — resource request toward the management layer (mc_top): Req follows Corrected =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #5 END =====
```

<div dir="rtl">

### #6: instance ماژول `LISA_Datapath` (MODIFIED، FGEMA 389-578، GEMA 222-283)

اتصال‌هایی که به E-RMI datapath اضافه شده‌اند:

* `.Interrupt_L0` تا `.Interrupt_L3`: همان stall inputهای جدید؛
* ۴۲ memory port از بخش #2، هر کدام به port همنام خودش وصل است؛
* `.Pip1`، `.Pip2` و outputهای `ip_start/ip_end` از بخش #2، به جای `.Search_L_L0` تا `.Search_H_L2`
  در GEMA.

یک اتصال در GEMA comment شده بود و حالا وصل شده است:

</div>

```verilog
// GEMA:  //.FirstWord_L (FirstWordR_L),   //.FirstWord_H (FirstWordR_H),
// FGEMA:   .FirstWord_L (FirstWord_L),      .FirstWord_H (FirstWord_H),
```

<div dir="rtl">

**نکته:** این اتصال سیگنال `FirstWord` کارکردی نمی‌سازد.

- در GEMA، output `FirstWord_L/H` از `LISA` هیچ driverی ندارد، چون `assign` آن در خط 192 GEMA (خط 359
  FGEMA) comment شده است.
- در FGEMA این net به outputهای `FirstWord_L/H` در `LISA_Datapath` و `Prediction` وصل است، اما هیچ‌کدام
  از این دو sub-module آن‌ها را drive نمی‌کنند:
  - `LISA_Datapath.v:682` اتصال GEMA را همچنان comment نگه داشته است؛
  - `Prediction.v` این output را declare کرده ولی هیچ‌جا assign نمی‌کند.
- پس این net، درست مثل GEMA، هنوز driver ندارد.

کد دقیق تغییر #6 در `rtl/LISA.v`، خط‌های 389 تا 578:

</div>

```verilog
//===== MCGEMA CHANGE #6 START : MODIFIED vs GEMA (126 new line(s), replaces 62) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; layer memory interface promoted from internal wire to module port so the data structure can be shared between cores; stage start/end handshake reported to the management layer (mc_top) =====
//       - GEMA had: 	  .ADW       (ADW),
//       - GEMA had: 	  .DW        (DW),
//       - GEMA had:       .AIW_L0    (AIW_L0),
//       - GEMA had: 	  .MW_L0     (MW_L0),
//       - GEMA had: 	  .BW_L0     (BW_L0),
//       - GEMA had: 	  .AIW_L1    (AIW_L1),
//       - GEMA had: 	  .MW_L1     (MW_L1),
//       - GEMA had: 	  .BW_L1     (BW_L1),
//       - GEMA had:       .AIW_L2    (AIW_L2),
//       - GEMA had: 	  .MW_L2     (MW_L2),
//       - GEMA had: 	  .BW_L2     (BW_L2),
//       - GEMA had: 	  .AIW_L3    (AIW_L3),
//       - GEMA had: 	  .MIW       (MIW),
//       - GEMA had: 	  .MW_L3     (MW_L3),
//       - GEMA had: 	  .BW_L3     (BW_L3))
//       - GEMA had: 	  Datapath
//       - GEMA had: 	 (.Clk                (Clk),
//       - GEMA had: 	  .Reset              (Reset),
//       - GEMA had: 	  .Ready_L            (Ready_L),
//       - GEMA had: 	  .Ready_H            (Ready_H),
//       - GEMA had: 	  .HLDataSel          (HLDataSel),
//       - GEMA had: 	  .ZeroInvalidNTs     (ZeroInvalidNTs),
//       - GEMA had: 	  .Init               (Init),
//       - GEMA had: 	  .Start_L0           (Start_L0),
//       - GEMA had: 	  .Start_L1           (Start_L1),
//       - GEMA had: 	  .Start_L2           (Start_L2),
//       - GEMA had: 	  .Start_L3           (Start_L3),
//       - GEMA had: 	  .LoadMB_L0          (LoadMB_L0),
//       - GEMA had: 	  .LoadMB_L1          (LoadMB_L1),
//       - GEMA had: 	  .LoadMB_L2          (LoadMB_L2),
//       - GEMA had: 	  .LoadMB_L3          (LoadMB_L3),
//       - GEMA had: 	  .InputData_L        (InputData_L),
//       - GEMA had: 	  .InputData_H        (InputData_H),
//       - GEMA had: 	  .MemData_L          (MemData_L),
//       - GEMA had: 	  .MemData_H          (MemData_H),
//       - GEMA had: 	  .Address_L          (AddressL),
//       - GEMA had: 	  .Address_H          (AddressH),
//       - GEMA had: 	  .Read_L             (ReadL),
//       - GEMA had: 	  .Read_H             (ReadH),
//       - GEMA had: 	  .Burst_L            (BurstR_L),
//       - GEMA had: 	  .Burst_H            (BurstR_H),
//       - GEMA had: 	  //.FirstWord_L        (FirstWordR_L),
//       - GEMA had: 	  //.FirstWord_H        (FirstWordR_H),
//       - GEMA had: 	  .BurstEnd_L         (BurstEndR_L),
//       - GEMA had: 	  .BurstEnd_H         (BurstEndR_H),
//       - GEMA had: 	  .RangeViolation_L0  (RangeViolation_L0),
//       - GEMA had:       .RangeViolation_L1  (RangeViolation_L1),
//       - GEMA had:       .RangeViolation_L2  (RangeViolation_L2),
//       - GEMA had:       .RangeViolation_L3  (RangeViolation_L3),
//       - GEMA had: 	  .Corrected_L0       (Corrected_L0),
//       - GEMA had: 	  .Corrected_L1       (Corrected_L1),
//       - GEMA had: 	  .Corrected_L2       (Corrected_L2),
//       - GEMA had: 	  .Corrected_L3       (Corrected_L3),
//       - GEMA had: 	  .CorrectedArrayData (CorrectedArrayData),
//       - GEMA had: 	  .Next_Low           (Low),
//       - GEMA had: 	  .Next_High          (High),
//       - GEMA had: 	.Search_L_L0 (Search_L_L0),
//       - GEMA had: 	.Search_H_L0 (Search_H_L0),
//       - GEMA had: 	.Search_L_L1 (Search_L_L1),
//       - GEMA had: 	.Search_H_L1 (Search_H_L1),
//       - GEMA had: 	.Search_L_L2 (Search_L_L2),
//       - GEMA had: 	.Search_H_L2 (Search_H_L2)
	.ADW       (ADW),
	.DW        (DW),
	.AIW_L0    (AIW_L0),
	.MW_L0     (MW_L0),
	.BW_L0     (BW_L0),
	.AIW_L1    (AIW_L1),
	.MW_L1     (MW_L1),
	.BW_L1     (BW_L1),
	.AIW_L2    (AIW_L2),
	.MW_L2     (MW_L2),
	.BW_L2     (BW_L2),
	.AIW_L3    (AIW_L3),
	.MIW       (MIW),
	.MW_L3     (MW_L3),
	.BW_L3     (BW_L3))
	Datapath
	(.Clk               (Clk),
	.Reset              (Reset),
	.Interrupt_L0       (Interrupt_L0),
	.Interrupt_L1       (Interrupt_L1),
	.Interrupt_L2       (Interrupt_L2),
	.Interrupt_L3       (Interrupt_L3),
	.Ready_L            (Ready_L),
	.Ready_H            (Ready_H),
	.HLDataSel          (HLDataSel),
	.ZeroInvalidNTs     (ZeroInvalidNTs),
	.Init               (Init),
	.Start_L0           (Start_L0),
	.Start_L1           (Start_L1),
	.Start_L2           (Start_L2),
	.Start_L3           (Start_L3),
	.LoadMB_L0          (LoadMB_L0),
	.LoadMB_L1          (LoadMB_L1),
	.LoadMB_L2          (LoadMB_L2),
	.LoadMB_L3          (LoadMB_L3),
	.InputData_L        (InputData_L),
	.InputData_H        (InputData_H),
	.MemData_L          (MemData_L),
	.MemData_H          (MemData_H),
	//
	.ArrayData_L_L0 (ArrayData_L_L0),
	.ArrayAddress_L_L0 (ArrayAddress_L_L0),
	.ArrayData_H_L0 (ArrayData_H_L0),
	.ArrayAddress_H_L0 (ArrayAddress_H_L0),
	.NextLayer_M_L_L0 (NextLayer_M_L_L0),
	.NextLayer_B_L_L0 (NextLayer_B_L_L0),
	.NextLayer_M_H_L0 (NextLayer_M_H_L0),
	.NextLayer_B_H_L0 (NextLayer_B_H_L0),
	.NextMB_Index_L_L0 (NextMB_Index_L_L0),
	.NextMB_Index_H_L0 (NextMB_Index_H_L0),
	.MemReadEn_L_L0 (MemReadEn_L_L0),
	.MemReadEn_H_L0 (MemReadEn_H_L0),
	.ReadNextMB_L_L0 (ReadNextMB_L_L0),
	.ReadNextMB_H_L0 (ReadNextMB_H_L0),
	//
	.ArrayData_L_L1 (ArrayData_L_L1),
	.ArrayAddress_L_L1 (ArrayAddress_L_L1),
	.ArrayData_H_L1 (ArrayData_H_L1),
	.ArrayAddress_H_L1 (ArrayAddress_H_L1),
	.NextLayer_M_L_L1 (NextLayer_M_L_L1),
	.NextLayer_B_L_L1 (NextLayer_B_L_L1),
	.NextLayer_M_H_L1 (NextLayer_M_H_L1),
	.NextLayer_B_H_L1 (NextLayer_B_H_L1),
	.NextMB_Index_L_L1 (NextMB_Index_L_L1),
	.NextMB_Index_H_L1 (NextMB_Index_H_L1),
	.MemReadEn_L_L1 (MemReadEn_L_L1),
	.MemReadEn_H_L1 (MemReadEn_H_L1),
	.ReadNextMB_L_L1 (ReadNextMB_L_L1),
	.ReadNextMB_H_L1 (ReadNextMB_H_L1),
	//
	.ArrayData_L_L2 (ArrayData_L_L2),
	.ArrayAddress_L_L2 (ArrayAddress_L_L2),
	.ArrayData_H_L2 (ArrayData_H_L2),
	.ArrayAddress_H_L2 (ArrayAddress_H_L2),
	.NextLayer_M_L_L2 (NextLayer_M_L_L2),
	.NextLayer_B_L_L2 (NextLayer_B_L_L2),
	.NextLayer_M_H_L2 (NextLayer_M_H_L2),
	.NextLayer_B_H_L2 (NextLayer_B_H_L2),
	.NextMB_Index_L_L2 (NextMB_Index_L_L2),
	.NextMB_Index_H_L2 (NextMB_Index_H_L2),
	.MemReadEn_L_L2 (MemReadEn_L_L2),
	.MemReadEn_H_L2 (MemReadEn_H_L2),
	.ReadNextMB_L_L2 (ReadNextMB_L_L2),
	.ReadNextMB_H_L2 (ReadNextMB_H_L2),
	//
	.Address_L          (AddressL),
	.Address_H          (AddressH),
	.Read_L             (ReadL),
	.Read_H             (ReadH),
	.Burst_L            (BurstR_L),
	.Burst_H            (BurstR_H),
	.FirstWord_L		(FirstWord_L),
	.FirstWord_H		(FirstWord_H),
	.BurstEnd_L         (BurstEndR_L),
	.BurstEnd_H         (BurstEndR_H),
	.RangeViolation_L0  (RangeViolation_L0),
	.RangeViolation_L1  (RangeViolation_L1),
	.RangeViolation_L2  (RangeViolation_L2),
	.RangeViolation_L3  (RangeViolation_L3),
	.Corrected_L0       (Corrected_L0),
	.Corrected_L1       (Corrected_L1),
	.Corrected_L2       (Corrected_L2),
	.Corrected_L3       (Corrected_L3),
	.CorrectedArrayData (CorrectedArrayData),
	.Next_Low           (Low),
	.Next_High          (High),
	.Pip1				(Pip1),
	.Pip2	       	    (Pip2),
	.ip_start_L_L0 (ip_start_L_L0),
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_start_H_L0 (ip_start_H_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_start_L_L1 (ip_start_L_L1),
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_start_H_L1 (ip_start_H_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_start_L_L2 (ip_start_L_L2),
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_start_H_L2 (ip_start_H_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L0 (ip_start_L0),
	.ip_start_L1 (ip_start_L1),
	.ip_start_L2 (ip_start_L2),
	.ip_start_L3			 (ip_start_L3),
	.ip_end_L_L3			 (ip_end_L_L3),
	.ip_end_H_L3			 (ip_end_H_L3)
//===== MCGEMA CHANGE #6 END =====
```

<div dir="rtl">

### #7، #9، #11، #13: فقط whitespace

همان کد GEMA است، فقط فاصله‌گذاری یا خط‌های خالی فرق دارد (FGEMA 583-596، 675-684، 773-775، 832-834).

کد دقیق تغییر #7 در `rtl/LISA.v`، خط‌های 583 تا 596:

</div>

```verilog
//===== MCGEMA CHANGE #7 START : MODIFIED vs GEMA (6 new line(s), replaces 6) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	  .NBDW (NBDW),
//       - GEMA had: 	  .NBNC (NBNC),
//       - GEMA had: 	  .NBNR (NBNR),
//       - GEMA had: 	  .ADW  (ADW),
//       - GEMA had: 	  .MIW  (MIW)
//       - GEMA had: 	  )
	.NBDW (NBDW),
	.NBNC (NBNC),
	.NBNR (NBNR),
	.ADW  (ADW),
	.MIW  (MIW)
	)
//===== MCGEMA CHANGE #7 END =====
```

<div dir="rtl">

کد دقیق تغییر #9 در `rtl/LISA.v`، خط‌های 675 تا 684:

</div>

```verilog
//===== MCGEMA CHANGE #9 START : MODIFIED vs GEMA (4 new line(s), replaces 4) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	  .NBNC (NBNC),
//       - GEMA had: 	  .ADW  (ADW),
//       - GEMA had: 	  .NBDW (NBDW),
//       - GEMA had: 	  .MIW  (MIW))
	.NBNC (NBNC),
	.ADW  (ADW),
	.NBDW (NBDW),
	.MIW  (MIW))
//===== MCGEMA CHANGE #9 END =====
```

<div dir="rtl">

کد دقیق تغییر #11 در `rtl/LISA.v`، خط‌های 773 تا 775:

</div>

```verilog
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	 
//===== MCGEMA CHANGE #11 END =====
```

<div dir="rtl">

کد دقیق تغییر #13 در `rtl/LISA.v`، خط‌های 832 تا 834:

</div>

```verilog
//===== MCGEMA CHANGE #13 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #13 END =====
```

<div dir="rtl">

### #8: instance ماژول `ReadChunkHandling` (MODIFIED، FGEMA 598-671، GEMA 295-329)

</div>

```verilog
.Interrupt_per (Interrupt_per),     // new stall input
.Switch_start  (Switch_start)       // new handshake output
```

<div dir="rtl">

آخرین اتصال GEMA، یعنی `.HLDataSel (HLDataSel)`، یک کاما گرفته است.

کد دقیق تغییر #8 در `rtl/LISA.v`، خط‌های 598 تا 671:

</div>

```verilog
//===== MCGEMA CHANGE #8 START : MODIFIED vs GEMA (37 new line(s), replaces 35) — stall input from the management layer (mc_top): core waits here until the shared layer resource is granted; stage-switch handshake (E-RMI <-> prefetching) =====
//       - GEMA had: 	  (.Clk                   (Clk),
//       - GEMA had: 	   .Reset                 (Reset),
//       - GEMA had: 	   .Start                 (Start),
//       - GEMA had: 	   .InputDataReady        (InputDataReady),
//       - GEMA had: 	   .Corrected             (Corrected),
//       - GEMA had: 	   .MemoryRangeViolation  (RangeViolation),
//       - GEMA had: 	   .PredictionDone        (PredictionDone),
//       - GEMA had: 	   .N                     (N),
//       - GEMA had: 	   .NumOfReads            (NumOfReads),
//       - GEMA had: 	   .NumOfChunks           (NumOfChunks),
//       - GEMA had: 	   .NInvalidBits          (NInvalidBits),
//       - GEMA had: 	   .InputData             (InputData),
//       - GEMA had: 	   .Low                   (Low),
//       - GEMA had: 	   .High                  (High),
//       - GEMA had: 	   .CorrectedArrayData    (CorrectedArrayData),
//       - GEMA had: 	   .NumOfRemainedChunks   (NumOfRemainedChunks),
//       - GEMA had: 	   .TIAddress_L           (TIAddress_L),
//       - GEMA had: 	   .TIAddress_H           (TIAddress_H),
//       - GEMA had: 	   .OutLow                (Low_R),
//       - GEMA had: 	   .OutHigh               (High_R),
//       - GEMA had: 	   .InputData_L           (InputData_L),
//       - GEMA had: 	   .InputData_H           (InputData_H),
//       - GEMA had: 	   .ChunkCounter          (ChunkCounter),
//       - GEMA had: 	   .LoadOut               (LoadOut_R),
//       - GEMA had: 	   .StartProcess          (StartProcess),
//       - GEMA had: 	   .StartDataFetching     (StartDataFetching),
//       - GEMA had: 	   .InputDataReceived     (InputDataReceived_R),
//       - GEMA had: 	   .PredictionState       (PredictionState),
//       - GEMA had: 	   .Finish                (Finish_R),
//       - GEMA had: 	   .True                  (True_R),
//       - GEMA had: 	   .False                 (False_R),
//       - GEMA had: 	   .Done                  (Done),
//       - GEMA had: 	   .ZeroInvalidNTs        (ZeroInvalidNTs),
//       - GEMA had: 	   .HLDataSel             (HLDataSel)
//       - GEMA had: 	   );
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.Start                 (Start),
	.Interrupt_per		   (Interrupt_per),
	.InputDataReady        (InputDataReady),
	.Corrected             (Corrected),
	.MemoryRangeViolation  (RangeViolation),
	.PredictionDone        (PredictionDone),
	.N                     (N),
	.NumOfReads            (NumOfReads),
	.NumOfChunks           (NumOfChunks),
	.NInvalidBits          (NInvalidBits),
	.InputData             (InputData),
	.Low                   (Low),
	.High                  (High),
	.CorrectedArrayData    (CorrectedArrayData),
	.NumOfRemainedChunks   (NumOfRemainedChunks),
	.TIAddress_L           (TIAddress_L),
	.TIAddress_H           (TIAddress_H),
	.OutLow                (Low_R),
	.OutHigh               (High_R),
	.InputData_L           (InputData_L),
	.InputData_H           (InputData_H),
	.ChunkCounter          (ChunkCounter),
	.LoadOut               (LoadOut_R),
	.StartProcess          (StartProcess),
	.StartDataFetching     (StartDataFetching),
	.InputDataReceived     (InputDataReceived_R),
	.PredictionState       (PredictionState),
	.Finish                (Finish_R),
	.True                  (True_R),
	.False                 (False_R),
	.Done                  (Done),
	.ZeroInvalidNTs        (ZeroInvalidNTs),
	.HLDataSel             (HLDataSel),
	.Switch_start          (Switch_start)
	);
//===== MCGEMA CHANGE #8 END =====
```

<div dir="rtl">

### #10: instance ماژول `Prediction` (MODIFIED، FGEMA 686-771، GEMA 338-378)

</div>

```verilog
.FirstWord_L (FirstWord_L), .FirstWord_H (FirstWord_H),   // commented out in GEMA (see the note in #6)
.Switch_end  (Switch_end),                                  // new handshake output
.Req_p       (Req_p)                                        // new handshake output
```

<div dir="rtl">

کد دقیق تغییر #10 در `rtl/LISA.v`، خط‌های 686 تا 771:

</div>

```verilog
//===== MCGEMA CHANGE #10 START : MODIFIED vs GEMA (43 new line(s), replaces 41) — stage-switch handshake (E-RMI <-> prefetching); resource request raised toward the management layer (mc_top) =====
//       - GEMA had: 	 (.Clk                   (Clk),
//       - GEMA had: 	  .Reset                 (Reset),
//       - GEMA had: 	  .InputDataReady        (InputDataReady),
//       - GEMA had: 	  .StartDataFetching     (StartDataFetching),
//       - GEMA had: 	  .TIReady_L             (TIReady_L),
//       - GEMA had: 	  .TIReady_H             (TIReady_H),
//       - GEMA had: 	  .PDSDataReady_L        (Ready_L),
//       - GEMA had: 	  .PDSDataReady_H        (Ready_H),
//       - GEMA had: 	  .InputData             (InputData),
//       - GEMA had: 	  .NumOfRemainedChunks   (NumOfRemainedChunks),
//       - GEMA had: 	  .TIAddress_L           (TIAddress_L),
//       - GEMA had: 	  .TIAddress_H           (TIAddress_H),
//       - GEMA had: 	  .TransformedIndex_L    (TransformedIndex_L),
//       - GEMA had: 	  .TransformedIndex_H    (TransformedIndex_H),
//       - GEMA had: 	  .PredictionData_L      (MemData_L),
//       - GEMA had: 	  .PredictionData_H      (MemData_H),
//       - GEMA had: 	  .TransformedIndexCnt_L (PredictionAddress_L),
//       - GEMA had: 	  .TransformedIndexCnt_H (PredictionAddress_H),
//       - GEMA had: 	  .TIAddressReg_L        (TIAddressReg_L),
//       - GEMA had: 	  .TIAddressReg_H        (TIAddressReg_H),
//       - GEMA had: 	  .ReadTI_L              (ReadTI_L),
//       - GEMA had: 	  .ReadTI_H              (ReadTI_H),
//       - GEMA had: 	  .ReadP_L               (ReadP_L),
//       - GEMA had: 	  .ReadP_H               (ReadP_H),
//       - GEMA had: 	  .Burst_L               (BurstP_L),
//       - GEMA had: 	  .Burst_H               (BurstP_H),
//       - GEMA had: 	  //.FirstWord_L           (FirstWordP_L),
//       - GEMA had: 	  //.FirstWord_H           (FirstWordP_H),
//       - GEMA had: 	  .BurstEnd_L            (BurstEndP_L),
//       - GEMA had: 	  .BurstEnd_H            (BurstEndP_H),
//       - GEMA had: 	  .OutLow                (Low_P),
//       - GEMA had: 	  .OutHigh               (High_P),
//       - GEMA had: 	  .InputDataReceived     (InputDataReceived_P),
//       - GEMA had: 	  .MemDataReceived_L     (MemDataReceived_L),
//       - GEMA had: 	  .MemDataReceived_H     (MemDataReceived_H),
//       - GEMA had: 	  .LoadOut               (LoadOut_P),
//       - GEMA had: 	  .PredictionDone        (PredictionDone),
//       - GEMA had: 	  .True                  (True_P),
//       - GEMA had: 	  .False                 (False_P),
//       - GEMA had: 	  .Finish                (Finish_P)
//       - GEMA had: 	 );
	(.Clk                   (Clk),
	.Reset                 (Reset),
	.InputDataReady        (InputDataReady),
	.StartDataFetching     (StartDataFetching),
	.TIReady_L             (TIReady_L),
	.TIReady_H             (TIReady_H),
	.PDSDataReady_L        (Ready_L),
	.PDSDataReady_H        (Ready_H),
	.InputData             (InputData),
	.NumOfRemainedChunks   (NumOfRemainedChunks),
	.TIAddress_L           (TIAddress_L),
	.TIAddress_H           (TIAddress_H),
	.TransformedIndex_L    (TransformedIndex_L),
	.TransformedIndex_H    (TransformedIndex_H),
	.PredictionData_L      (MemData_L),
	.PredictionData_H      (MemData_H),
	.TransformedIndexCnt_L (PredictionAddress_L),
	.TransformedIndexCnt_H (PredictionAddress_H),
	.TIAddressReg_L        (TIAddressReg_L),
	.TIAddressReg_H        (TIAddressReg_H),
	.ReadTI_L              (ReadTI_L),
	.ReadTI_H              (ReadTI_H),
	.ReadP_L               (ReadP_L),
	.ReadP_H               (ReadP_H),
	.Burst_L               (BurstP_L),
	.Burst_H               (BurstP_H),
	.FirstWord_L		   (FirstWord_L),
	.FirstWord_H		   (FirstWord_H),
	.BurstEnd_L            (BurstEndP_L),
	.BurstEnd_H            (BurstEndP_H),
	.OutLow                (Low_P),
	.OutHigh               (High_P),
	.InputDataReceived     (InputDataReceived_P),
	.MemDataReceived_L     (MemDataReceived_L),
	.MemDataReceived_H     (MemDataReceived_H),
	.LoadOut               (LoadOut_P),
	.PredictionDone        (PredictionDone),
	.True                  (True_P),
	.False                 (False_P),
	.Finish                (Finish_P),
	.Switch_end            (Switch_end),
	.Req_p				   (Req_p)
	);
//===== MCGEMA CHANGE #10 END =====
```

<div dir="rtl">

### #12: instance ماژول `LISA_Controller` (MODIFIED، FGEMA 777-830، GEMA 382-403)

</div>

```verilog
.ArrayReady_L (ArrayReady_L),
.ArrayReady_H (ArrayReady_H),
```

<div dir="rtl">

دو output کنترلر حالا به wireهایی وصل‌اند که در بخش #4 declare شده‌اند. در GEMA به implicit wire وصل
بودند. در هیچ‌کدام از دو نسخه چیزی این سیگنال‌ها را نمی‌خواند. بقیه‌ی تغییرهای این بخش فقط
indentation است.

کد دقیق تغییر #12 در `rtl/LISA.v`، خط‌های 777 تا 830:

</div>

```verilog
//===== MCGEMA CHANGE #12 START : MODIFIED vs GEMA (30 new line(s), replaces 22) — controller instance: its ArrayReady_L/H outputs now go to declared nets (IMP-IMPLICIT-01, nothing reads them), plus indentation =====
//       - GEMA had: 	 (.Clk               (Clk),
//       - GEMA had: 	  .Reset             (Reset),
//       - GEMA had: 	  .Start             (StartProcess),
//       - GEMA had: 	  .RangeViolation_L0 (RangeViolation_L0),
//       - GEMA had:       .RangeViolation_L1 (RangeViolation_L1),
//       - GEMA had:       .RangeViolation_L2 (RangeViolation_L2),
//       - GEMA had:       .RangeViolation_L3 (RangeViolation_L3),
//       - GEMA had: 	  .Corrected_L0      (Corrected_L0),
//       - GEMA had:       .Corrected_L1      (Corrected_L1),
//       - GEMA had:       .Corrected_L2      (Corrected_L2),
//       - GEMA had:       .Corrected_L3      (Corrected_L3),
//       - GEMA had: 	  .Init              (Init),
//       - GEMA had: 	  .Start_L0          (Start_L0),
//       - GEMA had: 	  .Start_L1          (Start_L1),
//       - GEMA had: 	  .Start_L2          (Start_L2),
//       - GEMA had: 	  .Start_L3          (Start_L3),
//       - GEMA had: 	  .LoadMB_L0         (LoadMB_L0),
//       - GEMA had: 	  .LoadMB_L1         (LoadMB_L1),
//       - GEMA had: 	  .LoadMB_L2         (LoadMB_L2),
//       - GEMA had: 	  .LoadMB_L3         (LoadMB_L3),
//       - GEMA had: 	  .RangeViolation    (RangeViolation),
//       - GEMA had: 	  .Corrected         (Corrected)
	(.Clk               (Clk),
	.Reset             (Reset),
	.Start             (StartProcess),
	.RangeViolation_L0 (RangeViolation_L0),
	.RangeViolation_L1 (RangeViolation_L1),
	.RangeViolation_L2 (RangeViolation_L2),
	.RangeViolation_L3 (RangeViolation_L3),
	.Corrected_L0      (Corrected_L0),
	.Corrected_L1      (Corrected_L1),
	.Corrected_L2      (Corrected_L2),
	.Corrected_L3      (Corrected_L3),
	// IMP-IMPLICIT-01 (CHANGE #4 declares these): both are OUTPUTS of
	// LISA_Controller that nothing in LISA reads. LISA_Datapath has its own
	// ArrayReady_L, driven by MemoryController -- a DIFFERENT net with the
	// same name one level down. Leaving these undeclared made a dangling
	// output look like an ordinary connection; the declaration says plainly
	// that the controller drives them and no one listens.
	.ArrayReady_L	   (ArrayReady_L),
	.ArrayReady_H	   (ArrayReady_H),
	.Init              (Init),
	.Start_L0          (Start_L0),
	.Start_L1          (Start_L1),
	.Start_L2          (Start_L2),
	.Start_L3          (Start_L3),
	.LoadMB_L0         (LoadMB_L0),
	.LoadMB_L1         (LoadMB_L1),
	.LoadMB_L2         (LoadMB_L2),
	.LoadMB_L3         (LoadMB_L3),
	.RangeViolation    (RangeViolation),
	.Corrected         (Corrected)
//===== MCGEMA CHANGE #12 END =====
```

<div dir="rtl">

## بازتولید این صفحه

</div>

```bash
tr -d '\r' < <GEMA folder>/LISA.v > gema.v
grep -vE '^//===== MCGEMA CHANGE|^//       - GEMA had:' rtl/LISA.v > fgema.v
diff -w -B gema.v fgema.v        # 36 lines '<' (GEMA), 188 lines '>' (FGEMA)
```
