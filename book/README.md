<div dir="rtl">

# کتاب FGEMA

برای هر فایل کد در این repo یک فصل جدا. هر فصل:

- به فارسی است و اصطلاحات فنی انگلیسی مانده‌اند؛
- برای کسی نوشته شده که دانش قبلی ندارد، با مثال و شکل؛
- کد دقیق هر بخش را در یک قسمت تاشو («کد دقیق») آورده است؛
- برای خواندن روی گوشی هم مناسب است.

## نقشه‌ی راه: به این ترتیب بخوانید

هر مرحله روی مرحله‌ی قبل ساخته می‌شود.

**مرحله‌ی ۱: تصویر کلی و اصطلاح‌ها** (حتماً اول این را بخوانید)

1. [LISA.v](LISA.md): GEMA چیست، layer چیست، `M` و `B`، memory مشترک، صبر (stall) و خبر (handshake).
   همه‌ی فصل‌های بعدی از این اصطلاح‌ها استفاده می‌کنند.

**مرحله‌ی ۲: داخل یک هسته، از بالا به پایین**

2. [LISA_Datapath.v](LISA_Datapath.md): چهار layer کنار هم، و سیم‌هایی که به آن‌ها می‌رسد.
3. [Layer0.v](Layer0.md): اولین layer. state machine و صبر برای اولین بار با تفصیل.
4. [Layer1.v](Layer1.md): مثل Layer0، به‌اضافه‌ی خبر `ip_start_L1` که هسته‌ی بعدی را راه می‌اندازد.
5. [Layer2.v](Layer2.md): مثل Layer1 (بدون راه‌اندازی هسته‌ی بعد)؛ سه memory به `MC_Top` رفتند و صبر و خبر اضافه شد.
6. [Layer3.v](Layer3.md): layer آخر، که داده‌اش را از DRAM می‌آورد؛ کدش همان GEMA است.

**مرحله‌ی ۳: بخش‌های ریزتر یک layer**

7. [PredictionCorrection.v](PredictionCorrection.md): واحد اصلاح حدس با جست‌وجوی دودویی در یک پنجره (layerهای 0 تا 2).
8. [PredictionCorrection_L3.v](PredictionCorrection_L3.md): اصلاح حدس در layer آخر، با چند خواندن DRAM و یک burst.
9. [MemRangeDetrmination.v و MemRangeDetermination_L3.v](MemRangeDetermination.md): ساختن پنجره‌ی جست‌وجو دور حدس.

**مرحله‌ی ۴: مدیریت یک read و prefetching**

10. [ReadChunkHandling.v](ReadChunkHandling.md): مدیر یک read؛ تکه‌ها (chunk) را یکی‌یکی به layerها می‌دهد.
11. [Prediction.v](Prediction.md): مرحله‌ی prefetching با دو `PredictionBlock` (L و H).

**مرحله‌ی ۵: فایل‌های GEMA که تغییر نکرده‌اند**

12. [LISA_Controller.v، PredictionBlock.v، MemoryController.v و RightMost.v](Unchanged.md)

**مرحله‌ی ۶: لایه‌ی مدیریت FGEMA (چند هسته با هم)**

13. [MC_Top.v](MC_Top.md): نقشه‌ی کل لایه‌ی مدیریت.
14. [MC_Buffer.v، MC_Scheduler.v و MC_Start.v](MC_Feed.md): رساندن readها به هسته‌ها و شروع پشت سر هم.
15. [MC_LayerArbiter.v، MC_LaneJoin.v و MC_Mux.v](MC_Arbiter.md): نوبت‌دهی memoryهای مشترک.
16. [MC_Port.v و MC_PortPool.v](MC_Port.md): اشتراک دو کانال DRAM (`_L` و `_H`) بین هسته‌ها.
17. [MC_Queue.v و MC_Result.v](MC_Result.md): جمع کردن جواب‌ها به ترتیب تمام شدن هسته‌ها.

**مرحله‌ی ۷: ساخت روی FPGA و آزمایش**

18. [MC_Pins.v، MC_Pins.ucf، build.sh و impl/ip](Build.md): ساخت با ISE 14.7.
19. [tb_fgema.v و اسکریپت‌های simulation](Simulation.md): مدل DRAM خودِ GEMA و مقایسه با جواب GEMA.

</div>
