<div dir="rtl">

# تغییرات `LISA.v` در FGEMA نسبت به GEMA

**در یک جمله:** FGEMA داخل `LISA.v` هیچ محاسبه‌ای را عوض نکرده و هیچ خطی از GEMA را برنداشته است. فقط
**سیم‌های ورودی و خروجی** تازه به هسته اضافه کرده تا چند هسته بتوانند با هم کار کنند.

- فایل اصلی GEMA: `GEMA_Core/LISA.v` (۳۷۸ خط؛ از repo MCGEMMA، پوشه‌ی `hardware/rtl`)
- فایل FGEMA: [`rtl/LISA.v`](../rtl/LISA.v) (۵۳۰ خط، با علامت‌ها)
- ۱۰ تغییر دارد که از 1 تا 10 شماره خورده‌اند. همه‌ی آن‌ها **اضافه** هستند؛ هیچ خطی از GEMA عوض یا حذف
  نشده است.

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

![layers](fig/LISA/fig_layers.svg)

هر layer دو جست‌وجو را هم‌زمان انجام می‌دهد:

- **L**: اولین جای ممکن (کران پایین)
- **H**: آخرین جای ممکن (کران بالا)

مثال: اگر جواب «از 120 تا 135» باشد، مسیر L عدد 120 و مسیر H عدد 135 را پیدا می‌کند. به هر کدام از این
دو مسیر یک **lane** هم می‌گویند. برای همین بیشتر سیگنال‌ها دو نسخه دارند: یکی با `_L` و یکی با `_H`.

read به تکه‌های کوچک‌تر به نام **chunk** تقسیم می‌شود و هر chunk یک بار از چهار layer رد می‌شود. وقتی
محدوده‌ی جواب خیلی کوچک شد، هسته به مرحله‌ی **prefetching** می‌رود: بقیه‌ی read را مستقیم با DNA مرجع
مقایسه می‌کند ([Prediction.v](Prediction.md)).

`LISA` بالاترین ماژولِ یک هسته‌ی GEMA است. چهار ماژول داخلش هست:

- `LISA_Datapath`: چهار layer ([LISA_Datapath.v](LISA_Datapath.md)).
- `ReadChunkHandling`: مدیر یک read؛ chunkها را یکی‌یکی می‌دهد ([ReadChunkHandling.v](ReadChunkHandling.md)).
- `Prediction`: مرحله‌ی prefetching ([Prediction.v](Prediction.md)).
- `LISA_Controller`: به layerها می‌گوید کی شروع کنند ([Unchanged.md](Unchanged.md)).

### memory و DRAM

دو نوع حافظه داریم:

- **memory داخل تراشه (BRAM):** جدول‌های layer 0، 1 و 2. خواندنش تأخیر ثابت و کوتاهی دارد.
- **DRAM:** حافظه‌ی بزرگ بیرون از تراشه. DNA مرجع و جدول TI آنجاست. layer 3 و prefetching از DRAM
  می‌خوانند.

### FGEMA چه اضافه کرده؟

FGEMA چند هسته‌ی GEMA را کنار هم می‌گذارد (`NC`، پیش‌فرض 4) و یک «لایه‌ی مدیریت» به نام `MC_Top` دور
آن‌ها قرار می‌دهد ([MC_Top.v](MC_Top.md)).

![overview](fig/LISA/fig_overview.svg)

برای این کار سه چیز لازم بود. همه‌ی تغییرهای `LISA.v` به خاطر همین سه چیز است:

1. **memory مشترک:** جدول‌های layer 0 تا 2 یک بار ساخته شوند، نه یک بار برای هر هسته.
2. **صبر کردن (stall):** اگر دو هسته هم‌زمان یک layer را بخواهند، یکی صبر کند.
3. **خبر دادن (handshake):** هر هسته به `MC_Top` خبر بدهد که کارش با یک layer کی شروع شد و کی تمام شد.

### نقشه‌ی کل طرح: یک read از ورود تا جواب

1. readها از بیرون وارد `MC_Top` می‌شوند. `MC_Scheduler` هر read را به `MC_Buffer` یک هسته می‌دهد
   ([MC_Feed.md](MC_Feed.md)).
2. `MC_Start` هسته‌ها را یکی‌یکی راه می‌اندازد: هسته‌ی 0 وقتی buffer 0 یک read کامل دارد، و هر هسته‌ی بعدی
   وقتی هسته‌ی قبلی به layer 1 رسید (یعنی `ip_start_L1` آن آمد؛ `rtl/MC_Top.v` خط 586).
3. هسته layer 0، 1 و 2 را با memoryهای مشترک می‌رود. برای هر کدام از این سه layer یک `MC_LayerArbiter`،
   یک `MC_LaneJoin` و چند `MC_Mux` در `MC_Top` هست ([MC_Arbiter.md](MC_Arbiter.md)).
4. layer 3 و prefetching از DRAM می‌خوانند. DNA مرجع از راه `MC_PortPool` و جدول TI از راه دو `MC_Port`
   بین هسته‌ها تقسیم می‌شوند ([MC_Port.md](MC_Port.md)). layer 3 arbiter و صبر ندارد.
5. وقتی هسته `Finish` می‌دهد، جوابش به `MC_Result` می‌رود و به ترتیب تمام شدن بیرون می‌آید
   ([MC_Result.md](MC_Result.md)).

اندازه‌گیری (simulation با مدل DRAM خود GEMA، `tRCD = 11` و `tCAS = 11`؛ [Simulation.md](Simulation.md)):
با `NC = 4`، طول read برابر 1024 و 500 read، کل کار 49,556 کلاک طول کشید و هر 500 جواب با جواب GEMA یکی
بود.

## ۲. تغییرها در فایل چطور علامت خورده‌اند؟

هر تغییر بین دو خطِ علامت قرار دارد: یکی `START` و دیگری `END`. در خط `START` شماره‌ی تغییر، نوعش و تعداد
خط‌هایش آمده است.

اگر فایلی خطی از GEMA را عوض یا حذف کند، آن خط با `- GEMA had:` داخل علامت comment می‌شود. در `LISA.v`
چنین خطی **نیست**: هر ۱۰ تغییر از نوع `ADDED vs GEMA` هستند. مثال، کوتاه‌ترین تغییر (تغییر 2):

</div>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
//===== MCGEMA CHANGE #2 END =====
```

<div dir="rtl">

پس اگر همه‌ی بلوک‌های علامت‌خورده را پاک کنید، دقیقاً فایل GEMA برمی‌گردد. این را با دستور بخش ۵ بررسی
کردیم و دو فایل یکسان بودند.

## ۳. سه گروه سیم تازه

### ۳-الف. memory مشترک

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

![notebooks](fig/LISA/fig_notebooks.svg)

مثال قدم‌به‌قدم:

1. layer 0 حساب می‌کند و می‌گوید: «مدل 37 از layer 1».
2. عدد 37 به هر دو memory داده می‌شود (address = 37).
3. memory `M` صفحه‌ی 37 را برمی‌گرداند، یعنی `M` مدل 37.
4. memory `B` صفحه‌ی 37 را برمی‌گرداند، یعنی `B` مدل 37.
5. layer 1 با همین دو عدد حدس بعدی را می‌زند.

در GEMA این دو memory داخل **layer قبلی** بودند: ضریب‌های layer 1 داخل `Layer0` (`Layer1_Coeff_M` و
`Layer1_Coeff_B`)، ضریب‌های layer 2 داخل `Layer1`، و ضریب‌های layer 3 داخل `Layer2`.

**هر عدد چند bit است؟** این عددها مال خود GEMA است:

- `M`: در همه‌ی layerها 88 bit
- `B` در layer 1: 61 bit
- `B` در layer 2: 67 bit
- `B` در layer 3: 74 bit

**چرا `LISA` به parameter جدید نیاز داشت؟**

یک عدد 88 bit یعنی ۸۸ سیم کنار هم. هر ماژول Verilog مثل یک **اتاق** است: سیم فقط از یک **در** (port)
وارد آن می‌شود یا از آن بیرون می‌رود، و برای هر در باید نوشت چند سیم از آن رد می‌شود.

- **در GEMA:** memory و محاسبه هر دو داخل اتاق `Layer0` بودند، پس سیم‌ها از هیچ دری رد نمی‌شدند.
- **در FGEMA:** memory به `MC_Top` منتقل شد تا بین هسته‌ها مشترک باشد. حالا سیم‌ها از سه در رد
  می‌شوند: اول `LISA`، بعد `LISA_Datapath` و آخر `Layer0`.

![walls](fig/LISA/fig_walls.svg)

برای ساختن درِ روی دیوار `LISA`، فایل `LISA.v` باید عرض هر سیم را بداند. برای همین شش parameter به آن
اضافه شد (تغییرهای 2، 3 و 4):

</div>

```verilog
// widths of M and B read from
// the memories that GEMA kept inside layer 0:
MW_out_L0 = 88   BW_out_L0 = 61
// ... inside layer 1:
MW_out_L1 = 88   BW_out_L1 = 67
// ... inside layer 2:
MW_out_L2 = 88   BW_out_L2 = 74
```

<div dir="rtl">

مثلاً `BW_out_L0 = 61` یعنی: عدد `B` که از memoryهای layer 0 بیرون می‌آید (ضریب مدل‌های layer 1) 61 bit
است. این همان `BW_L1 = 61` خود GEMA است. به همین شکل `BW_out_L1` برابر `BW_L2` (67) و `BW_out_L2` برابر
`BW_L3` (74) است.

**چرا عدد باید دقیقاً همان عدد GEMA باشد؟**

اگر در کوچک‌تر از سیگنال باشد، بخشی از عدد گم می‌شود و هیچ خطایی هم نمی‌دهد. مثالی با عددهای معمولی:
اگر عدد `1,250,000` را در جایی بنویسید که فقط ۶ رقم جا دارد، `250,000` می‌شود. یعنی `M` غلط می‌شود و
جواب هم غلط درمی‌آید. پس FGEMA همه‌ی عددها را عیناً از GEMA برداشته است.

**memory portها**

در GEMA هر هسته memoryهای خودش را داشت. با چهار هسته، یعنی چهار نسخه‌ی یکسان از همان memoryها. FGEMA
memoryهای layer 0، 1 و 2 را فقط یک بار، داخل `MC_Top`، ساخته است. توضیح سرِ `MC_Top.v` می‌گوید یک نسخه‌ی
جدا برای هر هسته، در سه هسته، 49% تراشه را می‌گرفت. چون memory از هسته بیرون رفته، سیم‌هایش حالا port
هستند.

![shared](fig/LISA/fig_shared_memory.svg)

خواندن از memory مثل گرفتن کتاب از کتابخانه است:

- **address:** شماره‌ی قفسه
- **enable:** «همین الان بده»
- **data:** کتابی که برمی‌گردد

هر layer (0، 1 و 2) سه memory دارد:

- **memory خطا (`ArrayData`):** برای اصلاح حدس به کار می‌رود. هر سطرش 66 bit است (`ADW`).
- **memory `M` و memory `B`:** ضریب‌های layer بعد. این دو یک address مشترک دارند.

هر memory هم دو مسیر L و H دارد. پس برای هر layer (k = 0، 1 یا 2) این 14 port لازم است (تغییر 6):

</div>

```verilog
// memory for errors
//  core -> memory:
ArrayAddress_L_Lk  ArrayAddress_H_Lk
MemReadEn_L_Lk     MemReadEn_H_Lk
//  memory -> core:
ArrayData_L_Lk     ArrayData_H_Lk

// memories for M and B
//  core -> memory:
NextMB_Index_L_Lk  NextMB_Index_H_Lk
ReadNextMB_L_Lk    ReadNextMB_H_Lk
//  memory -> core:
NextLayer_M_L_Lk   NextLayer_M_H_Lk
NextLayer_B_L_Lk   NextLayer_B_H_Lk
```

<div dir="rtl">

یعنی 8 خروجی و 6 ورودی برای هر layer. برای سه layer روی هم 42 port می‌شود.

**مثال عددی:**

- address در layer 0، نُه bit است (`AIW_L0 = 9`)، پس 2<sup>9</sup> = 512 سطر را می‌تواند انتخاب کند.
- در layer 1، address سیزده bit است (8192 سطر). در layer 2، هفده bit است (131072 سطر).
- هسته‌ی 2 که نوبت layer 0 را دارد، این‌ها را می‌فرستد: `ArrayAddress_L_L0 = 37` و `MemReadEn_L_L0 = 1`.
- یک `MC_Mux` در `MC_Top` address همان هسته‌ای را که صاحب layer 0 است، به memory می‌دهد.
- محتوای سطر 37 (66 bit) روی `ArrayData_L_L0` برمی‌گردد. این سیم به **همه‌ی** هسته‌ها می‌رسد، ولی فقط
  صاحب نوبت از آن استفاده می‌کند.

**چرا layer 3 بیرون نیامد؟** layer 3 جدول ثابتی داخل تراشه ندارد. داده‌اش را از DRAM می‌آورد و در دو buffer
کوچک مخصوص خودش نگه می‌دارد ([Layer3.v](Layer3.md)). محتوای این buffer برای هر هسته فرق می‌کند، پس چیزی برای
مشترک کردن ندارد. ولی ضریب‌های `M` و `B` **برای** layer 3 (`Layer3_Coeff_M` و `Layer3_Coeff_B`) مشترک هستند،
چون در GEMA داخل `Layer2` بودند. حالا در `MC_Top` هستند و با memory portهای layer 2 (`NextMB_Index_L_L2` و
بقیه) خوانده می‌شوند.

**آیا محتوای memoryها عوض شده؟** نه. همان memoryهای GEMA با همان مقدارها هستند؛ فقط جایشان عوض شده است.

### ۳-ب. ورودی‌های صبر (stall)

سه ورودی جدید اضافه شده است (تغییر 5). هر کدام یک سیم است:

</div>

```verilog
input Interrupt_L0,
input Interrupt_L1,
input Interrupt_L2,
```

<div dir="rtl">

- اگر `Interrupt_L0` برابر `1` باشد یعنی: «layer 0 الان دست هسته‌ی دیگری است. صبر کن.»
- اگر برابر `0` باشد یعنی: «راه باز است.»

مثال:

1. هسته‌ی 0 در layer 0 کار می‌کند.
2. هسته‌ی 1 هم به layer 0 می‌رسد. `Interrupt_L0` برایش `1` می‌شود، پس صبر می‌کند.
3. هسته‌ی 0 کارش تمام می‌شود. `Interrupt_L0` به `0` برمی‌گردد و هسته‌ی 1 شروع می‌کند.

![stall](fig/LISA/fig_stall.svg)

هسته‌ی منتظر **پیش از** دست زدن به memory صبر می‌کند (در state `3'b010` هر layer؛ [Layer0.v](Layer0.md)).
پس چیزی را خراب نمی‌کند.

**چرا فقط «نوبت دادن» کافی نیست و هسته باید صبر کند؟** یک هسته هر دو port یک BRAM را با هم لازم دارد (یکی
برای هر lane) و state machine آن روی تأخیر ثابت خواندن حساب می‌کند. اگر هسته‌ای port را نگیرد و ادامه دهد،
بی‌صدا کلمه‌ی صاحب layer را می‌خواند. این دلیل در توضیح سرِ `MC_Top.v` آمده است.

`Interrupt_Lk` خروجی `Stall` در `MC_LayerArbiter` همان layer است (`Arbiter_L0`، `Arbiter_L1` و
`Arbiter_L2` در `MC_Top`).

**چرا `Interrupt` برای layer 3 و prefetching نیست؟** این دو از DRAM می‌خوانند و DRAM مشترک است، ولی با
**نوبت‌دهی در port**، نه با صبر هسته:

- DNA مرجع: `MC_PortPool` با دو کانال (`_L` و `_H`). با تنظیم پیش‌فرض (`POOL = 1`) هسته‌های 0 و 1 روی کانال
  A هستند و هسته‌های 2 و 3 روی کانال B؛ هر دو lane یک هسته روی یک کانال.
- جدول TI: دو `MC_Port`، یکی برای lane L و یکی برای lane H.

هر کانال در هر لحظه فقط **یک** درخواست را به DRAM می‌فرستد. هسته‌ای که هنوز نوبتش نشده، متوقف نمی‌شود:
port درخواستش را نگه می‌دارد و `Ready` آن کمی دیرتر می‌آید. هسته در GEMA هم همیشه منتظر `Ready` می‌ماند،
پس به سیم تازه‌ای نیاز ندارد. «یادداشت» port که می‌گوید هر جواب مال کیست، در [MC_Port.md](MC_Port.md) آمده
است.

![dram](fig/LISA/fig_tagged.svg)

یک نکته از کد خود GEMA: layer 3 و prefetching از **یک** port بیرونی استفاده می‌کنند (`Address_L`/`Address_H`
و `Read_L`/`Read_H`). `PredictionState` انتخاب می‌کند کدام یک به port برسد، و bit بالای address می‌گوید
درخواست مال کدام مرحله است (`rtl/LISA.v` خط 249 تا 260). این بخش در FGEMA عوض نشده است.

![prefetch](fig/LISA/fig_prefetch_switch.svg)

### ۳-ج. خروجی‌های خبر (handshake)

دو نوع سیگنال داریم:

- **strobe:** سیگنالی که فقط **یک کلاک** `1` می‌شود، مثل زنگ در.
- **level:** سیگنالی که تا وقتی وضعیتی ادامه دارد `1` می‌ماند، مثل چراغ «اشغال».

![strobe](fig/LISA/fig_strobe.svg)

خبرها strobe هستند. `Interrupt_Lk` یک level است.

9 خروجی جدید اضافه شده که هسته با آن‌ها به `MC_Top` خبر می‌دهد (تغییر 7):

![handshakes](fig/LISA/fig_handshakes.svg)

- **`ip_start_L0`، `ip_start_L1` و `ip_start_L2`:** «layer k را می‌خواهم.» هر layer آن را در state `001`
  می‌فرستد، یعنی یک state پیش از جای صبر. برای `MC_LayerArbiter` یعنی «من را در صف بگذار».
- **`ip_end_L_Lk` و `ip_end_H_Lk`** (برای k برابر 0، 1 و 2): «lane L (یا H) من در layer k اصلاح شد.» این
  خبر از `PredictionCorrection` می‌آید ([PredictionCorrection.v](PredictionCorrection.md)). `MC_LaneJoin`
  صبر می‌کند تا خبر هر دو lane برسد؛ آن وقت به arbiter می‌گوید layer آزاد شد.

`ip_start_L1` یک کار دوم هم دارد: `MC_Start` با آن هسته‌ی بعدی را راه می‌اندازد. به این ترتیب هسته‌ها پشت
سر هم راه می‌افتند، نه همه با هم، و هم‌زمان به memory نمی‌خورند.

![listeners](fig/LISA/fig_removed.svg)

مثال کامل:

1. هسته‌ی 1 می‌فرستد `ip_start_L0`: «layer 0 را می‌خواهم.»
2. arbiter می‌بیند هسته‌ی 0 هنوز صاحب layer 0 است، پس به هسته‌ی 1 `Interrupt_L0 = 1` می‌دهد.
3. هسته‌ی 0 می‌فرستد `ip_end_L_L0` و بعد `ip_end_H_L0`: «کار هر دو lane تمام شد.»
4. layer 0 آزاد می‌شود. `Interrupt_L0` هسته‌ی 1 به `0` برمی‌گردد و هسته‌ی 1 ادامه می‌دهد.

اگر lane از راه «range violation» از layer بیرون برود، `ip_end` نمی‌فرستد. برای همین `MC_Top` با `Finish`
هسته هم هر layerی را که هنوز دست آن هسته است آزاد می‌کند (`.Release (LaneRelease_L0 | Finish_v)` در
`rtl/MC_Top.v` خط 677، و همین‌طور برای layer 1 و 2).

layer 3 خبر ندارد، چون arbiter ندارد (بخش ۳-ب).

## ۴. تغییرها یکی‌یکی

برای دیدن کد دقیق هر تغییر، روی «کد دقیق» بزنید تا باز شود.

### تغییر 1: سرِ فایل

۷ خط توضیح (comment) در اول فایل اضافه شده است. هیچ کدی ندارد.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 1 (خط 1 تا 9 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #1 START : ADDED vs GEMA (7 line(s)) — file header =====
// LISA.v -- GEMA core file as FGEMA uses it; reference: GEMA's original source.
// Every line outside the numbered change markers is GEMA's own LISA.v
// (MCGEMMA repo, hardware/rtl, 2022-2023) byte for byte, line endings normalized CRLF -> LF.
// Every edit is inside a marker, numbered in file order; '- GEMA had:' lines quote the GEMA
// lines an edit replaced or removed, so removing the new lines and un-commenting them gives
// GEMA's file back exactly. Changes #2..#10 below.
// The changes only reshape the interface (shared layer memories, stall and handshake ports).
//===== MCGEMA CHANGE #1 END =====
```

</details>

<div dir="rtl">

### تغییرهای 2، 3 و 4: عرض `M` و `B`

هر تغییر دو parameter اضافه می‌کند: `MW_out_Lk` و `BW_out_Lk`، درست بعد از parameterهای GEMA همان layer.
معنی‌شان در بخش ۳-الف آمده است. `MC_Top` همین شش parameter را به هر `LISA` می‌دهد.

`LISA` این شش parameter را به `LISA_Datapath` **نمی‌دهد**: نمونه‌ی `Datapath` (خط 285 تا 301) فقط
parameterهای GEMA را می‌دهد. `LISA_Datapath` همان عددها را به‌عنوان پیش‌فرض خودش دارد. پس اگر روزی یکی از
این عرض‌ها عوض شود، باید در هر دو فایل عوض شود.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 2 (خط 41 تا 45 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #2 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L0 = 88,
	parameter BW_out_L0 = 61,
	//
//===== MCGEMA CHANGE #2 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 3 (خط 49 تا 53 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #3 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L1 = 88,
	parameter BW_out_L1 = 67,
	//
//===== MCGEMA CHANGE #3 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 4 (خط 57 تا 61 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #4 START : ADDED vs GEMA (3 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
	parameter MW_out_L2 = 88,
	parameter BW_out_L2 = 74,
	//
//===== MCGEMA CHANGE #4 END =====
```

</details>

<div dir="rtl">

### تغییر 5: ورودی‌های صبر

سه ورودی `Interrupt_L0`، `Interrupt_L1` و `Interrupt_L2`، بعد از `Reset` (بخش ۳-ب).

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 5 (خط 68 تا 72 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #5 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	input					Interrupt_L0,
	input					Interrupt_L1,
	input					Interrupt_L2,
//===== MCGEMA CHANGE #5 END =====
```

</details>

<div dir="rtl">

### تغییر 6: memory portها

42 port برای memoryهای مشترک layer 0، 1 و 2؛ برای هر layer 14 تا (بخش ۳-الف). این portها بعد از
`TransformedIndex_H` و پیش از `Address_L` آمده‌اند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 6 (خط 88 تا 135 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #6 START : ADDED vs GEMA (46 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #6 END =====
```

</details>

<div dir="rtl">

### تغییر 7: خروجی‌های خبر

9 خروجی `ip_end_*` و `ip_start_*` (بخش ۳-ج)، درست پیش از آخرین خروجی GEMA (`Done`).

توضیح خط `START` این تغییر یک «stage-switch report» را هم نام می‌برد، ولی چنین portی در فایل نیست. فقط
همین 9 خروجی هستند.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 7 (خط 158 تا 168 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #7 START : ADDED vs GEMA (9 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it; stage-switch report (E-RMI <-> prefetching) to MC_Top, used by the layer 3 arbiter =====
	output ip_end_L_L0,
	output ip_end_H_L0,
	output ip_end_L_L1,
	output ip_end_H_L1,
	output ip_end_L_L2,
	output ip_end_H_L2,
	output ip_start_L0,
	output ip_start_L1,
	output ip_start_L2,
//===== MCGEMA CHANGE #7 END =====
```

</details>

<div dir="rtl">

### تغییرهای 8، 9 و 10: اتصال به `LISA_Datapath`

`LISA` خودش با این سیم‌ها کاری نمی‌کند. فقط آن‌ها را به `LISA_Datapath` (اسم نمونه: `Datapath`) می‌دهد.
هر port به سیمِ همنامش وصل است:

- **تغییر 8:** سه `Interrupt`.
- **تغییر 9:** 42 memory port.
- **تغییر 10:** 9 خروجی خبر.

`ReadChunkHandling`، `Prediction` و `LISA_Controller` هیچ اتصال تازه‌ای ندارند؛ نمونه‌هایشان در `LISA.v`
عیناً همان GEMA است.

</div>

<details>
<summary dir="rtl">کد دقیق تغییر 8 (خط 305 تا 309 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #8 START : ADDED vs GEMA (3 line(s)) — stall input from MC_Top: the core waits here while another core holds the shared layer =====
	.Interrupt_L0       (Interrupt_L0),
	.Interrupt_L1       (Interrupt_L1),
	.Interrupt_L2       (Interrupt_L2),
//===== MCGEMA CHANGE #8 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 9 (خط 327 تا 374 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #9 START : ADDED vs GEMA (46 line(s)) — layer memory moved out to MC_Top so that all cores share one copy; its signals become ports =====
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
//===== MCGEMA CHANGE #9 END =====
```

</details>

<details>
<summary dir="rtl">کد دقیق تغییر 10 (خط 395 تا 405 در LISA.v)</summary>

```verilog
//===== MCGEMA CHANGE #10 START : ADDED vs GEMA (9 line(s)) — ip_start_Lk: one-clock pulse when layer k starts a chunk; it is the request to the layer-k arbiter in MC_Top; ip_end: one-clock pulse when this lane is corrected; MC_Top releases the layer when both lanes have sent it =====
	.ip_end_L_L0 (ip_end_L_L0),
	.ip_end_H_L0 (ip_end_H_L0),
	.ip_end_L_L1 (ip_end_L_L1),
	.ip_end_H_L1 (ip_end_H_L1),
	.ip_end_L_L2 (ip_end_L_L2),
	.ip_end_H_L2 (ip_end_H_L2),
	.ip_start_L0 (ip_start_L0),
	.ip_start_L1 (ip_start_L1),
	.ip_start_L2 (ip_start_L2),
//===== MCGEMA CHANGE #10 END =====
```

</details>

<div dir="rtl">

## ۵. بررسی دوباره (برای علاقه‌مندان)

این دستور همه‌ی بلوک‌های علامت‌خورده را از فایل FGEMA پاک می‌کند و نتیجه را با فایل GEMA (بدون CR) مقایسه
می‌کند. خروجی خالی یعنی دو فایل یکسان‌اند:

</div>

```bash
sed '/MCGEMA CHANGE #[0-9]* START/,/MCGEMA CHANGE #[0-9]* END/d' rtl/LISA.v \
  | diff - <(tr -d '\r' < GEMA_Core/LISA.v)
```

<div dir="rtl">

## ۶. خلاصه

- `LISA.v` فقط port اضافه کرده است: 6 parameter، 3 ورودی صبر، 42 memory port و 9 خروجی خبر.
- همه‌ی این سیم‌ها بی‌تغییر به `LISA_Datapath` می‌روند و از آنجا به `Layer0`، `Layer1` و `Layer2`.
- layer 3 و prefetching سیم تازه‌ای ندارند؛ DRAM در `MC_Top` با `MC_PortPool` و `MC_Port` تقسیم می‌شود.
- محاسبه‌ی GEMA همان است: با `NC = 4`، L = 1024 و 500 read، هر 500 جواب برابر GEMA بود.

</div>
