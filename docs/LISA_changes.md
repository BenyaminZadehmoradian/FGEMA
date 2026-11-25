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

### #1: سرِ فایل (ADDED، FGEMA 1-9)

یک comment block هفت‌خطی که می‌گوید مرجع از کجا آمده و markerها چطور کار می‌کنند. کدی ندارد.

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

### #3: حذف `End_L0..L3` (REMOVED، FGEMA 253-263، GEMA 97-105)

</div>

```verilog
wire End_L0; wire End_L1; wire End_L2; wire End_L3;
assign End_L0 = Corrected_L0 | RangeViolation_L0;   // and the same for L1, L2, L3
```

<div dir="rtl">

این‌ها strobeهای «stage تمام شد» برای هر layer در GEMA بودند و فقط layer profiler تست‌بنچ GEMA از
آن‌ها استفاده می‌کرد. حالا پایان هر stage با `ip_end_*` گزارش می‌شود.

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

### #5: سیگنال `Req` (ADDED، FGEMA 343-345، بعد از خط 178 GEMA)

</div>

```verilog
assign Req = Corrected;
```

<div dir="rtl">

کپی سیگنال `Corrected` که در GEMA از قبل وجود داشت، روی یک output port جدید، برای debug.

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

### #7، #9، #11، #13: فقط whitespace

همان کد GEMA است، فقط فاصله‌گذاری یا خط‌های خالی فرق دارد (FGEMA 583-596، 675-684، 773-775، 832-834).

### #8: instance ماژول `ReadChunkHandling` (MODIFIED، FGEMA 598-671، GEMA 295-329)

</div>

```verilog
.Interrupt_per (Interrupt_per),     // new stall input
.Switch_start  (Switch_start)       // new handshake output
```

<div dir="rtl">

آخرین اتصال GEMA، یعنی `.HLDataSel (HLDataSel)`، یک کاما گرفته است.

### #10: instance ماژول `Prediction` (MODIFIED، FGEMA 686-771، GEMA 338-378)

</div>

```verilog
.FirstWord_L (FirstWord_L), .FirstWord_H (FirstWord_H),   // commented out in GEMA (see the note in #6)
.Switch_end  (Switch_end),                                  // new handshake output
.Req_p       (Req_p)                                        // new handshake output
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

## بازتولید این صفحه

</div>

```bash
tr -d '\r' < <GEMA folder>/LISA.v > gema.v
grep -vE '^//===== MCGEMA CHANGE|^//       - GEMA had:' rtl/LISA.v > fgema.v
diff -w -B gema.v fgema.v        # 36 lines '<' (GEMA), 188 lines '>' (FGEMA)
```
