<div dir="rtl">

# تغییرات `LISA.v` در FGEMA نسبت به GEMA

**در یک جمله:** FGEMA داخل `LISA.v` هیچ محاسبه‌ای را عوض نکرده است. فقط **سیم‌های ورودی و خروجی**
هسته را عوض کرده تا چند هسته بتوانند با هم کار کنند.

- فایل اصلی GEMA: `hardware/ise-projects/gema-singlecore/LISA.v` (۴۰۷ خط)
- فایل FGEMA: [`rtl/LISA.v`](../rtl/LISA.v) (۸۳۶ خط، با علامت‌ها)
- ۱۳ تغییر دارد، با شماره‌های #1 تا #13.

## ۱. پیش‌زمینه

### GEMA چه کار می‌کند؟

یک تکه‌ی کوتاه DNA داریم، مثلاً `ACGTTGCA…`. به این تکه **read** می‌گویند. GEMA پیدا می‌کند که این
تکه کجای یک DNA مرجعِ خیلی بلند است.

روش GEMA شبیه پیدا کردن یک کلمه در دایره‌المعارف است:

1. حدس می‌زند کلمه در کدام جلد است.
2. داخل همان جلد حدس می‌زند کدام فصل.
3. همین کار را ادامه می‌دهد تا به صفحه‌ی دقیق برسد.

هر کدام از این حدس‌ها را یک **layer** می‌زند. GEMA چهار layer دارد، از `Layer0` تا `Layer3`. اسم کل
این روش **E-RMI** است.

![layers](lisa_changes/fig_layers.svg)

هر layer دو جست‌وجو را هم‌زمان انجام می‌دهد:

- **L**: اولین جای ممکن (کران پایین)
- **H**: آخرین جای ممکن (کران بالا)

مثال: اگر جواب «از 120 تا 135» باشد، مسیر L عدد 120 و مسیر H عدد 135 را پیدا می‌کند. برای همین بیشتر
سیگنال‌ها دو نسخه دارند: یکی با `_L` و یکی با `_H`.

### FGEMA چه اضافه کرده؟

FGEMA چهار هسته‌ی GEMA را کنار هم می‌گذارد و یک «مدیر» به نام `mc_top` دور آن‌ها قرار می‌دهد.

![overview](lisa_changes/fig_overview.svg)

برای این کار سه چیز لازم بود. همه‌ی تغییرهای `LISA.v` به خاطر همین سه چیز است:

1. **memory مشترک:** جدول‌ها یک بار ساخته شوند، نه چهار بار.
2. **صبر کردن (stall):** اگر دو هسته هم‌زمان یک memory را بخواهند، یکی صبر کند.
3. **خبر دادن (handshake):** هر هسته به `mc_top` خبر بدهد که کارش با یک layer کی شروع شد و کی تمام شد.

## ۲. تغییرها در فایل چطور علامت خورده‌اند؟

هر تغییر بین دو خطِ علامت قرار دارد: یکی `START` و دیگری `END`.

- خط‌هایی که با `- GEMA had:` شروع می‌شوند، کد قدیمی GEMA هستند که comment شده‌اند.
- بقیه‌ی خط‌های بین دو علامت، کد جدید FGEMA هستند.

مثال، کوتاه‌ترین تغییر (#5):

</div>

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — resource request toward the management layer (mc_top): Req follows Corrected =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #5 END =====
```

<div dir="rtl">


یعنی GEMA در این نقطه کدی نداشت (هیچ خط `GEMA had` نیست) و FGEMA یک خط اضافه کرده است.

اگر همه‌ی خط‌های جدید را پاک کنید و خط‌های `GEMA had` را از comment دربیاورید، دقیقاً فایل GEMA
برمی‌گردد. این را با یک اسکریپت بررسی کردیم و دو فایل یکسان بودند.

## ۳. تغییرها یکی‌یکی

برای دیدن کد دقیق هر تغییر، روی «کد دقیق» بزنید تا باز شود.

### #1: سرِ فایل

۷ خط توضیح (comment) در اول فایل اضافه شده است. هیچ کدی ندارد.

</div>

<details>
<summary>کد دقیق تغییر #1 (خط 1 تا 9 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #2: parameterها و portها

این بزرگ‌ترین تغییر است. فهرست ورودی‌ها و خروجی‌های هسته را عوض می‌کند و پنج بخش دارد:

- **۲-الف.** parameterهای جدید (عرض سیم‌ها)
- **۲-ب.** ورودی‌های صبر (stall)
- **۲-ج.** memory portها
- **۲-د.** خروجی‌های حذف‌شده
- **۲-ه.** خروجی‌های خبر (handshake)

نکته: در کد #2 بعضی خط‌ها دو بار دیده می‌شوند، یک بار با `GEMA had` و یک بار بدون آن. این خط‌ها عوض
نشده‌اند؛ فقط فاصله‌ی اول خط (indentation) یکدست شده است.

#### ۲-الف. parameterهای جدید

**`M` و `B` چه هستند؟**

هر layer حدسش را با یک خط ساده می‌زند:

</div>

```text
prediction = M × x + B
```

<div dir="rtl">

- `x`: تکه‌ای که دنبالش می‌گردیم، به‌صورت یک عدد
- `M`: شیب خط
- `B`: عرض از مبدأ
- `prediction`: حدسِ جای تکه در DNA

مثال: اگر `M = 0.5` و `B = 100` و `x = 40` باشد، حدس این می‌شود:
`0.5 × 40 + 100 = 120`

**هر مدل، `M` و `B` خودش را دارد.**

layer 1 مدل‌های زیادی دارد: مدل 0، مدل 1، …، مدل 37، و بیشتر. هر مدل برای یک بخش از DNA است و `M` و
`B` مخصوص خودش را دارد.

این عددها در **دو memory جدا** نگه داشته می‌شوند: یکی فقط برای `M`ها و یکی فقط برای `B`ها. مثل دو
دفترچه که شماره‌ی صفحه‌هایشان یکی است:

![notebooks](lisa_changes/fig_notebooks.svg)

مثال قدم‌به‌قدم:

1. layer 0 حساب می‌کند و می‌گوید: «مدل 37 از layer 1».
2. عدد 37 به هر دو memory داده می‌شود (address = 37).
3. memory `M` صفحه‌ی 37 را برمی‌گرداند، یعنی `M` مدل 37.
4. memory `B` صفحه‌ی 37 را برمی‌گرداند، یعنی `B` مدل 37.
5. layer 1 با همین دو عدد حدس بعدی را می‌زند.

این دو memory داخل **layer قبلی** هستند:

- ضریب‌های layer 1 داخل `Layer0` هستند (`Layer1_Coeff_M` و `Layer1_Coeff_B`).
- ضریب‌های layer 2 داخل `Layer1` هستند.
- ضریب‌های layer 3 داخل `Layer2` هستند.

**هر عدد چند bit است؟** این عددها مال خود GEMA است:

- `M`: در همه‌ی layerها 88 bit
- `B` در layer 1: 61 bit
- `B` در layer 2: 67 bit
- `B` در layer 3: 74 bit

**چرا `LISA` به parameter جدید نیاز داشت؟**

یک عدد 88 bit یعنی ۸۸ سیم کنار هم. هر ماژول Verilog مثل یک **اتاق** است: سیم فقط از یک **در** (port)
وارد آن می‌شود یا از آن بیرون می‌رود، و برای هر در باید نوشت چند سیم از آن رد می‌شود.

- **در GEMA:** memory و محاسبه هر دو داخل اتاق `Layer0` بودند، پس سیم‌ها از هیچ دری رد نمی‌شدند.
- **در FGEMA:** memory به `mc_top` منتقل شد تا بین هسته‌ها مشترک باشد. حالا سیم‌ها از سه در رد
  می‌شوند: `LISA` ← `LISA_Datapath` ← `Layer0`.

![walls](lisa_changes/fig_walls.svg)

برای ساختن درِ روی دیوار `LISA`، فایل `LISA.v` باید عدد 88 را بداند. برای همین این parameter به آن
اضافه شد:

</div>

```verilog
// GEMA, Layer0.v: wires stay inside Layer0
wire [MW_out-1:0] NextLayer_M_L;          // MW_out = 88

// FGEMA, LISA.v: same wires, now through a door (port)
input [MW_out_L0-1:0] NextLayer_M_L_L0,   // MW_out_L0 = 88
```

<div dir="rtl">

**چرا عدد باید دقیقاً همان عدد GEMA باشد؟**

اگر در کوچک‌تر از سیگنال باشد، بخشی از عدد گم می‌شود و هیچ خطایی هم نمی‌دهد. مثالی با عددهای معمولی:
اگر عدد `1,250,000` را در جایی بنویسید که فقط ۶ رقم جا دارد، `250,000` می‌شود. یعنی `M` غلط می‌شود و
جواب هم غلط درمی‌آید. پس FGEMA همه‌ی عددها را عیناً از GEMA برداشته است.

**parameterهای جدید:**

- `MW_out_L0 = 88` و `BW_out_L0 = 61`: عرض `M` و `B` که از memoryهای layer 0 می‌آیند (یعنی ضریب‌های
  layer 1).
- `MW_out_L1 = 88` و `BW_out_L1 = 67`: همین، برای layer 1 (ضریب‌های layer 2).
- `MW_out_L2 = 88` و `BW_out_L2 = 74`: همین، برای layer 2 (ضریب‌های layer 3).
- `AIW = 9`، `MW_out = 88` و `BW_out = 61`: تعریف شده‌اند ولی داخل `LISA.v` جایی استفاده نمی‌شوند و
  اثری ندارند.

#### ۲-ب. ورودی‌های صبر (stall)

پنج ورودی جدید اضافه شده است. هر کدام یک سیم است:

</div>

```verilog
input Interrupt_L0, Interrupt_L1, Interrupt_L2, Interrupt_L3, Interrupt_per,
```

<div dir="rtl">

- `Interrupt_L0 = 1` یعنی: «layer 0 الان دست هسته‌ی دیگری است. صبر کن.»
- `Interrupt_L0 = 0` یعنی: «راه باز است.»

مثال:

1. هسته‌ی 0 در layer 0 کار می‌کند.
2. هسته‌ی 1 هم به layer 0 می‌رسد. `Interrupt_L0` برایش `1` می‌شود، پس صبر می‌کند.
3. هسته‌ی 0 کارش تمام می‌شود. `Interrupt_L0` به `0` برمی‌گردد و هسته‌ی 1 شروع می‌کند.

![stall](lisa_changes/fig_stall.svg)

هسته‌ی منتظر **پیش از** دست زدن به memory صبر می‌کند (در state `3'b010`). پس چیزی را خراب نمی‌کند.

**چرا `Interrupt_L3` و `Interrupt_per` همیشه `0` هستند؟**

این دو برای **DRAM** ساخته شده‌اند، یعنی حافظه‌ی بزرگ بیرون از تراشه. layer 3 و مرحله‌ی prefetching از
DRAM می‌خوانند. همه‌ی هسته‌ها یک DRAM مشترک دارند و DRAM هر بار فقط **یک** درخواست را جواب می‌دهد.

`mc_top` تنظیمی دارد به نام `TAGGED` که تعیین می‌کند نوبت DRAM چطور بین هسته‌ها تقسیم شود. با مثال یک
بانک که فقط یک باجه دارد:

- **`TAGGED = 0` (رزرو کامل):** هسته‌ی A باجه را برای همه‌ی کارهایش رزرو می‌کند. هسته‌ی B تا آخر کار A
  کاملاً متوقف می‌ماند. این توقف را `Interrupt_L3` و `Interrupt_per` ایجاد می‌کنند.
- **`TAGGED = 1` (یکی‌یکی، همان چیزی که FGEMA استفاده می‌کند):** باجه بعد از **هر** درخواست نوبت را
  عوض می‌کند: A، B، A، B، … و هیچ هسته‌ای متوقف نمی‌شود.

![tagged](lisa_changes/fig_tagged.svg)

**«tag» یعنی چه؟** DRAM فقط جواب را برمی‌گرداند و نمی‌گوید جواب مال کیست. برای همین `mc_port` (داخل
`mc_top`) یک فهرست نگه می‌دارد: «اول A پرسید، بعد B، بعد A، …». هر جوابی که می‌رسد، طبق همین فهرست به
صاحبش داده می‌شود.

نکته: در هر دو حالت، در هر لحظه فقط **یک** درخواست به DRAM می‌رود. فرق دو حالت فقط در این است که نوبت
کی عوض می‌شود.

FGEMA از `TAGGED = 1` استفاده می‌کند، پس این دو سیم همیشه `0` هستند (`rtl/mc_top.v:855-859`):

</div>

```verilog
assign Interrupt_L3_v = (TAGGED != 0) ? {NC{1'b0}} : arb_L3_stall;
assign Interrupt_per_v = Interrupt_L3_v;
```

<div dir="rtl">

معنی این دو خط: «اگر `TAGGED` روشن است، به هیچ هسته‌ای نگو صبر کن.»

**نتیجه:** در عمل فقط `Interrupt_L0`، `Interrupt_L1` و `Interrupt_L2` ممکن است `1` شوند.

**آیا هسته وقتی صبر نمی‌کند، دقیقاً مثل GEMA کار می‌کند؟**

تقریباً، با یک فرق کوچک. **prefetching** مرحله‌ای است که وقتی محدوده‌ی جواب خیلی کوچک شده، بقیه‌ی read
را مستقیم با DNA مرجع مقایسه می‌کند. هر بار که هسته از E-RMI به prefetching می‌رود، **یک کلاک** بیشتر از
GEMA طول می‌کشد.

دلیلش این است که یک state جدید (`4'b1001`) اضافه شده است. این state جایی است که `Interrupt_per` می‌توانست
هسته را نگه دارد. چون `Interrupt_per` همیشه `0` است، هسته فقط یک کلاک در آن می‌ماند. این state داخل
`ReadChunkHandling.v` است، نه داخل `LISA.v`.

![prefetch](lisa_changes/fig_prefetch_switch.svg)

#### ۲-ج. memory portها

در GEMA هر هسته memoryهای خودش را داشت. با چهار هسته، یعنی چهار نسخه‌ی یکسان از همان memoryها. FGEMA
memoryهای layer 0، 1 و 2 را فقط یک بار، داخل `mc_top`، ساخته است. چون memory از هسته بیرون رفته، سیم‌هایش
حالا port هستند.

![shared](lisa_changes/fig_shared_memory.svg)

خواندن از memory مثل گرفتن کتاب از کتابخانه است:

- **address:** شماره‌ی قفسه
- **enable:** «همین الان بده»
- **data:** کتابی که برمی‌گردد

هر layer (0، 1 و 2) سه memory دارد:

- **memory خطا (`ArrayData`):** برای اصلاح حدس به کار می‌رود. هر سطرش 66 bit است.
- **memory `M` و memory `B`:** ضریب‌های layer بعد (بخش ۲-الف). این دو یک address مشترک دارند.

هر memory هم دو مسیر L و H دارد. پس هر layer این portها را دارد:

- **memory خطا:**
  - از هسته به memory: `ArrayAddress_L/H_Lk` (address) و `MemReadEn_L/H_Lk` (enable)
  - از memory به هسته: `ArrayData_L/H_Lk` (data)
- **memory `M` و `B`:**
  - از هسته به memory: `NextMB_Index_L/H_Lk` (address) و `ReadNextMB_L/H_Lk` (enable)
  - از memory به هسته: `NextLayer_M_L/H_Lk` و `NextLayer_B_L/H_Lk` (data)

برای هر layer هشت خروجی و شش ورودی، یعنی 14 port. برای سه layer روی هم 42 port می‌شود.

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

**مثال عددی:**

- address در layer 0، نُه bit است، پس 2<sup>9</sup> = 512 سطر را می‌تواند انتخاب کند.
- در layer 1، address سیزده bit است (8192 سطر). در layer 2، هفده bit است (131072 سطر).
- هسته‌ی 2 که نوبت layer 0 را دارد، این‌ها را می‌فرستد: `ArrayAddress_L_L0 = 37` و `MemReadEn_L_L0 = 1`.
- `mc_mux` (داخل `mc_top`) address همان هسته‌ای را که نوبت دارد، به memory می‌دهد.
- محتوای سطر 37 (66 bit) روی `ArrayData_L_L0` برمی‌گردد.

**چرا layer 3 بیرون نیامد؟** layer 3 جدولی داخل تراشه ندارد. داده‌اش را از DRAM می‌آورد و در دو buffer
کوچک مخصوص خودش (`Layer3_DS_L/H`) نگه می‌دارد. محتوای این buffer برای هر هسته فرق می‌کند، پس چیزی برای
مشترک کردن ندارد.

**آیا محتوای memoryها عوض شده؟** نه. همان memoryهای GEMA با همان مقدارها هستند؛ فقط جایشان عوض شده است.

#### ۲-د. خروجی‌های حذف‌شده

</div>

```verilog
output Start_L0, Start_L1, Start_L2, Start_L3,
output End_L0,   End_L1,   End_L2,   End_L3,
output Search_L_L0, Search_H_L0, Search_L_L1, Search_H_L1, Search_L_L2, Search_H_L2
```

<div dir="rtl">

این 14 خروجی را فقط testbench خود GEMA استفاده می‌کرد تا بشمارد هر layer چند کلاک طول می‌کشد. FGEMA به
آن testbench نیازی ندارد و به جایش به `mc_top` خبر می‌دهد (بخش ۲-ه).

![removed](lisa_changes/fig_removed.svg)

دو نوع سیگنال داریم:

- **strobe:** سیگنالی که فقط **یک کلاک** `1` می‌شود، مثل زنگ در.
- **level:** سیگنالی که تا وقتی کاری ادامه دارد `1` می‌ماند، مثل چراغ «اشغال».

![strobe](lisa_changes/fig_strobe.svg)

حالا سه گروه خروجی حذف‌شده:

- **`Start_L0..L3`:** یک strobe است به معنی «layer k، شروع کن». `LISA_Controller` آن را به `LISA_Datapath`
  می‌دهد. این سیم **داخل هسته هنوز هست** (`wire Start_L0;` در خط 179). فقط خروجیِ رو به testbench حذف شده
  است.
- **`End_L0..L3`:** یک strobe است به معنی «layer k تمام شد». مثال:
  `End_L0 = Corrected_L0 | RangeViolation_L0`. یعنی layer 0 یا حدسش را اصلاح کرد، **یا** جواب بیرون از
  محدوده بود. (تغییر #3)
- **`Search_L/H_Lk`:** یک level است به معنی «در حال جست‌وجو». FGEMA به جای آن دو strobe دارد: `ip_start`
  برای شروع و `ip_end` برای پایان. برای `mc_top` همین دو لحظه کافی است.

#### ۲-ه. خروجی‌های خبر (handshake)

24 خروجی جدید اضافه شده که هسته با آن‌ها به `mc_top` خبر می‌دهد. این خروجی‌ها سه دسته‌اند:

![handshakes](lisa_changes/fig_handshakes.svg)

**دسته‌ی ۱: کار می‌کنند (10 سیگنال)**

- `ip_start_L0`، `ip_start_L1`، `ip_start_L2`: «می‌خواهم وارد layer k شوم.» اگر layer آزاد نباشد، arbiter
  جواب می‌دهد `Interrupt_Lk = 1`.
- `ip_end_L_Lk` و `ip_end_H_Lk` (k = 0، 1، 2): «مسیر L (یا H) من در layer k تمام شد.» وقتی خبر هر دو مسیر
  رسید، layer آزاد می‌شود.
- `Pip1`: «وارد layer 1 شدم.» با این خبر `mc_start` اجازه می‌دهد هسته‌ی بعدی شروع کند. به این ترتیب
  هسته‌ها پشت سر هم راه می‌افتند، نه همه با هم.

مثال کامل:

1. هسته‌ی 1 می‌فرستد `ip_start_L0`: «layer 0 را می‌خواهم.»
2. arbiter می‌بیند هسته‌ی 0 هنوز کار دارد، پس `Interrupt_L0 = 1` می‌دهد.
3. هسته‌ی 0 می‌فرستد `ip_end_L_L0` و بعد `ip_end_H_L0`: «کار هر دو مسیر تمام شد.»
4. layer 0 آزاد می‌شود. `Interrupt_L0` به `0` برمی‌گردد و هسته‌ی 1 شروع می‌کند.

**دسته‌ی ۲: وصل‌اند ولی الان اثری ندارند (5 سیگنال)**

- `ip_start_L3`، `ip_end_L_L3` و `ip_end_H_L3`: همان خبرهای بالا، برای layer 3.
- `Switch_start`: «از E-RMI به prefetching می‌روم.»
- `Switch_end`: «prefetching تمام شد.»

این پنج سیگنال به arbiterی می‌روند که مربوط به DRAM است. با `TAGGED = 1` خروجی آن arbiter هیچ‌وقت به هسته
نمی‌رسد (بخش ۲-ب). این سیگنال‌ها فقط برای حالت `TAGGED = 0` ساخته شده‌اند.

**دسته‌ی ۳: فقط برای debug (9 سیگنال)**

- `Pip2`: مثل `Pip1` ولی برای layer 3. جایی استفاده نمی‌شود.
- `Req`: کپی `Corrected` است (تغییر #5).
- `Req_p`: یک سیگنال از واحد prefetching.
- `ip_start_L_Lk` و `ip_start_H_Lk` (k = 0..2): همیشه `0` هستند، چون تنها خطی که آن‌ها را `1` می‌کرد
  comment شده است (`PredictionCorrection.v:308`).

در ساخت نهایی روی FPGA (implementation)، این 9 سیگنال با macro `MCGEMA_NO_DEBUG_PORTS` از خروجی‌های
`mc_top` حذف می‌شوند.

</div>

<details>
<summary>کد دقیق تغییر #2 (خط 33 تا 251 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #3: حذف `End_L0..L3`

GEMA این چهار strobe را می‌ساخت (بخش ۲-د):

</div>

```verilog
wire End_L0; wire End_L1; wire End_L2; wire End_L3;
assign End_L0 = Corrected_L0 | RangeViolation_L0;   // same for L1, L2, L3
```

<div dir="rtl">

فقط testbench از آن‌ها استفاده می‌کرد، پس حذف شدند. حالا خبر پایان کار با `ip_end` داده می‌شود.

</div>

<details>
<summary>کد دقیق تغییر #3 (خط 253 تا 263 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #4: تعریف دو سیم

</div>

```verilog
wire ArrayReady_L;
wire ArrayReady_H;
```

<div dir="rtl">

GEMA این دو اسم را بدون تعریف به کار می‌برد؛ در این حالت Verilog خودش یک سیم 1 bit برایشان می‌سازد.
FGEMA فقط آن‌ها را صریح تعریف کرده است. هیچ چیزی این دو سیم را نمی‌خواند، پس مدار عوض نمی‌شود.

</div>

<details>
<summary>کد دقیق تغییر #4 (خط 336 تا 341 در rtl/LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (4 line(s)) — IMP-IMPLICIT-01: declares nets that were already used without a declaration (1-bit wires, as inferred); no netlist change =====
// IMP-IMPLICIT-01: see CHANGE #12 (controller instance). Declared before use, as Verilog-2001
// requires and as every other net in this file already is.
wire              ArrayReady_L;
wire              ArrayReady_H;
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">


### #5: سیگنال `Req`

`Req` همان `Corrected` است که روی یک خروجی جدید گذاشته شده، فقط برای debug.

</div>

<details>
<summary>کد دقیق تغییر #5 (خط 343 تا 345 در rtl/LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (1 line(s)) — resource request toward the management layer (mc_top): Req follows Corrected =====
assign Req               = Corrected;
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">


### #6: اتصال‌های `LISA_Datapath`

`LISA_Datapath` همان بخش E-RMI است، یعنی چهار layer. اتصال‌های جدیدش:

- ورودی‌های صبر: `Interrupt_L0` تا `Interrupt_L3`
- 42 memory port (بخش ۲-ج)
- خبرها: `Pip1`، `Pip2`، `ip_start` و `ip_end`، به جای `Search_*` در GEMA

یک اتصال هم که در GEMA comment بود، حالا وصل شده است:

</div>

```verilog
// GEMA:  //.FirstWord_L (FirstWordR_L),
// FGEMA:   .FirstWord_L (FirstWord_L),
```

<div dir="rtl">

این اتصال اثری ندارد، چون نه `LISA_Datapath` و نه `Prediction` به این سیم مقداری نمی‌دهند. پس این سیم،
مثل GEMA، همچنان بی‌مقدار می‌ماند.

</div>

<details>
<summary>کد دقیق تغییر #6 (خط 389 تا 578 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #7، #9، #11، #13: فقط فاصله‌گذاری

همان کد GEMA است. فقط فاصله‌ها یا خط‌های خالی فرق دارد.

</div>

<details>
<summary>کد دقیق تغییر #7 (خط 583 تا 596 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">

</div>

<details>
<summary>کد دقیق تغییر #9 (خط 675 تا 684 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">

</div>

<details>
<summary>کد دقیق تغییر #11 (خط 773 تا 775 در rtl/LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #11 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 	 
//===== MCGEMA CHANGE #11 END =====
```

</details>

<div dir="rtl">

</div>

<details>
<summary>کد دقیق تغییر #13 (خط 832 تا 834 در rtl/LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #13 : REMOVED vs GEMA (1 line(s)) — whitespace only: same code as GEMA, different spacing or blank lines =====
//       - GEMA had: 
//===== MCGEMA CHANGE #13 END =====
```

</details>

<div dir="rtl">


### #8: اتصال‌های `ReadChunkHandling`

`ReadChunkHandling` مدیر یک read است: تکه‌ها را یکی‌یکی می‌گیرد و تصمیم می‌گیرد بعد چه کند. دو اتصال
جدید دارد:

</div>

```verilog
.Interrupt_per (Interrupt_per),   // new: wait input
.Switch_start  (Switch_start)     // new: news output
```

<div dir="rtl">

</div>

<details>
<summary>کد دقیق تغییر #8 (خط 598 تا 671 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #10: اتصال‌های `Prediction`

`Prediction` همان مرحله‌ی prefetching است. اتصال‌های جدیدش:

</div>

```verilog
.FirstWord_L (FirstWord_L),   // was commented out in GEMA (no effect, see #6)
.Switch_end  (Switch_end),    // new: news output
.Req_p       (Req_p)          // new: debug output
```

<div dir="rtl">

</div>

<details>
<summary>کد دقیق تغییر #10 (خط 686 تا 771 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


### #12: اتصال‌های `LISA_Controller`

</div>

```verilog
.ArrayReady_L (ArrayReady_L),
.ArrayReady_H (ArrayReady_H),
```

<div dir="rtl">

خروجی‌های کنترلر حالا به همان سیم‌هایی وصل‌اند که در #4 تعریف شدند. باقی این تغییر فقط فاصله‌گذاری است.

</div>

<details>
<summary>کد دقیق تغییر #12 (خط 777 تا 830 در rtl/LISA.v)</summary>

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

</details>

<div dir="rtl">


## ۴. بررسی دوباره (برای علاقه‌مندان)

با این سه دستور می‌توانید فقط کدِ تغییرکرده را ببینید:

</div>

```bash
tr -d '\r' < <GEMA folder>/LISA.v > gema.v
grep -vE '^//===== MCGEMA CHANGE|^//       - GEMA had:' rtl/LISA.v > fgema.v
diff -w -B gema.v fgema.v
```
