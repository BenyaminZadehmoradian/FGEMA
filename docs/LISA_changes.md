<div dir="rtl">

# تغییرات `rtl/LISA.v` نسبت به نسخه‌ی اصلی GEMA

`LISA.v` ماژول top یک GEMA core است، یعنی بیرونی‌ترین لایه‌ی یک هسته. FGEMA همان فایل GEMA را به
کار می‌برد و فقط interface آن را تغییر می‌دهد، یعنی سیم‌هایی که هسته را به بیرون وصل می‌کنند.
این صفحه تک‌تک خط‌های تغییرکرده را همراه با شماره‌خط‌های GEMA، دلیل هر تغییر و کد دقیق آن آورده است.

* **مرجع (نسخه‌ی اصلی):** فایل `LISA.v` از پروژه‌ی single-core خود GEMA
  (`hardware/ise-projects/gema-singlecore/LISA.v`). این فایل ۴۰۷ خط دارد، line endingهایش CRLF است
  و sha256 آن `ad85df4fdc21c083…` است.
* **FGEMA:** فایل [`rtl/LISA.v`](../rtl/LISA.v). با change markerها ۸۳۶ خط دارد و بدون آن‌ها ۵۵۷ خط.
  sha256 آن `805626758114e116…` است. همین فایل در 4-core package، در commit `6e4cdfc`، هم هست.

## پیش‌زمینه در دو پاراگراف

GEMA یک تکه‌ی کوتاه DNA (یک read) را در یک DNA مرجعِ خیلی بلند پیدا می‌کند. برای این کار از یک
**learned index** به نام **E-RMI** استفاده می‌کند. این شبیه پیدا کردن یک کلمه در فرهنگ لغت است: اول
از روی خود کلمه حدس می‌زنی تقریباً در کدام صفحه است، بعد چند صفحه این‌ور و آن‌ور را نگاه می‌کنی تا
دقیقاً پیدایش کنی.

- E-RMI این کار را در **چهار layer** (`Layer0` تا `Layer3`) انجام می‌دهد.
- هر layer یک حدس می‌زند، با یک خط ساده به شکل `M·x + B`. در این فرمول `M` شیب است و `B` عرض از
  مبدأ.
- بعد آن layer حدسش را با جست‌وجو در **جدول** خودش (یک memory) اصلاح می‌کند.
- هر layer هم‌زمان روی دو مسیر کار می‌کند: **L** برای کران پایین محدوده‌ی جواب و **H** برای کران بالا.
  برای همین بیشتر سیگنال‌ها یک نسخه‌ی `_L` و یک نسخه‌ی `_H` دارند.

FGEMA چند هسته‌ی GEMA را کنار هم اجرا می‌کند و یک لایه‌ی مدیریت به نام `mc_top` دور آن‌ها دارد. برای
این کار سه چیز لازم بود، و همه‌ی تغییرهای `LISA.v` به خاطر همین سه چیزند:

1. **جدول‌های layerها یک بار ساخته شوند و همه‌ی هسته‌ها از همان یک نسخه بخوانند.** در غیر این صورت
   block RAM تراشه برای چند هسته کافی نیست.
2. **وقتی دو هسته هم‌زمان یک جدول را بخواهند، یکی صبر کند.** به این صبر کردن **stall** می‌گویند.
3. **`mc_top` بداند هر هسته کی کارش با یک layer شروع و تمام شده است.** به این اعلام‌ها
   **handshake** می‌گویند.

## تغییرها چطور علامت خورده‌اند و چطور می‌شود بررسی‌شان کرد

هر edit بین `//===== MCGEMA CHANGE #n START` و `//===== MCGEMA CHANGE #n END` قرار دارد. داخل هر
marker، هر خطی از GEMA که edit جایگزین یا حذف کرده، به شکل comment
`//       - GEMA had: <خط GEMA>` نگه داشته شده است.

اگر خط‌های جدید را حذف کنید، خط‌های `GEMA had` را uncomment کنید و markerها را بردارید، فایل GEMA
byte به byte برمی‌گردد (بعد از تبدیل CRLF به LF). اسکریپت
[modules/gema_core.md، بخش ۴](modules/gema_core.md) دقیقاً همین کار را می‌کند. این بررسی برای همین
صفحه دوباره اجرا شد و نتیجه **identical** بود.

## تغییرها یکی‌یکی

شماره‌خط‌های «FGEMA» مربوط به [`rtl/LISA.v`](../rtl/LISA.v) با markerها هستند. شماره‌خط‌های «GEMA»
مربوط به فایل اصلی GEMA هستند. هر کد زیر، خط‌به‌خط و بدون هیچ تغییری، از `rtl/LISA.v` کپی شده است،
همراه با markerها و خط‌های `GEMA had`. خط‌هایی که با `//       - GEMA had:` شروع می‌شوند، کد اصلی GEMA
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

این بزرگ‌ترین تغییر است. فهرست parameterها و portهای ماژول `LISA` را عوض می‌کند. کد کامل آن در انتهای
همین بخش آمده است.

**چرا بعضی خط‌ها دو بار دیده می‌شوند؟**
- marker روی یک بلوک پیوسته کار می‌کند، نه روی تک‌خط.
- در این بلوک هم parameterهای جدید وسط فهرست GEMA اضافه شده‌اند و هم portها عوض شده‌اند. برای همین
  کل خط‌های 24 تا 95 GEMA اول به شکل `GEMA had` آمده‌اند و بعد نسخه‌ی FGEMA از نو نوشته شده است.
- parameterهای قدیمی در نسخه‌ی جدید فقط **indentation** متفاوتی دارند. GEMA قاطی از Tab و فاصله
  استفاده کرده بود و FGEMA همه را به یک Tab یکدست کرده است. اسم‌ها و مقدارها عوض نشده‌اند.

#### ۲-۱. parameterهای جدید و دلیل مقدارهایشان

##### اول: `M` و `B` چه هستند؟

هر layer از E-RMI با یک **مدل خطی** کار می‌کند، یعنی همان معادله‌ی خط که در ریاضی دبیرستان دیده‌ایم:

</div>

```
prediction = M · x + B
```

<div dir="rtl">

- **`x`** چیزی است که دنبالش می‌گردیم: یک chunk از read، یعنی ۲۱ نوکلئوتید که به‌صورت یک عدد 42 bit
  نوشته شده است.
- **`prediction`** حدس مدل است: این chunk تقریباً کجای DNA مرجع است.
- **`M`** شیب خط است: با بزرگ‌تر شدن `x`، جواب چقدر جلو می‌رود.
- **`B`** عرض از مبدأ است: خط از کجا شروع می‌شود.

**مثال با عددهای ساختگی:** فرض کنید `M = 0.5` و `B = 100` باشد. برای `x = 40`، حدس می‌شود
`0.5 × 40 + 100 = 120`. یعنی مدل می‌گوید «احتمالاً حدود جای 120».

**چرا چند layer؟** یک خط برای کل DNA مرجع دقیق نیست. پس GEMA کار را مثل پیدا کردن یک کلمه در یک
دایره‌المعارف چندجلدی، مرحله‌به‌مرحله ریزتر می‌کند:

1. **layer 0** یک مدل دارد و تقریبی می‌گوید «برو سراغ مدل شماره‌ی 37 در layer 1»، مثل اینکه بگوید
   «جلد ۳».
2. **layer 1** مدل‌های زیادی دارد که هر کدام فقط برای یک بخش کوچک از DNA تنظیم شده‌اند. مدل 37 با
   `M` و `B` مخصوص خودش حدس دقیق‌تری می‌زند و می‌گوید «برو سراغ مدل شماره‌ی 1500 در layer 2»، مثل
   «فصل ۸».
3. همین کار در layer 2 و layer 3 تکرار می‌شود تا محدوده آن‌قدر کوچک شود که بشود جواب را مستقیم پیدا
   کرد.

(عددهای 37 و 1500 فقط مثال‌اند.)

##### `M` و `B` کجا نگه داشته می‌شوند؟

هر مدلِ هر layer دو عدد مخصوص خودش دارد: یک `M` و یک `B`. GEMA این عددها را در **دو memory جدا**
نگه می‌دارد:

- یک memory فقط برای `M`ها؛
- یک memory فقط برای `B`ها.

**این دو memory مثل دو دفترچه با شماره‌صفحه‌ی یکسان‌اند.** صفحه‌ی 37 دفترچه‌ی `M`، شیب مدل 37 را دارد
و صفحه‌ی 37 دفترچه‌ی `B`، عرض از مبدأ همان مدل 37 را. هر دو دفترچه با **یک آدرس** باز می‌شوند. آن
آدرس `NextMB_Index` است و هر دو در **یک کلاک** خوانده می‌شوند. پس وقتی layer 0 می‌گوید «مدل 37»:

1. عدد 37 روی `NextMB_Index` قرار می‌گیرد.
2. از memory `M` عدد صفحه‌ی 37 روی سیم‌های `NextLayer_M` بیرون می‌آید (88 bit).
3. هم‌زمان از memory `B` عدد صفحه‌ی 37 روی سیم‌های `NextLayer_B` بیرون می‌آید (61 bit).
4. layer 1 با همین دو عدد حسابش را می‌کند.

این دو memory **داخل layer قبلی** هستند. در GEMA، داخل `Layer0.v` دو memory به نام‌های
`Layer1_Coeff_M` و `Layer1_Coeff_B` ساخته شده‌اند، یعنی ضریب‌های **layer 1**. به همین ترتیب:

- `Layer1` ضریب‌های `M` و `B` مدل‌های layer 2 را نگه می‌دارد؛
- `Layer2` ضریب‌های `M` و `B` مدل‌های layer 3 را نگه می‌دارد.

عرض این عددها، یعنی چند bit هستند، را خود GEMA انتخاب کرده است:

- `M` در همه‌ی layerها 88 bit است.
- `B` در layer 0 تا 3 به ترتیب 11، 61، 67 و 74 bit است.

![parameter widths](lisa_changes/fig_params.svg)

##### دوم: چرا `LISA` به parameter تازه نیاز داشت؟

**هدف اصلی FGEMA:** چند هسته کنار هم کار کنند، بدون اینکه block RAM تراشه تمام شود. اگر هر هسته
memoryهای `M` و `B` خودش را داشته باشد، با چهار هسته چهار نسخه‌ی کاملاً یکسان از همان عددها ساخته
می‌شود. پس FGEMA این memoryها را **یک بار** ساخته و از داخل هسته به `mc_top` برده است تا همه‌ی هسته‌ها
از همان یک نسخه بخوانند (بخش ۲-۳).

**نتیجه‌ی این جابه‌جایی:** عدد `M` که از memory خوانده می‌شود، حالا باید راه درازتری برود تا به جایی
برسد که با آن حساب می‌کنند (داخل `Layer0`).

یک ماژول Verilog را مثل یک **اتاق دربسته** در نظر بگیرید. هر سیگنال فقط از یک **در** (port) می‌تواند
وارد اتاق شود یا از آن بیرون برود. هر در هم باید روی نقشه نوشته شود، با این مشخصه که دقیقاً چند سیم از
آن رد می‌شود. یک سیگنال 88 bit یعنی ۸۸ سیم کنار هم.

- **در GEMA:** memory `M` و واحد محاسبه هر دو داخل اتاق `Layer0` بودند. ۸۸ سیم بین آن دو از هیچ دری
  رد نمی‌شد. فقط `Layer0.v` لازم بود عدد 88 را بداند، و آن را با parameter خودش (`MW_out = 88`) داشت.
- **در FGEMA:** memory در اتاق `mc_top` است و واحد محاسبه هنوز داخل `Layer0`. بین این دو سه دیوار است،
  یعنی اتاق‌های تودرتوی `LISA`، `LISA_Datapath` و `Layer0`. پس روی هر دیوار باید یک در 88 سیمی باشد.
  در اول، روی دیوار `LISA`، همان port `NextLayer_M_L_L0` است.

![walls and ports](lisa_changes/fig_walls.svg)

برای نوشتن این در روی دیوار `LISA`، فایل `LISA.v` باید عدد 88 را بداند. در GEMA این عدد فقط داخل
`Layer0.v` بود و `LISA.v` اسمی برای آن نداشت. پس به `LISA.v` یک parameter با **همان مقدار GEMA**
اضافه شد:

</div>

```verilog
// GEMA, Layer0.v: the wires live only inside Layer0
parameter MW_out = 88, BW_out = 61
wire [MW_out-1:0] NextLayer_M_L;    // 88 wires: M read from the M memory
wire [BW_out-1:0] NextLayer_B_L;    // 61 wires: B read from the B memory

// FGEMA, LISA.v: the same wires now enter LISA through a port
parameter MW_out_L0 = 88, BW_out_L0 = 61
input [MW_out_L0-1:0] NextLayer_M_L_L0,   // 88 wires coming in from mc_top
input [BW_out_L0-1:0] NextLayer_B_L_L0,   // 61 wires coming in from mc_top
```

<div dir="rtl">

**چرا عدد باید دقیقاً همان مقدار GEMA باشد؟** اگر یک در کوچک‌تر از سیگنال باشد، مثلاً 80 سیم به جای
88، Verilog بدون هیچ خطایی ۸ سیم بالایی را **دور می‌ریزد**. `M` غلط می‌شود و نتیجه‌ی جست‌وجو هم غلط.
برای همین FGEMA هیچ عرضی را خودش انتخاب نکرده و همه را از GEMA برداشته است.

**فهرست parameterهای جدید:**

- **`MW_out_L0 = 88` و `BW_out_L0 = 61`:** عرض `M` و `B` مدل‌های layer 1، یعنی برابر `MW_L1` و
  `BW_L1` در GEMA. عرض portهای `NextLayer_M_*_L0` و `NextLayer_B_*_L0` را تعیین می‌کنند.
- **`MW_out_L1 = 88` و `BW_out_L1 = 67`:** عرض `M` و `B` مدل‌های layer 2 (`MW_L2` و `BW_L2`).
  مخصوص portهای `NextLayer_M/B_*_L1`.
- **`MW_out_L2 = 88` و `BW_out_L2 = 74`:** عرض `M` و `B` مدل‌های layer 3 (`MW_L3` و `BW_L3`).
  مخصوص portهای `NextLayer_M/B_*_L2`.
- **`AIW = 9`، `MW_out = 88` و `BW_out = 61`:** کپی مقدارهای پیش‌فرض `Layer0.v`. داخل `LISA.v`
  هیچ‌جا استفاده نمی‌شوند و اثری ندارند.

layer 3 آخرین layer است. layer بعدی ندارد که ضریبش را نگه دارد، پس parameter `_out` هم ندارد.


#### ۲-۲. stall inputها: «صبر کن، نوبت تو نیست»

پنج input تازه اضافه شده‌اند:

</div>

```verilog
input Interrupt_L0, Interrupt_L1, Interrupt_L2, Interrupt_L3, Interrupt_per,
```

<div dir="rtl">

هر کدام یک سیم یک‌بیتی است که `mc_top` به هسته می‌دهد:
- وقتی `Interrupt_Lk = 1` باشد، یعنی «layer k الان دست هسته‌ی دیگری است. وقتی به این layer رسیدی، صبر
  کن».
- وقتی `0` باشد، یعنی «راه باز است».

**مثال:** هسته‌ی 0 در حال جست‌وجو در جدول layer 0 است. هسته‌ی 1 هم به layer 0 می‌رسد.
1. هسته‌ی 1 درخواست می‌دهد (`ip_start_L0`).
2. `mc_top` جواب می‌دهد `Interrupt_L0 = 1`.
3. هسته‌ی 1 در state `3'b010` می‌ماند. این state **قبل از** شروع خواندن جدول است، پس به جدول دست
   نزده است.
4. هسته‌ی 0 کارش تمام می‌شود و `ip_end` می‌فرستد.
5. `Interrupt_L0` صفر می‌شود و هسته‌ی 1 ادامه می‌دهد.

![stall example](lisa_changes/fig_stall.svg)

**چرا `Interrupt_L3` و `Interrupt_per` همیشه صفرند؟**

اول باید دید این دو سیگنال برای چه ساخته شده‌اند.

- layer 3 و مرحله‌ی prefetching از memoryهای مشترک بخش ۲-۳ نمی‌خوانند. هر دو از **DRAM** می‌خوانند،
  یعنی حافظه‌ی بزرگ بیرون از تراشه.
- همه‌ی هسته‌ها به یک کانال DRAM وصل‌اند، و DRAM در هر لحظه فقط **یک** درخواست خواندن را جواب می‌دهد.
- پس وقتی دو هسته هم‌زمان از DRAM می‌خواهند، یکی باید منتظر بماند. سؤال این است که **نوبت با چه
  دقتی** بین هسته‌ها عوض شود. `mc_top` برای این یک تنظیم دارد به نام `TAGGED` که دو حالت دارد.

**مثال بانک:** یک باجه (کانال DRAM) و دو مشتری (هسته‌ی A و هسته‌ی B) که هر کدام سه کار دارند.

- **`TAGGED = 0`، رزرو کامل:**
  - مشتری A باجه را برای **همه‌ی کارهایش** رزرو می‌کند: A1، A2 و A3.
  - B در تمام این مدت پشت در نگه داشته می‌شود و حتی کار اولش را هم نمی‌تواند شروع کند.
  - این «نگه داشتن» دقیقاً همان کاری است که `Interrupt_L3` (برای layer 3) و `Interrupt_per` (برای
    prefetching) انجام می‌دهند: هسته‌ی B را در یک state ثابت نگه می‌دارند تا A تمام کند.
- **`TAGGED = 1`، یکی‌یکی (نسخه‌ی منتشرشده):**
  - باجه بعد از **هر کار** نوبت را عوض می‌کند: A1، B1، A2، B2، A3، B3.
  - هیچ هسته‌ای کامل نگه داشته نمی‌شود. اگر B درست در لحظه‌ای که A کار دارد درخواست بدهد، درخواستش
    کنار گذاشته می‌شود و یک لحظه بعد فرستاده می‌شود. B فقط کمی بیشتر منتظر جواب **همان یک درخواست**
    می‌ماند. هسته‌ی GEMA بعد از هر درخواست، به‌طور عادی، به‌هرحال منتظر جواب (`Ready`) است.

![TAGGED 0 vs 1](lisa_changes/fig_tagged.svg)

**پس «tag» چیست؟** DRAM وقتی جواب می‌دهد نمی‌گوید جواب مال کیست. فقط داده را برمی‌گرداند، آن هم به
همان ترتیبی که درخواست‌ها رسیده بودند. پس در حالت یکی‌یکی کسی باید یادش باشد که چه کسی پرسیده بود.

- ماژول `mc_port` (در `mc_top`) هر درخواستی را که به DRAM می‌فرستد، در یک فهرست ترتیبی یادداشت می‌کند:
  «A، B، A، …». به این فهرست **tag FIFO** می‌گویند.
- وقتی جواب اول برمی‌گردد، `mc_port` از روی فهرست می‌فهمد مال A است و آن را به A می‌دهد. جواب دوم مال
  B است، و همین‌طور تا آخر.
- **یک نکته:** هنوز هم در هر لحظه فقط **یک** درخواست در راه DRAM است (`MAXOUT = 1`). فرقِ دو حالت این
  نیست که درخواست‌ها هم‌زمان فرستاده شوند. فرق این است که **نوبت بعد از هر درخواست عوض می‌شود**، نه
  بعد از کل کار یک هسته.

**نتیجه:** در حالت `TAGGED = 1` دیگر لازم نیست هیچ هسته‌ای برای DRAM کامل نگه داشته شود. برای همین
`mc_top` این دو سیم را ثابت به `0` وصل کرده است (`rtl/mc_top.v:855-859`):

</div>

```verilog
    assign Interrupt_L3_v = (TAGGED != 0) ? {NC{1'b0}} : arb_L3_stall;
    assign Interrupt_per_v = Interrupt_L3_v;
```

<div dir="rtl">

خط اول یعنی: «اگر `TAGGED` صفر نیست، `Interrupt_L3` همه‌ی هسته‌ها `0` باشد. وگرنه همان چیزی باشد
که arbiter می‌گوید». خط دوم `Interrupt_per` را برابر همان می‌گذارد.


نتیجه: در این build فقط `Interrupt_L0`، `Interrupt_L1` و `Interrupt_L2` ممکن است `1` شوند.

**وقتی هسته هیچ‌وقت صبر نکند، دقیقاً مثل GEMA کار می‌کند؟** تقریباً، با یک استثنای یک‌کلاکی.
- هر layer اگر `Interrupt` آن صفر باشد، با همان تعداد کلاک GEMA کار می‌کند و حتی یک کلاک هم اضافه
  ندارد.
- استثنا: هر بار که هسته از E-RMI به prefetching می‌رود، از یک state تازه به نام `4'b1001` رد می‌شود.
  این همان جایی است که `Interrupt_per` می‌توانست هسته را نگه دارد.
- چون `Interrupt_per` همیشه صفر است، هسته فقط **یک کلاک** در این state می‌ماند. پس prefetching یک کلاک
  دیرتر از GEMA شروع می‌شود و از آن به بعد همه‌چیز همان GEMA است، فقط یک کلاک جابه‌جا.
- این state در `ReadChunkHandling.v` است، نه در `LISA.v`.

![prefetch switch](lisa_changes/fig_prefetch_switch.svg)

#### ۲-۳. memory portها: memoryها از هسته بیرون آمدند

در GEMA هر `Layerk` memoryهایش را خودش داشت. این‌ها block RAMهایی داخل همان layer بودند و با سیم‌های
داخلی به آن وصل می‌شدند. اگر چهار هسته داشته باشیم، یعنی چهار نسخه‌ی کاملاً یکسان از همان memoryها.
FGEMA memoryهای layer 0، 1 و 2 را از هسته بیرون آورده و **یک بار** در `mc_top` گذاشته است. سیم‌های
داخلی قبلی حالا port شده‌اند تا از مرز `LISA` رد شوند و به آن یک نسخه برسند.

![shared memory](lisa_changes/fig_shared_memory.svg)

خواندن از یک memory مثل گرفتن کتاب از کتابخانه است:
- **address** = شماره‌ی قفسه‌ای که می‌خواهی؛
- **enable** = «الان بده»؛
- **data** = چیزی که برمی‌گردد.

**هر layer (0، 1 و 2) سه memory دارد:**

- **memory خطای پیش‌بینی (`ArrayData`):** هر سطر 66 bit است. layer با آن حدسش را اصلاح می‌کند.
- **memory `M`:** شیب مدل‌های layer بعد (بخش ۲-۱).
- **memory `B`:** عرض از مبدأ مدل‌های layer بعد. این memory با memory `M` یک address مشترک دارد.

هر memory هم دو مسیر L و H دارد، یعنی دو درِ خواندنِ جدا (dual-port).

**portهای هر layer k (k = 0، 1، 2)، روی هم ۱۴ port:**

- **برای memory خطای پیش‌بینی:**
  - outputها، از هسته به memory: address `ArrayAddress_L_Lk` و `ArrayAddress_H_Lk`، و enable
    `MemReadEn_L_Lk` و `MemReadEn_H_Lk`.
  - inputها، از memory به هسته: `ArrayData_L_Lk` و `ArrayData_H_Lk`.
- **برای memoryهای `M` و `B`:**
  - outputها، از هسته به memory: address مشترک `NextMB_Index_L_Lk` و `NextMB_Index_H_Lk`، و enable
    مشترک `ReadNextMB_L_Lk` و `ReadNextMB_H_Lk`.
  - inputها، از memory به هسته: `NextLayer_M_L_Lk`، `NextLayer_M_H_Lk`، `NextLayer_B_L_Lk` و
    `NextLayer_B_H_Lk`.

یعنی برای هر layer هشت output و شش input، و برای سه layer روی هم ۴۲ port. کد این portها:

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
- `AIW_L0 = 9`، پس `ArrayAddress_L_L0` نُه bit است و می‌تواند یکی از 2<sup>9</sup> = 512 سطر memory
  layer 0 را انتخاب کند.
- برای layer 1 این عدد 13 bit است (8192 سطر) و برای layer 2، 17 bit (131072 سطر).
- وقتی هسته‌ی 2 صاحب layer 0 است و سطر 37 را می‌خواهد، `ArrayAddress_L_L0 = 37` و `MemReadEn_L_L0 = 1`
  را بیرون می‌دهد.
- `mc_mux` در `mc_top` آدرسِ هسته‌ی صاحب layer را به memory می‌دهد.
- محتوای سطر 37، که 66 bit است، روی `ArrayData_L_L0` برمی‌گردد. این داده به همه‌ی هسته‌ها می‌رسد، اما
  فقط هسته‌ی صاحب layer از آن استفاده می‌کند.

**layer 3 چرا بیرون نیامد؟**
- layer 3 memory بزرگی در block RAM ندارد. داده‌اش را از **DRAM** می‌خواند، تکه‌تکه (burst)، داخل دو
  buffer کوچک کاری به نام `Layer3_DS_L` و `Layer3_DS_H`.
- این bufferها مال کار در حال انجامِ همان هسته‌اند و برای هر هسته داده‌ی متفاوتی دارند. چیزی برای
  اشتراک ندارند، پس داخل هسته مانده‌اند، مثل GEMA.
- اشتراک DRAM هم با tag انجام می‌شود (بخش ۲-۲).

**آیا محتوای memoryها عوض شده؟** نه. memoryهای مشترک در `mc_top` همان IP coreهای GEMA با همان
فایل‌های مقدار اولیه‌اند. فقط **جای** memory عوض شده است، نه **محتوای** آن.


#### ۲-۴. output portهای حذف‌شده

این ۱۴ output از فهرست portهای GEMA (خط‌های 82-95) حذف شده‌اند:

</div>

```verilog
output Start_L0, Start_L1, Start_L2, Start_L3,
output End_L0,   End_L1,   End_L2,   End_L3,
output Search_L_L0, Search_H_L0, Search_L_L1, Search_H_L1, Search_L_L2, Search_H_L2
```

<div dir="rtl">

هر سه گروه را فقط testbench خود GEMA می‌خواند. آن testbench یک **profiler** داشت که می‌شمرد هسته چند
کلاک در هر layer می‌ماند. در FGEMA این خبرها به `mc_top` می‌رسند، با handshakeهای بخش ۲-۵.

![testbench ports](lisa_changes/fig_testbench_ports.svg)

- **`Start_L0..L3`:**
  - این سیگنال را `LISA_Controller` می‌سازد و به `LISA_Datapath` می‌دهد تا layer بعدی شروع کند. پس
    داخل هسته هنوز لازم است.
  - در GEMA این سیگنال دو کار داشت: سیم داخلی بود (`wire Start_L0;`) و هم‌زمان به‌عنوان output به
    testbench هم می‌رفت.
  - FGEMA فقط خروجیِ رو به testbench را برداشته است. خود سیم داخلی و اتصالش بین Controller و Datapath
    دست نخورده است. خط `wire Start_L0;` در خط 179 فایل FGEMA همان خط GEMA است.
- **`End_L0..L3`:** یک **strobe** بود به معنی «layer k همین الان تمام شد». بخش #3 را ببینید.

  **strobe یعنی چه؟** سیگنالی که فقط برای **یک کلاک** `1` می‌شود و بلافاصله به `0` برمی‌گردد، تا
  اعلام کند «یک اتفاق همین الان افتاد».
  - مثل **زنگ در**: یک لحظه صدا می‌دهد و تمام می‌شود.
  - نقطه‌ی مقابلش سیگنال **level** است که تا وقتی یک وضعیت ادامه دارد `1` می‌ماند، مثل چراغ «اشغال»
    روی در دستشویی.
  - `End_L0` در GEMA این‌طور ساخته می‌شد: `End_L0 = Corrected_L0 | RangeViolation_L0`. سیگنال
    `Corrected_L0` در کلاکی که layer 0 حدسش را اصلاح کرد یک کلاک `1` می‌شود، و `RangeViolation_L0`
    در کلاکی که جواب بیرون از محدوده افتاد. پس `End_L0` یک strobe است: در کلاکی که layer 0 به هر
    دلیلی تمام شد، فقط یک کلاک `1` می‌شود.
  - testbench با شمردن کلاک‌های بین `Start_L0` و `End_L0` می‌فهمید layer 0 چند کلاک طول کشیده است.
  - `ip_start` و `ip_end` در FGEMA هم strobe‌اند. `Search_*` (مورد بعد) برعکس، level بود.
- **`Search_L_Lk` و `Search_H_Lk`:**
  - این سیگنال تا وقتی واحد اصلاح (`PredictionCorrection`) در layer k داشت جدول را می‌گشت، `1` بود.
  - testbench از آن برای شمردن کلاک‌های جست‌وجو استفاده می‌کرد.
  - در FGEMA به جای این سیگنالِ «در حال جست‌وجو»، دو پالس یک‌کلاکی فرستاده می‌شود: یکی در شروع
    (`ip_start`) و یکی در پایان (`ip_end`). برای `mc_top` همین دو لحظه کافی است: کی layer را بگیرد و
    کی آزادش کند.
  - `Search` داخل `PredictionCorrection` هنوز ساخته می‌شود، ولی دیگر به بیرون نمی‌رود.

#### ۲-۵. handshake outputهای جدید (۲۴ سیگنال)

این‌ها پیام‌هایی‌اند که هسته به `mc_top` می‌فرستد. برای فهمیدنشان، آن‌ها را بر اساس اینکه کسی به
آن‌ها گوش می‌دهد یا نه، سه دسته کنید:

![handshakes](lisa_changes/fig_handshakes.svg)

**دسته‌ی ۱: واقعاً استفاده می‌شوند (۱۰ سیگنال)**

- **`ip_start_L0`، `ip_start_L1`، `ip_start_L2`:** یعنی «می‌خواهم وارد layer k شوم». یک پالس یک‌کلاکی
  است. arbiter همان layer (`arb_Lk`) آن را می‌گیرد. اگر layer آزاد نباشد، arbiter سیگنال `Interrupt_Lk`
  را `1` می‌کند.
- **`ip_end_L_L0..L2` و `ip_end_H_L0..L2`:** یعنی «کار مسیر L (یا H) من در layer k تمام شد».
  `mc_lane_join` صبر می‌کند تا هر دو مسیر L و H تمام شوند، بعد layer را آزاد می‌کند تا نفر بعدی وارد
  شود.
- **`Pip1`:** یعنی «وارد layer 1 شدم، پس از اولین خواندن از حافظه رد شده‌ام». `mc_start` هسته‌ها را
  یکی‌یکی و با فاصله راه می‌اندازد و با این پالس اجازه می‌دهد هسته‌ی بعدی شروع کند.

مثال کامل یک دور، برای layer 0 و دو هسته:
1. هسته‌ی 1 `ip_start_L0` می‌فرستد.
2. arbiter می‌بیند هسته‌ی 0 صاحب layer است و `Interrupt_L0 = 1` می‌دهد.
3. هسته‌ی 0 مسیر L را تمام می‌کند (`ip_end_L_L0`) و بعد مسیر H را (`ip_end_H_L0`).
4. `mc_lane_join` حالا می‌داند هر دو مسیر تمام شده‌اند و layer 0 را آزاد می‌کند.
5. `Interrupt_L0` برای هسته‌ی 1 صفر می‌شود (همان شکل stall در بخش ۲-۲).

**دسته‌ی ۲: وصل‌اند، ولی در این build اثری ندارند (۵ سیگنال)**

- **`ip_start_L3`، `ip_end_L_L3`، `ip_end_H_L3`:** همان پیام‌های بالا، برای layer 3.
- **`Switch_start`:** یعنی «از E-RMI به prefetching می‌روم».
- **`Switch_end`:** یعنی «prefetching این read تمام شد».

هر پنج سیگنال به `arb_L3` می‌روند. اما با `TAGGED = 1`، نتیجه‌ی آن arbiter (stall) هیچ‌وقت به هسته
نمی‌رسد (بخش ۲-۲). این سیگنال‌ها برای حالت `TAGGED = 0` ساخته شده‌اند. در آن حالت DRAM با صبر کردن بین
هسته‌ها تقسیم می‌شود و این پیام‌ها می‌گویند کی هسته DRAM را می‌خواهد و کی رها می‌کند.

**دسته‌ی ۳: فقط برای debug (۹ سیگنال)**

- **`Pip2`:** مثل `Pip1`، برای layer 3. `mc_top` از آن استفاده نمی‌کند.
- **`Req`:** کپی `Corrected`، یعنی «این chunk اصلاح شد» (بخش #5).
- **`Req_p`:** درخواستی از واحد prefetching (`Prediction`).
- **`ip_start_L_L0..L2` و `ip_start_H_L0..L2`:** قرار بود بگویند «جست‌وجوی مسیر L/H شروع شد»، اما
  **همیشه `0`‌اند**. تنها خطی که آن‌ها را `1` می‌کرد comment شده است (`PredictionCorrection.v:308`).

سیگنال‌های دسته‌ی ۳ در implementation با macro `MCGEMA_NO_DEBUG_PORTS` از فهرست portهای `mc_top` حذف
می‌شوند.


#### کد کامل تغییر #2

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

این‌ها strobeهای «stage تمام شد» برای هر layer در GEMA بودند (معنی strobe در بخش ۲-۴ آمده است) و فقط layer profiler تست‌بنچ GEMA از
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
* ۴۲ memory port از بخش ۲-۳، هر کدام به port همنام خودش وصل است؛
* `.Pip1`، `.Pip2` و outputهای `ip_start/ip_end` از بخش ۲-۵، به جای `.Search_L_L0` تا `.Search_H_L2`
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
